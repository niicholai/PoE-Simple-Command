import 'dart:convert';

const int calculatorProtocolVersion = 1;

class CalculatorContractException implements Exception {
  const CalculatorContractException(this.message);

  final String message;

  @override
  String toString() => 'CalculatorContractException: $message';
}

enum BuildInputFormat {
  pob2Xml('pob2Xml');

  const BuildInputFormat(this.wireName);

  final String wireName;

  static BuildInputFormat fromWireName(String value) {
    for (final candidate in values) {
      if (candidate.wireName == value) {
        return candidate;
      }
    }
    throw CalculatorContractException('Unsupported input format: $value');
  }
}

final class BuildInput {
  BuildInput({required this.format, required this.xml}) {
    _requireNonEmpty(xml, 'input.xml');
  }

  final BuildInputFormat format;
  final String xml;

  Map<String, Object?> toJson() => {'format': format.wireName, 'xml': xml};

  factory BuildInput.fromJson(Object? json) {
    final map = _asObject(json, 'input');
    return BuildInput(
      format: BuildInputFormat.fromWireName(
        _asString(map['format'], 'input.format'),
      ),
      xml: _asString(map['xml'], 'input.xml'),
    );
  }
}

final class SkillGroup {
  SkillGroup({required this.index}) {
    if (index < 1) {
      throw const CalculatorContractException(
        'skillGroup.index must be at least 1.',
      );
    }
  }

  final int index;

  Map<String, Object?> toJson() => {'index': index};

  factory SkillGroup.fromJson(Object? json) {
    final map = _asObject(json, 'skillGroup');
    return SkillGroup(index: _asInt(map['index'], 'skillGroup.index'));
  }
}

final class Scenario {
  Scenario({required this.enemyPreset, required this.areaLevel}) {
    _requireNonEmpty(enemyPreset, 'scenario.enemyPreset');
    if (areaLevel < 1) {
      throw const CalculatorContractException(
        'scenario.areaLevel must be at least 1.',
      );
    }
  }

  final String enemyPreset;
  final int areaLevel;

  Map<String, Object?> toJson() => {
    'enemyPreset': enemyPreset,
    'areaLevel': areaLevel,
  };

  factory Scenario.fromJson(Object? json) {
    final map = _asObject(json, 'scenario');
    return Scenario(
      enemyPreset: _asString(map['enemyPreset'], 'scenario.enemyPreset'),
      areaLevel: _asInt(map['areaLevel'], 'scenario.areaLevel'),
    );
  }
}

final class EngineVersion {
  EngineVersion(this.version) {
    _requireNonEmpty(version, 'engine.version');
  }

  final String version;

  Map<String, Object?> toJson() => {'version': version};

  factory EngineVersion.fromJson(Object? json) {
    final map = _asObject(json, 'engine');
    return EngineVersion(_asString(map['version'], 'engine.version'));
  }
}

final class GameDataVersion {
  GameDataVersion(this.version) {
    _requireNonEmpty(version, 'gameData.version');
  }

  final String version;

  Map<String, Object?> toJson() => {'version': version};

  factory GameDataVersion.fromJson(Object? json) {
    final map = _asObject(json, 'gameData');
    return GameDataVersion(_asString(map['version'], 'gameData.version'));
  }
}

enum MetricKey {
  totalDps('totalDps'),
  manaCost('manaCost');

  const MetricKey(this.wireName);

  final String wireName;

  static MetricKey fromWireName(String value) {
    for (final candidate in values) {
      if (candidate.wireName == value) {
        return candidate;
      }
    }
    throw CalculatorContractException('Unknown metric: $value');
  }
}

const List<MetricKey> calculatorRequiredMetrics = [
  MetricKey.totalDps,
  MetricKey.manaCost,
];

enum MetricStatus {
  measured('measured'),
  missingInput('missingInput'),
  unsupported('unsupported');

  const MetricStatus(this.wireName);

  final String wireName;

  static MetricStatus fromWireName(String value) {
    for (final candidate in values) {
      if (candidate.wireName == value) {
        return candidate;
      }
    }
    throw CalculatorContractException('Unknown metric status: $value');
  }
}

enum MetricUnit {
  dps('dps'),
  mana('mana');

  const MetricUnit(this.wireName);

  final String wireName;

  static MetricUnit fromWireName(String value) {
    for (final candidate in values) {
      if (candidate.wireName == value) {
        return candidate;
      }
    }
    throw CalculatorContractException('Unknown metric unit: $value');
  }
}

final class MetricResult {
  MetricResult._({required this.status, this.unit, this.value});

  MetricResult.measured({required MetricUnit unit, required double value})
    : this._(status: MetricStatus.measured, unit: unit, value: value);

  MetricResult.missingInput({MetricUnit? unit})
    : this._(status: MetricStatus.missingInput, unit: unit);

