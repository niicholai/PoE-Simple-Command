import 'package:flutter_test/flutter_test.dart';
import 'package:psc/calculator.dart';
import 'package:psc/planner.dart';

const String _completeFixturePath = 'test/fixtures/pob2_apply_undo_fixture.xml';
const String _partialFixturePath =
    'test/fixtures/pob2_import_partial_fixture.xml';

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
    clock: () => DateTime.utc(2026, 12, 30, 12),
  );
}

void main() {
  group('P04 skill group selection', () {
    test(
      'imports a partial fixture with the first available skill group',
      () async {
        final workflow = _workflow(_partialFixturePath, _RecordingEngine());

        await workflow.openFile();

        expect(workflow.state.error, isNull);
        expect(workflow.state.plan, isNotNull);
        expect(
          workflow.state.plan!.selectedSkillGroupId,
          SkillGroupId('skill-group-1'),
        );
        expect(workflow.state.plan!.working.snapshot.skillGroups, hasLength(1));
        final slot = workflow.state.plan!.working.snapshot.findSlot(
          SlotId('slot-1'),
        )!;
        expect(slot.itemId, '77');
        expect(slot.itemName, isNull);
      },
    );

    test(
      'selecting a skill group updates choices and preview context',
      () async {
        final engine = _RecordingEngine();
        final workflow = _workflow(_completeFixturePath, engine);
        await workflow.openFile();
        expect(
          workflow.state.plan!.selectedSkillGroupId,
          SkillGroupId('skill-group-3'),
        );

        workflow.selectSkillGroup('skill-group-1');

        expect(
          workflow.state.plan!.selectedSkillGroupId,
          SkillGroupId('skill-group-1'),
        );
        expect(
          workflow.state.targetChoices.map((choice) => choice.displayName),
          containsAll(<String>['Multishot I', 'Magnified Area I']),
        );
        expect(
          workflow.state.replacementChoices.map((choice) => choice.displayName),
          contains('Prolonged Duration I'),
        );

        workflow.selectSkillGroup('missing-skill-group');
        expect(
          workflow.state.plan!.selectedSkillGroupId,
          SkillGroupId('skill-group-1'),
        );

        await workflow.previewSelectedReplacement();

        expect(engine.requests, hasLength(2));
        expect(engine.requests[0].skillGroup.index, 1);
        expect(engine.requests[1].skillGroup.index, 1);
        expect(
          workflow.state.preview!.edit.skillGroupId,
          SkillGroupId('skill-group-1'),
        );
      },
    );
  });
}
