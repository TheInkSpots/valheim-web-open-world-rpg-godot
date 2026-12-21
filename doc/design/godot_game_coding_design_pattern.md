## 1. Core Godot Architectural Principles

These foundational patterns keep a large RPG codebase maintainable and prevent spaghetti dependencies across dozens of scenes.

* **Composition Over Inheritance (Node-Component Pattern):** Avoid deep class hierarchies (`Entity → Living → Humanoid → Enemy → Draugr`). Instead, keep root nodes thin (`CharacterBody3D` or `StaticBody3D`) and attach reusable child component nodes (`HealthComponent`, `StaminaComponent`, `HurtboxComponent`, `TameableComponent`, `InventoryComponent`). A lightweight **Controller** script on the root coordinates its child components via `@export` references.
* **"Call Down, Signal Up" (Observer Pattern):** Parent nodes call methods directly on their children, while children emit Godot `signal`s upward without knowing anything about their parent or siblings. This lets you test any component (e.g., `TemperatureSystem`, `ProcessingStation`) in isolation on your GM map without booting the full game.
* **Data-Driven Design / Flyweight Pattern (`Resource` `.tres`):** Store static definitions (items, crafting recipes, enemy stats, biome configs, dungeon rules, loot tables) in custom `Resource` scripts saved as `.tres` files. Godot shares a single loaded `Resource` instance in memory across hundreds of nodes, cutting RAM usage and letting designers (or AI agents) tune balance without touching gameplay scripts.
* **Event Bus (Global Signal Hub):** Use a small Autoload singleton (`EventBus`) strictly for cross-cutting, decoupled events—such as `boss_defeated`, `item_picked_up`, `station_opened`, or `day_changed`. Your HUD, Guided Task Tracker, and Audio Manager subscribe to `EventBus` without holding direct references to the player or world nodes.
* **Adapter / Presentation-Logic Separation (MVC/MVP):** Keep simulation logic (`player_controller.gd`, `summoned_skeleton.gd`) completely decoupled from 3D visuals (`visual_rig_adapter.gd`) and UI (`inventory_screen.gd`). Gameplay code emits state changes; visual adapters and UI views only render them. This makes swapping procedural primitives for glTF rigs—or running headless CLI tests—trivial.

---

## 2. WebRTC P2P Multiplayer Architectures & Patterns

In Godot 4, `WebRTCMultiplayerPeer` works natively in HTML5/Web exports (while requiring the `webrtc-native` GDExtension plugin on desktop platforms) and requires an external signaling server for SDP/ICE exchange and STUN/TURN credentials.

* **Host-Authoritative Star Topology (Over Full Mesh):** Even though WebRTC supports peer-to-peer meshes, an RPG with shared chests, AI, and building physics should designate one player as **Host (Peer ID `1`)** holding authoritative world state, with other players connecting as clients. This prevents split-brain item duplication and AI conflicts while keeping Host connection count low (`N - 1` links).
* **Transport & Signaling Separation:** Isolate all WebSocket signaling, room codes, STUN/TURN ICE setup, and `WebRTCMultiplayerPeer` lifecycle inside a dedicated `NetworkManager` Autoload. Gameplay scripts should only interact with Godot's standard `multiplayer` API (`is_multiplayer_authority()`, `@rpc`)—never directly with WebRTC/signaling logic. Wait for ICE configuration and `peer_connected` signals before spawning or syncing entities.
* **Dual-Channel Replication Pattern (`MultiplayerSynchronizer` vs. `@rpc`):**
* Use **`MultiplayerSynchronizer`** with `unreliable_ordered` transfer mode for continuous state (positions, rotations, animation blend values, health bars) at 20–30 Hz.
* Use **`@rpc("reliable")`** for discrete, infrequent events (building placement, combat damage, chest transfers, boss summons, chat).
* **Sync IDs, Not Objects:** Never send node references, `PackedScene`s, or heavy dictionaries over the wire—send compact `int` enum IDs, `StringName` keys, or quantized `PackedByteArray` payloads.


* **Interest Management / Zone Data Objects (ZDO):** Do not replicate the entire 10 km open world to every peer. Partition the world into 64 m × 64 m zones and use `MultiplayerSynchronizer` visibility filters (`set_visibility_for(peer_id, visible)`) so each peer only receives updates for entities within its active 3×3 zone neighborhood.
* **Entity Interpolation & Latency-Friendly Combat:** Godot does not ship built-in client-side prediction or rollback netcode. For a co-op survival RPG:
* Give each player local movement authority (or Host-validated prediction) and smoothly **interpolate** remote players/enemies on a slight render buffer (~80–100 ms).
* Lean into **latency-hiding design**: weapon wind-up animations, projectile travel times, and AoE telegraphs naturally mask WebRTC round-trip time.


* **Optimistic Concurrency Control (Revision Locking):** For shared containers (chests, smelters, kilns), attach an integer `revision` counter. Clients request `transfer_item(chest_id, expected_revision, slot, qty)` via reliable RPC; the Host rejects stale revisions so two players looting the same chest simultaneously cannot duplicate items.

---

## 3. RPG Gameplay & AI Design Patterns

