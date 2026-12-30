# Product Requirements Document: PoE Simple Command (PSC)

- Status: Reviewed draft for implementation planning
- Game: Path of Exile 2
- Planned stack: Dart + Flutter for PSC; Path of Building 2 Community (PoB2) Lua engine for the Windows MVP; staged Dart calculator rewrite after the MVP
- Release sequence: Windows desktop MVP and public release first; Android after the desktop release gate

## 1. Problem and product goal

Players who want to understand or change a Path of Exile 2 build can find existing planners either too limited for the task or too cluttered to use comfortably. PSC should make it easy to inspect a character, understand a build guide, and test changes to gear, skills, supports, and passives without requiring the player to learn a complex simulator first. [S1]

PSC should simplify the experience, not remove the workflows specified in this PRD. It must include an interactive passive tree, map-level scenarios, and build comparisons. Where PSC does not model a mechanic, it should say so rather than imply that its calculations are complete. [S1][S2]

### Target users

- PoE 2 players who want to understand their current character and decide what to change next.
- Players following a build guide who want to see its recommended gear, skill gems, and supports alongside a plan they can edit.
- Players exploring alternatives who want to test a change, see its consequences, and save their work without changing a live character.

The first usability group will include the owner and a small group of Windows players who follow guides, including players who rarely use PoB2.

### Desired outcomes

A player can answer: “What am I using?”, “What does this guide recommend?”, “What changes if I try this?”, and “What did the planner not account for?” They can save the result and return to it later. If they enable AI, they can ask those questions conversationally and review a proposed edit before applying it. All core planning workflows remain available without AI. [S1][S2]

### Source key and decision status

| ID | Source |
|---|---|
| S1 | Supplied PSC app notes: project rationale, planned architecture, required desktop features, palette, and post-success Android app. |
| S2 | Supplied OpenRouter and AI assistant specification: capabilities, calculation authority, preview and confirmation, UX, failure handling, and acceptance criteria. |
| S3 | Owner decisions and lead engineer review: Windows, launch integrations, OpenRouter setup, save migration, PoB2 for the MVP, a later Dart calculator, and passive-search performance. |

Requirements marked PSC-* describe product behavior. Section 7 records decisions and remaining details. Section 8 defines verification work and its status.

## 2. Scope and release boundaries

| Scope | Intended behavior |
|---|---|
| Windows desktop planner | Import character snapshots and guide files, start and edit plans, compare gear, skills, supports, and passives, search passive paths by point budget, test map scenarios, check non-equipment prices, and save named plans. Use the approved palette. [S1][S3] |
| AI build assistant | The public Windows release includes optional OpenRouter-backed questions, explanations, constrained recommendations, comparisons, and reviewable edits. Players supply their own OpenRouter key and choose their model. [S2][S3] |
| After desktop success | Begin Android release work after Windows usability and patch-migration checks pass. Keep the planner data and calculator interface portable. [S1][S3] |
| Outside the Windows launch scope | Direct GGG account import, guide URL import, OpenRouter account and spending management, PoE 1 support, edits to a live character, trade execution, hosted user accounts and sync, and full simulation parity with another planner. Direct GGG account import can be revisited when PSC has authorized access. [S1][S3] |

The first Windows MVP validates the core workflow and PoB2 integration. Section 10 sequences the remaining work for the public Windows release.

## 3. Core user flows

