# W04 - Local Windows calculator process round trip

Date: 2026-12-29

## Scope

This packet adds one local process adapter for the W03 single-evaluation contract and the minimal Lua wrapper that runs the pinned PoB2 runtime headlessly. Installer bundling, scenario modeling, and gem editing stay outside this packet.

## Files and interface

- `scripts/pob2/evaluate.lua`: Lua wrapper run by LuaJIT from the PoB2 runtime root.
  - Reads one W03 `CalculatorRequest` JSON object from stdin.
  - Validates the request fields, the runtime `manifest.xml` version against `engine.version`, and the runtime `latestTreeVersion` against `gameData.version`.
  - Redirects PoB2 console output to stderr before loading `HeadlessWrapper.lua`, so stdout contains only the structured reply.
  - Loads the build XML with `loadBuildFromXML`, then rejects a loaded tree version that differs from `gameData.version` and rejects a requested scenario that differs from the build's effective PoB2 enemy preset (`enemyIsBoss` from the active config input, using PoB2's default when absent) and `configTab.enemyLevel`.
  - Checks that the requested skill group exists, sets `mainSocketGroup`, and runs `build.calcsTab:BuildOutput()`.
  - Reports the effective PoB2 enemy preset and enemy level in the reply's scenario context. The active config set title stays a display label only and is not matched or reported as the enemy preset.
  - Maps the W02 metric pair:
    - `totalDps`: `measured` (`dps`) from a finite `TotalDPS`, otherwise `missingInput` (`dps`).
    - `manaCost`: `measured` (`mana`) only when `ManaHasCost` is true and `ManaCost` is finite; otherwise `missingInput` (`mana`).
  - Emits one reply JSON line on stdout and exits 0. Errors write diagnostics to stderr and exit 1.
- `app/lib/src/calculator/process_calculator_engine.dart`:
  - `ProcessCalculatorEngine` starts a fresh process per `evaluate` call using an executable path, argument array, working directory, and timeout.
  - `ProcessCalculatorEngine.pob2(...)` configures LuaJIT, the wrapper script, and the PoB2 runtime directory.
  - Sends UTF-8 request JSON on stdin, closes stdin, reads stdout and stderr separately, decodes and validates the reply through the W03 contract, and keeps process handles private to the call. Stdout decoding starts with an immediate error handler so invalid UTF-8 during a running process surfaces as `malformedReply` instead of an unhandled error.
  - On timeout it terminates the process tree (`taskkill /T /F` on Windows with a direct `process.kill()` fallback), waits for exit, and reports stderr diagnostics.
- `app/lib/calculator.dart` exports the adapter.
- `app/test/fixtures/process/calculator_process_fixture.ps1`: controlled process fixture for adapter tests.
- `app/test/calculator/calculator_process_test.dart`: controlled fixture tests.
- `app/test/calculator/calculator_process_real_test.dart`: opt-in real runtime tests, skipped unless `PSC_POB2_RUNTIME`, `PSC_POB2_LUAJIT`, and `PSC_POB2_BUILD_XML` are set; the legacy-tree rejection test additionally needs `PSC_POB2_LEGACY_BUILD_XML`.

## Failure categories

`CalculatorProcessException` carries a `CalculatorProcessFailure` value:

| Failure | Meaning |
|---|---|
| `executableUnavailable` | `Process.start` failed (for example, missing executable or working directory). |
| `timeout` | The process did not finish before the configured timeout and was terminated. |
| `processFailed` | The process exited with a non-zero exit code; stderr diagnostics are attached. |
| `malformedReply` | Stdout was not valid UTF-8 or did not decode as a W03 reply. |
| `incompatibleReply` | The reply decoded but did not match the request context. |

## Controlled process fixture verification

`app/test/calculator/calculator_process_test.dart` runs against the PowerShell fixture:

- valid reply: echoes the request context and returns `totalDps=56.84375`, `manaCost=12.0` while writing separate diagnostics to stderr;
- malformed reply: stdout `{not json` fails as `malformedReply` and preserves stderr diagnostics;
- invalid UTF-8 while running: the fixture writes invalid bytes to stdout, stays alive for 500 ms, and the caller receives `malformedReply` with the `FormatException` cause and stderr diagnostics;
- missing executable: fails as `executableUnavailable`;
- timeout: a 2-second timeout fails as `timeout`, returns promptly, and the fixture PID is no longer alive;
- non-zero exit: exit code 3 fails as `processFailed` with stderr diagnostics;
- mismatched context: fails as `incompatibleReply`.

## Real evaluation on Windows

Runtime and inputs:

