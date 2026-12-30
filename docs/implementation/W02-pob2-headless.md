# W02 - PoB2 headless execution probe

Date: 2026-12-29

Follow-up: the owner corrected the pin to the latest PoB2 (0.28.1) and latest game tree (1.0). This note records that follow-up; the earlier 0.28.0 / tree `0_3` probe was superseded.

## Pinned revision and runtime

- Upstream: `PathOfBuildingCommunity/PathOfBuilding-PoE2`, version `0.28.1` (the installed app auto-updated to this version; `changelog.txt` starts with `VERSION[0.28.1][2026/12/24]` and `manifest.xml` reports `0.28.1`).
- Runtime copy: `C:\Users\Niicholai\develop\pob2\v0.28.1\` (copied from the installed `Path of Building Community (PoE2)` directory, excluding its update cache).
- Runtime executable: `Path of Building-PoE2.exe`; Lua modules and data are under `Modules\`, `Data\`, `Classes\`, `TreeData\`, and `lua\`.
- `HeadlessWrapper.lua` and `_SimpleGraphic.def.lua` are not included in the installed/portable package. They were added from upstream `src/`; the wrapper content is unchanged from the `v0.28.0` tag source and matches the `dev` branch snapshot checked on 2026-12-29.
- The wrapper files start with `#@`; the plain LuaJIT build rejects that line, so the probe script strips `#@` when loading files through `dofile` and `loadfile`.
- LuaJIT: 2.1.1795877850 x64, built from official LuaJIT source commit `b82d612fe6d4d9901e63cb9fb9d7ddd201b03180`, at `C:\Users\Niicholai\develop\luajit\src\luajit.exe`. PoB2 ships `lua51.dll` but no standalone Lua executable.

## Build fixture and selected skill

- Source build: local PoB2 save `First Run Mage Skele.xml`, SHA-256 `893467238bcdb9363229408f0b8287aed25a32897ee9dd8db6bb088fa8aa0214`.
- PoB2 converted the fixture's passive tree from `treeVersion=0_3` to the current `treeVersion=1_0` using the engine's own conversion. The converted copy is `C:\Users\Niicholai\develop\pob2\fixtures\PSC W02 Probe 1_0.xml`, SHA-256 `cc7c65321146f39b629be5ad98bc82de9004a77ed5ac574ccfd836978e1aa030`.
- Build data: level 20 Witch/Lich, `targetVersion=0_1`, `treeVersion=1_0`, default configuration. The runtime's `GameVersions.lua` reports `latestTreeVersion=1_0` and `liveTargetVersion=0_1`.
- The build's original selected socket group 7 (`Skeletal Frost Mage`) is a minion skill. Its player output has `TotalDPS=0` and `ManaCost=nil`; its minion output is under `mainEnv.minion.output`.
- The baseline damage-and-mana case uses socket group 3 (`Essence Drain`, level 5, supports `Prolonged Duration I` and `Swift Affliction I`) in the converted fixture. `mainSocketGroup` is 3 in that copy.

## Repeatable command

From the clean runtime root:

```powershell
cd C:\Users\Niicholai\develop\pob2\v0.28.1
C:\Users\Niicholai\develop\luajit\src\luajit.exe F:\AI-Projects\poe-s-c\scripts\pob2\probe.lua C:\Users\Niicholai\develop\pob2\fixtures\PSC W02 Probe 1_0.xml 3
```

The optional third argument overrides `mainSocketGroup`; without it the XML attribute is used. The script is in `scripts/pob2/probe.lua`.

## Headless and desktop comparison

Desktop: installed PoB2 `0.28.1`, same converted XML and selected skill. Screenshot evidence is local at `C:\Users\Niicholai\develop\pob2\w02-desktop-0_28_1_1_0.png` (outside the repository).

| Metric | Headless output | Desktop display |
|---|---|---|
| Selected skill | `Essence Drain` (`mainSocketGroup=3`) | `Main Skill: Essence Drain` |
| Hit DPS | `TotalDPS=56.84375` | `Hit DPS: 56.8` |
| Average hit | `AverageHit=45.475` | `Average Hit: 45.5` |
| Mana cost | `ManaCost=12`, `ManaHasCost=true` | `Mana Cost: 12` |
| Mana cost per second | `ManaPerSecondCost=15` | `Mana Cost per second: 15.00` |
| Life / Energy Shield | `290` / `870` | `Total Life: 290` in sidebar |

- The same headless command was run twice as separate processes; the selected lines were identical both times.
- Desktop values match headless within the desktop's display rounding (one decimal for DPS and average hit, two decimals for mana cost per second).
- The desktop also displayed `Decay Inflicted/s: 18.4`; the chosen probe metrics are Hit DPS and Mana Cost. It showed the tree version as `1_0` with no older-tree warning.

## Available fields and resolved shape

- XML root: `PathOfBuilding2` with `Build`, `Import`, `Party`, `Tree`, `Notes`, `Skills`, `Calcs`, `TreeView`, `Items`, and `Config`.
- `Build` attributes include `level`, `className`, `ascendClassName`, `targetVersion`, `mainSocketGroup`, and `viewMode`.
- `Tree` contains `Spec` with `treeVersion`, `nodes`, `classId`, and `ascendClassId`.
- `Skills` contains `SkillSet` -> `Skill` -> `Gem`. Gem fields observed include `gemId`, `nameSpec`, `variantId`, `skillId`, `level`, `quality`, `enabled`, `count`, and `skillMinion`/`skillMinionSkill` for minion gems.
- Lua output is available at `build.calcsTab.mainOutput` (also `build.calcsTab.mainEnv.player.output`). Observed fields include `TotalDPS`, `CombinedDPS`, `AverageHit`, `ManaCost`, `ManaCostRaw`, `ManaHasCost`, `ManaPerSecondCost`, `Life`, `EnergyShield`, `Mana`, `ManaUnreserved`, and `Spirit`.
- Minion skills place minion stats at `build.calcsTab.mainEnv.minion.output`; the player output can show `TotalDPS=0` and no mana cost for the same selection.
- The selected skill group label is `build.skillsTab.socketGroupList[build.mainSocketGroup].displayLabel`; the resolved skill name/id is at `build.calcsTab.mainEnv.player.mainSkill.activeEffect.grantedEffect.name` and `.id`.

## Packaging and redistribution questions for R01

- Confirm the license of the PoB2 distribution, `SimpleGraphic.dll`, and the bundled third-party DLLs; review PoB2's `LICENSE.md` and any upstream/runtime notices.
- Confirm redistribution terms for the bundled game data (`Data`, `TreeData`, generated Lua data) and whether the alpha may ship the PoB2 data files.
- Include the gem-name table compiled into the app (`app/lib/src/guide/guide_gem_names.dart`) in the R01 distribution inventory; its documented source is PoB2 0.28.1 `Data/Gems.lua`, whose header credits the gem data to Grinding Gear Games.
- Decide whether to ship a standalone LuaJIT executable (and include its MIT notice) or invoke PoB's `lua51.dll`; PoB2 does not ship a headless Lua CLI.
- Confirm whether the headless helper files (`HeadlessWrapper.lua`, `_SimpleGraphic.def.lua`) and the `#@` header workaround are included in the packaged runtime or reimplemented in the adapter.
- Pin and disable PoB2's auto-updater in the shipped app; the installed 0.28.0 copy was automatically mutated toward 0.28.1 when the updater ran.
- Record the chosen game-tree policy for imported legacy builds; legacy builds must be converted to the latest tree `1_0` before calculation.
