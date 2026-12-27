extends Node3D
## Game Master (GM) Testing & Debug Arena (120m x 120m flat grid):
## - Zone A (0,0,0): Infinite Supply Chests + Zone Teleporters
## - Zone B (+20,0,-15): All 6 Crafting Stations + Roof / Fire / Upgrade Levers
## - Zone C (-20,0,-15): All 5 Processing Stations + Wind & Time-Skip Levers
## - Zone D (+25,0,+20): Free Architecture, Doors, Windows & Bed Sleep Showcase
## - Zone E (-25,0,+20): DPS Dummy + Damage/Durability Pad + Enemy/Boss Spawner Pedestals
## - Zone F (0,0,+45): Water Pool + Boat Spawners + 5 Biome Climate Pads.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

class GMInteractProp extends StaticBody3D:
	var prompt_text: String = "[E] Activate"
	var action: Callable = Callable()

	func get_interact_prompt() -> String:
		return prompt_text

	func interact(_player: Node) -> void:
		if action.is_valid():
			action.call()


var player: PlayerController
var atmosphere_rig: OutdoorAtmosphereRig
var build_system: BuildSystem
var enemy_spawner: EnemySpawner
var hud: GameHUD
var inventory_screen: InventoryScreen
var build_menu: BuildMenu
var campfire_panel: CampfirePanel
var social_panel: MultiplayerSocialPanel
var task_tracker: TaskTracker
var gm_console: GMConsole
var _pause_layer: PauseMenuOverlay

var _zone_b_roof: Node3D = null
var _zone_b_upgrades: Node3D = null
var _zone_b_cauldron_fire: BuildPiece = null
var _wind_idx: int = 2
var _dps_label: Label3D = null
var _dummy_node: EnemyBase = null
var _dummy_hp_comp: HealthComponent = null
var _water_ships: Array[ShipController] = []
var _zone_g_rigs: Array[VisualRigAdapter] = []
var _zone_g_anim_idx: int = 0
var _zone_g_use_gltf: bool = true


func _ready() -> void:
	# enemy_spawner.initialize(null, player) prevents arena wandering spawns while keeping dungeon bots active.
	NetworkManager.start_single_player()
	SaveManager.start_new_world("GM_Test_Arena", "GM-DEBUG")
	WorldClock.reset_clock(4242, 1, 0.25)

	_setup_env_and_floor()
	_setup_core_systems()
	_setup_ui()

	_build_zone_a_supply_hub()
	_build_zone_b_stations()
	_build_zone_c_processors()
	_build_zone_d_architecture_showcase()
	_build_zone_e_combat_arena()
	_build_zone_f_water_and_biomes()
	_build_zone_g_ranch_blood_and_rigs()
	_build_zone_h_v7_wing()

	WorldClock.time_updated.connect(_on_time_updated)
	WorldClock.weather_changed.connect(_on_weather_changed)
	WorldClock.wind_changed.connect(func(w_dir: Vector2, w_str: float) -> void:
		var wet: float = 1.0 if WorldClock.is_raining_or_storm() else 0.0
		PixelMaterialLibrary.sync_environment_shaders(w_dir, w_str, wet)
	)
	_on_time_updated(WorldClock.day_number, WorldClock.time_of_day, WorldClock.is_night())
	_on_weather_changed(WorldClock.current_weather)

	EventBus.crafting_station_interacted.connect(func(sid: StringName, sname: String, snode: Node, slv: int) -> void:
		inventory_screen.open_for_station(sid, sname, snode as BuildPiece, slv)
		_set_ui_mode(true)
	)
	EventBus.chest_interacted.connect(func(chest: Node) -> void:
		if chest != null and chest.has_method(&"withdraw_from_chest"):
			inventory_screen.open_chest(chest)
			_set_ui_mode(true)
	)
	EventBus.campfire_interacted.connect(func(cf: Node) -> void:
		if campfire_panel != null and cf is BuildPiece:
			campfire_panel.open_for_campfire(cf as BuildPiece)
			_set_ui_mode(true)
	)
	EventBus.gm_teleport_requested.connect(func(pos: Vector3) -> void:
		player.snap_to_ground(pos.y)
		player.global_position = pos
	)
	WebPlatformBridge.set_leave_guard(true)
	if DisplayServer.get_name() != "headless":
		WebPlatformBridge.request_pointer_lock()
		call_deferred(&"_ensure_initial_pointer_lock")
	EventBus.notification_posted.emit("GM Test Map loaded! Press [~] or [F5] for GM Console, [Tab] Inventory, [J] Tasks.", Color(0.98, 0.86, 0.44))


func _ensure_initial_pointer_lock() -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	if player == null or not is_instance_valid(player) or player.ui_blocking_input:
		return
	WebPlatformBridge.request_pointer_lock()
	await get_tree().process_frame
	if is_inside_tree() and player != null and is_instance_valid(player) and not player.ui_blocking_input and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		WebPlatformBridge.request_pointer_lock()


func _exit_tree() -> void:
	DungeonPortal.reset_runtime_state()
	WebPlatformBridge.set_leave_guard(false)