* **Node-Based Finite State Machine (FSM) / Hierarchical FSM:** Use a `StateMachine` parent node with child `State` nodes (`Idle`, `Move`, `Attack`, `Block`, `Dodge`, `Swim`, `Stagger`, `Dead`) implementing a common interface (`enter()`, `exit()`, `handle_input()`, `update()`, `physics_update()`). Only the active state executes per tick, preventing tangled `if/elif` flags as combat and creature AI grow.
* **Strategy Pattern:** Encapsulate interchangeable algorithms as pluggable `Resource` or `RefCounted` strategies—for example:
* **Weapon Attack Strategies:** `MeleeArcStrategy`, `SpearThrowStrategy`, `BowProjectileStrategy`, `MagicStaffStrategy`.
* **AI Targeting / Movement Strategies:** `MeleeChaseStrategy` vs. `ArcherKiteStrategy` for summoned skeletons, or `FleeFireStrategy` for wild Boars.


* **Decorator / Stat Modifier Stack Pattern:** Never mutate base character stats directly when equipping armor, eating 3 foods, or gaining buffs (`Rested`, `Wet`, `Cold`, `Forsaken Power`). Store immutable `base_stats` and compute `effective_stats` by passing them through an ordered list of active `StatModifier` resources (flat additions first, then percentage multipliers). Removing an item or expiring a food simply pops its modifier cleanly.
* **Command Pattern:** Encapsulate player actions (`PlacePieceCommand`, `AttackCommand`, `InteractCommand`, `UseItemCommand`) as lightweight data structs or callables. This cleanly supports **input buffering** (queueing a dodge or combo hit 150 ms before the previous animation finishes), **networked input forwarding** from client to Host, and **GM debug console** commands.
* **Factory / Custom Spawner Pattern:** Centralize dynamic entity instantiation through Godot's `MultiplayerSpawner` using a custom `spawn_function(data: Variant) -> Node`. Inside `spawn_function`, construct the scene from compact spawn data (prefab ID, position, star level, owner peer ID) and call `set_multiplayer_authority()` before returning the node so all peers initialize identically.

---

## 4. World, Persistence & Web Performance Patterns

* **Deterministic Seed + Delta-Only Persistence (Event Sourcing Light):** Never serialize entire terrain heightmaps or untouched forests. Regenerate baseline worlds deterministically from `world_seed`, and persist only a compact sparse dictionary of **world deltas** (chopped trees, terrain height edits, placed `BuildPiece`s, dungeon cleared blockers, chest contents).
* **Timestamp Catch-Up Pattern (Lazy Simulation):** For time-based world systems (`ProcessingStation` smelters/kilns/windmills, `Beehive` honey, `TameableComponent` offspring maturation), store `last_world_time: float` instead of ticking every machine across unloaded chunks. When a chunk loads or a player interacts, run `simulate_to_time(now_world_time)` in one deterministic pass.
* **Object Pooling:** Pre-allocate and recycle fixed pools for high-churn objects (arrows, fireballs, hit sparks, floating damage numbers, smoke puffs, ground loot drops). Always implement a strict `reset()` method on pooled nodes to clear velocities, timers, and signals before reuse. This eliminates WebAssembly/GDScript frame hitches during heavy combat.
* **Spatial Partitioning & Distance LOD:** Combine a 2D spatial hash grid (64 m zones) with `VisibleOnScreenNotifier3D` to throttle distant AI scans, disable foot-IK raycasts beyond ~28 m, halve `AnimationTree` tick rates beyond ~45 m, and batch static foliage/rocks into `MultiMeshInstance3D` to stay within WebGL 2.0 draw-call budgets.

---

## 5. Pattern-to-Repo Quick Mapping

| Pattern / Architecture | Primary Role in Your Valheim Godot Project |
| --- | --- |
| **Composition (Nodes)** | `Player`, `Boar/Wolf/Lox`, `SummonedSkeleton` (`Health`, `Tameable`, `Hurtbox`, `VisualRigAdapter`) |
| **Flyweight (`Resource` `.tres`)** | `data/crafting_recipes.gd`, `data/processors/*.tres`, `data/creatures/*.tres`, `data/ruins/*.tres`, `data/dungeons/*.tres` |
| **Node-Based FSM** | `player_controller.gd` movement/combat states, `minion_ai_controller.gd`, boss phase controllers |
| **Host-Authoritative + ZDO** | `NetworkManager` (`WebRTCMultiplayerPeer`), `MultiplayerSpawner`, zone-filtered `MultiplayerSynchronizer` |
| **Observer / Event Bus** | `EventBus` driving `task_tracker.gd`, `hud.gd`, audio crossfades, and Blood Magic XP grants |
| **Stat Modifier Stack** | 3-slot Food system, `TemperatureSystem` (`Cold`/`Freezing`), Armor/Resistances, Forsaken Powers |
| **Timestamp Catch-Up** | `processing_station.gd` (Smelter/Kiln/Windmill), `beehive.gd`, offspring maturation |
| **Delta-Only Persistence** | `profile_store.gd`, `dungeon_delta_store.gd`, sparse terrain edits, single-roll ruin chests |
