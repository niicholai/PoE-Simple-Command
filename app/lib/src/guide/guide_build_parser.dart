import 'dart:convert';
import 'dart:io';

const int maxGuideBuildFileBytes = 2 * 1024 * 1024;

class GuideBuildException implements Exception {
  const GuideBuildException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => 'GuideBuildException: $message';
}

final class GuideReadException extends GuideBuildException {
  const GuideReadException(super.message, {super.cause});
}

final class GuideFormatException extends GuideBuildException {
  const GuideFormatException(super.message, {super.cause});
}

final class GuideUnsupportedVersionException extends GuideBuildException {
  const GuideUnsupportedVersionException(super.message, {super.cause});
}

enum GuideProvider { mobalytics, maxroll, unknown }

enum GuideSectionStatus { unavailable, empty, populated }

final class GuideLevelRange {
  GuideLevelRange({required this.minLevel, required this.maxLevel}) {
    if (minLevel < 0 || maxLevel < 0 || minLevel > maxLevel) {
      throw GuideFormatException(
        'level_interval must have non-negative min <= max.',
      );
    }
  }

  final int minLevel;
  final int maxLevel;

  @override
  bool operator ==(Object other) =>
      other is GuideLevelRange &&
      other.minLevel == minLevel &&
      other.maxLevel == maxLevel;

  @override
  int get hashCode => Object.hash(minLevel, maxLevel);

  @override
  String toString() => '[$minLevel, $maxLevel]';
}

final class GuideSectionCoverage {
  const GuideSectionCoverage({
    required this.passives,
    required this.skills,
    required this.inventorySlots,
  });

  final GuideSectionStatus passives;
  final GuideSectionStatus skills;
  final GuideSectionStatus inventorySlots;
}

final class GuideProvenance {
  const GuideProvenance({
    required this.provider,
    required this.sourceName,
    required this.formatVersion,
    this.sourceIdentifier,
    this.importedAt,
  });

  final GuideProvider provider;
  final String sourceName;
  final String? sourceIdentifier;
  final String formatVersion;
  final DateTime? importedAt;
}

final class GuidePassive {
  const GuidePassive({
    required this.id,
    this.levelRange,
    this.weaponSet,
    this.additionalText,
  });

  final String id;
  final GuideLevelRange? levelRange;
  final int? weaponSet;
  final String? additionalText;
}

final class GuideSupport {
  const GuideSupport({required this.id, this.levelRange, this.additionalText});

  final String id;
  final GuideLevelRange? levelRange;
  final String? additionalText;
}

final class GuideSkill {
  GuideSkill({
    required this.id,
    this.levelRange,
    this.additionalText,
    this.supportSkillsStatus = GuideSectionStatus.unavailable,
    List<GuideSupport> supportSkills = const <GuideSupport>[],
  }) : supportSkills = List<GuideSupport>.unmodifiable(supportSkills);

  final String id;
  final GuideLevelRange? levelRange;
  final String? additionalText;
  final GuideSectionStatus supportSkillsStatus;
  final List<GuideSupport> supportSkills;
}

final class GuideGearHint {
  const GuideGearHint({
    required this.inventoryId,
    this.slotX = 0,
    this.slotY = 0,
    this.levelRange,
    this.uniqueName,
    this.additionalText,
  });

  final String inventoryId;
  final int slotX;
  final int slotY;
  final GuideLevelRange? levelRange;
  final String? uniqueName;
  final String? additionalText;
}

final class GuideRecommendation {
  GuideRecommendation({
    required this.name,
    required this.provenance,
    required this.coverage,
    this.author,
    this.link,
    this.description,
    this.ascendancy,
    this.variant,
    List<GuidePassive> passives = const <GuidePassive>[],
    List<GuideSkill> skills = const <GuideSkill>[],
    List<GuideGearHint> inventorySlots = const <GuideGearHint>[],
  }) : passives = List<GuidePassive>.unmodifiable(passives),
       skills = List<GuideSkill>.unmodifiable(skills),
       inventorySlots = List<GuideGearHint>.unmodifiable(inventorySlots);

  final String name;
  final String? author;
  final String? link;
  final String? description;
  final String? ascendancy;
  final String? variant;
  final GuideProvenance provenance;
  final GuideSectionCoverage coverage;
  final List<GuidePassive> passives;
  final List<GuideSkill> skills;
  final List<GuideGearHint> inventorySlots;
}

