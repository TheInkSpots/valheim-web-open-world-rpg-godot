class_name GMConsole
extends CanvasLayer
## Game Master (GM) Debug Console overlay toggled by '~' or 'F5'.
## Gated by OS.is_debug_build() or GameConfig.gm_console_enabled.

signal closed()

const VALID_STATIONS: Array[StringName] = [&"", &"workbench", &"forge", &"stonecutter", &"black_forge", &"cauldron", &"artisan_table"]

var _player: PlayerController = null
var _enemy_spawner: EnemySpawner = null
var _task_tracker: TaskTracker = null
var _root: Control = null
var _panel: PanelContainer = null
var _log_rtl: RichTextLabel = null
var _input: LineEdit = null


func _ready() -> void:
	layer = 30
	visible = false
	_build_ui()


func bind_context(player: PlayerController, enemy_spawner: EnemySpawner = null, task_tracker: TaskTracker = null) -> void:
	_player = player
	_enemy_spawner = enemy_spawner
	_task_tracker = task_tracker


func is_allowed() -> bool:
	return OS.is_debug_build() or GameConfig.gm_console_enabled


func is_open() -> bool:
	return visible


func toggle_console() -> void:
	if not is_allowed():
		return
	if visible:
		close_console()
	else:
		visible = true
		if _input != null:
			_input.grab_focus()


func close_console() -> void:
	if _input != null:
		_input.release_focus()
	visible = false
	closed.emit()


