# Valheim: Web Edition — Feature Status (`todo-list.md`)

Tracks implementation status against [`CONTEXT.md`](../CONTEXT.md) and [`doc/todo/v2.md`](todo/v2.md).

## Done (`[x]`)

### Core Engine, World & Biomes
- [x] Godot 4.8 Compatibility (WebGL 2.0) + Jolt Physics 60 Hz (`project.godot`, `export_presets.cfg`)
- [x] Single-threaded GitHub Pages export to `docs/` (`web/index.html`, `docs/`)
- [x] Deterministic 64m × 64m ZDO world streaming & 10 km disc with endless waterfall edge (`features/world/world_seed_generator.gd`, `features/world/world_streamer.gd`, `features/world/terrain_chunk.gd`)
- [x] All 9 biomes (Meadows, Black Forest, Swamps, Mountains, Plains, Ocean, Mistlands, Ashlands, Deep North) with radial difficulty scaling & `MultiMeshInstance3D` grass batching
- [x] 30-minute Day/Night cycle (21m day / 9m night), dynamic weather (Clear, Rain, Thunderstorm, Fog, Snowstorm, Ash Rain), wind vector, `total_world_seconds` catch-up, and bed sleep skip-to-dawn (`common/autoloads/world_clock.gd`)
- [x] Configurable gameplay defaults via `data/game_config.json` & `GameConfig` autoload (bots on/off & cap, clock, weather, base HP/stamina, damage multiplier, starter kit, GM console toggle, godmode, nocost, guided tasks)
- [x] Vegvisir Runestones revealing Forsaken Altars & all 8 Forsaken Altars placed deterministically (`features/world/forsaken_altar.gd`)
- [x] Sacrificial Stones trophy hooks + Forsaken Power equip/activation (`[F]`, 5m duration / 20m cooldown) with **10m ally power-sharing** (`features/world/sacrificial_stones.gd`, `features/player/survival_stats_component.gd`)

