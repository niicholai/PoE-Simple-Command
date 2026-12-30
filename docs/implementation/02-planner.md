# Phase 2. Planner workflows

Use [the worker instructions](WORKER.md). Start after W10. This phase covers PSC-01–09 and PSC-18 in the [PRD](../../PRD.md). Add each behavior through the existing app shell and planner.

## P01 Add shared apply and undo

**Start** W07 comparison and W09 save state.

**Do** Turn a reviewed candidate into a single revision after planner validation. Track manual edits in one chronological undo history, scoped to the working plan. Reject stale commits when a reviewed revision or applicable calculation input no longer matches. Use this path for later AI confirmation.

**Verify** Apply the W07 support replacement, apply a second edit through the domain command, then undo both in order. Verify reference preservation, stale-plan rejection, and an unchanged history after rejection. Wire the apply and undo controls for the first screen.

**Scope limit** Shared commands and the existing UI action. Keep preview evaluation free of commits.

## P02 Add source switching with dirty-state protection

**Start** P01 and W09 named saves.

**Do** Offer a new plan, guide file, or character snapshot source. Enable only the import routes implemented so far and explain unavailable choices. Route source switches through Save, Discard, or Cancel when there are unsaved edits.

**Verify** Drive clean and dirty switches through the UI. Cancel, a failed save, or a failed import preserves the active source and working edits. A successful save followed by a successful switch leaves a reopenable prior plan.

**Scope limit** Source selection and dirty-state behavior. Implement formats in the assigned packets.

## P03 Add PoB2 share-code import

**Start** W06 and a permitted matching PoB2 file and share code.

**Do** Add the verified share-code decoding route and feed the decoded build through the existing importer. Apply documented or tested input and decoded-output limits, and report unsupported or malformed codes.

**Verify** Equivalent file and code fixtures produce the same supported snapshot and baseline calculation. Invalid or oversized input preserves the current plan. Confirm import through the character entry point.

**Scope limit** User-entered PoB2 share codes. Gallery links and account access remain out of scope.

## P04 Show character gear and skill groups

**Start** W06, P02, and imported fixtures with complete and partial sections.

**Do** Display equipped slots, item stats, active skill groups, and the supports associated with each group. Label imported and working views and distinguish an empty slot from unavailable data. Let the player select the group used for comparisons.

**Verify** Widget tests exercise the complete and partial fixtures, inspect one item, and change the active skill group. A subsequent W07 preview uses the selected group.

**Scope limit** Inspection and skill selection only.

## P05 Parse guide files

