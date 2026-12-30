# PSC implementation progress

## W00 - Check Windows readiness

- Date and status: 2026-12-29, blocked (Flutter/Dart SDK not found)
- Intended work: Read-only Windows readiness check from the workspace root. Confirm which tools and project files are visible, check Git repository status separately from Git CLI availability, and evaluate Flutter version, Windows Desktop device availability, and the Visual Studio C++ workload. No installs or configuration changes.
- Actual work: Ran the W00 PowerShell checks (`Get-Location`, `Get-Command git, flutter, dart`, `Test-Path app/pubspec.yaml`, `git rev-parse --is-inside-work-tree`) and skipped `flutter --version`, `flutter doctor -v`, and `flutter devices` because Flutter is not available. Searched PATH, common SDK locations (`C:\flutter`, `C:\src\flutter`, `C:\tools\flutter`, `C:\dart`, Program Files, user profile, AppData, asdf/mise shims), drive roots, and `winget list` for Flutter/Dart. Inspected Visual Studio installations with `vswhere`, VC tool directories, CMake/Ninja bundles, and Windows Kits.
- Outcome and verification:
  - Workspace: `Get-Location` -> `F:\AI-Projects\poe-s-c`. Directory contains `PRD.md`, `ROADMAP.md`, `docs/`, `.agents/`, `.crush/`, `skills-lock.json`.
  - Project files: `Test-Path -LiteralPath app/pubspec.yaml` -> `False` (no app scaffold yet, as expected).
  - Git CLI: available at `C:\Program Files\Git\bin\git.exe`; `git rev-parse --is-inside-work-tree` -> `fatal: not a git repository (or any of the parent directories): .git` (exit 1). Git CLI is usable; the workspace is not a Git repository.
  - Flutter/Dart: `Get-Command flutter, dart` returned nothing. `where.exe flutter` / `where.exe dart` not found. No Flutter/Dart SDK in PATH or common locations; no Flutter/Dart/FVM env vars; `winget list --name Flutter` -> "No installed package found matching input criteria." `winget.exe` itself exists at `C:\Users\Niicholai\AppData\Local\Microsoft\WindowsApps\winget.exe`. `flutter --version`, `flutter doctor -v`, `flutter devices` were skipped due to missing Flutter.
  - Windows/toolchain: Windows 11 Pro, NT 10.0.26200.0. Visual Studio Build Tools 2022 (`17.14.37827.9`, `C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools`) and Build Tools 2026 (`18.11.12328.437`, `C:\Program Files (x86)\Microsoft Visual Studio\18\BuildTools`) are installed, both satisfying `Microsoft.VisualStudio.Component.VC.Tools.x86.x64`. MSVC tools present: `14.44.35207` (VS 2022) and `14.51.36231` (VS 18). Bundled CMake and Ninja exist under both. Windows SDK `10.0.26100.0` is present under `C:\Program Files (x86)\Windows Kits\10\Include`.
  - Verdict: not ready. Missing component is the Flutter SDK (which bundles Dart); it could not be found on PATH or in usual install locations. The remaining Windows prerequisites for Flutter desktop builds (Visual Studio Build Tools with the C++ workload, CMake/Ninja, Windows SDK) are present. W01 needs an accessible Flutter/Dart SDK before scaffolding can run. Check Windows Desktop device and `flutter doctor -v` once Flutter is installed.
- Fixes and reasons: None

### 2026-12-29 follow-up - W00 recheck after Flutter installation