  MetricResult.unsupported({MetricUnit? unit})
    : this._(status: MetricStatus.unsupported, unit: unit);

  final MetricStatus status;
  final MetricUnit? unit;
  final double? value;

  Map<String, Object?> toJson() => {
    'status': status.wireName,
    'unit': unit?.wireName,
    'value': value,
  };

  factory MetricResult.fromJson(Object? json) {
    final map = _asObject(json, 'metric');
    final status = MetricStatus.fromWireName(
      _asString(_requiredKey(map, 'status', 'metric'), 'metric.status'),
    );
    final unit = _nullableUnit(map);
    final value = _requiredKey(map, 'value', 'metric');

    switch (status) {
      case MetricStatus.measured:
        final measuredUnit = unit;
        if (measuredUnit == null) {
          throw const CalculatorContractException(
            'metric.unit is required for a measured metric.',
          );
        }
        if (value is! num) {
          throw const CalculatorContractException(
            'metric.value must be numeric for a measured metric.',
          );
        }
        return MetricResult.measured(
          unit: measuredUnit,
          value: value.toDouble(),
        );
      case MetricStatus.missingInput:
      case MetricStatus.unsupported:
        if (value != null) {
          throw CalculatorContractException(
            'metric.value must be null for status "${status.wireName}".',
          );
        }
        return status == MetricStatus.missingInput
            ? MetricResult.missingInput(unit: unit)
            : MetricResult.unsupported(unit: unit);
    }
  }
}

final class CalculatorRequest {
  CalculatorRequest({
    required this.requestId,
    required this.buildRevision,
    required this.input,
    required this.skillGroup,
    required this.scenario,
    required this.engine,
    required this.gameData,
    this.protocolVersion = calculatorProtocolVersion,
  }) {
    if (protocolVersion != calculatorProtocolVersion) {
      throw CalculatorContractException(
        'Unsupported protocolVersion $protocolVersion; '
        'expected $calculatorProtocolVersion.',
      );
    }
    _requireNonEmpty(requestId, 'requestId');
    _requireNonEmpty(buildRevision, 'buildRevision');
  }

  final int protocolVersion;
  final String requestId;
  final String buildRevision;
  final BuildInput input;
  final SkillGroup skillGroup;
  final Scenario scenario;
  final EngineVersion engine;
  final GameDataVersion gameData;

  Map<String, Object?> toJson() => {
    'protocolVersion': protocolVersion,
    'requestId': requestId,
    'buildRevision': buildRevision,
    'input': input.toJson(),
    'skillGroup': skillGroup.toJson(),
    'scenario': scenario.toJson(),
    'engine': engine.toJson(),
    'gameData': gameData.toJson(),
  };

  String toJsonString() => jsonEncode(toJson());

  factory CalculatorRequest.fromJson(Object? json) {
    final map = _asObject(json, 'request');
    _checkProtocolVersion(map['protocolVersion']);
    return CalculatorRequest(
      requestId: _asString(map['requestId'], 'requestId'),
      buildRevision: _asString(map['buildRevision'], 'buildRevision'),
      input: BuildInput.fromJson(map['input']),
      skillGroup: SkillGroup.fromJson(map['skillGroup']),
      scenario: Scenario.fromJson(map['scenario']),
      engine: EngineVersion.fromJson(map['engine']),
      gameData: GameDataVersion.fromJson(map['gameData']),
    );
  }

  factory CalculatorRequest.fromJsonString(String json) {
    return CalculatorRequest.fromJson(_decodeJson(json));
  }
}

final class CalculatorReply {
  CalculatorReply({
    required this.requestId,
    required this.buildRevision,
    required this.engine,
    required this.gameData,
    required this.skillGroup,
    required this.scenario,
    required Map<MetricKey, MetricResult> metrics,
    this.protocolVersion = calculatorProtocolVersion,
  }) : metrics = Map<MetricKey, MetricResult>.unmodifiable(metrics) {
    if (protocolVersion != calculatorProtocolVersion) {
      throw CalculatorContractException(
        'Unsupported protocolVersion $protocolVersion; '
        'expected $calculatorProtocolVersion.',
      );
    }
    _requireNonEmpty(requestId, 'requestId');
    _requireNonEmpty(buildRevision, 'buildRevision');
    for (final key in calculatorRequiredMetrics) {
      if (!this.metrics.containsKey(key)) {
        throw CalculatorContractException(
          'metrics is missing ${key.wireName}.',
        );
      }
    }
  }

  final int protocolVersion;
  final String requestId;
  final String buildRevision;
  final EngineVersion engine;
  final GameDataVersion gameData;
  final SkillGroup skillGroup;
  final Scenario scenario;
  final Map<MetricKey, MetricResult> metrics;

