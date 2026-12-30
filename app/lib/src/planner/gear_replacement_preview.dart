import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:xml/xml.dart';

import '../calculator/calculator_contract.dart';
import 'planner_preview_contract.dart';
import 'planner_state.dart';
import 'support_replacement_preview.dart';

enum GearSlotCategory {
  weapon,
  helmet,
  bodyArmour,
  gloves,
  boots,
  amulet,
  ring,
  belt,
  charm,
  flask,
  unknown,
}

GearSlotCategory gearSlotCategoryForLabel(String label) {
  final normalized = label.trim().toLowerCase();
  if (normalized.startsWith('weapon ')) {
    return GearSlotCategory.weapon;
  }
  if (normalized == 'helmet') {
    return GearSlotCategory.helmet;
  }
  if (normalized == 'body armour') {
    return GearSlotCategory.bodyArmour;
  }
  if (normalized == 'gloves') {
    return GearSlotCategory.gloves;
  }
  if (normalized == 'boots') {
    return GearSlotCategory.boots;
  }
  if (normalized == 'amulet') {
    return GearSlotCategory.amulet;
  }
  if (normalized.startsWith('ring ')) {
    return GearSlotCategory.ring;
  }
  if (normalized == 'belt') {
    return GearSlotCategory.belt;
  }
  if (normalized.startsWith('charm ')) {
    return GearSlotCategory.charm;
  }
  if (normalized.startsWith('flask ')) {
    return GearSlotCategory.flask;
  }
  return GearSlotCategory.unknown;
}

String gearSlotCategoryLabel(GearSlotCategory category) {
  return switch (category) {
    GearSlotCategory.weapon => 'weapon',
    GearSlotCategory.helmet => 'helmet',
    GearSlotCategory.bodyArmour => 'body armour',
    GearSlotCategory.gloves => 'gloves',
    GearSlotCategory.boots => 'boots',
    GearSlotCategory.amulet => 'amulet',
    GearSlotCategory.ring => 'ring',
    GearSlotCategory.belt => 'belt',
    GearSlotCategory.charm => 'charm',
    GearSlotCategory.flask => 'flask',
    GearSlotCategory.unknown => 'unknown',
  };
}

final class ConcreteItemTemplate {
  ConcreteItemTemplate({
    required this.displayName,
    required this.baseType,
    required this.text,
    required this.category,
    this.sourceItemId,
  }) {
    if (displayName.trim().isEmpty) {
      throw const PlannerPreviewException(
        'item displayName must not be empty.',
      );
    }
    if (baseType.trim().isEmpty) {
      throw const PlannerPreviewException('item baseType must not be empty.');
    }
    if (text.trim().isEmpty) {
      throw const PlannerPreviewException('item text must not be empty.');
    }
    if (sourceItemId != null && sourceItemId!.trim().isEmpty) {
      throw const PlannerPreviewException(
        'item sourceItemId must not be empty when present.',
      );
    }
  }

  final String displayName;
  final String baseType;
  final String text;
  final GearSlotCategory category;
  final String? sourceItemId;

  factory ConcreteItemTemplate.fromEquipmentSlot(EquipmentSlot slot) {
    final itemId = slot.itemId;
    final itemName = slot.itemName;
    final itemText = slot.itemText;
    if (slot.itemUnavailable ||
        itemId == null ||
        itemName == null ||
        itemText == null) {
      throw PlannerPreviewException(
        'Slot "${slot.displayLabel}" does not contain a concrete item.',
      );
    }
    return ConcreteItemTemplate(
      displayName: itemName,
      baseType: _itemBaseType(itemText, itemName),
      text: itemText,
      category: gearSlotCategoryForLabel(slot.displayLabel),
      sourceItemId: itemId,
    );
  }
}

final class ReplaceGearEdit {
  const ReplaceGearEdit({required this.slotId, required this.replacement});

  final SlotId slotId;
  final ConcreteItemTemplate replacement;
}

