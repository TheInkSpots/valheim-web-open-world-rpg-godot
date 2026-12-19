# Valheim: Web Edition — 3D Model, Rig, Material & Map Design Specification

> **Purpose:** Single source of truth for sculpting, rigging, texturing, animating, and exporting every 3D asset in **Blender** for **Valheim: Web Edition** (Godot `4.8` `GL Compatibility` / WebGL 2.0 + Jolt Physics 60 Hz). Every ID, path, dimension, bone name, socket name, and clip name matches the live codebase.

---

## 1. Global Blender → Godot 4.8 Export Standards

Follow these rules on **every** `.glb` asset so `VisualRigAdapter`, `BuildPiece`, `ShipController`, and `HarvestableNode` swap cleanly without breaking colliders, hitboxes, or multiplayer sync.

| Rule | Specification | Why It Matters |
|---|---|---|
| **Engine Target** | Godot `4.8.stable` — `GL Compatibility` (WebGL 2.0, single-threaded) | Web export (`docs/index.pck`) must stay compact and mobile-GPU safe |
| **Format** | Binary **glTF 2.0 (`.glb`)** | Self-contained meshes, armatures, animations, and embedded textures |
| **Units & Scale** | `1 Blender Unit = 1.0 meter` (`Unit Scale = 1.0`), apply all Scale/Rotation (`Ctrl+A`) | Matches Jolt colliders, `CharacterBody3D` capsules, and `BuildPieceData.size` |
| **Coordinate Axes** | Export with **`+Y Up`** enabled; model faces **`-Z` forward** in Godot (in Blender with default `export_yup = True`, **`+Y`** maps to Godot **`-Z`** forward) | Godot `CharacterBody3D`, `look_at()`, and `SpringArm3D` treat `-Z` as forward |
| **Pivot / Origin** | Strictly at feet / ground contact center **`(0, 0, 0)`** | Eliminates floating/sinking pieces, trees, buildings, and rigs |
| **Skinning Limit** | Max **4 bone weights per vertex** (`Normalize All` + `Limit Total = 4`) | Required by WebGL 2.0 Compatibility & mobile GPUs |
| **Animation Sampling** | `24–30 fps`, prune redundant static keyframes, bake constraints | Shrinks `.glb` and `.res` size in `docs/index.pck` |
| **Texture Size** | **`128×128` to `256×256`** albedo PNG atlases (`512×512` max for giant bosses) | Valheim crisp PS1-meets-modern-lighting aesthetic + tiny VRAM |
| **Texture Filtering** | **`Nearest` (`TEXTURE_FILTER_NEAREST`)** — disable mip blur | `VisualRigAdapter` also enforces Nearest at runtime |
| **Source of Truth** | Prototype interactively via Blender MCP, then save deterministic `blender_scripts/build_*.py` | Avoids selection-dependent UI ops; reproducible exports straight into `assets/models/*.glb` |

> **Axis Tip for Blender glTF Export:** With Blender's default glTF 2.0 exporter (`export_yup = True`), Blender **`+Y`** maps to Godot **`-Z`** forward (and Blender `-Y` maps to Godot `+Z`). Verify in Godot that a character's eyes/nose and a ship's bow point toward **`-Z`**.

### Asset Replacement & Verification Pipeline

```mermaid
flowchart LR
  B["Blender MCP Prototype"] --> S["blender_scripts/build_*.py"]
  S --> G["assets/models/**/*.glb"]
  G --> I["Godot --headless --import --quit"]
  I --> A["assets/animations/*.res"]
  G --> V["VisualRigAdapter / Scene Swap"]
  A --> V
  V --> T["Headless Tests + GM Zone G Inspection"]
  T --> W["Web Export docs/index.html"]
```

**Blender Export Settings Checklist:**
- `Format`: `glTF Binary (.glb)`
- `Include`: Selected Objects (or clean collection) — no stray `Camera`/`Light`
- `Transform`: `+Y Up` **ON**
- `Data > Mesh`: Apply Modifiers **ON**, UVs **ON**, Normals **ON**, Vertex Colors (if used) **ON**, Materials = `Export`
- `Data > Armature`: Export Deformation Bones Only **OFF** (keep `Root`, `Hips`, etc. exact!), Add Leaf Bones **OFF**
- `Data > Skinning`: Influences **4**
- `Data > Animation`: Group by NLA Track or Actions, Sampling Rate **1** (`24 fps`), Force Sampling **ON**

**Verification Gate (from `AGENTS.md`):**
```bash
Godot --headless --path . --import --quit
Godot --headless --path . --check-only -s <changed_script.gd>
Godot --headless --path . --quit-after 300 --rendering-method gl_compatibility <scene.tscn>
Godot --headless --path . res://tests/test_runner.tscn
```

### Target Directory Layout

```text
blender_scripts/
  common_rig_utils.py       # Shared materials, UV atlas helpers, export helper
  build_characters.py       # viking.glb, remote tint variants, modular armor/hair
  build_creatures.py        # boar, wolf, lox, skeleton_minion, + biome mobs
  build_bosses.py           # 8 Forsaken Bosses
  build_weapons_items.py    # tools, weapons, shields, helms, foods, trophies, keys
  build_buildings.py        # walls, floors, roofs, stations, upgrades, processors, beehive
  build_world_props.py      # trees, ores, rocks, bushes, altars, vegvisirs, ships

assets/
  models/
    characters/viking.glb
    creatures/skeleton_minion.glb, boar.glb, wolf.glb, lox.glb, ...
    bosses/eikthyr.glb, the_elder.glb, ...
    weapons/weapon_axe.glb, shield_round.glb, helm_viking.glb, ...
    items/foods/, trophies/, keys/, materials/
    buildings/structures/, stations/, upgrades/, processors/, furniture/
    world/trees/, ores/, rocks/, bushes/, altars/, ships/
  animations/
    humanoid_locomotion.res
    humanoid_combat.res
    quadruped_boar.res
    quadruped_wolf.res
    quadruped_lox.res
  textures/
    trim_wood_256.png, trim_stone_256.png, trim_metal_256.png, trim_foliage_128.png
```

