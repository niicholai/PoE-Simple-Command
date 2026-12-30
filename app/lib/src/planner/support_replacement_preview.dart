import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:xml/xml.dart';

import '../calculator/calculator_contract.dart';
import '../calculator/calculator_engine.dart';
import 'pob2_gem_role.dart';
import 'planner_preview_contract.dart';
import 'planner_state.dart';

class PlannerPreviewException implements Exception {
  const PlannerPreviewException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => 'PlannerPreviewException: $message';
}

final class SupportGemTemplate {
  SupportGemTemplate({
    required this.gemId,
    required this.displayName,
    required this.skillId,
    this.variantId,
    this.level = 1,
    this.quality = 0,
    this.enabled = true,
  }) {
    if (gemId.trim().isEmpty) {
      throw const PlannerPreviewException(
        'replacement gemId must not be empty.',
      );
    }
    if (displayName.trim().isEmpty) {
      throw const PlannerPreviewException(
        'replacement displayName must not be empty.',
      );
    }
    if (skillId.trim().isEmpty) {
      throw const PlannerPreviewException(
        'replacement skillId must not be empty.',
      );
    }
    if (variantId != null && variantId!.trim().isEmpty) {
      throw const PlannerPreviewException(
        'replacement variantId must not be empty when present.',
      );
    }
    if (level < 1) {
      throw const PlannerPreviewException(
        'replacement level must be positive.',
      );
    }
    if (quality < 0) {
      throw const PlannerPreviewException(
        'replacement quality must not be negative.',
      );
    }
  }

  final String gemId;
  final String displayName;
  final String skillId;
  final String? variantId;
  final int level;
  final int quality;
  final bool enabled;

  GemId get id => GemId(gemId);

  factory SupportGemTemplate.fromSnapshot(SkillGemSnapshot gem) {
    if (gem.kind != GemKind.support) {
      throw PlannerPreviewException(
        'Gem "${gem.displayName}" is not a support gem.',
      );
    }
    final gemId = gem.gemId;
    final skillId = gem.skillId;
    if (gemId == null || skillId == null) {
      throw PlannerPreviewException(
        'Support gem "${gem.displayName}" is missing engine identity data.',
      );
    }
    return SupportGemTemplate(
      gemId: gemId,
      displayName: gem.displayName,
      skillId: skillId,
      variantId: gem.variantId,
      level: gem.level ?? 1,
      quality: gem.quality ?? 0,
      enabled: gem.enabled,
    );
  }

  SkillGemSnapshot toSnapshot() {
    return SkillGemSnapshot(
      id: id,
      displayName: displayName,
      kind: GemKind.support,
      level: level,
      quality: quality,
      variantId: variantId,
      gemId: gemId,
      skillId: skillId,
      enabled: enabled,
    );
  }
}

final class ReplaceSupportEdit {
  ReplaceSupportEdit({
    required this.skillGroupId,
    required this.replacedSupportId,
    required this.replacement,
  });

  final SkillGroupId skillGroupId;
  final GemId replacedSupportId;
  final SupportGemTemplate replacement;
}

final class MetricDelta {
  const MetricDelta({
    required this.metric,
    required this.baseline,
    required this.candidate,
    required this.delta,
  });

  final MetricKey metric;
  final MetricResult baseline;
  final MetricResult candidate;
  final double? delta;

  bool get hasMeasuredDelta => delta != null;
  bool get isUnchanged => delta != null && delta == 0;
}

enum PreviewWarningCode {
  baselineMetricMissingInput,
  candidateMetricMissingInput,
  baselineMetricUnsupported,
  candidateMetricUnsupported,
}

final class PreviewWarning {
  const PreviewWarning({
    required this.code,
    required this.metric,
    required this.message,
  });

  final PreviewWarningCode code;
  final MetricKey metric;
  final String message;
}