| Flow | Player journey | Requirements and verification |
|---|---|---|
| WF-01 - Inspect a character | Import a character snapshot from a PoB2 file or share code. Inspect available equipped gear, skill groups, supports, and passive allocations. | PSC-01-03: verify a complete snapshot, a partial snapshot, and a failed import. |
| WF-02 - Start or import a plan | Use the source dropdown to start a new tree, import a Mobalytics or Maxroll guide file, or work from a character snapshot. | PSC-01, PSC-04: test unsaved source switching and verify guide item and gem provenance. |
| WF-03 — Evaluate gear and gems | Compare a replacement or custom item, swap an active skill or support, and inspect changes and limitations. | PSC-05, PSC-06, PSC-09: test valid, invalid, and unsupported edits against a fixed baseline. |
| WF-04 - Plan passives | Open a fresh or imported tree, inspect and edit allocations, or rank reachable paths for a chosen goal and point budget. | PSC-07, PSC-09, PSC-20: test manual undo, invalid allocations, path rankings, and cancellation. |
| WF-05 — Test a map scenario | Set a map level, see what the scenario changes, and compare build edits against that scenario. | PSC-08, PSC-09: verify modeled map effects and distinguish build changes from assumption changes. |
| WF-06 — Check an item’s value | Look up a currency or other supported non-equipment item and see its value and economy context. | PSC-10: test a quoted item, no data, and a provider failure. |
| WF-07 - Save and resume | Save a named plan and reopen it after switching plans or restarting. After a patch, review any migration and point refunds. | PSC-01, PSC-11: verify saved state, migration, and repeat reopen. |
| WF-08 - Ask and follow up | Enter an OpenRouter API key, choose a model, ask about a build or mechanic, and follow up about a skill group or variant. | PSC-12-14, PSC-17: test context, ambiguity, disclosure, and provider failure. |
| WF-09 — Get and apply a recommendation | Ask for a constrained improvement; review evaluated options; preview, confirm, or discard an edit; undo an applied edit. | PSC-09, PSC-15–17: test qualifying and unverifiable options, stale previews, manual parity, and undo. |

## 4. Planner requirements and acceptance criteria

| ID | Requirement | Observable acceptance criteria |
|---|---|---|
| PSC-01 | Provide a dropdown for a new passive tree, an imported guide, and a character snapshot. Identify the source and working plan. [S1][S3] | Each option opens its workflow. Switching away from a dirty plan offers Save, Discard, and Cancel. Cancel preserves the plan and source. |
| PSC-02 | Import user-supplied PoB2 save files and share codes as character snapshots. Preserve the original snapshot as a comparison baseline and allow manual entry of missing details. [S1][S3] | A fixture restores supported gear, skill groups, supports, and passives. Show when the snapshot was imported and its capture date when available. Identify unavailable sections separately from empty ones. A failed import preserves existing work. |
| PSC-03 | Display current gear, item stats, active skills, and associated support gems. [S1] | A player can open an equipped item to see its available stats and select a skill group to see its active skill and supports. An empty slot is distinguishable from unavailable import data. Where relevant, the app distinguishes imported character state from the edited plan. |
| PSC-04 | Import downloadable GGG Build Planner .build exports from Mobalytics and Maxroll. Display recommended gear, skills, supports, and usable passive guidance. [S1][S3] | Representative leveling and endgame exports from each site render the available recommendations and identify the variant when supplied. Show gear hints as guidance and require a concrete item to calculate a swap. Give distinct outcomes for a malformed file, unsupported version, or unavailable section. |
| PSC-05 | Compare equipped gear with replacements, including user-defined items. [S1] | A player can select a slot, enter or select a candidate, and see baseline, candidate, and deltas. A custom item can be compared after its supported fields are entered. Unsupported modifiers stay visible as unevaluated; invalid slot placement cannot be committed. Preview does not overwrite the baseline. |
| PSC-06 | Add, remove, replace, or reconfigure active skills and supports; compare the result. [S1][S2] | Changing an active skill reports which existing supports still apply, which do not, and which compatibility checks could not be completed. A supported gem swap shows calculated effects such as damage or resource cost where available. An illegal edit cannot be applied, and the UI identifies the relevant compatibility, socket, or setup constraint. |
| PSC-07 | Provide an interactive passive tree with node stats and editable allocations for new and imported plans. [S1][S3] | Players can inspect nodes, allocate or remove valid nodes, and see updated supported results. A disconnected allocation explains why it cannot be applied. Undo restores the prior working allocation and point counts. The imported baseline remains intact. |
| PSC-08 | Offer a named enemy preset and adjustable map or area level. Report modeled effects on enemy health, enemy damage, and character stats. Track separate character progression inputs where required. [S1][S3] | Two patch-matched scenarios show the preset, level, and verified changes. Identify unsupported values and show the actual progression trigger for any applicable resistance change. |
| PSC-09 | Use one deterministic calculation and validation path for manual and AI comparisons. Default an edit preview to the current working revision and offer the original imported snapshot as an explicit reference. [S1][S2][S3] | Identical reference, edits, engine and game-data versions, skill group, and scenario produce matching results. Show the selected reference, metric and unit, scope, and assumptions. Hold the scenario constant for build edits. Evaluate compound edits together without modifying the reference. Distinguish unchanged, missing, and uncalculated values. |
| PSC-10 | Use documented poe.ninja economy endpoints for currency and supported non-equipment items. Default to the current PoE 2 trade league. [S1][S3] | A lookup shows value, denomination, league, source, and available freshness information. Show missing quotes as unavailable, cached data with a stale timestamp after a failed refresh, and a recoverable error if no cached quote exists. Pricing failure leaves planning usable. |
| PSC-11 | Save working plans under custom names. Preserve a pre-update copy when migrating a plan to newer game data. Preserve valid allocations, remove unavailable nodes and any nodes left unreachable, and refund their points to the appropriate pools. [S1][S3] | Reopening restores the original baseline revision, working gear, skill groups and supports, selected skill group, tree, scenario, and game-data version or recorded migration. A migration lists each removed node, why it was removed, and the refunded points by pool. Reopening the migrated save applies refunds only once. Duplicate names, failed saves, and unreadable files preserve recoverable work. |
| PSC-18 | Use the owner-approved [frosted teal-and-copper visual direction](docs/design/windows-ui.md). Keep common tasks accessible without opening AI chat. [S1][S2][S3] | Use the specified palette and maintain clear contrast among the shell, glass panels, and results. Show negative deltas in muted red, positive deltas in muted green, and zero in neutral text. Keep the signs visible. The owner reviews the character, comparison, and passive-tree screens in normal, empty, loading, and error states. The UI identifies selection and warnings with cues beyond color. A player can perform each manual planning workflow with AI disabled. |
| PSC-20 | Rank reachable passive paths by a selected skill and metric within a point budget. Support a wider search as cancellable background work. [S3] | Each result shows the whole path, required points including travel nodes, total gain, and gain per point. A wider search shows partial results and progress, can be cancelled, and leaves manual editing responsive. Results identify their build revision, skill group, and scenario. An edited build never presents results from an older revision as current. |