final class GuideBuildParser {
  const GuideBuildParser({this.maxFileBytes = maxGuideBuildFileBytes});

  final int maxFileBytes;

  GuideRecommendation importFile(
    String path, {
    String? sourceIdentifier,
    DateTime? importedAt,
  }) {
    final file = File(path);
    final int length;
    try {
      length = file.lengthSync();
    } on FileSystemException catch (error) {
      throw GuideReadException(
        'Could not read guide file "$path".',
        cause: error,
      );
    }
    if (length > maxFileBytes) {
      throw GuideFormatException(
        'Guide file is too large ($length bytes; limit $maxFileBytes).',
      );
    }
    final List<int> bytes;
    try {
      bytes = file.readAsBytesSync();
    } on FileSystemException catch (error) {
      throw GuideReadException(
        'Could not read guide file "$path".',
        cause: error,
      );
    }
    final String contents;
    try {
      contents = utf8.decode(bytes);
    } on FormatException catch (error) {
      throw GuideFormatException(
        'Guide file "$path" is not valid UTF-8 text.',
        cause: error,
      );
    }
    return parseJsonString(
      contents,
      sourceName: _baseName(path),
      sourceIdentifier: sourceIdentifier,
      importedAt: importedAt,
    );
  }

  GuideRecommendation parseJsonString(
    String json, {
    required String sourceName,
    String? sourceIdentifier,
    DateTime? importedAt,
  }) {
    if (json.trim().isEmpty) {
      throw const GuideFormatException('Guide file is empty.');
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException catch (error) {
      throw GuideFormatException('Guide file is not valid JSON.', cause: error);
    }
    return parseDocument(
      decoded,
      sourceName: sourceName,
      sourceIdentifier: sourceIdentifier,
      importedAt: importedAt,
    );
  }

  GuideRecommendation parseDocument(
    Object? document, {
    required String sourceName,
    String? sourceIdentifier,
    DateTime? importedAt,
  }) {
    if (sourceName.trim().isEmpty) {
      throw const GuideFormatException('sourceName must not be empty.');
    }
    final root = _asMap(document, 'guide build');
    final formatVersion = _parseVersion(root);
    final name = _requiredNonEmptyString(root, 'name', 'guide build');
    final author = _optionalString(root, 'author', 'guide build');
    final link = _optionalString(root, 'link', 'guide build');
    final description = _optionalString(root, 'description', 'guide build');
    final ascendancy = _optionalString(root, 'ascendancy', 'guide build');
    final variant = _optionalString(root, 'variant', 'guide build');

    final rawPassives = _optionalList(root, 'passives', 'guide build');
    final passives = <GuidePassive>[];
    if (rawPassives != null) {
      for (var index = 0; index < rawPassives.length; index += 1) {
        passives.add(_parsePassive(rawPassives[index], 'passives[$index]'));
      }
    }

    final rawSkills = _optionalList(root, 'skills', 'guide build');
    final skills = <GuideSkill>[];
    if (rawSkills != null) {
      for (var index = 0; index < rawSkills.length; index += 1) {
        skills.add(_parseSkill(rawSkills[index], 'skills[$index]'));
      }
    }

    final rawSlots = _optionalList(root, 'inventory_slots', 'guide build');
    final slots = <GuideGearHint>[];
    if (rawSlots != null) {
      for (var index = 0; index < rawSlots.length; index += 1) {
        slots.add(
          _parseInventorySlot(rawSlots[index], 'inventory_slots[$index]'),
        );
      }
    }

    final provider = _providerFromLink(link);
    return GuideRecommendation(
      name: name,
      author: author,
      link: link,
      description: description,
      ascendancy: ascendancy,
      variant: variant,
      provenance: GuideProvenance(
        provider: provider,
        sourceName: sourceName,
        sourceIdentifier: sourceIdentifier ?? link,
        formatVersion: formatVersion,
        importedAt: importedAt?.toUtc(),
      ),
      coverage: GuideSectionCoverage(
        passives: _sectionStatus(rawPassives, passives.length),
        skills: _sectionStatus(rawSkills, skills.length),
        inventorySlots: _sectionStatus(rawSlots, slots.length),
      ),
      passives: passives,
      skills: skills,
      inventorySlots: slots,
    );
  }

  String _parseVersion(Map<String, Object?> root) {
    if (!root.containsKey('version') || root['version'] == null) {
      return '1';
    }
    final raw = root['version'];
    if (raw is int) {
      if (raw == 1) {
        return '1';
      }
      throw GuideUnsupportedVersionException(
        'Unsupported guide build version "$raw"; expected version 1.',
      );
    }
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed == '1') {
        return '1';
      }
      throw GuideUnsupportedVersionException(
        'Unsupported guide build version "$raw"; expected version 1.',
      );
    }
    throw const GuideFormatException(
      'guide build version must be an integer or string.',
    );
  }

  GuidePassive _parsePassive(Object? raw, String path) {
    if (raw is String) {
      return GuidePassive(id: _nonEmptyString(raw, path));
    }
    if (raw is Map) {
      final map = _stringMap(raw, path);
      return GuidePassive(
        id: _requiredNonEmptyString(map, 'id', path),
        levelRange: _parseLevelRange(map, path),
        weaponSet: _parseWeaponSet(map, path),
        additionalText: _optionalString(map, 'additional_text', path),
      );
    }
    throw GuideFormatException('$path must be a string or object.');
  }

  GuideSkill _parseSkill(Object? raw, String path) {
    if (raw is String) {
      return GuideSkill(id: _nonEmptyString(raw, path));
    }
    if (raw is Map) {
      final map = _stringMap(raw, path);
      final rawSupports = _optionalList(map, 'support_skills', path);
      final supports = <GuideSupport>[];
      if (rawSupports != null) {
        for (var index = 0; index < rawSupports.length; index += 1) {
          final supportPath = '$path.support_skills[$index]';
          final entry = rawSupports[index];
          if (entry is String) {
            supports.add(GuideSupport(id: _nonEmptyString(entry, supportPath)));
            continue;
          }
          if (entry is Map) {
            final supportMap = _stringMap(entry, supportPath);
            supports.add(
              GuideSupport(
                id: _requiredNonEmptyString(supportMap, 'id', supportPath),
                levelRange: _parseLevelRange(supportMap, supportPath),
                additionalText: _optionalString(
                  supportMap,
                  'additional_text',
                  supportPath,
                ),
              ),
            );
            continue;
          }
          throw GuideFormatException(
            '$supportPath must be a string or object.',
          );
        }
      }
      return GuideSkill(
        id: _requiredNonEmptyString(map, 'id', path),
        levelRange: _parseLevelRange(map, path),
        additionalText: _optionalString(map, 'additional_text', path),
        supportSkillsStatus: _sectionStatus(rawSupports, supports.length),
        supportSkills: supports,
      );
    }
    throw GuideFormatException('$path must be a string or object.');
  }

  GuideGearHint _parseInventorySlot(Object? raw, String path) {
    if (raw is! Map) {
      throw GuideFormatException('$path must be an object.');
    }
    final map = _stringMap(raw, path);
    final slotX = _optionalNonNegativeInt(map, 'slot_x', path) ?? 0;
    final slotY = _optionalNonNegativeInt(map, 'slot_y', path) ?? 0;
    return GuideGearHint(
      inventoryId: _requiredNonEmptyString(map, 'inventory_id', path),
      slotX: slotX,
      slotY: slotY,
      levelRange: _parseLevelRange(map, path),
      uniqueName: _optionalString(map, 'unique_name', path),
      additionalText: _optionalString(map, 'additional_text', path),
    );
  }

  GuideLevelRange? _parseLevelRange(Map<String, Object?> map, String path) {
    if (!map.containsKey('level_interval') || map['level_interval'] == null) {
      return null;
    }
    final raw = map['level_interval'];
    if (raw is int) {
      if (raw < 0) {
        throw GuideFormatException(
          '$path.level_interval must be non-negative.',
        );
      }
      return GuideLevelRange(minLevel: raw, maxLevel: 100);
    }
    if (raw is List) {
      if (raw.length != 2 || raw[0] is! int || raw[1] is! int) {
        throw GuideFormatException(
          '$path.level_interval must be a two-integer array or integer.',
        );
      }
      final minLevel = raw[0] as int;
      final maxLevel = raw[1] as int;
      if (minLevel < 0 || maxLevel < 0 || minLevel > maxLevel) {
        throw GuideFormatException(
          '$path.level_interval must have non-negative min <= max.',
        );
      }
      return GuideLevelRange(minLevel: minLevel, maxLevel: maxLevel);
    }
    throw GuideFormatException(
      '$path.level_interval must be a two-integer array or integer.',
    );
  }

  int? _parseWeaponSet(Map<String, Object?> map, String path) {
    final value = _optionalNonNegativeInt(map, 'weapon_set', path);
    if (value == null) {
      return null;
    }
    if (value > 2) {
      throw GuideFormatException('$path.weapon_set must be 0, 1, or 2.');
    }
    return value;
  }

  int? _optionalNonNegativeInt(
    Map<String, Object?> map,
    String key,
    String path,
  ) {
    if (!map.containsKey(key) || map[key] == null) {
      return null;
    }
    final raw = map[key];
    if (raw is! int) {
      throw GuideFormatException('$path.$key must be an integer.');
    }
    if (raw < 0) {
      throw GuideFormatException('$path.$key must be non-negative.');
    }
    return raw;
  }
}

