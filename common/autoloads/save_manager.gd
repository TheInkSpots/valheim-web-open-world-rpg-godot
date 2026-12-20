extends Node
## SaveManager Autoload: Delta-only procedural world persistence (Seed + deltas + player state).
## Uses binary FileAccess on desktop/IndexedDB (`user://`) and JavaScriptBridge localStorage
## + one-click `.vweb` JSON/base64 export/import on Web builds.

const SAVE_VERSION: int = 1
const SAVE_DIR: String = "user://worlds/"
const WEB_STORAGE_PREFIX: String = "valheim_web_save_"

signal save_completed(world_name: String, success: bool)

var active_world_name: String = "Midgard"
var active_world_seed: int = 133742
var world_deltas: Dictionary = {
	"removed_harvestables": {}, # chunk_key -> Array[String] of harvestable IDs
	"placed_buildings": [], # Array[Dictionary] of build pieces
	"hung_trophies": [], # Array[String] of boss IDs hung at Sacrificial Stones
	"defeated_bosses": [], # Array[String] of boss IDs defeated
	"discovered_zones": {}, # "cx,cz" -> true
	"discovered_boss_altars": {}, # boss_id -> {"x": float, "z": float}
	"gravestones": [], # Array[Dictionary]
	"ships": [], # Array[Dictionary]
	"dungeons": {}, # dungeon_id -> sparse delta Dictionary
	"poi_chests": {}, # chest_uid -> Array[Dictionary]
}
var player_state: Dictionary = {}
var has_unsaved_changes: bool = false


func _ready() -> void:
	if not OS.has_feature("web"):
		DirAccess.make_dir_recursive_absolute(SAVE_DIR)


func start_new_world(world_name: String, seed_input: String) -> int:
	active_world_name = _sanitize_world_name(world_name)
	active_world_seed = hash_seed_string(seed_input)
	world_deltas = {
		"removed_harvestables": {},
		"placed_buildings": [],
		"hung_trophies": [],
		"defeated_bosses": [],
		"discovered_zones": {},
		"discovered_boss_altars": {},
		"gravestones": [],
		"ships": [],
		"dungeons": {},
		"poi_chests": {},
	}
	player_state = {}
	has_unsaved_changes = true
	return active_world_seed


static func hash_seed_string(seed_text: String) -> int:
	var trimmed: String = seed_text.strip_edges()
	if trimmed.is_empty():
		return randi()
	if trimmed.is_valid_int():
		return trimmed.to_int()
	# Deterministic FNV-1a 64-bit inspired hash
	var h: int = 1469598103934665603
	for i: int in range(trimmed.length()):
		h = (h ^ trimmed.unicode_at(i)) * 1099511628211
	return absi(h) & 0x7FFFFFFF


func record_harvestable_removed(chunk_key: String, node_uid: String) -> void:
	var removed_map: Dictionary = world_deltas["removed_harvestables"]
	if not removed_map.has(chunk_key):
		removed_map[chunk_key] = []
	var arr: Array = removed_map[chunk_key]
	if not arr.has(node_uid):
		arr.append(node_uid)
		has_unsaved_changes = true


func is_harvestable_removed(chunk_key: String, node_uid: String) -> bool:
	var removed_map: Dictionary = world_deltas["removed_harvestables"]
	if not removed_map.has(chunk_key):
		return false
	return (removed_map[chunk_key] as Array).has(node_uid)


func record_building_placed(entry: Dictionary) -> void:
	(world_deltas["placed_buildings"] as Array).append(entry)
	has_unsaved_changes = true


func remove_building_by_uid(uid: String) -> void:
	var list: Array = world_deltas["placed_buildings"]
	for i: int in range(list.size() - 1, -1, -1):
		if String(list[i].get("uid", "")) == uid:
			list.remove_at(i)
			has_unsaved_changes = true


