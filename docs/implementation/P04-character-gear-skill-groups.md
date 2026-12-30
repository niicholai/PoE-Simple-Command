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

## Lead engineer review

Reviewed P04 commit `ce9e6c7` with the current Windows workspace at `9eece7e`. Formatting, Flutter analysis, all five focused P04 tests, all 127 tests with pinned PoB2, and the Windows release build passed. With the pinned fixture on PoB2 0.28.1, I selected Skeletal Warrior, group 2, and ran the support preview. Both calculator replies reported group 2.

P04 needs three corrections before P05.

1. **Protect the saved skill selection on Reopen.** I saved group 3, selected group 1, and clicked Reopen on the same save. [Dirty tracking](../../app/lib/src/planner/mvp_workflow.dart) still reported the plan as clean. Reopen silently restored group 3. The selected group is persisted by the save codec, so include it in the clean-state comparison and preserve the existing Save, Discard, or Cancel flow. Test that selection-only changes prompt before Reopen or source switching, and that returning to the saved group clears that change.
2. **Let players inspect gear when no skill group is available.** Removing the Skills section from a build left two gear slots readable in the [XML importer](../../app/lib/src/planner/pob2_xml_importer.dart). The character workflow rejected the whole import with “No usable selected skill group was found.” Let valid partial snapshots open with no comparison skill, show the imported gear and unavailable skill section, and disable comparison until a supported skill is selected. Cover absent and known-empty skill data. Keep existing named saves readable.
3. **Distinguish an unknown slot from a known-empty slot.** In a fixture with an equipped weapon and an explicitly empty helmet, I removed the weapon slot's `itemId`. The importer returned no item ID for both slots and reported gear coverage as available. The [gear screen](../../app/lib/src/ui/psc_mvp_screen.dart) consequently labeled both empty. Preserve an explicit empty marker as empty and show missing slot content as unavailable or unknown with partial coverage. Cover both states in the same fixture and keep them distinct after save and reopen.

### 2026-12-30 follow-up - P04 review corrections

- `app/lib/src/planner/mvp_workflow.dart`: clean state now includes the selected skill group, so selection-only changes prompt through Save/Discard/Cancel before Reopen and source switching and revert to clean when the saved group is reselected.
- `app/lib/src/planner/planner_state.dart`, `planner_commands.dart`, `support_replacement_preview.dart`, and `app/lib/src/ui/psc_mvp_screen.dart`: `selectedSkillGroupId` is optional so valid partial snapshots with absent or known-empty skills open for gear inspection, show the correct unavailable/empty skill state, and disable comparisons until a usable group is selected.
- `app/lib/src/save/planner_save_codec.dart`: saves encode and restore optional skill selection and persist `itemUnavailable` for slots; older save documents without the new optional slot field remain readable.
- `app/lib/src/planner/pob2_xml_importer.dart`: explicit `itemId="0"` remains a known-empty slot; missing or unresolved slot item content is marked unavailable with partial gear coverage.
- Added fixtures `pob2_import_no_skills_fixture.xml`, `pob2_import_empty_skills_fixture.xml`, and `pob2_import_unknown_slot_fixture.xml`, plus importer, workflow, widget, and save/reopen regressions for all three corrections.
- Verification: `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed; `flutter analyze` -> `No issues found!`; focused P04/save/importer tests -> 27 passed; full `flutter test` without runtime env -> 126 passed, 10 skipped.

### Follow-up lead engineer review

Reviewed `ba4ed50`. Formatting, Flutter analysis, all 136 tests with the pinned PoB2 0.28.1 runtime, and the Windows release build passed. The suite covers selection-only dirty prompts, gear inspection with absent or empty skills, and save/reopen with an unknown slot beside an explicitly empty slot.

Two additional cases reproduced with the workflow fixture.

1. An equipped slot can point to an item record with no readable contents. Replacing item 5 with `<Item id="5"/>` kept the weapon's item ID, but the importer reported gear coverage as available and set `itemUnavailable` to false. The inspection UI showed that the item details were unavailable. Mark that slot unavailable and gear coverage partial in the importer, then verify that the state survives save and reopen.
2. Removing `state.selectedSkillGroupId` from a complete save reopened it with no comparison skill, even though the saved snapshot still had three usable groups. The encoder always writes the key. Keep it required on read, allow an explicit null, and test that a missing key is rejected while saves with an explicit null still reopen for inspection.

### 2026-12-30 follow-up - P04 re-review corrections

- `app/lib/src/planner/pob2_xml_importer.dart`: equipped slots pointing at item records with no readable name/text are now marked `itemUnavailable` and downgrade gear coverage to partial.
- `app/lib/src/save/planner_save_codec.dart`: `state.selectedSkillGroupId` is required on read, accepts an explicit null, and rejects saves missing the key.
- Added `app/test/fixtures/pob2_import_empty_item_fixture.xml` plus importer and save/reopen regressions for empty item records, missing selection keys, and explicit-null selection saves.
- Verification: `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed; `flutter analyze` -> `No issues found!`; focused importer/save tests -> 19 passed; full `flutter test` without runtime env -> 128 passed, 10 skipped.

### Lead engineer sign-off

P04 passed review on `63a1491`. An equipped slot with an unreadable item retains its item ID, reports unavailable details and partial gear coverage, and preserves that state after save and reopen. The save codec rejects a missing selection key and accepts an explicit null for plans with no comparison skill selected.

Formatting, Flutter analysis, all 138 tests with pinned PoB2 0.28.1, and the Windows release build passed. [P05](02-planner.md#p05-parse-guide-files) is ready for the owner's approval.
