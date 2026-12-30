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
  if (activeStart < 0) {
    throw StateError('Fixture has no Essence Drain gem.');
  }
  final skillStart = xml.lastIndexOf('<Skill ', activeStart);
  final skillEnd = xml.indexOf('</Skill>', activeStart);
  if (skillStart < 0 || skillEnd < 0) {
    throw StateError('Could not locate the Essence Drain skill group.');
  }
  final group = xml.substring(skillStart, skillEnd);
  final lines = group.split('\n');
  final activeIndex = lines.indexWhere((line) => line.contains(activeMarker));
  final activeLine = lines.removeAt(activeIndex);
  final supportIndex = lines.indexWhere((line) => line.contains(supportMarker));
  if (supportIndex < 0) {
    throw StateError('Fixture has no Prolonged Duration support gem.');
  }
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
            'to run the real PoB2 import.'
      : false;
  final importedAt = DateTime.utc(2026, 12, 29, 16);

  group('real PoB2 XML import', () {
    test('imports the pinned fixture into planner state', () {
      const importer = Pob2XmlImporter();
      final result = importer.importFile(
        buildXmlPath!,
        sourceIdentifier: 'w02-pinned-fixture',
        importedAt: importedAt,
      );
      final originalXml = File(buildXmlPath).readAsStringSync();

      expect(result.reference.revision.input.xml, originalXml);
      expect(result.provenance.sourceType, PlannerSourceType.pob2Xml);
      expect(result.provenance.sourceName, isNotEmpty);
      expect(result.provenance.sourceIdentifier, 'w02-pinned-fixture');
      expect(result.provenance.formatVersion, '0_1');
      expect(result.provenance.importStatus, SourceImportStatus.complete);
      expect(result.provenance.importedAt, importedAt);
      expect(result.sourceCoverage.isComplete, isTrue);
      for (final section in SourceSection.values) {
        expect(
          result.sourceCoverage.statusOf(section),
          CoverageStatus.available,
        );
      }

      final details = result.snapshot.character!;
      expect(details.level, 20);
      expect(details.className, 'Witch');
      expect(details.ascendancyName, 'Lich');
      expect(details.targetVersion, '0_1');

      expect(result.snapshot.slots, hasLength(29));
      final weapon = result.snapshot.findSlot(SlotId('slot-1'))!;
      expect(weapon.displayLabel, 'Weapon 1');
      expect(weapon.itemId, '5');
      expect(weapon.itemName, 'The Wicked Quill');
      expect(weapon.itemText, contains('Rarity: UNIQUE'));
      final belt = result.snapshot.findSlot(SlotId('slot-15'))!;
      expect(belt.displayLabel, 'Belt');
      expect(belt.itemName, "Meginord's Girdle");
      final emptyRing = result.snapshot.findSlot(SlotId('slot-14'))!;
      expect(emptyRing.displayLabel, 'Ring 3');
      expect(emptyRing.itemId, isNull);
      expect(emptyRing.itemName, isNull);

      expect(result.selectedSkillGroupId, SkillGroupId('skill-group-3'));
      expect(result.snapshot.skillGroups, hasLength(10));
      final selected = result.snapshot.findSkillGroup(
        SkillGroupId('skill-group-3'),
      )!;
      expect(selected.index, 3);
      expect(selected.displayLabel, 'Essence Drain');
      expect(selected.activeSkill.displayName, 'Essence Drain');
      expect(selected.activeSkill.level, 5);
      expect(selected.supports.map((gem) => gem.displayName).toList(), [
        'Prolonged Duration I',
        'Swift Affliction I',
      ]);
      final labelled = result.snapshot.findSkillGroup(
        SkillGroupId('skill-group-10'),
      )!;
      expect(labelled.displayLabel, 'On Kill Monster Explosion');

      expect(result.snapshot.passiveTreeVersion, '1_0');
      expect(result.snapshot.passiveNodeIds, isNotEmpty);
      expect(result.snapshot.passiveNodeIds, containsAll([59, 116, 2254]));
    });

    test(
      'loads the imported fixture through the calculator baseline',
      () async {
        const importer = Pob2XmlImporter();
        final result = importer.importFile(
          buildXmlPath!,
          sourceIdentifier: 'w02-pinned-fixture',
          importedAt: importedAt,
        );
        final state = PlannerState.fromReference(
          reference: result.reference,
          workingId: RevisionId('working-1'),
          selectedSkillGroupId: result.selectedSkillGroupId!,
          scenario: Scenario(enemyPreset: 'Pinnacle', areaLevel: 82),
          engine: EngineVersion('0.28.1'),
          gameData: GameDataVersion('1_0'),
        );
        final request = state.requestForRevision(
          revision: state.working,
          requestId: 'w06-real-0001',
          buildRevision: 'w06-real-0001',
        );
        final engine = ProcessCalculatorEngine.pob2(
          luaExecutablePath: luaExecutable!,
          runtimeDirectory: runtimeDirectory!,
          wrapperScriptPath: wrapperScriptPath,
          timeout: const Duration(seconds: 60),
        );

        final reply = await engine.evaluate(request);

        expect(reply.buildRevision, 'w06-real-0001');
        expect(reply.skillGroup.index, 3);
        expect(reply.scenario.enemyPreset, 'Pinnacle');
        expect(reply.scenario.areaLevel, 82);
        expect(
          reply.metrics[MetricKey.totalDps]!.status,
          MetricStatus.measured,
        );
        expect(reply.metrics[MetricKey.totalDps]!.unit, MetricUnit.dps);
        expect(reply.metrics[MetricKey.totalDps]!.value, 56.84375);
        expect(
          reply.metrics[MetricKey.manaCost]!.status,
          MetricStatus.measured,
        );
        expect(reply.metrics[MetricKey.manaCost]!.unit, MetricUnit.mana);
        expect(reply.metrics[MetricKey.manaCost]!.value, 12.0);
      },
    );
    test(
      'identifies reordered gems and matches the calculator baseline',
      () async {
        const importer = Pob2XmlImporter();
        final originalXml = File(buildXmlPath!).readAsStringSync();
        final reorderedXml = _reorderSelectedGroupSupportFirst(originalXml);
        final result = importer.importXml(
          reorderedXml,
          sourceName: 'reordered_pinned_fixture.xml',
          importedAt: importedAt,
        );

        expect(result.provenance.importStatus, SourceImportStatus.complete);
        expect(result.selectedSkillGroupId, SkillGroupId('skill-group-3'));
        final group = result.snapshot.findSkillGroup(
          SkillGroupId('skill-group-3'),
        )!;
        expect(group.index, 3);
        expect(group.activeSkill.displayName, 'Essence Drain');
        expect(group.supports.map((gem) => gem.displayName).toList(), [
          'Prolonged Duration I',
          'Swift Affliction I',
        ]);

        final state = PlannerState.fromReference(
          reference: result.reference,
          workingId: RevisionId('working-1'),
          selectedSkillGroupId: result.selectedSkillGroupId!,
          scenario: Scenario(enemyPreset: 'Pinnacle', areaLevel: 82),
          engine: EngineVersion('0.28.1'),
          gameData: GameDataVersion('1_0'),
        );
        final request = state.requestForRevision(
          revision: state.working,
          requestId: 'w06-real-reordered',
          buildRevision: 'w06-real-reordered',
        );
        final engine = ProcessCalculatorEngine.pob2(
          luaExecutablePath: luaExecutable!,
          runtimeDirectory: runtimeDirectory!,
          wrapperScriptPath: wrapperScriptPath,
          timeout: const Duration(seconds: 60),
        );
        final reply = await engine.evaluate(request);

        expect(reply.skillGroup.index, 3);
        expect(reply.metrics[MetricKey.totalDps]!.value, 56.84375);
        expect(reply.metrics[MetricKey.manaCost]!.value, 12.0);
      },
    );
  }, skip: skipReason);
}
