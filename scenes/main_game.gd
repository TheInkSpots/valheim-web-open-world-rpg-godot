extends Node3D
## Main playable Valheim Web Edition world scene orchestrating:
## - Single shadow-casting Sun/Moon DirectionalLight (2-split CSM for WebGL 2.0) + Dynamic Atmosphere/Fog
## - Deterministic WorldStreamer (64m x 64m ZDO zones), SacrificialStones, OceanPlane
## - PlayerController, BuildSystem, EnemySpawner, Remote Multiplayer Viking Avatars
## - HUD, Inventory/Crafting/Skills/PvP, World Map, Build Menu, and Browser Pointer-Lock Overlay.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var world_streamer: WorldStreamer
var sacrificial_stones: SacrificialStones
var ocean_plane: OceanPlane
var player: PlayerController
var enemy_spawner: EnemySpawner
var build_system: BuildSystem
var sun_light: DirectionalLight3D
var world_env: WorldEnvironment

var hud: GameHUD
var inventory_screen: InventoryScreen
var world_map: WorldMapOverlay
var build_menu: BuildMenu
var social_panel: MultiplayerSocialPanel
var task_tracker: TaskTracker
var gm_console: GMConsole
var _pause_layer: PauseMenuOverlay
var _remote_avatars: Dictionary = {} # peer_id (int) -> RemoteVikingAvatar
var _active_loot: Dictionary = {} # loot_uid (String) -> LootPickup
var _active_ships: Dictionary = {} # ship_uid (String) -> ShipController
var _ship_sync_timer: float = 0.0
var _autosave_timer: float = 0.0


func _ready() -> void:
	add_to_group(&"loot_manager")
	add_to_group(&"ship_manager")
	_setup_lighting_and_atmosphere()
	_setup_world_and_systems()
	_setup_ui()

	WorldClock.time_updated.connect(_on_time_updated)
	WorldClock.weather_changed.connect(_on_weather_changed)
	WorldClock.wind_changed.connect(func(w_dir: Vector2, w_str: float) -> void:
		var wet: float = 1.0 if WorldClock.is_raining_or_storm() else 0.0
		PixelMaterialLibrary.sync_environment_shaders(w_dir, w_str, wet)
	)
	PixelMaterialLibrary.sync_environment_shaders(WorldClock.wind_direction, WorldClock.wind_strength, 1.0 if WorldClock.is_raining_or_storm() else 0.0)
	EventBus.game_started.connect(_on_world_synced)
	EventBus.biome_changed.connect(_on_biome_changed)
	EventBus.crafting_station_interacted.connect(_on_crafting_station_interacted)
	EventBus.chest_interacted.connect(_on_chest_interacted)
	EventBus.gm_teleport_requested.connect(func(pos: Vector3) -> void:
		if player != null:
			player.snap_to_ground(pos.y)
			player.global_position = pos
	)
	NetworkManager.remote_player_state_received.connect(_on_remote_player_state)
	NetworkManager.peer_list_changed.connect(_on_peer_list_changed)
	NetworkManager.remote_world_delta_received.connect(_on_remote_world_delta)
	NetworkManager.loot_grant_received.connect(_on_loot_grant_received)
	NetworkManager.enemy_attack_player_received.connect(_on_enemy_attack_player_received)
	NetworkManager.pvp_damage_received.connect(_on_pvp_damage_received)
	NetworkManager.ship_snapshot_received.connect(_on_ship_snapshot_received)
	NetworkManager.ship_control_requested.connect(_on_ship_control_requested)
	NetworkManager.full_world_state_requested.connect(_on_full_world_state_requested)
	WebPlatformBridge.pointer_lock_changed.connect(_on_pointer_lock_changed)

	_on_peer_list_changed(NetworkManager.connected_peers)

	if DisplayServer.get_name() != "headless":
		WebPlatformBridge.request_pointer_lock()
		call_deferred(&"_ensure_initial_pointer_lock")
	WebPlatformBridge.set_leave_guard(true)

	EventBus.notification_posted.emit(
		tr("NOTIFY_WELCOME_FMT") % [SaveManager.active_world_name, SaveManager.active_world_seed],
		Color(0.96, 0.86, 0.52)
	)


