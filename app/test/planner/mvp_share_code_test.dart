import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psc/calculator.dart';
import 'package:psc/planner.dart';

const String _fixturePath = 'test/fixtures/pob2_workflow_fixture.xml';
const String _fixtureCodePath = 'test/fixtures/pob2_workflow_fixture.sharecode';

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

MvpWorkflow _workflow(CalculatorEngine engine) {
  return MvpWorkflow(
    pickFile: () async => _fixturePath,
    engineProvider: () => engine,
    clock: () => DateTime.utc(2026, 12, 30, 12),
  );
}

Map<String, Object?> _snapshotDescription(CharacterSnapshot snapshot) {
  final character = snapshot.character;
  return <String, Object?>{
    'character': character == null
        ? null
        : <String, Object?>{
            'level': character.level,
            'className': character.className,
            'ascendancyName': character.ascendancyName,
            'targetVersion': character.targetVersion,
          },
    'slots': [
      for (final slot in snapshot.slots)
        <String, Object?>{
          'id': slot.id.value,
          'label': slot.displayLabel,
          'itemId': slot.itemId,
          'itemName': slot.itemName,
          'itemText': slot.itemText,
        },
    ],
    'skillGroups': [
      for (final group in snapshot.skillGroups)
        <String, Object?>{
          'id': group.id.value,
          'index': group.index,
          'label': group.displayLabel,
          'activeSkill': <String, Object?>{
            'id': group.activeSkill.id.value,
            'displayName': group.activeSkill.displayName,
            'gemId': group.activeSkill.gemId,
            'skillId': group.activeSkill.skillId,
            'variantId': group.activeSkill.variantId,
            'level': group.activeSkill.level,
            'quality': group.activeSkill.quality,
          },
          'supports': [
            for (final support in group.supports)
              <String, Object?>{
                'id': support.id.value,
                'displayName': support.displayName,
                'gemId': support.gemId,
                'skillId': support.skillId,
                'variantId': support.variantId,
                'level': support.level,
                'quality': support.quality,
              },
          ],
        },
    ],
    'passiveNodeIds': snapshot.passiveNodeIds,
    'passiveTreeVersion': snapshot.passiveTreeVersion,
  };
}