func execute_command(raw_line: String) -> String:
	var line: String = raw_line.strip_edges()
	if line.is_empty():
		return ""
	var parts: PackedStringArray = line.split(" ", false)
	var cmd: String = parts[0].to_lower()
	var out: String = ""

	match cmd:
		"help":
			out = "Commands: give <id> [n], repair_all, spawn <enemy> [stars], set_skill <name> <0-100>, godmode [on|off], nocost [on|off], set_wind <0..1>, skip_queues <sec>, bots [on|off], weather <name>, time <0..1>, task_reset, task_done <id>, run_smoke_tests"
		"give":
			if parts.size() < 2 or _player == null:
				out = "Usage: give <item_id> [count]"
			else:
				var iid: StringName = StringName(parts[1])
				var cnt: int = int(parts[2]) if parts.size() >= 3 else 1
				var ok: bool = _player.give_item(iid, maxi(1, cnt))
				out = "Gave %s x%d" % [String(iid), cnt] if ok else "Failed to give '%s' (unknown ID or bag full)." % String(iid)
		"repair_all":
			if _player == null:
				out = "No player bound."
			else:
				var n: int = _player.inventory_component.repair_all_slots()
				out = "Repaired %d item(s)." % n
		"spawn":
			if parts.size() < 2 or _player == null:
				out = "Usage: spawn <enemy_id|boss_id> [stars]"
			else:
				var eid: StringName = StringName(parts[1])
				var stars: int = clampi(int(parts[2]) if parts.size() >= 3 else 0, 0, 2)
				var fwd: Vector3 = -_player.camera.global_transform.basis.z
				var spos: Vector3 = _player.global_position + Vector3(fwd.x, 0.0, fwd.z).normalized() * 6.0
				spos.y = _player.global_position.y + 0.5
				if ItemDatabase.boss_order.has(eid) and _enemy_spawner != null:
					_enemy_spawner.spawn_forsaken_boss(eid, spos)
					out = "Spawned boss %s" % String(eid)
				else:
					var e: EnemyBase = EnemyBase.new()
					e.configure_archetype(eid, stars)
					var parent_node: Node = _enemy_spawner if _enemy_spawner != null else get_tree().current_scene
					parent_node.add_child(e)
					e.global_position = spos
					out = "Spawned %s (%d★)" % [String(eid), stars]
		"set_skill":
			if parts.size() < 3 or _player == null:
				out = "Usage: set_skill <skill_name> <0-100>"
			else:
				var sname: StringName = StringName(parts[1])
				var lv: int = clampi(int(parts[2]), 0, 100)
				_player.skill_component.levels[sname] = lv
				_player.skill_component.skills_changed.emit()
				out = "Skill '%s' set to %d" % [String(sname), lv]
		"godmode":
			GameConfig.godmode = (parts[1].to_lower() == "on") if parts.size() >= 2 else (not GameConfig.godmode)
			out = "godmode = %s" % str(GameConfig.godmode)
		"nocost":
			GameConfig.nocost = (parts[1].to_lower() == "on") if parts.size() >= 2 else (not GameConfig.nocost)
			out = "nocost = %s" % str(GameConfig.nocost)
		"bots":
			GameConfig.bots_enabled = (parts[1].to_lower() == "on") if parts.size() >= 2 else (not GameConfig.bots_enabled)
			out = "bots_enabled = %s" % str(GameConfig.bots_enabled)
		"set_wind":
			var w: float = clampf(float(parts[1]) if parts.size() >= 2 else 1.0, 0.0, 1.0)
			var dir: Vector2 = Vector2(0.0, -1.0)
			if _player != null:
				var f: Vector3 = -_player.camera.global_transform.basis.z
				dir = Vector2(f.x, f.z)
			WorldClock.set_wind_override(dir, w)
			out = "Wind set to %d%%" % int(round(w * 100.0))
		"weather":
			if parts.size() >= 2:
				WorldClock.set_weather(WorldClock._weather_from_name(parts[1]))
				out = "Weather -> %s" % WorldClock.get_weather_name()
			else:
				out = "Current weather: %s" % WorldClock.get_weather_name()
		"time":
			if parts.size() >= 2:
				WorldClock.time_of_day = clampf(float(parts[1]), 0.0, 0.999)
				WorldClock.time_updated.emit(WorldClock.day_number, WorldClock.time_of_day, WorldClock.is_night())
				out = "Time set to %.2f (Day %d)" % [WorldClock.time_of_day, WorldClock.day_number]
			else:
				out = "Time: %.2f (Day %d)" % [WorldClock.time_of_day, WorldClock.day_number]
		"skip_queues":
			var sec: float = float(parts[1]) if parts.size() >= 2 else 60.0
			WorldClock.skip_seconds(sec)
			var count: int = 0
			for node: Node in get_tree().get_nodes_in_group(&"processing_stations"):
				if node is ProcessingStation:
					var ps: ProcessingStation = node as ProcessingStation
					ps.simulate_to_time(WorldClock.get_total_world_seconds(), ps.get_effective_wind_efficiency())
					count += 1
			var hive_count: int = 0
			for node: Node in get_tree().get_nodes_in_group(&"beehives"):
				if node is Beehive:
					var bh: Beehive = node as Beehive
					bh.simulate_to_time(WorldClock.get_total_world_seconds(), sec)
					hive_count += 1
			for node: Node in get_tree().get_nodes_in_group(&"tameable_creatures"):
				var tc: TameableComponent = node.get_node_or_null("TameableComponent") as TameableComponent
				if tc != null:
					tc.tick_simulation(sec, WorldClock.get_total_world_seconds(), false, false)
			out = "Skipped +%.0fs across %d processor(s) and %d beehive(s)." % [sec, count, hive_count]
		"task_reset":
			if _task_tracker != null:
				_task_tracker.reset_tasks()
				out = "Task tracker reset."
			else:
				out = "No TaskTracker bound."
		"task_done":
			if parts.size() >= 2 and _task_tracker != null:
				_task_tracker.complete_task(parts[1])
				out = "Completed task '%s'." % parts[1]
			else:
				out = "Usage: task_done <task_id>"
		"run_smoke_tests":
			var errs: Array[String] = run_smoke_tests()
			if errs.is_empty():
				out = "SMOKE TESTS PASSED (0 errors)!"
			else:
				out = "SMOKE TESTS FAILED (%d errors):\n• %s" % [errs.size(), "\n• ".join(errs)]
		_:
			out = "Unknown command '%s'. Type 'help'." % cmd

	_append_log("> %s" % line)
	_append_log(out)
	return out


