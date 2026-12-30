import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psc/calculator.dart';
import 'package:psc/planner.dart';
import 'package:psc/save.dart';

const String _fixturePath = 'test/fixtures/pob2_workflow_fixture.xml';

PlannerState _fixtureState() {
  final imported = const Pob2XmlImporter().importFile(
    _fixturePath,
    sourceIdentifier: 'w09-test-fixture',
    importedAt: DateTime.utc(2026, 12, 30, 12),
  );
  return PlannerState.fromReference(
    reference: imported.reference,
    workingId: RevisionId('working-1'),
    selectedSkillGroupId: imported.selectedSkillGroupId!,
    scenario: Scenario(enemyPreset: 'Pinnacle', areaLevel: 82),
    engine: EngineVersion('0.28.1'),
    gameData: GameDataVersion('1_0'),
  );
}

PlannerState _fixtureStateWithArea(int areaLevel) {
  final base = _fixtureState();
  return PlannerState(
    reference: base.reference,
    working: base.working,
    selectedSkillGroupId: base.selectedSkillGroupId,
    scenario: Scenario(enemyPreset: 'Pinnacle', areaLevel: areaLevel),
    engine: base.engine,
    gameData: base.gameData,
    instanceToken: base.instanceToken,
  );
}

void main() {
  group('planner save repository', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('psc_save_repo_w09');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('round-trips the fixture through a fresh repository instance', () {
      final state = _fixtureState();
      final fixedTime = DateTime.utc(2026, 12, 30, 15, 30);
      final repository = PlannerSaveRepository(
        directory: tempDir,
        clock: () => fixedTime,
      );

      final saved = repository.saveNew(
        name: 'Essence Drain Plan',
        state: state,
      );
      expect(saved.id.value, startsWith('save-'));
      expect(saved.name, 'Essence Drain Plan');
      expect(saved.savedAt, fixedTime);
      final saveFile = File(
        '${tempDir.path}${Platform.pathSeparator}${saved.id.value}.json',
      );
      expect(saveFile.existsSync(), isTrue);
      final document =
          jsonDecode(saveFile.readAsStringSync()) as Map<String, Object?>;
      expect(document['schemaVersion'], plannerSaveSchemaVersion);
      expect(document['saveId'], saved.id.value);
      expect(document['name'], 'Essence Drain Plan');

      final freshRepository = PlannerSaveRepository(directory: tempDir);
      final summaries = freshRepository.listSaves();
      expect(summaries, hasLength(1));
      expect(summaries.single.id, saved.id);
      expect(summaries.single.name, 'Essence Drain Plan');
      expect(summaries.single.savedAt, fixedTime);

      final reopened = freshRepository.open(saved.id);
      expect(reopened.id, saved.id);
      expect(reopened.name, saved.name);
      expect(reopened.savedAt, saved.savedAt);
      expect(
        reopened.state.reference.revision.input.xml,
        state.reference.revision.input.xml,
      );
      expect(reopened.state.working.input.xml, state.working.input.xml);
      expect(reopened.state.selectedSkillGroupId, state.selectedSkillGroupId);
      expect(reopened.state.scenario.enemyPreset, 'Pinnacle');
      expect(reopened.state.scenario.areaLevel, 82);
      expect(reopened.state.engine.version, '0.28.1');
      expect(reopened.state.gameData.version, '1_0');
      expect(
        reopened.state.reference.provenance.sourceName,
        'pob2_workflow_fixture.xml',
      );
      expect(
        reopened.state.reference.provenance.importedAt,
        DateTime.utc(2026, 12, 30, 12),
      );
      expect(
        PlannerSaveCodec.encodeDocument(
          id: reopened.id,
          name: reopened.name,
          savedAt: reopened.savedAt,
          state: reopened.state,
        ),
        equals(
          PlannerSaveCodec.encodeDocument(
            id: saved.id,
            name: saved.name,
            savedAt: saved.savedAt,
            state: saved.state,
          ),
        ),
      );
    });

    test('rejects duplicate names and keeps the existing save intact', () {
      final state = _fixtureState();
      final repository = PlannerSaveRepository(directory: tempDir);
      final first = repository.saveNew(name: 'Farm Build', state: state);

      expect(
        () => repository.saveNew(name: '  farm build  ', state: state),
        throwsA(
          isA<SaveNameConflictException>()
              .having((error) => error.existingId, 'existingId', first.id)
              .having(
                (error) => error.existingName,
                'existingName',
                'Farm Build',
              ),
        ),
      );
      expect(repository.listSaves(), hasLength(1));
      expect(repository.open(first.id).name, 'Farm Build');
    });

    test('keeps file paths safe for names with path characters', () {
      final state = _fixtureState();
      final repository = PlannerSaveRepository(directory: tempDir);
      final saved = repository.saveNew(
        name: '../../builds/a:b*c?',
        state: state,
      );
      expect(saved.id.value, matches(RegExp(r'^[A-Za-z0-9_-]+$')));
      final files = tempDir
          .listSync()
          .whereType<File>()
          .map((file) => file.path)
          .toList();
      expect(files, hasLength(1));
      expect(files.single.endsWith('${saved.id.value}.json'), isTrue);
      expect(repository.open(saved.id).name, '../../builds/a:b*c?');
    });

    test('preserves the last readable save when a write fails', () {
      final state = _fixtureState();
      var failNextWrite = false;
      final repository = PlannerSaveRepository(
        directory: tempDir,
        writer: (target, contents) {
          if (failNextWrite) {
            throw const FileSystemException('simulated disk failure');
          }
          target.writeAsStringSync(contents, flush: true);
        },
      );
      final first = repository.saveNew(name: 'First', state: state);
      final before = repository.open(first.id);

      failNextWrite = true;
      expect(
        () => repository.saveNew(name: 'Second', state: state),
        throwsA(isA<SaveWriteException>()),
      );
      expect(repository.listSaves(), hasLength(1));
      final after = repository.open(first.id);
      expect(after.name, 'First');
      expect(
        PlannerSaveCodec.encodeDocument(
          id: after.id,
          name: after.name,
          savedAt: after.savedAt,
          state: after.state,
        ),
        equals(
          PlannerSaveCodec.encodeDocument(
            id: before.id,
            name: before.name,
            savedAt: before.savedAt,
            state: before.state,
          ),
        ),
      );

      failNextWrite = false;
      final second = repository.saveNew(name: 'Second', state: state);
      expect(repository.listSaves(), hasLength(2));
      expect(repository.open(second.id).name, 'Second');
    });

    test('rejects unreadable and unsupported-schema files safely', () {
      final state = _fixtureState();
      final repository = PlannerSaveRepository(directory: tempDir);
      final valid = repository.saveNew(name: 'Valid', state: state);

      final corrupt = File(
        '${tempDir.path}${Platform.pathSeparator}save-corrupt.json',
      )..writeAsStringSync('{not json');
      expect(
        () => repository.open(SaveId('save-corrupt')),
        throwsA(isA<SaveFormatException>()),
      );
      expect(repository.listSaves().map((summary) => summary.id), [valid.id]);

      final validFile = File(
        '${tempDir.path}${Platform.pathSeparator}${valid.id.value}.json',
      );
      final document =
          jsonDecode(validFile.readAsStringSync()) as Map<String, Object?>;
      document['schemaVersion'] = plannerSaveSchemaVersion + 1;
      validFile.writeAsStringSync(jsonEncode(document));
      expect(
        () => repository.open(valid.id),
        throwsA(
          isA<SaveFormatException>().having(
            (error) => error.message,
            'message',
            contains('Unsupported save schema version'),
          ),
        ),
      );
      expect(corrupt.existsSync(), isTrue);
      expect(repository.listSaves(), isEmpty);
      expect(
        () => repository.open(SaveId('save-missing')),
        throwsA(isA<SaveNotFoundException>()),
      );
    });

    test('uses a local app-data save directory with an override', () {
      final localOverride = defaultPlannerSaveDirectory(
        environment: const <String, String>{
          'PSC_SAVE_DIR': r'C:\temp\custom-saves',
          'LOCALAPPDATA': r'C:\Users\test\AppData\Local',
        },
      );
      expect(localOverride.path, r'C:\temp\custom-saves');

      final localAppData = defaultPlannerSaveDirectory(
        environment: const <String, String>{
          'LOCALAPPDATA': r'C:\Users\test\AppData\Local',
        },
      );
      expect(localAppData.path, 'C:\\Users\\test\\AppData\\Local\\PSC\\saves');
    });

    test(
      'keeps the previous save when replacement fails at the commit boundary',
      () {
        final initialState = _fixtureState();
        var failReplacement = false;
        final repository = PlannerSaveRepository(
          directory: tempDir,
          replaceFile: (temp, target) {
            if (failReplacement) {
              throw const FileSystemException(
                'simulated replacement interruption',
              );
            }
            temp.renameSync(target.path);
          },
        );
        final saved = repository.saveNew(
          name: 'Boundary Plan',
          state: initialState,
        );
        final target = File(
          '${tempDir.path}${Platform.pathSeparator}${saved.id.value}.json',
        );
        final previousContents = target.readAsStringSync();

        failReplacement = true;
        expect(
          () => repository.updateExisting(
            id: saved.id,
            state: _fixtureStateWithArea(83),
          ),
          throwsA(isA<SaveWriteException>()),
        );

        expect(target.existsSync(), isTrue);
        expect(target.readAsStringSync(), previousContents);
        final leftovers = tempDir
            .listSync()
            .whereType<File>()
            .where((file) => file.path.contains('.tmp-'))
            .toList();
        expect(leftovers, isEmpty);
        final freshRepository = PlannerSaveRepository(directory: tempDir);
        expect(freshRepository.listSaves().single.id, saved.id);
        expect(freshRepository.open(saved.id).state.scenario.areaLevel, 82);

        failReplacement = false;
        final updated = repository.updateExisting(
          id: saved.id,
          state: _fixtureStateWithArea(83),
        );
        expect(updated.id, saved.id);
        expect(updated.name, 'Boundary Plan');
        expect(
          PlannerSaveRepository(directory: tempDir)
              .open(saved.id)
              .state
              .scenario
              .areaLevel,
          83,
        );
      },
    );

    test('recovers a readable backup after an interrupted replacement', () {
      final state = _fixtureState();
      final repository = PlannerSaveRepository(directory: tempDir);
      final saved = repository.saveNew(name: 'Backup Plan', state: state);
      final main = File(
        '${tempDir.path}${Platform.pathSeparator}${saved.id.value}.json',
      );
      final backup = File('${main.path}.bak-interrupted');
      main.renameSync(backup.path);

      final freshRepository = PlannerSaveRepository(directory: tempDir);
      final summaries = freshRepository.listSaves();
      expect(summaries, hasLength(1));
      expect(summaries.single.id, saved.id);
      expect(summaries.single.name, 'Backup Plan');
      expect(
        freshRepository.open(saved.id).state.working.input.xml,
        state.working.input.xml,
      );

      File(main.path).writeAsStringSync('{broken');
      final corruptMainRepository = PlannerSaveRepository(directory: tempDir);
      expect(corruptMainRepository.listSaves().single.id, saved.id);
      expect(corruptMainRepository.open(saved.id).name, 'Backup Plan');
    });

    test('round-trips no-skill plans and distinct slot states', () {
      final unknownImported = const Pob2XmlImporter().importFile(
        'test/fixtures/pob2_import_unknown_slot_fixture.xml',
        importedAt: DateTime.utc(2026, 12, 30, 12),
      );
      final unknownState = PlannerState.fromReference(
        reference: unknownImported.reference,
        workingId: RevisionId('working-1'),
        selectedSkillGroupId: unknownImported.selectedSkillGroupId,
        scenario: Scenario(enemyPreset: 'Pinnacle', areaLevel: 82),
        engine: EngineVersion('0.28.1'),
        gameData: GameDataVersion('1_0'),
      );
      final noSkillsImported = const Pob2XmlImporter().importFile(
        'test/fixtures/pob2_import_no_skills_fixture.xml',
        importedAt: DateTime.utc(2026, 12, 30, 12),
      );
      final noSkillsState = PlannerState.fromReference(
        reference: noSkillsImported.reference,
        workingId: RevisionId('working-1'),
        selectedSkillGroupId: null,
        scenario: Scenario(enemyPreset: 'Pinnacle', areaLevel: 82),
        engine: EngineVersion('0.28.1'),
        gameData: GameDataVersion('1_0'),
      );
      final repository = PlannerSaveRepository(directory: tempDir);

      final unknownSave = repository.saveNew(
        name: 'Unknown Slot Plan',
        state: unknownState,
      );
      final noSkillsSave = repository.saveNew(
        name: 'No Skills Plan',
        state: noSkillsState,
      );
      final emptyItemImported = const Pob2XmlImporter().importFile(
        'test/fixtures/pob2_import_empty_item_fixture.xml',
        importedAt: DateTime.utc(2026, 12, 30, 12),
      );
      final emptyItemState = PlannerState.fromReference(
        reference: emptyItemImported.reference,
        workingId: RevisionId('working-1'),
        selectedSkillGroupId: emptyItemImported.selectedSkillGroupId,
        scenario: Scenario(enemyPreset: 'Pinnacle', areaLevel: 82),
        engine: EngineVersion('0.28.1'),
        gameData: GameDataVersion('1_0'),
      );
      final emptyItemSave = repository.saveNew(
        name: 'Empty Item Plan',
        state: emptyItemState,
      );

      final freshRepository = PlannerSaveRepository(directory: tempDir);
      final reopenedUnknown = freshRepository.open(unknownSave.id).state;
      final unknownSlot = reopenedUnknown.working.snapshot.findSlot(
        SlotId('slot-1'),
      )!;
      final emptySlot = reopenedUnknown.working.snapshot.findSlot(
        SlotId('slot-2'),
      )!;
      expect(unknownSlot.itemId, isNull);
      expect(unknownSlot.itemUnavailable, isTrue);
      expect(emptySlot.itemId, isNull);
      expect(emptySlot.itemUnavailable, isFalse);
      expect(
        freshRepository.open(noSkillsSave.id).state.selectedSkillGroupId,
        isNull,
      );
      final reopenedEmptyItem = freshRepository.open(emptyItemSave.id).state;
      final emptyItemSlot = reopenedEmptyItem.working.snapshot.findSlot(
        SlotId('slot-1'),
      )!;
      expect(emptyItemSlot.itemId, '5');
      expect(emptyItemSlot.itemName, isNull);
      expect(emptyItemSlot.itemText, isNull);
      expect(emptyItemSlot.itemUnavailable, isTrue);
      expect(
        reopenedEmptyItem.sourceCoverage.statusOf(SourceSection.gear),
        CoverageStatus.partial,
      );
    });

    test('requires the selected skill group key while allowing null', () {
      final state = _fixtureState();
      final document = PlannerSaveCodec.encodeDocument(
        id: SaveId('missing-selection'),
        name: 'Missing Selection',
        savedAt: DateTime.utc(2026, 12, 30, 15),
        state: state,
      );
      final stateMap = document['state']! as Map<String, Object?>;
      expect(stateMap.containsKey('selectedSkillGroupId'), isTrue);
      stateMap.remove('selectedSkillGroupId');
      expect(
        () => PlannerSaveCodec.decodeDocument(
          jsonDecode(jsonEncode(document)),
          expectedId: SaveId('missing-selection'),
        ),
        throwsA(isA<SaveFormatException>()),
      );

      final nullDocument = PlannerSaveCodec.encodeDocument(
        id: SaveId('explicit-null'),
        name: 'Explicit Null',
        savedAt: DateTime.utc(2026, 12, 30, 15),
        state: PlannerState(
          reference: state.reference,
          working: state.working,
          selectedSkillGroupId: null,
          scenario: state.scenario,
          engine: state.engine,
          gameData: state.gameData,
        ),
      );
      final nullStateMap = nullDocument['state']! as Map<String, Object?>;
      expect(nullStateMap.containsKey('selectedSkillGroupId'), isTrue);
      expect(nullStateMap['selectedSkillGroupId'], isNull);
      final decoded = PlannerSaveCodec.decodeDocument(
        jsonDecode(jsonEncode(nullDocument)),
        expectedId: SaveId('explicit-null'),
      );
      expect(decoded.state.selectedSkillGroupId, isNull);
      expect(decoded.state.working.snapshot.skillGroups, hasLength(3));
    });

    test('decodes existing save documents without optional slot fields', () {
      final state = _fixtureState();
      final document = PlannerSaveCodec.encodeDocument(
        id: SaveId('legacy-save'),
        name: 'Legacy Plan',
        savedAt: DateTime.utc(2026, 12, 30, 15),
        state: state,
      );
      final stateMap = document['state']! as Map<String, Object?>;
      final referenceMap = stateMap['reference']! as Map<String, Object?>;
      final revisionMap = referenceMap['revision']! as Map<String, Object?>;
      final snapshotMap = revisionMap['snapshot']! as Map<String, Object?>;
      final slots = snapshotMap['slots']! as List<Object?>;
      for (final slot in slots) {
        (slot! as Map<String, Object?>).remove('itemUnavailable');
      }
      final json = jsonDecode(jsonEncode(document));
      final decoded = PlannerSaveCodec.decodeDocument(
        json,
        expectedId: SaveId('legacy-save'),
      );

      expect(decoded.state.selectedSkillGroupId, state.selectedSkillGroupId);
      expect(
        decoded.state.working.snapshot.slots.every(
          (slot) => !slot.itemUnavailable,
        ),
        isTrue,
      );
    });
  });
}
