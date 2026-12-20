[world_seed_generator.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/world/world_seed_generator.gd) turns one integer `world_seed` into a deterministic **10 km circular disc** (`WORLD_RADIUS = 10000.0`). It doesn't store the map in a file — it computes height, biome, and landmark placement on demand for any `(x, z)` coordinate, and [terrain_chunk.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/world/terrain_chunk.gd) turns those numbers into 3D meshes, trees, grass, and ruins in `64m × 64m` chunks.

---

### 1. One Seed → 7 Decorrelated Noise Layers (`configure`)
Lines [40–84](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/world/world_seed_generator.gd#L40-L84) create 7 separate `FastNoiseLite` generators using offsets of `world_seed` so features don't line up in artificial bands:
| Noise | Seed | Type / Octaves | Purpose |
|---|---|---|---|
| `_continent_noise` | `seed` | Simplex, 5 octaves, freq `0.0012` | Big landmasses & oceans |
| `_warp_noise` | `seed + 53` | Simplex, 2 octaves, freq `0.0022` | Bends coordinates (`±95m`) for organic coastlines |
| `_detail_noise` | `seed + 101` | Perlin, 4 octaves, freq `0.015` | Rolling hills & small bumps |
| `_mountain_noise` | `seed + 207` | Ridged Simplex, 4 octaves, freq `0.0030` | Sharp alpine spines & peaks |
| `_biome_noise` | `seed + 313` | Simplex, 3 octaves, freq `0.0011` | Moisture field |
| `_river_noise` | `seed + 419` | Simplex, 2 octaves, freq `0.0018` | Winding river ribbons |
| `_temp_noise` | `seed + 521` | Simplex, 2 octaves, freq `0.0013` | Temperature field |

Same seed always produces the exact same values, so multiplayer clients and save files only need to store the seed + player changes (chopped trees, built pieces).

---

### 2. Terrain Height: Hills, Cliffs, Sea, Rivers & Waterfall Edge (`get_height`)
Lines [93–139](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/world/world_seed_generator.gd#L93-L139) layer the height at any `(x, z)`:

1. **Waterfall rim**: Past `dist > 9650m` (`WATERFALL_START`), height plunges smoothly from `-6m` to `-90m` at the `10km` disc edge.
2. **Spawn clearing**: Within `dist < 24m` of `(0, 0)`, height is locked flat to `6.0m` for the Sacrificial Stones, then smooth-blended out across `24m–44m`.
3. **Domain warping** (`_warp_coords`, lines [87–90](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/world/world_seed_generator.gd#L87-L90)): Shifts `(x, z)` using `_warp_noise` (with decorrelated offsets `x + 731.7, z - 519.3`) so islands, bays, and rivers twist naturally instead of looking grid-like.
4. **Continents + rolling hills**:
   `base_h = continent * 24.0 + detail * 5.2 + spawn_island_boost`
   The boost (`+11.5m` fading to `0` at `dist = 240m`) guarantees you start on a safe island instead of underwater.
5. **Stepped bluffs / hill terraces**: Between `7.5m` and `22m` (past `dist > 60m`), height softly blends `22%` toward multiples of `4.5m`, creating readable ledges and cliff edges.
6. **Alpine mountains**: Past `dist > 340m`, where land is above `2.5m` and ridged noise exceeds `0.50`, peaks shoot up by up to `+58m` (`pow(m_factor, 1.8) * 58.0`).
7. **Rivers**: Past `dist > 56m` and below `14m` elevation, wherever `abs(_river_noise)` falls near zero (`< 0.085`), height is carved down to `-2.4m` with a smoothstep riverbank. Because `SEA_LEVEL = 0.0`, those carved valleys automatically fill with water.
8. **Sea**: Anywhere `h < 0.0` lies below [ocean_plane.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/world/ocean_plane.gd) (`SEA_LEVEL = 0.0`). Water itself is rendered as a wave-displaced plane following the player, while the terrain mesh darkens underwater seabed and adds sandy shorelines between `-0.8m` and `1.3m`.

---

### 3. Biomes & Snow Areas (`get_biome_at_height`)
Lines [146–192](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/world/world_seed_generator.gd#L146-L192) combine **distance from origin + elevation + moisture + temperature**:

- **Ocean**: Any spot with `h < -0.6m` (seas and carved rivers).
- **Starter Meadows**: Always inside `dist < 140m`.
- **Snow areas (2 sources)**:
  1. **Deep North (polar cap)**: Outer north rim (`dist > 4800m` and `z < -2800m`).
  2. **Mountains (alpine snow)**: High peaks anywhere past `dist > 340m` where `h > 24.0m`.
- **Ashlands (south polar cap)**: Outer south rim (`dist > 4800m` and `z > 2800m`).
- **Radial progression rings** (mixed using warped `moisture` and `temp`):
  - `140–460m`: Meadows & Black Forest
  - `460–1350m`: Black Forest, Swamps (especially low basins `h < 4.5m` with high moisture), and patches of Meadows
  - `1350–2700m`: Plains, Swamps, and Black Forest
  - `> 2700m`: Mistlands & Plains interplay

---

### 4. Trees, Plants & Grass (Handled by `TerrainChunk`)
`WorldSeedGenerator` only decides *height* and *biome*. When [world_streamer.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/world/world_streamer.gd) loads a `64m × 64m` chunk, [terrain_chunk.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/world/terrain_chunk.gd) reads those values and spawns the props deterministically using a chunk-seeded `RandomNumberGenerator`:
- **Terrain mesh**: `20 × 20` grid ([terrain_chunk.gd#L47-L148](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/world/terrain_chunk.gd#L47-L148)); steep slopes (`slope > 0.46`) automatically blend into cliff rock colors.
- **Grass**: Batched 3-blade curved tufts (`MultiMeshInstance3D`, up to 84 per chunk), skipped in Ocean, Mountains, and Deep North ([terrain_chunk.gd#L280-L321](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/world/terrain_chunk.gd#L280-L321)).
- **Trees & harvestables**: Up to 22 attempts per chunk with `3.2m` minimum spacing and sine-wave grove clustering (`sin(wx * 0.08) * cos(wz * 0.08)`) so woods form clearings and denser groves. Each biome picks its own models ([terrain_chunk.gd#L379-L458](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/world/terrain_chunk.gd#L379-L458)):
  - Meadows → Beech Trees, Raspberry Bushes, Field Stone, Flint, Wild Beehives
  - Black Forest → Pine Trees, Copper/Tin Deposits, Ancient Saplings
  - Swamps → Ancient Trees, Muddy Scrap Piles (Iron), Bone Piles
  - Mountains → Frost Fir, Silver Veins, Dragon Nests
  - Plains → Birch Trees, Cloudberry / Flax / Barley patches, Fuling Scrap Ore
  - Mistlands → Yggdrasil Shoots, Black Marble Monoliths, Eitr Sap Roots
  - Ashlands → Ashwood Trees, Flametal Spires
  - Deep North → Frost Alloy Glaciers, Jotunn Shrines
- **Vegvisir Runestones**: Placed in chunks where `(abs(cx) + abs(cy)) % 3 == 1` to reveal the biome's Boss Altar on the map.

---

### 5. Ruin Buildings & Boss Altars (What Exists Now)
- **Ruin landmarks** (`get_landmark_for_chunk`, [world_seed_generator.gd#L249-L287](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/world/world_seed_generator.gd#L249-L287)): Uses a per-chunk seeded RNG (`28%` chance per chunk) when the spot is past `38m`, dry (`h >= 1.5m`), reasonably flat (`< 3m` drop over `4m`), and at least `18m` from any boss altar. It returns one of 4 types:
  - `watchtower_ruin` (hilltops `h > 9m`, 45% chance)
  - `stone_circle`
  - `viking_ruin`
  - `mineral_grove`
  [terrain_chunk.gd#L186-L234](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/world/terrain_chunk.gd#L186-L234) then assembles those out of cached `.glb` walls, posts, boulders, and campfires on static layer `1`.
- **Forsaken Boss Altars** (`_compute_boss_altars`, [world_seed_generator.gd#L298-L328](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/world/world_seed_generator.gd#L298-L328)): Seeds `world_seed ^ 0xB055` and tries up to 48 random points inside each boss's radial band (`eikthyr` `80–135m` up to `fader`/`frost_sovereign` `5200–6400m` in polar arcs) until it hits dry land (`y >= 1.5m`).
- **Dungeons**: **Not generated yet.** Procedural dungeon interiors (Burial Chambers, Sunken Crypts, Infested Mines, Frost Caves) are still on the unfinished list in [todo-list.md](file:///Users/momo1971/valheim-web-open-world-rpg-godot/doc/todo-list.md#L92-L98).

---

### Quick Flow Summary
```text
world_seed (string hashed to int)
  → configure() creates 7 FastNoiseLite fields + 8 Boss Altars
  → WorldStreamer loads 5×5 chunks (64m×64m each) around player
  → TerrainChunk asks WorldSeedGenerator for:
       1. get_height(x, z)           → terrain mesh, rivers, seas, hills, peaks
       2. get_biome_at_height(x,z,h) → vertex colors, snow, grass, biome trees/ores
       3. get_landmark_for_chunk()   → stone circles, Viking ruins, watchtowers
```

One detail to note: `get_landmark_for_chunk()` uses an unchecked `(world_seed * 1103515245)` hash (still deterministic in Godot), and `TerrainChunk` skips placing trees/grass within `8m` of a landmark center so ruins don't get overgrown.

If you want me to implement procedural dungeons (e.g., Burial Chambers / Sunken Crypts) next, just say the word.
