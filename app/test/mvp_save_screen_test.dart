import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:psc/calculator.dart';
import 'package:psc/main.dart';
import 'package:psc/planner.dart';
import 'package:psc/save.dart';

const String _fixturePath = 'test/fixtures/pob2_workflow_fixture.xml';

class _ImmediateEngine implements CalculatorEngine {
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

MvpWorkflow _workflow(PlannerSaveRepository repository, {String? pickPath}) {
  return MvpWorkflow(
    pickFile: () async => pickPath,
    engineProvider: _ImmediateEngine.new,
    saveRepository: repository,
    clock: () => DateTime.utc(2026, 12, 30, 14),
  );
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(finder.evaluate().single, alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('psc_mvp_save_ui_w09');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  testWidgets(
    'saves a named plan, reopens it in a fresh screen, and repeats preview',
    (WidgetTester tester) async {
      final repository = PlannerSaveRepository(directory: tempDir);
      final firstWorkflow = _workflow(repository, pickPath: _fixturePath);
      await tester.pumpWidget(PscApp(workflow: firstWorkflow));

      expect(find.byKey(const Key('save-panel')), findsOneWidget);
      expect(find.byKey(const Key('no-saved-plans')), findsOneWidget);

      await _tapVisible(tester, find.byKey(const Key('open-pob2-file-button')));
      expect(find.text('Essence Drain (skill group 3)'), findsOneWidget);

      await _tapVisible(
        tester,
        find.byKey(const Key('preview-replacement-button')),
      );
      expect(find.text('56.844'), findsOneWidget);
      expect(find.text('29.425'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('save-name-field')),
        'Saved UI Plan',
      );
      await _tapVisible(tester, find.byKey(const Key('save-plan-button')));

      final savedId = firstWorkflow.state.currentSave!.id;
      expect(find.byKey(const Key('current-save')), findsOneWidget);
      expect(
        find.textContaining('Current save: Saved UI Plan'),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey<String>('saved-plan-${savedId.value}')),
        findsOneWidget,
      );
      expect(find.textContaining(savedId.value), findsWidgets);
      expect(find.text('56.844'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      final reopenedWorkflow = _workflow(repository);
      await tester.pumpWidget(PscApp(workflow: reopenedWorkflow));
      expect(find.byKey(const Key('no-saved-plans')), findsNothing);
      expect(find.text('Saved UI Plan'), findsOneWidget);
      expect(find.textContaining(savedId.value), findsOneWidget);
      expect(find.text('Essence Drain (skill group 3)'), findsNothing);

      await _tapVisible(
        tester,
        find.byKey(ValueKey<String>('reopen-save-${savedId.value}')),
      );
      expect(find.byKey(const Key('source-panel')), findsOneWidget);
      expect(find.text('pob2_workflow_fixture.xml'), findsOneWidget);
      expect(find.text('Essence Drain (skill group 3)'), findsOneWidget);
      expect(
        find.textContaining('Current save: Saved UI Plan'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('preview-panel')), findsNothing);

      await _tapVisible(
        tester,
        find.byKey(const Key('preview-replacement-button')),
      );
      expect(find.byKey(const Key('preview-panel')), findsOneWidget);
      expect(find.text('56.844'), findsOneWidget);
      expect(find.text('29.425'), findsOneWidget);
      expect(find.text('-27.419'), findsOneWidget);
      expect(find.textContaining('Pinnacle, area level 82'), findsOneWidget);
      expect(
        find.textContaining('Engine 0.28.1, game data 1_0'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'shows a save failure while preserving the plan and readable saves',
    (WidgetTester tester) async {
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
      final workflow = _workflow(repository, pickPath: _fixturePath);
      await tester.pumpWidget(PscApp(workflow: workflow));
      await _tapVisible(tester, find.byKey(const Key('open-pob2-file-button')));
      await _tapVisible(
        tester,
        find.byKey(const Key('preview-replacement-button')),
      );
      await tester.enterText(
        find.byKey(const Key('save-name-field')),
        'Readable UI Save',
      );
      await _tapVisible(tester, find.byKey(const Key('save-plan-button')));
      final firstId = workflow.state.currentSave!.id;

      failNextWrite = true;
      await tester.enterText(
        find.byKey(const Key('save-name-field')),
        'Failed UI Save',
      );
      await _tapVisible(tester, find.byKey(const Key('save-plan-button')));

      expect(find.byKey(const Key('save-error')), findsOneWidget);
      expect(find.text('Save failed'), findsOneWidget);
      expect(find.textContaining('Could not write saved plan'), findsOneWidget);
      expect(
        find.textContaining('Current save: Readable UI Save'),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey<String>('saved-plan-${firstId.value}')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('source-panel')), findsOneWidget);
      expect(find.byKey(const Key('preview-panel')), findsOneWidget);
      expect(repository.listSaves().map((summary) => summary.id), [firstId]);
    },
  );

  testWidgets('shows a name conflict without overwriting the saved plan', (
    WidgetTester tester,
  ) async {
    final repository = PlannerSaveRepository(directory: tempDir);
    final workflow = _workflow(repository, pickPath: _fixturePath);
    await tester.pumpWidget(PscApp(workflow: workflow));
    await _tapVisible(tester, find.byKey(const Key('open-pob2-file-button')));
    await tester.enterText(
      find.byKey(const Key('save-name-field')),
      'Duplicate Name',
    );
    await _tapVisible(tester, find.byKey(const Key('save-plan-button')));
    final firstId = workflow.state.currentSave!.id;

    await tester.enterText(
      find.byKey(const Key('save-name-field')),
      '  duplicate name  ',
    );
    await _tapVisible(tester, find.byKey(const Key('save-plan-button')));

    expect(find.byKey(const Key('save-error')), findsOneWidget);
    expect(find.textContaining('already exists'), findsOneWidget);
    expect(find.textContaining('Current save: Duplicate Name'), findsOneWidget);
    expect(repository.listSaves().map((summary) => summary.id), [firstId]);
    expect(find.byKey(const Key('source-panel')), findsOneWidget);
  });
}