**Start** Representative .build exports from Mobalytics and Maxroll. Read the [GGG format reference](https://www.pathofexile.com/developer/docs/game#build-planner).

**Do** Parse the supported GGG format into a guide recommendation model with variant and provenance where available. Preserve level ranges, gear hints, skills and supports, and available passive guidance. Keep advisory text and missing fields distinct from concrete equipped items. Share the parser if both providers conform to the same schema.

**Verify** Test leveling and endgame artifacts from each provider before claiming support. Test malformed files, unsupported versions where identifiable, and partial data. Record actual per-section coverage for both providers.

**Scope limit** Parsing and normalized output. Carry provider-specific conversion gaps into review with the actual field evidence.

## P05B Open guide recommendations in the app

**Start** P02, P05, and a permitted guide fixture from each provider.

**Do** Connect file selection to the guide parser and show variant, level context, gear hints, skills and supports, and passive guidance when supplied. Preserve source provenance. Route an available concrete candidate through the normal comparison interface when gear comparison is installed.

**Verify** Open both guide fixtures through source selection. Check a partial guide and an invalid file. Advisory hints remain recommendations, and missing fields have an explicit display state.

## P06 Compare and apply a gear replacement

**Start** P01 and P04.

**Do** Add selection, preview, and application of one concrete replacement in a chosen slot, using the existing planner pipeline. Display deltas and explain why an illegal slot assignment cannot be applied. Allow the original import as the comparison reference while applying the edit only to the working revision.

**Verify** Match one real pinned PoB2 gear delta. Test an illegal slot, an unchanged metric, and undo. Check that selecting the original import as reference leaves that snapshot intact.

**Scope limit** Concrete replacement selection. Custom item entry follows.

## P07 Add custom gear entry

**Start** P06 and examples of supported and unsupported modifier lines.

**Do** Enter supported custom item fields and retain modifier text as entered. Route the resulting item through the same gear preview and apply path. Display relevant unsupported modifiers as unevaluated.

**Verify** Compare a known custom item against PoB2, test an unsupported modifier, and confirm the candidate cannot be committed to an illegal slot. Reopen the saved plan with the custom item intact.

**Scope limit** Comparison-ready custom items. A comprehensive crafting interface is outside this packet.

## P08 Edit the active skill

**Start** P01, P04, and W07.

**Do** Add, remove, or replace the active skill for supported skill groups. For a replacement, classify the existing supports as applicable, incompatible, or unverified using verified engine compatibility. Show setup constraints and route application through the shared planner command.

**Verify** Drive an active-skill replacement with existing supports, confirm that unknown compatibility stays unknown, and test add/remove changes and undo. Match a supported skill replacement with the pinned engine.

**Scope limit** Active skills. Use the next packet for support reconfiguration.

## P08B Add and reconfigure supports

**Start** P08 and one group that has both a compatible and incompatible support candidate.

**Do** Extend W07's support replacement to add, remove, and reconfigure supported gems. Show compatibility, socket, and setup constraints. Use the shared preview, apply, and undo path.

**Verify** Cover a valid support change, an incompatible support, an unavailable compatibility result, and a socket limit. Match one supported damage and cost comparison with PoB2 and undo the change.

## P09 Load and navigate the passive tree

**Start** Approved pinned tree data and stable node IDs from the engine.

**Do** Map the supported tree graph and node display data from the pinned data version. Render an interactive Windows tree with pan, zoom, node inspection, and allocation state. Identify missing or mismatched tree data explicitly.

**Verify** Match imported IDs against a fixture. Test node details and allocation rendering. Manually inspect navigation on the full pinned tree. Missing data shows a recoverable state.

**Scope limit** Read-only tree. Allocation rules follow in P10.

## P10 Edit passive allocations

**Start** P01 and P09 plus verified allocation rules for the pinned tree.

**Do** Preview and apply reachable allocations and allowed removals. Respect the modeled path, allocation restrictions, and point pools. A removal that would invalidate the remaining tree gives a clear outcome. Expose updated supported comparison metrics and use shared undo.

**Verify** Add a connected allocation, reject a disconnected attempt, exercise a removal with dependents, and cover separate point pools where applicable. Compare one accepted node change with the pinned engine and verify undo restores allocation and balances.

**Scope limit** Manual allocation. Path search and migration have dedicated packets.

## P11 Add the first map scenario

**Start** W04 with known supported engine inputs and two agreed scenario fixtures.

**Do** Add a named enemy preset and adjustable level. Pass them through the calculator with separately tracked progression inputs. Display supported enemy health, enemy damage, and character-stat changes with the actual modifiers or assumptions used. Add verified life, energy shield, and resistance outputs where the existing calculator reply supports them.

**Verify** Match two patch-pinned scenario results for supported outputs and show uncalculated results where inputs or rules are missing. A gear preview preserves the scenario. Changing area level alone must not imply a progression change absent a verified rule.

**Scope limit** One verified preset. A broader encounter library is outside this packet.

## P12 Apply the Windows palette and review core states

**Start** The existing character, comparison, and passive-tree screens.

**Do** Carry the [approved frosted teal-and-copper theme](../design/windows-ui.md) across the core screens using the shared Flutter surfaces and tokens. Use clear surface contrast, visible keyboard focus, and non-color cues for selection and warnings. Use signed red negative deltas and signed green positive deltas, with zero in neutral text. Review normal, empty, loading, and error states across the current screens. Keep controls reachable by keyboard on Windows.

**Verify** Capture the key states for review and test keyboard access to the core actions. Use a fixture to demonstrate a complete manual import, compare, apply, undo, and save/reopen with AI disabled.

**Scope limit** Theme and core states. Player testing and fixes prioritized by the alpha happen in Phase 5.
