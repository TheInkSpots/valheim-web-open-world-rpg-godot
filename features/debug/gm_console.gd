class_name GMConsole
extends CanvasLayer
## Game Master (GM) Debug Console overlay toggled by '~' or 'F5'.
## Gated by OS.is_debug_build() or GameConfig.gm_console_enabled.
## V8: Refactored to the Command pattern — commands live in a registered dictionary
## (`register_command`) instead of a monolithic match statement.

signal closed()

const VALID_STATIONS: Array[StringName] = [&"", &"workbench", &"forge", &"stonecutter", &"black_forge", &"cauldron", &"artisan_table"]

var _player: PlayerController = null
var _enemy_spawner: EnemySpawner = null
var _task_tracker: TaskTracker = null
var _root: Control = null
var _panel: PanelContainer = null
var _cheatsheet_panel: PanelContainer = null
var _cheatsheet_box: VBoxContainer = null
var _log_rtl: RichTextLabel = null
var _input: LineEdit = null
## command_name (String) -> {"handler": Callable(parts: PackedStringArray) -> String, "usage": String, "desc": String}
var _commands: Dictionary = {}


func _init() -> void:
	_register_default_commands()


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


func open_console() -> void:
	if not is_allowed():
		return
	visible = true
	if _input != null:
		_input.grab_focus()


func toggle_console() -> void:
	if not is_allowed():
		return
	if visible:
		close_console()
	else:
		open_console()


func close_console() -> void:
	if _input != null:
		_input.release_focus()
	visible = false
	closed.emit()


func register_command(cmd_name: String, handler: Callable, usage: String = "", desc: String = "") -> void:
	var key: String = cmd_name.strip_edges().to_lower()
	if key.is_empty() or not handler.is_valid():
		return
	_commands[key] = {
		"handler": handler,
		"usage": usage if not usage.is_empty() else key,
		"desc": desc,
	}


func get_registered_commands() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for k_var: Variant in _commands.keys():
		out.append(String(k_var))
	return out


func execute_command(raw_line: String) -> String:
	var line: String = raw_line.strip_edges()
	if line.is_empty():
		return ""
	var parts: PackedStringArray = line.split(" ", false)
	var cmd: String = parts[0].to_lower()
	var out: String = ""

	if _commands.has(cmd):
		var entry: Dictionary = _commands[cmd] as Dictionary
		var handler: Callable = entry["handler"] as Callable
		out = String(handler.call(parts))
	elif line.contains("="):
		var eq_idx: int = line.find("=")
		var lhs: String = line.substr(0, eq_idx).strip_edges()
		var rhs: String = line.substr(eq_idx + 1).strip_edges()
		if not lhs.is_empty() and rhs.is_valid_int():
			out = _give_item_by_name(lhs, rhs.to_int())
		else:
			out = "Usage: <material_name>=<number> (e.g. wood=100)"
	else:
		out = "Unknown command '%s'. Type 'help'." % cmd

	_append_log("> %s" % line)
	_append_log(out)
	return out