static func run_smoke_tests() -> Array[String]:
	var errors: Array[String] = []

	# 1. Recipes reference valid items & stations
	for rec: RecipeData in ItemDatabase.recipes:
		if ItemDatabase.get_item(rec.result_item_id) == null:
			errors.append("Recipe '%s' missing result item '%s'" % [String(rec.id), String(rec.result_item_id)])
		for mk: StringName in rec.ingredients.keys():
			if ItemDatabase.get_item(mk) == null:
				errors.append("Recipe '%s' missing ingredient '%s'" % [String(rec.id), String(mk)])
		if not (rec.required_station in VALID_STATIONS):
			errors.append("Recipe '%s' invalid required_station '%s'" % [String(rec.id), String(rec.required_station)])

	# 2. Repair stations on all durable items are valid
	for iid_var: Variant in ItemDatabase.items.keys():
		var it: ItemData = ItemDatabase.items[iid_var]
		if it != null and it.max_durability > 0.0 and not (it.repair_station in VALID_STATIONS):
			errors.append("Item '%s' invalid repair_station '%s'" % [String(it.id), String(it.repair_station)])

	# 3. ProgressionTasks graph has zero missing prereqs or cycles
	for terr: String in ProgressionTasks.validate_tasks():
		errors.append(terr)

	# 4. All ProcessorConfig .tres machines have valid recipe_map items
	for pid_var: Variant in ItemDatabase.build_pieces.keys():
		var bp: BuildPieceData = ItemDatabase.build_pieces[pid_var]
		if bp == null:
			continue
		if bp.is_station_upgrade and not (bp.upgrades_station in VALID_STATIONS):
			errors.append("Upgrade '%s' invalid target station '%s'" % [String(bp.id), String(bp.upgrades_station)])
		if bp.is_processor:
			if bp.processor_config_path.is_empty() or not ResourceLoader.exists(bp.processor_config_path):
				errors.append("Processor '%s' missing config '%s'" % [String(bp.id), bp.processor_config_path])
				continue
			var cfg_res: Resource = load(bp.processor_config_path)
			if not (cfg_res is ProcessorConfig):
				errors.append("Processor '%s' config is not ProcessorConfig" % String(bp.id))
				continue
			var cfg: ProcessorConfig = cfg_res as ProcessorConfig
			if cfg.requires_fuel and ItemDatabase.get_item(cfg.fuel_item) == null:
				errors.append("Processor '%s' invalid fuel_item '%s'" % [String(bp.id), String(cfg.fuel_item)])
			for in_var: Variant in cfg.recipe_map.keys():
				var in_id: StringName = StringName(String(in_var))
				var out_id: StringName = StringName(String(cfg.recipe_map[in_var]))
				if ItemDatabase.get_item(in_id) == null:
					errors.append("Processor '%s' missing input item '%s'" % [String(bp.id), String(in_id)])
				if ItemDatabase.get_item(out_id) == null:
					errors.append("Processor '%s' missing output item '%s'" % [String(bp.id), String(out_id)])

	# 5. TameableConfig .tres resources & v3 core items/models/animation libraries
	for sp: String in ["boar", "wolf", "lox"]:
		var tpath: String = "res://data/creatures/%s.tres" % sp
		if not ResourceLoader.exists(tpath):
			errors.append("Missing TameableConfig '%s'" % tpath)
			continue
		var tres: Resource = load(tpath)
		if not (tres is TameableConfig):
			errors.append("'%s' is not TameableConfig" % tpath)
			continue
		for fid: StringName in (tres as TameableConfig).accepted_foods:
			if ItemDatabase.get_item(fid) == null:
				errors.append("Tameable '%s' references missing food '%s'" % [sp, String(fid)])
	if ItemDatabase.get_build_piece(&"beehive") == null:
		errors.append("Missing build piece 'beehive'")
	for req_item: StringName in [&"queen_bee", &"butcher_knife", &"lox_saddle", &"dead_raiser"]:
		if ItemDatabase.get_item(req_item) == null:
			errors.append("Missing v3 item '%s'" % String(req_item))
	for model_p: String in [
		"res://assets/models/characters/viking.glb",
		"res://assets/models/creatures/skeleton_minion.glb",
		"res://assets/models/creatures/boar.glb",
		"res://assets/models/creatures/wolf.glb",
		"res://assets/models/creatures/lox.glb",
		"res://assets/models/weapons/weapon_axe.glb",
		"res://assets/models/weapons/shield_round.glb",
		"res://assets/models/weapons/helm_viking.glb",
	]:
		if not ResourceLoader.exists(model_p):
			errors.append("Missing glTF model '%s'" % model_p)
	for lib_p: String in [
		"res://assets/animations/humanoid_locomotion.res",
		"res://assets/animations/humanoid_combat.res",
		"res://assets/animations/quadruped_boar.res",
		"res://assets/animations/quadruped_wolf.res",
		"res://assets/animations/quadruped_lox.res",
	]:
		if not ResourceLoader.exists(lib_p):
			errors.append("Missing AnimationLibrary '%s'" % lib_p)

	# 6. V7 Dungeons, Ruins & Loot Tables validation
	for dp: String in ["res://data/dungeons/burial_chamber.tres", "res://data/dungeons/sunken_crypt.tres"]:
		if not ResourceLoader.exists(dp):
			errors.append("Missing DungeonConfig '%s'" % dp)
			continue
		var dcfg: DungeonConfig = load(dp) as DungeonConfig
		if dcfg == null:
			errors.append("'%s' is not a DungeonConfig" % dp)
		elif dcfg.required_key_item != &"" and ItemDatabase.get_item(dcfg.required_key_item) == null:
			errors.append("Dungeon '%s' missing required_key_item '%s'" % [dp, String(dcfg.required_key_item)])
		elif not dcfg.loot_table_path.is_empty() and not ResourceLoader.exists(dcfg.loot_table_path):
			errors.append("Dungeon '%s' missing loot_table '%s'" % [dp, dcfg.loot_table_path])

	for lt_dir_res: String in _list_tres_files("res://data/loot_tables/"):
		var lt: LootTable = load(lt_dir_res) as LootTable
		if lt == null:
			errors.append("'%s' is not a LootTable" % lt_dir_res)
			continue
		for ent: Dictionary in lt.entries:
			var eid: StringName = StringName(String(ent.get("item_id", "")))
			if ItemDatabase.get_item(eid) == null:
				errors.append("LootTable '%s' references missing item '%s'" % [lt_dir_res.get_file(), String(eid)])

	for r_path: String in _list_tres_files("res://data/ruins/"):
		var rc: RuinConfig = load(r_path) as RuinConfig
		if rc == null:
			errors.append("'%s' is not a RuinConfig" % r_path)
			continue
		if not rc.loot_table_path.is_empty() and not ResourceLoader.exists(rc.loot_table_path):
			errors.append("RuinConfig '%s' missing loot_table '%s'" % [r_path.get_file(), rc.loot_table_path])

	return errors


