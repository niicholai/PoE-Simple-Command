# P05 - Parse guide files

Date: 2026-12-30

## Scope

Parse the GGG Build Planner `.build` JSON schema into a normalized guide recommendation model shared by Mobalytics and Maxroll exports. Preserve provider provenance, variant/name context, level ranges, passive guidance, skills and supports, and advisory inventory-slot hints while keeping missing and explicitly empty sections distinct.

## Files and behavior

- `app/lib/src/guide/guide_build_parser.dart` and `app/lib/guide.dart`:
  - Added `GuideBuildParser` with `importFile`, `parseJsonString`, and `parseDocument`.
  - Parses GGG Build Planner v1 fields: `name`, optional `author`/`link`/`description`/`ascendancy`/`variant`, `passives`, `skills`, and `inventory_slots`.
  - Supports both string and object entries for passives, skills, and supports; preserves `additional_text` markup as supplied; parses `level_interval` arrays and scalar shorthands (`N` -> `[N, 100]`); validates `weapon_set`, slot coordinates, and field types.
  - Infer provider from `link` (`mobalytics.gg` / `maxroll.gg`, exact host or dot-delimited subdomain) and exposes provenance, section coverage (`unavailable`, `empty`, `populated`), per-skill support-guidance status, and separate advisory `GuideGearHint` objects rather than concrete equipped items.
  - Rejects malformed JSON, invalid UTF-8, missing/empty required fields, invalid nested types, unsupported `version` values, unreadable files, and files over 2 MiB.
- `app/test/fixtures/guides/`:
  - Added public GGG, Maxroll, and Mobalytics `.build` artifacts plus a source/attribution README.
- `app/test/guide/guide_build_parser_test.dart`:
  - Covers leveling and endgame artifacts from both providers, the official GGG string-entry sample, scalar intervals, provider detection, missing vs empty sections, malformed inputs, unsupported versions, and file read/UTF-8/size boundaries.

## Observed provider coverage

| Provider / artifact | Passives | Skills (supports) | Inventory hints | Other observed fields |
| --- | --- | --- | --- | --- |
| Mobalytics campaign (`1.0`) | 30 (10 with `weapon_set`; no `level_interval` or `additional_text`) | 9 (13 supports; 2 skills omitted supports, 7 populated) | 13 (10 with intervals/text, 3 with `unique_name`) | name, link, ascendancy; no author/description/variant keys |
| Mobalytics Basic Setup variant (`0.5`) | 182 (53 with `weapon_set`; no `level_interval` or `additional_text`) | 10 (33 supports) | 15 (13 with intervals/text, 2 with `unique_name`) | name, author, link, ascendancy; no description/variant keys |
| Mobalytics endgame (`0.5`) | 189 (57 with `weapon_set`; no `level_interval` or `additional_text`) | 10 (35 supports) | 13 (7 with intervals, 8 with text, 5 `unique_name`) | name, author, link, ascendancy; no description/variant keys |
| Maxroll leveling (`1_0`) | 82 (all `[0, 100]`, all `additional_text`) | 10 (12 supports; 5 skills omitted supports, 5 populated) | section absent (`unavailable`) | name, author, link, ascendancy; no description/variant keys |
| Maxroll endgame (`1_0`) | 124 (all `[0, 100]`, all `additional_text`) | 13 (34 supports; 2 skills omitted supports, 11 populated) | 15 (all `[0, 100]`, all text, 3 `unique_name`, slot coordinates) | name, author, link, ascendancy; no description/variant keys |
| GGG official sample | 34 (25 strings, 9 objects with text) | 4 (8 supports: 6 strings, 2 objects) | 9 (text only, no intervals) | name, author, ascendancy; no link/description/variant/version |

## Verification

