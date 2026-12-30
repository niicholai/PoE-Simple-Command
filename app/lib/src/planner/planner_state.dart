import '../calculator/calculator_contract.dart';

class PlannerModelException implements Exception {
  const PlannerModelException(this.message);

  final String message;

  @override
  String toString() => 'PlannerModelException: $message';
}

String _requireIdentifier(String value, String name) {
  if (value.trim().isEmpty) {
    throw PlannerModelException('$name must be a non-empty identifier.');
  }
  return value;
}

final class RevisionId {
  RevisionId(this.value) {
    _requireIdentifier(value, 'RevisionId');
  }

  final String value;

  @override
  bool operator ==(Object other) => other is RevisionId && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}

final class SkillGroupId {
  SkillGroupId(this.value) {
    _requireIdentifier(value, 'SkillGroupId');
  }

  final String value;

  @override
  bool operator ==(Object other) =>
      other is SkillGroupId && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}

final class GemId {
  GemId(this.value) {
    _requireIdentifier(value, 'GemId');
  }

  final String value;

  @override
  bool operator ==(Object other) => other is GemId && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}

final class SlotId {
  SlotId(this.value) {
    _requireIdentifier(value, 'SlotId');
  }

  final String value;

  @override
  bool operator ==(Object other) => other is SlotId && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}

enum PlannerSourceType { pob2Xml }

enum SourceImportStatus { complete, partial }

enum SourceSection { character, gear, skills, passives, configuration }

enum CoverageStatus { available, partial, unavailable }

final class SourceCoverage {
  SourceCoverage(Map<SourceSection, CoverageStatus> sections)
    : sections = Map<SourceSection, CoverageStatus>.unmodifiable(sections);

  final Map<SourceSection, CoverageStatus> sections;

  CoverageStatus statusOf(SourceSection section) {
    return sections[section] ?? CoverageStatus.unavailable;
  }

  bool get isComplete {
    return SourceSection.values.every(
      (section) => statusOf(section) == CoverageStatus.available,
    );
  }
}

final class SourceProvenance {
  SourceProvenance({
    required this.sourceType,
    required this.sourceName,
    required this.formatVersion,
    required this.importStatus,
    required this.coverage,
    this.sourceIdentifier,
    this.importedAt,
  }) {
    if (sourceName.trim().isEmpty) {
      throw const PlannerModelException('sourceName must not be empty.');
    }
    if (formatVersion.trim().isEmpty) {
      throw const PlannerModelException('formatVersion must not be empty.');
    }
    if (sourceIdentifier != null && sourceIdentifier!.trim().isEmpty) {
      throw const PlannerModelException(
        'sourceIdentifier must not be empty when present.',
      );
    }
  }

  final PlannerSourceType sourceType;
  final String sourceName;
  final String? sourceIdentifier;
  final String formatVersion;
  final SourceImportStatus importStatus;
  final SourceCoverage coverage;
  final DateTime? importedAt;
}

enum GemKind { activeSkill, support }

final class SkillGemSnapshot {
  SkillGemSnapshot({
    required this.id,
    required this.displayName,
    required this.kind,
    this.level,
    this.quality,
    this.variantId,
    this.gemId,
    this.skillId,
    this.enabled = true,
  }) {
    if (displayName.trim().isEmpty) {
      throw const PlannerModelException('gem displayName must not be empty.');
    }
    if (level != null && level! < 1) {
      throw const PlannerModelException('gem level must be positive.');
    }
    if (quality != null && quality! < 0) {
      throw const PlannerModelException('gem quality must not be negative.');
    }
    if (gemId != null && gemId!.trim().isEmpty) {
      throw const PlannerModelException(
        'gem gemId must not be empty when present.',
      );
    }
    if (skillId != null && skillId!.trim().isEmpty) {
      throw const PlannerModelException(
        'gem skillId must not be empty when present.',
      );
    }
  }

  final GemId id;
  final String displayName;
  final GemKind kind;
  final int? level;
  final int? quality;
  final String? variantId;
  final String? gemId;
  final String? skillId;
  final bool enabled;
}

