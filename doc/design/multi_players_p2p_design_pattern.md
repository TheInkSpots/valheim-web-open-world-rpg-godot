In a Godot 4 WebRTC P2P multiplayer RPG (1–10 players, Host-Authoritative Star Topology), **bandwidth and desync are won or lost by choosing the right sync mechanism for each data category**. You should never broadcast raw animations, per-frame physics, or private stats indiscriminately—instead, split every system into **Derived**, **Continuous State**, **On-Change State**, or **Discrete Event**.

---

## 1. Master Replication Matrix

| Category | Authority | Mechanism | Transfer Mode / Rate | Late-Joiner Safe? |
| --- | --- | --- | --- | --- |
| **Locomotion Animations** (Walk, Run, Sprint, Swim) | Derived locally | **Do NOT broadcast** — compute from synced velocity + grounded flag | `0 B/s` extra | Yes |
| **Persistent Posture / State** (Crouch, Block, Bow Draw, Mounted) | Owning Player / Host | `MultiplayerSynchronizer` (`On Change` / `Watch`) | Reliable on change | Yes |
| **One-Shot Action Animations** (Attack 1/2/3, Dodge, Parry, Cast, Emote, Bow Shooting) | Owning Player → Host validates → Broadcast | `@rpc("call_remote", "unreliable")` or incrementing `action_seq` | Event-driven | N/A (transient) |
| **Player Transform** (`net_pos`, `net_yaw`, `net_vel`) | Owning Player (Host-validated) | `MultiplayerSynchronizer` (`Always`) + local lerp buffer | `unreliable_ordered` @ 20 Hz | Yes |
| **Public Player Status** (HP, Max HP, Equipped Visuals, PvP Flag, Name) | Host | `MultiplayerSynchronizer` (`On Change`) | Reliable on change | Yes |
| **Private Player Status** (Stamina, Eitr, Bag Contents, Skills, Chill Meter) | Host → **Owner Only** | `@rpc` targeted to `rpc_id(owner_peer_id)` | Reliable on change | Yes (on join) |
| **Bots** (Enemies, Bosses, Tamed, Summoned Skeletons) | Host | `MultiplayerSpawner` + zone-filtered `MultiplayerSynchronizer` | `unreliable_ordered` @ 10–15 Hz | Yes |
| **Buildings & Terrain Deltas** | Host | Delta-only `@rpc("reliable")` + Zone Chunk Snapshot | Reliable on event / zone enter | Yes |
| **Containers & Processing Queues** (Chests, Smelters, Beehives) | Host | Revision-locked `@rpc("reliable")` + `last_world_time` | Reliable on interact | Yes |
| **Projectiles & Loot Drops** | Host | Spawn event `@rpc` (deterministic trajectory) / `MultiplayerSpawner` | Reliable spawn only | Loot: Yes / Arrows: No |

---

## 2. Animations: Should They Broadcast?

**Short answer: Never sync `AnimationPlayer` timelines, bone transforms, or `AnimationTree` blend floats directly.** Sync the **state and intent** that drive the `AnimationTree`, and let every client play the animation, VFX, and SFX locally.

### The 3-Tier Animation Sync Rule

1. **Derive Continuous Locomotion Locally (Zero Extra Bandwidth):**
* Remote peers already receive a player's or bot's `net_pos` and `net_vel`.
* Feed that interpolated velocity into each peer's local `AnimationDriver` (`BlendSpace2D` for 8-way walk/run/sprint, foot-grounding IK, and momentum lean).
* Never broadcast `blend_position` or `TimeScale` floats—they waste WebRTC bandwidth and stutter when packets drop.


2. **Sync Persistent States via `On Change` (`MultiplayerSynchronizer`):**
* Sync a compact **`state_flags` bitmask (`int`)** and **`weapon_stance` enum (`int`)**: `IS_CROUCHING`, `IS_BLOCKING`, `IS_SWIMMING`, `IS_BOW_DRAWN`, `IS_MOUNTED`, `IS_DEAD`.
* Your `AnimationTree` state machine reads those replicated flags via advance expressions or setter hooks. Because they are stateful properties, a player who joins late or walks into your 64 m zone immediately sees you crouching or holding a shield up.


