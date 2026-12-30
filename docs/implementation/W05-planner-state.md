# W05 - Planner state model

Date: 2026-12-29

## Scope

This packet adds typed planner state for the Windows MVP slice: an imported reference, immutable working revisions and candidates, selected skill group, scenario, engine/game-data versions, and source provenance/coverage. It does not parse PoB2 XML yet; W06 adds the file importer.

## Files and model

- `app/lib/src/planner/planner_state.dart`:
  - Stable ID value types: `RevisionId`, `SkillGroupId`, `GemId`, `SlotId`. Display labels stay separate fields so identities survive label changes.
  - `SourceProvenance` with source type, name/identifier, format version, import status, import timestamp, and `SourceCoverage` per `SourceSection` (`available`, `partial`, or `unavailable`).
  - `CharacterSnapshot` with defensive unmodifiable `slots`, `skillGroups`, `passiveNodeIds`, and optional `passiveTreeVersion`; lookups by stable ID return `null` when absent.
  - `SkillGroupSnapshot` / `SkillGemSnapshot` with stable gems, active skill, and a supports list that may be empty. An absent group and a present group with no supports remain distinct.
  - `EquipmentSlot` with stable slot ID, display label, and optional item identity/name/text.
  - `PlannerRevision` with revision ID, exact `BuildInput` XML, snapshot, and optional parent revision ID. `createCandidate(...)` returns a new revision with a new ID/parent and leaves the source revision and its input/snapshot untouched.
  - `ImportedReference` pairs the root reference revision with provenance and coverage.
  - `PlannerState` holds reference, working revision, selected skill group ID, scenario, engine, and game data. `fromReference(...)` creates the initial working revision from the import fixture. `withWorkingRevision(...)` returns a new state while preserving the old state; `requestForRevision(...)` builds a W03 `CalculatorRequest` for a targeted revision and rejects an absent selected skill group.
- `app/lib/planner.dart` exports the planner model.
- `app/test/support/planner_import_fixture.dart` and `app/test/planner/planner_state_test.dart` provide the deterministic import fixture and tests.

## Verification

`flutter test test/planner/planner_state_test.dart` -> 4 passed:

- working revision created from the import fixture and candidate creation leave the reference and working revisions and their original XML/snapshots unchanged; a new working state targets the candidate, and per-revision requests carry the matching input and context;
- changing slot, skill group, and gem display labels preserves IDs and lookups;
- an absent skill group returns `null` and rejects a request, while a present group with an empty supports list returns a request with that group's index;
- provenance and partial/unavailable section coverage are recorded separately from empty slot/skill lists, and constructor inputs are defensively copied.

`dart format --output=none --set-exit-if-changed lib test` -> 0 changed. `flutter analyze` -> `No issues found!`. `flutter test` -> 21 passed, 5 skipped (real pinned-runtime tests skipped without environment configuration).

## Limits

- No XML parsing, editing, preview calculation orchestration, or save schema is added in W05; those remain W06, W07, and W09.
- No change to the W03 calculator contract or W04 process adapter.