func _input(event: InputEvent) -> void:
	# Handle Tab/toggle_inventory before Godot GUI ui_focus_next consumes Tab inside InventoryScreen.
	if event.is_action_pressed(&"toggle_inventory") and not event.is_echo():
		var gm_open: bool = gm_console != null and gm_console.is_open()
		var pause_open: bool = _pause_layer != null and _pause_layer.is_open()
		var focus_owner: Control = get_viewport().gui_get_focus_owner()
		if gm_open or pause_open or focus_owner is LineEdit or focus_owner is TextEdit:
			return
		if inventory_screen.visible:
			inventory_screen.close_screen()
		else:
			inventory_screen.open_screen()
			_set_ui_mode(true)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	var is_esc: bool = event.is_action_pressed(&"pause_menu") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and ((event as InputEventKey).keycode == KEY_ESCAPE or (event as InputEventKey).physical_keycode == KEY_ESCAPE))
	if is_esc:
		if _pause_layer != null and _pause_layer.is_open():
			if not _pause_layer.handle_escape():
				_set_ui_mode(false)
		elif inventory_screen.visible or build_menu.visible or (campfire_panel != null and campfire_panel.is_open()) or gm_console.is_open() or (task_tracker != null and task_tracker.is_journal_open()):
			inventory_screen.visible = false
			build_menu.visible = false
			if campfire_panel != null:
				campfire_panel.visible = false
			gm_console.visible = false
			if task_tracker != null:
				task_tracker.close_journal()
			_set_ui_mode(false)
		elif _pause_layer != null:
			_pause_layer.open_menu()
			_set_ui_mode(true)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: Key = (event as InputEventKey).physical_keycode
		if kc == KEY_QUOTELEFT or kc == KEY_F5:
			gm_console.toggle_console()
			_set_ui_mode(gm_console.is_open())
			get_viewport().set_input_as_handled()
			return
		if gm_console.is_open():
			return
		if kc == KEY_J:
			task_tracker.toggle_tracker()
			get_viewport().set_input_as_handled()
		elif kc == KEY_B:
			if not build_menu.visible:
				if build_system != null:
					build_menu.set_selected_piece(build_system.selected_piece_id)
				build_menu.open_menu()
			else:
				build_menu.close_menu()
			_set_ui_mode(build_menu.visible)
			get_viewport().set_input_as_handled()


func _setup_env_and_floor() -> void:
	atmosphere_rig = OutdoorAtmosphereRig.new()
	atmosphere_rig.name = "OutdoorAtmosphereRig"
	atmosphere_rig.sun_elevation_deg = 42.0
	atmosphere_rig.sun_azimuth_deg = -32.0
	atmosphere_rig.shadow_splits = 2
	atmosphere_rig.fog_density = 0.0022
	atmosphere_rig.fog_height_density = 0.008
	add_child(atmosphere_rig)


func _on_time_updated(_day: int, norm_time: float, is_night: bool) -> void:
	if atmosphere_rig != null:
		atmosphere_rig.apply_time_of_day(norm_time, WorldClock.get_sun_elevation_rad(), is_night)


func _on_weather_changed(new_weather: WorldClock.WeatherState) -> void:
	if atmosphere_rig != null:
		atmosphere_rig.apply_weather(new_weather)
	var wet: float = 1.0 if new_weather in [WorldClock.WeatherState.RAIN, WorldClock.WeatherState.THUNDERSTORM] else 0.0
	PixelMaterialLibrary.sync_environment_shaders(WorldClock.wind_direction, WorldClock.wind_strength, wet)

	# 120m x 120m high-contrast flat grid ground
	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.name = "ArenaFloor"
	floor_body.collision_layer = 1
	var col: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = Vector3(120.0, 1.0, 120.0)
	col.shape = bs
	col.position.y = -0.5
	floor_body.add_child(col)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(120.0, 1.0, 120.0)
	mi.mesh = bm
	mi.position.y = -0.5
	mi.material_override = PixelMaterialLibrary.get_material(&"gm_grid", Color(0.32, 0.36, 0.38), 0.95)
	floor_body.add_child(mi)
	add_child(floor_body)


func _setup_core_systems() -> void:
	player = PLAYER_SCENE.instantiate() as PlayerController
	player.name = "Player"
	add_child(player)
	player.global_position = Vector3(0.0, 1.2, 4.0)
	player.respawn_position = Vector3(0.0, 1.2, 4.0)

	build_system = BuildSystem.new()
	build_system.name = "BuildSystem"
	add_child(build_system)
	build_system.initialize(player, null)

	enemy_spawner = EnemySpawner.new()
	enemy_spawner.name = "EnemySpawner"
	add_child(enemy_spawner)
	enemy_spawner.initialize(null, player)


func _setup_ui() -> void:
	hud = GameHUD.new()
	add_child(hud)
	hud.bind_player(player)

	inventory_screen = InventoryScreen.new()
	add_child(inventory_screen)
	inventory_screen.bind_player(player)
	inventory_screen.closed.connect(func() -> void: _set_ui_mode(false))

	build_menu = BuildMenu.new()
	add_child(build_menu)
	build_menu.bind_player(player)
	build_menu.piece_selected.connect(func(pid: StringName) -> void: build_system.select_piece(pid))
	build_menu.closed.connect(func() -> void: _set_ui_mode(false))

	campfire_panel = CampfirePanel.new()
	add_child(campfire_panel)
	campfire_panel.bind_context(player, null)
	campfire_panel.closed.connect(func() -> void: _set_ui_mode(false))

	social_panel = MultiplayerSocialPanel.new()
	add_child(social_panel)

	task_tracker = TaskTracker.new()
	add_child(task_tracker)
	task_tracker.bind_player(player)
	task_tracker.journal_toggled.connect(func(is_open: bool) -> void: _set_ui_mode(is_open))

	gm_console = GMConsole.new()
	add_child(gm_console)
	gm_console.bind_context(player, enemy_spawner, task_tracker)
	gm_console.closed.connect(func() -> void: _set_ui_mode(false))

	_pause_layer = PauseMenuOverlay.new()
	add_child(_pause_layer)
	_pause_layer.resume_requested.connect(func() -> void:
		_pause_layer.close_menu()
		_set_ui_mode(false)
	)
	_pause_layer.tasks_toggled.connect(func() -> void:
		if task_tracker != null:
			task_tracker.toggle_tracker()
	)
	_pause_layer.admin_console_requested.connect(func() -> void:
		_pause_layer.close_menu()
		gm_console.open_console()
		_set_ui_mode(gm_console.is_open())
	)
	_pause_layer.save_requested.connect(func() -> void:
		GameSession.save_now(player, false)
	)
	_pause_layer.save_as_requested.connect(func(save_name: String) -> void:
		_pause_layer.report_save_result(GameSession.save_as(player, save_name))
	)
	_pause_layer.download_requested.connect(func() -> void:
		SaveManager.download_save_file(player.serialize_player())
	)
	_pause_layer.exit_to_menu_requested.connect(func() -> void:
		GameSession.save_and_exit_to_menu(get_tree(), player, false)
	)
	_pause_layer.quit_requested.connect(func() -> void:
		get_tree().quit()
	)
	_pause_layer.settings_changed.connect(func(cfg: Dictionary) -> void:
		var gmp: Dictionary = cfg.get("gameplay", {})
		if task_tracker != null and gmp.has("show_tasks"):
			task_tracker.visible = bool(gmp["show_tasks"])
	)