## 5. AI assistant requirements and acceptance criteria

The assistant can read relevant build context, look up supported game data, ask clarifying questions, and request simulations. It cannot provide authoritative calculations, bypass validation, or commit a plan change. The planner owns those operations. [S2]

| ID | Requirement | Observable acceptance criteria |
|---|---|---|
| PSC-12 | Provide optional OpenRouter setup with a user-supplied API key and user-selected model. Users manage their account and spending in OpenRouter. [S2][S3] | A player can add, replace, or remove a key, select a model, and make a request. Verify secure Windows credential storage. Distinguish missing or invalid credentials from a model capability failure. PSC uses the key supplied by the player. |
| PSC-13 | Provide a general “Ask about my build” surface and contextual actions from gear, active skills, and support gems. Ground answers in the active build and selected game-data version. [S2] | “Why does this support help?” identifies the relevant skill/setup and separates general gem behavior from a verified effect on this build. Answers start with the practical takeaway and expose relevant deltas, assumptions, and limitations. Missing reference data is disclosed rather than filled in with invented mechanics. |
| PSC-14 | Maintain conversational context without confusing the current build, saved variant, skill group, or unapplied proposal. [S2] | A follow-up about “the other support” either resolves to the current discussed setup or asks a focused question. Switching builds or variants does not silently reuse the previous baseline. Responses distinguish the applied state from a preview. |
| PSC-15 | Compare gear, custom gear, skills, supports, passives, and compound edits using planner results and the player constraints. [S2][S3] | A request for lower mana cost with up to 5% less damage shows the captured reference revision, damage metric, units, skill group, and scenario. Ask if the metric is ambiguous. Distinguish qualifying, failing, and unverifiable candidates. State the scope searched and honor locked choices. |
| PSC-16 | Show an editable proposal and commit it only after explicit confirmation in the planner. Use one chronological undo history for manual and AI edits. [S2][S3] | Show exact edits, deltas, and warnings before confirmation. Decline preserves state. A confirmed proposal forms one undo step. Later manual edits undo in order before the earlier proposal. If inputs change before confirmation, revalidate and ask again when the preview or its results change. |
| PSC-17 | Minimize transmitted context and fail safely. [S2] | A player can see what type of build context is sent. Requests exclude unrelated saved builds and do not place provider keys or account credentials in prompts. Offline, quota, timeout, malformed output, or unsupported model behavior does not alter the plan. Manual importing, editing, comparing, and saving remain available subject to their own data/network requirements. |
| PSC-19 | Constrain assistant tools to approved reads, lookups, validation, and simulation. The model cannot invoke the commit path. [S2] | Validated tools reject unknown IDs, illegal targets, and malformed edits. A response containing an invented stat or unsupported calculation is not rendered as a verified result. An instruction embedded in a guide or model response cannot apply an edit, disclose unrelated build data, or invoke an unapproved operation. |

