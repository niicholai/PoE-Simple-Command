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

## Lead engineer review

P01 commit `f9bf552` needs two corrections before P02. Formatting, Flutter analysis, all 77 tests with the pinned PoB2 fixtures enabled, and the Windows release build passed on rerun. Two additional domain probes reproduced the issues below.

1. **Bind apply to the evaluated candidate.** The [shared command](../../app/lib/src/planner/planner_commands.dart) checks the baseline request and candidate parent. It accepted a genuine baseline request paired with a replacement candidate that reused the preview's ID and contained malformed XML and an empty snapshot. Apply wrote a history entry, and the next calculator request failed because the selected skill group was missing. Require the shared command path to commit the same candidate and calculation context that were evaluated and reviewed. Validate candidate state before adding it to history. Cover a substituted candidate with the same ID and assert that rejection preserves the working revision, reference, and history.
2. **Scope the review to its originating plan.** A genuine support preview from plan A applied successfully to a second import of the same XML under a different source identifier. The initial working revision IDs and calculator inputs matched. Bind confirmation to the active plan instance so a source switch or reopen invalidates an outstanding review even when the calculator inputs match. Cover two independent imports with identical XML and revision IDs and assert that the second plan's state and history survive the rejection.

Keep the existing first-screen apply/undo flow and two-edit reverse-order undo checks. Rerun the focused regressions and full pinned-runtime suite before returning P01 for review.

### Follow-up review of `092ddbe`

The plan-instance correction passes. Both original regression tests pass, as do formatting, analysis, all 79 tests with the pinned PoB2 fixtures enabled, and the Windows release build. P01 still needs the following corrections before P02.

1. **Require a preview produced by successful calculator evaluation.** The [command constructor](../../app/lib/src/planner/planner_commands.dart) accepts a caller-supplied candidate and request. I previewed the level-20 support swap, changed the candidate XML to level 80, reimported it for a consistent snapshot, and constructed a matching calculator request with the real preview's request ID. Apply committed the level-80 candidate without an evaluation of those inputs. Make the shared command consume a review created by the preview path after validating the calculator replies. The caller should be able to provide a label, while the review carries the candidate, context, and originating plan. Add a regression for a valid substituted candidate paired with a matching request.
2. **Validate the planner-selected group against the XML.** Given a build with XML main group 3, I set the planner selection to group 1 and ran a support preview for group 1. The calculator requests and candidate snapshot used group 1. [Apply](../../app/lib/src/planner/planner_commands.dart) rejected it solely because the reimport defaulted to group 3. Validate the planner-selected group directly in the parsed candidate. Add a regression that applies and undoes a preview for an existing group other than the XML default.

### 2026-12-30 follow-up. P01 review corrections

- `SupportReplacementPreview` now retains both `baselineRequest` and `candidateRequest` plus the originating `planInstanceToken` from `PlannerState`. `PlannerCommand.fromSupportReplacementPreview` binds all of them into the command.
- `PlannerState` carries an in-memory `instanceToken`: `withWorkingRevision` preserves it for the same plan, while a fresh import, reopen, or newly constructed plan gets a new token. `PlannerWorkspace.applyCommand` rejects commands whose token is missing or does not match the active plan instance, even when XML and revision IDs are identical.
- Candidate validation before history insertion verifies the reviewed candidate request targets the candidate revision ID, matches the candidate input and calculation context, the candidate input is supported PoB2 XML that re-imports successfully with the selected skill group, and the candidate snapshot's selected group, active skill, and support names match that re-imported XML. Substituted malformed or empty candidates are rejected without changing the working revision, reference, or history.
- Added domain regressions in `app/test/planner/planner_apply_undo_test.dart` for a substituted candidate with the same ID (genuine and forged candidate requests) and for a preview from plan A applied to an independent import of identical XML under plan B. Existing first-screen apply/undo and two-edit reverse-order undo checks still pass.
- Verification: `dart format --output=none --set-exit-if-changed lib test` -> 0 changed; `flutter analyze` -> `No issues found!`; focused P01 tests -> 8 passed; full `flutter test` without runtime env -> 69 passed, 10 skipped; full `flutter test` with pinned runtime env vars -> 79 passed; `flutter build windows` -> `Built build\windows\x64\runner\Release\psc.exe`.

### 2026-12-30 follow-up - P01 second review corrections

- `SupportReplacementPreview` distinguishes a review produced by `PlannerPreviewService` after calculator reply validation (`isVerifiedReview == true` via the private `_reviewed` constructor) from an arbitrary public preview instance (`false`).
- `PlannerCommand` now consumes a `SupportReplacementPreview` review plus a label; the review carries the candidate revision, both calculation requests, and originating plan token. `PlannerCommand.fromSupportReplacementPreview` is the normal preview-to-command path. `PlannerWorkspace.applyCommand` rejects an unverified review with `PlannerCommandValidationException` without changing the working revision, reference, or history.
- Candidate state validation checks the planner-selected group directly in the parsed candidate snapshot/input instead of requiring it to equal the XML importer's default `mainSocketGroup` selection. Previews for an existing non-default selected group now apply and undo cleanly.
- Added regressions in `app/test/planner/planner_apply_undo_test.dart`: a valid substituted level-80 candidate paired with a matching request/reimported snapshot is rejected as an unverified review with state/history preserved, and a preview for group 1 (XML default group 3) applies and undoes with the reference preserved.
- Verification: `dart format --output=none --set-exit-if-changed lib test` -> 0 changed; `flutter analyze` -> `No issues found!`; focused P01 tests -> 9 passed; full `flutter test` without runtime env -> 70 passed, 10 skipped; full `flutter test` with pinned runtime env vars -> 80 passed; `flutter build windows` succeeded (`Built build\windows\x64\runner\Release\psc.exe`).

### Lead engineer sign-off

P01 passed review on `b9df717`. Apply rejects a valid substituted candidate even when it comes with a matching request, and a verified preview for planner-selected group 1 applies and undoes when the XML default is group 3. The cross-plan and changed-scenario rejection tests, two-edit reverse-order undo, and first-screen controls also passed.

Formatting, Flutter analysis, nine focused tests, all 80 tests with the pinned PoB2 fixtures enabled, and the Windows release build passed on rerun. An independent workflow check used PoB2 0.28.1 to preview and apply the pinned Essence Drain swap at 56.84375 to 29.425 Hit DPS and 12 to 10 Mana Cost. Undo restored the original working revision and preserved the imported reference.

[P02, Add source switching with dirty-state protection](02-planner.md#p02-add-source-switching-with-dirty-state-protection), is ready for the owner's approval.
