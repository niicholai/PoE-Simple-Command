import 'package:flutter_test/flutter_test.dart';
import 'package:psc/calculator.dart';
import 'package:psc/planner.dart';

const String _fixturePath = 'test/fixtures/pob2_apply_undo_fixture.xml';
final GemId _persistenceId = GemId('Metadata/Items/Gems/SupportGemPersistence');
final GemId _swiftId = GemId('Metadata/Items/Gem/SupportGemSwiftAffliction');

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
          value: baseline ? 56.84375 : 42.0,
        ),
        MetricKey.manaCost: MetricResult.measured(
          unit: MetricUnit.mana,
          value: baseline ? 12.0 : 11.0,
        ),
      },
    );
  }
}

PlannerState _fixtureState() {
  final imported = const Pob2XmlImporter().importFile(
    _fixturePath,
    sourceIdentifier: 'p01-apply-undo-fixture',
    importedAt: DateTime.utc(2026, 12, 30, 16),
  );
  return PlannerState.fromReference(
    reference: imported.reference,
    workingId: RevisionId('working-1'),
    selectedSkillGroupId: imported.selectedSkillGroupId!,
    scenario: Scenario(enemyPreset: 'Pinnacle', areaLevel: 82),
    engine: EngineVersion('0.28.1'),
    gameData: GameDataVersion('1_0'),
  );
}

SupportGemTemplate _template(PlannerState state, String gemId) {
  for (final group in state.working.snapshot.skillGroups) {
    for (final support in group.supports) {
      if (support.gemId == gemId) {
        return SupportGemTemplate.fromSnapshot(support);
      }
    }
  }
  throw StateError('Support gem $gemId not found in fixture.');
}

