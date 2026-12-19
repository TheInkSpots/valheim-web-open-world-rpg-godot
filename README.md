# Valheim: Web Edition (Godot 4.8)

Demo: https://theinkspots.github.io/valheim-web-open-world-rpg-godot/

A third-person open-world Norse survival action-RPG built with **Godot Engine 4.8**, engineered for **Web Browser (HTML5 / WebAssembly / WebGL 2.0)** and desktop play, supporting **1–10 players** via **WebRTC P2P** with a lightweight Node.js WSS signaling server.

---

## Godot Engine & Rendering Configuration

| Setting | Value | Rationale |
| :--- | :--- | :--- |
| **Godot Version** | `4.8.stable` | Modern Godot 4 GDScript 2.0, Jolt Physics, and WebGL 2.0 support |
| **Renderer** | **Compatibility (`gl_compatibility`)** — *NOT Forward+* | Forward+ (Vulkan/D3D12) is unavailable in browsers; Compatibility targets OpenGL ES 3.0 / WebGL 2.0 |
| **Mobile Renderer** | `gl_compatibility` | Unified rendering path across desktop, web, and mobile |
| **Physics Engine** | **Jolt Physics** (`3d/physics_engine="Jolt Physics"`) | Stable 3D physics at `60` physics ticks/sec |
| **Viewport & Stretch** | `1280×720`, `canvas_items`, `expand` | Responsive HUD and menus across aspect ratios |
| **Texture Filtering** | `TEXTURE_FILTER_NEAREST` | Low VRAM footprint with Valheim's crisp low-res stylized look |
| **UI Item Icons** | Procedural `16×16` pixel `ImageTexture` (`ItemIconLibrary`) | Identical crisp icons on Web & desktop (zero emoji/font tofu issues) |
| **Shadows & Foliage** | Single `DirectionalLight3D` (2-split CSM) + `MultiMeshInstance3D` | Keeps WebGL draw calls and shadow cost within browser budgets |
| **Web Threading** | Single-threaded fallback (`variant/thread_support=false`) | Runs on GitHub Pages without requiring `COOP`/`COEP` headers |
| **GDScript Strictness** | `untyped_declaration=1` (Warn) | Enforces typed GDScript for safety and clarity |

### 3D Physics Collision Layers

| Layer | Name | Used By |
| :---: | :--- | :--- |
| 1 | `Terrain` | Procedural terrain chunks, trees, rocks, ores, altars |
| 2 | `Building` | Player-built structural pieces, roofs, crafting stations, processors |
| 3 | `Player` | `PlayerController` (`CharacterBody3D`) & `RemoteVikingAvatar` |
| 4 | `Enemy` | `EnemyBase`, `BossController`, tameables |
| 5 | `Interactable` | Pickups, Vegvisir, Sacrificial Stones, Gravestones, Beds, Portals, Beehives |
| 6 | `Projectile` | Arrows, crossbow bolts, fireballs, frost bolts, thrown spears |
| 7 | `Ship` | Raft, Karve, Longship, Drakkar |
| 8 | `Hazard` | Environmental hazards |

---

## Architecture (Feature-Based Layout)

```text
├── project.godot                      # Engine config, Autoloads, InputMap, Collision layers
├── export_presets.cfg                 # HTML5/Web export preset -> docs/index.html
├── data/
│   ├── game_config.json               # Default bots, clock, weather, vitals, GM flags
│   ├── creatures/{boar,wolf,lox}.tres # TameableConfig resources
│   └── processors/*.tres              # Kiln, Smelter, Blast Furnace, Spinning Wheel, Windmill
├── blender_scripts/                   # Deterministic Blender generators (123 .glb models)
├── assets/
│   ├── models/**                      # Characters, 19 creatures, 8 bosses, gear, buildings, ships, world props
│   └── animations/*.res               # Shared humanoid & quadruped AnimationLibrary resources
├── server/                            # Node.js WebRTC signaling server + Cloudflare Quick Tunnel config
├── common/
│   ├── autoloads/                     # EventBus, GameConfig, WorldClock, ItemDatabase, SaveManager, NetworkManager, WebPlatformBridge, ProceduralAudio
│   ├── data/                          # ItemData, DamageData, RecipeData, BuildPieceData, BossData, ProcessorConfig, TameableConfig, ProgressionTasks
│   └── visuals/                       # PixelMaterialLibrary, ItemIconLibrary (16x16 Web-safe pixel icons)
├── features/
│   ├── world/                         # WorldSeedGenerator, TerrainChunk, WorldStreamer, OceanPlane, SacrificialStones, ForsakenAltar, HarvestableNode, LootPickup, Gravestone
│   ├── player/                        # player.tscn, PlayerController (bow aim zoom, dynamic weapon swap), SurvivalStats, Skill, Inventory, Combat, Interaction, RemoteVikingAvatar
│   ├── combat/                        # HealthComponent, Projectile, DamagePopup3D, DeadRaiserStaff
│   ├── creatures/                     # TameableComponent, SummonedSkeleton, MinionAIController
│   ├── enemies/                       # EnemyBase, BossController (8 Forsaken Bosses), EnemySpawner
│   ├── building/                      # BuildSystem (cached previews & fast support graph), BuildPiece, ProcessingStation, Beehive, SmokeVolume
│   ├── sailing/                       # ShipController (Raft, Karve, Longship, Drakkar)
│   ├── visuals/                       # VisualRigAdapter (sockets, AnimationTree, caching, fallback)
│   ├── debug/                         # GMConsole (~ / F5)
│   └── ui/                            # MainMenu, GameHUD (HudVitalsOrb, HudCompassBar, HudCircularMinimap), ItemSlot, InventoryScreen, BuildMenu, WorldMapOverlay, TaskTracker, MultiplayerSocialPanel
├── scenes/
│   ├── main_game.tscn                 # Playable open-world scene
│   └── debug/gm_test_map.tscn         # 120m x 120m GM Testing Arena (Zones A–G)
├── doc/
│   ├── todo-list.md                   # Complete feature status (v1–V4)
│   └── design/                        # char_obj_map.md & 3d_models_checklist.md
└── tests/
    └── test_runner.tscn               # Headless automated verification suite
```

