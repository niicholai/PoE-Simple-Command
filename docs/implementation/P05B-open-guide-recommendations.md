# P05B - Open guide recommendations in the app

Date: 2026-12-30

## Scope

Connect the source selector and file picker to the P05 guide parser, display normalized guide recommendations with provenance and explicit missing/empty states, and retain the existing dirty-state Save/Discard/Cancel switching behavior.

## Files and behavior

- `app/lib/src/planner/mvp_workflow.dart`:
  - Enabled `PlannerSourceOption.guideFile`, added optional `pickGuideFile`, and carried `guideRecommendation`/`guidePath` in `MvpWorkflowState`.
  - `requestSourceSwitch` now imports guide files through `GuideBuildParser`; successful guide import replaces the active plan with the guide recommendation, while cancelled pickers and malformed/unreadable files preserve the active plan or guide. Dirty plans still route through Save/Discard/Cancel.
- `app/lib/src/platform/file_selector_pob2_file_picker.dart`: added `.build` guide file selection.
- `app/lib/src/ui/psc_mvp_screen.dart`:
  - Added guide source and recommendation panels showing provider/provenance, variant/name, author/link/description/ascendancy, level context, section coverage, skills and support guidance (omitted/empty/populated states), passive guidance, and advisory inventory hints.
  - Header and source status reflect loaded guide recommendations; recommendation hints are explicitly labeled advisory rather than concrete equipped items.
- `app/test/fixtures/guides/partial_guide.build`: partial fixture for unavailable/empty/missing display states.
- Tests:
  - `app/test/planner/mvp_guide_workflow_test.dart`: provider guide imports, partial section states, and dirty-plan prompt/failed-import preservation.
  - `app/test/mvp_guide_screen_test.dart`: both provider fixtures through source selection, partial guide states, and invalid file preserving the active guide.
  - Updated P02 source option tests for the now-enabled guide file route.

## Verification