func mark_zone_discovered(chunk_coords: Vector2i) -> void:
	var key: String = "%d,%d" % [chunk_coords.x, chunk_coords.y]
	var zones: Dictionary = world_deltas["discovered_zones"]
	if not zones.has(key):
		zones[key] = true
		has_unsaved_changes = true


func is_zone_discovered(chunk_coords: Vector2i) -> bool:
	var key: String = "%d,%d" % [chunk_coords.x, chunk_coords.y]
	return (world_deltas["discovered_zones"] as Dictionary).has(key)


func mark_boss_defeated(boss_id: StringName) -> void:
	var arr: Array = world_deltas["defeated_bosses"]
	var s: String = String(boss_id)
	if not arr.has(s):
		arr.append(s)
		has_unsaved_changes = true


func mark_trophy_hung(boss_id: StringName) -> void:
	var arr: Array = world_deltas["hung_trophies"]
	var s: String = String(boss_id)
	if not arr.has(s):
		arr.append(s)
		has_unsaved_changes = true


func is_trophy_hung(boss_id: StringName) -> bool:
	return (world_deltas["hung_trophies"] as Array).has(String(boss_id))


func discover_boss_altar(boss_id: StringName, world_pos: Vector3) -> void:
	var map: Dictionary = world_deltas["discovered_boss_altars"]
	map[String(boss_id)] = {"x": world_pos.x, "z": world_pos.z}
	has_unsaved_changes = true


func record_ship_spawned(entry: Dictionary) -> void:
	var ships: Array = world_deltas["ships"]
	var uid: String = String(entry.get("uid", ""))
	if uid.is_empty():
		return
	for i: int in range(ships.size()):
		if ships[i] is Dictionary and String((ships[i] as Dictionary).get("uid", "")) == uid:
			ships[i] = entry.duplicate(true)
			has_unsaved_changes = true
			return
	ships.append(entry.duplicate(true))
	has_unsaved_changes = true


func update_ship_transform(uid: String, pos: Vector3, rot_y: float) -> void:
	var ships: Array = world_deltas["ships"]
	for i: int in range(ships.size()):
		if ships[i] is Dictionary and String((ships[i] as Dictionary).get("uid", "")) == uid:
			var entry: Dictionary = ships[i] as Dictionary
			entry["pos"] = [pos.x, pos.y, pos.z]
			entry["rot_y"] = rot_y
			has_unsaved_changes = true
			return


func build_save_payload(current_player_state: Dictionary) -> Dictionary:
	player_state = current_player_state.duplicate(true)
	return {
		"version": SAVE_VERSION,
		"world_name": active_world_name,
		"world_seed": active_world_seed,
		"clock": WorldClock.serialize(),
		"deltas": world_deltas.duplicate(true),
		"player": player_state.duplicate(true),
		"timestamp": Time.get_unix_time_from_system(),
	}


func save_world(current_player_state: Dictionary) -> bool:
	var payload: Dictionary = build_save_payload(current_player_state)
	var success: bool = false

	if OS.has_feature("web"):
		success = _save_to_web_storage(active_world_name, payload)
	else:
		success = _save_to_disk(active_world_name, payload)

	if success:
		has_unsaved_changes = false
	save_completed.emit(active_world_name, success)
	return success


func load_world(world_name: String) -> bool:
	var clean_name: String = _sanitize_world_name(world_name)
	var payload: Dictionary = {}
	if OS.has_feature("web"):
		payload = _load_from_web_storage(clean_name)
	else:
		payload = _load_from_disk(clean_name)

	if payload.is_empty():
		return false
	return apply_save_payload(payload)


