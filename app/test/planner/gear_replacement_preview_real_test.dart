import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psc/calculator.dart';
import 'package:psc/planner.dart';

String? _environment(String name) {
  final value = Platform.environment[name];
  if (value == null || value.isEmpty) {
    return null;
  }
  return value;
}

void main() {
  final runtimeDirectory = _environment('PSC_POB2_RUNTIME');
  final luaExecutable = _environment('PSC_POB2_LUAJIT');
  final buildXmlPath = _environment('PSC_POB2_BUILD_XML');
  final wrapperScriptPath =
      _environment('PSC_POB2_WRAPPER') ??
      File('../scripts/pob2/evaluate.lua').absolute.path;
  final skipReason =
      runtimeDirectory == null || luaExecutable == null || buildXmlPath == null
      ? 'Set PSC_POB2_RUNTIME, PSC_POB2_LUAJIT, and PSC_POB2_BUILD_XML '
            'to run the real PoB2 gear preview.'
      : false;
  final importedAt = DateTime.utc(2026, 12, 30, 12);

  group('real gear replacement preview', () {
    test('matches the PoB2 baseline and candidate values', () async {
      const importer = Pob2XmlImporter();
      final imported = importer.importFile(
        buildXmlPath!,
        sourceIdentifier: 'w02-pinned-fixture',
        importedAt: importedAt,
      );
      final state = PlannerState.fromReference(
        reference: imported.reference,
        workingId: RevisionId('working-1'),
        selectedSkillGroupId: imported.selectedSkillGroupId!,
        scenario: Scenario(enemyPreset: 'Pinnacle', areaLevel: 82),
        engine: EngineVersion('0.28.1'),
        gameData: GameDataVersion('1_0'),
      );
      final helmet = state.working.snapshot.findSlot(SlotId('slot-7'))!;
      expect(helmet.displayLabel, 'Helmet');
      expect(helmet.itemName, 'Goldrim');
      final replacement = ConcreteItemTemplate(
        displayName: 'P06 Test Crown',
        baseType: 'Felt Cap',
        text:
            'Rarity: RARE\n'
            'P06 Test Crown\n'
            'Felt Cap\n'
            'Evasion: 122\n'
            'Unique ID: '
            '0c5d9f0e9ad4f0f2cf57c07d01e2a6e4f17a4d3f7f2c4f3f9a0e8b9c7d6e5f4a\n'
            'Item Level: 80\n'
            'Quality: 0\n'
            'LevelReq: 0\n'
            'Implicits: 0\n'
            '+3 to Level of all Spell Skills',
        category: GearSlotCategory.helmet,
      );
      final engine = ProcessCalculatorEngine.pob2(
        luaExecutablePath: luaExecutable!,
        runtimeDirectory: runtimeDirectory!,
        wrapperScriptPath: wrapperScriptPath,
        timeout: const Duration(seconds: 60),
      );
      final service = PlannerPreviewService(engine: engine);
      final originalXml = state.working.input.xml;
      final referenceXml = state.reference.revision.input.xml;

      final preview = await service.previewGearReplacement(
        state: state,
        edit: ReplaceGearEdit(
          slotId: SlotId('slot-7'),
          replacement: replacement,
        ),
        candidateRevisionId: RevisionId('gear-candidate-1'),
        requestIdPrefix: 'p06-real',
      );

      expect(preview.targetRevisionId, RevisionId('working-1'));
      expect(preview.candidateRevision.id, RevisionId('gear-candidate-1'));
      expect(
        preview.baselineReply.metrics[MetricKey.totalDps]!.value,
        56.84375,
      );
      expect(preview.baselineReply.metrics[MetricKey.manaCost]!.value, 12.0);
      expect(
        preview.candidateReply.metrics[MetricKey.totalDps]!.value,
        100.98125,
      );
      expect(preview.candidateReply.metrics[MetricKey.manaCost]!.value, 18.0);
      expect(preview.deltaFor(MetricKey.totalDps), closeTo(44.1375, 1e-9));
      expect(preview.deltaFor(MetricKey.manaCost), 6.0);
      expect(preview.warnings, isEmpty);
      expect(preview.candidateRevision.input.xml, isNot(originalXml));
      expect(state.working.input.xml, originalXml);
      expect(state.reference.revision.input.xml, referenceXml);

      final candidateSlot = preview.candidateRevision.snapshot.findSlot(
        SlotId('slot-7'),
      )!;
      expect(candidateSlot.itemName, 'P06 Test Crown');
      expect(
        candidateSlot.itemText,
        contains('+3 to Level of all Spell Skills'),
      );
      expect(candidateSlot.itemUnavailable, isFalse);
    });
  }, skip: skipReason);
}