---

## 2. Characters & Avatars

| Asset / Path | Gameplay Scale / Collider | Tri Budget | Bones | Texture | Notes |
|---|---|---|---|---|---|
| **Player Viking**<br>`assets/models/characters/viking.glb` | Capsule `r=0.42m, h=1.85m` (`center y=0.925`) | **1,500–3,500** | 20–30 | `256×256` atlas | Shared rig for live world Viking + `inventory_screen.gd` `SubViewport` preview |
| **Remote Viking Avatar**<br>(reuses `viking.glb`) | `StaticBody3D` PvP hitbox Layer 3 | Shared | Shared | Shared | Applies per-peer cloak/tunic tint + floating name/PvP tag; no duplicate mesh |
| **Modular Body / Hair** | Bound to `viking.glb` skeleton | 200–500 each | Shared | Shared atlas | Tag `Hair` mesh group so `Socket_Head` helmets can hide it to prevent clipping |
| **Modular Armor Overlays** | Bound to exact `viking.glb` bones | 300–800 each | Shared | Shared trim | `rag_tunic`, `leather_tunic`, `leather_helm`, `bronze_cuirass`, `wolf_fur_cape` |

**Design Notes (Valheim Silhouette):**
- Broad shoulders, sturdy forearms and boots, angled belted tunic, draped wool/fur cape behind `Chest`, braided beard/hair variants, faceted low-poly bevels that catch strong directional sunlight and night rim lighting.
- Keep resting pose in a clean **A-pose** (`arms ~20–30°` down from horizontal, feet flat at `Y = 0`, knees slightly unlocked forward).
- Export **no baked weapon/shield** inside `viking.glb` — gear attaches dynamically to `Socket_Hand_R`, `Socket_Hand_L`, `Socket_Head`, `Socket_Back`.

---

## 3. Bots, Creatures, Minions, Offspring & Forsaken Bosses

All creature colliders are capsules centered at `height * 0.5`. Current starter `EnemyBase` uses `r = 0.45 * body_scale, h = 1.65 * body_scale`. Wild **starred night variants (`1★`, `2★`)** scale up by `1.0 + star_level * 0.14` and apply per-instance color tints (`1★` warm gold, `2★` crimson).

### 3.1 Biome Creatures & Tameables (19 Archetypes + 3 Offspring)

| ID (`archetype_id`) | Biome (Tier) | Rig Class | `body_scale` | Tri Budget | Texture | Key Silhouette & Art Details |
|---|---|---|---|---|---|---|
| `greyling` | Meadows (T1) | Humanoid | `0.95` | 800–1,400 | `128×128` | Mossy bark imp, glowing lime slit eyes, twig fingers |
| `boar` *(tameable)* | Meadows (T1) | Quadruped | `0.78` | 600–1,200 | `128×128` | Stocky brown wild pig, short curved ivory tusks, bristled spine; `assets/models/creatures/boar.glb` |
| `neck` | Meadows (T1) | Quadruped/Biped | `0.65` | 500–1,000 | `128×128` | Emerald swamp-shore lizard, bulbous yellow eyes, ridged tail |
| `deer` *(passive)* | Meadows (T1) | Quadruped | `1.00` | 800–1,500 | `128×128` | Tall stag with branching antlers, tawny coat, white tail underside |
| `greydwarf` | Black Forest (T2) | Humanoid | `1.05` | 900–1,600 | `128×128` | Larger dark-bark brute, glowing cyan-green eyes, pine-cone shoulders |
| `skeleton` | Black Forest (T2) | Humanoid | `1.00` | 900–1,800 | `128×128` | Ribcage, skull, pelvis & limb bones; shares `skeleton_minion.glb` |
| `troll` | Black Forest (T2) | Humanoid (Giant) | `2.20` | 1,800–3,200 | `256×256` | Slouched blue-teal giant, mossy mane, heavy fists / log club |
| `draugr` | Swamps (T3) | Humanoid | `1.12` | 1,000–1,800 | `128×128` | Rotted Norse warrior, seaweed cloak, rusted iron helm, faint green eyes |
| `blob` | Swamps (T3) | Blob / Soft | `1.05` | 400–800 | `128×128` | Translucent acid-green ooze dome with floating bubbles/skulls inside |
| `abomination` | Swamps (T3) | Quad/Tree Beast | `2.30` | 2,200–3,800 | `256×256` | Twisted swamp stump spider-beast, glowing amber sap core, moss curtains |
| `wolf` *(tameable)* | Mountains (T4) | Quadruped | `0.95` | 800–1,600 | `128×128` | Thick silver-grey coat, pointed ears, bushy tail, sharp snout; `assets/models/creatures/wolf.glb` |
| `drake` | Mountains (T4) | Winged Flyer | `1.15` | 1,200–2,200 | `256×256` | Frost wyvern with wide jagged icy wings, horned head, glowing frost throat |
| `fuling` | Plains (T5) | Humanoid (Small) | `0.90` | 900–1,500 | `128×128` | Agile lime-skinned goblin, loincloth, bone necklace, manic eyes |
| `deathsquito` | Plains (T5) | Winged Insect | `0.60` | 500–900 | `128×128` | Razor-thin dark-red thorax, huge needle proboscis, translucent vibrating wings |
| `lox` *(tameable/rideable)* | Plains (T5) | Large Quadruped | `2.10` | 3,000–5,500 | `256×256` | Massive shaggy bison-lizard, curved bronze-tan horns, flat broad back for `Socket_Saddle`; `assets/models/creatures/lox.glb` |
| `seeker` | Mistlands (T6) | Insectoid | `1.25` | 1,500–2,600 | `256×256` | Armored violet chitin carapace, scythe forelegs, iridescent wings |
| `charred` | Ashlands (T7) | Humanoid | `1.20` | 1,200–2,200 | `256×256` | Scorched skeletal knight, cracked obsidian armor, glowing ember ribcage |
| `frost_giant` | Deep North (T8) | Humanoid (Giant) | `2.40` | 2,000–3,600 | `256×256` | Glacial ice-plated jotunn, crystalline beard/shoulders, cyan rune glow |
| `sea_serpent` | Ocean | Serpentine | `2.00` | 1,600–2,800 | `256×256` | Segmented teal sea dragon, dorsal fins, bioluminescent belly ridges |
| **Offspring (`piglet`, `wolf_cub`, `lox_calf`)** | Ranch | Reuses adult rig | `0.50×` adult | Shared | Shared | Scale adult `.glb` `~0.5×` with optional head bone scale `1.2×` for cute silhouette |

