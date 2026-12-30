import 'dart:io';

import 'package:xml/xml.dart';

import '../calculator/calculator_contract.dart';
import 'pob2_gem_role.dart';
import 'planner_state.dart';

class Pob2ImportException implements Exception {
  const Pob2ImportException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => 'Pob2ImportException: $message';
}

final class Pob2ImportResult {
  const Pob2ImportResult({
    required this.reference,
    required this.selectedSkillGroupId,
  });

  final ImportedReference reference;
  final SkillGroupId? selectedSkillGroupId;

  CharacterSnapshot get snapshot => reference.revision.snapshot;
  SourceCoverage get sourceCoverage => reference.sourceCoverage;
  SourceProvenance get provenance => reference.provenance;
}

final class Pob2XmlImporter {
  const Pob2XmlImporter();

  Pob2ImportResult importFile(
    String path, {
    String? sourceIdentifier,
    DateTime? importedAt,
    RevisionId? revisionId,
  }) {
    final String xml;
    try {
      xml = File(path).readAsStringSync();
    } on FileSystemException catch (error) {
      throw Pob2ImportException(
        'Could not read PoB2 file "$path".',
        cause: error,
      );
    } on FormatException catch (error) {
      throw Pob2ImportException(
        'PoB2 file "$path" is not valid UTF-8 text.',
        cause: error,
      );
    }
    return importXml(
      xml,
      sourceName: _baseName(path),
      sourceIdentifier: sourceIdentifier,
      importedAt: importedAt,
      revisionId: revisionId,
    );
  }

  Pob2ImportResult importXml(
    String xml, {
    required String sourceName,
    String? sourceIdentifier,
    DateTime? importedAt,
    RevisionId? revisionId,
  }) {
    if (sourceName.trim().isEmpty) {
      throw const Pob2ImportException('sourceName must not be empty.');
    }
    if (xml.trim().isEmpty) {
      throw const Pob2ImportException('PoB2 XML is empty.');
    }

    final XmlElement root;
    try {
      root = XmlDocument.parse(xml).rootElement;
    } on XmlException catch (error) {
      throw Pob2ImportException(
        'Malformed PoB2 XML: ${error.message}',
        cause: error,
      );
    }
    if (root.name.local != 'PathOfBuilding2') {
      throw Pob2ImportException(
        'Unsupported XML root "${root.name.local}"; expected PathOfBuilding2.',
      );
    }

    final buildElement = _firstChild(root, 'Build');
    if (buildElement == null) {
      throw const Pob2ImportException('PoB2 XML is missing a Build section.');
    }

    final characterResult = _parseCharacter(buildElement);
    final gearResult = _parseGear(root);
    final skillsResult = _parseSkills(root);
    final passivesResult = _parsePassives(root);
    final configurationCoverage = _parseConfigurationCoverage(root);
    final coverage = SourceCoverage({
      SourceSection.character: characterResult.coverage,
      SourceSection.gear: gearResult.coverage,
      SourceSection.skills: skillsResult.coverage,
      SourceSection.passives: passivesResult.coverage,
      SourceSection.configuration: configurationCoverage,
    });
    final snapshot = CharacterSnapshot(
      character: characterResult.details,
      slots: gearResult.slots,
      skillGroups: skillsResult.groups,
      passiveNodeIds: passivesResult.nodeIds,
      passiveTreeVersion: passivesResult.treeVersion,
    );
    final revision = PlannerRevision(
      id: revisionId ?? RevisionId('reference-1'),
      input: BuildInput(format: BuildInputFormat.pob2Xml, xml: xml),
      snapshot: snapshot,
    );
    final provenance = SourceProvenance(
      sourceType: PlannerSourceType.pob2Xml,
      sourceName: sourceName,
      sourceIdentifier: sourceIdentifier,
      formatVersion: characterResult.formatVersion,
      importStatus: coverage.isComplete
          ? SourceImportStatus.complete
          : SourceImportStatus.partial,
      coverage: coverage,
      importedAt: importedAt ?? DateTime.now().toUtc(),
    );
    return Pob2ImportResult(
      reference: ImportedReference(revision: revision, provenance: provenance),
      selectedSkillGroupId: characterResult.selectedSkillGroupId,
    );
  }
}

final class _CharacterResult {
  const _CharacterResult({
    required this.details,
    required this.coverage,
    required this.formatVersion,
    required this.selectedSkillGroupId,
  });

  final CharacterDetails details;
  final CoverageStatus coverage;
  final String formatVersion;
  final SkillGroupId? selectedSkillGroupId;
}