- Date and status: 2026-12-29, ready for review
- Intended work: Re-run the read-only W00 readiness checks after the owner installed Flutter, and record the Flutter version, Windows desktop device, and Visual Studio C++ toolchain results.
- Actual work: Located Flutter at `C:\Users\Niicholai\develop\flutter` (the User PATH registry entry already contains `C:\Users\Niicholai\develop\flutter\bin`, but this shell's inherited PATH did not include it, so commands were run from the full path / with that bin directory prepended to the process PATH). Ran `flutter --version`, `dart --version`, `flutter doctor -v`, and `flutter devices`; re-checked Git CLI, Git repository status, and `app/pubspec.yaml`. No installs or configuration changes were made.
- Outcome and verification:
  - Flutter: `Flutter 3.50.4 • channel stable`, framework revision `fd84ba6db8` (2026-12-18), engine revision `9cd60c2018`, Dart `3.14.4`, DevTools `2.61.0`. `dart --version` -> `Dart SDK version: 3.14.4 (stable) ... windows_x64`.
  - `flutter doctor -v`: Flutter green; Windows Version green (11 Pro 64-bit, 25H2); Visual Studio green (`Visual Studio Build Tools 2026 18.11.3`, `C:\Program Files (x86)\Microsoft Visual Studio\18\BuildTools`, `Windows 10 SDK version 10.0.26100.0`); Connected devices green (2 available); Network resources green. Only issue: Android toolchain `X Unable to locate Android SDK`, which is out of scope for the Windows MVP. Feature flags include `enable-windows-desktop`.
  - `flutter devices`: `Windows (desktop) • windows • windows-x64` and `Chrome (web) • chrome`. Windows desktop device is present.
  - Workspace: `Get-Location` -> `F:\AI-Projects\poe-s-c`; `Test-Path app/pubspec.yaml` -> `False` (no scaffold yet, expected for W01).
  - Git: CLI `git.exe` available (`2.45.1.1`); `git rev-parse --is-inside-work-tree` -> `fatal: not a git repository (or any of the parent directories): .git` (not a repo; Git initialization is separate authorized work).
  - Verdict: W00 ready. Flutter runs, Windows appears as a device, and the Windows toolchain has no blocking errors. Note for later packets: new shells here may need the Flutter bin directory on PATH (`C:\Users\Niicholai\develop\flutter\bin`) even though it is persisted in the User PATH environment variable.
- Fixes and reasons: None (this recheck corrected the earlier blocked status; the blocker was resolved by the owner installing Flutter).

## W01 - Scaffold the Windows app

- Date and status: 2026-12-29, ready for review
- Intended work: Scaffold a Windows-only Flutter app under `app/` with package name `psc` using `flutter create --platforms=windows --project-name psc app`. Replace the sample counter with one titled window ("PoE Simple Command"), set the native window title, add a widget test for the title, document the Flutter version and run commands in `app/README.md`, and verify with format, analyze, test, `flutter build windows`, and a launch check.
- Actual work:
  - Ran `flutter create --platforms=windows --project-name psc app` from the workspace root, creating `app/` with `pubspec.yaml` (name `psc`), `lib/main.dart`, `test/widget_test.dart`, and `windows/` runner files. Kept the generated `material_ui` dependency and Dart SDK constraint `^3.14.4`.
  - Replaced the counter app in `app/lib/main.dart` with `PscApp` (`title = 'PoE Simple Command'`) and a single static home screen showing the title; no counter or interactive sample remains. Used the PRD palette primary `#244855` as the Material seed color.
  - Set the native Win32 window title to `PoE Simple Command` in `app/windows/runner/main.cpp` and the `FileDescription`/`ProductName` metadata in `app/windows/runner/Runner.rc`.
  - Rewrote `app/test/widget_test.dart` to pump `PscApp`, assert `MaterialApp.title` equals `PscApp.title`, and find the title text.
  - Updated `app/pubspec.yaml` description and rewrote `app/README.md` with Flutter/Dart versions, run and verify commands, and the release exe path.
- Outcome and verification:
  - `flutter pub get` -> succeeded, `Got dependencies!`.
  - `dart format --output=none --set-exit-if-changed lib test` -> 0 changed, exit 0.
  - `flutter analyze` -> `No issues found!`.
  - `flutter test` -> `All tests passed!` (1 test, app title).
  - `flutter build windows` -> `Built build\windows\x64\runner\Release\psc.exe`.
  - Launch check: started the built `psc.exe`, confirmed the process stayed alive and the main window title was `PoE Simple Command`, then closed it cleanly.
  - Flutter version recorded: 3.50.4 stable, Dart 3.14.4.
  - No remaining launch check requires a separate Windows session; the built app opened in this session.
- Fixes and reasons: None

## W02 - Prove PoB2 headless execution on Windows

- Date and status: 2026-12-29, ready for review
- Intended work: Prove an upstream stable PoB2 release runs headlessly on Windows against one real build XML, return a selected skill's damage and mana baseline, compare the same inputs in PoB2 desktop, record provenance, game-data version, paths, available fields, repeatable command, and packaging questions for R01.
- Actual work:
  - Pinned `PathOfBuildingCommunity/PathOfBuilding-PoE2` tag `v0.28.0` (commit `e149e23ace8f0af29a50b385d0703c28b3b74701`), portable zip SHA-256 `c16c5187a75c4ebab14875ec69bd3e67941423b14cc9077f838d424d90a71d60`. Extracted a clean runtime to `C:\Users\Niicholai\develop\pob2\v0.28.0-clean`.
  - Copied `HeadlessWrapper.lua` and `_SimpleGraphic.def.lua` from the same tag's `src/` into the runtime root; used the tag `manifest.xml` to keep dev mode on and auto-update off. Built LuaJIT 2.1.1795877850 x64 from official source commit `b82d612fe6d4d9901e63cb9fb9d7ddd201b03180`.
  - Added `scripts/pob2/probe.lua` and findings note `docs/implementation/W02-pob2-headless.md`.
  - Used the owner's real local PoB2 save `First Run Mage Skele.xml` (level 20 Witch/Lich, `targetVersion=0_1`, `treeVersion=0_3`, source SHA-256 `893467238bcdb9363229408f0b8287aed25a32897ee9dd8db6bb088fa8aa0214`). Because the original selection (socket group 7, Skeletal Frost Mage) is a minion skill with no `ManaCost`, a copy with `mainSocketGroup="3"` (Essence Drain, supports Prolonged Duration I and Swift Affliction I) was kept outside the repo for the damage-and-mana baseline.
  - Opened the same XML copy in the pinned PoB2 v0.28.0 desktop app and compared the sidebar with the headless result.
- Outcome and verification:
  - `probe.lua` run from `C:\Users\Niicholai\develop\pob2\v0.28.0-clean` with the fixture copy and group 3: `selectedSkill=Essence Drain`, `TotalDPS=55.50625`, `CombinedDPS=55.50625`, `AverageHit=44.405`, `ManaCost=12`, `ManaHasCost=true`, `ManaPerSecondCost=15`, `Life=271`, `EnergyShield=1962`.
  - Ran the same headless case twice in separate processes; selected output lines were identical.
  - Desktop (clean v0.28.0, same XML): `Hit DPS: 55.5`, `Average Hit: 44.4`, `Mana Cost: 12`, `Mana Cost per second: 15.00`; matches headless within display rounding. Desktop showed `Decay Inflicted/s: 18.4`. Screenshot evidence is local at `C:\Users\Niicholai\develop\pob2\w02-desktop-clean.png` (outside the repo).
  - Runtime data reports `latestTreeVersion=1_0` and `liveTargetVersion=0_1`; the desktop flags the fixture's tree `0_3` as older. Headless startup logs listed missing nodes for the old tree but loaded and calculated successfully.
  - No Dart changes were made; re-ran the W01 app checks anyway: `dart format --output=none --set-exit-if-changed lib test` (0 changed), `flutter analyze` (`No issues found!`), `flutter test` (`All tests passed!`).
  - No blocking issue found for W03/W04.
- Fixes and reasons:
  - Plain LuaJIT rejected the upstream files' leading `#@` line; `probe.lua` overrides `dofile`/`loadfile` to strip that line when loading them.
  - The portable runtime's background update check modified a scratch copy toward 0.28.1; the clean probe copy uses the tag `manifest.xml` to stay in dev mode and the probe was verified again against it.
  - Removed the temporary probe copy added under the owner's Documents build folder; the fixture copy remains under `C:\Users\Niicholai\develop\pob2\fixtures` outside the repository.

### 2026-12-29 follow-up - W02 corrected to latest PoB2 and tree 1.0

- Date and status: 2026-12-29, ready for review
- Intended work: Apply the owner's correction that the installed PoB2 is now `0.28.1` and the game-data/tree version is `1_0`; re-run the W02 baseline and desktop comparison on that revision.
- Actual work:
  - Confirmed the installed PoB2 updated to `0.28.1` (`manifest.xml` version `0.28.1`, `changelog.txt` starts `VERSION[0.28.1][2026/12/24]`) and copied that runtime to `C:\Users\Niicholai\develop\pob2\v0.28.1`. `GameVersions.lua` reports `latestTreeVersion=1_0`.
  - Added the upstream headless wrapper files to the `0.28.1` runtime copy, then converted the W02 fixture from `treeVersion=0_3` to `treeVersion=1_0` using PoB2's `TreeTab:ConvertToVersion`. The converted fixture is `C:\Users\Niicholai\develop\pob2\fixtures\PSC W02 Probe 1_0.xml` (SHA-256 `cc7c65321146f39b629be5ad98bc82de9004a77ed5ac574ccfd836978e1aa030`), with level 20 Witch/Lich, `mainSocketGroup=3` (Essence Drain), and default configuration.
  - Re-ran `scripts/pob2/probe.lua` against the converted fixture on PoB2 `0.28.1`, then opened the same file in the installed PoB2 `0.28.1` desktop app and compared the sidebar.
- Outcome and verification:
  - Headless, two separate runs, identical: `TotalDPS=56.84375`, `CombinedDPS=56.84375`, `AverageHit=45.475`, `ManaCost=12`, `ManaHasCost=true`, `ManaPerSecondCost=15`, `Life=290`, `EnergyShield=870`; selected skill `Essence Drain`, tree `1_0`.
  - Desktop `0.28.1`: `Hit DPS: 56.8`, `Average Hit: 45.5`, `Mana Cost: 12`, `Mana Cost per second: 15.00`, `Total Life: 290`, tree Version `1_0`; matches headless within display rounding. Local screenshot: `C:\Users\Niicholai\develop\pob2\w02-desktop-0_28_1_1_0.png`.
  - `docs/implementation/W02-pob2-headless.md` now records the `0.28.1` / `treeVersion=1_0` probe as the current baseline; the earlier `0.28.0` / `0_3` results are superseded.
  - Removed the temporary converted fixture from the owner's Documents build folder after the desktop check; the source build `First Run Mage Skele.xml` was not modified.
- Fixes and reasons: Updated W02 after the owner corrected the runtime/tree pin; the earlier probe used the old `0.28.0` runtime and tree `0_3`, which the owner identified as inaccurate for the current 1.0 game version.

## W03 - Define the calculator contract

- Date and status: 2026-12-29, ready for review
- Intended work: Define typed Dart request and reply values for one build evaluation with protocol version, request ID, build revision, exact input representation, skill group, scenario, engine and game-data versions, and per-metric status/unit/value for the `totalDps` + `manaCost` pair; define a small engine interface and one test double; document the JSON transport with a paired example; verify round trips, malformed/incompatible replies, and distinct measured-zero/missing-input/unsupported decoding.
- Actual work:
  - Added `app/lib/src/calculator/calculator_contract.dart` with `CalculatorRequest`, `CalculatorReply`, `BuildInput`, `SkillGroup`, `Scenario`, `EngineVersion`, `GameDataVersion`, metric enums, `MetricResult`, `CalculatorContractException`, JSON encode/decode, strict field/status validation, and `CalculatorReply.validateFor`.
  - Added `app/lib/src/calculator/calculator_engine.dart` (`CalculatorEngine.evaluate`) and `app/lib/calculator.dart` exports.
  - Added `app/test/support/fake_calculator_engine.dart` as the test double.
  - Added paired JSON examples at `app/test/fixtures/calculator_request_example.json` and `app/test/fixtures/calculator_reply_example.json`, using the `0.28.1` / `1_0` W02 baseline (`totalDps=56.84375`, `manaCost=12.0`).
  - Added `app/test/calculator/calculator_contract_test.dart` and documented the contract, field meanings, validation rules, and paired example in `docs/implementation/W03-calculator-contract.md`.
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> 0 files changed, exit 0.
  - `flutter analyze` -> `No issues found!`.
  - `flutter test` -> 10 tests passed, including request/reply JSON round trips, malformed and incompatible protocol rejection, mismatched-request rejection, measured-zero/missing-input/unsupported distinction, and the fake engine test double.
  - The contract library has no Flutter widget imports; only `dart:convert` is used.
  - No Windows build is required for this Dart-only contract packet.
- Fixes and reasons: None.

## W04 - Implement one Windows calculator round trip

- Date and status: 2026-12-29, ready for review
- Intended work: Add the minimal Lua wrapper and Dart process adapter for one evaluation against the configured local PoB2 runtime, using an executable with argument arrays, structured stdin/stdout JSON, separate stderr diagnostics, a timeout, and explicit process cleanup. Verify with controlled process fixtures for a valid reply, malformed reply, missing executable, and timeout, then run one real Windows evaluation and compare it to W02.
- Actual work:
  - Added `scripts/pob2/evaluate.lua`: reads W03 request JSON from stdin, validates fields and runtime versions (`manifest.xml` engine version and `latestTreeVersion`), redirects PoB2 console output to stderr, loads `HeadlessWrapper.lua` and `loadBuildFromXML`, validates the requested skill group, sets `mainSocketGroup`, runs `BuildOutput()`, maps `totalDps` and `manaCost` with measured/missingInput statuses, and emits one reply JSON line on stdout.
  - Added `app/lib/src/calculator/process_calculator_engine.dart` with `ProcessCalculatorEngine` (executable path, argument array, working directory, timeout), a `ProcessCalculatorEngine.pob2` factory, and `CalculatorProcessException` with explicit failure categories. The adapter starts a fresh process per evaluation, writes UTF-8 request JSON to stdin, closes stdin, reads stdout and stderr separately, validates replies through the W03 contract, terminates the process tree on timeout (`taskkill /T /F` with direct kill fallback), and keeps process handles private to the call.
  - Exported the adapter from `app/lib/calculator.dart`.
  - Added controlled process fixture `app/test/fixtures/process/calculator_process_fixture.ps1`, test helper `app/test/support/process_calculator_engine_fixture.dart`, fixture tests `app/test/calculator/calculator_process_test.dart`, and opt-in real runtime test `app/test/calculator/calculator_process_real_test.dart` (skipped unless `PSC_POB2_RUNTIME`, `PSC_POB2_LUAJIT`, and `PSC_POB2_BUILD_XML` are set).
  - Recorded design, failure taxonomy, real runtime/output evidence, and limits in `docs/implementation/W04-calculator-process.md`.
- Outcome and verification:
  - Controlled fixture tests (PowerShell fixture): valid reply decodes and validates; malformed reply fails as `malformedReply` with separate stderr diagnostics; missing executable fails as `executableUnavailable`; 2-second timeout fails as `timeout` and the fixture PID is not alive; non-zero exit fails as `processFailed` with exit code 3 and diagnostics; mismatched reply context fails as `incompatibleReply`. Result: 6 tests passed.
  - Real evaluation on Windows: runtime `C:\Users\Niicholai\develop\pob2\v0.28.1` (PoB2 0.28.1, `latestTreeVersion=1_0`), LuaJIT `C:\Users\Niicholai\develop\luajit\src\luajit.exe`, wrapper `F:\AI-Projects\poe-s-c\scripts\pob2\evaluate.lua`, fixture `C:\Users\Niicholai\develop\pob2\fixtures\PSC W02 Probe 1_0.xml` (SHA-256 `cc7c65321146f39b629be5ad98bc82de9004a77ed5ac574ccfd836978e1aa030`), skill group 3, scenario `Default`/82. Adapter returned `totalDps=56.84375` measured `dps` and `manaCost=12` measured `mana` on two consecutive evaluations with identical re-encoded replies, matching W02. `flutter test test/calculator/calculator_process_real_test.dart` with the three `PSC_POB2_*` env vars set: 1 test passed.
  - Direct wrapper run against the same runtime/fixture wrote the JSON reply only to stdout and 20 lines of PoB2 startup diagnostics only to stderr.
  - `dart format --output=none --set-exit-if-changed lib test` -> 0 changed, exit 0.
  - `flutter analyze` -> `No issues found!`.
  - `flutter test` -> 16 passed, 1 skipped (real runtime test skipped without env configuration).
  - Limits recorded: scenario fields are validated and echoed but PoB2 configuration is not modified in W04 (build `Default` config, enemy level 82); only player `mainOutput` metrics are mapped; no Windows build is required for this adapter packet.
- Fixes and reasons: None.

### 2026-12-29 follow-up - W04 lead engineer review corrections

- Date and status: 2026-12-29, ready for review
- Intended work: Apply the three lead-engineer corrections: make the reply scenario context match the configuration actually evaluated, reject loaded builds whose tree version differs from the requested data version, and catch stdout decoding failures while the process is still running so the caller receives `malformedReply`. Re-run controlled fixture tests and real pinned-runtime checks.
- Actual work:
  - `scripts/pob2/evaluate.lua`: after `loadBuildFromXML`, validates `build.spec.treeVersion` against `gameData.version` and rejects mismatches. Reads the active config set title (`build.configTab.configSets[activeConfigSetId].title or "Default"`) and effective `build.configTab.enemyLevel`, rejects requested scenarios that differ, and reports the effective values in the reply.
  - `app/lib/src/calculator/process_calculator_engine.dart`: `_readStdout` now returns a result object and attaches a decoding error handler immediately when the process starts; invalid UTF-8 during a running process becomes `CalculatorProcessException(malformedReply)` with the `FormatException` cause and stderr diagnostics.
  - `app/test/fixtures/process/calculator_process_fixture.ps1` and `app/test/calculator/calculator_process_test.dart`: added an `invalid-utf8` mode that emits invalid bytes and stays alive for 500 ms; the test verifies typed `malformedReply` handling.
  - `app/test/calculator/calculator_process_real_test.dart`: added real runtime tests rejecting a mismatching scenario (`Pinnacle`/1) and a legacy `0_3` build, gated by the new optional `PSC_POB2_LEGACY_BUILD_XML` env var.
  - `docs/implementation/W04-calculator-process.md`: updated behavior, verification evidence, and limits.
- Outcome and verification:
  - Controlled fixture tests: `flutter test test/calculator/calculator_process_test.dart` -> 7 passed, including invalid UTF-8 while running, timeout cleanup, missing executable, malformed reply, non-zero exit, and mismatched context.
  - Real pinned-runtime tests: `flutter test test/calculator/calculator_process_real_test.dart` with `PSC_POB2_RUNTIME`, `PSC_POB2_LUAJIT`, `PSC_POB2_BUILD_XML` (pinned `1_0` fixture), and `PSC_POB2_LEGACY_BUILD_XML` (legacy `0_3` fixture) -> 3 passed: baseline `totalDps=56.84375` / `manaCost=12` reproduced identically twice; scenario mismatch rejected with `scenario mismatch` diagnostics; legacy tree rejected with `tree version mismatch` diagnostics and no measured result labeled `1_0`.
  - `dart format --output=none --set-exit-if-changed lib test` -> 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - `flutter test` -> 17 passed, 3 skipped (real runtime tests skipped without env configuration).
- Fixes and reasons: Fixed the three review findings: scenario context was previously echoed without checking the evaluated config, loaded legacy tree versions were not checked after load, and stdout decode errors could complete before the adapter attached an error handler. No change to the W03 contract or MVP metrics; scenario application remains deferred to P11 and legacy-tree migration remains later work.

### 2026-12-29 follow-up - W04 effective enemy preset correction

- Date and status: 2026-12-29, ready for review (Lead engineer review due)
- Intended work: Apply the follow-up review correction so the reply scenario uses PoB2's effective enemy preset (`enemyIsBoss` setting, including its default) instead of the user-editable configuration title, while keeping the saved-configuration validation scope and leaving scenario overrides to P11. Verify with identical titles and area level but different boss settings, verify a renamed matching configuration retains its effective preset, and keep baseline, old-tree, and malformed-output checks passing.
- Actual work:
  - `scripts/pob2/evaluate.lua`: resolves the effective enemy preset from the active config set's `enemyIsBoss` input, falling back to PoB2's configured default from `Modules.ConfigOptions` (with `defaultState` as an intermediate fallback), rejects missing or unsupported preset values, validates the requested scenario against that effective preset and `configTab.enemyLevel`, and reports the effective preset in the reply. The config set title is no longer matched or reported as the preset.
  - `app/test/calculator/calculator_process_real_test.dart`: changed the baseline request to `Pinnacle` / `82` (the pinned fixture's saved config title is `Default` and its effective default `enemyIsBoss` is `Pinnacle`); added a test with two copies of the pinned XML sharing config title `Pinnacle` and explicit enemy level `82` but setting `enemyIsBoss` to `None` versus `Pinnacle`, verifying only the matching setting returns measured results and `None` / `82` succeeds on the `None` copy; added a rename test verifying the effective preset stays `Pinnacle` / `82` and the title request is rejected. Kept the area-level mismatch and legacy `0_3` tree rejection tests.
  - `docs/implementation/W04-calculator-process.md`: updated the wrapper behavior, baseline scenario context/reply, verification evidence, and limits to describe the effective enemy preset rather than the config title.
- Outcome and verification:
  - Controlled fixture tests: `flutter test test/calculator/calculator_process_test.dart` -> 7 passed, including invalid UTF-8 while running, timeout cleanup, missing executable, malformed reply, non-zero exit, and mismatched context.
  - Real pinned-runtime tests: `flutter test test/calculator/calculator_process_real_test.dart` with `PSC_POB2_RUNTIME`, `PSC_POB2_LUAJIT`, `PSC_POB2_BUILD_XML` (pinned `1_0` fixture), and `PSC_POB2_LEGACY_BUILD_XML` (legacy `0_3` fixture) -> 5 passed. Baseline `totalDps=56.84375` / `manaCost=12` reproduced identically twice with scenario `Pinnacle` / `82`; same-title `None` build rejected `Pinnacle` / `82` with `scenario mismatch` / `loaded preset "None"` while matching `Pinnacle` / `82` succeeded with baseline values; renaming the matching config kept `Pinnacle` / `82`; legacy tree rejected with `tree version mismatch`.
  - `dart format --output=none --set-exit-if-changed lib test` -> 0 changed (format run also reported 0 changed).
  - `flutter analyze` -> `No issues found!`.
  - Full suite `flutter test` with the real fixture env vars -> 22 passed.
- Fixes and reasons: Fixed the remaining W04 scenario-label finding: matching on the editable config title allowed a build evaluated with `enemyIsBoss=None` to be reported as `Pinnacle` when the title was `Pinnacle`. Scenario matching and reporting now use the effective PoB2 enemy setting and its default; the title remains only a display label. No contract change; scenario application remains deferred to P11.

## W05 - Model a working revision and a frozen reference

- Date and status: 2026-12-29, ready for review
- Intended work: Add typed planner state for the supported MVP slice: an imported reference, immutable working revisions, selected skill group, scenario, source provenance/coverage, original calculation input, revision-targeted preview requests, and stable skill/gem/slot identities independent of display labels. Verify that creating a working revision and candidate leaves the reference and working state untouched, that an absent skill group differs from a group with no supports, and that source coverage is distinct from empty data.
- Actual work:
  - Added `app/lib/src/planner/planner_state.dart` with `RevisionId`, `SkillGroupId`, `GemId`, `SlotId`, `SourceProvenance`, `SourceCoverage` per `SourceSection`, `CharacterSnapshot`, `SkillGroupSnapshot`, `SkillGemSnapshot`, `EquipmentSlot`, `PlannerRevision`, `ImportedReference`, and `PlannerState`.
  - `CharacterSnapshot` defensively copies and freezes slots, skill groups, and passive nodes, validates unique IDs and stable group indices, and exposes `findSlot`/`findSkillGroup` lookups returning `null` for absent entries.
  - `PlannerRevision` carries the exact `BuildInput` XML and snapshot; `createCandidate` returns a new revision with parent linkage without touching the source. `PlannerState.fromReference` creates the initial working revision from an import fixture, `withWorkingRevision` returns a new state, and `requestForRevision` builds a W03 `CalculatorRequest` for a targeted revision using the selected skill group, scenario, engine, and game-data versions.
  - Added `app/lib/planner.dart` export.
  - Added deterministic fixture support `app/test/support/planner_import_fixture.dart` and tests `app/test/planner/planner_state_test.dart`.
  - Added `docs/implementation/W05-planner-state.md` documenting the model, scope, and limits.
- Outcome and verification:
  - `flutter test test/planner/planner_state_test.dart` -> 4 passed: immutability of reference/working revisions across candidate creation and per-revision request generation; stable skill/gem/slot identities across display-label changes; absent skill group `null`/rejected versus present group with empty supports returning a request; provenance/partial/unavailable source coverage distinct from empty lists plus defensive copying.
  - `dart format --output=none --set-exit-if-changed lib test` -> 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - `flutter test` -> 21 passed, 5 skipped (real pinned-runtime tests skipped without environment configuration).
- Fixes and reasons: None. No changes to the W03 contract, W04 adapter, or MVP metrics; XML import, preview orchestration, editing, and save schema remain for W06, W07, and W09.

## W06 - Import one real PoB2 XML file

- Date and status: 2026-12-29, ready for review
- Intended work: Add a PoB2 XML importer mapping available snapshot fields into W05 planner state, preserving gear, skill/support groups, passives, original input, provenance, and section coverage. Verify fixture field mapping, partial import coverage, malformed-file safety with the current plan preserved, and loading the imported fixture through the calculator for the W02 baseline.
- Actual work:
  - Added `xml: ^6.6.1` dependency and added `app/lib/src/planner/pob2_xml_importer.dart` (exported from `app/lib/planner.dart`).
  - `Pob2XmlImporter.importXml`/`importFile` maps `Build` to `CharacterDetails` (added to `CharacterSnapshot`) and selected skill group ID; maps active `ItemSet` slots/items to `EquipmentSlot` with stable position IDs, labels, item identity/name/text; maps active `SkillSet` groups to `SkillGroupSnapshot` with stable group IDs, active gem and supports with stable gem IDs; maps `Tree/Spec` to passive node IDs and tree version; records configuration coverage. Exact original XML is preserved in reference `BuildInput`.
  - Source coverage statuses per section (`available`, `partial`, `unavailable`); import status is `complete` only when all sections are available. Malformed XML, wrong root, missing `Build`, or unreadable files throw `Pob2ImportException`.
  - Added synthetic fixtures `app/test/fixtures/pob2_import_fixture.xml` and `app/test/fixtures/pob2_import_partial_fixture.xml`, unit tests `app/test/planner/pob2_xml_importer_test.dart`, opt-in real fixture tests `app/test/planner/pob2_xml_import_real_test.dart`, and `docs/implementation/W06-pob2-xml-import.md`.
- Outcome and verification:
  - `flutter test test/planner/pob2_xml_importer_test.dart` -> 3 passed: full fixture mapping and input preservation; partial coverage/unavailable sections and absent selected skill group rejection; malformed XML/wrong root/missing Build/missing file rejected with current plan unchanged.
  - Real pinned fixture tests with `PSC_POB2_RUNTIME`, `PSC_POB2_LUAJIT`, `PSC_POB2_BUILD_XML`: `flutter test test/planner/pob2_xml_import_real_test.dart` -> 2 passed. Imported fixture: level 20 Witch/Lich, 29 slots, 10 skill groups (selected group 3 `Essence Drain` with `Prolonged Duration I` and `Swift Affliction I`), tree `1_0`, all sections available. Calculator evaluation of the imported working revision matched W02: `totalDps=56.84375` measured `dps`, `manaCost=12` measured `mana`, scenario `Pinnacle` / `82`.
  - `dart format --output=none --set-exit-if-changed lib test` -> 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Full `flutter test` with real fixture env vars -> 31 passed.
- Fixes and reasons: None. PoB2 XML only; structured item modifiers, share codes/guide imports, config typing, editing, and save schema remain later packets.

### 2026-12-29 follow-up - W06 gem role identification correction

- Date and status: 2026-12-29, ready for review (awaiting owner approval before W07 correction)
- Intended work: Identify active and support gems by verified PoB2 identities/role metadata instead of XML position, keep original group indices, report partial coverage for groups whose active skill cannot be identified, and verify reordered and unverified-role fixtures plus normal/partial checks.
- Actual work:
  - Added `app/lib/src/planner/pob2_gem_role.dart` with `classifyPob2GemRole`: support when game ID basename starts `Support` or variant ends `Support<digits>`, active when game ID basename starts `SkillGem` or verified non-gem active skill ID `EnemyExplode`, otherwise unknown. Verified this rule against all 1,246 entries in pinned PoB2 `Data/Gems.lua` with zero role mismatches.
  - Updated `Pob2XmlImporter` skill mapping to classify all gems per group, select the unique verified active gem regardless of order, collect verified supports, preserve original group indices, skip groups with zero/multiple active skills while marking skills coverage partial, and mark unknown gem roles partial.
  - Added `app/test/fixtures/pob2_import_reordered_fixture.xml` and `app/test/fixtures/pob2_import_unverified_role_fixture.xml`; extended `app/test/planner/pob2_xml_importer_test.dart` and `app/test/planner/pob2_xml_import_real_test.dart`; updated `docs/implementation/W06-pob2-xml-import.md`.
- Outcome and verification:
  - `flutter test test/planner/pob2_xml_importer_test.dart` -> 5 passed; support-before-active fixture imports `Essence Drain` active with `Prolonged Duration I` and `Swift Affliction I` supports and selected group 3; unverified-role fixture omits the unknown group, keeps later index 3, and reports skills coverage partial.
  - Real fixture tests (`flutter test test/planner/pob2_xml_import_real_test.dart` with runtime env) -> 3 passed; reordered pinned XML imported correctly and evaluated through the calculator at `totalDps=56.84375`, `manaCost=12`, matching PoB2.
  - `dart format --output=none --set-exit-if-changed lib test` -> 0 changed; `flutter analyze` -> `No issues found!`; full `flutter test` with real fixture env vars -> 39 passed.
- Fixes and reasons: Fixed W06 role identification that assumed the first gem was active; reordered supports are now classified by verified identity and unverified groups report partial coverage.

## W07 - Preview one support replacement

- Date and status: 2026-12-29, ready for review (Lead engineer review due)
- Intended work: Add a typed replace-support preview from the W06 imported fixture: clone the target revision for the candidate, evaluate baseline and candidate against the same selected skill and scenario, return measured deltas and warnings, reject invalid/unavailable targets, and preserve working/reference revisions. Verify against PoB2 desktop before/after values and run baseline, candidate, baseline again for runtime-state isolation.
- Actual work:
  - Added `app/lib/src/planner/support_replacement_preview.dart` (exported from `app/lib/planner.dart`) with `SupportGemTemplate`, `ReplaceSupportEdit`, `MetricDelta`, typed `PreviewWarning`, `SupportReplacementPreview`, and `PlannerPreviewService.previewSupportReplacement`.
  - The preview validates the targeted skill group/support and replacement, builds a candidate revision with a new ID/parent and updated support snapshot/XML, sends baseline and candidate `CalculatorRequest`s with the same skill group/scenario/engine/game-data context, and returns per-metric baseline/candidate results with deltas only when both are measured plus warnings for missing/unsupported metrics. Invalid group/support targets, self-replacement, duplicate replacement supports, and malformed stored XML throw `PlannerPreviewException`.
  - Extended `SkillGemSnapshot` with optional engine `gemId`/`skillId`; the W06 importer now fills them.
  - Added `app/test/planner/support_replacement_preview_test.dart`, `app/test/planner/support_replacement_preview_real_test.dart`, and `docs/implementation/W07-support-replacement-preview.md`.
- Outcome and verification:
  - Controlled preview tests: `flutter test test/planner/support_replacement_preview_test.dart` -> 4 passed (baseline/candidate requests and deltas, original revision preservation, candidate XML re-import, warning/no-delta behavior, invalid targets, explicit target revision).
  - Real pinned-runtime preview: `flutter test test/planner/support_replacement_preview_real_test.dart` with `PSC_POB2_RUNTIME`, `PSC_POB2_LUAJIT`, `PSC_POB2_BUILD_XML` -> 1 passed. Replacing `Prolonged Duration I` with `Multishot I` in selected group 3 (`Essence Drain`, `Pinnacle` / `82`) produced baseline `totalDps=56.84375` / `manaCost=12` and candidate `totalDps=29.425` / `manaCost=10`, deltas `-27.41875` dps / `-2` mana, no warnings. Running the same baseline request again after the candidate returned an identical reply (no leaked runtime state); reference and working XML stayed unchanged.
  - PoB2 desktop `0.28.1` before/after on the pinned fixture (local evidence outside repo): `C:\Users\Niicholai\develop\pob2\w07-desktop-before.png` shows Hit DPS `56.8`, Mana Cost `12`; `C:\Users\Niicholai\develop\pob2\w07-desktop-after.png` shows Hit DPS `29.4`, Mana Cost `10`; matching the preview within display rounding. Review JPGs: `w07-desktop-before-review.jpg`, `w07-desktop-after-review.jpg`.
  - `dart format --output=none --set-exit-if-changed lib test` -> 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Full `flutter test` with real fixture env vars -> 36 passed.
- Fixes and reasons: None. Preview only; apply/undo, general gem editing, and UI wiring remain later work (W08 and Phase 2).

### 2026-12-29 follow-up - W07 bind edit to selected group and unique candidates

- Date and status: 2026-12-29, ready for review (Lead engineer review due)
- Intended work: Reject replacement edits aimed at a group other than the selected comparison skill before evaluation, locate support XML nodes using the corrected importer identity/role rules, give differing candidate inputs distinct revision IDs, and rerun pinned, isolation, warning, and full-suite checks.
- Actual work:
  - `app/lib/src/planner/support_replacement_preview.dart`: rejects `edit.skillGroupId != state.selectedSkillGroupId` before engine calls; locates support XML nodes via shared `classifyPob2GemRole` / `pob2GemIdentity` rules from `pob2_gem_role.dart` instead of skipping the first gem; derives default candidate revision IDs from a SHA-256 fingerprint of candidate XML (`<target>-candidate-<16 hex>`).
  - Added `crypto: ^3.0.8` (resolved offline); reused shared gem identity helper in the importer.
  - Extended `app/test/planner/support_replacement_preview_test.dart` and `app/test/planner/support_replacement_preview_real_test.dart` for cross-group rejection, distinct default candidate IDs for enabled/disabled candidates, and replacement in reordered synthetic/real fixtures. Updated `docs/implementation/W07-support-replacement-preview.md`, including the W08 note to label the fixture damage metric **Hit DPS**.
- Outcome and verification:
  - `flutter test test/planner/support_replacement_preview_test.dart` -> 7 passed, including cross-group rejection with no engine requests and distinct candidate IDs on repeated previews of one working revision.
  - Real preview tests with runtime env -> 2 passed: pinned comparison remains baseline `56.84375` / `12`, candidate `29.425` / `10`, baseline rerun identical; reordered pinned XML support replacement keeps `Essence Drain` active and `Swift Affliction I` intact while replacing `Prolonged Duration I` with `Multishot I`, with the same calculator values.
  - `dart format --output=none --set-exit-if-changed lib test` -> 0 changed; `flutter analyze` -> `No issues found!`; full `flutter test` with real fixture env vars -> 43 passed.
- Fixes and reasons: Fixed cross-group preview mismatch, positional support-node lookup, and fixed default candidate IDs that collided for different candidate XML. No shared contract change.

## W08 - Wire the first Flutter workflow

- Date and status: 2026-12-30, ready for review
- Intended work: Add one Windows Flutter screen that opens a user-supplied PoB2 XML file, identifies the imported source and selected skill, and previews the verified support replacement through the W07 planner. Show baseline, candidate, delta, units, and unsupported/missing-input status, busy states, and clear import or calculation failures. Verify with a widget test driving import and preview through stubs, plus a Windows smoke run through the real picker and local calculator on the prepared fixture.
- Actual work:
  - Added pure Dart `MvpWorkflow` (`app/lib/src/planner/mvp_workflow.dart`, exported from `app/lib/planner.dart`) with immutable `MvpWorkflowState`, busy phases (`importing`, `previewing`), typed import/calculation errors, support selection, and preview orchestration. Opening a file imports through `Pob2XmlImporter`, builds the pinned `PlannerState` (`0.28.1` / `1_0`, scenario `Pinnacle` / area level `82`), picks the default verified replacement (`Prolonged Duration I` -> `Multishot I`) when present, preserves the plan and existing preview on import failure, and preserves the plan while clearing stale preview on calculation failure.
  - Added platform adapters (`app/lib/src/platform/pob2_runtime_config.dart`, `file_selector_pob2_file_picker.dart`, exported from `app/lib/platform.dart`): native `file_selector` open dialog filtered to `*.xml`, and runtime configuration from `PSC_POB2_RUNTIME`, `PSC_POB2_LUAJIT`, optional `PSC_POB2_WRAPPER`, or `--dart-define`, with path validation and `ProcessCalculatorEngine.pob2` creation.
  - Added the screen and palette theme (`app/lib/src/ui/psc_mvp_screen.dart`, `psc_theme.dart`, updated `app/lib/main.dart`). It shows source name/type/format/status/time, character summary, section coverage, working/reference revisions, selected skill and supports; replacement dropdowns; busy and error banners; and a preview table labeled **Hit DPS** and **Mana Cost** with baseline/candidate/signed delta/unit/status cells and warnings. The screen renders planner output and contains no game formulas.
  - Added `file_selector: ^1.1.0` (`app/pubspec.yaml`, lockfile, generated Windows plugin registration) and updated `app/README.md` with runtime setup.
  - Added synthetic workflow fixture `app/test/fixtures/pob2_workflow_fixture.xml`, workflow tests `app/test/planner/mvp_workflow_test.dart`, widget tests `app/test/mvp_screen_test.dart`, runtime config tests `app/test/platform/pob2_runtime_config_test.dart`, and documentation `docs/implementation/W08-flutter-workflow.md`.
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Focused new tests `flutter test test/planner/mvp_workflow_test.dart test/mvp_screen_test.dart test/platform/pob2_runtime_config_test.dart` -> 15 passed. Widget tests cover busy import/preview states, source and selected skill display, measured values/units, unsupported and missing-input statuses, import failure preserving the plan and preview, and calculation failure messaging with stubs.
  - Full `flutter test` without runtime env -> 48 passed, 10 skipped (real-runtime tests gated). Full `flutter test` with pinned runtime env vars -> 58 passed.
  - `flutter build windows` -> `Built build\windows\x64\runner\Release\psc.exe`.
  - Windows smoke run on the final build (local evidence outside repo): launched release `psc.exe` with pinned `PSC_POB2_RUNTIME`, `PSC_POB2_LUAJIT`, and `PSC_POB2_WRAPPER`; clicked **Open PoB2 file** and used the real native Windows picker (filter `PoB2 build XML (*.xml)`) to select the prepared `PSC W02 Probe 1_0.xml` fixture. Screen identified `PSC W02 Probe 1_0.xml`, `PoB2 XML`, format `0_1`, complete coverage, `Level 20 Witch / Lich`, `Essence Drain (skill group 3)`, supports `Prolonged Duration I, Swift Affliction I`, and default replacement `Prolonged Duration I` -> `Multishot I`. Preview showed the busy banner `Calculating baseline and candidate...` and actions disabled, then results: Hit DPS `56.844` -> `29.425` (delta `-27.419` DPS), Mana Cost `12` -> `10` (delta `-2` Mana), matching the W07 PoB2 desktop comparison within display rounding (`56.8` / `29.4`, mana `12` / `10`). Screenshots: `C:\Users\Niicholai\develop\pob2\w08-smoke\final-imported.jpg`, `app-busy-preview.jpg`, `final-preview-result.jpg`.
- Fixes and reasons: None. Preview/apply changes remain scoped to the one verified support replacement route; general gem editing, apply/undo, and save/reopen remain later packets.

## W09 - Save and reopen the MVP plan

- Date and status: 2026-12-30, ready for review
- Intended work: Add a versioned local save format and named save/reopen actions for the MVP state. Persist the original reference, working input, selected skill group, scenario, and engine/game-data versions under stable internal save IDs. Preserve the last readable save if writing fails and keep the active plan when reopen fails. Verify a fixture round trip through a fresh repository instance, name collision safety, failed-write preservation, and the same real preview after closing and reopening the Windows app.
- Actual work:
  - Added `app/lib/src/save/` and `app/lib/save.dart`: `PlannerSaveCodec` (current schema `schemaVersion=1` with strict validation), `PlannerSaveRepository` (stable `SaveId` files `<id>.json`, LOCALAPPDATA/default directory with `PSC_SAVE_DIR` override, duplicate-name rejection, atomic temp/rename writes with backup/restore, corrupt-file skip on list), and typed save exceptions/models.
  - Persisted the full MVP state: reference revision and provenance/coverage, working revision input/snapshot/parent, selected skill group ID, scenario, engine version, and game-data version.
  - Extended `MvpWorkflow` with saved-plan summaries, `saveCurrentPlan`, `openSavedPlan`, current-save tracking, and typed `saveFailed`/`loadFailed` errors that preserve the active plan, preview, and readable saves.
  - Added the `Saved plans` panel to the W08 screen with a plan name field, `Save plan` action, current save ID, saved list entries with stable IDs/timestamps, per-plan `Reopen`, and save/load error banners. Updated `app/README.md` and added `docs/implementation/W09-save-and-reopen.md`.
  - Added tests `app/test/save/planner_save_repository_test.dart`, `app/test/planner/mvp_save_workflow_test.dart`, and `app/test/mvp_save_screen_test.dart`.
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Focused new tests (repository, save/reopen workflow, save/reopen/Failure widget tests) -> 13 passed.
  - Full `flutter test` without runtime env -> 61 passed, 10 skipped. Full `flutter test` with pinned runtime env vars -> 71 passed.
  - `flutter build windows` -> `Built build\windows\x64\runner\Release\psc.exe`.
  - Windows close/reopen smoke run on the final build (local evidence outside repo): launched release `psc.exe` with pinned `PSC_POB2_RUNTIME`, `PSC_POB2_LUAJIT`, `PSC_POB2_WRAPPER`, and `PSC_SAVE_DIR=C:\Users\Niicholai\develop\pob2\w09-smoke\saves`. Opened `PSC W02 Probe 1_0.xml` through the native picker, entered `W09 Smoke Plan`, and saved; file `save-hpjzomcuie-561c01f7bc05f1b1.json` contained `schemaVersion=1`, `reference-1`, `working-1`, `skill-group-3`, scenario `Pinnacle/82`, engine `0.28.1`, game data `1_0`. First preview: Hit DPS `56.844` -> `29.425` (delta `-27.419` DPS), Mana Cost `12` -> `10` (delta `-2` Mana), scenario `Pinnacle, area level 82`. Closed the app and launched a fresh `psc.exe` process with the same save directory: the saved plan appeared with the same stable ID; **Reopen** restored `PSC W02 Probe 1_0.xml`, complete coverage, `Level 20 Witch / Lich`, `Essence Drain (skill group 3)`, supports `Prolonged Duration I, Swift Affliction I`, and the same current save ID. Re-running preview after reopen produced identical results and the same candidate revision `working-1-candidate-b2436eaa9377ab8b`. Screenshots: `C:\Users\Niicholai\develop\pob2\w09-smoke\first-imported.jpg`, `first-saved-ok.jpg`, `first-preview.jpg`, `second-initial.jpg`, `second-reopened.jpg`, `second-preview.jpg`.
- Fixes and reasons: None. Current-schema saves only; migration/recovery UI, overwrite/rename/delete actions, and persistence of a non-default replacement selection remain later work.

## W10 - Review the complete MVP

- Date and status: 2026-12-30, ready for review (Lead engineer review due; Phase 1 exit checkpoint awaiting lead engineer sign-off)
- Intended work: Run the end-to-end workflow on the pinned Windows build and record the commands, app and engine versions, fixture identity, selected skill/scenario, before/after outputs, save/reopen result, and observed single-preview latency. Walk through an import failure and confirm the plan remains usable. Run formatting, analysis, full tests, and the Windows build, then save the verification record with the test documentation.
- Actual work:
  - Ran the end-to-end workflow on the final Windows release build `app/build/windows/x64/runner/Release/psc.exe` (`PoE Simple Command` `1.0.0+1`, Flutter `3.50.4`, Dart `3.14.4`) against PoB2 `0.28.1`, LuaJIT `2.1.1795877850`, game-data/tree `1_0`, and fixture `PSC W02 Probe 1_0.xml` (SHA-256 `cc7c65321146f39b629be5ad98bc82de9004a77ed5ac574ccfd836978e1aa030`).
  - Verified real native-picker import, source/skill/support display, save, preview, close/reopen in a fresh process, repeated preview with identical context/output, real-picker malformed-import failure with plan/preview preserved and reusable, and observed latency.
  - Added `docs/implementation/W10-mvp-verification.md` with commands, pinned versions, fixture identity, selected skill/scenario, before/after outputs, desktop parity reference, save/reopen result, latency measurement, import-failure walkthrough, local evidence paths, and the Phase 1 exit checklist.
  - No product code changes were needed; no verification failure exposed a focused fix.
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Full `flutter test` without runtime env -> 61 passed, 10 skipped. Full `flutter test` with pinned runtime env vars -> 71 passed.
  - `flutter build windows` -> `Built build\windows\x64\runner\Release\psc.exe`.
  - Real workflow: selected skill `Essence Drain` (group `3`), supports `Prolonged Duration I` + `Swift Affliction I`, scenario `Pinnacle` / area level `82`, replacement `Prolonged Duration I` -> `Multishot I`. PSC preview Hit DPS `56.844` (`56.84375`) -> `29.425` (`-27.419` / `-27.41875`) DPS; Mana Cost `12` -> `10` (`-2`); matches PoB2 desktop `0.28.1` W07 evidence (`56.8` -> `29.4`, mana `12` -> `10`) within documented rounding.
  - Save/reopen: saved `W10 MVP Plan` as stable ID `save-hpjzu2jz0x-03a11a136d5ce34b` (schemaVersion `1`, reference `reference-1`, working `working-1`, `skill-group-3`, `Pinnacle/82`, engine `0.28.1`, game data `1_0`); fresh process listed same ID; **Reopen** restored source/skill/context; repeated preview reproduced identical values and candidate revision `working-1-candidate-b2436eaa9377ab8b`.
  - Observed single-preview latency in the Windows app (click until both sequential LuaJIT evaluations exited): `4.43 s` first run, `4.35 s` after reopen.
  - Import failure walkthrough: real picker selected malformed local XML; app showed `Import failed` / `Malformed PoB2 XML: ">" expected`; saved plan, source, preview result, and current save stayed visible; re-running preview produced the same values.
  - Local evidence outside repo under `C:\Users\Niicholai\develop\pob2\w10-smoke\` plus W07 desktop before/after screenshots.
- Fixes and reasons: None. This is the Phase 1 exit checkpoint; awaiting lead engineer review/sign-off before the next phase is started.

### 2026-12-30 follow-up. W10 lead engineer review

- W10 passed review on commit `07d7c17`. Phase 1 is signed off.
- Independently confirmed the fixture hash, desktop rounding, saved context, reproduced preview, and malformed-import recovery from the local artifacts. Formatting, Flutter analysis, all 71 tests with PoB2 enabled, and the Windows release build passed on rerun.
- The [W10 verification record](docs/implementation/W10-mvp-verification.md#lead-engineer-review) records the decision. P01, Add shared apply and undo, is ready for the owner's approval.

## P01 - Add shared apply and undo

- Date and status: 2026-12-30, ready for review
- Intended work: Add the shared domain apply/undo path so a reviewed candidate becomes one working revision only after planner validation, with one chronological undo history scoped to the working plan. Reject stale commits when the reviewed revision or applicable calculation input changes, preserve the reference, and wire Apply and Undo controls into the first screen. Verify the W07 support replacement, a second edit through the domain command, ordered undo, stale rejection with unchanged history, and reference preservation.
- Actual work:
  - Added `app/lib/src/planner/planner_commands.dart` (exported from `app/lib/planner.dart`) with `PlannerCommand`/`PlannerCommand.fromSupportReplacementPreview`, `PlannerWorkspace`, `PlannerEditHistory`, `PlannerHistoryEntry`, and typed command/stale/undo exceptions. `PlannerWorkspace.applyCommand` validates the reviewed target revision, input format/XML, selected skill group index, scenario, engine, and game data, then creates one working revision and one history entry; `undo` restores the previous working revision in chronological order.
  - Extended `SupportReplacementPreview` with the reviewed `baselineRequest`; preview evaluation remains read-only and free of commits.
  - Extended `MvpWorkflow` with `history`, `applyPreviewedEdit`, `undoLastEdit`, `canUndoEdit`, and `editFailed` error handling that preserves the plan, preview, and history on failure. Import/reopen resets history; save preserves the applied working revision.
  - Added the first-screen `Apply replacement` control in the preview panel and the `Working changes` panel with chronological applied entries and an `Undo` control, plus an `edit-error` banner. Updated `app/README.md` and added `docs/implementation/P01-apply-undo.md`.
  - Added fixture `app/test/fixtures/pob2_apply_undo_fixture.xml` and tests `app/test/planner/planner_apply_undo_test.dart`, `app/test/planner/mvp_apply_undo_workflow_test.dart`, and `app/test/mvp_apply_undo_screen_test.dart`.
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Focused P01 tests (domain apply/undo/stale, workflow apply/undo/save, first-screen widget) -> 6 passed.
  - Full `flutter test` without runtime env -> 67 passed, 10 skipped. Full `flutter test` with pinned runtime env vars -> 77 passed.
  - `flutter build windows` -> `Built build\windows\x64\runner\Release\psc.exe`.
  - Domain verification applied the W07 Prolonged Duration I -> Multishot I preview, applied a second edit (Swift Affliction I -> Magnified Area I) through `PlannerCommand`, and undid both in order; the imported reference and original working XML were restored. A repeated/stale reviewed revision and a changed-scenario calculation input were rejected with `StalePlannerCommandException`, leaving history and working state unchanged. The widget test drove Apply and Undo controls through the first screen.
- Fixes and reasons: None. Undo history is in-memory and scoped to the working plan; redo, dirty-state source switching, and other edit types remain later packets.

### 2026-12-30 follow-up. P01 lead engineer review

- Reviewed `f9bf552`. Formatting, Flutter analysis, all 77 tests with the pinned PoB2 fixtures enabled, and the Windows release build passed on rerun.
- P01 needs two corrections before P02. The shared command accepted a substituted candidate that had never been evaluated, and a genuine preview applied across separate imports with identical calculator inputs. The [P01 review](docs/implementation/P01-apply-undo.md#lead-engineer-review) records the probes and required regressions.

### 2026-12-30 follow-up - P01 review corrections

- Date and status: 2026-12-30, ready for review
- Intended work: Bind apply to the evaluated candidate and calculation context, validate candidate state before inserting history, and bind confirmation to the originating plan instance so source changes or reopen invalidate outstanding reviews even with identical XML and revision IDs. Add regressions for a substituted same-ID candidate and two independent imports, keeping the existing first-screen apply/undo and two-edit undo checks.
- Actual work:
  - `app/lib/src/planner/planner_state.dart`: added an in-memory `instanceToken` preserved by `withWorkingRevision` and fresh for new imports/reopens/state instances.
  - `app/lib/src/planner/support_replacement_preview.dart`: retained `candidateRequest` and `planInstanceToken` in previews.
  - `app/lib/src/planner/planner_commands.dart`: bound `PlannerCommand` to the reviewed candidate request and plan instance token; validated candidate revision input against the reviewed candidate request and calculation context, re-imported candidate XML, and checked selected group/active skill/supports match before adding history. Missing bindings, substituted candidates, malformed XML/empty snapshots, and cross-plan previews are rejected without changing working revision, reference, or history.
  - `app/test/planner/planner_apply_undo_test.dart`: added regressions for a substituted candidate with the same ID (genuine and forged candidate requests) and a genuine plan-A preview applied to an independent plan-B import with identical XML and revision IDs; updated the scenario-staleness probe to keep the same plan token.
  - Updated `docs/implementation/P01-apply-undo.md` with the review correction record.
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Focused P01 tests -> 8 passed, including the two new correction regressions; existing two-edit reverse-order undo and first-screen apply/undo tests still pass.
  - Full `flutter test` without runtime env -> 69 passed, 10 skipped. Full `flutter test` with pinned runtime env vars -> 79 passed.
  - `flutter build windows` -> `Built build\windows\x64\runner\Release\psc.exe`.
- Fixes and reasons: Fixed both lead-engineer findings: applied edits are now bound to the evaluated candidate and the originating plan instance, and candidate state is validated before history insertion. Rejection paths leave the working revision, reference, and history unchanged.

### 2026-12-30 follow-up. P01 correction review

- Reviewed `092ddbe`. The cross-plan correction passed. Formatting, Flutter analysis, all 79 tests with the pinned PoB2 fixtures enabled, and the Windows release build passed on rerun.
- Two additional probes reproduced an unevaluated valid candidate passing apply and a valid preview for a skill group other than the XML default failing apply. P01 remains in review until both are addressed. See the [P01 follow-up review](docs/implementation/P01-apply-undo.md#follow-up-review-of-092ddbe).

### 2026-12-30 follow-up - P01 second review corrections

- Date and status: 2026-12-30, ready for review
- Intended work: Require shared apply to consume a preview created by the successful calculator evaluation path rather than caller-supplied candidate/request fields, and validate the planner-selected skill group directly in parsed candidate input instead of relying on the importer's default XML group selection. Add regressions for a valid substituted candidate with a matching request and for applying/undoing a preview on a non-default group, while keeping existing apply/undo and cross-plan checks.
- Actual work:
  - `app/lib/src/planner/support_replacement_preview.dart`: added verified-review state. Only the private `_reviewed` constructor used by `PlannerPreviewService` after reply validation sets `isVerifiedReview` true; an arbitrary public preview instance is unverified.
  - `app/lib/src/planner/planner_commands.dart`: `PlannerCommand` now consumes a `SupportReplacementPreview` review plus the caller-provided label, exposing candidate, both requests, and plan token from the review. Apply rejects unverified reviews with `PlannerCommandValidationException` before history insertion; candidate validation locates the planner-selected group in the parsed candidate snapshot/input and checks its index, active skill, and supports instead of comparing to the importer's default `mainSocketGroup`.
  - `app/test/planner/planner_apply_undo_test.dart`: replaced the direct-command substitution probe with a regression that builds a valid level-80 substituted candidate, reimports a consistent snapshot, constructs a matching calculator request, and confirms the unverified review is rejected with working revision, reference, and history preserved. Added a regression previewing, applying, and undoing a support replacement for selected group 1 while the XML default group is 3. Retained existing cross-plan, scenario-stale, two-edit reverse-order undo, workflow, and first-screen tests.
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Focused P01 tests -> 9 passed.
  - Full `flutter test` without runtime env -> 70 passed, 10 skipped. Full `flutter test` with pinned runtime env vars -> 80 passed.
  - `flutter build windows` -> `Built build\windows\x64\runner\Release\psc.exe`.
- Fixes and reasons: Fixed both second-review findings: reviews are now only usable after preview creation validates calculator replies, and candidate state validation checks the active planner-selected group directly in parsed XML. Existing first-screen apply/undo and two-edit reverse-order undo flows remain intact.

### 2026-12-30 follow-up. P01 lead engineer sign-off

- P01 passed review on `b9df717`. The substituted-candidate rejection and non-default skill group apply and undo regressions both passed.
- Formatting, Flutter analysis, nine focused tests, all 80 tests with the pinned PoB2 fixtures enabled, and the Windows release build passed on rerun. A separate workflow check previewed, applied, and undid the pinned Essence Drain swap with the PoB2 calculator.
- [P02](docs/implementation/02-planner.md#p02-add-source-switching-with-dirty-state-protection) is ready for the owner's approval. See the [P01 sign-off](docs/implementation/P01-apply-undo.md#lead-engineer-sign-off).

## P02 - Add source switching with dirty-state protection

- Date and status: 2026-12-30, ready for review
- Intended work: Add source selection for the working plan, enable only implemented import routes with explanations for unavailable choices, and route source switches through Save, Discard, or Cancel when the active plan has unsaved edits. Verify clean and dirty switches through the UI, preservation on Cancel/failed save/failed import, and reopenable prior plans after successful save and switch.
- Actual work:
  - `app/lib/src/planner/mvp_workflow.dart`: added `PlannerSourceOption` (`characterSnapshot` enabled; `newPassiveTree` deferred to P09; `guideFile` deferred to P05) with labels/unavailable reasons, `cleanWorkingRevisionId`/`hasUnsavedEdits`, `pendingSourceSwitch`, `requestSourceSwitch`, `cancelPendingSourceSwitch`, `discardAndSwitchSource`, `saveAndSwitchSource`, and `sourceUnavailable` errors. Clean switches proceed directly; dirty switches wait for Save/Discard/Cancel. Discard does not drop the active plan until a replacement import succeeds; failed save/import and cancelled pickers preserve source, working revision, history, and edits. Save before switch updates the current save under its stable ID/name when the name matches, otherwise creates a new named save.
  - `app/lib/src/save/planner_save_repository.dart`: added `updateExisting` using the atomic write path so updating a current named save preserves the last readable save on failure.
  - `app/lib/src/ui/psc_mvp_screen.dart`: added the `Plan source` panel with source selector, disabled unavailable options with explicit reasons, clean/dirty indicator, and the `Unsaved changes` prompt with Save, Discard, Cancel and a prefilled plan-name field; added the `source-error` banner.
  - Updated `app/README.md` and added `docs/implementation/P02-source-switching.md`.
  - Added tests `app/test/planner/mvp_source_switch_test.dart` (8 workflow cases) and `app/test/mvp_source_switch_screen_test.dart` (6 widget cases).
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Focused P02 tests (workflow + widget) -> 14 passed: clean/dirty switches, unavailable source explanations, Cancel preservation, Discard failed/successful import, failed save (write failure and empty name) preservation, successful save/update with reopenable prior plan, successful update before failed import, and UI clean/dirty flows.
  - Full `flutter test` without runtime env -> 84 passed, 10 skipped. Full `flutter test` with pinned runtime env vars -> 94 passed.
  - `flutter build windows` -> `Built build\windows\x64\runner\Release\psc.exe`.
- Fixes and reasons: None. Guide/new-plan routes remain disabled with explanations until P05/P09; dirty state tracks working revisions relative to the last imported/saved clean revision and does not include uncommitted preview selections.

### 2026-12-30 follow-up. P02 lead engineer review

- Reviewed `8b17b01`. Formatting, Flutter analysis, all 14 focused tests, all 94 tests with the pinned PoB2 fixtures enabled, and the Windows release build passed on rerun.
- P02 needs two corrections before P03. Reopen bypasses the dirty-state prompt, and an interrupted save update leaves the last readable version unavailable to the repository. See the [P02 review](docs/implementation/P02-source-switching.md#lead-engineer-review) for reproductions and required regressions.

### 2026-12-30 follow-up - P02 review corrections

- Date and status: 2026-12-30, ready for review
- Intended work: Route Reopen on a dirty plan through the same Save/Discard/Cancel decision (including reopening the current save), preserving active state on Cancel or failed reopen and leaving edited work reopenable when Save precedes switching. Replace the backup-rename save commit with a replacement that keeps the previous JSON in place until the new save commits, recover readable backups if present, and add replacement-boundary and dirty-Reopen regressions.
- Actual work:
  - `app/lib/src/planner/mvp_workflow.dart`: added `pendingReopenSaveId`/`hasPendingPlanChange`; `openSavedPlan` now prompts when the active plan is dirty; Save/Discard/Cancel logic handles both source switches and reopens; failed save/reopen preserves active plan, history, and edits; Save updates the current save when the name matches or creates a new save, then reopens the target.
  - `app/lib/src/save/planner_save_repository.dart`: `writePlannerSaveFileAtomically` now writes a flushed temp file and atomically renames it over the target (keeping the old target in place until commit), with an injectable `replaceFile` boundary hook and temp cleanup; removed the old backup-rename/delete behavior. `listSaves`/`open` recover readable `.json.bak-*` backups when the main save is missing or corrupt.
  - `app/lib/src/ui/psc_mvp_screen.dart`: pending prompt handles reopen targets by name with the same Save/Discard/Cancel controls; save-name controller resets on active plan instance change and prefills current save names.
  - Added regressions in `app/test/save/planner_save_repository_test.dart`, `app/test/planner/mvp_source_switch_test.dart`, and `app/test/mvp_source_switch_screen_test.dart`; updated `docs/implementation/P02-source-switching.md`.
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Focused P02/repository tests -> 27 passed, including replacement-boundary failure, backup recovery, dirty current-save reopen Cancel/Save, dirty reopen Save creating reopenable edits, failed dirty reopen preservation, and widget Reopen prompt/failed-reopen regressions.
  - Full `flutter test` without runtime env -> 91 passed, 10 skipped. Full `flutter test` with pinned runtime env vars -> 101 passed.
  - `flutter build windows` -> `Built build\windows\x64\runner\Release\psc.exe`.
- Fixes and reasons: Fixed both review findings: Reopen now uses the dirty-state decision path, and save updates commit via atomic replacement with old-target retention plus backup recovery.

### 2026-12-30 follow-up - P02 verification and review-record cleanup

- Date and status: 2026-12-30, ready for review
- Intended work: Recheck the P02 review corrections against the current implementation, remove the duplicated review section from the P02 record, and add any missing edge coverage for dirty Reopen current-save and Discard success.
- Actual work:
  - Verified the two review corrections are present in `64d15d6`: dirty Reopen uses the Save/Discard/Cancel prompt including the current save, and save updates use atomic over-target replacement with backup recovery and replacement-boundary failure handling.
  - Removed the accidental duplicate `Lead engineer review` section from `docs/implementation/P02-source-switching.md`.
  - Added workflow coverage for dirty Reopen Discard loading the saved plan and widget coverage for dirty Reopen of the current save with Save updating and reopening it.
  - Updated the P02 verification counts.
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Focused P02/repository tests -> 29 passed.
  - Full `flutter test` without runtime env -> 93 passed, 10 skipped. Full `flutter test` with pinned runtime env vars -> 103 passed.
  - Windows release build already succeeded on the same library code (`Built build\windows\x64\runner\Release\psc.exe`).
- Fixes and reasons: No product code changes were needed; cleaned the duplicated review record and added the extra Reopen edge regressions. No new correction details were present beyond the two previously addressed findings.

### 2026-12-30 follow-up. P02 lead engineer sign-off

- P02 passed review on `d6ee6fa`. The dirty Reopen and interrupted-save regressions passed. A separate Windows check forced a real replacement failure and verified that the previous contents survived and that a retry succeeded.
- Formatting, Flutter analysis, all 29 focused tests, all 103 tests with the pinned PoB2 fixtures enabled, and the Windows release build passed on rerun.
- [P03](docs/implementation/02-planner.md#p03-add-pob2-share-code-import) is ready for the owner's approval. See the [P02 sign-off](docs/implementation/P02-source-switching.md#lead-engineer-sign-off).

## P03 - Add PoB2 share-code import

- Date and status: 2026-12-30, ready for review
- Intended work: Add PoB2 share-code entry to the character snapshot route, decode verified codes through the existing XML importer, report invalid/unsupported/oversized input without replacing the active plan, and verify equivalent XML/share-code snapshots and baseline calculations.
- Actual work:
  - `app/lib/src/planner/pob2_share_code.dart`: fixed the gzip decoder compile error (`gzip.decoder`) and retained zlib/gzip decoding, URL-safe/standard Base64 normalization, malformed/unsupported input checks, 512 KiB input limit, and 4 MiB decoded-output limit.
  - `app/lib/src/planner/mvp_workflow.dart`: added `importShareCode`, `pendingShareCode`, dirty-state Save/Discard/Cancel routing for share-code imports, XML importer handoff, and active-plan preservation on failure; exported the decoder from `app/lib/planner.dart`.
  - `app/lib/src/ui/psc_mvp_screen.dart`: added the `PoB2 share code` input panel and pending prompt description; updated source label and entry guidance.
  - Added `app/test/fixtures/pob2_workflow_fixture.sharecode` matching the existing workflow XML fixture.
  - Added tests `app/test/planner/pob2_share_code_test.dart` (4 decoder cases), `app/test/planner/mvp_share_code_test.dart` (4 workflow cases), and `app/test/mvp_share_code_screen_test.dart` (3 widget cases); updated the P02 source-selector label test.
  - Added `docs/implementation/P03-share-code-import.md` and updated `app/README.md`.
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Focused share-code and source tests -> 20 passed.
  - Full `flutter test` without runtime env -> 104 passed, 10 skipped.
  - Equivalent XML/share-code tests compare the full snapshot description, reference XML, baseline/candidate calculator requests, and stub baseline/candidate replies; invalid/oversized preservation and dirty Cancel/Discard are covered.
- Fixes and reasons: Fixed the draft `GZipDecoder` compile error by using `dart:io`'s `gzip.decoder`; the draft otherwise compiled after wiring. Matching share-code fixture derived from the existing synthetic workflow XML fixture because no personal/real share code was present in the workspace.

### 2026-12-30 follow-up. P03 lead engineer review

- Reviewed `74a1d7e`. Formatting, Flutter analysis, all 11 focused share-code tests, all 114 tests with the pinned PoB2 fixtures enabled, and the Windows release build passed on rerun. The pinned W02 XML and its share-code encoding produced the same baseline on PoB2 0.28.1.
- P03 needs two corrections before P04. A truncated compressed code replaced the active plan, and an invalid retry left an earlier valid code queued behind the dirty-state prompt. See the [P03 review](docs/implementation/P03-share-code-import.md#lead-engineer-review) for reproductions and required regressions.

### 2026-12-30 follow-up - P03 review corrections

- Date and status: 2026-12-30, ready for review
- Intended work: Reject incomplete compressed streams before XML import, enforce standard Base64 padding, and ensure a failed share-code retry cannot leave an earlier queued code active behind the dirty-state prompt.
- Actual work:
  - `app/lib/src/planner/pob2_share_code.dart`: validate zlib completion with header/Adler-32 trailer checks and gzip completion with CRC-32/ISIZE trailer checks; reject invalid or arbitrary trailing Base64 padding.
  - `app/lib/src/planner/mvp_workflow.dart`: clear pending source/reopen/share-code targets on failed share-code validation.
  - Added decoder regressions for truncated zlib/gzip streams and padding; workflow regression for truncated trailer preserving plan/preview/history and retry clearing; widget regression for invalid retry invalidating the earlier queued code while preserving plan/history.
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Focused share-code tests -> 16 passed.
  - Full `flutter test` without runtime env -> 109 passed, 10 skipped.
- Fixes and reasons: Fixed both review findings: complete compressed-stream validation with checksum/length checks and pending-target invalidation on failed retries.

### 2026-12-30 follow-up. P03 correction review

- Reviewed `df06a2b`. The invalid retry and original truncated-trailer regressions passed. Formatting, Flutter analysis, all 16 focused tests, all 119 tests with the pinned PoB2 fixtures enabled, and the Windows release build passed on rerun.
- One correction remains before P04. A share code with a duplicate zlib trailer still replaces the active plan. See the [P03 follow-up review](docs/implementation/P03-share-code-import.md#follow-up-review-of-df06a2b) for the reproduction and required regression.

### 2026-12-30 follow-up - P03 complete stream boundary correction

- Date and status: 2026-12-30, ready for review
- Intended work: Reject any zlib/gzip payload with bytes beyond the first complete compressed stream, including a duplicated trailer, while keeping the decoded-output limit and preserving the active plan.
- Actual work:
  - `app/lib/src/planner/pob2_share_code.dart`: stream validation now scans trailer candidates, re-decodes each candidate with the bounded decoder, requires the earliest valid stream boundary to consume the entire supplied payload, and rejects duplicated or trailing bytes.
  - Added decoder regressions for duplicated zlib/gzip trailers and a workflow regression confirming a duplicated zlib trailer preserves the active plan, preview, and history.
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Focused share-code tests -> 18 passed.
  - Full `flutter test` without runtime env -> 111 passed, 10 skipped.
- Fixes and reasons: Fixed the remaining review finding by validating stream completion against the consumed input boundary rather than the payload's final bytes.

### 2026-12-30 follow-up. P03 lead engineer sign-off

- P03 passed review on `4d55a97`. The duplicate-trailer, truncated-stream, and invalid-retry regressions passed. A real PoB2 0.28.1 rerun confirmed the matching baseline from both the W02 XML and its share code.
- Formatting, Flutter analysis, all 18 focused tests, all 121 tests with the pinned runtime enabled, and the Windows release build passed.
- [P04](docs/implementation/02-planner.md#p04-show-character-gear-and-skill-groups) is ready for the owner's approval. See the [P03 sign-off](docs/implementation/P03-share-code-import.md#lead-engineer-sign-off).

## P04 - Show character gear and skill groups

- Date and status: 2026-12-30, ready for review
- Intended work: Display imported and working gear slots, item stats, active skill groups, and their supports; distinguish empty slots from unavailable data; let the player select the comparison skill group and verify the selected group reaches W07 preview requests.
- Actual work:
  - `app/lib/src/planner/mvp_workflow.dart`: added `selectSkillGroup` to update the plan selection, rebuild support choices for that group, and clear stale previews; partial imports with an unavailable requested group now fall back to the first imported group.
  - `app/lib/src/ui/psc_mvp_screen.dart`: added the `Character gear and skill groups` panel with Working plan/Imported reference views, coverage labels, expandable item stats, empty/unavailable slot distinctions, active skill group cards with supports, and per-group comparison selection.
  - `app/README.md` updated; added `docs/implementation/P04-character-gear-skill-groups.md`.
  - Added tests `app/test/planner/mvp_skill_group_selection_test.dart` and `app/test/mvp_character_inspection_screen_test.dart`.
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Focused P04 tests -> 5 passed.
  - Full `flutter test` without runtime env -> 116 passed, 10 skipped.
- Fixes and reasons: Wrapped expandable item tiles in their own Material to avoid hidden ListTile ink assertion; partial fixture fallback lets partial data be inspected while preserving partial coverage.

### 2026-12-30 follow-up. P04 lead engineer review

- Reviewed `ce9e6c7` with the Windows workspace at `9eece7e`. Formatting, analysis, all five focused tests, all 127 tests with pinned PoB2, and the Windows release build passed. A real support preview used the newly selected group 2 for both evaluations.
- P04 needs three corrections before P05. Reopen discards selection-only changes without prompting, imports with usable gear and unavailable skills fail, and a slot with a missing item ID looks empty. See the [P04 review](docs/implementation/P04-character-gear-skill-groups.md#lead-engineer-review) for reproductions and required regressions.

### 2026-12-30 follow-up - P04 review corrections

- Date and status: 2026-12-30, ready for review
- Intended work: Treat selected skill group changes as unsaved state for Reopen/source-switch prompts, open partial snapshots with no usable skill group while disabling comparisons, and distinguish unknown slot content from explicit empty slots through import, UI, save, and reopen.
- Actual work:
  - `app/lib/src/planner/mvp_workflow.dart`: added `cleanSelectedSkillGroupId` so `hasUnsavedEdits` includes selection changes; partial imports select no comparison skill when no groups exist.
  - `app/lib/src/planner/planner_state.dart`, `planner_commands.dart`, `support_replacement_preview.dart`, and `app/lib/src/ui/psc_mvp_screen.dart`: made selected skill optional, guarded comparison/presentation paths, and showed no-comparison-skill state with comparisons disabled.
  - `app/lib/src/save/planner_save_codec.dart`: persisted optional skill selection and slot `itemUnavailable`, while decoding older saves without the optional slot field.
  - `app/lib/src/planner/pob2_xml_importer.dart`: explicit `itemId="0"` stays known-empty; missing/unresolved slot content is unavailable with partial gear coverage.
  - Added fixtures and importer/workflow/widget/save regressions for absent and known-empty skills, unknown vs empty slots, and selection-only Reopen/source-switch prompting.
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Focused P04/save/importer tests -> 27 passed.
  - Full `flutter test` without runtime env -> 126 passed, 10 skipped.
- Fixes and reasons: All three review findings fixed; optional selection and slot state are persisted with backward-compatible save decoding.

### 2026-12-30 follow-up. P04 lead engineer re-review

- Reviewed `ba4ed50`. Formatting, Flutter analysis, all 136 tests with the pinned PoB2 0.28.1 runtime, and the Windows release build passed.
- P04 needs two follow-up corrections before sign-off. An equipped item record with no readable contents leaves gear coverage marked available, and a save with a missing selection field silently opens with comparisons disabled. See the [follow-up review](docs/implementation/P04-character-gear-skill-groups.md#follow-up-lead-engineer-review) for the reproductions.

### 2026-12-30 follow-up - P04 re-review corrections

- Date and status: 2026-12-30, ready for review
- Intended work: Mark empty item records unavailable with partial gear coverage, and require the selected skill group key on save decode while allowing explicit null.
- Actual work:
  - `app/lib/src/planner/pob2_xml_importer.dart`: item records with no readable contents now mark the slot unavailable, clear item details, and make gear coverage partial.
  - `app/lib/src/save/planner_save_codec.dart`: `state.selectedSkillGroupId` must be present on decode and may be null; missing keys throw a format error.
  - Added `app/test/fixtures/pob2_import_empty_item_fixture.xml`, importer and save/reopen regressions for empty item records, and save codec tests for missing-key rejection and explicit-null selection.
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Focused importer/save tests -> 19 passed.
  - Full `flutter test` without runtime env -> 128 passed, 10 skipped.
- Fixes and reasons: Fixed both re-review findings: unreadable equipped item records are unavailable/partial, and save selection keys are required with explicit null support.

### 2026-12-30 follow-up. P04 lead engineer sign-off

- P04 passed review on `63a1491`. Both follow-up regressions passed. Formatting, Flutter analysis, all 138 tests with pinned PoB2 0.28.1, and the Windows release build passed.
- [P05](docs/implementation/02-planner.md#p05-parse-guide-files) is ready for the owner's approval. See the [P04 sign-off](docs/implementation/P04-character-gear-skill-groups.md#lead-engineer-sign-off).

## P05 - Parse guide files

- Date and status: 2026-12-30, ready for review
- Intended work: Parse GGG Build Planner `.build` JSON into a shared normalized recommendation model for Mobalytics and Maxroll exports, preserving provenance, variant/name, level ranges, skills/supports, passives, and advisory gear hints while distinguishing missing and empty sections.
- Actual work:
  - Added `app/lib/src/guide/guide_build_parser.dart` and exported it from `app/lib/guide.dart`: v1 JSON parsing with strict field validation, provider detection from `link`, optional `version` handling, scalar and array level intervals, string/object passives/skills/supports, advisory `GuideGearHint` entries, section coverage status, and README/size/UTF-8 errors.
  - Added public GGG, Maxroll leveling/endgame, and Mobalytics leveling/endgame fixtures under `app/test/fixtures/guides/` with attribution notes.
  - Added `app/test/guide/guide_build_parser_test.dart` covering both providers' leveling and endgame artifacts, official string-entry sample, scalar intervals, provider/variant fields, missing vs empty sections, malformed inputs, unsupported versions, and file boundaries.
  - Added `docs/implementation/P05-parse-guide-files.md` with observed per-provider section coverage and gaps.
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Focused guide parser tests -> 10 passed.
  - Full `flutter test` without runtime env -> 138 passed, 10 skipped.
- Fixes and reasons: Read guide files as bytes and decode UTF-8 explicitly so invalid UTF-8 reports a format error rather than a read error. Public Mobalytics artifacts available are 0.5 exports; all provider files used the shared GGG schema.

### P05 lead engineer review

- Reviewed `140a301`. Formatting, Flutter analysis, all 10 focused guide parser tests, and all 148 tests with pinned PoB2 0.28.1 passed.
- P05 needs three corrections before sign-off. Verify a genuine Mobalytics campaign export, reject lookalike provider domains, and distinguish omitted per-skill support guidance from an explicit empty list. See the [P05 lead engineer review](docs/implementation/P05-parse-guide-files.md#lead-engineer-review).

### 2026-12-30 follow-up - P05 review corrections

- Date and status: 2026-12-30, ready for review
- Intended work: Verify a genuine Mobalytics campaign export, make provider domain matching exact/subdomain-only, and preserve per-skill support-guidance status for omitted, empty, and populated cases.
- Actual work:
  - Added `app/test/fixtures/guides/mobalytics_campaign.build` (Act 1 `1.0` campaign export), renamed the prior fixture to `mobalytics_basic_setup.build`, and updated fixture attribution and coverage records.
  - `app/lib/src/guide/guide_build_parser.dart`: exact/dot-delimited provider host matching in `_providerFromLink`; added `GuideSkill.supportSkillsStatus` and parser handling for omitted vs explicit empty vs populated support lists.
  - Added focused tests for the campaign artifact, valid/lookalike provider hosts, and support-guidance states; updated coverage table.
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Focused guide parser tests -> 13 passed.
  - Full `flutter test` without runtime env -> 141 passed, 10 skipped.
- Fixes and reasons: Fixed all three review findings; campaign fixture exported from Mobalytics Build Planner API and given the guide link as the website does.

### P05 lead engineer sign-off

- P05 passed review on `3797f82`. The campaign fixture, provider hostname checks, and per-skill support-guidance regressions passed. Formatting, Flutter analysis, all 13 focused tests, and all 151 tests with pinned PoB2 0.28.1 passed.
- [P05B](docs/implementation/02-planner.md#p05b-open-guide-recommendations-in-the-app) is ready for the owner's approval. See the [P05 sign-off](docs/implementation/P05-parse-guide-files.md#lead-engineer-sign-off).

## P05B - Open guide recommendations in the app

- Date and status: 2026-12-30, ready for review
- Intended work: Connect source selection and guide file picking to the guide parser, display provenance, variant/level context, skills/supports, gear hints, and passive guidance with explicit missing/empty states, and preserve existing dirty-state switching behavior.
- Actual work:
  - `app/lib/src/planner/mvp_workflow.dart`: enabled guide source, added `pickGuideFile` and guide recommendation/path state, imported guide files through `GuideBuildParser`, and preserved active source on cancelled/failed import.
  - `app/lib/src/platform/file_selector_pob2_file_picker.dart`: added `.build` picker.
  - `app/lib/src/ui/psc_mvp_screen.dart`: added guide source/recommendation panels for provider provenance, variant/name, level context, coverage, skills/supports status, passive guidance, and advisory gear hints; updated header/status/empty state.
  - Added partial guide fixture, P05B workflow/widget tests, README note, and implementation record; updated P02 source option tests for enabled guide route.
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Focused P05B tests -> 6 passed; P05B plus source regressions -> 27 passed.
  - Full `flutter test` without runtime env -> 147 passed, 10 skipped.
- Fixes and reasons: No corrections required during implementation; guide candidates cannot be routed to comparison until P06 adds gear comparison.

### P05B lead engineer review

- Reviewed `6fcd3f8`. Formatting, Flutter analysis, all 157 tests with pinned PoB2 0.28.1, and the Windows release build passed. A temporary widget probe verified distinct malformed and unsupported-version errors and preservation of the active guide.
- P05B needs corrections before sign-off. Make skill, support, and advisory guidance readable, avoid a contradictory missing-variant label, and correct the guide import banner. Add permanent widget coverage for malformed contents and unsupported versions. See the [P05B lead engineer review](docs/implementation/P05B-open-guide-recommendations.md#lead-engineer-review).

### 2026-12-30 follow-up - P05B review corrections

- Date and status: 2026-12-30, ready for review
- Intended work: Render verified gem/support display names and readable Build Planner guidance text, fix missing-variant display when name carries variant context, use source-neutral guide busy copy, and add malformed/unsupported widget regressions.
- Actual work:
  - Added `app/lib/src/guide/guide_gem_names.dart` generated from pinned PoB2 0.28.1 `Data/Gems.lua` and `app/lib/src/guide/guide_markup.dart`; exported both from `app/lib/guide.dart`.
  - Updated `app/lib/src/ui/psc_mvp_screen.dart` to display verified names with raw-ID fallback, render markup plain text, show explicit variant or suppress the missing duplicate row, and use `Importing source...`.
  - Added explicit-variant/malformed/unsupported fixtures, pending-picker and error-path widget tests, and presentation helper tests.
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Focused P05B/presentation tests -> 18 passed.
  - Full `flutter test` without runtime env -> 153 passed, 10 skipped.
- Fixes and reasons: Fixed all three review findings; source IDs and raw guidance remain in the normalized model while UI presentation is readable.

### P05B follow-up lead engineer review

- Reviewed `a7584a2`. Formatting, Flutter analysis, all 18 focused tests, all 163 tests with pinned PoB2 0.28.1, and the Windows release build passed.
- P05B needs one follow-up correction before sign-off. A literal less-than comparison can disappear when followed by a formatting tag. See the [P05B follow-up review](docs/implementation/P05B-open-guide-recommendations.md#follow-up-lead-engineer-review) for the reproduction and expected output. The review also records the gem-name table for the R01 distribution inventory.

### 2026-12-30 follow-up - P05B literal markup comparison correction

- Date and status: 2026-12-30, ready for review
- Intended work: Preserve literal angle-bracket comparisons in guide markup rendering and record the compiled gem-name table in the R01 distribution inventory notes.
- Actual work:
  - `app/lib/src/guide/guide_markup.dart`: recognize only supported Build Planner tags at the current position before consuming markup; keep literal comparisons and unknown angle-bracket text intact.
  - Added regressions for literal `< 50%` before a later formatting tag and unknown angle-bracket text, while retaining nested/RGB cases.
  - Recorded the compiled gem-name table and its PoB2 0.28.1 `Data/Gems.lua` / Grinding Gear Games attribution in `docs/implementation/W02-pob2-headless.md` packaging questions for R01.
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Focused markup/guide tests -> 9 passed.
  - Full `flutter test` without runtime env -> 153 passed, 10 skipped.
- Fixes and reasons: Fixed the final P05B review correction and captured the R01 distribution inventory note.

### P05B second follow-up lead engineer review

- Reviewed `2d0ec3d`. The reported literal comparison is preserved. Formatting, Flutter analysis, all 9 focused tests, all 163 tests with pinned PoB2 0.28.1, and the Windows release build passed.
- One regression remains before sign-off. The markup allowlist omits GGG's documented `unique` color tag. See the [P05B second follow-up review](docs/implementation/P05B-open-guide-recommendations.md#second-follow-up-lead-engineer-review) for the reproduction and expected output.

### 2026-12-30 follow-up - P05B Unique markup tag correction

- Date and status: 2026-12-30, ready for review
- Intended work: Restore the documented `unique` Build Planner color tag while preserving literal comparisons.
- Actual work:
  - `app/lib/src/guide/guide_markup.dart`: added `unique` to the supported markup tag allowlist.
  - Added a regression asserting a literal comparison plus `<unique>{Kalandra's Touch}` renders with the tag stripped and comparison preserved.
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Focused presentation tests -> 2 passed.
  - Full `flutter test` without runtime env -> 153 passed, 10 skipped.
- Fixes and reasons: Fixed the final P05B follow-up review regression.

### P05B lead engineer sign-off

- P05B passed review on `31713c2`. The restored `unique` tag and the literal-comparison regression passed. Formatting, Flutter analysis, all 9 focused tests, all 163 tests with pinned PoB2 0.28.1, and the Windows release build passed.
- [P06](docs/implementation/02-planner.md#p06-compare-and-apply-a-gear-replacement) is ready for the owner's approval. See the [P05B sign-off](docs/implementation/P05B-open-guide-recommendations.md#lead-engineer-sign-off).

## P06 - Compare and apply a gear replacement

- Date and status: 2026-12-30, ready for review
- Intended work: Add concrete gear replacement selection, preview, apply, and undo through the shared planner pipeline; display deltas; explain illegal slot assignments; preserve the imported reference; and verify a real pinned PoB2 gear delta.
- Actual work:
  - Added `app/lib/src/planner/gear_replacement_preview.dart` and `planner_preview_contract.dart`; generalized `PlannerCommand` for shared support/gear verified reviews and added candidate slot snapshot validation.
  - Added gear slot/candidate selection, preview/discard/apply methods, and the `Gear replacement` UI panel with metric deltas, warnings, apply/discard, and explicit illegal-slot errors.
  - Added `pob2_gear_fixture.xml`, focused preview/workflow/widget tests, and opt-in real pinned PoB2 gear test.
  - Updated README and added `docs/implementation/P06-gear-replacement-comparison.md`.
- Outcome and verification:
  - `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
  - `flutter analyze` -> `No issues found!`.
  - Focused P06 tests -> 9 passed (4 preview, 2 workflow, 3 widget).
  - Real pinned PoB2 gear test -> passed with baseline `56.84375` DPS / `12` mana and candidate `100.98125` DPS / `18` mana (deltas `+44.1375` / `+6`).
  - Full `flutter test` without runtime env -> 162 passed, 11 skipped.
  - Full `flutter test` with pinned PoB2 0.28.1 -> 172 passed, 1 skipped (legacy-tree fixture env not set).
- Fixes and reasons: Preserved source-item child data (`ModRange`) through candidate XML copy and added trailing newline for copied item text; made candidate snapshot validation include slots; avoided duplicate busy text by labeling gear calculation `Calculating gear...`.
