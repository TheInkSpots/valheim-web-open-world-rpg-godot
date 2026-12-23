# AGENTS.md — Valheim: Web Edition

Instructions and current project state for AI / LLM agents working in this repo.

## Hard Rules & Conventions

- **Godot Editor stays closed:** All verification runs via headless CLI (`--headless`), never by instructing the user to click inside the editor unless checking rendered visuals.
- **Tool paths (macOS):** `/Applications/Godot.app/Contents/MacOS/Godot` (`4.8-stable`, GL Compatibility / WebGL 2.0, Jolt Physics) and `/Applications/Blender.app/Contents/MacOS/Blender` (`5.3.1`, live Blender MCP available).
- **Strict static typing:** `project.godot` enables `gdscript/warnings/untyped_declaration=1` — explicitly type all variables, parameters, and return values.
- **Web-safe icons (no raw emoji in UI):** Unicode emoji render as tofu boxes in single-threaded WebGL exports. Use `ItemIconLibrary` (`64×64` CC-BY 3.0 `game-icons` PNGs in `assets/icons/items/*.png` with `16×16` fallback, and `64×64` Blender-rendered PNGs in `assets/icons/build/*.png` for build pieces) and ASCII-safe symbols in `Label`/`Button` text. Raw emoji live only as metadata (`emoji_icon`).
- **Blender export standards:** `1 Blender Unit = 1 m`, `+Y Up / -Z forward` on glTF `.glb` export, origin at feet / bottom center `(0, 0, 0)`, max 4 bone weights/vertex, `128×128–256×256` (or `64×64` quantized) Nearest-filter albedo textures. Keep flora GLBs lightweight for WebGL (`< 120 KB`).
- **Scripts as source of truth:** After prototyping interactively via Blender MCP, save a deterministic Python generator in `blender_scripts/build_*.py` (avoiding selection-dependent UI ops and never calling `read_factory_settings()`, which kills the live MCP addon; look up shader nodes by `type`) and export directly into `assets/models/*.glb` (or `assets/icons/build/*.png`).
- **Godot shaders:** Keep foliage/terrain spatial shaders in the opaque pass (do **not** write `ALPHA`, so shadows and depth stay valid). Sync wind/rain via `PixelMaterialLibrary.sync_environment_shaders()`. Force-compile `.gdshader` files headless using `shader.get_shader_uniform_list()`.
- **Procedural landmarks:** Static ruins from `TerrainChunk._build_chunk_landmark()` live on collision layer `1` and must **never** join `"build_pieces"` or `SaveManager.world_deltas`.
- **Single-threaded Web export:** `export_presets.cfg` targets `docs/index.html` with `variant/thread_support=false`.

## Visuals, Shaders & Skill Usage Rules

1. Before implementing rendering, shader, animation, or procedural systems, discover and read the relevant installed Godot skills (visuals, shading, 3D/animation, architecture) from `.agents/skills/`.
2. Every shader and environment setting MUST run cleanly under Godot 4 `--rendering-method gl_compatibility` (WebGL 2.0). Never introduce Forward+-only effects (SDFGI, VoxelGI, VolumetricFog, compute shaders, SSR).
3. Keep draw calls compact: use `MultiMeshInstance3D` for foliage/rocks/debris, shared PBR materials/atlases across ruins and dungeon pieces, and cap shadow-casting lights to the single primary `DirectionalLight3D` (2 shadow splits max on web).
4. After any `.gdshader`, `.glb`, `.tscn`, or `.gd` change, run `godot --headless --path . --import --quit` and smoke-test `res://scenes/debug/gm_test_map.tscn` under `--rendering-method gl_compatibility`.

## What Has Been Built (V1–V12)

Full feature checklist: [doc/todo-list.md](doc/todo-list.md). Design spec: [CONTEXT.md](CONTEXT.md).

- **World & Terrain (`features/world/`):**
  - `world_seed_generator.gd`: 7 decorrelated `FastNoiseLite` layers (domain-warped continents, carved winding rivers, stepped bluffs, broad walkable `FRACTAL_FBM` snow mountain massifs, moisture + temp biome fields), 9 biomes on a 10 km circular disc with waterfall rim, 8 Boss Altars, deterministic `get_landmark_for_chunk()`.
  - `terrain_chunk.gd`: `64m × 64m` ZDO chunks (`20×20` subdivisions), slope-based cliff rock shading, cached 3-blade curved grass tuft `MultiMeshInstance3D`, grove-clustered harvestables, Vegvisirs, static ruins (`stone_circle`, `viking_ruin`, `watchtower_ruin`, `mineral_grove`).
  - `ocean_plane.gd` + `world_streamer.gd` + `sacrificial_stones.gd` + `forsaken_altar.gd` + `gravestone.gd`.
