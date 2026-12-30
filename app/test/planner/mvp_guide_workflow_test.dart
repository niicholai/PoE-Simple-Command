import 'package:flutter_test/flutter_test.dart';
import 'package:psc/calculator.dart';
import 'package:psc/guide.dart';
import 'package:psc/planner.dart';

const String _characterFixture = 'test/fixtures/pob2_apply_undo_fixture.xml';
const String _maxrollGuide = 'test/fixtures/guides/maxroll_endgame.build';
const String _mobalyticsGuide =
    'test/fixtures/guides/mobalytics_campaign.build';
const String _partialGuide = 'test/fixtures/guides/partial_guide.build';
const String _missingGuide = 'test/fixtures/guides/does_not_exist.build';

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
  Future<String?> Function()? pickGuideFile,
}) {
  return MvpWorkflow(
    pickFile: pickFile,
    pickGuideFile: pickGuideFile,
    engineProvider: _StubEngine.new,
    clock: () => DateTime.utc(2026, 12, 30, 18),
  );
}

void main() {
  group('P05B guide workflow', () {
    test('opens guide recommendations from both providers', () async {
      for (final entry in <(String, GuideProvider)>[
        (_maxrollGuide, GuideProvider.maxroll),
        (_mobalyticsGuide, GuideProvider.mobalytics),
      ]) {
        final workflow = _workflow(
          pickFile: () async => _characterFixture,
          pickGuideFile: () async => entry.$1,
        );

        await workflow.requestSourceSwitch(PlannerSourceOption.guideFile);

        expect(workflow.state.error, isNull);
        expect(workflow.state.plan, isNull);
        expect(workflow.state.guideRecommendation, isNotNull);
        expect(workflow.state.guidePath, entry.$1);
        expect(
          workflow.state.guideRecommendation!.provenance.provider,
          entry.$2,
        );
        expect(workflow.state.phase, MvpWorkflowPhase.idle);
      }
    });

    test(
      'partial guide preserves empty and unavailable section states',
      () async {
        final workflow = _workflow(
          pickFile: () async => _characterFixture,
          pickGuideFile: () async => _partialGuide,
        );

        await workflow.requestSourceSwitch(PlannerSourceOption.guideFile);

        final guide = workflow.state.guideRecommendation!;
        expect(workflow.state.error, isNull);
        expect(guide.coverage.passives, GuideSectionStatus.empty);
        expect(guide.coverage.skills, GuideSectionStatus.populated);
        expect(guide.coverage.inventorySlots, GuideSectionStatus.unavailable);
        expect(
          guide.skills.single.supportSkillsStatus,
          GuideSectionStatus.unavailable,
        );
      },
    );

    test('dirty plan switching to a guide prompts and failed import preserves edits', () async {
      var guidePicks = 0;
      final workflow = _workflow(
        pickFile: () async => _characterFixture,
        pickGuideFile: () async {
          guidePicks += 1;
          return guidePicks == 1 ? _missingGuide : _maxrollGuide;
        },
      );
      await workflow.openFile();
      await workflow.previewSelectedReplacement();
      workflow.applyPreviewedEdit();
      final activePlan = workflow.state.plan;
      final activeHistory = workflow.state.history;

      await workflow.requestSourceSwitch(PlannerSourceOption.guideFile);
      expect(guidePicks, 0);
      expect(workflow.state.pendingSourceSwitch, PlannerSourceOption.guideFile);
      workflow.cancelPendingSourceSwitch();
      expect(workflow.state.plan, same(activePlan));
      expect(workflow.state.history, same(activeHistory));

      await workflow.requestSourceSwitch(PlannerSourceOption.guideFile);
      await workflow.discardAndSwitchSource();

      expect(guidePicks, 1);
      expect(workflow.state.error?.kind, MvpWorkflowErrorKind.importFailed);
      expect(workflow.state.plan, same(activePlan));
      expect(workflow.state.history, same(activeHistory));
      expect(workflow.state.hasUnsavedEdits, isTrue);

      await workflow.requestSourceSwitch(PlannerSourceOption.guideFile);
      await workflow.discardAndSwitchSource();

      expect(guidePicks, 2);
      expect(workflow.state.error, isNull);
      expect(workflow.state.plan, isNull);
      expect(workflow.state.history.isEmpty, isTrue);
      expect(workflow.state.guideRecommendation, isNotNull);
      expect(
        workflow.state.guideRecommendation!.provenance.provider,
        GuideProvider.maxroll,
      );
    });
  });
}
