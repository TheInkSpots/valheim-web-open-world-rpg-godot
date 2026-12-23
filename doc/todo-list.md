# Valheim: Web Edition — Feature Status (`todo-list.md`)

Tracks implementation status against [`CONTEXT.md`](../CONTEXT.md), [`doc/todo/v2.md`](todo/v2.md), [`doc/todo/v3.md`](todo/v3.md), and [`doc/todo/V4.md`](todo/V4.md).

## Done (`[x]`)

### Core Engine, World & Biomes
- [x] Godot 4.8 Compatibility (WebGL 2.0) + Jolt Physics 60 Hz (`project.godot`, `export_presets.cfg`)
- [x] Single-threaded GitHub Pages export to `docs/` (`web/index.html`, `docs/`)
- [x] Deterministic 64m × 64m ZDO world streaming & 10 km disc with endless waterfall edge (`features/world/world_seed_generator.gd`, `features/world/world_streamer.gd`, `features/world/terrain_chunk.gd`)
- [x] All 9 biomes (Meadows, Black Forest, Swamps, Mountains, Plains, Ocean, Mistlands, Ashlands, Deep North) with radial difficulty scaling & `MultiMeshInstance3D` grass batching
- [x] 30-minute Day/Night cycle (21m day / 9m night), dynamic weather (Clear, Rain, Thunderstorm, Fog, Snowstorm, Ash Rain), wind vector, `total_world_seconds` catch-up, and after-noon Viking bed sleep (`12:00+`) with lying pose, multiplayer wait-all vote, and ~1s camera blackout (`common/autoloads/world_clock.gd`, `network_manager.gd`, `features/player/player_controller.gd`, `features/ui/hud.gd`)
- [x] Configurable gameplay defaults via `data/game_config.json` & `GameConfig` autoload (bots on/off & cap, clock, weather, base HP/stamina, damage multiplier, starter kit, GM console toggle, godmode, nocost, guided tasks)
- [x] Vegvisir Runestones revealing Forsaken Altars & all 8 Forsaken Altars placed deterministically (`features/world/forsaken_altar.gd`)
- [x] Sacrificial Stones trophy hooks + Forsaken Power equip/activation (`[F]`, 5m duration / 20m cooldown) with **10m ally power-sharing** (`features/world/sacrificial_stones.gd`, `features/player/survival_stats_component.gd`)

