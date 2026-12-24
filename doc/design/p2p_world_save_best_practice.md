# P2P World & Character Save — Best-Practice Architecture

This document defines the canonical save architecture and engineering best practices for **Valheim: Web Edition** under its Host-Authoritative WebRTC P2P star topology ([multi_player_game_design_v2.md](multi_player_game_design_v2.md)).

Core implementation files:
- World persistence (`world_id`, `save_epoch`, sparse deltas, JSON & binary `.vweb` import/export): [save_manager.gd](../../common/autoloads/save_manager.gd)
- Pluggable atomic storage backends: [disk_save_backend.gd](../../common/persistence/disk_save_backend.gd), [web_storage_save_backend.gd](../../common/persistence/web_storage_save_backend.gd)
- Portable character sheets & per-world bookmarks: [profile_store.gd](../../features/core/profile_store.gd)
- Session save facade (Host world + character vs. Guest character-only guard): [game_session.gd](../../features/core/game_session.gd)
- Player serialization split (`serialize_character_progression` vs. `serialize_world_bookmark`): [player_controller.gd](../../features/player/player_controller.gd)
- Handshake (`char_id` + `world_id` / `save_epoch` in `WorldMeta`) & ZoneDelta streaming: [network_manager.gd](../../common/autoloads/network_manager.gd)
- Scene hydration & Round-2 rejoin flow: [main_game.gd](../../scenes/main_game.gd), [main_menu.gd](../../features/ui/main_menu.gd), [world_select_panel.gd](../../features/ui/world_select_panel.gd)

---

## 1. Core Design Principle: Decoupled World vs. Portable Character (Option A)

Valheim: Web Edition uses the **Valheim-style Portable Character + Host-Owned World** model:

| Ownership | Artifact | What Lives Here | Who Writes It |
| --- | --- | --- | --- |
| **Shared World** | `<world_name>.vweb` (`SaveManager`) | `version`, immutable `world_id` (UUIDv4), monotonic `save_epoch`, `world_seed`, `clock` (day/time/weather/wind), and sparse `world_deltas` (placed buildings, chest contents, harvestable removals/regrow timers, dungeons, ships, gravestones, hung trophies, defeated bosses, discovered boss altars). | **Host (or Solo player) ONLY.** Non-host P2P guests never overwrite `<world>.vweb` during autosave or Save & Exit. |
| **Portable Character** | `user://characters/<char_id>.json` (`ProfileStore`, optional `.vchar` JSON export) | `char_id` (immutable UUIDv4), `name` (mutable display label), cosmetics, **portable progression** (`char_level`, `char_xp`, HP/stamina/eitr/foods/Forsaken, 18 skills + `skill_points`, 32 bag `slots`, 8 worn `equipped_slots`, known recipes), and **`world_bookmarks[world_id]`** (`pos`, `respawn` bed, `active_dungeon`, `discovered_zones`, `last_death_pos`). | **Owning Player ONLY** (saved automatically on autosave, manual Save, and Save & Exit — whether Solo, Host, or Guest). |

### Why Separate World State from Character State?
1. **Zero world-merge conflicts** when guests play solo between co-op sessions.
2. **Instant Host Migration ("Passing the `.vweb` Token"):** Any friend can import the latest `.vweb` and host the next session without losing anyone's gear, levels, or bed spawn.
3. **Minimal save & network footprint:** Procedural terrain is never serialized — only a single `world_seed` integer plus sparse deltas.
4. **Clean privacy boundary:** Fog-of-war (`discovered_zones`), personal bed spawns, and death pins stay per-player inside `world_bookmarks[world_id]` instead of leaking the Host's private map to guests.

---

## 2. How Every Data Category Is Stored

