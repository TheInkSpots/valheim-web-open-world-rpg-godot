# Valheim: Web Edition — 3D Model Checklist

> Tracks every 3D model in [char_obj_map.md](file:///Users/momo1971/valheim-web-open-world-rpg-godot/doc/design/char_obj_map.md) across `blender_scripts/` → `assets/models/**/*.glb` → Godot scene wiring.
>
> Legend:
> - `[x]` Built in Blender, exported `.glb`, imported & **wired into Godot**
> - `[◐]` Built in Blender, exported `.glb`, imported into Godot (**ready for runtime socket / UI / zone swap**)
> - `[~]` Reuses an existing rigged `.glb` with scale/tint
> - `[ ]` Not built yet

---

## 1. Characters & Avatars
- [x] `viking` — `assets/models/characters/viking.glb` (`build_characters.py`, rigged)
- [~] `remote_viking_avatar` — reuses `viking.glb` with per-peer tint

## 2. Biome Creatures, Tameables, Minions & Dummy
- [x] `skeleton_minion` — `assets/models/creatures/skeleton_minion.glb` (`build_creatures.py`)
- [x] `boar` *(tameable)* — `assets/models/creatures/boar.glb` (`build_creatures.py`)
- [x] `wolf` *(tameable)* — `assets/models/creatures/wolf.glb` (`build_creatures.py`)
- [x] `lox` *(tameable/rideable)* — `assets/models/creatures/lox.glb` (`build_creatures.py`)
- [~] `skeleton` — shares `skeleton_minion.glb`
- [~] `piglet` / `wolf_cub` / `lox_calf` — reuse adult rigs scaled `0.5×`
- [x] `greyling` — `assets/models/creatures/greyling.glb` (`build_creatures_extra.py`, shared humanoid anims)
- [x] `neck` — `assets/models/creatures/neck.glb` (`build_creatures_extra.py`, shared quadruped anims)
- [x] `deer` — `assets/models/creatures/deer.glb` (`build_creatures_extra.py`, shared quadruped anims)
- [x] `greydwarf` — `assets/models/creatures/greydwarf.glb` (`build_creatures_extra.py`, shared humanoid anims)
- [x] `troll` — `assets/models/creatures/troll.glb` (`build_creatures_extra.py`, shared humanoid anims)
- [x] `draugr` — `assets/models/creatures/draugr.glb` (`build_creatures_extra.py`, shared humanoid anims)
- [x] `blob` — `assets/models/creatures/blob.glb` (`build_creatures_extra.py`, custom clips)
- [x] `abomination` — `assets/models/creatures/abomination.glb` (`build_creatures_extra.py`, custom clips)
- [x] `drake` — `assets/models/creatures/drake.glb` (`build_creatures_extra.py`, custom clips)
- [x] `fuling` — `assets/models/creatures/fuling.glb` (`build_creatures_extra.py`, shared humanoid anims)
- [x] `deathsquito` — `assets/models/creatures/deathsquito.glb` (`build_creatures_extra.py`, custom clips)
- [x] `seeker` — `assets/models/creatures/seeker.glb` (`build_creatures_extra.py`, custom clips)
- [x] `charred` — `assets/models/creatures/charred.glb` (`build_creatures_extra.py`, shared humanoid anims)
- [x] `frost_giant` — `assets/models/creatures/frost_giant.glb` (`build_creatures_extra.py`, shared humanoid anims)
- [x] `sea_serpent` — `assets/models/creatures/sea_serpent.glb` (`build_creatures_extra.py`, custom clips)
- [◐] `dps_dummy` — `assets/models/creatures/dps_dummy.glb` (`build_creatures_extra.py`, GM Zone E optional swap)

## 3. The 8 Forsaken Bosses (`build_bosses.py`)
- [x] `eikthyr` — `assets/models/bosses/eikthyr.glb` (shared quadruped anims)
- [x] `the_elder` — `assets/models/bosses/the_elder.glb` (shared humanoid anims)
- [x] `bonemass` — `assets/models/bosses/bonemass.glb` (shared humanoid anims)
- [x] `moder` — `assets/models/bosses/moder.glb` (custom wing/head clips)
- [x] `yagluth` — `assets/models/bosses/yagluth.glb` (shared humanoid anims)
- [x] `the_queen` — `assets/models/bosses/the_queen.glb` (custom chest/head clips)
- [x] `fader` — `assets/models/bosses/fader.glb` (custom wing/head clips)
- [x] `frost_sovereign` — `assets/models/bosses/frost_sovereign.glb` (shared humanoid anims)

## 4. Weapons, Tools & Staves (`build_characters.py` + `build_weapons_items.py`)
- [x] `stone_axe` — `assets/models/weapons/weapon_axe.glb`
- [◐] `hammer` — `assets/models/weapons/hammer.glb`
- [◐] `club` — `assets/models/weapons/club.glb`
- [◐] `flint_spear` — `assets/models/weapons/flint_spear.glb`
- [◐] `flint_knife` — `assets/models/weapons/flint_knife.glb`
- [◐] `butcher_knife` — `assets/models/weapons/butcher_knife.glb`
- [◐] `antler_pickaxe` — `assets/models/weapons/antler_pickaxe.glb`
- [◐] `bronze_sword` — `assets/models/weapons/bronze_sword.glb`
- [◐] `bronze_axe` — `assets/models/weapons/bronze_axe.glb`
- [◐] `bronze_atgeir` — `assets/models/weapons/bronze_atgeir.glb`
- [◐] `iron_mace` — `assets/models/weapons/iron_mace.glb`
- [◐] `silver_sword` — `assets/models/weapons/silver_sword.glb`
- [◐] `blackmetal_sword` — `assets/models/weapons/blackmetal_sword.glb`
- [◐] `crude_bow` — `assets/models/weapons/crude_bow.glb`
- [◐] `finewood_bow` — `assets/models/weapons/finewood_bow.glb`
- [◐] `arbalest` — `assets/models/weapons/arbalest.glb`
- [◐] `staff_of_embers` — `assets/models/weapons/staff_of_embers.glb`
- [◐] `staff_of_frost` — `assets/models/weapons/staff_of_frost.glb`
- [◐] `staff_of_protection` — `assets/models/weapons/staff_of_protection.glb`
- [◐] `dead_raiser` — `assets/models/weapons/dead_raiser.glb`

## 5. Shields, Armor & Key Accessories
- [x] `wood_shield` — `assets/models/weapons/shield_round.glb`
- [x] `leather_helm` — `assets/models/weapons/helm_viking.glb`
- [◐] `bronze_buckler` — `assets/models/weapons/bronze_buckler.glb`
- [◐] `iron_buckler` — `assets/models/weapons/iron_buckler.glb`
- [◐] `silver_shield` — `assets/models/weapons/silver_shield.glb`
- [◐] `rag_tunic` — `assets/models/items/armor/rag_tunic.glb`
- [◐] `leather_tunic` — `assets/models/items/armor/leather_tunic.glb`
- [◐] `bronze_cuirass` — `assets/models/items/armor/bronze_cuirass.glb`
- [◐] `wolf_fur_cape` — `assets/models/items/armor/wolf_fur_cape.glb`
- [◐] `lox_saddle` — `assets/models/items/keys/lox_saddle.glb`
- [x] `loot_bag` — `assets/models/items/materials/loot_bag.glb` (`loot_pickup.gd`)

## 6. Boss Trophies (`sacrificial_stones.gd`)
- [x] `trophy_eikthyr` — `assets/models/items/trophies/trophy_eikthyr.glb`
- [x] `trophy_elder` — `assets/models/items/trophies/trophy_elder.glb`
- [x] `trophy_bonemass` — `assets/models/items/trophies/trophy_bonemass.glb`
- [x] `trophy_moder` — `assets/models/items/trophies/trophy_moder.glb`
- [x] `trophy_yagluth` — `assets/models/items/trophies/trophy_yagluth.glb`
- [x] `trophy_queen` — `assets/models/items/trophies/trophy_queen.glb`
- [x] `trophy_fader` — `assets/models/items/trophies/trophy_fader.glb`
- [x] `trophy_frost_sovereign` — `assets/models/items/trophies/trophy_frost_sovereign.glb`

## 7. Buildings, Crafting Stations, Upgrades & Processing Queues (`build_piece.gd`)
### Structural Pieces & Furniture
- [x] `campfire` — `assets/models/buildings/furniture/campfire.glb`
- [x] `bed` — `assets/models/buildings/furniture/bed.glb`
- [x] `wood_chest` — `assets/models/buildings/furniture/wood_chest.glb`
- [x] `portal` — `assets/models/buildings/furniture/portal.glb`
- [x] `deer_rug` — `assets/models/buildings/furniture/deer_rug.glb`
- [x] `wood_floor` — `assets/models/buildings/structures/wood_floor.glb`
- [x] `wood_wall` — `assets/models/buildings/structures/wood_wall.glb`
- [x] `wood_post` — `assets/models/buildings/structures/wood_post.glb`
- [x] `wood_roof` — `assets/models/buildings/structures/wood_roof.glb`
- [x] `core_wood_pole` — `assets/models/buildings/structures/core_wood_pole.glb`
- [x] `stone_wall` — `assets/models/buildings/structures/stone_wall.glb`
- [x] `wood_iron_beam` — `assets/models/buildings/structures/wood_iron_beam.glb`
- [x] `black_marble_block` — `assets/models/buildings/structures/black_marble_block.glb`

### Crafting Stations (All 6)
- [x] `workbench` — `assets/models/buildings/stations/workbench.glb`
- [x] `forge` — `assets/models/buildings/stations/forge.glb`
- [x] `stonecutter` — `assets/models/buildings/stations/stonecutter.glb`
- [x] `black_forge` — `assets/models/buildings/stations/black_forge.glb`
- [x] `cauldron` — `assets/models/buildings/stations/cauldron.glb`
- [x] `artisan_table` — `assets/models/buildings/stations/artisan_table.glb`

### Station Upgrade Props (All 6)
- [x] `chopping_block` — `assets/models/buildings/upgrades/chopping_block.glb`
- [x] `tanning_rack` — `assets/models/buildings/upgrades/tanning_rack.glb`
- [x] `forge_cooler` — `assets/models/buildings/upgrades/forge_cooler.glb`
- [x] `smiths_anvil` — `assets/models/buildings/upgrades/smiths_anvil.glb`
- [x] `black_forge_cooler` — `assets/models/buildings/upgrades/black_forge_cooler.glb`
- [x] `spice_rack` — `assets/models/buildings/upgrades/spice_rack.glb`

### Processing Machines & Beehive (All 6)
- [x] `charcoal_kiln` — `assets/models/buildings/processors/charcoal_kiln.glb`
- [x] `smelter` — `assets/models/buildings/processors/smelter.glb`
- [x] `blast_furnace` — `assets/models/buildings/processors/blast_furnace.glb`
- [x] `spinning_wheel` — `assets/models/buildings/processors/spinning_wheel.glb`
- [x] `windmill` — `assets/models/buildings/processors/windmill.glb`
- [x] `beehive` — `assets/models/buildings/processors/beehive.glb`

## 8. World Props, Harvestables, Monuments & Ships
### Ships (All 4, `ship_controller.gd`)
- [x] `ship_raft` — `assets/models/world/ships/ship_raft.glb`
- [x] `ship_karve` — `assets/models/world/ships/ship_karve.glb`
- [x] `ship_longship` — `assets/models/world/ships/ship_longship.glb`
- [x] `ship_drakkar` — `assets/models/world/ships/ship_drakkar.glb`

### Trees, Ores, Bushes & Rocks (`harvestable_node.gd`)
- [x] `beech_tree` — `assets/models/world/trees/beech_tree.glb`
- [x] `pine_tree` — `assets/models/world/trees/pine_tree.glb`
- [x] `ore_boulder` — `assets/models/world/ores/ore_boulder.glb` *(shared + tinted across rock/copper/tin/iron/silver/black marble/eitr)*
- [~] `wild_beehive` — shares `beehive.glb`
- [x] `ancient_tree` — `assets/models/world/trees/ancient_tree.glb`
- [x] `birch_tree` — `assets/models/world/trees/birch_tree.glb`
- [x] `yggdrasil_shoot` — `assets/models/world/trees/yggdrasil_shoot.glb`
- [x] `ashwood_tree` — `assets/models/world/trees/ashwood_tree.glb`
- [x] `berry_bush` — `assets/models/world/bushes/berry_bush.glb`
- [x] `ancient_sapling` — `assets/models/world/bushes/ancient_sapling.glb`
- [x] `flax_patch` — `assets/models/world/bushes/flax_patch.glb`
- [x] `barley_patch` — `assets/models/world/bushes/barley_patch.glb`
- [x] `bone_pile` — `assets/models/world/rocks/bone_pile.glb`
- [x] `dragon_nest` — `assets/models/world/rocks/dragon_nest.glb`
- [x] `jotunn_shrine` — `assets/models/world/rocks/jotunn_shrine.glb`
- [x] `flametal_spire` — `assets/models/world/ores/flametal_spire.glb`
- [x] `frost_glacier` — `assets/models/world/ores/frost_glacier.glb`

### Monuments & World Utilities
- [x] `sacrificial_stone` — `assets/models/world/altars/sacrificial_stone.glb` (`sacrificial_stones.gd`)
- [x] `forsaken_altar` — `assets/models/world/altars/forsaken_altar.glb` (`forsaken_altar.gd`)
- [x] `vegvisir` — `assets/models/world/altars/vegvisir.glb` (`harvestable_node.gd`)
- [x] `gravestone` — `assets/models/world/altars/gravestone.glb` (`gravestone.gd`)

---

### Summary
- **Total unique `.glb` models built & imported:** **123 / 123** (`0` remaining)
  - **Wired into live scenes (`[x]`):** **95**
  - **Exported & ready for per-item dynamic socket / armor / GM dummy swap (`[◐]`):** **28** (`19` weapons/tools/staves + `3` shields + `4` armor overlays + `lox_saddle` + `dps_dummy`)
  - **Shared reuse mappings (`[~]`):** **5** (`remote_viking_avatar`, `skeleton`, `piglet/wolf_cub/lox_calf`, `wild_beehive`)
- **Note on §6.3 compact materials/foods:** Per `char_obj_map.md` §6.3, non-trophy materials/foods use Emoji UI icons and `loot_bag.glb` in the world.