final class SkillGroupSnapshot {
  SkillGroupSnapshot({
    required this.id,
    required this.index,
    required this.displayLabel,
    required this.activeSkill,
    List<SkillGemSnapshot> supports = const <SkillGemSnapshot>[],
    this.enabled = true,
  }) : supports = List<SkillGemSnapshot>.unmodifiable(supports) {
    if (index < 1) {
      throw const PlannerModelException(
        'skill group index must be at least 1.',
      );
    }
    if (activeSkill.kind != GemKind.activeSkill) {
      throw const PlannerModelException(
        'activeSkill must be an active skill gem.',
      );
    }
    if (this.supports.any((gem) => gem.kind != GemKind.support)) {
      throw const PlannerModelException(
        'supports must contain only support gems.',
      );
    }
  }

  final SkillGroupId id;
  final int index;
  final String displayLabel;
  final SkillGemSnapshot activeSkill;
  final List<SkillGemSnapshot> supports;
  final bool enabled;
}

final class EquipmentSlot {
  EquipmentSlot({
    required this.id,
    required this.displayLabel,
    this.itemId,
    this.itemName,
    this.itemText,
    this.itemUnavailable = false,
  }) {
    if (displayLabel.trim().isEmpty) {
      throw const PlannerModelException('slot displayLabel must not be empty.');
    }
    if (itemId != null && itemId!.trim().isEmpty) {
      throw const PlannerModelException(
        'slot itemId must not be empty when present.',
      );
    }
    if (itemName != null && itemName!.trim().isEmpty) {
      throw const PlannerModelException(
        'slot itemName must not be empty when present.',
      );
    }
  }

  final SlotId id;
  final String displayLabel;
  final String? itemId;
  final String? itemName;
  final String? itemText;
  final bool itemUnavailable;
}

final class CharacterDetails {
  CharacterDetails({
    this.level,
    this.className,
    this.ascendancyName,
    this.targetVersion,
  }) {
    if (level != null && level! < 1) {
      throw const PlannerModelException('character level must be positive.');
    }
    if (className != null && className!.trim().isEmpty) {
      throw const PlannerModelException(
        'className must not be empty when present.',
      );
    }
    if (ascendancyName != null && ascendancyName!.trim().isEmpty) {
      throw const PlannerModelException(
        'ascendancyName must not be empty when present.',
      );
    }
    if (targetVersion != null && targetVersion!.trim().isEmpty) {
      throw const PlannerModelException(
        'targetVersion must not be empty when present.',
      );
    }
  }

  final int? level;
  final String? className;
  final String? ascendancyName;
  final String? targetVersion;
}

final class CharacterSnapshot {
  CharacterSnapshot({
    this.character,
    List<EquipmentSlot> slots = const <EquipmentSlot>[],
    List<SkillGroupSnapshot> skillGroups = const <SkillGroupSnapshot>[],
    List<int> passiveNodeIds = const <int>[],
    this.passiveTreeVersion,
  }) : slots = List<EquipmentSlot>.unmodifiable(slots),
       skillGroups = List<SkillGroupSnapshot>.unmodifiable(skillGroups),
       passiveNodeIds = List<int>.unmodifiable(passiveNodeIds) {
    _ensureUniqueIds(this.slots.map((slot) => slot.id), 'slot');
    _ensureUniqueIds(this.skillGroups.map((group) => group.id), 'skill group');
    final indices = this.skillGroups.map((group) => group.index).toSet();
    if (indices.length != this.skillGroups.length) {
      throw const PlannerModelException(
        'skill group indices must be unique within a snapshot.',
      );
    }
    if (passiveTreeVersion != null && passiveTreeVersion!.trim().isEmpty) {
      throw const PlannerModelException(
        'passiveTreeVersion must not be empty when present.',
      );
    }
    if (this.passiveNodeIds.any((node) => node < 0)) {
      throw const PlannerModelException(
        'passive node ids must not be negative.',
      );
    }
  }

  final CharacterDetails? character;
  final List<EquipmentSlot> slots;
  final List<SkillGroupSnapshot> skillGroups;
  final List<int> passiveNodeIds;
  final String? passiveTreeVersion;