func _set_ui_mode(open: bool) -> void:
	player.ui_blocking_input = open
	if open:
		WebPlatformBridge.release_pointer_lock()
	elif DisplayServer.get_name() != "headless":
		WebPlatformBridge.request_pointer_lock()


func _build_zone_a_supply_hub() -> void:
	_make_sign(Vector3(0.0, 3.6, -5.0), "ZONE A — SPAWN & SUPPLY HUB")
	var chests: Array[Dictionary] = [
		{"title": "Wood / Stone / Cores", "col": Color(0.58, 0.42, 0.24), "items": [&"wood", &"core_wood", &"fine_wood", &"stone", &"flint", &"coal", &"surtling_core", &"resin"]},
		{"title": "Bronze & Iron", "col": Color(0.76, 0.56, 0.26), "items": [&"copper_ore", &"tin_ore", &"copper", &"tin", &"bronze", &"iron_scrap", &"iron", &"iron_mace", &"bronze_atgeir"]},
		{"title": "Silver / Black Metal", "col": Color(0.58, 0.66, 0.72), "items": [&"silver_ore", &"silver", &"black_metal_scrap", &"black_metal", &"flametal_ore", &"flax", &"linen_thread", &"barley", &"barley_flour"]},
		{"title": "Mistlands / Eitr", "col": Color(0.46, 0.34, 0.72), "items": [&"sap", &"refined_eitr", &"black_marble", &"wisplight", &"staff_of_embers", &"seeker_aspic", &"lox_meat_pie"]},
		{"title": "Foods & Meads", "col": Color(0.72, 0.30, 0.26), "items": [&"raw_meat", &"raw_deer_meat", &"neck_tail", &"raw_wolf_meat", &"raw_lox_meat", &"raspberry", &"blueberry", &"carrot", &"onion", &"cooked_boar_meat", &"honey", &"poison_resist_mead", &"seeker_aspic", &"lox_meat_pie"]},
		{"title": "Boss Trophies & Keys", "col": Color(0.88, 0.74, 0.24), "items": [&"deer_trophy", &"hard_antler", &"ancient_seed", &"swamp_key", &"withered_bone", &"wishbone", &"dragon_tear", &"torn_spirit"]},
	]
	for i: int in range(chests.size()):
		var c: Dictionary = chests[i]
		var pos: Vector3 = Vector3(-7.5 + float(i) * 3.0, 0.5, -3.5)
		var arr: Array[StringName] = []
		for it_var: Variant in c["items"]:
			arr.append(it_var as StringName)
		_make_prop(pos, Vector3(1.2, 0.9, 0.9), c["col"], "[E] Supply: %s" % String(c["title"]), func() -> void:
			inventory_screen.open_infinite_supply_chest(String(c["title"]), arr)
			_set_ui_mode(true)
		)

	# Zone Teleport Pads
	var tps: Array[Dictionary] = [
		{"lbl": "Zone B (Stations)", "pos": Vector3(20.0, 1.2, -10.0)},
		{"lbl": "Zone C (Processors)", "pos": Vector3(-20.0, 1.2, -10.0)},
		{"lbl": "Zone D (Structure/Smoke)", "pos": Vector3(25.0, 1.2, 16.0)},
		{"lbl": "Zone E (Combat/Dummy)", "pos": Vector3(-25.0, 1.2, 16.0)},
		{"lbl": "Zone F (Water/Biomes)", "pos": Vector3(0.0, 1.2, 38.0)},
		{"lbl": "Zone G (Ranch/Blood/Rigs)", "pos": Vector3(0.0, 1.2, -38.0)},
		{"lbl": "Zone H (Dungeons/Ruins/Fall)", "pos": Vector3(44.0, 1.2, -22.0)},
	]
	for i: int in range(tps.size()):
		var tp: Dictionary = tps[i]
		var target_pos: Vector3 = tp["pos"]
		_make_prop(Vector3(-6.0 + float(i) * 3.0, 0.35, -7.0), Vector3(1.5, 0.5, 1.5), Color(0.24, 0.58, 0.92), "[E] TP -> %s" % String(tp["lbl"]), func() -> void:
			player.global_position = target_pos
		)


