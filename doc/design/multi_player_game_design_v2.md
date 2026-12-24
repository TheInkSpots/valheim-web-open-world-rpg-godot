# Multiplayer P2P Architecture — V2

This document records the WebRTC P2P best practices and design patterns implemented in **V2**, building directly on the host-authoritative star topology from [multi_player_game_design_current_v1.md](doc/design/multi_player_game_design_current_v1.md) and targeting the rules in [multi_players_p2p_design_pattern.md](doc/design/multi_players_p2p_design_pattern.md).

Core updated files:
- Transport, bitmasks, compression, hydration, chest locks & relays: [network_manager.gd](common/autoloads/network_manager.gd)
- Local player sync, posture flags, action events & ship-local coords: [player_controller.gd](features/player/player_controller.gd)
- Remote avatar interpolation, public status, visual gear & ship deck tracking: [remote_viking_avatar.gd](features/player/remote_viking_avatar.gd)
- Deterministic projectiles: [projectile.gd](features/combat/projectile.gd), [combat_component.gd](features/player/combat_component.gd), [damage_data.gd](common/data/damage_data.gd)
- Bot culling, tiered ticks, puppet physics & Host validation: [enemy_base.gd](features/enemies/enemy_base.gd), [boss_controller.gd](features/enemies/boss_controller.gd), [enemy_spawner.gd](features/enemies/enemy_spawner.gd)
- Revision-locked chests & zero-tick processors/beehives: [build_piece.gd](features/building/build_piece.gd), [ruin_loot_chest.gd](features/world/ruin_loot_chest.gd), [inventory_screen.gd](features/ui/inventory_screen.gd), [processing_station.gd](features/building/processing_station.gd), [beehive.gd](features/building/beehive.gd)
- Scene wiring, chest host handlers, dirty ship sync & terrain-ready handshake: [main_game.gd](scenes/main_game.gd)

---

## 1. Summary of V1 -> V2 Upgrades

We kept the proven **Host-Authoritative Star Topology** (`NetworkManager` RPCs over `WebRTCMultiplayerPeer`, max 10 players, Peer `#1` host, Node.js WSS signaling) instead of rewriting into `MultiplayerSynchronizer` / `MultiplayerSpawner` scene nodes. That avoids `_enter_tree()` authority race bugs and preserves Single-Player / WebSocket / WebRTC / headless test parity while implementing the exact replication guarantees:

