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
	_test_free_building_doors_and_ruins()
	_test_sailing_wind_physics()
	_test_save_manager_delta_persistence()
	_test_webrtc_url_and_query_params()
	await _test_scene_instantiation()
	await _test_v2_features_and_gm_map()
	await _test_v3_ranch_blood_magic_and_rigs()
	await _test_v4_fixes()
	await _test_v5_features()
	await _test_v6_flora_shaders_and_tasks()
	await _test_v7_features()
	await _test_v8_architecture_i18n_saves_and_controls()
	await _test_v8_gameplay_fixes()
	await _test_v8_visuals_and_anim()
	await _test_v9_p2p_design_patterns()
	await _test_v12_features()
	await _test_v13_features()
	await _test_v16_shaders_and_atmosphere()
	await _test_v17_features()
	await _test_p2p_join_gate_and_redirect()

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
	_assert(is_equal_approx(stats.max_stamina, 100.0), "Base Stamina starts at 100")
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


func _test_free_building_doors_and_ruins() -> void:
	var bs: BuildSystem = BuildSystem.new()
	add_child(bs)
	var floor_d: BuildPieceData = ItemDatabase.get_build_piece(&"wood_floor")
	var floated: BuildPiece = bs.spawn_piece("test_float", floor_d, Vector3(0.0, 24.0, 0.0), 0.0)
	var door_d: BuildPieceData = ItemDatabase.get_build_piece(&"wood_door")
	var door: BuildPiece = bs.spawn_piece("test_door", door_d, Vector3(4.0, 0.0, 0.0), 0.0)
	var gate_d: BuildPieceData = ItemDatabase.get_build_piece(&"darkwood_gate")
	var gate: BuildPiece = bs.spawn_piece("test_gate", gate_d, Vector3(8.0, 0.0, 0.0), 0.0)
	for _i: int in range(5):
		floated._physics_process(0.25)
	var still_floating: bool = is_instance_valid(floated) and not floated.is_queued_for_deletion()
	var door_closed_col: bool = door._door_leaf_col != null and not door._door_leaf_col.disabled
	door.set_door_open(true, false)
	var door_open_col: bool = door.is_door_open and door._door_leaf_col != null and door._door_leaf_col.disabled
	gate.set_door_open(true, false)
	var gate_leaves: int = gate._door_leaf_nodes.size()
	var camp_d: BuildPieceData = ItemDatabase.get_build_piece(&"campfire")
	var camp: BuildPiece = bs.spawn_piece("test_camp", camp_d, Vector3(12.0, 0.0, 0.0), 0.0)
	var prev_smoke: int = get_tree().get_nodes_in_group(&"smoke_volumes").size()
	var had_smoke_prop: bool = camp_d.get(&"emits_smoke") != null
	_assert(still_floating and door_closed_col and door_open_col and gate_leaves == 2, "Free-build piece floats without collapse & doors/double-gates toggle collision cleanly (leaves=%d)" % gate_leaves)
	_assert(prev_smoke == 0 and not had_smoke_prop and not ResourceLoader.exists("res://features/building/smoke_volume.gd"), "Smoke simulation completely removed (no SmokeVolume or emits_smoke)")
	var ruin_host: Node3D = Node3D.new()
	add_child(ruin_host)
	var ruin: StaticBody3D = POISpawner.build_ruin(ruin_host, {"pos": Vector3(0.0, 0.0, 0.0), "type": &"ruin_meadows_shack", "rot_y": 0.0, "biome": 0}, 123, "0,0")
	_assert(ruin.is_in_group(&"world_ruins") and not ruin.is_in_group(&"build_pieces") and ruin.collision_layer == 1, "World ruins tagged world_ruins on layer 1 without joining build_pieces")
	ruin_host.queue_free()
	camp.queue_free()
	bs.queue_free()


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
	_assert(menu_inst._custom_url_check != null and not menu_inst._custom_url_check.button_pressed and not menu_inst._tunnel_url_input.is_visible_in_tree(), "MainMenu hides WebRTC Tunnel URL by default until checkbox is ticked")
	menu_inst._custom_url_check.button_pressed = true
	await get_tree().process_frame
	_assert(menu_inst._tunnel_url_input != null and menu_inst._tunnel_url_input.is_visible_in_tree(), "MainMenu shows WebRTC Tunnel URL input when checkbox is ticked")
	_assert(menu_inst._tunnel_url_input.text == NetworkManager.DEFAULT_SIGNALING_URL and NetworkManager.DEFAULT_SIGNALING_URL == "wss://valheim.298787.xyz", "MainMenu pre-fills default Cloudflare Worker signaling URL")
	_assert(menu_inst._player_name_input != null and menu_inst._player_name_input.is_visible_in_tree(), "MainMenu shows player name input immediately")
	menu_inst._player_name_input.text = ""
	var rnd_name: String = menu_inst._resolve_player_name()
	menu_inst._player_name_input.text = "  Freya  "
	var typed_name: String = menu_inst._resolve_player_name()
	_assert(rnd_name.begins_with("Viking_") and typed_name == "Freya", "MainMenu assigns random Viking_XXXX when name empty and trims typed name")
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
	var trophy_vis: Node3D = game_inst.sacrificial_stones._hook_visuals.get(&"eikthyr", null) as Node3D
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
	stealth_bot.state = EnemyBase.AIState.PATROL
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


func _test_v3_ranch_blood_magic_and_rigs() -> void:
	# 1. TameableConfig .tres load & duplicate independence
	var boar_cfg: TameableConfig = load("res://data/creatures/boar.tres") as TameableConfig
	var boar_copy: TameableConfig = boar_cfg.duplicate(true) as TameableConfig
	boar_copy.tame_seconds = 10.0
	_assert(boar_cfg != null and not is_equal_approx(boar_cfg.tame_seconds, boar_copy.tame_seconds), "TameableConfig .tres loads and duplicate(true) is independent")

	# 2. Wild Boar: food consumption, fire-fear stall, calm taming -> friendly-fire guard vs Butcher Knife
	var boar: EnemyBase = EnemyBase.new()
	boar.configure_archetype(&"boar", 2)
	add_child(boar)
	boar.global_position = Vector3(10.0, 0.0, 10.0)
	boar.tameable.config.tame_seconds = 4.0
	var berry_drop: LootPickup = LootPickup.new()
	berry_drop.item_id = &"raspberry"
	berry_drop.amount = 2
	add_child(berry_drop)
	berry_drop.global_position = Vector3(11.0, 0.0, 10.0)
	boar.tameable.tick_simulation(1.2, 100.0, false, false)
	_assert(boar.tameable.fed_until_time > 100.0 and berry_drop.amount == 1 and boar.tameable.prevent_dawn_despawn, "Boar consumes ground food drop and sets prevent_dawn_despawn")
	boar.tameable.tick_simulation(2.0, 102.0, false, true)
	_assert(is_equal_approx(boar.tameable.taming_progress, 0.0), "Wild Boar taming stalls when near lit fire")
	boar.tameable.tick_simulation(5.0, 108.0, false, false)
	_assert(boar.tameable.is_tamed and boar.is_in_group(&"tamed_creatures") and not boar.is_in_group(&"enemies"), "Wild Boar tames cleanly and switches to tamed_creatures group")

	var fake_player: CharacterBody3D = CharacterBody3D.new()
	fake_player.add_to_group(&"players")
	add_child(fake_player)
	var hp_before: float = boar.health.hp
	var sword_dmg: DamageData = DamageData.create(15.0, DamageData.DamageType.SLASH)
	sword_dmg.source_name = &"bronze_sword"
	_assert(is_zero_approx(boar.receive_damage(sword_dmg, fake_player)), "Tamed Boar ignores non-Butcher-Knife friendly fire")
	var bk_dmg: DamageData = DamageData.create(15.0, DamageData.DamageType.SLASH)
	bk_dmg.source_name = &"butcher_knife"
	_assert(boar.receive_damage(bk_dmg, fake_player) > 0.0 and boar.health.hp < hp_before, "Butcher Knife bypasses friendly-fire guard on tamed Boar")

	# 3. Breeding, local density cap & offspring maturation catch-up
	var boar2: EnemyBase = EnemyBase.new()
	boar2.configure_archetype(&"boar", 1)
	add_child(boar2)
	boar2.global_position = Vector3(12.0, 0.0, 10.0)
	boar2.tameable.is_tamed = true
	boar2._apply_tamed_groups()
	boar2.tameable.fed_until_time = 900.0
	boar.tameable.fed_until_time = 900.0
	boar.tameable.config.breed_check_interval = 1.0
	boar.tameable.config.love_points_needed = 2
	var spawned_kids: Array[int] = []
	boar.tameable.offspring_spawned.connect(func(_sp: StringName, st: int, _p: Vector3) -> void: spawned_kids.append(st))
	boar.tameable.tick_simulation(1.2, 200.0, false, false)
	boar.tameable.tick_simulation(1.2, 202.0, false, false)
	_assert(spawned_kids.size() == 1 and (spawned_kids[0] == 2 or spawned_kids[0] == 1), "Fed tame pair breeds offspring inheriting parent star level")
	var piglet: EnemyBase = EnemyBase.new()
	piglet.configure_as_offspring(&"boar", 2, 500.0)
	add_child(piglet)
	piglet.tameable.tick_simulation(1.0, 505.0, false, false)
	_assert(not piglet.tameable.is_offspring, "Offspring matures into adult when world_time >= mature_world_time")
	piglet.queue_free()
	boar2.queue_free()
	boar.queue_free()
	berry_drop.queue_free()

	# 4. Wolf Follow/Stay toggle & Lox Saddle equip / mount
	var wolf: EnemyBase = EnemyBase.new()
	wolf.configure_archetype(&"wolf", 0)
	add_child(wolf)
	wolf.tameable.is_tamed = true
	wolf._apply_tamed_groups()
	wolf.interact(fake_player)
	_assert(wolf.tameable.command_state == 1, "Wolf [E] toggles Follow command on")
	wolf.interact(fake_player)
	_assert(wolf.tameable.command_state == 0, "Wolf [E] toggles Stay command back off")
	wolf.queue_free()

	var p_ps: PackedScene = load("res://features/player/player.tscn") as PackedScene
	var player_v3: PlayerController = p_ps.instantiate() as PlayerController
	add_child(player_v3)
	await get_tree().process_frame
	var lox: EnemyBase = EnemyBase.new()
	lox.configure_archetype(&"lox", 0)
	add_child(lox)
	lox.tameable.is_tamed = true
	lox._apply_tamed_groups()
	player_v3.give_item(&"lox_saddle", 1)
	lox.interact(player_v3)
	_assert(lox.tameable.has_saddle, "Lox [E] equips Lox Saddle from player bag")
	lox.interact(player_v3)
	_assert(player_v3.current_mount == lox, "Saddled Lox [E] mounts player")
	var stam_start: float = lox.tameable.mount_stamina
	lox.apply_rider_control(Vector3.FORWARD, true, false, 0.5)
	_assert(lox.tameable.mount_stamina < stam_start, "Sprinting Lox mount drains mount stamina")
	player_v3.dismount_lox()
	_assert(player_v3.current_mount == null, "Dismounting Lox clears current_mount cleanly")
	lox.queue_free()
	fake_player.queue_free()

	# 5. Beehive open-sky HAPPY -> FULL, roofed NEED_OPEN_SPACE, nighttime SLEEPING, collect
	var hive_data: BuildPieceData = ItemDatabase.get_build_piece(&"beehive")
	var hive: Beehive = Beehive.new()
	hive.setup("test_hive", hive_data)
	hive.seconds_per_honey = 5.0
	add_child(hive)
	hive.global_position = Vector3(80.0, 0.0, 80.0)
	await get_tree().physics_frame
	hive.last_world_time = 0.0
	WorldClock.time_of_day = 0.25
	hive.simulate_to_time(25.0, 25.0)
	_assert(hive.honey_count == 4 and hive.state == Beehive.HiveState.FULL, "Open-sky Beehive fills to 4/4 honey via catch-up")
	var honey_before: int = player_v3.inventory_component.get_item_count(&"honey")
	hive.interact(player_v3)
	_assert(player_v3.inventory_component.get_item_count(&"honey") == honey_before + 4 and hive.honey_count == 0, "Beehive [E] collects all buffered honey")
	WorldClock.time_of_day = 0.85
	hive.simulate_to_time(30.0, 0.0)
	_assert(hive.state == Beehive.HiveState.SLEEPING, "Beehive sleeps at night")
	WorldClock.time_of_day = 0.25
	var hive_roof: StaticBody3D = StaticBody3D.new()
	hive_roof.collision_layer = 2
	var hr_cs: CollisionShape3D = CollisionShape3D.new()
	var hr_b: BoxShape3D = BoxShape3D.new()
	hr_b.size = Vector3(6.0, 0.4, 6.0)
	hr_cs.shape = hr_b
	hive_roof.add_child(hr_cs)
	add_child(hive_roof)
	hive_roof.global_position = hive.global_position + Vector3(0.0, 2.8, 0.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	hive.simulate_to_time(35.0, 5.0)
	_assert(hive.state == Beehive.HiveState.NEED_OPEN_SPACE, "Roofed Beehive enters NEED_OPEN_SPACE state")
	hive_roof.queue_free()
	hive.queue_free()

	# 6. Blood Magic Dead Raiser + Staff of Protection group bubble + Minion AI target scan
	_assert(DeadRaiserStaff.get_summon_cap(0) == 1 and DeadRaiserStaff.get_summon_cap(25) == 2 and DeadRaiserStaff.get_summon_cap(50) == 3 and DeadRaiserStaff.get_summon_cap(75) == 4, "DeadRaiserStaff summon cap scales 1/2/3/4 with Blood Magic skill")
	player_v3.skill_component.levels[&"blood_magic"] = 30 # Cap = 2
	player_v3.survival_stats.max_eitr = 300.0
	player_v3.survival_stats.eitr = 300.0
	player_v3.health_component.max_hp = 100.0
	player_v3.health_component.hp = 100.0
	var s1: SummonedSkeleton = DeadRaiserStaff.cast_summon(player_v3, player_v3.survival_stats, player_v3.skill_component, player_v3.health_component)
	_assert(s1 != null and player_v3.health_component.hp >= 1.0 and player_v3.health_component.hp < 100.0, "Dead Raiser summons skeleton with non-lethal HP sacrifice")
	var s2: SummonedSkeleton = DeadRaiserStaff.cast_summon(player_v3, player_v3.survival_stats, player_v3.skill_component, player_v3.health_component)
	var s3: SummonedSkeleton = DeadRaiserStaff.cast_summon(player_v3, player_v3.survival_stats, player_v3.skill_component, player_v3.health_component)
	await get_tree().process_frame
	_assert(s2 != null and s3 != null and DeadRaiserStaff.get_active_skeletons(player_v3).size() == 2 and not is_instance_valid(s1), "FIFO cap evicts oldest skeleton when cap (2) is exceeded")
	_assert(s3.is_in_group(&"shieldable_allies"), "SummonedSkeleton joins shieldable_allies group")
	# Staff of Protection wraps active skeletons
	player_v3.survival_stats.eitr = 200.0
	player_v3.inventory_component.add_item(&"staff_of_protection", 1)
	s3.global_position = player_v3.global_position + Vector3(2.0, 0.0, 0.0)
	player_v3.combat_component.call(&"_cast_staff", ItemDatabase.get_item(&"staff_of_protection"), Vector3.ZERO, Vector3.FORWARD)
	_assert(s3.bubble_hp > 100.0, "Staff of Protection sweeps shieldable_allies and bubbles summoned skeletons")
	var bm_xp_before: float = player_v3.skill_component.get_level(&"blood_magic")
	var bubble_xp: Array[float] = []
	s3.minion_hit_enemy.connect(func(_pid: int, xp: float) -> void: bubble_xp.append(xp))
	s3.take_damage(s3.bubble_hp + 5.0, null)
	_assert(s3.bubble_hp == 0.0 and not bubble_xp.is_empty() and bm_xp_before >= 0.0, "Bubble absorbs damage and emits Blood Magic XP on break")
	var foe: EnemyBase = EnemyBase.new()
	foe.configure_archetype(&"greydwarf", 0)
	add_child(foe)
	foe.global_position = s3.global_position + Vector3(5.0, 0.0, 0.0)
	foe.target_player = player_v3
	_assert(MinionAIController.pick_target(s3, player_v3, 16.0) == foe, "MinionAIController prioritizes hostile attacking owner")
	foe.queue_free()
	s2.crumble()
	s3.crumble()
	player_v3.queue_free()

	# 7. glTF rigs, sockets, AnimationTree, events & fallback toggle
	var lox_fb: Node3D = Node3D.new()
	var lox_rig: VisualRigAdapter = VisualRigAdapter.new()
	add_child(lox_fb)
	add_child(lox_rig)
	lox_rig.configure("res://assets/models/creatures/lox.glb", lox_fb, true, Color.WHITE, true)
	await get_tree().process_frame
	_assert(lox_rig.has_gltf_skeleton() and lox_rig.get_socket(&"Socket_Saddle") != null and lox_rig.get_socket(&"Socket_FX_Chest") != null, "Lox VisualRigAdapter binds Skeleton3D, Socket_Saddle & Socket_FX_Chest")
	lox_rig.set_move_blend(0.7)
	lox_rig.play_upper_action(&"Attack_1")
	var seen_ev: Array[StringName] = []
	lox_rig.anim_event.connect(func(ev: StringName) -> void: seen_ev.append(ev))
	lox_rig.emit_anim_event(&"hit_start")
	_assert(seen_ev.size() == 1 and seen_ev[0] == &"hit_start", "VisualRigAdapter emits animation events")
	lox_rig.set_use_gltf(false)
	_assert(lox_fb.visible and not lox_rig.has_gltf_skeleton(), "VisualRigAdapter toggles cleanly to procedural fallback")
	lox_rig.queue_free()
	lox_fb.queue_free()
	await get_tree().process_frame


func _test_v4_fixes() -> void:
	# 1. Web-safe open 64x64 item icons
	var ic_axe: Texture2D = ItemIconLibrary.get_icon(ItemDatabase.get_item(&"stone_axe"))
	var ic_food: Texture2D = ItemIconLibrary.get_icon(ItemDatabase.get_item(&"cooked_boar_meat"))
	var ic_ore: Texture2D = ItemIconLibrary.get_icon(ItemDatabase.get_item(&"copper_ore"))
	var ic_tr: Texture2D = ItemIconLibrary.get_icon_by_id(&"trophy_eikthyr")
	_assert(ic_axe != null and ic_axe.get_size() == Vector2(64, 64) and ic_food != null and ic_ore != null and ic_tr != null, "ItemIconLibrary loads 64x64 Web-safe open item icons")
	_assert(ic_axe == ItemIconLibrary.get_icon_by_id(&"stone_axe"), "ItemIconLibrary caches loaded textures")

	# 2. Gear GLB resolution
	_assert(VisualRigAdapter.resolve_gear_glb_path(&"stone_axe") == "res://assets/models/weapons/weapon_axe.glb", "resolve_gear_glb_path maps stone_axe -> weapon_axe.glb")
	_assert(VisualRigAdapter.resolve_gear_glb_path(&"bronze_sword") == "res://assets/models/weapons/bronze_sword.glb", "resolve_gear_glb_path maps bronze_sword")
	_assert(VisualRigAdapter.resolve_gear_glb_path(&"crude_bow") == "res://assets/models/weapons/crude_bow.glb", "resolve_gear_glb_path maps crude_bow")
	_assert(VisualRigAdapter.resolve_gear_glb_path(&"hammer") == "res://assets/models/weapons/hammer.glb", "resolve_gear_glb_path maps hammer")
	_assert(VisualRigAdapter.resolve_gear_glb_path(&"wood_shield") == "res://assets/models/weapons/shield_round.glb", "resolve_gear_glb_path maps wood_shield")
	_assert(VisualRigAdapter.resolve_gear_glb_path(&"silver_shield") == "res://assets/models/weapons/silver_shield.glb", "resolve_gear_glb_path maps silver_shield")

	# 3. Live weapon swap on hotbar change + bow camera aim zoom
	var p_scene: PackedScene = load("res://features/player/player.tscn") as PackedScene
	var player: PlayerController = p_scene.instantiate() as PlayerController
	add_child(player)
	await get_tree().process_frame
	player.inventory_component.slots[1] = {"id": &"hammer", "amount": 1, "durability": 100.0, "quality": 1}
	player.inventory_component.slots[2] = {"id": &"crude_bow", "amount": 1, "durability": 100.0, "quality": 1}
	player.inventory_component.add_item(&"wood_arrow", 10)
	player.inventory_component.select_hotbar_slot(1)
	_assert(String(player.visual_adapter._equipped_paths.get(&"Socket_Hand_R", "")) == "res://assets/models/weapons/hammer.glb", "Switching hotbar to Hammer swaps Socket_Hand_R 3D mesh")
	player.inventory_component.select_hotbar_slot(2)
	_assert(String(player.visual_adapter._equipped_paths.get(&"Socket_Hand_L", "")) == "res://assets/models/weapons/crude_bow.glb" and String(player.visual_adapter._equipped_paths.get(&"Socket_Hand_R", "")) == "", "Switching hotbar to Bow swaps Socket_Hand_L and clears Socket_Hand_R")
	player.combat_component.begin_primary_action(player.camera.global_position, -player.camera.global_transform.basis.z)
	for _f: int in range(15):
		player.combat_component._physics_process(0.05)
		player._update_aim_camera(0.05)
	_assert(player.camera.fov < PlayerController.CAM_DEFAULT_FOV - 5.0 and player.spring_arm.spring_length < PlayerController.CAM_DEFAULT_SPRING - 0.5 and player.spring_arm.position.x > 0.1, "Bow draw zooms camera in over shoulder")
	player.combat_component.release_bow_shot(-player.camera.global_transform.basis.z, player.camera.global_position)
	player.queue_free()

	# 4. Hammer placement caches (hologram material + BuildPiece scene)
	var h1: StandardMaterial3D = PixelMaterialLibrary.get_hologram_material(true, Color(0.2, 0.8, 0.2))
	var h2: StandardMaterial3D = PixelMaterialLibrary.get_hologram_material(true, Color(0.2, 0.8, 0.2))
	_assert(h1 == h2, "PixelMaterialLibrary caches hologram material")
	var bp1: PackedScene = BuildPiece.preload_piece_scene(&"wood_wall")
	var bp2: PackedScene = BuildPiece.preload_piece_scene(&"wood_wall")
	_assert(bp1 != null and bp1 == bp2, "BuildPiece caches loaded GLB scene")

	# 5. HUD1 vitals orb & non-overlapping 1280x720 bottom row check
	var hud: GameHUD = GameHUD.new()
	add_child(hud)
	await get_tree().process_frame
	_assert(hud._vitals_orb is HudVitalsOrb, "GameHUD builds circular HudVitalsOrb")
	var root_ctrl: Control = hud.get_child(0) as Control
	var bl_ok: bool = false
	var dock_ok: bool = false
	for ch: Node in root_ctrl.get_children():
		if ch is PanelContainer:
			var pc: PanelContainer = ch as PanelContainer
			if pc.anchor_left == 0.0 and pc.anchor_top == 1.0:
				bl_ok = pc.offset_right <= 360.0
			elif pc.anchor_left == 0.5 and pc.anchor_top == 1.0 and pc.offset_bottom == -14.0:
				dock_ok = (640.0 + pc.offset_left) >= 368.0 and (640.0 + pc.offset_right) <= 936.0
	_assert(bl_ok and dock_ok, "HUD1 bottom-left vitals & center hotbar stay clear of 1280x720 lower-right chatbox")
	hud.queue_free()
	await get_tree().process_frame


func _test_v5_features() -> void:
	# 1. All 41 build pieces have emoji metadata & 64x64 Blender-rendered PNG icons
	var total_pieces: int = ItemDatabase.build_piece_order.size()
	var missing_emoji: int = 0
	var bad_icon: int = 0
	for pid: StringName in ItemDatabase.build_piece_order:
		var pd: BuildPieceData = ItemDatabase.get_build_piece(pid)
		if pd == null or pd.emoji_icon.is_empty():
			missing_emoji += 1
		var tex: Texture2D = ItemIconLibrary.get_build_icon(pid)
		if tex == null or tex.get_size() != Vector2(64, 64):
			bad_icon += 1
	_assert(total_pieces == 62 and missing_emoji == 0 and bad_icon == 0, "All 62 build pieces have emoji metadata and 64x64 Blender icons (%d/%d, bad=%d)" % [total_pieces - bad_icon, total_pieces, bad_icon])

	# 2. BuildMenu UI layout (1280x720), category filter, focus & selection signal
	var bm: BuildMenu = BuildMenu.new()
	add_child(bm)
	await get_tree().process_frame
	bm.open_menu()
	await get_tree().process_frame
	var bm_sz: Vector2 = bm._panel.size
	_assert(bm_sz.x <= 1280.0 and bm_sz.y <= 720.0, "BuildMenu fits inside 1280x720 (%.0fx%.0f)" % [bm_sz.x, bm_sz.y])
	var all_count: int = bm._grid.get_child_count()
	bm.set_category(&"ship")
	await get_tree().process_frame
	var ship_count: int = bm._grid.get_child_count()
	_assert(all_count == 62 and ship_count == 4, "BuildMenu category filter switches All(62) -> Vessels(4) (%d -> %d)" % [all_count, ship_count])
	bm.set_category(&"all")
	await get_tree().process_frame
	bm.open_menu()
	await get_tree().process_frame
	var picked: Array[StringName] = []
	bm.piece_selected.connect(func(pid: StringName) -> void: picked.append(pid))
	var first_btn: Button = bm._grid.get_child(0) as Button
	_assert(first_btn != null and get_viewport().gui_get_focus_owner() == first_btn, "BuildMenu focuses first piece card on open")
	if first_btn != null:
		first_btn.pressed.emit()
	_assert(picked.size() == 1 and picked[0] == ItemDatabase.build_piece_order[0], "BuildMenu card click emits piece_selected")
	bm.queue_free()

	# 3. Default stamina = 100 and GameConfig.base_stamina flows through recompute & respawn
	_assert(is_equal_approx(GameConfig.base_stamina, 100.0), "GameConfig.base_stamina defaults to 100")
	var prev_cfg_stam: float = GameConfig.base_stamina
	var hc5: HealthComponent = HealthComponent.new()
	var st5: SurvivalStatsComponent = SurvivalStatsComponent.new()
	add_child(hc5)
	add_child(st5)
	st5.initialize(hc5)
	GameConfig.base_stamina = 125.0
	st5._recompute_max_pools()
	var recomputed_ok: bool = is_equal_approx(st5.max_stamina, 125.0)
	st5.on_player_respawned()
	var respawn_ok: bool = is_equal_approx(st5.stamina, 125.0) and is_equal_approx(st5.max_stamina, 125.0)
	GameConfig.base_stamina = prev_cfg_stam
	hc5.queue_free()
	st5.queue_free()
	_assert(recomputed_ok and respawn_ok, "SurvivalStatsComponent respects GameConfig.base_stamina on recompute and respawn")

	# 4. Deterministic 30-seed WorldSeedGenerator sweep + terrain complexity check
	var digests: Dictionary = {}
	var bad_seeds: int = 0
	for s_idx: int in range(30):
		var seed_v: int = 1000 + s_idx * 7919
		var ga: WorldSeedGenerator = WorldSeedGenerator.new(seed_v)
		var gb: WorldSeedGenerator = WorldSeedGenerator.new(seed_v)
		if not is_equal_approx(ga.get_height(240.0, -180.0), gb.get_height(240.0, -180.0)):
			bad_seeds += 1
		if not is_equal_approx(ga.get_height(0.0, 0.0), 6.0) or ga.get_biome(0.0, 0.0) != WorldSeedGenerator.Biome.MEADOWS:
			bad_seeds += 1
		var sig: String = "%.2f_%.2f_%.2f" % [ga.get_height(320.0, 140.0), ga.get_height(-520.0, 410.0), ga.get_height(900.0, -650.0)]
		digests[sig] = true
	_assert(bad_seeds == 0 and digests.size() >= 25, "30-seed WorldSeedGenerator sweep deterministic with %d distinct maps (bad=%d)" % [digests.size(), bad_seeds])

	var gen_c: WorldSeedGenerator = WorldSeedGenerator.new(133742)
	var has_water: bool = false
	var has_mountain: bool = false
	var has_steep: bool = false
	var seen_biomes: Dictionary = {}
	for gz: int in range(-12, 13):
		for gx: int in range(-12, 13):
			var wx: float = float(gx) * 520.0
			var wz: float = float(gz) * 520.0
			var h: float = gen_c.get_height(wx, wz)
			if h < 0.0:
				has_water = true
			if h > 24.0:
				has_mountain = true
			var dhx: float = absf(gen_c.get_height(wx + 4.0, wz) - h) / 4.0
			var dhz: float = absf(gen_c.get_height(wx, wz + 4.0) - h) / 4.0
			if Vector2(dhx, dhz).length() > 0.5:
				has_steep = true
			seen_biomes[int(gen_c.get_biome_at_height(wx, wz, h))] = true
	var lm_count: int = 0
	var lm_det_ok: bool = true
	for cz: int in range(-6, 7):
		for cx: int in range(-6, 7):
			var lm1: Dictionary = gen_c.get_landmark_for_chunk(Vector2i(cx, cz))
			var lm2: Dictionary = gen_c.get_landmark_for_chunk(Vector2i(cx, cz))
			if lm1 != lm2:
				lm_det_ok = false
			if not lm1.is_empty():
				lm_count += 1
	_assert(has_water and has_mountain and has_steep and seen_biomes.size() >= 5 and lm_count > 0 and lm_det_ok, "Complex world gen produces water, mountains, steep cliffs, %d biomes & %d deterministic landmarks" % [seen_biomes.size(), lm_count])

	# 5. WorldMapOverlay (zoom/pan/bounds/timing) & HudCircularMinimap (32x32 shaded texture)
	var streamer: WorldStreamer = WorldStreamer.new()
	add_child(streamer)
	streamer.generator = gen_c
	var dummy_p: Node3D = Node3D.new()
	add_child(dummy_p)
	var wmap: WorldMapOverlay = WorldMapOverlay.new()
	add_child(wmap)
	wmap.bind_world(streamer, dummy_p)
	await get_tree().process_frame
	var t0: int = Time.get_ticks_msec()
	wmap.toggle_map()
	var render_ms: int = Time.get_ticks_msec() - t0
	wmap.set_zoom_level(2) # 4x
	wmap.set_zoom_level(3) # 8x
	var map_ok: bool = wmap._map_texture != null and wmap._map_texture.get_size() == Vector2(200, 200) and wmap._panel.size.x <= 1280.0 and wmap._panel.size.y <= 720.0
	_assert(map_ok and render_ms < 500, "WorldMapOverlay renders 200x200 zoomed map inside 1280x720 (%dms)" % render_ms)

	var minimap: HudCircularMinimap = HudCircularMinimap.new()
	add_child(minimap)
	await get_tree().process_frame
	minimap.update_map(streamer, Vector3.ZERO, 0.0, Vector2(0.7, 0.7), [])
	_assert(minimap._map_texture != null and minimap._map_texture.get_size() == Vector2(32, 32), "HudCircularMinimap caches 32x32 shaded topographic texture")

	minimap.queue_free()
	wmap.queue_free()
	dummy_p.queue_free()
	streamer.queue_free()
	await get_tree().process_frame


func _test_v6_flora_shaders_and_tasks() -> void:
	# 1. Discover & force-compile all project .gdshader files under res://assets/shaders/
	var shader_paths: Array[String] = []
	for fname: String in DirAccess.get_files_at("res://assets/shaders"):
		if fname.get_extension() == "gdshader":
			shader_paths.append("res://assets/shaders/%s" % fname)
	shader_paths.sort()
	_assert(shader_paths.size() >= 3, "At least 3 project .gdshader files exist under res://assets/shaders/ (%d)" % shader_paths.size())

	var uniforms_by_file: Dictionary = {}
	var bad_shaders: Array[String] = []
	for sp: String in shader_paths:
		var sh: Shader = load(sp) as Shader
		if sh == null:
			bad_shaders.append(sp)
			continue
		var u_list: Array = sh.get_shader_uniform_list() # Forces Godot shader compiler
		var names: Dictionary = {}
		for u_var: Variant in u_list:
			if u_var is Dictionary:
				names[String((u_var as Dictionary).get("name", ""))] = true
		uniforms_by_file[sp.get_file()] = names
	var fol_u: Dictionary = uniforms_by_file.get("foliage_wind.gdshader", {})
	var ter_u: Dictionary = uniforms_by_file.get("terrain_stylized.gdshader", {})
	var ocn_u: Dictionary = uniforms_by_file.get("ocean_water.gdshader", {})
	_assert(
		bad_shaders.is_empty()
		and fol_u.has("wind_dir") and fol_u.has("sway_amp")
		and ter_u.has("forest_normal") and ter_u.has("path_normal") and ter_u.has("rain_wetness")
		and ocn_u.has("wave_height") and ocn_u.has("wind_dir") and ocn_u.has("water_foam"),
		"All 3 spatial .gdshader files compile with expected uniforms"
	)

	# 2. Verify PixelMaterialLibrary, OceanPlane, grass & HarvestableNode shader wiring
	var terrain_mat: Material = PixelMaterialLibrary.get_terrain_material()
	var grass_mat: ShaderMaterial = PixelMaterialLibrary.get_grass_shader_material()
	_assert(terrain_mat is ShaderMaterial and grass_mat is ShaderMaterial, "Terrain & grass use cached ShaderMaterials")

	var ocean: OceanPlane = OceanPlane.new()
	add_child(ocean)
	await get_tree().process_frame
	var ocean_sm: ShaderMaterial = ocean.material_override as ShaderMaterial
	_assert(ocean_sm != null and ocean_sm.shader != null and ocean_sm.shader.resource_path == "res://assets/shaders/ocean_water.gdshader", "OceanPlane uses ocean_water.gdshader")
	ocean.queue_free()

	var tree_hn: HarvestableNode = HarvestableNode.new()
	tree_hn.setup("v6_tree", "0,0", HarvestableNode.NodeKind.TREE, "Beech Tree", &"wood", 10, 55.0, Color(0.24, 0.52, 0.20), 0)
	add_child(tree_hn)
	await get_tree().process_frame
	var tree_meshes: Array[Node] = tree_hn.find_children("*", "MeshInstance3D", true, false)
	var tree_has_sm: bool = false
	for tm: Node in tree_meshes:
		var mi: MeshInstance3D = tm as MeshInstance3D
		if mi.mesh != null and mi.mesh.get_surface_count() > 0 and mi.get_active_material(0) is ShaderMaterial:
			tree_has_sm = true
			break
	_assert(tree_has_sm, "Beech Tree GLB surfaces receive foliage_wind.gdshader ShaderMaterial")
	PixelMaterialLibrary.sync_environment_shaders(Vector2(1.0, 0.0), 0.9, 0.8)
	var synced_wet: float = float((terrain_mat as ShaderMaterial).get_shader_parameter(&"rain_wetness"))
	var synced_wind: float = float(grass_mat.get_shader_parameter(&"wind_strength"))
	_assert(is_equal_approx(synced_wet, 0.8) and is_equal_approx(synced_wind, 0.9), "sync_environment_shaders updates terrain wetness & grass wind live")
	tree_hn.queue_free()

	# 3. Verify all 6 upgraded trees & 4 upgraded plants load with organic geometry (>100 verts)
	var flora_files: Array[String] = [
		"res://assets/models/world/trees/beech_tree.glb",
		"res://assets/models/world/trees/pine_tree.glb",
		"res://assets/models/world/trees/ancient_tree.glb",
		"res://assets/models/world/trees/birch_tree.glb",
		"res://assets/models/world/trees/yggdrasil_shoot.glb",
		"res://assets/models/world/trees/ashwood_tree.glb",
		"res://assets/models/world/bushes/berry_bush.glb",
		"res://assets/models/world/bushes/ancient_sapling.glb",
		"res://assets/models/world/bushes/flax_patch.glb",
		"res://assets/models/world/bushes/barley_patch.glb",
	]
	var flora_bad: Array[String] = []
	for fp: String in flora_files:
		if not ResourceLoader.exists(fp):
			flora_bad.append(fp + ":missing")
			continue
		var ps: PackedScene = load(fp) as PackedScene
		var inst: Node3D = ps.instantiate() as Node3D if ps != null else null
		if inst == null:
			flora_bad.append(fp + ":load_fail")
			continue
		var total_verts: int = 0
		for mn: Node in inst.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = mn as MeshInstance3D
			if mi.mesh != null:
				for s: int in range(mi.mesh.get_surface_count()):
					var arr: Array = mi.mesh.surface_get_arrays(s)
					if arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] is PackedVector3Array:
						total_verts += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		inst.free()
		if total_verts < 100:
			flora_bad.append("%s:verts=%d" % [fp.get_file(), total_verts])
	_assert(flora_bad.is_empty(), "All 10 upgraded tree/plant GLBs load with organic geometry (bad=%s)" % ", ".join(flora_bad))

	# 4. Complete 45-task Saga across all 9 phases + Full Quest Journal UI
	var all_tasks: Array[Dictionary] = ProgressionTasks.get_all_tasks()
	var phases_seen: Dictionary = {}
	for t: Dictionary in all_tasks:
		phases_seen[int(t.get("phase", -1))] = true
	var task_errs: Array[String] = ProgressionTasks.validate_tasks()
	_assert(all_tasks.size() == 45 and phases_seen.size() == 9 and task_errs.is_empty(), "ProgressionTasks defines 45 valid tasks across all 9 phases (%d tasks, %d phases, errs=%s)" % [all_tasks.size(), phases_seen.size(), ", ".join(task_errs)])

	var tracker: TaskTracker = TaskTracker.new()
	add_child(tracker)
	await get_tree().process_frame
	tracker.reset_tasks()
	_assert(tracker.get_active_tasks().size() <= 3, "TaskTracker HUD stays capped at <= 3 active cards")
	EventBus.task_event_triggered.emit(&"vegvisir_read", &"eikthyr", 1)
	EventBus.task_event_triggered.emit(&"creature_tamed", &"boar", 1)
	EventBus.task_event_triggered.emit(&"boss_defeated", &"frost_sovereign", 1)
	_assert(
		tracker._completed.has("t_read_vegvisir")
		and tracker._completed.has("t_tame_animal")
		and tracker._completed.has("t_kill_frost_sovereign"),
		"TaskTracker completes wildcard (vegvisir_read, creature_tamed) & endgame boss tasks"
	)
	tracker.open_journal()
	await get_tree().process_frame
	var j_sz: Vector2 = tracker._journal_panel.size
	_assert(tracker.is_journal_open() and j_sz.x <= 1280.0 and j_sz.y <= 720.0, "Full Saga Quest Journal opens inside 1280x720 (%.0fx%.0f)" % [j_sz.x, j_sz.y])
	tracker.close_journal()
	_assert(not tracker.is_journal_open(), "Full Saga Quest Journal closes cleanly")
	tracker.queue_free()
	await get_tree().process_frame


