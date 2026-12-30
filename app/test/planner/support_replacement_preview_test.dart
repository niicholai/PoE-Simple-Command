import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psc/calculator.dart';
import 'package:psc/planner.dart';

class _RecordingEngine implements CalculatorEngine {
  _RecordingEngine(this.replyFor);

  final CalculatorReply Function(CalculatorRequest) replyFor;
  final List<CalculatorRequest> requests = [];

  @override
  Future<CalculatorReply> evaluate(CalculatorRequest request) async {
    requests.add(request);
    return replyFor(request);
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
    metrics: {MetricKey.totalDps: dps, MetricKey.manaCost: mana},
  );
}

MetricResult _measured(MetricUnit unit, double value) {
  return MetricResult.measured(unit: unit, value: value);
}

Pob2ImportResult _importFullFixture() {
  return const Pob2XmlImporter().importFile(
    'test/fixtures/pob2_import_fixture.xml',
    sourceIdentifier: 'fixture-full',
    importedAt: DateTime.utc(2026, 12, 29, 17),
  );
}

PlannerState _stateFor(Pob2ImportResult result) {
  return PlannerState.fromReference(
    reference: result.reference,
    workingId: RevisionId('working-1'),
    selectedSkillGroupId: result.selectedSkillGroupId!,
    scenario: Scenario(enemyPreset: 'Pinnacle', areaLevel: 82),
    engine: EngineVersion('0.28.1'),
    gameData: GameDataVersion('1_0'),
  );
}

SupportGemTemplate _magnifiedAreaTemplate() {
  return SupportGemTemplate(
    gemId: 'Metadata/Items/Gems/SupportGemMagnifiedEffect',
    displayName: 'Magnified Area I',
    skillId: 'SupportMagnifiedAreaPlayer',
    variantId: 'MagnifiedAreaSupport',
  );
}

ReplaceSupportEdit _replacePersistence(SkillGroupId groupId) {
  return ReplaceSupportEdit(
    skillGroupId: groupId,
    replacedSupportId: GemId('Metadata/Items/Gems/SupportGemPersistence'),
    replacement: _magnifiedAreaTemplate(),
  );
}

