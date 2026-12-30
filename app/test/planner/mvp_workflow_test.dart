import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:psc/calculator.dart';
import 'package:psc/planner.dart';

const String _fixturePath = 'test/fixtures/pob2_workflow_fixture.xml';
const String _missingPath = 'test/fixtures/does_not_exist_w08.xml';

class _RecordingEngine implements CalculatorEngine {
  _RecordingEngine(this.replyFor);

  final Future<CalculatorReply> Function(CalculatorRequest) replyFor;
  final List<CalculatorRequest> requests = <CalculatorRequest>[];

  @override
  Future<CalculatorReply> evaluate(CalculatorRequest request) {
    requests.add(request);
    return replyFor(request);
  }
}

class _PendingEvaluation {
  _PendingEvaluation(this.request);

  final CalculatorRequest request;
  final Completer<CalculatorReply> completer = Completer<CalculatorReply>();
}

class _QueuedEngine implements CalculatorEngine {
  final List<_PendingEvaluation> pending = <_PendingEvaluation>[];

  @override
  Future<CalculatorReply> evaluate(CalculatorRequest request) {
    final evaluation = _PendingEvaluation(request);
    pending.add(evaluation);
    return evaluation.completer.future;
  }
}

CalculatorReply _reply(
  CalculatorRequest request, {
  required MetricResult dps,
  required MetricResult mana,
}) {
  return CalculatorReply(
    requestId: request.requestId,
    buildRevision: request.buildRevision,
    engine: request.engine,
    gameData: request.gameData,
    skillGroup: request.skillGroup,
    scenario: request.scenario,
    metrics: <MetricKey, MetricResult>{
      MetricKey.totalDps: dps,
      MetricKey.manaCost: mana,
    },
  );
}

Future<CalculatorReply> _matchingPreviewReply(
  CalculatorRequest request, {
  MetricResult? baselineDps,
  MetricResult? baselineMana,
  MetricResult? candidateDps,
  MetricResult? candidateMana,
}) async {
  final baseline = request.requestId.endsWith('-baseline');
  return _reply(
    request,
    dps:
        (baseline ? baselineDps : candidateDps) ??
        MetricResult.measured(
          unit: MetricUnit.dps,
          value: baseline ? 56.84375 : 29.425,
        ),
    mana:
        (baseline ? baselineMana : candidateMana) ??
        MetricResult.measured(
          unit: MetricUnit.mana,
          value: baseline ? 12.0 : 10.0,
        ),
  );
}

MvpWorkflow _workflow({
  required Future<String?> Function() pickFile,
  required CalculatorEngine Function() engineProvider,
}) {
  return MvpWorkflow(
    pickFile: pickFile,
    engineProvider: engineProvider,
    clock: () => DateTime.utc(2026, 12, 30, 12),
  );
}

