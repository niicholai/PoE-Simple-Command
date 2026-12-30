# Phase 3. Passive search and save migration

Use [the worker instructions](WORKER.md). Start after Phase 2. See PSC-07, PSC-09, PSC-11, PSC-20, EXP-06, and EXP-07 in the [PRD](../../PRD.md). The calculator measures a candidate. PSC chooses which candidates to evaluate and tracks their relationship to the active plan.

## S01 Enumerate paths within a point budget

**Start** P09 tree graph and P10 allocation validation.

**Do** Write a deterministic traversal that emits legal paths from currently allocated nodes. Count travel nodes in the applicable pool, deduplicate equivalent allocations, and use a stable iteration order. Carry search limits and coverage in the result. Start with the rules P10 can validate and flag unsupported allocation mechanics.

**Verify** Use a small graph with branches, alternate paths, an illegal node, existing allocations, and a budget boundary. Assert that legal options are reachable, their new allocations fit available points, and equivalent candidates appear once.

**Scope limit** Enumeration only. The calculator scores paths next.

## S02 Score whole paths

**Start** S01 and the planner comparison pipeline from P01.

**Do** Evaluate a chosen metric for each complete candidate path against one captured working revision and scenario. Calculate total delta and gain per spent point from planner results and rank evaluated paths with deterministic ties. Keep damage tied to the chosen skill group. Report unavailable scores explicitly.

**Verify** Use a fixture where travel nodes affect the final metric and another where combined effects differ from the sum of individual node deltas. Compare at least one complete path with a pinned PoB2 evaluation. A truncated search must communicate its actual scope.

**Scope limit** Scoring and ranking of enumerated candidates. Guarantees apply to the candidates actually evaluated.

## S03 Run a cancellable search job

**Start** S02 and the existing local calculator adapter.

**Do** Run bounded batches outside the UI path and prioritize interactive previews over broader scans. Stream partial results and an evaluated count or determinate progress when total work is known. Tie every event to the job and captured revision. Cancel pending work and discard late results on a revision, skill, scenario, or objective change.

**Verify** With a slow calculator fixture, cancel mid-scan, edit the plan while a search is running, and start a second search. No late reply replaces the current job's state. Show that a manual preview can proceed while a broad scan is pending or gets cancelled.

**Scope limit** Job orchestration. Apply measured parallelism only after S05 and a separate approved packet.

## S04 Show Power results on Windows

**Start** S03, P09, and a working path-ranking fixture.

**Do** Add controls for point budget, selected skill and objective, a small-budget search and a wider search, and cancellation. Show the evaluated scope and context, path including travel nodes, points, delta, and gain per point. Mark partial data and unavailable scores. Selecting a result previews the path through the planner.

**Verify** A widget test covers loading, partial, finished, cancelled, and stale states. In Windows, start the wider search and continue using the planner. Preview a path from results and confirm it reflects the current revision.

**Scope limit** Ranking and preview. Any application uses the existing planner validation and confirmation.

## S05 Measure Power on two builds

**Start** S04 and an identified Windows benchmark machine. Prepare one minimal custom build and one complex imported build.

**Do** Record hardware, versions, selected skill and objective, search depth or budget, and actual candidate counts. Measure a single-edit comparison, time to first useful ranked results, and total time separately. Include a small point budget and a wider scan with editing and cancellation. Repeat under recorded cold or warm conditions so differences can be explained.

**Verify** Check one or more ranked paths against pinned PoB2 for each build. Record observable interaction while scanning. The reviewer compares the measured small-budget experience to the provisional target and either approves the result or assigns a narrow profiling or performance packet.

**Scope limit** Benchmark and evidence. Change the search algorithm only in a separately scoped packet supported by the measurements.

## S06 Compute patch migration and refunds

**Start** P10, W09, and versioned old and new tree fixtures.

**Do** Implement a deterministic migration that keeps valid allocations, removes confirmed unavailable nodes, and prunes dependent nodes left unreachable under the target rules. Refund the points actually spent in their correct pools. Use explicit version-matched identity mappings where available. Preserve the old input and record a reason per removal. If the target graph is unknown or unavailable, stop migration and retain recoverable work.

**Verify** Cover one removed node, a disconnected dependent path, an unaffected allocation, and differing point pools. A repeated migration of an already migrated input does not remove or refund again. Verify that applicable special allocation rules are respected.

**Scope limit** Pure migration and report output. Persistence and display follow.

## S07 Persist migrated saves and show the report

**Start** S06 and W09 failed-write behavior.

**Do** On opening an older supported save against newer data, store the pre-update copy and apply the migration through the save repository. Commit the migrated revision and version together. Display removed nodes, why they were removed, and points refunded by pool. Restore the original comparison reference and saved context where valid and label any incompatible reference or calculation input.

**Verify** Run a migration, reopen twice, simulate a failed write, and recover the pre-update copy. Verify no duplicate refund, no lost original, and no silent change of reference or game-data version.

**Scope limit** Patch migration and recovery. Autosave and standalone backup/export remain separate product decisions.