The model should explain values returned by the calculator, not generate a second set of numbers. Prefer rendering verified deltas directly from structured planner output. A model that can answer questions but cannot produce a valid proposal may remain usable for explanations if the app makes that limitation clear; it must not fall through to unvalidated edits.

## 6. Data, integrations, and operations

### Data model and state boundaries

Use separate concepts for the imported or manually established baseline, the editable working plan, a saved snapshot, and an unapplied candidate. A character and a guide can contain similar objects, but they have different meaning: one describes imported character state, and the other describes recommendations.

| Data | Minimum fields or behavior |
|---|---|
| Source and provenance | Source type, source identifier or name if available, import status, supported format/version, and import timestamp where useful. Preserve distinctions between imported, recommended, manually entered, and unknown. |
| Build state | Gear slots and item modifiers; skill groups and supports; passive node allocations; selected game-data version; scenario and selected skill; user-provided plan name for saved plans. |
| Calculation result | Reference and candidate revisions, calculator and game-data versions, selected skill and metric units, changed inputs, effective assumptions, measured values and deltas, per-result coverage, and warnings. |
| Map scenario | Named enemy preset, area level, and independently required character progression inputs. Report missing inputs where they affect results. |
| Economy quote | Item identity, value and denomination, league/economy, source, freshness information, and stale/unavailable status. |
| AI proposal | Target build and revision, normalized edits, validation result, comparison preview, and confirmation state. Persist conversation history only if the owner elects to support it. |
| Save migration | Original and destination data versions, pre-update snapshot, removed nodes with reasons, and points returned by pool. |

### External integration requirements

