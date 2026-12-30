# P02 - Source switching with dirty-state protection

Date: 2026-12-30

## Scope

This packet adds a source selector for the working plan and protects unsaved edits when switching sources. Only implemented import routes are enabled; unavailable routes explain when they arrive. Switching away from a dirty working plan routes through Save, Discard, or Cancel. Cancel, a failed save, or a failed import preserves the active source and working edits, and a successful save before a successful switch leaves a reopenable prior plan.

## Files and behavior

- `app/lib/src/planner/mvp_workflow.dart`:
  - Added `PlannerSourceOption` (`characterSnapshot`, `newPassiveTree`, `guideFile`) with labels, availability, and unavailable reasons. Character snapshot (`PoB2 XML`) is enabled; new plan/passive tree is deferred to P09 and guide files to P05.
  - Added `cleanWorkingRevisionId` and `hasUnsavedEdits` to `MvpWorkflowState`. Imports and reopened saves establish a clean working revision; applying an edit makes the plan dirty until undoing back to the clean revision or saving it.
  - `requestSourceSwitch` performs a clean switch directly. When the active plan has unsaved edits it records `pendingSourceSwitch` and waits for a Save, Discard, or Cancel decision.
  - `cancelPendingSourceSwitch` clears the prompt without changing source, working revision, history, or preview.
  - `discardAndSwitchSource` clears the pending decision and starts the switch without dropping the current plan until the replacement import succeeds. A cancelled picker or failed import leaves the old source, working revision, history, and edits active.
  - `saveAndSwitchSource` saves the current plan before switching. If the entered name matches the current named save (or is empty with a current save), it updates that save under the same stable ID/name; otherwise it creates a new named save. A failed save clears the prompt, shows `saveFailed`, and preserves the active source and edits. After a successful save, the switch runs; a cancelled picker or failed import leaves the saved plan active and reopenable.
  - Added `sourceUnavailable` error handling for unavailable routes.
- `app/lib/src/save/planner_save_repository.dart`:
  - Added `updateExisting` to update a named save under its stable ID/name using the existing atomic write path, preserving the last readable save if writing fails.
- `app/lib/src/ui/psc_mvp_screen.dart`:
  - Added the `Plan source` panel with a source selector, disabled unavailable options with explicit reasons, and a clean/dirty status line.
  - Added the `Unsaved changes` prompt with Save, Discard, and Cancel controls plus a plan-name field; prefills the current save name when one exists.
  - Added a `source-error` banner for unavailable source attempts.
- `app/README.md` notes the source selector and dirty-state Save/Discard/Cancel route.
- Tests:
  - `app/test/planner/mvp_source_switch_test.dart`: clean switch, Cancel preservation, unavailable source explanations, Discard with failed and successful import, failed save (write failure and empty name) preservation, successful save/update before switch with reopenable prior plan, and successful update before a failed import.
  - `app/test/mvp_source_switch_screen_test.dart`: widget tests for available/unavailable source options, clean switching, dirty Cancel, dirty Discard with failed import then successful switch, dirty Save failure, and successful Save before switch leaving a reopenable prior plan.

## Verification