func _register_default_commands() -> void:
	_commands.clear()
	register_command("help", _cmd_help, "help", "List registered commands")
	register_command("give", _cmd_give, "give <id> [n]", "Give item(s) to player")
	register_command("repair_all", _cmd_repair_all, "repair_all", "Repair all equipped and bag items")
	register_command("spawn", _cmd_spawn, "spawn <enemy> [stars]", "Spawn enemy or boss ahead of player")
	register_command("set_skill", _cmd_set_skill, "set_skill <name> <0-100>", "Set skill level")
	register_command("add_xp", _cmd_add_xp, "add_xp <amount>", "Grant character XP")
	register_command("add_sp", _cmd_add_sp, "add_sp <amount>", "Grant skill points")
	register_command("godmode", _cmd_godmode, "godmode [on|off]", "Toggle godmode")
	register_command("nocost", _cmd_nocost, "nocost [on|off]", "Toggle nocost building/crafting")
	register_command("bots", _cmd_bots, "bots [on|off]", "Toggle enemy bot spawning")
	register_command("set_wind", _cmd_set_wind, "set_wind <0..1>", "Override wind strength along look direction")
	register_command("weather", _cmd_weather, "weather <name>", "Get or set weather (clear|rain|fog|thunderstorm|snowstorm)")
	register_command("time", _cmd_time, "time <0..1|+15m|day|night|dusk|dawn>", "Get, set, or offset time of day")
	register_command("skip_time", _cmd_skip_time, "skip_time [mins=15]", "Skip world time forward (default +15 mins)")
	register_command("night", _cmd_night, "night", "Jump straight to moonlit night (0.85)")
	register_command("day", _cmd_day, "day", "Jump straight to midday sunlight (0.35)")
	register_command("skip_queues", _cmd_skip_queues, "skip_queues <sec>", "Fast-forward processors, hives & taming")
	register_command("task_reset", _cmd_task_reset, "task_reset", "Reset guided task tracker")
	register_command("task_done", _cmd_task_done, "task_done <id>", "Mark task complete")
	register_command("run_smoke_tests", _cmd_run_smoke_tests, "run_smoke_tests", "Validate items, recipes, dungeons & rigs")
	register_command("lang", _cmd_lang, "lang [en|zh_TW]", "Show or switch active UI language")
	register_command("save_as", _cmd_save_as, "save_as <name>", "Save active world under a new name")


func _cmd_help(_parts: PackedStringArray) -> String:
	var usages: PackedStringArray = PackedStringArray()
	for k_var: Variant in _commands.keys():
		var entry: Dictionary = _commands[k_var] as Dictionary
		usages.append(String(entry.get("usage", String(k_var))))
	usages.append("<material>=<n>")
	return "Commands: %s" % ", ".join(usages)


func _resolve_item_id(raw_name: String) -> StringName:
	var cleaned: String = raw_name.strip_edges().to_lower()
	var id_cand: StringName = StringName(cleaned.replace(" ", "_"))
	if ItemDatabase.get_item(id_cand) != null:
		return id_cand
	for iid_var: Variant in ItemDatabase.items.keys():
		var it: ItemData = ItemDatabase.items[iid_var] as ItemData
		if it != null and it.display_name.to_lower() == cleaned:
			return it.id
	return id_cand


func _give_item_by_name(raw_name: String, count: int) -> String:
	if _player == null:
		return "No player bound."
	if count <= 0:
		return "Amount must be > 0 (e.g. wood=100)."
	var iid: StringName = _resolve_item_id(raw_name)
	if ItemDatabase.get_item(iid) == null:
		return "Unknown item '%s'." % raw_name
	var ok: bool = _player.give_item(iid, count)
	return "Gave %s x%d" % [String(iid), count] if ok else "Failed to give '%s' (bag full)." % String(iid)


func _cmd_give(parts: PackedStringArray) -> String:
	if parts.size() < 2 or _player == null:
		return "Usage: give <item_id> [count] (or <material>=<number>)"
	var cnt: int = int(parts[2]) if parts.size() >= 3 else 1
	return _give_item_by_name(parts[1], cnt)


func _cmd_repair_all(_parts: PackedStringArray) -> String:
	if _player == null:
		return "No player bound."
	var n: int = _player.inventory_component.repair_all_slots()
	return "Repaired %d item(s)." % n


func _cmd_spawn(parts: PackedStringArray) -> String:
	if parts.size() < 2 or _player == null:
		return "Usage: spawn <enemy_id|boss_id> [stars]"
	var eid: StringName = StringName(parts[1])
	var stars: int = clampi(int(parts[2]) if parts.size() >= 3 else 0, 0, 2)
	var fwd: Vector3 = -_player.camera.global_transform.basis.z
	var spos: Vector3 = _player.global_position + Vector3(fwd.x, 0.0, fwd.z).normalized() * 6.0
	spos.y = _player.global_position.y + 0.5
	if ItemDatabase.boss_order.has(eid) and _enemy_spawner != null:
		_enemy_spawner.spawn_forsaken_boss(eid, spos)
		return "Spawned boss %s" % String(eid)
	var e: EnemyBase = EnemyBase.new()
	e.configure_archetype(eid, stars)
	var parent_node: Node = _enemy_spawner if _enemy_spawner != null else get_tree().current_scene
	parent_node.add_child(e)
	e.global_position = spos
	return "Spawned %s (%d★)" % [String(eid), stars]


