### 1. Where to Download Open-Source / Free 3D Character Models

- **Quaternius** (`quaternius.com`) —  rigged low-poly/stylized medieval & RPG humanoids (already `.glb`/`.fbx`, often with `Idle`/`Walk`/`Run`/`Attack` clips).
- **KayKit** (`kaylousberg.itch.io`) —  stylized medieval/adventurer rigs with clean animations and small WebGL-friendly textures.
- **OpenGameArt** (`opengameart.org`) — CC-BY Norse, Viking, and fantasy characters.
- **Sketchfab** (`sketchfab.com`, filter **Downloadable** + — good source for Viking/Nordic warriors; watch triangle count and texture size.
- **Mixamo** (`mixamo.com`) — free rigged humanoids & animations 
- **Poly Haven / ambientCG** — mainly for PBR textures (skin/metal/leather/fur) if you want to upgrade materials on a mesh.

---
How agy uses it in the loop:
# Open a KayKit or Quaternius page, inspect interactive refs, click through, close
agent-browser open "https://kaylousberg.itch.io/kaykit-adventurers"
agent-browser snapshot -i              # returns compact refs like @e1, @e2
agent-browser click @e5                # e.g., Download Now -> "No thanks, just take me..."
agent-browser close                    # frees browser daemon
## Web Asset Sourcing Rules
- Prefer direct APIs/curl (Poly Haven w/ custom User-Agent, ambientCG v3, Sketchfab v3 via `$SKETCHFAB_API_TOKEN`) before launching a browser.
- For interactive sites (Quaternius, KayKit/itch.io, OpenGameArt), use `agent-browser` (or Playwright `waitForEvent('download')` + `saveAs`) to resolve and download into `assets/raw_imports/` only — never overwrite `assets/models/characters/viking.glb` directly.
- After placing the raw model in `assets/raw_imports/`, run `blender_scripts/normalize_open_model.py`, then `godot --headless --path . --import --quit` and `tests/test_runner.tscn`.
- Do NOT automate Mixamo/Adobe logins; ask me to download Mixamo files manually into `assets/raw_imports/`.
"Using agent-browser (and curl for direct links), find a rigged humanoid Viking or medieval warrior pack on Quaternius (quaternius.com) or KayKit (kaylousberg.itch.io) that includes Idle/Walk/Run/Attack animations. Save the ZIP to assets/raw_imports/, unzip it, record its license in assets/THIRD_PARTY_LICENSES.md, inspect the .glb clip/bone names in Blender first (via MCP or headless), and pause before overwriting assets/models/characters/viking.glb so we can verify whether Option A or Option B clip remapping is cleaner."


- 
### 2. What Models Work **Without** Changing Any Animation

To reuse the existing shared animation libraries ([humanoid_locomotion.res](file:///Users/momo1971/valheim-web-open-world-rpg-godot/assets/animations/humanoid_locomotion.res) and [humanoid_combat.res](file:///Users/momo1971/valheim-web-open-world-rpg-godot/assets/animations/humanoid_combat.res)) **as-is**, the model must match your current rig contract:

- **Format & orientation:** `.glb`, **`+Y` up**, facing **`-Z` forward**, origin at feet `(0, 0, 0)`, ~`1.8 m` tall, max **4 bone weights per vertex**, `256–512 px` textures, `~3.5k–6.5k` tris for WebGL 2.0 performance.
- **No baked `AnimationPlayer`** inside the `.glb` if you want it to pull the shared `.res` libraries automatically (see [visual_rig_adapter.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/visuals/visual_rig_adapter.gd#L246-L250) — if a `.glb` has its own `AnimationPlayer`, it uses those clips instead and skips the shared `.res` files).
- **Exact canonical bone names** (see [build_characters.py](file:///Users/momo1971/valheim-web-open-world-rpg-godot/blender_scripts/build_characters.py#L36-L60)):
  - **Required for shared-anim detection** ([visual_rig_adapter.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/visuals/visual_rig_adapter.gd#L273)): `Hips`, `UpperArm.L`
  - **Core hierarchy:** `Root`, `Hips`, `Spine`, `Chest`, `Neck`, `Head`, `Shoulder.L/R`, `UpperArm.L/R`, `LowerArm.L/R`, `Hand.L/R`, `UpperLeg.L/R`, `LowerLeg.L/R`, `Foot.L/R`
  - **Optional:** `Cape` (for damped sway in [procedural_motion.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/visuals/procedural_motion.gd#L44))
  - **Exact rest-pose axes matter:** bones must share the same rest-pose local axes/orientation (T/A-pose built in Blender with `+Y` forward exported to Godot `-Z`), otherwise rotations will twist limbs.
- **Sockets are auto-created** by [visual_rig_adapter.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/visuals/visual_rig_adapter.gd#L311-L338) from `Chest` (`Socket_FX_Chest`, `Socket_Back`), `Head` (`Socket_Head`), `Hand.R` (`Socket_Hand_R`), and `Hand.L` (`Socket_Hand_L`).

**Alternative (usually easier for downloaded models):** Use a `.glb` that **comes with its own animations** (e.g., Quaternius/KayKit). Then you don't need to match the old rest axes—you only need clip names to match what [visual_rig_adapter.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/visuals/visual_rig_adapter.gd#L346-L403) expects (`Idle`, `Walk`, `Run`, `Sprint`, `Walk_B`, `Walk_L`, `Walk_R`, `Attack_1/2/3`, `Bow_Draw`, `Cast_Magic`, `Block_Hold`, `Dodge_Roll`, `Hit_Stagger`, `Death`), or remap them.

> **Heads-up:** [normalize_open_model.py](file:///Users/momo1971/valheim-web-open-world-rpg-godot/blender_scripts/normalize_open_model.py) scales, decodes/caps tris & textures, clamps weights to 4, and adds socket empties, but it **does not** rename or retarget bones.

---

### 3. How to Replace It & What Code Needs to Change

#### Option A — Zero Code Changes (Drop-in replacement)
Overwrite `assets/models/characters/viking.glb` directly! Every place in the game already points to that single path:
- [player_controller.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/player/player_controller.gd#L675-L687) (live player)
- [inventory_screen.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/ui/inventory_screen.gd#L412-L423) (3D inventory preview)
- [main_menu_backdrop.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/ui/main_menu_backdrop.gd#L248) (campfire menu diorama)
- [gm_test_map.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/scenes/debug/gm_test_map.gd#L604) (Zone G rig gallery)
- [gm_console.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/debug/gm_console.gd#L254) (smoke test)

Steps:
1. Put raw model in `assets/raw_imports/viking_raw.glb`.
2. In Blender, ensure bone names & rest pose match (or keep the model's own animations named as above).
3. Run:
   ```bash
   /Applications/Blender.app/Contents/MacOS/Blender --background \
     --python blender_scripts/normalize_open_model.py -- \
     assets/raw_imports/viking_raw.glb assets/models/characters/viking.glb \
     --height 1.8 --max-tris 5500 --rig humanoid
   ```
   *(If the model faces the wrong way, pass `--yaw-deg 180`.)*
4. Reimport and test:
   ```bash
   /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import --quit
   /Applications/Godot.app/Contents/MacOS/Godot --headless --path . res://tests/test_runner.tscn
   ```
   *(Avoid re-running [build_characters.py](file:///Users/momo1971/valheim-web-open-world-rpg-godot/blender_scripts/build_characters.py) afterward, or it will overwrite `viking.glb`.)*
5. If your new model includes its own better animations, do **not** run [rebuild_anim_libraries.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/tools/rebuild_anim_libraries.gd) unless you also want to replace the shared humanoid libraries (which Skeleton/Draugr also use).

#### Option B — Different File Path or Different Skeleton/Clip Names
What code to change:
1. **Model path:** Change `"res://assets/models/characters/viking.glb"` in the 5 files above (plus [rebuild_anim_libraries.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/tools/rebuild_anim_libraries.gd#L7-L12) if you rebuild shared libs from it, and [test_runner.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/tests/test_runner.gd) if it checks `viking.glb`).
2. **Different bone names (if using external rig):**
   - [visual_rig_adapter.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/visuals/visual_rig_adapter.gd#L273): update `_attach_shared_anim_libraries()` check (if sharing libs).
   - [visual_rig_adapter.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/visuals/visual_rig_adapter.gd#L311-L321): update `_ensure_sockets()` bone names (`Chest`, `Head`, `Hand.R`, `Hand.L`).
   - [visual_rig_adapter.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/visuals/visual_rig_adapter.gd#L430): update the `UpperOneShot` bone filter list.
   - [procedural_motion.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/visuals/procedural_motion.gd#L39-L45): update `Spine`, `Head`, `Hips`, `Cape` names.
3. **Different clip names (if the `.glb` brings its own `AnimationPlayer`):**
   - [visual_rig_adapter.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/visuals/visual_rig_adapter.gd#L346-L403): update the looping/blend/action clip lists in `_build_animation_tree()`.
4. **If the external model is already PBR-textured and looks washed out/tinted:** adjust `apply_character_pbr_shader()` in [visual_rig_adapter.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/visuals/visual_rig_adapter.gd#L455-L497) (it overrides every mesh surface with [character_pbr_rim.gdshader](file:///Users/momo1971/valheim-web-open-world-rpg-godot/assets/shaders/character_pbr_rim.gdshader)).

No files were modified in this turn (note: from the previous turn, 1 test — `Full-draw bow swept projectile hits enemy accurately at 45m` — is still failing in [test_runner.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/tests/test_runner.gd#L1574) and the 3 `gl_compatibility` smoke tests haven't been re-run after those edits yet).
