import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../planner/planner_state.dart';
import 'planner_save_codec.dart';
import 'save_exceptions.dart';
import 'save_models.dart';

typedef SaveFileWriter = void Function(File target, String contents);
typedef SaveFileReplacer = void Function(File temp, File target);
typedef SaveIdGenerator = SaveId Function();

Directory defaultPlannerSaveDirectory({Map<String, String>? environment}) {
  final env = environment ?? Platform.environment;
  final override = env['PSC_SAVE_DIR']?.trim();
  if (override != null && override.isNotEmpty) {
    return Directory(override);
  }
  const compileOverride = String.fromEnvironment('PSC_SAVE_DIR');
  if (compileOverride.trim().isNotEmpty) {
    return Directory(compileOverride.trim());
  }
  final localAppData = env['LOCALAPPDATA']?.trim();
  final appData = env['APPDATA']?.trim();
  final base = localAppData != null && localAppData.isNotEmpty
      ? localAppData
      : appData;
  if (base != null && base.isNotEmpty) {
    return Directory(
      '$base${Platform.pathSeparator}PSC${Platform.pathSeparator}saves',
    );
  }
  return Directory(
    '${Directory.current.path}${Platform.pathSeparator}psc_saves',
  );
}

void writePlannerSaveFileAtomically(
  File target,
  String contents, {
  SaveFileReplacer? replace,
}) {
  final random = Random();
  final randomPart = List<String>.generate(
    4,
    (_) => random.nextInt(0x10000).toRadixString(16).padLeft(4, '0'),
  ).join();
  final suffix = '${DateTime.now().microsecondsSinceEpoch}-$randomPart';
  final temp = File('${target.path}.tmp-$suffix');
  try {
    temp.writeAsStringSync(contents, flush: true);
    final replacer = replace ?? _replaceByRename;
    replacer(temp, target);
  } finally {
    try {
      if (temp.existsSync()) {
        temp.deleteSync();
      }
    } catch (_) {
      // Ignore temp cleanup failures so the original error is preserved.
    }
  }
}

void _replaceByRename(File temp, File target) {
  temp.renameSync(target.path);
}

final class PlannerSaveRepository {
  PlannerSaveRepository({
    required this.directory,
    DateTime Function()? clock,
    this.writer,
    this.replaceFile,
    this.idGenerator,
  }) : _clock = clock ?? DateTime.now;

  final Directory directory;
  final DateTime Function() _clock;
  final SaveFileWriter? writer;
  final SaveFileReplacer? replaceFile;
  final SaveIdGenerator? idGenerator;
  final Random _random = Random.secure();

  void _writeTarget(File target, String contents) {
    final customWriter = writer;
    if (customWriter != null) {
      customWriter(target, contents);
      return;
    }
    writePlannerSaveFileAtomically(target, contents, replace: replaceFile);
  }

  List<SavedPlanSummary> listSaves() {
    if (!directory.existsSync()) {
      return const <SavedPlanSummary>[];
    }
    final List<FileSystemEntity> entries;
    try {
      entries = directory.listSync();
    } on FileSystemException catch (error) {
      throw SaveReadException(
        'Could not list saved plans in "${directory.path}".',
        cause: error,
      );
    }
    final mainFiles = <SaveId, File>{};
    final backupFiles = <SaveId, List<File>>{};
    for (final entry in entries) {
      if (entry is! File) {
        continue;
      }
      final mainId = _idFromFileName(entry.path);
      if (mainId != null) {
        mainFiles[mainId] = entry;
        continue;
      }
      final backupId = _backupIdFromFileName(entry.path);
      if (backupId != null) {
        backupFiles.putIfAbsent(backupId, () => <File>[]).add(entry);
      }
    }
    final summaries = <SavedPlanSummary>[];
    final ids = <SaveId>{...mainFiles.keys, ...backupFiles.keys};
    for (final id in ids) {
      final candidates = <File>[
        if (mainFiles[id] != null) mainFiles[id]!,
        ..._sortedBackups(backupFiles[id] ?? const <File>[]),
      ];
      for (final candidate in candidates) {
        try {
          final record = _readRecord(candidate, expectedId: id);
          summaries.add(record.summary);
          break;
        } on SaveException {
          // Unreadable files stay untouched and do not hide readable saves.
          continue;
        } catch (_) {
          continue;
        }
      }
    }
    summaries.sort((left, right) {
      final bySavedAt = right.savedAt.compareTo(left.savedAt);
      if (bySavedAt != 0) {
        return bySavedAt;
      }
      return left.id.value.compareTo(right.id.value);
    });
    return List<SavedPlanSummary>.unmodifiable(summaries);
  }

  SavedPlanRecord saveNew({required String name, required PlannerState state}) {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const SaveValidationException('Save name must not be empty.');
    }
    if (trimmedName.length > 120) {
      throw const SaveValidationException(
        'Save name must be 120 characters or fewer.',
      );
    }
    final existing = listSaves();
    for (final summary in existing) {
      if (summary.name.toLowerCase() == trimmedName.toLowerCase()) {
        throw SaveNameConflictException(
          'A saved plan named "${summary.name}" already exists.',
          existingId: summary.id,
          existingName: summary.name,
        );
      }
    }

