# W10 - MVP verification record

Date: 2026-12-30

Status: W10 passed lead engineer review on 2026-12-30. Phase 1 is signed off.

## Pinned build and fixture

- App: `PoE Simple Command` `1.0.0+1`, Windows release exe `app/build/windows/x64/runner/Release/psc.exe`.
- Toolchain: Flutter `3.50.4` stable, Dart `3.14.4`.
- Engine: PoB2 `0.28.1` (`manifest.xml` version `0.28.1`), LuaJIT `2.1.1795877850`, game-data/tree version `1_0` (`GameVersions.lua`).
- Fixture: `C:\Users\Niicholai\develop\pob2\fixtures\PSC W02 Probe 1_0.xml`, SHA-256 `cc7c65321146f39b629be5ad98bc82de9004a77ed5ac574ccfd836978e1aa030` (same pinned fixture as W02/W07).
- Character/source: `PSC W02 Probe 1_0.xml`, PoB2 XML format `0_1`, complete coverage, `Level 20 Witch / Lich`.
- Selected skill: `Essence Drain` (skill group `3`), supports `Prolonged Duration I` and `Swift Affliction I`.
- Verified replacement: `Prolonged Duration I` -> `Multishot I` (`Metadata/Items/Gems/SupportGemPersistence` -> `Metadata/Items/Gems/SupportGemScattershot`).
- Scenario/context: enemy preset `Pinnacle`, area level `82`; engine `0.28.1`; game data `1_0`.

## Commands

From `app/`:

```powershell
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
$env:PSC_POB2_RUNTIME = "C:\Users\Niicholai\develop\pob2\v0.28.1"
$env:PSC_POB2_LUAJIT = "C:\Users\Niicholai\develop\luajit\src\luajit.exe"
$env:PSC_POB2_BUILD_XML = "C:\Users\Niicholai\develop\pob2\fixtures\PSC W02 Probe 1_0.xml"
$env:PSC_POB2_LEGACY_BUILD_XML = "C:\Users\Niicholai\develop\pob2\fixtures\PSC W02 Probe.xml"
flutter test
flutter build windows
```

From the repository root, launch the Windows release with a separate local save directory:

```powershell
$env:PSC_POB2_RUNTIME = "C:\Users\Niicholai\develop\pob2\v0.28.1"
$env:PSC_POB2_LUAJIT = "C:\Users\Niicholai\develop\luajit\src\luajit.exe"
$env:PSC_POB2_WRAPPER = "F:\AI-Projects\poe-s-c\scripts\pob2\evaluate.lua"
$env:PSC_SAVE_DIR = "C:\Users\Niicholai\develop\pob2\w10-smoke\saves"
.\app\build\windows\x64\runner\Release\psc.exe
```

The smoke run drove the real Windows app: **Open PoB2 file** -> native Windows picker -> pinned fixture; **Save plan**; **Preview replacement**; close; relaunch the release exe; **Reopen**; **Preview replacement** again. A malformed local XML (`C:\Users\Niicholai\develop\pob2\w10-smoke\malformed_w10.xml`) was selected through the real picker for the failure walkthrough.

## Automated verification

