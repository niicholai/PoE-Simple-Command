import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psc/calculator.dart';
import 'package:psc/planner.dart';

PlannerState _stateFor(
  Pob2ImportResult result, {
  SkillGroupId? selectedSkillGroupId,
}) {
  final selected = selectedSkillGroupId ?? result.selectedSkillGroupId;
  if (selected == null) {
    throw StateError('Fixture import did not select a skill group.');
  }
  return PlannerState.fromReference(
    reference: result.reference,
    workingId: RevisionId('working-1'),
    selectedSkillGroupId: selected,
    scenario: Scenario(enemyPreset: 'Pinnacle', areaLevel: 82),
    engine: EngineVersion('0.28.1'),
    gameData: GameDataVersion('1_0'),
  );
}

void main() {
  const importer = Pob2XmlImporter();
  final fullFixturePath = 'test/fixtures/pob2_import_fixture.xml';
  final partialFixturePath = 'test/fixtures/pob2_import_partial_fixture.xml';
  final importedAt = DateTime.utc(2026, 12, 29, 15);

  group('PoB2 XML importer', () {
    test('maps the fixture fields and preserves the original input', () {
      final xml = File(fullFixturePath).readAsStringSync();
      final result = importer.importFile(
        fullFixturePath,
        sourceIdentifier: 'fixture-full',
        importedAt: importedAt,
      );

      expect(result.reference.revision.id, RevisionId('reference-1'));
      expect(result.reference.revision.input.format, BuildInputFormat.pob2Xml);
      expect(result.reference.revision.input.xml, xml);
      expect(result.provenance.sourceType, PlannerSourceType.pob2Xml);
      expect(result.provenance.sourceName, 'pob2_import_fixture.xml');
      expect(result.provenance.sourceIdentifier, 'fixture-full');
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

      expect(result.snapshot.slots, hasLength(2));
      final weapon = result.snapshot.findSlot(SlotId('slot-1'))!;
      expect(weapon.displayLabel, 'Weapon 1');
      expect(weapon.itemId, '5');
      expect(weapon.itemName, 'Test Quill');
      expect(weapon.itemText, contains('Rarity: UNIQUE'));
      expect(weapon.itemText, contains('Withered Wand'));
      final helmet = result.snapshot.findSlot(SlotId('slot-2'))!;
      expect(helmet.displayLabel, 'Helmet');
      expect(helmet.itemId, isNull);
      expect(helmet.itemName, isNull);
      expect(helmet.itemText, isNull);

      expect(result.selectedSkillGroupId, SkillGroupId('skill-group-3'));
      expect(result.snapshot.skillGroups, hasLength(3));
      final noSupports = result.snapshot.findSkillGroup(
        SkillGroupId('skill-group-2'),
      )!;
      expect(noSupports.displayLabel, 'Contagion');
      expect(noSupports.supports, isEmpty);
      expect(
        result.snapshot.findSkillGroup(SkillGroupId('skill-group-99')),
        isNull,
      );

      final essenceDrain = result.snapshot.findSkillGroup(
        SkillGroupId('skill-group-3'),
      )!;
      expect(essenceDrain.index, 3);
      expect(essenceDrain.displayLabel, 'Essence Drain');
      expect(
        essenceDrain.activeSkill.id,
        GemId('Metadata/Items/Gems/SkillGemEssenceDrain'),
      );
      expect(essenceDrain.activeSkill.displayName, 'Essence Drain');
      expect(essenceDrain.activeSkill.kind, GemKind.activeSkill);
      expect(essenceDrain.activeSkill.level, 5);
      expect(essenceDrain.activeSkill.quality, 0);
      expect(essenceDrain.supports, hasLength(2));
      expect(
        essenceDrain.supports.first.id,
        GemId('Metadata/Items/Gems/SupportGemPersistence'),
      );
      expect(essenceDrain.supports.first.displayName, 'Prolonged Duration I');
      expect(essenceDrain.supports.first.kind, GemKind.support);
      expect(
        essenceDrain.supports.last.id,
        GemId('Metadata/Items/Gem/SupportGemSwiftAffliction'),
      );
      expect(essenceDrain.supports.last.displayName, 'Swift Affliction I');

      expect(result.snapshot.passiveTreeVersion, '1_0');
      expect(result.snapshot.passiveNodeIds, [59, 116, 2254]);

      final state = _stateFor(result);
      final request = state.requestForRevision(
        revision: state.working,
        requestId: 'req-import',
      );
      expect(request.input.xml, xml);
      expect(request.buildRevision, 'working-1');
      expect(request.skillGroup.index, 3);
      expect(request.scenario.enemyPreset, 'Pinnacle');
      expect(request.scenario.areaLevel, 82);
      expect(request.engine.version, '0.28.1');
      expect(request.gameData.version, '1_0');
    });

    test('records partial fixture coverage and unavailable sections', () {
      final xml = File(partialFixturePath).readAsStringSync();
      final result = importer.importXml(
        xml,
        sourceName: 'pob2_import_partial_fixture.xml',
        importedAt: importedAt,
      );

      expect(result.provenance.importStatus, SourceImportStatus.partial);
      expect(result.sourceCoverage.isComplete, isFalse);
      expect(
        result.sourceCoverage.statusOf(SourceSection.character),
        CoverageStatus.available,
      );
      expect(
        result.sourceCoverage.statusOf(SourceSection.gear),
        CoverageStatus.partial,
      );
      expect(
        result.sourceCoverage.statusOf(SourceSection.skills),
        CoverageStatus.partial,
      );
      expect(
        result.sourceCoverage.statusOf(SourceSection.passives),
        CoverageStatus.unavailable,
      );
      expect(
        result.sourceCoverage.statusOf(SourceSection.configuration),
        CoverageStatus.unavailable,
      );

      expect(result.snapshot.character!.className, 'Witch');
      expect(result.snapshot.slots, hasLength(1));
      final slot = result.snapshot.findSlot(SlotId('slot-1'))!;
      expect(slot.displayLabel, 'Weapon 1');
      expect(slot.itemId, '77');
      expect(slot.itemName, isNull);
      expect(result.snapshot.skillGroups, hasLength(1));
      expect(result.snapshot.skillGroups.first.index, 1);
      expect(result.snapshot.passiveTreeVersion, isNull);
      expect(result.snapshot.passiveNodeIds, isEmpty);
      expect(result.selectedSkillGroupId, SkillGroupId('skill-group-4'));
      expect(
        result.snapshot.findSkillGroup(SkillGroupId('skill-group-4')),
        isNull,
      );

      final state = _stateFor(result);
      expect(
        () => state.requestForRevision(
          revision: state.working,
          requestId: 'req-missing-selected',
        ),
        throwsA(isA<PlannerModelException>()),
      );
    });

    test('identifies gem roles when supports precede the active skill', () {
      final xml = File('test/fixtures/pob2_import_reordered_fixture.xml')
          .readAsStringSync();
      final result = importer.importXml(
        xml,
        sourceName: 'pob2_import_reordered_fixture.xml',
        importedAt: importedAt,
      );

      expect(result.provenance.importStatus, SourceImportStatus.complete);
      expect(
        result.sourceCoverage.statusOf(SourceSection.skills),
        CoverageStatus.available,
      );
      expect(result.selectedSkillGroupId, SkillGroupId('skill-group-3'));
      final group = result.snapshot.findSkillGroup(
        SkillGroupId('skill-group-3'),
      )!;
      expect(group.index, 3);
      expect(group.displayLabel, 'Essence Drain');
      expect(group.activeSkill.displayName, 'Essence Drain');
      expect(
        group.activeSkill.id,
        GemId('Metadata/Items/Gems/SkillGemEssenceDrain'),
      );
      expect(group.activeSkill.kind, GemKind.activeSkill);
      expect(group.supports.map((gem) => gem.displayName).toList(), [
        'Prolonged Duration I',
        'Swift Affliction I',
      ]);
      expect(group.supports.map((gem) => gem.kind).toSet(), {GemKind.support});
    });

    test('reports a partial result when a group role is unverified', () {
      final xml = File('test/fixtures/pob2_import_unverified_role_fixture.xml')
          .readAsStringSync();
      final result = importer.importXml(
        xml,
        sourceName: 'pob2_import_unverified_role_fixture.xml',
        importedAt: importedAt,
      );

      expect(result.provenance.importStatus, SourceImportStatus.partial);
      expect(
        result.sourceCoverage.statusOf(SourceSection.skills),
        CoverageStatus.partial,
      );
      expect(result.selectedSkillGroupId, SkillGroupId('skill-group-3'));
      expect(
        result.snapshot.findSkillGroup(SkillGroupId('skill-group-1')),
        isNotNull,
      );
      expect(
        result.snapshot.findSkillGroup(SkillGroupId('skill-group-2')),
        isNull,
      );
      final group = result.snapshot.findSkillGroup(
        SkillGroupId('skill-group-3'),
      )!;
      expect(group.index, 3);
      expect(group.activeSkill.displayName, 'Essence Drain');
      expect(group.supports.map((gem) => gem.displayName).toList(), [
        'Prolonged Duration I',
      ]);
    });

    test('distinguishes unknown slot content from an explicit empty slot', () {
      final xml = File('test/fixtures/pob2_import_unknown_slot_fixture.xml')
          .readAsStringSync();
      final result = importer.importXml(
        xml,
        sourceName: 'pob2_import_unknown_slot_fixture.xml',
        importedAt: importedAt,
      );

      expect(
        result.sourceCoverage.statusOf(SourceSection.gear),
        CoverageStatus.partial,
      );
      final unknown = result.snapshot.findSlot(SlotId('slot-1'))!;
      expect(unknown.displayLabel, 'Weapon 1');
      expect(unknown.itemId, isNull);
      expect(unknown.itemUnavailable, isTrue);
      final empty = result.snapshot.findSlot(SlotId('slot-2'))!;
      expect(empty.displayLabel, 'Helmet');
      expect(empty.itemId, isNull);
      expect(empty.itemUnavailable, isFalse);
    });

    test('marks an item record with no readable contents unavailable', () {
      final result = importer.importFile(
        'test/fixtures/pob2_import_empty_item_fixture.xml',
        importedAt: importedAt,
      );

      expect(
        result.sourceCoverage.statusOf(SourceSection.gear),
        CoverageStatus.partial,
      );
      final slot = result.snapshot.findSlot(SlotId('slot-1'))!;
      expect(slot.itemId, '5');
      expect(slot.itemName, isNull);
      expect(slot.itemText, isNull);
      expect(slot.itemUnavailable, isTrue);
    });

    test('records unavailable and known-empty skills without a selection', () {
      for (final fixture in <String>[
        'test/fixtures/pob2_import_no_skills_fixture.xml',
        'test/fixtures/pob2_import_empty_skills_fixture.xml',
      ]) {
        final result = importer.importFile(fixture);
        expect(result.snapshot.slots, hasLength(2));
        expect(result.snapshot.skillGroups, isEmpty);
        expect(result.selectedSkillGroupId, isNull);
      }
      final absent = importer.importFile(
        'test/fixtures/pob2_import_no_skills_fixture.xml',
      );
      expect(
        absent.sourceCoverage.statusOf(SourceSection.skills),
        CoverageStatus.unavailable,
      );
      final empty = importer.importFile(
        'test/fixtures/pob2_import_empty_skills_fixture.xml',
      );
      expect(
        empty.sourceCoverage.statusOf(SourceSection.skills),
        CoverageStatus.available,
      );
    });

    test('rejects malformed files and leaves the current plan intact', () {
      final xml = File(fullFixturePath).readAsStringSync();
      final result = importer.importXml(
        xml,
        sourceName: 'pob2_import_fixture.xml',
        importedAt: importedAt,
      );
      final currentState = _stateFor(result);
      final currentReference = currentState.reference;
      final currentWorking = currentState.working;
      final requestBefore = currentState
          .requestForRevision(
            revision: currentWorking,
            requestId: 'req-before-failure',
          )
          .toJsonString();

      final malformedInputs = <String>[
        '',
        '<PathOfBuilding2><Build',
        '<OtherRoot/>',
        '<PathOfBuilding2><Skills/></PathOfBuilding2>',
      ];
      for (final malformed in malformedInputs) {
        expect(
          () => importer.importXml(malformed, sourceName: 'bad.xml'),
          throwsA(isA<Pob2ImportException>()),
        );
      }
      expect(
        () =>
            importer.importFile('test/fixtures/does-not-exist-psc-fixture.xml'),
        throwsA(isA<Pob2ImportException>()),
      );

      expect(currentState.reference, same(currentReference));
      expect(currentState.working, same(currentWorking));
      expect(currentReference.revision.input.xml, xml);
      expect(currentWorking.input.xml, xml);
      expect(currentWorking.id, RevisionId('working-1'));
      expect(
        currentState
            .requestForRevision(
              revision: currentWorking,
              requestId: 'req-before-failure',
            )
            .toJsonString(),
        requestBefore,
      );
    });
  });
}
