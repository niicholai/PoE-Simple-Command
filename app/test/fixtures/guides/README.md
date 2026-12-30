# Guide build fixtures

These public `.build` files exercise the GGG Build Planner JSON format without personal account data.

- `ggg_official_titan.build`: GGG developer documentation example, retrieved from `poe2-tools/poe2-build-planner` (`Builds/sample.build`).
- `maxroll_leveling.build`, `maxroll_endgame.build`: Maxroll export fixtures from `zhnpeng/WebPoB` (`fixtures/poe2-build-planner/`, Apache-2.0).
- `mobalytics_basic_setup.build`, `mobalytics_endgame.build`: Mobalytics export fixtures from `Ericson3100/poe2-build-planner-agent` (`guides/coc-comet-animeprincess/`, MIT); the Basic Setup file is retained as a non-campaign variant.
- `mobalytics_campaign.build`: Act 1 campaign variant exported from the public Mobalytics Build Planner guide `animeprincess-stormweaver-sorc-league-starter`.

Fixtures keep their original public author/link metadata so parser tests can verify provider provenance detection.

- `partial_guide.build`: synthetic partial guide fixture for explicit missing and empty section display states.
- `explicit_variant_guide.build`, `malformed_guide.build`, `unsupported_version_guide.build`: synthetic fixtures for variant display and import error paths.