- **3D Assets & Shaders (`assets/`, `blender_scripts/`):**
  - **131** deterministic `.glb` models across `blender_scripts/build_*.py` + 5 shared `AnimationLibrary` `.res` files (`assets/animations/`).
  - **V6 organic flora:** All 6 biome trees & 4 plant/crop patches rebuilt with flared roots, curved tapered trunks/boughs, dappled leaf clusters, drooping pine fronds, outer round berries, 5-petal flax flowers, and bearded barley ears (`22–59 KB` each).
  - **41** Blender-rendered `64×64` transparent isometric build piece icons (`blender_scripts/build_build_icons.py` → `assets/icons/build/*.png`).
  - **6** WebGL 2.0 spatial shaders (`assets/shaders/`): `foliage_wind.gdshader`, `terrain_stylized.gdshader` (10 samplers, dual-scale anti-tiling, triplanar cliffs), `ocean_water.gdshader` (3 samplers, 3-scale UDN ripples, Schlick Fresnel, foam/caustics), `snow_prop_overlay.gdshader`, `character_pbr_rim.gdshader`, `enemy_hp_bar.gdshader` (opaque billboard red blood HP bar) + **13** `512×512` CC0/MIT photo-scanned terrain & water PNGs (`tools/fetch_open_textures.py` → Poly Haven + `mrdoob/three.js`).
  - **126** open CC-BY 3.0 `64×64` transparent item icons (`tools/fetch_open_icons.py` + `tools/rasterize_open_icons.gd` → `assets/icons/items/*.png`).
  - **V7/V12 Dungeons & Ruins:** Sky-pocket `DungeonGenerator` (loop carving, `ROOM_HALL`, BFS-sorted multi-vault `ROOM_TREASURE`, deterministic bot packs) / `DungeonPortal` / `DungeonDeltaStore` across **4 dungeon biomes** (`burial_chamber.tres`, `sunken_crypt.tres`, `frost_cave.tres`, `infested_mine.tres`, 8 dungeon GLBs), `POISpawner` with 9 `RuinConfig` archetypes, **13** `LootTable` resources, `RuinLootChest`, `BreakableCrate`, and recyclable `RuinPart`s.
  - **V7/V8 Characters & Animation:** Gritty CC0 `mint.gg` `female-viking-warrior` PBR shieldmaiden built to `assets/models/characters/viking.glb` (`1.80 MB`, `9,599 tris`, `512×512` diffuse/normal + `256×256` ORM bound to `character_pbr_rim.gdshader`, 25 clips incl. `Swim_Idle`/`Swim_Move` & `Bow_Draw`/`Bow_Shoot`, via `blender_scripts/import_open_viking.py`, `assets/THIRD_PARTY_LICENSES.md`), `VisualRigAdapter` (canonical + KayKit bone compat, `orm_tex` binding, `LocoMode` swim switch, `BowAimBlend`, nocked arrow, immediate death disappear), `AnimationDriver` (`BlendSpace2D`, `PaceScale`, `HitstopScale`), and `ProceduralMotion` (lean, look-at, foot raycasts skipped while swimming, cape/tail spring, fatigue).
  - **V8/V12 Bow VFX & Rules:** Bow aiming preview arc/light removed (keeps physical nocked arrow, camera zoom, and `BowAimBlend`), while fired pooled `Projectile` arrows retain their `3.05 m` additive flight wake & shadowless `OmniLight3D`. Ranged/bow projectiles (`is_ranged`) cannot damage or fell trees (`HarvestableNode.take_damage`).
  - **V7 Chill, Fall & Menu UI:** Continuous `TemperatureSystem` chill meter (`0–100`, Cold 0 DPS, Freezing gentle ramp), softened/capped Fall Damage (`safe = 6m`, `max = 65 HP`), and live 3D campfire `MainMenu` (`ProfileStore`, `MainMenuBackdrop`, `CharacterSelectPanel`, `WorldSelectPanel`, `SettingsPanel`, async `LoadingScreen`).
  - **GM Test Map Zone H:** 4 dungeon portals (Burial Chamber, Sunken Crypt, Frost Caves, Infested Mines), ruin chest/crate, snow chill pads, and `4/6/8/10/14/22m` fall platforms; zero default bots spawned on load (Zones E & G use opt-in spawn pedestals).
