import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../planner/planner_state.dart';
import 'planner_save_codec.dart';
import 'save_exceptions.dart';
import 'save_models.dart';

typedef SaveFileWriter = void Function(File target, String contents);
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

void writePlannerSaveFileAtomically(File target, String contents) {
  final random = Random();
  final randomPart = List<String>.generate(
    4,
    (_) => random.nextInt(0x10000).toRadixString(16).padLeft(4, '0'),
  ).join();
  final suffix = '${DateTime.now().microsecondsSinceEpoch}-$randomPart';
  final temp = File('${target.path}.tmp-$suffix');
  try {
    temp.writeAsStringSync(contents, flush: true);
    if (target.existsSync()) {
      final backup = File('${target.path}.bak-$suffix');
      target.renameSync(backup.path);
      try {
        temp.renameSync(target.path);
      } catch (error) {
        try {
          if (backup.existsSync() && !target.existsSync()) {
            backup.renameSync(target.path);
          }
        } catch (_) {
          // Keep the original failure as the reported cause.
        }
        rethrow;
      } finally {
        try {
          if (backup.existsSync()) {
            backup.deleteSync();
          }
        } catch (_) {
          // The readable target has already been written or restored.
        }
      }
    } else {
      temp.renameSync(target.path);
    }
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

final class PlannerSaveRepository {
  PlannerSaveRepository({
    required this.directory,
    DateTime Function()? clock,
    SaveFileWriter? writer,
    this.idGenerator,
  }) : _clock = clock ?? DateTime.now,
       _writer = writer ?? writePlannerSaveFileAtomically;

  final Directory directory;
  final DateTime Function() _clock;
  final SaveFileWriter _writer;
  final SaveIdGenerator? idGenerator;
  final Random _random = Random.secure();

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
    final summaries = <SavedPlanSummary>[];
    for (final entry in entries) {
      if (entry is! File) {
        continue;
      }
      final id = _idFromFileName(entry.path);
      if (id == null) {
        continue;
      }
      try {
        final record = _readRecord(entry, expectedId: id);
        summaries.add(record.summary);
      } on SaveException {
        // Unreadable files stay untouched and do not hide readable saves.
        continue;
      } catch (_) {
        continue;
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
      _writer(target, encoded);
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
    final file = _fileFor(id);
    if (!file.existsSync()) {
      throw SaveNotFoundException('Saved plan "${id.value}" was not found.');
    }
    return _readRecord(file, expectedId: id);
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
      _writer(target, encoded);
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
  final separator = path.contains('\\') ? '\\' : '/';
  final base = path.substring(path.lastIndexOf(separator) + 1);
  if (!base.endsWith('.json')) {
    return null;
  }
  try {
    return SaveId(base.substring(0, base.length - 5));
  } on SaveException {
    return null;
  }
}