- `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed.
- `flutter analyze` -> `No issues found!`.
- Focused guide parser tests -> 13 passed.
- Full `flutter test` without runtime environment -> 141 passed, 10 skipped.

## Limits

- Parsing and normalized output only; file selection and guide display belong to P05B.
- Inventory slots remain advisory hints; `.build` files do not provide concrete equipped item stats, so they are not converted to `EquipmentSlot` or used for calculation.
- None of the provider artifacts carried a separate `variant` key; variant context is preserved in `name` (for example Maxroll `- Variant 1` and Mobalytics `Basic Setup`/`Endgame Setup`), while an explicit `variant` field is accepted when present.
- The retained Basic Setup and endgame Mobalytics fixtures are `0.5` exports; the campaign fixture is a `1.0` export, and all three parsed with the same GGG v1 schema as the Maxroll `1_0` exports.

## Lead engineer review

Reviewed `140a301`. Formatting, Flutter analysis, all 10 focused guide parser tests, and all 148 tests with pinned PoB2 0.28.1 passed. P05 needs three corrections before sign-off.

1. **Verify a Mobalytics campaign export.** The fixture named `mobalytics_leveling.build` is the Basic Setup variant of a guide whose author describes it as an endgame transition. Add a permitted campaign or league-starter `.build` export, test it, and record the observed per-section coverage. Relabel the existing Basic Setup fixture if retained. The campaign guide exposes a Build Planner download. [Existing guide](https://mobalytics.gg/poe-2/builds/animeprincess-coc-comet-stormweaver) · [Campaign guide](https://mobalytics.gg/poe-2/builds/animeprincess-stormweaver-sorc-league-starter)
2. **Match provider domains exactly.** I reproduced `https://maxroll.gg.example.org/guide` being classified as Maxroll and `https://notmobalytics.gg/guide` as Mobalytics. In `_providerFromLink`, match the exact provider hostname or a dot-delimited subdomain. Add regressions for the lookalikes and for valid provider domains and subdomains. [Guide parser](../../app/lib/src/guide/guide_build_parser.dart)
3. **Preserve missing support guidance.** The Maxroll leveling fixture omits `support_skills` for five skills. The parser currently produces the same empty list for omitted guidance and an explicit `[]`. Preserve unavailable, explicitly empty, and populated support guidance per skill in the normalized model. Test all three cases before P05B consumes that model. [Guide parser](../../app/lib/src/guide/guide_build_parser.dart)

### 2026-12-30 follow-up - P05 review corrections

- Added `app/test/fixtures/guides/mobalytics_campaign.build` (Act 1 `1.0` campaign export from the Mobalytics league-starter guide), renamed the prior fixture to `mobalytics_basic_setup.build`, and recorded campaign coverage (30 passives, 9 skills/13 supports, 13 inventory hints).
- `app/lib/src/guide/guide_build_parser.dart`: provider detection now requires an exact `mobalytics.gg` / `maxroll.gg` hostname or dot-delimited subdomain; `GuideSkill.supportSkillsStatus` distinguishes omitted, empty, and populated support guidance.
- Added regressions for the campaign artifact, lookalike and subdomain provider hosts, and all three support-guidance states.
- Verification: `dart format --output=none --set-exit-if-changed lib test` -> exit 0, 0 changed; `flutter analyze` -> `No issues found!`; focused guide parser tests -> 13 passed; full `flutter test` without runtime env -> 141 passed, 10 skipped.

### Lead engineer sign-off

P05 passed review on `3797f82`. The Act 1 Mobalytics fixture from the league-starter guide supplies 30 passive recommendations, 9 skills with 13 supports, and 13 inventory hints. The former leveling fixture is now labeled Basic Setup. Provider hostname tests cover exact domains, valid subdomains, and lookalike domains. The normalized model distinguishes unavailable, explicitly empty, and populated support guidance for each skill, including the five omitted support lists in the Maxroll leveling fixture.

Formatting, Flutter analysis, all 13 focused parser tests, and all 151 tests with pinned PoB2 0.28.1 passed. [P05B](02-planner.md#p05b-open-guide-recommendations-in-the-app) is ready for the owner's approval.