final class SupportReplacementPreview implements PlannerPreviewReview {
  SupportReplacementPreview({
    required this.edit,
    required this.targetRevisionId,
    required this.candidateRevision,
    required this.baselineRequest,
    required this.candidateRequest,
    required this.planInstanceToken,
    required this.baselineReply,
    required this.candidateReply,
    required Map<MetricKey, MetricDelta> metrics,
    required List<PreviewWarning> warnings,
  }) : metrics = Map<MetricKey, MetricDelta>.unmodifiable(metrics),
       warnings = List<PreviewWarning>.unmodifiable(warnings),
       _verifiedByCalculator = false;

  SupportReplacementPreview._reviewed({
    required this.edit,
    required this.targetRevisionId,
    required this.candidateRevision,
    required this.baselineRequest,
    required this.candidateRequest,
    required this.planInstanceToken,
    required this.baselineReply,
    required this.candidateReply,
    required Map<MetricKey, MetricDelta> metrics,
    required List<PreviewWarning> warnings,
  }) : metrics = Map<MetricKey, MetricDelta>.unmodifiable(metrics),
       warnings = List<PreviewWarning>.unmodifiable(warnings),
       _verifiedByCalculator = true;

  final ReplaceSupportEdit edit;
  @override
  final RevisionId targetRevisionId;
  @override
  final PlannerRevision candidateRevision;
  @override
  final CalculatorRequest baselineRequest;
  @override
  final CalculatorRequest candidateRequest;
  @override
  final Object planInstanceToken;
  final CalculatorReply baselineReply;
  final CalculatorReply candidateReply;
  final Map<MetricKey, MetricDelta> metrics;
  final List<PreviewWarning> warnings;
  final bool _verifiedByCalculator;

  @override
  bool get isVerifiedReview => _verifiedByCalculator;

  double? deltaFor(MetricKey metric) => metrics[metric]?.delta;
}

final class PlannerPreviewService {
  const PlannerPreviewService({required this.engine});

  final CalculatorEngine engine;