final class GearReplacementPreview implements PlannerPreviewReview {
  GearReplacementPreview({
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

  GearReplacementPreview._reviewed({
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

  final ReplaceGearEdit edit;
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

extension GearReplacementPreviewService on PlannerPreviewService {
  Future<GearReplacementPreview> previewGearReplacement({
    required PlannerState state,
    required ReplaceGearEdit edit,
    required String requestIdPrefix,
    PlannerRevision? targetRevision,
    RevisionId? candidateRevisionId,
  }) async {
    if (requestIdPrefix.trim().isEmpty) {
      throw const PlannerPreviewException('requestIdPrefix must not be empty.');
    }
    final target = targetRevision ?? state.working;
    final slot = target.snapshot.findSlot(edit.slotId);
    if (slot == null) {
      throw PlannerPreviewException(
        'Slot "${edit.slotId.value}" is not available in revision '
        '"${target.id.value}".',
      );
    }
    final targetCategory = gearSlotCategoryForLabel(slot.displayLabel);
    if (targetCategory == GearSlotCategory.unknown) {
      throw PlannerPreviewException(
        'Slot "${slot.displayLabel}" is not a supported concrete equipment '
        'slot.',
      );
    }
    final replacement = edit.replacement;
    if (replacement.category == GearSlotCategory.unknown) {
      throw PlannerPreviewException(
        'Replacement item "${replacement.displayName}" has no recognized '
        'equipment slot category.',
      );
    }
    if (replacement.category != targetCategory) {
      throw PlannerPreviewException(
        'Item "${replacement.displayName}" is a '
        '${gearSlotCategoryLabel(replacement.category)} item and cannot be '
        'assigned to slot "${slot.displayLabel}" '
        '(${gearSlotCategoryLabel(targetCategory)} slot).',
      );
    }
    if (slot.itemId != null &&
        replacement.sourceItemId != null &&
        slot.itemId == replacement.sourceItemId) {
      throw PlannerPreviewException(
        'Item "${replacement.displayName}" is already equipped in slot '
        '"${slot.displayLabel}".',
      );
    }

    final xmlEdit = _replaceGearInXml(target.input.xml, slot, replacement);
    final newSlot = EquipmentSlot(
      id: slot.id,
      displayLabel: slot.displayLabel,
      itemId: xmlEdit.itemId,
      itemName: replacement.displayName,
      itemText: replacement.text,
      itemUnavailable: false,
    );
    final newSlots = target.snapshot.slots
        .map((candidate) => candidate.id == slot.id ? newSlot : candidate)
        .toList();
    final candidateSnapshot = CharacterSnapshot(
      character: target.snapshot.character,
      slots: newSlots,
      skillGroups: target.snapshot.skillGroups,
      passiveNodeIds: target.snapshot.passiveNodeIds,
      passiveTreeVersion: target.snapshot.passiveTreeVersion,
    );
    final candidateId =
        candidateRevisionId ??
        _defaultGearCandidateRevisionId(target.id, xmlEdit.xml);
    final candidateRevision = target.createCandidate(
      id: candidateId,
      input: BuildInput(format: BuildInputFormat.pob2Xml, xml: xmlEdit.xml),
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

    return GearReplacementPreview._reviewed(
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

({String xml, String itemId}) _replaceGearInXml(
  String inputXml,
  EquipmentSlot targetSlot,
  ConcreteItemTemplate replacement,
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
  final itemsElement = _firstItemChild(root, 'Items');
  if (itemsElement == null) {
    throw const PlannerPreviewException(
      'Stored build XML has no Items section.',
    );
  }
  final itemSets = _itemChildren(itemsElement, 'ItemSet').toList();
  final activeSetId = _nonEmptyItemAttribute(itemsElement, 'activeItemSet');
  XmlElement? activeSet;
  if (activeSetId != null) {
    for (final candidate in itemSets) {
      if (candidate.getAttribute('id') == activeSetId) {
        activeSet = candidate;
        break;
      }
    }
  }
  activeSet ??= itemSets.isEmpty ? null : itemSets.first;
  if (activeSet == null) {
    throw const PlannerPreviewException(
      'Stored build XML has no active ItemSet.',
    );
  }
  final slotElements = _itemChildren(activeSet, 'Slot').toList();
  final slotIndex = _slotIndex(targetSlot.id);
  XmlElement? slotElement;
  if (slotIndex != null && slotIndex >= 0 && slotIndex < slotElements.length) {
    final candidate = slotElements[slotIndex];
    if (_nonEmptyItemAttribute(candidate, 'name') == targetSlot.displayLabel) {
      slotElement = candidate;
    }
  }
  if (slotElement == null) {
    for (final candidate in slotElements) {
      if (_nonEmptyItemAttribute(candidate, 'name') ==
          targetSlot.displayLabel) {
        slotElement = candidate;
        break;
      }
    }
  }
  if (slotElement == null) {
    throw PlannerPreviewException(
      'Slot "${targetSlot.displayLabel}" was not found in the stored build '
      'XML.',
    );
  }

  final itemElements = _itemChildren(itemsElement, 'Item').toList();
  final usedIds = <String>{
    for (final item in itemElements)
      if (_nonEmptyItemAttribute(item, 'id') != null)
        _nonEmptyItemAttribute(item, 'id')!,
  };
  var highestId = 0;
  for (final id in usedIds) {
    final parsed = int.tryParse(id);
    if (parsed != null && parsed > highestId) {
      highestId = parsed;
    }
  }
  var newItemId = '${highestId + 1}';
  while (usedIds.contains(newItemId)) {
    highestId += 1;
    newItemId = '${highestId + 1}';
  }

  XmlElement? newItemElement;
  final sourceItemId = replacement.sourceItemId;
  if (sourceItemId != null) {
    for (final item in itemElements) {
      if (_nonEmptyItemAttribute(item, 'id') == sourceItemId) {
        newItemElement = item.copy();
        newItemElement.setAttribute('id', newItemId);
        newItemElement.children.removeWhere(
          (child) => child is XmlText || child is XmlCDATA,
        );
        newItemElement.children.insert(0, XmlText('${replacement.text}\n'));
        break;
      }
    }
  }
  newItemElement ??= XmlElement(
    XmlName('Item'),
    <XmlAttribute>[XmlAttribute(XmlName('id'), newItemId)],
    <XmlNode>[XmlText('${replacement.text}\n')],
  );
  final firstItemSet = itemsElement.children
      .whereType<XmlElement>()
      .where((element) => element.name.local == 'ItemSet')
      .firstOrNull;
  if (firstItemSet != null) {
    final index = itemsElement.children.indexOf(firstItemSet);
    itemsElement.children.insert(index, newItemElement);
  } else {
    itemsElement.children.add(newItemElement);
  }
  slotElement.setAttribute('itemId', newItemId);
  return (xml: document.toXmlString(), itemId: newItemId);
}

int? _slotIndex(SlotId id) {
  if (!id.value.startsWith('slot-')) {
    return null;
  }
  final parsed = int.tryParse(id.value.substring('slot-'.length));
  if (parsed == null || parsed < 1) {
    return null;
  }
  return parsed - 1;
}

String _itemBaseType(String itemText, String fallback) {
  final lines = itemText
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();
  if (lines.length >= 3 && !lines[2].contains(':')) {
    return lines[2];
  }
  return fallback;
}

XmlElement? _firstItemChild(XmlElement parent, String localName) {
  for (final child in parent.childElements) {
    if (child.name.local == localName) {
      return child;
    }
  }
  return null;
}

Iterable<XmlElement> _itemChildren(XmlElement parent, String localName) {
  return parent.childElements.where((child) => child.name.local == localName);
}

String? _nonEmptyItemAttribute(XmlElement element, String name) {
  final value = element.getAttribute(name)?.trim();
  if (value == null || value.isEmpty || value == 'nil') {
    return null;
  }
  return value;
}

RevisionId _defaultGearCandidateRevisionId(RevisionId targetId, String xml) {
  final digest = sha256.convert(utf8.encode(xml)).toString();
  return RevisionId('${targetId.value}-candidate-${digest.substring(0, 16)}');
}
