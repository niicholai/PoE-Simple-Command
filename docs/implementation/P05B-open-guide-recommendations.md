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
- Variant text is shown from an explicit `variant` field when present; provider files that embed variant context in `name` retain it in the displayed guide name.