func _exit_tree() -> void:
	DungeonPortal.reset_runtime_state()
	WebPlatformBridge.set_leave_guard(false)


func _ensure_initial_pointer_lock() -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	if player == null or not is_instance_valid(player) or player.ui_blocking_input:
		return
	WebPlatformBridge.request_pointer_lock()
	await get_tree().process_frame
	if is_inside_tree() and player != null and is_instance_valid(player) and not player.ui_blocking_input and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		WebPlatformBridge.request_pointer_lock()


func _process(delta: float) -> void:
	_autosave_timer += delta
	if _autosave_timer >= 180.0 and player != null:
		_autosave_timer = 0.0
		GameSession.save_now(player)

	if NetworkManager.is_world_authority() and NetworkManager.is_multiplayer_active and not _active_ships.is_empty() and NetworkManager.connected_peers.size() > 1:
		_ship_sync_timer += delta
		if _ship_sync_timer >= 0.1:
			_ship_sync_timer = 0.0
			_broadcast_ship_snapshot()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var top_kc: Key = (event as InputEventKey).physical_keycode
		if (top_kc == KEY_QUOTELEFT or top_kc == KEY_F5) and gm_console != null and gm_console.is_allowed():
			gm_console.toggle_console()
			_set_ui_mode(gm_console.is_open())
			get_viewport().set_input_as_handled()
			return

	if gm_console != null and gm_console.is_open():
		if event.is_action_pressed(&"pause_menu"):
			gm_console.close_console()
			_resume_gameplay()
			get_viewport().set_input_as_handled()
		return

	if social_panel != null and social_panel.is_open():
		if event.is_action_pressed(&"pause_menu"):
			social_panel.close_panel()
			get_viewport().set_input_as_handled()
		return

	var is_esc: bool = event.is_action_pressed(&"pause_menu") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and ((event as InputEventKey).keycode == KEY_ESCAPE or (event as InputEventKey).physical_keycode == KEY_ESCAPE))
	if is_esc:
		_handle_escape()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed(&"toggle_inventory"):
		_toggle_inventory()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"toggle_map"):
		_toggle_map()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: Key = (event as InputEventKey).physical_keycode
		var raw_kc: Key = (event as InputEventKey).keycode
		if kc == KEY_B:
			_toggle_build_menu()
			get_viewport().set_input_as_handled()
		elif kc == KEY_J and task_tracker != null:
			task_tracker.toggle_tracker()
			get_viewport().set_input_as_handled()
		elif kc == KEY_O:
			_toggle_social_panel(false)
			get_viewport().set_input_as_handled()
		elif raw_kc == KEY_ENTER or raw_kc == KEY_KP_ENTER or kc == KEY_ENTER or kc == KEY_KP_ENTER:
			_toggle_social_panel(true)
			get_viewport().set_input_as_handled()


func _setup_lighting_and_atmosphere() -> void:
	sun_light = DirectionalLight3D.new()
	sun_light.name = "SunLight"
	sun_light.shadow_enabled = true
	# WebGL 2.0 optimization: limit cascaded shadow splits to 2
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun_light.directional_shadow_max_distance = 110.0
	sun_light.light_energy = 1.25
	sun_light.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
	add_child(sun_light)

	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	var env: Environment = Environment.new()
	var sky: Sky = Sky.new()
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.24, 0.44, 0.72)
	sky_mat.sky_horizon_color = Color(0.68, 0.76, 0.84)
	sky_mat.ground_horizon_color = Color(0.45, 0.52, 0.46)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65
	env.fog_enabled = true
	env.fog_light_color = Color(0.66, 0.75, 0.82)
	env.fog_density = 0.0045
	world_env.environment = env
	add_child(world_env)