static func _list_tres_files(dir_path: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return out
	dir.list_dir_begin()
	var fn: String = dir.get_next()
	while not fn.is_empty():
		if not dir.current_is_dir() and fn.ends_with(".tres"):
			out.append(dir_path + fn)
		fn = dir.get_next()
	dir.list_dir_end()
	return out


func _append_log(txt: String) -> void:
	if _log_rtl != null:
		_log_rtl.append_text(txt + "\n")


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_panel.offset_left = 18
	_panel.offset_top = 18
	_panel.offset_right = -18
	_panel.offset_bottom = 290
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.09, 0.94)
	sb.border_color = Color(0.95, 0.78, 0.34, 0.92)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", sb)
	_root.add_child(_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_panel.add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	vb.add_child(hdr)
	var lbl: Label = Label.new()
	lbl.text = "GM DEBUG CONSOLE  [~ / F5]"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.modulate = Color(0.98, 0.84, 0.44)
	hdr.add_child(lbl)
	var close_btn: Button = Button.new()
	close_btn.text = "Close"
	close_btn.pressed.connect(close_console)
	hdr.add_child(close_btn)

	_log_rtl = RichTextLabel.new()
	_log_rtl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_rtl.scroll_following = true
	_log_rtl.add_theme_font_size_override("normal_font_size", 12)
	_log_rtl.text = "Type 'help' or 'run_smoke_tests'.\n"
	vb.add_child(_log_rtl)

	_input = LineEdit.new()
	_input.placeholder_text = "e.g. give iron 20 | set_wind 1.0 | skip_queues 300 | run_smoke_tests"
	_input.text_submitted.connect(func(txt: String) -> void:
		_input.text = ""
		execute_command(txt)
	)
	vb.add_child(_input)
