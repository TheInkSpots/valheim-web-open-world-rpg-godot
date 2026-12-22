This project uses a **host-authoritative WebRTC P2P star topology** (max **10 players**), coordinated by a tiny Node.js WebSocket signaling server. Once the DataChannels open, **no gameplay traffic passes through the signaling server**—everything goes directly between clients and Host Peer `#1`.

Core files:
- Transport & RPCs: [network_manager.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/common/autoloads/network_manager.gd#L1-L80)
- Signaling server: [signaling-server.js](file:///Users/momo1971/valheim-web-open-world-rpg-godot/server/signaling-server.js#L300-L405)
- Enemy/boss sync: [enemy_spawner.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/enemies/enemy_spawner.gd#L250-L393)
- Scene/ship/loot sync: [main_game.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/scenes/main_game.gd)
- Remote player avatar: [remote_viking_avatar.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/player/remote_viking_avatar.gd)

---

### 1. Topology & Transport Modes

`NetworkManager.TransportMode` supports `SINGLE_PLAYER`, `WEBSOCKET` (direct LAN/dedicated server on port `8765`), and `WEBRTC_P2P` (default for web exports via `WebRTCMultiplayerPeer`).

- **Peer `#1` is always the host** and world authority (`is_world_authority()` returns `true` in single-player or when `multiplayer.is_server()`).
- Clients only connect to Peer `#1` (star, not full mesh), so bandwidth stays low and host logic resolves conflicts (loot pickups, enemy HP, PvP flags, sleep votes).
- **Host rate limits** (reset every `1.0s`): `MAX_STATE_RPC_PER_SECOND = 35` for high-frequency state/rudder, `MAX_ACTION_RPC_PER_SECOND = 45` for actions/deltas/chat.

```mermaid
flowchart LR
  S["Signaling Server (Node.js WSS)<br/>SDP + ICE + Room Lookup only"]
  H["Host — Peer #1<br/>(World Authority)"]
  C2["Client — Peer #2"]
  C3["Client — Peer #3"]

  S -. "WS: host / join / offer / answer / candidate" .-> H
  S -. "WS: join / offer / answer / candidate" .-> C2
  S -. "WS: join / offer / answer / candidate" .-> C3

  C2 <== "WebRTC DataChannels (Direct P2P)" ==> H
  C3 <== "WebRTC DataChannels (Direct P2P)" ==> H
```

---

### 2. Signaling Server & WebRTC Handshake

[signaling-server.js](file:///Users/momo1971/valheim-web-open-world-rpg-godot/server/signaling-server.js#L300-L405) is a lightweight `http` + `ws` server (default port `8080`, max payload `32 KB`, typically exposed over a Cloudflare Quick Tunnel). It exposes `GET /` and `GET /health` for tunnel probes and runs a **30 s** server-side WebSocket `ping()` heartbeat alongside the client's **25 s** `{"type":"ping"}` keepalive so tunnels do not drop idle sockets.

**Room matching & ICE config:**
- URLs passed as full invite links (`?ws=...`) are normalized to `wss://` or `ws://`.
- Messages supported: `host`, `join`, `join_or_host`, `offer`, `answer`, `candidate`, `p2p_connected`, `ping`.
- Default STUN servers: `stun.l.google.com:19302`, `stun1.l.google.com:19302`, `stun.cloudflare.com:3478` (no TURN relay configured).

**Handshake sequence** ([network_manager.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/common/autoloads/network_manager.gd#L1141-L1228)):
1. Host sends `host` (or `join_or_host`) → receives `hosted` with `room`, `roomId`, `id: 1`, and `iceServers`, then creates `WebRTCMultiplayerPeer.create_server()`.
2. Client sends `join` → receives `joined` (`id: N`, `host_id: 1`), creates `create_client(my_id)`, and initializes a `WebRTCPeerConnection` toward Peer `#1`.
3. Server notifies host with `peer_joined`; host calls `_create_rtc_peer(peer_id, true)`.
   - **Order matters:** `_rtc_mp.add_peer(conn, peer_id)` must run *before* `conn.create_offer()` so Godot attaches its negotiated DataChannels before SDP generation.
4. Host sends SDP `offer` → client sets remote description and replies with SDP `answer`.
5. Both trickle ICE `candidate` messages through signaling. Candidates arriving before the remote description finishes are queued in `_pending_ice[peer_id]` and flushed after a `0.15s` delay so browser `setRemoteDescription()` resolves first.
6. Once DataChannels open, the client sends `p2p_connected` (for logging) and calls `_rpc_register_profile.rpc_id(1, local_player_name)`.
7. If the host drops, signaling sends `host_disconnected` and closes the room; if a client drops, host receives `peer_left`, cleans up the peer, updates sleep votes, and broadcasts the updated roster.

---

### 3. Data Exchange Across Game Systems

| Category | Direction / Authority | Rate & Reliability | Key Payload / Behavior |
|---|---|---|---|
| **Player locations** | Client → Host → nearby peers | **20 Hz** (`0.05s`), `unreliable_ordered` | `{x, y, z, yaw, anim, zx, zy, pvp}` (snapped to `0.02`; `anim` covers `idle`, `run`, `sail`, `sleep`). **64m ZDO interest culling:** host only relays to peers within `INTEREST_RADIUS_ZONES = 3` (`7×7` chunks, ~448m). Rendered via `RemoteVikingAvatar` with interpolation and lying rotation (`x = PI/2`) for sleeping. |
| **Combat & actions** | Client request → Host authoritative → broadcast/target | Event-driven, `reliable` | Enemy hits/parries (`_rpc_request_enemy_damage`, `_rpc_request_enemy_parry`) use `pack_damage_data()`. Host validates and emits `hit`, `stagger`, `attack`, `death`, `boss_special`. Enemy hits on remote players go via `_rpc_enemy_attack_player`. **PvP** only passes if host verifies *both* sender and target have `pvp == true`. |
| **World objects (deltas)** | Sender applies locally; `broadcast_world_delta()` ([network_manager.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/common/autoloads/network_manager.gd#L463-L470)) → Host relays | Event-driven, `reliable` | Delta types: `place_building`, `remove_building`, `toggle_door`, `set_fire_lit`, `update_chest`, `update_processor`, `update_beehive`, `remove_harvestable` (trees/ores/crates/`RuinPart`s), `damage_harvestable`, `spawn_loot`, `remove_loot`, `claim_loot`, `spawn_ship`, `discover_altar`, `defeat_boss`, `forsaken_power_cast` (10m ally sharing). Loot pickup requires host approval to prevent duplication. |
| **Ships** | Host physics → clients; client helm inputs → host | **10 Hz**, `unreliable_ordered` snapshots (`reliable` on join); `mount`/`release`/`throttle` `reliable`, `rudder` `unreliable` | Host simulates buoyancy/sails and broadcasts ship snapshots; clients send helm controls. |
| **Map & terrain** | Deterministic local gen from seed + sparse deltas | Seed once on join; `WorldClock` every **5 s** (`unreliable_ordered`) | **No terrain mesh data is sent.** All peers generate the same 10 km world, rivers, mountains, ruins, boss altars, and dungeons from `active_world_seed`. Only `world_deltas` (on join), `discover_altar`, `defeat_boss`, and `WorldClock` (day, time, weather, wind) travel over the wire. |
| **Bots (enemies & bosses)** | Host spawns/simulates AI → client puppets | **~15 Hz** (`0.066s`), `unreliable_ordered` (`reliable` snapshot on join) | `{id, arch, stars, boss, x, y, z, yaw, hp, mhp, st, stg}` ([enemy_spawner.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/features/enemies/enemy_spawner.gd#L250-L393)). Clients instantiate `is_network_puppet = true` clones and interpolate, reacting to `hit`, `attack`, `stagger`, `death`, and `boss_special` events. Client boss summons go through `_rpc_request_summon_boss`. |
| **Status (roster, chat, sleep)** | Host-coordinated | Roster every **2 s** (`reliable`) + on join/leave; chat & sleep `reliable` | `connected_peers` (`id`, `name`, `zone`, `pvp`, `is_host`). Chat is sanitized (`180` char max), broadcast per peer via `rpc_id()`, and new joiners get the last `30` messages. **Bed sleep voting:** clients send `_rpc_set_sleep_vote`; host re-checks on disconnect and, once all peers are sleeping after `12:00`, triggers `_rpc_begin_sleep_transition` (~1s blackout to dawn). |

**Late-join sequence** (triggered by `_rpc_register_profile`):
1. `_rpc_sync_world_seed` (seed, world name, `world_deltas`, `WorldClock.serialize()`)
2. `_rpc_sync_peer_roster` + existing `_last_peer_states`
3. `full_world_state_requested` → active ground `LootPickup`s, ships, and full reliable enemy snapshot
4. `_rpc_sync_chat_history` (last 30 entries) + arrival announcement

---

### 4. Practical Limitations to Keep in Mind

- **No TURN server:** Players behind strict symmetric NATs or corporate firewalls may fail ICE negotiation with STUN alone.
- **Desktop builds need `webrtc-native`:** Browser exports have native WebRTC; native desktop runs fail `conn.initialize()` without the GDExtension.
- **Client-local player data:** Inventory, skills, HP, stamina, eitr, food buffs, fog-of-war `discovered_zones`, and `last_death_pos` are not streamed per frame—they live in the player's local save (only combat damage, loot grants, and initial `world_deltas` on join sync through the host).
- **Single-threaded web export:** All networking, physics, and rendering share the main browser thread (`variant/thread_support=false`).