final class _GearResult {
  const _GearResult({required this.slots, required this.coverage});

  final List<EquipmentSlot> slots;
  final CoverageStatus coverage;
}

final class _SkillsResult {
  const _SkillsResult({required this.groups, required this.coverage});

  final List<SkillGroupSnapshot> groups;
  final CoverageStatus coverage;
}

final class _PassivesResult {
  const _PassivesResult({
    required this.nodeIds,
    required this.treeVersion,
    required this.coverage,
  });

  final List<int> nodeIds;
  final String? treeVersion;
  final CoverageStatus coverage;
}

final class _ItemRecord {
  const _ItemRecord({required this.name, required this.text});

  final String? name;
  final String text;
}

_CharacterResult _parseCharacter(XmlElement buildElement) {
  var partial = false;
  final rawLevel = buildElement.getAttribute('level');
  var level = _parseOptionalInt(rawLevel);
  if (rawLevel != null && rawLevel.trim().isNotEmpty && level == null) {
    partial = true;
  }
  if (level != null && level < 1) {
    level = null;
    partial = true;
  }
  final className = _nonEmptyAttribute(buildElement, 'className');
  final ascendancyName = _nonEmptyAttribute(buildElement, 'ascendClassName');
  final targetVersion = _nonEmptyAttribute(buildElement, 'targetVersion');
  if (targetVersion == null) {
    partial = true;
  }

  SkillGroupId? selectedSkillGroupId;
  final rawMainGroup = buildElement.getAttribute('mainSocketGroup');
  if (rawMainGroup != null && rawMainGroup.trim().isNotEmpty) {
    final mainGroup = int.tryParse(rawMainGroup.trim());
    if (mainGroup == null || mainGroup < 1) {
      partial = true;
    } else {
      selectedSkillGroupId = SkillGroupId('skill-group-$mainGroup');
    }
  }

  final hasMappedField =
      level != null ||
      className != null ||
      ascendancyName != null ||
      targetVersion != null ||
      selectedSkillGroupId != null;
  return _CharacterResult(
    details: CharacterDetails(
      level: level,
      className: className,
      ascendancyName: ascendancyName,
      targetVersion: targetVersion,
    ),
    coverage: !hasMappedField
        ? CoverageStatus.partial
        : partial
        ? CoverageStatus.partial
        : CoverageStatus.available,
    formatVersion: targetVersion ?? 'unknown',
    selectedSkillGroupId: selectedSkillGroupId,
  );
}

_GearResult _parseGear(XmlElement root) {
  final itemsElement = _firstChild(root, 'Items');
  if (itemsElement == null) {
    return const _GearResult(
      slots: <EquipmentSlot>[],
      coverage: CoverageStatus.unavailable,
    );
  }

  var partial = false;
  final items = <String, _ItemRecord>{};
  for (final itemElement in _children(itemsElement, 'Item')) {
    final id = _nonEmptyAttribute(itemElement, 'id');
    if (id == null) {
      partial = true;
      continue;
    }
    final text = _normalizeItemText(itemElement.innerText);
    items[id] = _ItemRecord(name: _itemName(text), text: text);
  }

  final itemSets = _children(itemsElement, 'ItemSet').toList();
  final activeSetId = _nonEmptyAttribute(itemsElement, 'activeItemSet');
  XmlElement? activeSet;
  if (activeSetId != null) {
    for (final candidate in itemSets) {
      if (candidate.getAttribute('id') == activeSetId) {
        activeSet = candidate;
        break;
      }
    }
    if (activeSet == null) {
      partial = true;
    }
  }
  activeSet ??= itemSets.isEmpty ? null : itemSets.first;
  if (activeSet == null) {
    return const _GearResult(
      slots: <EquipmentSlot>[],
      coverage: CoverageStatus.partial,
    );
  }

  final slots = <EquipmentSlot>[];
  var slotIndex = 0;
  for (final slotElement in _children(activeSet, 'Slot')) {
    slotIndex += 1;
    final label = _nonEmptyAttribute(slotElement, 'name');
    if (label == null) {
      partial = true;
      continue;
    }
    final rawItemId = slotElement.getAttribute('itemId')?.trim();
    final String? itemId;
    var itemUnavailable = false;
    _ItemRecord? item;
    if (rawItemId == null || rawItemId.isEmpty) {
      itemId = null;
      itemUnavailable = true;
      partial = true;
    } else if (rawItemId == '0') {
      itemId = null;
    } else {
      itemId = rawItemId;
      item = items[itemId];
      if (item == null || item.name == null || item.text.trim().isEmpty) {
        partial = true;
        itemUnavailable = true;
      }
    }
    slots.add(
      EquipmentSlot(
        id: SlotId('slot-$slotIndex'),
        displayLabel: label,
        itemId: itemId,
        itemName: itemUnavailable ? null : item?.name,
        itemText: itemUnavailable ? null : item?.text,
        itemUnavailable: itemUnavailable,
      ),
    );
  }

  return _GearResult(
    slots: slots,
    coverage: partial ? CoverageStatus.partial : CoverageStatus.available,
  );
}