func _setup_world_and_systems() -> void:
	world_streamer = WorldStreamer.new()
	world_streamer.name = "WorldStreamer"
	add_child(world_streamer)

	sacrificial_stones = SacrificialStones.new()
	sacrificial_stones.name = "SacrificialStones"
	add_child(sacrificial_stones)

	ocean_plane = OceanPlane.new()
	ocean_plane.name = "OceanPlane"
	add_child(ocean_plane)

	player = PLAYER_SCENE.instantiate() as PlayerController
	player.name = "Player"
	add_child(player)

	DungeonPortal.reset_runtime_state()
	world_streamer.initialize(SaveManager.active_world_seed, player)
	var origin_y: float = world_streamer.get_height_at(0.0, 0.0)
	sacrificial_stones.global_position = Vector3(0.0, origin_y, 0.0)
	player.respawn_position = _compute_spawn_position(origin_y)

	if not SaveManager.player_state.is_empty():
		player.deserialize_player(SaveManager.player_state)
		if not player.active_dungeon.is_empty():
			var restored: bool = DungeonPortal.restore_saved_dungeon(self, player, player.active_dungeon)
			if restored:
				var rpos: Variant = player.active_dungeon.get("return_pos", [])
				if rpos is Array and (rpos as Array).size() == 3:
					var ra: Array = rpos as Array
					world_streamer.update_around_position(Vector3(float(ra[0]), float(ra[1]), float(ra[2])))
			else:
				player.active_dungeon.clear()
				world_streamer.update_around_position(player.respawn_position)
				var fb_y: float = maxf(player.respawn_position.y, world_streamer.get_height_at(player.respawn_position.x, player.respawn_position.z) + 0.5)
				player.global_position = Vector3(player.respawn_position.x, fb_y, player.respawn_position.z)
				player.snap_to_ground(fb_y)
		elif player.global_position.y >= DungeonPortal.POCKET_BASE_Y - 100.0:
			# Rescue legacy saves saved inside sky-pocket before active_dungeon persistence existed
			world_streamer.update_around_position(player.respawn_position)
			var rescue_y: float = maxf(player.respawn_position.y, world_streamer.get_height_at(player.respawn_position.x, player.respawn_position.z) + 0.5)
			player.global_position = Vector3(player.respawn_position.x, rescue_y, player.respawn_position.z)
			player.snap_to_ground(rescue_y)
		else:
			world_streamer.update_around_position(player.global_position)
			var safe_y: float = maxf(player.global_position.y, world_streamer.get_height_at(player.global_position.x, player.global_position.z) + 0.25)
			player.global_position.y = safe_y
			player.snap_to_ground(safe_y)
	else:
		player.global_position = player.respawn_position
		world_streamer.update_around_position(player.global_position)

	ocean_plane.follow_target = player

	build_system = BuildSystem.new()
	build_system.name = "BuildSystem"
	add_child(build_system)
	build_system.initialize(player, world_streamer)

	enemy_spawner = EnemySpawner.new()
	enemy_spawner.name = "EnemySpawner"
	add_child(enemy_spawner)
	enemy_spawner.initialize(world_streamer, player)

	reload_saved_ships()


func _setup_ui() -> void:
	hud = GameHUD.new()
	hud.name = "GameHUD"
	add_child(hud)
	hud.bind_player(player)
	hud.bind_world(world_streamer, _remote_avatars)

	inventory_screen = InventoryScreen.new()
	inventory_screen.name = "InventoryScreen"
	add_child(inventory_screen)
	inventory_screen.bind_player(player)
	inventory_screen.closed.connect(_resume_gameplay)

	world_map = WorldMapOverlay.new()
	world_map.name = "WorldMapOverlay"
	add_child(world_map)
	world_map.bind_world(world_streamer, player)
	world_map.closed.connect(_resume_gameplay)

	build_menu = BuildMenu.new()
	build_menu.name = "BuildMenu"
	add_child(build_menu)
	build_menu.bind_player(player)
	build_menu.piece_selected.connect(func(pid: StringName) -> void: build_system.select_piece(pid))
	build_menu.closed.connect(_resume_gameplay)

	social_panel = MultiplayerSocialPanel.new()
	social_panel.name = "MultiplayerSocialPanel"
	add_child(social_panel)
	social_panel.closed.connect(_resume_gameplay)

	task_tracker = TaskTracker.new()
	task_tracker.name = "TaskTracker"
	add_child(task_tracker)
	task_tracker.bind_player(player)
	task_tracker.journal_toggled.connect(func(is_open: bool) -> void:
		if is_open:
			_close_all_modals(false)
		_set_ui_mode(is_open)
	)

	gm_console = GMConsole.new()
	gm_console.name = "GMConsole"
	add_child(gm_console)
	gm_console.bind_context(player, enemy_spawner, task_tracker)
	gm_console.closed.connect(_resume_gameplay)

	_build_pause_overlay()


