import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psc/calculator.dart';
import 'package:psc/planner.dart';
import 'package:psc/save.dart';

const String _fixturePath = 'test/fixtures/pob2_workflow_fixture.xml';

class _ImmediateEngine implements CalculatorEngine {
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
  PlannerSaveRepository repository, {
  String? pickPath,
  CalculatorEngine? engine,
}) {
  return MvpWorkflow(
    pickFile: () async => pickPath,
    engineProvider: () => engine ?? _ImmediateEngine(),
    saveRepository: repository,
    clock: () => DateTime.utc(2026, 12, 30, 14),
  );
}

void main() {
  group('MVP workflow save and reopen', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('psc_mvp_save_w09');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test(
      'saves and reopens context and preview output through fresh state',
      () async {
        final repository = PlannerSaveRepository(directory: tempDir);
        final first = _workflow(repository, pickPath: _fixturePath);
        await first.openFile();
        await first.previewSelectedReplacement();
        final originalPlan = first.state.plan!;
        final originalPreview = first.state.preview!;
        final originalXml = originalPlan.reference.revision.input.xml;
        final originalWorkingXml = originalPlan.working.input.xml;

        first.saveCurrentPlan('Saved Essence Drain');
        final saved = first.state.currentSave!;
        expect(first.state.error, isNull);
        expect(first.state.savedPlans, hasLength(1));
        expect(first.state.savedPlans.single.id, saved.id);
        expect(first.state.preview, isNotNull);

        final reopenedWorkflow = _workflow(repository);
        expect(reopenedWorkflow.state.savedPlans, hasLength(1));
        expect(
          reopenedWorkflow.state.savedPlans.single.name,
          'Saved Essence Drain',
        );
        reopenedWorkflow.openSavedPlan(saved.id);

        expect(reopenedWorkflow.state.error, isNull);
        expect(reopenedWorkflow.state.currentSave?.id, saved.id);
        expect(reopenedWorkflow.state.preview, isNull);
        final reopenedPlan = reopenedWorkflow.state.plan!;
        expect(reopenedPlan.reference.revision.input.xml, originalXml);
        expect(reopenedPlan.working.input.xml, originalWorkingXml);
        expect(
          reopenedPlan.selectedSkillGroupId,
          originalPlan.selectedSkillGroupId,
        );
        expect(reopenedPlan.scenario.enemyPreset, 'Pinnacle');
        expect(reopenedPlan.scenario.areaLevel, 82);
        expect(reopenedPlan.engine.version, '0.28.1');
        expect(reopenedPlan.gameData.version, '1_0');
        expect(
          reopenedPlan.reference.provenance.sourceName,
          'pob2_workflow_fixture.xml',
        );
        expect(
          reopenedWorkflow.state.selectedTarget?.displayName,
          'Prolonged Duration I',
        );
        expect(
          reopenedWorkflow.state.selectedReplacement?.displayName,
          'Multishot I',
        );

        final engine = _ImmediateEngine();
        final previewWorkflow = _workflow(repository, engine: engine);
        previewWorkflow.openSavedPlan(saved.id);
        await previewWorkflow.previewSelectedReplacement();

        final reopenedPreview = previewWorkflow.state.preview!;
        expect(
          reopenedPreview.baselineReply.metrics[MetricKey.totalDps]!.value,
          originalPreview.baselineReply.metrics[MetricKey.totalDps]!.value,
        );
        expect(
          reopenedPreview.candidateReply.metrics[MetricKey.totalDps]!.value,
          originalPreview.candidateReply.metrics[MetricKey.totalDps]!.value,
        );
        expect(
          reopenedPreview.baselineReply.metrics[MetricKey.manaCost]!.value,
          originalPreview.baselineReply.metrics[MetricKey.manaCost]!.value,
        );
        expect(
          reopenedPreview.candidateReply.metrics[MetricKey.manaCost]!.value,
          originalPreview.candidateReply.metrics[MetricKey.manaCost]!.value,
        );
        expect(
          reopenedPreview.deltaFor(MetricKey.totalDps),
          originalPreview.deltaFor(MetricKey.totalDps),
        );
        expect(
          reopenedPreview.deltaFor(MetricKey.manaCost),
          originalPreview.deltaFor(MetricKey.manaCost),
        );
        expect(engine.requests, hasLength(2));
        expect(engine.requests[0].scenario.enemyPreset, 'Pinnacle');
        expect(engine.requests[0].scenario.areaLevel, 82);
        expect(
          engine.requests[1].buildRevision,
          startsWith('working-1-candidate-'),
        );
      },
    );

    test(
      'reports name conflicts without changing the active plan or preview',
      () async {
        final repository = PlannerSaveRepository(directory: tempDir);
        final workflow = _workflow(repository, pickPath: _fixturePath);
        await workflow.openFile();
        await workflow.previewSelectedReplacement();
        workflow.saveCurrentPlan('Unique Name');
        final previousPlan = workflow.state.plan;
        final previousPreview = workflow.state.preview;
        final previousSave = workflow.state.currentSave;

        workflow.saveCurrentPlan(' unique name ');

        expect(workflow.state.error?.kind, MvpWorkflowErrorKind.saveFailed);
        expect(workflow.state.error?.title, 'Save failed');
        expect(workflow.state.error?.message, contains('already exists'));
        expect(identical(workflow.state.plan, previousPlan), isTrue);
        expect(identical(workflow.state.preview, previousPreview), isTrue);
        expect(workflow.state.currentSave?.id, previousSave?.id);
        expect(workflow.state.savedPlans, hasLength(1));
        expect(repository.listSaves(), hasLength(1));
      },
    );

    test(
      'keeps the active plan and readable saves when writing fails',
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
        final workflow = _workflow(repository, pickPath: _fixturePath);
        await workflow.openFile();
        await workflow.previewSelectedReplacement();
        workflow.saveCurrentPlan('Readable Save');
        final previousPlan = workflow.state.plan;
        final previousPreview = workflow.state.preview;
        final firstSave = workflow.state.currentSave!;

        failNextWrite = true;
        workflow.saveCurrentPlan('Failed Save');

        expect(workflow.state.error?.kind, MvpWorkflowErrorKind.saveFailed);
        expect(workflow.state.error?.message, contains('Could not write'));
        expect(identical(workflow.state.plan, previousPlan), isTrue);
        expect(identical(workflow.state.preview, previousPreview), isTrue);
        expect(workflow.state.currentSave?.id, firstSave.id);
        expect(workflow.state.savedPlans.map((summary) => summary.id), [
          firstSave.id,
        ]);
        expect(repository.open(firstSave.id).name, 'Readable Save');
      },
    );

    test(
      'preserves the plan and preview when reopening an unreadable save fails',
      () async {
        final repository = PlannerSaveRepository(directory: tempDir);
        final workflow = _workflow(repository, pickPath: _fixturePath);
        await workflow.openFile();
        await workflow.previewSelectedReplacement();
        workflow.saveCurrentPlan('Will Break');
        final savedId = workflow.state.currentSave!.id;
        final savedFile = File(
          '${tempDir.path}${Platform.pathSeparator}${savedId.value}.json',
        );
        savedFile.writeAsStringSync('{broken');
        final previousPlan = workflow.state.plan;
        final previousPreview = workflow.state.preview;
        final previousSave = workflow.state.currentSave;

        workflow.openSavedPlan(savedId);

        expect(workflow.state.error?.kind, MvpWorkflowErrorKind.loadFailed);
        expect(workflow.state.error?.title, 'Reopen failed');
        expect(workflow.state.error?.message, isNotNull);
        expect(identical(workflow.state.plan, previousPlan), isTrue);
        expect(identical(workflow.state.preview, previousPreview), isTrue);
        expect(workflow.state.currentSave?.id, previousSave?.id);
      },
    );
  });
}
