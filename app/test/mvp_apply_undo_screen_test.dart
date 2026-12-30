import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:psc/calculator.dart';
import 'package:psc/main.dart';
import 'package:psc/planner.dart';

const String _fixturePath = 'test/fixtures/pob2_apply_undo_fixture.xml';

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
    clock: () => DateTime.utc(2026, 12, 30, 17),
  );
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(finder.evaluate().single, alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('applies a previewed replacement and undoes it from the screen', (
    WidgetTester tester,
  ) async {
    final workflow = _workflow();
    await tester.pumpWidget(PscApp(workflow: workflow));
    await _tapVisible(tester, find.byKey(const Key('open-pob2-file-button')));
    expect(find.byKey(const Key('edit-history-panel')), findsOneWidget);
    expect(find.text('No applied edits'), findsOneWidget);
    final undoButton = tester.widget<OutlinedButton>(
      find.byKey(const Key('undo-edit-button')),
    );
    expect(undoButton.onPressed, isNull);

    await _tapVisible(
      tester,
      find.byKey(const Key('preview-replacement-button')),
    );
    expect(find.byKey(const Key('preview-panel')), findsOneWidget);
    await _tapVisible(tester, find.byKey(const Key('apply-edit-button')));

    final appliedId = workflow.state.plan!.working.id.value;
    expect(find.byKey(const Key('preview-panel')), findsNothing);
    expect(find.textContaining('Working revision $appliedId'), findsOneWidget);
    expect(find.textContaining('(reference reference-1)'), findsOneWidget);
    expect(find.text('1 applied edit'), findsOneWidget);
    expect(
      find.text(
        '1. Replace Prolonged Duration I with Multishot I ($appliedId)',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Undo: Replace Prolonged Duration I with Multishot I'),
      findsOneWidget,
    );
    expect(workflow.canUndoEdit, isTrue);

    await _tapVisible(tester, find.byKey(const Key('undo-edit-button')));

    expect(find.textContaining('Working revision working-1'), findsOneWidget);
    expect(find.textContaining('(reference reference-1)'), findsOneWidget);
    expect(find.text('No applied edits'), findsOneWidget);
    final undoAfter = tester.widget<OutlinedButton>(
      find.byKey(const Key('undo-edit-button')),
    );
    expect(undoAfter.onPressed, isNull);
    expect(workflow.canUndoEdit, isFalse);
  });
}