_SkillsResult _parseSkills(XmlElement root) {
  final skillsElement = _firstChild(root, 'Skills');
  if (skillsElement == null) {
    return const _SkillsResult(
      groups: <SkillGroupSnapshot>[],
      coverage: CoverageStatus.unavailable,
    );
  }

  var partial = false;
  final skillSets = _children(skillsElement, 'SkillSet').toList();
  final activeSetId = _nonEmptyAttribute(skillsElement, 'activeSkillSet');
  XmlElement? activeSet;
  if (activeSetId != null) {
    for (final candidate in skillSets) {
      if (candidate.getAttribute('id') == activeSetId) {
        activeSet = candidate;
        break;
      }
    }
    if (activeSet == null) {
      partial = true;
    }
  }
  activeSet ??= skillSets.isEmpty ? null : skillSets.first;
  if (activeSet == null) {
    return const _SkillsResult(
      groups: <SkillGroupSnapshot>[],
      coverage: CoverageStatus.partial,
    );
  }

  final groups = <SkillGroupSnapshot>[];
  var groupIndex = 0;
  for (final skillElement in _children(activeSet, 'Skill')) {
    groupIndex += 1;
    final gemElements = _children(skillElement, 'Gem').toList();
    if (gemElements.isEmpty) {
      partial = true;
      continue;
    }
    final activeElements = <XmlElement>[];
    final supportElements = <XmlElement>[];
    var hasUnknownRole = false;
    for (final gemElement in gemElements) {
      switch (classifyPob2GemRole(gemElement)) {
        case Pob2GemRole.active:
          activeElements.add(gemElement);
          break;
        case Pob2GemRole.support:
          supportElements.add(gemElement);
          break;
        case Pob2GemRole.unknown:
          hasUnknownRole = true;
          break;
      }
    }
    if (hasUnknownRole) {
      partial = true;
    }
    if (activeElements.length != 1) {
      partial = true;
      continue;
    }
    final skillLabel = _nonEmptyAttribute(skillElement, 'label');
    final activeMapping = _mapGem(
      activeElements.single,
      kind: GemKind.activeSkill,
      fallbackName: skillLabel,
    );
    if (activeMapping == null) {
      partial = true;
      continue;
    }
    if (activeMapping.usedFallbackIdentity) {
      partial = true;
    }
    final supports = <SkillGemSnapshot>[];
    for (final supportElement in supportElements) {
      final supportMapping = _mapGem(
        supportElement,
        kind: GemKind.support,
        fallbackName: null,
      );
      if (supportMapping == null) {
        partial = true;
        continue;
      }
      if (supportMapping.usedFallbackIdentity) {
        partial = true;
      }
      supports.add(supportMapping.gem);
    }
    groups.add(
      SkillGroupSnapshot(
        id: SkillGroupId('skill-group-$groupIndex'),
        index: groupIndex,
        displayLabel: skillLabel ?? activeMapping.gem.displayName,
        activeSkill: activeMapping.gem,
        supports: supports,
        enabled: _parseBool(
          skillElement.getAttribute('enabled'),
          fallback: true,
        ),
      ),
    );
  }

  return _SkillsResult(
    groups: groups,
    coverage: partial ? CoverageStatus.partial : CoverageStatus.available,
  );
}

final class _GemMapping {
  const _GemMapping({required this.gem, required this.usedFallbackIdentity});

  final SkillGemSnapshot gem;
  final bool usedFallbackIdentity;
}

