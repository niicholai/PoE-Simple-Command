import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psc/calculator.dart';
import 'package:psc/planner.dart';
import 'package:psc/save.dart';

const String _fixtureA = 'test/fixtures/pob2_apply_undo_fixture.xml';
const String _fixtureB = 'test/fixtures/pob2_workflow_fixture.xml';
const String _missingPath = 'test/fixtures/does_not_exist_p02.xml';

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

Future<MvpWorkflow> _dirtyWorkflow({
  required Future<String?> Function() pickFile,
  PlannerSaveRepository? repository,
}) async {
  final workflow = _workflow(pickFile: pickFile, repository: repository);
  await workflow.openFile();
  await workflow.previewSelectedReplacement();
  workflow.applyPreviewedEdit();
  expect(workflow.state.hasUnsavedEdits, isTrue);
  expect(workflow.state.history.length, 1);
  return workflow;
}

void main() {
  group('MVP source switching and dirty-state protection', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('psc_source_switch_p02');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test(
      'switches cleanly without prompting when there are no unsaved edits',
      () async {
        var calls = 0;
        final paths = <String>[_fixtureA, _fixtureB];
        final workflow = _workflow(pickFile: () async => paths[calls++]);
        await workflow.openFile();
        expect(workflow.state.hasUnsavedEdits, isFalse);
        expect(
          workflow.state.plan!.reference.provenance.sourceName,
          'pob2_apply_undo_fixture.xml',
        );

        await workflow.requestSourceSwitch(
          PlannerSourceOption.characterSnapshot,
        );

        expect(calls, 2);
        expect(workflow.state.pendingSourceSwitch, isNull);
        expect(workflow.state.error, isNull);
        expect(
          workflow.state.plan!.reference.provenance.sourceName,
          'pob2_workflow_fixture.xml',
        );
        expect(workflow.state.history.isEmpty, isTrue);
        expect(workflow.state.hasUnsavedEdits, isFalse);
      },
    );

    test(
      'cancel preserves the active source, working edits, and history',
      () async {
        var calls = 0;
        final workflow = await _dirtyWorkflow(
          pickFile: () async {
            calls += 1;
            return calls == 1 ? _fixtureA : _fixtureB;
          },
        );
        final workingId = workflow.state.plan!.working.id;
        final workingXml = workflow.state.plan!.working.input.xml;
        final historyBefore = workflow.state.history;

        await workflow.requestSourceSwitch(
          PlannerSourceOption.characterSnapshot,
        );

        expect(
          workflow.state.pendingSourceSwitch,
          PlannerSourceOption.characterSnapshot,
        );
        expect(calls, 1);
        workflow.cancelPendingSourceSwitch();

        expect(workflow.state.pendingSourceSwitch, isNull);
        expect(workflow.state.plan!.working.id, workingId);
        expect(workflow.state.plan!.working.input.xml, workingXml);
        expect(
          workflow.state.plan!.reference.provenance.sourceName,
          'pob2_apply_undo_fixture.xml',
        );
        expect(workflow.state.history.length, historyBefore.length);
        expect(
          workflow.state.history.nextUndo?.label,
          historyBefore.nextUndo?.label,
        );
        expect(workflow.state.hasUnsavedEdits, isTrue);
      },
    );

    test(
      'unavailable sources explain why they are disabled and preserve work',
      () async {
        var calls = 0;
        final workflow = await _dirtyWorkflow(
          pickFile: () async {
            calls += 1;
            return _fixtureA;
          },
        );
        final workingId = workflow.state.plan!.working.id;

        for (final option in <PlannerSourceOption>[
          PlannerSourceOption.newPassiveTree,
          PlannerSourceOption.guideFile,
        ]) {
          await workflow.requestSourceSwitch(option);
          expect(
            workflow.state.error?.kind,
            MvpWorkflowErrorKind.sourceUnavailable,
          );
          expect(workflow.state.error?.title, 'Source unavailable');
          expect(
            workflow.state.error?.message,
            contains(option.unavailableReason),
          );
          expect(workflow.state.pendingSourceSwitch, isNull);
          expect(workflow.state.plan!.working.id, workingId);
          expect(workflow.state.history.length, 1);
          expect(workflow.state.hasUnsavedEdits, isTrue);
        }
        expect(calls, 1);
      },
    );

    test('discard switches after a successful import and keeps edits if import fails', () async {
      var calls = 0;
      final workflow = await _dirtyWorkflow(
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
      final workingId = workflow.state.plan!.working.id;
      final workingXml = workflow.state.plan!.working.input.xml;

      await workflow.requestSourceSwitch(PlannerSourceOption.characterSnapshot);
      expect(workflow.state.pendingSourceSwitch, isNotNull);
      await workflow.discardAndSwitchSource();

      expect(calls, 2);
      expect(workflow.state.error?.kind, MvpWorkflowErrorKind.importFailed);
      expect(
        workflow.state.error?.message,
        contains('Could not read PoB2 file'),
      );
      expect(workflow.state.pendingSourceSwitch, isNull);
      expect(workflow.state.plan!.working.id, workingId);
      expect(workflow.state.plan!.working.input.xml, workingXml);
      expect(
        workflow.state.plan!.reference.provenance.sourceName,
        'pob2_apply_undo_fixture.xml',
      );
      expect(workflow.state.history.length, 1);
      expect(workflow.state.hasUnsavedEdits, isTrue);

      await workflow.requestSourceSwitch(PlannerSourceOption.characterSnapshot);
      await workflow.discardAndSwitchSource();

      expect(calls, 3);
      expect(workflow.state.error, isNull);
      expect(workflow.state.pendingSourceSwitch, isNull);
      expect(
        workflow.state.plan!.reference.provenance.sourceName,
        'pob2_workflow_fixture.xml',
      );
      expect(workflow.state.history.isEmpty, isTrue);
      expect(workflow.state.hasUnsavedEdits, isFalse);
    });

    test(
      'failed save before switch preserves the active source and working edits',
      () async {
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
        final workflow = await _dirtyWorkflow(
          pickFile: () async => _fixtureA,
          repository: repository,
        );
        workflow.saveCurrentPlan('Prior Saved');
        final priorSave = workflow.state.currentSave!;
        final priorSavedWorkingId = workflow.state.plan!.working.id;
        // Make the active working revision dirty relative to the saved plan.
        await workflow.previewSelectedReplacement();
        workflow.applyPreviewedEdit();
        expect(workflow.state.hasUnsavedEdits, isTrue);
        final workingId = workflow.state.plan!.working.id;
        final workingXml = workflow.state.plan!.working.input.xml;

        await workflow.requestSourceSwitch(
          PlannerSourceOption.characterSnapshot,
        );
        expect(workflow.state.pendingSourceSwitch, isNotNull);
        failNextWrite = true;
        await workflow.saveAndSwitchSource('Prior Saved');

        expect(workflow.state.error?.kind, MvpWorkflowErrorKind.saveFailed);
        expect(workflow.state.error?.title, 'Save failed');
        expect(workflow.state.error?.message, contains('Could not write'));
        expect(workflow.state.pendingSourceSwitch, isNull);
        expect(workflow.state.plan!.working.id, workingId);
        expect(workflow.state.plan!.working.input.xml, workingXml);
        expect(
          workflow.state.plan!.reference.provenance.sourceName,
          'pob2_apply_undo_fixture.xml',
        );
        expect(workflow.state.hasUnsavedEdits, isTrue);
        final freshRepository = PlannerSaveRepository(directory: tempDir);
        final saved = freshRepository.open(priorSave.id);
        expect(saved.name, 'Prior Saved');
        expect(saved.state.working.id, priorSavedWorkingId);
        expect(workflow.state.plan!.working.id, isNot(priorSavedWorkingId));
      },
    );

    test(
      'failed save with an empty name keeps the active plan intact',
      () async {
        final repository = PlannerSaveRepository(directory: tempDir);
        final workflow = await _dirtyWorkflow(
          pickFile: () async => _fixtureA,
          repository: repository,
        );
        final workingId = workflow.state.plan!.working.id;

        await workflow.requestSourceSwitch(
          PlannerSourceOption.characterSnapshot,
        );
        await workflow.saveAndSwitchSource('   ');

        expect(workflow.state.error?.kind, MvpWorkflowErrorKind.saveFailed);
        expect(
          workflow.state.error?.message,
          contains('Save name must not be empty'),
        );
        expect(workflow.state.pendingSourceSwitch, isNull);
        expect(workflow.state.plan!.working.id, workingId);
        expect(workflow.state.history.length, 1);
        expect(workflow.state.hasUnsavedEdits, isTrue);
        expect(repository.listSaves(), isEmpty);
      },
    );

    test(
      'successful save before switch leaves a reopenable prior plan',
      () async {
        var calls = 0;
        final repository = PlannerSaveRepository(directory: tempDir);
        final workflow = await _dirtyWorkflow(
          pickFile: () async {
            calls += 1;
            return calls == 1 ? _fixtureA : _fixtureB;
          },
          repository: repository,
        );
        final priorWorkingId = workflow.state.plan!.working.id;
        final priorXml = workflow.state.plan!.working.input.xml;

        await workflow.requestSourceSwitch(
          PlannerSourceOption.characterSnapshot,
        );
        await workflow.saveAndSwitchSource('Prior Plan');

        expect(calls, 2);
        expect(workflow.state.error, isNull);
        expect(workflow.state.pendingSourceSwitch, isNull);
        expect(
          workflow.state.plan!.reference.provenance.sourceName,
          'pob2_workflow_fixture.xml',
        );
        expect(workflow.state.currentSave, isNull);
        expect(workflow.state.history.isEmpty, isTrue);
        expect(workflow.state.hasUnsavedEdits, isFalse);
        expect(
          workflow.state.savedPlans.map((summary) => summary.name),
          contains('Prior Plan'),
        );
        final savedSummary = workflow.state.savedPlans.firstWhere(
          (summary) => summary.name == 'Prior Plan',
        );

        final freshRepository = PlannerSaveRepository(directory: tempDir);
        final saved = freshRepository.open(savedSummary.id);
        expect(saved.state.working.id, priorWorkingId);
        expect(saved.state.working.input.xml, priorXml);
        expect(
          saved.state.reference.provenance.sourceName,
          'pob2_apply_undo_fixture.xml',
        );
        final reopenedWorkflow = _workflow(
          pickFile: () async => null,
          repository: freshRepository,
        );
        reopenedWorkflow.openSavedPlan(saved.id);
        expect(reopenedWorkflow.state.error, isNull);
        expect(reopenedWorkflow.state.plan!.working.id, priorWorkingId);
        expect(reopenedWorkflow.state.plan!.working.input.xml, priorXml);
      },
    );

    test('successful update before a failed import preserves saved edits and source', () async {
      var calls = 0;
      final repository = PlannerSaveRepository(directory: tempDir);
      final workflow = _workflow(
        pickFile: () async {
          calls += 1;
          if (calls == 1) {
            return _fixtureA;
          }
          return _missingPath;
        },
        repository: repository,
      );
      await workflow.openFile();
      workflow.saveCurrentPlan('Existing Plan');
      final existingId = workflow.state.currentSave!.id;
      await workflow.previewSelectedReplacement();
      workflow.applyPreviewedEdit();
      final appliedId = workflow.state.plan!.working.id;
      final appliedXml = workflow.state.plan!.working.input.xml;

      await workflow.requestSourceSwitch(PlannerSourceOption.characterSnapshot);
      await workflow.saveAndSwitchSource('Existing Plan');

      expect(calls, 2);
      expect(workflow.state.error?.kind, MvpWorkflowErrorKind.importFailed);
      expect(workflow.state.pendingSourceSwitch, isNull);
      expect(workflow.state.plan!.working.id, appliedId);
      expect(workflow.state.plan!.working.input.xml, appliedXml);
      expect(
        workflow.state.plan!.reference.provenance.sourceName,
        'pob2_apply_undo_fixture.xml',
      );
      expect(workflow.state.currentSave?.id, existingId);
      expect(workflow.state.history.length, 1);
      expect(workflow.state.hasUnsavedEdits, isFalse);

      final freshRepository = PlannerSaveRepository(directory: tempDir);
      final updated = freshRepository.open(existingId);
      expect(updated.name, 'Existing Plan');
      expect(updated.state.working.id, appliedId);
      expect(updated.state.working.input.xml, appliedXml);
    });

    test('dirty reopen of the current save prompts and Save updates then reopens it', () async {
      final repository = PlannerSaveRepository(directory: tempDir);
      final workflow = _workflow(
        pickFile: () async => _fixtureA,
        repository: repository,
      );
      await workflow.openFile();
      workflow.saveCurrentPlan('Plan A');
      final saved = workflow.state.currentSave!;
      await workflow.previewSelectedReplacement();
      workflow.applyPreviewedEdit();
      final editedId = workflow.state.plan!.working.id;

      workflow.openSavedPlan(saved.id);

      expect(workflow.state.pendingReopenSaveId, saved.id);
      expect(workflow.state.pendingSourceSwitch, isNull);
      expect(workflow.state.plan!.working.id, editedId);
      expect(workflow.state.history.length, 1);
      expect(workflow.state.hasUnsavedEdits, isTrue);
      expect(
        workflow.state.plan!.reference.provenance.sourceName,
        'pob2_apply_undo_fixture.xml',
      );

      workflow.cancelPendingSourceSwitch();
      expect(workflow.state.hasPendingPlanChange, isFalse);
      expect(workflow.state.plan!.working.id, editedId);
      expect(workflow.state.history.length, 1);
      expect(workflow.state.hasUnsavedEdits, isTrue);

      workflow.openSavedPlan(saved.id);
      await workflow.saveAndSwitchSource('Plan A');

      expect(workflow.state.error, isNull);
      expect(workflow.state.hasPendingPlanChange, isFalse);
      expect(workflow.state.plan!.working.id, editedId);
      expect(workflow.state.currentSave?.id, saved.id);
      expect(workflow.state.history.isEmpty, isTrue);
      expect(workflow.state.hasUnsavedEdits, isFalse);
      final freshRepository = PlannerSaveRepository(directory: tempDir);
      final updated = freshRepository.open(saved.id);
      expect(updated.name, 'Plan A');
      expect(updated.state.working.id, editedId);
    });

    test('dirty reopen Save preserves the edited active plan as a new reopenable save', () async {
      var calls = 0;
      final repository = PlannerSaveRepository(directory: tempDir);
      final workflow = _workflow(
        pickFile: () async {
          calls += 1;
          return calls == 1 ? _fixtureA : _fixtureB;
        },
        repository: repository,
      );
      await workflow.openFile();
      workflow.saveCurrentPlan('Plan A');
      final planA = workflow.state.currentSave!;
      await workflow.requestSourceSwitch(PlannerSourceOption.characterSnapshot);
      expect(
        workflow.state.plan!.reference.provenance.sourceName,
        'pob2_workflow_fixture.xml',
      );
      await workflow.previewSelectedReplacement();
      workflow.applyPreviewedEdit();
      final editedBId = workflow.state.plan!.working.id;
      final editedBXml = workflow.state.plan!.working.input.xml;

      workflow.openSavedPlan(planA.id);
      expect(workflow.state.pendingReopenSaveId, planA.id);
      expect(workflow.state.plan!.working.id, editedBId);

      await workflow.saveAndSwitchSource('Plan B Edited');

      expect(workflow.state.error, isNull);
      expect(workflow.state.hasPendingPlanChange, isFalse);
      expect(
        workflow.state.plan!.reference.provenance.sourceName,
        'pob2_apply_undo_fixture.xml',
      );
      expect(workflow.state.currentSave?.id, planA.id);
      expect(workflow.state.plan!.working.id, RevisionId('working-1'));
      expect(workflow.state.history.isEmpty, isTrue);
      expect(workflow.state.hasUnsavedEdits, isFalse);
      final freshRepository = PlannerSaveRepository(directory: tempDir);
      final savedB = freshRepository.listSaves().firstWhere(
        (summary) => summary.name == 'Plan B Edited',
      );
      final openedB = freshRepository.open(savedB.id);
      expect(openedB.state.working.id, editedBId);
      expect(openedB.state.working.input.xml, editedBXml);
      expect(
        openedB.state.reference.provenance.sourceName,
        'pob2_workflow_fixture.xml',
      );
    });

    test(
      'dirty reopen Discard loads the saved plan and drops the active edits',
      () async {
        var calls = 0;
        final repository = PlannerSaveRepository(directory: tempDir);
        final workflow = _workflow(
          pickFile: () async {
            calls += 1;
            return calls == 1 ? _fixtureA : _fixtureB;
          },
          repository: repository,
        );
        await workflow.openFile();
        workflow.saveCurrentPlan('Plan A');
        final planA = workflow.state.currentSave!;
        await workflow.requestSourceSwitch(
          PlannerSourceOption.characterSnapshot,
        );
        await workflow.previewSelectedReplacement();
        workflow.applyPreviewedEdit();
        expect(workflow.state.hasUnsavedEdits, isTrue);

        workflow.openSavedPlan(planA.id);
        expect(workflow.state.pendingReopenSaveId, planA.id);
        await workflow.discardAndSwitchSource();

        expect(workflow.state.error, isNull);
        expect(workflow.state.hasPendingPlanChange, isFalse);
        expect(workflow.state.currentSave?.id, planA.id);
        expect(
          workflow.state.plan!.reference.provenance.sourceName,
          'pob2_apply_undo_fixture.xml',
        );
        expect(workflow.state.plan!.working.id, RevisionId('working-1'));
        expect(workflow.state.history.isEmpty, isTrue);
        expect(workflow.state.hasUnsavedEdits, isFalse);
      },
    );

    test('failed dirty reopen preserves the active plan and history', () async {
      var calls = 0;
      final repository = PlannerSaveRepository(directory: tempDir);
      final workflow = _workflow(
        pickFile: () async {
          calls += 1;
          return calls == 1 ? _fixtureA : _fixtureB;
        },
        repository: repository,
      );
      await workflow.openFile();
      workflow.saveCurrentPlan('Plan A');
      final planA = workflow.state.currentSave!;
      await workflow.requestSourceSwitch(PlannerSourceOption.characterSnapshot);
      await workflow.previewSelectedReplacement();
      workflow.applyPreviewedEdit();
      final activeWorkingId = workflow.state.plan!.working.id;
      final activeXml = workflow.state.plan!.working.input.xml;
      final planAFile = File(
        '${tempDir.path}${Platform.pathSeparator}${planA.id.value}.json',
      );
      planAFile.writeAsStringSync('{broken');

      workflow.openSavedPlan(planA.id);
      expect(workflow.state.pendingReopenSaveId, planA.id);
      await workflow.discardAndSwitchSource();

      expect(workflow.state.error?.kind, MvpWorkflowErrorKind.loadFailed);
      expect(workflow.state.error?.title, 'Reopen failed');
      expect(workflow.state.hasPendingPlanChange, isFalse);
      expect(workflow.state.plan!.working.id, activeWorkingId);
      expect(workflow.state.plan!.working.input.xml, activeXml);
      expect(
        workflow.state.plan!.reference.provenance.sourceName,
        'pob2_workflow_fixture.xml',
      );
      expect(workflow.state.history.length, 1);
      expect(workflow.state.hasUnsavedEdits, isTrue);
    });
  });
}
