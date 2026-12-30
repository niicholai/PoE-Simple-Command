# Phase 5. Windows release

Use [the worker instructions](WORKER.md) and the [PRD](../../PRD.md). Start with accepted planner, passive search, migration, pricing, and AI handoffs. Prepare evidence for the owner to review before distribution.

## R01 Decide what can ship in the Windows package

**Start** W02 runtime findings and the pinned PoB2 and game-data versions.

**Do** Inventory the exact executable, runtime libraries, PoB2 code, data, and assets the app needs. Record each source, revision or version, and applicable license or notice. Check how the package will find the runtime when installed under a Windows path with spaces and on a machine without developer tools. Review the [PoB2 licenses](https://github.com/PathOfBuildingCommunity/PathOfBuilding-PoE2/blob/dev/LICENSE.md) and [Flutter Windows distribution documentation](https://docs.flutter.dev/platform-integration/windows/building#distributing-windows-apps).

**Verify** Provide the inventory, provenance, and unresolved redistribution or installer questions to the reviewer. The owner or lead engineer chooses an approved runtime distribution plan before R02. If bundling cannot be approved, document the local-runtime fallback and its user impact for a product decision.

**Scope limit** Inventory and distribution decision. Keep uncertain assets out of a distributable bundle pending approval.

## R02 Build the Windows release candidate

**Start** R01 approved distribution plan.

**Do** Create a repeatable local packaging command for the approved bundle. Record app, engine, and data versions. Lay out runtime files and notices as approved and include packaging instructions. Keep runtime and pricing endpoint configuration explicit.

**Verify** Run the full tests and build/package commands. Start the built candidate from an ordinary path with spaces. Verify it locates the intended runtime and runs the W10 comparison. Confirm the package contains the approved notices and no local keys, personal saves, or developer-only fixtures.

**Scope limit** Local release artifact. Publishing and hosted pricing deployment require owner authorization.

## R03 Verify the packaged build on clean Windows

**Start** R02 release candidate, reviewer-approved Windows matrix, and authorized test samples. Pricing and live AI need their authorized test paths.

**Do** Run the prerequisite-free install or the approved documented setup on a clean Windows target. Exercise launch, both guide sources, character snapshots, gear and gem edits, passive allocation and search, a map scenario, pricing, named saves, migration recovery, and optional AI with a user key.

**Verify** Map PSC-01 through PSC-20 to observed evidence. Record app and engine versions, fixture identity, steps, expected and observed results, and pending checks. Include a source or provider outage and a session with AI disabled. Use the actual packaged app for checks that claim packaging success.

**Scope limit** Evidence and defect reports. Give each failed behavior a focused fix packet before running it again.

## R04 Run the small Windows alpha

**Start** Reviewed release candidate and owner-arranged participants. Include some Windows guide users who rarely use PoB2.

**Do** Use one written task script for importing a guide, explaining a tradeoff and an unevaluated effect, editing a passive, and reopening a save. Record completions, wrong interpretations, and where help was needed. Collect benchmark hardware and task results without including personal build or account details in shared notes unless authorized.

**Verify** Supply observed outcomes and severity by workflow. The owner and lead engineer review the results against the agreed thresholds and allocate discrete fixes for anything that blocks release.

**Scope limit** Usability checks and evidence. Owner authorization governs participant contact and alpha distribution.

## R05 Review the public Windows release

**Start** R01–R04 evidence, completion of release-blocking fixes, and a verified plan for operating the pricing endpoint.

**Do** Prepare a release readiness record with exact artifact and data versions, checks passed, provider coverage, limitations, and any remaining manual action. Include instructions for the approved install path, runtime and notice inclusion, clean-machine smoke results, and how users supply an OpenRouter key.

**Verify** Review W10 reproducibility, R03 feature coverage, S05 timing, R04 usability evidence, and the migration rollback path. The owner decides whether to distribute the release.

**Scope limit** Release readiness and handoff. Leave publishing and deployment for an explicitly authorized release action.

## R06 Verify the first shipped game-data update

**Start** Public Windows release and a subsequent approved, patch-matched game-data update.

**Do** Exercise upgrades from the last public build on real supported Windows saves. Record the old and new source and version, warning, removed allocations, points refunded, and the pre-update recovery outcome. Verify one unchanged save as well as a changed tree.

**Verify** Reopen a migrated save twice, verify it recovers from interrupted or failed writing, and reproduce one comparison in the new data version. The owner reviews the shipped update and Windows usability evidence before assigning Android work.

**Scope limit** One desktop game-data update and migration evidence. Android remains a separate milestone.
