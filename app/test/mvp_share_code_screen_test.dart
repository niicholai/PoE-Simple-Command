import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:psc/calculator.dart';
import 'package:psc/main.dart';
import 'package:psc/planner.dart';

const String _fixturePath = 'test/fixtures/pob2_workflow_fixture.xml';
const String _fixtureCodePath = 'test/fixtures/pob2_workflow_fixture.sharecode';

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

MvpWorkflow _workflow() {
  return MvpWorkflow(
    pickFile: () async => _fixturePath,
    engineProvider: _StubEngine.new,
    clock: () => DateTime.utc(2026, 12, 30, 18),
  );
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(finder.evaluate().single, alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _importShareCode(WidgetTester tester, String code) async {
  final field = find.byKey(const Key('share-code-field'));
  await Scrollable.ensureVisible(field.evaluate().single, alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.enterText(field, code);
  await _tapVisible(tester, find.byKey(const Key('import-share-code-button')));
}

void main() {
  testWidgets('imports a pasted share code through the character entry point', (
    WidgetTester tester,
  ) async {
    final workflow = _workflow();
    await tester.pumpWidget(PscApp(workflow: workflow));

    expect(find.byKey(const Key('share-code-panel')), findsOneWidget);

    await _importShareCode(tester, File(_fixtureCodePath).readAsStringSync());

    expect(find.byKey(const Key('import-error')), findsNothing);
    expect(find.byKey(const Key('source-panel')), findsOneWidget);
    expect(find.text('PoB2 share code'), findsWidgets);
    expect(find.text('Essence Drain (skill group 3)'), findsOneWidget);
    expect(find.textContaining('Prolonged Duration I'), findsWidgets);
  });

  testWidgets('invalid share codes preserve the active plan', (
    WidgetTester tester,
  ) async {
    final workflow = _workflow();
    await tester.pumpWidget(PscApp(workflow: workflow));
    await _importShareCode(tester, File(_fixtureCodePath).readAsStringSync());
    final plan = workflow.state.plan;

    await _importShareCode(tester, 'not a valid share code!');

    expect(find.byKey(const Key('import-error')), findsOneWidget);
    expect(find.text('Import failed'), findsOneWidget);
    expect(find.byKey(const Key('source-panel')), findsOneWidget);
    expect(find.text('Essence Drain (skill group 3)'), findsOneWidget);
    expect(workflow.state.plan, same(plan));
  });

  testWidgets('dirty share-code import prompts and Cancel preserves edits', (
    WidgetTester tester,
  ) async {
    final workflow = _workflow();
    await tester.pumpWidget(PscApp(workflow: workflow));
    await _tapVisible(tester, find.byKey(const Key('open-pob2-file-button')));
    await _tapVisible(
      tester,
      find.byKey(const Key('preview-replacement-button')),
    );
    await _tapVisible(tester, find.byKey(const Key('apply-edit-button')));
    final plan = workflow.state.plan;
    final history = workflow.state.history;

    await _importShareCode(tester, File(_fixtureCodePath).readAsStringSync());

    expect(find.byKey(const Key('pending-source-switch')), findsOneWidget);
    expect(
      find.textContaining('Importing the PoB2 share code'),
      findsOneWidget,
    );
    await _tapVisible(tester, find.byKey(const Key('switch-cancel-button')));

    expect(find.byKey(const Key('pending-source-switch')), findsNothing);
    expect(workflow.state.plan, same(plan));
    expect(workflow.state.history, same(history));
  });

  testWidgets('invalid retry invalidates the earlier queued share code', (
    WidgetTester tester,
  ) async {
    final workflow = _workflow();
    await tester.pumpWidget(PscApp(workflow: workflow));
    await _tapVisible(tester, find.byKey(const Key('open-pob2-file-button')));
    await _tapVisible(
      tester,
      find.byKey(const Key('preview-replacement-button')),
    );
    await _tapVisible(tester, find.byKey(const Key('apply-edit-button')));
    final plan = workflow.state.plan;
    final history = workflow.state.history;

    await _importShareCode(tester, File(_fixtureCodePath).readAsStringSync());
    expect(find.byKey(const Key('pending-source-switch')), findsOneWidget);

    await _importShareCode(tester, 'not a valid share code!');

    expect(find.byKey(const Key('import-error')), findsOneWidget);
    expect(find.byKey(const Key('pending-source-switch')), findsNothing);
    expect(find.byKey(const Key('switch-discard-button')), findsNothing);
    expect(workflow.state.hasPendingPlanChange, isFalse);
    expect(workflow.state.plan, same(plan));
    expect(workflow.state.history, same(history));
  });
}