1. **Tighter Interest Grid:** `INTEREST_RADIUS_ZONES` reduced from `3` (`7x7`, `448 m`) to `2` (`5x5`, `320 m`), matching `WorldStreamer.view_radius_chunks = 2`.
2. **3-Tier Animation Sync:** Replaced raw `"anim"` strings with synced velocity (`vx, vy, vz`), compact `PlayerStateFlag` bitmask (`fl`), on-change `PERSISTENT_POSTURE_MASK`, and `unreliable` one-shot `PlayerActionId` RPCs.
3. **Public vs. Private Player Split:** Public visual status (`hp, mhp, eq[3], st, pvp, bf, pfl`) broadcasts **on change only** (`0 B/s` idle) and re-syncs automatically when peers enter visibility. Private RPG state (stamina, eitr, bag, skills, chill, fog-of-war, death pin) never leaves the owning client.
4. **Ship-Local Passenger Sync:** When `ON_SHIP`, clients send `ship` UID + ship-local `(lx, ly, lz, lyaw)` so passengers stay locked to moving decks without jitter sliding.
5. **Revision-Locked On-Demand Chests:** Chest contents moved out of `ZoneDelta` bundles and global `update_chest` broadcasts. Slots sync only to peers actively watching an open chest, packed as binary `PackedByteArray` via `StreamPeerBuffer`, with optimistic `expected_rev` locking to reject stale/duplicate transfers.
6. **Zero-Tick Processors & Beehives:** Both `ProcessingStation` and `Beehive` run `simulate_to_time()` locally on every peer (`0 B/s` passive growth/progress); network messages fire strictly on player interaction.
7. **Fire-and-Forget Deterministic Projectiles:** Player arrows, thrown spears, crossbow bolts, and elemental orbs send one `reliable` spawn event and an `unreliable` hit cleanup. Remote peers fly pooled `is_visual_only = true` projectiles with zero duplicate damage.
8. **Bot Interest Culling, Tiered Ticks & Favor-the-Defender Validation:** Remote bot puppets disable `_physics_process` (`set_physics_process(false)`). Host sends bots within `25 m` at `~15 Hz` (partial ticks keep far puppets alive) and the full `5x5` zone at `~5 Hz`. Host clamps melee/parry/damage requests and checks generous RTT-tolerant reach (`attack_range + 2.5 m` melee, `190 m` ranged).
9. **Dirty 20 Hz Ship Sync:** Ship snapshots upgraded to `20 Hz` (`0.05 s`) and broadcast only ships whose transform/throttle/pilot/HP actually changed (`0 B/s` for parked boats).
10. **Strict 4-Step Late-Joiner Hydration & Compressed Zone Bundles:** Joins exchange lean `WorldMeta` -> client terrain gen -> `_rpc_client_terrain_ready` -> DEFLATE-compressed `ZoneDelta` bundle (`StreamPeerBuffer` 4-byte size prefix, `2 MB` unpack cap) -> hydrated entity/chat replay. Zone revision tracking streams missed zones when crossing chunk borders.
11. **Web-Safe Nameplates:** Replaced raw Unicode emoji `⚔` on `RemoteVikingAvatar` with ASCII `[PvP]` plus optional `[BURN]`, `[PSN]`, `[ICE]`, `[PWR]` tags and co-op `HP / Max HP`.
12. **Client Delta Whitelist & Distance Checks:** `_rpc_request_world_delta` enforces `_ALLOWED_CLIENT_DELTAS` (blocks client-forged `claim_loot`, `update_chest`, `remove_loot`, `defeat_boss`), strips `chest_items` from `place_building`, and checks proximity for building (`16 m`), chests (`8.5 m`), and loot claims (`8.5 m`).

---

## 2. Master Replication Matrix (V2)

| Category | Authority | Mechanism | Transfer Mode / Rate | Late-Join Safe? | V1 -> V2 Change |
| --- | --- | --- | --- | --- | --- |
| **Locomotion Animations** | Derived locally | Local `AnimationDriver` from synced `vx, vy, vz` + `GROUNDED`/`SWIMMING`/`CROUCHING`/`SPRINTING` flags | `0 B/s` extra | Yes | Dropped `"run"`/`"swim_move"` strings |
| **Persistent Posture** | Owner -> Host -> `5x5` peers | `fl` bitmask + `pfl` inside public status | `reliable` on change + visibility enter | Yes | New `PlayerStateFlag` bitmask |
| **One-Shot Actions** | Owner -> Host -> `5x5` peers | `_rpc_submit_player_action` / `_rpc_play_player_action` | `unreliable` event-driven (`PlayerActionId`) | N/A | New one-shot RPCs |
| **Player Transform & Ship Deck** | Owner (Host-relayed) | `_rpc_submit_player_state` (`x,y,z,vx,vy,vz,yaw,fl` + ship-local `lx,ly,lz,lyaw`) | `unreliable_ordered` @ `20 Hz` | Yes | Added velocity, bitmask & ship-local coords |
| **Public Player Status** | Owner -> Host -> `5x5` peers | `_rpc_submit_public_status` (`hp,mhp,eq[3],st,pvp,bf,pfl`) | `reliable` on change (`0 B/s` idle) | Yes | New public status split + live 3D gear & Blood Bubble |
| **Private Player Status** | Owning client | Local save (`SaveManager`) — never broadcast | `0 B/s` | Yes (local) | Explicitly excluded from `WorldMeta` |
| **Bots & Bosses** | Host | Per-peer zone-culled `_rpc_sync_enemies` (`is_full_sync` flag) + zoned `_rpc_enemy_event` | `unreliable_ordered` @ `15 Hz` (<25 m) / `5 Hz` (`5x5` zone) | Yes (`reliable` spawn snapshot) | Disabled puppet physics, tiered ticks, RTT reach validation |
| **Buildings & Harvestables** | Host + Zone Delta Store | Whitelisted `@rpc("reliable")` + DEFLATE `ZoneDelta` bundles keyed by zone revision | Event-driven / on zone enter (`0 B/s` idle) | Yes | Zone-scoped bundles, revision tracking, stripped `chest_items` |
| **Chests (`BuildPiece` & `RuinLootChest`)** | Host | Watcher-only `open`/`close`/`transfer` + binary `PackedByteArray` snapshots (`expected_rev`) | `reliable` on interact (`0 B/s` closed) | Yes (on open) | Anti-dupe optimistic revision lock |
| **Processing Queues & Beehives** | Host (save) / All peers (sim) | Local `simulate_to_time()` + interaction-only delta | `0 B/s` passive; `reliable` on interact | Yes | Removed passive timer broadcasts |
| **Projectiles** | Shooter (damage) / Peers (visual) | `_rpc_submit_projectile_spawn` + `_rpc_submit_projectile_hit` (`is_visual_only = true` remotes) | `reliable` spawn, `unreliable` hit | No (transient) | Added deterministic fire-and-forget player projectiles |
| **Ships** | Host physics / Pilot helm | Dirty-filtered `_rpc_sync_ships` + helm control RPCs | `unreliable_ordered` @ `20 Hz` (dirty only) | Yes | Upgraded `10 -> 20 Hz` with `0 B/s` parked ships |
| **Ground Loot Drops** | Host | `spawn_loot` / `claim_loot` (distance-checked) / `remove_loot` | `reliable` on event + `5x5` join snapshot | Yes | Added `8.5 m` claim check & `5x5` join filter |

