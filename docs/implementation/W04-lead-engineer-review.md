# Lead engineer review of W00–W04

## Decision

W04 passed lead engineer review. W05 is ready for the owner's approval. The workspace has no Git history, so this review covers the current files and progress records.

## What passed

- W00 records the Flutter installation recheck and Windows toolchain readiness. The installed SDK and the local PoB2 runtime were available during review.
- W01 has the Windows scaffold, title test, native window title, and an existing release executable.
- The W02 comparison records PoB2 desktop showing 56.8 hit DPS and 12 mana cost for the selected fixture. Rerunning the W04 Lua bridge with PoB2 0.28.1, the 1.0 tree, and Essence Drain reproduced 56.84375 DPS and 12 mana on both matching requests.
- W03 separates measured values, missing inputs, and unsupported calculations in the contract. W04 preserves stderr diagnostics separately from the structured result.
- Formatting and Flutter analysis passed. All 17 tests passed with the real PoB2 test enabled. The Windows release build succeeded. The targeted probes below exposed cases outside the current suite.

## W04 correction

Use this as a follow-up to W04 in the same DeepSeek session. Keep the scope to truthful evaluation context and process error handling. Keep the current MVP metrics and postpone applying new map scenarios to P11.

1. **Report the scenario the calculator actually used.** Changing only the request from `Default / 82` to an arbitrary preset at area level 1 returned a successful reply labeled with the new scenario. The wrapper still evaluated the XML configuration. Validate the request against the effective configuration after loading, or reject scenario overrides outside W04's supported mode. Verify that the known fixture still succeeds and an unrecognized or mismatching scenario cannot return measured results under that label. Source is [the Lua reply context](../../scripts/pob2/evaluate.lua#L201).
2. **Check the loaded build's tree version.** The runtime's latest tree is `1_0`, but it also successfully loads XML that still uses `0_3`. With the legacy fixture, the loaded tree was `0_3`, the returned DPS was 55.50625, and the response identified the data as `1_0`. For the W04 pinned-tree path, reject the unsupported mismatch after load. Keep the input intact for the later migration workflow. Verify that matching data still succeeds and that a legacy fixture cannot return a result labeled with the current tree version. Source is [the runtime version check](../../scripts/pob2/evaluate.lua#L153).
3. **Catch process output decoding errors as they occur.** A local test process wrote an invalid UTF-8 byte and stayed alive for half a second. The Dart test program exited with an unhandled `FormatException` instead of receiving `CalculatorProcessFailure.malformedReply`. The stdout future can fail before the adapter attaches its later handler. Attach the handler when starting the read and add a controlled fixture that emits invalid UTF-8 while the process is still running. Verify that the caller receives a typed failure and that existing timeout and cleanup checks still pass. Source is [the stdout handling](../../app/lib/src/calculator/process_calculator_engine.dart#L131).

Run the controlled adapter tests and the real pinned-runtime test. Record the results in the W04 entry in `PROGRESS.md`, send the owner the **Lead engineer review due** alert, and wait for approval before W05.

## Follow-up review

Formatting and Flutter analysis passed. All 20 tests passed with the pinned and legacy PoB2 fixtures enabled. The original mismatch probe now rejects a different requested scenario, a loaded `0_3` tree is rejected, and malformed UTF-8 returns a typed error. The pinned baseline still returns 56.84375 DPS and 12 mana.

**Remaining correction for W04** The [scenario check](../../scripts/pob2/evaluate.lua#L195) treats the user-editable configuration title as the enemy preset. I gave two copies of the pinned XML the same title, `Pinnacle`, and explicit enemy level 82. One copy set PoB2's `enemyIsBoss` to `None` and the other set it to `Pinnacle`. A request for `Pinnacle / 82` succeeded for both. The first reply labeled a build evaluated with no boss as `Pinnacle`.

Use the effective PoB2 enemy setting and its default when matching and reporting the preset. Preserve the configuration title as a display label if needed. Keep this as validation of the saved configuration and leave scenario overrides to P11.

**Verify** Hold the configuration title and area level constant and test the two different boss settings. A request for `Pinnacle / 82` should succeed only when PoB2 evaluated the matching preset. Rename the matching saved configuration and verify the effective preset stays the same. Keep the baseline values, old-tree rejection, and malformed-output regression checks passing. Update the W04 progress entry and alert the owner for review before W05.

## Final verification

The bridge now matches and reports PoB2's effective enemy preset. The real-runtime tests verified that two configurations titled `Pinnacle` at level 82 return different preset outcomes when their boss settings differ. Renaming the matching configuration preserves its effective preset. The baseline remains 56.84375 DPS and 12 mana. Legacy tree rejection and malformed UTF-8 handling still pass.

Formatting, Flutter analysis, and all 22 tests passed with the real PoB2 fixtures enabled. The W04 findings are closed. Applying scenario overrides remains part of P11.