  EquipmentSlot? findSlot(SlotId id) {
    for (final slot in slots) {
      if (slot.id == id) {
        return slot;
      }
    }
    return null;
  }

  SkillGroupSnapshot? findSkillGroup(SkillGroupId id) {
    for (final group in skillGroups) {
      if (group.id == id) {
        return group;
      }
    }
    return null;
  }
}

void _ensureUniqueIds<T>(Iterable<T> ids, String name) {
  final seen = <T>{};
  for (final id in ids) {
    if (!seen.add(id)) {
      throw PlannerModelException('duplicate $name id: $id');
    }
  }
}

final class PlannerRevision {
  PlannerRevision({
    required this.id,
    required this.input,
    required this.snapshot,
    this.parentId,
  }) {
    if (parentId == id) {
      throw const PlannerModelException('a revision cannot be its own parent.');
    }
  }

  final RevisionId id;
  final BuildInput input;
  final CharacterSnapshot snapshot;
  final RevisionId? parentId;

  PlannerRevision createCandidate({
    required RevisionId id,
    BuildInput? input,
    CharacterSnapshot? snapshot,
  }) {
    return PlannerRevision(
      id: id,
      input: input ?? this.input,
      snapshot: snapshot ?? this.snapshot,
      parentId: this.id,
    );
  }
}

final class ImportedReference {
  ImportedReference({required this.revision, required this.provenance}) {
    if (revision.parentId != null) {
      throw const PlannerModelException(
        'the imported reference revision must be a root revision.',
      );
    }
  }

  final PlannerRevision revision;
  final SourceProvenance provenance;

  SourceCoverage get sourceCoverage => provenance.coverage;
}

final class PlannerState {
  PlannerState({
    required this.reference,
    required this.working,
    this.selectedSkillGroupId,
    required this.scenario,
    required this.engine,
    required this.gameData,
    Object? instanceToken,
  }) : instanceToken = instanceToken ?? Object() {
    if (reference.revision.id == working.id) {
      throw const PlannerModelException(
        'working revision id must differ from the reference revision id.',
      );
    }
  }

  factory PlannerState.fromReference({
    required ImportedReference reference,
    required RevisionId workingId,
    SkillGroupId? selectedSkillGroupId,
    required Scenario scenario,
    required EngineVersion engine,
    required GameDataVersion gameData,
  }) {
    final working = PlannerRevision(
      id: workingId,
      input: reference.revision.input,
      snapshot: reference.revision.snapshot,
      parentId: reference.revision.id,
    );
    return PlannerState(
      reference: reference,
      working: working,
      selectedSkillGroupId: selectedSkillGroupId,
      scenario: scenario,
      engine: engine,
      gameData: gameData,
    );
  }

  final ImportedReference reference;
  final PlannerRevision working;
  final SkillGroupId? selectedSkillGroupId;
  final Scenario scenario;
  final EngineVersion engine;
  final GameDataVersion gameData;
  final Object instanceToken;

  SourceCoverage get sourceCoverage => reference.sourceCoverage;

  PlannerState withWorkingRevision(PlannerRevision revision) {
    return PlannerState(
      reference: reference,
      working: revision,
      selectedSkillGroupId: selectedSkillGroupId,
      scenario: scenario,
      engine: engine,
      gameData: gameData,
      instanceToken: instanceToken,
    );
  }

  CalculatorRequest requestForRevision({
    required PlannerRevision revision,
    required String requestId,
    String? buildRevision,
  }) {
    final selectedGroupId = selectedSkillGroupId;
    if (selectedGroupId == null) {
      throw const PlannerModelException(
        'No comparison skill group is selected.',
      );
    }
    final group = revision.snapshot.findSkillGroup(selectedGroupId);
    if (group == null) {
      throw PlannerModelException(
        'selected skill group "${selectedGroupId.value}" is not '
        'available in revision "${revision.id.value}".',
      );
    }
    return CalculatorRequest(
      requestId: requestId,
      buildRevision: buildRevision ?? revision.id.value,
      input: revision.input,
      skillGroup: SkillGroup(index: group.index),
      scenario: scenario,
      engine: engine,
      gameData: gameData,
    );
  }
}