- `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
- `flutter analyze` -> `No issues found!`.
- Focused P05B workflow/widget tests -> 6 passed; P05B plus source-switch regressions -> 27 passed.
- Full `flutter test` without runtime environment -> 147 passed, 10 skipped.

## Limits

- Guide recommendations are inspection-only; no working plan or save is created from a guide file.
- Concrete gear candidates cannot yet be routed into comparison because gear comparison is added in P06.
- Variant text is shown from an explicit `variant` field when present; provider files that embed variant context in `name` retain it in the displayed guide name and omit the missing-variant row.
- Skill/support display names come from a lookup generated from the pinned PoB2 0.28.1 `Data/Gems.lua`; unknown IDs fall back to their raw metadata ID. Build Planner markup is rendered as plain readable text in the UI while raw guidance remains in the normalized model.

## Lead engineer review

Reviewed `6fcd3f8`. Formatting, Flutter analysis, all 157 tests with pinned PoB2 0.28.1, and the Windows release build passed. The provider fixtures open through the source selector in widget tests. A temporary widget probe also opened actual malformed JSON and an unsupported-version guide. Each displayed its own error and preserved the active guide. The probe used an injected file picker.

1. **Make the recommendations readable.** Open `maxroll_endgame.build`. The first skill is titled `Metadata/Items/Gem/SkillGemPlayerDefault1HSword`, which the pinned PoB2 data identifies as Sword Slash. Supports are also shown as metadata paths. Passive and gear notes expose literal Build Planner markup, for example `<b>{<m>{Allocation Step #1}}`. Show verified display names when available, retain unknown IDs as a fallback, and render advice as readable text with either supported styling or a plain-text presentation. Keep the source IDs and raw guidance in the normalized model. Verify nested markup and a real skill and support with both provider fixtures. [Guide cards](../../app/lib/src/ui/psc_mvp_screen.dart)
2. **Avoid contradicting variant information in the title.** The Maxroll endgame guide name ends with `Variant 1`, while the source panel immediately reports `Variant` as `Not supplied`. Show an explicit variant when present and avoid the missing-variant row when the guide name already carries the context. Cover the Maxroll fixture and an explicit variant field in widget tests. [Guide source panel](../../app/lib/src/ui/psc_mvp_screen.dart)
3. **Identify the file type while opening a guide.** Select the guide source with a pending picker. The busy banner reports `Importing PoB2 file...`. Use guide-specific or source-neutral copy, and verify the guide path while the picker is pending. [Busy banner](../../app/lib/src/ui/psc_mvp_screen.dart)

The checked-in widget test titled `invalid guide file preserves the active guide view` currently selects a nonexistent path and checks the read error. Add coverage for malformed contents and unsupported versions through that same route, so the two outcomes verified by the temporary probe stay covered.

### 2026-12-30 follow-up - P05B review corrections

- Added pinned-PoB2 gem display-name lookup and Build Planner markup renderer; skill/support cards use verified names with raw-ID fallback, and passive/gear/skill guidance renders readable plain text. Raw IDs and markup remain in the normalized model.
- Source panel now shows an explicit variant when supplied and omits the missing-variant row when the guide name already carries variant context; added Maxroll fixture and explicit-variant widget coverage.
- Changed the busy banner to source-neutral `Importing source...` and added pending-picker coverage verifying the guide path after completion.
- Added malformed JSON and unsupported-version widget regressions preserving the active guide view, plus presentation-helper tests.
- Verification: `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed; `flutter analyze` -> `No issues found!`; focused P05B/presentation tests -> 18 passed; full `flutter test` without runtime env -> 153 passed, 10 skipped.

### Follow-up lead engineer review

Reviewed `a7584a2`. Formatting, Flutter analysis, all 18 focused tests, all 163 tests with pinned PoB2 0.28.1, and the Windows release build passed. The focused tests verified real gem names from both providers, unknown-ID fallback, nested markup, variant display, the pending guide picker, and preservation of the active guide after malformed and unsupported-version files.

**Preserve literal comparisons when removing formatting.** Calling `renderGuideMarkup('Keep life < 50% before <red>{using a flask}.')` returns `Keep life using a flask.`. The renderer treats the first literal `<` and everything up to the later tag's closing `>` as one opening tag. It should return `Keep life < 50% before using a flask.`. Recognize only a supported Build Planner opening tag at the current position, and add a regression that combines a literal comparison with a subsequent formatting tag. Keep the existing nested and RGB tag cases passing. [Markup renderer](../../app/lib/src/guide/guide_markup.dart)

For the R01 distribution inventory, include the gem-name table compiled into the app. Its documented source is PoB2 0.28.1 `Data/Gems.lua`, whose header credits the gem data to Grinding Gear Games. [Gem-name lookup](../../app/lib/src/guide/guide_gem_names.dart)

### 2026-12-30 follow-up - literal markup comparison correction

- `app/lib/src/guide/guide_markup.dart`: markup rendering now recognizes only supported Build Planner tags at the current position (style/color tags plus bounded `rgb(...)`), preserving literal comparisons such as `< 50%` and unknown angle-bracket text before later formatting tags.
- Added regression assertions covering literal comparison text plus subsequent color tag and unknown angle-bracket text; existing nested/RGB cases remain covered.
- Recorded the compiled gem-name table and its PoB2 0.28.1 `Data/Gems.lua` / Grinding Gear Games attribution in the R01 packaging questions in `docs/implementation/W02-pob2-headless.md`.
- Verification: `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed; `flutter analyze` -> `No issues found!`; focused markup/guide tests -> 9 passed; full `flutter test` without runtime env -> 153 passed, 10 skipped.

### Second follow-up lead engineer review

Reviewed `2d0ec3d`. The literal comparison reproduction now returns `Keep life < 50% before using a flask.`. Unknown angle-bracket text is preserved, and the nested and RGB tests pass. The compiled gem-name table is recorded for the R01 distribution inventory.

**Restore the documented Unique color tag.** The new allowlist omits `unique`. In a direct renderer probe, `Prefer <unique>{Kalandra's Touch}.` remained unchanged. Before this correction it rendered as `Prefer Kalandra's Touch.`. Recognize the `unique` tag and add a regression that strips it while preserving a nearby literal comparison. The official Build Planner color table includes `unique`. [GGG format reference](https://www.pathofexile.com/developer/docs/game#build-planner) · [Markup renderer](../../app/lib/src/guide/guide_markup.dart)

Formatting, Flutter analysis, all 9 focused tests, all 163 tests with pinned PoB2 0.28.1, and the Windows release build passed.

### 2026-12-30 follow-up - Unique markup tag correction

- `app/lib/src/guide/guide_markup.dart`: restored the documented `unique` color tag to the supported-tag allowlist.
- Added a regression rendering `Keep life < 50% and prefer <unique>{Kalandra's Touch}.` as `Keep life < 50% and prefer Kalandra's Touch.`, preserving the literal comparison and stripping the tag.
- Verification: `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed; `flutter analyze` -> `No issues found!`; focused presentation test -> 2 passed; full `flutter test` without runtime env -> 153 passed, 10 skipped.

### Lead engineer sign-off

P05B passed review on `31713c2`. The renderer strips the restored `unique` tag and preserves the preceding literal comparison. A direct probe checked all 22 documented tag forms with that same comparison. Formatting, Flutter analysis, all 9 focused tests, all 163 tests with pinned PoB2 0.28.1, and the Windows release build passed.

[P06](02-planner.md#p06-compare-and-apply-a-gear-replacement) is ready for the owner's approval.