- `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
- `flutter analyze` -> `No issues found!`.
- Full `flutter test` without runtime environment -> 61 passed, 10 skipped (real-runtime tests gated by `PSC_POB2_*`).
- Full `flutter test` with pinned runtime environment -> 71 passed.
- `flutter build windows` -> `Built build\windows\x64\runner\Release\psc.exe`.

## End-to-end workflow and outputs

First run (real Windows release exe, real native picker and local calculator):

- Opened the pinned fixture from `C:\Users\Niicholai\develop\pob2\fixtures\PSC W02 Probe 1_0.xml`.
- Source panel showed `PSC W02 Probe 1_0.xml`, `PoB2 XML`, format `0_1`, complete coverage, `Level 20 Witch / Lich`, working/reference revisions, `Essence Drain (skill group 3)`, and supports `Prolonged Duration I, Swift Affliction I`.
- Saved as `W10 MVP Plan`; stable save ID `save-hpjzu2jz0x-03a11a136d5ce34b` in `save-hpjzu2jz0x-03a11a136d5ce34b.json` (`schemaVersion=1`, reference `reference-1`, working `working-1`, skill group `skill-group-3`, scenario `Pinnacle/82`, engine `0.28.1`, game data `1_0`).
- Preview before/after outputs:

| Metric | Baseline | Candidate | Delta | Unit |
|---|---|---|---|---|
| Hit DPS | `56.844` (`56.84375` internally) | `29.425` | `-27.419` (`-27.41875`) | DPS |
| Mana Cost | `12` | `10` | `-2` | Mana |

- Context displayed by the result panel: replacement `Prolonged Duration I -> Multishot I`, skill `Essence Drain`, scenario `Pinnacle, area level 82`, engine `0.28.1`, game data `1_0`, revisions `working-1 -> working-1-candidate-b2436eaa9377ab8b`.

PoB2 desktop comparison (pinned `0.28.1`, recorded in `docs/implementation/W07-support-replacement-preview.md` and local screenshots `C:\Users\Niicholai\develop\pob2\w07-desktop-before-review.jpg` / `w07-desktop-after-review.jpg`):

- Before: Hit DPS `56.8`, Mana Cost `12`.
- After: Hit DPS `29.4`, Mana Cost `10`.
- The PSC preview (`56.844` -> `29.425`, mana `12` -> `10`) matches the desktop comparison within documented display rounding; mana matches exactly.

Save/reopen result:

- Closed the app and launched a fresh `psc.exe` process with the same `PSC_SAVE_DIR`. The `Saved plans` panel listed `W10 MVP Plan` with the same stable ID `save-hpjzu2jz0x-03a11a136d5ce34b`.
- Clicked **Reopen**: restored source `PSC W02 Probe 1_0.xml`, complete coverage, `Level 20 Witch / Lich`, `Essence Drain (skill group 3)`, supports `Prolonged Duration I, Swift Affliction I`, scenario/engine/game-data context, and current save ID.
- Repeated **Preview replacement** after reopen: same baseline/candidate/delta values (`56.844 -> 29.425`, `-27.419` DPS; `12 -> 10`, `-2` Mana), same scenario `Pinnacle, area level 82`, and same candidate revision `working-1-candidate-b2436eaa9377ab8b`.

Observed single-preview latency:

- Observed approximately `4.43 s` on the first run and `4.35 s` after reopen. The local Windows script started timing at the preview click and polled for LuaJIT process exit. It observed two processes per preview, with at most one running at a time. The result panel was captured after polling finished.
- These timings estimate calculator completion on the Windows 11 development machine. Release performance thresholds across minimal and complex builds remain a later benchmark decision.

Import failure walkthrough:

- With the plan and preview active, clicked **Open PoB2 file** and selected `malformed_w10.xml` through the real picker.
- App showed an import failure banner: `Import failed` / `Malformed PoB2 XML: ">" expected`.
- The saved plan, current save ID, imported source, selected skill, supports, and existing preview result remained visible and unchanged. Clicking **Preview replacement** again after the failure reproduced the same measured values, confirming the plan remained usable.

## Local evidence

Screenshots and saved smoke file are kept outside version control under `C:\Users\Niicholai\develop\pob2\w10-smoke\`:

- `w10-01-initial.jpg`, `w10-02-imported.jpg`, `w10-03-saved.jpg`
- `w10-04-before-preview.jpg`, `w10-05-preview-first.jpg`
- `w10-06-top-before-failure.jpg`, `w10-07-import-failure.jpg`, `w10-08-plan-usable-after-failure.jpg`, `w10-09-preview-after-failure.jpg`
- `w10-10-relaunch-list.jpg`, `w10-11-reopened.jpg`, `w10-12-preview-reopened.jpg`
- `saves\save-hpjzu2jz0x-03a11a136d5ce34b.json`
- Desktop parity evidence: `C:\Users\Niicholai\develop\pob2\w07-desktop-before-review.jpg`, `w07-desktop-after-review.jpg`

## Phase 1 exit checklist

- [x] A real PoB2 file opens from Flutter through the real Windows picker.
- [x] A support preview matches the pinned PoB2 desktop app within documented rounding.
- [x] Save, close, reopen, and repeat the comparison with the same context reproduces the result.
- [x] Malformed import failure preserves the active plan and leaves it usable.
- [x] Flutter analysis, full tests, Windows build, and real manual workflow checked.
- [x] Lead engineer Phase 1 sign-off for W10 commit `07d7c17`.

## Lead engineer review

The pinned fixture hash, Windows captures, PoB2 desktop captures, and saved-plan metadata support the Phase 1 exit. PSC displayed `56.844` to `29.425` Hit DPS and `12` to `10` Mana Cost for the Essence Drain support swap. PoB2 desktop displayed `56.8` to `29.4` Hit DPS and the same Mana Cost. Reopening restored the selected skill and Pinnacle level 82 context, and the comparison reproduced both deltas and the candidate revision. The malformed-import captures show the active save and source retained and the preview available afterward.

Independent checks passed on `07d7c17`: formatting reported zero changes, Flutter analysis reported no issues, all 71 tests passed with the pinned and legacy PoB2 fixtures enabled, and the Windows release build succeeded.

The owner can authorize [P01, Add shared apply and undo](02-planner.md#p01-add-shared-apply-and-undo), as the next packet.
