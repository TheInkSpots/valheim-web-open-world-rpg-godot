class_name ProfileStore
extends RefCounted
## Persistent profile, world metadata, last-session, and settings store for Valheim: Web Edition.
## Stores characters (user://characters/<id>.json), world metadata + .bak backups (user://worlds/),
## last session (user://last_session.json), and settings (user://settings.cfg via ConfigFile).

const CHAR_DIR: String = "user://characters/"
const WORLD_DIR: String = "user://worlds/"
const LAST_SESSION_PATH: String = "user://last_session.json"
const SETTINGS_PATH: String = "user://settings.cfg"
const SCHEMA_VERSION: int = 1
const SETTINGS_SECTIONS: Array[String] = ["general", "graphics", "audio", "controls", "gameplay"]

static var active_character_id: String = ""
static var active_character: Dictionary = {}
static var active_world_modifiers: Dictionary = {}
static var mouse_sensitivity: float = 1.0
static var invert_y: bool = false
static var hud_scale: float = 1.0
static var camera_shake_scale: float = 1.0


static func ensure_dirs() -> void:
	DirAccess.make_dir_recursive_absolute(CHAR_DIR)
	DirAccess.make_dir_recursive_absolute(world_dir())


## Folder holding world meta cards / backups — follows the player-chosen save location
## owned by SaveManager's storage backend (default `user://worlds/`).
static func world_dir() -> String:
	return SaveManager.get_save_directory()


static func make_default_character(char_name: String = "Bjorn") -> Dictionary:
	var clean_name: String = _sanitize_name(char_name, "Bjorn")
	var suffix: String = SaveManager.generate_uuid().left(8)
	var cid: String = "%s_%s" % [clean_name.to_lower().left(16), suffix]
	return {
		"schema_version": SCHEMA_VERSION,
		"id": cid,
		"name": clean_name,
		"body_type": 0,
		"hair_style": 0,
		"beard": true,
		"skin_hex": "#d9b18c",
		"hair_hex": "#8c572b",
		"tunic_hex": "#3b566e",
		"cape_hex": "#5c3d28",
		"gear_tier": "Lv.1",
		"playtime_sec": 0,
		"last_played": int(Time.get_unix_time_from_system()),
		"progression": {},
		"world_bookmarks": {},
	}


static func list_characters() -> Array[Dictionary]:
	ensure_dirs()
	var out: Array[Dictionary] = []
	var dir: DirAccess = DirAccess.open(CHAR_DIR)
	if dir != null:
		dir.list_dir_begin()
		var fn: String = dir.get_next()
		while not fn.is_empty():
			if not dir.current_is_dir() and fn.ends_with(".json"):
				var data: Dictionary = _read_json(CHAR_DIR + fn)
				if not data.is_empty() and data.has("id"):
					out.append(data)
			fn = dir.get_next()
		dir.list_dir_end()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("last_played", 0)) > int(b.get("last_played", 0))
	)
	return out


static func save_character(data: Dictionary) -> String:
	ensure_dirs()
	var d: Dictionary = data.duplicate(true)
	var cid: String = _sanitize_id(String(d.get("id", "")))
	if cid.is_empty():
		var base_n: String = _sanitize_name(String(d.get("name", "Bjorn")), "Bjorn")
		cid = "%s_%d" % [base_n.to_lower().left(16), int(Time.get_unix_time_from_system()) % 1000000]
	d["schema_version"] = SCHEMA_VERSION
	d["id"] = cid
	d["name"] = _sanitize_name(String(d.get("name", "Bjorn")), "Bjorn")
	d["last_played"] = int(Time.get_unix_time_from_system())
	if _write_json(CHAR_DIR + cid + ".json", d):
		return cid
	return ""


static func load_character(char_id: String) -> Dictionary:
	var cid: String = _sanitize_id(char_id)
	if cid.is_empty():
		return {}
	return _read_json(CHAR_DIR + cid + ".json")


static func delete_character(char_id: String) -> bool:
	var cid: String = _sanitize_id(char_id)
	if cid.is_empty():
		return false
	var path: String = CHAR_DIR + cid + ".json"
	if not FileAccess.file_exists(path):
		return false
	return DirAccess.remove_absolute(path) == OK


