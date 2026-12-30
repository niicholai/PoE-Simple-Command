# Phase 4. Economy and optional AI

Use [the worker instructions](WORKER.md). Start after Phase 3. The [PRD](../../PRD.md) requirements are PSC-10 and PSC-12–19 where applicable. Planner computations stay local. Pricing uses the documented economy surface, and OpenRouter uses the player's key.

## E01 Cache documented economy requests

**Start** Read the [poe.ninja API guidelines](https://poe.ninja/docs/api). Confirm the first supported item and currency categories against the published surface.

**Do** Implement a narrow server-side pricing adapter in `services/pricing/`. Accept only supported league and category requests. Map the documented PoE 2 league and overview routes. Cache by league and category, honor freshness and conditional requests, coalesce duplicate refreshes, and send an identifying User-Agent. Keep the upstream host fixed by service configuration.

**Verify** With an HTTP stub, test a cache hit, a conditional response, concurrent identical lookups, stale fallback, and provider failure with an empty cache. Provide a local service command and describe response fields. Make a live smoke request only with authorized access and within provider guidance.

**Scope limit** Local service and upstream access adapter. Hosting and deployment decisions belong to release review.

## E02 Map quotes in the Dart app

**Start** E01's documented response and representative currency and non-equipment examples.

**Do** Add a Dart client pointed at the pricing service. Resolve supported item identities and default to the current trade league returned by the service. Map value, denomination, league, source, freshness, and separate fresh, stale, no-quote, and unavailable outcomes.

**Verify** Use an HTTP fixture for a currency quote, a non-equipment quote, a missing quote, and an unreachable service. Exercise a league switch and confirm the prior league's quote cannot be presented as current.

**Scope limit** Typed client and lookup state only.

## E03 Display economy lookup

**Start** E02 and the current Windows theme.

**Do** Add player-driven lookup for supported names or categories with a visible league and source. Show quote denomination and freshness or a clear unavailable state. Keep economy state independent of edits and calculator requests.

**Verify** Use widget tests for fresh, stale, missing, and failed lookups. In Windows, exercise one real supported lookup when service access is available and make a manual build edit while pricing is unavailable.

## A01 Store an optional OpenRouter key

**Start** Windows app settings and the ability to verify a credential-store integration on Windows. Use an existing approved integration if present. If one is needed, identify the smallest platform option and record its source and Windows support before adopting it.

**Do** Add key entry, replacement, and removal behind a Dart credential-store interface. Show whether a key is configured without revealing it. Keep the supplied secret in the OS-backed store and in memory only as needed for a request.

**Verify** Use a fake store for set, replace, remove, and failure cases. On Windows, verify restart persistence and deletion through the real store. Check that plan files and logs omit the key.

**Scope limit** Local key configuration. Players manage their OpenRouter account and spending separately.

## A02 Send one model request

**Start** A01.

**Do** Add a narrow OpenRouter client with model discovery and a request path for the selected model. Read the credential from the store at request time and expose authorization, quota, timeout, cancellation, unsupported capability, and other provider failures as typed outcomes. Use the [OpenRouter model reference](https://openrouter.ai/docs/api/api-reference/models/list-all-models-and-their-properties) and [authentication reference](https://openrouter.ai/docs/api_reference/authentication) when implementing.

**Verify** Stub tests cover successful discovery and inference, bad credentials, quota, timeout, and cancellation. With an authorized test key, select a model and complete one live smoke request. Do not record the key or the private response in the handoff.

**Scope limit** Provider client and model selection. Assistant tools and build context follow.

## A03 Build the assistant context

**Start** P04, P05, and A02.

**Do** Build a typed context projection from the relevant active build, revision, selected skill, scenario, and game-data version. Keep credentials, unrelated saves, and unnecessary guide text out of requests. Treat imported annotations as data. Provide a summary of what context will be sent.

**Verify** Snapshot the outgoing payload with a fixture containing unrelated builds, an imported guide annotation, and a placeholder credential. Assert that the active scope is present and secrets and unrelated content are absent.

**Scope limit** Context projection and disclosure data. Chat interaction follows.

## A04 Add build chat and contextual questions

**Start** A02 and A03 plus the current planner views.

**Do** Add general chat and contextual entry points for gear, active skills, and supports. Scope follow-ups to the appropriate build, variant, group, and preview state. When context is ambiguous, ask a focused question. Disclose missing game data and provider failures.

**Verify** With a stub model, ask from a support group, ask a follow-up, switch builds, and handle an unavailable response. Confirm a previous answer or pending request cannot silently resolve against the new build. A user without a key can perform the same manual planning flow.

**Scope limit** Questions and explanations. Tool-driven simulations follow.

## A05 Expose validated reads and simulations

**Start** A04 and PSC's shared comparison and passive ranking interfaces.

**Do** Define the allowed data lookup, validation, and simulation operations with typed inputs and approved targets. Validate model output at the boundary and send calculation requests through the planner. Render verified numbers from structured planner output. Keep commit and credential access outside the model tool registry.

**Verify** Compare identical manual and AI edits under the same reference and scenario. Reject unknown IDs, invalid targets, malformed arguments, and unsupported operations. A guide note or model response that asks for a mutation leaves the plan unchanged.

**Scope limit** Approved reads and simulations. Commit remains in the planner UI.

## A06 Filter recommendations against constraints

**Start** A05 and one deterministic recommendation fixture.

**Do** Bind constraints to the current working revision, chosen metric and unit, selected skill, and scenario. Ask for clarification when the metric is ambiguous. Evaluate supported candidates against locked choices and classify them as qualifying, failing, or unverifiable. Present the actual evaluated scope. Reuse the existing comparison pipeline for compound candidates.

**Verify** Exercise the PRD's mana-versus-damage example, including a qualifying edit, excessive DPS loss, missing damage coverage, and a locked weapon. Check a compound case and one ambiguous damage metric.

**Scope limit** Evaluation and result presentation for the candidates considered. Avoid claims of exhaustive search.

## A07 Preview, confirm, and undo an AI proposal

**Start** P01 and A06.

**Do** Translate a validated candidate into the planner's review UI with exact editable changes, warnings, and verified deltas. Revalidate if the user edits the proposal or the captured context changes. If the reviewed changes or results change, show the new preview before accepting confirmation. Commit the reviewed proposal as one chronological undo step.

**Verify** Confirm, discard, and edit cases use the planner. Change the build while a preview is open and verify stale confirmation cannot apply silently. Applying and undoing a compound proposal restores the prior revision.

**Scope limit** Confirmation UI and shared apply path. The model never commits.

## A08 Verify the optional AI workflow

**Start** A01–A07 and an authorized Windows test setup for any live requests.

**Do** Run a stubbed walkthrough for key setup, contextual answer, follow-up, recommendation, preview, confirmation, and undo. Repeat a short smoke test with a capable real model and document observed capability limits. Exercise an explanation-only model or fixture and a provider failure.

**Verify** Record manual comparison parity, output provenance, revision handling, and key removal. Run a manual workflow with AI disabled. Confirm the release evidence distinguishes deterministic stub tests from what was exercised live.

**Scope limit** Verification. Assign fixes through the packet that owns the failing behavior.