func _build_pause_overlay() -> void:
	_pause_layer = PauseMenuOverlay.new()
	_pause_layer.name = "PauseOverlay"
	add_child(_pause_layer)
	_pause_layer.resume_requested.connect(_resume_gameplay)
	_pause_layer.social_requested.connect(func() -> void:
		_close_all_modals()
		social_panel.open_panel(false)
		_set_ui_mode(true)
	)
	_pause_layer.tasks_toggled.connect(func() -> void:
		if task_tracker != null:
			task_tracker.toggle_tracker()
	)
	_pause_layer.save_requested.connect(func() -> void:
		GameSession.save_now(player)
	)
	_pause_layer.save_as_requested.connect(func(save_name: String) -> void:
		_pause_layer.report_save_result(GameSession.save_as(player, save_name))
	)
	_pause_layer.download_requested.connect(func() -> void:
		SaveManager.download_save_file(player.serialize_player())
	)
	_pause_layer.exit_to_menu_requested.connect(func() -> void:
		GameSession.save_and_exit_to_menu(get_tree(), player)
	)
	_pause_layer.quit_requested.connect(func() -> void:
		GameSession.save_now(player)
		get_tree().quit()
	)
	_pause_layer.settings_changed.connect(func(cfg: Dictionary) -> void:
		var gmp: Dictionary = cfg.get("gameplay", {})
		if task_tracker != null and gmp.has("show_tasks"):
			task_tracker.visible = bool(gmp["show_tasks"])
	)


func _toggle_inventory() -> void:
	if inventory_screen.visible:
		inventory_screen.close_screen()
	else:
		_close_all_modals()
		inventory_screen.open_screen()
		_set_ui_mode(true)


func _toggle_map() -> void:
	if world_map.visible:
		world_map.toggle_map()
	else:
		_close_all_modals()
		world_map.toggle_map()
		_set_ui_mode(true)


func _toggle_build_menu() -> void:
	if build_menu.visible:
		build_menu.close_menu()
	else:
		_close_all_modals()
		if build_system != null:
			build_menu.set_selected_piece(build_system.selected_piece_id)
		build_menu.open_menu()
		_set_ui_mode(true)


func _toggle_social_panel(focus_chat: bool) -> void:
	if social_panel.is_open():
		social_panel.close_panel()
	else:
		_close_all_modals()
		social_panel.open_panel(focus_chat)
		_set_ui_mode(true)


func _handle_escape() -> void:
	if _pause_layer != null and _pause_layer.is_open():
		if not _pause_layer.handle_escape():
			_resume_gameplay()
	elif inventory_screen.visible or world_map.visible or build_menu.visible or (social_panel != null and social_panel.is_open()) or (gm_console != null and gm_console.is_open()) or (task_tracker != null and task_tracker.is_journal_open()):
		_close_all_modals()
		_resume_gameplay()
	else:
		if _pause_layer != null:
			_pause_layer.open_menu()
		_set_ui_mode(true)


func _close_all_modals(close_journal: bool = true) -> void:
	inventory_screen.visible = false
	world_map.visible = false
	build_menu.visible = false
	if close_journal and task_tracker != null:
		task_tracker.close_journal()
	if gm_console != null:
		gm_console.visible = false
	if social_panel != null and social_panel.is_open():
		social_panel.close_panel()
	if _pause_layer != null:
		_pause_layer.close_menu()


func _set_ui_mode(open: bool) -> void:
	player.ui_blocking_input = open
	if open:
		WebPlatformBridge.release_pointer_lock()
	else:
		WebPlatformBridge.request_pointer_lock()


