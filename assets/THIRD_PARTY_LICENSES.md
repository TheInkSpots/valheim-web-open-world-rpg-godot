# Third-Party Asset Licenses (`THIRD_PARTY_LICENSES.md`)

All external assets committed to `assets/` must pass the **CC0** (Public Domain) or **CC-BY** license gate and be recorded below with author, source URL, license, and modifications.

## Original Project-Owned Assets (Procedural Blender / Python Generators)
| Asset Group | Author / Generator | Source | License | Notes |
| --- | --- | --- | --- | --- |
| Characters, Creatures, Bosses, Weapons, Buildings, Props & Flora (`assets/models/**/*.glb`) | Valheim: Web Edition contributors | `blender_scripts/build_*.py` | CC0 / Project MIT | Deterministic procedural meshes + packed procedural PBR/pixel textures |
| Terrain & Ocean Ripple PBR Textures (`assets/textures/terrain/*.png`) | Valheim: Web Edition contributors | `blender_scripts/build_terrain_textures.py` | CC0 / Project MIT | Seamless 256×256 procedural albedo & tangent-space normal maps |
| Build Piece Isometric Icons (`assets/icons/build/*.png`) | Valheim: Web Edition contributors | `blender_scripts/build_build_icons.py` | CC0 / Project MIT | 35 Blender-rendered 64×64 transparent PNGs |
| Dungeon Kit Props (`assets/models/dungeons/*.glb`) | Valheim: Web Edition contributors | `blender_scripts/build_dungeons.py` | CC0 / Project MIT | Burial Chamber & Sunken Crypt modular kit props |

## Drop-In External Open 3D Model Workflow
No external raw models have been downloaded into this workspace yet. To swap in a CC0/CC-BY Norse character or creature mesh (e.g., Quaternius, Poly Haven, OpenGameArt, CC0 Sketchfab):
1. Place the raw source file at `assets/raw_imports/<name>.glb` (or `.fbx` / `.obj`).
2. Record its exact `asset_name`, `author`, `source_url`, `license`, and `modifications` in the table below.
3. Run the deterministic normalizer via Blender CLI:
   ```bash
   /Applications/Blender.app/Contents/MacOS/Blender --background \
     --python blender_scripts/normalize_open_model.py -- \
     assets/raw_imports/<name>.glb assets/models/characters/<name>.glb \
     --height 1.8 --max-tris 5500 --rig humanoid
   ```
4. Reimport in Godot (`--headless --path . --import --quit`) and verify side-by-side in **GM Test Map Zone G**.

## External Assets Table
| asset_name | author | source_url | license | modifications |
| --- | --- | --- | --- | --- |
| *(none yet)* | — | — | — | — |