- Character snapshots come from user-provided PoB2 save files and share codes. Direct GGG access remains deferred pending authorized registration. See [GGG application registration](https://www.pathofexile.com/developer/docs#registration).
- Guide import uses the [GGG Build Planner format](https://www.pathofexile.com/developer/docs/game#build-planner). Confirm field coverage with real exports from [Mobalytics](https://mobalytics.gg/poe-2/guides/build-files) and Maxroll. Preserve provider, variant, and recommendation coverage where supplied.
- Economy lookups use a cached pricing service following [poe.ninja's documented economy API guidelines](https://poe.ninja/docs/api). Keep it independent of builds and account data.
- Isolate OpenRouter communication from build state. Keep API keys out of plan files, prompts, and logs. On Windows, use the platform credential store.

### Calculator architecture and implementation assumptions

1. Flutter owns the Windows UI. Dart owns PSC build state, its versioned local save format, planner orchestration, and the calculator request and result contracts. Manual comparisons, Power rankings, and AI use the same calculation and validation path.
2. For the MVP, run a pinned [PoB2](https://github.com/PathOfBuildingCommunity/PathOfBuilding-PoE2) release and matching game data through a local Lua process behind a small adapter. Use the [headless wrapper](https://github.com/PathOfBuildingCommunity/PathOfBuilding-PoE2/blob/dev/src/HeadlessWrapper.lua) as the starting point. Verify packaging and redistribution terms for the components and data shipped.
3. The long-term calculator is a staged Dart port. Keep PoB2 as a comparison reference while porting. Run both implementations against the same patch-matched fixtures and independently checked cases before switching any supported calculation to Dart. PSC owns the save schema across the transition.
4. Preserve imported baselines and use distinct working revisions. Record calculation coverage per output so a missing input or unsupported mechanic qualifies the affected results.
5. Use deterministic fixtures and stub providers for automated checks. Use provider artifacts, actual packaged Windows runs, and player sessions for release verification.

## 7. Decisions and remaining details

| ID | Decision | Remaining work |
|---|---|---|
| DEC-01 | Windows is the first release platform. Run a small Windows alpha, including guide users who rarely use PoB2. Start Android release work after the Windows workflows pass usability checks and one desktop game-data update migrates saved builds successfully. [S3] | Confirm the Windows version and hardware test matrix and the concrete alpha thresholds. |
| DEC-02 | Ship PoB2 files and share codes for character snapshots and .build exports from both Mobalytics and Maxroll. Defer direct GGG account and guide URL import. [S3] | Verify both guide providers with real artifacts and document the coverage of each import route. |
| DEC-03 | Start with selected-skill DPS, damage per hit where applicable, mana cost, life, energy shield, and resistances. Use a named enemy preset and adjustable area level. [S3] | Pin the first PoB2 and game-data pair. Verify which scenario values are supported, choose fixtures and tolerances, and record coverage. |
| DEC-04 | Ship poe.ninja currency and supported non-equipment pricing. Default to the current trade league. [S3] | Verify covered categories, cache behavior, and the freshness rules used in PSC. |
| DEC-05 | Players provide their own OpenRouter key and select a model. Account and spending settings stay with OpenRouter. [S3] | Verify secure local storage and capability and error handling. |
| DEC-06 | Use local named saves, dirty-state protection, pre-update copies, and automatic passive refunds during migration. Use shared chronological undo for manual and AI work. [S3] | Verify versioned migrations and recovery. Autosave and standalone backup or export features remain open. |
| DEC-07 | Adopt the [frosted teal-and-copper Windows visual direction and comparison mockup](docs/design/windows-ui.md) approved by the owner. [S3] | Review the theme across core states in P12 and verify layout and usability with players. |
| DEC-08 | The public Windows release includes build questions and follow-ups, explanations, constrained comparisons, and confirmed, undoable proposals. AI is optional. [S2][S3] | Verify model capability and manual parity. Conversation history persistence remains open. |
| DEC-09 | Use Flutter, Dart app logic, and a local PoB2 Lua calculator for the Windows MVP. Move calculator logic to Dart in verified stages after the MVP. [S3] | Verify the headless workflow on Windows, pin upstream versions, and confirm the packaging and redistribution scope. |
| DEC-10 | Prioritize ranked passive paths within the player's point budget. Run wider searches in the background with partial results, progress, and cancellation. [S3] | Benchmark minimal custom and complex imported builds. Use a few seconds to first useful results for a small point budget as a provisional target until measured. |

## 8. Experiments and evidence status

PSC implementation experiments are pending. Release verification requires representative files, patch-matched calculation fixtures, a packaged Windows build, and observed results.

| Experiment | Question and options to test | Smallest meaningful test and decision criterion | Status and interim recommendation |
|---|---|---|---|
| EXP-01 - Import coverage | Verify PoB2 snapshot routes and both guide providers. | Test a PoB2 save file and share code and real leveling and endgame .build exports from Mobalytics and Maxroll. Check equipment or hints, skill groups and supports, passive IDs, patch information, and variant provenance where available. | Pending real artifacts. |
| EXP-02 - Calculation and map rules | Verify that a pinned PoB2 release serves as the PSC calculator on Windows. | Load a real build in the local process, compare a gear, support, and passive edit and two named map scenarios against the matching PoB2 desktop release, and independently check representative expected values. Verify declared coverage and rounding. | Pending runnable adapter and fixtures. |
| EXP-03 - OpenRouter key setup | Verify bring-your-own-key setup. | On Windows, add a user key, make a request, restart, replace or remove the key, and verify credential storage and failure states. Check a proposal-capable model and an explanation-only model. | Pending packaged client and a test key. |
| EXP-04 — Layout usability | Which layout helps players understand a tradeoff without assistance? Test an inventory-first view versus a comparison-first view with the same data and palette. | Give representative players the same imported build and candidate gear or support. Observe whether they can find the comparison, state a gain and loss, and identify an unevaluated effect. Ask them to change a passive and return to the baseline. Prefer the layout with fewer wrong interpretations and fewer facilitator prompts, subject to owner visual approval. | The owner approved the [visual concept](docs/design/windows-ui.md). Comparative usability testing is pending. |
| EXP-05 - Economy feasibility | Verify the documented poe.ninja economy route through the pricing service. | Check one supported currency, one other supported non-equipment item, and one no-quote case in the current trade league. Exercise a refresh failure with and without cached quotes. | Pending live integration run. |
| EXP-06 - Passive search performance | Measure both search latency and responsiveness. | On the same Windows machine, benchmark a minimal custom build and a complex imported build. Record single-edit latency, time to first useful ranked path within a small point budget, total search time, and behavior while cancelling or making manual edits. Check ranking against a full simulation of the returned paths. | Pending benchmark runs and release thresholds. |
| EXP-07 - Save migration | Verify patch migration and recovery. | Open a versioned save containing a removed node and a dependent path. Check the pre-update copy, warning, refunds to the correct pools, and comparison inputs. Open the migrated save twice and verify point totals are unchanged. | Pending a versioned fixture and packaged Windows app. |

## 9. Success measures

These measures guide verification. Performance targets and numerical usability thresholds remain provisional until the Windows benchmarks and alpha.

| Outcome | Measure |
|---|---|
| Easier to understand | In a task test, players correctly state what a gear or support change gains, what it loses, and what was not evaluated. Record task completion, misinterpretations, and requests for help. |
| Less friction across the planner | Observe whether players can import a character, inspect a guide, make a passive edit, and save/reopen without facilitation. Record where they hesitate or abandon the task. |
| Trustworthy comparisons | For the approved fixture suite, matching manual and AI edits produce the same results. Report unsupported and missing-data cases separately rather than hiding them in an aggregate pass rate. |
| AI adds value without becoming mandatory | Test whether AI helps players explain a tradeoff or reach a valid preview, and confirm the same underlying manual task still completes with AI disabled. |
| Responsive passive search | Record single-edit latency, time to first useful ranked paths, and search completion separately on both benchmark builds. Verify that edits remain responsive while a wider search runs. |
| Desktop success can be judged | Observe Windows alpha players completing the guide and character import, comparison, passive edit, and save/reopen workflows without facilitation. Verify a shipped desktop game-data update with a successful migration before starting Android release work. |

## 10. Implementation sequence and handoff verification

1. Deliver a Windows MVP slice. Define the PSC save and calculation contracts, import a real PoB2 build, compare a gear or support edit through the pinned local Lua calculator, save the plan, and reproduce the same comparison after reopening.
2. Complete Windows planner workflows. Verify both guide imports, passive editing and path ranking, map scenarios, cached economy pricing, and migration. Measure passive search on minimal custom and complex imported builds.
3. Add the optional OpenRouter key setup, contextual questions, constrained searches, and editable proposals. Apply and undo confirmed edits through the planner. Run Windows packaging, fixture, usability, and provider checks before public release.
4. Port calculation logic to Dart in stages behind the existing interface. Compare each covered feature against the pinned PoB2 reference and independent fixtures before switching. Assess the Android gate after desktop usability and a successful game-data update.

### Handoff audit

- All nine core workflows map to requirement IDs and observable checks in sections 3 through 5.
- The requirements preserve the interactive tree, imported passive edits, guide recommendations, non-equipment pricing, map scenarios, custom named saves, exact palette, and desktop-to-Android sequence.
- AI coverage includes questions and follow-ups, mechanic explanations, gear, skill and passive comparisons, constrained recommendations, preview, confirmation, and undo.
- Verify the PoB2 Windows adapter and packaging, both guide providers, economy pricing, the passive-search benchmark, save migration, and visual approval before claiming release readiness.
- Release verification should record each requirement ID, app build, game-data version, input fixture or provider artifact, expected result, observed result, and any approved limitation. An unresolved requirement stays visible as pending; it does not become a pass because a mock works.