### Character, Survival, Nutrition & Skills
- [x] Third-person `CharacterBody3D` controller with WASD, Sprint, Jump, Sneak, Swim/Drown, Dodge Roll (Block+Space i-frames), exponential fall damage (`>4m`), Pointer Lock (`features/player/player_controller.gd`)
- [x] Base HP (25), Stamina (100), Eitr (0), 3-Slot Food System (no duplicates, decay `<50%`, `<25%` low-timer pulse on HUD), Rested/Comfort buff, Wet/Cold/Freezing/Poison/Poison Resist/**Burning** status effects (Smoke suffocation removed) (`features/player/survival_stats_component.gd`)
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
- [x] Tree chopping (Tier-0 choppable unarmed, `1.85x` faster with axe), walk-over auto-pickup, atomic crafting, Hammer free-building (structural support & smoke simulation removed for unrestricted architecture) with snapping, build-on-world-ruins (`world_ruins` group), 16-step rotation, 20m station radius, rain-sensitive campfires, **6 interactive Doors & Windows** (`wood_door`, `iron_gate`, `darkwood_gate`, `wood_window`, `glass_window`, `stone_arch_window`), Portals, Beds, and 10-slot synced Chests with Drag-and-Drop empty slots
- [x] 3-hit melee combo, secondary throw, Bows, Crossbow, Elemental & Blood Magic staves, Block & 0.25s Parry stagger (`2x` crit), damage types & weaknesses/resistances, stealth `2.5x` backstab, consensual PvP
- [x] Biome creatures (Greyling, Boar, Neck, Stag, Greydwarf, Skeleton, Forest Troll, Draugr, Swamp Blob, Abomination, Mountain Wolf, Frost Drake, Fuling, Deathsquito, Plains Lox, Seeker, Charred Warrior, Frost Giant, Sea Serpent) + starred night variants + all 8 Forsaken Bosses
- [x] Sailing vessels (Raft, Karve, Longship, Drakkar) with wind physics & network sync
- [x] Delta-only world saves (`user://`, Web `localStorage`, `.vweb` JSON export/import)

### Game Master (GM) Testing Arena & Debug Console (v2 §6, v3 §4)
- [x] `GMConsole` (`~` / `F5`, gated by `OS.is_debug_build() or GameConfig.gm_console_enabled`) with `give`, `repair_all`, `spawn`, `set_skill`, `godmode`, `nocost`, `bots`, `set_wind`, `weather`, `time`, `skip_queues` (processors, beehives & offspring maturation), `task_reset`, `task_done`, `run_smoke_tests` (recipes, repair stations, tasks, processors, tameables, v3 items, `.glb` models & `.res` animation libraries), `help` (`features/debug/gm_console.gd`)
- [x] 120m × 120m `gm_test_map.tscn` arena with Zones A–H (supply chests & teleporters, 6 stations + Roof/Fire/Upgrade levers, 5 processing machines + Wind & Time-Skip levers, Free Architecture/Doors/Windows/Bed showcase, 5000 HP DPS Dummy + Damage/Durability pad + Enemy/Boss spawners, Water boat pool + 5 climate pads, Ranch/Beehives/Blood Magic/glTF Rig Gallery, Dungeons/Ruins/Fall Platforms) + Main Menu `"GM Test Map (Debug)"` button

### Creature Taming, Breeding & Beehives (v3 §1)
- [x] `TameableConfig` `.tres` resources (`data/creatures/boar.tres`, `wolf.tres`, `lox.tres`) & items (`queen_bee`, `red_mushroom`, `blueberry`, `carrot`, `turnip`, `onion`, `neck_tail`, `butcher_knife`, `lox_saddle`)
- [x] Reusable `TameableComponent` (`features/creatures/tameable_component.gd`): ground food consumption, calm/fire-fear taming, `prevent_dawn_despawn`, friendly-fire guard (`butcher_knife` bypass), breeding caps, 50/50 star inheritance, maturation catch-up
- [x] Wolf `[E]` Follow/Stay command & Lox Saddle mount with HUD Mount Stamina bar & AoE stomp (`features/enemies/enemy_base.gd`, `features/player/player_controller.gd`, `features/ui/hud.gd`)
- [x] `Beehive` extending `BuildPiece` (`features/building/beehive.gd`): open-sky/clearance ray checks, daytime/weather sleep, `max_honey = 4`, `simulate_to_time()` catch-up, `[E]` collect, buzz/swarm VFX

### Blood Magic: Skeleton Summoning Minion AI (v3 §2)
- [x] `DeadRaiserStaff` (`features/combat/weapons/dead_raiser_staff.gd`) + `dead_raiser` item/recipe: skill-reduced Eitr + non-lethal 40% HP cost, summon cap `1/2/3/4`, FIFO eviction, melee/archer roll
- [x] `SummonedSkeleton` + `MinionAIController` (`features/creatures/summoned_skeleton.gd`, `minion_ai_controller.gd`): ring formation, priority target scan, melee approach / archer kite, attack windup, warp failsafe, crumble cleanup
- [x] `"shieldable_allies"` group hook on `Staff of Protection` wrapping active skeletons & tamed pets with bubbles and awarding Blood Magic XP on hits and bubble breaks

### Custom Animated glTF 3D Meshes & Skeletal Rigs (v3 §3, Blender Pass)
- [x] Blender → Godot `.glb` export guide ([GLTF_RIG_GUIDE.md](GLTF_RIG_GUIDE.md)), design spec ([char_obj_map.md](design/char_obj_map.md)), and checklist ([3d_models_checklist.md](design/3d_models_checklist.md))
- [x] **129 unique binary glTF 2.0 `.glb` models** built deterministically in `blender_scripts/` (Viking, all 19 biome creatures + skeleton minion, all 8 Forsaken bosses, all 4 ships, all 6 stations, all 6 processors/beehive, all 6 upgrades, all 14 structures including 3 hinged doors & 3 windows, all 5 furniture pieces, 22 weapons/tools/staves/shields, armor/saddle/loot bag, all 8 boss trophies, trees, bushes, ores, rocks, monuments) + 5 shared `AnimationLibrary` `.res` files (`assets/animations/`)
- [x] `VisualRigAdapter` (`features/visuals/visual_rig_adapter.gd`) with auto-bound `BoneAttachment3D` sockets (`Socket_Hand_R/L`, `Socket_Back`, `Socket_Head`, `Socket_FX_Chest`, `Socket_Saddle`), cached scene/material loaders, shared animation library retargeting, `AnimationTree` (`BlendSpace1D` + masked `UpperOneShot`), Nearest filtering, distance culling, and `set_use_gltf()` procedural fallback wired into Player, Enemies, Bosses, Summoned Skeletons, and Inventory `SubViewport` preview

### V4 Bug Fixes & Visual Polish (`doc/todo/V4.md`)
- [x] Web-safe `16×16` nearest-neighbor pixel-art icons via `ItemIconLibrary` (`common/visuals/item_icon_library.gd`) replacing emoji font glyphs across `ItemSlot`, `GameHUD` (hotbar/foods), and `InventoryScreen` (zero Web tofu boxes); ASCII-safe symbols in `TaskTracker` & `InventoryScreen`
- [x] Valheim-style Bow aim focus & zoom (`features/player/player_controller.gd`, `combat_component.gd`, `hud.gd`): smooth FOV (`75° -> 50°`), spring arm pull-in (`4.6m -> 2.45m`), right-shoulder offset (`+0.58m`), aiming walk slowdown, upper-body `Bow_Draw`, and dynamic tightening reticle ticks
- [x] Dynamic 3D weapon, shield & helm swapping (`VisualRigAdapter.sync_player_equipment()` + `resolve_gear_glb_path()`) on both live Viking and Inventory `SubViewport` preview (bows mount cleanly on `Socket_Hand_L` and clear `Socket_Hand_R`; holstering clears weapon)
- [x] Hammer building stutter fixes (`common/visuals/pixel_material_library.gd`, `features/building/build_piece.gd`, `build_system.gd`): cached hologram & nearest-filtered materials, static `BuildPiece.preload_piece_scene()` cache + warm-load on hammer equip, `_physics_process` preview updates, throttled `build_mode_changed` signals, cached terrain heights & `distance_squared_to()` structural integrity pass
- [x] Upgraded 8-pose biomechanical humanoid gait (`Walk`, `Run`, `Sprint`, and breathing `Idle`) with forward lean, knee flex, ankle roll, hip bob/sway, and counter-rotating chest twist (`blender_scripts/build_characters.py`, `common_rig_utils.py`, re-exported `viking.glb`, `skeleton_minion.glb`, and `humanoid_locomotion.res`) + smoothed blend without double-bounce
- [x] HUD overhaul referencing `doc/img/HUD1.png` (`features/ui/hud_vitals_orb.gd`, `hud.gd`): bottom-left circular dual-arc HP/Stamina/Eitr medallion + 3 compact pixel-icon food cards, bottom-center dark-wood/bronze 8-slot hotbar dock flanked by Gear & Forsaken Power medallions, warm obsidian-bronze theme matching `InventoryScreen` and `TaskTracker`

### V5 Upgrades (`doc/todo/v5.md`)
- [x] Hammer Build Menu overhaul with Blender-rendered 64×64 transparent isometric icons for all 41 pieces (`blender_scripts/build_build_icons.py` -> `assets/icons/build/*.png`), `emoji_icon` metadata on `BuildPieceData`, category filter tabs, focus navigation, and Web-safe material cost pills (`features/ui/build_menu.gd`, `common/visuals/item_icon_library.gd`)
- [x] Increased default character stamina from `50.0` -> `100.0` (regen `14.0` -> `18.0`/s) and wired `SurvivalStatsComponent` to honor `GameConfig.base_stamina` / `GameConfig.base_health` on recompute & respawn (`data/game_config.json`, `common/autoloads/game_config.gd`, `features/player/survival_stats_component.gd`, `features/ui/hud.gd`, `hud_vitals_orb.gd`)
- [x] Complex procedural map & topographic UI: domain-warped continents, carved rivers, stepped bluffs, ridged alpine peaks, two-field biomes, deterministic chunk landmarks (`Stone Circle`, `Viking Ruin`, `Watchtower Ruin`, `Mineral Grove`), 20×20 slope-shaded chunks, zoomable/pannable hillshaded `WorldMapOverlay`, and `32×32` shaded `HudCircularMinimap` (`features/world/world_seed_generator.gd`, `terrain_chunk.gd`, `features/ui/world_map_overlay.gd`, `hud_circular_minimap.gd`)

### V6 Organic Flora, Godot Shaders & Complete Saga Task List
- [x] Rebuilt all 6 biome trees (`beech_tree`, `pine_tree`, `ancient_tree`, `birch_tree`, `yggdrasil_shoot`, `ashwood_tree`) and all 4 plant/crop patches (`berry_bush`, `ancient_sapling`, `flax_patch`, `barley_patch`) in Blender with flared roots, curved tapered trunks & boughs, dappled organic leaf clusters / drooping pine fronds / round berries / 5-petal flax flowers / bearded barley ears (`blender_scripts/build_world_props.py`, `build_world_props_extra.py`, `common_rig_utils.py`); upgraded `TerrainChunk` grass to a 3-blade curved tapered `ArrayMesh` tuft
- [x] Added 3 WebGL 2.0 / GL Compatibility Godot spatial shaders (`assets/shaders/foliage_wind.gdshader`, `terrain_stylized.gdshader`, `ocean_water.gdshader`) with wind-synced sway, leaf flutter, backlit crown translucency, seamless world-space terrain grain, cliff strata, wet shoreline sheen, snow sparkle, Fresnel water ripples, and live weather/wind syncing (`common/visuals/pixel_material_library.gd`, `features/world/harvestable_node.gd`, `terrain_chunk.gd`, `ocean_plane.gd`, `scenes/main_game.gd`)
- [x] Expanded `ProgressionTasks` to **45 tasks across all 9 phases** (`I. Awakening` → `IX. Deep North & Odin's Crown`) covering all 8 Forsaken bosses, Vegvisirs, Forsaken powers, shelter/rested, station upgrades, processors, sailing, taming/Lox riding, frost gear, Eitr/Blood Magic & Crown of Valheim; wired missing task events and added the expandable **Full Saga Quest Journal** (`[All]` button, progress bar, `All`/`Active`/`Done` filters, live item counts) inside `TaskTracker` (`common/data/progression_tasks.gd`, `features/ui/task_tracker.gd`)

### Multiplayer (WebRTC P2P) & UI
- [x] Node.js WSS signaling server (`server/signaling-server.js`) with Cloudflare Quick Tunnel isolation (`server/cloudflared-quick.yml`, `pnpm run tunnel`), 30s heartbeat, `/health` Test button, `code 1006` probe diagnostics
- [x] Host-authoritative sync for players, enemies/bots, bosses, boss projectiles, harvestables, buildings, campfires, chests, processing stations, ground loot, trophies, altars, ships, clock/weather/wind, sleep, shared Forsaken powers, and PvP
- [x] Nordic HUD (compass bar, circular biome minimap, 8-slot hotbar, 3 food cards, dynamic HP/Stamina/Eitr bars, status pills, Forsaken bar), World Map (`[M]`), Online Players Board (`[O]`), compact lower-right Chatroom (`[Enter]`)

### V7 Dungeons, Realistic PBR/Shaders, Ruins, Chill, Fall Fix, Animation & Starting Menu (`doc/todo/V7.md`)
- [x] Procedural sky-pocket dungeons (`features/world/dungeon_generator.gd`, `dungeon_delta_store.gd`, `dungeon_portal.gd`, `data/dungeons/burial_chamber.tres`, `sunken_crypt.tres`, `assets/models/dungeons/*.glb`) with deterministic 200-seed verified layouts, Swamp Key gate, flooded Crypt floors, pickaxe-mineable Muddy Scrap Piles, Surtling Core pedestals, and sparse delta persistence
- [x] Upgraded WebGL 2.0 shaders & 10 seamless `256×256` terrain/ripple PBR textures (`blender_scripts/build_terrain_textures.py`, `assets/shaders/terrain_stylized.gdshader`, `ocean_water.gdshader`, `snow_prop_overlay.gdshader`, `character_pbr_rim.gdshader`, `common/visuals/pixel_material_library.gd`)
- [x] Realistic Norse-myth character/creature PBR rigs, `assets/THIRD_PARTY_LICENSES.md`, `blender_scripts/normalize_open_model.py`, `Cape` bone, directional locomotion clips (`Walk_B/L/R`, `Sneak_*`, `Swim_*`, `Dodge_Roll`, `Attack_Heavy`, `Hit_Front/Back`), `AnimationDriver` (`BlendSpace2D`, `PaceScale`, `HitstopScale`), and `ProceduralMotion` (momentum lean, clamped look-at, foot raycasts, spring cape/tail, fatigue pitch)
- [x] 9 lootable ruin archetypes (`data/ruins/*.tres`) + 11 `LootTable` resources (`data/loot_tables/*.tres`), cosine foundation apron flattening, `RuinLootChest` single-roll delta persistence, `BreakableCrate`, and 16 new loot items (`features/world/poi_spawner.gd`)
- [x] Continuous `TemperatureSystem` chill meter (`0–100`, Cold `>=40` 0 DPS, Freezing `>=80` `1.5->3.5` DPS ramp, `1.8s` exit grace, fire/frost-resist warmup, HUD frost arc & screen vignette)
- [x] Tuned Fall Damage (`safe_fall_height = 6.0m`, `max = 65 HP`, `0.22s` air-time grace, slope `×0.65`, crouch `×0.75`, water/mount/roll cancel, `0.40s` cooldown)
- [x] Advanced Starting Menu UI (`features/core/profile_store.gd`, `features/ui/main_menu_backdrop.gd`, `character_select_panel.gd`, `world_select_panel.gd`, `settings_panel.gd`, `loading_screen.gd`, upgraded `main_menu.gd`) with live 3D campfire diorama, Viking creator, tabbed world manager, settings w/ conflict detection & 10s revert, and async `ResourceLoader` loading screen
- [x] GM Test Map Zone H (dungeon portals, Swamp Key grant, ruin chest/crate, snow chill pads, `4/6/8/10/14/22m` fall-damage platforms) + fixed `iron_scrap` ID

### V8 Architecture, Multi-Language (zh_TW), Save Location, Browser Controls & Design-Pattern Refactor (`doc/todo/v8.md`, `doc/design/refactor_v8.md`)
- [x] Multi-language i18n pipeline (`LocaleManager`, `tools/i18n/build_locale.py`, 199-key `locale/messages.pot`, `en.po`, `zh_TW.po`, ~1.4 MB `assets/fonts/NotoSansTC-Subset.otf` with Big5 L1 common hanzi) live-wired across `MainMenu`, `WorldSelectPanel`, `CharacterSelectPanel`, `SettingsPanel`, `PauseMenuOverlay`, `LoadingScreen`, `GameHUD` toasts, and `InventoryScreen`
- [x] Save Name & Save File Location (`SaveNamePolicy` Unicode-safe sanitizer, `SaveStorageBackend` / `DiskSaveBackend` / `WebStorageSaveBackend`, `SaveManager.save_world_as()`, non-destructive folder migration, `Pause > Save World As...`, `Settings > General` & `World Select > Solo` folder controls, Web `.vweb` download)
- [x] Web browser shortcut guard (`BrowserShortcutGuard`, `WebPlatformBridge` `[F11]` Fullscreen + Keyboard Lock + `beforeunload` leave guard, capture-phase `web/index.html` shield, `sneak` `KEY_C` fallback, rebind validation)
- [x] Design-pattern refactors documented in [refactor_v8.md](design/refactor_v8.md): Strategy (`SaveStorageBackend`), Facade (`GameSession`), Flyweight (`UiStyle` across 13 UI scripts), Command (`GMConsole` registry + `lang`/`save_as`), Decorator / Stat Modifier Stack (`StatModifier`, `StatModifierStack` in `SurvivalStatsComponent`), Object Pooling (`ProjectilePool` + `Projectile.reset()` across all 7 spawners), and Observer / MVP (`EventBus` V8 signals, `PauseMenuOverlay`, `GameHUD`)

### V8 Gameplay, Building, Bed, Chest, Chat & Worldgen Fixes
- [x] Enemy height-level & line-of-sight wall checks (`EnemyBase.has_line_of_sight`, `can_melee_reach`, `BossController._cast_boss_special` LOS/vertical guard) preventing attacks across elevation platforms or through walls/closed doors
- [x] Initial pointer lock capture on entering `main_game.tscn` and `gm_test_map.tscn` (deferred retry, Web user-gesture capture in `MainMenu`, click/key recapture in `PlayerController`)
- [x] Multiplayer chatroom fixes (`remove_child` before `queue_free` preventing passive 4-line infinite loop freeze, `chat_history_synced` on join, explicit per-peer reliable broadcast, `local_peer_id` sync) + lowered `MultiplayerSocialPanel.layer` (`15 -> 10`) with passive `MOUSE_FILTER_IGNORE` on header & scrollbar so chat never blocks Inventory Craft/Upgrade buttons
- [x] 10-slot `ItemSlot` Chest UI (`5×2` grid showing empty slots, Drag-and-Drop bag↔chest, exact-slot `InventoryComponent.remove_from_slot()` for `Shift+Click`)
- [x] Viking Bed overhaul: after-noon gate (`12:00`, `time_of_day >= 0.50`), lying-down pose (`PlayerController.enter_bed` + `RemoteVikingAvatar` `&"sleep"` state), multiplayer unanimous sleep vote (`NetworkManager.sleeping_peers`), and ~1s fullscreen camera blackout (`GameHUD.SleepFadeLayer`)
- [x] Free-architecture building: removed Structural Integrity support graph/hover colors/collapse and Smoke Simulation (`smoke_volume.gd` deleted, `emits_smoke` removed from `ProcessorConfig` & `.tres` configs); added 6 doors & windows (`41` pieces total) with hinged GLB animation & synced `toggle_door` delta; enabled building onto `world_ruins` surfaces (without adding ruins to `"build_pieces"`)
- [x] Last Death Location map markers (`SaveManager.last_death_pos`, bright magenta X on `WorldMapOverlay` and rim-clamped X on `HudCircularMinimap`)
- [x] Bigger, gentler walkable snow mountains (`WorldSeedGenerator` `FRACTAL_FBM` massifs at `frequency = 0.0011`, `Biome.MOUNTAINS` at `h > 20.0`, `PlayerController.floor_max_angle = 48°`)
- [x] Tomb exit & save/reload fixes (`DungeonExitPad` self-contained exit doorway on Layer `16` after surface chunk unloads, paused `WorldStreamer` inside sky-pocket, persisted `active_dungeon` with floor restoration & legacy sky-save rescue)
- [x] Destroy & recycle materials on both player-built structures (`BuildPiece.take_damage` / `destroy_and_recycle`, chest/processor/beehive contents refunded, full-bag overflow drops as `LootPickup`) and world-generated ruins (`RuinPart` on Layer `1` / `"world_ruins"`, Hammer `[RMB]` + melee tool recycling with `1.5x` axe/pickaxe bonus, persisted in `removed_harvestables`)

### V8 Open Assets, Swim/Bow Animations, Death Disappear & Realistic Terrain/Water
- [x] Gritty dark-fantasy CC0 3D Viking shieldmaiden (`assets/models/characters/viking.glb`, `1.80 MB`, `9,599` tris, PBR diffuse/normal `512×512` + ORM `256×256` bound to `character_pbr_rim.gdshader`) downloaded from `mint.gg` (`female-viking-warrior`) via `agent-browser` and rigged in `blender_scripts/import_open_viking.py` (shield stripped, `+Y/-Z` oriented, canonical 21-bone armature w/ `Cape`, continuous spatial skin weights, 25 clips incl. `Bow_Draw`, `Bow_Shoot`, `Swim_Idle`, `Swim_Move`)
- [x] Open CC-BY 3.0 2D item icons (`126/126` `64×64` transparent embossed RGBA8 PNGs in `assets/icons/items/` from `game-icons/icons` via `tools/fetch_open_icons.py` + `tools/rasterize_open_icons.gd`, wired into `ItemIconLibrary` with `TEXTURE_FILTER_LINEAR`)
- [x] Swimming animation state (`LocoMode` `Ground`/`Swim` + `SwimBlend` `BlendSpace1D`, seabed raycast paused while swimming, synced `&"swim_idle"` / `&"swim_move"` network states)
- [x] Immediate character disappearance on player death (`visual_root.visible = false`, `collision_layer = 0`, `&"dead"` network state hiding `RemoteVikingAvatar` immediately, restored on respawn)
- [x] Bow aiming & shooting animation + glowing trajectory arc & luminous arrow VFX (`BowAimBlend` sustained upper-body draw + `Bow_Shoot` release, nocked arrow on `Socket_Hand_L` with charge glow, live world-space `BowTrajectoryArc` `ImmediateMesh` + `BowImpactRing` + shadowless `BowTrajectoryLight` matching `compute_bow_preview_arc()`, plus composite `ArrayMesh` arrow with `3.05m` 2-segment additive wake, shadowless `OmniLight3D` glow, and impact glint flash)
- [x] Authentic photo-scanned CC0 terrain textures (Poly Haven: `leafy_grass`, `forest_leaves_02`, `brown_mud_02`, `snow_02`, `rock_face`) and MIT water textures (`mrdoob/three.js`: `waternormals.jpg`, `Water_1_M_Normal.jpg`, derived `water_foam.png`) at `512×512` PNG + upgraded dual-scale anti-tiling terrain shader (`10` samplers) and 3-scale UDN Fresnel/caustic/foam ocean shader (`3` samplers) (`assets/THIRD_PARTY_LICENSES.md`)

### V9 Multiplayer P2P V2 Architecture (`doc/design/multi_player_game_design_v2.md`)
- [x] Kept host-authoritative star topology (`NetworkManager` RPCs over `WebRTCMultiplayerPeer`) with tightened `5×5` (`320 m`) interest grid (`INTEREST_RADIUS_ZONES = 2`)
- [x] 3-tier animation sync (`vx, vy, vz` + `PlayerStateFlag` bitmask + on-change `PERSISTENT_POSTURE_MASK` + unreliable one-shot `PlayerActionId` RPCs) and public vs. private player status split (`0 B/s` idle)
- [x] Ship-local passenger sync (`ON_SHIP` + ship UID + local coords/yaw), dirty-only `20 Hz` ship sync (`0 B/s` parked), and web-safe ASCII `[PvP]` / `[BURN]` / `[PSN]` / `[ICE]` / `[PWR]` nameplates
- [x] Revision-locked on-demand chests (`StreamPeerBuffer` binary `PackedByteArray`, optimistic `expected_rev`), zero-tick local `simulate_to_time()` processors & beehives, and fire-and-forget deterministic projectiles (`is_visual_only = true` remotes)
- [x] Bot interest culling & tiered ticks (`15 Hz` `< 25 m` / `5 Hz` `5×5` zone, puppet `_physics_process` disabled), RTT-tolerant Host hit/parry validation, strict 4-step late-join hydration with DEFLATE `ZoneDelta` bundles, and client delta whitelist + proximity checks

### V12 Gameplay, Building, Combat, Dungeons & GM Arena Fixes (`doc/todo/v12.md`)
- [x] Removed bow aiming projectile preview arc, impact ring, and `BowTrajectoryLight` (`player_controller.gd`, `combat_component.gd`) while preserving flying arrow trail & shadowless `OmniLight3D` glow (`projectile.gd`)
- [x] Extended water drowning delay to 3 full minutes (`180 s`, `SWIM_STAMINA_DRAIN_PER_SEC = 100.0 / 180.0`, 1s accumulator at `4.0 HP/s` after `180 s` with empty stamina)
- [x] Disallowed bow/ranged projectiles (`data.is_ranged`) from damaging or destroying trees (`harvestable_node.gd`) while keeping melee axe chopping intact
- [x] Made open doors (`wood_door`, `iron_gate`, `darkwood_gate` — removed obstructing overhead lintel collider) walkable for players & bots while closed doors and all 3 windows (`wood_window`, `glass_window`, `stone_arch_window`) block both players and bots
- [x] Added **Open Admin Console** button to `PauseMenuOverlay` (`PAUSE_ADMIN_CONSOLE`) and `<material_name>=<number>` shorthand (e.g. `wood=100`, `Scrap Iron=25`) in `GMConsole`
- [x] Added timed regrowth for harvested natural resources (`TREE` 15m, `ROCK`/`ORE` 20m, `BERRY_BUSH` 10m world time) tracked via `SaveManager.world_deltas["harvestable_regrow_at"]`, skipped near `build_pieces`, synced on multiplayer `remove_harvestable` / `ZoneDelta` bundles, while ruins/crates stay permanently removed
- [x] Added floating red blood HP bar billboard shader (`assets/shaders/enemy_hp_bar.gdshader`, WebGL 2.0 opaque pass) above attacked bots & bosses (`enemy_base.gd`)
- [x] Complex looping dungeons (`ROOM_HALL`, BFS-sorted multi-vault `ROOM_TREASURE`, loop carving, deterministic child-RNG bot packs incl. corridor patrols & starred guards) + 2 new dungeon biomes (**Frost Caves** in Mountains & **Infested Mines** in Mistlands) with Blender entrance GLBs, loot tables, localized strings & GM console smoke validation
- [x] Removed default bots (`DPSDummy`, wild Boar, tamed Wolf, saddled Lox) from `gm_test_map.tscn` (replaced with opt-in spawn pedestals) and added Frost Caves & Infested Mines portals to Zone H

### V13 Valheim Progression, Cooking, Building & Equipment (`doc/todo/v13.md`)
- [x] Direct crafting station & workbench upgrades (`Lv. 1–5`) via `BuildPiece.upgrade_station()` / `InventoryScreen` **`Upgrade -> Lv.N`** button, stacking cleanly with unique `5m` upgrade props, persisting `station_level`, syncing via `&"upgrade_station"` delta, and refunding upgrade mats on recycle
- [x] Character leveling system (`Lv. 1–50`, XP from completing tasks, killing enemies, and killing bosses) raising Max HP (`+8/lv`), Max Stamina (`+10/lv`), and Carry Weight (`+20/lv`) via `StatModifierStack`, surviving death/respawn, HUD `Lv.N` name + golden XP bar, `GMConsole` `add_xp`/`add_sp`, and WebGL 2.0 golden aura/ring/mote + shadowless `OmniLight3D` XP & Level-Up light effect (`PlayerController.play_xp_light_effect`)
- [x] Stronger skill scaling across all 18 skills (`+1%/lv` damage up to `2.0x`, `1.75x` block armor, `1.35x` sprint, `1.30x` jump, `1.40x` swim speed, `3.5x` sneak backstab, `1.50x` crossbow reload) + **Skill Points** (`+3` per character level) spendable via `[+]` buttons with live stat-bonus readouts in the Skills tab
- [x] 9 new angled beams & poles (`wood_beam_h`, `wood_beam_26`, `wood_beam_45`, `wood_pole_1m`, `wood_pole_4m`, `core_wood_beam_h`, `core_wood_beam_26`, `wood_iron_beam_h`, `wood_iron_beam_45` — **51** build pieces total) with Blender GLBs, `64×64` icons, tilted box colliders (`beam_pitch_deg`/`beam_length`), and cached true-silhouette BuildSystem hologram previews
- [x] Cooking food & raw meats: 9 new items (`raw_deer_meat`, `raw_wolf_meat`, `raw_lox_meat`, `grilled_neck_tail`, `cooked_wolf_meat`, `cooked_lox_meat`, `boar_jerky`, `deer_stew`, `wolf_skewer` — **135** icons total), `neck_tail` reclassified as raw meat, species-specific animal drops, Cauldron recipes, and physical 2-slot `CookingStation` over a lit Campfire (12s cook / 28s burn to Coal, timestamp catch-up, multiplayer sync, GM Zone B rack)
- [x] Dedicated worn-gear equipment slots (`InventoryComponent.equipped_slots`): all 8 worn slots (`HEAD`, `CHEST`, `LEGS`, `CAPE`, `ACCESSORY`, `MAIN_HAND`, `OFF_HAND`, `AMMO`) no longer occupy any of the 32 bag slots; supports drag-to-unequip, full-bag guard, armor/frost/weight/repair/upgrade/gravestone integration, and automatic legacy pre-V13 save migration
- [x] Expanded building catalog (**62** pieces total): added `wood_floor_1x1`, `wood_half_wall`, `wood_stair`, `wood_ladder`, `stone_stair` (smooth 45° sloped ramp colliders), `wood_roof_26`, `wood_roof_45`, `wood_table`, `wood_bench`, `reinforced_chest` (**24** slots), and `blackmetal_chest` (**32** slots) with Blender GLBs, `64×64` icons, `chest_slots` / `is_stair` on `BuildPieceData`, and 6-column scrolling `InventoryScreen` chest grid
- [x] Host P2P from saved `.vweb` worlds & **Import `.vweb`** button: Main Menu Quick Co-op card and `WorldSelectPanel` (Solo + Host P2P + Direct WS tabs) show saved worlds selector and `.vweb` / `.json` importer accepting both binary desktop and JSON web `.vweb` files; hosting a selected save preserves seed, clock, and deltas (`_on_signaling_room_ready` / `_on_host_ws_panel`)

## Not Done / Future Work (`[ ]`)
- [ ] Terrain heightmap sculpting with a Hoe (flatten/raise ground) & farming/crop planting (barley, flax, carrots, turnips)
- [ ] Ogg Vorbis adaptive biome music tracks & full 3D positional SFX pack (currently synthesized `ProceduralAudio`)
- [ ] Lazy per-biome `.pck` streaming packs & dedicated server SQLite/PostgreSQL world persistence
- [ ] Remaining late-biome enemies/NPCs (Wraith, Stone Golem, Fenring, Gjall, Tick, Dvergr, Morgen, Asksvin, Valkyrie, Ice Wraith)
- [ ] Full ship cargo inventory UI (vessels track `cargo_slots` count, no UI chest binding on ships yet)