func _cmd_set_skill(parts: PackedStringArray) -> String:
	if parts.size() < 3 or _player == null:
		return "Usage: set_skill <skill_name> <0-100>"
	var sname: StringName = StringName(parts[1])
	var lv: int = clampi(int(parts[2]), 0, 100)
	_player.skill_component.levels[sname] = lv
	_player.skill_component.skills_changed.emit()
	return "Skill '%s' set to %d" % [String(sname), lv]


func _cmd_add_xp(parts: PackedStringArray) -> String:
	if parts.size() < 2 or _player == null:
		return "Usage: add_xp <amount>"
	var amt: int = maxi(1, int(parts[1]))
	EventBus.player_xp_earned.emit(amt, "GM")
	return "Granted %d XP (now Lv.%d %d/%d)" % [amt, _player.survival_stats.character_level, _player.survival_stats.character_xp, _player.survival_stats.get_xp_to_next_level()]


func _cmd_add_sp(parts: PackedStringArray) -> String:
	if parts.size() < 2 or _player == null:
		return "Usage: add_sp <amount>"
	var amt: int = maxi(1, int(parts[1]))
	_player.skill_component.add_skill_points(amt)
	return "Granted %d Skill Points (now %d)" % [amt, _player.skill_component.skill_points]


func _cmd_godmode(parts: PackedStringArray) -> String:
	GameConfig.godmode = (parts[1].to_lower() == "on") if parts.size() >= 2 else (not GameConfig.godmode)
	return "godmode = %s" % str(GameConfig.godmode)


func _cmd_nocost(parts: PackedStringArray) -> String:
	GameConfig.nocost = (parts[1].to_lower() == "on") if parts.size() >= 2 else (not GameConfig.nocost)
	return "nocost = %s" % str(GameConfig.nocost)


func _cmd_bots(parts: PackedStringArray) -> String:
	GameConfig.bots_enabled = (parts[1].to_lower() == "on") if parts.size() >= 2 else (not GameConfig.bots_enabled)
	return "bots_enabled = %s" % str(GameConfig.bots_enabled)


func _cmd_set_wind(parts: PackedStringArray) -> String:
	var w: float = clampf(float(parts[1]) if parts.size() >= 2 else 1.0, 0.0, 1.0)
	var dir: Vector2 = Vector2(0.0, -1.0)
	if _player != null:
		var f: Vector3 = -_player.camera.global_transform.basis.z
		dir = Vector2(f.x, f.z)
	WorldClock.set_wind_override(dir, w)
	return "Wind set to %d%%" % int(round(w * 100.0))


func _cmd_weather(parts: PackedStringArray) -> String:
	if parts.size() >= 2:
		WorldClock.set_weather(WorldClock._weather_from_name(parts[1]))
		return "Weather -> %s" % WorldClock.get_weather_name()
	return "Current weather: %s" % WorldClock.get_weather_name()


func _parse_duration_seconds(raw_token: String, default_minutes: float = 15.0) -> float:
	var tok: String = raw_token.strip_edges().to_lower()
	if tok.begins_with("+"):
		tok = tok.substr(1)
	if tok.is_empty():
		return default_minutes * 60.0
	if tok.ends_with("min") or tok.ends_with("mins"):
		var num_s: String = tok.trim_suffix("mins").trim_suffix("min")
		return maxf(0.0, float(num_s) * 60.0) if num_s.is_valid_float() else default_minutes * 60.0
	if tok.ends_with("m"):
		var num_s: String = tok.trim_suffix("m")
		return maxf(0.0, float(num_s) * 60.0) if num_s.is_valid_float() else default_minutes * 60.0
	if tok.ends_with("h"):
		var num_s: String = tok.trim_suffix("h")
		return maxf(0.0, float(num_s) * 3600.0) if num_s.is_valid_float() else default_minutes * 60.0
	if tok.ends_with("s"):
		var num_s: String = tok.trim_suffix("s")
		return maxf(0.0, float(num_s)) if num_s.is_valid_float() else default_minutes * 60.0
	if tok.is_valid_float():
		return maxf(0.0, float(tok) * 60.0)
	return default_minutes * 60.0


