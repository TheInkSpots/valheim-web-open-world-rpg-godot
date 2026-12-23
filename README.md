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
| **UI Icons** | Procedural `16×16` pixel `ImageTexture` (`ItemIconLibrary`) + `35` Blender-rendered `64×64` build icons (`assets/icons/build/*.png`) | Identical crisp icons on Web & desktop (zero emoji/font tofu issues) |
| **Shaders & Foliage** | 3 custom `.gdshader` files (`foliage_wind`, `terrain_stylized`, `ocean_water`) + 2-split CSM + curved grass `MultiMeshInstance3D` | Opaque wind sway, cliff strata, wet shorelines, Fresnel waves within WebGL budgets |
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
├── blender_scripts/                   # Deterministic Blender generators (123 .glb models + build_build_icons.py)
├── assets/
│   ├── models/**                      # Characters, organic trees/plants, 19 creatures, 8 bosses, gear, buildings, ships, world props
│   ├── icons/build/*.png              # 35 Blender-rendered 64x64 transparent isometric build piece icons
│   ├── shaders/*.gdshader             # foliage_wind, terrain_stylized, ocean_water (GL Compatibility / WebGL 2.0)
│   └── animations/*.res               # Shared humanoid & quadruped AnimationLibrary resources
├── server/                            # Node.js WebRTC signaling server + Cloudflare Quick Tunnel config
├── common/
│   ├── autoloads/                     # EventBus, GameConfig, WorldClock, ItemDatabase, SaveManager, NetworkManager, WebPlatformBridge, ProceduralAudio
│   ├── data/                          # ItemData, DamageData, RecipeData, BuildPieceData, BossData, ProcessorConfig, TameableConfig, ProgressionTasks (45 tasks)
│   └── visuals/                       # PixelMaterialLibrary (caches & shader sync), ItemIconLibrary (16x16 pixel + 64x64 build icons)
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
│   ├── todo-list.md                   # Complete feature status (V1–V6)
│   └── design/                        # char_obj_map.md & 3d_models_checklist.md
└── tests/
    └── test_runner.tscn               # Headless automated verification suite (209 passed, 0 failed)
```

---

## Core Gameplay Systems

* **Procedural World & 9 Biomes:** Deterministic 64-bit `FastNoiseLite` 10km disc (7 decorrelated layers: domain-warped continents, carved winding rivers, stepped bluffs, ridged alpine peaks, moisture + temp fields) with endless waterfall edge and deterministic static ruins (`stone_circle`, `viking_ruin`, `watchtower_ruin`, `mineral_grove`) across `20×20` slope-shaded `64m × 64m` chunks. Origin `(0, 0)` spawns **Meadows** and the **Sacrificial Stones**, radiating outward through **Black Forest**, **Swamps**, **Mountains**, **Plains**, **Oceans**, **Mistlands**, **Ashlands**, and **Deep North**.
* **Survival, 3-Slot Food & Skills:** Base `25 HP`, **`100 Stamina`** (`18/s` base regen, configurable via `data/game_config.json`), `0 Eitr` (unlocked by Mistlands foods), Rested/Comfort, Wet/Cold/Freezing/Poison/Smoked/Burning, encumbrance (`300` base), 18 learn-by-doing skills (`0–100`), Gravestone drops, and *No Skill Drain* protection.
* **Crafting Stations, Upgrades & Processing Queues:** All 6 stations with physical checks (roof/shelter, lit fire below cauldron), unique `5.0m` upgrade props, durability wear, Free Repair, `★1–★4` upgrades, plus automated timestamp-catch-up **Charcoal Kiln**, **Smelter**, **Blast Furnace**, **Spinning Wheel**, **Windmill**, and **Beehive**.
* **Taming, Breeding & Blood Magic:** Tame/breed Boars, Wolves (Follow/Stay), and Lox (saddle mount + stomp) with star inheritance; **Dead Raiser** summons melee/archer skeletons capped by Blood Magic skill, and **Staff of Protection** bubbles allies.
* **123 Custom Blender `.glb` Models, Organic Flora & Shaders:** Sculpted low-poly rigs for the Viking, all 19 biome creatures, all 8 bosses, 4 ships, buildings, upgrades, processors, world props, and weapons/shields/helms. V6 rebuilt all 6 biome trees & 4 plant/crop patches with flared roots, curved boughs, dappled leaf clusters, drooping pine fronds, outer round berries, 5-petal flax flowers, and bearded barley ears (`22–59 KB` each), animated by `foliage_wind.gdshader` alongside `terrain_stylized.gdshader` and `ocean_water.gdshader`. Equipping or switching hotbar slots dynamically swaps the 3D mesh on the Viking's sockets (live world + Inventory preview).
* **Combat & Bow Aim Focus:** 3-hit melee combo, secondary throw, Bows with **over-the-shoulder zoom & dynamic reticle tightening**, Crossbow, elemental & blood staves, blocking, `0.25s` parry stagger (`2×` crit), dodge roll i-frames, and consensual PvP.
* **Structural Building:** Snapping Hammer building with cached previews, 16-step rotation, 20m station radius, color-coded structural support (**Blue -> Green -> Yellow -> Orange -> Dark Red -> Collapse**), smoke simulation, Portals, Beds, and synced Chests.
* **HUD, Map & Saga Journal (`doc/img/HUD1.png` inspired):** Circular dual-arc **HP / Stamina / Eitr** medallion (`HudVitalsOrb`), bottom-center dark-wood/bronze **8-slot Hotbar Dock** flanked by Gear & Forsaken orbs, compact pixel-icon food cards, cached `32×32` shaded circular topographic minimap, compass bar, 3-column `InventoryScreen`, category-filtered Blender-icon `BuildMenu` (`[B]`), interactive `1x–16x` zoom/pan hillshaded `WorldMapOverlay` (`[M]`), collapsible `[J]` `TaskTracker` (max 3 HUD cards + live item counts + `[All]` **45-task / 9-phase Full Saga Quest Journal**), and compact 4-line lower-right World Chat.
* **WebRTC P2P Multiplayer:** Host-authoritative sync via `server/signaling-server.js` (Cloudflare Quick Tunnel URL input + `?ws=` URL param), synced bots/bosses/objects/chests/processors/beehives/ships/clock/weather/PvP, Online Players Board (`[O]`), and debug log diagnostics.

# Game Design Document: Valheim Web Edition

**Document Version:** 1.1 (Updated for V1–V6 Implementation — see [doc/todo-list.md](doc/todo-list.md) and [AGENTS.md](AGENTS.md))

**Genre:** Third-Person Open-World Survival / Action-RPG

**Target Platform:** Web Browser (Desktop HTML5 / WebAssembly / WebGL 2.0)

**Engine:** Godot Engine 4.8 (GL Compatibility Renderer + Jolt Physics)

**Player Count:** 1–10 Players (Co-op PVE with Optional PVP Toggle)

---

## 1. Executive Summary & Design Pillars

**High Concept:** Players take on the role of battle-slain Vikings transported to Valheim, the tenth Norse world—a brutal, procedurally generated purgatory. Starting with nothing, up to ten players must forage, hunt, build fortified settlements, sail across treacherous seas, and defeat eight ancient Forsaken bosses to prove their worth to Odin.

### Core Design Pillars

1. **Brutal yet Fair Survival:** Players do not starve to death; instead, nutrition empowers them. Preparation (food, rested buffs, proper gear) determines survival in harsher biomes.
2. **Tactile Action Combat:** Deliberate stamina management, directional blocking, timed parries, and damage-type weaknesses reward skill over button-mashing.
3. **Expressive, Physics-Driven Building:** Structural integrity mechanics force players to engineer realistic timber, stone, and marble structures while managing indoor smoke ventilation.
4. **Frictionless Web Multiplayer:** Instant browser-based entry via shareable room links, delivering a full 3D cooperative survival experience without client downloads, leveraging low-resolution stylized art to achieve high frame rates under WebGL 2.0 constraints.

### Core Gameplay Loop

1. **Explore & Gather:** Venture into the current tier's biome to harvest wood, ore, hides, and food ingredients.
2. **Build & Craft:** Return to base (by foot or boat) to smelt metals, cook higher-tier meals, upgrade workbenches, and fortify shelters.
3. **Prepare & Summon:** Locate the biome's Vegvisir (runestone) to reveal the boss altar, gather summoning offerings, and challenge the biome's Forsaken boss.
4. **Ascend:** Hang the boss trophy at the central Sacrificial Stones to unlock a new Forsaken Power and use the boss's key drop to unlock progression into the next biome.

---

## 2. World Generation & Biomes

### Procedural World Architecture

Upon world creation, the host inputs or generates an alphanumeric **World Seed** (64-bit integer hash). The world is a circular disc (~10,000m radius) surrounded by an endless waterfall edge.

* **Deterministic Noise Stacking (`features/world/world_seed_generator.gd`):** Built using **7 decorrelated `FastNoiseLite` layers** derived from `world_seed` — continent fBm, domain coordinate warp (`±95m`), rolling Perlin detail, ridged alpine mountains, carved winding river channels, moisture, and temperature — combined with radial distance gradients from `(0, 0)`.
* **Terrain Chunks & Landmarks (`features/world/terrain_chunk.gd`):** Active `64m × 64m` ZDO chunks (`20×20` subdivisions) apply slope-based cliff rock shading, sandy shorelines, bathymetry darkening, grove-clustered harvestables, curved 3-blade `MultiMeshInstance3D` grass tufts, Vegvisir runestones, and deterministic static ruins (`stone_circle`, `viking_ruin`, `watchtower_ruin`, `mineral_grove`). Procedural dungeon interiors are planned future work.
* **Radial Difficulty Scaling:** The center always spawns the **Meadows** and the central **Sacrificial Stones**. Difficulty radiates outward—early biomes cluster near the center, while late-game biomes (Mistlands, Ashlands, Deep North) generate at the outer edges and polar caps.
* **Day/Night & Weather Cycle:** A full day lasts **30 real-time minutes** (21 minutes day, 9 minutes night). Nighttime drops ambient temperature (inflicting the *Cold* debuff without fire/frost resistance) and spawns stronger, starred enemy variants. Weather states (Clear, Rain, Thunderstorm, Fog, Snowstorm, Ash Rain) dynamically affect visibility, fire extinguishing, and ocean wave height.

### Biome Progression Matrix

| Tier | Biome | Primary Resources | Signature Threats | Environmental Hazards | Boss |
| --- | --- | --- | --- | --- | --- |
| **1** | **Meadows** | Wood, Flint, Leather, Berries, Honey | Greylings, Boars, Necks | Rain (Wet debuff) | **Eikthyr** |
| **2** | **Black Forest** | Core Wood, Copper, Tin, Thistle | Greydwarves, Trolls, Skeletons | Dense canopy, Burial Chambers | **The Elder** |
| **3** | **Swamps** | Iron (Sunken Crypts), Ancient Bark, Entrails | Draugr, Blobs, Wraiths, Abominations | Perpetual Rain, Deep Water, Poison | **Bonemass** |
| **4** | **Mountains** | Silver, Obsidian, Wolf Pelts, Freeze Glands | Wolves, Drakes, Stone Golems, Fenrings | Freezing Cold (requires Frost resist) | **Moder** |
| **5** | **Plains** | Black Metal, Barley, Flax, Tar, Cloudberries | Fulings, Deathsquitos, Lox, Growths | High damage output, Tar pits | **Yagluth** |
| **—** | **Oceans** | Chitin (Leviathans), Serpent Meat/Scales | Sea Serpents | High waves, Storm winds, Drowning | *None* |
| **6** | **Mistlands** | Black Marble, Yggdrasil Wood, Soft Tissue, Sap | Seekers, Gjalls, Ticks, Dvergr (Neutral) | Dense impenetrable Mist (requires Wisplight) | **The Queen** |
| **7** | **Ashlands** | Flametal, Ashwood, Grausten, Gemstones | Charred, Morgen, Asksvin, Valkyries | Boiling water, Lava lakes, Cinder rain | **Fader** |
| **8** | **Deep North** | Frost-forged Alloys, Ancient Ice, Polar Pelts | Frost Giants, Ice Wraiths, Polar Beasts | Extreme Blizzard, Blinding Whiteouts | **The Frost Sovereign** |

---

## 3. Core Gameplay Mechanics

### 3.1 Character & Survival Resources

Players manage three primary dynamic pools, all governed by the **Nutrition System**:

* **Health (Red Bar):** Base 25 HP. Depleted by enemy attacks, status effects (Poison, Burning), and fall damage (scales exponentially past 4 meters). Reaching 0 HP results in death, dropping a Gravestone containing all inventory items.
* **Stamina (Yellow Bar):** Base **100 Stamina** (18/s base regen; configurable via `data/game_config.json` / `GameConfig.base_stamina`). Consumed by sprinting, jumping, swimming, dodging, blocking, swinging weapons, mining, and chopping. Regenerates rapidly when resting; pauses during active exertion.
* **Eitr (Purple Bar):** Base 0 Eitr. Unlocked in the Mistlands via specialized Eitr-infused foods and armor. Consumed exclusively by magic staves (Elemental and Blood magic).

#### The 3-Slot Food System

* Players can have up to **three different foods** active simultaneously (duplicate foods cannot be stacked).
* Each food grants a flat bonus to **Max Health**, **Max Stamina**, and/or **Max Eitr**, plus a flat **HP/sec regeneration rate** and a duration (10 to 30 minutes).
* As a food's timer decays below 50%, its maximum stat bonuses gradually diminish until the player eats again.
* **Food Archetypes:**
* *Health-focused* (Meats, Stews) for front-line tanks.
* *Stamina-focused* (Breads, Pies, Jams, Salads) for archers, builders, and gatherers.
* *Eitr-focused* (Seeker Aspic, Stuffed Mushrooms, Marinated Greens) for mages.



#### Status Effects & Comfort

* **Rested Buff:** Gained by sitting near a fire under shelter. Duration scales with the shelter's **Comfort Level** (increased by beds, rugs, banners, tables, and hearths). Grants +50% Health Regen, +100% Stamina Regen, +100% Eitr Regen, and +50% Skill XP gain.
* **Wet / Cold / Freezing:** Severely penalize stamina and health regeneration; Freezing deals continuous damage over time.

---

### 3.2 Skill Progression System

Valheim uses an organic "learn by doing" system. Every skill scales from **Level 0 to Level 100**.

* **Weapon Skills:** Swords, Axes, Clubs, Knives, Polearms, Spears, Bows, Crossbows, Unarmed, Elemental Magic, Blood Magic.
* *Scaling:* Higher levels increase damage output (up to ~130% at level 100) and reduce stamina/Eitr cost per attack (up to -33%). Bows also draw significantly faster.


* **Utility & Movement Skills:**
* **Running:** Reduces sprint stamina drain and increases sprint speed.
* **Jumping:** Increases jump height and reduces stamina cost.
* **Sneaking:** Reduces detection radius and crouch-walk stamina drain.
* **Swimming:** Reduces swim stamina drain.
* **Blocking:** Increases block armor value (up to +50% at level 100).
* **Wood Cutting & Pickaxes:** Increases damage to trees/rocks and reduces stamina cost.


* **Death Penalty:** Upon death, the player loses **5% of their current level** across all skills. A 10-minute *No Skill Drain* buff is applied upon respawn to prevent death-spiral cascades during corpse runs.

---

### 3.3 Combat System & PvP

Combat is third-person, stamina-driven, and physics-collided (weapon arcs physically intersect hitboxes).

* **Weapon Classes & Attacks:**
* **One-Handed (Swords, Axes, Maces, Knives, Spears):** Paired with shields. Feature a 3-hit primary combo (3rd hit deals 2x damage) and a specialized secondary attack (e.g., Spear throw, Sword thrust, Knife leap).
* **Two-Handed (Battleaxes, Atgeirs, Sledges, Greatswords):** High cleave, wide knockback, and AoE ground slams, at the cost of slower wind-ups.
* **Ranged (Bows, Crossbows):** Bows use projectile gravity arcs and charge-to-aim stamina drain; Crossbows have flat trajectories, high pierce/knockback, and fixed reload times.
* **Magic (Elemental & Blood Staves):** Fireball AoE, Frost bolts, Protective Bubbles (Blood Magic shields), and Skeleton Summoning.


* **Defense & Stagger Mechanics:**
* **Blocking:** Holds a shield/weapon up. Absorbs damage up to the item's *Block Armor*. Excess damage fills the player's Stagger meter.
* **Parrying:** Raising a buckler or round shield within a **0.25-second window** before impact deflects the blow, multiplies Block Armor by the shield's *Parry Bonus* (1.5x–2.5x), and **Staggers** the attacker, causing them to take **2x critical damage** for 1.5 seconds.
* **Dodge Roll:** Consumes stamina to grant brief invulnerability frames (i-frames) against melee and projectile hits.


* **Damage Types & Resistances:** Physical (Blunt, Slash, Pierce) and Elemental (Fire, Frost, Lightning, Poison, Spirit). Enemies have distinct weaknesses (e.g., Skeletons/Blobs are weak to Blunt; Trolls are weak to Pierce).
* **Optional PvP:** Disabled by default. Players can toggle a **Crossed Swords (PvP) flag** in their inventory screen. Damage between players is only registered if **both** the attacker and the target have PvP enabled, preventing griefing while allowing consensual duels and arena tournaments.

---

### 3.4 Building & Structural Integrity

* **Piece-Based Snapping:** Players equip a Hammer to place walls, floors, roofs, beams, and furniture. Pieces snap to contextual edge/corner sockets with 16-step rotation (22.5° increments).
* **Crafting Station Radius:** Building requires an active Workbench, Stonecutter, or Black Forge within a 20m radius.
* **Structural Support Graph:** Every placed piece calculates its distance (in connected pieces) from a **Grounded Foundation** (Blue).
* Color-coded feedback on hover: **Blue** (Grounded) $\rightarrow$ **Green** (Strong) $\rightarrow$ **Yellow** $\rightarrow$ **Orange** $\rightarrow$ **Dark Red** (Critical; placing another piece causes structural collapse).
* Material tiers determine max reach: Wood < Core Wood < Stone < Wood-Iron Beams < Black Marble / Grausten.


* **Smoke Simulation:** Campfires and hearths emit rising 3D smoke volumes. If trapped indoors without a chimney or roof vent, smoke accumulates, suffocating players and extinguishing the fire.

---

### 3.5 Sailing & Naval Navigation

Oceans separate continents, making shipbuilding essential for transporting heavy ores (which cannot be carried through standard Portals).

* **Wind Mechanics:** A HUD compass displays wind direction.
* *Full Sail (3 Chevrons):* Maximum speed when sailing with or perpendicular to the wind.
* *Tacking / Paddling (1 Chevron):* Required when sailing directly into a dead-zone headwind (within 45° of wind origin).


* **Vessel Progression:**
1. **Raft:** Early-game emergency transport; slow, low HP, no storage.
2. **Karve:** Agile Bronze-Age exploration vessel; 4 cargo slots, responsive turning.
3. **Longship:** Iron-Age heavy transport; high speed, high HP, 18 cargo slots, seats up to 10 Vikings.
4. **Drakkar:** Ashlands-tier war vessel; massive hull integrity, resistant to boiling waters, 32 cargo slots.



---

## 4. Progression & Boss Encounters

### Summoning & Forsaken Powers

Each of the eight bosses resides at a unique procedural **Forsaken Altar** within its respective biome. Players must place specific tribute items on the altar to summon the boss.

* **Trophy & Central Altar Loop:** Defeating a boss drops a unique progression item (unlocking the next biome's tech) and a **Boss Trophy**. Players bring the Trophy back to the **Sacrificial Stones** at the world origin and hang it on its corresponding hook.
* **Forsaken Powers:** Interacting with a hung trophy equips that boss's active power.
* **Activation:** Press `F` to trigger a 5-minute buff affecting the caster and all nearby allies within 10 meters.
* **Cooldown:** 20-minute cooldown (shared across the player).
* **Constraint:** Each player may only carry **one** Forsaken Power at a time. Switching powers requires returning to the Sacrificial Stones.



### The Eight Forsaken Bosses

| # | Boss | Biome | Summoning Offering | Progression Unlock | Forsaken Power (Active Buff) |
| --- | --- | --- | --- | --- | --- |
| 1 | **Eikthyr** | Meadows | 2x Deer Trophy | Hard Antler (Antler Pickaxe) | -60% Sprint & Jump stamina cost |
| 2 | **The Elder** | Black Forest | 3x Ancient Seed | Swamp Key (Opens Sunken Crypts) | +60% Wood-chopping speed |
| 3 | **Bonemass** | Swamps | 10x Withered Bone | Wishbone (Detects buried Silver) | Resistance to Blunt, Slash, and Pierce damage |
| 4 | **Moder** | Mountains | 3x Dragon Egg | Dragon Tears (Artisan Table) | Guaranteed tailwind while sailing |
| 5 | **Yagluth** | Plains | 5x Fuling Totem | Torn Spirit (Wisplight for Mistlands) | Resistance to Fire, Frost, and Lightning |
| 6 | **The Queen** | Mistlands | Sealbreaker (Dungeon Key) | Queen Drop (Ashlands Ship Prep) | Faster mining speed & +100% Eitr regen |
| 7 | **Fader** | Ashlands | 3x Fader's Bell | Ashlands Relic (Deep North Prep) | +300 Carry Weight & +10% Movement Speed |
| 8 | **The Frost Sovereign** | Deep North | 3x Jotunn Heart | Crown of Valheim (Endgame Prestige) | Immunity to Freezing & +25% Melee/Magic Damage |

---

## 5. Art Direction & Audio Design (Web-Optimized)

### Visual Identity: Low-Res Stylized 3D

Valheim's signature aesthetic—low-poly geometry paired with unfiltered, crisp pixel-art textures and lush atmospheric lighting—is not just an artistic choice; it is a **massive technical advantage for WebGL 2.0**.

* **Texture & Icon Pipeline:** All diffuse/albedo textures are capped at **64×64–256×256** using Nearest-Neighbor (`TEXTURE_FILTER_NEAREST`) sampling in Godot `StandardMaterial3D` / custom shaders. UI item icons use Web-safe `16×16` pixel-art sprites generated by `ItemIconLibrary`, and all 35 build pieces use `64×64` transparent isometric PNGs rendered in Blender (`assets/icons/build/*.png`) — avoiding raw Unicode emoji font glyphs that break in WebGL exports.
* **Custom Spatial Shaders (`assets/shaders/`):** Three GL Compatibility / WebGL 2.0-safe shaders drive the world: `foliage_wind.gdshader` (opaque wind sway, leaf flutter, vertical AO, backlit crown translucency for organic Blender trees/plants & grass tufts), `terrain_stylized.gdshader` (seamless world-space grain, cliff strata, wet shoreline sheen, rain wetness, alpine snow sparkle), and `ocean_water.gdshader` (dual-wave displacement synced with `OceanPlane.sample_wave_height()`, Fresnel sky tint, ripples, crest foam).
* **Asset Library:** 123 deterministic `.glb` models authored in `blender_scripts/build_*.py` (including upgraded organic multi-clump/frond biome trees, berry bushes, flax, and barley patches) plus 5 shared `AnimationLibrary` `.res` files (`assets/animations/`).
* **Lighting & Atmosphere:**
* Single real-time directional light (Sun/Moon) with cascaded shadow maps (limited to 2 splits on Web for performance).
* Distance fog and height-based atmospheric scattering simulated via a lightweight post-process/sky shader rather than expensive true volumetric raymarching.
* Dithered alpha-scissor foliage to avoid costly WebGL transparency overdraw.



### Audio Design

* **Dynamic Music System:** Crossfades seamlessly between biome exploration tracks (Nordic strings, Nyckelharpa, wardrums), sailing shanties, and intense percussive boss themes.
* **Spatial 3D Audio:** Uses Godot's `AudioStreamPlayer3D` with distance attenuation for environmental cues (wind howling, tree creaking before falling, distant Troll footsteps, ocean waves). Audio files are compressed in **Ogg Vorbis (mono for 3D SFX, stereo for music)** to minimize initial web download size.

---

## 6. Technical Architecture: Godot 4 Web & Multiplayer

Building a 10-player open-world 3D survival game for web browsers in Godot 4 requires specific engineering decisions to bypass browser sandbox and memory limitations.

### 6.1 Engine & Rendering Configuration

* **Godot Version:** Godot **4.8** (single-threaded web export to `docs/index.html` with `variant/thread_support=false` for broad browser compatibility without requiring `SharedArrayBuffer`).
* **Renderer:** **Compatibility (OpenGL ES 3.0 / WebGL 2.0)**. Forward+ is unsupported on web browsers.
* **Foliage & Prop Rendering:** Curved 3-blade grass tufts within active chunks are batched using **`MultiMeshInstance3D`** with `foliage_wind.gdshader`, while terrain and trees share cached `ShaderMaterial`s synced to live wind/weather.
* **Physics:** **Jolt Physics** (3D default in Godot 4.8) with simplified trimesh/box collision shapes for terrain chunks and building pieces.

### 6.2 Multiplayer Architecture (1–10 Players)

Web browsers cannot open raw UDP sockets, meaning Godot's default `ENetMultiplayerPeer` cannot be used in HTML5 builds.

* **Transport Layer:**
* **Dedicated Server Model (Recommended):** A lightweight headless Godot Linux server running **`WebSocketMultiplayerPeer`** (WSS over TLS). Clients connect seamlessly via browser WebSockets with zero NAT traversal issues.
* **Peer-to-Peer / Lobby Option:** **`WebRTCMultiplayerPeer`** backed by a lightweight signaling server (for player-hosted sessions via shareable URLs, e.g., `play.valheimweb.gg/join/ODIN-742`).


* **Zone-Based Object Synchronization (ZDO Pattern):**
* The world is partitioned into **64m x 64m Zones**.
* Instead of syncing the entire 10km map, the server only streams entities and building pieces within a 3x3 zone grid around each player.
* **Client-Side Simulation / Zone Authority:** To keep server CPU costs low and combat responsive, the first player to enter a zone assumes simulation authority for AI enemies and physics in that zone (validating damage/state through the server to prevent obvious tampering).
* **Godot Nodes:** Utilize `MultiplayerSpawner` for dynamic instantiation (arrows, loot drops, enemies) and `MultiplayerSynchronizer` with delta compression and 20Hz tick-rate interpolation for player transforms and animations.



### 6.3 Procedural Streaming & Persistence

* **Memory Budget:** Target **< 750 MB RAM** in the browser tab to prevent WASM Out-Of-Memory (OOM) crashes.
* **Delta-Only World Saves:** Because terrain heightmaps and initial flora are deterministically generated from the World Seed, save files **only store modifications** (chopped trees, terrain height edits, player-built structures, chest inventories, and killed bosses).
* **Storage:**
* *Local Single-Player / Host Backup:* Saved to the browser's **IndexedDB** (`user://` in Godot Web) with one-click JSON/binary `.vweb` file export/import.
* *Multiplayer Worlds:* Persisted on the dedicated server's SQLite/PostgreSQL database every 5 minutes.



### 6.4 Web Asset Loading Strategy

* **Initial Bundle:** Keep core WASM + base UI + Meadows assets under **35 MB** (Brotli-compressed) for a sub-10-second boot time.
* **Lazy Biome Streaming:** Assets for late-game biomes (Swamps, Mountains, Plains, Mistlands, Ashlands, Deep North) are packaged into separate `.pck` resource packs and downloaded asynchronously via HTTPRequest when a player approaches a biome boundary or loads a mid-game character.

---

## 7. UI/UX & Web Controls

### HUD Layout (Minimalist & Diegetic — Implemented V4–V6)

* **Bottom-Left:** Circular dual-arc `HudVitalsOrb` (HP / Stamina / optional Eitr / Armor / Blood Shield halo) + player name + 3 compact pixel-icon Food slot cards (blinking `<25%`).
* **Bottom-Center:** Dark-wood/bronze 8-slot Hotbar dock (`1`–`8`) flanked by active Gear & Forsaken Power `[F]` medallions.
* **Top-Center:** `HudCompassBar` (cardinals, wind tick, spawn, discovered altars, co-op players), Boss bar, and notification toasts.
* **Top-Right:** Cached `32×32` shaded circular topographic minimap, biome/day/coords/wind, status pills, online count, and collapsible `TaskTracker` (`[J]`, max 3 active cards + live item counts + `[All]` button opening the **45-task / 9-phase Full Saga Quest Journal**).
* **Lower-Right:** Compact 4-line passive multiplayer chatbox (`[Enter]` to focus, `[O]` for Players Board).
* **Modals:** 3-column `InventoryScreen` (`[Tab]`, live 3D Viking preview, Free Repair, Craft/Upgrade/Skills), category-filtered Blender-icon `BuildMenu` (`[B]`), interactive `1x–16x` zoom/pan topographic `WorldMapOverlay` (`[M]`), and `GMConsole` (`~` / `F5`).
* **Center-Screen:** Contextual `[E]` interaction prompt, dynamic 4-tick reticle (tightens with bow aim zoom/focus), bow tension bar, and enemy floating HP/stagger bars.

### Browser-Specific UX Handling

* **Pointer Lock API:** Clicking the game canvas engages HTML5 Pointer Lock for third-person mouse-look. Pressing `Tab` (Inventory) or `Esc` (Pause) cleanly releases the cursor. Includes a gentle overlay prompt if the browser forcibly breaks Pointer Lock.
* **Default Controls:**
* `WASD`: Move | `Shift`: Sprint | `Space`: Jump | `Ctrl`: Sneak
* `Left-Click`: Primary Attack / Place Piece | `Right-Click`: Block / Parry / Dismantle (with Hammer)
* `Middle-Click`: Secondary Weapon Attack | `Block + Space`: Dodge Roll
* `E`: Interact | `F`: Activate Forsaken Power | `M`: World Map | `Tab`: Inventory & Crafting



---

## 8. Production Roadmap & Milestones

| Phase | Milestone | Key Deliverables |
| --- | --- | --- |
| **Phase 1** | **Web Engine & Networking Core** | Godot 4 WebGL 2.0 setup, deterministic seed terrain chunking, WebSocket 10-player sync, basic `CharacterBody3D` movement & Pointer Lock. |
| **Phase 2** | **Vertical Slice (Meadows)** | Gathering, 3-slot food system, basic wood building with structural integrity, melee/bow combat, Eikthyr boss fight, IndexedDB save/load. |
| **Phase 3** | **Early Progression & Sailing** | Black Forest & Swamps biomes, smelting/forging, Raft/Karve/Longship sailing with wind physics, ocean generation, Portal mechanics. |
| **Phase 4** | **Mid-to-Late Biomes & Magic** | Mountains, Plains, and Mistlands biomes; stone/marble building; Eitr & Magic system; lazy `.pck` biome streaming optimization. |
| **Phase 5** | **Endgame, Polish & Launch** | Ashlands & Deep North biomes, Fader & Frost Sovereign encounters, PvP toggle polish, audio pass, WebAssembly memory profiling, and public web launch. |

> **Current Status (V1–V6 Implemented):** Core world generation (7 noise layers, 9 biomes, 8 bosses, static ruins), survival/food/skills (100 base stamina), combat/parry/magic/Blood Magic, taming/Lox riding/Beehives, building/structural integrity/5 processors, 4 ships, WebRTC P2P multiplayer, 123 `.glb` models with organic flora & 35 Blender build icons, 3 WebGL 2.0 spatial shaders, HUD1 + zoomable map + 45-task Saga Journal, and `gm_test_map.tscn` are all complete and passing **209/209** headless tests. Remaining backlog (dungeons, hoe sculpting/farming, Ogg Vorbis audio, lazy `.pck` streaming, missing late-biome mobs, ship cargo UI) is tracked in [doc/todo-list.md](doc/todo-list.md).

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
| `B` | Open Category-Filtered Hammer Build Menu with Blender icons (`Q` / `R` or Mouse Wheel to rotate) |
| `Tab` | 3-Column Inventory, Equipment, Crafting, Upgrades, Skills, PvP & Save |
| `J` | Toggle Guided Task Tracker (`[All]` opens 45-task Saga Quest Journal) |
| `M` | Interactive Topographic World Map (`1x–16x` Zoom & Drag Pan) |
| `O` | Online Players Board & Network Debug Log |
| `Enter` | Type in lower-right World Chat |
| `~` / `F5` | Toggle GM Debug Console (when enabled) |
| `Esc` | Pause / Release Pointer Lock |

---

## Running, Testing & Web Export

* **Headless Test Suite** (baseline: **209 passed, 0 failed**, `NO_SHADER_ERRORS`):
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
