import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:psc/calculator.dart';
import 'package:psc/main.dart';
import 'package:psc/planner.dart';
import 'package:psc/save.dart';

const String _fixtureA = 'test/fixtures/pob2_apply_undo_fixture.xml';
const String _fixtureB = 'test/fixtures/pob2_workflow_fixture.xml';
const String _missingPath = 'test/fixtures/does_not_exist_p02_ui.xml';

class _StubEngine implements CalculatorEngine {
  @override
  Future<CalculatorReply> evaluate(CalculatorRequest request) async {
    final baseline = request.requestId.endsWith('-baseline');
    return CalculatorReply(
      requestId: request.requestId,
      buildRevision: request.buildRevision,
      engine: request.engine,
      gameData: request.gameData,
      skillGroup: request.skillGroup,
      scenario: request.scenario,
      metrics: <MetricKey, MetricResult>{
        MetricKey.totalDps: MetricResult.measured(
          unit: MetricUnit.dps,
          value: baseline ? 56.84375 : 29.425,
        ),
        MetricKey.manaCost: MetricResult.measured(
          unit: MetricUnit.mana,
          value: baseline ? 12.0 : 10.0,
        ),
      },
    );
  }
}

MvpWorkflow _workflow({
  required Future<String?> Function() pickFile,
  PlannerSaveRepository? repository,
}) {
  return MvpWorkflow(
    pickFile: pickFile,
    engineProvider: _StubEngine.new,
    saveRepository: repository,
    clock: () => DateTime.utc(2026, 12, 30, 18),
  );
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(finder.evaluate().single, alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _selectCharacterSnapshotSource(WidgetTester tester) async {
  final dropdown = find.byKey(const Key('source-selector-dropdown'));
  await Scrollable.ensureVisible(dropdown.evaluate().single, alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(dropdown);
  await tester.pumpAndSettle();
  await tester.tap(
    find.text('Character snapshot (PoB2 XML or share code)').last,
  );
  await tester.pumpAndSettle();
}

Future<void> _applyCurrentReplacement(WidgetTester tester) async {
  await _tapVisible(
    tester,
    find.byKey(const Key('preview-replacement-button')),
  );
  await _tapVisible(tester, find.byKey(const Key('apply-edit-button')));
}

Future<void> _makeDirty(WidgetTester tester) async {
  await _tapVisible(tester, find.byKey(const Key('open-pob2-file-button')));
  await _applyCurrentReplacement(tester);
}

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('psc_source_switch_ui_p02');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  testWidgets(
    'offers only implemented sources and explains unavailable choices',
    (WidgetTester tester) async {
      final workflow = _workflow(pickFile: () async => _fixtureA);
      await tester.pumpWidget(PscApp(workflow: workflow));

      expect(find.byKey(const Key('source-switcher-panel')), findsOneWidget);
      expect(find.textContaining('Unavailable now:'), findsOneWidget);
      expect(
        find.textContaining(
          'New plan creation is added with passive tree editing in P09.',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('Guide file import is added in P05.'),
        findsOneWidget,
      );
      final dropdown = tester.widget<DropdownButton<PlannerSourceOption>>(
        find.byKey(const Key('source-selector-dropdown')),
      );
      final items = dropdown.items!;
      expect(items, hasLength(PlannerSourceOption.values.length));
      final enabledByOption = <PlannerSourceOption, bool>{
        for (final item in items) item.value!: item.enabled,
      };
      expect(enabledByOption[PlannerSourceOption.characterSnapshot], isTrue);
      expect(enabledByOption[PlannerSourceOption.newPassiveTree], isFalse);
      expect(enabledByOption[PlannerSourceOption.guideFile], isFalse);
      expect(find.text('No active plan.'), findsOneWidget);
    },
  );

  testWidgets('switches sources cleanly through the source selector', (
    WidgetTester tester,
  ) async {
    var calls = 0;
    final paths = <String>[_fixtureA, _fixtureB];
    final workflow = _workflow(pickFile: () async => paths[calls++]);
    await tester.pumpWidget(PscApp(workflow: workflow));

    await _selectCharacterSnapshotSource(tester);
    expect(calls, 1);
    expect(find.byKey(const Key('pending-source-switch')), findsNothing);
    expect(find.text('pob2_apply_undo_fixture.xml'), findsOneWidget);
    expect(find.text('Current plan has no unsaved edits.'), findsOneWidget);

    await _selectCharacterSnapshotSource(tester);
    expect(calls, 2);
    expect(find.byKey(const Key('pending-source-switch')), findsNothing);
    expect(find.text('pob2_workflow_fixture.xml'), findsOneWidget);
    expect(find.text('Current plan has no unsaved edits.'), findsOneWidget);
    expect(find.text('No applied edits'), findsOneWidget);
  });

  testWidgets(
    'dirty source switch Cancel preserves the source and working edits',
    (WidgetTester tester) async {
      var calls = 0;
      final workflow = _workflow(
        pickFile: () async {
          calls += 1;
          return calls == 1 ? _fixtureA : _fixtureB;
        },
      );
      await tester.pumpWidget(PscApp(workflow: workflow));
      await _makeDirty(tester);
      final workingId = workflow.state.plan!.working.id.value;
      expect(find.text('Current plan has unsaved edits.'), findsOneWidget);
      expect(
        find.textContaining('Working revision $workingId'),
        findsOneWidget,
      );

      await _selectCharacterSnapshotSource(tester);

      expect(calls, 1);
      expect(find.byKey(const Key('pending-source-switch')), findsOneWidget);
      expect(find.text('Unsaved changes'), findsOneWidget);
      expect(find.byKey(const Key('switch-save-button')), findsOneWidget);
      expect(find.byKey(const Key('switch-discard-button')), findsOneWidget);
      expect(find.byKey(const Key('switch-cancel-button')), findsOneWidget);

      await _tapVisible(tester, find.byKey(const Key('switch-cancel-button')));

      expect(find.byKey(const Key('pending-source-switch')), findsNothing);
      expect(calls, 1);
      expect(find.text('pob2_apply_undo_fixture.xml'), findsOneWidget);
      expect(
        find.textContaining('Working revision $workingId'),
        findsOneWidget,
      );
      expect(find.text('1 applied edit'), findsOneWidget);
      expect(find.text('Current plan has unsaved edits.'), findsOneWidget);
    },
  );

  testWidgets(
    'dirty Discard keeps edits on import failure, then switches on success',
    (WidgetTester tester) async {
      var calls = 0;
      final workflow = _workflow(
        pickFile: () async {
          calls += 1;
          if (calls == 1) {
            return _fixtureA;
          }
          if (calls == 2) {
            return _missingPath;
          }
          return _fixtureB;
        },
      );
      await tester.pumpWidget(PscApp(workflow: workflow));
      await _makeDirty(tester);
      final workingId = workflow.state.plan!.working.id.value;

      await _selectCharacterSnapshotSource(tester);
      await _tapVisible(tester, find.byKey(const Key('switch-discard-button')));

      expect(calls, 2);
      expect(find.byKey(const Key('import-error')), findsOneWidget);
      expect(find.textContaining('Could not read PoB2 file'), findsOneWidget);
      expect(find.byKey(const Key('pending-source-switch')), findsNothing);
      expect(find.text('pob2_apply_undo_fixture.xml'), findsOneWidget);
      expect(
        find.textContaining('Working revision $workingId'),
        findsOneWidget,
      );
      expect(find.text('1 applied edit'), findsOneWidget);
      expect(find.text('Current plan has unsaved edits.'), findsOneWidget);

      await _selectCharacterSnapshotSource(tester);
      await _tapVisible(tester, find.byKey(const Key('switch-discard-button')));

      expect(calls, 3);
      expect(find.byKey(const Key('import-error')), findsNothing);
      expect(find.text('pob2_workflow_fixture.xml'), findsOneWidget);
      expect(find.text('No applied edits'), findsOneWidget);
      expect(find.text('Current plan has no unsaved edits.'), findsOneWidget);
    },
  );

  testWidgets('dirty switch Save failure preserves active source and edits', (
    WidgetTester tester,
  ) async {
    final repository = PlannerSaveRepository(directory: tempDir);
    final workflow = _workflow(
      pickFile: () async => _fixtureA,
      repository: repository,
    );
    await tester.pumpWidget(PscApp(workflow: workflow));
    await _makeDirty(tester);
    final workingId = workflow.state.plan!.working.id.value;

    await _selectCharacterSnapshotSource(tester);
    await _tapVisible(tester, find.byKey(const Key('switch-save-button')));

    expect(find.byKey(const Key('save-error')), findsOneWidget);
    expect(find.textContaining('Save name must not be empty'), findsOneWidget);
    expect(find.byKey(const Key('pending-source-switch')), findsNothing);
    expect(find.text('pob2_apply_undo_fixture.xml'), findsOneWidget);
    expect(find.textContaining('Working revision $workingId'), findsOneWidget);
    expect(find.text('1 applied edit'), findsOneWidget);
    expect(find.text('Current plan has unsaved edits.'), findsOneWidget);
    expect(repository.listSaves(), isEmpty);
  });

  testWidgets(
    'successful save during dirty switch leaves a reopenable prior plan',
    (WidgetTester tester) async {
      var calls = 0;
      final repository = PlannerSaveRepository(directory: tempDir);
      final workflow = _workflow(
        pickFile: () async {
          calls += 1;
          return calls == 1 ? _fixtureA : _fixtureB;
        },
        repository: repository,
      );
      await tester.pumpWidget(PscApp(workflow: workflow));
      await _makeDirty(tester);
      final priorWorkingId = workflow.state.plan!.working.id;

      await _selectCharacterSnapshotSource(tester);
      await tester.enterText(
        find.byKey(const Key('switch-save-name-field')),
        'UI Prior Plan',
      );
      await _tapVisible(tester, find.byKey(const Key('switch-save-button')));

      expect(calls, 2);
      expect(find.byKey(const Key('pending-source-switch')), findsNothing);
      expect(find.text('pob2_workflow_fixture.xml'), findsOneWidget);
      expect(find.text('No applied edits'), findsOneWidget);
      expect(find.text('Current plan has no unsaved edits.'), findsOneWidget);
      expect(find.text('UI Prior Plan'), findsWidgets);
      final saved = repository.listSaves().single;
      expect(saved.name, 'UI Prior Plan');
      expect(
        find.byKey(ValueKey<String>('saved-plan-${saved.id.value}')),
        findsOneWidget,
      );
      final freshRepository = PlannerSaveRepository(directory: tempDir);
      final savedRecord = freshRepository.open(saved.id);
      expect(savedRecord.state.working.id, priorWorkingId);
      expect(
        savedRecord.state.reference.provenance.sourceName,
        'pob2_apply_undo_fixture.xml',
      );
    },
  );

  testWidgets(
    'dirty Reopen prompts; Cancel preserves edits and Save reopens a saved version',
    (WidgetTester tester) async {
      var calls = 0;
      final repository = PlannerSaveRepository(directory: tempDir);
      final workflow = _workflow(
        pickFile: () async {
          calls += 1;
          return calls == 1 ? _fixtureA : _fixtureB;
        },
        repository: repository,
      );
      await tester.pumpWidget(PscApp(workflow: workflow));
      await _tapVisible(tester, find.byKey(const Key('open-pob2-file-button')));
      await tester.enterText(
        find.byKey(const Key('save-name-field')),
        'Plan A',
      );
      await _tapVisible(tester, find.byKey(const Key('save-plan-button')));
      final planAId = workflow.state.currentSave!.id;

      await _selectCharacterSnapshotSource(tester);
      expect(find.text('pob2_workflow_fixture.xml'), findsOneWidget);
      await _applyCurrentReplacement(tester);
      final activeWorkingId = workflow.state.plan!.working.id.value;
      expect(find.text('Current plan has unsaved edits.'), findsOneWidget);
      expect(find.text('1 applied edit'), findsOneWidget);

      final reopenButton = find.byKey(
        ValueKey<String>('reopen-save-${planAId.value}'),
      );
      await _tapVisible(tester, reopenButton);

      expect(find.byKey(const Key('pending-source-switch')), findsOneWidget);
      expect(
        find.textContaining('Reopening saved plan "Plan A"'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Working revision $activeWorkingId'),
        findsOneWidget,
      );
      expect(find.text('1 applied edit'), findsOneWidget);
      expect(find.text('pob2_workflow_fixture.xml'), findsOneWidget);

      await _tapVisible(tester, find.byKey(const Key('switch-cancel-button')));

      expect(find.byKey(const Key('pending-source-switch')), findsNothing);
      expect(
        find.textContaining('Working revision $activeWorkingId'),
        findsOneWidget,
      );
      expect(find.text('1 applied edit'), findsOneWidget);
      expect(find.text('pob2_workflow_fixture.xml'), findsOneWidget);
      expect(find.text('Current plan has unsaved edits.'), findsOneWidget);

      await _tapVisible(tester, reopenButton);
      await tester.enterText(
        find.byKey(const Key('switch-save-name-field')),
        'Plan B Edited',
      );
      await _tapVisible(tester, find.byKey(const Key('switch-save-button')));

      expect(find.byKey(const Key('pending-source-switch')), findsNothing);
      expect(find.text('pob2_apply_undo_fixture.xml'), findsOneWidget);
      expect(find.textContaining('Working revision working-1'), findsOneWidget);
      expect(find.text('No applied edits'), findsOneWidget);
      expect(find.text('Current plan has no unsaved edits.'), findsOneWidget);
      expect(find.text('Plan B Edited'), findsWidgets);
      final freshRepository = PlannerSaveRepository(directory: tempDir);
      final savedB = freshRepository.listSaves().firstWhere(
        (summary) => summary.name == 'Plan B Edited',
      );
      final openedB = freshRepository.open(savedB.id);
      expect(openedB.state.working.id.value, activeWorkingId);
      expect(
        openedB.state.reference.provenance.sourceName,
        'pob2_workflow_fixture.xml',
      );
    },
  );

  testWidgets(
    'dirty Reopen of the current save prompts and Save updates it before reopening',
    (WidgetTester tester) async {
      final repository = PlannerSaveRepository(directory: tempDir);
      final workflow = _workflow(
        pickFile: () async => _fixtureA,
        repository: repository,
      );
      await tester.pumpWidget(PscApp(workflow: workflow));
      await _tapVisible(tester, find.byKey(const Key('open-pob2-file-button')));
      await tester.enterText(
        find.byKey(const Key('save-name-field')),
        'Current Plan',
      );
      await _tapVisible(tester, find.byKey(const Key('save-plan-button')));
      final savedId = workflow.state.currentSave!.id;
      await _applyCurrentReplacement(tester);
      final editedId = workflow.state.plan!.working.id.value;
      expect(find.text('Current plan has unsaved edits.'), findsOneWidget);

      await _tapVisible(
        tester,
        find.byKey(ValueKey<String>('reopen-save-${savedId.value}')),
      );
      expect(find.byKey(const Key('pending-source-switch')), findsOneWidget);
      expect(
        find.textContaining('Reopening saved plan "Current Plan"'),
        findsOneWidget,
      );

      await _tapVisible(tester, find.byKey(const Key('switch-save-button')));

      expect(find.byKey(const Key('pending-source-switch')), findsNothing);
      expect(find.textContaining('Working revision $editedId'), findsOneWidget);
      expect(find.text('No applied edits'), findsOneWidget);
      expect(find.text('Current plan has no unsaved edits.'), findsOneWidget);
      expect(find.textContaining('Current save: Current Plan'), findsOneWidget);
      final freshRepository = PlannerSaveRepository(directory: tempDir);
      final updated = freshRepository.open(savedId);
      expect(updated.name, 'Current Plan');
      expect(updated.state.working.id.value, editedId);
    },
  );

  testWidgets('failed dirty Reopen preserves the active plan and history', (
    WidgetTester tester,
  ) async {
    var calls = 0;
    final repository = PlannerSaveRepository(directory: tempDir);
    final workflow = _workflow(
      pickFile: () async {
        calls += 1;
        return calls == 1 ? _fixtureA : _fixtureB;
      },
      repository: repository,
    );
    await tester.pumpWidget(PscApp(workflow: workflow));
    await _tapVisible(tester, find.byKey(const Key('open-pob2-file-button')));
    await tester.enterText(find.byKey(const Key('save-name-field')), 'Plan A');
    await _tapVisible(tester, find.byKey(const Key('save-plan-button')));
    final planAId = workflow.state.currentSave!.id;

    await _selectCharacterSnapshotSource(tester);
    await _applyCurrentReplacement(tester);
    final activeWorkingId = workflow.state.plan!.working.id.value;
    final planAFile = File(
      '${tempDir.path}${Platform.pathSeparator}${planAId.value}.json',
    );
    planAFile.writeAsStringSync('{broken');

    await _tapVisible(
      tester,
      find.byKey(ValueKey<String>('reopen-save-${planAId.value}')),
    );
    expect(find.byKey(const Key('pending-source-switch')), findsOneWidget);
    await _tapVisible(tester, find.byKey(const Key('switch-discard-button')));

    expect(find.byKey(const Key('load-error')), findsOneWidget);
    expect(find.text('Reopen failed'), findsOneWidget);
    expect(find.byKey(const Key('pending-source-switch')), findsNothing);
    expect(find.text('pob2_workflow_fixture.xml'), findsOneWidget);
    expect(
      find.textContaining('Working revision $activeWorkingId'),
      findsOneWidget,
    );
    expect(find.text('1 applied edit'), findsOneWidget);
    expect(find.text('Current plan has unsaved edits.'), findsOneWidget);
  });
}
