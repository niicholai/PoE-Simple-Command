import '../calculator/calculator_contract.dart';
import '../planner/planner_state.dart';
import 'save_exceptions.dart';
import 'save_models.dart';

const int plannerSaveSchemaVersion = 1;

final class PlannerSaveCodec {
  const PlannerSaveCodec._();

  static Map<String, Object?> encodeDocument({
    required SaveId id,
    required String name,
    required DateTime savedAt,
    required PlannerState state,
  }) {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const SaveValidationException('Save name must not be empty.');
    }
    return <String, Object?>{
      'schemaVersion': plannerSaveSchemaVersion,
      'saveId': id.value,
      'name': trimmedName,
      'savedAt': savedAt.toUtc().toIso8601String(),
      'state': <String, Object?>{
        'reference': _encodeImportedReference(state.reference),
        'working': _encodeRevision(state.working),
        'selectedSkillGroupId': state.selectedSkillGroupId?.value,
        'scenario': state.scenario.toJson(),
        'engine': state.engine.toJson(),
        'gameData': state.gameData.toJson(),
      },
    };
  }

  static SavedPlanRecord decodeDocument(Object? json, {SaveId? expectedId}) {
    final document = _asMap(json, 'save document');
    final rawVersion = _required(document, 'schemaVersion', 'save document');
    if (rawVersion is! int) {
      throw const SaveFormatException('schemaVersion must be an integer.');
    }
    if (rawVersion != plannerSaveSchemaVersion) {
      throw SaveFormatException(
        'Unsupported save schema version $rawVersion; '
        'expected $plannerSaveSchemaVersion.',
      );
    }
    final id = SaveId(
      _asNonEmptyString(
        _required(document, 'saveId', 'save document'),
        'saveId',
      ),
    );
    if (expectedId != null && id != expectedId) {
      throw SaveFormatException(
        'Save ID "${id.value}" does not match requested ID '
        '"${expectedId.value}".',
      );
    }
    final name = _asNonEmptyString(
      _required(document, 'name', 'save document'),
      'name',
    );
    final savedAtText = _asString(
      _required(document, 'savedAt', 'save document'),
      'savedAt',
    );
    final savedAt = DateTime.tryParse(savedAtText);
    if (savedAt == null) {
      throw SaveFormatException('savedAt "$savedAtText" is not a valid date.');
    }

    final stateMap = _asMap(
      _required(document, 'state', 'save document'),
      'state',
    );
    final referenceMap = _asMap(
      _required(stateMap, 'reference', 'state'),
      'state.reference',
    );
    final revisionMap = _asMap(
      _required(referenceMap, 'revision', 'state.reference'),
      'state.reference.revision',
    );
    final referenceRevision = _decodeRevision(
      revisionMap,
      'state.reference.revision',
    );
    final provenance = _decodeProvenance(
      _asMap(
        _required(referenceMap, 'provenance', 'state.reference'),
        'state.reference.provenance',
      ),
    );
    final workingRevision = _decodeRevision(
      _asMap(_required(stateMap, 'working', 'state'), 'state.working'),
      'state.working',
    );
    SkillGroupId? selectedSkillGroupId;
    final rawSelectedSkillGroupId = _required(
      stateMap,
      'selectedSkillGroupId',
      'state',
    );
    if (rawSelectedSkillGroupId != null) {
      final selected = SkillGroupId(
        _asNonEmptyString(
          rawSelectedSkillGroupId,
          'state.selectedSkillGroupId',
        ),
      );
      if (workingRevision.snapshot.findSkillGroup(selected) == null) {
        throw SaveFormatException(
          'Selected skill group "${selected.value}" is not present '
          'in the saved working revision.',
        );
      }
      selectedSkillGroupId = selected;
    }

    try {
      final scenario = Scenario.fromJson(
        _required(stateMap, 'scenario', 'state'),
      );
      final engine = EngineVersion.fromJson(
        _required(stateMap, 'engine', 'state'),
      );
      final gameData = GameDataVersion.fromJson(
        _required(stateMap, 'gameData', 'state'),
      );
      final state = PlannerState(
        reference: ImportedReference(
          revision: referenceRevision,
          provenance: provenance,
        ),
        working: workingRevision,
        selectedSkillGroupId: selectedSkillGroupId,
        scenario: scenario,
        engine: engine,
        gameData: gameData,
      );
      return SavedPlanRecord(
        id: id,
        name: name,
        savedAt: savedAt.toUtc(),
        state: state,
      );
    } on CalculatorContractException catch (error) {
      throw SaveFormatException(error.message, cause: error);
    } on PlannerModelException catch (error) {
      throw SaveFormatException(error.message, cause: error);
    }
  }
}

