# P03 - Add PoB2 share-code import

Date: 2026-12-30

## Scope

Add a verified PoB2 share-code input route to the character snapshot entry point. Codes are decoded and passed through the existing XML importer so the resulting snapshot, reference XML, and baseline calculator request match the matching XML file fixture. Invalid, unsupported, and oversized input preserves the active plan.

## Files and behavior

- `app/lib/src/planner/pob2_share_code.dart`:
  - Fixed the gzip decoder compile error by using `dart:io`'s `gzip.decoder`.
  - Added `Pob2ShareCodeDecoder` with URL-safe/standard Base64 normalization, optional padding, whitespace stripping, and zlib or gzip decompression.
  - Rejects empty codes, share links/gallery URLs, invalid characters, malformed padding/length, invalid UTF-8, and empty decoded output.
  - Enforces a 512 KiB input-character limit and a 4 MiB decoded-output limit with dedicated limit exceptions.
- `app/lib/src/planner/mvp_workflow.dart`:
  - Added `importShareCode` and the `pendingShareCode` workflow state so dirty share-code imports use the existing Save/Discard/Cancel plan-change decision before replacing the active plan.
  - Share-code imports decode to XML, call the existing `Pob2XmlImporter.importXml` path, preserve the active plan/history/preview on failure, and record the provenance source name as `PoB2 share code`.
  - Character snapshot source label now describes both PoB2 XML and share-code input.
- `app/lib/src/ui/psc_mvp_screen.dart`:
  - Added the `PoB2 share code` entry panel with a multiline code field and import action.
  - The pending-change prompt identifies a share-code import, and failed codes show the normal import error without clearing the active plan.
- `app/lib/planner.dart`: exports the share-code decoder.
- `app/README.md` documents XML/share-code entry and rejection behavior.
- Tests:
  - `app/test/planner/pob2_share_code_test.dart`: matching fixture decode, zlib/gzip/URL-safe/whitespace variants, malformed and unsupported input, and input/decoded-output limits.
  - `app/test/planner/mvp_share_code_test.dart`: equivalent XML/share-code snapshot and baseline request comparison, invalid/oversized preservation, and dirty share-code prompt/Cancel/Discard behavior.
  - `app/test/mvp_share_code_screen_test.dart`: paste-and-import through the character entry point, invalid-code preservation, and dirty import prompt/Cancel.
  - `app/test/fixtures/pob2_workflow_fixture.sharecode`: matching code derived from `pob2_workflow_fixture.xml`.

## Verification