## Option A (Valheim-style portable character): persists portable progression (stats, skills,
## inventory) plus an optional per-`world_id` bookmark (pos, respawn bed, fog-of-war, death pin).
static func save_character_progress(char_id: String, progression: Dictionary, world_id: String = "", bookmark: Dictionary = {}) -> bool:
	var cid: String = _sanitize_id(char_id)
	if cid.is_empty():
		return false
	ensure_dirs()
	var data: Dictionary = load_character(cid)
	if data.is_empty():
		if not active_character.is_empty() and _sanitize_id(String(active_character.get("id", ""))) == cid:
			data = active_character.duplicate(true)
		else:
			data = make_default_character("Viking")
			data["id"] = cid
	data["progression"] = progression.duplicate(true)
	var stats_v: Variant = progression.get("stats", {})
	if stats_v is Dictionary:
		data["gear_tier"] = "Lv.%d" % maxi(1, int((stats_v as Dictionary).get("char_level", 1)))
	var bm_map: Dictionary = {}
	if data.get("world_bookmarks", null) is Dictionary:
		bm_map = (data["world_bookmarks"] as Dictionary).duplicate(true)
	if not world_id.is_empty() and not bookmark.is_empty():
		bm_map[world_id] = bookmark.duplicate(true)
	data["world_bookmarks"] = bm_map
	data["last_played"] = int(Time.get_unix_time_from_system())
	var ok: bool = _write_json(CHAR_DIR + cid + ".json", data)
	if ok and cid == _sanitize_id(active_character_id):
		active_character = data.duplicate(true)
	return ok


static func load_character_progress(char_id: String) -> Dictionary:
	var data: Dictionary = load_character(char_id)
	if data.is_empty():
		return {}
	var prog: Variant = data.get("progression", {})
	return prog as Dictionary if prog is Dictionary else {}


static func get_world_bookmark(char_id: String, world_id: String) -> Dictionary:
	if char_id.is_empty() or world_id.is_empty():
		return {}
	var data: Dictionary = load_character(char_id)
	if data.is_empty():
		return {}
	var bms: Variant = data.get("world_bookmarks", {})
	if bms is Dictionary and (bms as Dictionary).has(world_id):
		var entry: Variant = (bms as Dictionary)[world_id]
		if entry is Dictionary:
			return (entry as Dictionary).duplicate(true)
	return {}


static func export_character_json(char_id: String) -> String:
	var data: Dictionary = load_character(char_id)
	if data.is_empty():
		return ""
	return JSON.stringify(data, "\t")


static func import_character_bytes(bytes: PackedByteArray) -> String:
	if bytes.is_empty():
		return ""
	var parsed: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	if not (parsed is Dictionary):
		return ""
	var d: Dictionary = parsed as Dictionary
	if not d.has("name"):
		return ""
	return save_character(d)


static func default_world_modifiers() -> Dictionary:
	return {
		"combat": "Normal",
		"death_penalty": "Normal",
		"resource_rate": "1x",
		"portal_rules": "Normal",
		"raids": "Normal",
	}


static func save_world_meta(world_name: String, seed_text: String, modifiers: Dictionary = {}, day: int = 1, bosses_hung: int = 0) -> bool:
	ensure_dirs()
	var clean_name: String = _sanitize_name(world_name, "Midgard")
	var vweb_path: String = world_dir() + clean_name + ".vweb"
	if FileAccess.file_exists(vweb_path):
		backup_world(clean_name)
	var meta: Dictionary = {
		"schema_version": SCHEMA_VERSION,
		"name": clean_name,
		"seed_text": seed_text.strip_edges() if not seed_text.strip_edges().is_empty() else "ODIN-742",
		"day": maxi(1, day),
		"bosses_hung": clampi(bosses_hung, 0, 8),
		"modifiers": modifiers.duplicate(true) if not modifiers.is_empty() else default_world_modifiers(),
		"last_played": int(Time.get_unix_time_from_system()),
	}
	return _write_json(world_dir() + clean_name + ".meta.json", meta)


static func load_world_meta(world_name: String) -> Dictionary:
	var clean_name: String = _sanitize_name(world_name, "Midgard")
	return _read_json(world_dir() + clean_name + ".meta.json")


static func backup_world(world_name: String) -> bool:
	var clean_name: String = _sanitize_name(world_name, "Midgard")
	var src: String = world_dir() + clean_name + ".vweb"
	var dst: String = world_dir() + clean_name + ".vweb.bak"
	if not FileAccess.file_exists(src):
		var meta_src: String = world_dir() + clean_name + ".meta.json"
		if not FileAccess.file_exists(meta_src):
			return false
		src = meta_src
		dst = meta_src + ".bak"
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(src)
	if bytes.is_empty():
		return false
	var f: FileAccess = FileAccess.open(dst, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bytes)
	f.close()
	return true


