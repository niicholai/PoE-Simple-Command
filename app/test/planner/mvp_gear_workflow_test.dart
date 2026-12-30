import 'package:flutter_test/flutter_test.dart';
import 'package:psc/calculator.dart';
import 'package:psc/planner.dart';

const String _gearFixture = 'test/fixtures/pob2_gear_fixture.xml';

class _StubEngine implements CalculatorEngine {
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
          value: baseline ? 100 : 80,
        ),
        MetricKey.manaCost: MetricResult.measured(
          unit: MetricUnit.mana,
          value: baseline ? 10 : 8,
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

void main() {
  group('P06 gear replacement workflow', () {
    test(
      'previews, applies, and undoes a gear replacement preserving reference',
      () async {
        final engine = _StubEngine();
        final workflow = _workflow(engine);
        await workflow.openFile();
        final referenceSlot = workflow.state.plan!.reference.revision.snapshot
            .findSlot(SlotId('slot-1'))!;
        final workingSlot = workflow.state.plan!.working.snapshot.findSlot(
          SlotId('slot-1'),
        )!;
        expect(referenceSlot.itemName, 'Alpha Blade');
        expect(workingSlot.itemName, 'Alpha Blade');

        workflow.selectGearSlot('slot-1');
        workflow.selectGearCandidateSlot('slot-2');
        await workflow.previewSelectedGearReplacement();

        expect(workflow.state.error, isNull);
        expect(workflow.state.gearPreview, isNotNull);
        expect(engine.requests, hasLength(2));
        expect(workflow.state.gearPreview!.deltaFor(MetricKey.totalDps), -20);

        workflow.applyPreviewedGearEdit();

        expect(workflow.state.error, isNull);
        expect(workflow.state.history.length, 1);
        expect(workflow.state.hasUnsavedEdits, isTrue);
        expect(workflow.state.gearPreview, isNull);
        expect(workflow.state.selectedGearCandidateSlotId, isNull);
        expect(
          workflow.state.plan!.working.snapshot
              .findSlot(SlotId('slot-1'))!
              .itemName,
          'Beta Blade',
        );
        expect(
          workflow.state.plan!.reference.revision.snapshot
              .findSlot(SlotId('slot-1'))!
              .itemName,
          'Alpha Blade',
        );

        workflow.undoLastEdit();

        expect(workflow.state.error, isNull);
        expect(workflow.state.history.isEmpty, isTrue);
        expect(workflow.state.hasUnsavedEdits, isFalse);
        expect(
          workflow.state.plan!.working.snapshot
              .findSlot(SlotId('slot-1'))!
              .itemName,
          'Alpha Blade',
        );
        expect(
          workflow.state.plan!.reference.revision.snapshot
              .findSlot(SlotId('slot-1'))!
              .itemName,
          'Alpha Blade',
        );
      },
    );

    test('explains why an illegal slot assignment cannot be applied', () async {
      final engine = _StubEngine();
      final workflow = _workflow(engine);
      await workflow.openFile();
      final workingId = workflow.state.plan!.working.id;

      workflow.selectGearSlot('slot-3');
      workflow.selectGearCandidateSlot('slot-1');
      await workflow.previewSelectedGearReplacement();

      expect(
        workflow.state.error?.kind,
        MvpWorkflowErrorKind.calculationFailed,
      );
      expect(workflow.state.error?.title, 'Calculation failed');
      expect(
        workflow.state.error?.message,
        allOf(
          contains('Alpha Blade'),
          contains('weapon item'),
          contains('slot "Helmet"'),
        ),
      );
      expect(workflow.state.gearPreview, isNull);
      expect(workflow.state.plan!.working.id, workingId);
      expect(workflow.state.history.isEmpty, isTrue);
      expect(engine.requests, isEmpty);
    });
  });
}
