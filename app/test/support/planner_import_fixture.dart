import 'package:psc/calculator.dart';
import 'package:psc/planner.dart';

const String plannerFixtureXml =
    '<PathOfBuilding2><Build level="20" className="Witch" '
    'ascendClassName="Lich" targetVersion="0_1" mainSocketGroup="3"/>'
    '<Tree><Spec treeVersion="1_0" classId="1" ascendClassId="3" '
    'nodes="59,116,2254"/></Tree>'
    '<Skills><SkillSet id="1">'
    '<Skill enabled="true"><Gem nameSpec="Essence Drain" level="5" '
    'gemId="Metadata/Items/Gems/SkillGemEssenceDrain" '
    'skillId="EssenceDrainPlayer" variantId="EssenceDrain"/>'
    '<Gem nameSpec="Prolonged Duration I" level="1" '
    'gemId="Metadata/Items/Gems/SupportGemPersistence" '
    'skillId="ProlongedDurationSupportPlayer" '
    'variantId="ProlongedDurationSupport"/>'
    '<Gem nameSpec="Swift Affliction I" level="1" '
    'gemId="Metadata/Items/Gem/SupportGemSwiftAffliction" '
    'skillId="SupportSwiftAfflictionPlayer" '
    'variantId="SwiftAfflictionSupport"/>'
    '</Skill>'
    '<Skill enabled="true"><Gem nameSpec="Contagion" level="5" '
    'gemId="Metadata/Items/Gems/SkillGemContagion" '
    'skillId="ContagionPlayer" variantId="Contagion"/></Skill>'
    '</SkillSet></Skills></PathOfBuilding2>';

final SkillGroupId plannerFixtureSelectedGroupId = SkillGroupId('group-3');
final SkillGroupId plannerFixtureNoSupportsGroupId = SkillGroupId(
  'group-no-supports',
);
final SlotId plannerFixtureWeaponSlotId = SlotId('slot-weapon-1');
final GemId plannerFixtureEssenceDrainGemId = GemId(
  'Metadata/Items/Gems/SkillGemEssenceDrain',
);
final GemId plannerFixturePersistenceGemId = GemId(
  'Metadata/Items/Gems/SupportGemPersistence',
);
final GemId plannerFixtureSwiftAfflictionGemId = GemId(
  'Metadata/Items/Gem/SupportGemSwiftAffliction',
);
final GemId plannerFixtureContagionGemId = GemId(
  'Metadata/Items/Gems/SkillGemContagion',
);

CharacterSnapshot plannerFixtureSnapshot() {
  return CharacterSnapshot(
    slots: [
      EquipmentSlot(
        id: plannerFixtureWeaponSlotId,
        displayLabel: 'Weapon 1',
        itemId: '5',
        itemName: 'The Wicked Quill, Withered Wand',
        itemText: 'Rarity: UNIQUE\nThe Wicked Quill, Withered Wand',
      ),
      EquipmentSlot(id: SlotId('slot-helmet-1'), displayLabel: 'Helmet'),
    ],
    skillGroups: [
      SkillGroupSnapshot(
        id: plannerFixtureSelectedGroupId,
        index: 3,
        displayLabel: 'Essence Drain',
        activeSkill: SkillGemSnapshot(
          id: plannerFixtureEssenceDrainGemId,
          displayName: 'Essence Drain',
          kind: GemKind.activeSkill,
          level: 5,
          quality: 0,
          variantId: 'EssenceDrain',
        ),
        supports: [
          SkillGemSnapshot(
            id: plannerFixturePersistenceGemId,
            displayName: 'Prolonged Duration I',
            kind: GemKind.support,
            level: 1,
            quality: 0,
            variantId: 'ProlongedDurationSupport',
          ),
          SkillGemSnapshot(
            id: plannerFixtureSwiftAfflictionGemId,
            displayName: 'Swift Affliction I',
            kind: GemKind.support,
            level: 1,
            quality: 0,
            variantId: 'SwiftAfflictionSupport',
          ),
        ],
      ),
      SkillGroupSnapshot(
        id: plannerFixtureNoSupportsGroupId,
        index: 4,
        displayLabel: 'Contagion',
        activeSkill: SkillGemSnapshot(
          id: plannerFixtureContagionGemId,
          displayName: 'Contagion',
          kind: GemKind.activeSkill,
          level: 5,
          quality: 0,
          variantId: 'Contagion',
        ),
      ),
    ],
    passiveNodeIds: const [59, 116, 2254],
    passiveTreeVersion: '1_0',
  );
}

ImportedReference buildPlannerImportFixture() {
  return ImportedReference(
    revision: PlannerRevision(
      id: RevisionId('reference-1'),
      input: BuildInput(
        format: BuildInputFormat.pob2Xml,
        xml: plannerFixtureXml,
      ),
      snapshot: plannerFixtureSnapshot(),
    ),
    provenance: SourceProvenance(
      sourceType: PlannerSourceType.pob2Xml,
      sourceName: 'PSC W02 Probe 1_0.xml',
      sourceIdentifier: 'fixture-w02-probe-1_0',
      formatVersion: '0_1',
      importStatus: SourceImportStatus.partial,
      coverage: SourceCoverage({
        SourceSection.character: CoverageStatus.available,
        SourceSection.gear: CoverageStatus.available,
        SourceSection.skills: CoverageStatus.available,
        SourceSection.passives: CoverageStatus.partial,
        SourceSection.configuration: CoverageStatus.unavailable,
      }),
      importedAt: DateTime.utc(2026, 12, 29, 12),
    ),
  );
}
