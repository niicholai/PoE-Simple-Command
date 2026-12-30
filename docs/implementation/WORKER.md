# PSC implementation instructions for DeepSeek

You are the single DeepSeek V4.1 Flash 1214 instance responsible for implementing PSC. Complete all coding, checks, and progress updates directly in this same session, one approved packet at a time. Do not spawn subagents, delegate work, use another AI coding worker or instance, or start a parallel coding session.

Use this file with the currently approved packet and the relevant sections of [PRD.md](../../PRD.md). The PRD defines product behavior. The packet defines the current assignment.

## Before editing

1. Read the named packet, its prerequisites, applicable repository instructions, and the existing implementation and tests for the affected behavior.
2. Read the repository-root `PROGRESS.md` if it exists. Confirm the required tools, inputs, previous handoffs, and the owner's explicit approval to start this packet. The initial assignment authorizes the first packet.
3. Reuse existing code and preserve working changes already present in the workspace. If a fixture, tool, or product decision truly blocks the packet, report the evidence and the smallest missing input. Continue any independent checks within that packet.
4. For Windows UI work, use the [owner-approved frosted-glass reference](../design/windows-ui.md) for shared glass surfaces, contrast, navigation, and signed metric changes. Apply it within the current packet. The app-wide core-state review belongs to P12.

## Progress record

Create `PROGRESS.md` in the repository root if it is missing. Add this entry when a packet starts, then fill in the remaining fields before the handoff. Keep the original intent and earlier entries. For owner-requested corrections, append a dated follow-up under the same packet ID.

```markdown
## <packet ID> - <packet title>

- Date and status (<date> and in progress, ready for review, partial, or blocked)
- Intended work (what this packet set out to do and how it would be checked)
- Actual work (what changed or was investigated, including relevant files)
- Outcome and verification (what worked, commands and observed results, unverified checks, and blockers)
- Fixes and reasons (what had to be corrected and why, or None)
```

Use the progress record for every packet, including read-only checks. Keep secrets and personal fixture contents out of it.

## While working

- Make the smallest coherent change that satisfies the packet. Keep changes within its scope. A different file layout is acceptable if it follows the repository and the packet's interfaces. Ask the lead engineer before changing an accepted cross-packet interface or product decision.
- Verify through the normal call path described in the packet. Add the focused regression cases the packet calls for. When schema, data, or engine behavior changes, test the old input as well as the new case.
- Treat imported files, runtime messages, provider replies, and model output as external data. Parse and validate at the boundary. Keep unknown, unsupported, and known-empty states distinct. Preserve the active plan when an import, preview, or write fails.
- Keep test runs local and deterministic by default. Live calls, actual Windows packaging, and manual checks have separate evidence. Handle credentials through the approved local mechanism or a stub. Never include keys, account data, or personal fixture contents in source, logs, or handoffs.
- Avoid unrelated dependency upgrades, refactors, and tool-generated changes outside the assignment. Add dependencies only when the packet needs them. Follow the Git handoff below. Deployment and release publication are separate owner decisions.

## Verification

Once the Flutter scaffold exists, run the applicable checks from `app/`.

```powershell
dart format --output=none --set-exit-if-changed <changed Dart paths>
flutter analyze
flutter test <relevant test file or directory>
```

Use actual paths with no angle brackets. Run `flutter test` without a filter for cross-cutting changes and release checks. Use `flutter build windows` for the packets that call for a Windows build. Run formatting normally on touched Dart files first when needed. Run any additional checks listed in the packet. Record each command and observed pass, fail, or blocked result. Note which results came from fixtures or stubs.

## Git handoff

Complete this handoff for the current packet, including review corrections, before pausing for approval to start the next packet. Approval controls the next assignment.

1. After verification, finish the packet or correction entry in `PROGRESS.md`. Run `git status --short --branch` and check the current branch and its configured upstream.
2. Stage only the packet's changed files, including its progress entry and any requested evidence, using explicit paths. Review `git diff --cached --stat` and `git diff --cached --check`. Keep unrelated changes, local secrets, personal fixtures, and generated build output out of the commit.
3. Commit with the packet ID and a short description. Run `git push` to the configured upstream. Keep history intact. If Git reports a missing upstream, a conflict, rejected push, or an authorization error, report the exact blocker and the local commit ID if available.
4. Report the commit ID and push result in chat. For a partial or blocked packet, report its status and any uncommitted work. Review and explicit owner approval still apply after a successful push.

## Handoff and stop

Update `PROGRESS.md` and complete the Git handoff, then send the product owner this summary in chat.

```text
Packet
Status (ready for review, blocked, or partial)
Implemented behavior and changed files
Verification commands and results
Fixes made and why, or None
Commit ID and push result, or blocker
Remaining checks, assumptions, or blockers
Inputs the next packet needs
```

Before sending the summary, check [the roadmap's lead engineer review checkpoints](../../ROADMAP.md#when-deepseek-should-alert-you-for-lead-engineer-review). At a checkpoint, begin the chat message with **Lead engineer review due** and record the same status in the packet's progress entry. Name the checkpoint, point to the relevant files and evidence, and ask the owner to take the summary to the lead engineer. Alert the owner as soon as a shared contract change or downstream blocker becomes clear and pause the affected work.

End your turn after the summary and wait for the product owner's explicit approval. At a review checkpoint, also wait for the owner to confirm that review is complete. Continue with the next packet in this same session only after the owner authorizes it. Apply any requested correction within the current packet, update its progress entry, and send an updated summary before waiting again.
