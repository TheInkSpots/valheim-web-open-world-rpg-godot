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
var atmosphere_rig: OutdoorAtmosphereRig
var ambient_motes: AmbientMotesParticles

var hud: GameHUD
var inventory_screen: InventoryScreen
var world_map: WorldMapOverlay
var build_menu: BuildMenu
var campfire_panel: CampfirePanel
var social_panel: MultiplayerSocialPanel
var task_tracker: TaskTracker
var gm_console: GMConsole
var _pause_layer: PauseMenuOverlay
var _remote_avatars: Dictionary = {} # peer_id (int) -> RemoteVikingAvatar
var _remote_projectiles: Dictionary = {} # proj_id (int) -> Projectile
var _active_loot: Dictionary = {} # loot_uid (String) -> LootPickup
var _active_ships: Dictionary = {} # ship_uid (String) -> ShipController
var _last_ship_states: Dictionary = {} # ship_uid (String) -> Dictionary
var _ship_sync_timer: float = 0.0
var _autosave_timer: float = 0.0
var _returning_to_menu: bool = false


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
	EventBus.campfire_interacted.connect(_on_campfire_interacted)
	EventBus.gm_teleport_requested.connect(func(pos: Vector3) -> void:
		if player != null:
			player.snap_to_ground(pos.y)
			player.global_position = pos
	)
	NetworkManager.remote_player_state_received.connect(_on_remote_player_state)
	NetworkManager.remote_player_action_received.connect(_on_remote_player_action)
	NetworkManager.remote_player_public_status_received.connect(_on_remote_player_public_status)
	NetworkManager.remote_projectile_spawned.connect(_on_remote_projectile_spawned)
	NetworkManager.remote_projectile_hit.connect(_on_remote_projectile_hit)
	NetworkManager.peer_list_changed.connect(_on_peer_list_changed)
	NetworkManager.remote_world_delta_received.connect(_on_remote_world_delta)
	NetworkManager.zone_delta_bundle_received.connect(_on_zone_delta_bundle_received)
	NetworkManager.chest_open_requested.connect(_on_chest_open_requested)
	NetworkManager.chest_close_requested.connect(_on_chest_close_requested)
	NetworkManager.chest_transfer_requested.connect(_on_chest_transfer_requested)
	NetworkManager.loot_grant_received.connect(_on_loot_grant_received)
	NetworkManager.enemy_attack_player_received.connect(_on_enemy_attack_player_received)
	NetworkManager.pvp_damage_received.connect(_on_pvp_damage_received)
	NetworkManager.ship_snapshot_received.connect(_on_ship_snapshot_received)
	NetworkManager.ship_control_requested.connect(_on_ship_control_requested)
	NetworkManager.full_world_state_requested.connect(_on_full_world_state_requested)
	NetworkManager.host_connection_lost.connect(_on_host_connection_lost)
	NetworkManager.join_failed.connect(_on_host_connection_lost)
	WebPlatformBridge.pointer_lock_changed.connect(_on_pointer_lock_changed)

	_on_peer_list_changed(NetworkManager.connected_peers)
	NetworkManager.replay_cached_remote_peers()
	if NetworkManager.has_pending_terrain_ready() and not NetworkManager.is_world_authority() and player != null:
		NetworkManager.notify_terrain_ready(player.global_position)

	if DisplayServer.get_name() != "headless":
		WebPlatformBridge.request_pointer_lock()
		call_deferred(&"_ensure_initial_pointer_lock")
	WebPlatformBridge.set_leave_guard(true)

	EventBus.notification_posted.emit(
		tr("NOTIFY_WELCOME_FMT") % [SaveManager.active_world_name, SaveManager.active_world_seed],
		Color(0.96, 0.86, 0.52)
	)


func _exit_tree() -> void:
	if NetworkManager.host_connection_lost.is_connected(_on_host_connection_lost):
		NetworkManager.host_connection_lost.disconnect(_on_host_connection_lost)
	if NetworkManager.join_failed.is_connected(_on_host_connection_lost):
		NetworkManager.join_failed.disconnect(_on_host_connection_lost)
	DungeonPortal.reset_runtime_state()
	WebPlatformBridge.set_leave_guard(false)