void main() {
  group('support replacement preview', () {
    test(
      'evaluates baseline and candidate without mutating revisions',
      () async {
        final result = _importFullFixture();
        final state = _stateFor(result);
        final selectedGroupId = result.selectedSkillGroupId!;
        final engine = _RecordingEngine((request) {
          if (request.requestId.endsWith('-baseline')) {
            return _reply(
              request,
              dps: _measured(MetricUnit.dps, 56.84375),
              mana: _measured(MetricUnit.mana, 12.0),
            );
          }
          return _reply(
            request,
            dps: _measured(MetricUnit.dps, 40.0),
            mana: _measured(MetricUnit.mana, 10.0),
          );
        });
        final service = PlannerPreviewService(engine: engine);
        final originalXml = state.working.input.xml;
        final referenceXml = state.reference.revision.input.xml;

        final preview = await service.previewSupportReplacement(
          state: state,
          edit: _replacePersistence(selectedGroupId),
          candidateRevisionId: RevisionId('candidate-1'),
          requestIdPrefix: 'preview-1',
        );

        expect(engine.requests, hasLength(2));
        final baselineRequest = engine.requests[0];
        final candidateRequest = engine.requests[1];
        expect(baselineRequest.requestId, 'preview-1-baseline');
        expect(baselineRequest.buildRevision, 'working-1');
        expect(baselineRequest.input.xml, originalXml);
        expect(baselineRequest.skillGroup.index, 3);
        expect(baselineRequest.scenario.enemyPreset, 'Pinnacle');
        expect(baselineRequest.scenario.areaLevel, 82);
        expect(baselineRequest.engine.version, '0.28.1');
        expect(baselineRequest.gameData.version, '1_0');
        expect(candidateRequest.requestId, 'preview-1-candidate');
        expect(candidateRequest.buildRevision, 'candidate-1');
        expect(candidateRequest.input.xml, isNot(originalXml));
        expect(candidateRequest.skillGroup.index, 3);
        expect(candidateRequest.scenario.enemyPreset, 'Pinnacle');
        expect(candidateRequest.scenario.areaLevel, 82);
        expect(candidateRequest.engine.version, '0.28.1');
        expect(candidateRequest.gameData.version, '1_0');

        expect(preview.targetRevisionId, RevisionId('working-1'));
        expect(preview.candidateRevision.id, RevisionId('candidate-1'));
        expect(preview.candidateRevision.parentId, state.working.id);
        expect(preview.candidateRevision.input.xml, candidateRequest.input.xml);
        expect(preview.warnings, isEmpty);

        final dps = preview.metrics[MetricKey.totalDps]!;
        expect(dps.baseline.value, 56.84375);
        expect(dps.candidate.value, 40.0);
        expect(dps.delta, -16.84375);
        expect(dps.hasMeasuredDelta, isTrue);
        final mana = preview.metrics[MetricKey.manaCost]!;
        expect(mana.baseline.value, 12.0);
        expect(mana.candidate.value, 10.0);
        expect(mana.delta, -2.0);
        expect(preview.deltaFor(MetricKey.manaCost), -2.0);

        expect(state.working.input.xml, originalXml);
        expect(state.reference.revision.input.xml, referenceXml);
        final currentGroup = state.working.snapshot.findSkillGroup(
          selectedGroupId,
        )!;
        expect(currentGroup.supports.map((gem) => gem.displayName).toList(), [
          'Prolonged Duration I',
          'Swift Affliction I',
        ]);
        final candidateGroup = preview.candidateRevision.snapshot
            .findSkillGroup(selectedGroupId)!;
        expect(candidateGroup.supports.map((gem) => gem.displayName).toList(), [
          'Magnified Area I',
          'Swift Affliction I',
        ]);
        expect(candidateGroup.activeSkill.displayName, 'Essence Drain');

        final reimported = const Pob2XmlImporter().importXml(
          preview.candidateRevision.input.xml,
          sourceName: 'candidate.xml',
        );
        final reimportedGroup = reimported.snapshot.findSkillGroup(
          selectedGroupId,
        )!;
        expect(
          reimportedGroup.supports.map((gem) => gem.displayName).toList(),
          ['Magnified Area I', 'Swift Affliction I'],
        );
      },
    );

    test('reports warnings and no delta for unmeasured metrics', () async {
      final result = _importFullFixture();
      final state = _stateFor(result);
      final selectedGroupId = result.selectedSkillGroupId!;
      final engine = _RecordingEngine((request) {
        if (request.requestId.endsWith('-baseline')) {
          return _reply(
            request,
            dps: _measured(MetricUnit.dps, 56.84375),
            mana: _measured(MetricUnit.mana, 12.0),
          );
        }
        return _reply(
          request,
          dps: MetricResult.missingInput(unit: MetricUnit.dps),
          mana: MetricResult.unsupported(unit: MetricUnit.mana),
        );
      });
      final preview = await PlannerPreviewService(engine: engine)
          .previewSupportReplacement(
            state: state,
            edit: _replacePersistence(selectedGroupId),
            requestIdPrefix: 'preview-warning',
          );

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
      expect(preview.warnings, hasLength(2));
      expect(preview.warnings.map((warning) => warning.code).toList(), [
        PreviewWarningCode.candidateMetricMissingInput,
        PreviewWarningCode.candidateMetricUnsupported,
      ]);
      expect(preview.warnings.first.metric, MetricKey.totalDps);
      expect(preview.warnings.last.metric, MetricKey.manaCost);
      expect(preview.warnings.first.message, contains('missingInput'));
      expect(preview.warnings.last.message, contains('unsupported'));
    });

    test('rejects invalid or unavailable replacement targets', () async {
      final result = _importFullFixture();
      final state = _stateFor(result);
      final selectedGroupId = result.selectedSkillGroupId!;
      final engine = _RecordingEngine((request) {
        return _reply(
          request,
          dps: _measured(MetricUnit.dps, 1.0),
          mana: _measured(MetricUnit.mana, 1.0),
        );
      });
      final service = PlannerPreviewService(engine: engine);
      final originalXml = state.working.input.xml;

      final invalidEdits = <ReplaceSupportEdit>[
        ReplaceSupportEdit(
          skillGroupId: SkillGroupId('missing-group'),
          replacedSupportId: GemId('Metadata/Items/Gems/SupportGemPersistence'),
          replacement: _magnifiedAreaTemplate(),
        ),
        ReplaceSupportEdit(
          skillGroupId: selectedGroupId,
          replacedSupportId: GemId('missing-support'),
          replacement: _magnifiedAreaTemplate(),
        ),
        ReplaceSupportEdit(
          skillGroupId: selectedGroupId,
          replacedSupportId: GemId('Metadata/Items/Gems/SupportGemPersistence'),
          replacement: SupportGemTemplate(
            gemId: 'Metadata/Items/Gems/SupportGemPersistence',
            displayName: 'Prolonged Duration I',
            skillId: 'ProlongedDurationSupportPlayer',
            variantId: 'ProlongedDurationSupport',
          ),
        ),
        ReplaceSupportEdit(
          skillGroupId: selectedGroupId,
          replacedSupportId: GemId('Metadata/Items/Gems/SupportGemPersistence'),
          replacement: SupportGemTemplate(
            gemId: 'Metadata/Items/Gem/SupportGemSwiftAffliction',
            displayName: 'Swift Affliction I',
            skillId: 'SupportSwiftAfflictionPlayer',
            variantId: 'SwiftAfflictionSupport',
          ),
        ),
      ];
      for (final edit in invalidEdits) {
        await expectLater(
          service.previewSupportReplacement(
            state: state,
            edit: edit,
            requestIdPrefix: 'preview-invalid',
          ),
          throwsA(isA<PlannerPreviewException>()),
        );
      }

      expect(engine.requests, isEmpty);
      expect(state.working.input.xml, originalXml);
      expect(state.working.id, RevisionId('working-1'));
    });

    test('targets an explicitly supplied revision', () async {
      final result = _importFullFixture();
      final state = _stateFor(result);
      final selectedGroupId = result.selectedSkillGroupId!;
      final engine = _RecordingEngine((request) {
        return _reply(
          request,
          dps: _measured(MetricUnit.dps, 5.0),
          mana: _measured(MetricUnit.mana, 2.0),
        );
      });
      final preview = await PlannerPreviewService(engine: engine)
          .previewSupportReplacement(
            state: state,
            targetRevision: state.reference.revision,
            edit: _replacePersistence(selectedGroupId),
            candidateRevisionId: RevisionId('candidate-from-reference'),
            requestIdPrefix: 'preview-reference',
          );

      expect(preview.targetRevisionId, RevisionId('reference-1'));
      expect(preview.candidateRevision.parentId, state.reference.revision.id);
      expect(engine.requests.first.buildRevision, 'reference-1');
      expect(engine.requests.last.buildRevision, 'candidate-from-reference');
      expect(state.working.id, RevisionId('working-1'));
      expect(state.working.parentId, state.reference.revision.id);
    });

    test('rejects a non-selected target group before evaluation', () async {
      final result = _importFullFixture();
      final state = _stateFor(result);
      final engine = _RecordingEngine((request) {
        return _reply(
          request,
          dps: _measured(MetricUnit.dps, 1.0),
          mana: _measured(MetricUnit.mana, 1.0),
        );
      });
      final service = PlannerPreviewService(engine: engine);
      final originalXml = state.working.input.xml;
      final edit = ReplaceSupportEdit(
        skillGroupId: SkillGroupId('skill-group-2'),
        replacedSupportId: GemId('Metadata/Items/Gems/SupportGemPersistence'),
        replacement: _magnifiedAreaTemplate(),
      );

      await expectLater(
        service.previewSupportReplacement(
          state: state,
          edit: edit,
          requestIdPrefix: 'preview-cross-group',
        ),
        throwsA(
          isA<PlannerPreviewException>().having(
            (error) => error.message,
            'message',
            contains('selected comparison skill group'),
          ),
        ),
      );
      expect(engine.requests, isEmpty);
      expect(state.working.input.xml, originalXml);
    });

    test('gives differing candidates distinct default revision ids', () async {
      final result = _importFullFixture();
      final state = _stateFor(result);
      final selectedGroupId = result.selectedSkillGroupId!;
      final engine = _RecordingEngine((request) {
        return _reply(
          request,
          dps: _measured(MetricUnit.dps, 10.0),
          mana: _measured(MetricUnit.mana, 3.0),
        );
      });
      final service = PlannerPreviewService(engine: engine);
      final enabledTemplate = _magnifiedAreaTemplate();
      final disabledTemplate = SupportGemTemplate(
        gemId: enabledTemplate.gemId,
        displayName: enabledTemplate.displayName,
        skillId: enabledTemplate.skillId,
        variantId: enabledTemplate.variantId,
        enabled: false,
      );
      final enabledPreview = await service.previewSupportReplacement(
        state: state,
        edit: ReplaceSupportEdit(
          skillGroupId: selectedGroupId,
          replacedSupportId: GemId('Metadata/Items/Gems/SupportGemPersistence'),
          replacement: enabledTemplate,
        ),
        requestIdPrefix: 'preview-enabled',
      );
      final disabledPreview = await service.previewSupportReplacement(
        state: state,
        edit: ReplaceSupportEdit(
          skillGroupId: selectedGroupId,
          replacedSupportId: GemId('Metadata/Items/Gems/SupportGemPersistence'),
          replacement: disabledTemplate,
        ),
        requestIdPrefix: 'preview-disabled',
      );

      expect(
        enabledPreview.candidateRevision.input.xml,
        isNot(disabledPreview.candidateRevision.input.xml),
      );
      expect(
        enabledPreview.candidateRevision.id,
        isNot(disabledPreview.candidateRevision.id),
      );
      expect(enabledPreview.candidateRevision.id, isNot(state.working.id));
      expect(
        enabledPreview.candidateRevision.id.value,
        startsWith('working-1-candidate-'),
      );
      expect(
        disabledPreview.candidateRevision.id.value,
        startsWith('working-1-candidate-'),
      );
      expect(engine.requests.map((request) => request.buildRevision).toList(), [
        'working-1',
        enabledPreview.candidateRevision.id.value,
        'working-1',
        disabledPreview.candidateRevision.id.value,
      ]);
    });

    test('replaces a support in a reordered group by role', () async {
      final xml = File('test/fixtures/pob2_import_reordered_fixture.xml')
          .readAsStringSync();
      final result = const Pob2XmlImporter().importXml(
        xml,
        sourceName: 'pob2_import_reordered_fixture.xml',
        importedAt: DateTime.utc(2026, 12, 29, 19),
      );
      final state = _stateFor(result);
      final selectedGroupId = result.selectedSkillGroupId!;
      final engine = _RecordingEngine((request) {
        return _reply(
          request,
          dps: _measured(MetricUnit.dps, 20.0),
          mana: _measured(MetricUnit.mana, 8.0),
        );
      });
      final preview = await PlannerPreviewService(engine: engine)
          .previewSupportReplacement(
            state: state,
            edit: _replacePersistence(selectedGroupId),
            requestIdPrefix: 'preview-reordered',
          );

      final candidateGroup = preview.candidateRevision.snapshot.findSkillGroup(
        selectedGroupId,
      )!;
      expect(candidateGroup.activeSkill.displayName, 'Essence Drain');
      expect(candidateGroup.supports.map((gem) => gem.displayName).toList(), [
        'Magnified Area I',
        'Swift Affliction I',
      ]);
      final reimported = const Pob2XmlImporter().importXml(
        preview.candidateRevision.input.xml,
        sourceName: 'candidate-reordered.xml',
      );
      final reimportedGroup = reimported.snapshot.findSkillGroup(
        selectedGroupId,
      )!;
      expect(reimportedGroup.index, 3);
      expect(reimportedGroup.activeSkill.displayName, 'Essence Drain');
      expect(reimportedGroup.supports.map((gem) => gem.displayName).toList(), [
        'Magnified Area I',
        'Swift Affliction I',
      ]);
      final workingGroup = state.working.snapshot.findSkillGroup(
        selectedGroupId,
      )!;
      expect(workingGroup.activeSkill.displayName, 'Essence Drain');
      expect(workingGroup.supports.map((gem) => gem.displayName).toList(), [
        'Prolonged Duration I',
        'Swift Affliction I',
      ]);
    });
  });
}