Map<String, Object?> _encodeImportedReference(ImportedReference reference) {
  return <String, Object?>{
    'revision': _encodeRevision(reference.revision),
    'provenance': _encodeProvenance(reference.provenance),
  };
}

Map<String, Object?> _encodeProvenance(SourceProvenance provenance) {
  return <String, Object?>{
    'sourceType': provenance.sourceType.wireName,
    'sourceName': provenance.sourceName,
    'sourceIdentifier': provenance.sourceIdentifier,
    'formatVersion': provenance.formatVersion,
    'importStatus': provenance.importStatus.wireName,
    'coverage': <String, Object?>{
      for (final entry in provenance.coverage.sections.entries)
        entry.key.wireName: entry.value.wireName,
    },
    'importedAt': provenance.importedAt?.toUtc().toIso8601String(),
  };
}

Map<String, Object?> _encodeRevision(PlannerRevision revision) {
  return <String, Object?>{
    'id': revision.id.value,
    'parentId': revision.parentId?.value,
    'input': revision.input.toJson(),
    'snapshot': _encodeSnapshot(revision.snapshot),
  };
}

Map<String, Object?> _encodeSnapshot(CharacterSnapshot snapshot) {
  final character = snapshot.character;
  return <String, Object?>{
    'character': character == null
        ? null
        : <String, Object?>{
            'level': character.level,
            'className': character.className,
            'ascendancyName': character.ascendancyName,
            'targetVersion': character.targetVersion,
          },
    'slots': snapshot.slots
        .map(
          (slot) => <String, Object?>{
            'id': slot.id.value,
            'displayLabel': slot.displayLabel,
            'itemId': slot.itemId,
            'itemName': slot.itemName,
            'itemText': slot.itemText,
            'itemUnavailable': slot.itemUnavailable,
          },
        )
        .toList(growable: false),
    'skillGroups': snapshot.skillGroups
        .map(
          (group) => <String, Object?>{
            'id': group.id.value,
            'index': group.index,
            'displayLabel': group.displayLabel,
            'enabled': group.enabled,
            'activeSkill': _encodeGem(group.activeSkill),
            'supports': group.supports.map(_encodeGem).toList(growable: false),
          },
        )
        .toList(growable: false),
    'passiveNodeIds': snapshot.passiveNodeIds.toList(growable: false),
    'passiveTreeVersion': snapshot.passiveTreeVersion,
  };
}

Map<String, Object?> _encodeGem(SkillGemSnapshot gem) {
  return <String, Object?>{
    'id': gem.id.value,
    'displayName': gem.displayName,
    'kind': gem.kind.wireName,
    'level': gem.level,
    'quality': gem.quality,
    'variantId': gem.variantId,
    'gemId': gem.gemId,
    'skillId': gem.skillId,
    'enabled': gem.enabled,
  };
}

PlannerRevision _decodeRevision(Map<String, Object?> map, String path) {
  try {
    final id = RevisionId(
      _asNonEmptyString(_required(map, 'id', path), '$path.id'),
    );
    final parentValue = _required(map, 'parentId', path);
    final parentId = parentValue == null
        ? null
        : RevisionId(_asNonEmptyString(parentValue, '$path.parentId'));
    final input = BuildInput.fromJson(_required(map, 'input', path));
    final snapshot = _decodeSnapshot(
      _asMap(_required(map, 'snapshot', path), '$path.snapshot'),
      '$path.snapshot',
    );
    return PlannerRevision(
      id: id,
      parentId: parentId,
      input: input,
      snapshot: snapshot,
    );
  } on SaveException {
    rethrow;
  } on CalculatorContractException catch (error) {
    throw SaveFormatException(error.message, cause: error);
  } on PlannerModelException catch (error) {
    throw SaveFormatException(error.message, cause: error);
  }
}