func _resume_gameplay() -> void:
	inventory_screen.visible = false
	world_map.visible = false
	build_menu.visible = false
	if task_tracker != null and task_tracker.is_journal_open():
		task_tracker.close_journal()
		return
	if gm_console != null:
		gm_console.visible = false
	if social_panel != null and social_panel.is_open():
		social_panel.visible = true
		social_panel.close_panel()
		return
	if _pause_layer != null:
		_pause_layer.close_menu()
	_set_ui_mode(false)


func _on_pointer_lock_changed(locked: bool) -> void:
	var social_open: bool = social_panel != null and social_panel.is_open()
	var gm_open: bool = gm_console != null and gm_console.is_open()
	var journal_open: bool = task_tracker != null and task_tracker.is_journal_open()
	if not locked and not inventory_screen.visible and not world_map.visible and not build_menu.visible and not social_open and not gm_open and not journal_open:
		if _pause_layer != null and not _pause_layer.is_open():
			_pause_layer.open_menu()
		player.ui_blocking_input = true


func _on_time_updated(_day: int, norm_time: float, is_night: bool) -> void:
	if sun_light == null or world_env == null:
		return
	var elev: float = WorldClock.get_sun_elevation_rad()
	sun_light.rotation.x = -maxf(0.18, absf(elev))
	sun_light.rotation.y = norm_time * TAU
	sun_light.light_energy = 0.35 if is_night else lerpf(0.7, 1.35, clampf(sin(elev), 0.0, 1.0))
	sun_light.light_color = Color(0.55, 0.68, 0.96) if is_night else Color(1.0, 0.94, 0.82)
	world_env.environment.ambient_light_energy = 0.28 if is_night else 0.68


func _on_weather_changed(new_weather: WorldClock.WeatherState) -> void:
	if world_env == null:
		return
	var base_density: float = 0.0042
	match new_weather:
		WorldClock.WeatherState.FOG:
			base_density = 0.018
		WorldClock.WeatherState.THUNDERSTORM:
			base_density = 0.011
		WorldClock.WeatherState.RAIN, WorldClock.WeatherState.SNOWSTORM:
			base_density = 0.0085
	if world_streamer != null and player != null:
		if world_streamer.get_biome_at(player.global_position.x, player.global_position.z) == WorldSeedGenerator.Biome.MISTLANDS:
			base_density = 0.008 if player.inventory_component.has_item(&"wisplight", 1) else 0.045
	world_env.environment.fog_density = base_density
	var wet: float = 1.0 if new_weather in [WorldClock.WeatherState.RAIN, WorldClock.WeatherState.THUNDERSTORM] else 0.0
	PixelMaterialLibrary.sync_environment_shaders(WorldClock.wind_direction, WorldClock.wind_strength, wet)


func _on_biome_changed(_biome_id: int, _biome_name: String) -> void:
	_on_weather_changed(WorldClock.current_weather)


func _on_crafting_station_interacted(station_id: StringName, station_name: String, station_node: Node, station_level: int) -> void:
	if inventory_screen == null:
		return
	_close_all_modals()
	inventory_screen.open_for_station(station_id, station_name, station_node as BuildPiece, station_level)
	_set_ui_mode(true)


func _on_chest_interacted(chest_piece: Node) -> void:
	if inventory_screen == null or chest_piece == null or not chest_piece.has_method(&"withdraw_from_chest"):
		return
	_close_all_modals()
	inventory_screen.open_chest(chest_piece)
	_set_ui_mode(true)


func _compute_spawn_position(origin_y: float) -> Vector3:
	var peer_idx: int = 0
	if NetworkManager.is_multiplayer_active and multiplayer.multiplayer_peer != null:
		peer_idx = absi(multiplayer.get_unique_id()) % NetworkManager.MAX_PLAYERS
	if peer_idx == 0:
		return Vector3(0.0, origin_y + 1.2, 4.5)
	var angle: float = (float(peer_idx) / float(NetworkManager.MAX_PLAYERS)) * TAU
	return Vector3(cos(angle) * 4.5, origin_y + 1.2, sin(angle) * 4.5)