void main() {
  group('MVP workflow', () {
    test('imports a fixture and previews the verified replacement', () async {
      final engine = _RecordingEngine(_matchingPreviewReply);
      final workflow = _workflow(
        pickFile: () async => _fixturePath,
        engineProvider: () => engine,
      );

      await workflow.openFile();
      final importedState = workflow.state;
      expect(importedState.phase, MvpWorkflowPhase.idle);
      expect(importedState.error, isNull);
      expect(importedState.selectedPath, _fixturePath);
      expect(importedState.preview, isNull);

      final plan = importedState.plan!;
      expect(plan.reference.provenance.sourceName, 'pob2_workflow_fixture.xml');
      expect(plan.reference.provenance.sourceType, PlannerSourceType.pob2Xml);
      expect(plan.reference.provenance.formatVersion, '0_1');
      expect(
        plan.reference.provenance.importStatus,
        SourceImportStatus.complete,
      );
      expect(
        plan.reference.provenance.importedAt,
        DateTime.utc(2026, 12, 30, 12),
      );
      final selectedGroup = plan.working.snapshot.findSkillGroup(
        plan.selectedSkillGroupId!,
      )!;
      expect(selectedGroup.activeSkill.displayName, 'Essence Drain');
      expect(selectedGroup.index, 3);
      expect(selectedGroup.supports.map((gem) => gem.displayName).toList(), [
        'Prolonged Duration I',
        'Swift Affliction I',
      ]);
      expect(importedState.selectedTarget?.displayName, 'Prolonged Duration I');
      expect(importedState.selectedReplacement?.displayName, 'Multishot I');
      expect(
        importedState.replacementChoices.map((choice) => choice.displayName),
        contains('Multishot I'),
      );

      final workingXml = plan.working.input.xml;
      final referenceXml = plan.reference.revision.input.xml;
      await workflow.previewSelectedReplacement();

      expect(workflow.state.phase, MvpWorkflowPhase.idle);
      expect(workflow.state.error, isNull);
      expect(engine.requests, hasLength(2));
      expect(engine.requests[0].requestId, 'mvp-preview-1-baseline');
      expect(engine.requests[1].requestId, 'mvp-preview-1-candidate');
      expect(engine.requests[0].scenario.enemyPreset, 'Pinnacle');
      expect(engine.requests[0].scenario.areaLevel, 82);
      expect(engine.requests[0].engine.version, '0.28.1');
      expect(engine.requests[0].gameData.version, '1_0');
      expect(engine.requests[0].skillGroup.index, 3);
      expect(engine.requests[1].skillGroup.index, 3);

      final preview = workflow.state.preview!;
      expect(
        preview.baselineReply.metrics[MetricKey.totalDps]!.value,
        56.84375,
      );
      expect(preview.candidateReply.metrics[MetricKey.totalDps]!.value, 29.425);
      expect(preview.baselineReply.metrics[MetricKey.manaCost]!.value, 12.0);
      expect(preview.candidateReply.metrics[MetricKey.manaCost]!.value, 10.0);
      expect(preview.deltaFor(MetricKey.totalDps), closeTo(-27.41875, 1e-9));
      expect(preview.deltaFor(MetricKey.manaCost), -2.0);
      expect(preview.warnings, isEmpty);
      expect(workflow.state.plan!.working.input.xml, workingXml);
      expect(workflow.state.plan!.reference.revision.input.xml, referenceXml);
    });

    test('shows a busy import phase and handles a cancelled picker', () async {
      final picker = Completer<String?>();
      final workflow = _workflow(
        pickFile: () => picker.future,
        engineProvider: () => _RecordingEngine(_matchingPreviewReply),
      );
      final phases = <MvpWorkflowPhase>[];
      workflow.addListener(() {
        phases.add(workflow.state.phase);
      });

      final openFuture = workflow.openFile();
      expect(workflow.state.phase, MvpWorkflowPhase.importing);
      expect(workflow.state.isBusy, isTrue);
      picker.complete(null);
      await openFuture;

      expect(workflow.state.phase, MvpWorkflowPhase.idle);
      expect(workflow.state.plan, isNull);
      expect(workflow.state.error, isNull);
      expect(phases, [MvpWorkflowPhase.importing, MvpWorkflowPhase.idle]);
    });

    test(
      'shows a busy preview phase while both evaluations are pending',
      () async {
        final engine = _QueuedEngine();
        final workflow = _workflow(
          pickFile: () async => _fixturePath,
          engineProvider: () => engine,
        );
        await workflow.openFile();

        final previewFuture = workflow.previewSelectedReplacement();
        expect(workflow.state.phase, MvpWorkflowPhase.previewing);
        expect(workflow.state.isBusy, isTrue);
        expect(engine.pending, hasLength(1));

        engine.pending[0].completer.complete(
          await _matchingPreviewReply(engine.pending[0].request),
        );
        await Future<void>.delayed(Duration.zero);
        expect(workflow.state.phase, MvpWorkflowPhase.previewing);
        expect(engine.pending, hasLength(2));

        engine.pending[1].completer.complete(
          await _matchingPreviewReply(engine.pending[1].request),
        );
        await previewFuture;

        expect(workflow.state.phase, MvpWorkflowPhase.idle);
        expect(workflow.state.preview, isNotNull);
      },
    );

    test('keeps the active plan and preview when an import fails', () async {
      var pickCount = 0;
      final engine = _RecordingEngine(_matchingPreviewReply);
      final workflow = _workflow(
        pickFile: () async {
          pickCount += 1;
          return pickCount == 1 ? _fixturePath : _missingPath;
        },
        engineProvider: () => engine,
      );
      await workflow.openFile();
      await workflow.previewSelectedReplacement();
      final previousPlan = workflow.state.plan;
      final previousPreview = workflow.state.preview;
      final workingXml = previousPlan!.working.input.xml;

      await workflow.openFile();

      expect(workflow.state.phase, MvpWorkflowPhase.idle);
      expect(workflow.state.error?.kind, MvpWorkflowErrorKind.importFailed);
      expect(workflow.state.error?.title, 'Import failed');
      expect(
        workflow.state.error?.message,
        contains('Could not read PoB2 file'),
      );
      expect(identical(workflow.state.plan, previousPlan), isTrue);
      expect(identical(workflow.state.preview, previousPreview), isTrue);
      expect(workflow.state.selectedPath, _fixturePath);
      expect(workflow.state.plan!.working.input.xml, workingXml);
    });

    test(
      'reports a clear calculation failure and preserves the plan',
      () async {
        final engine = _RecordingEngine((request) async {
          throw CalculatorProcessException(
            CalculatorProcessFailure.executableUnavailable,
            'Could not start calculator process "luajit.exe".',
          );
        });
        final workflow = _workflow(
          pickFile: () async => _fixturePath,
          engineProvider: () => engine,
        );
        await workflow.openFile();
        final previousPlan = workflow.state.plan;
        final workingXml = previousPlan!.working.input.xml;

        await workflow.previewSelectedReplacement();

        expect(workflow.state.phase, MvpWorkflowPhase.idle);
        expect(workflow.state.preview, isNull);
        expect(
          workflow.state.error?.kind,
          MvpWorkflowErrorKind.calculationFailed,
        );
        expect(workflow.state.error?.title, 'Calculation failed');
        expect(
          workflow.state.error?.message,
          contains('Calculator executable is unavailable'),
        );
        expect(workflow.state.error?.message, contains('luajit.exe'));
        expect(identical(workflow.state.plan, previousPlan), isTrue);
        expect(workflow.state.plan!.working.input.xml, workingXml);
      },
    );

    test('keeps unsupported and missing-input metric statuses', () async {
      final engine = _RecordingEngine(
        (request) => _matchingPreviewReply(
          request,
          candidateDps: MetricResult.missingInput(unit: MetricUnit.dps),
          candidateMana: MetricResult.unsupported(unit: MetricUnit.mana),
        ),
      );
      final workflow = _workflow(
        pickFile: () async => _fixturePath,
        engineProvider: () => engine,
      );
      await workflow.openFile();
      await workflow.previewSelectedReplacement();

      final preview = workflow.state.preview!;
      expect(
        preview.metrics[MetricKey.totalDps]!.candidate.status,
        MetricStatus.missingInput,
      );
      expect(preview.metrics[MetricKey.totalDps]!.delta, isNull);
      expect(
        preview.metrics[MetricKey.manaCost]!.candidate.status,
        MetricStatus.unsupported,
      );
      expect(preview.metrics[MetricKey.manaCost]!.delta, isNull);
      expect(preview.warnings.map((warning) => warning.code).toList(), [
        PreviewWarningCode.candidateMetricMissingInput,
        PreviewWarningCode.candidateMetricUnsupported,
      ]);
    });

    test('clears the previous preview when the selection changes', () async {
      final engine = _RecordingEngine(_matchingPreviewReply);
      final workflow = _workflow(
        pickFile: () async => _fixturePath,
        engineProvider: () => engine,
      );
      await workflow.openFile();
      await workflow.previewSelectedReplacement();
      expect(workflow.state.preview, isNotNull);

      workflow.selectTargetSupport(
        'Metadata/Items/Gem/SupportGemSwiftAffliction',
      );

      expect(workflow.state.preview, isNull);
      expect(workflow.state.plan, isNotNull);
    });
  });
}
