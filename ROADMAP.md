# PSC implementation roadmap

One DeepSeek V4.1 Flash 1214 instance does all implementation work in the same session, one packet at a time. DeepSeek performs the work directly, without subagents, delegation, or parallel coding sessions. The first packet checks Windows setup. The first working milestone is a Windows app that imports one real PoB2 build, compares a support change with the local PoB2 calculator, and reproduces the comparison after save and reopen.

## Start here

1. Open [the DeepSeek instructions](docs/implementation/WORKER.md).
2. In your DeepSeek session, provide those instructions, [PRD.md](PRD.md), and the [W00 packet](docs/implementation/01-windows-mvp.md#w00-check-windows-readiness). With workspace access, DeepSeek can read those files directly.
3. After each packet, review DeepSeek's summary, its entry in the repository-root `PROGRESS.md`, and the pushed commit. DeepSeek ends its turn and waits for your explicit approval before beginning the next packet in the same session.

Paste this into your DeepSeek session to start W00

```text
You are the sole coding agent for PSC. Work directly in this same DeepSeek session throughout the roadmap. Do not spawn subagents, delegate work, or start another coding session. Work on W00 only. Read docs/implementation/WORKER.md, PRD.md, and the W00 heading in docs/implementation/01-windows-mvp.md. Follow applicable workspace instructions. Create or update PROGRESS.md in the repository root with the packet ID and title, intended work, actual work, outcome and verification, and any fixes with reasons. Follow the Git handoff in WORKER.md. Give me a completion or blocker summary in chat, then stop. Wait for my explicit approval before starting the next packet.
```

For each later packet, give your approval and name the packet in the same DeepSeek session. DeepSeek reads the existing `PROGRESS.md`, the packet, and the relevant prerequisites before starting. If it lacks direct workspace access, paste the needed instructions, packet text, progress entry, and repository context into that session.

## Progress and approval

DeepSeek creates `PROGRESS.md` in the repository root during W00 and maintains it throughout the project. Start an entry when each packet begins and update it before handing back control, including when work is partial or blocked. Record the packet ID and title, original intent, work actually done, outcome and verification, and any fixes with their reasons. Write “None” for fixes if no fixes were needed. Keep earlier entries and append dated follow-ups when the owner asks for a correction to the same packet.

DeepSeek sends you a chat summary of what it completed, what it verified, any fixes, and anything still outstanding. It then ends its turn. A completed checklist or a green test run is evidence for your review. Only your explicit approval authorizes DeepSeek to start the next packet.

## Git handoff

After completing and verifying an assigned packet or correction, DeepSeek updates `PROGRESS.md`, stages the packet's files, commits with the packet ID, and pushes to the current branch's configured upstream. The chat summary includes the commit ID and push result. The lead engineer uses the same scoped stage, commit, and push workflow for review records and other changes. A push publishes the work for review. Your approval still controls when DeepSeek starts the next packet.

## When DeepSeek should alert you for lead engineer review

DeepSeek must put **Lead engineer review due** at the top of its chat summary at each checkpoint below. The alert names the checkpoint, links the `PROGRESS.md` entry and relevant files, gives the verification results and open issues, and asks you to bring that summary to your lead engineer. DeepSeek records the checkpoint in the progress entry and waits for you to confirm that the review is complete and approve the next packet.

| Checkpoint | What to bring for review |
|---|---|
| After W04, before W05 | Windows scaffold, pinned PoB2 evidence, calculator contract, and process behavior on success and failure. See the [W04 review and correction](docs/implementation/W04-lead-engineer-review.md). |
| After W07, before W08 | The support-swap comparison against PoB2 and evidence that the imported reference and working revision were preserved. See the [W07 review and corrections](docs/implementation/W07-lead-engineer-review.md). |
| At each phase exit | W10, P12, S07, A08, and R05. Include the phase exit evidence listed below. Bring R06 for review before Android and any proposed Dart calculator cutover before switching the production engine. |
| When a packet exposes a shared contract change or a blocker that affects later packets | Flag changes to the calculator protocol, save schema, or apply and undo behavior. If the issue becomes clear mid-packet, alert you then and pause the affected work. |

For other packets, use the normal progress entry and approval step. DeepSeek reports to you directly. You coordinate the lead engineer review in your separate review conversation.

For every lead engineer review, record all findings and required corrections in the packet's local implementation document under `docs/implementation/`. Include the reviewed commit, reproduction steps, expected behavior, and verification results. Add a linked summary to `PROGRESS.md` and verify that both local files contain the handoff before sending the review in chat or publishing it to GitHub. Use the same local record for follow-up reviews and sign-off.

## Packet order and milestone exits

Read each phase in order, top to bottom. Advance to the next phase after the listed exit checks have evidence and the owner explicitly approves the next packet. A packet that calls for a reviewer decision stops at that decision.

| Phase | Packets | Exit evidence |
|---|---|---|
| [1. Windows MVP](docs/implementation/01-windows-mvp.md) | W00–W10 | A real PoB2 file opens from Flutter. A support preview matches the pinned desktop app. Save, close, reopen, and repeat the comparison with the same context. |
| [2. Planner workflows](docs/implementation/02-planner.md) | P01–P12, including P05B and P08B | Working character inspection, manual edit and undo, both guide providers, a navigable passive tree, and patch-matched map scenarios. |
| [3. Passive search and migration](docs/implementation/03-power-and-migration.md) | S01–S07 | A point-budget search yields whole-path rankings and a cancellable wider search. Two benchmark builds are measured. A patch migration refunds points once and retains the old save. |
| [4. Economy and optional AI](docs/implementation/04-economy-and-ai.md) | E01–E03, A01–A08 | Pricing degrades safely. User-key OpenRouter setup, questions, and constrained, confirmed proposals work through the same planner as manual edits. |
| [5. Windows release](docs/implementation/05-release.md) | R01–R06 | Packaged Windows checks, release coverage, and an owner-reviewed alpha. Public release is an owner decision. A later shipped data update supplies Android gate evidence. |
| [Later Dart calculator and Android](docs/implementation/06-follow-on.md) | D01–D03, M01–M02 | A Dart pilot proves parity per supported calculation. Android feasibility starts after the desktop gate in the PRD. |

## Ownership and project boundaries

- **Product owner and lead engineer** approve fixture coverage, toolchain and engine choices based on evidence, release thresholds, distribution decisions, and any scope change. The owner coordinates access to private exports or authorized test credentials when needed.
- **DeepSeek** implements one packet at a time and runs its checks directly in the same session. Each packet targets one behavior or one integration risk. If the existing code makes a packet materially larger than written, propose a split at the first independently verifiable boundary for your review.
- **Flutter app** lives under `app/`. Keep typed planner state, supported edit commands, save schemas, and calculator contracts in Dart code independent of Flutter widgets. Add platform or provider adapters as a packet needs them.
- **Calculator** starts as a local pinned PoB2 process with matching game data. Keep Lua and transport details inside the adapter. The app owns saved plans and revisions. AI and manual actions use the same comparison and validation services.
- **Pricing** uses a small cached service. Keep its code under `services/pricing/` when Phase 4 needs it. A service failure affects pricing alone. Hosting and publication need their own owner approval.
- **Fixtures** can be synthetic for parser and UI states. Claim PoB2 or provider compatibility only after testing real, authorized samples. Keep personal exports and secrets local. Put sanitized, permitted fixtures near the tests that use them.

## Release decisions to verify

- W00 records Windows toolchain readiness. The project now has a Git repository with a GitHub upstream.
- Start with one immutable PoB2 revision and matching game data. Record provenance, runtime requirements, and limits found in the Windows probe. Review redistribution for the exact packaged components.
- Obtain a PoB2 save file and share code and leveling and endgame .build exports from each guide provider. Confirm minimum coverage with the owner where artifacts omit fields.
- Use the PRD's provisional Power target of useful small-budget results within a few seconds. Set the release threshold after measuring a minimal custom build and a complex imported build on named hardware.
- The Windows milestone includes the full optional AI workflow in the PRD. OpenRouter account and spending preferences belong to the player. Live GGG character access, guide URL import, and cloud saves remain outside Windows launch scope.

## PRD coverage

| Requirement | Main implementation packets |
|---|---|
| PSC-01 Sources and dirty-state protection | P02 |
| PSC-02 Character snapshot import | W06, P03 |
| PSC-03 Character inspection | P04 |
| PSC-04 Mobalytics and Maxroll guides | P05, P05B |
| PSC-05 Gear and custom items | P06, P07 |
| PSC-06 Active skill and support editing | W07, P08, P08B |
| PSC-07 Interactive passive editing | P09, P10 |
| PSC-08 Map scenarios | P11 |
| PSC-09 Shared comparisons | W03–W07, P06, A05 |
| PSC-10 Economy | E01–E03 |
| PSC-11 Saves and migration | W09, S06, S07, R06 |
| PSC-12 User-key setup | A01, A02 |
| PSC-13 Scoped build questions | A03, A04 |
| PSC-14 Conversation context | A04 |
| PSC-15 Constrained recommendations | A05, A06 |
| PSC-16 Confirmation and undo | P01, A07 |
| PSC-17 Context and safe failures | A02–A04, A08 |
| PSC-18 Windows UI | W08, P12, R04 |
| PSC-19 Approved assistant operations | A05 |
| PSC-20 Passive path ranking | S01–S05 |

Upstream references for the packets include [Flutter Windows setup](https://docs.flutter.dev/platform-integration/windows/setup), [Flutter Windows packaging](https://docs.flutter.dev/platform-integration/windows/building), [PoB2 headless wrapper](https://github.com/PathOfBuildingCommunity/PathOfBuilding-PoE2/blob/dev/src/HeadlessWrapper.lua), [PoB2 license notices](https://github.com/PathOfBuildingCommunity/PathOfBuilding-PoE2/blob/dev/LICENSE.md), [GGG Build Planner format](https://www.pathofexile.com/developer/docs/game#build-planner), and [poe.ninja economy API](https://poe.ninja/docs/api).