func _on_world_synced(world_seed: int, _world_name: String) -> void:
	if world_streamer == null or player == null:
		return
	if not NetworkManager.is_world_authority():
		if enemy_spawner != null:
			enemy_spawner.clear_all_enemies()
		_clear_all_loot()
	world_streamer.initialize(world_seed, player)
	var origin_y: float = world_streamer.get_height_at(0.0, 0.0)
	if sacrificial_stones != null:
		sacrificial_stones.global_position = Vector3(0.0, origin_y, 0.0)
		sacrificial_stones.refresh_hung_trophies()
	if build_system != null:
		build_system.reload_saved_buildings()
	reload_saved_ships()
	player.respawn_position = _compute_spawn_position(origin_y)
	var py: float = world_streamer.get_height_at(player.global_position.x, player.global_position.z)
	if absf(player.global_position.y - (py + 1.2)) > 2.5 or player.global_position.y < py + 0.5:
		player.snap_to_ground(py + 1.2)
	world_streamer.update_around_position(player.global_position)


func spawn_world_loot(loot_uid: String, item_id: StringName, amount: int, world_pos: Vector3, broadcast: bool = true) -> LootPickup:
	if _active_loot.has(loot_uid):
		var existing: LootPickup = _active_loot[loot_uid]
		if existing != null and is_instance_valid(existing):
			return existing
	var pickup: LootPickup = LootPickup.new()
	pickup.loot_uid = loot_uid
	pickup.item_id = item_id
	pickup.amount = amount
	add_child(pickup)
	pickup.global_position = world_pos
	_active_loot[loot_uid] = pickup
	if broadcast:
		NetworkManager.broadcast_world_delta(&"spawn_loot", {
			"uid": loot_uid,
			"item_id": String(item_id),
			"amount": amount,
			"pos": [snappedf(world_pos.x, 0.02), snappedf(world_pos.y, 0.02), snappedf(world_pos.z, 0.02)],
		})
	return pickup


func untrack_world_loot(loot_uid: String) -> void:
	_active_loot.erase(loot_uid)


func _clear_all_loot() -> void:
	for uid_var: Variant in _active_loot.keys():
		var p: LootPickup = _active_loot[uid_var]
		if p != null and is_instance_valid(p):
			p.queue_free()
	_active_loot.clear()


func spawn_synced_ship(ship_uid: String, v_type: StringName, world_pos: Vector3, rot_y: float, broadcast: bool = true) -> ShipController:
	if _active_ships.has(ship_uid):
		var existing: ShipController = _active_ships[ship_uid]
		if existing != null and is_instance_valid(existing):
			return existing
	var ship: ShipController = ShipController.new()
	ship.ship_uid = ship_uid
	ship.is_network_puppet = not NetworkManager.is_world_authority()
	ship.configure_vessel(v_type)
	add_child(ship)
	ship.global_position = world_pos
	ship.rotation.y = rot_y
	_active_ships[ship_uid] = ship
	if broadcast:
		NetworkManager.broadcast_world_delta(&"spawn_ship", {
			"uid": ship_uid,
			"vessel_type": String(v_type),
			"pos": [snappedf(world_pos.x, 0.02), snappedf(world_pos.y, 0.02), snappedf(world_pos.z, 0.02)],
			"rot_y": snappedf(rot_y, 0.02),
		})
	return ship


func reload_saved_ships() -> void:
	for uid_var: Variant in _active_ships.keys():
		var s: ShipController = _active_ships[uid_var]
		if s != null and is_instance_valid(s):
			s.queue_free()
	_active_ships.clear()
	var saved: Array = SaveManager.world_deltas.get("ships", [])
	for entry_var: Variant in saved:
		if not (entry_var is Dictionary):
			continue
		var entry: Dictionary = entry_var as Dictionary
		var uid: String = String(entry.get("uid", ""))
		var p: Array = entry.get("pos", [])
		if not uid.is_empty() and p.size() == 3:
			spawn_synced_ship(uid, StringName(String(entry.get("vessel_type", "karve"))), Vector3(float(p[0]), float(p[1]), float(p[2])), float(entry.get("rot_y", 0.0)), false)


