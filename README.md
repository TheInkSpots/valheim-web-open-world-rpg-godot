# Valheim: Web Edition (Godot 4.8)

Demo : https://theinkspots.github.io/valheim-web-open-world-rpg-godot/

A third-person open-world Norse survival action-RPG built with **Godot Engine 4.8**, engineered specifically for **Web Browser (HTML5 / WebAssembly / WebGL 2.0)** and desktop play, supporting **1–10 players** over WebSockets.

---

## Godot Engine & Rendering Configuration

| Setting | Value | Rationale |
| :--- | :--- | :--- |
| **Godot Version** | `4.8.stable` | Modern Godot 4 GDScript 2.0, Jolt Physics, and WebGL 2.0 support |
| **Renderer** | **Compatibility (`gl_compatibility`)** — *NOT Forward+* | **Forward+ (Vulkan/D3D12) is not supported in web browsers.** Compatibility targets OpenGL ES 3.0 / WebGL 2.0 so the game runs natively in desktop and mobile browsers without downloads. |
| **Mobile Renderer** | `gl_compatibility` | Unified rendering path across desktop, web, and mobile |
| **Physics Engine** | **Jolt Physics** (`3d/physics_engine="Jolt Physics"`) | High-performance, stable 3D physics at `60` physics ticks/sec |
| **Viewport & Stretch** | `1280×720`, `canvas_items`, `expand` | Responsive HUD and menus across aspect ratios |
| **Texture Filtering** | `TEXTURE_FILTER_NEAREST` (64×64 procedural pixel textures) | Low VRAM footprint with Valheim's signature low-res stylized 3D aesthetic |
| **Texture Compression** | S3TC/BPTC (Desktop) + ETC2/ASTC (Mobile) | Minimizes WebGL VRAM and download size |
| **Shadows & Foliage** | Single `DirectionalLight3D` (2-split CSM) + `MultiMeshInstance3D` | Keeps WebGL draw calls and GPU shadow cost within browser frame budgets |
| **Web Threading** | Single-threaded fallback (`variant/thread_support=false`) | Runs on any static host without strictly requiring `COOP`/`COEP` `SharedArrayBuffer` headers |
| **GDScript Strictness** | `untyped_declaration=1` (Warn) | Enforces typed GDScript for performance and compile-time safety |

### 3D Physics Collision Layers

| Layer | Name | Used By |
| :---: | :--- | :--- |
| 1 | `Terrain` | Procedural terrain chunks, trees, rocks, ores, altars |
| 2 | `Building` | Player-built structural pieces, roofs, crafting stations |
| 3 | `Player` | `PlayerController` (`CharacterBody3D`) |
| 4 | `Enemy` | `EnemyBase` and `BossController` |
| 5 | `Interactable` | Pickups, Vegvisir, Sacrificial Stones, Gravestones, Beds, Portals |
| 6 | `Projectile` | Arrows, crossbow bolts, fireballs, frost bolts, thrown spears |
| 7 | `Ship` | Raft, Karve, Longship, Drakkar |
| 8 | `Hazard` | Environmental hazards |

---

## Architecture (Feature-Based Layout)

The project follows a decoupled **Signal Up, Call Down** architecture with feature-based directories and lean Autoload singletons:

```text
├── project.godot                  # Engine config, Autoloads, InputMap, Collision layers
├── export_presets.cfg             # Preconfigured HTML5/Web export preset
├── web/index.html                 # Relative-path custom HTML5 loading shell
├── common/
│   ├── autoloads/
│   │   ├── event_bus.gd           # Typed global lifecycle & HUD Signal Bus
│   │   ├── world_clock.gd         # 30-min day/night (21m day / 9m night), weather, wind
│   │   ├── item_database.gd       # O(1) StringName registry (items, foods, recipes, builds, 8 bosses)
│   │   ├── save_manager.gd        # Seed + Delta persistence (FileAccess, Web localStorage, .vweb JSON)
│   │   ├── network_manager.gd     # WebSocketMultiplayerPeer (1-10 players), 64m ZDO culling, rate limiter
│   │   ├── web_platform_bridge.gd # Pointer Lock, visibilitychange auto-pause, beforeunload guard
│   │   └── procedural_audio.gd    # Synthesized zero-download Norse SFX & 3D spatial audio
│   ├── data/                      # Typed Resources & RefCounted DTOs (ItemData, DamageData, RecipeData, BuildPieceData, BossData, FoodSlotState)
│   └── visuals/
│       └── pixel_material_library.gd # Nearest-neighbor procedural pixel textures & material cache
├── features/
│   ├── world/                     # WorldSeedGenerator, TerrainChunk, WorldStreamer, OceanPlane, SacrificialStones, ForsakenAltar, HarvestableNode, LootPickup, Gravestone
│   ├── player/                    # player.tscn, PlayerController, SurvivalStatsComponent, SkillComponent, InventoryComponent, CombatComponent, InteractionComponent
│   ├── combat/                    # HealthComponent, Projectile, DamagePopup3D
│   ├── enemies/                   # EnemyBase, BossController (8 Forsaken Bosses), EnemySpawner
│   ├── building/                  # BuildSystem, BuildPiece (structural support graph), SmokeVolume
│   ├── sailing/                   # ShipController (Raft, Karve, Longship, Drakkar)
│   └── ui/                        # main_menu.tscn, GameHUD, InventoryScreen, WorldMapOverlay, BuildMenu
├── scenes/
│   └── main_game.tscn             # Playable world scene assembling all systems
└── tests/
    └── test_runner.tscn           # Headless automated verification suite (51 assertions)
```