3. **Trigger One-Shot Animations via Networking Events (`@rpc`):**
* Discrete actions (`Attack_1`, `Attack_2`, `Attack_3`, `Parry_Success`, `Dodge_Roll`, `Hit_Flinch`, `Cast_Magic`) should fire via a tiny `@rpc("authority", "call_remote", "unreliable")` sending just `(action_id: int)`—or an incrementing `action_counter` paired with `last_action_id`.
* **Never broadcast particles or footsteps:** Attach `anim_footstep()`, sword trails, bowstring twangs, and impact dust to **Call Method Tracks** inside each client's local animation clips so every peer generates VFX/SFX locally at zero network cost.



```gdscript
# Pattern: Sync state, trigger one-shots via tiny RPC, derive locomotion locally
@export var net_pos: Vector3
@export var net_vel: Vector3
@export var net_yaw: float
@export var state_flags: int = 0   # Synced On Change (Crouch/Block/Swim/Dead)
@export var weapon_stance: int = 0 # Synced On Change (Unarmed/1H/2H/Bow/Staff)

@rpc("authority", "call_remote", "unreliable")
func rpc_play_action(action_id: int) -> void:
	# Runs on remote peers only; local player already triggered it immediately
	visual_rig_adapter.play_upper_action(action_id)

```

---

## 3. Networking Events (`@rpc`) vs. State Replication

Godot 4 gives you two complementary tools: **`MultiplayerSynchronizer`** (state replication) and **`@rpc`** (networking events). Mixing them up causes either bandwidth spikes or broken late-joiner state.

* **Use `MultiplayerSynchronizer` for *State That Must Persist*:**
* Anything a late-joining player (or a player sailing into a new 64 m zone) needs to see accurately: positions, health, equipped gear IDs, door open/closed state, campfire lit/unlit, or tamed status.
* Set `replication_interval = 0.05` (20 Hz) for moving entities—leaving it at `0.0` (60 Hz) floods WebRTC DataChannels.


* **Use `@rpc("reliable")` for *State-Mutating Requests & One-Time Events*:**
* Client-to-Host requests: `rpc_request_build_piece()`, `rpc_request_chest_transfer()`, `rpc_request_damage_hit()`, `rpc_request_summon_boss()`.
* Host-to-All broadcasts: `rpc_notify_boss_defeated()`, `rpc_chat_message()`, `rpc_spawn_floating_damage()`.


* **The Authority Rule:** Never trust a `peer_id` passed as an RPC argument. On the Host, always identify the sender using `multiplayer.get_remote_sender_id()` and verify range, stamina, PvP flags, and inventory before mutating state.
* **The Late-Joiner Trap:** Reliable RPCs sent *before* a player joined are **not replayed** to them. If an event permanently changes the world (e.g., a door opens, a tree falls, a boss trophy is hung), the Host must **also** write that change into the Zone Delta Store so late joiners receive it on connect.

---

## 4. Player Status Replication (Public vs. Private Split)

Do **not** broadcast a player's entire RPG character sheet to all 9 other peers. Split player status into two tiers:

### Public Status (Synced to Nearby Peers — `On Change`)

* `hp: int` and `max_hp: int` (for co-op overhead health bars)
* `equipped_visual_ids: PackedInt32Array` (compact 8-integer array: `[head, chest, legs, cape, main_hand, off_hand, ...]` so remote peers swap 3D armor/weapon meshes via `VisualRigAdapter`)
* `pvp_enabled: bool` (shows crossed-swords badge)
* `active_visual_buffs: int` (bitmask for visible shaders/VFX only: `BURNING`, `POISONED`, `FROSTED`, `BUBBLE_SHIELD`, `FORSAKEN_ACTIVE`)

