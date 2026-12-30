import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psc/calculator.dart';
import 'package:psc/planner.dart';
import 'package:psc/save.dart';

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

MvpWorkflow _workflow({PlannerSaveRepository? repository}) {
  return MvpWorkflow(
    pickFile: () async => _fixturePath,
    engineProvider: _StubEngine.new,
    saveRepository: repository,
    clock: () => DateTime.utc(2026, 12, 30, 17),
  );
}

void main() {
  group('MVP workflow apply and undo', () {
    test('applies a previewed edit, tracks history, and undoes it', () async {
      final workflow = _workflow();
      await workflow.openFile();
      final originalWorking = workflow.state.plan!.working;
      final referenceXml = workflow.state.plan!.reference.revision.input.xml;
      await workflow.previewSelectedReplacement();
      final preview = workflow.state.preview!;
      expect(workflow.canUndoEdit, isFalse);

      workflow.applyPreviewedEdit();

      expect(workflow.state.error, isNull);
      expect(workflow.state.preview, isNull);
      expect(workflow.state.plan!.working.id, preview.candidateRevision.id);
      expect(workflow.state.plan!.working.parentId, originalWorking.id);
      expect(workflow.state.plan!.reference.revision.input.xml, referenceXml);
      expect(workflow.state.history.length, 1);
      expect(
        workflow.state.history.nextUndo?.label,
        'Replace Prolonged Duration I with Multishot I',
      );
      expect(workflow.canUndoEdit, isTrue);
      expect(
        workflow.state.plan!.working.snapshot
            .findSkillGroup(workflow.state.plan!.selectedSkillGroupId!)!
            .supports
            .map((gem) => gem.displayName)
            .toList(),
        ['Multishot I', 'Swift Affliction I'],
      );

      workflow.undoLastEdit();

      expect(workflow.state.error, isNull);
      expect(workflow.state.plan!.working.id, originalWorking.id);
      expect(workflow.state.plan!.working.input.xml, originalWorking.input.xml);
      expect(workflow.state.plan!.reference.revision.input.xml, referenceXml);
      expect(workflow.state.history.isEmpty, isTrue);
      expect(workflow.canUndoEdit, isFalse);
      expect(
        workflow.state.plan!.working.snapshot
            .findSkillGroup(workflow.state.plan!.selectedSkillGroupId!)!
            .supports
            .map((gem) => gem.displayName)
            .toList(),
        ['Prolonged Duration I', 'Swift Affliction I'],
      );

      workflow.undoLastEdit();
      expect(workflow.state.error?.kind, MvpWorkflowErrorKind.editFailed);
      expect(workflow.state.error?.title, 'Undo failed');
      expect(workflow.state.history.isEmpty, isTrue);
      expect(workflow.state.plan!.working.id, originalWorking.id);
    });

    test(
      'reports apply failures without changing the preview or history',
      () async {
        final workflow = _workflow();
        await workflow.openFile();
        final planBefore = workflow.state.plan;

        workflow.applyPreviewedEdit();

        expect(workflow.state.error?.kind, MvpWorkflowErrorKind.editFailed);
        expect(workflow.state.error?.title, 'Apply failed');
        expect(workflow.state.plan, same(planBefore));
        expect(workflow.state.history.isEmpty, isTrue);
      },
    );

    test(
      'saves the applied working revision and reopens it in a fresh repository',
      () async {
        final tempDir = Directory.systemTemp.createTempSync(
          'psc_apply_save_p01',
        );
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });
        final repository = PlannerSaveRepository(directory: tempDir);
        final workflow = _workflow(repository: repository);
        await workflow.openFile();
        final referenceXml = workflow.state.plan!.reference.revision.input.xml;
        await workflow.previewSelectedReplacement();
        final appliedId = workflow.state.preview!.candidateRevision.id;
        workflow.applyPreviewedEdit();
        workflow.saveCurrentPlan('Applied Plan');
        final saved = workflow.state.currentSave!;
        expect(workflow.state.history.length, 1);

        final freshWorkflow = _workflow(
          repository: PlannerSaveRepository(directory: tempDir),
        );
        freshWorkflow.openSavedPlan(saved.id);

        expect(freshWorkflow.state.error, isNull);
        expect(freshWorkflow.state.plan!.working.id, appliedId);
        expect(
          freshWorkflow.state.plan!.working.parentId,
          RevisionId('working-1'),
        );
        expect(
          freshWorkflow.state.plan!.reference.revision.input.xml,
          referenceXml,
        );
        expect(freshWorkflow.state.history.isEmpty, isTrue);
        expect(freshWorkflow.state.targetChoices, isNotEmpty);
      },
    );
  });
}