GuideProvider _providerFromLink(String? link) {
  if (link == null) {
    return GuideProvider.unknown;
  }
  final parsed = Uri.tryParse(link.trim());
  if (parsed == null || parsed.host.isEmpty) {
    return GuideProvider.unknown;
  }
  final host = parsed.host.toLowerCase();
  if (_hostMatches(host, 'mobalytics.gg')) {
    return GuideProvider.mobalytics;
  }
  if (_hostMatches(host, 'maxroll.gg')) {
    return GuideProvider.maxroll;
  }
  return GuideProvider.unknown;
}

bool _hostMatches(String host, String domain) {
  final normalized = host.endsWith('.')
      ? host.substring(0, host.length - 1)
      : host;
  return normalized == domain || normalized.endsWith('.$domain');
}

GuideSectionStatus _sectionStatus(List<Object?>? raw, int parsedLength) {
  if (raw == null) {
    return GuideSectionStatus.unavailable;
  }
  if (raw.isEmpty) {
    return GuideSectionStatus.empty;
  }
  return parsedLength == 0
      ? GuideSectionStatus.empty
      : GuideSectionStatus.populated;
}

Map<String, Object?> _asMap(Object? value, String path) {
  if (value is Map<String, Object?>) {
    return value;
  }
  if (value is Map) {
    return _stringMap(value, path);
  }
  throw GuideFormatException('$path must be a JSON object.');
}

