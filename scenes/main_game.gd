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
var _pause_layer: CanvasLayer
var _remote_avatars: Dictionary = {} # peer_id -> Node3D
var _autosave_timer: float = 0.0


func _ready() -> void:
	_setup_lighting_and_atmosphere()
	_setup_world_and_systems()
	_setup_ui()

	WorldClock.time_updated.connect(_on_time_updated)
	WorldClock.weather_changed.connect(_on_weather_changed)
	NetworkManager.remote_player_state_received.connect(_on_remote_player_state)
	WebPlatformBridge.pointer_lock_changed.connect(_on_pointer_lock_changed)

	if DisplayServer.get_name() != "headless":
		WebPlatformBridge.request_pointer_lock()

	EventBus.notification_posted.emit(
		"Welcome to Valheim (%s, Seed %d)! Chop trees, build a shelter, hunt Deer for Eikthyr." % [SaveManager.active_world_name, SaveManager.active_world_seed],
		Color(0.96, 0.86, 0.52)
	)


func _process(delta: float) -> void:
	_autosave_timer += delta
	if _autosave_timer >= 180.0 and player != null:
		_autosave_timer = 0.0
		SaveManager.save_world(player.serialize_player())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_inventory"):
		_toggle_inventory()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"toggle_map"):
		_toggle_map()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).physical_keycode == KEY_B:
		_toggle_build_menu()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"pause_menu"):
		_handle_escape()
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

	world_streamer.initialize(SaveManager.active_world_seed, player)
	var origin_y: float = world_streamer.get_height_at(0.0, 0.0)
	sacrificial_stones.global_position = Vector3(0.0, origin_y, 0.0)
	player.respawn_position = Vector3(0.0, origin_y + 1.2, 4.0)

	if not SaveManager.player_state.is_empty():
		player.deserialize_player(SaveManager.player_state)
	else:
		player.global_position = player.respawn_position
		# Reveal Eikthyr altar via nearby starting Vegvisir feel or let player discover it naturally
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


func _setup_ui() -> void:
	hud = GameHUD.new()
	hud.name = "GameHUD"
	add_child(hud)
	hud.bind_player(player)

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
	build_menu.piece_selected.connect(func(pid: StringName) -> void: build_system.select_piece(pid))
	build_menu.closed.connect(_resume_gameplay)

	_build_pause_overlay()


func _build_pause_overlay() -> void:
	_pause_layer = CanvasLayer.new()
	_pause_layer.name = "PauseOverlay"
	_pause_layer.layer = 20
	_pause_layer.visible = false
	add_child(_pause_layer)

	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.05, 0.08, 0.62)
	_pause_layer.add_child(bg)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(360, 250)
	center.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var lbl: Label = Label.new()
	lbl.text = "PAUSED / POINTER UNLOCKED"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 18)
	vbox.add_child(lbl)

	var resume_btn: Button = Button.new()
	resume_btn.text = "Click to Resume & Lock Pointer"
	resume_btn.custom_minimum_size = Vector2(0, 40)
	resume_btn.pressed.connect(_resume_gameplay)
	vbox.add_child(resume_btn)

	var save_btn: Button = Button.new()
	save_btn.text = "Save World Now"
	save_btn.pressed.connect(func() -> void:
		if SaveManager.save_world(player.serialize_player()):
			EventBus.notification_posted.emit("World saved!", Color(0.6, 0.95, 0.65))
	)
	vbox.add_child(save_btn)

	var menu_btn: Button = Button.new()
	menu_btn.text = "Save & Return to Main Menu"
	menu_btn.pressed.connect(func() -> void:
		SaveManager.save_world(player.serialize_player())
		NetworkManager.disconnect_session()
		get_tree().change_scene_to_file("res://features/ui/main_menu.tscn")
	)
	vbox.add_child(menu_btn)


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
		build_menu.open_menu()
		_set_ui_mode(true)


func _handle_escape() -> void:
	if inventory_screen.visible or world_map.visible or build_menu.visible:
		_close_all_modals()
		_resume_gameplay()
	elif _pause_layer.visible:
		_resume_gameplay()
	else:
		_pause_layer.visible = true
		_set_ui_mode(true)


func _close_all_modals() -> void:
	inventory_screen.visible = false
	world_map.visible = false
	build_menu.visible = false
	_pause_layer.visible = false


func _set_ui_mode(open: bool) -> void:
	player.ui_blocking_input = open
	if open:
		WebPlatformBridge.release_pointer_lock()
	else:
		WebPlatformBridge.request_pointer_lock()


func _resume_gameplay() -> void:
	_close_all_modals()
	_set_ui_mode(false)


func _on_pointer_lock_changed(locked: bool) -> void:
	if not locked and not inventory_screen.visible and not world_map.visible and not build_menu.visible:
		_pause_layer.visible = true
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
	match new_weather:
		WorldClock.WeatherState.FOG:
			world_env.environment.fog_density = 0.018
		WorldClock.WeatherState.THUNDERSTORM:
			world_env.environment.fog_density = 0.011
		WorldClock.WeatherState.RAIN, WorldClock.WeatherState.SNOWSTORM:
			world_env.environment.fog_density = 0.0085
		_:
			world_env.environment.fog_density = 0.0042


func _on_remote_player_state(peer_id: int, state: Dictionary) -> void:
	var avatar: Node3D = _remote_avatars.get(peer_id, null)
	if avatar == null or not is_instance_valid(avatar):
		avatar = Node3D.new()
		avatar.name = "RemoteViking_%d" % peer_id
		var body: MeshInstance3D = MeshInstance3D.new()
		var bm: CapsuleMesh = CapsuleMesh.new()
		bm.radius = 0.38
		bm.height = 1.75
		body.mesh = bm
		body.position.y = 0.9
		body.material_override = PixelMaterialLibrary.get_material(&"remote_viking", Color(0.28, 0.56, 0.72))
		avatar.add_child(body)
		add_child(avatar)
		_remote_avatars[peer_id] = avatar
	avatar.global_position = avatar.global_position.lerp(
		Vector3(float(state.get("x", 0.0)), float(state.get("y", 0.0)), float(state.get("z", 0.0))),
		0.45
	)
	avatar.rotation.y = float(state.get("yaw", 0.0))
