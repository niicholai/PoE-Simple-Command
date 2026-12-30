# P06 - Compare and apply a gear replacement

Date: 2026-12-30

## Scope

Add selection, preview, application, and undo of one concrete replacement item in a chosen equipment slot through the shared planner command pipeline, including metric deltas, illegal-slot explanations, original-import reference preservation, and real pinned PoB2 verification.

## Files and behavior

- `app/lib/src/planner/gear_replacement_preview.dart`:
  - Added `GearSlotCategory`, slot-label classification, `ConcreteItemTemplate` (from imported `EquipmentSlot` or a concrete item template), `ReplaceGearEdit`, and `GearReplacementPreview`.
  - `PlannerPreviewService.previewGearReplacement` validates slot/category compatibility before any engine call, rejects same-item replacements, clones only the working revision/candidate XML, inserts a copied or concrete `<Item>` record with the candidate text (preserving source item child data such as `ModRange`), updates the candidate slot snapshot, and calculates baseline/candidate requests and metric deltas/warnings.
  - Illegal slot assignments explain the item category and target slot category, for example a weapon item cannot be assigned to `Helmet`.
- `app/lib/src/planner/planner_preview_contract.dart` and `planner_commands.dart`:
  - Generalized `PlannerCommand` to consume a verified `PlannerPreviewReview`; support and gear previews share the validated apply/history/undo path.
  - Candidate snapshot validation now checks equipment slots against candidate input XML in addition to selected skill groups.
- `app/lib/src/planner/mvp_workflow.dart` and `app/lib/src/ui/psc_mvp_screen.dart`:
  - Added gear slot/candidate selection, gear preview/discard/apply methods, and a `Gear replacement` panel with metric rows, warnings, apply/discard controls, and clear illegal-slot/calculation errors.
  - Applying a gear replacement edits only the working revision and keeps the imported reference snapshot intact; undo restores the previous working slot.
- `app/test/fixtures/pob2_gear_fixture.xml`: two concrete weapons plus an empty helmet for selection, illegal-slot, unchanged-metric, reference-preservation, and undo tests.
- Tests:
  - `app/test/planner/gear_replacement_preview_test.dart`: clone/delta, unchanged metrics, illegal slot before engine call, already-equipped rejection.
  - `app/test/planner/mvp_gear_workflow_test.dart`: preview/apply/undo and reference preservation, illegal-slot workflow explanation.
  - `app/test/mvp_gear_replacement_screen_test.dart`: dropdown preview/apply, imported-reference view, undo, illegal-slot error, and unchanged delta display.
  - `app/test/planner/gear_replacement_preview_real_test.dart`: opt-in real pinned PoB2 0.28.1 test matching baseline/candidate deltas with a concrete helmet replacement.

## Verification

- `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
- `flutter analyze` -> `No issues found!`.
- Focused P06 tests -> 9 passed (unit 4, workflow 2, widget 3).
- Real pinned PoB2 gear test -> passed: baseline `56.84375` DPS / `12` mana; candidate `100.98125` DPS / `18` mana; deltas `+44.1375` DPS / `+6` mana.
- Full `flutter test` without runtime env -> 162 passed, 11 skipped.
- Full `flutter test` with pinned PoB2 0.28.1 env -> 172 passed, 1 skipped (legacy-tree fixture env not set).

## Limits

- Concrete selection uses concrete items already present in the imported build; custom item field entry belongs to P07.
- Guide gear hints remain advisory and are not selectable as concrete items.
- The real pinned test uses a concrete rare helmet template (valid base/mods) to exercise a non-zero real gear delta; source-item copies preserve `ModRange` child data through XML replacement.
- Replacing an item that changes PoB2's item-granted skill ordering remains a broader skill-group identity concern for later skill editing.