CharacterSnapshot _decodeSnapshot(Map<String, Object?> map, String path) {
  final rawCharacter = _required(map, 'character', path);
  CharacterDetails? character;
  if (rawCharacter != null) {
    final characterMap = _asMap(rawCharacter, '$path.character');
    character = CharacterDetails(
      level: _asNullableInt(characterMap, 'level', '$path.character'),
      className: _asNullableNonEmptyString(
        characterMap,
        'className',
        '$path.character',
      ),
      ascendancyName: _asNullableNonEmptyString(
        characterMap,
        'ascendancyName',
        '$path.character',
      ),
      targetVersion: _asNullableNonEmptyString(
        characterMap,
        'targetVersion',
        '$path.character',
      ),
    );
  }

  final slots = <EquipmentSlot>[];
  final rawSlots = _asList(_required(map, 'slots', path), '$path.slots');
  for (var index = 0; index < rawSlots.length; index += 1) {
    final slotPath = '$path.slots[$index]';
    final slotMap = _asMap(rawSlots[index], slotPath);
    slots.add(
      EquipmentSlot(
        id: SlotId(
          _asNonEmptyString(_required(slotMap, 'id', slotPath), '$slotPath.id'),
        ),
        displayLabel: _asNonEmptyString(
          _required(slotMap, 'displayLabel', slotPath),
          '$slotPath.displayLabel',
        ),
        itemId: _asNullableNonEmptyString(slotMap, 'itemId', slotPath),
        itemName: _asNullableNonEmptyString(slotMap, 'itemName', slotPath),
        itemText: _asNullableString(slotMap, 'itemText', slotPath),
        itemUnavailable: slotMap.containsKey('itemUnavailable')
            ? _asBool(
                _required(slotMap, 'itemUnavailable', slotPath),
                '$slotPath.itemUnavailable',
              )
            : false,
      ),
    );
  }

  final skillGroups = <SkillGroupSnapshot>[];
  final rawGroups = _asList(
    _required(map, 'skillGroups', path),
    '$path.skillGroups',
  );
  for (var index = 0; index < rawGroups.length; index += 1) {
    final groupPath = '$path.skillGroups[$index]';
    final groupMap = _asMap(rawGroups[index], groupPath);
    final rawSupports = _asList(
      _required(groupMap, 'supports', groupPath),
      '$groupPath.supports',
    );
    final supports = <SkillGemSnapshot>[];
    for (
      var supportIndex = 0;
      supportIndex < rawSupports.length;
      supportIndex += 1
    ) {
      supports.add(
        _decodeGem(
          _asMap(
            rawSupports[supportIndex],
            '$groupPath.supports[$supportIndex]',
          ),
          '$groupPath.supports[$supportIndex]',
        ),
      );
    }
    skillGroups.add(
      SkillGroupSnapshot(
        id: SkillGroupId(
          _asNonEmptyString(
            _required(groupMap, 'id', groupPath),
            '$groupPath.id',
          ),
        ),
        index: _asInt(
          _required(groupMap, 'index', groupPath),
          '$groupPath.index',
        ),
        displayLabel: _asNonEmptyString(
          _required(groupMap, 'displayLabel', groupPath),
          '$groupPath.displayLabel',
        ),
        activeSkill: _decodeGem(
          _asMap(
            _required(groupMap, 'activeSkill', groupPath),
            '$groupPath.activeSkill',
          ),
          '$groupPath.activeSkill',
        ),
        supports: supports,
        enabled: _asBool(
          _required(groupMap, 'enabled', groupPath),
          '$groupPath.enabled',
        ),
      ),
    );
  }

  final rawNodes = _asList(
    _required(map, 'passiveNodeIds', path),
    '$path.passiveNodeIds',
  );
  final passiveNodeIds = <int>[];
  for (var index = 0; index < rawNodes.length; index += 1) {
    passiveNodeIds.add(_asInt(rawNodes[index], '$path.passiveNodeIds[$index]'));
  }

  return CharacterSnapshot(
    character: character,
    slots: slots,
    skillGroups: skillGroups,
    passiveNodeIds: passiveNodeIds,
    passiveTreeVersion: _asNullableNonEmptyString(
      map,
      'passiveTreeVersion',
      path,
    ),
  );
}

