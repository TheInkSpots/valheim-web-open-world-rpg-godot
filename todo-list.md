# Valheim: Web Edition — Feature Status (`todo-list.md`)

Tracks implementation status against [`CONTEXT.md`](CONTEXT.md).

## Done (`[x]`)

### Core Engine, World & Biomes
- [x] Godot 4.8 Compatibility (WebGL 2.0) + Jolt Physics 60 Hz (`project.godot`, `export_presets.cfg`)
- [x] Single-threaded GitHub Pages export to `docs/` (`web/index.html`, `docs/`)
- [x] Deterministic 64m × 64m ZDO world streaming & 10 km disc with endless waterfall edge (`features/world/world_seed_generator.gd`, `features/world/world_streamer.gd`, `features/world/terrain_chunk.gd`)
- [x] All 9 biomes (Meadows, Black Forest, Swamps, Mountains, Plains, Ocean, Mistlands, Ashlands, Deep North) with radial difficulty scaling & `MultiMeshInstance3D` grass batching
- [x] 30-minute Day/Night cycle (21m day / 9m night), dynamic weather (Clear, Rain, Thunderstorm, Fog, Snowstorm, Ash Rain), wind vector, and bed sleep skip-to-dawn (`common/autoloads/world_clock.gd`)
- [x] Vegvisir Runestones revealing Forsaken Altars & all 8 Forsaken Altars placed deterministically (`features/world/forsaken_altar.gd`)
- [x] Sacrificial Stones trophy hooks + Forsaken Power equip/activation (`[F]`, 5m duration / 20m cooldown) with **10m ally power-sharing** (`features/world/sacrificial_stones.gd`, `features/player/survival_stats_component.gd`)

