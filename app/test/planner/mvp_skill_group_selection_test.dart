import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psc/calculator.dart';
import 'package:psc/planner.dart';
import 'package:psc/save.dart';

const String _completeFixturePath = 'test/fixtures/pob2_apply_undo_fixture.xml';
const String _partialFixturePath =
    'test/fixtures/pob2_import_partial_fixture.xml';
const String _noSkillsFixturePath =
    'test/fixtures/pob2_import_no_skills_fixture.xml';
const String _emptySkillsFixturePath =
    'test/fixtures/pob2_import_empty_skills_fixture.xml';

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

MvpWorkflow _workflow(
  String fixturePath,
  CalculatorEngine engine, {
  PlannerSaveRepository? repository,
}) {
  return MvpWorkflow(
    pickFile: () async => fixturePath,
    engineProvider: () => engine,
    saveRepository: repository,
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
      'selection-only changes prompt before reopen and source switching',
      () async {
        final tempDir = Directory.systemTemp.createTempSync(
          'psc_p04_selection',
        );
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });
        final repository = PlannerSaveRepository(directory: tempDir);
        final workflow = _workflow(
          _completeFixturePath,
          _RecordingEngine(),
          repository: repository,
        );
        await workflow.openFile();
        workflow.saveCurrentPlan('Saved Plan');
        final savedId = workflow.state.currentSave!.id;
        expect(workflow.state.hasUnsavedEdits, isFalse);

        workflow.selectSkillGroup('skill-group-1');
        expect(workflow.state.hasUnsavedEdits, isTrue);

        workflow.openSavedPlan(savedId);
        expect(workflow.state.pendingReopenSaveId, savedId);
        expect(workflow.state.hasPendingPlanChange, isTrue);
        workflow.cancelPendingSourceSwitch();

        await workflow.requestSourceSwitch(
          PlannerSourceOption.characterSnapshot,
        );
        expect(workflow.state.pendingSourceSwitch, isNotNull);
        expect(
          workflow.state.plan!.selectedSkillGroupId!.value,
          'skill-group-1',
        );
        workflow.cancelPendingSourceSwitch();

        workflow.selectSkillGroup('skill-group-3');
        expect(workflow.state.hasUnsavedEdits, isFalse);
        workflow.openSavedPlan(savedId);
        expect(workflow.state.hasPendingPlanChange, isFalse);
        expect(workflow.state.error, isNull);
        expect(
          workflow.state.plan!.selectedSkillGroupId,
          SkillGroupId('skill-group-3'),
        );
      },
    );

    test(
      'opens snapshots without comparison skill for absent and empty skills',
      () async {
        for (final fixture in <String>[
          _noSkillsFixturePath,
          _emptySkillsFixturePath,
        ]) {
          final workflow = _workflow(fixture, _RecordingEngine());
          await workflow.openFile();
          expect(workflow.state.error, isNull);
          expect(workflow.state.plan, isNotNull);
          expect(workflow.state.plan!.selectedSkillGroupId, isNull);
          expect(workflow.state.plan!.working.snapshot.slots, hasLength(2));
          expect(workflow.state.plan!.working.snapshot.skillGroups, isEmpty);
          expect(workflow.state.targetChoices, isEmpty);
          expect(workflow.state.replacementChoices, isEmpty);
        }

        final absentWorkflow = _workflow(
          _noSkillsFixturePath,
          _RecordingEngine(),
        );
        await absentWorkflow.openFile();
        expect(
          absentWorkflow.state.plan!.sourceCoverage.statusOf(
            SourceSection.skills,
          ),
          CoverageStatus.unavailable,
        );

        final emptyWorkflow = _workflow(
          _emptySkillsFixturePath,
          _RecordingEngine(),
        );
        await emptyWorkflow.openFile();
        expect(
          emptyWorkflow.state.plan!.sourceCoverage.statusOf(
            SourceSection.skills,
          ),
          CoverageStatus.available,
        );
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
