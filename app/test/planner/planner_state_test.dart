import 'package:flutter_test/flutter_test.dart';
import 'package:psc/calculator.dart';
import 'package:psc/planner.dart';

import '../support/planner_import_fixture.dart';

PlannerState _stateFor(
  ImportedReference reference, {
  SkillGroupId? selectedSkillGroupId,
}) {
  return PlannerState.fromReference(
    reference: reference,
    workingId: RevisionId('working-1'),
    selectedSkillGroupId: selectedSkillGroupId ?? plannerFixtureSelectedGroupId,
    scenario: Scenario(enemyPreset: 'Pinnacle', areaLevel: 82),
    engine: EngineVersion('0.28.1'),
    gameData: GameDataVersion('1_0'),
  );
}

void main() {
  group('planner revisions', () {
    test(
      'builds a working revision and candidate without mutating originals',
      () {
        final reference = buildPlannerImportFixture();
        final state = _stateFor(reference);
        final working = state.working;
        final workingGroup = working.snapshot.findSkillGroup(
          plannerFixtureSelectedGroupId,
        )!;

        final candidateGroup = SkillGroupSnapshot(
          id: workingGroup.id,
          index: workingGroup.index,
          displayLabel: workingGroup.displayLabel,
          activeSkill: workingGroup.activeSkill,
          supports: [workingGroup.supports.first],
        );
        final unrelatedGroup = working.snapshot.findSkillGroup(
          plannerFixtureNoSupportsGroupId,
        )!;
        final candidateSnapshot = CharacterSnapshot(
          slots: working.snapshot.slots,
          skillGroups: [candidateGroup, unrelatedGroup],
          passiveNodeIds: working.snapshot.passiveNodeIds,
          passiveTreeVersion: working.snapshot.passiveTreeVersion,
        );
        const candidateXml =
            '<PathOfBuilding2><Build mainSocketGroup="3"/>'
            '</PathOfBuilding2>';
        final candidate = working.createCandidate(
          id: RevisionId('candidate-1'),
          input: BuildInput(
            format: BuildInputFormat.pob2Xml,
            xml: candidateXml,
          ),
          snapshot: candidateSnapshot,
        );

        expect(working.parentId, reference.revision.id);
        expect(candidate.parentId, working.id);
        expect(candidate.id, RevisionId('candidate-1'));
        expect(candidate.input.xml, candidateXml);
        expect(
          candidate.snapshot
              .findSkillGroup(plannerFixtureSelectedGroupId)!
              .supports,
          hasLength(1),
        );

        expect(reference.revision.id, RevisionId('reference-1'));
        expect(reference.revision.input.xml, plannerFixtureXml);
        expect(
          reference.revision.snapshot
              .findSkillGroup(plannerFixtureSelectedGroupId)!
              .supports,
          hasLength(2),
        );
        expect(working.id, RevisionId('working-1'));
        expect(working.input.xml, plannerFixtureXml);
        expect(working.parentId, reference.revision.id);
        expect(
          working.snapshot
              .findSkillGroup(plannerFixtureSelectedGroupId)!
              .supports,
          hasLength(2),
        );

        final nextState = state.withWorkingRevision(candidate);
        expect(nextState.reference, same(reference));
        expect(nextState.working, same(candidate));
        expect(state.working, same(working));
        expect(state.working.id, RevisionId('working-1'));

        final candidateRequest = nextState.requestForRevision(
          revision: candidate,
          requestId: 'req-candidate',
        );
        expect(candidateRequest.buildRevision, 'candidate-1');
        expect(candidateRequest.input.xml, candidateXml);
        expect(candidateRequest.skillGroup.index, 3);
        expect(candidateRequest.scenario.enemyPreset, 'Pinnacle');
        expect(candidateRequest.scenario.areaLevel, 82);

        final referenceRequest = state.requestForRevision(
          revision: reference.revision,
          requestId: 'req-reference',
        );
        expect(referenceRequest.buildRevision, 'reference-1');
        expect(referenceRequest.input.xml, plannerFixtureXml);
        expect(reference.revision.input.xml, plannerFixtureXml);
        expect(working.input.xml, plannerFixtureXml);
      },
    );

    test(
      'keeps skill, gem, and slot identities stable across label changes',
      () {
        final reference = buildPlannerImportFixture();
        final state = _stateFor(reference);
        final working = state.working;
        final originalSlot = working.snapshot.findSlot(
          plannerFixtureWeaponSlotId,
        )!;
        final originalGroup = working.snapshot.findSkillGroup(
          plannerFixtureSelectedGroupId,
        )!;
        final originalSupport = originalGroup.supports.first;

        final renamedSnapshot = CharacterSnapshot(
          slots: [
            EquipmentSlot(
              id: originalSlot.id,
              displayLabel: 'Main Hand',
              itemId: originalSlot.itemId,
              itemName: originalSlot.itemName,
              itemText: originalSlot.itemText,
            ),
            working.snapshot.slots[1],
          ],
          skillGroups: [
            SkillGroupSnapshot(
              id: originalGroup.id,
              index: originalGroup.index,
              displayLabel: 'ED Main',
              activeSkill: SkillGemSnapshot(
                id: originalGroup.activeSkill.id,
                displayName: 'Essence Drain Renamed',
                kind: originalGroup.activeSkill.kind,
                level: originalGroup.activeSkill.level,
                quality: originalGroup.activeSkill.quality,
                variantId: originalGroup.activeSkill.variantId,
                enabled: originalGroup.activeSkill.enabled,
              ),
              supports: [
                SkillGemSnapshot(
                  id: originalSupport.id,
                  displayName: 'Persistence Renamed',
                  kind: originalSupport.kind,
                  level: originalSupport.level,
                  quality: originalSupport.quality,
                  variantId: originalSupport.variantId,
                  enabled: originalSupport.enabled,
                ),
                originalGroup.supports[1],
              ],
              enabled: originalGroup.enabled,
            ),
            working.snapshot.skillGroups[1],
          ],
          passiveNodeIds: working.snapshot.passiveNodeIds,
          passiveTreeVersion: working.snapshot.passiveTreeVersion,
        );
        final candidate = working.createCandidate(
          id: RevisionId('candidate-renamed'),
          snapshot: renamedSnapshot,
        );

        expect(
          candidate.snapshot.findSlot(originalSlot.id)!.displayLabel,
          'Main Hand',
        );
        expect(
          candidate.snapshot.findSlot(originalSlot.id)!.id,
          plannerFixtureWeaponSlotId,
        );
        expect(
          candidate.snapshot.findSkillGroup(originalGroup.id)!.displayLabel,
          'ED Main',
        );
        expect(
          candidate.snapshot.findSkillGroup(originalGroup.id)!.activeSkill.id,
          plannerFixtureEssenceDrainGemId,
        );
        expect(
          candidate.snapshot
              .findSkillGroup(originalGroup.id)!
              .supports
              .first
              .id,
          plannerFixturePersistenceGemId,
        );

        expect(
          working.snapshot.findSlot(originalSlot.id)!.displayLabel,
          'Weapon 1',
        );
        expect(
          working.snapshot.findSkillGroup(originalGroup.id)!.displayLabel,
          'Essence Drain',
        );
        expect(
          reference.revision.snapshot
              .findSkillGroup(originalGroup.id)!
              .activeSkill
              .displayName,
          'Essence Drain',
        );
        expect(candidate.snapshot.findSlot(SlotId('missing-slot')), isNull);

        final request = state.requestForRevision(
          revision: candidate,
          requestId: 'req-renamed',
        );
        expect(request.skillGroup.index, originalGroup.index);
      },
    );

    test(
      'distinguishes an absent skill group from a group with no supports',
      () {
        final reference = buildPlannerImportFixture();
        final snapshot = reference.revision.snapshot;
        final absentGroup = snapshot.findSkillGroup(
          SkillGroupId('missing-group'),
        );
        final noSupportsGroup = snapshot.findSkillGroup(
          plannerFixtureNoSupportsGroupId,
        );

        expect(absentGroup, isNull);
        expect(noSupportsGroup, isNotNull);
        expect(noSupportsGroup!.supports, isEmpty);
        expect(noSupportsGroup.activeSkill.displayName, 'Contagion');

        final missingSelectionState = _stateFor(
          reference,
          selectedSkillGroupId: SkillGroupId('missing-group'),
        );
        expect(
          () => missingSelectionState.requestForRevision(
            revision: missingSelectionState.working,
            requestId: 'req-missing-group',
          ),
          throwsA(isA<PlannerModelException>()),
        );

        final noSupportsSelectionState = _stateFor(
          reference,
          selectedSkillGroupId: plannerFixtureNoSupportsGroupId,
        );
        final request = noSupportsSelectionState.requestForRevision(
          revision: noSupportsSelectionState.working,
          requestId: 'req-no-supports',
        );
        expect(request.skillGroup.index, 4);
      },
    );

    test(
      'records provenance and source coverage separately from empty data',
      () {
        final reference = buildPlannerImportFixture();
        final provenance = reference.provenance;

        expect(provenance.sourceType, PlannerSourceType.pob2Xml);
        expect(provenance.sourceName, 'PSC W02 Probe 1_0.xml');
        expect(provenance.sourceIdentifier, 'fixture-w02-probe-1_0');
        expect(provenance.formatVersion, '0_1');
        expect(provenance.importStatus, SourceImportStatus.partial);
        expect(provenance.importedAt, DateTime.utc(2026, 12, 29, 12));
        expect(
          reference.sourceCoverage.statusOf(SourceSection.character),
          CoverageStatus.available,
        );
        expect(
          reference.sourceCoverage.statusOf(SourceSection.gear),
          CoverageStatus.available,
        );
        expect(
          reference.sourceCoverage.statusOf(SourceSection.skills),
          CoverageStatus.available,
        );
        expect(
          reference.sourceCoverage.statusOf(SourceSection.passives),
          CoverageStatus.partial,
        );
        expect(
          reference.sourceCoverage.statusOf(SourceSection.configuration),
          CoverageStatus.unavailable,
        );
        expect(reference.sourceCoverage.isComplete, isFalse);

        final slots = <EquipmentSlot>[];
        final mutableGroups = <SkillGroupSnapshot>[];
        final snapshot = CharacterSnapshot(
          slots: slots,
          skillGroups: mutableGroups,
        );
        slots.add(EquipmentSlot(id: SlotId('slot-temp'), displayLabel: 'Temp'));
        mutableGroups.add(reference.revision.snapshot.skillGroups.first);
        expect(snapshot.slots, isEmpty);
        expect(snapshot.skillGroups, isEmpty);

        final coverageMap = <SourceSection, CoverageStatus>{
          SourceSection.gear: CoverageStatus.available,
        };
        final coverage = SourceCoverage(coverageMap);
        coverageMap[SourceSection.gear] = CoverageStatus.unavailable;
        expect(coverage.statusOf(SourceSection.gear), CoverageStatus.available);
        expect(
          coverage.statusOf(SourceSection.configuration),
          CoverageStatus.unavailable,
        );

        final supports = <SkillGemSnapshot>[
          reference.revision.snapshot.skillGroups.first.supports.first,
        ];
        final group = SkillGroupSnapshot(
          id: SkillGroupId('group-temp'),
          index: 1,
          displayLabel: 'Temp',
          activeSkill:
              reference.revision.snapshot.skillGroups.first.activeSkill,
          supports: supports,
        );
        supports.clear();
        expect(group.supports, hasLength(1));
      },
    );
  });
}
