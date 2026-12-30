# W09 - Save and reopen the MVP plan

Date: 2026-12-30

## Scope

This packet adds a versioned local save format and named save/reopen actions for the MVP state. The save keeps the original reference, working input and snapshot, selected skill group, scenario, and engine and game-data versions. Saves use stable internal IDs and reject duplicate names without overwriting the existing save. A failed write leaves the last readable save intact. Current-schema saves only; patch migration and recovery UI remain later packets.

## Files and behavior

- `app/lib/src/save/planner_save_codec.dart` (exported from `app/lib/save.dart`):
  - Current save schema `schemaVersion = 1` with top-level `schemaVersion`, `saveId`, `name`, `savedAt`, and `state`.
  - `state` persists the full `PlannerState`: reference revision (ID, input XML, snapshot) plus provenance/coverage/imported time, working revision (ID, parent ID, input XML, snapshot), selected skill group ID, scenario, engine version, and game-data version.
  - Strict decoding validates required fields, enums, coverage sections, types, and that the selected skill group exists in the working snapshot. Unsupported schema versions and malformed documents throw `SaveFormatException`.
- `app/lib/src/save/planner_save_repository.dart`:
  - Default save directory is `%LOCALAPPDATA%\PSC\saves` (falling back to `%APPDATA%`, then `psc_saves`), with `PSC_SAVE_DIR` environment/`--dart-define` override.
  - Files are named `<saveId>.json`; save IDs are generated stable internal IDs (`save-<time>-<random>`) containing only safe filename characters. Display names with path characters cannot affect the save path.
  - `saveNew` trims the name, rejects empty/over-120-character names, and rejects duplicate names case-insensitively with `SaveNameConflictException` naming the existing save.
  - Writes use a flushed temporary file in the save directory followed by rename; overwriting an existing target uses a backup/restore path. Failed writes clean up partial targets and throw `SaveWriteException` while leaving prior readable saves untouched.
  - `listSaves` skips unreadable files so one corrupt save does not hide others; `open` rejects missing files (`SaveNotFoundException`), malformed JSON/schema (`SaveFormatException`), and read failures (`SaveReadException`).
- `app/lib/src/planner/mvp_workflow.dart`:
  - Loads saved-plan summaries at startup, adds `saveCurrentPlan` and `openSavedPlan`, and tracks `currentSave` plus `savedPlans`.
  - Save/reopen failures use typed `saveFailed`/`loadFailed` errors and preserve the active plan, preview, and readable saves. A successful reopen restores the saved context, rebuilds the support choices, clears any prior preview, and allows the same preview to run again.
- `app/lib/src/ui/psc_mvp_screen.dart`:
  - Added the `Saved plans` panel with plan name field, `Save plan` action, current save ID, saved-plan list (name, stable ID, saved timestamp), and per-plan `Reopen` action.
  - Added distinct `save-error` and `load-error` banners; save/reopen actions are disabled during busy operations. The panel is shown when save storage is configured.
- `app/README.md` documents local save location, `PSC_SAVE_DIR`, and the save/reopen workflow.
- Tests:
  - `app/test/save/planner_save_repository_test.dart`: fresh-repository round trip, duplicate-name rejection, path-character name safety, failed-write preservation and subsequent recovery, unreadable/unsupported-schema handling, and default directory override.
  - `app/test/planner/mvp_save_workflow_test.dart`: save/reopen context and preview parity through fresh workflow state, name conflict preservation, failed write preservation, and failed reopen preservation.
  - `app/test/mvp_save_screen_test.dart`: widget test saves a named plan, opens a fresh screen with the same repository, reopens the plan, repeats the preview with matching values, and checks save-failure and name-conflict UI states.

## Verification

- `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
- `flutter analyze` -> `No issues found!`.
- Focused new tests: `flutter test test/save/planner_save_repository_test.dart test/planner/mvp_save_workflow_test.dart test/mvp_save_screen_test.dart` -> 13 passed.
- Full `flutter test` without runtime environment -> 61 passed, 10 skipped (real-runtime tests gated by `PSC_POB2_*`).
- Full `flutter test` with pinned runtime env vars -> 71 passed.
- `flutter build windows` -> `Built build\windows\x64\runner\Release\psc.exe`.
- Windows close/reopen smoke run on the final build (local evidence outside the repo):
  - First launch used the pinned PoB2 `0.28.1` runtime and `PSC_SAVE_DIR` pointing at `C:\Users\Niicholai\develop\pob2\w09-smoke\saves`.
  - Opened `PSC W02 Probe 1_0.xml` through the native picker, entered `W09 Smoke Plan`, and clicked **Save plan**. The saved file `save-hpjzomcuie-561c01f7bc05f1b1.json` contained `schemaVersion=1`, `reference-1`, `working-1`, `skill-group-3`, scenario `Pinnacle/82`, engine `0.28.1`, and game data `1_0`.
  - The first preview showed busy then Hit DPS `56.844` -> `29.425` (delta `-27.419` DPS), Mana Cost `12` -> `10` (delta `-2` Mana), scenario `Pinnacle, area level 82`, engine `0.28.1`, game data `1_0`.
  - Closed the app and launched a fresh `psc.exe` process with the same save directory. The saved plan appeared in `Saved plans` with the same stable ID. Clicking **Reopen** restored `PSC W02 Probe 1_0.xml`, complete coverage, `Level 20 Witch / Lich`, `Essence Drain (skill group 3)`, supports `Prolonged Duration I, Swift Affliction I`, and the same current save ID.
  - Re-running the preview after reopen produced identical results and the same candidate revision `working-1-candidate-b2436eaa9377ab8b`.
  - Local screenshots: `C:\Users\Niicholai\develop\pob2\w09-smoke\first-imported.jpg`, `first-saved-ok.jpg`, `first-preview.jpg`, `second-initial.jpg`, `second-reopened.jpg`, and `second-preview.jpg`.

## Limits

- Current-schema saves only; patch migration, pre-update copies, and recovery UI belong to later packets.
- Saving always creates a new named save; duplicate names are rejected rather than overwriting. Rename/update/delete actions are not added in this packet.
- The saved context restores the pinned verified replacement route and its default support selection; a changed support dropdown selection is not persisted separately.
- Unreadable files are skipped in the list and produce a reopen error when requested; recovery UI is deferred.
- Personal fixture paths and smoke screenshots stay local and outside version control.