static func delete_world(world_name: String) -> bool:
	var clean_name: String = _sanitize_name(world_name, "Midgard")
	var removed: bool = SaveManager.delete_saved_world(clean_name)
	for suffix: String in [".vweb", ".vweb.bak", ".meta.json", ".meta.json.bak"]:
		var p: String = world_dir() + clean_name + suffix
		if FileAccess.file_exists(p):
			if DirAccess.remove_absolute(p) == OK:
				removed = true
	return removed


static func list_world_cards(saved_names: PackedStringArray) -> Array[Dictionary]:
	ensure_dirs()
	var seen: Dictionary = {}
	for wn: String in saved_names:
		seen[wn] = true
	var dir: DirAccess = DirAccess.open(world_dir())
	if dir != null:
		dir.list_dir_begin()
		var fn: String = dir.get_next()
		while not fn.is_empty():
			if not dir.current_is_dir() and fn.ends_with(".meta.json"):
				seen[fn.trim_suffix(".meta.json")] = true
			fn = dir.get_next()
		dir.list_dir_end()

	var cards: Array[Dictionary] = []
	for wn_var: Variant in seen.keys():
		var wn: String = String(wn_var)
		var meta: Dictionary = load_world_meta(wn)
		var sz: int = SaveManager.get_save_size_bytes(wn)
		cards.append({
			"name": wn,
			"seed_text": String(meta.get("seed_text", "ODIN-742")),
			"day": maxi(1, int(meta.get("day", 1))),
			"bosses_hung": clampi(int(meta.get("bosses_hung", 0)), 0, 8),
			"size_bytes": sz,
			"location": SaveManager.get_save_path_display(wn),
			"modifiers": meta.get("modifiers", default_world_modifiers()),
			"last_played": int(meta.get("last_played", 0)),
		})
	cards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("last_played", 0)) > int(b.get("last_played", 0))
	)
	return cards


static func save_last_session(char_id: String, world_name: String) -> bool:
	return _write_json(LAST_SESSION_PATH, {
		"char_id": _sanitize_id(char_id),
		"world_name": _sanitize_name(world_name, "Midgard"),
		"timestamp": int(Time.get_unix_time_from_system()),
	})


static func load_last_session() -> Dictionary:
	return _read_json(LAST_SESSION_PATH)


static func has_valid_continue(saved_worlds: PackedStringArray) -> bool:
	var last: Dictionary = load_last_session()
	var wn: String = String(last.get("world_name", ""))
	if wn.is_empty():
		return false
	if saved_worlds.has(wn):
		return true
	return SaveManager.has_saved_world(wn) or FileAccess.file_exists(world_dir() + wn + ".meta.json")


static func default_settings() -> Dictionary:
	return {
		"general": {
			"language": "", # "" = auto-detect from OS locale (LocaleManager)
		},
		"graphics": {
			"preset": "Medium",
			"render_scale": 1.0,
			"shadows": true,
			"draw_distance": 1.0,
			"fog_enabled": true,
			"fps_cap": 60,
		},
		"audio": {
			"master": 0.85,
			"music": 0.65,
			"sfx": 0.85,
			"ambient": 0.70,
			"muted": false,
		},
		"controls": {
			"mouse_sens": 1.0,
			"invert_y": false,
			"keybinds": {},
		},
		"gameplay": {
			"show_tasks": true,
			"hud_scale": 1.0,
			"cam_shake": 1.0,
		},
	}


static func load_settings() -> Dictionary:
	var out: Dictionary = default_settings()
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(SETTINGS_PATH) != OK:
		return out
	for section: String in SETTINGS_SECTIONS:
		if not cf.has_section(section):
			continue
		var dst: Dictionary = out[section]
		for k: String in cf.get_section_keys(section):
			dst[k] = cf.get_value(section, k, dst.get(k))
	return out


static func save_settings(cfg_data: Dictionary) -> bool:
	var cf: ConfigFile = ConfigFile.new()
	# Load first so unrelated sections ([saves], [multiplayer]) survive a settings save.
	cf.load(SETTINGS_PATH)
	for section: String in SETTINGS_SECTIONS:
		var src: Variant = cfg_data.get(section, {})
		if not (src is Dictionary):
			continue
		var sec_d: Dictionary = src as Dictionary
		for k_var: Variant in sec_d.keys():
			cf.set_value(section, String(k_var), sec_d[k_var])
	return cf.save(SETTINGS_PATH) == OK


