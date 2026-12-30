# Phase 1. Windows MVP

Use the [worker instructions](WORKER.md) with one packet. Product references are PSC-01–03, PSC-06, PSC-09, PSC-11, PSC-18, DEC-09, and EXP-02 in the [PRD](../../PRD.md). This phase proves the architecture with one supported comparison.

## W00 Check Windows readiness

**Start** No prior packet. Work from the PSC workspace root. The setup checks are read-only. Create or update `PROGRESS.md` as described in the worker instructions.

**Do** Confirm which tools and project files are visible to the current shell. Run the Flutter checks only if Flutter is available. Record the Flutter version and whether Windows Desktop and the Visual Studio C++ workload are usable. Report Git repository status separately from Git CLI availability.

```powershell
Get-Location
Get-Command git, flutter, dart -ErrorAction SilentlyContinue
Test-Path -LiteralPath app/pubspec.yaml
git rev-parse --is-inside-work-tree
flutter --version
flutter doctor -v
flutter devices
```

Skip unavailable commands and explain why. For Flutter doctor, evaluate the Windows and Visual Studio sections for this milestone. See [Flutter Windows setup](https://docs.flutter.dev/platform-integration/windows/setup).

**Verify** Quote the relevant command results. Mark ready when Flutter can run, Windows appears as a device, and the Windows toolchain has no blocking errors. If blocked, identify the exact missing tool or workload and whether it might be available outside PATH. The next packet needs these results and an accessible SDK.

**Scope limit** Inspect and record findings in `PROGRESS.md`. Leave SDK installation, global configuration, Git initialization, and app creation to separate authorized work.

## W01 Scaffold the Windows app

**Start** W00 Windows checks are green and `app/` is available. If an app exists, inspect it and reuse its scaffold.

**Do** Generate a Windows Flutter project under `app/` with the Dart package name `psc` and app title *PoE Simple Command*. Replace the sample counter with one titled window. Record the Flutter version and local run commands in a short app README. Use `flutter create --platforms=windows --project-name psc app` from the root when scaffolding is needed.

**Verify** Flutter analysis, a widget test for the app title, and `flutter build windows`. Open the built app when the environment permits. Report any launch check that still requires a Windows session.

**Scope limit** App shell only. Preserve the surrounding workspace and current planning files.

## W02 Prove PoB2 headless execution on Windows

**Start** An accessible Windows machine, an official stable PoB2 release candidate, and a permitted build XML. Consult the upstream [release list](https://github.com/PathOfBuildingCommunity/PathOfBuilding-PoE2/releases) and [headless wrapper](https://github.com/PathOfBuildingCommunity/PathOfBuilding-PoE2/blob/dev/src/HeadlessWrapper.lua).

**Do** Use a scratch probe or a small reproducible script to launch the upstream runtime against one real file and return the chosen skill's baseline damage and mana metric. Identify the exact upstream tag or commit, reported game-data version, runtime and data locations, and repeatable command. Check the same inputs in PoB2 desktop. Produce a short findings note with the resolved files and available fields. Record any packaging or redistribution questions for R01.

**Verify** Capture the headless and desktop values for the same selected skill, configuration, and data version. Run the same headless case twice. If Windows headless execution fails, attach the error and the closest verified point. The lead engineer chooses a recovery before the production bridge proceeds.

**Scope limit** Feasibility probe only. Keep upstream binaries and personal builds outside version control. Treat upstream development interfaces as implementation details.

## W03 Define the calculator contract

**Start** Accepted W02 evidence and one known supported calculation case.

**Do** Define typed Dart request and reply values for a single build evaluation. Include protocol version at the process boundary, request ID, build revision, exact input representation, skill group, scenario, engine and game-data versions, and per-metric status, unit, and value. Start with the metric pair proven in W02. Define a small engine interface and one test double. Keep the initial transport encoding documented with a paired example.

**Verify** Round-trip documented example messages and reject a malformed or incompatible reply. Show that a measured zero, missing input, and unsupported metric decode distinctly.

**Scope limit** Single evaluation contract only. Expand edit and metric coverage in its own packets.

## W04 Implement one Windows calculator round trip

**Start** W02 reproducible command and W03 accepted contract.

**Do** Write the minimal Lua wrapper and Dart process adapter for one evaluation using the configured local PoB2 runtime. Use an executable with argument arrays, structured input and output, separate diagnostics, a timeout, and explicit process cleanup. Keep process state private to the adapter.

**Verify** Use a controlled process fixture for a valid reply, malformed reply, missing executable, and timeout. Run one real evaluation on Windows and compare it to W02. Record the exact runtime and output used. Repeating the same evaluation should return the same values.

**Scope limit** Local process adapter only. Installer bundling belongs to the Windows release phase.

## W05 Model a working revision and a frozen reference

**Start** W03 and the snapshot shape learned in W02.

**Do** Add typed planner state for the supported MVP slice. Represent an imported reference, immutable working revisions, selected skill group, scenario, and source coverage. Preserve enough original input to reproduce the calculation. A preview targets a specific revision and leaves both originals untouched. Keep skill and slot identities stable across display labels.

**Verify** Create a working revision from an import fixture, build a candidate, and assert that neither the reference nor working state changes. Assert that an absent skill group remains distinct from a group with no supports.

**Scope limit** Model fields needed by the verified MVP calculation. Extend the model only as later features require.

## W06 Import one real PoB2 XML file

**Start** W04–W05 and the real XML fixture used in W02.

**Do** Add a file importer that maps the available character snapshot fields into PSC state using the accepted PoB2 adapter or its verified file representation. Preserve available gear, skill and support groups, passives, and source provenance. Start with the tested format and record section coverage.

**Verify** Assert fixture field mapping, partial import coverage, and safe behavior for a malformed file. Load the successful fixture through the calculator and match its baseline. A failed import must leave the current plan intact.

**Scope limit** PoB2 files only. Share codes and guide imports have later packets.

## W07 Preview one support replacement

**Start** W06 imported fixture and an engine-supported replacement for its selected skill.

**Do** Implement a typed replace-support preview. Clone the current working inputs for the candidate. Evaluate the reference and candidate against the same skill and scenario, then return measured deltas and warnings through the planner interface. Reject an invalid or unavailable target.

**Verify** Capture PoB2 desktop before and after values on the pinned fixture and compare them to the preview. Run baseline, candidate, and baseline again to detect leaked runtime state. Test an invalid target and preservation of the working revision.

**Scope limit** One replacement preview. General gem editing, apply, and undo follow in Phase 2.

## W08 Wire the first Flutter workflow

**Start** W01 and W06–W07.

**Do** Add one Windows screen to open a user-supplied PoB2 file, identify its source and selected skill, and preview the verified replacement through the planner. Display baseline, candidate, delta, units, and an unsupported status. Include a busy state and a clear import or calculation failure message.

**Verify** A widget test drives import and preview with stubs. A Windows smoke run goes through the real picker and local calculator on the prepared fixture.

**Scope limit** One screen and the verified replacement route. The screen receives planner results and contains no game formulas.

## W09 Save and reopen the MVP plan

**Start** W05 and the MVP screen from W08.

**Do** Add a versioned local save format and named save/reopen actions for the MVP state. Persist original reference, working input, selected skill, scenario, and game-data and engine versions. Use stable internal save IDs. Preserve the last readable save if writing fails.

**Verify** Round-trip a fixture through a fresh repository instance, check name collision safety and a failed write, and run the same real preview after closing and reopening the Windows app. Compare the saved context and output.

**Scope limit** Current-schema saves. Patch migration and recovery UI have later packets.

## W10 Review the complete MVP

**Start** W01–W09 and real Windows test access.

**Do** Run the end-to-end workflow on the pinned build and record the command, app and engine versions, fixture identity, skill/scenario, before and after outputs, save/reopen result, and observed single-preview latency. Walk through import failure and confirm the plan remains usable. Save the verification record with the relevant test documentation.

**Verify** Flutter analysis, full tests, Windows build, and the real manual workflow. The reviewer signs off on Phase 1 when the desktop and PSC comparisons match within documented rounding and the reopened comparison reproduces.

**Scope limit** Verification and evidence. Assign a focused fix when any check fails.