_GemMapping? _mapGem(
  XmlElement gemElement, {
  required GemKind kind,
  required String? fallbackName,
}) {
  final gemId = _nonEmptyAttribute(gemElement, 'gemId');
  final skillId = _nonEmptyAttribute(gemElement, 'skillId');
  final rawLevel = gemElement.getAttribute('level');
  final rawQuality = gemElement.getAttribute('quality');
  final level = _parseOptionalInt(rawLevel);
  final quality = _parseOptionalInt(rawQuality);
  final nameSpec = _nonEmptyAttribute(gemElement, 'nameSpec');
  final displayName = nameSpec ?? fallbackName ?? skillId ?? gemId;
  if (displayName == null) {
    return null;
  }
  final identity = pob2GemIdentity(gemElement);
  final id = GemId(identity ?? 'gem-$displayName');
  return _GemMapping(
    gem: SkillGemSnapshot(
      id: id,
      displayName: displayName,
      kind: kind,
      level: level != null && level >= 1 ? level : null,
      quality: quality != null && quality >= 0 ? quality : null,
      variantId: _nonEmptyAttribute(gemElement, 'variantId'),
      gemId: gemId,
      skillId: skillId,
      enabled: _parseBool(gemElement.getAttribute('enabled'), fallback: true),
    ),
    usedFallbackIdentity: identity == null,
  );
}

_PassivesResult _parsePassives(XmlElement root) {
  final treeElement = _firstChild(root, 'Tree');
  if (treeElement == null) {
    return const _PassivesResult(
      nodeIds: <int>[],
      treeVersion: null,
      coverage: CoverageStatus.unavailable,
    );
  }
  final specs = _children(treeElement, 'Spec').toList();
  if (specs.isEmpty) {
    return const _PassivesResult(
      nodeIds: <int>[],
      treeVersion: null,
      coverage: CoverageStatus.partial,
    );
  }
  var partial = false;
  final activeSpec = _nonEmptyAttribute(treeElement, 'activeSpec');
  XmlElement? spec;
  if (activeSpec != null) {
    final index = int.tryParse(activeSpec);
    if (index != null && index >= 1 && index <= specs.length) {
      spec = specs[index - 1];
    } else {
      partial = true;
    }
  }
  spec ??= specs.first;

  final treeVersion = _nonEmptyAttribute(spec, 'treeVersion');
  if (treeVersion == null) {
    partial = true;
  }
  final nodeIds = <int>[];
  final nodesAttribute = spec.getAttribute('nodes');
  if (nodesAttribute == null) {
    partial = true;
  } else if (nodesAttribute.trim().isNotEmpty) {
    for (final token in nodesAttribute.split(',')) {
      final trimmed = token.trim();
      if (trimmed.isEmpty) {
        continue;
      }
      final nodeId = int.tryParse(trimmed);
      if (nodeId == null || nodeId < 0) {
        partial = true;
      } else {
        nodeIds.add(nodeId);
      }
    }
  }

  return _PassivesResult(
    nodeIds: nodeIds,
    treeVersion: treeVersion,
    coverage: partial ? CoverageStatus.partial : CoverageStatus.available,
  );
}

CoverageStatus _parseConfigurationCoverage(XmlElement root) {
  final configElement = _firstChild(root, 'Config');
  if (configElement == null) {
    return CoverageStatus.unavailable;
  }
  final hasConfigSet = _children(configElement, 'ConfigSet').isNotEmpty;
  return hasConfigSet ? CoverageStatus.available : CoverageStatus.partial;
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

int? _parseOptionalInt(String? value) {
  if (value == null) {
    return null;
  }
  final trimmed = value.trim();
  if (trimmed.isEmpty || trimmed == 'nil') {
    return null;
  }
  return int.tryParse(trimmed);
}

bool _parseBool(String? value, {required bool fallback}) {
  if (value == null) {
    return fallback;
  }
  final normalized = value.trim().toLowerCase();
  if (normalized == 'true') {
    return true;
  }
  if (normalized == 'false') {
    return false;
  }
  return fallback;
}

String _normalizeItemText(String rawText) {
  final lines = rawText
      .split(RegExp(r'\r?\n'))
      .map((line) => line.trim())
      .toList();
  while (lines.isNotEmpty && lines.first.isEmpty) {
    lines.removeAt(0);
  }
  while (lines.isNotEmpty && lines.last.isEmpty) {
    lines.removeLast();
  }
  return lines.join('\n');
}

String? _itemName(String itemText) {
  if (itemText.isEmpty) {
    return null;
  }
  final lines = itemText.split('\n');
  if (lines.length > 1 && lines.first.startsWith('Rarity:')) {
    final name = lines[1].trim();
    return name.isEmpty ? null : name;
  }
  final name = lines.first.trim();
  return name.isEmpty ? null : name;
}

String _baseName(String path) {
  final normalized = path.replaceAll('\\', '/');
  final index = normalized.lastIndexOf('/');
  return index < 0 ? path : normalized.substring(index + 1);
}