### 2.1 Map & Terrain (`world_seed`, Not Heightmaps)
- Never serialize terrain heightmaps, chunks, or foliage meshes.
- Store only `world_seed: int` (FNV-1a hash of the user's seed text) and `clock` (`day_number`, `time_of_day`, `total_world_seconds`, weather, wind).
- On load (Host or Guest), `WorldSeedGenerator` deterministically regenerates the exact 10 km circular disc, 9 biomes, rivers, mountains, static ruins, Vegvisirs, and 8 Boss Altars on demand in `64 m × 64 m` chunks.

### 2.2 World Objects & Sparse Deltas (`world_deltas`)
Only differences from the deterministic seed are stored inside `<world>.vweb`:
- **`removed_harvestables`**: `{ "cx,cz": ["node_uid_1", ...] }` — felled trees, mined ore veins, and demolished world ruin parts (`RuinPart`).
- **`harvestable_regrow_at`**: `{ "cx,cz": { "node_uid_1": 1440.0 } }` — world-clock timestamp (`total_world_seconds`) when natural trees (15m), rocks/ores (20m), or berry bushes (10m) regrow. Ruins and crates omit a regrow timestamp so they stay demolished.
- **`placed_buildings`**: Array of building entries:
  ```json
  {
    "uid": "bld_1735060001_42",
    "piece_id": "reinforced_chest",
    "pos": [12.0, 4.2, -8.5],
    "rot_y": 1.5708,
    "door_open": false,
    "station_level": 3,
    "chest_items": [{ "id": "iron", "amount": 20 }],
    "queue": []
  }
  ```
- **`dungeons`**: Sparse per-`dungeon_id` deltas (unlocked gates, mined Muddy Scrap Piles, looted Surtling Cores / chests).
- **`ships`**: Active vessels (`uid`, `vessel_type`, `pos`, `rot_y`).
- **`gravestones`**: Player death containers left in the world.
- **`defeated_bosses`**, **`hung_trophies`**, **`discovered_boss_altars`**: Shared saga progression.
- **Processing stations, Cooking stations & Beehives:** Store queue contents plus `last_world_time` timestamp; on reload (or across P2P peers), `simulate_to_time(WorldClock.get_total_world_seconds())` catches up offline elapsed time deterministically.

### 2.3 Chests (Built & Ruin Containers)
- **Player-built chests** (`wood_chest` 10 slots, `reinforced_chest` 24 slots, `blackmetal_chest` 32 slots): stored inline as `chest_items` on their `placed_buildings` entry inside the Host's `.vweb`.
- **Ruin chests (`RuinLootChest`)**: stored in `world_deltas["poi_chests"][chest_uid]` after their single deterministic loot roll.
- **Anti-duplication in P2P:** Chest items are stripped from `ZoneDelta` bundles and sent **only** to peers actively watching an open chest via binary `StreamPeerBuffer` (`PackedByteArray`) with optimistic revision locking (`expected_rev`). Stale concurrent transfers are rejected by the Host.

### 2.4 Player Inventory, Character Levels & Skills
Stored in the player's portable character sheet (`user://characters/<char_id>.json` under `"progression"`), and mirrored in legacy `.vweb["player"]` for Solo backward compatibility:
- **`stats`** (`SurvivalStatsComponent`): `char_level` (1–50), `char_xp`, `hp`, `stamina`, `eitr`, active `foods` (3 slots w/ remaining timers), `equipped_forsaken`, `pvp`.
- **`skills`** (`SkillComponent`): all 18 skill `levels` (0–100), fractional `xp`, and unspent `skill_points`.
- **`inventory`** (`InventoryComponent`):
  - `slots`: 32-element bag array (`null` or `{ "id", "amount", "durability", "quality" }`).
  - `equipped_slots`: 8 dedicated worn slots (`HEAD`, `CHEST`, `LEGS`, `CAPE`, `ACCESSORY`, `MAIN_HAND`, `OFF_HAND`, `AMMO`) outside the bag.
  - `active_hotbar`: selected hotbar index (`0–7`).
  - `discovered`: array of unlocked recipe IDs.

---

## 3. Identity Rules: Immutable UUIDs, Never Display Names

| Entity | Wrong Key (Do Not Use) | Correct Key | Why |
| --- | --- | --- | --- |
| **Player / Viking** | Display name (`"Bjorn"`) or WebRTC `peer_id` (`2`) | **`char_id`** (immutable UUIDv4 / unique profile ID generated once at character creation) | Display names collide (`"Viking"`) and can be edited anytime; `peer_id` changes every WebRTC session. Store `name` strictly as a mutable display label. |
| **World** | `world_name` (`"Midgard"`) or `world_seed` | **`world_id`** (immutable UUIDv4 generated once in `SaveManager.start_new_world()`) | Two separate worlds can share the name `"Midgard"` or the same seed `"ODIN-742"`. Per-world bookmarks (`pos`, bed, fog-of-war) MUST key on `world_id`. |
| **World Save Freshness** | Local file mtime | **`save_epoch`** (monotonic integer incremented `+1` on every authoritative save) | File timestamps drift across OSes, downloads, and Discord/chat transfers. Comparing `save_epoch` cleanly identifies the newer world save. |

During P2P connection, the client sends `_rpc_register_profile(local_player_name, local_char_id)` so the Host tracks each connected peer's stable `char_id` alongside their session `peer_id` and display name.

---

## 4. Canonical File Schemas

### 4.1 World Save (`<world_name>.vweb`, `SAVE_VERSION = 2`)
```json
{
  "version": 2,
  "world_id": "9f8c2a10-4b3e-4d7a-9c21-8e7b1a2c3d4e",
  "save_epoch": 14,
  "world_name": "Midgard",
  "world_seed": 133742,
  "clock": { "day_number": 9, "time_of_day": 0.42, "total_world_seconds": 15120.0, "weather": 0 },
  "deltas": {
    "removed_harvestables": { "0,0": ["tree_0_0_3"] },
    "harvestable_regrow_at": { "0,0": { "tree_0_0_3": 16020.0 } },
    "placed_buildings": [
      { "uid": "bld_1", "piece_id": "reinforced_chest", "pos": [4.0, 2.1, -3.0], "rot_y": 0.0, "chest_items": [{ "id": "iron", "amount": 18 }] }
    ],
    "hung_trophies": ["eikthyr"],
    "defeated_bosses": ["eikthyr"],
    "discovered_boss_altars": { "eikthyr": { "x": 120.0, "z": -85.0 } },
    "gravestones": [],
    "ships": [],
    "dungeons": {},
    "poi_chests": {}
  },
  "player": {},
  "timestamp": 1735060000
}
```
> **Backwards Compatibility (v1 → v2):** Older `version: 1` saves lacking `world_id` or `save_epoch` automatically migrate on load using a deterministic fallback ID (`"legacy_<world_name>_<world_seed>"`) and `save_epoch = 0`. Saves stamped with `version > SAVE_VERSION` are refused safely rather than half-loaded.

### 4.2 Portable Character Save (`user://characters/<char_id>.json`)
```json
{
  "schema_version": 1,
  "id": "freya_a91f4c20",
  "name": "Freya",
  "body_type": 0,
  "hair_style": 1,
  "beard": false,
  "skin_hex": "#d9b18c",
  "hair_hex": "#8c572b",
  "tunic_hex": "#3b566e",
  "cape_hex": "#5c3d28",
  "gear_tier": "Lv.8",
  "progression": {
    "saved_at": 1735060000,
    "stats": { "char_level": 8, "char_xp": 210, "hp": 81.0, "stamina": 170.0, "eitr": 0.0, "foods": [], "equipped_forsaken": "eikthyr", "pvp": false },
    "skills": { "levels": { "swords": 18, "woodcutting": 12 }, "xp": {}, "skill_points": 3 },
    "inventory": { "slots": [], "equipped_slots": {}, "active_hotbar": 0, "discovered": ["bronze_sword"] }
  },
  "world_bookmarks": {
    "9f8c2a10-4b3e-4d7a-9c21-8e7b1a2c3d4e": {
      "world_name": "Midgard",
      "pos": [6.5, 2.4, -2.0],
      "respawn": [5.0, 2.4, -4.0],
      "discovered_zones": { "0,0": true, "1,0": true },
      "last_death_pos": [],
      "last_played": 1735060000
    }
  }
}
```

---

## 5. Non-Host Progress, Divergent Saves & Split-Brain Policy

### 5.1 Scenario Comparison (Option A vs. Option B)

| Scenario | Option A: Portable Character + Host World (**Implemented Default**) | Option B: Host-Stored `players[char_id]` Roster (Future Strict Mode) |
| --- | --- | --- |
| **Guest plays Solo between co-op nights** | Allowed & seamless. Guest keeps XP, levels, skills, and gear earned solo and brings their Viking back into Host's world; Host's map/buildings/chests stay untouched. | Guest cannot bring solo progress into Host's world; character sheet is locked to the Host's `.vweb`. |
| **Guest saves or disconnects in P2P** | `GameSession.save_now()` saves **only** the guest's `ProfileStore` character + `world_bookmarks[world_id]` — never overwrites any local `.vweb` world. | Host snapshots all connected guests' states into `.vweb["players"][char_id]`. |
| **Guest takes a copy of `.vweb` and plays beyond the Host** | **Single-Writer Token Rule:** That guest's `.vweb` now has a higher `save_epoch`. Next round, that guest imports/hosts their newer `.vweb` (or shares it back to the original Host to import). | Same single-writer token rule — whoever holds the highest `save_epoch` `.vweb` becomes the authoritative Host. |
| **Two friends edit separate copies of the same `.vweb` simultaneously (Split-Brain)** | **Never auto-merge sandbox deltas.** Merging two diverged building/chest graphs causes overlapping walls and duplicated chest loot. Pick ONE `.vweb` (typically the higher `save_epoch`) to host; both players still keep their own Viking gear/levels automatically via `ProfileStore`! | Must pick ONE `.vweb`; the discarded branch's player progression is also lost. |
| **Host crashes mid-save** | Atomic temp + `.bak` write in `DiskSaveBackend` preserves the last good `.vweb`; guests keep their own character progress locally. | Atomic temp + `.bak` preserves both world and guest roster up to last autosave. |

### 5.2 Rules for Preventing Corruption & Duplication
1. **Never write a partial `.vweb` on a P2P Guest:** A client only holds the `5×5` zones streamed around them (and zero closed chest inventories). Letting guest autosave write `<world>.vweb` would overwrite a real local world with a broken stub. `GameSession.save_now()` explicitly restricts `.vweb` writes to `NetworkManager.is_world_authority()` (Solo or Host).
2. **Never trust client world deltas blindly:** `NetworkManager._rpc_request_world_delta` enforces `_ALLOWED_CLIENT_DELTAS`, strips `chest_items` from `place_building`, and validates distance bounds.
3. **Plain data only (`allow_objects = false`):** Both JSON parsing and binary `bytes_to_var` / `get_var(false)` disallow Godot object instantiation so shared `.vweb` / `.vchar` files can never execute arbitrary scripts on import.

---

## 6. Next-Round Play Flow (Same Room, Same World)

### 6.1 Resuming With the Same Host

```mermaid
sequenceDiagram
  participant H as Host (Peer #1)
  participant S as WSS Signaling
  participant G as Returning Guest

  Note over H: Round 1 ends: Host saves Midgard.vweb (world_id=W1, save_epoch=14) + Host char
  Note over G: Round 1 ends: Guest saves Freya.json (progression + world_bookmarks[W1])

  H->>H: Main Menu -> Select "Midgard" (or Import .vweb) -> Enter Room "VALHALLA-77"
  H->>S: Host P2P Room "VALHALLA-77"
  H->>H: SaveManager.load_world("Midgard") preserves world_id=W1, seed, clock, buildings, chests
  H->>G: Share Invite Link (?ws=...&room=VALHALLA-77) or same Room Code

  G->>G: Select Viking "Freya" (char_id) -> Join Room "VALHALLA-77"
  G->>S: Join P2P Room -> WebRTC DataChannel connects
  G->>H: _rpc_register_profile("Freya", char_id)
  H->>G: 1. _rpc_sync_world_meta(seed, "Midgard", {world_id: W1, save_epoch: 14, bosses, trophies}, clock)
  G->>G: 2. Load Freya progression + world_bookmarks[W1] (pos, bed, fog-of-war) -> build terrain
  G->>H: 3. _rpc_client_terrain_ready(zx, zy)
  H->>G: 4. DEFLATE ZoneDelta bundle (buildings, regrow, dungeons) + nearby peers/ships/enemies/chat
```

### 6.2 Host Migration ("Passing the Torch" When a Guest Played Further)

```mermaid
flowchart LR
  A["Old Host exports .vweb (epoch 14)"] --> B["Friend B imports .vweb & plays solo (epoch 19)"]
  B --> C["Round 2: Friend B hosts P2P with Midgard (epoch 19)"]
  C --> D["Old Host joins as Guest with same char_id"]
  D --> E["world_id W1 matches -> Old Host restores own gear, level, bed & fog-of-war"]
```

Because both players' inventories, levels, skills, and `world_bookmarks[W1]` live in their own `ProfileStore` character files keyed by `char_id` and `world_id`, **switching who hosts the `.vweb` requires zero manual player-file editing.**

---

## 7. WebGL / Browser Storage Practices

- **Storage backends:** Desktop writes atomic binary `.vweb` files (`DiskSaveBackend` in `user://worlds/` or custom folder); Web writes JSON to `localStorage` (`WebStorageSaveBackend`) and stores characters in Godot's `user://` IndexedDB (`IDBFS`).
- **Cross-platform `.vweb` import:** `SaveManager.import_vweb_bytes()` sniffs the first non-whitespace byte (`'{'`) to accept **both** desktop binary `.vweb` files and Web JSON `.vweb` exports seamlessly, allowing a desktop player and a browser player to pass the exact same `.vweb` file back and forth.
- **Browser cache protection:** Keep `WebPlatformBridge.set_leave_guard(true)` active in-world, and encourage Hosts on Web to click **Download `.vweb`** after major building sessions so clearing browser data cannot wipe the group's world.
- **Quota headroom:** Because terrain is seed-generated and deltas are sparse, a rich world stays well under `200 KB` (far below the `~5 MB` `localStorage` ceiling).

---

## 8. Schema Migration & Verification Checklist

1. **Always bump `SAVE_VERSION` on breaking schema changes** and write an additive migration in `SaveManager.apply_save_payload()`.
2. **Convert JSON numbers explicitly** (`int(...)` / `float(...)`) when loading, because `JSON.parse_string()` decodes integers as floats.
3. **Never allow `allow_objects = true`** in `get_var()` / `bytes_to_var()` / `str_to_var()`.
4. **Always test Round-1 → Save → Round-2 Rejoin & Host Migration** in `tests/test_runner.gd`:
   - `world_id` & monotonic `save_epoch` persist across binary + JSON `.vweb` round-trips, and v1 legacy saves migrate cleanly while future versions (`version > SAVE_VERSION`) are rejected.
   - `ProfileStore` saves and reloads portable character `progression` (inventory, `char_level`, skills) + `world_bookmarks[world_id]` (`pos`, `respawn`, `discovered_zones`, `last_death_pos`).
   - Non-host P2P `GameSession.save_now()` saves the guest's character + bookmark **without** creating or overwriting a local `.vweb` world file.
   - `_rpc_register_profile(name, char_id)` records `char_id` on the Host, `_rpc_sync_world_meta` transmits `world_id` + `save_epoch`, and a returning guest restores their exact level, gear, position, and fog-of-war on Round 2.