### Private Status (Host → Owning Peer Only via `rpc_id(peer_id)`)

* `stamina`, `eitr`, `chill_meter`, `carry_weight`
* Full 32-slot bag inventory & item durabilities
* 3 active food timers & skill XP levels (0–100)
* Guided Task Tracker progress

**Stat Modifier Stack Pattern:** Only the Host computes authoritative damage/mitigation from the player's `StatModifier` stack (Armor + 3 Foods + Rested + Forsaken Power). Clients keep a mirrored copy solely for instant HUD display and local stamina prediction.

---

## 5. Objects Replication (Chests, Queues, Loot, Projectiles, Boats)

Different world objects need completely different sync patterns to avoid wasting WebRTC packets:

* **Chests & Shared Containers (Optimistic Revision Locking):**
* Never put an entire 24-slot inventory dictionary inside a `MultiplayerSynchronizer`.
* Only sync a chest's contents **while a player has it open**. On `[E]` open, client calls `rpc_request_open_chest(chest_id)`; Host replies to that peer with `PackedByteArray` slots + `revision: int`.
* Every drag-and-drop transfer sends `(chest_id, expected_revision, from_slot, to_slot, qty)`. If `expected_revision != chest.revision`, Host rejects the stale request and resends the latest snapshot—making item duplication impossible.


* **Processing Queues & Beehives (Timestamp Catch-Up Sync):**
* Smelters, Kilns, Blast Furnaces, Windmills, Spinning Wheels, and Beehives **never tick over the network**.
* Host only syncs `(fuel_count, input_queue_ids, output_buffer_ids, last_world_time)` on interaction (`On Change`). Every peer derives the live progress bar and spinning wheel rotation locally from the synced `world_time`.


* **Projectiles (Fire-and-Forget Deterministic Flight):**
* Never attach a `MultiplayerSynchronizer` to flying arrows or fireballs.
* Send a single `@rpc("reliable")` spawn event: `(proj_id, type_id, origin: Vector3, velocity: Vector3, owner_peer_id)`. Every peer simulates the identical gravity arc locally. Only the **Host** validates the final hit and broadcasts `rpc_projectile_hit(proj_id, hit_pos)` to clean up the visual arrow.


* **Ground Loot Drops:**
* Host spawns via `MultiplayerSpawner` using a custom `spawn_function` passing `(item_id, qty, spawn_pos)`.
* Sync position only until the drop settles on the ground (`sleeping == true`), then freeze its synchronizer (`replication_interval = 0`, `On Change` only) until picked up.


* **Boats & Ships (Local-Frame Passenger Sync):**
* Host runs buoyancy physics and syncs the ship's transform at 20 Hz.
* When a player boards a ship (`ON_SHIP` flag), transmit the player's `net_pos` **relative to the ship's local transform** instead of world coordinates—otherwise 80 ms of WebRTC jitter causes passengers to slide off the deck into the ocean.



---

## 6. Bots (Enemies, Bosses, Tamed Creatures & Summoned Skeletons)

AI entities are the #1 bandwidth killer in open-world P2P games if left unmanaged.

* **Strict Host Authority:** The Host runs all AI state machines (`NavigationAgent3D`, target scanning, `TameableComponent` hunger/breeding, `SummonedSkeleton` formation slots, and Boss phases). Remote clients **disable** `_physics_process` AI logic (`if not multiplayer.is_server(): set_physics_process(false)`).
* **Zone-Based Interest Management (ZDO Visibility):**
* Partition the world into **64 m × 64 m zones**.
* Update each bot's `MultiplayerSynchronizer.set_visibility_for(peer_id, is_in_3x3_zones)` whenever a player crosses a zone border. A Troll fighting Peer 3 two kilometers away costs **0 bytes/sec** to Peer 2.