### 3.2 Blood Magic Minions & Debug Dummy

| Entity | Script / Path | Scale / Rig | Visual Differentiation |
|---|---|---|---|
| **Summoned Skeleton (Melee Sword / Mace)** | `assets/models/creatures/skeleton_minion.glb` | `1.0` Humanoid | Spectral cyan tint `Color(0.55, 0.92, 1.0)`, sword/mace on `Socket_Hand_R`, round shield optional on `Socket_Hand_L` |
| **Summoned Skeleton (Ranged Bow)** | `assets/models/creatures/skeleton_minion.glb` | `1.0` Humanoid | Same rig + spectral cyan tint, bow on `Socket_Hand_L`, arrow draw anim `Bow_Draw` |
| **Staff of Protection Bubble** | Attached to `Socket_FX_Chest` | Sphere `r=0.95m` | Translucent magenta-crimson Fresnel/alpha bubble (`emission = (0.95, 0.25, 0.55)`) |
| **DPS Dummy** (GM Zone E) | `gm_test_map.gd` | `1.05` Humanoid | Straw-burlap training target on wooden post (optional `dps_dummy.glb`), floating `Label3D` readout |

### 3.3 The 8 Forsaken Bosses

All bosses budget **3,000–6,000 tris**, **30–40 bones**, and **`256×256`–`512×512`** albedo + emissive rune mask.

| Order | Boss ID | Biome (Tier) | `scale` | Rig Archetype | Signature Visual & Emissive Accent |
|---|---|---|---|---|---|
| 1 | `eikthyr` | Meadows (T1) | `2.3` | Quadruped Stag | Giant dark stag, colossal jagged antlers wrapped in crackling chains, red lightning glow `#D93D33` |
| 2 | `the_elder` | Black Forest (T2) | `3.4` | Giant Treant | Towering ancient bark colossus, glowing emerald eyes & vine beard, `#47A63D` |
| 3 | `bonemass` | Swamps (T3) | `3.6` | Hulking Ooze | Massive ribcage/skull-studded toxic slime hulk, dripping bile glow `#73B840` |
| 4 | `moder` | Mountains (T4) | `3.8` | Wyvern Dragon | Huge white-blue frost dragon, crystalline wing spines, icy breath aura `#99D9FA` |
| 5 | `yagluth` | Plains (T5) | `4.0` | Skeletal King | Giant floating torso-and-skull sorcerer wearing jagged crown, violet fire `#9438D1` |
| 6 | `the_queen` | Mistlands (T6) | `4.2` | Insect Queen | Armored golden-chitin broodmother, towering mandibles & serrated legs `#D99938` |
| 7 | `fader` | Ashlands (T7) | `4.4` | Ember Wyrm/Goliath | Obsidian-scaled dragon/colossus veined with emerald/orange magma `#F25724` |
| 8 | `frost_sovereign` | Deep North (T8) | `4.6` | Ice Sovereign | Regal colossal jotunn king with glacial crown & runic frost halberd `#6BE0FF` |

---

## 4. Skeleton Rig Hierarchies, Sockets & Animation Libraries

Using **one canonical humanoid rig** and **one canonical quadruped rig** lets every compatible species share `AnimationLibrary` `.res` files via retargeting without re-animating from scratch.

### 4.1 Canonical Humanoid Skeleton (20–28 Bones)

Used by: `viking.glb`, `skeleton_minion.glb`, `greyling`, `greydwarf`, `skeleton`, `draugr`, `fuling`, `charred`, `troll`, `frost_giant`.

```mermaid
flowchart TD
  Root --> Hips
  Hips --> Spine --> Chest --> Neck --> Head
  Chest --> ShoulderL["Shoulder.L"] --> UpperArmL["UpperArm.L"] --> LowerArmL["LowerArm.L"] --> HandL["Hand.L"]
  Chest --> ShoulderR["Shoulder.R"] --> UpperArmR["UpperArm.R"] --> LowerArmR["LowerArm.R"] --> HandR["Hand.R"]
  Hips --> UpperLegL["UpperLeg.L"] --> LowerLegL["LowerLeg.L"] --> FootL["Foot.L"]
  Hips --> UpperLegR["UpperLeg.R"] --> LowerLegR["LowerLeg.R"] --> FootR["Foot.R"]
```

### 4.2 Canonical Quadruped Skeleton (18–24 Bones)

Used by: `boar.glb`, `wolf.glb`, `lox.glb`, `deer`, `eikthyr`.

```mermaid
flowchart TD
  QRoot["Root"] --> Pelvis --> Spine --> Chest --> Neck --> Head --> Jaw
  Pelvis --> Tail
  Chest --> HipFL["Hip.FL"] --> UpperFL["Upper.FL"] --> FootFL["Foot.FL"]
  Chest --> HipFR["Hip.FR"] --> UpperFR["Upper.FR"] --> FootFR["Foot.FR"]
  Pelvis --> HipBL["Hip.BL"] --> UpperBL["Upper.BL"] --> FootBL["Foot.BL"]
  Pelvis --> HipBR["Hip.BR"] --> UpperBR["Upper.BR"] --> FootBR["Foot.BR"]
```

