extends Node
## Headless integration & unit test runner scene for Valheim Web Edition.
## Run with: Godot --headless --path . res://tests/test_runner.tscn

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	print("=== Valheim Web Edition — Automated Verification Suite ===")
	call_deferred(&"_run_all_tests")


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		push_error("[FAIL] %s" % label)
		print("[FAIL] %s" % label)


func _run_all_tests() -> void:
	_test_item_database()
	_test_world_generation_and_biomes()
	_test_survival_food_and_skills()
	_test_combat_weakness_and_parry()
	_test_building_structural_integrity()
	_test_sailing_wind_physics()
	_test_save_manager_delta_persistence()
	_test_webrtc_url_and_query_params()
	await _test_scene_instantiation()

	print("=== Results: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _test_item_database() -> void:
	_assert(ItemDatabase != null, "Autoload ItemDatabase is loaded")
	_assert(SaveManager != null, "Autoload SaveManager is loaded")
	_assert(ItemDatabase.boss_order.size() == 8, "All 8 Forsaken Bosses are registered")
	_assert(ItemDatabase.get_item(&"stone_axe") != null, "Stone Axe item exists")
	_assert(ItemDatabase.get_item(&"seeker_aspic").food_eitr > 0.0, "Mistlands Eitr food grants Eitr")
	_assert(ItemDatabase.get_item(&"copper_ore").is_metal_ore, "Copper Ore flagged non-teleportable")
	_assert(ItemDatabase.get_build_piece(&"ship_drakkar") != null, "Drakkar build piece registered")


func _test_world_generation_and_biomes() -> void:
	var seed_a: int = SaveManager.hash_seed_string("ODIN-742")
	var gen_a: WorldSeedGenerator = WorldSeedGenerator.new(seed_a)
	var gen_b: WorldSeedGenerator = WorldSeedGenerator.new(seed_a)
	_assert(is_equal_approx(gen_a.get_height(128.0, -64.0), gen_b.get_height(128.0, -64.0)), "Deterministic FastNoiseLite terrain height")
	_assert(gen_a.get_biome(0.0, 0.0) == WorldSeedGenerator.Biome.MEADOWS, "World origin (0,0) always spawns Meadows")
	_assert(gen_a.get_height(9900.0, 0.0) < -30.0, "10km disc outer rim drops into endless waterfall edge")
	_assert(gen_a.get_biome(0.0, -6000.0) == WorldSeedGenerator.Biome.DEEP_NORTH or gen_a.get_biome(0.0, -6000.0) == WorldSeedGenerator.Biome.OCEAN, "Northern polar cap generates Deep North / Ocean")
	_assert(gen_a.get_biome(0.0, 6000.0) == WorldSeedGenerator.Biome.ASHLANDS or gen_a.get_biome(0.0, 6000.0) == WorldSeedGenerator.Biome.OCEAN, "Southern polar cap generates Ashlands / Ocean")
	_assert(gen_a.get_all_altar_positions().size() == 8, "All 8 Forsaken Boss Altars deterministically placed")


func _test_survival_food_and_skills() -> void:
	var hc: HealthComponent = HealthComponent.new()
	var stats: SurvivalStatsComponent = SurvivalStatsComponent.new()
	var skills: SkillComponent = SkillComponent.new()
	add_child(hc)
	add_child(stats)
	add_child(skills)
	stats.initialize(hc)

	_assert(is_equal_approx(hc.max_hp, 25.0), "Base HP starts at 25")
	_assert(is_equal_approx(stats.max_stamina, 50.0), "Base Stamina starts at 50")
	_assert(is_equal_approx(stats.max_eitr, 0.0), "Base Eitr starts at 0")

	var meat: ItemData = ItemDatabase.get_item(&"cooked_boar_meat")
	var berry: ItemData = ItemDatabase.get_item(&"raspberry")
	var aspic: ItemData = ItemDatabase.get_item(&"seeker_aspic")
	_assert(stats.eat_food(meat), "Eat 1st food succeeds")
	_assert(not stats.eat_food(meat), "Duplicate food blocked when >50% timer")
	_assert(stats.eat_food(berry), "Eat 2nd food succeeds")
	_assert(stats.eat_food(aspic), "Eat 3rd Eitr food succeeds")
	_assert(hc.max_hp > 80.0 and stats.max_eitr >= 85.0, "3-slot food buffs Max HP (%.0f) and unlocks Eitr (%.0f)" % [hc.max_hp, stats.max_eitr])

	# Forsaken power activation & cooldown
	stats.equip_forsaken_power(&"eikthyr")
	_assert(stats.activate_forsaken_power(), "Forsaken power activates")
	_assert(is_equal_approx(stats.get_sprint_jump_stamina_multiplier(), 0.40), "Eikthyr power applies -60% sprint/jump stamina")
	_assert(not stats.activate_forsaken_power(), "Forsaken power respects 20m cooldown")

	# Skills 0-100 & death penalty
	for _i: int in range(30):
		skills.gain_xp(&"swords", 5.0, true)
	var lvl_before: int = skills.get_level(&"swords")
	_assert(lvl_before > 0, "Learn-by-doing skill leveling works (Swords lvl %d)" % lvl_before)
	skills.apply_death_penalty(true)
	_assert(skills.get_level(&"swords") == lvl_before, "No Skill Drain buff prevents death penalty")
	skills.apply_death_penalty(false)
	_assert(skills.get_level(&"swords") < lvl_before, "Death penalty reduces skill level by ~5%% (%d -> %d)" % [lvl_before, skills.get_level(&"swords")])

	hc.queue_free()
	stats.queue_free()
	skills.queue_free()


func _test_combat_weakness_and_parry() -> void:
	var skel_hp: HealthComponent = HealthComponent.new()
	skel_hp.max_hp = 200.0
	skel_hp.stagger_threshold = 999.0
	skel_hp.weak_types = DamageData.DamageType.BLUNT
	skel_hp.resist_types = DamageData.DamageType.PIERCE
	add_child(skel_hp)

	var blunt: DamageData = DamageData.create(20.0, DamageData.DamageType.BLUNT)
	var dealt_blunt: float = skel_hp.take_damage(blunt)
	skel_hp.invuln_remaining = 0.0
	var pierce: DamageData = DamageData.create(20.0, DamageData.DamageType.PIERCE)
	var dealt_pierce: float = skel_hp.take_damage(pierce)
	_assert(is_equal_approx(dealt_blunt, 30.0), "Weakness deals 1.5x damage (Blunt vs Skeleton)")
	_assert(is_equal_approx(dealt_pierce, 10.0), "Resistance deals 0.5x damage (Pierce vs Skeleton)")

	skel_hp.invuln_remaining = 0.0
	skel_hp.apply_stagger(1.5)
	var crit_hit: float = skel_hp.take_damage(DamageData.create(20.0, DamageData.DamageType.SLASH))
	_assert(is_equal_approx(crit_hit, 40.0), "Staggered target takes 2x critical damage")
	skel_hp.queue_free()


func _test_building_structural_integrity() -> void:
	var wood: BuildPieceData = ItemDatabase.get_build_piece(&"wood_wall")
	var iron_beam: BuildPieceData = ItemDatabase.get_build_piece(&"wood_iron_beam")
	var wood_prop: float = BuildSystem.compute_propagated_support(wood.get_max_support(), Vector3.ZERO, Vector3(0.0, 2.0, 0.0), wood)
	var iron_prop: float = BuildSystem.compute_propagated_support(iron_beam.get_max_support(), Vector3.ZERO, Vector3(0.0, 2.0, 0.0), iron_beam)
	_assert(wood_prop < wood.get_max_support() and wood_prop > wood.get_min_support(), "Wood vertical support decays properly")
	_assert(iron_prop > wood_prop * 5.0, "Wood-Iron Beam drastically exceeds Wood structural reach")
	_assert(BuildPiece.get_stability_color(true, 1.0).b > 0.8, "Grounded foundation reports Blue stability")
	_assert(BuildPiece.get_stability_color(false, 0.05).r > 0.6, "Critical support reports Dark Red stability")


func _test_sailing_wind_physics() -> void:
	var ship_fwd: Vector2 = Vector2(0.0, -1.0)
	var tailwind: float = ShipController.compute_wind_speed(ship_fwd, Vector2(0.0, -1.0), 3, 16.0, 4.0, 0.8)
	var headwind: float = ShipController.compute_wind_speed(ship_fwd, Vector2(0.0, 1.0), 3, 16.0, 4.0, 0.8)
	var paddle: float = ShipController.compute_wind_speed(ship_fwd, Vector2(0.0, 1.0), 1, 16.0, 4.0, 0.8)
	_assert(tailwind > 14.0, "Full Sail with tailwind reaches high speed (%.1f)" % tailwind)
	_assert(headwind < paddle, "Headwind dead-zone stalls full sail slower than paddling")
	_assert(is_equal_approx(paddle, 4.0), "Paddle mode (1 chevron) ignores headwind dead-zone")


func _test_save_manager_delta_persistence() -> void:
	var seed_val: int = SaveManager.start_new_world("TestWorld_Auto", "VALHALLA-99")
	SaveManager.record_harvestable_removed("0,0", "0,0_p1")
	SaveManager.mark_boss_defeated(&"eikthyr")
	SaveManager.mark_trophy_hung(&"eikthyr")
	var json_export: String = SaveManager.export_vweb_json({"hp": 77.0})
	SaveManager.start_new_world("Blank", "0")
	_assert(SaveManager.import_vweb_json(json_export), "Export/import .vweb JSON delta save succeeds")
	_assert(SaveManager.active_world_seed == seed_val, "Restored world seed matches")
	_assert(SaveManager.is_harvestable_removed("0,0", "0,0_p1"), "Removed harvestable delta persisted")
	_assert(SaveManager.is_trophy_hung(&"eikthyr"), "Hung boss trophy delta persisted")


func _test_webrtc_url_and_query_params() -> void:
	_assert(
		NetworkManager.normalize_signaling_url("https://testing-web-word.trycloudflare.com/") == "wss://testing-web-word.trycloudflare.com",
		"HTTPS Cloudflare Tunnel URL normalizes to wss:// without trailing slash"
	)
	_assert(
		NetworkManager.normalize_signaling_url("wss://kent-she-naturally-cardiac.trycloudflare.com") == "wss://kent-she-naturally-cardiac.trycloudflare.com",
		"WSS Cloudflare Tunnel URL preserved"
	)
	_assert(
		NetworkManager.normalize_signaling_url("http://localhost:8080/") == "ws://localhost:8080",
		"Local HTTP URL normalizes to ws://"
	)
	_assert(
		NetworkManager.normalize_signaling_url("kent-she-naturally-cardiac.trycloudflare.com") == "wss://kent-she-naturally-cardiac.trycloudflare.com",
		"Bare Cloudflare Tunnel domain defaults to wss://"
	)
	_assert(
		NetworkManager.normalize_signaling_url("https://theinkspots.github.io/valheim-web-open-world-rpg-godot/?ws=wss://kent-she-naturally-cardiac.trycloudflare.com&room=123123") == "wss://kent-she-naturally-cardiac.trycloudflare.com",
		"Full GitHub Pages invite link extracts ?ws= signaling URL"
	)
	_assert(
		NetworkManager.normalize_signaling_url("https://testing-web-word.trycloudflare.com/health") == "wss://testing-web-word.trycloudflare.com",
		"Trailing /health suffix stripped during normalization"
	)
	_assert(
		NetworkManager.signaling_url_to_health_url("https://testing-web-word.trycloudflare.com") == "https://testing-web-word.trycloudflare.com/health",
		"HTTPS signaling URL converts to /health probe URL"
	)
	_assert(
		NetworkManager.signaling_url_to_health_url("http://localhost:8080") == "http://localhost:8080/health",
		"Local HTTP signaling URL converts to /health probe URL"
	)

	var p1: Dictionary = WebPlatformBridge.parse_query_string("?ws=wss://kent-she-naturally-cardiac.trycloudflare.com")
	_assert(
		String(p1.get("ws", "")) == "wss://kent-she-naturally-cardiac.trycloudflare.com",
		"Query string parses raw ?ws=wss://... URL"
	)
	var p2: Dictionary = WebPlatformBridge.parse_query_string("?ws=https%3A%2F%2Ftesting-web-word.trycloudflare.com&room=ODIN-742&name=Freya")
	_assert(
		String(p2.get("ws", "")) == "https://testing-web-word.trycloudflare.com"
		and String(p2.get("room", "")) == "ODIN-742"
		and String(p2.get("name", "")) == "Freya",
		"Query string decodes URI-encoded ws, room, and name params"
	)

	var invite: String = WebPlatformBridge.build_shareable_invite_url("wss://kent-she-naturally-cardiac.trycloudflare.com", "ODIN-742")
	_assert(invite.contains("?ws=") and invite.contains("room=ODIN-742"), "Shareable invite link includes ?ws= and room=")

	NetworkManager.disconnect_session()
	NetworkManager.local_player_name = "Tester"
	NetworkManager.send_chat_message("Skol from Valheim!")
	_assert(NetworkManager.chat_history.size() == 1 and String(NetworkManager.chat_history[0]["text"]) == "Skol from Valheim!", "Local chat message recorded in chat_history")
	NetworkManager.call(&"_log_debug", "ROOM OPENED", "roomId=RM-TEST01 roomCode=MIDGARD")
	_assert(NetworkManager.debug_logs.size() >= 1 and NetworkManager.debug_logs[NetworkManager.debug_logs.size() - 1].contains("RM-TEST01"), "NetworkManager records debug_logs with roomId")
	_assert(NetworkManager.room_id == "", "NetworkManager exposes room_id field")

	# Verify hosted/joined/error signaling gate (prevent Tab 2 false hosting)
	var ready_events: Array[Dictionary] = []
	var fail_events: Array[String] = []
	var on_ready: Callable = func(is_h: bool, rcode: String, rid: String) -> void:
		ready_events.append({"is_host": is_h, "room_code": rcode, "room_id": rid})
	var on_fail: Callable = func(reason: String) -> void:
		fail_events.append(reason)
	NetworkManager.signaling_room_ready.connect(on_ready)
	NetworkManager.signaling_failed.connect(on_fail)

	NetworkManager.disconnect_session()
	NetworkManager.local_player_name = "HostViking"
	NetworkManager.call(&"_handle_signaling_message", {"type": "hosted", "room": "MIDGARD", "roomId": "RM-ABC123", "id": 1})
	_assert(
		NetworkManager.local_peer_id == 1
		and ready_events.size() == 1
		and bool(ready_events[0]["is_host"])
		and String(ready_events[0]["room_id"]) == "RM-ABC123",
		"Signaling 'hosted' sets local_peer_id=1 and emits signaling_room_ready(true, MIDGARD, RM-ABC123)"
	)

	NetworkManager.disconnect_session()
	NetworkManager.local_player_name = "JoinViking"
	NetworkManager.call(&"_handle_signaling_message", {"type": "joined", "room": "MIDGARD", "roomId": "RM-ABC123", "id": 2})
	_assert(
		NetworkManager.local_peer_id == 2
		and not NetworkManager.connected_peers.has(1)
		and NetworkManager.connected_peers.has(2)
		and not bool(NetworkManager.connected_peers[2]["is_host"])
		and ready_events.size() == 2
		and not bool(ready_events[1]["is_host"]),
		"Signaling 'joined' sets local_peer_id=2 without fake local host Peer #1"
	)

	NetworkManager.disconnect_session()
	NetworkManager.call(&"_handle_signaling_message", {"type": "error", "message": "Room 'MISSING' not found."})
	_assert(
		fail_events.size() == 1 and not NetworkManager.is_multiplayer_active,
		"Signaling 'error' emits signaling_failed and keeps multiplayer inactive"
	)

	NetworkManager.signaling_room_ready.disconnect(on_ready)
	NetworkManager.signaling_failed.disconnect(on_fail)
	NetworkManager.disconnect_session()


func _test_scene_instantiation() -> void:
	# 1. Main Menu loads cleanly
	var menu_ps: PackedScene = load("res://features/ui/main_menu.tscn")
	_assert(menu_ps != null, "main_menu.tscn loads")
	var menu_inst: Node = menu_ps.instantiate()
	add_child(menu_inst)
	await get_tree().process_frame
	_assert(menu_inst.is_inside_tree(), "MainMenu enters tree without errors")
	_assert(menu_inst._tunnel_url_input != null and menu_inst._tunnel_url_input.is_visible_in_tree(), "MainMenu shows WebRTC Tunnel URL input immediately")
	_assert(menu_inst._room_code_input != null and menu_inst._room_code_input.is_visible_in_tree(), "MainMenu shows Room Code input immediately")
	_assert(menu_inst._status_label != null and menu_inst._status_label.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART, "MainMenu status label wraps diagnostic messages")
	menu_inst.queue_free()

	# 2. Player F6 isolation test
	var player_ps: PackedScene = load("res://features/player/player.tscn")
	_assert(player_ps != null, "player.tscn loads")
	var player_inst: Node = player_ps.instantiate()
	add_child(player_inst)
	await get_tree().process_frame
	_assert(player_inst.is_inside_tree(), "Player passes F6 isolation test")
	player_inst.queue_free()

	# 3. Full MainGame world scene instantiation & chunk generation
	SaveManager.start_new_world("HeadlessSmoke", "ODIN-742")
	var game_ps: PackedScene = load("res://scenes/main_game.tscn")
	_assert(game_ps != null, "main_game.tscn loads")
	var game_inst: Node = game_ps.instantiate()
	add_child(game_inst)
	await get_tree().process_frame
	await get_tree().physics_frame
	_assert(game_inst.world_streamer != null and game_inst.world_streamer.active_chunks.size() >= 9, "MainGame streams procedural ZDO chunks (%d chunks)" % game_inst.world_streamer.active_chunks.size())
	_assert(game_inst.player != null and game_inst.hud != null, "MainGame initializes Player and HUD")
	_assert(game_inst.hud._compass_bar is HudCompassBar, "GameHUD builds HudCompassBar")
	_assert(game_inst.hud._minimap is HudCircularMinimap, "GameHUD builds HudCircularMinimap")
	_assert(game_inst.player.inventory_component.get_item_count(&"stone_axe") == 1, "Starter kit equips Stone Axe")

	# 4. Boss spawn & Ship instantiation smoke test
	var boss: BossController = game_inst.enemy_spawner.spawn_forsaken_boss(&"eikthyr", Vector3(12.0, 8.0, 12.0))
	_assert(boss != null and is_equal_approx(boss.health.max_hp, 500.0), "Eikthyr Forsaken Boss spawns cleanly (500 HP)")
	var ship: ShipController = ShipController.new()
	ship.configure_vessel(&"longship")
	game_inst.add_child(ship)
	await get_tree().physics_frame
	_assert(ship.cargo_slots == 18, "Longship spawns cleanly with 18 cargo slots")

	# 5. RemoteVikingAvatar, Online Players Board & Chatroom smoke test
	NetworkManager.connected_peers[2] = {"id": 2, "name": "Freya", "zone": Vector2i(0, 0), "pvp": true, "is_host": false}
	game_inst.call(&"_on_remote_player_state", 2, {"x": 3.0, "y": 7.0, "z": 3.0, "yaw": 1.2, "anim": "run", "pvp": true})
	_assert(game_inst._remote_avatars.has(2) and game_inst._remote_avatars[2] is RemoteVikingAvatar, "RemoteVikingAvatar spawns on remote state")
	var av: RemoteVikingAvatar = game_inst._remote_avatars[2] as RemoteVikingAvatar
	av.update_profile("Freya", false, true)
	_assert(av.pvp_enabled and av.player_name == "Freya", "RemoteVikingAvatar updates profile & PvP state")
	_assert(av.is_in_group(&"players"), "RemoteVikingAvatar joins 'players' group so Host bots target remote players")
	NetworkManager.connected_peers.erase(2)
	game_inst.call(&"_on_peer_list_changed", NetworkManager.connected_peers)
	_assert(not game_inst._remote_avatars.has(2), "Disconnected RemoteVikingAvatar cleaned up on peer_list_changed")

	# 6. DamageData packing, WorldClock alignment & World Object delta sync tests
	var orig_dmg: DamageData = DamageData.create(42.5, DamageData.DamageType.SLASH | DamageData.DamageType.FIRE, 28.0, 5.5, Vector3(0.0, 0.0, -1.0), true)
	orig_dmg.is_chop = true
	orig_dmg.tool_tier = 2
	orig_dmg.source_name = &"bronze_axe"
	var unpacked_dmg: DamageData = NetworkManager.unpack_damage_data(NetworkManager.pack_damage_data(orig_dmg))
	_assert(
		is_equal_approx(unpacked_dmg.amount, 42.5)
		and unpacked_dmg.damage_type == orig_dmg.damage_type
		and is_equal_approx(unpacked_dmg.stagger_damage, 28.0)
		and unpacked_dmg.is_chop
		and unpacked_dmg.tool_tier == 2
		and unpacked_dmg.source_name == &"bronze_axe",
		"DamageData pack/unpack round-trips accurately"
	)

	WorldClock.reset_clock(1234, 4, 0.72)
	WorldClock.set_weather(WorldClock.WeatherState.THUNDERSTORM)
	var saved_clock: Dictionary = WorldClock.serialize()
	WorldClock.reset_clock(9999, 1, 0.1)
	WorldClock.deserialize(saved_clock)
	_assert(
		WorldClock.day_number == 4
		and is_equal_approx(WorldClock.time_of_day, 0.72)
		and WorldClock.current_weather == WorldClock.WeatherState.THUNDERSTORM,
		"WorldClock serialize/deserialize aligns day, time, and weather"
	)

	# Building place / campfire toggle / remove deltas (clear weather so rain doesn't immediately extinguish)
	WorldClock.set_weather(WorldClock.WeatherState.CLEAR)
	NetworkManager.remote_world_delta_received.emit(&"place_building", {
		"uid": "sync_fire_1",
		"piece_id": "campfire",
		"pos": [4.0, 8.0, 4.0],
		"rot_y": 0.5,
	})
	await get_tree().process_frame
	var placed_fire: BuildPiece = null
	for bp: BuildPiece in game_inst.build_system._placed_pieces:
		if is_instance_valid(bp) and bp.uid == "sync_fire_1":
			placed_fire = bp
			break
	_assert(placed_fire != null and placed_fire.fire_lit, "place_building delta spawns synced Campfire")
	NetworkManager.remote_world_delta_received.emit(&"set_fire_lit", {"uid": "sync_fire_1", "lit": false})
	_assert(placed_fire != null and not placed_fire.fire_lit, "set_fire_lit delta extinguishes Campfire across peers")
	NetworkManager.remote_world_delta_received.emit(&"remove_building", {"uid": "sync_fire_1"})
	await get_tree().process_frame
	_assert(not is_instance_valid(placed_fire), "remove_building delta removes synced BuildPiece")

	# Harvestable damage & remove deltas
	var target_chunk: TerrainChunk = null
	var target_node: HarvestableNode = null
	for c: TerrainChunk in game_inst.world_streamer.active_chunks.values():
		if not c._harvestables.is_empty():
			target_chunk = c
			var first_key: String = String(c._harvestables.keys()[0])
			target_node = c._harvestables[first_key]
			break
	if target_chunk != null and target_node != null:
		var h_uid: String = target_node.uid
		var prev_hp: float = target_node.hp
		NetworkManager.remote_world_delta_received.emit(&"damage_harvestable", {"chunk": target_chunk.chunk_key, "uid": h_uid, "hp": prev_hp - 10.0})
		_assert(is_equal_approx(target_node.hp, prev_hp - 10.0), "damage_harvestable delta reduces node HP cleanly")
		NetworkManager.remote_world_delta_received.emit(&"remove_harvestable", {"chunk": target_chunk.chunk_key, "uid": h_uid})
		await get_tree().process_frame
		_assert(SaveManager.is_harvestable_removed(target_chunk.chunk_key, h_uid), "remove_harvestable delta records & removes node")

	# Sacrificial Stones trophy hang delta
	NetworkManager.remote_world_delta_received.emit(&"hang_trophy", {"boss_id": "eikthyr"})
	var trophy_vis: MeshInstance3D = game_inst.sacrificial_stones._hook_visuals.get(&"eikthyr", null)
	_assert(SaveManager.is_trophy_hung(&"eikthyr") and trophy_vis != null and trophy_vis.visible, "hang_trophy delta reveals boss trophy on Sacrificial Stones")

	# Ground loot spawn & remove deltas (no duplication)
	NetworkManager.remote_world_delta_received.emit(&"spawn_loot", {"uid": "sync_loot_1", "item_id": "wood", "amount": 5, "pos": [2.0, 8.0, 2.0]})
	NetworkManager.remote_world_delta_received.emit(&"spawn_loot", {"uid": "sync_loot_1", "item_id": "wood", "amount": 5, "pos": [2.0, 8.0, 2.0]})
	await get_tree().process_frame
	_assert(game_inst._active_loot.has("sync_loot_1") and game_inst._active_loot.size() == 1, "spawn_loot delta creates deduplicated ground loot")
	NetworkManager.remote_world_delta_received.emit(&"remove_loot", {"uid": "sync_loot_1"})
	await get_tree().process_frame
	_assert(not game_inst._active_loot.has("sync_loot_1"), "remove_loot delta despawns claimed loot")

	# Authoritative enemy damage sanity check
	var auth_enemy: EnemyBase = EnemyBase.new()
	auth_enemy.configure_archetype(&"greyling", 0)
	game_inst.add_child(auth_enemy)
	var auth_hp_before: float = auth_enemy.health.hp
	auth_enemy.receive_damage(DamageData.create(10.0, DamageData.DamageType.SLASH, 5.0, 0.0))
	_assert(auth_enemy.health.hp < auth_hp_before, "Authority enemy reduces HP on receive_damage")
	auth_enemy.queue_free()

	# Client puppet enemy snapshot sync test (using WebRTCMultiplayerPeer client mode -> is_world_authority() == false)
	var dummy_client: WebRTCMultiplayerPeer = WebRTCMultiplayerPeer.new()
	dummy_client.create_client(2)
	multiplayer.multiplayer_peer = dummy_client
	NetworkManager.is_multiplayer_active = true
	_assert(not NetworkManager.is_world_authority(), "Client peer reports is_world_authority() == false")
	game_inst.enemy_spawner.clear_all_enemies()
	await get_tree().process_frame

	game_inst.enemy_spawner.apply_enemy_snapshot([
		{"id": 101, "arch": "greydwarf", "stars": 1, "boss": false, "x": 14.0, "y": 8.0, "z": 16.0, "yaw": 0.8, "hp": 80.0, "mhp": 100.0, "st": 2, "stg": false},
		{"id": 102, "arch": "eikthyr", "stars": 0, "boss": true, "x": 20.0, "y": 9.0, "z": 22.0, "yaw": -0.4, "hp": 420.0, "mhp": 500.0, "st": 2, "stg": false},
	])
	var puppet_gd: EnemyBase = game_inst.enemy_spawner.get_enemy_by_id(101)
	var puppet_boss: EnemyBase = game_inst.enemy_spawner.get_enemy_by_id(102)
	_assert(
		puppet_gd != null and puppet_gd.is_network_puppet and puppet_gd.star_level == 1 and is_equal_approx(puppet_gd.health.hp, 80.0),
		"Enemy snapshot spawns synced starred EnemyBase puppet"
	)
	_assert(
		puppet_boss != null and puppet_boss is BossController and puppet_boss.is_network_puppet and is_equal_approx(puppet_boss.health.hp, 420.0),
		"Enemy snapshot spawns synced Forsaken Boss puppet"
	)

	# Puppet receive_damage must NOT mutate local HP (defers to Host)
	if puppet_gd != null:
		puppet_gd.receive_damage(DamageData.create(30.0, DamageData.DamageType.SLASH, 10.0, 0.0))
		_assert(is_equal_approx(puppet_gd.health.hp, 80.0), "Client puppet defers damage to Host without local HP mutation")

	# Updating snapshot updates puppet target & HP; omitting enemy despawns stale puppet
	game_inst.enemy_spawner.apply_enemy_snapshot([
		{"id": 101, "arch": "greydwarf", "stars": 1, "boss": false, "x": 15.5, "y": 8.0, "z": 16.5, "yaw": 1.1, "hp": 55.0, "mhp": 100.0, "st": 2, "stg": true},
	])
	await get_tree().process_frame
	_assert(
		puppet_gd != null and is_equal_approx(puppet_gd.health.hp, 55.0) and puppet_gd._net_target_pos.is_equal_approx(Vector3(15.5, 8.0, 16.5)),
		"Enemy snapshot updates puppet HP and target position"
	)
	_assert(game_inst.enemy_spawner.get_enemy_by_id(102) == null, "Enemy snapshot despawns stale puppet omitted by Host")

	NetworkManager.disconnect_session()

	_assert(game_inst.social_panel != null, "MainGame instantiates MultiplayerSocialPanel")
	_assert(game_inst.social_panel._corner_chat_panel != null and game_inst.social_panel._corner_chat_panel.visible, "Persistent lower-right corner chat panel is always visible")
	game_inst.social_panel.open_panel(false)
	NetworkManager.send_chat_message("See you at the Sacrificial Stones!")
	await get_tree().process_frame
	_assert(game_inst.social_panel.is_open() and game_inst.social_panel._chat_vbox.get_child_count() >= 1, "Chatroom renders sent messages in lower-right chatbox")
	game_inst.social_panel.close_panel()
	_assert(not game_inst.social_panel.is_open(), "MultiplayerSocialPanel closes cleanly")
	_assert(game_inst.social_panel._corner_chat_panel.visible, "Lower-right chat panel stays visible after closing modal")

	game_inst.queue_free()
	await get_tree().process_frame