- `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
- `flutter analyze` -> `No issues found!`.
- Focused P02 tests (`test/planner/mvp_source_switch_test.dart`, `test/mvp_source_switch_screen_test.dart`) -> 14 passed (8 workflow + 6 widget).
- Full `flutter test` without runtime environment -> 84 passed, 10 skipped.
- Full `flutter test` with pinned runtime env vars -> 94 passed.
- `flutter build windows` -> `Built build\windows\x64\runner\Release\psc.exe`.

## Limits

- Guide file and new-plan/passive-tree sources are shown disabled with explanations; their import/creation behavior belongs to P05/P09.
- Dirty state is based on the working revision relative to the last imported or saved clean revision; uncommitted preview selections do not mark the plan dirty.
- No autosave or separate update/rename/delete UI is added; Save during a switch updates the current named save when the name matches or creates a new named save.

## Lead engineer review

P02 commit `8b17b01` needs two corrections before P03. Formatting, Flutter analysis, all 14 focused tests, all 94 tests with the pinned PoB2 fixtures enabled, and the Windows release build passed on rerun.

1. **Guard Reopen with the same dirty-state decision.** I saved plan A, imported plan B, applied an edit to B, and invoked Reopen on A. The [saved-plan action](../../app/lib/src/ui/psc_mvp_screen.dart) calls `openSavedPlan` directly. It replaced B, cleared its undo history, and displayed no prompt. Route Reopen through Save, Discard, and Cancel whenever it would replace a dirty plan, including reopening its current save. Add a widget regression for Reopen with pending edits. Verify that Cancel or a failed reopen preserves the active plan and history, and that Save preserves a reopenable version of those edits before switching.
2. **Keep the previous save reopenable when an update is interrupted.** The [save writer](../../app/lib/src/save/planner_save_repository.dart) renames the last readable JSON to a backup before putting the new JSON at the saved path. I recreated that intermediate on-disk state. A fresh repository listed zero saves and returned `SaveNotFoundException` for the existing ID. The writer also tries to delete the backup when the attempted rollback fails. Use a replacement operation that keeps the previous JSON in place until the new file is committed, or recover readable backups after interruption. Retain the backup until the replacement succeeds or the original is restored. Add a regression at the replacement boundary. The existing injected writer failure happens before that boundary.

### 2026-12-30 follow-up - P02 review corrections

- Reopen now uses the same dirty-state prompt as source switching: `openSavedPlan` records `pendingReopenSaveId` when the active plan has unsaved edits, including when reopening the current named save. The existing Save/Discard/Cancel controls resolve either a pending source switch or pending reopen. Cancel preserves the active plan/history/edits; Discard defers replacing the active plan until the reopen succeeds and preserves active state if the reopen fails; Save updates the current named save when the name matches (or saves a new named plan) and then reopens the target, leaving the saved edited plan reopenable if the reopen fails. The prompt names the reopened saved plan, and the screen resets the save-name field when the active plan instance changes.
- Save replacement no longer renames the old JSON to a backup before committing. `writePlannerSaveFileAtomically` writes and flushes a temp file, then atomically renames it over the target so the previous target stays readable until the replacement commits; failures clean temp files and leave the target intact. An injectable `replaceFile` hook lets tests exercise the actual replacement boundary.
- `PlannerSaveRepository` also recovers readable `.json.bak-*` backups when the main save is missing or corrupt, so any interrupted legacy backup state remains listable/openable by stable ID.
- Added regressions: repository replacement-boundary failure preserving the previous contents, repository backup recovery with missing/corrupt main, workflow dirty reopen of current save (Cancel and Save update), dirty reopen Save creating a reopenable edited plan, failed dirty reopen preservation, widget dirty Reopen prompt with Cancel/Save, and widget failed dirty Reopen preservation.
- Verification: `dart format --output=none --set-exit-if-changed lib test` -> 0 changed; `flutter analyze` -> `No issues found!`; focused P02/repository tests -> 27 passed; full `flutter test` without runtime env -> 91 passed, 10 skipped; full `flutter test` with pinned runtime env vars -> 101 passed; `flutter build windows` -> `Built build\windows\x64\runner\Release\psc.exe`.

## Lead engineer review

P02 commit `8b17b01` needs two corrections before P03. Formatting, Flutter analysis, all 14 focused tests, all 94 tests with the pinned PoB2 fixtures enabled, and the Windows release build passed on rerun.

1. **Guard Reopen with the same dirty-state decision.** I saved plan A, imported plan B, applied an edit to B, and invoked Reopen on A. The [saved-plan action](../../app/lib/src/ui/psc_mvp_screen.dart) calls `openSavedPlan` directly. It replaced B, cleared its undo history, and displayed no prompt. Route Reopen through Save, Discard, and Cancel whenever it would replace a dirty plan, including reopening its current save. Add a widget regression for Reopen with pending edits. Verify that Cancel or a failed reopen preserves the active plan and history, and that Save preserves a reopenable version of those edits before switching.
2. **Keep the previous save reopenable when an update is interrupted.** The [save writer](../../app/lib/src/save/planner_save_repository.dart) renames the last readable JSON to a backup before putting the new JSON at the saved path. I recreated that intermediate on-disk state. A fresh repository listed zero saves and returned `SaveNotFoundException` for the existing ID. The writer also tries to delete the backup when the attempted rollback fails. Use a replacement operation that keeps the previous JSON in place until the new file is committed, or recover readable backups after interruption. Retain the backup until the replacement succeeds or the original is restored. Add a regression at the replacement boundary. The existing injected writer failure happens before that boundary.
