# Third-Party Asset Licenses (`THIRD_PARTY_LICENSES.md`)

All external assets committed to `assets/` must pass a permissive open license gate (**CC0**, **CC-BY**, or **MIT**) and be recorded below with author, source URL, license, and modifications.

## Original Project-Owned Assets (Procedural Blender / Python Generators)
| Asset Group | Author / Generator | Source | License | Notes |
| --- | --- | --- | --- | --- |
| Creatures, Bosses, Weapons, Buildings, Props & Flora (`assets/models/**/*.glb` except `characters/viking.glb`) | Valheim: Web Edition contributors | `blender_scripts/build_*.py` | CC0 / Project MIT | Deterministic procedural meshes + packed procedural PBR/pixel textures |
| Build Piece Isometric Icons (`assets/icons/build/*.png`) | Valheim: Web Edition contributors | `blender_scripts/build_build_icons.py` | CC0 / Project MIT | 41 Blender-rendered 64×64 transparent PNGs |
| Dungeon Kit Props (`assets/models/dungeons/*.glb`) | Valheim: Web Edition contributors | `blender_scripts/build_dungeons.py` | CC0 / Project MIT | Burial Chamber & Sunken Crypt modular kit props |

## External Assets Table
| asset_name | author | source_url | license | modifications |
| --- | --- | --- | --- | --- |
| `assets/models/characters/viking.glb` (`female-viking-warrior`) | mint.gg (`mintdotgg/free-3d-models`) | https://mint.gg/free-3d-models/female-viking-warrior | CC0 1.0 (Public Domain) | Downloaded via `agent-browser` into `assets/raw_imports/gritty_viking/female_viking.glb`; rebuilt via `blender_scripts/import_open_viking.py`: stripped floating round shield islands, flipped vertices 180° around Z (`+Y` in Blender / `-Z` in Godot), scaled to `1.80 m` seated at `z = 0`, gently decimated `17,905–18,325 -> 9,599` tris, downscaled packed PBR maps `2048 -> 512` (diffuse/normal) & `256` (ORM), fitted canonical 21-bone humanoid armature with continuous spatial skin weights (max 4/vert), baked 25 canonical clips (incl. expressive `Bow_Draw`, `Bow_Shoot`, `Swim_Idle`, `Swim_Move`) |
| `assets/icons/items/*.png` (126 item icons from 94 unique SVGs) | Lorc, Delapouite, Carl Olsen, Caro Asercion, FaithToken, LucasMS, Willdabeast (`game-icons/icons`) | https://github.com/game-icons/icons | CC-BY 3.0 | Downloaded via `tools/fetch_open_icons.py` (`assets/raw_imports/game_icons/manifest.json`), stripped black background for real alpha transparency, colorized with embossed bevel shading and dark outline, rasterized at `64×64` RGBA8 via `tools/rasterize_open_icons.gd` |
| `grass_albedo.png`, `grass_normal.png` (`leafy_grass`) | Poly Haven | https://polyhaven.com/a/leafy_grass | CC0 1.0 | Downloaded 1K `Diffuse` + `nor_gl`, resized/converted to `512×512` PNG via `tools/fetch_open_textures.py` |
| `forest_albedo.png`, `forest_normal.png` (`forest_leaves_02`) | Poly Haven | https://polyhaven.com/a/forest_leaves_02 | CC0 1.0 | Downloaded 1K `Diffuse` + `nor_gl`, resized/converted to `512×512` PNG via `tools/fetch_open_textures.py` |
| `path_albedo.png`, `path_normal.png` (`brown_mud_02`) | Poly Haven | https://polyhaven.com/a/brown_mud_02 | CC0 1.0 | Downloaded 1K `Diffuse` + `nor_gl`, resized/converted to `512×512` PNG via `tools/fetch_open_textures.py` |
| `snow_albedo.png`, `snow_normal.png` (`snow_02`) | Poly Haven | https://polyhaven.com/a/snow_02 | CC0 1.0 | Downloaded 1K `Diffuse` + `nor_gl`, resized/converted to `512×512` PNG via `tools/fetch_open_textures.py` |
| `rock_albedo.png`, `rock_normal.png` (`rock_face`) | Poly Haven | https://polyhaven.com/a/rock_face | CC0 1.0 | Downloaded 1K `Diffuse` + `nor_gl`, resized/converted to `512×512` PNG via `tools/fetch_open_textures.py` |
| `ripple_normal_a.png` (`waternormals.jpg`), `ripple_normal_b.png` (`Water_1_M_Normal.jpg`), `water_foam.png` (derived from `Water_2_M_Normal.jpg`) | Three.js contributors | https://github.com/mrdoob/three.js/tree/dev/examples/textures | MIT License | Downloaded via `tools/fetch_open_textures.py`, resized/converted to `512×512` PNGs; `water_foam.png` derived from `Water_2_M_Normal.jpg` slope magnitude & negative divergence |