SkillGemSnapshot _decodeGem(Map<String, Object?> map, String path) {
  final kindValue = _asString(_required(map, 'kind', path), '$path.kind');
  final GemKind kind;
  switch (kindValue) {
    case 'activeSkill':
      kind = GemKind.activeSkill;
      break;
    case 'support':
      kind = GemKind.support;
      break;
    default:
      throw SaveFormatException(
        '$path.kind has unsupported value "$kindValue".',
      );
  }
  return SkillGemSnapshot(
    id: GemId(_asNonEmptyString(_required(map, 'id', path), '$path.id')),
    displayName: _asNonEmptyString(
      _required(map, 'displayName', path),
      '$path.displayName',
    ),
    kind: kind,
    level: _asNullableInt(map, 'level', path),
    quality: _asNullableInt(map, 'quality', path),
    variantId: _asNullableNonEmptyString(map, 'variantId', path),
    gemId: _asNullableNonEmptyString(map, 'gemId', path),
    skillId: _asNullableNonEmptyString(map, 'skillId', path),
    enabled: _asBool(_required(map, 'enabled', path), '$path.enabled'),
  );
}

SourceProvenance _decodeProvenance(Map<String, Object?> map) {
  const path = 'state.reference.provenance';
  final sourceTypeValue = _asString(
    _required(map, 'sourceType', path),
    '$path.sourceType',
  );
  final PlannerSourceType sourceType;
  switch (sourceTypeValue) {
    case 'pob2Xml':
      sourceType = PlannerSourceType.pob2Xml;
      break;
    default:
      throw SaveFormatException(
        '$path.sourceType has unsupported value "$sourceTypeValue".',
      );
  }
  final importStatusValue = _asString(
    _required(map, 'importStatus', path),
    '$path.importStatus',
  );
  final SourceImportStatus importStatus;
  switch (importStatusValue) {
    case 'complete':
      importStatus = SourceImportStatus.complete;
      break;
    case 'partial':
      importStatus = SourceImportStatus.partial;
      break;
    default:
      throw SaveFormatException(
        '$path.importStatus has unsupported value "$importStatusValue".',
      );
  }
  final coverageMap = _asMap(
    _required(map, 'coverage', path),
    '$path.coverage',
  );
  final coverageSections = <SourceSection, CoverageStatus>{};
  for (final section in SourceSection.values) {
    final rawStatus = coverageMap[section.wireName];
    if (rawStatus == null) {
      throw SaveFormatException(
        '$path.coverage is missing section "${section.wireName}".',
      );
    }
    coverageSections[section] = _decodeCoverageStatus(
      _asString(rawStatus, '$path.coverage.${section.wireName}'),
      '$path.coverage.${section.wireName}',
    );
  }
  for (final key in coverageMap.keys) {
    if (!SourceSection.values.any((section) => section.wireName == key)) {
      throw SaveFormatException('$path.coverage has unknown section "$key".');
    }
  }
  final rawImportedAt = _required(map, 'importedAt', path);
  DateTime? importedAt;
  if (rawImportedAt != null) {
    final text = _asString(rawImportedAt, '$path.importedAt');
    importedAt = DateTime.tryParse(text);
    if (importedAt == null) {
      throw SaveFormatException(
        '$path.importedAt "$text" is not a valid date.',
      );
    }
  }
  return SourceProvenance(
    sourceType: sourceType,
    sourceName: _asNonEmptyString(
      _required(map, 'sourceName', path),
      '$path.sourceName',
    ),
    sourceIdentifier: _asNullableNonEmptyString(map, 'sourceIdentifier', path),
    formatVersion: _asNonEmptyString(
      _required(map, 'formatVersion', path),
      '$path.formatVersion',
    ),
    importStatus: importStatus,
    coverage: SourceCoverage(coverageSections),
    importedAt: importedAt?.toUtc(),
  );
}