---

## Core Gameplay Systems

* **Procedural World & 9 Biomes:** Deterministic 64-bit `FastNoiseLite` 10km disc with endless waterfall edge. Origin `(0, 0)` spawns **Meadows** and the **Sacrificial Stones**, radiating outward through **Black Forest**, **Swamps**, **Mountains**, **Plains**, **Oceans**, **Mistlands**, **Ashlands**, and **Deep North**.
* **Survival, 3-Slot Food & Skills:** Base `25 HP`, `50 Stamina`, `0 Eitr` (unlocked by Mistlands foods), Rested/Comfort, Wet/Cold/Freezing/Poison/Smoked/Burning, encumbrance (`300` base), 18 learn-by-doing skills (`0–100`), Gravestone drops, and *No Skill Drain* protection.
* **Crafting Stations, Upgrades & Processing Queues:** All 6 stations with physical checks (roof/shelter, lit fire below cauldron), unique `5.0m` upgrade props, durability wear, Free Repair, `★1–★4` upgrades, plus automated timestamp-catch-up **Charcoal Kiln**, **Smelter**, **Blast Furnace**, **Spinning Wheel**, **Windmill**, and **Beehive**.
* **Taming, Breeding & Blood Magic:** Tame/breed Boars, Wolves (Follow/Stay), and Lox (saddle mount + stomp) with star inheritance; **Dead Raiser** summons melee/archer skeletons capped by Blood Magic skill, and **Staff of Protection** bubbles allies.
* **123 Custom Blender `.glb` Models & Dynamic Gear:** Sculpted low-poly rigs for the Viking, all 19 biome creatures, all 8 bosses, 4 ships, buildings, upgrades, processors, world props, and weapons/shields/helms. Equipping or switching hotbar slots dynamically swaps the 3D mesh on the Viking's sockets (live world + Inventory preview).
* **Combat & Bow Aim Focus:** 3-hit melee combo, secondary throw, Bows with **over-the-shoulder zoom & dynamic reticle tightening**, Crossbow, elemental & blood staves, blocking, `0.25s` parry stagger (`2×` crit), dodge roll i-frames, and consensual PvP.
* **Structural Building:** Snapping Hammer building with cached previews, 16-step rotation, 20m station radius, color-coded structural support (**Blue -> Green -> Yellow -> Orange -> Dark Red -> Collapse**), smoke simulation, Portals, Beds, and synced Chests.
* **HUD & UI (`doc/img/HUD1.png` inspired):** Circular dual-arc **HP / Stamina / Eitr** medallion (`HudVitalsOrb`), bottom-center dark-wood/bronze **8-slot Hotbar Dock** flanked by Gear & Forsaken orbs, compact pixel-icon food cards, circular biome minimap, compass bar, 3-column `InventoryScreen`, collapsible `[J]` `TaskTracker`, and compact 4-line lower-right World Chat.
* **WebRTC P2P Multiplayer:** Host-authoritative sync via `server/signaling-server.js` (Cloudflare Quick Tunnel URL input + `?ws=` URL param), synced bots/bosses/objects/chests/processors/beehives/ships/clock/weather/PvP, Online Players Board (`[O]`), and debug log diagnostics.

---

## Controls

| Input | Action |
| :--- | :--- |
| `W A S D` | Move / Ship Throttle & Rudder |
| `Shift` / `Space` / `Ctrl` | Sprint / Jump / Sneak |
| `Left-Click` | Primary Attack / Hold to Draw & Zoom Bow / Place Build Piece |
| `Right-Click` | Block & Parry (`0.25s`) / Dismantle Piece (with Hammer) |
| `Middle-Click` | Secondary Weapon Attack / Throw Spear |
| `Right-Click + Space` | Dodge Roll (i-frames) |
| `1`–`8` | Hotbar Equip / Eat Food |
| `E` | Interact (Pick up, Stations, Processors, Beehives, Mounts, Bed, Portal, Ship Helm, Gravestone) |
| `F` | Activate Forsaken Power |
| `B` | Open Hammer Build Menu (`Q` / `R` or Mouse Wheel to rotate) |
| `Tab` | 3-Column Inventory, Equipment, Crafting, Upgrades, Skills, PvP & Save |
| `J` | Toggle Guided Task Tracker |
| `M` | Full-Screen Procedural World Map |
| `O` | Online Players Board & Network Debug Log |
| `Enter` | Type in lower-right World Chat |
| `~` / `F5` | Toggle GM Debug Console (when enabled) |
| `Esc` | Pause / Release Pointer Lock |

---

## Running, Testing & Web Export

* **Headless Test Suite:**
  ```bash
  /Applications/Godot.app/Contents/MacOS/Godot --headless --path . res://tests/test_runner.tscn
  ```
* **Export Web Build (GitHub Pages `docs/`):**
  ```bash
  /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --export-release "Web" docs/index.html
  ```
* **Signaling Server (Multiplayer):**
  ```bash
  cd server && pnpm start
  ```