func _on_host_connection_lost(reason: String) -> void:
	if _returning_to_menu or not is_inside_tree():
		return
	_returning_to_menu = true
	if player != null and is_instance_valid(player):
		GameSession.save_character_now(player)
	if not reason.is_empty():
		NetworkManager.pending_menu_notice = reason
	WebPlatformBridge.release_pointer_lock()
	WebPlatformBridge.set_leave_guard(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if get_tree() != null:
		get_tree().change_scene_to_file(GameSession.MAIN_MENU_SCENE)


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
		if _ship_sync_timer >= 0.05: # 20 Hz, dirty ships only
			_ship_sync_timer = 0.0
			_broadcast_ship_snapshot()


func _input(event: InputEvent) -> void:
	# Handle Tab/toggle_inventory before Godot GUI ui_focus_next consumes Tab inside InventoryScreen.
	if event.is_action_pressed(&"toggle_inventory") and not event.is_echo():
		var gm_open: bool = gm_console != null and gm_console.is_open()
		var social_open: bool = social_panel != null and social_panel.is_open()
		var pause_open: bool = _pause_layer != null and _pause_layer.is_open()
		var campfire_open: bool = campfire_panel != null and campfire_panel.is_open()
		var focus_owner: Control = get_viewport().gui_get_focus_owner()
		if gm_open or social_open or pause_open or campfire_open or focus_owner is LineEdit or focus_owner is TextEdit:
			return
		_toggle_inventory()
		get_viewport().set_input_as_handled()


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

	if event.is_action_pressed(&"toggle_map"):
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
	atmosphere_rig = OutdoorAtmosphereRig.new()
	atmosphere_rig.name = "OutdoorAtmosphereRig"
	atmosphere_rig.sun_elevation_deg = 32.0
	atmosphere_rig.sun_azimuth_deg = -35.0
	atmosphere_rig.shadow_splits = 2 # WebGL 2.0 CSM budget
	atmosphere_rig.shadow_max_distance = 110.0
	atmosphere_rig.fog_density = 0.0045
	add_child(atmosphere_rig)
	sun_light = atmosphere_rig.sun_light
	world_env = atmosphere_rig.world_env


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
	_apply_player_persistence(origin_y)

	ocean_plane.follow_target = player

	ambient_motes = AmbientMotesParticles.new()
	ambient_motes.follow_target = player
	add_child(ambient_motes)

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

	campfire_panel = CampfirePanel.new()
	campfire_panel.name = "CampfirePanel"
	add_child(campfire_panel)
	campfire_panel.bind_context(player, world_streamer)
	campfire_panel.closed.connect(_resume_gameplay)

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
	_pause_layer.admin_console_requested.connect(func() -> void:
		_close_all_modals()
		if gm_console != null:
			gm_console.open_console()
		_set_ui_mode(gm_console != null and gm_console.is_open())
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
	elif inventory_screen.visible or world_map.visible or build_menu.visible or (campfire_panel != null and campfire_panel.is_open()) or (social_panel != null and social_panel.is_open()) or (gm_console != null and gm_console.is_open()) or (task_tracker != null and task_tracker.is_journal_open()):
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
	if campfire_panel != null:
		campfire_panel.visible = false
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
	if campfire_panel != null:
		campfire_panel.visible = false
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
	var campfire_open: bool = campfire_panel != null and campfire_panel.is_open()
	if not locked and not inventory_screen.visible and not world_map.visible and not build_menu.visible and not campfire_open and not social_open and not gm_open and not journal_open:
		if _pause_layer != null and not _pause_layer.is_open():
			_pause_layer.open_menu()
		player.ui_blocking_input = true


func _on_time_updated(_day: int, norm_time: float, is_night: bool) -> void:
	if atmosphere_rig == null:
		return
	var elev: float = WorldClock.get_sun_elevation_rad()
	atmosphere_rig.apply_time_of_day(norm_time, elev, is_night)


func _on_weather_changed(new_weather: WorldClock.WeatherState) -> void:
	if atmosphere_rig == null:
		return
	var biome_id: int = -1
	var has_wisp: bool = false
	if world_streamer != null and player != null:
		biome_id = int(world_streamer.get_biome_at(player.global_position.x, player.global_position.z))
		has_wisp = player.inventory_component.has_item(&"wisplight", 1)
	atmosphere_rig.apply_weather(new_weather, biome_id, has_wisp)
	var wet: float = 1.0 if new_weather in [WorldClock.WeatherState.RAIN, WorldClock.WeatherState.THUNDERSTORM] else 0.0
	PixelMaterialLibrary.sync_environment_shaders(WorldClock.wind_direction, WorldClock.wind_strength, wet)


func _on_biome_changed(biome_id: int, _biome_name: String) -> void:
	_on_weather_changed(WorldClock.current_weather)
	if ambient_motes != null:
		ambient_motes.apply_biome_theme(biome_id)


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


func _on_campfire_interacted(campfire_piece: Node) -> void:
	if campfire_panel == null or not (campfire_piece is BuildPiece):
		return
	_close_all_modals()
	campfire_panel.open_for_campfire(campfire_piece as BuildPiece)
	_set_ui_mode(true)


func _compute_spawn_position(origin_y: float) -> Vector3:
	var peer_idx: int = 0
	if NetworkManager.is_multiplayer_active and multiplayer.multiplayer_peer != null:
		peer_idx = absi(multiplayer.get_unique_id()) % NetworkManager.MAX_PLAYERS
	if peer_idx == 0:
		return Vector3(0.0, origin_y + 1.2, 4.5)
	var angle: float = (float(peer_idx) / float(NetworkManager.MAX_PLAYERS)) * TAU
	return Vector3(cos(angle) * 4.5, origin_y + 1.2, sin(angle) * 4.5)


func _apply_player_persistence(_origin_y: float) -> void:
	var cid: String = ProfileStore.active_character_id
	var restored_world_pos: bool = false
	if not cid.is_empty():
		var prog: Dictionary = ProfileStore.load_character_progress(cid)
		if not prog.is_empty():
			player.deserialize_character_progression(prog)
		var bm: Dictionary = ProfileStore.get_world_bookmark(cid, SaveManager.active_world_id)
		if not bm.is_empty():
			restored_world_pos = player.apply_world_bookmark(bm)
		elif NetworkManager.is_world_authority() and not SaveManager.player_state.is_empty():
			var saved_cid: String = String(SaveManager.player_state.get("char_id", ""))
			if saved_cid.is_empty() or saved_cid == cid:
				if prog.is_empty():
					player.deserialize_player(SaveManager.player_state)
				else:
					player.apply_world_bookmark(SaveManager.player_state)
				restored_world_pos = true
	elif not SaveManager.player_state.is_empty():
		player.deserialize_player(SaveManager.player_state)
		restored_world_pos = true

	if restored_world_pos:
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
		player.snap_to_ground(player.respawn_position.y)
		world_streamer.update_around_position(player.global_position)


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
	if not NetworkManager.is_world_authority() and NetworkManager.has_pending_terrain_ready():
		_apply_player_persistence(origin_y)
	else:
		var py: float = world_streamer.get_height_at(player.global_position.x, player.global_position.z)
		if absf(player.global_position.y - (py + 1.2)) > 2.5 or player.global_position.y < py + 0.5:
			player.snap_to_ground(py + 1.2)
		world_streamer.update_around_position(player.global_position)
	if not NetworkManager.is_world_authority():
		NetworkManager.notify_terrain_ready(player.global_position)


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
	var dirty: Array = []
	var all_ships: Array = _serialize_all_ships()
	var seen: Dictionary = {}
	for entry_var: Variant in all_ships:
		if not (entry_var is Dictionary):
			continue
		var d: Dictionary = entry_var as Dictionary
		var uid: String = String(d.get("uid", ""))
		seen[uid] = true
		if not _last_ship_states.has(uid) or (_last_ship_states[uid] as Dictionary) != d:
			_last_ship_states[uid] = d.duplicate()
			dirty.append(d)
	for uid_var: Variant in _last_ship_states.keys():
		if not seen.has(uid_var):
			_last_ship_states.erase(uid_var)
	if not dirty.is_empty():
		NetworkManager.broadcast_ship_snapshot(dirty)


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
			var claimer_pos: Variant = NetworkManager.get_peer_last_position(peer_id)
			if peer_id > 1 and claimer_pos is Vector3 and (claimer_pos as Vector3).distance_to(pickup.global_position) > NetworkManager.LOOT_CLAIM_MAX_DIST:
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
	var peer_zone: Vector2i = NetworkManager.get_peer_zone(peer_id)
	for uid_var: Variant in _active_loot.keys():
		var p: LootPickup = _active_loot[uid_var]
		if p != null and is_instance_valid(p) and NetworkManager.is_in_interest_grid(NetworkManager.world_pos_to_zone(p.global_position), peer_zone):
			NetworkManager.send_world_delta_to_peer(peer_id, &"spawn_loot", {
				"uid": p.loot_uid,
				"item_id": String(p.item_id),
				"amount": p.amount,
				"pos": [snappedf(p.global_position.x, 0.02), snappedf(p.global_position.y, 0.02), snappedf(p.global_position.z, 0.02)],
			})
	NetworkManager.send_ship_snapshot_to_peer(peer_id, _serialize_all_ships())


func _on_zone_delta_bundle_received(bundle: Dictionary) -> void:
	var buildings: Array = bundle.get("buildings", []) as Array
	if build_system != null:
		for b_var: Variant in buildings:
			if not (b_var is Dictionary):
				continue
			var bd: Dictionary = b_var as Dictionary
			var uid: String = String(bd.get("uid", ""))
			var already: bool = false
			for ex: BuildPiece in build_system._placed_pieces:
				if is_instance_valid(ex) and ex.uid == uid:
					already = true
					break
			if already:
				continue
			var p_data: BuildPieceData = ItemDatabase.get_build_piece(StringName(String(bd.get("piece_id", ""))))
			var pos_a: Array = bd.get("pos", []) as Array
			if p_data != null and pos_a.size() == 3:
				SaveManager.record_building_placed(bd)
				var sp: BuildPiece = build_system.spawn_piece(uid, p_data, Vector3(float(pos_a[0]), float(pos_a[1]), float(pos_a[2])), float(bd.get("rot_y", 0.0)))
				if bd.has("door_open"):
					sp.set_door_open(bool(bd["door_open"]), false)
				if bd.has("processor_state") and sp is ProcessingStation:
					(sp as ProcessingStation).apply_processor_state(bd["processor_state"] as Dictionary)
				if bd.has("beehive_state") and sp is Beehive:
					(sp as Beehive).apply_beehive_state(bd["beehive_state"] as Dictionary)
	var rem_map: Dictionary = bundle.get("removed_harvestables", {}) as Dictionary
	for ckey_var: Variant in rem_map.keys():
		var ckey: String = String(ckey_var)
		for h_uid_var: Variant in (rem_map[ckey_var] as Array):
			var h_uid: String = String(h_uid_var)
			SaveManager.record_harvestable_removed(ckey, h_uid)
			if world_streamer != null:
				for chunk: TerrainChunk in world_streamer.active_chunks.values():
					if chunk.chunk_key == ckey:
						chunk.remove_harvestable_by_uid(h_uid)
						break
	var regrow_map: Dictionary = bundle.get("harvestable_regrow_at", {}) as Dictionary
	for ckey_var: Variant in regrow_map.keys():
		var ckey: String = String(ckey_var)
		var cmap: Variant = regrow_map[ckey_var]
		if cmap is Dictionary:
			for h_uid_var: Variant in (cmap as Dictionary).keys():
				SaveManager.set_harvestable_regrow_at(ckey, String(h_uid_var), float((cmap as Dictionary)[h_uid_var]))


func _find_chest_by_uid(chest_uid: String) -> Node:
	if chest_uid.is_empty():
		return null
	if build_system != null:
		for bp: BuildPiece in build_system._placed_pieces:
			if is_instance_valid(bp) and bp.uid == chest_uid and bp.piece_data != null and bp.piece_data.is_chest:
				return bp
	for rc: Node in get_tree().get_nodes_in_group(&"ruin_chests"):
		if rc is RuinLootChest and is_instance_valid(rc) and (rc as RuinLootChest).chest_uid == chest_uid:
			return rc
	return null


func _on_chest_open_requested(sender_id: int, chest_uid: String) -> void:
	if not NetworkManager.is_world_authority():
		return
	var chest: Node = _find_chest_by_uid(chest_uid)
	if chest == null:
		NetworkManager.send_chest_snapshot_to_peer(sender_id, chest_uid, 0, [], false, "Chest not found.")
		return
	var sender_pos: Variant = NetworkManager.get_peer_last_position(sender_id)
	if sender_id > 1 and sender_pos is Vector3 and (sender_pos as Vector3).distance_to((chest as Node3D).global_position) > NetworkManager.CHEST_INTERACT_MAX_DIST:
		NetworkManager.send_chest_snapshot_to_peer(sender_id, chest_uid, int(chest.get(&"chest_revision")), [], false, "Too far from chest.")
		return
	NetworkManager.send_chest_snapshot_to_peer(sender_id, chest_uid, int(chest.get(&"chest_revision")), chest.call(&"serialize_chest_items") as Array, true, "")


func _on_chest_close_requested(_sender_id: int, _chest_uid: String) -> void:
	pass


func _on_chest_transfer_requested(sender_id: int, chest_uid: String, expected_rev: int, action: String, payload: Dictionary) -> void:
	if not NetworkManager.is_world_authority():
		return
	var chest: Node = _find_chest_by_uid(chest_uid)
	if chest == null:
		NetworkManager.send_chest_snapshot_to_peer(sender_id, chest_uid, 0, [], false, "Chest not found.")
		return
	var sender_pos: Variant = NetworkManager.get_peer_last_position(sender_id)
	if sender_id > 1 and sender_pos is Vector3 and (sender_pos as Vector3).distance_to((chest as Node3D).global_position) > NetworkManager.CHEST_INTERACT_MAX_DIST:
		NetworkManager.send_chest_snapshot_to_peer(sender_id, chest_uid, int(chest.get(&"chest_revision")), chest.call(&"serialize_chest_items") as Array, false, "Too far from chest.")
		return
	var cur_rev: int = int(chest.get(&"chest_revision"))
	if expected_rev != cur_rev:
		NetworkManager.send_chest_snapshot_to_peer(sender_id, chest_uid, cur_rev, chest.call(&"serialize_chest_items") as Array, false, "Chest changed by another Viking — refreshed.")
		return
	if action == "deposit":
		var iid: StringName = StringName(String(payload.get("item_id", "")))
		var amt: int = maxi(0, int(payload.get("amount", 0)))
		var moved: int = int(chest.call(&"deposit_to_chest", iid, amt))
		var new_rev: int = int(chest.get(&"chest_revision"))
		var items_after: Array = chest.call(&"serialize_chest_items") as Array
		NetworkManager.send_chest_snapshot_to_peer(
			sender_id, chest_uid, new_rev, items_after, moved > 0, "" if moved > 0 else "Chest is full!",
			"deposit", {"item_id": String(iid), "moved": moved, "bag_idx": int(payload.get("bag_idx", -1))}
		)
		if moved > 0:
			NetworkManager.notify_chest_watchers(chest_uid, new_rev, items_after, sender_id)
	elif action == "withdraw":
		var idx: int = int(payload.get("index", -1))
		var taken: Dictionary = chest.call(&"withdraw_from_chest", idx) as Dictionary
		var new_rev: int = int(chest.get(&"chest_revision"))
		var items_after: Array = chest.call(&"serialize_chest_items") as Array
		if taken.is_empty():
			NetworkManager.send_chest_snapshot_to_peer(sender_id, chest_uid, new_rev, items_after, false, "Slot empty — refreshed.")
			return
		NetworkManager.send_chest_snapshot_to_peer(
			sender_id, chest_uid, new_rev, items_after, true, "",
			"withdraw", {"id": String(taken["id"]), "amount": int(taken["amount"]), "dst_idx": int(payload.get("dst_idx", -1))}
		)
		NetworkManager.notify_chest_watchers(chest_uid, new_rev, items_after, sender_id)


func _on_remote_player_action(peer_id: int, action_id: int) -> void:
	var avatar: RemoteVikingAvatar = _remote_avatars.get(peer_id, null)
	if avatar != null and is_instance_valid(avatar):
		avatar.play_network_action(action_id)


func _on_remote_player_public_status(peer_id: int, status: Dictionary) -> void:
	var local_id: int = 1
	if NetworkManager.is_multiplayer_active and multiplayer.multiplayer_peer != null:
		local_id = multiplayer.get_unique_id()
	if peer_id == local_id:
		return
	var avatar: RemoteVikingAvatar = _remote_avatars.get(peer_id, null)
	if avatar == null or not is_instance_valid(avatar):
		var peer_info: Dictionary = NetworkManager.connected_peers.get(peer_id, {})
		avatar = RemoteVikingAvatar.new()
		add_child(avatar)
		avatar.setup(peer_id, String(peer_info.get("name", "Viking_%d" % peer_id)), peer_id == 1 or bool(peer_info.get("is_host", false)), bool(status.get("pvp", false)))
		_remote_avatars[peer_id] = avatar
	avatar.apply_public_status(status)


func _on_remote_projectile_spawned(proj_id: int, shooter_peer_id: int, origin: Vector3, vel: Vector3, gravity_scale: float, col: Color, aoe_radius: float) -> void:
	var shooter_node: Node = _remote_avatars.get(shooter_peer_id, null)
	var proj: Projectile = ProjectilePool.spawn(self, origin, vel, gravity_scale, null, shooter_node, col, aoe_radius, false, 7.0)
	if proj != null:
		proj.net_proj_id = proj_id
		proj.is_visual_only = true
		_remote_projectiles[proj_id] = proj


func _on_remote_projectile_hit(proj_id: int, hit_pos: Vector3) -> void:
	var proj: Projectile = _remote_projectiles.get(proj_id, null)
	_remote_projectiles.erase(proj_id)
	if proj != null and is_instance_valid(proj) and proj.net_proj_id == proj_id and proj.is_visual_only:
		proj.global_position = hit_pos
		proj._on_body_entered(self)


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