* **Distance-Tiered Tick Rates:**
* Bots within **25 m** of any player: sync at **15–20 Hz**.
* Bots **25–64 m** away: throttle sync to **5–8 Hz**.
* Bots in zones with **no players**: hibernate completely (serialize minimal ZDO state and despawn node until a player returns).


* **Combat Hit & Parry Validation:**
* Because Godot has no built-in rollback netcode, lean into **favor-the-defender for co-op PvE**: when a client swings or parries a bot locally, send `rpc_request_melee_hit(bot_id, weapon_id, was_parry)` to Host. Host checks generous range tolerance (`weapon_reach + 1.2 m` to forgive WebRTC RTT), applies damage/stagger, and broadcasts `rpc_bot_hit(bot_id, new_hp, is_staggered)` so combat feels snappy even at 120 ms ping.



---

## 7. Buildings, Structural Integrity & Terrain

A Viking village can easily contain 500–2,000 placed pieces. **Never put a `MultiplayerSynchronizer` on individual walls, floors, or roofs.**

* **Delta-Only Replication (Zero Idle Bandwidth):**
* Static buildings consume **0 B/s** once placed.
* When a player places, repairs, or dismantles a piece, client sends `rpc_request_build_mutate(action, piece_id, pos, rot_step)`.
* Host validates Workbench/Stonecutter radius, material cost, and runs the **Structural Integrity Graph**, then broadcasts a tiny reliable event (`~25 bytes`) to peers inside that zone and writes it to the Zone Delta Store.


* **Local-Only Smoke Simulation:**
* **Do not sync smoke puffs over WebRTC.** Every client simulates rising smoke spheres locally from lit campfires/hearths (`0 B/s`). Only the Host checks `is_fire_choked()` and broadcasts a 1-bit `is_lit = false` change when smoke extinguishes a fire.


* **Terrain Edits (Hoe / Pickaxe):**
* Sync sparse vertex deltas `[vertex_idx: uint16, delta_cm: int16]` (4 bytes per edited vertex) over reliable RPC and persist in the Zone Delta Store.



---

## 8. Critical Godot 4 WebRTC Gotchas to Enforce

1. **Set Authority in `_enter_tree()`, Never `_ready()`:** For player-owned nodes, calling `set_multiplayer_authority(peer_id)` inside `_ready()` causes race conditions where `MultiplayerSynchronizer` initializes with the wrong owner. Set it in `_enter_tree()` (e.g., from `name.to_int()`) or inside `MultiplayerSpawner.spawn_function` before the node enters the tree.
2. **Manual Remote Interpolation (Mandatory):** `MultiplayerSynchronizer` snaps properties directly on packet arrival and has no built-in interpolation. Always sync into proxy fields (`net_pos`, `net_yaw`) and smoothly `lerp()` / `lerp_angle()` the visual node toward them in `_process(delta)` on non-authority peers.
3. **Matching RPC Signatures Across All Peers:** Every `@rpc` method must exist at the **exact same node path** with the **exact same `@rpc(...)` annotation** on Host and Client—a mismatch on a single RPC breaks RPC indexing for that script.
4. **Late-Joiner Hydration Order:** When a new peer finishes WebRTC ICE connection (`peer_connected`), execute a strict 4-step handshake before spawning their Viking:
1. Host sends `WorldMeta` (`world_seed`, `world_time`, `storm_intensity`, `wind_dir`, defeated bosses).
2. Client generates baseline terrain for its spawn 3×3 zones deterministically.
3. Host streams compressed `ZoneDelta` packets (buildings, terrain edits, felled trees, looted chests) for those 3×3 zones.
4. Host spawns the peer's Viking via `MultiplayerSpawner` and opens live `MultiplayerSynchronizer` visibility.


5. **Pack Complex Data into `PackedByteArray`:** Because `MultiplayerSynchronizer` only handles primitives efficiently, serialize inventories, zone deltas, and batch snapshots into compact `PackedByteArray` buffers (using `StreamPeerBuffer`) to keep Host upload under ~1 Mbps for 10 players.