---

## 3. Strict 4-Step Late-Joiner Hydration

```mermaid
sequenceDiagram
  participant C as Joining Client
  participant H as Host (Peer #1)
  C->>H: _rpc_register_profile(player_name)
  Note over H: Mark _hydrated_peers[id] = false
  H->>C: 1. _rpc_sync_world_meta(seed, name, world_meta, clock)
  Note over C: 2. Reset client deltas, generate deterministic 5x5 terrain
  C->>H: _rpc_client_terrain_ready(zx, zy)
  H->>C: 3. _rpc_apply_zone_delta_bundle(DEFLATE bytes)
  Note over H: 4. Mark hydrated, sync roster, replay visible peers/status/loot/ships/enemies/chat
  H->>C: roster + nearby player states/status + loot/ships/enemies + last 30 chat
```

`world_meta` contains only shared world progression (`defeated_bosses`, `hung_trophies`, `discovered_boss_altars`)—never Host private `discovered_zones`, `last_death_pos`, or chest contents.

---

## 4. Intentionally Skipped Patterns & Known Shortcuts

- **No `MultiplayerSynchronizer` / `MultiplayerSpawner` rewrite:** Kept existing `NetworkManager` RPC design to preserve Single-Player, WebSocket, WebRTC, and headless tests while achieving identical state/event separation and zero `_enter_tree()` authority races.
- **Removed / Unimplemented Game Features (per `AGENTS.md`):** Structural Integrity Graph, indoor smoke simulation, and Hoe terrain edits are not implemented or synced.
- **Client-local character saves:** Player inventory, food buffs, skills, stamina/eitr, fog-of-war, and death pins stay local to follow Valheim's portable Viking save model rather than server-owned character sheets. See [p2p_world_save_best_practice.md](p2p_world_save_best_practice.md) for the full `world_id` / `save_epoch` / `char_id` persistence & Round-2 rejoin specification.
- **No TURN server yet:** Strict symmetric NATs still require STUN-only fallback until a TURN relay is added to `signaling-server.js`.
- **Shortcuts tracked in code:**
  - `processing_station.gd`: concurrent client processor harvest uses last-write-wins delta; upgrade to revision lock like chests if multi-player smelter races occur.
  - `SummonedSkeleton` peer mirroring is not yet replicated across WebRTC peers.