CoverageStatus _decodeCoverageStatus(String value, String path) {
  switch (value) {
    case 'available':
      return CoverageStatus.available;
    case 'partial':
      return CoverageStatus.partial;
    case 'unavailable':
      return CoverageStatus.unavailable;
    default:
      throw SaveFormatException('$path has unsupported value "$value".');
  }
}

extension on SourceSection {
  String get wireName {
    return switch (this) {
      SourceSection.character => 'character',
      SourceSection.gear => 'gear',
      SourceSection.skills => 'skills',
      SourceSection.passives => 'passives',
      SourceSection.configuration => 'configuration',
    };
  }
}

extension on CoverageStatus {
  String get wireName {
    return switch (this) {
      CoverageStatus.available => 'available',
      CoverageStatus.partial => 'partial',
      CoverageStatus.unavailable => 'unavailable',
    };
  }
}

extension on PlannerSourceType {
  String get wireName {
    return switch (this) {
      PlannerSourceType.pob2Xml => 'pob2Xml',
    };
  }
}

extension on SourceImportStatus {
  String get wireName {
    return switch (this) {
      SourceImportStatus.complete => 'complete',
      SourceImportStatus.partial => 'partial',
    };
  }
}

extension on GemKind {
  String get wireName {
    return switch (this) {
      GemKind.activeSkill => 'activeSkill',
      GemKind.support => 'support',
    };
  }
}

Map<String, Object?> _asMap(Object? value, String path) {
  if (value is Map<String, Object?>) {
    return value;
  }
  if (value is Map) {
    final result = <String, Object?>{};
    for (final entry in value.entries) {
      if (entry.key is! String) {
        throw SaveFormatException('$path must contain only string keys.');
      }
      result[entry.key as String] = entry.value;
    }
    return result;
  }
  throw SaveFormatException('$path must be a JSON object.');
}

Object? _required(Map<String, Object?> map, String key, String path) {
  if (!map.containsKey(key)) {
    throw SaveFormatException('$path is missing required field "$key".');
  }
  return map[key];
}

List<Object?> _asList(Object? value, String path) {
  if (value is List) {
    return value.cast<Object?>();
  }
  throw SaveFormatException('$path must be a JSON list.');
}

String _asString(Object? value, String path) {
  if (value is String) {
    return value;
  }
  throw SaveFormatException('$path must be a string.');
}

String _asNonEmptyString(Object? value, String path) {
  final text = _asString(value, path);
  if (text.trim().isEmpty) {
    throw SaveFormatException('$path must not be empty.');
  }
  return text;
}

String? _asNullableString(Map<String, Object?> map, String key, String path) {
  final value = _required(map, key, path);
  if (value == null) {
    return null;
  }
  return _asString(value, '$path.$key');
}

String? _asNullableNonEmptyString(
  Map<String, Object?> map,
  String key,
  String path,
) {
  final value = _asNullableString(map, key, path);
  if (value == null) {
    return null;
  }
  if (value.trim().isEmpty) {
    throw SaveFormatException('$path.$key must not be empty when present.');
  }
  return value;
}

int _asInt(Object? value, String path) {
  if (value is int) {
    return value;
  }
  throw SaveFormatException('$path must be an integer.');
}

int? _asNullableInt(Map<String, Object?> map, String key, String path) {
  final value = _required(map, key, path);
  if (value == null) {
    return null;
  }
  return _asInt(value, '$path.$key');
}

bool _asBool(Object? value, String path) {
  if (value is bool) {
    return value;
  }
  throw SaveFormatException('$path must be a boolean.');
}