func apply_save_payload(payload: Dictionary) -> bool:
	if not payload.has("world_seed"):
		return false
	active_world_name = _sanitize_world_name(String(payload.get("world_name", "Midgard")))
	active_world_seed = int(payload.get("world_seed", 133742))

	var loaded_deltas: Dictionary = payload.get("deltas", {})
	world_deltas = {
		"removed_harvestables": loaded_deltas.get("removed_harvestables", {}),
		"placed_buildings": loaded_deltas.get("placed_buildings", []),
		"hung_trophies": loaded_deltas.get("hung_trophies", []),
		"defeated_bosses": loaded_deltas.get("defeated_bosses", []),
		"discovered_zones": loaded_deltas.get("discovered_zones", {}),
		"discovered_boss_altars": loaded_deltas.get("discovered_boss_altars", {}),
		"gravestones": loaded_deltas.get("gravestones", []),
		"ships": loaded_deltas.get("ships", []),
		"dungeons": loaded_deltas.get("dungeons", {}),
		"poi_chests": loaded_deltas.get("poi_chests", {}),
	}
	player_state = payload.get("player", {})
	if payload.has("clock"):
		WorldClock.deserialize(payload["clock"])
	has_unsaved_changes = false
	return true


func list_saved_worlds() -> PackedStringArray:
	var worlds: PackedStringArray = PackedStringArray()
	if OS.has_feature("web"):
		var storage: JavaScriptObject = JavaScriptBridge.get_interface("localStorage")
		if storage:
			var index_raw: Variant = storage.getItem(WEB_STORAGE_PREFIX + "__index")
			if index_raw is String and not String(index_raw).is_empty():
				var parsed: Variant = JSON.parse_string(String(index_raw))
				if parsed is Array:
					for item: Variant in parsed:
						worlds.append(String(item))
		return worlds

	var dir: DirAccess = DirAccess.open(SAVE_DIR)
	if dir == null:
		return worlds
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.ends_with(".vweb"):
			worlds.append(fname.get_basename())
		fname = dir.get_next()
	dir.list_dir_end()
	return worlds


func export_vweb_json(current_player_state: Dictionary) -> String:
	var payload: Dictionary = build_save_payload(current_player_state)
	return JSON.stringify(payload, "\t")


func import_vweb_json(json_text: String) -> bool:
	var parsed: Variant = JSON.parse_string(json_text)
	if not (parsed is Dictionary):
		return false
	return apply_save_payload(parsed as Dictionary)


func _save_to_disk(world_name: String, payload: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var path: String = SAVE_DIR + world_name + ".vweb"
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: failed to open save file for writing: " + path)
		return false
	file.store_var(payload, false)
	file.close()
	return true


func _load_from_disk(world_name: String) -> Dictionary:
	var path: String = SAVE_DIR + world_name + ".vweb"
	if not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var data: Variant = file.get_var(false)
	file.close()
	if data is Dictionary:
		return data as Dictionary
	return {}


func _save_to_web_storage(world_name: String, payload: Dictionary) -> bool:
	var storage: JavaScriptObject = JavaScriptBridge.get_interface("localStorage")
	if storage == null:
		return _save_to_disk(world_name, payload)
	var encoded: String = JSON.stringify(payload)
	storage.setItem(WEB_STORAGE_PREFIX + world_name, encoded)
	var existing: Array = Array(list_saved_worlds())
	if not existing.has(world_name):
		existing.append(world_name)
		storage.setItem(WEB_STORAGE_PREFIX + "__index", JSON.stringify(existing))
	return true


func _load_from_web_storage(world_name: String) -> Dictionary:
	var storage: JavaScriptObject = JavaScriptBridge.get_interface("localStorage")
	if storage == null:
		return _load_from_disk(world_name)
	var raw: Variant = storage.getItem(WEB_STORAGE_PREFIX + world_name)
	if raw is String and not String(raw).is_empty():
		var parsed: Variant = JSON.parse_string(String(raw))
		if parsed is Dictionary:
			return parsed as Dictionary
	return {}


func _sanitize_world_name(raw: String) -> String:
	var cleaned: String = raw.strip_edges()
	var out: String = ""
	for i: int in range(cleaned.length()):
		var ch: String = cleaned.substr(i, 1)
		if ch.is_valid_identifier() or ch == "-" or ch == " " or ch.is_valid_int():
			out += ch
	out = out.strip_edges().replace(" ", "_")
	return "Midgard" if out.is_empty() else out.left(32)