func _build_zone_b_stations() -> void:
	var base: Vector3 = Vector3(20.0, 0.0, -15.0)
	_make_sign(base + Vector3(0.0, 4.4, -3.5), "ZONE B — CRAFTING STATIONS & LEVERS")

	var station_ids: Array[StringName] = [&"workbench", &"forge", &"stonecutter", &"black_forge", &"cauldron", &"artisan_table"]
	for i: int in range(station_ids.size()):
		var sid: StringName = station_ids[i]
		var data: BuildPieceData = ItemDatabase.get_build_piece(sid)
		if data == null:
			continue
		var spos: Vector3 = base + Vector3(-7.5 + float(i) * 3.0, 0.0, 0.0)
		if sid == &"cauldron":
			_zone_b_cauldron_fire = build_system.spawn_piece("gm_caul_fire", ItemDatabase.get_build_piece(&"campfire"), spos, 0.0)
			build_system.spawn_piece("gm_st_%s" % String(sid), data, spos + Vector3(0.0, 0.9, 0.0), 0.0)
		else:
			build_system.spawn_piece("gm_st_%s" % String(sid), data, spos, 0.0)
	var cook_pos: Vector3 = base + Vector3(10.2, 0.0, 0.0)
	build_system.spawn_piece("gm_cook_fire", ItemDatabase.get_build_piece(&"campfire"), cook_pos, 0.0)
	build_system.spawn_piece("gm_cooking_station", ItemDatabase.get_build_piece(&"cooking_station"), cook_pos + Vector3(0.0, 0.0, 0.0), 0.0)

	# Roof toggle group
	_zone_b_roof = Node3D.new()
	_zone_b_roof.name = "ZoneBRoof"
	for x_off: float in [-7.5, -4.5, -1.5, 1.5, 4.5, 7.5]:
		var rb: StaticBody3D = StaticBody3D.new()
		rb.collision_layer = 2
		rb.position = base + Vector3(x_off, 3.4, 0.0)
		var col: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(3.2, 0.35, 6.0)
		col.shape = box
		rb.add_child(col)
		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = box.size
		mi.mesh = bm
		mi.material_override = PixelMaterialLibrary.get_material(&"gm_roof", Color(0.55, 0.38, 0.22))
		rb.add_child(mi)
		_zone_b_roof.add_child(rb)
	add_child(_zone_b_roof)

	# Upgrade props toggle group (starts hidden so players can test Lv.1 -> Lv.2+)
	_zone_b_upgrades = Node3D.new()
	_zone_b_upgrades.name = "ZoneBUpgrades"
	_zone_b_upgrades.visible = false
	for u_def: Array in [
		[&"chopping_block", Vector3(-7.5, 0.0, -2.0)],
		[&"tanning_rack", Vector3(-6.0, 0.0, -2.0)],
		[&"forge_cooler", Vector3(-4.5, 0.0, -2.0)],
		[&"smiths_anvil", Vector3(-3.0, 0.0, -2.0)],
		[&"black_forge_cooler", Vector3(1.5, 0.0, -2.0)],
		[&"spice_rack", Vector3(4.5, 0.0, -2.0)],
	]:
		var udata: BuildPieceData = ItemDatabase.get_build_piece(u_def[0] as StringName)
		if udata != null:
			var bp: BuildPiece = BuildPiece.new()
			bp.setup("gm_upg_%s" % String(u_def[0]), udata)
			bp.position = base + (u_def[1] as Vector3)
			_zone_b_upgrades.add_child(bp)
	add_child(_zone_b_upgrades)

	_make_prop(base + Vector3(-4.0, 0.6, 3.6), Vector3(0.8, 1.2, 0.8), Color(0.68, 0.48, 0.22), "[E] Toggle Roof", func() -> void:
		_zone_b_roof.visible = not _zone_b_roof.visible
		for ch: Node in _zone_b_roof.get_children():
			if ch is StaticBody3D:
				(ch as StaticBody3D).collision_layer = 2 if _zone_b_roof.visible else 0
		EventBus.notification_posted.emit("Zone B Roof: %s" % ("ON" if _zone_b_roof.visible else "OFF"), Color(0.95, 0.85, 0.45))
	)
	_make_prop(base + Vector3(0.0, 0.6, 3.6), Vector3(0.8, 1.2, 0.8), Color(0.95, 0.46, 0.16), "[E] Toggle Cauldron Fire", func() -> void:
		if _zone_b_cauldron_fire != null:
			_zone_b_cauldron_fire.fire_lit = not _zone_b_cauldron_fire.fire_lit
			_zone_b_cauldron_fire.refresh_fire_visual()
			EventBus.notification_posted.emit("Cauldron Fire: %s" % ("LIT" if _zone_b_cauldron_fire.fire_lit else "OUT"), Color(0.95, 0.65, 0.24))
	)
	_make_prop(base + Vector3(4.0, 0.6, 3.6), Vector3(0.8, 1.2, 0.8), Color(0.32, 0.72, 0.92), "[E] Toggle Upgrade Props", func() -> void:
		_zone_b_upgrades.visible = not _zone_b_upgrades.visible
		for ch: Node in _zone_b_upgrades.get_children():
			if ch is BuildPiece:
				var upg: BuildPiece = ch as BuildPiece
				if _zone_b_upgrades.visible:
					upg.add_to_group(&"build_pieces")
				else:
					upg.remove_from_group(&"build_pieces")
		EventBus.notification_posted.emit("Station Upgrades: %s" % ("ON" if _zone_b_upgrades.visible else "OFF"), Color(0.55, 0.92, 0.78))
	)
	# Initially remove hidden upgrade props from group
	for ch: Node in _zone_b_upgrades.get_children():
		ch.remove_from_group(&"build_pieces")


func _build_zone_c_processors() -> void:
	var base: Vector3 = Vector3(-20.0, 0.0, -15.0)
	_make_sign(base + Vector3(0.0, 5.2, -3.5), "ZONE C — PROCESSING QUEUES & WIND/TIME")

	var proc_ids: Array[StringName] = [&"charcoal_kiln", &"smelter", &"blast_furnace", &"spinning_wheel", &"windmill"]
	for i: int in range(proc_ids.size()):
		var pid: StringName = proc_ids[i]
		var data: BuildPieceData = ItemDatabase.get_build_piece(pid)
		if data != null:
			build_system.spawn_piece("gm_proc_%s" % String(pid), data, base + Vector3(-8.0 + float(i) * 4.0, 0.0, 0.0), 0.0)

	_make_prop(base + Vector3(-6.0, 0.6, 4.0), Vector3(0.9, 1.2, 0.9), Color(0.45, 0.80, 0.95), "[E] Cycle Wind (0/50/100%)", func() -> void:
		var levels: Array[float] = [0.0, 0.5, 1.0]
		_wind_idx = (_wind_idx + 1) % levels.size()
		WorldClock.set_wind_override(Vector2(0.0, -1.0), levels[_wind_idx])
		EventBus.notification_posted.emit("Wind set to %d%%" % int(levels[_wind_idx] * 100.0), Color(0.55, 0.88, 1.0))
	)
	for pair: Array in [[&"60s", 60.0, -2.0], [&"5m", 300.0, 2.0], [&"15m", 900.0, 6.0]]:
		var sec_val: float = float(pair[1])
		_make_prop(base + Vector3(float(pair[2]), 0.6, 4.0), Vector3(0.9, 1.2, 0.9), Color(0.88, 0.72, 0.30), "[E] Skip +%s" % String(pair[0]), func() -> void:
			gm_console.execute_command("skip_queues %d" % int(sec_val))
		)