func _format_clock_status() -> String:
	var phase: String = "NIGHT" if WorldClock.is_night() else "DAY"
	var mins: float = WorldClock.time_of_day * (WorldClock.DAY_DURATION_SECONDS / 60.0)
	return "Time: %.2f (%.1f/30m, Day %d, %s)" % [WorldClock.time_of_day, mins, WorldClock.day_number, phase]


func _cmd_time(parts: PackedStringArray) -> String:
	if parts.size() >= 2:
		var arg: String = parts[1].strip_edges().to_lower()
		if arg.begins_with("+") or arg.ends_with("m") or arg.ends_with("min") or arg.ends_with("mins") or arg.ends_with("h") or arg.ends_with("s"):
			var sec: float = _parse_duration_seconds(arg, 15.0)
			WorldClock.skip_seconds(sec)
			return "Skipped +%.1fm -> %s" % [sec / 60.0, _format_clock_status()]
		match arg:
			"dawn":
				WorldClock.time_of_day = 0.04
			"morning":
				WorldClock.time_of_day = 0.22
			"day", "noon":
				WorldClock.time_of_day = 0.35
			"dusk", "sunset", "golden":
				WorldClock.time_of_day = 0.66
			"night", "midnight":
				WorldClock.time_of_day = 0.85
			_:
				WorldClock.time_of_day = clampf(float(arg), 0.0, 0.999)
		WorldClock.time_updated.emit(WorldClock.day_number, WorldClock.time_of_day, WorldClock.is_night())
		return "Time set -> %s" % _format_clock_status()
	return _format_clock_status()


func _cmd_skip_time(parts: PackedStringArray) -> String:
	var sec: float = _parse_duration_seconds(parts[1], 15.0) if parts.size() >= 2 else 900.0
	WorldClock.skip_seconds(sec)
	return "Skipped +%.1fm (+%.0fs) -> %s" % [sec / 60.0, sec, _format_clock_status()]


func _cmd_night(_parts: PackedStringArray) -> String:
	WorldClock.time_of_day = 0.85
	WorldClock.time_updated.emit(WorldClock.day_number, WorldClock.time_of_day, WorldClock.is_night())
	return "Jumped to night -> %s" % _format_clock_status()


func _cmd_day(_parts: PackedStringArray) -> String:
	WorldClock.time_of_day = 0.35
	WorldClock.time_updated.emit(WorldClock.day_number, WorldClock.time_of_day, WorldClock.is_night())
	return "Jumped to day -> %s" % _format_clock_status()


func _cmd_skip_queues(parts: PackedStringArray) -> String:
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
	var streamer: Node = get_tree().get_first_node_in_group(&"world_streamer")
	if streamer != null and streamer.has_method(&"check_harvestable_regrowth"):
		streamer.call(&"check_harvestable_regrowth")
	return "Skipped +%.0fs across %d processor(s) and %d beehive(s)." % [sec, count, hive_count]


func _cmd_task_reset(_parts: PackedStringArray) -> String:
	if _task_tracker != null:
		_task_tracker.reset_tasks()
		return "Task tracker reset."
	return "No TaskTracker bound."


func _cmd_task_done(parts: PackedStringArray) -> String:
	if parts.size() >= 2 and _task_tracker != null:
		_task_tracker.complete_task(parts[1])
		return "Completed task '%s'." % parts[1]
	return "Usage: task_done <task_id>"


func _cmd_run_smoke_tests(_parts: PackedStringArray) -> String:
	var errs: Array[String] = run_smoke_tests()
	if errs.is_empty():
		return "SMOKE TESTS PASSED (0 errors)!"
	return "SMOKE TESTS FAILED (%d errors):\n• %s" % [errs.size(), "\n• ".join(errs)]


func _cmd_lang(parts: PackedStringArray) -> String:
	if parts.size() >= 2:
		LocaleManager.apply_locale(parts[1], true)
	return "Locale -> %s (%s)" % [LocaleManager.current_locale, LocaleManager.get_locale_display_name(LocaleManager.current_locale)]


