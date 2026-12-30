# PoE Simple Command

Flutter Windows shell for PoE Simple Command (PSC), package `psc`.

## Toolchain

- Flutter 3.50.4 (stable channel), Dart 3.14.4
- Windows desktop target with Visual Studio C++ build tools

## Run

From `app/`:

```powershell
flutter pub get
flutter run -d windows
```

The main screen opens a user-supplied PoB2 XML file or imports a pasted PoB2 share code, shows the imported source and selected skill, previews one support replacement, and lets you apply the reviewed replacement and undo applied working edits in order. The **Character gear and skill groups** panel toggles between the imported reference and working plan, lists equipped slots with expandable item stats (distinguishing empty slots from unavailable item data), and lists active skill groups with their supports; selecting a group updates the comparison context for W07 previews and counts as an unsaved selection change for Save/Discard/Cancel prompts. Partial snapshots with no usable skill group still open for gear inspection with comparisons disabled. The **Gear replacement** panel selects a concrete imported item for a chosen slot, previews baseline/candidate metric deltas, rejects illegal slot category assignments with an explanation, applies only to the working revision while keeping the imported reference view intact, and participates in undo history. Share codes are decoded and passed through the same XML importer; links, gallery URLs, malformed codes, and oversized input are rejected without replacing the active plan. The source selector enables the PoB2 character-snapshot route and Mobalytics/Maxroll `.build` guide files, and explains the unavailable new-plan route; switching away from unsaved edits prompts for Save, Discard, or Cancel. Guide files display provider provenance, variant/name and level context, skill/support recommendations, passive guidance, and advisory gear hints with explicit missing/empty section states; known gem IDs resolve to pinned PoB2 display names, Build Planner markup renders as readable text, and gear hints are recommendations rather than concrete equipped items. The calculator needs the pinned local PoB2 runtime, LuaJIT executable, and wrapper script before previewing.

Set the runtime configuration with environment variables before launching:

```powershell
$env:PSC_POB2_RUNTIME = "<PoB2 0.28.1 runtime directory>"
$env:PSC_POB2_LUAJIT = "<path to luajit.exe>"
$env:PSC_POB2_WRAPPER = "<path to scripts/pob2/evaluate.lua>" # optional if the app runs inside the repo tree
flutter run -d windows
```

The same values can be supplied at build or run time with `--dart-define=PSC_POB2_RUNTIME=...`, `--dart-define=PSC_POB2_LUAJIT=...`, and optional `--dart-define=PSC_POB2_WRAPPER=...`. Without a complete configuration, the screen still imports a file and shows a calculation configuration error when previewing.

## Saves

Saved plans use schema version 1 and store the original reference, working revision, selected skill group, scenario, and engine/game-data versions. Files live under `%LOCALAPPDATA%\PSC\saves` by default and use stable internal save IDs. Set `PSC_SAVE_DIR` (environment or `--dart-define=PSC_SAVE_DIR=...`) to use another directory. Saving creates a new named plan; duplicate names are rejected and the last readable save is kept if a write fails.

Use the **Saved plans** panel on the main screen to name and save the current plan, then reopen it later (including after restarting the app).

## Verify

From `app/`:

```powershell
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build windows
```

Real PoB2 tests are opt-in with `PSC_POB2_RUNTIME`, `PSC_POB2_LUAJIT`, and `PSC_POB2_BUILD_XML` (plus optional `PSC_POB2_LEGACY_BUILD_XML`).

The built app is at `build/windows/x64/runner/Release/psc.exe`.
