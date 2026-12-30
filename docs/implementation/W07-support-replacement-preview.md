# W07 - Support replacement preview

Date: 2026-12-29

## Scope

This packet adds a typed replace-support preview that targets a specific planner revision, clones that revision into a candidate with one support gem replaced, evaluates baseline and candidate against the same selected skill and scenario, and returns measured deltas and warnings. It does not apply edits, add general gem editing, or add undo history.

## Files and behavior

- `app/lib/src/planner/support_replacement_preview.dart`, exported from `app/lib/planner.dart`:
  - `SupportGemTemplate` describes an engine-supported support gem (`gemId`, `displayName`, `skillId`, `variantId`, level, quality, enabled) and can be created from an imported `SkillGemSnapshot` or converted back for candidate snapshot state.
  - `ReplaceSupportEdit` identifies the target skill group, the existing support ID to replace, and the replacement template.
  - `PlannerPreviewService.previewSupportReplacement(...)` validates the target skill group/support and replacement, clones the target revision into a new candidate revision with stable IDs and parent linkage, updates the selected `Skill` group's support `Gem` in the stored XML, and updates the candidate snapshot's support list. The target revision, working revision, reference revision, and their XML snapshots are never modified.
  - Baseline and candidate `CalculatorRequest`s use the same selected skill group, scenario, engine, and game-data versions; only the candidate input XML and revision ID differ.
  - Returns `SupportReplacementPreview` with baseline/candidate replies, a `MetricDelta` per metric (baseline result, candidate result, and delta only when both are measured), and typed `PreviewWarning` entries for missing-input or unsupported metrics.
  - Rejects missing skill groups, missing support targets, replacing a support with itself, an already-present replacement support, and malformed stored XML with `PlannerPreviewException`.
- `SkillGemSnapshot` now retains the optional engine `gemId`/`skillId` attributes for replacement templates; the importer fills them.
- Tests:
  - `app/test/planner/support_replacement_preview_test.dart`: stub-engine tests for baseline/candidate requests and deltas, candidate clone/original preservation, candidate XML re-import, warning/no-delta behavior, invalid targets, and explicit target revision.
  - `app/test/planner/support_replacement_preview_real_test.dart`: opt-in real pinned-runtime test.

## Verification

Controlled preview tests: `flutter test test/planner/support_replacement_preview_test.dart` -> 4 passed.

Real pinned-runtime preview (`PSC_POB2_RUNTIME`, `PSC_POB2_LUAJIT`, `PSC_POB2_BUILD_XML` set): `flutter test test/planner/support_replacement_preview_real_test.dart` -> 1 passed.

- Imported fixture: `PSC W02 Probe 1_0.xml` (PoB2 `0.28.1`, tree `1_0`), selected skill group `3` (`Essence Drain`), scenario `Pinnacle` / `82`.
- Replacement: replace support `Prolonged Duration I` (`Metadata/Items/Gems/SupportGemPersistence`) with `Multishot I` (`Metadata/Items/Gems/SupportGemScattershot`, `SupportMultishotPlayer`, `MultishotSupport`), taken from the fixture's imported support snapshot.
- Preview values:

| Metric | Baseline | Candidate | Delta |
|---|---|---|---|
| `totalDps` | `56.84375` measured dps | `29.425` measured dps | `-27.41875` |
| `manaCost` | `12` measured mana | `10` measured mana | `-2` |

- Run order: preview baseline, preview candidate, then the same baseline request again after the candidate; the repeated baseline reply was identical (`toJsonString()` equality), with no leaked runtime state.
- Working and reference input XML remained unchanged; candidate snapshot supports are `Multishot I`, `Swift Affliction I` with active skill `Essence Drain`.
- PoB2 desktop before/after comparison on the same pinned fixture (local screenshots outside the repo):
  - Before: `C:\Users\Niicholai\develop\pob2\w07-desktop-before.png` (review JPG `w07-desktop-before-review.jpg`) shows `Essence Drain`, Hit DPS `56.8`, Mana Cost `12`, Mana Cost per second `15.00`, Version `0.28.1`.
  - After: `C:\Users\Niicholai\develop\pob2\w07-desktop-after.png` (review JPG `w07-desktop-after-review.jpg`) shows `Essence Drain`, Hit DPS `29.4`, Mana Cost `10`, Mana Cost per second `10.00`, Version `0.28.1`.
  - Desktop display rounding matches the preview (`56.84375` -> `56.8`, `29.425` -> `29.4`), and mana values match exactly.
- `dart format --output=none --set-exit-if-changed lib test` -> 0 changed.
- `flutter analyze` -> `No issues found!`.
- Full `flutter test` with real fixture env vars -> 36 passed.

## Limits

- One support replacement preview only; no apply, undo, general gem editing, or UI wiring (W08 and Phase 2).
- Gem compatibility is determined by PoB2 evaluation; the preview does not independently validate game-specific support eligibility beyond the engine result and structural target checks.
- PoB2 desktop screenshots and personal fixture paths stay local and outside version control.
- For W08, label this fixture's reported damage metric **Hit DPS** to match the PoB2 desktop display; this test establishes parity for that metric.

## W07 correction - bind edit and results to the selected group

- `PlannerPreviewService.previewSupportReplacement` now rejects an edit whose `skillGroupId` differs from `state.selectedSkillGroupId` before any engine call.
- Candidate XML support lookup uses the shared `pob2_gem_role.dart` identity and role rules: only gems classified as `Pob2GemRole.support` are considered, and they are matched by `pob2GemIdentity` rather than position. Reordered active/support gems remain intact.
- Default candidate revision IDs now use a content SHA-256 fingerprint of the candidate XML (`<target>-candidate-<16 hex>`), so differing candidate inputs from the same working revision receive distinct revision IDs. Added the `crypto: ^3.0.8` dependency (resolved offline).
- Added tests for cross-group rejection before engine calls, distinct IDs for enabled/disabled replacements from the same revision, and replacement in the reordered fixture (synthetic and real pinned XML). The real pinned comparison, baseline isolation, warnings, and full suite were rerun.
- Verification: `flutter test test/planner/support_replacement_preview_test.dart` -> 7 passed; real preview tests -> 2 passed; full `flutter test` with real fixture env vars -> 43 passed; formatting unchanged; `flutter analyze` clean.