func _build_zone_d_architecture_showcase() -> void:
	var base: Vector3 = Vector3(25.0, 0.0, 20.0)
	_make_sign(base + Vector3(0.0, 5.5, -4.0), "ZONE D — FREE ARCHITECTURE, DOORS, WINDOWS & BED")

	# Floating cantilevered deck (no ground support needed)
	var floor_d: BuildPieceData = ItemDatabase.get_build_piece(&"wood_floor")
	if floor_d != null:
		for ix: int in range(3):
			build_system.spawn_piece("gm_float_%d" % ix, floor_d, base + Vector3(-2.0 + float(ix) * 2.0, 3.0, 0.0), 0.0)

	# All 6 new Doors & Windows arranged for inspection / [E] open-close
	var showcase_ids: Array[StringName] = [&"wood_door", &"iron_gate", &"darkwood_gate", &"wood_window", &"glass_window", &"stone_arch_window"]
	for i: int in range(showcase_ids.size()):
		var sd: BuildPieceData = ItemDatabase.get_build_piece(showcase_ids[i])
		if sd != null:
			build_system.spawn_piece("gm_dw_%s" % String(showcase_ids[i]), sd, base + Vector3(-6.2 + float(i) * 2.5, 0.0, 4.5), 0.0)

	# Viking Bed + Afternoon time pad to test after-noon lying sleep & blackout
	var bed_d: BuildPieceData = ItemDatabase.get_build_piece(&"bed")
	if bed_d != null:
		build_system.spawn_piece("gm_showcase_bed", bed_d, base + Vector3(6.0, 0.0, 0.0), 0.0)
	_make_prop(base + Vector3(8.5, 0.4, 0.0), Vector3(1.8, 0.6, 1.8), Color(0.95, 0.72, 0.25), "[E] Set Afternoon (14:00) for Bed Test", func() -> void:
		WorldClock.time_of_day = 0.59
		WorldClock.time_updated.emit(WorldClock.day_number, WorldClock.time_of_day, WorldClock.is_night())
		EventBus.notification_posted.emit("Clock set to 14:00 — Press [E] on the Bed to sleep!", Color(0.98, 0.86, 0.44))
	)


func _build_zone_e_combat_arena() -> void:
	var base: Vector3 = Vector3(-25.0, 0.0, 20.0)
	_make_sign(base + Vector3(0.0, 4.4, -4.0), "ZONE E — COMBAT, DPS DUMMY & DURABILITY")

	# Opt-in 5000 HP DPS Dummy pedestal (zero default bots in GM map)
	_make_prop(base + Vector3(0.0, 0.5, -1.5), Vector3(1.4, 1.0, 1.4), Color(0.76, 0.62, 0.30), "[E] Spawn DPS Dummy (5000 HP)", func() -> void:
		if _dummy_node != null and is_instance_valid(_dummy_node):
			_dummy_node.queue_free()
		var dummy: EnemyBase = EnemyBase.new()
		dummy.configure_archetype(&"greydwarf", 0)
		dummy.health.max_hp = 5000.0
		dummy.health.hp = 5000.0
		dummy.health.stagger_threshold = 60.0
		dummy.set_physics_process(false)
		dummy.name = "DPSDummy"
		add_child(dummy)
		dummy.global_position = base + Vector3(0.0, 0.5, 0.5)
		_dummy_node = dummy
		_dummy_hp_comp = dummy.health
		_dps_label = Label3D.new()
		_dps_label.position = Vector3(0.0, 2.7, 0.0)
		_dps_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_dps_label.font_size = 24
		_dps_label.text = "DPS DUMMY\n5000 / 5000 HP"
		dummy.add_child(_dps_label)
		dummy.health.damaged.connect(func(amt: float, _kb: Vector3, _type: int, _src: Node) -> void:
			if _dps_label != null and is_instance_valid(_dps_label) and _dummy_hp_comp != null:
				_dps_label.text = "DPS DUMMY\nLast Hit: %.1f%s\n%.0f / 5000 HP" % [amt, " (STAGGER!)" if _dummy_hp_comp.is_staggered() else "", _dummy_hp_comp.hp]
		)
		EventBus.notification_posted.emit("Spawned 5000 HP DPS Dummy.", Color(0.95, 0.85, 0.45))
	)

	# Damage & Durability Pad
	_make_prop(base + Vector3(-5.0, 0.3, 0.0), Vector3(2.2, 0.4, 2.2), Color(0.88, 0.22, 0.20), "[E] Damage Pad (-25 HP / -25% Gear Durability)", func() -> void:
		player.receive_damage(DamageData.create(25.0, DamageData.DamageType.BLUNT, 0.0, 0.0))
		player.inventory_component.damage_all_equipped_percent(0.25)
		EventBus.notification_posted.emit("-25 HP & -25% equipped durability!", Color(1.0, 0.44, 0.34))
	)

	# Enemy / Boss Spawner Pedestals
	var spawners: Array[StringName] = [&"greydwarf", &"skeleton", &"draugr", &"wolf", &"fuling", &"eikthyr"]
	for i: int in range(spawners.size()):
		var eid: StringName = spawners[i]
		_make_prop(base + Vector3(-6.25 + float(i) * 2.5, 0.5, 5.0), Vector3(1.1, 1.0, 1.1), Color(0.70, 0.32, 0.36), "[E] Spawn %s (1★)" % String(eid), func() -> void:
			gm_console.execute_command("spawn %s 1" % String(eid))
		)


func _build_zone_f_water_and_biomes() -> void:
	var base: Vector3 = Vector3(0.0, 0.0, 45.0)
	_make_sign(base + Vector3(0.0, 4.0, -7.0), "ZONE F — WATER, BOATS & BIOME CLIMATE PADS")

	var water: MeshInstance3D = MeshInstance3D.new()
	var wm: BoxMesh = BoxMesh.new()
	wm.size = Vector3(24.0, 0.2, 12.0)
	water.mesh = wm
	water.position = base + Vector3(0.0, 0.05, 5.0)
	water.material_override = PixelMaterialLibrary.get_material(&"gm_water", Color(0.14, 0.44, 0.72, 0.78))
	add_child(water)

	for pair: Array in [[&"raft", -5.0], [&"karve", 0.0], [&"longship", 5.0]]:
		var vtype: StringName = pair[0] as StringName
		var x_off: float = float(pair[1])
		_make_prop(base + Vector3(x_off, 0.5, -2.5), Vector3(1.3, 1.0, 1.3), Color(0.24, 0.56, 0.80), "[E] Spawn %s" % String(vtype).capitalize(), func() -> void:
			var s: ShipController = ShipController.new()
			s.configure_vessel(vtype)
			add_child(s)
			s.global_position = base + Vector3(x_off, 0.4, 5.0)
			_water_ships.append(s)
		)

	var climates: Array[Dictionary] = [
		{"name": "Meadows (Clear)", "col": Color(0.32, 0.68, 0.28), "fx": &"rested"},
		{"name": "Swamp (Wet)", "col": Color(0.24, 0.42, 0.36), "fx": &"wet"},
		{"name": "Mountain (Freezing)", "col": Color(0.76, 0.88, 0.98), "fx": &"freezing"},
		{"name": "Plains (Windy)", "col": Color(0.84, 0.72, 0.34), "fx": &"cold"},
		{"name": "Ashlands (Burning)", "col": Color(0.88, 0.28, 0.14), "fx": &"burning"},
	]
	for i: int in range(climates.size()):
		var c: Dictionary = climates[i]
		var fx_id: StringName = c["fx"] as StringName
		_make_prop(base + Vector3(-8.0 + float(i) * 4.0, 0.25, -5.2), Vector3(2.2, 0.3, 2.2), c["col"], "[E] Apply %s" % String(c["name"]), func() -> void:
			player.survival_stats.add_status_effect(fx_id, 60.0)
			EventBus.notification_posted.emit("Applied '%s' for 60s!" % String(fx_id), Color(0.95, 0.85, 0.45))
		)


