# P04 - Show character gear and skill groups

Date: 2026-12-30

## Scope

Add inspection of equipped gear, item stats, active skill groups, and their associated supports for imported and working snapshots. Let the player choose the working skill group used for comparisons, and distinguish empty slots from unavailable item data and partial or unavailable sections.

## Files and behavior

- `app/lib/src/planner/mvp_workflow.dart`:
  - Added `selectSkillGroup`, preserving the plan instance/reference/working snapshot, rebuilding support choices for the selected group, and clearing any stale preview.
  - Partial imports whose requested `mainSocketGroup` is missing now fall back to the first available imported skill group; imports with no usable group still fail with an import error.
- `app/lib/src/ui/psc_mvp_screen.dart`:
  - Added the `Character gear and skill groups` panel with Working plan and Imported reference views.
  - Displays section coverage labels (`Gear data`, `Skills data`), equipped slots with expandable item text, empty-slot status, unavailable-item status, active skill groups, and each group's supports.
  - Added per-group `Use for comparisons` controls and selected-group styling.
- `app/README.md` documents the inspection panel and skill-group selection.
- Tests:
  - `app/test/planner/mvp_skill_group_selection_test.dart`: partial-fixture fallback group selection, valid/invalid group selection, choice rebuilding, and preview context using the selected group.
  - `app/test/mvp_character_inspection_screen_test.dart`: complete fixture gear/item expansion and labeled views, partial fixture unavailable item data, and selecting group 1 before a W07 preview.

## Verification

- `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
- `flutter analyze` -> `No issues found!`.
- Focused P04 tests -> 5 passed.
- Full `flutter test` without runtime environment -> 116 passed, 10 skipped.

## Limits

- Inspection only; gear edits and guide-provider formats remain later packets.
- Item stats display the normalized imported item text; no item stat parser is introduced.
- Partial fixtures with a missing requested skill group select the first available imported group and preserve the partial coverage status.
