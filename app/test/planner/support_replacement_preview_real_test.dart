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

String _reorderSelectedGroupSupportFirst(String xml) {
  const activeMarker = 'gemId="Metadata/Items/Gems/SkillGemEssenceDrain"';
  const supportMarker = 'gemId="Metadata/Items/Gems/SupportGemPersistence"';
  final activeStart = xml.indexOf(activeMarker);
  final skillStart = xml.lastIndexOf('<Skill ', activeStart);
  final skillEnd = xml.indexOf('</Skill>', activeStart);
  final group = xml.substring(skillStart, skillEnd);
  final lines = group.split('\n');
  final activeIndex = lines.indexWhere((line) => line.contains(activeMarker));
  final activeLine = lines.removeAt(activeIndex);
  final supportIndex = lines.indexWhere((line) => line.contains(supportMarker));
  lines.insert(supportIndex + 1, activeLine);
  return xml.substring(0, skillStart) +
      lines.join('\n') +
      xml.substring(skillEnd);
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
            'to run the real PoB2 support preview.'
      : false;
  final importedAt = DateTime.utc(2026, 12, 29, 18);

  group('real support replacement preview', () {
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
      final multishot = imported.snapshot.skillGroups
          .expand((group) => group.supports)
          .firstWhere(
            (gem) =>
                gem.id == GemId('Metadata/Items/Gems/SupportGemScattershot'),
          );
      final replacement = SupportGemTemplate.fromSnapshot(multishot);
      expect(replacement.displayName, 'Multishot I');
      expect(replacement.skillId, 'SupportMultishotPlayer');
      final edit = ReplaceSupportEdit(
        skillGroupId: imported.selectedSkillGroupId!,
        replacedSupportId: GemId('Metadata/Items/Gems/SupportGemPersistence'),
        replacement: replacement,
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

      final preview = await service.previewSupportReplacement(
        state: state,
        edit: edit,
        candidateRevisionId: RevisionId('candidate-1'),
        requestIdPrefix: 'w07-real',
      );

      expect(preview.targetRevisionId, RevisionId('working-1'));
      expect(preview.candidateRevision.id, RevisionId('candidate-1'));
      expect(
        preview.baselineReply.metrics[MetricKey.totalDps]!.value,
        56.84375,
      );
      expect(preview.baselineReply.metrics[MetricKey.manaCost]!.value, 12.0);
      expect(preview.candidateReply.metrics[MetricKey.totalDps]!.value, 29.425);
      expect(preview.candidateReply.metrics[MetricKey.manaCost]!.value, 10.0);
      expect(preview.deltaFor(MetricKey.totalDps), closeTo(-27.41875, 1e-9));
      expect(preview.deltaFor(MetricKey.manaCost), -2.0);
      expect(preview.warnings, isEmpty);

      final baselineAgainRequest = state.requestForRevision(
        revision: state.working,
        requestId: 'w07-real-baseline',
      );
      final baselineAgain = await engine.evaluate(baselineAgainRequest);
      expect(
        baselineAgain.toJsonString(),
        preview.baselineReply.toJsonString(),
      );

      expect(state.working.input.xml, originalXml);
      expect(state.reference.revision.input.xml, referenceXml);
      final candidateGroup = preview.candidateRevision.snapshot.findSkillGroup(
        imported.selectedSkillGroupId!,
      )!;
      expect(candidateGroup.supports.map((gem) => gem.displayName).toList(), [
        'Multishot I',
        'Swift Affliction I',
      ]);
      expect(candidateGroup.activeSkill.displayName, 'Essence Drain');
    });

    test('replaces a support in a reordered group by role', () async {
      const importer = Pob2XmlImporter();
      final originalXml = File(buildXmlPath!).readAsStringSync();
      final reorderedXml = _reorderSelectedGroupSupportFirst(originalXml);
      final imported = importer.importXml(
        reorderedXml,
        sourceName: 'reordered_pinned_fixture.xml',
        importedAt: importedAt,
      );
      expect(imported.provenance.importStatus, SourceImportStatus.complete);
      final state = PlannerState.fromReference(
        reference: imported.reference,
        workingId: RevisionId('working-1'),
        selectedSkillGroupId: imported.selectedSkillGroupId!,
        scenario: Scenario(enemyPreset: 'Pinnacle', areaLevel: 82),
        engine: EngineVersion('0.28.1'),
        gameData: GameDataVersion('1_0'),
      );
      final replacement = SupportGemTemplate(
        gemId: 'Metadata/Items/Gems/SupportGemScattershot',
        displayName: 'Multishot I',
        skillId: 'SupportMultishotPlayer',
        variantId: 'MultishotSupport',
      );
      final edit = ReplaceSupportEdit(
        skillGroupId: imported.selectedSkillGroupId!,
        replacedSupportId: GemId('Metadata/Items/Gems/SupportGemPersistence'),
        replacement: replacement,
      );
      final engine = ProcessCalculatorEngine.pob2(
        luaExecutablePath: luaExecutable!,
        runtimeDirectory: runtimeDirectory!,
        wrapperScriptPath: wrapperScriptPath,
        timeout: const Duration(seconds: 60),
      );
      final preview = await PlannerPreviewService(engine: engine)
          .previewSupportReplacement(
            state: state,
            edit: edit,
            requestIdPrefix: 'w07-real-reordered',
          );

      expect(
        preview.baselineReply.metrics[MetricKey.totalDps]!.value,
        56.84375,
      );
      expect(preview.baselineReply.metrics[MetricKey.manaCost]!.value, 12.0);
      expect(preview.candidateReply.metrics[MetricKey.totalDps]!.value, 29.425);
      expect(preview.candidateReply.metrics[MetricKey.manaCost]!.value, 10.0);
      expect(
        preview.candidateRevision.id.value,
        startsWith('working-1-candidate-'),
      );
      final candidateGroup = preview.candidateRevision.snapshot.findSkillGroup(
        imported.selectedSkillGroupId!,
      )!;
      expect(candidateGroup.index, 3);
      expect(candidateGroup.activeSkill.displayName, 'Essence Drain');
      expect(candidateGroup.supports.map((gem) => gem.displayName).toList(), [
        'Multishot I',
        'Swift Affliction I',
      ]);
      final reimported = importer.importXml(
        preview.candidateRevision.input.xml,
        sourceName: 'candidate_reordered.xml',
        importedAt: importedAt,
      );
      final reimportedGroup = reimported.snapshot.findSkillGroup(
        imported.selectedSkillGroupId!,
      )!;
      expect(reimportedGroup.index, 3);
      expect(reimportedGroup.activeSkill.displayName, 'Essence Drain');
      expect(reimportedGroup.supports.map((gem) => gem.displayName).toList(), [
        'Multishot I',
        'Swift Affliction I',
      ]);
      expect(state.working.input.xml, reorderedXml);
    });
  }, skip: skipReason);
}