func _build_zone_g_ranch_blood_and_rigs() -> void:
	var base: Vector3 = Vector3(0.0, 0.0, -45.0)
	_make_sign(base + Vector3(0.0, 5.2, -6.0), "ZONE G — RANCH, BEEHIVES, BLOOD MAGIC & GLTF RIGS")

	# 1. Ranch & Food/Gear Supply Chest
	var ranch_items: Array[StringName] = [&"red_mushroom", &"raspberry", &"blueberry", &"carrot", &"raw_meat", &"neck_tail", &"cloudberry", &"flax", &"barley", &"butcher_knife", &"lox_saddle", &"queen_bee", &"dead_raiser", &"staff_of_protection", &"seeker_aspic"]
	_make_prop(base + Vector3(-11.0, 0.5, 4.0), Vector3(1.4, 0.9, 1.0), Color(0.76, 0.54, 0.24), "[E] Supply: Ranch & Blood Magic", func() -> void:
		inventory_screen.open_infinite_supply_chest("Ranch, Beehives & Blood Magic", ranch_items)
		_set_ui_mode(true)
	)

	# 2. Opt-in ranch pedestals (no default creatures spawned in GM map)
	_make_prop(base + Vector3(-14.0, 0.5, -1.0), Vector3(1.2, 1.0, 1.2), Color(0.58, 0.40, 0.28), "[E] Spawn Wild Boar (1*)", func() -> void:
		var boar: EnemyBase = EnemyBase.new()
		boar.configure_archetype(&"boar", 1)
		add_child(boar)
		boar.global_position = base + Vector3(-14.0, 0.5, 0.8)
		if boar.tameable != null and boar.tameable.config != null:
			boar.tameable.config.tame_seconds = 10.0
	)
	_make_prop(base + Vector3(-10.0, 0.5, -1.0), Vector3(1.2, 1.0, 1.2), Color(0.68, 0.72, 0.76), "[E] Spawn Tamed Wolf (1*)", func() -> void:
		var wolf: EnemyBase = EnemyBase.new()
		wolf.configure_archetype(&"wolf", 1)
		add_child(wolf)
		wolf.global_position = base + Vector3(-10.0, 0.5, 0.8)
		if wolf.tameable != null:
			wolf.tameable.is_tamed = true
			wolf._apply_tamed_groups()
	)
	_make_prop(base + Vector3(-5.5, 0.5, -1.0), Vector3(1.4, 1.0, 1.4), Color(0.60, 0.44, 0.26), "[E] Spawn Saddled Lox", func() -> void:
		var lox: EnemyBase = EnemyBase.new()
		lox.configure_archetype(&"lox", 0)
		add_child(lox)
		lox.global_position = base + Vector3(-5.5, 0.5, 1.2)
		if lox.tameable != null:
			lox.tameable.is_tamed = true
			lox.tameable.has_saddle = true
			lox._apply_tamed_groups()
	)

	# 3. Beehives: 1 open-sky (HAPPY) + 1 roofed (NEED_OPEN_SPACE)
	var hive_data: BuildPieceData = ItemDatabase.get_build_piece(&"beehive")
	if hive_data != null:
		var open_hive: Beehive = build_system.spawn_piece("gm_hive_open", hive_data, base + Vector3(0.0, 0.0, 3.0), 0.0) as Beehive
		if open_hive != null:
			open_hive.seconds_per_honey = 5.0
		var roof_hive: Beehive = build_system.spawn_piece("gm_hive_roofed", hive_data, base + Vector3(3.0, 0.0, 3.0), 0.0) as Beehive
		if roof_hive != null:
			roof_hive.seconds_per_honey = 5.0
		var rb: StaticBody3D = StaticBody3D.new()
		rb.collision_layer = 2
		rb.position = base + Vector3(3.0, 3.0, 3.0)
		var rcs: CollisionShape3D = CollisionShape3D.new()
		var rbox: BoxShape3D = BoxShape3D.new()
		rbox.size = Vector3(5.0, 0.35, 5.0)
		rcs.shape = rbox
		rb.add_child(rcs)
		var rmi: MeshInstance3D = MeshInstance3D.new()
		var rbm: BoxMesh = BoxMesh.new()
		rbm.size = rbox.size
		rmi.mesh = rbm
		rmi.material_override = PixelMaterialLibrary.get_material(&"gm_hive_roof", Color(0.48, 0.34, 0.22))
		rb.add_child(rmi)
		add_child(rb)

	_make_prop(base + Vector3(1.5, 0.6, 6.0), Vector3(1.0, 1.2, 1.0), Color(0.95, 0.78, 0.22), "[E] Fast-Forward Hives (+20m)", func() -> void:
		gm_console.execute_command("skip_queues 1200")
	)

	# 4. Blood Magic Test Pad
	_make_prop(base + Vector3(8.0, 0.6, 4.0), Vector3(1.2, 1.2, 1.2), Color(0.76, 0.24, 0.56), "[E] Blood Magic Kit + Max Eitr", func() -> void:
		player.give_item(&"dead_raiser", 1)
		player.give_item(&"staff_of_protection", 1)
		player.give_item(&"seeker_aspic", 5)
		player.survival_stats.max_eitr = maxf(player.survival_stats.max_eitr, 250.0)
		player.survival_stats.eitr = player.survival_stats.max_eitr
		EventBus.notification_posted.emit("Granted Dead Raiser, Staff of Protection & 250 Eitr!", Color(0.92, 0.45, 0.98))
	)
	for i: int in range(5):
		var lv: int = i * 25
		_make_prop(base + Vector3(5.5 + float(i) * 2.0, 0.4, 7.0), Vector3(0.9, 0.8, 0.9), Color(0.54, 0.28, 0.74), "[E] Blood Magic = %d" % lv, func() -> void:
			gm_console.execute_command("set_skill blood_magic %d" % lv)
		)
	_make_prop(base + Vector3(11.0, 0.6, 4.0), Vector3(1.1, 1.2, 1.1), Color(0.86, 0.30, 0.26), "[E] Spawn Enemy Target Wave", func() -> void:
		for k: int in range(2):
			var dummy: EnemyBase = EnemyBase.new()
			dummy.configure_archetype(&"greydwarf", 0)
			add_child(dummy)
			dummy.global_position = base + Vector3(7.0 + float(k) * 3.0, 0.5, -2.0)
	)

	# 5. Animation / glTF Rig Showcase Podiums
	var rig_defs: Array[Array] = [
		["Viking", "res://assets/models/characters/viking.glb", false, Color.WHITE],
		["Skeleton", "res://assets/models/creatures/skeleton_minion.glb", false, Color(0.55, 0.92, 1.0)],
		["Boar", "res://assets/models/creatures/boar.glb", true, Color.WHITE],
		["Wolf", "res://assets/models/creatures/wolf.glb", true, Color.WHITE],
		["Lox", "res://assets/models/creatures/lox.glb", true, Color.WHITE],
	]
	_zone_g_rigs.clear()
	for i: int in range(rig_defs.size()):
		var rd: Array = rig_defs[i]
		var px: float = -6.0 + float(i) * 3.0
		var fallback: Node3D = Node3D.new()
		var fm: MeshInstance3D = MeshInstance3D.new()
		var fbox: BoxMesh = BoxMesh.new()
		fbox.size = Vector3(0.7, 1.2, 0.7)
		fm.mesh = fbox
		fm.position.y = 0.6
		fm.material_override = PixelMaterialLibrary.get_material(&"prim_fb", Color(0.7, 0.6, 0.5))
		fallback.add_child(fm)
		var holder: Node3D = Node3D.new()
		holder.position = base + Vector3(px, 0.0, -9.0)
		holder.add_child(fallback)
		var rig: VisualRigAdapter = VisualRigAdapter.new()
		rig.configure(String(rd[1]), fallback, bool(rd[2]), rd[3] as Color, true)
		holder.add_child(rig)
		add_child(holder)
		_zone_g_rigs.append(rig)

	_make_prop(base + Vector3(-2.0, 0.6, -12.5), Vector3(1.1, 1.2, 1.1), Color(0.32, 0.78, 0.92), "[E] Cycle Rig Anim (Idle/Run/Attack/Hit/Death)", func() -> void:
		var states: Array[StringName] = [&"Idle", &"Run", &"Attack_1", &"Hit_Stagger", &"Death"]
		_zone_g_anim_idx = (_zone_g_anim_idx + 1) % states.size()
		var st: StringName = states[_zone_g_anim_idx]
		for r: VisualRigAdapter in _zone_g_rigs:
			if st == &"Idle":
				r.set_move_blend(0.0)
			elif st == &"Run":
				r.set_move_blend(0.75)
			else:
				r.play_upper_action(st)
		EventBus.notification_posted.emit("Rig Gallery Animation -> %s" % String(st), Color(0.58, 0.92, 1.0))
	)
	_make_prop(base + Vector3(2.0, 0.6, -12.5), Vector3(1.1, 1.2, 1.1), Color(0.88, 0.62, 0.28), "[E] Toggle glTF vs Primitive Fallback", func() -> void:
		_zone_g_use_gltf = not _zone_g_use_gltf
		for r: VisualRigAdapter in _zone_g_rigs:
			r.set_use_gltf(_zone_g_use_gltf)
		EventBus.notification_posted.emit("Rig Display Mode -> %s" % ("glTF 2.0" if _zone_g_use_gltf else "Primitive Fallback"), Color(0.98, 0.84, 0.44))
	)