func _serialize_all_ships() -> Array:
	var list: Array = []
	var stale: Array[String] = []
	for uid_var: Variant in _active_ships.keys():
		var uid: String = String(uid_var)
		var s: ShipController = _active_ships[uid]
		if s == null or not is_instance_valid(s):
			stale.append(uid)
			continue
		list.append(s.serialize_network_state())
		SaveManager.update_ship_transform(uid, s.global_position, s.rotation.y)
	for uid: String in stale:
		_active_ships.erase(uid)
	return list


func _broadcast_ship_snapshot() -> void:
	NetworkManager.broadcast_ship_snapshot(_serialize_all_ships())


func _on_ship_snapshot_received(ships: Array) -> void:
	if NetworkManager.is_world_authority():
		return
	var seen: Dictionary = {}
	for entry_var: Variant in ships:
		if not (entry_var is Dictionary):
			continue
		var d: Dictionary = entry_var as Dictionary
		var uid: String = String(d.get("uid", ""))
		if uid.is_empty():
			continue
		seen[uid] = true
		var s: ShipController = _active_ships.get(uid, null)
		if s == null or not is_instance_valid(s):
			s = spawn_synced_ship(uid, StringName(String(d.get("vtype", "karve"))), Vector3(float(d.get("x", 0.0)), float(d.get("y", 0.0)), float(d.get("z", 0.0))), float(d.get("yaw", 0.0)), false)
		s.apply_network_state(d)
	var stale: Array[String] = []
	for uid_var: Variant in _active_ships.keys():
		var uid: String = String(uid_var)
		if not seen.has(uid):
			stale.append(uid)
	for uid: String in stale:
		var old_s: ShipController = _active_ships[uid]
		if old_s != null and is_instance_valid(old_s):
			old_s.queue_free()
		_active_ships.erase(uid)


func _on_ship_control_requested(sender_id: int, ship_uid: String, control: Dictionary) -> void:
	if not NetworkManager.is_world_authority():
		return
	var ship: ShipController = _active_ships.get(ship_uid, null)
	if ship == null or not is_instance_valid(ship):
		return
	var act: String = String(control.get("act", ""))
	match act:
		"mount":
			if ship.pilot == null and ship.pilot_peer_id == 0:
				ship.pilot_peer_id = sender_id
		"release":
			if ship.pilot_peer_id == sender_id:
				ship.pilot_peer_id = 0
				ship.rudder_input = 0.0
		"throttle":
			if ship.pilot_peer_id == sender_id:
				ship.throttle = clampi(ship.throttle + int(control.get("step", 0)), -1, 3)
		"rudder":
			if ship.pilot_peer_id == sender_id:
				ship.rudder_input = clampf(float(control.get("steer", 0.0)), -1.0, 1.0)
				ship.moder_tailwind_active = bool(control.get("moder", false))


func _on_remote_world_delta(delta_type: StringName, payload: Dictionary) -> void:
	match delta_type:
		&"spawn_loot":
			var uid: String = String(payload.get("uid", ""))
			var p: Array = payload.get("pos", [])
			if not uid.is_empty() and p.size() == 3:
				spawn_world_loot(uid, StringName(String(payload.get("item_id", "wood"))), int(payload.get("amount", 1)), Vector3(float(p[0]), float(p[1]), float(p[2])), false)
		&"remove_loot":
			var uid: String = String(payload.get("uid", ""))
			var pickup: LootPickup = _active_loot.get(uid, null)
			if pickup != null and is_instance_valid(pickup):
				pickup.queue_free()
			_active_loot.erase(uid)
		&"claim_loot":
			if not NetworkManager.is_world_authority():
				return
			var uid: String = String(payload.get("uid", ""))
			var peer_id: int = int(payload.get("peer_id", 0))
			var pickup: LootPickup = _active_loot.get(uid, null)
			if pickup == null or not is_instance_valid(pickup) or peer_id <= 0:
				return
			var item_id: StringName = pickup.item_id
			var amt: int = pickup.amount
			_active_loot.erase(uid)
			pickup.queue_free()
			NetworkManager.broadcast_world_delta(&"remove_loot", {"uid": uid})
			NetworkManager.grant_loot_to_peer(peer_id, item_id, amt)
		&"forsaken_power_cast":
			var p: Array = payload.get("pos", [])
			var boss_id: StringName = StringName(String(payload.get("boss_id", "")))
			if p.size() == 3 and boss_id != &"" and player != null:
				var cast_pos: Vector3 = Vector3(float(p[0]), float(p[1]), float(p[2]))
				if player.global_position.distance_to(cast_pos) <= 10.0:
					player.survival_stats.apply_shared_forsaken_power(boss_id)