    final savedAt = _clock().toUtc();
    final id = _generateUniqueId();
    final encoded = const JsonEncoder.withIndent('  ').convert(
      PlannerSaveCodec.encodeDocument(
        id: id,
        name: trimmedName,
        savedAt: savedAt,
        state: state,
      ),
    );
    final target = _fileFor(id);
    try {
      directory.createSync(recursive: true);
      _writeTarget(target, encoded);
    } catch (error) {
      try {
        if (target.existsSync()) {
          target.deleteSync();
        }
      } catch (_) {
        // Preserve the original write failure.
      }
      if (error is SaveException) {
        rethrow;
      }
      throw SaveWriteException(
        'Could not write saved plan "$trimmedName".',
        cause: error,
      );
    }
    return SavedPlanRecord(
      id: id,
      name: trimmedName,
      savedAt: savedAt,
      state: state,
    );
  }

  SavedPlanRecord open(SaveId id) {
    final candidates = <File>[
      if (_fileFor(id).existsSync()) _fileFor(id),
      ..._backupFilesFor(id),
    ];
    if (candidates.isEmpty) {
      throw SaveNotFoundException('Saved plan "${id.value}" was not found.');
    }
    SaveException? firstError;
    for (final candidate in candidates) {
      try {
        return _readRecord(candidate, expectedId: id);
      } on SaveException catch (error) {
        firstError ??= error;
      }
    }
    throw firstError!;
  }

  List<File> _backupFilesFor(SaveId id) {
    if (!directory.existsSync()) {
      return const <File>[];
    }
    try {
      final matches = directory
          .listSync()
          .whereType<File>()
          .where((file) => _backupIdFromFileName(file.path) == id)
          .toList(growable: false);
      return _sortedBackups(matches);
    } on FileSystemException {
      return const <File>[];
    }
  }

  List<File> _sortedBackups(List<File> files) {
    final sorted = List<File>.of(files);
    sorted.sort((left, right) {
      final leftTime = _safeModified(left);
      final rightTime = _safeModified(right);
      return rightTime.compareTo(leftTime);
    });
    return sorted;
  }

  DateTime _safeModified(File file) {
    try {
      return file.lastModifiedSync();
    } on FileSystemException {
      return DateTime.fromMillisecondsSinceEpoch(0);
    }
  }

  SavedPlanRecord updateExisting({
    required SaveId id,
    required PlannerState state,
  }) {
    final existing = open(id);
    final savedAt = _clock().toUtc();
    final encoded = const JsonEncoder.withIndent('  ').convert(
      PlannerSaveCodec.encodeDocument(
        id: id,
        name: existing.name,
        savedAt: savedAt,
        state: state,
      ),
    );
    final target = _fileFor(id);
    try {
      _writeTarget(target, encoded);
    } catch (error) {
      if (error is SaveException) {
        rethrow;
      }
      throw SaveWriteException(
        'Could not write saved plan "${existing.name}".',
        cause: error,
      );
    }
    return SavedPlanRecord(
      id: id,
      name: existing.name,
      savedAt: savedAt,
      state: state,
    );
  }

  SavedPlanRecord _readRecord(File file, {required SaveId expectedId}) {
    final String contents;
    try {
      contents = file.readAsStringSync();
    } on FileSystemException catch (error) {
      throw SaveReadException(
        'Could not read saved plan "${expectedId.value}".',
        cause: error,
      );
    } on FormatException catch (error) {
      throw SaveReadException(
        'Saved plan "${expectedId.value}" is not valid UTF-8 text.',
        cause: error,
      );
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(contents);
    } on FormatException catch (error) {
      throw SaveFormatException(
        'Saved plan "${expectedId.value}" is not valid JSON.',
        cause: error,
      );
    }
    return PlannerSaveCodec.decodeDocument(decoded, expectedId: expectedId);
  }

  SaveId _generateUniqueId() {
    for (var attempt = 0; attempt < 16; attempt += 1) {
      final SaveId id;
      if (idGenerator != null) {
        id = idGenerator!();
      } else {
        final timePart = _clock().toUtc().microsecondsSinceEpoch.toRadixString(
          36,
        );
        final randomPart = List<String>.generate(
          4,
          (_) => _random.nextInt(0x10000).toRadixString(16).padLeft(4, '0'),
        ).join();
        id = SaveId('save-$timePart-$randomPart');
      }
      if (!_fileFor(id).existsSync()) {
        return id;
      }
    }
    throw const SaveWriteException('Could not allocate a unique save ID.');
  }

  File _fileFor(SaveId id) {
    return File('${directory.path}${Platform.pathSeparator}${id.value}.json');
  }
}

SaveId? _idFromFileName(String path) {
  final base = _baseName(path);
  if (!base.endsWith('.json')) {
    return null;
  }
  try {
    return SaveId(base.substring(0, base.length - 5));
  } on SaveException {
    return null;
  }
}

SaveId? _backupIdFromFileName(String path) {
  final base = _baseName(path);
  const marker = '.json.bak-';
  final markerIndex = base.indexOf(marker);
  if (markerIndex <= 0) {
    return null;
  }
  try {
    return SaveId(base.substring(0, markerIndex));
  } on SaveException {
    return null;
  }
}

String _baseName(String path) {
  final separator = path.contains('\\') ? '\\' : '/';
  return path.substring(path.lastIndexOf(separator) + 1);
}