  Future<SupportReplacementPreview> previewSupportReplacement({
    required PlannerState state,
    required ReplaceSupportEdit edit,
    required String requestIdPrefix,
    PlannerRevision? targetRevision,
    RevisionId? candidateRevisionId,
  }) async {
    if (requestIdPrefix.trim().isEmpty) {
      throw const PlannerPreviewException('requestIdPrefix must not be empty.');
    }
    final selectedSkillGroupId = state.selectedSkillGroupId;
    if (selectedSkillGroupId == null ||
        edit.skillGroupId != selectedSkillGroupId) {
      throw PlannerPreviewException(
        'Replacement target group "${edit.skillGroupId.value}" does not '
        'match the selected comparison skill group '
        '"${selectedSkillGroupId?.value ?? 'none'}".',
      );
    }
    final target = targetRevision ?? state.working;
    final group = target.snapshot.findSkillGroup(edit.skillGroupId);
    if (group == null) {
      throw PlannerPreviewException(
        'Skill group "${edit.skillGroupId.value}" is not available in '
        'revision "${target.id.value}".',
      );
    }
    final supportIndex = group.supports.indexWhere(
      (gem) => gem.id == edit.replacedSupportId,
    );
    if (supportIndex < 0) {
      throw PlannerPreviewException(
        'Support gem "${edit.replacedSupportId.value}" is not available in '
        'skill group "${edit.skillGroupId.value}".',
      );
    }
    if (edit.replacement.gemId == edit.replacedSupportId.value) {
      throw PlannerPreviewException(
        'Replacement support "${edit.replacement.displayName}" already '
        'matches the target support.',
      );
    }
    for (final support in group.supports) {
      if (support.id.value == edit.replacement.gemId ||
          (support.gemId != null && support.gemId == edit.replacement.gemId)) {
        throw PlannerPreviewException(
          'Replacement support "${edit.replacement.displayName}" is already '
          'present in skill group "${edit.skillGroupId.value}".',
        );
      }
    }

    final candidateXml = _replaceSupportInXml(
      target.input.xml,
      group.index,
      edit.replacedSupportId,
      edit.replacement,
    );
    final replacementGem = edit.replacement.toSnapshot();
    final newSupports = List<SkillGemSnapshot>.of(group.supports);
    newSupports[supportIndex] = replacementGem;
    final newGroup = SkillGroupSnapshot(
      id: group.id,
      index: group.index,
      displayLabel: group.displayLabel,
      activeSkill: group.activeSkill,
      supports: newSupports,
      enabled: group.enabled,
    );
    final newGroups = target.snapshot.skillGroups
        .map((candidate) => candidate.id == group.id ? newGroup : candidate)
        .toList();
    final candidateSnapshot = CharacterSnapshot(
      character: target.snapshot.character,
      slots: target.snapshot.slots,
      skillGroups: newGroups,
      passiveNodeIds: target.snapshot.passiveNodeIds,
      passiveTreeVersion: target.snapshot.passiveTreeVersion,
    );
    final candidateId =
        candidateRevisionId ??
        _defaultCandidateRevisionId(target.id, candidateXml);
    final candidateRevision = target.createCandidate(
      id: candidateId,
      input: BuildInput(format: BuildInputFormat.pob2Xml, xml: candidateXml),
      snapshot: candidateSnapshot,
    );

    final CalculatorRequest baselineRequest;
    final CalculatorRequest candidateRequest;
    try {
      baselineRequest = state.requestForRevision(
        revision: target,
        requestId: '$requestIdPrefix-baseline',
      );
      candidateRequest = state.requestForRevision(
        revision: candidateRevision,
        requestId: '$requestIdPrefix-candidate',
      );
    } on PlannerModelException catch (error) {
      throw PlannerPreviewException(error.message, cause: error);
    }

    final baselineReply = await engine.evaluate(baselineRequest);
    final candidateReply = await engine.evaluate(candidateRequest);
    try {
      baselineReply.validateFor(baselineRequest);
      candidateReply.validateFor(candidateRequest);
    } on CalculatorContractException catch (error) {
      throw PlannerPreviewException(
        'Calculator reply did not match the preview request.',
        cause: error,
      );
    }

    final metrics = <MetricKey, MetricDelta>{};
    final warnings = <PreviewWarning>[];
    for (final metric in calculatorRequiredMetrics) {
      final baseline = baselineReply.metrics[metric]!;
      final candidate = candidateReply.metrics[metric]!;
      final baselineMeasured =
          baseline.status == MetricStatus.measured && baseline.value != null;
      final candidateMeasured =
          candidate.status == MetricStatus.measured && candidate.value != null;
      final delta = baselineMeasured && candidateMeasured
          ? candidate.value! - baseline.value!
          : null;
      metrics[metric] = MetricDelta(
        metric: metric,
        baseline: baseline,
        candidate: candidate,
        delta: delta,
      );
      if (baseline.status == MetricStatus.missingInput) {
        warnings.add(
          PreviewWarning(
            code: PreviewWarningCode.baselineMetricMissingInput,
            metric: metric,
            message:
                'Baseline ${metric.wireName} is missingInput; no delta is '
                'reported.',
          ),
        );
      } else if (baseline.status == MetricStatus.unsupported) {
        warnings.add(
          PreviewWarning(
            code: PreviewWarningCode.baselineMetricUnsupported,
            metric: metric,
            message:
                'Baseline ${metric.wireName} is unsupported; no delta is '
                'reported.',
          ),
        );
      }
      if (candidate.status == MetricStatus.missingInput) {
        warnings.add(
          PreviewWarning(
            code: PreviewWarningCode.candidateMetricMissingInput,
            metric: metric,
            message:
                'Candidate ${metric.wireName} is missingInput; no delta is '
                'reported.',
          ),
        );
      } else if (candidate.status == MetricStatus.unsupported) {
        warnings.add(
          PreviewWarning(
            code: PreviewWarningCode.candidateMetricUnsupported,
            metric: metric,
            message:
                'Candidate ${metric.wireName} is unsupported; no delta is '
                'reported.',
          ),
        );
      }
    }

    return SupportReplacementPreview._reviewed(
      edit: edit,
      targetRevisionId: target.id,
      candidateRevision: candidateRevision,
      baselineRequest: baselineRequest,
      candidateRequest: candidateRequest,
      planInstanceToken: state.instanceToken,
      baselineReply: baselineReply,
      candidateReply: candidateReply,
      metrics: metrics,
      warnings: warnings,
    );
  }
}