void main() {
  group('planner apply and undo commands', () {
    test('applies the W07 support replacement, applies a second edit, and undoes both in order', () async {
      final engine = _StubEngine();
      final initialState = _fixtureState();
      final referenceXml = initialState.reference.revision.input.xml;
      final originalXml = initialState.working.input.xml;
      final originalWorking = initialState.working;
      final selectedGroupId = initialState.selectedSkillGroupId!;
      final previewService = PlannerPreviewService(engine: engine);

      final firstPreview = await previewService.previewSupportReplacement(
        state: initialState,
        edit: ReplaceSupportEdit(
          skillGroupId: selectedGroupId,
          replacedSupportId: _persistenceId,
          replacement: _template(
            initialState,
            'Metadata/Items/Gems/SupportGemScattershot',
          ),
        ),
        candidateRevisionId: RevisionId('candidate-first'),
        requestIdPrefix: 'p01-first',
      );
      final firstCommand = PlannerCommand.fromSupportReplacementPreview(
        preview: firstPreview,
        label: 'Replace Prolonged Duration I with Multishot I',
      );

      final initialWorkspace = PlannerWorkspace(state: initialState);
      final afterFirst = initialWorkspace.applyCommand(firstCommand);

      expect(initialWorkspace.state.working.id, RevisionId('working-1'));
      expect(initialWorkspace.history.isEmpty, isTrue);
      expect(afterFirst.state.working.id, RevisionId('candidate-first'));
      expect(afterFirst.state.working.parentId, RevisionId('working-1'));
      expect(
        afterFirst.state.working.input.xml,
        firstPreview.candidateRevision.input.xml,
      );
      expect(afterFirst.state.reference.revision.input.xml, referenceXml);
      expect(afterFirst.history.length, 1);
      expect(
        afterFirst.history.entries.first.label,
        'Replace Prolonged Duration I with Multishot I',
      );
      expect(
        afterFirst.state.working.snapshot
            .findSkillGroup(selectedGroupId)!
            .supports
            .map((gem) => gem.displayName)
            .toList(),
        ['Multishot I', 'Swift Affliction I'],
      );

      final secondPreview = await previewService.previewSupportReplacement(
        state: afterFirst.state,
        edit: ReplaceSupportEdit(
          skillGroupId: selectedGroupId,
          replacedSupportId: _swiftId,
          replacement: _template(
            initialState,
            'Metadata/Items/Gems/SupportGemMagnifiedEffect',
          ),
        ),
        candidateRevisionId: RevisionId('candidate-second'),
        requestIdPrefix: 'p01-second',
      );
      final secondCommand = PlannerCommand.fromSupportReplacementPreview(
        preview: secondPreview,
        label: 'Replace Swift Affliction I with Magnified Area I',
      );
      final afterSecond = afterFirst.applyCommand(secondCommand);

      expect(afterSecond.state.working.id, RevisionId('candidate-second'));
      expect(afterSecond.state.working.parentId, RevisionId('candidate-first'));
      expect(afterSecond.history.length, 2);
      expect(afterSecond.history.entries.map((entry) => entry.label).toList(), [
        'Replace Prolonged Duration I with Multishot I',
        'Replace Swift Affliction I with Magnified Area I',
      ]);
      expect(afterSecond.state.reference.revision.input.xml, referenceXml);
      expect(
        afterSecond.state.working.snapshot
            .findSkillGroup(selectedGroupId)!
            .supports
            .map((gem) => gem.displayName)
            .toList(),
        ['Multishot I', 'Magnified Area I'],
      );

      final undoSecond = afterSecond.undo();
      expect(undoSecond.state.working.id, RevisionId('candidate-first'));
      expect(
        undoSecond.state.working.input.xml,
        firstPreview.candidateRevision.input.xml,
      );
      expect(undoSecond.history.entries.map((entry) => entry.label).toList(), [
        'Replace Prolonged Duration I with Multishot I',
      ]);
      expect(
        undoSecond.state.working.snapshot
            .findSkillGroup(selectedGroupId)!
            .supports
            .map((gem) => gem.displayName)
            .toList(),
        ['Multishot I', 'Swift Affliction I'],
      );
      expect(undoSecond.state.reference.revision.input.xml, referenceXml);

      final undoFirst = undoSecond.undo();
      expect(undoFirst.state.working.id, originalWorking.id);
      expect(undoFirst.state.working.input.xml, originalXml);
      expect(undoFirst.state.working.parentId, RevisionId('reference-1'));
      expect(
        undoFirst.state.working.snapshot
            .findSkillGroup(selectedGroupId)!
            .supports
            .map((gem) => gem.displayName)
            .toList(),
        ['Prolonged Duration I', 'Swift Affliction I'],
      );
      expect(undoFirst.history.isEmpty, isTrue);
      expect(undoFirst.state.reference.revision.input.xml, referenceXml);
      expect(engine.requests, hasLength(4));
      expect(() => undoFirst.undo(), throwsA(isA<PlannerUndoException>()));
    });

    test('rejects stale reviewed revisions and changed calculation input without changing history', () async {
      final engine = _StubEngine();
      final initialState = _fixtureState();
      final selectedGroupId = initialState.selectedSkillGroupId!;
      final previewService = PlannerPreviewService(engine: engine);
      final preview = await previewService.previewSupportReplacement(
        state: initialState,
        edit: ReplaceSupportEdit(
          skillGroupId: selectedGroupId,
          replacedSupportId: _persistenceId,
          replacement: _template(
            initialState,
            'Metadata/Items/Gems/SupportGemScattershot',
          ),
        ),
        requestIdPrefix: 'p01-stale-first',
      );
      final command = PlannerCommand.fromSupportReplacementPreview(
        preview: preview,
        label: 'Replace Prolonged Duration I with Multishot I',
      );
      final afterFirst = PlannerWorkspace(state: initialState)
          .applyCommand(command);
      final referenceXml = initialState.reference.revision.input.xml;
      final workingXml = afterFirst.state.working.input.xml;

      expect(
        () => afterFirst.applyCommand(command),
        throwsA(isA<StalePlannerCommandException>()),
      );
      expect(afterFirst.history.length, 1);
      expect(afterFirst.state.working.id, preview.candidateRevision.id);
      expect(afterFirst.state.working.input.xml, workingXml);
      expect(afterFirst.state.reference.revision.input.xml, referenceXml);

      final secondPreview = await previewService.previewSupportReplacement(
        state: afterFirst.state,
        edit: ReplaceSupportEdit(
          skillGroupId: selectedGroupId,
          replacedSupportId: _swiftId,
          replacement: _template(
            initialState,
            'Metadata/Items/Gems/SupportGemMagnifiedEffect',
          ),
        ),
        candidateRevisionId: RevisionId('candidate-second'),
        requestIdPrefix: 'p01-stale-second',
      );
      final secondCommand = PlannerCommand.fromSupportReplacementPreview(
        preview: secondPreview,
        label: 'Replace Swift Affliction I with Magnified Area I',
      );
      final changedScenarioState = PlannerState(
        reference: afterFirst.state.reference,
        working: afterFirst.state.working,
        selectedSkillGroupId: afterFirst.state.selectedSkillGroupId,
        scenario: Scenario(enemyPreset: 'Pinnacle', areaLevel: 83),
        engine: afterFirst.state.engine,
        gameData: afterFirst.state.gameData,
        instanceToken: afterFirst.state.instanceToken,
      );
      final changedWorkspace = PlannerWorkspace(
        state: changedScenarioState,
        history: afterFirst.history,
      );

      expect(
        () => changedWorkspace.applyCommand(secondCommand),
        throwsA(isA<StalePlannerCommandException>()),
      );
      expect(changedWorkspace.history.length, 1);
      expect(
        changedWorkspace.history.nextUndo?.label,
        afterFirst.history.nextUndo?.label,
      );
      expect(changedWorkspace.state.working.id, afterFirst.state.working.id);
      expect(changedWorkspace.state.working.input.xml, workingXml);
      expect(changedWorkspace.state.reference.revision.input.xml, referenceXml);
    });

    test(
      'rejects a valid substituted candidate paired with a matching request',
      () async {
        final engine = _StubEngine();
        final initialState = _fixtureState();
        final referenceXml = initialState.reference.revision.input.xml;
        final selectedGroupId = initialState.selectedSkillGroupId!;
        final previewService = PlannerPreviewService(engine: engine);
        final firstPreview = await previewService.previewSupportReplacement(
          state: initialState,
          edit: ReplaceSupportEdit(
            skillGroupId: selectedGroupId,
            replacedSupportId: _persistenceId,
            replacement: _template(
              initialState,
              'Metadata/Items/Gems/SupportGemScattershot',
            ),
          ),
          candidateRevisionId: RevisionId('candidate-first'),
          requestIdPrefix: 'p01-sub-first',
        );
        final afterFirst = PlannerWorkspace(state: initialState).applyCommand(
          PlannerCommand.fromSupportReplacementPreview(
            preview: firstPreview,
            label: 'Replace Prolonged Duration I with Multishot I',
          ),
        );
        final workingBefore = afterFirst.state.working;
        final historyBefore = afterFirst.history;
        final secondPreview = await previewService.previewSupportReplacement(
          state: afterFirst.state,
          edit: ReplaceSupportEdit(
            skillGroupId: selectedGroupId,
            replacedSupportId: _swiftId,
            replacement: _template(
              initialState,
              'Metadata/Items/Gems/SupportGemMagnifiedEffect',
            ),
          ),
          candidateRevisionId: RevisionId('candidate-second'),
          requestIdPrefix: 'p01-sub-second',
        );
        expect(secondPreview.isVerifiedReview, isTrue);
        final substitutedXml = secondPreview.candidateRevision.input.xml
            .replaceFirst('level="20"', 'level="80"');
        expect(
          substitutedXml,
          isNot(secondPreview.candidateRevision.input.xml),
        );
        final reimported = const Pob2XmlImporter().importXml(
          substitutedXml,
          sourceName: 'substituted.xml',
        );
        final substitutedCandidate = afterFirst.state.working.createCandidate(
          id: secondPreview.candidateRevision.id,
          input: BuildInput(
            format: BuildInputFormat.pob2Xml,
            xml: substitutedXml,
          ),
          snapshot: reimported.snapshot,
        );
        final matchingCandidateRequest = afterFirst.state.requestForRevision(
          revision: substitutedCandidate,
          requestId: secondPreview.candidateRequest.requestId,
        );
        final substitutedPreview = SupportReplacementPreview(
          edit: secondPreview.edit,
          targetRevisionId: secondPreview.targetRevisionId,
          candidateRevision: substitutedCandidate,
          baselineRequest: secondPreview.baselineRequest,
          candidateRequest: matchingCandidateRequest,
          planInstanceToken: secondPreview.planInstanceToken,
          baselineReply: secondPreview.baselineReply,
          candidateReply: secondPreview.candidateReply,
          metrics: secondPreview.metrics,
          warnings: secondPreview.warnings,
        );
        expect(substitutedPreview.isVerifiedReview, isFalse);

        expect(
          () => afterFirst.applyCommand(
            PlannerCommand(
              review: substitutedPreview,
              label: 'Substituted level-80 candidate',
            ),
          ),
          throwsA(isA<PlannerCommandValidationException>()),
        );
        expect(afterFirst.state.working.id, workingBefore.id);
        expect(afterFirst.state.working.input.xml, workingBefore.input.xml);
        expect(afterFirst.state.reference.revision.input.xml, referenceXml);
        expect(afterFirst.history.length, historyBefore.length);
        expect(
          afterFirst.history.nextUndo?.label,
          historyBefore.nextUndo?.label,
        );
      },
    );

    test(
      'applies and undoes a preview for a planner-selected non-default group',
      () async {
        final engine = _StubEngine();
        final imported = const Pob2XmlImporter().importFile(
          _fixturePath,
          importedAt: DateTime.utc(2026, 12, 30, 16),
        );
        expect(imported.selectedSkillGroupId, SkillGroupId('skill-group-3'));
        final groupOne = imported.snapshot.skillGroups.firstWhere(
          (group) => group.index == 1,
        );
        expect(groupOne.id, SkillGroupId('skill-group-1'));
        final state = PlannerState.fromReference(
          reference: imported.reference,
          workingId: RevisionId('working-1'),
          selectedSkillGroupId: groupOne.id,
          scenario: Scenario(enemyPreset: 'Pinnacle', areaLevel: 82),
          engine: EngineVersion('0.28.1'),
          gameData: GameDataVersion('1_0'),
        );
        final referenceXml = state.reference.revision.input.xml;
        final originalXml = state.working.input.xml;
        expect(originalXml, contains('mainSocketGroup="3"'));
        expect(
          state.selectedSkillGroupId,
          isNot(imported.selectedSkillGroupId),
        );

        final preview = await PlannerPreviewService(engine: engine)
            .previewSupportReplacement(
              state: state,
              edit: ReplaceSupportEdit(
                skillGroupId: groupOne.id,
                replacedSupportId: GemId(
                  'Metadata/Items/Gems/SupportGemScattershot',
                ),
                replacement: _template(
                  state,
                  'Metadata/Items/Gems/SupportGemPersistence',
                ),
              ),
              candidateRevisionId: RevisionId('candidate-group-1'),
              requestIdPrefix: 'p01-group-1',
            );
        expect(preview.baselineRequest.skillGroup.index, 1);
        expect(preview.candidateRequest.skillGroup.index, 1);
        expect(
          preview.candidateRevision.input.xml,
          contains('mainSocketGroup="3"'),
        );

        final applied = PlannerWorkspace(state: state).applyCommand(
          PlannerCommand.fromSupportReplacementPreview(
            preview: preview,
            label: 'Replace Multishot I with Prolonged Duration I',
          ),
        );
        expect(applied.state.working.id, RevisionId('candidate-group-1'));
        expect(
          applied.state.working.input.xml,
          contains('mainSocketGroup="3"'),
        );
        final appliedGroup = applied.state.working.snapshot.findSkillGroup(
          groupOne.id,
        )!;
        expect(appliedGroup.index, 1);
        expect(appliedGroup.activeSkill.displayName, 'Chaos Bolt');
        expect(appliedGroup.supports.map((gem) => gem.displayName).toList(), [
          'Prolonged Duration I',
          'Magnified Area I',
        ]);
        expect(applied.history.length, 1);
        expect(applied.state.reference.revision.input.xml, referenceXml);

        final undone = applied.undo();
        expect(undone.state.working.id, RevisionId('working-1'));
        expect(undone.state.working.input.xml, originalXml);
        expect(undone.history.isEmpty, isTrue);
        expect(undone.state.reference.revision.input.xml, referenceXml);
        final undoneGroup = undone.state.working.snapshot.findSkillGroup(
          groupOne.id,
        )!;
        expect(undoneGroup.supports.map((gem) => gem.displayName).toList(), [
          'Multishot I',
          'Magnified Area I',
        ]);
      },
    );

    test('rejects a review from another plan instance with identical XML and revision IDs', () async {
      final engine = _StubEngine();
      final fixtureXml = const Pob2XmlImporter()
          .importFile(_fixturePath, importedAt: DateTime.utc(2026, 12, 30, 16))
          .reference
          .revision
          .input
          .xml;
      final importedA = const Pob2XmlImporter().importXml(
        fixtureXml,
        sourceName: 'plan-a.xml',
        sourceIdentifier: 'source-a',
        importedAt: DateTime.utc(2026, 12, 30, 16),
      );
      final importedB = const Pob2XmlImporter().importXml(
        fixtureXml,
        sourceName: 'plan-b.xml',
        sourceIdentifier: 'source-b',
        importedAt: DateTime.utc(2026, 12, 30, 16),
      );
      PlannerState stateFor(Pob2ImportResult imported) {
        return PlannerState.fromReference(
          reference: imported.reference,
          workingId: RevisionId('working-1'),
          selectedSkillGroupId: imported.selectedSkillGroupId!,
          scenario: Scenario(enemyPreset: 'Pinnacle', areaLevel: 82),
          engine: EngineVersion('0.28.1'),
          gameData: GameDataVersion('1_0'),
        );
      }

      final stateA = stateFor(importedA);
      final stateB = stateFor(importedB);
      expect(stateA.working.id, stateB.working.id);
      expect(stateA.working.input.xml, stateB.working.input.xml);
      expect(stateA.reference.revision.id, stateB.reference.revision.id);
      expect(stateA.instanceToken, isNot(same(stateB.instanceToken)));

      final preview = await PlannerPreviewService(engine: engine)
          .previewSupportReplacement(
            state: stateA,
            edit: ReplaceSupportEdit(
              skillGroupId: stateA.selectedSkillGroupId!,
              replacedSupportId: _persistenceId,
              replacement: _template(
                stateA,
                'Metadata/Items/Gems/SupportGemScattershot',
              ),
            ),
            candidateRevisionId: RevisionId('candidate-a'),
            requestIdPrefix: 'p01-plan-a',
          );
      final command = PlannerCommand.fromSupportReplacementPreview(
        preview: preview,
        label: 'Replace Prolonged Duration I with Multishot I',
      );
      final planBWorkspace = PlannerWorkspace(state: stateB);

      expect(
        () => planBWorkspace.applyCommand(command),
        throwsA(isA<StalePlannerCommandException>()),
      );
      expect(planBWorkspace.state.working.id, RevisionId('working-1'));
      expect(planBWorkspace.state.working.input.xml, fixtureXml);
      expect(
        planBWorkspace.state.reference.provenance.sourceName,
        'plan-b.xml',
      );
      expect(
        planBWorkspace.state.reference.provenance.sourceIdentifier,
        'source-b',
      );
      expect(planBWorkspace.history.isEmpty, isTrue);
      expect(planBWorkspace.state.reference.revision.input.xml, fixtureXml);
    });
  });
}