static func apply_settings(cfg_data: Dictionary, tree: SceneTree = null) -> void:
	var gen: Dictionary = cfg_data.get("general", {})
	var lang: String = String(gen.get("language", ""))
	if not lang.is_empty():
		LocaleManager.apply_locale(lang, false)
	var gfx: Dictionary = cfg_data.get("graphics", {})
	var aud: Dictionary = cfg_data.get("audio", {})
	var ctl: Dictionary = cfg_data.get("controls", {})
	var gmp: Dictionary = cfg_data.get("gameplay", {})

	var fps_cap: int = int(gfx.get("fps_cap", 60))
	Engine.max_fps = maxi(0, fps_cap)
	if tree != null and tree.root != null:
		var r_scale: float = clampf(float(gfx.get("render_scale", 1.0)), 0.5, 1.0)
		tree.root.scaling_3d_scale = r_scale

	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		var muted: bool = bool(aud.get("muted", false))
		AudioServer.set_bus_mute(master_idx, muted)
		var lin: float = clampf(float(aud.get("master", 0.85)), 0.0, 1.0)
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(maxf(0.0001, lin)))
	for bus_pair: Array in [["Music", "music"], ["SFX", "sfx"], ["Ambient", "ambient"]]:
		var bidx: int = AudioServer.get_bus_index(String(bus_pair[0]))
		if bidx >= 0:
			var blin: float = clampf(float(aud.get(String(bus_pair[1]), 0.8)), 0.0, 1.0)
			AudioServer.set_bus_volume_db(bidx, linear_to_db(maxf(0.0001, blin)))

	mouse_sensitivity = clampf(float(ctl.get("mouse_sens", 1.0)), 0.2, 2.5)
	invert_y = bool(ctl.get("invert_y", false))
	hud_scale = clampf(float(gmp.get("hud_scale", 1.0)), 0.75, 1.25)
	camera_shake_scale = clampf(float(gmp.get("cam_shake", 1.0)), 0.0, 1.5)

	var binds: Variant = ctl.get("keybinds", {})
	if binds is Dictionary:
		for act_var: Variant in (binds as Dictionary).keys():
			var act_name: StringName = StringName(String(act_var))
			var keycode: int = int((binds as Dictionary)[act_var])
			var key_enum: Key = keycode as Key
			if keycode > 0 and InputMap.has_action(act_name) and BrowserShortcutGuard.validate_rebind_key(key_enum, OS.has_feature("web")).is_empty():
				InputMap.action_erase_events(act_name)
				var ev: InputEventKey = InputEventKey.new()
				ev.physical_keycode = key_enum
				InputMap.action_add_event(act_name, ev)


static func save_recent_room(room_code: String, tunnel_url: String) -> void:
	var cf: ConfigFile = ConfigFile.new()
	cf.load(SETTINGS_PATH)
	var rooms: Array = cf.get_value("multiplayer", "recent_rooms", [])
	var entry: Dictionary = {"room": room_code.strip_edges().to_upper(), "url": tunnel_url.strip_edges()}
	for i: int in range(rooms.size() - 1, -1, -1):
		if rooms[i] is Dictionary and String((rooms[i] as Dictionary).get("room", "")) == String(entry["room"]):
			rooms.remove_at(i)
	rooms.push_front(entry)
	while rooms.size() > 6:
		rooms.pop_back()
	cf.set_value("multiplayer", "recent_rooms", rooms)
	cf.save(SETTINGS_PATH)


static func load_recent_rooms() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(SETTINGS_PATH) != OK:
		return out
	var raw: Variant = cf.get_value("multiplayer", "recent_rooms", [])
	if raw is Array:
		for item: Variant in (raw as Array):
			if item is Dictionary:
				out.append(item as Dictionary)
	return out


static func _sanitize_name(raw: String, fallback: String) -> String:
	return SaveNamePolicy.sanitize(raw, fallback)


static func _sanitize_id(raw: String) -> String:
	var out: String = ""
	for i: int in range(raw.strip_edges().length()):
		var ch: String = raw.substr(i, 1)
		if ch.is_valid_identifier() or ch == "_" or ch == "-" or ch.is_valid_int():
			out += ch
	return out.left(48)


static func _write_json(path: String, data: Dictionary) -> bool:
	var tmp: String = path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(tmp, path) == OK


static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}
