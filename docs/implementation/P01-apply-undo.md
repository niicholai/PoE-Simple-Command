# P01 - Shared apply and undo

Date: 2026-12-30

## Scope

This packet adds the shared domain apply/undo path. A reviewed candidate becomes one working revision only after planner validation, and applied edits are tracked in a single chronological undo history scoped to the current working plan. Stale commits are rejected when the reviewed revision or the applicable calculation input no longer matches. Preview evaluation remains read-only; later AI confirmation can reuse this same command path.

## Files and behavior

- `app/lib/src/planner/planner_commands.dart`, exported from `app/lib/planner.dart`:
  - `PlannerCommand` carries a review label, target revision ID, reviewed candidate revision, and the reviewed calculation request. `PlannerCommand.fromSupportReplacementPreview` creates the command from a W07 preview.
  - `PlannerWorkspace` owns the current `PlannerState` and a `PlannerEditHistory`. `applyCommand` validates the command, records one `PlannerHistoryEntry` with the previous working revision, and returns a workspace whose working revision is the candidate revision. `undo` restores the previous working revision and pops one chronological entry.
  - Validation rejects stale commits with `StalePlannerCommandException` when the reviewed target revision is no longer current, the reviewed input format/XML differs, the reviewed skill group index differs, or the scenario, engine version, or game-data version differs. The workspace and history are unchanged on rejection.
  - `PlannerUndoException` rejects undo when no entry exists or when the working revision no longer matches the last applied entry.
- `PlannerCommand` validation rejects empty labels and candidates not derived from the target revision.
- `SupportReplacementPreview` now retains its `baselineRequest` so commands from W07 previews can validate the reviewed calculation input without mutating preview evaluation.
- `app/lib/src/planner/mvp_workflow.dart`:
  - `MvpWorkflowState` tracks `PlannerEditHistory`, and `MvpWorkflow` exposes `applyPreviewedEdit`, `undoLastEdit`, and `canUndoEdit`.
  - Applying a preview converts it into a working revision with a history entry, clears the pending preview, and rebuilds support choices. Undo restores the prior working revision in order. Failures use typed `editFailed` errors while preserving the active plan, preview, and history.
  - Importing or reopening a plan resets history for the new working plan; saving preserves the applied working revision.
- `app/lib/src/ui/psc_mvp_screen.dart`:
  - Added an `Apply replacement` control in the preview panel.
  - Added a `Working changes` panel showing chronological applied-edit entries and an `Undo` control (disabled when history is empty or the workflow is busy).
  - Added the `edit-error` failure banner for apply/undo errors.
- `app/README.md` notes the first-screen preview/apply/undo workflow.
- Tests and fixture:
  - `app/test/fixtures/pob2_apply_undo_fixture.xml`: synthetic fixture with two replacement supports available across groups for a second edit.
  - `app/test/planner/planner_apply_undo_test.dart`: applies the W07 support replacement, applies a second edit through `PlannerCommand`, undoes both in order, verifies reference preservation, rejects stale revisions and changed scenario input without changing history.
  - `app/test/planner/mvp_apply_undo_workflow_test.dart`: workflow apply/undo, failure preservation, and save/reopen of the applied working revision.
  - `app/test/mvp_apply_undo_screen_test.dart`: widget test exercises the Apply replacement and Undo controls through the first screen.

## Verification

- `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
- `flutter analyze` -> `No issues found!`.
- Focused P01 tests (`test/planner/planner_apply_undo_test.dart`, `test/planner/mvp_apply_undo_workflow_test.dart`, `test/mvp_apply_undo_screen_test.dart`) -> 6 passed.
- Full `flutter test` without runtime environment -> 67 passed, 10 skipped.
- Full `flutter test` with pinned runtime env vars -> 77 passed.
- `flutter build windows` -> `Built build\windows\x64\runner\Release\psc.exe`.

## Limits

- Undo history is in memory, scoped to the current working plan, and is reset on import/reopen; persisting history across app restarts is not part of this packet.
- No redo action, dirty-state/source-switch protection, or additional edit types are added here; later packets route their reviewed candidates through the same command/workspace path.
- Stale validation covers the reviewed revision, input XML, skill group index, scenario, engine, and game data; later edit types may add their own domain validation before command creation.