- **Player, Survival, Combat & Magic (`features/player/`, `features/combat/`, `features/creatures/`):**
  - Third-person `CharacterBody3D`, 3-min (`180 s`) water drowning delay (`SWIM_STAMINA_DRAIN_PER_SEC = 100.0 / 180.0`, 1s tick after `180 s` at empty stamina), dynamic bow aim focus/zoom, live 3D weapon/shield/helm swapping (`VisualRigAdapter.sync_player_equipment()`), 3-hit combos, parry/stagger, stealth backstab, floating red blood HP bar on attacked bots (`enemy_hp_bar.gdshader`), 18 skills, dodge roll, fall damage.
  - Default **100 Stamina** (`18/s` regen, configurable via `data/game_config.json` / `GameConfig.base_stamina`, properly honored on recompute & respawn), 25 base HP, 0 base Eitr, 3-slot food system, comfort/rested, weather/biome effects, Forsaken powers (`[F]`).
  - Taming/breeding/offspring maturation (`TameableComponent`), Wolf Follow/Stay, Lox Saddle mount, Blood Magic (`DeadRaiserStaff` + `SummonedSkeleton` + `Staff of Protection`).
  - **Building & Processing (`features/building/`):**
  - Free-architecture building (structural support graph, collapse & indoor smoke simulation intentionally removed), snapping, 16-step rotation, build-on-ruins (`world_ruins` surface placement, never joining `"build_pieces"`), cached hologram/scene pools (stutter-free), rain-sensitive campfires, **6 interactive Doors & Windows** (`wood_door`, `iron_gate`, `darkwood_gate`, `wood_window`, `glass_window`, `stone_arch_window` — 41 pieces total; open doors omit the overhead lintel collider so players & bots walk cleanly through, while closed doors and all 3 windows block both players & bots), 6 crafting stations with roof/fire checks & unique upgrades, 5 dedicated processing queues (`ProcessingStation`), `Beehive`, Portals, Beds (after-noon `12:00+`, lying animation, multiplayer unanimous wait-all, ~1s blackout), 10-slot synced Chests (`5×2` Drag-and-Drop `ItemSlot` UI).
  - Timed regrowth for natural harvestables (`TREE` 15m, `ROCK`/`ORE` 20m, `BERRY_BUSH` 10m via `SaveManager.world_deltas["harvestable_regrow_at"]` + `WorldStreamer.check_harvestable_regrowth()`, skipped within `2.5 m` of `build_pieces`; ruins & crates stay permanently removed).
- **UI, Maps, Tasks & Multiplayer (`features/ui/`, `common/`, `server/`):**
  - HUD modeled on `doc/img/HUD1.png` (`HudVitalsOrb`, 8-slot hotbar dock, `HudCompassBar`, `32×32` shaded `HudCircularMinimap` w/ rim-clamped Last Death marker), 3-column `InventoryScreen` with live 3D preview & Free Repair, category-filtered Blender-icon `BuildMenu` (`[B]`), interactive `1x–16x` zoom/pan topographic `WorldMapOverlay` (`[M]`, magenta X Last Death marker).
  - **45-task Viking Saga** across 9 phases (`common/data/progression_tasks.gd`), `TaskTracker` (`[J]`, max 3 HUD cards + live item counts + wildcard events), and expandable **Full Saga Quest Journal** (`[All]` button, `760×540`).
  - **Multiplayer P2P V2 (`doc/design/multi_player_game_design_v2.md`):** WebRTC P2P via Node.js WSS signaling (`server/signaling-server.js`, host-authoritative star topology, `5×5` `INTEREST_RADIUS_ZONES = 2`), 3-tier animation sync (`vx, vy, vz` + `PlayerStateFlag` bitmask + `PlayerActionId` RPCs), public/private player status split (`0 B/s` idle), ship-local passenger sync, dirty-only `20 Hz` ship sync, revision-locked binary `StreamPeerBuffer` chests, zero-tick local `simulate_to_time()` processors & beehives, fire-and-forget `is_visual_only` projectiles, tiered bot ticks (`15 Hz` `<25 m` / `5 Hz` `5×5`) with disabled puppet physics & RTT-tolerant Host hit/parry validation, strict 4-step late-join hydration with DEFLATE `ZoneDelta` bundles, client delta whitelist + proximity checks, web-safe ASCII `[PvP]`/status nameplates, `MultiplayerSocialPanel` at `layer = 10` click-through passive mode, initial pointer-lock capture on world entry, enemy vertical/LOS wall attack guards, delta-only saves (`SaveManager`), and `GMConsole` (`~`/`F5` or Pause > **Open Admin Console**, supports `<material_name>=<number>` e.g. `wood=100`) + `scenes/debug/gm_test_map.tscn`.

## Not Yet Implemented

1. Hoe terrain sculpting & crop farming/planting
2. Ogg Vorbis adaptive biome music & 3D SFX pack (currently synthesized `ProceduralAudio`)
3. Lazy per-biome `.pck` streaming & dedicated server SQLite/PostgreSQL persistence
4. Remaining late-biome enemies/NPCs (Wraith, Stone Golem, Fenring, Gjall, Tick, Dvergr, Morgen, Asksvin, Valkyrie, Ice Wraith)
5. Ship cargo inventory UI (vessels track `cargo_slots`, no chest UI yet)

## Required Verification Gate Before Finishing Any Task

1. **Reimport assets** (on macOS, `--import` may need to run outside the sandbox if `EditorPaths` config dir is unwritable):
   `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import --quit`
2. **Syntax-check changed GDScript files** (note: standalone `--check-only -s` does not load autoloads, so `Identifier not found: <Autoload>` is expected; full compilation is verified by step 3):
   `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --check-only -s <file>`
3. **Run full automated test suite** (baseline as of V12: **303 passed, 0 failed**, `NO_SHADER_ERRORS`):
   `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . res://tests/test_runner.tscn`
4. **Smoke-test target scenes** under `gl_compatibility` (grep logs for `SHADER ERROR|SCRIPT ERROR`):
   - `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --quit-after 300 --rendering-method gl_compatibility res://scenes/main_game.tscn`
   - `/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --quit-after 300 --rendering-method gl_compatibility res://scenes/debug/gm_test_map.tscn`