void main() {
  group('MVP PoB2 share-code import', () {
    test(
      'produces the same snapshot and baseline calculation as the XML file',
      () async {
        final xml = File(_fixturePath).readAsStringSync();
        final code = File(_fixtureCodePath).readAsStringSync();
        final fileEngine = _RecordingEngine();
        final shareEngine = _RecordingEngine();
        final fileWorkflow = _workflow(fileEngine);
        final shareWorkflow = _workflow(shareEngine);

        await fileWorkflow.openFile();
        await shareWorkflow.importShareCode(code);

        expect(shareWorkflow.state.error, isNull);
        expect(shareWorkflow.state.selectedPath, isNull);
        expect(
          shareWorkflow.state.plan!.reference.provenance.sourceName,
          'PoB2 share code',
        );
        expect(shareWorkflow.state.plan!.reference.revision.input.xml, xml);
        expect(
          _snapshotDescription(
            shareWorkflow.state.plan!.reference.revision.snapshot,
          ),
          _snapshotDescription(
            fileWorkflow.state.plan!.reference.revision.snapshot,
          ),
        );
        expect(
          shareWorkflow.state.plan!.selectedSkillGroupId,
          fileWorkflow.state.plan!.selectedSkillGroupId,
        );

        await fileWorkflow.previewSelectedReplacement();
        await shareWorkflow.previewSelectedReplacement();

        expect(fileEngine.requests, hasLength(2));
        expect(shareEngine.requests, hasLength(2));
        expect(
          shareEngine.requests[0].toJsonString(),
          fileEngine.requests[0].toJsonString(),
        );
        expect(
          shareEngine.requests[1].toJsonString(),
          fileEngine.requests[1].toJsonString(),
        );
        expect(
          shareWorkflow.state.preview!.baselineReply.toJsonString(),
          fileWorkflow.state.preview!.baselineReply.toJsonString(),
        );
        expect(
          shareWorkflow.state.preview!.candidateReply.toJsonString(),
          fileWorkflow.state.preview!.candidateReply.toJsonString(),
        );
      },
    );

    test(
      'invalid, oversized, and undecodable codes preserve the active plan',
      () async {
        final engine = _RecordingEngine();
        final workflow = _workflow(engine);
        await workflow.openFile();
        await workflow.previewSelectedReplacement();
        workflow.applyPreviewedEdit();
        final activePlan = workflow.state.plan;
        final activeHistory = workflow.state.history;
        final activePreview = workflow.state.preview;

        await workflow.importShareCode('not a valid share code!');
        expect(workflow.state.error?.kind, MvpWorkflowErrorKind.importFailed);
        expect(workflow.state.plan, same(activePlan));
        expect(workflow.state.history, same(activeHistory));
        expect(workflow.state.preview, same(activePreview));

        await workflow.importShareCode('A' * (maxPob2ShareCodeLength + 1));
        expect(workflow.state.error?.message, contains('too long'));
        expect(workflow.state.plan, same(activePlan));
        expect(workflow.state.history, same(activeHistory));

        final hugeXml = 'A' * (maxPob2DecodedBuildBytes + 1);
        final hugeCode = base64Url
            .encode(zlib.encode(hugeXml.codeUnits))
            .replaceAll('=', '');
        await workflow.importShareCode(hugeCode);
        expect(workflow.state.error?.message, contains('exceeds the limit'));
        expect(workflow.state.plan, same(activePlan));
        expect(workflow.state.history, same(activeHistory));
      },
    );

    test(
      'dirty share-code import prompts and Cancel preserves the active plan',
      () async {
        final engine = _RecordingEngine();
        final workflow = _workflow(engine);
        final code = File(_fixtureCodePath).readAsStringSync();
        await workflow.openFile();
        await workflow.previewSelectedReplacement();
        workflow.applyPreviewedEdit();
        final activePlan = workflow.state.plan;
        final activeHistory = workflow.state.history;

        await workflow.importShareCode(code);

        expect(workflow.state.hasPendingPlanChange, isTrue);
        expect(
          workflow.state.pendingSourceSwitch,
          PlannerSourceOption.characterSnapshot,
        );
        expect(workflow.state.pendingShareCode, code.trim());
        expect(workflow.state.plan, same(activePlan));
        expect(workflow.state.history, same(activeHistory));

        workflow.cancelPendingSourceSwitch();
        expect(workflow.state.hasPendingPlanChange, isFalse);
        expect(workflow.state.pendingShareCode, isNull);
        expect(workflow.state.plan, same(activePlan));
        expect(workflow.state.history, same(activeHistory));
      },
    );

    test('dirty share-code import Discard loads the decoded build', () async {
      final engine = _RecordingEngine();
      final workflow = _workflow(engine);
      final code = File(_fixtureCodePath).readAsStringSync();
      await workflow.openFile();
      await workflow.previewSelectedReplacement();
      workflow.applyPreviewedEdit();
      final activePlan = workflow.state.plan;

      await workflow.importShareCode(code);
      await workflow.discardAndSwitchSource();

      expect(workflow.state.hasPendingPlanChange, isFalse);
      expect(workflow.state.error, isNull);
      expect(workflow.state.plan, isNot(same(activePlan)));
      expect(workflow.state.history.isEmpty, isTrue);
      expect(
        workflow.state.plan!.reference.provenance.sourceName,
        'PoB2 share code',
      );
    });

    test(
      'truncated share-code trailer preserves plan, preview, and history',
      () async {
        final engine = _RecordingEngine();
        final workflow = _workflow(engine);
        final xml = File(_fixturePath).readAsStringSync();
        final compressed = zlib.encode(utf8.encode(xml));
        final truncatedCode = base64Url
            .encode(compressed.sublist(0, compressed.length - 1))
            .replaceAll('=', '');
        await workflow.openFile();
        await workflow.previewSelectedReplacement();
        workflow.applyPreviewedEdit();
        await workflow.previewSelectedReplacement();
        final activePlan = workflow.state.plan;
        final activePreview = workflow.state.preview;
        final activeHistory = workflow.state.history;

        await workflow.importShareCode(truncatedCode);

        expect(workflow.state.error?.kind, MvpWorkflowErrorKind.importFailed);
        expect(workflow.state.plan, same(activePlan));
        expect(workflow.state.preview, same(activePreview));
        expect(workflow.state.history, same(activeHistory));
      },
    );

    test(
      'duplicated share-code zlib trailer preserves the active plan',
      () async {
        final engine = _RecordingEngine();
        final workflow = _workflow(engine);
        final xml = File(_fixturePath).readAsStringSync();
        final compressed = zlib.encode(utf8.encode(xml));
        final duplicatedCode = base64Url
            .encode(<int>[
              ...compressed,
              ...compressed.sublist(compressed.length - 4),
            ])
            .replaceAll('=', '');
        await workflow.openFile();
        await workflow.previewSelectedReplacement();
        workflow.applyPreviewedEdit();
        await workflow.previewSelectedReplacement();
        final activePlan = workflow.state.plan;
        final activePreview = workflow.state.preview;
        final activeHistory = workflow.state.history;

        await workflow.importShareCode(duplicatedCode);

        expect(workflow.state.error?.kind, MvpWorkflowErrorKind.importFailed);
        expect(workflow.state.plan, same(activePlan));
        expect(workflow.state.preview, same(activePreview));
        expect(workflow.state.history, same(activeHistory));
      },
    );

    test('invalid retry clears the earlier queued share code', () async {
      final engine = _RecordingEngine();
      final workflow = _workflow(engine);
      final code = File(_fixtureCodePath).readAsStringSync();
      await workflow.openFile();
      await workflow.previewSelectedReplacement();
      workflow.applyPreviewedEdit();
      final activePlan = workflow.state.plan;
      final activeHistory = workflow.state.history;

      await workflow.importShareCode(code);
      expect(workflow.state.hasPendingPlanChange, isTrue);

      await workflow.importShareCode('not a valid share code!');

      expect(workflow.state.error?.kind, MvpWorkflowErrorKind.importFailed);
      expect(workflow.state.hasPendingPlanChange, isFalse);
      expect(workflow.state.pendingSourceSwitch, isNull);
      expect(workflow.state.pendingShareCode, isNull);
      await workflow.discardAndSwitchSource();
      expect(workflow.state.plan, same(activePlan));
      expect(workflow.state.history, same(activeHistory));
    });
  });
}