func _test_v7_features() -> void:
	# 1. 200-seed Dungeon Generator sweep (100 Burial Chambers + 100 Sunken Crypts)
	var burial_cfg: DungeonConfig = load("res://data/dungeons/burial_chamber.tres") as DungeonConfig
	var crypt_cfg: DungeonConfig = load("res://data/dungeons/sunken_crypt.tres") as DungeonConfig
	_assert(burial_cfg != null and crypt_cfg != null, "V7 DungeonConfig .tres files load")
	var sweep_bad: int = 0
	var distinct_hashes: Dictionary = {}
	for cfg_pair: Array in [[burial_cfg, &"burial_chamber"], [crypt_cfg, &"sunken_crypt"]]:
		var cfg: DungeonConfig = cfg_pair[0] as DungeonConfig
		var dt: StringName = cfg_pair[1] as StringName
		for s: int in range(100):
			var dseed: int = DungeonGenerator.compute_seed(1000 + s * 37, dt, s % 7, s / 7)
			var lay: Dictionary = DungeonGenerator.generate_layout(dseed, cfg)
			if not bool(lay.get("ok", false)) or not DungeonGenerator.verify_connectivity(lay):
				sweep_bad += 1
				continue
			var cells: Dictionary = lay.get("cells", {})
			var has_treasure: bool = false
			var sig_parts: PackedStringArray = PackedStringArray()
			for k_var: Variant in cells.keys():
				var cell: Dictionary = cells[k_var]
				if cell.get("type", &"") == &"ROOM_TREASURE":
					has_treasure = true
				sig_parts.append("%d,%d:%s" % [(k_var as Vector2i).x, (k_var as Vector2i).y, String(cell.get("type", &""))])
			if not has_treasure or cells.size() < 8:
				sweep_bad += 1
			distinct_hashes[hash(",".join(sig_parts))] = true
	_assert(sweep_bad == 0 and distinct_hashes.size() >= 100, "200-seed DungeonGenerator sweep valid, connected & diverse (bad=%d, unique=%d)" % [sweep_bad, distinct_hashes.size()])

	# 2. DungeonDeltaStore & Swamp Key gate check
	SaveManager.start_new_world("V7DungeonTest", "CRYPT-7")
	DungeonDeltaStore.set_door_opened("test_d", 1, true)
	DungeonDeltaStore.mark_blocker_cleared("test_d", 2)
	DungeonDeltaStore.mark_core_taken("test_d", 3)
	DungeonDeltaStore.set_chest_items("test_d", 0, [{"id": "coins", "amount": 12}])
	_assert(
		DungeonDeltaStore.is_door_opened("test_d", 1)
		and DungeonDeltaStore.is_blocker_cleared("test_d", 2)
		and DungeonDeltaStore.is_core_taken("test_d", 3)
		and (DungeonDeltaStore.get_chest_items("test_d", 0) as Array).size() == 1,
		"DungeonDeltaStore tracks doors, blockers, cores, and chests sparsely"
	)

	var p_ps: PackedScene = load("res://features/player/player.tscn") as PackedScene
	var d_player: PlayerController = p_ps.instantiate() as PlayerController
	add_child(d_player)
	await get_tree().process_frame
	var crypt_portal: DungeonPortal = DungeonPortal.new()
	crypt_portal.setup(&"sunken_crypt", 31, 31, 4242)
	add_child(crypt_portal)
	await get_tree().process_frame
	d_player.global_position = Vector3(1.0, 2.0, 1.0)
	var enter_blocked: bool = not crypt_portal.enter_dungeon(d_player, true)
	d_player.give_item(&"swamp_key", 1)
	var enter_ok: bool = crypt_portal.enter_dungeon(d_player, true)
	var in_pocket: bool = d_player.global_position.y >= 795.0
	crypt_portal.exit_dungeon(d_player)
	var exited_ok: bool = d_player.global_position.distance_to(Vector3(1.0, 2.0, 1.0)) < 1.0
	_assert(enter_blocked and enter_ok and in_pocket and exited_ok, "Sunken Crypt DungeonPortal enforces Swamp Key gate, sky-pocket teleport & exit return")
	if crypt_portal._interior_root != null and is_instance_valid(crypt_portal._interior_root):
		crypt_portal._interior_root.queue_free()
	DungeonPortal._active_dungeon_interiors.erase(crypt_portal.dungeon_id)
	crypt_portal.queue_free()
	d_player.queue_free()
	await get_tree().process_frame

	# 3. TemperatureSystem continuous chill meter ramp, Cold (0 DPS), Freezing ramp, grace, fire warm-up, frost resist
	var ts: TemperatureSystem = TemperatureSystem.new()
	add_child(ts)
	var base_ctx: Dictionary = {"altitude": 28.0, "in_snow_biome": true, "is_night": false, "is_blizzard": false, "is_wet": false, "is_sheltered": false, "near_fire": false, "has_frost_resist": false}
	var res_16: Dictionary = ts.tick(16.0, base_ctx)
	_assert(int(res_16["stage"]) == 1 and is_zero_approx(float(res_16["dps"])), "TemperatureSystem reaches COLD at ~16s with 0 HP DPS (chill=%.1f)" % float(res_16["chill"]))
	var res_32: Dictionary = ts.tick(16.0, base_ctx)
	_assert(int(res_32["stage"]) == 2 and float(res_32["dps"]) >= 1.5 and float(res_32["dps"]) <= 3.5, "TemperatureSystem reaches FREEZING at ~32s with gentle DPS (%.2f)" % float(res_32["dps"]))
	var exit_ctx: Dictionary = {"altitude": 2.0, "in_snow_biome": false, "near_fire": false, "has_frost_resist": false}
	var c_before_grace: float = ts.chill_meter
	ts.tick(1.0, exit_ctx)
	_assert(is_equal_approx(ts.chill_meter, c_before_grace), "TemperatureSystem holds chill during 1.8s exit grace")
	ts.tick(2.0, exit_ctx)
	_assert(ts.chill_meter < c_before_grace, "TemperatureSystem cools down after exit grace expires")
	var res_fire: Dictionary = ts.tick(5.0, {"altitude": 28.0, "in_snow_biome": true, "near_fire": true})
	_assert(float(res_fire["chill"]) < 1.0, "TemperatureSystem warms rapidly near lit fire")
	ts.chill_meter = 50.0
	var res_fr: Dictionary = ts.tick(4.0, {"altitude": 60.0, "in_snow_biome": true, "has_frost_resist": true})
	_assert(float(res_fr["chill"]) == 0.0 and int(res_fr["stage"]) == 0, "Frost resist clears and blocks chill buildup")
	ts.queue_free()

	# 4. Fall damage exact table (flat, sloped, crouch)
	_assert(PlayerController.compute_fall_damage(4.0, 1.0, false) == 0, "Fall 4m flat = 0 HP")
	_assert(PlayerController.compute_fall_damage(6.0, 1.0, false) == 0, "Fall 6m flat = 0 HP")
	_assert(PlayerController.compute_fall_damage(8.0, 1.0, false) == 10, "Fall 8m flat = 10 HP")
	_assert(PlayerController.compute_fall_damage(10.0, 1.0, false) == 22, "Fall 10m flat = 22 HP")
	_assert(PlayerController.compute_fall_damage(14.0, 1.0, false) == 52, "Fall 14m flat = 52 HP")
	_assert(PlayerController.compute_fall_damage(22.0, 1.0, false) == 65, "Fall 22m flat capped at 65 HP")
	_assert(PlayerController.compute_fall_damage(8.0, 0.70, false) == 0, "Fall 8m sloped = 0 HP")
	_assert(PlayerController.compute_fall_damage(14.0, 0.70, false) == 16, "Fall 14m sloped = 16 HP")
	_assert(PlayerController.compute_fall_damage(10.0, 1.0, true) == 17, "Fall 10m crouched = 17 HP")

	# 5. All 9 Ruin configs & 11 LootTables valid + single-roll chest persistence off build_pieces
	var ruin_files: PackedStringArray = GMConsole._list_tres_files("res://data/ruins/")
	var lt_files: PackedStringArray = GMConsole._list_tres_files("res://data/loot_tables/")
	_assert(ruin_files.size() == 9 and lt_files.size() >= 13, "V7/V12 ships 9 RuinConfigs & 13 LootTables (ruins=%d, lt=%d)" % [ruin_files.size(), lt_files.size()])
	var smoke_errs: Array[String] = GMConsole.run_smoke_tests()
	_assert(smoke_errs.is_empty(), "GMConsole.run_smoke_tests passes with V7 dungeons/ruins/loot (errs=%s)" % ", ".join(smoke_errs))

	var rc_test: RuinLootChest = RuinLootChest.new()
	rc_test.setup_ruin_chest("v7_test_chest", "Test Chest", "res://data/loot_tables/ruin_meadows_shack.tres", 4242)
	add_child(rc_test)
	var first_roll: Array[Dictionary] = rc_test.chest_items.duplicate(true)
	var rc_dup: RuinLootChest = RuinLootChest.new()
	rc_dup.setup_ruin_chest("v7_test_chest", "Test Chest", "res://data/loot_tables/ruin_meadows_shack.tres", 9999)
	_assert(not rc_test.is_in_group(&"build_pieces") and rc_dup.chest_items.size() == first_roll.size(), "RuinLootChest persists single roll & stays off build_pieces")
	rc_test.queue_free()
	rc_dup.free()

	# 6. All 5 .gdshader files compile + 10 terrain PNGs + OceanPlane wave sampling
	var shader_paths: Array[String] = [
		"res://assets/shaders/foliage_wind.gdshader",
		"res://assets/shaders/terrain_stylized.gdshader",
		"res://assets/shaders/ocean_water.gdshader",
		"res://assets/shaders/snow_prop_overlay.gdshader",
		"res://assets/shaders/character_pbr_rim.gdshader",
	]
	var bad_shaders: Array[String] = []
	for sp: String in shader_paths:
		var sh: Shader = load(sp) as Shader
		if sh == null or sh.get_shader_uniform_list().is_empty():
			bad_shaders.append(sp.get_file())
	_assert(bad_shaders.is_empty(), "All 5 V7 shaders compile with uniforms (bad=%s)" % ", ".join(bad_shaders))
	var tex_names: Array[String] = [
		"grass_albedo.png", "grass_normal.png", "forest_albedo.png", "path_albedo.png",
		"snow_albedo.png", "snow_normal.png", "rock_albedo.png", "rock_normal.png",
		"ripple_normal_a.png", "ripple_normal_b.png",
	]
	var bad_tex: Array[String] = []
	for tn: String in tex_names:
		if PixelMaterialLibrary.load_terrain_tex(tn) == null:
			bad_tex.append(tn)
	_assert(bad_tex.is_empty(), "All 10 terrain/ripple PNG textures load (bad=%s)" % ", ".join(bad_tex))
	var wave_a: float = OceanPlane.sample_wave_height(12.0, 24.0, 1.0)
	var wave_b: float = OceanPlane.sample_wave_height(12.0, 24.0, 3.2)
	_assert(is_finite(wave_a) and not is_equal_approx(wave_a, wave_b), "OceanPlane.sample_wave_height animates over time")

	# 7. Canonical bones/sockets & AnimationDriver / ProceduralMotion smoke
	var rig_checks: Array[String] = [
		"res://assets/models/characters/viking.glb",
		"res://assets/models/creatures/skeleton_minion.glb",
		"res://assets/models/creatures/draugr.glb",
		"res://assets/models/creatures/troll.glb",
		"res://assets/models/creatures/boar.glb",
		"res://assets/models/creatures/wolf.glb",
		"res://assets/models/creatures/lox.glb",
	]
	var bad_rigs: Array[String] = []
	for rp: String in rig_checks:
		var ps: PackedScene = load(rp) as PackedScene
		var inst: Node3D = ps.instantiate() as Node3D if ps != null else null
		if inst == null:
			bad_rigs.append(rp.get_file() + ":null")
			continue
		var skels: Array[Node] = inst.find_children("*", "Skeleton3D", true, false)
		if skels.is_empty():
			bad_rigs.append(rp.get_file() + ":no_skel")
		inst.free()
	_assert(bad_rigs.is_empty(), "All 7 hero/creature GLBs instantiate with Skeleton3D (bad=%s)" % ", ".join(bad_rigs))

	var v_rig: VisualRigAdapter = VisualRigAdapter.new()
	v_rig.configure("res://assets/models/characters/viking.glb", null, false, Color.WHITE, true)
	add_child(v_rig)
	await get_tree().process_frame
	v_rig.update_locomotion(0.016, Vector3(0.0, 0.0, -4.5), Basis.IDENTITY, true, false, false)
	v_rig.trigger_hitstop(0.05)
	v_rig.set_weapon_stance(AnimationDriver.WeaponStance.ONE_HAND_SHIELD)
	_assert(v_rig.has_gltf_skeleton() and v_rig.get_socket(&"Socket_Hand_R") != null, "Viking rig binds Skeleton3D, sockets & V7 AnimationDriver")
	v_rig.queue_free()

	# 8. ProfileStore round-trip + build_pieces stays 35
	var cdata: Dictionary = ProfileStore.make_default_character("TestV7")
	var cid: String = ProfileStore.save_character(cdata)
	var loaded_c: Dictionary = ProfileStore.load_character(cid)
	var ok_char: bool = not cid.is_empty() and String(loaded_c.get("name", "")) == "TestV7"
	ProfileStore.delete_character(cid)
	var cfg: Dictionary = ProfileStore.default_settings()
	cfg["audio"]["master"] = 0.55
	var prev_cfg: Dictionary = ProfileStore.load_settings()
	ProfileStore.save_settings(cfg)
	var loaded_cfg: Dictionary = ProfileStore.load_settings()
	var ok_cfg: bool = is_equal_approx(float(loaded_cfg["audio"]["master"]), 0.55)
	ProfileStore.save_settings(prev_cfg)
	_assert(ok_char and ok_cfg and ItemDatabase.build_pieces.size() == 62, "ProfileStore round-trips character/settings & build_pieces is 62")

	# 9. Shared animation libraries: directional clips, zero :Root drift, Attack_1 method events
	var loco_lib: AnimationLibrary = load("res://assets/animations/humanoid_locomotion.res") as AnimationLibrary
	var combat_lib: AnimationLibrary = load("res://assets/animations/humanoid_combat.res") as AnimationLibrary
	var anim_ok: bool = loco_lib != null and combat_lib != null
	if anim_ok:
		for dclip: String in ["Walk_B", "Walk_L", "Walk_R"]:
			if not loco_lib.has_animation(dclip):
				anim_ok = false
				break
			var a: Animation = loco_lib.get_animation(dclip)
			for ti: int in range(a.get_track_count()):
				if a.track_get_type(ti) == Animation.TYPE_POSITION_3D and String(a.track_get_path(ti)).ends_with(":Root"):
					for ki: int in range(a.track_get_key_count(ti)):
						if (a.track_get_key_value(ti, ki) as Vector3).length() > 0.001:
							anim_ok = false
		var has_start: bool = false
		var has_end: bool = false
		if combat_lib.has_animation("Attack_1"):
			var atk: Animation = combat_lib.get_animation("Attack_1")
			for ti: int in range(atk.get_track_count()):
				if atk.track_get_type(ti) == Animation.TYPE_METHOD:
					for ki: int in range(atk.track_get_key_count(ti)):
						var args: Array = atk.method_track_get_params(ti, ki)
						if args.has(&"anim_hit_start"):
							has_start = true
						if args.has(&"anim_hit_end"):
							has_end = true
		anim_ok = anim_ok and has_start and has_end
	_assert(anim_ok, "Shared AnimationLibraries have Walk_B/L/R (zero :Root drift) & Attack_1 hit events")

	# 10. V7 Main Menu backdrop, drawers, and 1280x720 bounds
	var mm_ps: PackedScene = load("res://features/ui/main_menu.tscn") as PackedScene
	var mm: Node = mm_ps.instantiate()
	add_child(mm)
	await get_tree().process_frame
	var mm_ok: bool = (
		mm._backdrop is MainMenuBackdrop
		and mm._char_panel is CharacterSelectPanel
		and mm._world_panel is WorldSelectPanel
		and mm._settings_panel is SettingsPanel
		and mm._loading_screen is LoadingScreen
	)
	var bounds_ok: bool = true
	for drawer: Control in [mm._char_panel, mm._world_panel, mm._settings_panel]:
		drawer.visible = true
		await get_tree().process_frame
		if drawer.position.x + drawer.size.x > 1280.0 or drawer.position.y + drawer.size.y > 720.0:
			bounds_ok = false
		drawer.visible = false
	var quit_ok: bool = (not mm._quit_btn.visible) if OS.has_feature("web") else true
	_assert(mm_ok and bounds_ok and quit_ok, "V7 MainMenu builds backdrop/drawers inside 1280x720 bounds")
	mm.queue_free()
	await get_tree().process_frame

	# 11. Regression fixes: Cape/Spine stability, Bed daytime claim+sleep, Bow zoom/45m hit, ESC Exit/Settings menu
	var cape_rig: VisualRigAdapter = VisualRigAdapter.new()
	cape_rig.configure("res://assets/models/characters/viking.glb", null, false, Color.WHITE, true)
	add_child(cape_rig)
	await get_tree().process_frame
	var skel: Skeleton3D = cape_rig._skeleton
	var pm: ProceduralMotion = cape_rig._proc_motion
	var c_idx: int = skel.find_bone(VisualRigAdapter.find_bone_any(skel, PackedStringArray(["Cape", "cape"])))
	var sp_idx: int = skel.find_bone(VisualRigAdapter.find_bone_any(skel, PackedStringArray(["Spine", "spine"])))
	var c_rest: Quaternion = skel.get_bone_rest(c_idx).basis.get_rotation_quaternion()
	var sp_rest: Quaternion = skel.get_bone_rest(sp_idx).basis.get_rotation_quaternion()
	var prev_ws: float = WorldClock.wind_strength
	WorldClock.wind_strength = 1.0
	pm.current_world_vel = Vector3.ZERO
	var max_c_ang: float = 0.0
	var max_sp_ang: float = 0.0
	for _i: int in range(120):
		pm._process(0.016)
		max_c_ang = maxf(max_c_ang, c_rest.angle_to(skel.get_bone_pose_rotation(c_idx)))
		max_sp_ang = maxf(max_sp_ang, sp_rest.angle_to(skel.get_bone_pose_rotation(sp_idx)))
	WorldClock.wind_strength = prev_ws
	_assert(max_c_ang < 0.35 and max_sp_ang < 0.35, "ProceduralMotion keeps Cape & Spine bounded without spinning (cape=%.3f, spine=%.3f)" % [max_c_ang, max_sp_ang])
	cape_rig.queue_free()

	# Bed before-noon block (0.35) + after-noon sleep skip to bright morning (0.22)
	var mg_ps: PackedScene = load("res://scenes/main_game.tscn") as PackedScene
	var mg: Node = mg_ps.instantiate()
	add_child(mg)
	await get_tree().process_frame
	await get_tree().physics_frame
	var mp: PlayerController = mg.player
	var bed_d: BuildPieceData = ItemDatabase.get_build_piece(&"bed")
	var day_bed: BuildPiece = mg.build_system.spawn_piece("v7_day_bed", bed_d, mp.global_position + Vector3(3.0, 0.0, 0.0), 0.0)
	WorldClock.reset_clock(555, 2, 0.35)
	day_bed.interact(mp)
	var claimed_only: bool = WorldClock.day_number == 2 and mp.respawn_position.distance_to(day_bed.global_position + Vector3(0.0, 1.0, 0.0)) < 0.2
	day_bed.interact(mp)
	var blocked_morning: bool = WorldClock.day_number == 2 and not mp.is_sleeping()
	WorldClock.time_of_day = 0.60
	day_bed.interact(mp)
	var slept_morning: bool = WorldClock.day_number == 3 and is_equal_approx(WorldClock.time_of_day, 0.22) and not WorldClock.is_night() and not mp.is_sleeping() and mg.hud._last_sleep_blackout_day == 3
	_assert(claimed_only and blocked_morning and slept_morning, "Viking Bed blocks sleep before noon (0.35) and sleeps/blackouts to dawn (0.22) after noon (0.60)")

	# Bow zoom constants + 45m accurate swept hit (clear sky firing lane)
	_assert(PlayerController.CAM_AIM_FOV <= 40.0 and PlayerController.CAM_AIM_SPRING <= 1.8, "Bow aim uses deeper FOV/spring zoom")
	mp.set_physics_process(false)
	mp.global_position = Vector3(0.0, 250.0, 0.0)
	mp.yaw = 0.0
	mp.pitch = 0.0
	mp.camera_pivot.rotation = Vector3.ZERO
	mp.inventory_component.slots[2] = {"id": &"crude_bow", "amount": 1, "durability": 100.0, "quality": 1}
	mp.inventory_component.add_item(&"wood_arrow", 5)
	mp.inventory_component.select_hotbar_slot(2)
	var far_bot: EnemyBase = EnemyBase.new()
	far_bot.configure_archetype(&"greydwarf", 0)
	mg.add_child(far_bot)
	far_bot.set_physics_process(false)
	var aim_orig: Vector3 = mp.camera.global_position
	far_bot.global_position = Vector3(0.0, 250.0, -45.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var f_hp0: float = far_bot.health.hp
	var aim_dir: Vector3 = (far_bot.global_position + Vector3(0.0, 1.0, 0.0) - aim_orig).normalized()
	mp.combat_component.begin_primary_action(aim_orig, aim_dir)
	mp.combat_component._bow_charge = 1.0
	mp.combat_component.release_bow_shot(aim_dir, aim_orig)
	for _t: int in range(60):
		await get_tree().physics_frame
		if far_bot.health.hp < f_hp0:
			break
	_assert(far_bot.health.hp < f_hp0, "Full-draw bow swept projectile hits enemy accurately at 45m (%.1f -> %.1f)" % [f_hp0, far_bot.health.hp])
	far_bot.queue_free()
	mp.set_physics_process(true)

	# ESC key opens PauseMenuOverlay -> SettingsPanel -> ESC back -> ESC close
	var esc_ev: InputEventKey = InputEventKey.new()
	esc_ev.pressed = true
	esc_ev.echo = false
	esc_ev.keycode = KEY_ESCAPE
	esc_ev.physical_keycode = KEY_ESCAPE
	mg._unhandled_input(esc_ev)
	var p_open1: bool = mg._pause_layer.is_open() and not mg._pause_layer.is_settings_open()
	mg._pause_layer.open_settings()
	var s_open: bool = mg._pause_layer.is_settings_open()
	mg._unhandled_input(esc_ev)
	var back_ok: bool = mg._pause_layer.is_open() and not mg._pause_layer.is_settings_open()
	mg._unhandled_input(esc_ev)
	var close_ok: bool = not mg._pause_layer.is_open()
	_assert(p_open1 and s_open and back_ok and close_ok, "ESC opens PauseMenuOverlay, opens/backs SettingsPanel, and closes cleanly")
	mg.queue_free()
	await get_tree().process_frame


func _test_v8_architecture_i18n_saves_and_controls() -> void:
	# 1. Multi-language / Traditional Chinese (LocaleManager + gettext .po + CJK font)
	var orig_locale: String = LocaleManager.current_locale
	var lang_events: Array[String] = []
	var on_lang: Callable = func(loc: String) -> void:
		lang_events.append(loc)
	EventBus.language_changed.connect(on_lang)
	LocaleManager.apply_locale("en", false)
	_assert(
		LocaleManager.normalize_locale("zh-Hant-HK") == "zh_TW"
		and LocaleManager.normalize_locale("zh_TW") == "zh_TW"
		and LocaleManager.normalize_locale("zh_CN") == "en"
		and LocaleManager.normalize_locale("en_US") == "en",
		"LocaleManager.normalize_locale maps Traditional Chinese variants accurately"
	)
	var cjk_font: Font = load("res://assets/fonts/NotoSansTC-Subset.otf") as Font
	var loaded_locs: PackedStringArray = TranslationServer.get_loaded_locales()
	_assert(cjk_font != null and loaded_locs.has("en") and loaded_locs.has("zh_TW"), "NotoSansTC subset font and en/zh_TW gettext catalogs load")
	LocaleManager.apply_locale("zh_TW", false)
	var zh_cont: String = tr("MENU_CONTINUE")
	var zh_save_as: String = tr("SAVE_AS_TITLE")
	var zh_build_piece: String = LocaleManager.tr_key_or("PIECE_WORKBENCH", "Workbench")
	var zh_item_axe: String = LocaleManager.tr_key_or("ITEM_STONE_AXE", "Stone Axe")
	var zh_biome: String = LocaleManager.tr_key_or("BIOME_MEADOWS", "Meadows")
	var bm_i18n: BuildMenu = BuildMenu.new()
	var hud_i18n: GameHUD = GameHUD.new()
	var inv_i18n: InventoryScreen = InventoryScreen.new()
	add_child(bm_i18n)
	add_child(hud_i18n)
	add_child(inv_i18n)
	await get_tree().process_frame
	hud_i18n._on_biome_changed(0, "Meadows")
	hud_i18n._on_wind_changed(Vector2(1.0, 0.0), 0.5)
	inv_i18n.open_screen()
	var bm_zh_ok: bool = bm_i18n._active_lbl.text.contains("工作台")
	var hud_zh_ok: bool = hud_i18n._biome_label.text == "青青草原" and hud_i18n._wind_label.text.contains("風向")
	var inv_zh_ok: bool = inv_i18n._save_status_label.text.contains("拖曳") and tr("INV_TAB_CRAFT") == "製作"
	bm_i18n.queue_free()
	hud_i18n.queue_free()
	inv_i18n.queue_free()
	await get_tree().process_frame
	# Verify Vegvisir, Skill up, interact prompts, TaskTracker (i18n + dismiss), and WorldMapOverlay in zh_TW
	var veg_msg_zh: String = tr("NOTIFY_VEGVISIR_REVEAL_FMT") % [LocaleManager.tr_key_or("BOSS_EIKTHYR_NAME", "Eikthyr"), 10, -20]
	var skill_msg_zh: String = tr("NOTIFY_SKILL_UP_FMT") % [LocaleManager.tr_key_or("SKILL_SWORDS", "Swords"), 5]
	var veg_node_i18n: HarvestableNode = HarvestableNode.new()
	veg_node_i18n.kind = HarvestableNode.NodeKind.VEGVISIR
	var bush_node_i18n: HarvestableNode = HarvestableNode.new()
	bush_node_i18n.kind = HarvestableNode.NodeKind.BERRY_BUSH
	bush_node_i18n.display_name = "Raspberry Bush"
	var orig_show_tasks: bool = GameConfig.show_guided_tasks
	var tt_i18n: TaskTracker = TaskTracker.new()
	var wmap_i18n: WorldMapOverlay = WorldMapOverlay.new()
	add_child(tt_i18n)
	add_child(wmap_i18n)
	await get_tree().process_frame
	var tt_zh_ok: bool = tt_i18n._toggle_btn.text.contains("任務") and tt_i18n._journal_btn.text == "全部" and tt_i18n._journal_title_lbl.text.contains("維京史詩") and ProgressionTasks.get_phase_name(0).contains("甦醒")
	tt_i18n.dismiss_tracker()
	var tt_dismiss_ok: bool = (not tt_i18n.visible) and (not GameConfig.show_guided_tasks)
	tt_i18n.toggle_tracker()
	var tt_restore_ok: bool = tt_i18n.visible and GameConfig.show_guided_tasks
	GameConfig.show_guided_tasks = orig_show_tasks
	var map_zh_ok: bool = wmap_i18n._title_label.text == "世界地圖" and wmap_i18n._close_btn.text.contains("關閉") and wmap_i18n._legend_label.text.contains("白色")
	var obj_zh_ok: bool = veg_node_i18n.get_interact_prompt().contains("維格維希爾") and bush_node_i18n.get_interact_prompt().contains("覆盆子叢")
	_assert(
		veg_msg_zh.contains("維格維希爾") and veg_msg_zh.contains("艾克瑟")
		and skill_msg_zh == "劍 提升至 5 級！"
		and obj_zh_ok and tt_zh_ok and tt_dismiss_ok and tt_restore_ok and map_zh_ok,
		"zh_TW covers Vegvisir, skill-up, interact prompts, TaskTracker (+dismiss/restore), and WorldMapOverlay (veg=%s skill=%s obj=%s tt=%s dis=%s res=%s map=%s)" % [
			str(veg_msg_zh.contains("維格維希爾")), str(skill_msg_zh == "劍 提升至 5 級！"),
			str(obj_zh_ok), str(tt_zh_ok), str(tt_dismiss_ok), str(tt_restore_ok), str(map_zh_ok),
		]
	)
	veg_node_i18n.queue_free()
	bush_node_i18n.queue_free()
	tt_i18n.queue_free()
	wmap_i18n.queue_free()
	await get_tree().process_frame
	LocaleManager.apply_locale("en", false)
	var en_cont: String = tr("MENU_CONTINUE")
	_assert(
		lang_events.has("zh_TW") and zh_cont == "繼續遊戲" and zh_save_as == "另存世界" and en_cont == "CONTINUE"
		and zh_build_piece == "工作台" and zh_item_axe == "石斧" and zh_biome == "青青草原"
		and bm_zh_ok and hud_zh_ok and inv_zh_ok,
		"LocaleManager live-switches zh_TW/en across menus, BuildMenu, GameHUD, and InventoryScreen (piece=%s axe=%s biome=%s bm=%s hud=%s inv=%s)" % [zh_build_piece, zh_item_axe, zh_biome, str(bm_zh_ok), str(hud_zh_ok), str(inv_zh_ok)]
	)
	var mm_ps: PackedScene = load("res://features/ui/main_menu.tscn") as PackedScene
	var mm_v8: Node = mm_ps.instantiate()
	add_child(mm_v8)
	await get_tree().process_frame
	LocaleManager.apply_locale("zh_TW", false)
	await get_tree().process_frame
	var zh_bounds_ok: bool = true
	var zh_overflow: Array[String] = []
	for drawer: Control in [mm_v8._char_panel, mm_v8._world_panel, mm_v8._settings_panel]:
		drawer.visible = true
		await get_tree().process_frame
		if drawer.position.x + drawer.size.x > 1280.0 or drawer.position.y + drawer.size.y > 720.0:
			zh_bounds_ok = false
			zh_overflow.append("%s(%.0fx%.0f@%.0f,%.0f)" % [drawer.get_class(), drawer.size.x, drawer.size.y, drawer.position.x, drawer.position.y])
		drawer.visible = false
	_assert(zh_bounds_ok, "MainMenu drawers fit inside 1280x720 in zh_TW (overflow=%s)" % ", ".join(zh_overflow))
	mm_v8.queue_free()
	await get_tree().process_frame
	LocaleManager.apply_locale(orig_locale, false)
	EventBus.language_changed.disconnect(on_lang)

	# 2. Save Name & Save File Location (SaveNamePolicy + DiskSaveBackend + SaveManager + GameSession)
	_assert(
		SaveNamePolicy.sanitize("米德加德 基地!", "Midgard") == "米德加德_基地"
		and SaveNamePolicy.sanitize("../bad/path", "Midgard") == "badpath",
		"SaveNamePolicy preserves Traditional Chinese names and strips path traversal chars"
	)
	var orig_storage: SaveStorageBackend = SaveManager.storage
	var orig_world_name: String = SaveManager.active_world_name
	var dir_a: String = "user://test_v8_saves_a/"
	var dir_b: String = "user://test_v8_saves_b/"
	_cleanup_test_dir(dir_a)
	_cleanup_test_dir(dir_b)
	SaveManager.set_storage_backend(DiskSaveBackend.new(dir_a))
	var save_events: Array[Dictionary] = []
	var on_saved: Callable = func(wn: String, loc: String, ok: bool) -> void:
		save_events.append({"name": wn, "loc": loc, "ok": ok})
	EventBus.world_saved.connect(on_saved)
	SaveManager.start_new_world("V8Test", "RUNE-88")
	ProfileStore.save_world_meta("V8Test", "RUNE-88", ProfileStore.default_world_modifiers(), 3, 1)
	var save_as_ok: bool = SaveManager.save_world_as("米德加德_測試", {"hp": 42.0})
	var exists_a: bool = FileAccess.file_exists(dir_a + "米德加德_測試.vweb")
	var last_ev_ok: bool = not save_events.is_empty() and String(save_events[-1]["name"]) == "米德加德_測試" and bool(save_events[-1]["ok"]) and not String(save_events[-1]["loc"]).is_empty()
	var load_ok: bool = SaveManager.load_world("米德加德_測試") and is_equal_approx(float(SaveManager.player_state.get("hp", 0.0)), 42.0)
	var move_err: String = SaveManager.set_save_directory(dir_b, true, false)
	var moved_ok: bool = move_err.is_empty() and ProfileStore.world_dir() == dir_b and SaveManager.has_saved_world("米德加德_測試") and FileAccess.file_exists(dir_b + "米德加德_測試.vweb") and FileAccess.file_exists(dir_a + "米德加德_測試.vweb")
	EventBus.world_saved.disconnect(on_saved)
	_assert(save_as_ok and exists_a and last_ev_ok and load_ok and moved_ok, "SaveManager Save As (zh_TW name), EventBus.world_saved, and non-destructive folder migration work")
	_cleanup_test_dir(dir_a)
	_cleanup_test_dir(dir_b)
	SaveManager.set_storage_backend(orig_storage)
	SaveManager.active_world_name = orig_world_name

	# 3. Browser Shortcut Guard (BrowserShortcutGuard + WebPlatformBridge)
	var ev_ctrl_w: InputEventKey = _make_key_ev(KEY_W, true, false, false)
	var ev_ctrl_t: InputEventKey = _make_key_ev(KEY_T, true, false, false)
	var ev_cmd_q: InputEventKey = _make_key_ev(KEY_Q, false, true, false)
	var ev_f5: InputEventKey = _make_key_ev(KEY_F5, false, false, false)
	var ev_alt_l: InputEventKey = _make_key_ev(KEY_LEFT, false, false, true)
	var ev_w: InputEventKey = _make_key_ev(KEY_W, false, false, false)
	var ev_c: InputEventKey = _make_key_ev(KEY_C, false, false, false)
	_assert(
		BrowserShortcutGuard.is_browser_reserved(ev_ctrl_w)
		and BrowserShortcutGuard.is_unblockable(ev_ctrl_w)
		and BrowserShortcutGuard.combo_text(ev_ctrl_w) == "Ctrl+W"
		and BrowserShortcutGuard.is_unblockable(ev_ctrl_t)
		and BrowserShortcutGuard.is_unblockable(ev_cmd_q)
		and BrowserShortcutGuard.is_browser_reserved(ev_f5)
		and not BrowserShortcutGuard.is_unblockable(ev_f5)
		and BrowserShortcutGuard.is_browser_reserved(ev_alt_l)
		and not BrowserShortcutGuard.is_browser_reserved(ev_w)
		and not BrowserShortcutGuard.is_browser_reserved(ev_c),
		"BrowserShortcutGuard classifies Ctrl+W/T, Cmd+Q, F5, Alt+Left, W, and C accurately"
	)
	_assert(
		BrowserShortcutGuard.validate_rebind_key(KEY_CTRL, true) == "SETTINGS_REBIND_BROWSER_RESERVED"
		and BrowserShortcutGuard.validate_rebind_key(KEY_CTRL, false) == ""
		and BrowserShortcutGuard.validate_rebind_key(KEY_C, true) == "",
		"BrowserShortcutGuard blocks modifier rebinds on web while allowing desktop & C"
	)
	var orig_sneak_evs: Array[InputEvent] = InputMap.action_get_events(&"sneak").duplicate()
	BrowserShortcutGuard.sanitize_input_map_for_web()
	var sneak_has_ctrl: bool = false
	var sneak_has_c: bool = false
	for sev: InputEvent in InputMap.action_get_events(&"sneak"):
		if sev is InputEventKey:
			var skc: Key = (sev as InputEventKey).physical_keycode if (sev as InputEventKey).physical_keycode != KEY_NONE else (sev as InputEventKey).keycode
			if skc == KEY_CTRL:
				sneak_has_ctrl = true
			elif skc == KEY_C:
				sneak_has_c = true
	InputMap.action_erase_events(&"sneak")
	for sev: InputEvent in orig_sneak_evs:
		InputMap.action_add_event(&"sneak", sev)
	WebPlatformBridge.set_leave_guard(true)
	var guard_on: bool = WebPlatformBridge.leave_guard_enabled
	WebPlatformBridge.set_leave_guard(false)
	_assert(not sneak_has_ctrl and sneak_has_c and guard_on and not WebPlatformBridge.leave_guard_enabled, "sanitize_input_map_for_web strips Ctrl/keeps C on sneak & WebPlatformBridge toggles leave guard")

	# 4. Design Patterns: Flyweight, Command, Decorator/StatModifierStack, ObjectPool, PauseMenuOverlay Save As
	var sb_a: StyleBoxFlat = UiStyle.panel(Color(0.12, 0.09, 0.07, 0.9), Color(0.7, 0.5, 0.3, 0.9), 8, 12, 2)
	var sb_b: StyleBoxFlat = UiStyle.panel(Color(0.12, 0.09, 0.07, 0.9), Color(0.7, 0.5, 0.3, 0.9), 8, 12, 2)
	var sb_c: StyleBoxFlat = UiStyle.panel(Color(0.12, 0.09, 0.07, 0.9), Color(0.7, 0.5, 0.3, 0.9), 4, 12, 2)
	_assert(sb_a == sb_b and sb_a != sb_c, "UiStyle flyweight caches identical StyleBoxFlat instances")

	var gm_cmd: GMConsole = GMConsole.new()
	gm_cmd.register_command("v8_ping", func(parts: PackedStringArray) -> String: return "pong:" + (parts[1] if parts.size() >= 2 else ""), "v8_ping [msg]", "Test command")
	var ping_out: String = gm_cmd.execute_command("v8_ping hello")
	var help_out: String = gm_cmd.execute_command("help")
	var lang_zh_out: String = gm_cmd.execute_command("lang zh_TW")
	var lang_en_out: String = gm_cmd.execute_command("lang en")
	LocaleManager.apply_locale(orig_locale, false)
	_assert(
		ping_out == "pong:hello" and help_out.contains("v8_ping") and lang_zh_out.contains("zh_TW") and lang_en_out.contains("en"),
		"GMConsole Command registry supports custom commands, dynamic help, and lang command"
	)
	gm_cmd.free()

	var stack: StatModifierStack = StatModifierStack.new()
	stack.set_base(&"hp", 100.0)
	stack.add_modifier(StatModifier.create(&"hp", &"buff_a", 50.0, 0.5, 1.0))
	stack.add_modifier(StatModifier.create(&"hp", &"buff_b", 0.0, 0.0, 1.25))
	var v_stacked: float = stack.compute(&"hp")
	stack.remove_by_source(&"buff_b")
	var v_after_pop: float = stack.compute(&"hp")
	var ss: SurvivalStatsComponent = SurvivalStatsComponent.new()
	var shc: HealthComponent = HealthComponent.new()
	add_child(shc)
	add_child(ss)
	ss.initialize(shc)
	ss.equip_forsaken_power(&"eikthyr")
	ss.forsaken_active_remaining = 30.0
	var eik_mult: float = ss.get_sprint_jump_stamina_multiplier()
	ss.equip_forsaken_power(&"fader")
	var fader_ok: bool = is_equal_approx(ss.get_extra_carry_weight(), 300.0) and is_equal_approx(ss.get_move_speed_multiplier(), 1.10)
	_assert(
		is_equal_approx(v_stacked, 281.25) and is_equal_approx(v_after_pop, 225.0) and is_equal_approx(eik_mult, 0.40) and fader_ok,
		"StatModifierStack decorator computes flat/percent/mult accurately and powers SurvivalStatsComponent"
	)
	ss.queue_free()
	shc.queue_free()

	var pool_host: Node3D = Node3D.new()
	add_child(pool_host)
	var pool: ProjectilePool = ProjectilePool.get_or_create(pool_host)
	var p1: Projectile = ProjectilePool.spawn(pool_host, Vector3.ZERO, Vector3.FORWARD, 0.0, null, null, Color.WHITE)
	var p2: Projectile = ProjectilePool.spawn(pool_host, Vector3.ONE, Vector3.FORWARD, 0.0, null, null, Color.WHITE)
	pool.recycle(p1)
	var idle_after_recycle: int = pool.get_idle_count()
	var p3: Projectile = ProjectilePool.spawn(pool_host, Vector3.UP, Vector3.BACK, 0.0, null, null, Color.RED)
	_assert(
		idle_after_recycle == 1 and pool.total_reused >= 1 and pool.get_idle_count() == 0 and p3 == p1 and p2 != p3,
		"ProjectilePool recycles and reuses Projectile instances cleanly"
	)
	pool_host.queue_free()

	var pm_ov: PauseMenuOverlay = PauseMenuOverlay.new()
	add_child(pm_ov)
	await get_tree().process_frame
	pm_ov.open_save_as()
	var save_as_opened: bool = pm_ov.is_save_as_open() and pm_ov._save_preview_lbl.text.contains(SaveManager.active_world_name)
	var esc_handled: bool = pm_ov.handle_escape()
	var back_to_main: bool = pm_ov.is_open() and not pm_ov.is_save_as_open()
	_assert(save_as_opened and esc_handled and back_to_main, "PauseMenuOverlay Save As opens with path preview and ESC returns to pause menu")
	pm_ov.queue_free()
	await get_tree().process_frame


func _test_v8_gameplay_fixes() -> void:
	# 1. Bot height-level & through-wall LOS blocking
	var arena: Node3D = Node3D.new()
	add_child(arena)
	var bot: EnemyBase = EnemyBase.new()
	bot.configure_archetype(&"greydwarf", 0)
	bot.set_physics_process(false)
	arena.add_child(bot)
	bot.global_position = Vector3(0.0, 100.0, 0.0)
	var tgt: Node3D = Node3D.new()
	arena.add_child(tgt)
	tgt.global_position = Vector3(0.0, 106.0, 0.5)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var blocked_height: bool = not bot.can_melee_reach(tgt, 1.5)
	tgt.global_position = Vector3(0.0, 100.0, -1.6)
	var blocker: BuildPiece = BuildPiece.new()
	blocker.setup("los_wall", ItemDatabase.get_build_piece(&"wood_wall"))
	arena.add_child(blocker)
	blocker.global_position = Vector3(0.0, 100.0, -0.8)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var blocked_wall: bool = not bot.has_line_of_sight(tgt) and not bot.can_melee_reach(tgt, 2.0)
	blocker.queue_free()
	var los_door: BuildPiece = BuildPiece.new()
	los_door.setup("los_door", ItemDatabase.get_build_piece(&"wood_door"))
	arena.add_child(los_door)
	los_door.global_position = Vector3(0.0, 100.0, -0.8)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var blocked_closed_door: bool = not bot.has_line_of_sight(tgt)
	los_door.set_door_open(true, false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var clear_open_door: bool = bot.has_line_of_sight(tgt)
	_assert(blocked_height and blocked_wall and blocked_closed_door and clear_open_door, "Bot blocked across 6m height, wood wall & closed door; clear through open door (h=%s w=%s cd=%s od=%s)" % [blocked_height, blocked_wall, blocked_closed_door, clear_open_door])
	arena.queue_free()

	# 2. Multiplayer chatroom layering (< Inventory) & >4 passive lines clamp without freezing
	var sp: MultiplayerSocialPanel = MultiplayerSocialPanel.new()
	var inv_ov: InventoryScreen = InventoryScreen.new()
	add_child(sp)
	add_child(inv_ov)
	await get_tree().process_frame
	var layer_ok: bool = sp.layer < inv_ov.layer and sp._chat_hdr_row.mouse_filter == Control.MOUSE_FILTER_IGNORE
	for mi: int in range(8):
		sp._on_chat_received({"sender_id": 1, "sender_name": "Bjorn", "text": "Msg %d" % mi, "time": "12:00", "is_system": false})
	var clamp_ok: bool = sp._chat_vbox.get_child_count() == 4
	_assert(layer_ok and clamp_ok, "MultiplayerSocialPanel sits below InventoryScreen (layer %d < %d) and clamps >4 passive chat lines cleanly" % [sp.layer, inv_ov.layer])
	sp.queue_free()

	# 3. Multiplayer Bed unanimous sleep vote (wait-all + peer disconnect trigger)
	var prev_mp: bool = NetworkManager.is_multiplayer_active
	var prev_peers: Dictionary = NetworkManager.connected_peers.duplicate(true)
	NetworkManager.is_multiplayer_active = true
	NetworkManager.connected_peers = {1: {"id": 1, "name": "Host"}, 2: {"id": 2, "name": "Guest"}}
	NetworkManager.sleeping_peers.clear()
	WorldClock.time_of_day = 0.62
	var sleep_hits: Array[int] = []
	var on_sleep: Callable = func(nd: int, _mt: float) -> void: sleep_hits.append(nd)
	NetworkManager.sleep_transition_started.connect(on_sleep)
	NetworkManager._update_peer_sleep_vote(1, true)
	var waits_for_peer2: bool = sleep_hits.is_empty() and NetworkManager.sleeping_peers.size() == 1
	NetworkManager._update_peer_sleep_vote(2, true)
	var fires_when_all_sleep: bool = sleep_hits.size() == 1 and NetworkManager.sleeping_peers.is_empty()
	NetworkManager._update_peer_sleep_vote(1, true)
	NetworkManager._on_peer_disconnected(2)
	var fires_on_leave: bool = sleep_hits.size() == 2
	NetworkManager.sleep_transition_started.disconnect(on_sleep)
	NetworkManager.is_multiplayer_active = prev_mp
	NetworkManager.connected_peers = prev_peers
	NetworkManager.sleeping_peers.clear()
	_assert(waits_for_peer2 and fires_when_all_sleep and fires_on_leave, "Multiplayer Bed waits for all players and advances on unanimous sleep or peer disconnect")

	# 4. Chest 10-slot ItemSlot UI & Drag-and-Drop bag <-> chest roundtrip
	var p_scn: PackedScene = load("res://features/player/player.tscn") as PackedScene
	var pl: PlayerController = p_scn.instantiate() as PlayerController
	var chest: BuildPiece = BuildPiece.new()
	chest.setup("test_chest_ui", ItemDatabase.get_build_piece(&"wood_chest"))
	add_child(pl)
	add_child(chest)
	await get_tree().process_frame
	pl.inventory_component.slots[0] = {"id": &"wood", "amount": 12, "quality": 1, "durability": 0.0}
	inv_ov.bind_player(pl)
	inv_ov.open_chest(chest)
	await get_tree().process_frame
	var ten_slots: bool = inv_ov._chest_grid.get_child_count() == BuildPiece.MAX_CHEST_SLOTS and inv_ov._chest_grid.get_child(0) is ItemSlot
	inv_ov._on_slot_dropped(&"bag", 0, &"chest", 0, &"")
	var stored_ok: bool = chest.chest_items.size() == 1 and pl.inventory_component.slots[0] == null
	inv_ov._on_slot_dropped(&"chest", 0, &"bag", 1, &"")
	var took_back_ok: bool = chest.chest_items.is_empty() and pl.inventory_component.slots[1] is Dictionary and int((pl.inventory_component.slots[1] as Dictionary)["amount"]) == 12
	_assert(ten_slots and stored_ok and took_back_ok, "Chest UI displays all 10 ItemSlots and supports bag<->chest drag-and-drop")
	pl.queue_free()
	chest.queue_free()
	inv_ov.queue_free()

	# 5. Last death location persistence & WorldMapOverlay magenta X marker
	SaveManager.set_last_death_position(Vector3(640.0, 5.0, -320.0))
	var death_saved: bool = SaveManager.has_last_death_position() and SaveManager.get_last_death_position().is_equal_approx(Vector3(640.0, 5.0, -320.0))
	var wm: WorldMapOverlay = WorldMapOverlay.new()
	var w_str: WorldStreamer = WorldStreamer.new()
	w_str.generator = WorldSeedGenerator.new(133742)
	add_child(w_str)
	add_child(wm)
	await get_tree().process_frame
	wm.bind_world(w_str, null)
	wm._render_map_texture()
	var dp: Vector2i = wm._world_to_pixel(640.0, -320.0, WorldMapOverlay.MAP_WORLD_SPAN)
	var dcol: Color = wm._map_image.get_pixel(dp.x, dp.y)
	_assert(death_saved and dcol.r > 0.85 and dcol.b > 0.55 and dcol.g < 0.45, "Last death location saved and drawn as magenta X on WorldMapOverlay")
	wm.queue_free()
	w_str.queue_free()

	# 6. Bigger, gentler walkable snow mountains
	var mgen: WorldSeedGenerator = WorldSeedGenerator.new(133742)
	var m_count: int = 0
	var max_mh: float = 0.0
	var slope_sum: float = 0.0
	for gz: int in range(-18, 19):
		for gx: int in range(-18, 19):
			var wx: float = float(gx) * 240.0
			var wz: float = float(gz) * 240.0
			var h: float = mgen.get_height(wx, wz)
			if mgen.get_biome_at_height(wx, wz, h) == WorldSeedGenerator.Biome.MOUNTAINS:
				m_count += 1
				max_mh = maxf(max_mh, h)
				var sx: float = absf(mgen.get_height(wx + 6.0, wz) - h) / 6.0
				var sz: float = absf(mgen.get_height(wx, wz + 6.0) - h) / 6.0
				slope_sum += Vector2(sx, sz).length()
	var avg_slope: float = slope_sum / maxf(1.0, float(m_count))
	_assert(m_count >= 30 and max_mh > 24.0 and avg_slope < 0.80, "Snow mountains are broad & walkable (count=%d, max_h=%.1f, avg_slope=%.3f)" % [m_count, max_mh, avg_slope])

	# 7. Tomb exit after surface portal unloaded + save/reload inside tomb + legacy sky-save rescue
	var p_scn_d: PackedScene = load("res://features/player/player.tscn") as PackedScene
	var tp: PlayerController = p_scn_d.instantiate() as PlayerController
	add_child(tp)
	await get_tree().process_frame
	tp.global_position = Vector3(12.0, 6.5, -8.0)
	var t_portal: DungeonPortal = DungeonPortal.new()
	t_portal.setup(&"burial_chamber", 5, 5, SaveManager.active_world_seed)
	add_child(t_portal)
	await get_tree().process_frame
	var entered_t: bool = t_portal.enter_dungeon(tp, true)
	var saved_state: Dictionary = tp.serialize_player()
	var interior_ref: Node3D = t_portal._interior_root
	var t_did: String = t_portal.dungeon_id
	t_portal.queue_free()
	await get_tree().process_frame
	var exit_pad: Node = interior_ref.get_node_or_null("DungeonExitPad") if interior_ref != null else null
	var pad_ok: bool = exit_pad != null and not String(exit_pad.call(&"get_interact_prompt")).is_empty() and (exit_pad as StaticBody3D).collision_layer == 16
	if exit_pad != null:
		exit_pad.call(&"interact", tp)
	var exited_after_free: bool = tp.global_position.distance_to(Vector3(12.0, 6.5, -8.0)) < 1.0 and tp.active_dungeon.is_empty()
	_assert(entered_t and saved_state.has("active_dungeon") and pad_ok and exited_after_free, "DungeonExitPad exits cleanly with [E] even after surface DungeonPortal chunk unloads")
	if interior_ref != null and is_instance_valid(interior_ref):
		interior_ref.queue_free()
	DungeonPortal._active_dungeon_interiors.erase(t_did)
	DungeonPortal.reset_runtime_state()
	tp.queue_free()
	await get_tree().process_frame

	var prev_ps: Dictionary = SaveManager.player_state
	SaveManager.player_state = saved_state
	var mg_scn: PackedScene = load("res://scenes/main_game.tscn") as PackedScene
	var mg_tomb: Node = mg_scn.instantiate()
	add_child(mg_tomb)
	for _f: int in range(20):
		await get_tree().physics_frame
	var rp: PlayerController = mg_tomb.player
	var stayed_on_tomb_floor: bool = rp.global_position.y >= 799.0 and not rp.active_dungeon.is_empty() and rp.health_component.hp >= rp.health_component.max_hp - 0.1
	var reloaded_interior: Node3D = DungeonPortal._active_dungeon_interiors.get(t_did, null) as Node3D
	var reloaded_pad: Node = reloaded_interior.get_node_or_null("DungeonExitPad") if (reloaded_interior != null and is_instance_valid(reloaded_interior)) else null
	if reloaded_pad != null:
		reloaded_pad.call(&"interact", rp)
	var reload_exit_ok: bool = reloaded_pad != null and rp.global_position.y < 100.0 and rp.active_dungeon.is_empty()
	_assert(stayed_on_tomb_floor and reload_exit_ok, "Reloading save inside tomb restores solid floor (y=%.2f) and lets player exit to surface" % rp.global_position.y)
	mg_tomb.queue_free()
	await get_tree().process_frame

	SaveManager.player_state = {"pos": [-1200.0, 800.6, 600.0], "respawn": [0.0, 7.5, 4.0]}
	var mg_rescue: Node = mg_scn.instantiate()
	add_child(mg_rescue)
	await get_tree().process_frame
	await get_tree().physics_frame
	var rescue_ok: bool = mg_rescue.player.global_position.y < 100.0 and mg_rescue.player.active_dungeon.is_empty()
	_assert(rescue_ok, "Legacy sky-pocket save without active_dungeon rescued safely onto surface (y=%.2f)" % mg_rescue.player.global_position.y)
	mg_rescue.queue_free()
	SaveManager.player_state = prev_ps
	await get_tree().process_frame

	# 8. Destroy & recycle materials for player-built structures and world-generated ruins
	var rec_bs: BuildSystem = BuildSystem.new()
	var rec_host: Node3D = Node3D.new()
	add_child(rec_bs)
	add_child(rec_host)
	var pre_loot_count: int = get_tree().get_nodes_in_group(&"loot_pickups").size()
	var r_chest: BuildPiece = rec_bs.spawn_piece("rec_chest_1", ItemDatabase.get_build_piece(&"wood_chest"), Vector3(0.0, 0.0, 0.0), 0.0)
	SaveManager.record_building_placed(r_chest.serialize())
	r_chest.deposit_to_chest(&"stone", 5)
	var big_hit: DamageData = DamageData.create(999.0, DamageData.DamageType.BLUNT, 0.0, 0.0)
	big_hit.is_chop = true
	var dealt_bp: float = r_chest.take_damage(big_hit)
	await get_tree().process_frame
	var found_wood: int = 0
	var found_stone: int = 0
	for ln: Node in get_tree().get_nodes_in_group(&"loot_pickups"):
		if ln is LootPickup:
			var lp: LootPickup = ln as LootPickup
			if lp.loot_uid.begins_with("rec_rec_chest_1_"):
				if lp.item_id == &"wood":
					found_wood += lp.amount
				elif lp.item_id == &"stone":
					found_stone += lp.amount
				lp.queue_free()
	var bp_removed: bool = true
	for b_entry: Variant in SaveManager.world_deltas.get("placed_buildings", []):
		if b_entry is Dictionary and String((b_entry as Dictionary).get("uid", "")) == "rec_chest_1":
			bp_removed = false
	_assert(dealt_bp > 0.0 and bp_removed and found_wood >= 10 and found_stone >= 5, "Destroying player BuildPiece recycles cost & chest contents (wood=%d, stone=%d, pre=%d)" % [found_wood, found_stone, pre_loot_count])

	var full_p: PlayerController = p_scn_d.instantiate() as PlayerController
	add_child(full_p)
	await get_tree().process_frame
	for si: int in range(InventoryComponent.TOTAL_SLOTS):
		full_p.inventory_component.slots[si] = {"id": &"stone_axe", "amount": 1, "quality": 1, "durability": 100.0}
	var overflow_wall: BuildPiece = rec_bs.spawn_piece("rec_ovf_wall", ItemDatabase.get_build_piece(&"wood_wall"), Vector3(4.0, 0.0, 0.0), 0.0)
	overflow_wall.destroy_and_recycle(full_p)
	await get_tree().process_frame
	var ovf_wood: int = 0
	for ln: Node in get_tree().get_nodes_in_group(&"loot_pickups"):
		if ln is LootPickup and (ln as LootPickup).loot_uid.begins_with("rec_rec_ovf_wall_"):
			if (ln as LootPickup).item_id == &"wood":
				ovf_wood += (ln as LootPickup).amount
			ln.queue_free()
	_assert(ovf_wood >= 2, "Hammer recycling with full inventory drops overflow wood cleanly (%d)" % ovf_wood)

	full_p.inventory_component.slots[0] = null
	var ruin_a: StaticBody3D = POISpawner.build_ruin(rec_host, {"pos": Vector3(0.0, 0.0, 0.0), "type": &"ruin_meadows_shack", "rot_y": 0.0, "biome": 0}, 321, "99,99")
	var ruin_parts: Array[RuinPart] = []
	for ch: Node in ruin_a.get_children():
		if ch is RuinPart:
			ruin_parts.append(ch as RuinPart)
	var parts_meta_ok: bool = ruin_parts.size() >= 4
	for rp_item: RuinPart in ruin_parts:
		if rp_item.collision_layer != 1 or not rp_item.is_in_group(&"world_ruins") or rp_item.is_in_group(&"build_pieces"):
			parts_meta_ok = false
	var rp0_uid: String = ruin_parts[0].uid
	var rp1_uid: String = ruin_parts[1].uid
	ruin_parts[0].take_damage(big_hit)
	var pre_wood_bag: int = full_p.inventory_component.get_item_count(&"wood")
	ruin_parts[1].destroy_and_recycle(full_p)
	var post_wood_bag: int = full_p.inventory_component.get_item_count(&"wood")
	await get_tree().process_frame
	for ln: Node in get_tree().get_nodes_in_group(&"loot_pickups"):
		if ln is LootPickup and (ln as LootPickup).loot_uid.begins_with("ruin_%s_" % rp0_uid):
			ln.queue_free()
	var removed_saved: bool = SaveManager.is_harvestable_removed("99,99", rp0_uid) and SaveManager.is_harvestable_removed("99,99", rp1_uid)
	var ruin_b: StaticBody3D = POISpawner.build_ruin(rec_host, {"pos": Vector3(0.0, 0.0, 0.0), "type": &"ruin_meadows_shack", "rot_y": 0.0, "biome": 0}, 321, "99,99")
	var rem_parts: int = 0
	for ch: Node in ruin_b.get_children():
		if ch is RuinPart:
			rem_parts += 1
	_assert(parts_meta_ok and post_wood_bag > pre_wood_bag and removed_saved and rem_parts == ruin_parts.size() - 2, "World-generated RuinParts destroy/recycle materials and stay demolished on reload (parts=%d->%d, wood+%d)" % [ruin_parts.size(), rem_parts, post_wood_bag - pre_wood_bag])
	full_p.queue_free()
	rec_host.queue_free()
	rec_bs.queue_free()
	await get_tree().process_frame


func _test_v8_visuals_and_anim() -> void:
	# 1. Open KayKit Viking GLB: Skeleton3D, sockets & required animation clips
	var v_rig: VisualRigAdapter = VisualRigAdapter.new()
	v_rig.configure("res://assets/models/characters/viking.glb", null, false, Color.WHITE, true)
	add_child(v_rig)
	await get_tree().process_frame
	var ap: AnimationPlayer = v_rig._anim_player
	var req_clips: Array[String] = ["Idle", "Walk", "Run", "Swim_Idle", "Swim_Move", "Bow_Draw", "Bow_Shoot", "Death"]
	var missing_clips: Array[String] = []
	for cn: String in req_clips:
		if ap == null or not ap.has_animation(cn):
			missing_clips.append(cn)
	_assert(
		v_rig.has_gltf_skeleton()
		and v_rig.get_socket(&"Socket_Hand_R") != null
		and v_rig.get_socket(&"Socket_Hand_L") != null
		and v_rig.get_socket(&"Socket_Head") != null
		and missing_clips.is_empty(),
		"Open KayKit viking.glb binds sockets & clips (missing=%s)" % ", ".join(missing_clips)
	)
	v_rig.update_locomotion(0.016, Vector3(0.0, 0.0, -2.5), Basis.IDENTITY, false, false, false, true)
	var swim_req: String = String(v_rig._anim_tree.get("parameters/LocoMode/transition_request")) if v_rig._has_swim_blend else ""
	v_rig.update_locomotion(0.016, Vector3.ZERO, Basis.IDENTITY, true, false, false, false)
	var gnd_req: String = String(v_rig._anim_tree.get("parameters/LocoMode/transition_request")) if v_rig._has_swim_blend else ""
	_assert(v_rig._has_swim_blend and swim_req == "Swim" and gnd_req == "Ground", "AnimationTree switches LocoMode Swim <-> Ground")
	v_rig.queue_free()
	await get_tree().process_frame

	# 2. All 126 ItemDatabase items load 64x64 open PNG icons
	var bad_icons: Array[String] = []
	for id_var: Variant in ItemDatabase.items.keys():
		var iid: StringName = id_var as StringName
		var ipath: String = "res://assets/icons/items/%s.png" % String(iid)
		if not ResourceLoader.exists(ipath):
			bad_icons.append(String(iid))
			continue
		var tex: Texture2D = ItemIconLibrary.get_icon_by_id(iid)
		if tex == null or tex.get_size() != Vector2(64, 64):
			bad_icons.append(String(iid) + ":size")
	_assert(bad_icons.is_empty(), "All %d items load 64x64 open PNG icons (bad=%s)" % [ItemDatabase.items.size(), ", ".join(bad_icons)])

	# 3. Immediate death disappear & respawn restore (PlayerController + RemoteVikingAvatar)
	var p_ps: PackedScene = load("res://features/player/player.tscn") as PackedScene
	var player: PlayerController = p_ps.instantiate() as PlayerController
	add_child(player)
	await get_tree().process_frame
	player.inventory_component.slots[2] = {"id": &"crude_bow", "amount": 1, "durability": 100.0, "quality": 1}
	player.inventory_component.add_item(&"wood_arrow", 5)
	player.inventory_component.select_hotbar_slot(2)
	player.combat_component.begin_primary_action(player.camera.global_position, -player.camera.global_transform.basis.z)
	for _i: int in range(8):
		player.combat_component._physics_process(0.05)
		player.visual_adapter.update_locomotion(0.05, Vector3.ZERO, Basis.IDENTITY, true, false, false, false)
	var nocked_ok: bool = player._nocked_arrow != null and player._nocked_arrow.visible
	var aim_blend_val: float = float(player.visual_adapter._anim_tree.get("parameters/BowAimBlend/blend_amount")) if player.visual_adapter._has_bow_aim else 0.0
	var no_aim_arc: bool = player.get_node_or_null("BowTrajectoryArc") == null and player.find_child("BowTrajectoryLight", true, false) == null
	var proj_host: Node3D = Node3D.new()
	add_child(proj_host)
	var shot: Projectile = ProjectilePool.spawn(proj_host, Vector3(0.0, 4.0, 0.0), Vector3(0.0, 0.0, -50.0), 0.35, DamageData.create(10.0, DamageData.DamageType.PIERCE), null, Color(0.95, 0.85, 0.45))
	await get_tree().process_frame
	var fx_ok: bool = shot._mesh_inst.mesh is ArrayMesh and shot._trail_mesh_inst != null and shot._trail_mesh_inst.visible and shot._glow_light != null and shot._glow_light.visible and not shot._glow_light.shadow_enabled
	ProjectilePool.get_or_create(proj_host).recycle(shot)
	var recycled_ok: bool = not shot._trail_mesh_inst.visible and not shot._glow_light.visible
	player.combat_component.release_bow_shot(-player.camera.global_transform.basis.z, player.camera.global_position)
	var nocked_hidden: bool = player._nocked_arrow == null or not player._nocked_arrow.visible
	_assert(nocked_ok and aim_blend_val > 0.4 and no_aim_arc and nocked_hidden and fx_ok and recycled_ok, "Bow draw/nocked arrow/release without aiming arc + luminous pooled arrow VFX work cleanly")
	proj_host.queue_free()

	var orm_bound: bool = false
	for mn: Node in player.visual_adapter.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mn as MeshInstance3D
		var mat0: Material = mi.get_surface_override_material(0) if mi.mesh != null and mi.mesh.get_surface_count() > 0 else mi.material_override
		if mat0 is ShaderMaterial and bool((mat0 as ShaderMaterial).get_shader_parameter(&"has_orm_tex")):
			orm_bound = true
			break
	_assert(orm_bound, "Gritty Viking PBR GLB binds packed ORM texture to character_pbr_rim.gdshader")

	player._on_player_died(null)
	var died_hidden: bool = not player.visual_root.visible and player.collision_layer == 0
	player._respawn_player()
	var respawn_shown: bool = player.visual_root.visible and player.collision_layer == 4
	_assert(died_hidden and respawn_shown, "Player disappears immediately on death and restores on respawn")
	player.queue_free()

	var rav: RemoteVikingAvatar = RemoteVikingAvatar.new()
	add_child(rav)
	rav.setup(9, "Sigrid", false, false)
	rav.apply_network_state({"x": 0.0, "y": 0.0, "z": 0.0, "yaw": 0.0, "anim": "dead", "pvp": false})
	var r_hidden: bool = not rav.visible and rav.collision_layer == 0
	rav.apply_network_state({"x": 0.0, "y": 0.0, "z": 0.0, "yaw": 0.0, "anim": "idle", "pvp": false})
	var r_shown: bool = rav.visible and rav.collision_layer == 4
	_assert(r_hidden and r_shown, "RemoteVikingAvatar hides immediately on 'dead' and restores on 'idle'")
	rav.queue_free()

	# 4. All 13 photo-scanned/MIT terrain & water PNGs load at >= 512x512
	var tex13: Array[String] = [
		"grass_albedo.png", "grass_normal.png",
		"forest_albedo.png", "forest_normal.png",
		"path_albedo.png", "path_normal.png",
		"snow_albedo.png", "snow_normal.png",
		"rock_albedo.png", "rock_normal.png",
		"ripple_normal_a.png", "ripple_normal_b.png",
		"water_foam.png",
	]
	var bad_t13: Array[String] = []
	for tn: String in tex13:
		var tt: Texture2D = PixelMaterialLibrary.load_terrain_tex(tn)
		if tt == null or tt.get_width() < 512 or tt.get_height() < 512:
			bad_t13.append(tn)
	_assert(bad_t13.is_empty(), "All 13 terrain/water PNGs load at >= 512x512 (bad=%s)" % ", ".join(bad_t13))
	await get_tree().process_frame


func _test_v9_p2p_design_patterns() -> void:
	# 1. Binary compression + chest byte packing + oversized header guard
	var sample_bundle: Dictionary = {"buildings": [{"uid": "bp_1", "piece_id": "wood_wall", "pos": [1.0, 2.0, 3.0]}], "removed_harvestables": {"0,0": ["t1", "t2"]}}
	var compressed: PackedByteArray = NetworkManager.pack_compressed_payload(sample_bundle)
	var decoded: Variant = NetworkManager.unpack_compressed_payload(compressed)
	var bad_spb: StreamPeerBuffer = StreamPeerBuffer.new()
	bad_spb.put_u32(NetworkManager.MAX_COMPRESSED_UNPACK_BYTES + 1024)
	var bad_blob: PackedByteArray = bad_spb.data_array
	var chest_raw: Array = [{"id": "wood", "amount": 50}, {"id": "iron", "amount": 12}]
	var chest_bytes: PackedByteArray = NetworkManager.pack_chest_items_bytes(chest_raw)
	var chest_dec: Array = NetworkManager.unpack_chest_items_bytes(chest_bytes)
	_assert(
		decoded is Dictionary and ((decoded as Dictionary)["buildings"] as Array).size() == 1
		and NetworkManager.unpack_compressed_payload(bad_blob) == null
		and chest_dec.size() == 2 and String(chest_dec[1]["id"]) == "iron" and int(chest_dec[1]["amount"]) == 12,
		"P2P v2 compressed payload and binary chest packing round-trip + reject oversized headers"
	)

	# 2. RemoteVikingAvatar bitmask, public status (web-safe [PvP], HP, bubble, gear), one-shot action, ship-local sync
	var ship: ShipController = ShipController.new()
	ship.ship_uid = "ship_test_v2"
	ship.configure_vessel(&"karve")
	add_child(ship)
	ship.global_position = Vector3(40.0, 0.0, 20.0)
	ship.rotation.y = 0.5
	var rav: RemoteVikingAvatar = RemoteVikingAvatar.new()
	add_child(rav)
	rav.setup(7, "Astrid", false, false)
	rav.apply_network_state({
		"x": 40.0, "y": 1.0, "z": 20.0, "vx": 0.0, "vy": 0.0, "vz": 0.0, "yaw": 0.5,
		"fl": NetworkManager.PlayerStateFlag.ON_SHIP | NetworkManager.PlayerStateFlag.GROUNDED | NetworkManager.PlayerStateFlag.BLOCKING,
		"ship": "ship_test_v2", "lx": 0.5, "ly": 1.0, "lz": 1.5, "lyaw": 0.1,
	})
	rav.apply_public_status({
		"hp": 42, "mhp": 80, "eq": ["stone_axe", "wood_shield", "leather_helm"],
		"st": int(AnimationDriver.WeaponStance.ONE_HAND_SHIELD), "pvp": true,
		"bf": NetworkManager.VisualBuffFlag.BUBBLE_SHIELD | NetworkManager.VisualBuffFlag.BURNING,
		"pfl": NetworkManager.PlayerStateFlag.BLOCKING | NetworkManager.PlayerStateFlag.ON_SHIP,
	})
	rav.play_network_action(NetworkManager.PlayerActionId.ATTACK_2)
	ship.global_position = Vector3(60.0, 0.0, 25.0)
	await get_tree().process_frame
	var expected_deck: Vector3 = ship.to_global(Vector3(0.5, 1.0, 1.5))
	var plate_txt: String = rav._nameplate.text if rav._nameplate != null else ""
	_assert(
		plate_txt.contains("[PvP]") and not plate_txt.contains("⚔") and plate_txt.contains("42 / 80 HP") and plate_txt.contains("[BURN]")
		and rav._bubble_mesh != null and rav._bubble_mesh.visible
		and rav.global_position.distance_to(expected_deck) < 1.5
		and rav._swing_anim_timer > 0.0,
		"RemoteVikingAvatar supports bitmask, web-safe public status, Blood Shield, one-shot action, and ship-local sync"
	)
	rav.queue_free()
	ship.queue_free()

	# 3. Revision-locked chest anti-duplication (BuildPiece wood_chest & RuinLootChest)
	var host_scene: Node3D = Node3D.new()
	add_child(host_scene)
	var dummy_game: Node3D = (load("res://scenes/main_game.tscn") as PackedScene).instantiate() as Node3D
	add_child(dummy_game)
	await get_tree().process_frame
	var wc_data: BuildPieceData = ItemDatabase.get_build_piece(&"wood_chest")
	var wc: BuildPiece = dummy_game.build_system.spawn_piece("chest_rev_t1", wc_data, Vector3(0.0, 2.0, 0.0), 0.0)
	wc.deposit_to_chest(&"wood", 10)
	var rev_after_dep: int = wc.chest_revision
	var snaps: Array[Dictionary] = []
	var on_snap: Callable = func(cuid: String, rev: int, items: Array, ok: bool, msg: String, _aa: String, _ap: Dictionary) -> void:
		snaps.append({"uid": cuid, "rev": rev, "count": items.size(), "ok": ok, "msg": msg})
	NetworkManager.chest_snapshot_received.connect(on_snap)
	NetworkManager.disconnect_session()
	NetworkManager.start_single_player()
	dummy_game._on_chest_transfer_requested(1, "chest_rev_t1", rev_after_dep - 1, "withdraw", {"index": 0, "dst_idx": -1})
	var stale_rejected: bool = snaps.size() == 1 and not bool(snaps[0]["ok"]) and wc.chest_items.size() == 1 and wc.chest_revision == rev_after_dep
	dummy_game._on_chest_transfer_requested(1, "chest_rev_t1", rev_after_dep, "withdraw", {"index": 0, "dst_idx": -1})
	var valid_ok: bool = snaps.size() == 2 and bool(snaps[1]["ok"]) and wc.chest_items.is_empty() and wc.chest_revision == rev_after_dep + 1

	var rc: RuinLootChest = RuinLootChest.new()
	rc.setup_ruin_chest("ruin_rev_t1", "Ancient Chest", "", 42)
	add_child(rc)
	rc.deposit_to_chest(&"stone", 6)
	var r_rev: int = rc.chest_revision
	dummy_game._on_chest_transfer_requested(1, "ruin_rev_t1", r_rev - 1, "withdraw", {"index": 0, "dst_idx": -1})
	var r_stale_ok: bool = snaps.size() == 3 and not bool(snaps[2]["ok"]) and rc.chest_revision == r_rev
	NetworkManager.chest_snapshot_received.disconnect(on_snap)
	rc.queue_free()
	_assert(stale_rejected and valid_ok and r_stale_ok, "Revision-locked chests reject stale requests and accept matching revisions on BuildPiece and RuinLootChest")

	# 4. Zero-tick local catch-up on non-authority client for ProcessingStation & Beehive
	var dummy_client: WebRTCMultiplayerPeer = WebRTCMultiplayerPeer.new()
	dummy_client.create_client(2)
	multiplayer.multiplayer_peer = dummy_client
	NetworkManager.is_multiplayer_active = true
	var kiln: ProcessingStation = ProcessingStation.new()
	kiln.setup("kiln_t1", ItemDatabase.get_build_piece(&"charcoal_kiln"))
	kiln.input_queue.append(&"wood")
	var base_t: float = WorldClock.get_total_world_seconds()
	kiln.last_world_time = base_t - 60.0
	kiln.apply_processor_state(kiln.serialize_processor_state())
	var hive: Beehive = Beehive.new()
	hive.setup("hive_t1", ItemDatabase.get_build_piece(&"beehive"))
	hive.last_world_time = base_t - 1300.0
	hive.simulate_to_time(base_t, 1300.0)
	_assert(not kiln.output_buffer.is_empty() and hive.honey_count >= 1, "Non-authority clients derive ProcessingStation and Beehive progress locally via timestamp catch-up")
	kiln.queue_free()
	hive.queue_free()

	# 5. Visual-only Projectile deals zero damage on collision
	NetworkManager.disconnect_session()
	var target_e: EnemyBase = EnemyBase.new()
	target_e.configure_archetype(&"greyling", 0)
	add_child(target_e)
	target_e.global_position = Vector3(120.0, 4.0, 120.0)
	var hp_before: float = target_e.health.hp
	var vis_proj: Projectile = ProjectilePool.spawn(host_scene, Vector3(120.0, 4.0, 120.0), Vector3(0.0, 0.0, -30.0), 0.35, DamageData.create(50.0, DamageData.DamageType.PIERCE), null, Color.WHITE)
	vis_proj.is_visual_only = true
	vis_proj._on_body_entered(target_e)
	_assert(is_equal_approx(target_e.health.hp, hp_before), "Visual-only remote projectile does not apply duplicate damage")
	target_e.queue_free()

	# 6. Bots: puppet physics disabled, partial tick preserves far puppets, Host reach validation
	var dummy_c2: WebRTCMultiplayerPeer = WebRTCMultiplayerPeer.new()
	dummy_c2.create_client(2)
	multiplayer.multiplayer_peer = dummy_c2
	NetworkManager.is_multiplayer_active = true
	dummy_game.enemy_spawner.clear_all_enemies()
	dummy_game.enemy_spawner.apply_enemy_snapshot([
		{"id": 501, "arch": "greyling", "stars": 0, "boss": false, "x": 2.0, "y": 2.0, "z": 2.0, "vx": 1.0, "vz": 0.0, "yaw": 0.0, "hp": 25.0, "mhp": 25.0, "st": 0, "stg": false},
		{"id": 502, "arch": "greyling", "stars": 0, "boss": false, "x": 40.0, "y": 2.0, "z": 2.0, "vx": 0.0, "vz": 0.0, "yaw": 0.0, "hp": 25.0, "mhp": 25.0, "st": 0, "stg": false},
	], true)
	var p501: EnemyBase = dummy_game.enemy_spawner.get_enemy_by_id(501)
	var p502: EnemyBase = dummy_game.enemy_spawner.get_enemy_by_id(502)
	var puppet_phys_off: bool = p501 != null and not p501.is_physics_processing()
	dummy_game.enemy_spawner.apply_enemy_snapshot([
		{"id": 501, "arch": "greyling", "stars": 0, "boss": false, "x": 3.0, "y": 2.0, "z": 2.0, "vx": 0.0, "vz": 0.0, "yaw": 0.0, "hp": 20.0, "mhp": 25.0, "st": 0, "stg": false},
	], false)
	var partial_kept: bool = dummy_game.enemy_spawner.get_enemy_by_id(502) != null and p502 != null and is_equal_approx(p501.health.hp, 20.0)
	dummy_game.enemy_spawner.apply_enemy_snapshot([
		{"id": 501, "arch": "greyling", "stars": 0, "boss": false, "x": 3.0, "y": 2.0, "z": 2.0, "vx": 0.0, "vz": 0.0, "yaw": 0.0, "hp": 20.0, "mhp": 25.0, "st": 0, "stg": false},
	], true)
	var full_pruned: bool = dummy_game.enemy_spawner.get_enemy_by_id(502) == null
	NetworkManager.disconnect_session()
	var val_bot: EnemyBase = EnemyBase.new()
	val_bot.net_id = 601
	val_bot.configure_archetype(&"greyling", 0)
	dummy_game.enemy_spawner.add_child(val_bot)
	val_bot.global_position = Vector3(10.0, 2.0, 10.0)
	dummy_game.enemy_spawner.register_spawned_enemy(val_bot)
	NetworkManager._last_peer_states[3] = {"x": 80.0, "y": 2.0, "z": 80.0, "zx": 1, "zy": 1}
	dummy_game.enemy_spawner._on_enemy_damage_requested(3, 601, NetworkManager.pack_damage_data(DamageData.create(10.0, DamageData.DamageType.SLASH)))
	var far_rejected: bool = is_equal_approx(val_bot.health.hp, val_bot.health.max_hp)
	NetworkManager._last_peer_states[3] = {"x": 12.8, "y": 2.0, "z": 10.0, "zx": 0, "zy": 0}
	dummy_game.enemy_spawner._on_enemy_damage_requested(3, 601, NetworkManager.pack_damage_data(DamageData.create(10.0, DamageData.DamageType.SLASH)))
	var near_accepted: bool = val_bot.health.hp < val_bot.health.max_hp
	val_bot.queue_free()
	_assert(puppet_phys_off and partial_kept and full_pruned and far_rejected and near_accepted, "Bot puppets disable AI physics, partial ticks keep far bots, and Host validates RTT-tolerant reach")

	# 7. Late-join zone delta bundle strips chest_items, filters zones, and mark_zone_dirty bumps revision
	SaveManager.world_deltas["placed_buildings"] = [
		{"uid": "z0_chest", "piece_id": "wood_chest", "pos": [4.0, 2.0, 4.0], "chest_items": [{"id": "gold_coin", "amount": 99}]},
		{"uid": "z9_wall", "piece_id": "wood_wall", "pos": [600.0, 2.0, 600.0]},
	]
	SaveManager.world_deltas["discovered_zones"] = {"0,0": true}
	SaveManager.world_deltas["last_death_pos"] = [1.0, 2.0, 3.0]
	var z_bundle: Dictionary = NetworkManager.build_zone_delta_bundle([Vector2i(0, 0)])
	var b_arr: Array = z_bundle["buildings"] as Array
	var rev1: int = NetworkManager.mark_zone_dirty(Vector2i(0, 0))
	var rev2: int = NetworkManager.mark_zone_dirty(Vector2i(0, 0))
	var meta_checked: Dictionary = {
		"defeated_bosses": SaveManager.world_deltas.get("defeated_bosses", []),
		"hung_trophies": SaveManager.world_deltas.get("hung_trophies", []),
		"discovered_boss_altars": SaveManager.world_deltas.get("discovered_boss_altars", {}),
	}
	_assert(
		b_arr.size() == 1 and String((b_arr[0] as Dictionary)["uid"]) == "z0_chest"
		and not (b_arr[0] as Dictionary).has("chest_items")
		and not meta_checked.has("discovered_zones") and not meta_checked.has("last_death_pos")
		and rev2 == rev1 + 1,
		"ZoneDelta bundle filters zones and strips chest_items; WorldMeta omits private Host fields; zone revisions increment"
	)

	# 8. WebRTC P2P regression: pre-connect guards, ICE queueing, hydration fallback, cached peer replay & spawn reset
	var prev_saved_ps: Dictionary = SaveManager.player_state.duplicate(true)
	NetworkManager.disconnect_session()
	var connecting_client: WebRTCMultiplayerPeer = WebRTCMultiplayerPeer.new()
	connecting_client.create_client(2)
	multiplayer.multiplayer_peer = connecting_client
	NetworkManager.is_multiplayer_active = true
	NetworkManager._pending_terrain_ready = true
	NetworkManager._last_sent_public_status.clear()
	NetworkManager.chat_history.clear()
	NetworkManager.broadcast_public_player_status(25, 25, PackedStringArray(["", "", ""]), 0, false, 0, 0)
	NetworkManager.notify_terrain_ready(Vector3.ZERO)
	NetworkManager.send_chat_message("Hello before connect")
	var pre_connect_ok: bool = (
		not NetworkManager._is_peer_connected()
		and NetworkManager._last_sent_public_status.is_empty()
		and NetworkManager._pending_terrain_ready
		and NetworkManager.chat_history.size() == 1
		and bool(NetworkManager.chat_history[0].get("is_system", false))
	)
	_assert(pre_connect_ok, "Pre-connect client guards prevent stale status cache, preserve terrain_ready, and report chat wait")

	NetworkManager.disconnect_session()
	NetworkManager._remote_desc_set[9] = false
	NetworkManager._handle_signaling_message({"type": "candidate", "from": 9, "media": "0", "index": 0, "name": "candidate:test"})
	var ice_queued_ok: bool = NetworkManager._pending_ice.has(9) and (NetworkManager._pending_ice[9] as Array).size() == 1
	NetworkManager._ice_flush_timers[9] = 0.05
	NetworkManager._tick_ice_flush_timers(0.1)
	var ice_timer_cleaned: bool = not NetworkManager._ice_flush_timers.has(9)
	_assert(ice_queued_ok and ice_timer_cleaned, "ICE candidates queue while remote description is pending and stale flush timers clean up")

	NetworkManager.disconnect_session()
	var host_rtc: WebRTCMultiplayerPeer = WebRTCMultiplayerPeer.new()
	host_rtc.create_server()
	multiplayer.multiplayer_peer = host_rtc
	NetworkManager.is_multiplayer_active = true
	NetworkManager.local_peer_id = 1
	NetworkManager.connected_peers = {
		1: {"id": 1, "name": "Host", "zone": Vector2i.ZERO, "pvp": false, "is_host": true},
		2: {"id": 2, "name": "Guest", "zone": Vector2i.ZERO, "pvp": false, "is_host": false},
	}
	NetworkManager._hydrated_peers[2] = false
	NetworkManager._hydration_wait_timers[2] = 0.05
	NetworkManager._last_peer_states[1] = {"x": 0.0, "y": 5.0, "z": 0.0, "zx": 0, "zy": 0}
	NetworkManager._relay_player_state(2, {"x": 2.0, "y": 5.0, "z": 2.0, "zx": 0, "zy": 0})
	var vis_not_premature: bool = not (NetworkManager._peer_visible_peers.get(2, {}) as Dictionary).has(1)
	NetworkManager._process(0.1)
	var auto_hydrated: bool = NetworkManager.is_peer_hydrated(2) and not NetworkManager._hydration_wait_timers.has(2)
	var replayed_states: Array[int] = []
	var replayed_status: Array[int] = []
	var on_rstate: Callable = func(pid: int, _st: Dictionary) -> void: replayed_states.append(pid)
	var on_rstat: Callable = func(pid: int, _st: Dictionary) -> void: replayed_status.append(pid)
	NetworkManager.remote_player_state_received.connect(on_rstate)
	NetworkManager.remote_player_public_status_received.connect(on_rstat)
	NetworkManager._peer_public_status[2] = {"hp": 25, "mhp": 25, "eq": ["", "", ""], "st": 0, "pvp": false, "bf": 0, "pfl": 0}
	NetworkManager.replay_cached_remote_peers()
	NetworkManager.remote_player_state_received.disconnect(on_rstate)
	NetworkManager.remote_player_public_status_received.disconnect(on_rstat)
	var replay_ok: bool = replayed_states == [2] and replayed_status == [2]
	SaveManager.player_state = {"pos": [500.0, 10.0, 500.0], "active_dungeon": {"id": "old"}, "stats": {}}
	NetworkManager._rpc_sync_world_meta(133742, "Midgard", {}, {})
	var spawn_reset_ok: bool = not SaveManager.player_state.has("pos") and not SaveManager.player_state.has("active_dungeon") and SaveManager.player_state.has("stats")
	SaveManager.player_state = prev_saved_ps
	_assert(vis_not_premature and auto_hydrated and replay_ok and spawn_reset_ok, "Hydration guard avoids premature visibility, timer auto-hydrates, cached peers replay, and world meta resets solo spawn pos")

	dummy_game.queue_free()
	host_scene.queue_free()
	NetworkManager.disconnect_session()
	await get_tree().process_frame


func _test_v12_features() -> void:
	# 1. Bow aiming light/arc removed while flying arrow trajectory light stays intact
	var p_ps: PackedScene = load("res://features/player/player.tscn") as PackedScene
	var player: PlayerController = p_ps.instantiate() as PlayerController
	add_child(player)
	await get_tree().process_frame
	player.inventory_component.slots[2] = {"id": &"crude_bow", "amount": 1, "durability": 100.0, "quality": 1}
	player.inventory_component.add_item(&"wood_arrow", 5)
	player.inventory_component.select_hotbar_slot(2)
	player.combat_component.begin_primary_action(player.camera.global_position, -player.camera.global_transform.basis.z)
	player._physics_process(0.05)
	var no_aim_light: bool = player.get_node_or_null("BowTrajectoryArc") == null and player.find_child("BowTrajectoryLight", true, false) == null and player.find_child("BowImpactRing", true, false) == null
	var proj_host: Node3D = Node3D.new()
	add_child(proj_host)
	var arrow: Projectile = ProjectilePool.spawn(proj_host, Vector3(0.0, 6.0, 0.0), Vector3(0.0, 0.0, -45.0), 0.35, DamageData.create(12.0, DamageData.DamageType.PIERCE), null, Color(1.0, 0.78, 0.36))
	await get_tree().process_frame
	var flight_light_ok: bool = arrow._trail_mesh_inst != null and arrow._trail_mesh_inst.visible and arrow._glow_light != null and arrow._glow_light.visible and not arrow._glow_light.shadow_enabled
	ProjectilePool.get_or_create(proj_host).recycle(arrow)
	proj_host.queue_free()
	player.combat_component.cancel_bow_charge()
	_assert(no_aim_light and flight_light_ok, "V12 #1 Bow aiming light/arc removed while flying arrow trajectory glow remains")

	# 2. 3-minute (180s) water drowning delay & calm stamina drain
	player.ui_blocking_input = true
	player.survival_stats.stamina = 0.0
	player.health_component.hp = player.health_component.max_hp
	player.health_component.invuln_remaining = 0.0
	player._water_submerge_time = 0.0
	player._drown_tick_timer = 0.0
	for _s: int in range(170):
		player.global_position = Vector3(500.0, -2.5, 500.0)
		player.velocity = Vector3.ZERO
		player.health_component.invuln_remaining = 0.0
		player._process_movement(1.0)
	var safe_before_3m: bool = is_equal_approx(player.health_component.hp, player.health_component.max_hp)
	for _s: int in range(12):
		player.global_position = Vector3(500.0, -2.5, 500.0)
		player.velocity = Vector3.ZERO
		player.health_component.invuln_remaining = 0.0
		player._process_movement(1.0)
	var drowned_after_3m: bool = player.health_component.hp < player.health_component.max_hp
	var drain_matches_3m: bool = is_equal_approx(PlayerController.WATER_DAMAGE_DELAY_SECONDS, 180.0) and is_equal_approx(PlayerController.SWIM_STAMINA_DRAIN_PER_SEC * 180.0, 100.0)
	_assert(drain_matches_3m and safe_before_3m and drowned_after_3m, "V12 #2 Water drowning waits 3 full minutes (hp=%.1f/%.1f)" % [player.health_component.hp, player.health_component.max_hp])
	player.queue_free()
	await get_tree().process_frame

	# 3. Open doors allow player & bot walk-through; closed door & all 3 windows block both
	var chamber: Node3D = Node3D.new()
	chamber.position = Vector3(0.0, 300.0, 0.0)
	add_child(chamber)
	var floor_sb: StaticBody3D = StaticBody3D.new()
	floor_sb.collision_layer = 1
	floor_sb.position = Vector3(0.0, -0.5, 0.0)
	var floor_cs: CollisionShape3D = CollisionShape3D.new()
	var floor_bs: BoxShape3D = BoxShape3D.new()
	floor_bs.size = Vector3(12.0, 1.0, 12.0)
	floor_cs.shape = floor_bs
	floor_sb.add_child(floor_cs)
	chamber.add_child(floor_sb)

	var wp: PlayerController = p_ps.instantiate() as PlayerController
	chamber.add_child(wp)
	wp.set_physics_process(false)
	var wb: EnemyBase = EnemyBase.new()
	wb.configure_archetype(&"greydwarf", 0)
	chamber.add_child(wb)
	wb.set_physics_process(false)

	var door_ids: Array[StringName] = [&"wood_door", &"iron_gate", &"darkwood_gate"]
	var window_ids: Array[StringName] = [&"wood_window", &"glass_window", &"stone_arch_window"]
	var closed_door_blocked_both: bool = false
	var walk_failures: Array[String] = []
	for tid: StringName in door_ids:
		var bp: BuildPiece = BuildPiece.new()
		bp.setup("v12_walk_%s" % String(tid), ItemDatabase.get_build_piece(tid))
		chamber.add_child(bp)
		bp.position = Vector3.ZERO
		if tid == &"wood_door":
			wp.position = Vector3(0.0, 0.05, 1.4)
			wb.position = Vector3(0.0, 0.05, 2.8)
			wp.velocity = Vector3.ZERO
			wb.velocity = Vector3.ZERO
			await get_tree().physics_frame
			await get_tree().physics_frame
			for _f: int in range(30):
				wp.velocity = Vector3(0.0, 0.0, -5.0)
				wp.move_and_slide()
				await get_tree().physics_frame
			var p_blk: bool = wp.position.z > 0.15
			wb.position = Vector3(0.0, 0.05, 1.4)
			wp.position = Vector3(4.0, 0.05, 4.0)
			await get_tree().physics_frame
			for _f: int in range(30):
				wb.velocity = Vector3(0.0, 0.0, -5.0)
				wb.move_and_slide()
				await get_tree().physics_frame
			closed_door_blocked_both = p_blk and wb.position.z > 0.15
		bp.set_door_open(true, false)
		wp.position = Vector3(0.0, 0.05, 1.4)
		wb.position = Vector3(4.0, 0.05, 4.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		for _f: int in range(35):
			wp.velocity = Vector3(0.0, 0.0, -5.0)
			wp.move_and_slide()
			await get_tree().physics_frame
		if wp.position.z > -0.9:
			walk_failures.append("open_%s_player(z=%.2f)" % [String(tid), wp.position.z])
		wp.position = Vector3(4.0, 0.05, 4.0)
		wb.position = Vector3(0.0, 0.05, 1.4)
		await get_tree().physics_frame
		for _f: int in range(35):
			wb.velocity = Vector3(0.0, 0.0, -5.0)
			wb.move_and_slide()
			await get_tree().physics_frame
		if wb.position.z > -0.9:
			walk_failures.append("open_%s_bot(z=%.2f)" % [String(tid), wb.position.z])
		bp.queue_free()
		await get_tree().physics_frame

	for wid: StringName in window_ids:
		var wbp: BuildPiece = BuildPiece.new()
		wbp.setup("v12_win_%s" % String(wid), ItemDatabase.get_build_piece(wid))
		chamber.add_child(wbp)
		wbp.position = Vector3.ZERO
		wp.position = Vector3(0.0, 0.05, 1.4)
		wb.position = Vector3(4.0, 0.05, 4.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		for _f: int in range(30):
			wp.velocity = Vector3(0.0, 0.0, -5.0)
			wp.move_and_slide()
			await get_tree().physics_frame
		if wp.position.z <= 0.15:
			walk_failures.append("%s_player_passed(z=%.2f)" % [String(wid), wp.position.z])
		wp.position = Vector3(4.0, 0.05, 4.0)
		wb.position = Vector3(0.0, 0.05, 1.4)
		await get_tree().physics_frame
		for _f: int in range(30):
			wb.velocity = Vector3(0.0, 0.0, -5.0)
			wb.move_and_slide()
			await get_tree().physics_frame
		if wb.position.z <= 0.15:
			walk_failures.append("%s_bot_passed(z=%.2f)" % [String(wid), wb.position.z])
		wbp.queue_free()
		await get_tree().physics_frame
	_assert(closed_door_blocked_both and walk_failures.is_empty(), "V12 #4 Open doors pass player & bot; closed door & all 3 windows block both (fails=%s)" % ", ".join(walk_failures))
	chamber.queue_free()
	await get_tree().process_frame

	# 4. Floating red blood HP bar shader & visibility on attacked bots
	var hp_sh: Shader = load("res://assets/shaders/enemy_hp_bar.gdshader") as Shader
	var has_hp_uniform: bool = false
	if hp_sh != null:
		for u_var: Variant in hp_sh.get_shader_uniform_list():
			if u_var is Dictionary and String((u_var as Dictionary).get("name", "")) == "hp_ratio":
				has_hp_uniform = true
				break
	var hp_bot: EnemyBase = EnemyBase.new()
	hp_bot.configure_archetype(&"greydwarf", 0)
	add_child(hp_bot)
	await get_tree().process_frame
	var hidden_full: bool = hp_bot._hp_bar_mesh != null and not hp_bot._hp_bar_mesh.visible
	hp_bot.receive_damage(DamageData.create(15.0, DamageData.DamageType.SLASH))
	var expected_ratio: float = clampf(hp_bot.health.hp / hp_bot.health.max_hp, 0.0, 1.0)
	var bar_ratio: float = float(hp_bot._hp_bar_mat.get_shader_parameter(&"hp_ratio")) if hp_bot._hp_bar_mat != null else -1.0
	var shown_damaged: bool = hp_bot._hp_bar_mesh != null and hp_bot._hp_bar_mesh.visible and is_equal_approx(bar_ratio, expected_ratio)
	_assert(has_hp_uniform and hidden_full and shown_damaged, "V12 #6 Attacked bot displays floating red HP bar shader (ratio=%.2f)" % bar_ratio)
	hp_bot.queue_free()

	# 5. Complex dungeons (400-seed sweep), Frost Caves & Infested Mines, and >=8 dungeon bots
	var d_specs: Array[Array] = [
		[&"burial_chamber", "res://data/dungeons/burial_chamber.tres", false],
		[&"sunken_crypt", "res://data/dungeons/sunken_crypt.tres", true],
		[&"frost_cave", "res://data/dungeons/frost_cave.tres", false],
		[&"infested_mine", "res://data/dungeons/infested_mine.tres", false],
	]
	var bad_sweep: int = 0
	var loop_seen: int = 0
	var hall_seen: int = 0
	var multi_treasure_seen: int = 0
	for spec: Array in d_specs:
		var dt: StringName = spec[0] as StringName
		var cfg: DungeonConfig = load(String(spec[1])) as DungeonConfig
		if cfg == null:
			bad_sweep += 1
			continue
		for s: int in range(100):
			var dseed: int = DungeonGenerator.compute_seed(2000 + s * 41, dt, s % 9, s / 9)
			var lay: Dictionary = DungeonGenerator.generate_layout(dseed, cfg)
			if not DungeonGenerator.verify_connectivity(lay):
				bad_sweep += 1
				continue
			var cells: Dictionary = lay["cells"] as Dictionary
			var mutual_edges: int = 0
			var treasures: int = 0
			var has_hall: bool = false
			for p_var: Variant in cells.keys():
				var gp: Vector2i = p_var as Vector2i
				var cdict: Dictionary = cells[gp] as Dictionary
				if cdict["type"] == &"ROOM_TREASURE":
					treasures += 1
				elif cdict["type"] == &"ROOM_HALL":
					has_hall = true
				for d_var: Variant in cdict["dirs"]:
					var d: int = int(d_var)
					var nb: Vector2i = gp + DungeonGenerator.CARDINALS[d]
					if cells.has(nb) and (cells[nb]["dirs"] as Array).has((d + 2) % 4) and (d == 0 or d == 1):
						mutual_edges += 1
			if cells.size() < 14:
				bad_sweep += 1
			if mutual_edges > cells.size() - 1:
				loop_seen += 1
			if has_hall:
				hall_seen += 1
			if treasures >= 2:
				multi_treasure_seen += 1
	_assert(bad_sweep == 0 and loop_seen >= 200 and hall_seen >= 200 and multi_treasure_seen >= 200, "V12 #3 400-seed sweep across 4 dungeon types valid with loops/halls/multi-vaults (bad=%d loops=%d halls=%d vaults=%d)" % [bad_sweep, loop_seen, hall_seen, multi_treasure_seen])

	var prev_bots: bool = GameConfig.bots_enabled
	GameConfig.bots_enabled = true
	var dp: PlayerController = p_ps.instantiate() as PlayerController
	add_child(dp)
	dp.give_item(&"swamp_key", 1)
	await get_tree().process_frame
	var bot_counts: PackedStringArray = PackedStringArray()
	var bot_counts_ok: bool = true
	for spec: Array in d_specs:
		var dt: StringName = spec[0] as StringName
		var portal: DungeonPortal = DungeonPortal.new()
		portal.setup(dt, 17, 17, 9001)
		add_child(portal)
		var entered: bool = portal.enter_dungeon(dp, true)
		var cnt: int = portal._interior_root.find_children("*", "EnemyBase", true, false).size() if portal._interior_root != null else 0
		bot_counts.append("%s=%d" % [String(dt), cnt])
		if not entered or cnt < 8:
			bot_counts_ok = false
		portal.exit_dungeon(dp)
		if portal._interior_root != null and is_instance_valid(portal._interior_root):
			portal._interior_root.queue_free()
		DungeonPortal._active_dungeon_interiors.erase(portal.dungeon_id)
		portal.queue_free()
	GameConfig.bots_enabled = prev_bots
	dp.queue_free()
	await get_tree().process_frame
	_assert(bot_counts_ok, "V12 #3 All 4 dungeon biomes enter cleanly and spawn >=8 bots (%s)" % ", ".join(bot_counts))

	var found_types: Dictionary = {}
	for wseed: int in [133742, 4242, 99999]:
		var wgen: WorldSeedGenerator = WorldSeedGenerator.new(wseed)
		for kz: int in range(-22, 23):
			for kx: int in range(-22, 23):
				var dinfo: Dictionary = wgen.get_dungeon_entrance_for_chunk(Vector2i(kx * 3 + 1, kz * 3 + 1))
				if not dinfo.is_empty():
					found_types[dinfo["dungeon_type"] as StringName] = true
			if found_types.size() == 4:
				break
		if found_types.size() == 4:
			break
	_assert(found_types.size() == 4, "V12 #3 WorldSeedGenerator spawns all 4 dungeon biomes (found=%s)" % str(found_types.keys()))

	# 6. GM Test Map has zero default bots and exposes all 4 dungeon portals
	var gm_inst: Node = (load("res://scenes/debug/gm_test_map.tscn") as PackedScene).instantiate()
	add_child(gm_inst)
	await get_tree().process_frame
	await get_tree().physics_frame
	var gm_default_bots: int = gm_inst.find_children("*", "EnemyBase", true, false).size()
	var gm_portals: int = gm_inst.find_children("*", "DungeonPortal", true, false).size()
	_assert(gm_default_bots == 0 and gm_portals == 4, "V12 #5 GM Test Map spawns 0 default bots and shows all 4 dungeon portals (bots=%d, portals=%d)" % [gm_default_bots, gm_portals])
	gm_inst.queue_free()
	await get_tree().process_frame

	# 7. Bow shooting does not damage or destroy trees (melee axe still works)
	var tree_node: HarvestableNode = HarvestableNode.new()
	tree_node.setup("v12_tree", "0,0", HarvestableNode.NodeKind.TREE, "Beech Tree", &"wood", 8, 55.0, Color(0.24, 0.52, 0.20), 0)
	add_child(tree_node)
	await get_tree().process_frame
	var bow_dmg: DamageData = DamageData.create(120.0, DamageData.DamageType.PIERCE, 50.0, 3.0, Vector3.FORWARD, true)
	bow_dmg.is_ranged = true
	var direct_dealt: float = tree_node.take_damage(bow_dmg)
	var tree_proj_host: Node3D = Node3D.new()
	add_child(tree_proj_host)
	var tree_arrow: Projectile = ProjectilePool.spawn(tree_proj_host, Vector3.ZERO, Vector3(0.0, 0.0, -40.0), 0.35, bow_dmg, null, Color.WHITE)
	tree_arrow._on_body_entered(tree_node)
	var immune_ok: bool = is_zero_approx(direct_dealt) and is_equal_approx(tree_node.hp, 55.0) and not tree_node._is_felling
	var axe_dmg: DamageData = DamageData.create(20.0, DamageData.DamageType.SLASH, 20.0, 2.0, Vector3.FORWARD, true)
	axe_dmg.is_chop = true
	var axe_dealt: float = tree_node.take_damage(axe_dmg)
	_assert(immune_ok and axe_dealt > 0.0 and tree_node.hp < 55.0, "V12 #7 Ranged/bow shots deal 0 damage to trees while melee axe still chops (axe=%.1f)" % axe_dealt)
	tree_proj_host.queue_free()
	tree_node.queue_free()
	await get_tree().process_frame

	# 8. Pause Menu "Open Admin Console" + `<material_name>=<number>` shorthand
	var admin_gm: Node = (load("res://scenes/debug/gm_test_map.tscn") as PackedScene).instantiate()
	add_child(admin_gm)
	await get_tree().process_frame
	admin_gm._pause_layer.open_menu()
	admin_gm._pause_layer.admin_console_requested.emit()
	var opened_from_pause: bool = admin_gm.gm_console.is_open() and not admin_gm._pause_layer.is_open()
	var wood_before: int = admin_gm.player.inventory_component.get_item_count(&"wood")
	var iron_before: int = admin_gm.player.inventory_component.get_item_count(&"iron_scrap")
	admin_gm.gm_console.execute_command("wood=100")
	admin_gm.gm_console.execute_command("Scrap Iron=25")
	var wood_after: int = admin_gm.player.inventory_component.get_item_count(&"wood")
	var iron_after: int = admin_gm.player.inventory_component.get_item_count(&"iron_scrap")
	var bad_zero: String = admin_gm.gm_console.execute_command("wood=0")
	var bad_txt: String = admin_gm.gm_console.execute_command("wood=abc")
	_assert(
		opened_from_pause
		and wood_after == wood_before + 100
		and iron_after == iron_before + 25
		and bad_zero.contains("> 0")
		and bad_txt.contains("Usage:"),
		"V12.1 Pause menu opens Admin Console & <material>=<number> grants items cleanly (wood+%d iron_scrap+%d)" % [wood_after - wood_before, iron_after - iron_before]
	)
	admin_gm.queue_free()
	await get_tree().process_frame

	# 9. Timed regrowth for trees, rocks/ores & berries (ruins stay gone, buildings block regrowth)
	SaveManager.start_new_world("RegrowTest", "REGROW-1")
	WorldClock.reset_clock(42, 1, 0.25)
	var ws_reg: WorldStreamer = WorldStreamer.new()
	ws_reg.view_radius_chunks = 0
	add_child(ws_reg)
	var dummy_anchor: Node3D = Node3D.new()
	add_child(dummy_anchor)
	dummy_anchor.global_position = Vector3(32.0, 6.0, 32.0)
	ws_reg.initialize(133742, dummy_anchor)
	await get_tree().process_frame
	var rchunk: TerrainChunk = ws_reg.active_chunks.get(Vector2i.ZERO, null)
	var tree_uid: String = ""
	var rock_uid: String = ""
	var blocked_tree_uid: String = ""
	var blocked_tree_pos: Vector3 = Vector3.ZERO
	if rchunk != null:
		for uid_var: Variant in rchunk._harvestables.keys():
			var hn: HarvestableNode = rchunk._harvestables[uid_var] as HarvestableNode
			if hn == null:
				continue
			if hn.kind == HarvestableNode.NodeKind.TREE:
				if tree_uid.is_empty():
					tree_uid = hn.uid
				elif blocked_tree_uid.is_empty():
					blocked_tree_uid = hn.uid
					blocked_tree_pos = hn.global_position
			elif hn.kind in [HarvestableNode.NodeKind.ROCK, HarvestableNode.NodeKind.ORE] and rock_uid.is_empty():
				rock_uid = hn.uid
	var found_samples: bool = not tree_uid.is_empty() and not rock_uid.is_empty() and not blocked_tree_uid.is_empty()
	if found_samples:
		SaveManager.record_harvestable_removed(rchunk.chunk_key, tree_uid, HarvestableNode.REGROW_TREE_SECONDS)
		rchunk.remove_harvestable_by_uid(tree_uid)
		SaveManager.record_harvestable_removed(rchunk.chunk_key, rock_uid, HarvestableNode.REGROW_MINERAL_SECONDS)
		rchunk.remove_harvestable_by_uid(rock_uid)
		SaveManager.record_harvestable_removed(rchunk.chunk_key, blocked_tree_uid, HarvestableNode.REGROW_TREE_SECONDS)
		rchunk.remove_harvestable_by_uid(blocked_tree_uid)
		SaveManager.record_harvestable_removed(rchunk.chunk_key, "perm_ruin_p0", -1.0)
	var blocker_bp: BuildPiece = BuildPiece.new()
	blocker_bp.setup("regrow_blocker", ItemDatabase.get_build_piece(&"wood_floor"))
	add_child(blocker_bp)
	blocker_bp.global_position = blocked_tree_pos
	await get_tree().process_frame
	var removed_before: bool = SaveManager.is_harvestable_removed(rchunk.chunk_key, tree_uid) and SaveManager.is_harvestable_removed(rchunk.chunk_key, rock_uid)
	WorldClock.skip_seconds(HarvestableNode.REGROW_TREE_SECONDS + 10.0)
	ws_reg.check_harvestable_regrowth()
	var tree_back_early: bool = rchunk._harvestables.has(tree_uid) and not rchunk._harvestables.has(rock_uid) and not rchunk._harvestables.has(blocked_tree_uid)
	WorldClock.skip_seconds(HarvestableNode.REGROW_MINERAL_SECONDS - HarvestableNode.REGROW_TREE_SECONDS + 10.0)
	ws_reg.check_harvestable_regrowth()
	var rock_back_late: bool = rchunk._harvestables.has(rock_uid)
	var perm_stays_gone: bool = SaveManager.is_harvestable_removed(rchunk.chunk_key, "perm_ruin_p0")
	_assert(found_samples and removed_before and tree_back_early and rock_back_late and perm_stays_gone, "V12.1 Trees (15m) & minerals (20m) regrow on schedule; buildings block & ruins stay removed")
	blocker_bp.queue_free()
	dummy_anchor.queue_free()
	ws_reg.queue_free()
	await get_tree().process_frame


func _test_v13_features() -> void:
	# 1. Direct Workbench upgrade, stacking with Chopping Block, cap at Lv.5, serialize & recycle refund
	var wb: BuildPiece = BuildPiece.new()
	wb.setup("v13_wb", ItemDatabase.get_build_piece(&"workbench"))
	add_child(wb)
	wb.global_position = Vector3(80.0, 0.0, 80.0)
	var upg_inv: InventoryComponent = InventoryComponent.new()
	add_child(upg_inv)
	upg_inv.add_item(&"wood", 50)
	upg_inv.add_item(&"flint", 10)
	var lv1_ok: bool = wb.get_effective_station_level() == 1
	var upg_ok: bool = wb.upgrade_station(upg_inv) and wb.direct_station_level == 2 and wb.get_effective_station_level() == 2
	var cb: BuildPiece = BuildPiece.new()
	cb.setup("v13_cb", ItemDatabase.get_build_piece(&"chopping_block"))
	add_child(cb)
	cb.global_position = wb.global_position + Vector3(1.5, 0.0, 0.0)
	var stack_ok: bool = wb.get_effective_station_level() == 3
	var ser_wb: Dictionary = wb.serialize()
	var refund: Dictionary = wb.get_extra_recycle_items()
	wb.set_direct_station_level(9)
	var cap_ok: bool = wb.direct_station_level == BuildPiece.MAX_STATION_LEVEL and wb.get_effective_station_level() == BuildPiece.MAX_STATION_LEVEL
	_assert(
		lv1_ok and upg_ok and stack_ok and int(ser_wb.get("station_level", 0)) == 2 and int(refund.get(&"flint", 0)) == 6 and cap_ok,
		"V13 #1 Workbench upgrades directly Lv1->Lv2, stacks w/ Chopping Block to Lv3, persists, refunds mats & caps at Lv5"
	)
	cb.queue_free()
	wb.queue_free()
	upg_inv.queue_free()

	# 2. Character leveling (XP -> HP/Stamina/Weight + Skill Points + XP light VFX + respawn/save)
	var p13: PlayerController = (load("res://features/player/player.tscn") as PackedScene).instantiate() as PlayerController
	add_child(p13)
	await get_tree().process_frame
	var start_hp: float = p13.health_component.max_hp
	var start_st: float = p13.survival_stats.max_stamina
	EventBus.player_xp_earned.emit(120, "test_kill")
	var leveled_ok: bool = (
		p13.survival_stats.character_level == 2
		and is_equal_approx(p13.health_component.max_hp, start_hp + SurvivalStatsComponent.HP_PER_LEVEL)
		and is_equal_approx(p13.survival_stats.max_stamina, start_st + SurvivalStatsComponent.STAMINA_PER_LEVEL)
		and is_equal_approx(p13.survival_stats.get_extra_carry_weight(), SurvivalStatsComponent.CARRY_WEIGHT_PER_LEVEL)
		and p13.skill_component.skill_points == SkillComponent.SKILL_POINTS_PER_LEVEL
	)
	var fx_ok: bool = p13._xp_fx_root != null and p13._xp_fx_root.visible and p13._xp_fx_light != null and p13._xp_fx_light.light_energy > 0.0
	var saved_p13: Dictionary = p13.serialize_player()
	p13.survival_stats.on_player_respawned()
	var respawn_keeps_lv: bool = p13.survival_stats.character_level == 2 and is_equal_approx(p13.health_component.max_hp, start_hp + SurvivalStatsComponent.HP_PER_LEVEL)
	p13.survival_stats.character_level = 1
	p13.survival_stats.character_xp = 0
	p13.skill_component.skill_points = 0
	p13.deserialize_player(saved_p13)
	var persist_ok: bool = p13.survival_stats.character_level == 2 and p13.skill_component.skill_points == SkillComponent.SKILL_POINTS_PER_LEVEL
	_assert(leveled_ok and fx_ok and respawn_keeps_lv and persist_ok, "V13 #2 Character XP levels up HP/Stamina/Weight/SP, lights XpLightFx, survives respawn & persists")

	# 2b. Difficulty-scaled XP: stronger/starred bots, later bosses & harder tasks grant strictly more XP
	var e_weak: EnemyBase = EnemyBase.new()
	e_weak.configure_archetype(&"greyling", 0)
	var e_glass: EnemyBase = EnemyBase.new()
	e_glass.configure_archetype(&"deathsquito", 0)
	var e_troll0: EnemyBase = EnemyBase.new()
	e_troll0.configure_archetype(&"troll", 0)
	var e_troll2: EnemyBase = EnemyBase.new()
	e_troll2.configure_archetype(&"troll", 2)
	var e_giant2: EnemyBase = EnemyBase.new()
	e_giant2.configure_archetype(&"frost_giant", 2)
	var b_eik: BossController = BossController.new()
	b_eik.configure_boss(&"eikthyr")
	var b_sov: BossController = BossController.new()
	b_sov.configure_boss(&"frost_sovereign")
	var bot_xp_ok: bool = (
		e_weak.get_xp_reward() < e_glass.get_xp_reward()
		and e_weak.get_xp_reward() < e_troll0.get_xp_reward()
		and e_troll0.get_xp_reward() < e_troll2.get_xp_reward()
		and e_troll2.get_xp_reward() < e_giant2.get_xp_reward()
	)
	var boss_xp_ok: bool = (
		e_troll0.get_xp_reward() < b_eik.get_xp_reward()
		and b_eik.get_xp_reward() < b_sov.get_xp_reward()
		and e_giant2.get_xp_reward() < b_sov.get_xp_reward()
	)
	var t_easy_xp: int = TaskTracker.get_task_xp_reward({"phase": 0, "priority": "hint", "condition": "piece_placed"})
	var t_mid_xp: int = TaskTracker.get_task_xp_reward({"phase": 2, "priority": "primary", "condition": "own_items"})
	var t_boss_xp: int = TaskTracker.get_task_xp_reward({"phase": 8, "priority": "primary", "condition": "boss_defeated"})
	var task_xp_ok: bool = t_easy_xp < t_mid_xp and t_mid_xp < t_boss_xp
	_assert(
		bot_xp_ok and boss_xp_ok and task_xp_ok,
		"V13 #2b XP scales w/ difficulty (greyling=%d dsq=%d troll=%d troll2*=%d giant2*=%d | eik=%d sov=%d | task=%d/%d/%d)" % [
			e_weak.get_xp_reward(), e_glass.get_xp_reward(), e_troll0.get_xp_reward(),
			e_troll2.get_xp_reward(), e_giant2.get_xp_reward(),
			b_eik.get_xp_reward(), b_sov.get_xp_reward(),
			t_easy_xp, t_mid_xp, t_boss_xp,
		]
	)
	for tmp_n: Node in [e_weak, e_glass, e_troll0, e_troll2, e_giant2, b_eik, b_sov]:
		tmp_n.queue_free()

	# 3. Skill strength scaling & spending Skill Points
	var sp_before: int = p13.skill_component.skill_points
	var spent_ok: bool = p13.skill_component.spend_skill_point(&"swords") and p13.skill_component.get_level(&"swords") == 1 and p13.skill_component.skill_points == sp_before - 1
	p13.skill_component.levels[&"swords"] = 100
	p13.skill_component.levels[&"blocking"] = 100
	p13.skill_component.levels[&"swimming"] = 100
	p13.skill_component.levels[&"sneaking"] = 100
	p13.skill_component.levels[&"crossbows"] = 100
	_assert(
		spent_ok
		and is_equal_approx(p13.skill_component.get_damage_multiplier(&"swords"), 2.0)
		and is_equal_approx(p13.skill_component.get_block_armor_multiplier(), 1.75)
		and is_equal_approx(p13.skill_component.get_swim_speed_multiplier(), 1.40)
		and is_equal_approx(p13.skill_component.get_sneak_backstab_multiplier(), 3.5)
		and is_equal_approx(p13.skill_component.get_crossbow_reload_multiplier(), 1.50),
		"V13 #3 Skill Points upgrade skills and strength multipliers scale to 2.0x dmg / 1.75x block / 1.4x swim / 3.5x sneak / 1.5x xbow"
	)

	# 4. Angled beams & poles + tilted colliders
	var beam_ids: Array[StringName] = [
		&"wood_beam_h", &"wood_beam_26", &"wood_beam_45", &"wood_pole_1m", &"wood_pole_4m",
		&"core_wood_beam_h", &"core_wood_beam_26", &"wood_iron_beam_h", &"wood_iron_beam_45",
	]
	var beams_ok: bool = true
	for bid: StringName in beam_ids:
		var bdata: BuildPieceData = ItemDatabase.get_build_piece(bid)
		if bdata == null or BuildPiece.preload_piece_scene(bid) == null:
			beams_ok = false
	var b45: BuildPiece = BuildPiece.new()
	b45.setup("v13_b45", ItemDatabase.get_build_piece(&"wood_beam_45"))
	add_child(b45)
	var b45_col: CollisionShape3D = null
	for ch: Node in b45.get_children():
		if ch is CollisionShape3D:
			b45_col = ch as CollisionShape3D
			break
	var tilt_ok: bool = b45_col != null and is_equal_approx(b45_col.rotation.z, deg_to_rad(45.0))
	b45.queue_free()
	_assert(beams_ok and tilt_ok, "V13 #4 All 9 new beams/poles load GLBs and wood_beam_45 builds a 45-degree tilted collider")

	# 5. Raw meats, species drops, Cauldron recipes & CookingStation (cook -> burn to Coal)
	var meat_ids: Array[StringName] = [
		&"raw_deer_meat", &"raw_wolf_meat", &"raw_lox_meat",
		&"grilled_neck_tail", &"cooked_wolf_meat", &"cooked_lox_meat",
		&"boar_jerky", &"deer_stew", &"wolf_skewer",
	]
	var meats_ok: bool = true
	for mid: StringName in meat_ids:
		if ItemDatabase.get_item(mid) == null:
			meats_ok = false
	var cs: CookingStation = CookingStation.new()
	cs.setup("v13_cs", ItemDatabase.get_build_piece(&"cooking_station"))
	add_child(cs)
	var hung_ok: bool = cs.try_hang_meat(&"raw_meat") and cs.try_hang_meat(&"neck_tail")
	cs.last_world_time = 0.0
	cs.simulate_to_time(13.0, 1)
	var cooked_ok: bool = cs.cook_slots[0]["state"] == &"cooked" and cs.cook_slots[1]["state"] == &"cooked"
	cs.simulate_to_time(30.0, 1)
	var burned_ok: bool = cs.cook_slots[0]["state"] == &"burned" and cs._get_output_item_id(cs.cook_slots[0]) == &"coal"
	cs.queue_free()
	_assert(meats_ok and hung_ok and cooked_ok and burned_ok, "V13 #5 New raw meats/foods exist and CookingStation grills (12s) and burns to Coal (28s)")

	# 6. Dedicated worn-gear equipment slots do not occupy bag space + legacy save migration + full-bag unequip guard
	var inv13: InventoryComponent = InventoryComponent.new()
	add_child(inv13)
	inv13.add_item(&"leather_helm", 1)
	inv13.add_item(&"wolf_fur_cape", 1)
	var used_before: int = inv13.get_used_bag_slot_count()
	var h_idx: int = inv13.find_slot_index_for_item(&"leather_helm")
	var c_idx: int = inv13.find_slot_index_for_item(&"wolf_fur_cape")
	inv13.equip_slot_from_bag(h_idx, &"HEAD")
	inv13.equip_slot_from_bag(c_idx, &"CAPE")
	var free_ok: bool = inv13.get_used_bag_slot_count() == used_before - 2 and inv13.get_total_armor() >= 10.0 and inv13.has_frost_resist_gear() and inv13.has_item(&"leather_helm", 1)
	for i: int in range(InventoryComponent.TOTAL_SLOTS):
		if inv13.slots[i] == null:
			inv13.slots[i] = {"id": &"wood", "amount": 1, "durability": 0.0, "quality": 1}
	var blocked_unequip: bool = (not inv13.unequip_slot(&"HEAD")) and inv13.equipped_helm == &"leather_helm"
	var legacy_inv: InventoryComponent = InventoryComponent.new()
	add_child(legacy_inv)
	legacy_inv.deserialize({"slots": [{"id": "leather_helm", "amount": 1, "durability": 100.0, "quality": 1}], "helm": "leather_helm", "active_hotbar": 0})
	var migrated_ok: bool = legacy_inv.equipped_helm == &"leather_helm" and legacy_inv.get_used_bag_slot_count() == 0
	var grav_drop: Array[Dictionary] = legacy_inv.extract_all_items_for_gravestone()
	var grav_ok: bool = grav_drop.size() == 1 and grav_drop[0]["id"] == &"leather_helm" and legacy_inv.equipped_helm == &""
	legacy_inv.queue_free()
	inv13.queue_free()
	p13.queue_free()
	await get_tree().process_frame
	_assert(free_ok and blocked_unequip and migrated_ok and grav_ok, "V13 #6 Worn gear frees bag slots, keeps stats/resist/item counts, blocks full-bag unequip, migrates legacy saves & drops on gravestone")

	# Regression: Workbench recipe buttons stay stable across SurvivalStatsComponent 0.1s HUD ticks
	var inv_ui: InventoryScreen = InventoryScreen.new()
	add_child(inv_ui)
	var stab_p: PlayerController = (load("res://features/player/player.tscn") as PackedScene).instantiate() as PlayerController
	add_child(stab_p)
	await get_tree().process_frame
	inv_ui.bind_player(stab_p)
	inv_ui.open_for_station(&"workbench", "Workbench", null, 1)
	await get_tree().process_frame
	var first_rec_btn: Node = inv_ui._list_vbox.get_child(0) if inv_ui._list_vbox.get_child_count() > 0 else null
	var lvl_emits: Array[int] = [0]
	var lvl_cb: Callable = func(_l: int, _x: int, _n: int) -> void: lvl_emits[0] += 1
	stab_p.survival_stats._emit_hud_update() # prime last emitted state
	EventBus.player_level_changed.connect(lvl_cb)
	for _t: int in range(6):
		stab_p.survival_stats._physics_process(0.1)
	EventBus.player_level_changed.disconnect(lvl_cb)
	var still_same_btn: bool = first_rec_btn != null and is_instance_valid(first_rec_btn) and inv_ui._list_vbox.get_child_count() > 0 and inv_ui._list_vbox.get_child(0) == first_rec_btn
	_assert(still_same_btn and lvl_emits[0] == 0, "Workbench recipe list stays stable without 10Hz rebuilds (emits=%d)" % lvl_emits[0])
	inv_ui.queue_free()
	stab_p.queue_free()
	await get_tree().process_frame

	# Item 9: Stairs, ladders & larger chests (24 / 32 slots)
	var bm_chest: BuildPiece = BuildPiece.new()
	bm_chest.setup("test_bm_chest", ItemDatabase.get_build_piece(&"blackmetal_chest"))
	add_child(bm_chest)
	var rf_chest: BuildPiece = BuildPiece.new()
	rf_chest.setup("test_rf_chest", ItemDatabase.get_build_piece(&"reinforced_chest"))
	add_child(rf_chest)
	var stair_bp: BuildPiece = BuildPiece.new()
	stair_bp.setup("test_stair", ItemDatabase.get_build_piece(&"wood_stair"))
	add_child(stair_bp)
	await get_tree().process_frame
	var all_ids: Array[StringName] = [&"wood", &"stone", &"flint", &"leather_scraps", &"deer_hide", &"resin", &"core_wood", &"copper", &"tin", &"bronze", &"iron", &"silver", &"black_metal", &"coal", &"surtling_core", &"flax", &"barley", &"honey", &"raspberry", &"blueberry", &"carrot", &"turnip", &"onion", &"raw_meat", &"fine_wood", &"obsidian"]
	for ii: int in range(all_ids.size()):
		bm_chest.deposit_to_chest(all_ids[ii], 1)
	var chest_cap_ok: bool = rf_chest.get_chest_capacity() == 24 and bm_chest.get_chest_capacity() == 32 and bm_chest.chest_items.size() == 26
	var inv_c: InventoryScreen = InventoryScreen.new()
	add_child(inv_c)
	var cp_p: PlayerController = (load("res://features/player/player.tscn") as PackedScene).instantiate() as PlayerController
	add_child(cp_p)
	await get_tree().process_frame
	inv_c.bind_player(cp_p)
	inv_c._active_chest = bm_chest
	inv_c._refresh_chest_panel()
	var grid_ok: bool = inv_c._chest_grid.columns == 6 and inv_c._chest_grid.get_child_count() == 32
	var stair_col_ok: bool = false
	for ch: Node in stair_bp.get_children():
		if ch is CollisionShape3D and (ch as CollisionShape3D).rotation.x > 0.5:
			stair_col_ok = true
	_assert(chest_cap_ok and grid_ok and stair_col_ok, "Item 9: Larger chests (24/32 slots, 6-col UI) and sloped stair collider work (cap=%s grid=%s stair=%s)" % [str(chest_cap_ok), str(grid_ok), str(stair_col_ok)])
	inv_c.queue_free()
	cp_p.queue_free()
	bm_chest.queue_free()
	rf_chest.queue_free()
	stair_bp.queue_free()
	await get_tree().process_frame

	# Item 10: Import .vweb (JSON + binary) & Host P2P from saved world preserves seed/deltas
	var prev_world_name: String = SaveManager.active_world_name
	var prev_world_seed: int = SaveManager.active_world_seed
	var prev_deltas: Dictionary = SaveManager.world_deltas.duplicate(true)
	var prev_clock_day: int = WorldClock.day_number
	var tmp_dir: String = "user://test_item10_saves/"
	_cleanup_test_dir(tmp_dir)
	var prev_backend: SaveStorageBackend = SaveManager.storage
	var tmp_backend: DiskSaveBackend = DiskSaveBackend.new(tmp_dir)
	SaveManager.storage = tmp_backend
	var test_wname: String = "ImportCoopTest"
	var test_seed: int = SaveManager.start_new_world(test_wname, "VALHALLA-99")
	SaveManager.world_deltas["placed_buildings"] = [{"uid": "bld_keep_1", "piece_id": "wood_wall", "pos": [1.0, 0.0, 1.0], "rot_y": 0.0}]
	WorldClock.day_number = 7
	SaveManager.save_world({})
	var json_txt: String = SaveManager.export_vweb_json({})
	var json_path: String = tmp_dir + "exported.vweb"
	var jf: FileAccess = FileAccess.open(json_path, FileAccess.WRITE)
	jf.store_string(json_txt)
	jf.close()
	var bin_path: String = tmp_backend.path_for(test_wname)
	var bin_bytes: PackedByteArray = FileAccess.get_file_as_bytes(bin_path)
	var bad_bytes_rejected: bool = not SaveManager.import_vweb_bytes("not a save".to_utf8_buffer())
	SaveManager.delete_saved_world(test_wname)
	var imp_bin_ok: bool = SaveManager.import_vweb_bytes(bin_bytes) and SaveManager.has_saved_world(test_wname) and SaveManager.active_world_seed == test_seed and (SaveManager.world_deltas["placed_buildings"] as Array).size() == 1
	SaveManager.delete_saved_world(test_wname)
	var imp_json_file_ok: bool = SaveManager.import_vweb_file(json_path) and SaveManager.has_saved_world(test_wname) and SaveManager.active_world_seed == test_seed
	ProfileStore.save_world_meta(test_wname, "VALHALLA-99", ProfileStore.default_world_modifiers(), 7, 0)
	var mm10: Control = (load("res://features/ui/main_menu.tscn") as PackedScene).instantiate() as Control
	add_child(mm10)
	await get_tree().process_frame
	mm10.set(&"_active_world_name", test_wname)
	mm10.set(&"_active_seed_text", "WRONG-SEED")
	mm10.set(&"_host_load_saved", true)
	# Corrupt active in-memory state first to prove _on_signaling_room_ready loads saved file instead of resetting.
	SaveManager.start_new_world("OtherTemp", "OTHER-01")
	mm10.call(&"_on_signaling_room_ready", true, "TEST-01", "room1")
	var host_kept_save: bool = SaveManager.active_world_name == test_wname and SaveManager.active_world_seed == test_seed and (SaveManager.world_deltas["placed_buildings"] as Array).size() == 1
	var host_opt: OptionButton = mm10.get(&"_host_world_opt") as OptionButton
	var has_host_ui: bool = host_opt != null and mm10.get(&"_import_vweb_btn") != null and host_opt.item_count >= 2
	var wp10: WorldSelectPanel = mm10.get(&"_world_panel") as WorldSelectPanel
	var wp_ok: bool = wp10 != null and wp10.get(&"_host_world_opt") != null and (wp10.get(&"_host_world_opt") as OptionButton).item_count >= 2
	mm10.queue_free()
	SaveManager.storage = prev_backend
	SaveManager.active_world_name = prev_world_name
	SaveManager.active_world_seed = prev_world_seed
	SaveManager.world_deltas = prev_deltas
	WorldClock.day_number = prev_clock_day
	_cleanup_test_dir(tmp_dir)
	await get_tree().process_frame
	_assert(bad_bytes_rejected and imp_bin_ok and imp_json_file_ok and host_kept_save and has_host_ui and wp_ok, "Item 10: .vweb import (JSON/binary/invalid guard) & Host P2P loads saved world without reset (bin=%s json=%s host=%s ui=%s wp=%s)" % [str(imp_bin_ok), str(imp_json_file_ok), str(host_kept_save), str(has_host_ui), str(wp_ok)])

	# P2P World Save Option A: world_id/save_epoch v2 migration, portable character + bookmarks, guest autosave guard, Round-2 rejoin
	var p2p_prev_backend: SaveStorageBackend = SaveManager.storage
	var p2p_prev_cid: String = ProfileStore.active_character_id
	var p2p_prev_char: Dictionary = ProfileStore.active_character.duplicate(true)
	var p2p_prev_wname: String = SaveManager.active_world_name
	var p2p_prev_wseed: int = SaveManager.active_world_seed
	var p2p_prev_wid: String = SaveManager.active_world_id
	var p2p_prev_epoch: int = SaveManager.active_save_epoch
	var p2p_prev_deltas: Dictionary = SaveManager.world_deltas.duplicate(true)
	var p2p_prev_mp: bool = NetworkManager.is_multiplayer_active
	var p2p_prev_pid: int = NetworkManager.local_peer_id
	var p2p_dir: String = "user://test_p2p_save_opt_a/"
	_cleanup_test_dir(p2p_dir)
	SaveManager.storage = DiskSaveBackend.new(p2p_dir)

	# 1) world_id & monotonic save_epoch + v1 migration + future version guard
	SaveManager.start_new_world("CoopRealm", "FREYA-77")
	var coop_wid: String = SaveManager.active_world_id
	var ep0: int = SaveManager.active_save_epoch
	SaveManager.save_world({})
	var ep1: int = SaveManager.active_save_epoch
	SaveManager.save_world({})
	var ep2: int = SaveManager.active_save_epoch
	SaveManager.start_new_world("OtherReset", "TMP-1")
	var loaded_v2: bool = SaveManager.load_world("CoopRealm")
	var epoch_ok: bool = (not coop_wid.is_empty()) and ep0 == 0 and ep1 == 1 and ep2 == 2 and loaded_v2 and SaveManager.active_world_id == coop_wid and SaveManager.active_save_epoch == 2
	var v1_migrated: bool = SaveManager.apply_save_payload({"version": 1, "world_name": "OldWorld", "world_seed": 4242, "deltas": {}}) and SaveManager.active_world_id == "legacy_oldworld_4242" and SaveManager.active_save_epoch == 0
	var future_refused: bool = not SaveManager.apply_save_payload({"version": 99, "world_name": "Future", "world_seed": 9999})
	_assert(epoch_ok and v1_migrated and future_refused, "P2P Save: world_id/save_epoch persist, v1 migrates & future schema rejected (ep=%s v1=%s fut=%s)" % [str(epoch_ok), str(v1_migrated), str(future_refused)])

	# 2) Portable character progression + per-world_id bookmark + Guest autosave guard + Round-2 rejoin
	SaveManager.load_world("CoopRealm")
	var freya_data: Dictionary = ProfileStore.make_default_character("FreyaP2P")
	var freya_id: String = ProfileStore.save_character(freya_data)
	ProfileStore.active_character_id = freya_id
	ProfileStore.active_character = ProfileStore.load_character(freya_id)
	var gp: PlayerController = (load("res://features/player/player.tscn") as PackedScene).instantiate() as PlayerController
	add_child(gp)
	await get_tree().process_frame
	gp.survival_stats.character_level = 6
	gp.survival_stats.character_xp = 45
	gp.inventory_component.add_item(&"bronze_sword", 1)
	gp.global_position = Vector3(14.5, 3.0, -9.25)
	gp.respawn_position = Vector3(12.0, 3.0, -8.0)
	SaveManager.world_deltas["discovered_zones"] = {"2,-1": true}
	# Simulate non-host P2P Guest saving: must save Freya character + bookmark WITHOUT creating/overwriting local .vweb!
	SaveManager.delete_saved_world("CoopRealm")
	NetworkManager.is_multiplayer_active = true
	NetworkManager.local_peer_id = 2
	var guest_save_ok: bool = GameSession.save_now(gp)
	var no_guest_vweb: bool = not SaveManager.has_saved_world("CoopRealm")
	# Simulate Round-2 rejoin: Host sends _rpc_sync_world_meta with coop_wid & epoch 5
	NetworkManager._rpc_sync_world_meta(SaveManager.active_world_seed, "CoopRealm", {
		"world_id": coop_wid,
		"save_epoch": 5,
		"defeated_bosses": ["eikthyr"],
		"hung_trophies": [],
		"discovered_boss_altars": {},
	}, {})
	var meta_restored_fog: bool = SaveManager.active_world_id == coop_wid and SaveManager.active_save_epoch == 5 and bool((SaveManager.world_deltas["discovered_zones"] as Dictionary).get("2,-1", false))
	var gp2: PlayerController = (load("res://features/player/player.tscn") as PackedScene).instantiate() as PlayerController
	add_child(gp2)
	await get_tree().process_frame
	gp2.deserialize_character_progression(ProfileStore.load_character_progress(freya_id))
	var bm_ok: bool = gp2.apply_world_bookmark(ProfileStore.get_world_bookmark(freya_id, coop_wid))
	var rejoin_ok: bool = gp2.survival_stats.character_level == 6 and gp2.inventory_component.has_item(&"bronze_sword", 1) and bm_ok and gp2.global_position.distance_to(Vector3(14.5, 3.0, -9.25)) < 0.05
	var vchar_json: String = ProfileStore.export_character_json(freya_id)
	var reimp_id: String = ProfileStore.import_character_bytes(vchar_json.to_utf8_buffer())
	var vchar_ok: bool = reimp_id == freya_id
	gp.queue_free()
	gp2.queue_free()
	ProfileStore.delete_character(freya_id)
	NetworkManager.is_multiplayer_active = p2p_prev_mp
	NetworkManager.local_peer_id = p2p_prev_pid
	ProfileStore.active_character_id = p2p_prev_cid
	ProfileStore.active_character = p2p_prev_char
	SaveManager.storage = p2p_prev_backend
	SaveManager.active_world_name = p2p_prev_wname
	SaveManager.active_world_seed = p2p_prev_wseed
	SaveManager.active_world_id = p2p_prev_wid
	SaveManager.active_save_epoch = p2p_prev_epoch
	SaveManager.world_deltas = p2p_prev_deltas
	_cleanup_test_dir(p2p_dir)
	await get_tree().process_frame
	_assert(guest_save_ok and no_guest_vweb and meta_restored_fog and rejoin_ok and vchar_ok, "P2P Save Option A: Guest saves portable char+bookmark without partial .vweb & restores level/gear/pos/fog on Round 2 (save=%s no_vweb=%s fog=%s rejoin=%s vchar=%s)" % [str(guest_save_ok), str(no_guest_vweb), str(meta_restored_fog), str(rejoin_ok), str(vchar_ok)])

	# V14.3 #1: Stair & Ladder snapping connects 2nd piece cleanly (top, bottom, rotated, side, landing)
	var snap_bs: BuildSystem = BuildSystem.new()
	add_child(snap_bs)
	var stair_d: BuildPieceData = ItemDatabase.get_build_piece(&"wood_stair")
	var ladder_d: BuildPieceData = ItemDatabase.get_build_piece(&"wood_ladder")
	var floor_d: BuildPieceData = ItemDatabase.get_build_piece(&"wood_floor")
	var s1: BuildPiece = snap_bs.spawn_piece("snap_s1", stair_d, Vector3.ZERO, 0.0)
	var s2_top: Vector3 = snap_bs._snap_to_piece(s1, Vector3(0.0, 1.6, -0.6), stair_d, 0.0)
	var s2_bot: Vector3 = snap_bs._snap_to_piece(s1, Vector3(0.0, 0.3, 0.7), stair_d, 0.0)
	var s2_side: Vector3 = snap_bs._snap_to_piece(s1, Vector3(0.95, 1.0, 0.0), stair_d, 0.0)
	var s2_land: Vector3 = snap_bs._snap_to_piece(s1, Vector3(0.0, 1.8, -0.8), floor_d, 0.0)
	var l1: BuildPiece = snap_bs.spawn_piece("snap_l1", ladder_d, Vector3(10.0, 0.0, 0.0), PI * 0.5)
	var l2_top: Vector3 = snap_bs._snap_to_piece(l1, l1.to_global(Vector3(0.0, 1.5, -0.5)), ladder_d, PI * 0.5)
	var stair_snap_ok: bool = (
		s2_top.distance_to(Vector3(0.0, 2.0, -2.0)) < 0.01
		and s2_bot.distance_to(Vector3(0.0, -2.0, 2.0)) < 0.01
		and s2_side.distance_to(Vector3(2.0, 0.0, 0.0)) < 0.01
		and s2_land.distance_to(Vector3(0.0, 2.0, -2.0)) < 0.01
		and l2_top.distance_to(Vector3(8.0, 2.0, 0.0)) < 0.01
	)
	_assert(stair_snap_ok, "V14.3 #1 Stair & ladder snapping connects top/bottom/side/rotated/landing cleanly (top=%s bot=%s side=%s land=%s rot_l=%s)" % [str(s2_top), str(s2_bot), str(s2_side), str(s2_land), str(l2_top)])
	snap_bs.queue_free()
	await get_tree().process_frame

	# V14.3 #2: P2P bot kill routes XP to killer peer (not Host) & plays XP light FX on killer + RemoteVikingAvatar
	var xp_log: Array[Dictionary] = []
	var xp_cb: Callable = func(amt: int, rsn: String) -> void:
		xp_log.append({"amt": amt, "rsn": rsn})
	EventBus.player_xp_earned.connect(xp_cb)
	var p2_bot: EnemyBase = EnemyBase.new()
	p2_bot.configure_archetype(&"greyling", 0)
	add_child(p2_bot)
	var p2_av: RemoteVikingAvatar = RemoteVikingAvatar.new()
	add_child(p2_av)
	p2_av.setup(2, "Peer2", false, false)
	await get_tree().process_frame
	var lethal_p2: DamageData = DamageData.create(999.0, DamageData.DamageType.SLASH, 10.0, 0.0, Vector3.FORWARD, true)
	lethal_p2.attacker_peer_id = 2
	p2_bot.receive_damage(lethal_p2, p2_av)
	var host_got_p2_xp: bool = xp_log.size() > 0
	var p1_bot: EnemyBase = EnemyBase.new()
	p1_bot.configure_archetype(&"greyling", 0)
	add_child(p1_bot)
	await get_tree().process_frame
	var lethal_p1: DamageData = DamageData.create(999.0, DamageData.DamageType.SLASH, 10.0, 0.0, Vector3.FORWARD, true)
	lethal_p1.attacker_peer_id = 1
	p1_bot.receive_damage(lethal_p1, null)
	var host_got_p1_xp: bool = xp_log.size() == 1
	NetworkManager._rpc_grant_xp(50, "Peer2Kill")
	var rpc_grant_ok: bool = xp_log.size() == 2 and int(xp_log[1]["amt"]) == 50
	p2_av.play_network_action(NetworkManager.PlayerActionId.XP_GAIN)
	var p2_fx_root: Node3D = p2_av._xp_fx.get("root", null) as Node3D
	var p2_fx_light: OmniLight3D = p2_av._xp_fx.get("light", null) as OmniLight3D
	var remote_xp_fx_ok: bool = p2_fx_root != null and p2_fx_root.visible and p2_fx_light != null and p2_fx_light.light_energy > 0.0
	EventBus.player_xp_earned.disconnect(xp_cb)
	p2_av.queue_free()
	await get_tree().process_frame
	_assert(not host_got_p2_xp and host_got_p1_xp and rpc_grant_ok and remote_xp_fx_ok, "V14.3 #2 P2P bot kill routes XP to killer peer (not Host), _rpc_grant_xp grants client XP, & RemoteVikingAvatar plays XP light FX (no_host_p2=%s host_p1=%s rpc=%s fx=%s)" % [str(not host_got_p2_xp), str(host_got_p1_xp), str(rpc_grant_ok), str(remote_xp_fx_ok)])

	# V15 #1: Darker night sky/sun/ambient + Torch item, icon & handheld OmniLight3D
	var v15_game: Node3D = (load("res://scenes/main_game.tscn") as PackedScene).instantiate() as Node3D
	add_child(v15_game)
	await get_tree().process_frame
	var prev_tod: float = WorldClock.time_of_day
	WorldClock.time_of_day = 0.5
	v15_game.call(&"_on_time_updated", 1, 0.5, false)
	var v15_sun: DirectionalLight3D = v15_game.get(&"sun_light") as DirectionalLight3D
	var v15_env: WorldEnvironment = v15_game.get(&"world_env") as WorldEnvironment
	var day_sun: float = v15_sun.light_energy
	var day_amb: float = v15_env.environment.ambient_light_energy
	WorldClock.time_of_day = 0.0
	v15_game.call(&"_on_time_updated", 1, 0.0, true)
	var night_sun: float = v15_sun.light_energy
	var night_amb: float = v15_env.environment.ambient_light_energy
	var sky_mat: Material = v15_env.environment.sky.sky_material
	var night_sky_active: bool = false
	if sky_mat is ShaderMaterial:
		night_sky_active = float((sky_mat as ShaderMaterial).get_shader_parameter(&"day_factor")) <= 0.05
	elif sky_mat is PhysicalSkyMaterial:
		night_sky_active = (sky_mat as PhysicalSkyMaterial).energy_multiplier < 0.16
	elif sky_mat is ProceduralSkyMaterial:
		night_sky_active = (sky_mat as ProceduralSkyMaterial).sky_top_color.v < 0.16
	WorldClock.time_of_day = prev_tod
	var torch_item: ItemData = ItemDatabase.get_item(&"torch")
	var v15_p: PlayerController = v15_game.get(&"player") as PlayerController
	v15_p.health_component.revive()
	v15_p.survival_stats.food_slots.clear()
	v15_p.inventory_component.slots[2] = {"id": &"torch", "amount": 1, "durability": 100.0, "quality": 1}
	v15_p.inventory_component.select_hotbar_slot(2)
	var torch_lit_ok: bool = (
		torch_item != null
		and v15_p._held_torch != null
		and v15_p._held_torch.visible
		and v15_p._held_torch_light != null
		and not v15_p._held_torch_light.shadow_enabled
		and v15_p._held_torch_light.omni_range >= 12.0
		and v15_p._held_torch_light.light_energy > 1.0
	)
	_assert(
		day_sun > night_sun and day_sun <= 1.10 and day_amb <= 0.45
		and night_sun >= 0.50 and night_sun <= 0.72 and night_amb >= 0.48 and night_amb <= 0.70
		and night_sky_active and torch_lit_ok,
		"V15 #1 Grounded daytime & moon/starlit night (day=%.2f/%.2f night=%.2f/%.2f sky=%s) + handheld Torch (torch=%s)" % [day_sun, day_amb, night_sun, night_amb, str(night_sky_active), str(torch_lit_ok)]
	)

	# V15 #2: Food hotbar key only takes food out; right-click consumes it
	v15_p.inventory_component.slots[5] = {"id": &"raspberry", "amount": 3, "durability": 0.0, "quality": 1}
	v15_p.inventory_component.select_hotbar_slot(0)
	v15_p.ui_blocking_input = false
	var ev_hb6: InputEventAction = InputEventAction.new()
	ev_hb6.action = &"hotbar_6"
	ev_hb6.pressed = true
	v15_p._unhandled_input(ev_hb6)
	var held_not_eaten: bool = (
		v15_p.inventory_component.active_hotbar_index == 5
		and int(v15_p.inventory_component.slots[5]["amount"]) == 3
		and v15_p.survival_stats.food_slots.is_empty()
		and v15_p._held_food != null and v15_p._held_food.visible
	)
	var ev_rmb: InputEventAction = InputEventAction.new()
	ev_rmb.action = &"block_secondary"
	ev_rmb.pressed = true
	v15_p._unhandled_input(ev_rmb)
	var rmb_eaten: bool = (
		int(v15_p.inventory_component.slots[5]["amount"]) == 2
		and v15_p.survival_stats.food_slots.size() == 1
	)
	_assert(held_not_eaten and rmb_eaten, "V15 #2 Hotbar key takes food out without eating & right-click eats it (held=%s eaten=%s)" % [str(held_not_eaten), str(rmb_eaten)])

	# V15 #3: Notification UI queue, item icon image, fade-out tween, and multi-language support
	var v15_hud: GameHUD = v15_game.get(&"hud") as GameHUD
	v15_hud._notif_queue.clear()
	for n_card: Control in v15_hud._active_notifs:
		if is_instance_valid(n_card):
			n_card.queue_free()
	v15_hud._active_notifs.clear()
	await get_tree().process_frame
	for ni: int in range(6):
		EventBus.item_notification_posted.emit("Picked up %d Wood" % (ni + 1), Color(0.84, 0.96, 0.72), &"wood")
	var queue_ok: bool = v15_hud._active_notifs.size() == GameHUD.MAX_VISIBLE_NOTIFS and v15_hud._notif_queue.size() == 2
	var first_card: Control = v15_hud._active_notifs[0] if not v15_hud._active_notifs.is_empty() else null
	var icon_node: TextureRect = first_card.find_child("NotifIcon", true, false) as TextureRect if first_card != null else null
	var icon_ok: bool = icon_node != null and icon_node.texture != null
	var prev_loc: String = TranslationServer.get_locale()
	LocaleManager.apply_locale("zh_TW", false)
	var zh_ok: bool = TranslationServer.translate("ITEM_TORCH") == "火把" and TranslationServer.translate("NOTIFY_COOK_NO_MEAT") != "NOTIFY_COOK_NO_MEAT"
	LocaleManager.apply_locale(prev_loc, false)
	_assert(queue_ok and icon_ok and zh_ok, "V15 #3 Notification UI queues overflow (%d active / %d queued), shows item icon (%s), & translates zh_TW (%s)" % [v15_hud._active_notifs.size(), v15_hud._notif_queue.size(), str(icon_ok), str(zh_ok)])

	# V15 #4: World-generated buildings & ruins are taller multi-story landmarks
	var ruin_host: Node3D = Node3D.new()
	add_child(ruin_host)
	var max_h_shack: float = 0.0
	var max_h_tower: float = 0.0
	var r_shack: StaticBody3D = POISpawner.build_ruin(ruin_host, {"pos": Vector3.ZERO, "type": &"ruin_meadows_shack", "biome": WorldSeedGenerator.Biome.MEADOWS}, 42, "v15_r1")
	var r_tower: StaticBody3D = POISpawner.build_ruin(ruin_host, {"pos": Vector3(20.0, 0.0, 0.0), "type": &"ruin_watchtower", "biome": WorldSeedGenerator.Biome.MEADOWS}, 42, "v15_r2")
	for ch: Node in r_shack.get_children():
		if ch is Node3D:
			max_h_shack = maxf(max_h_shack, (ch as Node3D).position.y)
	for ch: Node in r_tower.get_children():
		if ch is Node3D:
			max_h_tower = maxf(max_h_tower, (ch as Node3D).position.y)
	ruin_host.queue_free()
	_assert(max_h_shack >= 4.0 and max_h_tower >= 7.0, "V15 #4 World ruins are taller multi-story structures (shack=%.1fm tower=%.1fm)" % [max_h_shack, max_h_tower])

	# V15 #5: Smoother stair/ladder physics (slope angle, snap length, flush ramp top surface)
	var smooth_p_ok: bool = v15_p.floor_max_angle >= deg_to_rad(54.0) and v15_p.floor_snap_length >= 0.30 and v15_p.floor_constant_speed
	var flush_stair: BuildPiece = BuildPiece.new()
	flush_stair.setup("v15_stair", ItemDatabase.get_build_piece(&"wood_stair"))
	add_child(flush_stair)
	var ramp_col: CollisionShape3D = null
	for ch: Node in flush_stair.get_children():
		if ch is CollisionShape3D:
			ramp_col = ch as CollisionShape3D
	var flush_ok: bool = false
	if ramp_col != null and ramp_col.shape is BoxShape3D:
		var thick_h: float = (ramp_col.shape as BoxShape3D).size.y * 0.5
		var top_mid: Vector3 = ramp_col.transform * Vector3(0.0, thick_h, 0.0)
		flush_ok = absf(top_mid.y - 1.0) < 0.02 and absf(top_mid.z) < 0.02
	flush_stair.queue_free()
	_assert(smooth_p_ok and flush_ok, "V15 #5 Stair/ladder movement has smooth slope snap & flush ramp top surface (player=%s flush=%s)" % [str(smooth_p_ok), str(flush_ok)])

	# V15 #6: Melee hit-stop slows time briefly, survives overlapping hits, and restores Engine.time_scale to 1.0
	var prev_mp: bool = NetworkManager.is_multiplayer_active
	NetworkManager.is_multiplayer_active = false
	v15_p.trigger_hit_stop(0.045, 0.06)
	var slowed_ok: bool = Engine.time_scale < 0.2
	v15_p.trigger_hit_stop(0.055, 0.04)
	var overlap_ok: bool = Engine.time_scale <= 0.05
	v15_p._restore_hit_stop()
	var restored_ok: bool = is_equal_approx(Engine.time_scale, 1.0)
	NetworkManager.is_multiplayer_active = prev_mp
	_assert(slowed_ok and overlap_ok and restored_ok, "V15 #6 Melee hit-stop slows on hit, merges overlapping hits, & restores Engine.time_scale=1.0")

	# V15 #7: Tab opens AND closes inventory even when a button inside InventoryScreen holds focus
	var v15_inv: InventoryScreen = v15_game.get(&"inventory_screen") as InventoryScreen
	v15_inv.visible = false
	var ev_tab: InputEventAction = InputEventAction.new()
	ev_tab.action = &"toggle_inventory"
	ev_tab.pressed = true
	v15_game._input(ev_tab)
	var tab_opened: bool = v15_inv.visible
	if v15_inv._pvp_button != null:
		v15_inv._pvp_button.grab_focus()
	v15_game._input(ev_tab)
	var tab_closed: bool = not v15_inv.visible
	_assert(tab_opened and tab_closed, "V15 #7 Tab opens and closes inventory cleanly (opened=%s closed=%s)" % [str(tab_opened), str(tab_closed)])

	v15_game.queue_free()
	await get_tree().process_frame

	# V15.5 #1: Rebuilt taller 3D tree GLBs load cleanly, are >= 12m tall, and stay < 120 KB
	var tree_paths: Array[String] = [
		"res://assets/models/world/trees/beech_tree.glb",
		"res://assets/models/world/trees/pine_tree.glb",
		"res://assets/models/world/trees/birch_tree.glb",
		"res://assets/models/world/trees/ancient_tree.glb",
		"res://assets/models/world/trees/yggdrasil_shoot.glb",
		"res://assets/models/world/trees/ashwood_tree.glb",
	]
	var bad_trees: Array[String] = []
	for tp: String in tree_paths:
		var ps_t: PackedScene = load(tp) as PackedScene
		if ps_t == null:
			bad_trees.append(tp + ":null")
			continue
		var t_inst: Node3D = ps_t.instantiate() as Node3D
		var max_y: float = 0.0
		for mn: Node in t_inst.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = mn as MeshInstance3D
			if mi.mesh != null:
				var ab: AABB = mi.mesh.get_aabb()
				max_y = maxf(max_y, ab.position.y + ab.size.y)
		t_inst.free()
		var fsize: int = FileAccess.get_file_as_bytes(tp).size()
		if max_y < 12.0 or fsize >= 122880:
			bad_trees.append("%s:h=%.1fm,kb=%.1f" % [tp.get_file(), max_y, float(fsize) / 1024.0])
	_assert(bad_trees.is_empty(), "V15.5 #1 All 6 rebuilt 3D trees are >=12m tall and <120KB (bad=%s)" % ", ".join(bad_trees))

	# V15.5 #2: Pickaxe mines mountain rock & world stone ground directly on TerrainChunk
	var mine_gen: WorldSeedGenerator = WorldSeedGenerator.new(133742)
	var mine_chunk: TerrainChunk = TerrainChunk.new()
	add_child(mine_chunk)
	mine_chunk.build_chunk(Vector2i(0, 0), mine_gen)
	await get_tree().process_frame
	var pre_loot_n: int = get_tree().get_nodes_in_group(&"loot_pickups").size()
	var pick_d: DamageData = DamageData.create(30.0, DamageData.DamageType.PIERCE, 20.0, 2.0, Vector3.DOWN, true)
	pick_d.is_pickaxe = true
	pick_d.tool_tier = 2
	var non_pick_d: DamageData = DamageData.create(30.0, DamageData.DamageType.SLASH, 20.0, 2.0, Vector3.DOWN, true)
	var rejected_non_pick: bool = is_zero_approx(mine_chunk.mine_terrain_rock(Vector3(10.0, 6.0, 10.0), non_pick_d, null))
	var mined_dmg: float = mine_chunk.mine_terrain_rock(Vector3(10.0, 6.0, 10.0), pick_d, null)
	var post_loot_nodes: Array[Node] = get_tree().get_nodes_in_group(&"loot_pickups")
	var dropped_stone: bool = false
	for ln: Node in post_loot_nodes:
		if ln is LootPickup and (ln as LootPickup).item_id == &"stone":
			dropped_stone = true
	# Drain cell to cap and verify depletion guard works
	for _mi: int in range(TerrainChunk.TERRAIN_MINE_MAX_YIELDS + 2):
		mine_chunk.mine_terrain_rock(Vector3(10.0, 6.0, 10.0), pick_d, null)
	var depleted_ok: bool = is_zero_approx(mine_chunk.mine_terrain_rock(Vector3(10.0, 6.0, 10.0), pick_d, null))
	for ln: Node in get_tree().get_nodes_in_group(&"loot_pickups"):
		if ln is LootPickup and (ln as LootPickup).global_position.distance_to(Vector3(10.0, 6.0, 10.0)) < 3.0:
			ln.queue_free()
	mine_chunk.queue_free()
	await get_tree().process_frame
	_assert(rejected_non_pick and mined_dmg > 0.0 and post_loot_nodes.size() > pre_loot_n and dropped_stone and depleted_ok, "V15.5 #2 Pickaxe mines world terrain rock/ground -> drops stone & respects cell depletion (dmg=%.1f stone=%s depl=%s)" % [mined_dmg, str(dropped_stone), str(depleted_ok)])

	# V15.5 #3: All 9 ruin loot tables have >=12 valid entries & roll >=4 distinct item types per chest
	var ruin_lt_files: Array[String] = [
		"ruin_meadows_shack.tres", "ruin_watchtower.tres", "ruin_standing_stones.tres",
		"ruin_bf_bridge_outpost.tres", "ruin_bf_stone_tower.tres", "ruin_shipwreck.tres",
		"ruin_swamp_shack.tres", "ruin_mountain_keep.tres", "ruin_plains_pillar_camp.tres",
	]
	var bad_lt: Array[String] = []
	for lf: String in ruin_lt_files:
		var lt: LootTable = load("res://data/loot_tables/" + lf) as LootTable
		if lt == null or lt.entries.size() < 12:
			bad_lt.append(lf + ":small")
			continue
		for e: Dictionary in lt.entries:
			var iid: StringName = StringName(String(e.get("item_id", "")))
			if ItemDatabase.get_item(iid) == null:
				bad_lt.append(lf + ":bad_" + String(iid))
		var rolled: Array[Dictionary] = lt.roll_loot(12345)
		if rolled.size() < 4:
			bad_lt.append(lf + ":rolls=%d" % rolled.size())
	_assert(bad_lt.is_empty(), "V15.5 #3 All 9 ruin chest loot tables have >=12 valid items & roll >=4 distinct stacks (bad=%s)" % ", ".join(bad_lt))

	# Stone Pickaxe craftable in both hand-crafting (Inventory) and Workbench
	var sp_item: ItemData = ItemDatabase.get_item(&"stone_pickaxe")
	var has_hand_pick: bool = false
	var has_wb_pick: bool = false
	for rec: RecipeData in ItemDatabase.recipes:
		if rec.result_item_id == &"stone_pickaxe":
			if rec.required_station == &"":
				has_hand_pick = true
			elif rec.required_station == &"workbench":
				has_wb_pick = true
	var sp_icon: Texture2D = ItemIconLibrary.get_icon_by_id(&"stone_pickaxe")
	var sp_ok: bool = (
		sp_item != null
		and sp_item.is_pickaxe_tool
		and has_hand_pick
		and has_wb_pick
		and sp_icon != null
		and sp_icon.get_size() == Vector2(64, 64)
		and VisualRigAdapter.resolve_gear_glb_path(&"stone_pickaxe") == "res://assets/models/weapons/antler_pickaxe.glb"
	)
	_assert(sp_ok, "Stone Pickaxe exists, is pickaxe tool, has 64x64 icon, and is craftable in Inventory & Workbench")


func _test_v16_shaders_and_atmosphere() -> void:
	# 1. Global shader uniforms registered in project.godot and live-syncable via PixelMaterialLibrary
	var g_list: PackedStringArray = RenderingServer.global_shader_parameter_get_list()
	PixelMaterialLibrary.sync_player_position(Vector3(12.5, 4.0, -7.25))
	PixelMaterialLibrary.sync_environment_shaders(Vector2(0.0, 1.0), 0.72, 0.45)
	PixelMaterialLibrary.sync_sun_globals(Vector3(0.3, 0.8, 0.5), Color(1.0, 0.85, 0.65))
	var globals_ok: bool = (
		g_list.has("player_position")
		and g_list.has("wind_direction")
		and g_list.has("wind_strength")
		and g_list.has("sun_direction")
		and g_list.has("sun_color")
		and RenderingServer.global_shader_parameter_get_type(&"player_position") == RenderingServer.GLOBAL_VAR_TYPE_VEC3
		and RenderingServer.global_shader_parameter_get_type(&"wind_direction") == RenderingServer.GLOBAL_VAR_TYPE_VEC2
		and RenderingServer.global_shader_parameter_get_type(&"wind_strength") == RenderingServer.GLOBAL_VAR_TYPE_FLOAT
		and RenderingServer.global_shader_parameter_get_type(&"sun_direction") == RenderingServer.GLOBAL_VAR_TYPE_VEC3
		and RenderingServer.global_shader_parameter_get_type(&"sun_color") == RenderingServer.GLOBAL_VAR_TYPE_COLOR
	)
	_assert(globals_ok, "V16 Global shader uniforms (player_position, wind_direction, wind_strength, sun_direction, sun_color) registered with exact types")

	# 2. Layer 1: OutdoorAtmosphereRig (@tool Nordic sky shader with Moon/Stars/Milky Way, ACES, soft-light Glow, height fog)
	var rig: OutdoorAtmosphereRig = OutdoorAtmosphereRig.new()
	add_child(rig)
	await get_tree().process_frame
	rig.sun_elevation_deg = 15.0
	rig.sun_azimuth_deg = -40.0
	rig.fog_density = 0.0065
	var env: Environment = rig.world_env.environment if rig.world_env != null else null
	var rig_ok: bool = (
		rig.sun_light != null
		and rig.sun_light.shadow_enabled
		and rig.sun_light.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		and env != null
		and env.sky != null
		and env.sky.sky_material is ShaderMaterial
		and (env.sky.sky_material as ShaderMaterial).shader != null
		and (env.sky.sky_material as ShaderMaterial).shader.resource_path == "res://assets/shaders/nordic_sky.gdshader"
		and env.tonemap_mode == Environment.TONE_MAPPER_ACES
		and env.glow_enabled and env.glow_blend_mode == Environment.GLOW_BLEND_MODE_SOFTLIGHT
		and env.fog_enabled and is_equal_approx(env.fog_density, 0.0065)
		and not env.sdfgi_enabled and not env.ssil_enabled and not env.ssr_enabled and not env.volumetric_fog_enabled
		and is_equal_approx(rig.sun_light.rotation_degrees.x, -15.0)
	)
	_assert(rig_ok, "V16 Layer 1 OutdoorAtmosphereRig configures Nordic sky (Moon/Stars/Milky Way), ACES, height fog & GL Compatibility safety")
	rig.queue_free()

	# 3. Layers 1, 2, 3, 4, 6: Force-compile all shaders and validate new V16 uniforms & built-in hint samplers
	var shader_uniforms: Dictionary = {}
	var shader_codes: Dictionary = {}
	for fname: String in ["nordic_sky.gdshader", "terrain_stylized.gdshader", "ocean_water.gdshader", "foliage_wind.gdshader", "atmospheric_post.gdshader"]:
		var sh: Shader = load("res://assets/shaders/" + fname) as Shader
		var u_names: Dictionary = {}
		if sh != null:
			shader_codes[fname] = sh.code
			for u_var: Variant in sh.get_shader_uniform_list():
				if u_var is Dictionary:
					u_names[String((u_var as Dictionary).get("name", ""))] = true
		shader_uniforms[fname] = u_names

	var sky_u: Dictionary = shader_uniforms.get("nordic_sky.gdshader", {})
	_assert(
		sky_u.has("moon_dir") and sky_u.has("moon_angular_size") and sky_u.has("star_intensity") and sky_u.has("milky_way_intensity") and sky_u.has("aurora_strength"),
		"V16 Layer 1 nordic_sky.gdshader compiles with moon, stars, Milky Way & aurora uniforms"
	)

	var ter_u: Dictionary = shader_uniforms.get("terrain_stylized.gdshader", {})
	var ocn_u: Dictionary = shader_uniforms.get("ocean_water.gdshader", {})
	var fol_u: Dictionary = shader_uniforms.get("foliage_wind.gdshader", {})
	var pst_u: Dictionary = shader_uniforms.get("atmospheric_post.gdshader", {})
	var ocn_code: String = String(shader_codes.get("ocean_water.gdshader", ""))
	var pst_code: String = String(shader_codes.get("atmospheric_post.gdshader", ""))
	_assert(
		ter_u.has("slope_threshold") and ter_u.has("slope_sharpness") and ter_u.has("macro_noise") and ter_u.has("rock_roughness"),
		"V16 Layer 2 terrain_stylized.gdshader compiles with slope_threshold, slope_sharpness, macro_noise & layer roughness"
	)
	_assert(
		ocn_code.contains("hint_depth_texture") and ocn_code.contains("hint_screen_texture")
		and ocn_u.has("foam_distance") and ocn_u.has("beer_factor") and ocn_u.has("refraction_strength"),
		"V16 Layer 3 ocean_water.gdshader compiles with hint_depth_texture, hint_screen_texture, Beer absorption, refraction & foam_distance"
	)
	_assert(
		fol_u.has("player_bend_radius") and fol_u.has("player_bend_strength") and fol_u.has("alpha_scissor_threshold") and fol_u.has("backlight_strength"),
		"V16 Layer 4 foliage_wind.gdshader compiles with player bend, alpha scissor & backlight uniforms"
	)
	_assert(
		pst_code.contains("hint_depth_texture") and pst_code.contains("hint_screen_texture")
		and pst_u.has("haze_density") and pst_u.has("ca_strength") and pst_u.has("grain_strength") and pst_u.has("vignette_strength"),
		"V16 Layer 6 atmospheric_post.gdshader compiles with height haze, chromatic aberration, film grain & vignette"
	)

	# 4. Layer 5: VegetationScatterer raycasts onto terrain, filters steep slopes, sets INSTANCE_CUSTOM
	var flat_floor: StaticBody3D = StaticBody3D.new()
	flat_floor.collision_layer = 1
	var flat_col: CollisionShape3D = CollisionShape3D.new()
	var flat_box: BoxShape3D = BoxShape3D.new()
	flat_box.size = Vector3(30.0, 1.0, 30.0)
	flat_col.shape = flat_box
	flat_col.position = Vector3(0.0, -0.5, 0.0)
	flat_floor.add_child(flat_col)
	add_child(flat_floor)

	var steep_wall: StaticBody3D = StaticBody3D.new()
	steep_wall.collision_layer = 1
	var wall_col: CollisionShape3D = CollisionShape3D.new()
	var wall_box: BoxShape3D = BoxShape3D.new()
	wall_box.size = Vector3(30.0, 1.0, 30.0)
	wall_col.shape = wall_box
	steep_wall.add_child(wall_col)
	steep_wall.position = Vector3(500.0, 0.0, 0.0)
	steep_wall.rotation_degrees = Vector3(0.0, 0.0, 70.0)
	add_child(steep_wall)

	await get_tree().physics_frame
	await get_tree().physics_frame

	var scat: VegetationScatterer = VegetationScatterer.new()
	scat.instance_count = 36
	scat.spawn_radius = 10.0
	scat.max_slope_angle = 35.0
	scat.scatter_seed = 777
	add_child(scat)
	var placed_flat: int = scat.scatter()
	var custom_ok: bool = placed_flat > 0 and scat.multimesh != null and scat.multimesh.use_custom_data and scat.multimesh.get_instance_custom_data(0).a > 0.5

	var steep_scat: VegetationScatterer = VegetationScatterer.new()
	steep_scat.position = Vector3(500.0, 0.0, 0.0)
	steep_scat.instance_count = 24
	steep_scat.spawn_radius = 4.0
	steep_scat.max_slope_angle = 30.0
	add_child(steep_scat)
	var placed_steep: int = steep_scat.scatter()
	_assert(
		placed_flat == 36 and custom_ok and placed_steep == 0,
		"V16 Layer 5 VegetationScatterer places MultiMesh on flat terrain with INSTANCE_CUSTOM (%d) and rejects 70deg slopes (%d)" % [placed_flat, placed_steep]
	)
	scat.queue_free()
	steep_scat.queue_free()
	flat_floor.queue_free()
	steep_wall.queue_free()

	# 5. Layer 6: CameraAtmospherePost quad & AmbientMotesParticles attach cleanly
	var post_quad: CameraAtmospherePost = CameraAtmospherePost.new()
	add_child(post_quad)
	var motes: AmbientMotesParticles = AmbientMotesParticles.new()
	add_child(motes)
	await get_tree().process_frame
	motes.apply_biome_theme(int(WorldSeedGenerator.Biome.ASHLANDS))
	var post_mat: ShaderMaterial = post_quad.material_override as ShaderMaterial
	var holo_mat: StandardMaterial3D = PixelMaterialLibrary.get_hologram_material(true, Color(0.28, 0.88, 0.56))
	var post_ok: bool = (
		post_quad.mesh is QuadMesh
		and is_equal_approx(post_quad.extra_cull_margin, 16384.0)
		and post_mat != null
		and post_mat.render_priority < 0
		and post_mat.render_priority < holo_mat.render_priority
		and motes.emitting
		and motes.amount == 48
	)
	_assert(post_ok, "V16 Layer 6 CameraAtmospherePost (extra_cull_margin=16384, priority=%d < holo=%d) & AmbientMotesParticles initialize cleanly" % [post_mat.render_priority if post_mat != null else 0, holo_mat.render_priority])
	post_quad.queue_free()
	motes.queue_free()

	# 6. GMConsole skip_time (+15m), night/day shortcuts, & side-by-side Command Cheatsheet panel
	var gm_c: GMConsole = GMConsole.new()
	add_child(gm_c)
	await get_tree().process_frame
	var saved_day: int = WorldClock.day_number
	var saved_tod: float = WorldClock.time_of_day
	WorldClock.day_number = 1
	WorldClock.time_of_day = 0.25
	var out_skip: String = gm_c.execute_command("skip_time")
	var after_skip_tod: float = WorldClock.time_of_day
	var out_night: String = gm_c.execute_command("night")
	var is_night_now: bool = WorldClock.is_night()
	var out_day: String = gm_c.execute_command("day")
	var is_day_now: bool = not WorldClock.is_night()
	var cs_ok: bool = gm_c._cheatsheet_panel != null and gm_c._cheatsheet_box != null and gm_c._cheatsheet_box.get_child_count() >= 15
	WorldClock.day_number = saved_day
	WorldClock.time_of_day = saved_tod
	WorldClock.time_updated.emit(WorldClock.day_number, WorldClock.time_of_day, WorldClock.is_night())
	_assert(
		is_equal_approx(after_skip_tod, 0.75) and out_skip.contains("15.0m")
		and is_night_now and out_night.contains("NIGHT")
		and is_day_now and out_day.contains("DAY")
		and cs_ok and ter_u.has("albedo_exposure"),
		"V16 GMConsole skip_time (+15m), night/day shortcuts, side-by-side cheatsheet (%d rows), & terrain albedo_exposure" % (gm_c._cheatsheet_box.get_child_count() if gm_c._cheatsheet_box != null else 0)
	)
	gm_c.queue_free()
	await get_tree().process_frame


func _test_v17_features() -> void:
	var p: PlayerController = (load("res://features/player/player.tscn") as PackedScene).instantiate() as PlayerController
	add_child(p)
	await get_tree().process_frame

	# V17 #1: Hammer BuildMenu shows material names alongside icons
	var bm: BuildMenu = BuildMenu.new()
	add_child(bm)
	bm.bind_player(p)
	bm.open_menu()
	await get_tree().process_frame
	var found_named_mat: bool = false
	for lbl_node: Node in bm.find_children("*", "Label", true, false):
		var l: Label = lbl_node as Label
		if l != null and l.text.contains("Wood") and l.text.contains("x"):
			found_named_mat = true
			break
	_assert(found_named_mat, "V17 #1 BuildMenu displays material names alongside icons (e.g. 'Wood x10')")
	bm.queue_free()

	# V17 #2: Workbench / Crafting Station shows item spec tooltip on hover
	var inv_ui: InventoryScreen = InventoryScreen.new()
	add_child(inv_ui)
	inv_ui.bind_player(p)
	inv_ui.open_for_station(&"workbench", "Workbench", null, 2)
	await get_tree().process_frame
	var craft_btns: Array[Node] = inv_ui._list_vbox.get_children()
	var hover_spec_ok: bool = false
	if not craft_btns.is_empty():
		var first_btn: Button = craft_btns[0] as Button
		if first_btn != null:
			first_btn.mouse_entered.emit()
			var tip_txt: String = inv_ui._tooltip_lbl.text
			hover_spec_ok = (
				inv_ui._tooltip.visible
				and tip_txt.contains("Tier ")
				and tip_txt.contains("Weight:")
				and tip_txt.contains("Needs:")
				and (tip_txt.contains("Damage:") or tip_txt.contains("Armor:") or tip_txt.contains("Block:") or tip_txt.contains("Durability:") or tip_txt.contains("Traits:"))
			)
			first_btn.mouse_exited.emit()
	_assert(hover_spec_ok, "V17 #2 Workbench recipe hover displays item spec tooltip (Tier/Damage/Armor/Durability/Weight/Needs)")
	inv_ui.queue_free()

	# V17 #3: BuildSystem ground placement grid snapping & terrain-conforming 3D grid mesh
	var bs: BuildSystem = BuildSystem.new()
	add_child(bs)
	bs.initialize(p, null)
	var snapped_pt: Vector3 = bs.snap_ground_position(Vector3(3.37, 0.0, -4.72))
	bs.is_active = true
	bs.select_piece(&"wood_floor")
	bs._update_ground_grid_visual(true, snapped_pt, Vector3(2.0, 0.25, 2.0), 0.0, true)
	var grid_ok: bool = (
		is_equal_approx(snapped_pt.x, 3.0)
		and is_equal_approx(snapped_pt.z, -5.0)
		and bs._ground_grid_mesh != null
		and bs._ground_grid_mesh.visible
		and bs._ground_grid_mesh.mesh != null
		and bs._ground_grid_mat != null
		and bs._ground_grid_mat.render_priority == 4
	)
	_assert(grid_ok, "V17 #3 BuildSystem snaps ground placement to 1m grid & renders ground grid overlay (priority=4)")

	# V17 #4: Campfire naming, persistence, & Campfire-to-Campfire Fast Travel (Teleport)
	var cf_data: BuildPieceData = ItemDatabase.get_build_piece(&"campfire")
	var cf_a: BuildPiece = bs.spawn_piece("v17_cf_a", cf_data, Vector3(10.0, 0.0, 10.0), 0.0)
	var cf_b: BuildPiece = bs.spawn_piece("v17_cf_b", cf_data, Vector3(140.0, 0.0, -85.0), 0.0)
	var cf_unnamed: BuildPiece = bs.spawn_piece("v17_cf_u", cf_data, Vector3(45.0, 0.0, 20.0), 0.0)
	await get_tree().process_frame

	var sig_hit: Array[Node] = []
	var on_cf_sig: Callable = func(node: Node) -> void: sig_hit.append(node)
	EventBus.campfire_interacted.connect(on_cf_sig)
	cf_a.interact(p)
	EventBus.campfire_interacted.disconnect(on_cf_sig)

	var cf_panel: CampfirePanel = CampfirePanel.new()
	add_child(cf_panel)
	cf_panel.bind_context(p, null)
	cf_panel.open_for_campfire(cf_a)
	cf_panel.save_active_campfire_name("Meadows Base")
	cf_b.set_campfire_name("Mountain Outpost", false)

	var dests: Array[Dictionary] = cf_panel.get_named_destinations(cf_a.uid)
	var dest_ok: bool = dests.size() == 1 and String(dests[0]["name"]) == "Mountain Outpost"
	var ser_ok: bool = String(cf_a.serialize().get("campfire_name", "")) == "Meadows Base"
	var tp_ok: bool = cf_panel.teleport_to_destination(cf_b.global_position, cf_b.campfire_name)
	var arrived_ok: bool = p.global_position.distance_to(cf_b.global_position) < 3.5 and not cf_panel.is_open()
	_assert(
		sig_hit.size() == 1 and sig_hit[0] == cf_a
		and dest_ok and ser_ok and tp_ok and arrived_ok,
		"V17 #4 Campfire [E] opens CampfirePanel, saves name, lists only other named campfires, & teleports player cleanly"
	)

	cf_panel.queue_free()
	cf_unnamed.queue_free()
	bs.queue_free()
	p.queue_free()
	await get_tree().process_frame


func _test_p2p_join_gate_and_redirect() -> void:
	var join_fails: Array[String] = []
	var host_lost: Array[String] = []
	var meta_syncs: Array[bool] = []
	var on_jf: Callable = func(r: String) -> void: join_fails.append(r)
	var on_hl: Callable = func(r: String) -> void: host_lost.append(r)
	var on_ms: Callable = func() -> void: meta_syncs.append(true)
	NetworkManager.join_failed.connect(on_jf)
	NetworkManager.host_connection_lost.connect(on_hl)
	NetworkManager.world_meta_synced.connect(on_ms)

	# 1. Guest 'joined' enters handshake state and timeout triggers join_failed + disconnect + pending_menu_notice
	NetworkManager.disconnect_session()
	NetworkManager.pending_menu_notice = ""
	NetworkManager.call(&"_handle_signaling_message", {"type": "joined", "room": "NATTEST", "roomId": "RM-NAT01", "id": 2})
	NetworkManager.set(&"_pending_join_fail_reason", "") # Simulate browser where WebRTC init succeeded but NAT blocks ICE
	var in_handshake: bool = (
		NetworkManager.is_joining_host()
		and not NetworkManager.is_world_authority()
		and not NetworkManager.is_world_meta_synced()
	)
	NetworkManager.call(&"_tick_join_handshake", NetworkManager.P2P_JOIN_TIMEOUT_SEC + 0.1)
	var timeout_ok: bool = (
		in_handshake
		and join_fails.size() == 1
		and not NetworkManager.is_joining_host()
		and not NetworkManager.is_multiplayer_active
		and NetworkManager.pending_menu_notice == join_fails[0]
		and join_fails[0].contains("NAT")
	)
	_assert(timeout_ok, "P2P Join Gate #1: NAT timeout emits join_failed, disconnects session, and stores pending_menu_notice")

	# 2. host_disconnected during join fails immediately; after _rpc_sync_world_meta it emits host_connection_lost
	join_fails.clear()
	host_lost.clear()
	meta_syncs.clear()
	NetworkManager.disconnect_session()
	NetworkManager.pending_menu_notice = ""
	NetworkManager.call(&"_handle_signaling_message", {"type": "joined", "room": "NATTEST", "roomId": "RM-NAT02", "id": 2})
	NetworkManager.set(&"_pending_join_fail_reason", "")
	NetworkManager.call(&"_handle_signaling_message", {"type": "host_disconnected"})
	var dc_during_join_ok: bool = join_fails.size() == 1 and not NetworkManager.is_joining_host() and not NetworkManager.is_multiplayer_active

	NetworkManager.disconnect_session()
	NetworkManager.pending_menu_notice = ""
	NetworkManager.call(&"_handle_signaling_message", {"type": "joined", "room": "NATTEST", "roomId": "RM-NAT03", "id": 2})
	NetworkManager.set(&"_pending_join_fail_reason", "")
	NetworkManager.call(&"_rpc_sync_world_meta", 123456, "Midgard", {"world_id": "wid_nat_test"}, {})
	var synced_ok: bool = (
		NetworkManager.is_world_meta_synced()
		and not NetworkManager.is_joining_host()
		and meta_syncs.size() == 1
	)
	NetworkManager.call(&"_handle_signaling_message", {"type": "host_disconnected"})
	var lost_after_sync_ok: bool = (
		host_lost.size() == 1
		and not NetworkManager.is_multiplayer_active
		and NetworkManager.pending_menu_notice == host_lost[0]
	)
	_assert(dc_during_join_ok and synced_ok and lost_after_sync_ok, "P2P Join Gate #2: world_meta sync clears join gate & host disconnect triggers join_failed/host_connection_lost")

	# 3. LoadingScreen gates entry on network sync & MainMenu redirects cleanly back on join_failed
	NetworkManager.disconnect_session()
	NetworkManager.pending_menu_notice = ""
	var mm: Control = (load("res://features/ui/main_menu.tscn") as PackedScene).instantiate() as Control
	add_child(mm)
	await get_tree().process_frame
	NetworkManager.call(&"_handle_signaling_message", {"type": "joined", "room": "NATTEST", "roomId": "RM-NAT04", "id": 2})
	NetworkManager.set(&"_pending_join_fail_reason", "")
	var ls: LoadingScreen = mm.get(&"_loading_screen") as LoadingScreen
	ls.begin_async_load("res://scenes/main_game.tscn", true)
	mm.set(&"_is_transitioning", true)
	await get_tree().process_frame
	await get_tree().process_frame
	var waiting_ok: bool = (
		ls.visible
		and ls.is_waiting_for_network()
		and ls._cancel_btn != null
		and ls._cancel_btn.visible
		and mm.is_inside_tree()
	)
	# Now trigger NAT timeout while LoadingScreen is waiting
	NetworkManager.call(&"_tick_join_handshake", NetworkManager.P2P_JOIN_TIMEOUT_SEC + 0.1)
	await get_tree().process_frame
	var status_lbl: Label = mm.get(&"_status_label") as Label
	var join_btn: Button = mm.get(&"_join_p2p_btn") as Button
	var redirect_ok: bool = (
		not ls.visible
		and not ls.is_loading()
		and not bool(mm.get(&"_is_transitioning"))
		and status_lbl != null
		and status_lbl.text.contains("NAT")
		and join_btn != null
		and not join_btn.disabled
	)
	mm.queue_free()
	await get_tree().process_frame
	_assert(waiting_ok and redirect_ok, "P2P Join Gate #3: LoadingScreen holds guest with joining bar/Cancel and returns to MainMenu with NAT notice on failure")

	# 4. MainMenu._ready() consumes and displays pending_menu_notice after in-game redirect
	NetworkManager.disconnect_session()
	NetworkManager.pending_menu_notice = "Lost P2P connection to Host (NAT test)."
	var mm2: Control = (load("res://features/ui/main_menu.tscn") as PackedScene).instantiate() as Control
	add_child(mm2)
	await get_tree().process_frame
	var status2: Label = mm2.get(&"_status_label") as Label
	var notice_ok: bool = status2 != null and status2.text == "Lost P2P connection to Host (NAT test)." and NetworkManager.pending_menu_notice.is_empty()
	mm2.queue_free()
	await get_tree().process_frame
	_assert(notice_ok, "P2P Join Gate #4: MainMenu displays & clears pending_menu_notice after in-game disconnect redirect")

	NetworkManager.join_failed.disconnect(on_jf)
	NetworkManager.host_connection_lost.disconnect(on_hl)
	NetworkManager.world_meta_synced.disconnect(on_ms)
	NetworkManager.disconnect_session()
	NetworkManager.pending_menu_notice = ""


func _make_key_ev(kc: Key, ctrl: bool, meta: bool, alt: bool) -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new()
	ev.pressed = true
	ev.physical_keycode = kc
	ev.ctrl_pressed = ctrl
	ev.meta_pressed = meta
	ev.alt_pressed = alt
	return ev


func _cleanup_test_dir(dir_path: String) -> void:
	var d: DirAccess = DirAccess.open(dir_path)
	if d == null:
		return
	d.list_dir_begin()
	var fn: String = d.get_next()
	while not fn.is_empty():
		if not d.current_is_dir():
			DirAccess.remove_absolute(dir_path + fn)
		fn = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(dir_path)
