# W06 - PoB2 XML importer

Date: 2026-12-29

## Scope

This packet adds a PoB2 XML (`PathOfBuilding2`) file importer that maps the verified W02 fixture shape into the W05 planner state. It does not import share codes, `.build` guides, or edit builds.

## Files and mapping

- Added `xml: ^6.6.1` to `app/pubspec.yaml` for XML parsing (resolved from the local pub cache).
- Added `app/lib/src/planner/pob2_xml_importer.dart`, exported from `app/lib/planner.dart`:
  - `Pob2XmlImporter.importXml(...)` parses the exact input text and returns a `Pob2ImportResult` with an `ImportedReference`, stable `selectedSkillGroupId`, and provenance; `importFile(...)` reads a local file and uses its basename as `sourceName`.
  - `Build` -> `CharacterDetails` (`level`, `className`, `ascendancyName`, `targetVersion`) and selected skill group ID from `mainSocketGroup`.
  - `Items` -> active `ItemSet` slots with stable position IDs (`slot-1`, `slot-2`, ...), display labels from the slot `name`, and item identity/name/text from `<Item>` entries. Empty slots (`itemId="0"`) remain empty; unresolved item references mark gear coverage partial.
  - `Skills` -> active `SkillSet` groups with stable index IDs (`skill-group-1`, ...), display labels from `label` or the active gem name, active/support roles classified from verified PoB2 gem identities (`SkillGem*`/`Support*` game IDs and support variant IDs; `EnemyExplode` verified as a non-gem active skill), and stable gem IDs from `gemId`/`skillId`. Original skill group indices are preserved; a group with zero or multiple identified active skills is omitted and marks skills coverage partial, and unknown gem roles also mark coverage partial.
  - `Tree` -> selected `Spec` passive node IDs and `treeVersion`.
  - `Config` -> recorded presence/coverage; configuration fields stay in the exact original XML input used by the calculator.
  - Preserves the exact original XML in the reference `BuildInput`; any invalid XML, wrong root, or missing `Build` throws `Pob2ImportException`.
- Source coverage per section: `available` (present and mapped/preserved), `partial` (present but incomplete or an entry could not be mapped), `unavailable` (absent). `SourceImportStatus` is `complete` only when all sections are `available`; otherwise `partial`.
- Added synthetic fixtures `app/test/fixtures/pob2_import_fixture.xml` and `app/test/fixtures/pob2_import_partial_fixture.xml`, unit tests `app/test/planner/pob2_xml_importer_test.dart`, and opt-in real fixture tests `app/test/planner/pob2_xml_import_real_test.dart`.

## Verification

- `flutter test test/planner/pob2_xml_importer_test.dart` -> 3 passed: full fixture field mapping and exact input preservation; partial coverage/unavailable sections with the selected absent skill group rejected; malformed XML, wrong root, missing `Build`, and missing file rejected while the current plan remained unchanged.
- Real fixture tests with `PSC_POB2_RUNTIME`, `PSC_POB2_LUAJIT`, and `PSC_POB2_BUILD_XML` set: `flutter test test/planner/pob2_xml_import_real_test.dart` -> 2 passed. The pinned `PSC W02 Probe 1_0.xml` fixture imported as level 20 Witch/Lich, 29 equipment slots, 10 skill groups with selected group 3 (`Essence Drain` + `Prolonged Duration I` / `Swift Affliction I`), tree `1_0`, and all sections available. Evaluating the imported working revision through `ProcessCalculatorEngine.pob2` returned `totalDps=56.84375` measured `dps` and `manaCost=12` measured `mana` for scenario `Pinnacle` / `82`.
- `dart format --output=none --set-exit-if-changed lib test` -> 0 changed.
- `flutter analyze` -> `No issues found!`.
- Full `flutter test` with the real fixture environment variables -> 31 passed at the original W06 handoff (later W06 correction results below).

## W06 correction - gem role identification

- Added `app/lib/src/planner/pob2_gem_role.dart` with `classifyPob2GemRole` using verified PoB2 identities/role metadata: support if the game ID basename starts `Support` or the variant ends `Support<digits>`, active if the game ID basename starts `SkillGem` or the skill ID is the verified non-gem active `EnemyExplode`, otherwise unknown. This convention was checked against all 1,246 entries in the pinned PoB2 `Data/Gems.lua` with no role mismatches.
- `Pob2XmlImporter` now selects the unique verified active gem per group regardless of XML order and collects verified supports separately, keeping original group indices. A group whose active skill cannot be identified (zero or multiple active gems) is omitted and skills coverage is partial; unknown gem roles mark coverage partial.
- Added fixtures `pob2_import_reordered_fixture.xml` and `pob2_import_unverified_role_fixture.xml` and tests in `app/test/planner/pob2_xml_importer_test.dart` and `app/test/planner/pob2_xml_import_real_test.dart`.
- Verification:
  - `flutter test test/planner/pob2_xml_importer_test.dart` -> 5 passed, including support-before-active mapping (`Essence Drain` active, `Prolonged Duration I` + `Swift Affliction I` supports, selected group 3) and an unverified-role group omitted with skills coverage partial while later indices stay unchanged.
  - Real fixture test (`flutter test test/planner/pob2_xml_import_real_test.dart` with runtime env vars) -> 3 passed; the reordered copy of the pinned XML imported `Essence Drain` as active with both supports and evaluated through the calculator at `totalDps=56.84375`, `manaCost=12`, matching PoB2.
  - Full `flutter test` with real fixture env vars -> 39 passed; `dart format --output=none --set-exit-if-changed lib test` -> 0 changed; `flutter analyze` -> `No issues found!`.

## Limits

- PoB2 XML only; share codes and Mobalancer/Maxroll `.build` imports remain later packets.
- Item text is preserved as text; structured item modifier parsing and gear editing remain later work.
- Configuration section is recorded as coverage and preserved through the original XML rather than typed config fields; scenario validation stays in the calculator adapter.
- No change to the W03 calculator contract or W04 process adapter.
