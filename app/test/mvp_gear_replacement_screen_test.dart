import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:psc/calculator.dart';
import 'package:psc/main.dart';
import 'package:psc/planner.dart';

const String _gearFixture = 'test/fixtures/pob2_gear_fixture.xml';

class _StubEngine implements CalculatorEngine {
  _StubEngine({this.candidateDps = 80, this.candidateMana = 8});

  final double candidateDps;
  final double candidateMana;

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
          value: baseline ? 100 : candidateDps,
        ),
        MetricKey.manaCost: MetricResult.measured(
          unit: MetricUnit.mana,
          value: baseline ? 10 : candidateMana,
        ),
      },
    );
  }
}

MvpWorkflow _workflow(CalculatorEngine engine) {
  return MvpWorkflow(
    pickFile: () async => _gearFixture,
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

Future<void> _chooseDropdown(
  WidgetTester tester,
  String key,
  String optionText,
) async {
  await _tapVisible(tester, find.byKey(Key(key)));
  await tester.tap(find.text(optionText).last);
  await tester.pumpAndSettle();
}

Future<void> _selectGearReplacement(
  WidgetTester tester, {
  required String targetSlot,
  required String candidate,
}) async {
  await _chooseDropdown(tester, 'gear-slot-dropdown', targetSlot);
  await _chooseDropdown(tester, 'gear-candidate-dropdown', candidate);
}

Finder _gearSlotTitle(String text) {
  return find.descendant(
    of: find.byKey(const ValueKey<String>('gear-slot-slot-1')),
    matching: find.text(text),
  );
}

void main() {
  testWidgets(
    'previews, applies, preserves reference, and undoes gear change',
    (WidgetTester tester) async {
      final workflow = _workflow(_StubEngine());
      await tester.pumpWidget(PscApp(workflow: workflow));
      await _openFixture(tester);

      expect(find.byKey(const Key('gear-replacement-panel')), findsOneWidget);
      expect(_gearSlotTitle('Weapon 1: Alpha Blade'), findsOneWidget);

      await _selectGearReplacement(
        tester,
        targetSlot: 'Weapon 1: Alpha Blade',
        candidate: 'Beta Blade (Weapon 2)',
      );
      await _tapVisible(tester, find.byKey(const Key('gear-preview-button')));

      expect(find.byKey(const Key('gear-preview-panel')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('gear-metric-row-totalDps')),
          matching: find.text('-20'),
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('Weapon 1: Alpha Blade -> Beta Blade'),
        findsOneWidget,
      );

      await _tapVisible(
        tester,
        find.byKey(const Key('apply-gear-edit-button')),
      );

      expect(workflow.state.history.length, 1);
      expect(find.byKey(const Key('gear-preview-panel')), findsNothing);
      expect(find.text('1 applied edit'), findsOneWidget);
      expect(
        find.textContaining('Replace Weapon 1: Alpha Blade -> Beta Blade'),
        findsWidgets,
      );
      expect(_gearSlotTitle('Weapon 1: Beta Blade'), findsOneWidget);

      await _tapVisible(
        tester,
        find.byKey(const Key('snapshot-view-imported')),
      );
      expect(_gearSlotTitle('Weapon 1: Alpha Blade'), findsOneWidget);
      expect(_gearSlotTitle('Weapon 1: Beta Blade'), findsNothing);
      expect(
        workflow.state.plan!.reference.revision.snapshot
            .findSlot(SlotId('slot-1'))!
            .itemName,
        'Alpha Blade',
      );

      await _tapVisible(tester, find.byKey(const Key('snapshot-view-working')));
      await _tapVisible(tester, find.byKey(const Key('undo-edit-button')));
      expect(find.text('No applied edits'), findsOneWidget);
      expect(_gearSlotTitle('Weapon 1: Alpha Blade'), findsOneWidget);
      expect(_gearSlotTitle('Weapon 1: Beta Blade'), findsNothing);
    },
  );

  testWidgets('explains an illegal slot assignment without applying', (
    WidgetTester tester,
  ) async {
    final workflow = _workflow(_StubEngine());
    await tester.pumpWidget(PscApp(workflow: workflow));
    await _openFixture(tester);

    await _selectGearReplacement(
      tester,
      targetSlot: 'Helmet: Empty slot',
      candidate: 'Alpha Blade (Weapon 1)',
    );
    await _tapVisible(tester, find.byKey(const Key('gear-preview-button')));

    expect(find.byKey(const Key('calculation-error')), findsOneWidget);
    expect(find.text('Calculation failed'), findsOneWidget);
    expect(
      find.textContaining('cannot be assigned to slot "Helmet"'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('gear-preview-panel')), findsNothing);
    expect(find.text('No applied edits'), findsOneWidget);
    expect(workflow.state.history.isEmpty, isTrue);
  });

  testWidgets('shows zero delta for an unchanged metric', (
    WidgetTester tester,
  ) async {
    final workflow = _workflow(
      _StubEngine(candidateDps: 100, candidateMana: 10),
    );
    await tester.pumpWidget(PscApp(workflow: workflow));
    await _openFixture(tester);

    await _selectGearReplacement(
      tester,
      targetSlot: 'Weapon 1: Alpha Blade',
      candidate: 'Beta Blade (Weapon 2)',
    );
    await _tapVisible(tester, find.byKey(const Key('gear-preview-button')));

    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('gear-metric-row-totalDps')),
        matching: find.text('0 (unchanged)'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('gear-metric-row-manaCost')),
        matching: find.text('0 (unchanged)'),
      ),
      findsOneWidget,
    );
  });
}