  Map<String, Object?> toJson() => {
    'protocolVersion': protocolVersion,
    'requestId': requestId,
    'buildRevision': buildRevision,
    'engine': engine.toJson(),
    'gameData': gameData.toJson(),
    'skillGroup': skillGroup.toJson(),
    'scenario': scenario.toJson(),
    'metrics': {
      for (final key in MetricKey.values) key.wireName: metrics[key]!.toJson(),
    },
  };

  String toJsonString() => jsonEncode(toJson());

  void validateFor(CalculatorRequest request) {
    if (protocolVersion != request.protocolVersion) {
      throw CalculatorContractException(
        'Reply protocolVersion $protocolVersion does not match '
        'request protocolVersion ${request.protocolVersion}.',
      );
    }
    if (requestId != request.requestId) {
      throw CalculatorContractException(
        'Reply requestId "$requestId" does not match '
        'request "${request.requestId}".',
      );
    }
    if (buildRevision != request.buildRevision) {
      throw CalculatorContractException(
        'Reply buildRevision "$buildRevision" does not match '
        'request "${request.buildRevision}".',
      );
    }
    if (engine.version != request.engine.version) {
      throw CalculatorContractException(
        'Reply engine version "${engine.version}" does not match '
        'request "${request.engine.version}".',
      );
    }
    if (gameData.version != request.gameData.version) {
      throw CalculatorContractException(
        'Reply game-data version "${gameData.version}" does not match '
        'request "${request.gameData.version}".',
      );
    }
    if (skillGroup.index != request.skillGroup.index) {
      throw CalculatorContractException(
        'Reply skill group ${skillGroup.index} does not match '
        'request ${request.skillGroup.index}.',
      );
    }
    if (scenario.enemyPreset != request.scenario.enemyPreset ||
        scenario.areaLevel != request.scenario.areaLevel) {
      throw const CalculatorContractException(
        'Reply scenario does not match request scenario.',
      );
    }
  }

  factory CalculatorReply.fromJson(Object? json) {
    final map = _asObject(json, 'reply');
    _checkProtocolVersion(map['protocolVersion']);
    return CalculatorReply(
      requestId: _asString(map['requestId'], 'requestId'),
      buildRevision: _asString(map['buildRevision'], 'buildRevision'),
      engine: EngineVersion.fromJson(map['engine']),
      gameData: GameDataVersion.fromJson(map['gameData']),
      skillGroup: SkillGroup.fromJson(map['skillGroup']),
      scenario: Scenario.fromJson(map['scenario']),
      metrics: _metricsFromJson(map['metrics']),
    );
  }

  factory CalculatorReply.fromJsonString(String json) {
    return CalculatorReply.fromJson(_decodeJson(json));
  }
}

Object? _decodeJson(String json) {
  try {
    return jsonDecode(json);
  } on FormatException catch (error) {
    throw CalculatorContractException('Invalid JSON: ${error.message}');
  }
}

void _checkProtocolVersion(Object? value) {
  final version = _asInt(value, 'protocolVersion');
  if (version != calculatorProtocolVersion) {
    throw CalculatorContractException(
      'Unsupported protocolVersion $version; '
      'expected $calculatorProtocolVersion.',
    );
  }
}

Map<String, Object?> _asObject(Object? value, String field) {
  if (value is Map) {
    final result = <String, Object?>{};
    for (final entry in value.entries) {
      final key = entry.key;
      if (key is! String) {
        throw CalculatorContractException('$field must have string keys.');
      }
      result[key] = entry.value;
    }
    return result;
  }
  throw CalculatorContractException('$field must be an object.');
}

String _asString(Object? value, String field) {
  if (value is String && value.isNotEmpty) {
    return value;
  }
  throw CalculatorContractException('$field must be a non-empty string.');
}

int _asInt(Object? value, String field) {
  if (value is int) {
    return value;
  }
  throw CalculatorContractException('$field must be an integer.');
}

Object? _requiredKey(Map<String, Object?> map, String key, String field) {
  if (!map.containsKey(key)) {
    throw CalculatorContractException('$field is missing "$key".');
  }
  return map[key];
}

MetricUnit? _nullableUnit(Map<String, Object?> map) {
  final raw = _requiredKey(map, 'unit', 'metric');
  if (raw == null) {
    return null;
  }
  return MetricUnit.fromWireName(_asString(raw, 'metric.unit'));
}

Map<MetricKey, MetricResult> _metricsFromJson(Object? value) {
  final map = _asObject(value, 'metrics');
  final result = <MetricKey, MetricResult>{};
  for (final entry in map.entries) {
    final key = MetricKey.fromWireName(entry.key);
    result[key] = MetricResult.fromJson(entry.value);
  }
  for (final key in calculatorRequiredMetrics) {
    if (!result.containsKey(key)) {
      throw CalculatorContractException('metrics is missing ${key.wireName}.');
    }
  }
  return result;
}

void _requireNonEmpty(String value, String field) {
  if (value.isEmpty) {
    throw CalculatorContractException('$field must be a non-empty string.');
  }
}
