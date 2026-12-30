import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:psc/calculator.dart';
import 'package:psc/main.dart';
import 'package:psc/planner.dart';
import 'package:psc/save.dart';

const String _completeFixture = 'test/fixtures/pob2_import_fixture.xml';
const String _applyUndoFixture = 'test/fixtures/pob2_apply_undo_fixture.xml';
const String _partialFixture = 'test/fixtures/pob2_import_partial_fixture.xml';
const String _noSkillsFixture =
    'test/fixtures/pob2_import_no_skills_fixture.xml';
const String _emptySkillsFixture =
    'test/fixtures/pob2_import_empty_skills_fixture.xml';
const String _unknownSlotFixture =
    'test/fixtures/pob2_import_unknown_slot_fixture.xml';

class _RecordingEngine implements CalculatorEngine {
  final List<CalculatorRequest> requests = <CalculatorRequest>[];

  @override
  Future<CalculatorReply> evaluate(CalculatorRequest request) async {
    requests.add(request);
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

MvpWorkflow _workflow(String fixturePath, CalculatorEngine engine) {
  return MvpWorkflow(
    pickFile: () async => fixturePath,
    engineProvider: () => engine,
    clock: () => DateTime.utc(2026, 12, 30, 18),
  );
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(finder.evaluate().single, alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _openFixture(WidgetTester tester) async {
  await _tapVisible(tester, find.byKey(const Key('open-pob2-file-button')));
}

void main() {
  testWidgets('shows complete gear, item stats, and labeled snapshot views', (
    WidgetTester tester,
  ) async {
    final workflow = _workflow(_completeFixture, _RecordingEngine());
    await tester.pumpWidget(PscApp(workflow: workflow));
    await _openFixture(tester);

    expect(find.byKey(const Key('character-inspection-panel')), findsOneWidget);
    expect(find.byKey(const Key('snapshot-view-label')), findsOneWidget);
    expect(find.text('View: Working plan'), findsOneWidget);
    expect(find.text('Gear data: Available'), findsOneWidget);
    expect(find.text('Skills data: Available'), findsOneWidget);

    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('gear-slot-slot-1')),
        matching: find.text('Weapon 1: Test Quill'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('gear-slot-slot-2')),
        matching: find.text('Empty slot'),
      ),
      findsOneWidget,
    );

    await _tapVisible(
      tester,
      find.byKey(const ValueKey<String>('gear-slot-slot-1')),
    );
    expect(
      find.byKey(const ValueKey<String>('gear-item-text-slot-1')),
      findsOneWidget,
    );
    expect(find.textContaining('Rarity: UNIQUE'), findsOneWidget);
    expect(find.textContaining('Withered Wand'), findsOneWidget);

    await _tapVisible(tester, find.byKey(const Key('snapshot-view-imported')));
    expect(find.text('View: Imported reference'), findsOneWidget);
    await _tapVisible(tester, find.byKey(const Key('snapshot-view-working')));
    expect(find.text('View: Working plan'), findsOneWidget);

    final group3 = find.byKey(const ValueKey<String>('skill-group-row-3'));
    expect(
      find.descendant(
        of: group3,
        matching: find.textContaining('Essence Drain'),
      ),
      findsWidgets,
    );
    expect(
      find.descendant(
        of: group3,
        matching: find.textContaining('Prolonged Duration I'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: group3,
        matching: find.textContaining('Swift Affliction I'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'shows partial fixture data and distinguishes unavailable items',
    (WidgetTester tester) async {
      final workflow = _workflow(_partialFixture, _RecordingEngine());
      await tester.pumpWidget(PscApp(workflow: workflow));
      await _openFixture(tester);

      expect(find.byKey(const Key('import-error')), findsNothing);
      expect(
        find.byKey(const Key('character-inspection-panel')),
        findsOneWidget,
      );
      expect(find.text('Gear data: Partial'), findsOneWidget);
      expect(find.text('Skills data: Partial'), findsOneWidget);
      expect(find.text('Empty slot'), findsNothing);
      expect(
        find.textContaining('Item details unavailable (item id 77)'),
        findsOneWidget,
      );

      final group1 = find.byKey(const ValueKey<String>('skill-group-row-1'));
      expect(
        find.descendant(of: group1, matching: find.textContaining('Contagion')),
        findsWidgets,
      );
      expect(
        find.descendant(of: group1, matching: find.text('Supports: none')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'shows gear without comparison skill for absent and known-empty skills',
    (WidgetTester tester) async {
      final absentWorkflow = _workflow(_noSkillsFixture, _RecordingEngine());
      await tester.pumpWidget(PscApp(workflow: absentWorkflow));
      await _openFixture(tester);

      expect(find.byKey(const Key('import-error')), findsNothing);
      expect(absentWorkflow.state.plan!.selectedSkillGroupId, isNull);
      expect(find.text('No comparison skill selected'), findsOneWidget);
      expect(find.text('Skills data: Unavailable'), findsOneWidget);
      expect(
        find.text('Skills section unavailable in this source.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.byKey(const Key('preview-replacement-button')),
            )
            .onPressed,
        isNull,
      );
      expect(find.textContaining('Weapon 1: Test Quill'), findsOneWidget);

      final emptyWorkflow = _workflow(_emptySkillsFixture, _RecordingEngine());
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(PscApp(workflow: emptyWorkflow));
      await _openFixture(tester);

      expect(find.byKey(const Key('import-error')), findsNothing);
      expect(emptyWorkflow.state.plan!.selectedSkillGroupId, isNull);
      expect(find.text('Skills data: Available'), findsOneWidget);
      expect(
        find.text('No active skill groups were imported.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.byKey(const Key('preview-replacement-button')),
            )
            .onPressed,
        isNull,
      );
    },
  );

  testWidgets('keeps unknown slot content distinct from an empty slot', (
    WidgetTester tester,
  ) async {
    final workflow = _workflow(_unknownSlotFixture, _RecordingEngine());
    await tester.pumpWidget(PscApp(workflow: workflow));
    await _openFixture(tester);

    expect(find.text('Gear data: Partial'), findsOneWidget);
    final unknownSlot = find.byKey(const ValueKey<String>('gear-slot-slot-1'));
    final emptySlot = find.byKey(const ValueKey<String>('gear-slot-slot-2'));
    expect(
      find.descendant(
        of: unknownSlot,
        matching: find.text('Slot content unavailable (item id missing)'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: emptySlot, matching: find.text('Empty slot')),
      findsOneWidget,
    );
  });

  testWidgets('selection-only change prompts Reopen and returning clears it', (
    WidgetTester tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('psc_p04_ui_selection');
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });
    final repository = PlannerSaveRepository(directory: tempDir);
    final workflow = MvpWorkflow(
      pickFile: () async => _applyUndoFixture,
      engineProvider: _RecordingEngine.new,
      saveRepository: repository,
      clock: () => DateTime.utc(2026, 12, 30, 18),
    );
    await tester.pumpWidget(PscApp(workflow: workflow));
    await _openFixture(tester);
    workflow.saveCurrentPlan('Saved Plan');
    await tester.pumpAndSettle();
    final savedId = workflow.state.currentSave!.id;

    await _tapVisible(
      tester,
      find.byKey(const ValueKey<String>('select-skill-group-1')),
    );
    expect(workflow.state.hasUnsavedEdits, isTrue);

    await _tapVisible(
      tester,
      find.byKey(ValueKey<String>('reopen-save-${savedId.value}')),
    );
    expect(find.byKey(const Key('pending-source-switch')), findsOneWidget);
    expect(
      find.textContaining('Reopening saved plan "Saved Plan"'),
      findsOneWidget,
    );
    await _tapVisible(tester, find.byKey(const Key('switch-cancel-button')));
    expect(find.byKey(const Key('pending-source-switch')), findsNothing);
    expect(workflow.state.plan!.selectedSkillGroupId!.value, 'skill-group-1');

    await _tapVisible(
      tester,
      find.byKey(const ValueKey<String>('select-skill-group-3')),
    );
    expect(workflow.state.hasUnsavedEdits, isFalse);
    await _tapVisible(
      tester,
      find.byKey(ValueKey<String>('reopen-save-${savedId.value}')),
    );
    expect(find.byKey(const Key('pending-source-switch')), findsNothing);
    expect(workflow.state.plan!.selectedSkillGroupId!.value, 'skill-group-3');
  });

  testWidgets('selecting a skill group changes the W07 preview context', (
    WidgetTester tester,
  ) async {
    final engine = _RecordingEngine();
    final workflow = _workflow(_applyUndoFixture, engine);
    await tester.pumpWidget(PscApp(workflow: workflow));
    await _openFixture(tester);

    expect(find.text('Essence Drain (skill group 3)'), findsOneWidget);

    await _tapVisible(
      tester,
      find.byKey(const ValueKey<String>('select-skill-group-1')),
    );

    expect(workflow.state.plan!.selectedSkillGroupId!.value, 'skill-group-1');
    expect(find.text('Chaos Bolt (skill group 1)'), findsOneWidget);
    expect(find.text('Selected for comparisons'), findsOneWidget);

    await _tapVisible(
      tester,
      find.byKey(const Key('preview-replacement-button')),
    );

    expect(engine.requests, hasLength(2));
    expect(engine.requests[0].skillGroup.index, 1);
    expect(engine.requests[1].skillGroup.index, 1);
    expect(workflow.state.preview!.edit.skillGroupId.value, 'skill-group-1');
    expect(find.byKey(const Key('preview-panel')), findsOneWidget);
  });
}