---

## Core Gameplay Systems

* **Procedural World & 9 Biomes:** Deterministic 64-bit `FastNoiseLite` 10km circular disc surrounded by an endless waterfall edge. Origin `(0, 0)` always spawns **Meadows** and the **Sacrificial Stones**, radiating outward through **Black Forest**, **Swamps**, **Mountains**, **Plains**, **Oceans**, **Mistlands**, **Ashlands**, and **Deep North**.
* **Survival & 3-Slot Food System:** Base `25 HP`, `50 Stamina`, and `0 Eitr` (unlocked via Mistlands Eitr foods). Up to 3 unique foods active simultaneously, decaying below 50% duration. Includes **Rested/Comfort**, **Wet**, **Cold**, **Freezing**, **Poison**, **Smoked**, and 10-minute **No Skill Drain** buffs.
* **18 Learn-by-Doing Skills (0–100):** Weapon, Magic, Utility, and Movement skills scale damage, stamina/Eitr cost, block armor, sprint speed, jump height, and bow draw speed, with a 5% death penalty guarded by *No Skill Drain*.
* **Tactile Action Combat & Consensual PvP:** 3-hit primary melee combos (3rd hit 2×), secondary attacks, Bows, Crossbows, Elemental & Blood Magic staves, directional Blocking, **0.25s Parry window** (staggers attacker for 2× critical damage), Dodge Roll i-frames, physical/elemental damage types, and mutual-consent PvP toggle.
* **Structural Building & Smoke Simulation:** Hammer snapping with 16-step (`22.5°`) rotation, 20m Workbench/Stonecutter/Black Forge radius, color-coded structural integrity (**Blue → Green → Yellow → Orange → Dark Red → Collapse**) across Wood, Core Wood, Stone, Wood-Iron, and Black Marble, plus rising 3D smoke that suffocates players and smothers unvented fires.
* **Sailing & Naval Navigation:** **Raft**, **Karve**, **Longship**, and **Drakkar** with wave buoyancy, 45° headwind dead-zone tacking/paddling, Full Sail wind speed, and Moder's guaranteed tailwind power.
* **8 Forsaken Bosses:** Eikthyr, The Elder, Bonemass, Moder, Yagluth, The Queen, Fader, and The Frost Sovereign—each with deterministic altars, Vegvisir discovery, progression key drops, and Trophy hooks at the Sacrificial Stones unlocking active `F` Forsaken Powers.

---

## Controls

| Input | Action |
| :--- | :--- |
| `W A S D` | Move / Ship Throttle & Rudder |
| `Shift` / `Space` / `Ctrl` | Sprint / Jump / Sneak |
| `Left-Click` | Primary Attack / Draw Bow / Place Building Piece |
| `Right-Click` | Block & Parry (0.25s) / Dismantle Piece (with Hammer) |
| `Middle-Click` | Secondary Weapon Attack |
| `Right-Click + Space` | Dodge Roll (i-frames) |
| `1`–`8` | Hotbar Equip / Eat Food |
| `E` | Interact (Pick up, Vegvisir, Altar, Trophy, Bed, Portal, Ship Helm, Gravestone) |
| `F` | Activate Forsaken Power |
| `B` | Open Hammer Build Menu (`Q` / `R` or Mouse Wheel to rotate) |
| `Tab` | Inventory, Crafting, Skills, PvP Toggle & World Save |
| `M` | Full-Screen Procedural World Map (with Fog-of-War & Boss Markers) |
| `Esc` | Pause / Release Pointer Lock |

---

## Running, Testing & Web Export

* **Play in Godot Editor:** Open `project.godot` in Godot 4.8 and press `F5`.
* **Run Headless Test Suite:**
  ```bash
  /Applications/Godot.app/Contents/MacOS/Godot --headless --path . res://tests/test_runner.tscn
  ```
* **Host Dedicated Headless Server:**
  ```bash
  /Applications/Godot.app/Contents/MacOS/Godot --headless --path . -- --server
  ```
* **Export to Web (HTML5):** Open **Project → Export** and use the preconfigured **Web** preset in `export_presets.cfg` (outputs to `build/web/index.html` using `web/index.html`).