### Character, Survival, Nutrition & Skills
- [x] Third-person `CharacterBody3D` controller with WASD, Sprint, Jump, Sneak, Swim/Drown, Dodge Roll (Block+Space i-frames), exponential fall damage (`>4m`), Pointer Lock (`features/player/player_controller.gd`)
- [x] Base HP (25), Stamina (50), Eitr (0), 3-Slot Food System (no duplicates, decay `<50%`, `<25%` low-timer pulse on HUD), Rested/Comfort buff, Wet/Cold/Freezing/Poison/Poison Resist/Smoked/**Burning** status effects (`features/player/survival_stats_component.gd`)
- [x] Ashlands boiling-water hazard (`burning` DoT outside ships), Mistlands dense fog cleared by crafted `Wisplight`, Wishbone Mountain silver ping
- [x] Encumbrance enforcement (`BASE_CARRY_WEIGHT = 300`, Fader `+300`) + item drop-to-ground mode (`features/player/inventory_component.gd`, `features/ui/inventory_screen.gd`)
- [x] 18 learn-by-doing skills (0–100), death penalty (`-5%`), 10m *No Skill Drain* buff, Gravestone drop & retrieval (`features/player/skill_component.gd`, `features/world/gravestone.gd`)

### Interactive Crafting Stations, Durability & Upgrades (v2 §2)
- [x] `StationType` enum (`NONE`, `WORKBENCH`, `FORGE`, `STONECUTTER`, `BLACK_FORGE`, `CAULDRON`, `ARTISAN_TABLE`) on `BuildPiece` (`features/building/build_piece.gd`)
- [x] Physical validation checks on `[E]`: 5-ray roof/shelter check (Workbench, Forge, Black Forge, Artisan Table) and lit-fire-below check (Cauldron)
- [x] Unique `5.0m` upgrade prop scanning (`chopping_block`, `tanning_rack`, `forge_cooler`, `smiths_anvil`, `black_forge_cooler`, `spice_rack`) with `get_effective_station_level()` preventing duplicates
- [x] Station-filtered recipes, level-gating badges (`Lv. N Req`), auto-revert to hand crafting when walking away or station destroyed (`features/ui/inventory_screen.gd`)
- [x] Per-item durability wear (weapons/shields/armor), quality star upgrades (`★1–★4`), and **Free Repair** button (`0` mats/stamina, checks `repair_station` + `repair_level`, single click / `Shift+Click` repair all, damaged count badge)

### Guided Task List (v2 §3)
- [x] `common/data/progression_tasks.gd` covering Phase 0 (First Steps) through Phase 5 (Mistlands+) with prereqs, conditions, hints & DFS cycle validator (`validate_tasks()`)
- [x] Collapsible `[J]` `TaskTracker` beneath minimap showing at most 1 Primary Path + 2 Context Hints, event-driven (`task_event_triggered`, `player_foods_changed`, `inventory_changed`), click-card toast & Pause menu toggle (`features/ui/task_tracker.gd`)

### Valheim HUD, 3-Column Inventory UI & Compact Chat (v2 §4)
- [x] Reusable `ItemSlot` with Emoji icons, hotbar key badge, quality stars, durability bar, full Drag-and-Drop (`_get_drag_data`/`_can_drop_data`/`_drop_data`), `RMB` use/equip, `Shift+Click` split/move, `Ctrl+Click` drop (`features/ui/item_slot.gd`)
- [x] 3-column `InventoryScreen` fitting `1280×720`: live rotating `SubViewport` Viking preview + 8 typed equip slots (`HEAD`, `CHEST`, `LEGS`, `CAPE`, `ACCESSORY`, `MAIN_HAND`, `OFF_HAND`, `AMMO`), 8×4 bag grid (Row 1 = hotbar `1–8`) with weight bar/Sort/filter pills/`Stack→Chest`/chest & infinite supply drawer, Craft/Upgrade/Skills tabs + `Repair (N)` + floating clamped `ItemTooltip` + world-drop backdrop (`features/ui/inventory_screen.gd`)
- [x] Top-left hotbar Emoji icons + thin durability bars, `<25%` food card pulse (`features/ui/hud.gd`)
- [x] Compact **4-line** lower-right passive chatbox (`features/ui/multiplayer_social_panel.gd`)

### Dedicated Processing Queues (v2 §5)
- [x] Reusable `ProcessingStation` extending `BuildPiece` driven by `ProcessorConfig` `.tres` resources (`features/building/processing_station.gd`, `common/data/processor_config.gd`)
- [x] All 5 configs created: `charcoal_kiln.tres` (15s, 25 queue), `smelter.tres` (30s, 10 queue / 20 coal), `blast_furnace.tres` (30s, 10 queue / 20 coal, rejects low-tier ores), `spinning_wheel.tres` (30s, 40 queue), `windmill.tres` (10s–60s wind-scaled, 50 queue, `0.5x` under roof)
- [x] Removed direct ore-to-bar smelting from Forge; retained Bronze alloying (`2 copper + 1 tin -> bronze`)
- [x] Dual chute/fuel hatch `[E]` (`Shift+E` batch load), world-space billboard readout, smoke puffs/rotors, and deterministic `simulate_to_time()` timestamp catch-up + multiplayer delta sync

### Gathering, Building, Combat, Sailing & Persistence
- [x] Tree chopping (Tier-0 choppable unarmed, `1.85x` faster with axe), walk-over auto-pickup, atomic crafting, Hammer building with snapping/16-step rotation/20m station radius/Structural Integrity/smoke/rain/Portals/Beds/10-slot synced Chests
- [x] 3-hit melee combo, secondary throw, Bows, Crossbow, Elemental & Blood Magic staves, Block & 0.25s Parry stagger (`2x` crit), damage types & weaknesses/resistances, stealth `2.5x` backstab, consensual PvP
- [x] Biome creatures (Greyling, Boar, Neck, Stag, Greydwarf, Skeleton, Forest Troll, Draugr, Swamp Blob, Abomination, Mountain Wolf, Frost Drake, Fuling, Deathsquito, Plains Lox, Seeker, Charred Warrior, Frost Giant, Sea Serpent) + starred night variants + all 8 Forsaken Bosses
- [x] Sailing vessels (Raft, Karve, Longship, Drakkar) with wind physics & network sync
- [x] Delta-only world saves (`user://`, Web `localStorage`, `.vweb` JSON export/import)

### Game Master (GM) Testing Arena & Debug Console (v2 §6)
- [x] `GMConsole` (`~` / `F5`, gated by `OS.is_debug_build() or GameConfig.gm_console_enabled`) with `give`, `repair_all`, `spawn`, `set_skill`, `godmode`, `nocost`, `bots`, `set_wind`, `weather`, `time`, `skip_queues`, `task_reset`, `task_done`, `run_smoke_tests`, `help` (`features/debug/gm_console.gd`)
- [x] 120m × 120m `gm_test_map.tscn` arena with Zones A–F (supply chests & teleporters, 6 stations + Roof/Fire/Upgrade levers, 5 processing machines + Wind & Time-Skip levers, Structural & Smoke lab, 5000 HP DPS Dummy + Damage/Durability pad + Enemy/Boss spawners, Water boat pool + 5 climate pads) + Main Menu `"GM Test Map (Debug)"` button

### Multiplayer (WebRTC P2P) & UI
- [x] Node.js WSS signaling server (`server/signaling-server.js`) with Cloudflare Quick Tunnel isolation (`server/cloudflared-quick.yml`, `pnpm run tunnel`), 30s heartbeat, `/health` Test button, `code 1006` probe diagnostics
- [x] Host-authoritative sync for players, enemies/bots, bosses, boss projectiles, harvestables, buildings, campfires, chests, processing stations, ground loot, trophies, altars, ships, clock/weather/wind, sleep, shared Forsaken powers, and PvP
- [x] Nordic HUD (compass bar, circular biome minimap, 8-slot hotbar, 3 food cards, dynamic HP/Stamina/Eitr bars, status pills, Forsaken bar), World Map (`[M]`), Online Players Board (`[O]`), compact lower-right Chatroom (`[Enter]`)

## Not Done / Future Work (`[ ]`)
- [ ] Procedural dungeon interiors (Burial Chambers, Sunken Crypts locked by Swamp Key, Infested Mines, Frost Caves)
- [ ] Terrain heightmap sculpting with a Hoe (flatten/raise ground) & farming/crop planting (barley, flax, carrots, turnips)
- [ ] Creature taming & breeding (Boars, Wolves, Lox) + Beehive passive honey production over time
- [ ] Skeleton summoning minion AI for Blood Magic (`Staff of Protection` bubble is done; summoned skeletons are not)
- [ ] Custom animated glTF 3D meshes & skeletal rigs (currently procedural low-poly primitive meshes)
- [ ] Ogg Vorbis adaptive biome music tracks & full 3D positional SFX pack (currently synthesized `ProceduralAudio`)
- [ ] Lazy per-biome `.pck` streaming packs & dedicated server SQLite/PostgreSQL world persistence
- [ ] Remaining late-biome enemies/NPCs (Wraith, Stone Golem, Fenring, Gjall, Tick, Dvergr, Morgen, Asksvin, Valkyrie, Ice Wraith)
- [ ] Full ship cargo inventory UI (vessels track `cargo_slots` count, no UI chest binding on ships yet)
- [ ] Live 2-tab browser playtest for combat, chopping, Workbench, chest sync, processing queues, drag-and-drop UI, and PvP (only headless Godot tests run here)