func _cmd_save_as(parts: PackedStringArray) -> String:
	if parts.size() < 2:
		return "Usage: save_as <name>"
	var target_name: String = parts[1]
	var ok: bool = GameSession.save_as(_player, target_name) if _player != null else SaveManager.save_world_as(target_name, {})
	if ok:
		return "Saved '%s' -> %s" % [SaveManager.active_world_name, SaveManager.last_save_location]
	return "Failed to save world as '%s'." % target_name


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

	# 6. V7/V12 Dungeons, Ruins & Loot Tables validation
	for dp: String in [
		"res://data/dungeons/burial_chamber.tres",
		"res://data/dungeons/sunken_crypt.tres",
		"res://data/dungeons/frost_cave.tres",
		"res://data/dungeons/infested_mine.tres",
	]:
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

	var split: HBoxContainer = HBoxContainer.new()
	split.set_anchors_preset(Control.PRESET_TOP_WIDE)
	split.offset_left = 18
	split.offset_top = 18
	split.offset_right = -18
	split.offset_bottom = 356
	split.add_theme_constant_override("separation", 10)
	_root.add_child(split)

	# Left: Main GM Console
	_panel = PanelContainer.new()
	_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel.size_flags_stretch_ratio = 1.45
	_panel.add_theme_stylebox_override("panel", UiStyle.panel(Color(0.04, 0.06, 0.09, 0.94), Color(0.95, 0.78, 0.34, 0.92), 6, 10, 2))
	split.add_child(_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_panel.add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vb.add_child(hdr)
	var lbl: Label = Label.new()
	lbl.text = "GM DEBUG CONSOLE  [~ / F5]"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.modulate = Color(0.98, 0.84, 0.44)
	hdr.add_child(lbl)

	var skip15_btn: Button = Button.new()
	skip15_btn.text = "+15m"
	skip15_btn.tooltip_text = "Skip world time +15 minutes (half day)"
	skip15_btn.pressed.connect(func() -> void: execute_command("skip_time 15"))
	hdr.add_child(skip15_btn)

	var dusk_btn: Button = Button.new()
	dusk_btn.text = "Dusk"
	dusk_btn.pressed.connect(func() -> void: execute_command("time dusk"))
	hdr.add_child(dusk_btn)

	var night_btn: Button = Button.new()
	night_btn.text = "Night"
	night_btn.pressed.connect(func() -> void: execute_command("night"))
	hdr.add_child(night_btn)

	var day_btn: Button = Button.new()
	day_btn.text = "Day"
	day_btn.pressed.connect(func() -> void: execute_command("day"))
	hdr.add_child(day_btn)

	var close_btn: Button = Button.new()
	close_btn.text = "Close"
	close_btn.pressed.connect(close_console)
	hdr.add_child(close_btn)

	_log_rtl = RichTextLabel.new()
	_log_rtl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_rtl.scroll_following = true
	_log_rtl.add_theme_font_size_override("normal_font_size", 12)
	_log_rtl.text = "Type 'help', 'skip_time 15', 'night', 'day', or click any command in the cheatsheet ->\n"
	vb.add_child(_log_rtl)

	_input = LineEdit.new()
	_input.placeholder_text = "e.g. skip_time 15 | night | day | weather fog | wood=100 | godmode"
	_input.text_submitted.connect(func(txt: String) -> void:
		_input.text = ""
		execute_command(txt)
	)
	vb.add_child(_input)

	# Right: Side-by-side Command Cheatsheet Panel
	_cheatsheet_panel = PanelContainer.new()
	_cheatsheet_panel.name = "CommandCheatsheetPanel"
	_cheatsheet_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cheatsheet_panel.size_flags_stretch_ratio = 1.0
	_cheatsheet_panel.custom_minimum_size = Vector2(360, 0)
	_cheatsheet_panel.add_theme_stylebox_override("panel", UiStyle.panel(Color(0.05, 0.07, 0.11, 0.94), Color(0.55, 0.72, 0.92, 0.85), 6, 10, 2))
	split.add_child(_cheatsheet_panel)

	var cs_root: VBoxContainer = VBoxContainer.new()
	cs_root.add_theme_constant_override("separation", 4)
	_cheatsheet_panel.add_child(cs_root)

	var cs_hdr: Label = Label.new()
	cs_hdr.text = "COMMAND CHEATSHEET  [Click to Fill]"
	cs_hdr.modulate = Color(0.72, 0.86, 1.0)
	cs_hdr.add_theme_font_size_override("font_size", 13)
	cs_root.add_child(cs_hdr)

	var cs_scroll: ScrollContainer = ScrollContainer.new()
	cs_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cs_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cs_root.add_child(cs_scroll)

	_cheatsheet_box = VBoxContainer.new()
	_cheatsheet_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cheatsheet_box.add_theme_constant_override("separation", 3)
	cs_scroll.add_child(_cheatsheet_box)

	_populate_cheatsheet()


func _populate_cheatsheet() -> void:
	if _cheatsheet_box == null:
		return
	for ch: Node in _cheatsheet_box.get_children():
		ch.queue_free()

	var sections: Array[Dictionary] = [
		{
			"title": "-- TIME & ATMOSPHERE --",
			"items": [
				["skip_time 15", "skip_time [mins]", "Skip +15 mins (half day)"],
				["night", "night", "Jump to moonlit night (0.85)"],
				["day", "day", "Jump to midday sun (0.35)"],
				["time dusk", "time <0..1|+15m|dawn|dusk|night>", "Set or offset clock"],
				["weather fog", "weather <clear|rain|fog|thunderstorm|snowstorm>", "Change weather"],
				["set_wind 0.8", "set_wind <0..1>", "Set wind along look dir"],
			],
		},
		{
			"title": "-- ITEMS & GEAR --",
			"items": [
				["wood=100", "<material>=<n>", "Quick-give material stack"],
				["give torch 1", "give <id> [n]", "Give item by id or name"],
				["repair_all", "repair_all", "Repair all gear & bag items"],
			],
		},
		{
			"title": "-- PLAYER & CHEATS --",
			"items": [
				["godmode", "godmode [on|off]", "Toggle invincibility"],
				["nocost", "nocost [on|off]", "Free build & crafting"],
				["set_skill swords 50", "set_skill <name> <0-100>", "Set skill level"],
				["add_xp 500", "add_xp <n>", "Grant character XP"],
				["add_sp 5", "add_sp <n>", "Grant skill points"],
			],
		},
		{
			"title": "-- WORLD & SYSTEM --",
			"items": [
				["spawn greydwarf 1", "spawn <enemy|boss> [stars]", "Spawn creature ahead"],
				["bots", "bots [on|off]", "Toggle wild bot spawns"],
				["skip_queues 120", "skip_queues <sec>", "Fast-forward smelters/hives"],
				["task_done ", "task_done <id> / task_reset", "Complete or reset tasks"],
				["lang zh_TW", "lang [en|zh_TW]", "Switch UI language"],
				["save_as TestWorld", "save_as <name>", "Save world snapshot"],
				["run_smoke_tests", "run_smoke_tests", "Run internal validation"],
			],
		},
	]

	for sec: Dictionary in sections:
		var sec_lbl: Label = Label.new()
		sec_lbl.text = String(sec["title"])
		sec_lbl.modulate = Color(0.96, 0.82, 0.44)
		sec_lbl.add_theme_font_size_override("font_size", 11)
		_cheatsheet_box.add_child(sec_lbl)
		var items: Array = sec["items"] as Array
		for row_var: Variant in items:
			var row: Array = row_var as Array
			var sample_cmd: String = String(row[0])
			var usage_txt: String = String(row[1])
			var desc_txt: String = String(row[2])
			var btn: Button = Button.new()
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.flat = true
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.add_theme_font_size_override("font_size", 11)
			btn.text = "%s  -  %s" % [usage_txt, desc_txt]
			btn.tooltip_text = "Click to fill: %s" % sample_cmd
			btn.pressed.connect(func() -> void:
				if _input != null:
					_input.text = sample_cmd
					_input.grab_focus()
					_input.caret_column = _input.text.length()
			)
			_cheatsheet_box.add_child(btn)