### 4.3 Boss Extension Bones (Optional)
- **Winged (`drake`, `moder`, `deathsquito`, `seeker`):** Add `WingBase.L/R → WingMid.L/R → WingTip.L/R` under `Chest`.
- **Serpentine (`sea_serpent`):** `Root → Head → Seg_01 → Seg_02 → ... → TailTip` (6–10 spine segments).
- **Antlers/Crown (`eikthyr`, `deer`, `yagluth`, `frost_sovereign`):** Parent static or subtle secondary-motion horns under `Head`.

### 4.4 Required `BoneAttachment3D` Sockets (Auto-Bound by `VisualRigAdapter`)

Exact socket names bound inside [visual_rig_adapter.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/visuals/visual_rig_adapter.gd#L156-L180):

| Socket Name | Parent Bone | Rig Type | Purpose |
|---|---|---|---|
| `Socket_Hand_R` | `Hand.R` | Humanoid | Swords, axes, maces, spears, knives, hammer, pickaxe, staves |
| `Socket_Hand_L` | `Hand.L` | Humanoid | Shields, bow riser, torch |
| `Socket_Back` | `Chest` | Humanoid | Sheathed weapon / cape anchor |
| `Socket_Head` | `Head` | Both | Helmets (hides `Hair` group when equipped) |
| `Socket_FX_Chest` | `Chest` | Both | `Staff of Protection` bubble anchor, burning/poison/wet VFX |
| `Socket_Saddle` | `Spine` | Quadruped (`lox`) | Mounted Viking seat transform + Lox Saddle mesh |

### 4.5 Animation Library & `AnimationTree` Contract

Shared libraries stored in `assets/animations/*.res`:

| Library File | Required Clip Names | Loop? | Method-Call Events (`emit_anim_event`) |
|---|---|---|---|
| `humanoid_locomotion.res` | `Idle`, `Walk`, `Run`, `Sprint`, `Jump_Start` | `Idle`/`Walk`/`Run`/`Sprint`: **Linear** | `footstep` on `Walk`, `Run`, `Sprint` |
| `humanoid_combat.res` | `Attack_1`, `Attack_2`, `Attack_3`, `Bow_Draw`, `Cast_Magic`, `Block_Hold`, `Hit_Stagger`, `Death` | One-shot (no loop) | `hit_start` / `hit_end` on `Attack_1..3`; `spawn_projectile` on `Bow_Draw` & `Cast_Magic` |
| `quadruped_boar.res` | `Idle`, `Walk`, `Run`, `Sprint`, `Attack_1`, `Hit_Stagger`, `Death` | Loco: **Linear** | Optional `footstep` |
| `quadruped_wolf.res` | `Idle`, `Walk`, `Run`, `Sprint`, `Attack_1`, `Hit_Stagger`, `Death` | Loco: **Linear** | Optional `footstep` |
| `quadruped_lox.res` | `Idle`, `Walk`, `Run`, `Sprint`, `Attack_1`, `Hit_Stagger`, `Death` | Loco: **Linear** | Optional stomp impact event |

**`AnimationTree` Blending Rules:**
- `Locomotion` (`AnimationNodeBlendSpace1D`, `0.0..1.0`): `Idle (0.0)`, `Walk (0.35)`, `Run (0.70)`, `Sprint (1.0)`.
- `UpperOneShot` (`AnimationNodeOneShot`): on humanoids, **filter strictly** to `Spine`, `Chest`, `Neck`, `Head`, `Shoulder.L/R`, `UpperArm.L/R`, `LowerArm.L/R`, `Hand.L/R` so players and skeletons can move/strafe while attacking, blocking, or casting.
- **Distance Culling:** `VisualRigAdapter` pauses `_anim_tree.active` when camera distance exceeds `55.0 m`.

---

## 5. World Objects, Harvestables, Monuments & Ships

### 5.1 Biome Harvestables (`HarvestableNode`)

Target budget: **150–800 tris** per prop (alpha-scissor foliage cards for tree canopies keep draw calls minimal). Origin at base `(0, 0, 0)`.

| Biome | Node Name | `NodeKind` | Drop ID | Tool / Tier | Model Design Notes |
|---|---|---|---|---|---|
| Meadows | Beech Tree | `TREE` | `wood` | Any (Axe `1.85×`) | Thick curved trunk + layered bright-green canopy cards (~6.5m tall) |
| Meadows | Raspberry Bush | `BERRY_BUSH` | `raspberry` | `[E]` | Low leafy dome + 5–8 bright crimson berries |
| Meadows | Field Stone | `ROCK` | `stone` | `[E]` / Pick | Faceted grey mossy boulder (`r~0.9m`) |
| Meadows | River Flint | `ROCK` | `flint` | `[E]` | Pale angular wedge-shaped flint shards |
| Meadows | Wild Beehive | `BEEHIVE` | `honey` + `queen_bee` | `[E]` / Break | Ribbed golden straw skep hanging/resting at `h~0.85m` |
| Black Forest | Pine Tree | `TREE` | `core_wood` | Axe T1 | Tall straight trunk + tiered dark-spruce cones (~9m tall) |
| Black Forest | Copper Deposit | `ORE` | `copper_ore` | Pickaxe T1 | Broad mossy rock mound veined with warm orange-bronze facets |
| Black Forest | Tin Deposit | `ORE` | `tin_ore` | Pickaxe T1 | Shiny coastal boulder with silvery-white ore streaks |
| Black Forest | Ancient Sapling | `BERRY_BUSH` | `ancient_seed` | `[E]` | Glowing emerald-pulsing root pod |
| Swamps | Ancient Tree | `TREE` | `ancient_bark` | Axe T1 | Gnarled leaning dark trunk with hanging vines |
| Swamps | Muddy Scrap Pile | `ORE` | `iron_scrap` | Pickaxe T1 | Half-buried rusted iron beams & sludge mound |
| Swamps | Bone Pile | `ROCK` | `withered_bone` | `[E]` / Pick | Cluster of yellowed skulls & rib bones |
| Mountains | Silver Vein | `ORE` | `silver_ore` | Pickaxe T2 | Branching frost-white metallic crystal vein (buried-rock aesthetic) |
| Mountains | Frost Fir | `TREE` | `core_wood` | Axe T1 | Snow-dusted blue-green fir spire |
| Mountains | Dragon Nest | `ROCK` | `dragon_egg` | `[E]` | Ringed twig/stone nest holding iridescent violet crystalline egg |
| Plains | Cloudberry Patch | `BERRY_BUSH` | `cloudberry` | `[E]` | Golden-orange berry cluster on scrubby bush |
| Plains | Wild Flax Patch | `BERRY_BUSH` | `flax` | `[E]` | Pale-blue flowered tall stalks |
| Plains | Wild Barley Patch | `BERRY_BUSH` | `barley` | `[E]` | Swaying golden wheat-like heads |
| Plains | Birch Tree | `TREE` | `wood` | Axe T1 | White-peeling bark trunk + golden autumn leaf crown |
| Plains | Fuling Scrap Ore | `ORE` | `black_metal_scrap` | Pickaxe T2 | Jagged green-tinted metal totems/slag heap |
| Mistlands | Yggdrasil Shoot | `TREE` | `yggdrasil_wood` | Axe T2 | Swirling lavender-bark shoot with golden glowing veins |
| Mistlands | Black Marble Monolith | `ORE` | `black_marble` | Pickaxe T2 | Carved angular obsidian-slate pillar fragment |
| Mistlands | Eitr Sap Root | `ORE` | `refined_eitr` | Pickaxe T1 | Pulsing violet sap cluster glowing `#B84DF5` |
| Ashlands | Ashwood Tree | `TREE` | `ashwood` | Axe T2 | Charred twisted silhouette with glowing ember fissures |
| Ashlands | Flametal Spire | `ORE` | `flametal_ore` | Pickaxe T2 | Cracked black volcanic basalt spire with molten orange core |
| Deep North | Frost Alloy Glacier | `ORE` | `frost_alloy` | Pickaxe T2 | Faceted cyan-blue ice-crystal obelisk |
| Deep North | Jotunn Shrine | `ROCK` | `jotunn_heart` | `[E]` | Ancient frosted pedestal cradling glowing blue heart |

### 5.2 Monuments, Altars & World Utility Props

| Object | Script | Dimensions / Origin | Tri Budget | Visual Notes |
|---|---|---|---|---|
| **Sacrificial Stones** | `sacrificial_stones.gd` | Central dais `r=7.2m, h=0.45m`; 8 monoliths in `r=9.5m` ring (`1.5×4.3×0.75m` each) | 200 dais + 180 per stone | Carved Norse rune ring; front face (`-Z`) has iron hook for boss trophy at `y=2.3m` |
| **Forsaken Altar** | `forsaken_altar.gd` | Flat offering stone + biome theme pillars | 400–900 | Distinct rune color matching each Boss `accent_color` |
| **Vegvisir Runestone** | `harvestable_node.gd` | `0.85×2.3×0.42m` | 120–250 | Tall weathered slab with glowing red carved runes |
| **Gravestone** | `gravestone.gd` | `~0.8×1.3×0.35m` | 120–200 | Mossy runestone with faint beacon beam so players spot death drops |
| **Ground Loot Pickup** | `loot_pickup.gd` | Bounding box `~0.36m` (hover/spin) | 40–180 | Generic drawstring sack (`loot_bag.glb`) or per-item miniature |

### 5.3 Sailing Vessels (`ShipController`)

All ships orient **bow toward `-Z`**, waterline at **`Y = 0`**, with a clear stern **Helm Marker** (`Socket_Helm` or empty child) and flat walkable deck.

| Ship ID | `size` (W×H×L m) | Cargo Slots | HP | Tri Budget | Key Visual Details |
|---|---|---|---|---|---|
| `ship_raft` | `2.8 × 0.5 × 3.8` | 0 | 300 | 300–600 | Lashed round logs, crooked mast, patched leather square sail |
| `ship_karve` | `3.0 × 1.0 × 6.2` | 4 | 500 | 800–1,400 | Curved lapstrake hull, carved bow curl, striped red/white sail |
| `ship_longship` | `3.8 × 1.4 × 11.0` | 18 | 1,000 | 1,400–2,400 | Sleek dragon prow, side-mounted shield rack, tall checkered sail |
| `ship_drakkar` | `4.8 × 1.8 × 14.5` | 32 | 2,400 | 2,000–3,200 | Massive charred Ashwood warship, iron-clad prow (boiling-water proof), dark crimson sail |

---

## 6. Items, Weapons, Tools, Shields, Armor, Foods, Keys & Trophies

All held gear exports as **static meshes (`0` bones)** with **150–600 tris** and shared wood/metal trim sheets. **Grip origin `(0, 0, 0)`** aligns directly to the hand socket (`Socket_Hand_R` / `Socket_Hand_L`).

### 6.1 Weapons, Tools & Staves (`Socket_Hand_R` unless noted)

| Item ID | Category | Tier | Repair Station | Asset / Socket Notes |
|---|---|---|---|---|
| `hammer` | Tool | T1 | `workbench` | Wooden builder mallet |
| `stone_axe` | 1H Weapon / Chop | T1 | `workbench` | `assets/models/weapons/weapon_axe.glb` — lashed flint-stone head |
| `club` | 1H Blunt | T1 | `workbench` | Knotted oak cudgel |
| `flint_spear` | 1H Pierce (throwable) | T1 | `workbench` | Ash shaft + tied flint point |
| `flint_knife` | 1H Slash | T1 | `workbench` | Short chipped flint blade |
| `butcher_knife` | 1H Slash *(tamed bypass)* | T2 | `forge` | Curved steel cleaver/knife |
| `antler_pickaxe` | Tool / Mine | T2 | `workbench` | Hard antler prong lashed to wood handle |
| `bronze_sword` | 1H Slash | T2 | `forge` | Leaf-shaped bronze blade, bronze crossguard |
| `bronze_axe` | 1H Slash / Chop | T2 | `forge` | Bearded Norse bronze axe head |
| `bronze_atgeir` | 2H Polearm | T2 | `forge` | Long core-wood shaft + curved bronze glaive blade |
| `iron_mace` | 1H Blunt | T3 | `forge` | Flanged dark iron head |
| `silver_sword` | 1H Slash + Spirit | T4 | `forge` | Bright etched silver blade, glowing frost edge |
| `blackmetal_sword` | 1H Slash | T5 | `forge` | Dark emerald-sheen Fuling steel blade |
| `crude_bow` | Bow (`Socket_Hand_L`) | T1 | `workbench` | Simple bent stick + hide grip |
| `finewood_bow` | Bow (`Socket_Hand_L`) | T2 | `workbench` | Polished recurve Norse bow |
| `arbalest` | Crossbow | T6 | `black_forge` | Heavy steel-prod mechanical crossbow |
| `staff_of_embers` | Elemental Staff | T6 | `black_forge` | Twisted Yggdrasil staff with floating ember orb |
| `staff_of_frost` | Elemental Staff | T6 | `black_forge` | Crystal-tipped staff radiating frost glow |
| `staff_of_protection` | Blood Staff | T6 | `black_forge` | Crimson bone/metal cage staff with pulsing blood gem |
| `dead_raiser` | Blood Staff | T6 | `black_forge` | Skull-topped purple-glowing necromancer staff |

### 6.2 Shields (`Socket_Hand_L`) & Armor (Skinned / `Socket_Head`)

| Item ID | Slot | Tier | Style & Visual |
|---|---|---|---|
| `wood_shield` | `OFF_HAND` | T1 | `assets/models/weapons/shield_round.glb` — planked round shield + iron boss |
| `bronze_buckler` | `OFF_HAND` | T2 | Small rimmed bronze parry buckler |
| `iron_buckler` | `OFF_HAND` | T3 | Studded iron-banded round buckler |
| `silver_shield` | `OFF_HAND` | T4 | Kite/round bright silver shield with blue Nordic knotwork |
| `leather_helm` | `HEAD` | T1 | `assets/models/weapons/helm_viking.glb` — horned/rimmed cap |
| `rag_tunic` | `CHEST` | T1 | Simple burlap sleeveless tunic (tints Viking chest) |
| `leather_tunic` | `CHEST` | T1 | Stitched deer-hide vest with leather belt |
| `bronze_cuirass` | `CHEST` | T2 | Overlapping bronze plate breastplate + pauldrons |
| `wolf_fur_cape` | `CAPE` | T4 | Thick silver-grey pelted mantle with wolf-head clasp (`frost_resist`) |

### 6.3 Compact Props: Materials, Foods, Boss Keys & Trophies (60–200 tris)

Only model custom meshes for items dropped visually in the world or hung on the **Sacrificial Stones** (UI icons currently use Emoji in `ItemDatabase`):
- **Boss Trophies (displayed on Sacrificial Stones):** `trophy_eikthyr`, `trophy_elder`, `trophy_bonemass`, `trophy_moder`, `trophy_yagluth`, `trophy_queen`, `trophy_fader`, `trophy_frost_sovereign` — mount pivot at rear center so they hang cleanly at `(0, 2.3, -0.52)`.
- **Boss Keys & Accessories:** `hard_antler`, `swamp_key`, `wishbone`, `dragon_tear`, `torn_spirit`, `queen_drop`, `ashlands_relic`, `crown_of_valheim`, `wisplight` (tiny hovering glowing orb), `lox_saddle` (mounted leather harness + brass buckles).
- **Resources & Ores:** `wood`, `core_wood`, `ancient_bark`, `yggdrasil_wood`, `ashwood`, `stone`, `flint`, `black_marble`, `coal`, `surtling_core`, `copper_ore`/`copper`, `tin_ore`/`tin`, `bronze`, `iron_scrap`/`iron`, `silver_ore`/`silver`, `black_metal_scrap`/`black_metal`, `flametal_ore`/`flametal`, `frost_alloy`, `leather_scraps`, `deer_hide`, `wolf_pelt`, `resin`, `chitin`, `withered_bone`, `refined_eitr`, `flax`, `linen_thread`, `barley`, `barley_flour`, `queen_bee`, `deer_trophy`, `ancient_seed`, `dragon_egg`, `fuling_totem`, `sealbreaker`, `faders_bell`, `jotunn_heart`, `wood_arrow`, `bone_bolt`.
- **Foods & Meads:** `raw_meat`, `cooked_boar_meat`, `cooked_deer_meat`, `sausages`, `lox_meat_pie`, `queens_jam`, `honey`, `raspberry`, `blueberry`, `cloudberry`, `red_mushroom`, `carrot`, `turnip`, `onion`, `neck_tail`, `seeker_aspic`, `stuffed_mushroom`, `poison_resist_mead`.

---

## 7. Buildings, Crafting Stations, Upgrades & Processing Queues

Every `BuildPiece` uses a **BoxCollider** matching `BuildPieceData.size` (`W × H × D` in meters) with origin strictly at bottom center `(0, 0, 0)`. Keep structural pieces **80–400 tris** (snapped modular kits share one trim sheet for ultra-low draw calls).

### 7.1 Structural Pieces & Furniture

| Piece ID | Category | `size` (W×H×D m) | Material Tier | Special Notes |
|---|---|---|---|---|
| `wood_floor` | Structure | `2.0 × 0.2 × 2.0` | Wood | Planked modular floor tile |
| `wood_wall` | Structure | `2.0 × 2.0 × 0.24` | Wood | Overlapping timber logs, slight bark bevel |
| `wood_post` | Structure | `0.28 × 2.0 × 0.28` | Wood | Vertical beam |
| `wood_roof` | Roof | `2.1 × 0.35 × 2.1` | Wood | Golden thatch roof tile (`is_roof = true`) |
| `core_wood_pole` | Structure | `0.32 × 4.0 × 0.32` | Core Wood | Tall dark round log pillar |
| `stone_wall` | Structure | `2.0 × 2.0 × 0.6` | Stone | Dressed grey ashlar masonry |
| `wood_iron_beam` | Structure | `0.35 × 2.0 × 0.35` | Wood-Iron | Timber beam banded with riveted dark iron |
| `black_marble_block` | Structure | `2.0 × 2.0 × 0.8` | Black Marble | Ornate Mistlands slate block with brass trim |
| `campfire` | Furniture | `1.1 × 0.45 × 1.1` | Stone | Ring of fieldstones + crossed charred logs + flame anchor |
| `bed` | Furniture | `1.2 × 0.65 × 2.2` | Wood | Timber frame, red wool blanket, fur pillow (`is_bed`) |
| `deer_rug` | Furniture | `1.8 × 0.08 × 1.4` | Wood | Flat splayed deer pelt (`comfort_group = &"rug"`) |
| `wood_chest` | Furniture | `1.2 × 0.75 × 0.75` | Wood | Hinged wooden trunk with iron clasps (`is_chest`) |
| `portal` | Furniture | `2.2 × 2.8 × 0.5` | Wood | Carved rune arch ring glowing orange `#F27329` (`is_portal`) |

### 7.2 Interactive Crafting Stations (All 6)

| Station ID | `size` (W×H×D m) | Rule on `[E]` | Tri Budget | Visual Identity |
|---|---|---|---|---|
| `workbench` | `2.0 × 1.1 × 1.1` | **Roof required** | 250–500 | Plank table, wooden vise, hanging saw & tools |
| `forge` | `1.6 × 1.2 × 1.2` | **Roof required** | 350–650 | Brick hearth, glowing coal bed, iron anvil corner |
| `stonecutter` | `1.5 × 1.1 × 1.0` | Outdoor OK | 250–500 | Timber saw frame + heavy stone grinding wheel |
| `black_forge` | `1.8 × 1.3 × 1.3` | **Roof required** | 400–750 | Black marble & violet brass rune anvil pedestal |
| `cauldron` | `1.1 × 0.9 × 1.1` | **Lit fire below** | 250–450 | Iron tripod & hanging cast-iron pot + simmering surface |
| `artisan_table` | `1.8 × 1.1 × 1.2` | **Roof required** | 300–600 | Drafting table with teal blueprints, compass & dragon-tear glow |

### 7.3 Station Upgrade Props (`+1 Lv` unique within `5.0m`)

All `size = 1.0 × 0.9 × 0.8 m`, **150–350 tris**:
- `chopping_block` *(Workbench)* — thick stump + wedged hatchet
- `tanning_rack` *(Workbench)* — A-frame poles + stretched deer hide
- `forge_cooler` *(Forge)* — wooden quench trough filled with blue water
- `smiths_anvil` *(Forge)* — heavy horned iron anvil on stump
- `black_forge_cooler` *(Black Forge)* — dark marble trough with violet coolant glow
- `spice_rack` *(Cauldron)* — hanging timber shelf with colorful herb bundles & honey jars

### 7.4 Processing Queue Machines & Beehive

| Piece ID | `size` (W×H×D m) | Special Visual / Moving Parts | Tri Budget |
|---|---|---|---|
| `charcoal_kiln` | `1.8 × 2.2 × 1.8` | Dome of mortared stone, iron door, top smoke chimney | 300–550 |
| `smelter` | `2.0 × 2.1 × 2.0` | Brick furnace, top chimney, front ingot chute, **side Fuel Hatch** (`+X`) | 400–700 |
| `blast_furnace` | `2.2 × 2.6 × 2.2` | Tall dark iron-banded smelter, glowing vent slots, side Fuel Hatch | 450–800 |
| `spinning_wheel` | `1.4 × 1.4 × 1.0` | Wooden frame + rotating **separate wheel mesh** (`_rotor_node`) | 350–650 |
| `windmill` | `2.4 × 4.2 × 2.4` | Tapered stone/timber tower + **4 rotating canvas sail blades** (`_rotor_node`) | 600–1,100 |
| `beehive` | `0.95 × 1.15 × 0.95` | Wooden post/base + coiled golden woven skep (`open sky` required) | 200–350 |

---

## 8. Materials, Texture Atlases & WebGL 2.0 Shaders

Mirrors [pixel_material_library.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/common/visuals/pixel_material_library.gd):

| Material Class | Texture Resolution | Filter / Wrap | Roughness / Metal | Special Flags |
|---|---|---|---|---|
| **Terrain Ground** | `64×64`–`128×128` detail | `Nearest`, Repeat | `0.92` / `0.0` | `vertex_color_use_as_albedo = true`, `uv1_scale = 16` |
| **Wood / Bark Trim** | `128×128`–`256×256` | `Nearest`, Repeat | `0.85` / `0.0` | Horizontal grain + seam grooves; share across buildings & boats |
| **Stone / Marble Trim** | `128×128`–`256×256` | `Nearest`, Repeat | `0.88` / `0.0` | Staggered ashlar blocks; share across walls, altars & kilns |
| **Metal Trim Sheet** | `128×128` | `Nearest`, Repeat | `0.35–0.50` / `0.6–0.9` | Swatches for Bronze, Iron, Silver, Black Metal, Flametal |
| **Foliage / Grass Cards** | `128×128` RGBA | `Nearest`, Clamp | `0.85` / `0.0` | `ALPHA_SCISSOR` (`threshold = 0.5`), `CULL_DISABLED` |
| **Emissive Runes / Eyes / Fire** | Shared atlas + mask | `Nearest` | `0.2–0.3` / `0.0` | `emission_energy_multiplier = 0.8–1.8` (no heavy bloom needed) |
| **Build Hologram / Bubbles** | Unlit/Alpha | — | — | `TRANSPARENCY_ALPHA`, `alpha = 0.28–0.52`, `CULL_DISABLED` |

**WebGL 2.0 Performance Rules:**
- **Avoid** complex PBR normal/ORM/parallax stacks — keep to Albedo (+ optional small Emissive mask) under `GL Compatibility`.
- **Prefer** 1 shared material atlas per entity class so Godot batches draw calls cleanly.
- **No** shadow-casting `OmniLight3D`s (only the single sun/moon `DirectionalLight3D` uses 2-split CSM).

---

## 9. Maps, Biomes & GM Testing Arena

### 9.1 Procedural Open World (`WorldSeedGenerator` / `TerrainChunk`)
- **World Shape:** Circular `10,000 m` radius disc; outer rim (`r > 9,650 m`) drops sharply (`-6 m` → `-90 m`) into the endless waterfall edge.
- **Central Spawn Clearing:** Guaranteed flat `6.0 m` elevation plateau (`r < 24 m`) housing the **Sacrificial Stones**.
- **Streaming Grid:** `64 m × 64 m` deterministic ZDO chunks (`32` subdivisions), `72` batched grass tufts per chunk via `MultiMeshInstance3D`.
- **Ocean Plane:** `SEA_LEVEL = 0.0 m`; animated wave shader follows player/ship.

| Biome ID | Name | Tier | Radial Band / Condition | Terrain Vertex Color | Signature Architecture / Mood |
|---|---|---|---|---|---|
| `0` | **Meadows** | 1 | `r < 170 m` (always center) | `#528F3D` | Sunlit rolling hills, wooden cabins, abandoned beehives |
| `1` | **Black Forest** | 2 | `r 170–480 m`+ | `#29542E` | Dense dark pines, mossy copper boulders, stone ruins |
| `2` | **Swamps** | 3 | `r 480–1,300 m`+ | `#3D4D33` | Perpetual gloom, shallow mire, ancient sunken trees & iron piles |
| `3` | **Mountains** | 4 | `r > 420 m` & `h > 25 m` | `#D6E0F0` | Jagged snow ridges, frost firs, exposed glaciers & stone nests |
| `4` | **Plains** | 5 | `r 1,300–2,600 m`+ | `#B89E42` | Wide golden grasslands, birch groves, Fuling camp pillars |
| `5` | **Ocean** | 2 | `h < -0.6 m` | `#1F528F` | Deep blue swells, storm waves (`up to 2.4m`), sea serpents |
| `6` | **Mistlands** | 6 | `r > 2,600 m` | `#52426B` | Sharp purple crags, dense fog (`Wisplight` clears), black marble |
| `7` | **Ashlands** | 7 | `r > 4,800 m, z > 2,800 m` | `#5C2E24` | Volcanic basalt, ash rain, boiling sea (`Drakkar` proof) |
| `8` | **Deep North** | 8 | `r > 4,800 m, z < -2,800 m` | `#B8DBF5` | Glacial tundra, frozen obelisks, snowstorms |

### 9.2 GM Testing & Debug Arena (`scenes/debug/gm_test_map.tscn`)
Flat **`120 m × 120 m`** high-contrast grid floor hosting 7 dedicated validation zones (no custom terrain meshes needed — uses simple box/sign fixtures):
- **Zone A `(0, 0, 0)`:** Spawn, 6 infinite supply chests, teleporters to Zones B–G.
- **Zone B `(+20, 0, -15)`:** All 6 crafting stations + Roof / Fire / Upgrade prop toggle levers.
- **Zone C `(-20, 0, -15)`:** All 5 processing machines + Wind (`0/50/100%`) & Time-Skip (`+60s/+5m/+15m`) levers.
- **Zone D `(+25, 0, +20)`:** Structural integrity test towers + Sealed vs Chimney smoke cabins.
- **Zone E `(-25, 0, +20)`:** 5000 HP DPS Dummy, Damage/Durability pad, Enemy/Boss spawner pedestals.
- **Zone F `(0, 0, +45)`:** Water pool, Raft/Karve/Longship spawners, 5 biome climate pads.
- **Zone G `(0, 0, -45)`:** Boar/Wolf/Lox ranch pens, Open vs Roofed Beehives, Blood Magic kit/skill jump pedestals, and **5-rig glTF showcase gallery** (cycle `Idle/Run/Attack/Hit/Death` + toggle Primitive vs `.glb`).

---

## 10. Recommended Build Order in Blender

1. **Shared Trim Sheets First:** `trim_wood_256.png`, `trim_stone_256.png`, `trim_metal_256.png`, `trim_foliage_128.png` (`Nearest`, flat crisp pixel bands).
2. **Canonical Humanoid Rig + Player:** `blender_scripts/build_characters.py` → `assets/models/characters/viking.glb` + `weapon_axe.glb`, `shield_round.glb`, `helm_viking.glb`.
3. **Humanoid Enemies & Skeleton Minion:** `skeleton_minion.glb`, `greyling.glb`, `greydwarf.glb`, `draugr.glb`, `fuling.glb`.
4. **Canonical Quadruped Rig:** `boar.glb`, `wolf.glb`, `lox.glb`, `deer.glb`.
5. **High-Impact Buildings & Machines:** `workbench`, `forge`, `cauldron`, `charcoal_kiln`, `smelter`, `blast_furnace`, `spinning_wheel`, `windmill`, `beehive`, `portal`.
6. **Ships & World Props:** `ship_karve`, `ship_longship`, `ship_drakkar`, `beech_tree`, `pine_tree`, `copper_ore`, `sacrificial_stones`.
7. **Bosses & Late Biomes:** `eikthyr` → `the_elder` → `bonemass` → `moder` → `yagluth` → `the_queen` → `fader` → `frost_sovereign`.

Each time you replace a `.glb` under `assets/models/`, run `--headless --import --quit`, run `tests/test_runner.tscn`, and inspect the result side-by-side on the **GM Test Map Zone G** gallery podium.