String _replaceSupportInXml(
  String inputXml,
  int groupIndex,
  GemId replacedSupportId,
  SupportGemTemplate replacement,
) {
  final XmlDocument document;
  try {
    document = XmlDocument.parse(inputXml);
  } on XmlException catch (error) {
    throw PlannerPreviewException(
      'Could not parse the stored build XML: ${error.message}',
      cause: error,
    );
  }
  final root = document.rootElement;
  if (root.name.local != 'PathOfBuilding2') {
    throw PlannerPreviewException(
      'Stored build XML has unsupported root "${root.name.local}".',
    );
  }
  final skillsElement = _firstChild(root, 'Skills');
  if (skillsElement == null) {
    throw const PlannerPreviewException(
      'Stored build XML has no Skills section.',
    );
  }
  final skillSet = _selectActiveSet(
    skillsElement,
    idAttribute: 'activeSkillSet',
    childName: 'SkillSet',
  );
  if (skillSet == null) {
    throw const PlannerPreviewException(
      'Stored build XML has no active SkillSet.',
    );
  }
  final skills = _children(skillSet, 'Skill').toList();
  if (groupIndex < 1 || groupIndex > skills.length) {
    throw PlannerPreviewException(
      'Skill group index $groupIndex is not present in the stored XML.',
    );
  }
  final skillElement = skills[groupIndex - 1];
  final gems = _children(skillElement, 'Gem').toList();
  XmlElement? targetGem;
  for (final gem in gems) {
    if (classifyPob2GemRole(gem) != Pob2GemRole.support) {
      continue;
    }
    if (pob2GemIdentity(gem) == replacedSupportId.value) {
      targetGem = gem;
      break;
    }
  }
  if (targetGem == null) {
    throw PlannerPreviewException(
      'Support gem "${replacedSupportId.value}" was not found in stored '
      'skill group $groupIndex.',
    );
  }
  final replacementElement = targetGem.copy();
  replacementElement.setAttribute('gemId', replacement.gemId);
  replacementElement.setAttribute('nameSpec', replacement.displayName);
  replacementElement.setAttribute('skillId', replacement.skillId);
  replacementElement.setAttribute('level', '${replacement.level}');
  replacementElement.setAttribute('quality', '${replacement.quality}');
  replacementElement.setAttribute(
    'enabled',
    replacement.enabled ? 'true' : 'false',
  );
  if (replacement.variantId != null) {
    replacementElement.setAttribute('variantId', replacement.variantId!);
  } else {
    replacementElement.removeAttribute('variantId');
  }
  final childIndex = skillElement.children.indexOf(targetGem);
  if (childIndex < 0) {
    throw const PlannerPreviewException(
      'Could not locate the target support gem in the stored XML.',
    );
  }
  skillElement.children[childIndex] = replacementElement;
  return document.toXmlString();
}

XmlElement? _selectActiveSet(
  XmlElement parent, {
  required String idAttribute,
  required String childName,
}) {
  final children = _children(parent, childName).toList();
  final activeId = _nonEmptyAttribute(parent, idAttribute);
  if (activeId != null) {
    for (final child in children) {
      if (child.getAttribute('id') == activeId) {
        return child;
      }
    }
  }
  return children.isEmpty ? null : children.first;
}

RevisionId _defaultCandidateRevisionId(RevisionId targetId, String xml) {
  final digest = sha256.convert(utf8.encode(xml)).toString();
  return RevisionId('${targetId.value}-candidate-${digest.substring(0, 16)}');
}

XmlElement? _firstChild(XmlElement parent, String localName) {
  for (final child in parent.childElements) {
    if (child.name.local == localName) {
      return child;
    }
  }
  return null;
}

Iterable<XmlElement> _children(XmlElement parent, String localName) {
  return parent.childElements.where((child) => child.name.local == localName);
}

String? _nonEmptyAttribute(XmlElement element, String name) {
  final value = element.getAttribute(name)?.trim();
  if (value == null || value.isEmpty || value == 'nil') {
    return null;
  }
  return value;
}
