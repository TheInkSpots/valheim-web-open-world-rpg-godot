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
	await _test_v2_features_and_gm_map()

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

	# 7. Real Jolt 3D physics tests for melee attack, tree chopping (unarmed vs axe), workbench, chest, bed sleep, atomic craft & stealth
	var p: PlayerController = game_inst.player
	p.yaw = 0.0
	p.pitch = 0.0
	p.camera_pivot.rotation = Vector3.ZERO
	p.visual_root.rotation = Vector3.ZERO
	p.survival_stats.stamina = p.survival_stats.max_stamina
	await get_tree().physics_frame

	# Bot melee attack with camera pulled back 4.6m on SpringArm3D
	var hit_bot: EnemyBase = EnemyBase.new()
	hit_bot.configure_archetype(&"greyling", 0)
	game_inst.add_child(hit_bot)
	hit_bot.global_position = p.global_position + Vector3(0.0, 0.0, -1.8)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var bot_hp_start: float = hit_bot.health.hp
	p.inventory_component.select_hotbar_slot(0) # Stone Axe
	p.combat_component.set(&"_attack_cooldown", 0.0)
	p.combat_component.begin_primary_action(p.camera.global_position, -p.camera.global_transform.basis.z)
	_assert(hit_bot.health.hp < bot_hp_start, "Player melee attack hits Greyling in front despite 4.6m camera spring arm (%.1f -> %.1f)" % [bot_hp_start, hit_bot.health.hp])
	hit_bot.queue_free()
	await get_tree().physics_frame

	# Tree chopping: unarmed succeeds slowly, Stone Axe is much faster
	var tree_node: HarvestableNode = HarvestableNode.new()
	tree_node.setup("test_beech", "0,0", HarvestableNode.NodeKind.TREE, "Beech Tree", &"wood", 10, 55.0, Color(0.24, 0.52, 0.20), 0)
	game_inst.add_child(tree_node)
	tree_node.global_position = p.global_position + Vector3(0.0, 0.0, -1.8)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var club_dmg: DamageData = DamageData.create(10.0, DamageData.DamageType.BLUNT, 5.0, 0.0, Vector3.FORWARD, true)
	var axe_dmg: DamageData = DamageData.create(16.0, DamageData.DamageType.SLASH, 5.0, 0.0, Vector3.FORWARD, true)
	axe_dmg.is_chop = true
	var dealt_unarmed: float = tree_node.take_damage(club_dmg)
	var dealt_axe: float = tree_node.take_damage(axe_dmg)
	_assert(dealt_unarmed > 0.0 and dealt_axe > dealt_unarmed * 2.0, "Tier-0 tree choppable without axe (%.1f) and much faster with axe (%.1f)" % [dealt_unarmed, dealt_axe])
	# Also verify live combat sweep hits tree in front of player
	var hp_before_swing: float = tree_node.hp
	p.survival_stats.stamina = p.survival_stats.max_stamina
	p.combat_component.set(&"_attack_cooldown", 0.0)
	p.combat_component.begin_primary_action(p.camera.global_position, -p.camera.global_transform.basis.z)
	_assert(tree_node.hp < hp_before_swing, "Live player swing chops Beech Tree in front of Viking")
	tree_node.queue_free()

	# Workbench [E] interaction enforces roof check, scans unique upgrades within 5m
	var wb_data: BuildPieceData = ItemDatabase.get_build_piece(&"workbench")
	var wb: BuildPiece = game_inst.build_system.spawn_piece("test_wb", wb_data, p.global_position + Vector3(2.0, 0.0, 0.0), 0.0)
	await get_tree().physics_frame
	_assert(not bool(wb.can_interact(p)["ok"]), "Unroofed Workbench is blocked from opening")
	var wb_roof: StaticBody3D = StaticBody3D.new()
	wb_roof.collision_layer = 2
	var wb_rc: CollisionShape3D = CollisionShape3D.new()
	var wb_rb: BoxShape3D = BoxShape3D.new()
	wb_rb.size = Vector3(8.0, 0.4, 8.0)
	wb_rc.shape = wb_rb
	wb_roof.add_child(wb_rc)
	game_inst.add_child(wb_roof)
	wb_roof.global_position = wb.global_position + Vector3(0.0, 3.2, 0.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_assert(bool(wb.can_interact(p)["ok"]), "Roofed Workbench passes 5-ray shelter check")
	wb.interact(p)
	_assert(game_inst.inventory_screen.visible and game_inst.inventory_screen._station_filter == &"workbench", "Interacting with roofed Workbench opens station crafting UI")
	_assert(game_inst.inventory_screen._active_station_level == 1, "Base Workbench reports Lv. 1")
	var cb_data: BuildPieceData = ItemDatabase.get_build_piece(&"chopping_block")
	var cb1: BuildPiece = game_inst.build_system.spawn_piece("test_cb1", cb_data, wb.global_position + Vector3(1.5, 0.0, 0.0), 0.0)
	var cb2: BuildPiece = game_inst.build_system.spawn_piece("test_cb2", cb_data, wb.global_position + Vector3(-1.5, 0.0, 0.0), 0.0)
	_assert(wb.get_effective_station_level() == 2, "Duplicate Chopping Blocks only grant +1 unique station level (Lv. 2)")
	cb1.queue_free()
	cb2.queue_free()
	wb_roof.queue_free()
	game_inst.inventory_screen.close_screen()

	# Storage Chest deposit/withdraw + update_chest delta
	var chest_data: BuildPieceData = ItemDatabase.get_build_piece(&"wood_chest")
	var chest: BuildPiece = game_inst.build_system.spawn_piece("test_chest", chest_data, p.global_position + Vector3(4.0, 0.0, 0.0), 0.0)
	var moved_in: int = chest.deposit_to_chest(&"wood", 8)
	_assert(moved_in == 8 and chest.chest_items.size() == 1, "Wooden Chest deposits wood stack cleanly")
	var taken_out: Dictionary = chest.withdraw_from_chest(0)
	_assert(int(taken_out.get("amount", 0)) == 8 and chest.chest_items.is_empty(), "Wooden Chest withdraws wood stack cleanly")
	NetworkManager.remote_world_delta_received.emit(&"update_chest", {"uid": "test_chest", "items": [{"id": "stone", "amount": 3}]})
	_assert(chest.chest_items.size() == 1 and int(chest.chest_items[0]["amount"]) == 3, "update_chest delta syncs chest inventory across peers")

	# Bed sleep skips night to dawn
	var bed_data: BuildPieceData = ItemDatabase.get_build_piece(&"bed")
	var bed: BuildPiece = game_inst.build_system.spawn_piece("test_bed", bed_data, p.global_position + Vector3(6.0, 0.0, 0.0), 0.0)
	WorldClock.reset_clock(1234, 2, 0.85)
	var day_before: int = WorldClock.day_number
	bed.interact(p)
	_assert(WorldClock.day_number == day_before + 1 and not WorldClock.is_night(), "Bed sleep skips night to morning")

	# Atomic crafting refuses when bag is completely full with unrelated items
	var full_inv: InventoryComponent = InventoryComponent.new()
	game_inst.add_child(full_inv)
	for i: int in range(InventoryComponent.TOTAL_SLOTS):
		full_inv.slots[i] = {"id": &"stone_axe", "amount": 1}
	var club_rec: RecipeData = ItemDatabase.recipes[2] # rec_club: wood -> club
	_assert(not full_inv.can_fit_after_craft(club_rec), "Atomic crafting blocks craft when bag has no room")
	full_inv.queue_free()

	# Stealth backstab & reduced detection
	var stealth_bot: EnemyBase = EnemyBase.new()
	stealth_bot.configure_archetype(&"greydwarf", 0)
	game_inst.add_child(stealth_bot)
	stealth_bot.global_position = p.global_position + Vector3(0.0, 0.0, -1.8)
	stealth_bot.state = EnemyBase.AIState.PATROL
	await get_tree().physics_frame
	await get_tree().physics_frame
	var s_hp_before: float = stealth_bot.health.hp
	p.is_sneaking = true
	p.survival_stats.stamina = p.survival_stats.max_stamina
	p.combat_component.set(&"_attack_cooldown", 0.0)
	p.combat_component.begin_primary_action(p.camera.global_position, -p.camera.global_transform.basis.z)
	var stealth_dealt: float = s_hp_before - stealth_bot.health.hp
	_assert(stealth_dealt >= 30.0, "Sneak backstab deals 2.5x critical damage (%.1f)" % stealth_dealt)
	p.is_sneaking = false
	stealth_bot.queue_free()

	# Encumbrance check (base 300)
	p.inventory_component.add_item(&"silver", 30) # 30 * 12 = 360 > 300
	_assert(p.inventory_component.is_encumbered(0.0), "InventoryComponent flags player encumbered past 300 weight")
	p.inventory_component.remove_item(&"silver", 30)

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


func _test_v2_features_and_gm_map() -> void:
	# 1. GameConfig loaded cleanly
	_assert(GameConfig.reload_config() and GameConfig.base_health > 0.0 and GameConfig.max_active_bots > 0, "GameConfig reloads data/game_config.json")

	# 2. GMConsole.run_smoke_tests() validates recipes, repair stations, tasks & all 5 processors
	var smoke_errs: Array[String] = GMConsole.run_smoke_tests()
	_assert(smoke_errs.is_empty(), "GMConsole.run_smoke_tests() passes with 0 errors (%s)" % ("" if smoke_errs.is_empty() else ", ".join(smoke_errs)))
	_assert(ProgressionTasks.validate_tasks().is_empty(), "ProgressionTasks graph has zero cycles or missing prereqs")

	# 3. TaskTracker caps active cards at <= 3 (1 primary + max 2 hints) and completes on event
	var tracker: TaskTracker = TaskTracker.new()
	add_child(tracker)
	await get_tree().process_frame
	tracker.reset_tasks()
	_assert(tracker.get_active_tasks().size() <= 3, "TaskTracker displays at most 3 active cards")
	EventBus.task_event_triggered.emit(&"station_opened", &"workbench", 1)
	_assert(tracker._completed.has("t_use_workbench"), "TaskTracker completes t_use_workbench on station_opened event")
	tracker.queue_free()

	# 4. Inventory v2: Emoji icons, 8 equip slots, durability wear, Free Repair (wrong station ignored), Upgrade ★1->★2, swap/merge/split/sort
	var inv: InventoryComponent = InventoryComponent.new()
	add_child(inv)
	await get_tree().process_frame
	_assert(ItemDatabase.get_item(&"stone_axe").emoji_icon != "" and ItemDatabase.get_item(&"bronze").emoji_icon != "", "ItemDatabase assigns Emoji icons")
	inv.add_item(&"stone_axe", 1)
	inv.add_item(&"wood", 10)
	inv.add_item(&"wood", 5)
	inv.slots[0] = {"id": &"wood", "amount": 10, "durability": 0.0, "quality": 1}
	inv.slots[1] = {"id": &"wood", "amount": 5, "durability": 0.0, "quality": 1}
	inv.slots[2] = null
	inv.swap_or_merge_slots(1, 0)
	_assert(int(inv.slots[0]["amount"]) == 15 and inv.slots[1] == null, "InventoryComponent merges identical stacks on drag-drop")
	_assert(inv.split_slot(0) and int(inv.slots[0]["amount"]) == 8 and int(inv.slots[1]["amount"]) == 7, "InventoryComponent splits stack cleanly")
	inv.slots[10] = {"id": &"stone", "amount": 4, "durability": 0.0, "quality": 1}
	inv.slots[11] = {"id": &"raspberry", "amount": 3, "durability": 0.0, "quality": 1}
	inv.sort_bag()
	_assert(inv.slots[8] != null and inv.slots[9] != null, "InventoryComponent sorts bag slots 8..31 keeping hotbar untouched")

	# Durability wear & station-specific Free Repair + Upgrade
	var axe_idx: int = inv.find_slot_index_for_item(&"stone_axe")
	if axe_idx < 0:
		inv.add_item(&"stone_axe", 1)
		axe_idx = inv.find_slot_index_for_item(&"stone_axe")
	var max_d: float = inv.get_slot_max_durability(inv.slots[axe_idx])
	inv.slots[axe_idx]["durability"] = max_d * 0.25
	_assert(inv.find_repairable_slot_indices(&"forge", 2).is_empty(), "Forge does not list Workbench-tier Stone Axe for repair")
	var wb_rep: Array[int] = inv.find_repairable_slot_indices(&"workbench", 1)
	_assert(wb_rep.size() == 1 and inv.repair_slot_index(wb_rep[0]) and is_equal_approx(float(inv.slots[axe_idx]["durability"]), max_d), "Free Repair restores damaged Stone Axe at Workbench")
	inv.add_item(&"wood", 10)
	_assert(inv.upgrade_gear_slot(axe_idx, &"workbench", 2) and int(inv.slots[axe_idx]["quality"]) == 2, "Upgrading Stone Axe raises quality from ★1 to ★2")
	inv.add_item(&"wishbone", 1)
	var wb_bag: int = inv.find_slot_index_for_item(&"wishbone")
	_assert(inv.equip_slot_from_bag(wb_bag, &"ACCESSORY") and inv.equipped_accessory == &"wishbone", "Accessory equip slot equips Wishbone")
	inv.queue_free()

	# 5. Cauldron fire check
	var caul_data: BuildPieceData = ItemDatabase.get_build_piece(&"cauldron")
	var caul: BuildPiece = BuildPiece.new()
	caul.setup("test_caul", caul_data)
	add_child(caul)
	caul.global_position = Vector3(50.0, 2.0, 50.0)
	await get_tree().physics_frame
	_assert(not bool(caul.can_interact(null)["ok"]), "Cauldron blocks interaction without a lit fire below")
	var fire: BuildPiece = BuildPiece.new()
	fire.setup("test_c_fire", ItemDatabase.get_build_piece(&"campfire"))
	add_child(fire)
	fire.global_position = Vector3(50.0, 1.1, 50.0)
	await get_tree().physics_frame
	_assert(bool(caul.can_interact(null)["ok"]), "Cauldron opens when a lit Campfire is directly underneath")
	caul.queue_free()
	fire.queue_free()

	# 6. Dedicated Processing Stations (Kiln, Smelter fuel pause, Blast Furnace reject, Spinning Wheel, Windmill wind scaling)
	var kiln: ProcessingStation = ProcessingStation.new()
	kiln.setup("t_kiln", ItemDatabase.get_build_piece(&"charcoal_kiln"))
	add_child(kiln)
	kiln.last_world_time = 0.0
	_assert(bool(kiln.try_feed_item(&"wood")["ok"]), "Charcoal Kiln accepts Wood")
	kiln.simulate_to_time(16.0, 1.0)
	_assert(kiln.output_buffer.size() == 1 and kiln.output_buffer[0] == &"coal", "Charcoal Kiln produces Coal after 15s catch-up")
	kiln.queue_free()

	var smelter: ProcessingStation = ProcessingStation.new()
	smelter.setup("t_smelter", ItemDatabase.get_build_piece(&"smelter"))
	add_child(smelter)
	smelter.last_world_time = 0.0
	smelter.fuel = 1 # insufficient (needs 2)
	smelter.try_feed_item(&"copper_ore")
	smelter.simulate_to_time(60.0, 1.0)
	_assert(smelter.output_buffer.is_empty(), "Smelter pauses when Coal < 2")
	smelter.fuel = 2
	smelter.simulate_to_time(95.0, 1.0)
	_assert(smelter.output_buffer.size() == 1 and smelter.output_buffer[0] == &"copper" and smelter.fuel == 0, "Smelter consumes 2 Coal and outputs Copper bar")
	smelter.queue_free()

	var bf: ProcessingStation = ProcessingStation.new()
	bf.setup("t_bf", ItemDatabase.get_build_piece(&"blast_furnace"))
	add_child(bf)
	bf.last_world_time = 0.0
	_assert(not bool(bf.try_feed_item(&"copper_ore")["ok"]), "Blast Furnace rejects low-tier Copper Ore")
	_assert(bool(bf.try_feed_item(&"black_metal_scrap")["ok"]), "Blast Furnace accepts Black Metal Scrap")
	bf.fuel = 2
	bf.simulate_to_time(31.0, 1.0)
	_assert(bf.output_buffer.size() == 1 and bf.output_buffer[0] == &"black_metal", "Blast Furnace outputs Black Metal bar")
	bf.queue_free()

	var spin: ProcessingStation = ProcessingStation.new()
	spin.setup("t_spin", ItemDatabase.get_build_piece(&"spinning_wheel"))
	add_child(spin)
	spin.last_world_time = 0.0
	spin.try_feed_item(&"flax")
	spin.simulate_to_time(31.0, 1.0)
	_assert(spin.output_buffer.size() == 1 and spin.output_buffer[0] == &"linen_thread", "Spinning Wheel converts Flax to Linen Thread")
	spin.queue_free()

	var mill: ProcessingStation = ProcessingStation.new()
	mill.setup("t_mill", ItemDatabase.get_build_piece(&"windmill"))
	add_child(mill)
	mill.last_world_time = 0.0
	mill.try_feed_item(&"barley")
	mill.simulate_to_time(12.0, 0.0) # calm -> 60s cycle
	_assert(mill.output_buffer.is_empty(), "Windmill runs slowly in calm wind (0%)")
	mill.simulate_to_time(24.0, 1.0) # max wind -> 10s cycle
	_assert(mill.output_buffer.size() == 1 and mill.output_buffer[0] == &"barley_flour", "Windmill scales fast at 100% wind and outputs Barley Flour")
	mill.queue_free()

	# 7. GM Test Map load + InventoryScreen 1280x720 bounds + compact 4-line chatbox check
	var gm_ps: PackedScene = load("res://scenes/debug/gm_test_map.tscn")
	_assert(gm_ps != null, "gm_test_map.tscn loads")
	var gm_inst: Node = gm_ps.instantiate()
	add_child(gm_inst)
	await get_tree().process_frame
	await get_tree().physics_frame
	_assert(gm_inst.is_inside_tree() and gm_inst.gm_console != null, "GM Test Map enters tree with GMConsole bound")
	gm_inst.inventory_screen.open_screen()
	await get_tree().process_frame
	var panel_rect: Rect2 = gm_inst.inventory_screen._panel.get_rect()
	_assert(panel_rect.size.x <= 1280.0 and panel_rect.size.y <= 720.0, "InventoryScreen fits inside 1280x720 (%.0fx%.0f)" % [panel_rect.size.x, panel_rect.size.y])
	var chat_rect: Rect2 = gm_inst.social_panel._corner_chat_panel.get_rect()
	_assert(chat_rect.size.y <= 130.0, "Passive lower-right chatbox stays compact (height %.0fpx)" % chat_rect.size.y)
	gm_inst.inventory_screen.close_screen()
	gm_inst.queue_free()
	await get_tree().process_frame
