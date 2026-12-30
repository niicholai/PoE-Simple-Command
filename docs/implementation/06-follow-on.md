# Follow-on. Dart calculator and Android

Use [the worker instructions](WORKER.md). The Windows MVP and public release continue to use an approved PoB2 calculator. The Dart port is a staged engineering effort. Begin Android release work when the owner accepts the Windows usability and shipped migration evidence.

## D01 Establish calculator parity fixtures

**Start** Accepted Windows MVP integration and reusable real and synthetic fixtures. Schedule this work so the Windows release can proceed.

**Do** Build a runner that captures reproducible, version-matched results from PoB2 using PSC's calculator contract. Record the baseline, candidate, scenario, metric units, expected coverage, and rounding or tolerance. Add a few expectations that can be independently checked.

**Verify** Two runs on the same pinned inputs produce equivalent records. Show that an intentional difference in a recorded metric would be reported. Use these fixtures as the input to individual Dart port packets.

## D02 Port one calculation to Dart

**Start** D01 and an approved small calculation with documented rules and independent fixtures. Start with one bounded metric and the minimum inputs it depends on.

**Do** Add a Dart implementation behind the shared calculator interface. Return explicit unsupported status outside the pilot scope. Record version provenance and the inputs that must match before parity is meaningful.

**Verify** Compare the pilot output against pinned PoB2 and the independent fixtures, including relevant zero, minimum, maximum, and unsupported cases. Run the same saved build on both engines. Keep the pilot off the normal production path during validation.

## D03 Define the next calculator increments

**Start** D02 parity results.

**Do** Propose the next small calculation based on rule dependencies and benchmark benefit. For every approved increment, name one output, required modifiers and inputs, accepted behaviors, missing-data rules, and the matching fixture set. Use a fresh packet for each increment. Propose a cutover only when the Dart engine can handle the workflow's declared coverage and performance.

**Verify** The reviewer can assign the next packet from the proposed inputs and checks alone. Before approving any cutover, compare old save behavior, result coverage, and performance on the same fixtures and document rollback to the existing calculator.

## M01 Test the calculator boundary on Android

**Start** Owner accepts the Windows gate, including R06. Pick one supported Android test device or emulator and a permitted fixture.

**Do** Prove one calculation on Android against the PSC contract and record the local runtime, packaging implications, and observed time. Evaluate the already-approved Dart coverage or the portable PoB2 runtime route for the selected calculation based on what is available at that point.

**Verify** Match the packaged Windows result for the same pinned versions and inputs within documented rounding. If the engine cannot run locally with the agreed requirements, record the blocker for the next architecture decision.

## M02 Plan the first Android workflow

**Start** M01 and the owner-approved Android target.

**Do** Propose the first Android slice around one imported build, one preview, and a local save. Derive individual packets for file access, adaptive layout and touch interactions, engine integration, persistence, on-device performance, and credential storage if AI is included.

**Verify** The first slice specifies a real input, expected output, and device acceptance checks, with migration and Windows compatibility kept in the fixture plan. Obtain reviewer approval before assigning Android implementation work.
