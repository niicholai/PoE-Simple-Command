# W08 - Flutter MVP workflow

Date: 2026-12-30

## Scope

This packet wires the first Windows Flutter screen. The screen opens a user-supplied PoB2 XML file through the native Windows file picker, identifies the imported source and selected skill, and previews one support replacement through the W07 planner service. It displays baseline, candidate, delta, units, and unsupported/missing-input status. Busy states and import or calculation failure messages are included. The screen renders planner results only; it contains no game formulas.

## Files and behavior

- `app/lib/src/planner/mvp_workflow.dart`, exported from `app/lib/planner.dart`:
  - Pure Dart `MvpWorkflow` owns the import and preview flow, listener notifications, busy phase (`idle`, `importing`, `previewing`), typed errors (`importFailed`, `calculationFailed`), and immutable `MvpWorkflowState`.
  - On file selection it imports through `Pob2XmlImporter`, builds `PlannerState` with the pinned `0.28.1` engine, `1_0` game data, working revision `working-1`, and scenario `Pinnacle` / area level `82`, and selects the default verified replacement when present (`Prolonged Duration I` -> `Multishot I`). Other imported supports can also be chosen.
  - `previewSelectedReplacement` calls `PlannerPreviewService.previewSupportReplacement` for the selected group/target/replacement. A failed import preserves the active plan and its existing preview; a failed calculation preserves the plan and displays a clear calculation error. Selection changes clear stale previews.
- `app/lib/src/platform/pob2_runtime_config.dart` and `file_selector_pob2_file_picker.dart`, exported from `app/lib/platform.dart`:
  - Reads `PSC_POB2_RUNTIME`, `PSC_POB2_LUAJIT`, and optional `PSC_POB2_WRAPPER` from environment variables or `--dart-define`, looks for `scripts/pob2/evaluate.lua` in ancestor directories when no wrapper is supplied, validates configured paths, and builds `ProcessCalculatorEngine.pob2`.
  - Uses `file_selector` (`^1.1.0`, Windows plugin registered by Flutter) for the native open dialog filtered to `*.xml`.
- `app/lib/src/ui/psc_mvp_screen.dart`, `psc_theme.dart`, and `app/lib/main.dart`:
  - One Windows screen with palette colors `#244855`, `#E64833`, `#874F41`, `#90AEAD`, and `#FBE9D0`.
  - Shows source name, source type, format version, import status, UTC import timestamp, character summary, per-section coverage, working/reference revisions, selected skill, and support gems.
  - Shows replacement dropdowns, a busy banner and disabled actions during import or calculation, import/calculation error banners, and a preview result table labeled **Hit DPS** and **Mana Cost** with baseline, candidate, signed delta, unit, and explicit `Unsupported` / `Missing input` status cells plus uncalculated warnings.
- `app/pubspec.yaml`, `app/pubspec.lock`, and generated Windows plugin registration files now include `file_selector`.
- Tests and fixtures:
  - `app/test/fixtures/pob2_workflow_fixture.xml`: synthetic fixture with `Multishot I` in another group so the verified replacement route has a candidate.
  - `app/test/planner/mvp_workflow_test.dart`: import/preview flow, busy import and preview phases, cancelled picker, import failure preserving plan/preview, calculation failure preserving plan, unsupported/missing-input statuses, and stale preview clearing.
  - `app/test/mvp_screen_test.dart`: widget tests drive import and preview with stub picker/engine, verify busy states, source/skill display, result values/units, unsupported and missing-input statuses, import failure preserving the plan, and calculation failure messaging.
  - `app/test/platform/pob2_runtime_config_test.dart`: missing configuration messages, missing path checks, and process engine creation.
- `app/README.md` documents the screen route and runtime environment/`--dart-define` setup.

## Verification

- `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
- `flutter analyze` -> `No issues found!`.
- `flutter test test/planner/mvp_workflow_test.dart test/mvp_screen_test.dart test/platform/pob2_runtime_config_test.dart` -> 15 passed.
- Full `flutter test` without runtime environment -> 48 passed, 10 skipped (real-runtime tests gated by `PSC_POB2_*`).
- Full `flutter test` with `PSC_POB2_RUNTIME`, `PSC_POB2_LUAJIT`, `PSC_POB2_BUILD_XML`, and `PSC_POB2_LEGACY_BUILD_XML` set to the pinned local PoB2 `0.28.1` / tree `1_0` fixture -> 58 passed.
- `flutter build windows` -> `Built build\windows\x64\runner\Release\psc.exe`.
- Windows smoke run (local evidence outside the repo):
  - Launched the release `psc.exe` with the three `PSC_POB2_*` variables pointing at the pinned `0.28.1` runtime, LuaJIT, and wrapper.
  - Clicked **Open PoB2 file**; the native Windows dialog appeared with filter `PoB2 build XML (*.xml)`. Selected the prepared fixture `C:\Users\Niicholai\develop\pob2\fixtures\PSC W02 Probe 1_0.xml`.
  - Import showed `PSC W02 Probe 1_0.xml`, `PoB2 XML`, format `0_1`, complete coverage, `Level 20 Witch / Lich`, selected skill `Essence Drain (skill group 3)`, supports `Prolonged Duration I, Swift Affliction I`, and default replacement `Prolonged Duration I` -> `Multishot I`.
  - Clicking **Preview replacement** showed the busy banner `Calculating baseline and candidate...` with actions disabled, then the result: Hit DPS `56.844` -> `29.425` (delta `-27.419` DPS), Mana Cost `12` -> `10` (delta `-2` Mana). This matches the W07 PoB2 desktop comparison within display rounding (`56.8` / `29.4`, mana `12` / `10`).
  - Local screenshots: `C:\Users\Niicholai\develop\pob2\w08-smoke\final-imported.jpg`, `app-busy-preview.jpg`, and `final-preview-result.jpg`.

## Limits

- One screen and the support-replacement preview route only; apply/undo, general gem editing, and save/reopen belong to later packets.
- The real app uses pinned engine `0.28.1`, game data `1_0`, and scenario `Pinnacle` / area level `82`; scenario editing belongs to P11.
- Unsupported and missing-input UI states are verified with stub replies; the prepared real fixture returns measured values for both metrics.
- Visual polish and owner review of normal, empty, loading, and error states remain for the later UI/release packets.
- Personal fixture paths and screenshots stay local and outside version control.