- `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
- `flutter analyze` -> `No issues found!`.
- Focused share-code/source tests -> 20 passed.
- Full `flutter test` without runtime environment -> 104 passed, 10 skipped (real pinned-runtime tests remain opt-in).
- Baseline comparison used the deterministic stub calculator in workflow tests; no live PoB2 runtime was configured in this session.

## Limits

- Gallery URLs, account access, and PoB2 share links remain unsupported.
- The matching share-code fixture is derived from the existing workflow XML fixture; no personal/real share code was present in the workspace.
- Real pinned-runtime share-code import baseline remains covered by the existing opt-in runtime tests once the runtime environment is supplied.

## Lead engineer review

P03 commit `74a1d7e` needs two corrections before P04. Formatting, Flutter analysis, all 11 focused share-code tests, all 114 tests with the pinned PoB2 fixtures enabled, and the Windows release build passed on rerun. A separate workflow check encoded the pinned W02 XML as a share code and calculated both imports on PoB2 0.28.1. Both produced 56.84375 Hit DPS and 12 Mana Cost.

1. **Reject incomplete compressed streams.** I removed the last byte of the zlib stream from the pinned fixture's share code. The [decoder](../../app/lib/src/planner/pob2_share_code.dart) returned the full XML, and the workflow replaced the active plan without an error. Require a complete, valid compressed stream before handing XML to the importer, while keeping the output limit in effect during decoding. Add a regression for a truncated trailer that still yields parseable XML, and check that the plan, preview, and history survive the failed import. If gzip remains supported, check the same boundary for gzip. The decoder also accepts arbitrary trailing Base64 padding. Align the validation and tests with the documented padding rules.
2. **Tie the dirty-state prompt to the current import attempt.** With an edited plan, I submitted a valid code to open the Save/Discard/Cancel prompt, then submitted an invalid code. The [workflow](../../app/lib/src/planner/mvp_workflow.dart) displayed an import error and kept the first code queued beneath the same generic prompt. Clicking Discard imported the earlier code and cleared the active edits and history. Invalidate the old target when a new submission fails, or prevent a second submission while the first decision is pending. Add a widget regression that exercises the retry sequence and verifies that the earlier code cannot unexpectedly replace the plan.

### 2026-12-30 follow-up - P03 review corrections

- `app/lib/src/planner/pob2_share_code.dart`: complete-stream validation now checks zlib Adler-32/header and gzip CRC-32/size trailers after limited decoding, rejecting truncated or malformed streams before XML reaches the importer. Base64 padding now requires the exact standard padding count when present and rejects arbitrary trailing padding.
- `app/lib/src/planner/mvp_workflow.dart`: a failed share-code submission clears any earlier pending source/reopen/share-code target, so an invalid retry cannot leave the prior code queued for Discard or Save.
- Added regressions for truncated zlib/gzip trailers, arbitrary trailing padding, plan/preview/history preservation on truncated share-code failure, workflow retry clearing, and widget retry invalidation with plan/history preservation.
- Verification: `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed; `flutter analyze` -> `No issues found!`; focused share-code tests -> 16 passed; full `flutter test` without runtime env -> 109 passed, 10 skipped.

### Follow-up review of `df06a2b`

The invalid-retry correction passed, and the original truncated zlib and gzip cases now fail import. Formatting, Flutter analysis, all 16 focused tests, all 119 tests with the pinned PoB2 fixtures enabled, and the Windows release build passed on rerun. The pinned XML and share-code imports still produced 56.84375 Hit DPS and 12 Mana Cost.

**Require the zlib stream to consume the entire payload.** I appended a second copy of the four-byte zlib trailer to the pinned fixture's share code. Import accepted the extra bytes and replaced the active plan without an error. The decoder stops at the first stream end, while the completion check compares the last four bytes of the supplied payload. That check can therefore validate bytes outside the stream. Validate stream completion and consumed input at the same boundary, while retaining the decoded-output limit. Add a regression that rejects a valid zlib stream with a duplicated trailer and preserves the active plan. This is the remaining correction before P04.

### 2026-12-30 follow-up - complete stream boundary correction

- `app/lib/src/planner/pob2_share_code.dart`: completion validation now finds the earliest valid zlib/gzip stream boundary by checking each matching trailer candidate with the bounded decoder and requires that boundary to equal the full payload length. Trailing duplicate trailers and other excess bytes are rejected without bypassing the decoded-output limit.
- Added regressions for duplicated zlib/gzip trailers and for preserving the active plan, preview, and history when a duplicated zlib trailer is submitted.
- Verification: `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed; `flutter analyze` -> `No issues found!`; focused share-code tests -> 18 passed; full `flutter test` without runtime env -> 111 passed, 10 skipped.

### Lead engineer sign-off

P03 passed review on `4d55a97`. The duplicate-trailer reproduction now reports an import error and preserves the active plan. The focused regressions also verified preview and undo history preservation, truncated zlib and gzip rejection, and clearing a pending import on an invalid retry.

An independent workflow check used the pinned W02 XML and a share code encoded from the same file. PoB2 0.28.1 returned 56.84375 Hit DPS and 12 Mana Cost for both imports. Formatting, Flutter analysis, all 18 focused tests, all 121 tests with the pinned runtime enabled, and the Windows release build passed.

[P04, Show character gear and skill groups](02-planner.md#p04-show-character-gear-and-skill-groups), is ready for the owner's approval.