Map<String, Object?> _stringMap(Map<Object?, Object?> map, String path) {
  final result = <String, Object?>{};
  for (final entry in map.entries) {
    final key = entry.key;
    if (key is! String) {
      throw GuideFormatException('$path must contain only string keys.');
    }
    result[key] = entry.value;
  }
  return result;
}

List<Object?>? _optionalList(
  Map<String, Object?> map,
  String key,
  String path,
) {
  if (!map.containsKey(key) || map[key] == null) {
    return null;
  }
  final raw = map[key];
  if (raw is! List) {
    throw GuideFormatException('$path.$key must be an array.');
  }
  return raw.cast<Object?>();
}

String? _optionalString(Map<String, Object?> map, String key, String path) {
  if (!map.containsKey(key) || map[key] == null) {
    return null;
  }
  final raw = map[key];
  if (raw is! String) {
    throw GuideFormatException('$path.$key must be a string.');
  }
  return raw;
}

String _requiredNonEmptyString(
  Map<String, Object?> map,
  String key,
  String path,
) {
  if (!map.containsKey(key)) {
    throw GuideFormatException('$path is missing required field "$key".');
  }
  final raw = map[key];
  if (raw is! String) {
    throw GuideFormatException('$path.$key must be a string.');
  }
  return _nonEmptyString(raw, '$path.$key');
}

String _nonEmptyString(String raw, String path) {
  if (raw.trim().isEmpty) {
    throw GuideFormatException('$path must not be empty.');
  }
  return raw;
}

String _baseName(String path) {
  final normalized = path.replaceAll('\\', '/');
  final index = normalized.lastIndexOf('/');
  return index < 0 ? path : normalized.substring(index + 1);
}