func _build_zone_h_v7_wing() -> void:
	var base: Vector3 = Vector3(44.0, 0.0, -30.0)
	_make_sign(base + Vector3(0.0, 5.2, -6.0), "ZONE H — V7 DUNGEONS, RUINS, CHILL & FALL LAB")

	# 1. Burial Chamber, Sunken Crypt, Frost Caves & Infested Mines Portals + Swamp Key pedestal
	var burial: DungeonPortal = DungeonPortal.new()
	burial.setup(&"burial_chamber", 10, 10, SaveManager.active_world_seed)
	add_child(burial)
	burial.global_position = base + Vector3(-9.0, 0.0, 0.0)
	_make_sign(base + Vector3(-9.0, 3.8, 0.0), "Burial Chamber")

	var crypt: DungeonPortal = DungeonPortal.new()
	crypt.setup(&"sunken_crypt", 20, 20, SaveManager.active_world_seed)
	add_child(crypt)
	crypt.global_position = base + Vector3(-3.0, 0.0, 0.0)
	_make_sign(base + Vector3(-3.0, 3.8, 0.0), "Sunken Crypt (Key)")

	var frost: DungeonPortal = DungeonPortal.new()
	frost.setup(&"frost_cave", 30, 30, SaveManager.active_world_seed)
	add_child(frost)
	frost.global_position = base + Vector3(3.0, 0.0, 0.0)
	_make_sign(base + Vector3(3.0, 3.8, 0.0), "Frost Caves")

	var mine: DungeonPortal = DungeonPortal.new()
	mine.setup(&"infested_mine", 40, 40, SaveManager.active_world_seed)
	add_child(mine)
	mine.global_position = base + Vector3(9.0, 0.0, 0.0)
	_make_sign(base + Vector3(9.0, 3.8, 0.0), "Infested Mines")

	_make_prop(base + Vector3(13.5, 0.6, 0.0), Vector3(1.1, 1.2, 1.1), Color(0.42, 0.72, 0.48), "[E] Grant Swamp Key + Antler Pickaxe", func() -> void:
		player.give_item(&"swamp_key", 1)
		player.give_item(&"antler_pickaxe", 1)
		EventBus.notification_posted.emit("Granted Swamp Key & Antler Pickaxe!", Color(0.68, 0.96, 0.74))
	)

	# 2. Ruin Loot Chest & Breakable Crate Gallery
	var r_chest: RuinLootChest = RuinLootChest.new()
	r_chest.setup_ruin_chest("gm_zone_h_chest", "Ruin Test Chest", "res://data/loot_tables/ruin_bf_stone_tower.tres", 777)
	add_child(r_chest)
	r_chest.global_position = base + Vector3(-8.0, 0.0, 6.0)
	var crate: BreakableCrate = BreakableCrate.new()
	crate.setup("gm_zone_h_crate", "gm_h", [&"fine_wood", &"coins", &"amber"])
	add_child(crate)
	crate.global_position = base + Vector3(-5.5, 0.0, 6.0)

	# 3. Snow Chill Test Pads
	_make_prop(base + Vector3(-1.5, 0.25, 6.0), Vector3(2.2, 0.3, 2.2), Color(0.70, 0.88, 1.0), "[E] +45 Chill (COLD 0 DPS)", func() -> void:
		player.survival_stats.temperature_system.chill_meter = minf(100.0, player.survival_stats.temperature_system.chill_meter + 45.0)
		EventBus.notification_posted.emit("Chill -> %.0f" % player.survival_stats.temperature_system.chill_meter, Color(0.74, 0.92, 1.0))
	)
	_make_prop(base + Vector3(1.5, 0.25, 6.0), Vector3(2.2, 0.3, 2.2), Color(0.32, 0.62, 0.96), "[E] +85 Chill (FREEZING)", func() -> void:
		player.survival_stats.temperature_system.chill_meter = 85.0
		EventBus.notification_posted.emit("Chill -> 85 (FREEZING)", Color(0.55, 0.82, 1.0))
	)
	_make_prop(base + Vector3(4.5, 0.25, 6.0), Vector3(2.2, 0.3, 2.2), Color(0.95, 0.56, 0.22), "[E] Reset Chill (Warm)", func() -> void:
		player.survival_stats.temperature_system.reset()
		EventBus.notification_posted.emit("Chill reset to 0.", Color(0.98, 0.82, 0.44))
	)

	# 4. Labeled 4/6/8/10/14/22m Fall-Damage Test Platforms
	var heights: Array[float] = [4.0, 6.0, 8.0, 10.0, 14.0, 22.0]
	for i: int in range(heights.size()):
		var h: float = heights[i]
		var px: float = -7.5 + float(i) * 3.0
		var plat: StaticBody3D = StaticBody3D.new()
		plat.collision_layer = 1
		plat.position = base + Vector3(px, h - 0.2, 13.0)
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = Vector3(2.2, 0.4, 2.2)
		cs.shape = bs
		plat.add_child(cs)
		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = bs.size
		mi.mesh = bm
		mi.material_override = PixelMaterialLibrary.get_material(&"gm_fall_plat", Color(0.62, 0.56, 0.48))
		plat.add_child(mi)
		add_child(plat)
		_make_sign(base + Vector3(px, h + 1.4, 13.0), "%.0fm" % h)
		var tp_y: float = h + 1.2
		_make_prop(base + Vector3(px, 0.35, 10.5), Vector3(1.1, 0.6, 1.1), Color(0.86, 0.72, 0.34), "[E] TP %.0fm Drop" % h, func() -> void:
			player.snap_to_ground(tp_y)
			player.global_position = base + Vector3(px, tp_y, 13.0)
		)

	# Water drop pool next to 14m/22m fall platforms (cancels fall damage on deep water check)
	var drop_pool: MeshInstance3D = MeshInstance3D.new()
	var dpm: BoxMesh = BoxMesh.new()
	dpm.size = Vector3(8.5, 0.25, 4.5)
	drop_pool.mesh = dpm
	drop_pool.position = base + Vector3(6.0, 0.08, 17.5)
	drop_pool.material_override = PixelMaterialLibrary.get_material(&"gm_drop_water", Color(0.12, 0.48, 0.78, 0.78))
	add_child(drop_pool)
	_make_sign(base + Vector3(6.0, 1.8, 17.5), "Water Drop Pool")

	# 5. Live MultiMesh VegetationScatterer showcase (interactive player-bend grass patch)
	var scatterer: VegetationScatterer = VegetationScatterer.new()
	scatterer.name = "ZoneHGrassScatterer"
	scatterer.position = base + Vector3(-11.0, 0.0, 15.0)
	scatterer.instance_count = 140
	scatterer.spawn_radius = 6.5
	scatterer.max_slope_angle = 35.0
	scatterer.scatter_seed = 4816
	add_child(scatterer)
	scatterer.call_deferred(&"scatter")
	_make_sign(base + Vector3(-11.0, 2.2, 15.0), "Interactive Grass Patch")

	var motes: AmbientMotesParticles = AmbientMotesParticles.new()
	motes.follow_target = player
	add_child(motes)


func _make_sign(pos: Vector3, text_str: String) -> void:
	var lbl: Label3D = Label3D.new()
	lbl.position = pos
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 34
	lbl.outline_size = 8
	lbl.modulate = Color(1.0, 0.90, 0.48)
	lbl.text = text_str
	add_child(lbl)


func _make_prop(pos: Vector3, sz: Vector3, col: Color, prompt: String, callback: Callable) -> GMInteractProp:
	var prop: GMInteractProp = GMInteractProp.new()
	prop.position = pos
	prop.collision_layer = 2 | 16
	prop.collision_mask = 0
	prop.prompt_text = prompt
	prop.action = callback
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	prop.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = PixelMaterialLibrary.get_material(&"gm_prop", col)
	prop.add_child(mi)
	add_child(prop)
	return prop