func _on_pvp_damage_received(attacker_peer_id: int, dmg_payload: Dictionary) -> void:
	if player == null or not player.survival_stats.pvp_enabled:
		return
	var attacker_node: Node = _remote_avatars.get(attacker_peer_id, null)
	player.receive_damage(NetworkManager.unpack_damage_data(dmg_payload), attacker_node)


func _on_loot_grant_received(item_id: StringName, amount: int) -> void:
	if player != null and player.give_item(item_id, amount):
		ProceduralAudio.play_sfx(&"pickup", -10.0)


func _on_enemy_attack_player_received(enemy_net_id: int, dmg_payload: Dictionary) -> void:
	if player == null:
		return
	var enemy_node: Node = enemy_spawner.get_enemy_by_id(enemy_net_id) if enemy_spawner != null else null
	player.receive_damage(NetworkManager.unpack_damage_data(dmg_payload), enemy_node)


func _on_full_world_state_requested(peer_id: int) -> void:
	if not NetworkManager.is_world_authority():
		return
	for uid_var: Variant in _active_loot.keys():
		var p: LootPickup = _active_loot[uid_var]
		if p != null and is_instance_valid(p):
			NetworkManager.send_world_delta_to_peer(peer_id, &"spawn_loot", {
				"uid": p.loot_uid,
				"item_id": String(p.item_id),
				"amount": p.amount,
				"pos": [snappedf(p.global_position.x, 0.02), snappedf(p.global_position.y, 0.02), snappedf(p.global_position.z, 0.02)],
			})
	NetworkManager.send_ship_snapshot_to_peer(peer_id, _serialize_all_ships())


func _on_remote_player_state(peer_id: int, state: Dictionary) -> void:
	var local_id: int = 1
	if NetworkManager.is_multiplayer_active and multiplayer.multiplayer_peer != null:
		local_id = multiplayer.get_unique_id()
	if peer_id == local_id:
		return
	var avatar: RemoteVikingAvatar = _remote_avatars.get(peer_id, null)
	if avatar == null or not is_instance_valid(avatar):
		avatar = RemoteVikingAvatar.new()
		var peer_info: Dictionary = NetworkManager.connected_peers.get(peer_id, {})
		var pname: String = String(peer_info.get("name", "Viking_%d" % peer_id))
		var is_h: bool = peer_id == 1 or bool(peer_info.get("is_host", false))
		var pvp: bool = bool(state.get("pvp", peer_info.get("pvp", false)))
		add_child(avatar)
		avatar.setup(peer_id, pname, is_h, pvp)
		_remote_avatars[peer_id] = avatar
	avatar.apply_network_state(state)


func _on_peer_list_changed(peers: Dictionary) -> void:
	var to_remove: Array[int] = []
	for pid_var: Variant in _remote_avatars.keys():
		var pid: int = int(pid_var)
		if not peers.has(pid):
			to_remove.append(pid)
		else:
			var avatar: RemoteVikingAvatar = _remote_avatars[pid]
			if is_instance_valid(avatar):
				var info: Dictionary = peers[pid]
				avatar.update_profile(
					String(info.get("name", "Viking_%d" % pid)),
					pid == 1 or bool(info.get("is_host", false)),
					bool(info.get("pvp", false))
				)
	for pid: int in to_remove:
		var dead_avatar: RemoteVikingAvatar = _remote_avatars[pid]
		if is_instance_valid(dead_avatar):
			dead_avatar.queue_free()
		_remote_avatars.erase(pid)