- Runtime directory: `C:\Users\Niicholai\develop\pob2\v0.28.1` (PoB2 `0.28.1`, `manifest.xml` version `0.28.1`, `latestTreeVersion=1_0`; `HeadlessWrapper.lua` and `_SimpleGraphic.def.lua` as pinned in W02).
- LuaJIT: `C:\Users\Niicholai\develop\luajit\src\luajit.exe` (2.1.1795877850 x64 from W02).
- Wrapper: `F:\AI-Projects\poe-s-c\scripts\pob2\evaluate.lua`.
- Build fixture: `C:\Users\Niicholai\develop\pob2\fixtures\PSC W02 Probe 1_0.xml`, SHA-256 `cc7c65321146f39b629be5ad98bc82de9004a77ed5ac574ccfd836978e1aa030`.
- Legacy fixture for rejection check: `C:\Users\Niicholai\develop\pob2\fixtures\PSC W02 Probe.xml` (loads tree `0_3`).
- Request context: skill group `3` (`Essence Drain`), scenario `Pinnacle` / area level `82` (the pinned fixture's config title is `Default`, while its effective saved `enemyIsBoss` setting defaults to `Pinnacle`), engine `0.28.1`, game data `1_0`.

The wrapper was exercised directly with the request on stdin and emitted this reply on stdout (key order is dkjson's):

```json
{"buildRevision":"w02-probe-1_0","engine":{"version":"0.28.1"},"gameData":{"version":"1_0"},"metrics":{"manaCost":{"status":"measured","unit":"mana","value":12},"totalDps":{"status":"measured","unit":"dps","value":56.84375}},"protocolVersion":1,"requestId":"manual-test","scenario":{"areaLevel":82,"enemyPreset":"Pinnacle"},"skillGroup":{"index":3}}
```

Its diagnostics went only to stderr: 20 lines of PoB2 startup output (loading messages, missing-node warnings for the converted legacy tree, and load completion); stdout contained only the JSON reply.

The real adapter test was run from `app/`:

```powershell
$env:PSC_POB2_RUNTIME = 'C:\Users\Niicholai\develop\pob2\v0.28.1'
$env:PSC_POB2_LUAJIT = 'C:\Users\Niicholai\develop\luajit\src\luajit.exe'
$env:PSC_POB2_BUILD_XML = 'C:\Users\Niicholai\develop\pob2\fixtures\PSC W02 Probe 1_0.xml'
$env:PSC_POB2_LEGACY_BUILD_XML = 'C:\Users\Niicholai\develop\pob2\fixtures\PSC W02 Probe.xml'
flutter test test/calculator/calculator_process_real_test.dart
```

Results: `All tests passed!` (5 tests):

- Baseline: the adapter ran twice against the same request and compared the re-encoded replies; both matched and values match W02:

| Metric | W04 adapter reply | W02 baseline |
|---|---|---|
| `totalDps` | `56.84375` `measured` `dps` | `56.84375` |
| `manaCost` | `12`/`12.0` `measured` `mana` | `12` |

  The reply scenario is `Pinnacle` / `82`, matching the effective saved enemy preset rather than the `Default` config title.
- Scenario mismatch: requesting `Pinnacle` at area level `1` against the same loaded build fails as `processFailed` with `scenario mismatch` diagnostics; no measured reply is returned under that label.
- Boss preset versus title: two copies of the pinned XML with the same config title `Pinnacle` and explicit enemy level `82`, one with `enemyIsBoss` set to `None` and one set to `Pinnacle`, both requested as `Pinnacle` / `82`. Only the matching `Pinnacle` copy returns measured results; the `None` copy rejects the request with `scenario mismatch` and the diagnostics report `loaded preset "None"`. Requesting `None` / `82` against the `None` copy succeeds and reports `None`.
- Renamed config: renaming the matching saved configuration while keeping `enemyIsBoss` at `Pinnacle` keeps the reply scenario at `Pinnacle` / `82` with the same metric values; requesting the config title as the preset is rejected.
- Legacy tree: the `0_3` fixture fails as `processFailed` with `tree version mismatch` diagnostics; nothing is returned labeled `1_0`, and the input XML is left untouched.

## Notes and limits

- W04 does not apply scenario overrides. The request's `enemyPreset` and `areaLevel` must match the loaded build's effective PoB2 enemy setting (`enemyIsBoss` from the active config input, or PoB2's default when absent) and `configTab.enemyLevel` (`Pinnacle` / `82` for the pinned fixture); any other scenario is rejected rather than reported. The active config set title is only a display label and does not determine the reported preset. Applying named enemy presets and area-level changes belongs to the map-scenario work (P11).
- A build whose loaded active tree version differs from the requested `gameData.version` is rejected after load. W04 does not convert legacy trees; migration remains later work and the input XML is preserved untouched.
- Only the player `mainOutput` is mapped. Minion output (`mainEnv.minion.output`) is not part of this single metric pair; a minion selection follows the mapped player-output rules (`TotalDPS=0` is a measured zero, absent `ManaCost` is `missingInput`).
- Runtime discovery/packaging and installer bundling remain release-phase work (R01/R02). The adapter currently takes explicit local paths.