### Character, Survival, Nutrition & Skills
- [x] Third-person `CharacterBody3D` controller with WASD, Sprint, Jump, Sneak, Swim/Drown, Dodge Roll (Block+Space i-frames), exponential fall damage (`>4m`), Pointer Lock (`features/player/player_controller.gd`)
- [x] Base HP (25), Stamina (50), Eitr (0), 3-Slot Food System (no duplicates, decay `<50%`), Rested/Comfort buff, Wet/Cold/Freezing/Poison/Smoked/**Burning** status effects (`features/player/survival_stats_component.gd`)
- [x] Ashlands boiling-water hazard (`burning` DoT outside ships), Mistlands dense fog cleared by crafted `Wisplight`, Wishbone Mountain silver ping
- [x] Encumbrance enforcement (`BASE_CARRY_WEIGHT = 300`, Fader `+300`) + item drop-to-ground mode (`features/player/inventory_component.gd`, `features/ui/inventory_screen.gd`)
- [x] 18 learn-by-doing skills (0–100), death penalty (`-5%`), 10m *No Skill Drain* buff, Gravestone drop & retrieval (`features/player/skill_component.gd`, `features/world/gravestone.gd`)

### Gathering, Crafting & Building
- [x] Tree chopping fixed (melee sweep anchored at player chest, not pulled-back camera): Tier-0 trees choppable bare-handed/non-axe (slow) and **much faster with an Axe** (`1.85x` + `wood_cutting` skill), Tier 1+ trees require axe tier, ores require pickaxe tier (`features/world/harvestable_node.gd`, `features/player/combat_component.gd`)
- [x] Walk-over auto-pickup + `[E]` pickup for ground loot (`features/world/loot_pickup.gd`)
- [x] Atomic crafting check (full bag never consumes ingredients) & recipe discovery (`features/player/inventory_component.gd`)
- [x] Interactive Workbench / Forge / Stonecutter / Black Forge / **Cauldron** / **Artisan Table** (`[E]` opens station recipes + free Repair button) (`features/building/build_piece.gd`, `features/ui/inventory_screen.gd`)
- [x] Synced **Wooden Chest** (10-slot deposit/withdraw with persistence & multiplayer delta sync)
- [x] Hammer building with snapping, 16-step rotation, 20m station radius, Structural Integrity graph (Blue→Green→Yellow→Orange→Dark Red→Collapse), Campfire smoke/rain rules, Runic Portals (metal-ore restriction), Bed respawn & night sleep (`features/building/build_system.gd`, `features/building/build_piece.gd`)

### Combat, Enemies, Sailing & Persistence
- [x] Melee hitbox fixed (player-body chest sweep) & projectile aim fixed (crosshair raycast from player chest, not camera spring arm) (`features/player/combat_component.gd`)
- [x] 3-hit melee combo, secondary attacks (spear throw), Bows (charge/gravity), Crossbow, Elemental & Blood Magic staves, Block & 0.25s Parry stagger (`2x` crit), damage types & weaknesses/resistances
- [x] Stealth sneaking reduces enemy detection radius + **2.5x backstab critical strike** on unaware enemies
- [x] Consensual PvP hitbox (`RemoteVikingAvatar` `StaticBody3D` Layer 3) + Host-validated `request_pvp_damage` RPC
- [x] Biome creatures including Greyling, Boar, Neck, Stag, Greydwarf, Skeleton, Forest Troll, Draugr, Swamp Blob, **Abomination**, Mountain Wolf, **Frost Drake**, Fuling, **Deathsquito**, **Plains Lox**, Seeker, Charred Warrior, Frost Giant, Sea Serpent, plus starred night variants & all 8 Forsaken Bosses (`features/enemies/enemy_base.gd`, `features/enemies/boss_controller.gd`, `features/enemies/enemy_spawner.gd`)
- [x] Sailing vessels (Raft, Karve, Longship, Drakkar) with wind headwind dead-zone, paddling, Moder tailwind, and network sync (`features/sailing/ship_controller.gd`)
- [x] Delta-only world saves (`user://`, Web `localStorage`, `.vweb` JSON export/import) including placed buildings, chest items, ships, removed harvestables, hung trophies, defeated bosses, and clock (`common/autoloads/save_manager.gd`)

### Multiplayer (WebRTC P2P) & UI
- [x] Node.js WSS signaling server (`server/signaling-server.js`) with Cloudflare Quick Tunnel isolation (`server/cloudflared-quick.yml`, `pnpm run tunnel`) & 30s heartbeat
- [x] In-game tunnel URL normalization, `/health` Test button & `code 1006` HTTP probe diagnostics (`common/autoloads/network_manager.gd`, `features/ui/main_menu.gd`)
- [x] Host-authoritative sync for players, enemies/bots, bosses, boss projectiles, harvestables, buildings, campfires, chests, ground loot, trophies, altars, ships, clock/weather/wind, sleep, shared Forsaken powers, and PvP
- [x] Nordic HUD (compass bar, circular biome minimap, 8-slot hotbar, 3 food cards, dynamic HP/Stamina/Eitr bars, status pills, Forsaken bar), World Map (`[M]`), Online Players Board (`[O]`), persistent lower-right Chatroom (`[Enter]`)

## Not Done / Future Work (`[ ]`)
- [ ] Procedural dungeon interiors (Burial Chambers, Sunken Crypts locked by Swamp Key, Infested Mines, Frost Caves)
- [ ] Terrain heightmap sculpting with a Hoe (flatten/raise ground) & farming/crop planting (barley, flax, carrots, turnips)
- [ ] Creature taming & breeding (Boars, Wolves, Lox) + Beehive passive honey production over time
- [ ] Dedicated Smelter / Charcoal Kiln / Blast Furnace / Spinning Wheel / Windmill processing queues (currently alloy/ore crafting happens directly at Forge/Workbench)
- [ ] Skeleton summoning minion AI for Blood Magic (`Staff of Protection` bubble is done; summoned skeletons are not)
- [ ] Item durability wear & per-item upgrade levels (Workbench repair button is wired as free instant feedback; gear currently has no durability bar)
- [ ] Custom animated glTF 3D meshes & skeletal rigs (currently procedural low-poly primitive meshes)
- [ ] Ogg Vorbis adaptive biome music tracks & full 3D positional SFX pack (currently synthesized `ProceduralAudio`)
- [ ] Lazy per-biome `.pck` streaming packs & dedicated server SQLite/PostgreSQL world persistence
- [ ] Remaining late-biome enemies (Neck/Abomination/Drake/Deathsquito/Lox added; Wraith, Stone Golem, Fenring, Gjall, Tick, Dvergr neutral NPCs, Morgen, Asksvin, Valkyrie, Ice Wraith not yet added)
- [ ] Full ship cargo inventory UI (vessels track `cargo_slots` count, no UI chest binding on ships yet)
- [ ] Live 2-tab browser playtest for combat, chopping, Workbench, chest sync, and PvP (only headless Godot tests run here)
