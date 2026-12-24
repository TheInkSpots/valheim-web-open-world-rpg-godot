extends Node
## SaveManager Autoload: Delta-only procedural world persistence (Seed + deltas + player state).
## Storage is delegated to a pluggable `SaveStorageBackend` strategy:
## - Desktop: `DiskSaveBackend` (atomic binary `.vweb` files in a player-chosen folder,
##   default `user://worlds/`, persisted in `user://settings.cfg [saves] directory`).
## - Web: `WebStorageSaveBackend` (localStorage JSON) + `.vweb` JSON download/export.
## V8 adds named saves (`save_world_as`) and save-location management.

const SAVE_VERSION: int = 2
const SAVE_DIR: String = "user://worlds/"
const WEB_STORAGE_PREFIX: String = WebStorageSaveBackend.STORAGE_PREFIX
const SETTINGS_PATH: String = "user://settings.cfg"

signal save_completed(world_name: String, success: bool)
signal save_location_changed(display_path: String)

var storage: SaveStorageBackend = null
var last_save_location: String = ""

var active_world_name: String = "Midgard"
var active_world_seed: int = 133742
var active_world_id: String = ""
var active_save_epoch: int = 0
var world_deltas: Dictionary = {
	"removed_harvestables": {}, # chunk_key -> Array[String] of harvestable IDs
	"harvestable_regrow_at": {}, # chunk_key -> { node_uid: float (world_seconds) }
	"placed_buildings": [], # Array[Dictionary] of build pieces
	"hung_trophies": [], # Array[String] of boss IDs hung at Sacrificial Stones
	"defeated_bosses": [], # Array[String] of boss IDs defeated
	"discovered_zones": {}, # "cx,cz" -> true
	"discovered_boss_altars": {}, # boss_id -> {"x": float, "z": float}
	"gravestones": [], # Array[Dictionary]
	"ships": [], # Array[Dictionary]
	"dungeons": {}, # dungeon_id -> sparse delta Dictionary
	"poi_chests": {}, # chest_uid -> Array[Dictionary]
	"last_death_pos": [], # [x, y, z] of player's most recent death
}
var player_state: Dictionary = {}
var has_unsaved_changes: bool = false


func _ready() -> void:
	if storage == null:
		storage = _create_default_backend()
	if not storage.ensure_ready() and storage.get_kind() == &"disk":
		push_warning("SaveManager: configured save folder unusable, falling back to %s" % SAVE_DIR)
		storage = DiskSaveBackend.new(SAVE_DIR)
		storage.ensure_ready()


func _create_default_backend() -> SaveStorageBackend:
	if OS.has_feature("web"):
		return WebStorageSaveBackend.new(SAVE_DIR)
	return DiskSaveBackend.new(_load_configured_directory())


## Dependency injection hook (tests, future dedicated-server DB backend).
func set_storage_backend(backend: SaveStorageBackend) -> void:
	if backend == null:
		return
	storage = backend
	storage.ensure_ready()
	save_location_changed.emit(storage.get_root_display())


# --- Save location -------------------------------------------------------------------

func supports_custom_location() -> bool:
	return storage != null and storage.supports_custom_location() and not OS.has_feature("web")


## Folder (Godot path) where `.vweb`, `.meta.json` and `.bak` files live.
func get_save_directory() -> String:
	return storage.get_root_dir() if storage != null else SAVE_DIR


## Absolute OS folder (desktop) or browser storage description (web) for the UI.
func get_save_directory_display() -> String:
	return storage.get_root_display() if storage != null else ProjectSettings.globalize_path(SAVE_DIR)


## Where the given (or active) world is / will be written.
func get_save_path_display(world_name: String = "") -> String:
	var wn: String = active_world_name if world_name.is_empty() else _sanitize_world_name(world_name)
	return storage.describe_location(wn) if storage != null else ""


func get_save_size_bytes(world_name: String) -> int:
	return storage.get_size_bytes(_sanitize_world_name(world_name)) if storage != null else 0


## Moves future saves to `new_dir` (desktop only). Existing saves are copied, never deleted.
## Returns "" on success or a translation key describing the error.
func set_save_directory(new_dir: String, migrate_existing: bool = true, persist: bool = true) -> String:
	if not supports_custom_location():
		return "SAVE_ERR_LOCATION_UNSUPPORTED"
	var target: String = DiskSaveBackend.normalize_dir(new_dir)
	if target == get_save_directory():
		return ""
	var candidate: DiskSaveBackend = DiskSaveBackend.new(target)
	if not candidate.ensure_ready() or not _probe_writable(target):
		return "SAVE_ERR_LOCATION_NOT_WRITABLE"
	if migrate_existing and storage is DiskSaveBackend:
		(storage as DiskSaveBackend).copy_all_to(target)
	storage = candidate
	if persist:
		_persist_configured_directory(target)
	save_location_changed.emit(storage.get_root_display())
	return ""


func reset_save_directory() -> String:
	return set_save_directory(SAVE_DIR, true, true)


func open_save_folder() -> bool:
	if OS.has_feature("web") or storage == null:
		return false
	return OS.shell_open(ProjectSettings.globalize_path(storage.get_root_dir())) == OK


## Web: triggers a browser download of the active world as `<name>.vweb` JSON.
func download_save_file(current_player_state: Dictionary) -> bool:
	if not OS.has_feature("web"):
		return false
	var json_text: String = export_vweb_json(current_player_state)
	JavaScriptBridge.download_buffer(json_text.to_utf8_buffer(), active_world_name + ".vweb", "application/json")
	return true


func _probe_writable(dir: String) -> bool:
	var probe: String = dir + ".write_probe"
	var f: FileAccess = FileAccess.open(probe, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string("ok")
	f.close()
	DirAccess.remove_absolute(probe)
	return true


func _load_configured_directory() -> String:
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(SETTINGS_PATH) != OK:
		return SAVE_DIR
	var d: String = String(cf.get_value("saves", "directory", SAVE_DIR))
	return SAVE_DIR if d.strip_edges().is_empty() else d


func _persist_configured_directory(dir: String) -> void:
	var cf: ConfigFile = ConfigFile.new()
	cf.load(SETTINGS_PATH)
	cf.set_value("saves", "directory", dir)
	cf.save(SETTINGS_PATH)


# --- World lifecycle -----------------------------------------------------------------

static func generate_uuid() -> String:
	var b: PackedByteArray = PackedByteArray()
	var crypto: Crypto = Crypto.new()
	if crypto != null:
		b = crypto.generate_random_bytes(16)
	if b.size() != 16:
		b.resize(16)
		for i: int in range(16):
			b[i] = randi() & 0xFF
	b[6] = (b[6] & 0x0F) | 0x40 # UUID v4
	b[8] = (b[8] & 0x3F) | 0x80 # RFC 4122 variant
	var h: String = b.hex_encode()
	return "%s-%s-%s-%s-%s" % [h.substr(0, 8), h.substr(8, 4), h.substr(12, 4), h.substr(16, 4), h.substr(20, 12)]


func start_new_world(world_name: String, seed_input: String) -> int:
	active_world_name = _sanitize_world_name(world_name)
	active_world_seed = hash_seed_string(seed_input)
	active_world_id = generate_uuid()
	active_save_epoch = 0
	world_deltas = {
		"removed_harvestables": {},
		"harvestable_regrow_at": {},
		"placed_buildings": [],
		"hung_trophies": [],
		"defeated_bosses": [],
		"discovered_zones": {},
		"discovered_boss_altars": {},
		"gravestones": [],
		"ships": [],
		"dungeons": {},
		"poi_chests": {},
		"last_death_pos": [],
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


func record_harvestable_removed(chunk_key: String, node_uid: String, regrow_seconds: float = -1.0) -> void:
	var removed_map: Dictionary = world_deltas["removed_harvestables"]
	if not removed_map.has(chunk_key):
		removed_map[chunk_key] = []
	var arr: Array = removed_map[chunk_key]
	if not arr.has(node_uid):
		arr.append(node_uid)
		has_unsaved_changes = true
	if regrow_seconds > 0.0:
		set_harvestable_regrow_at(chunk_key, node_uid, WorldClock.get_total_world_seconds() + regrow_seconds)
	else:
		var regrow_map: Dictionary = world_deltas.get("harvestable_regrow_at", {}) as Dictionary
		if regrow_map.has(chunk_key):
			(regrow_map[chunk_key] as Dictionary).erase(node_uid)
			if (regrow_map[chunk_key] as Dictionary).is_empty():
				regrow_map.erase(chunk_key)


func set_harvestable_regrow_at(chunk_key: String, node_uid: String, regrow_at: float) -> void:
	if not world_deltas.has("harvestable_regrow_at"):
		world_deltas["harvestable_regrow_at"] = {}
	var regrow_map: Dictionary = world_deltas["harvestable_regrow_at"] as Dictionary
	if not regrow_map.has(chunk_key):
		regrow_map[chunk_key] = {}
	(regrow_map[chunk_key] as Dictionary)[node_uid] = regrow_at
	has_unsaved_changes = true


func is_harvestable_removed(chunk_key: String, node_uid: String) -> bool:
	var removed_map: Dictionary = world_deltas["removed_harvestables"]
	if not removed_map.has(chunk_key):
		return false
	if not (removed_map[chunk_key] as Array).has(node_uid):
		return false
	var regrow_map: Dictionary = world_deltas.get("harvestable_regrow_at", {}) as Dictionary
	if regrow_map.has(chunk_key):
		var cmap: Dictionary = regrow_map[chunk_key] as Dictionary
		if cmap.has(node_uid) and WorldClock.get_total_world_seconds() >= float(cmap[node_uid]):
			cmap.erase(node_uid)
			if cmap.is_empty():
				regrow_map.erase(chunk_key)
			(removed_map[chunk_key] as Array).erase(node_uid)
			if (removed_map[chunk_key] as Array).is_empty():
				removed_map.erase(chunk_key)
			has_unsaved_changes = true
			return false
	return true


func pop_regrown_harvestables(chunk_key: String, now_world_seconds: float) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var regrow_map: Dictionary = world_deltas.get("harvestable_regrow_at", {}) as Dictionary
	if not regrow_map.has(chunk_key):
		return out
	var cmap: Dictionary = regrow_map[chunk_key] as Dictionary
	for uid_var: Variant in cmap.keys():
		if now_world_seconds >= float(cmap[uid_var]):
			out.append(String(uid_var))
	if out.is_empty():
		return out
	var removed_map: Dictionary = world_deltas["removed_harvestables"] as Dictionary
	for uid: String in out:
		cmap.erase(uid)
		if removed_map.has(chunk_key):
			(removed_map[chunk_key] as Array).erase(uid)
	if cmap.is_empty():
		regrow_map.erase(chunk_key)
	if removed_map.has(chunk_key) and (removed_map[chunk_key] as Array).is_empty():
		removed_map.erase(chunk_key)
	has_unsaved_changes = true
	return out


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


func set_last_death_position(pos: Vector3) -> void:
	world_deltas["last_death_pos"] = [pos.x, pos.y, pos.z]
	has_unsaved_changes = true


func has_last_death_position() -> bool:
	var arr: Variant = world_deltas.get("last_death_pos", [])
	return arr is Array and (arr as Array).size() == 3


func get_last_death_position() -> Vector3:
	if not has_last_death_position():
		return Vector3.ZERO
	var a: Array = world_deltas["last_death_pos"] as Array
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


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


func build_save_payload(current_player_state: Dictionary, epoch_override: int = -1) -> Dictionary:
	player_state = current_player_state.duplicate(true)
	if active_world_id.is_empty():
		active_world_id = generate_uuid()
	var epoch: int = epoch_override if epoch_override >= 0 else active_save_epoch
	return {
		"version": SAVE_VERSION,
		"world_id": active_world_id,
		"save_epoch": epoch,
		"world_name": active_world_name,
		"world_seed": active_world_seed,
		"clock": WorldClock.serialize(),
		"deltas": world_deltas.duplicate(true),
		"player": player_state.duplicate(true),
		"timestamp": Time.get_unix_time_from_system(),
	}


func save_world(current_player_state: Dictionary) -> bool:
	var next_epoch: int = active_save_epoch + 1
	var payload: Dictionary = build_save_payload(current_player_state, next_epoch)
	var success: bool = storage != null and storage.write_payload(active_world_name, payload)
	if success:
		active_save_epoch = next_epoch
		has_unsaved_changes = false
		last_save_location = storage.describe_location(active_world_name)
	save_completed.emit(active_world_name, success)
	EventBus.world_saved.emit(active_world_name, last_save_location, success)
	return success


## "Save As": re-labels the active world under `save_name` and writes it there.
## Future autosaves continue into the new name. Returns false on empty/failed writes.
func save_world_as(save_name: String, current_player_state: Dictionary) -> bool:
	var clean: String = _sanitize_world_name(save_name)
	var previous: String = active_world_name
	active_world_name = clean
	var ok: bool = save_world(current_player_state)
	if not ok:
		active_world_name = previous
	return ok


func has_saved_world(world_name: String) -> bool:
	return storage != null and storage.has_save(_sanitize_world_name(world_name))


func delete_saved_world(world_name: String) -> bool:
	return storage != null and storage.delete_save(_sanitize_world_name(world_name))


func load_world(world_name: String) -> bool:
	var clean_name: String = _sanitize_world_name(world_name)
	var payload: Dictionary = storage.read_payload(clean_name) if storage != null else {}
	if payload.is_empty():
		return false
	return apply_save_payload(payload)


func apply_save_payload(payload: Dictionary) -> bool:
	if not payload.has("world_seed"):
		return false
	var ver: int = int(payload.get("version", 1))
	if ver > SAVE_VERSION:
		push_warning("SaveManager: refusing save from newer schema version %d (supported <= %d)" % [ver, SAVE_VERSION])
		return false
	active_world_name = _sanitize_world_name(String(payload.get("world_name", "Midgard")))
	active_world_seed = int(payload.get("world_seed", 133742))
	var wid: String = String(payload.get("world_id", "")).strip_edges()
	if wid.is_empty():
		wid = "legacy_%s_%d" % [active_world_name.to_lower(), active_world_seed]
	active_world_id = wid
	active_save_epoch = maxi(0, int(payload.get("save_epoch", 0)))

	var loaded_deltas: Dictionary = payload.get("deltas", {})
	world_deltas = {
		"removed_harvestables": loaded_deltas.get("removed_harvestables", {}),
		"harvestable_regrow_at": loaded_deltas.get("harvestable_regrow_at", {}),
		"placed_buildings": loaded_deltas.get("placed_buildings", []),
		"hung_trophies": loaded_deltas.get("hung_trophies", []),
		"defeated_bosses": loaded_deltas.get("defeated_bosses", []),
		"discovered_zones": loaded_deltas.get("discovered_zones", {}),
		"discovered_boss_altars": loaded_deltas.get("discovered_boss_altars", {}),
		"gravestones": loaded_deltas.get("gravestones", []),
		"ships": loaded_deltas.get("ships", []),
		"dungeons": loaded_deltas.get("dungeons", {}),
		"poi_chests": loaded_deltas.get("poi_chests", {}),
		"last_death_pos": loaded_deltas.get("last_death_pos", []),
	}
	player_state = payload.get("player", {})
	if payload.has("clock"):
		WorldClock.deserialize(payload["clock"])
	has_unsaved_changes = false
	return true


func list_saved_worlds() -> PackedStringArray:
	return storage.list_saves() if storage != null else PackedStringArray()


func export_vweb_json(current_player_state: Dictionary) -> String:
	var payload: Dictionary = build_save_payload(current_player_state)
	return JSON.stringify(payload, "\t")


func import_vweb_json(json_text: String) -> bool:
	var parsed: Variant = JSON.parse_string(json_text)
	if not (parsed is Dictionary):
		return false
	return apply_save_payload(parsed as Dictionary)


## Imports a `.vweb` save from raw bytes (accepts both JSON text and Godot binary `store_var` `.vweb`),
## applies it, and persists it into the active storage backend so it appears in saved worlds lists.
func import_vweb_bytes(bytes: PackedByteArray) -> bool:
	if bytes.is_empty():
		return false
	var payload: Dictionary = {}
	var first_idx: int = 0
	while first_idx < bytes.size() and bytes[first_idx] in [32, 9, 10, 13]:
		first_idx += 1
	if first_idx < bytes.size() and bytes[first_idx] == 123: # '{' JSON object
		var text: String = bytes.get_string_from_utf8()
		var parsed: Variant = JSON.parse_string(text)
		if parsed is Dictionary:
			payload = parsed as Dictionary
	if payload.is_empty() and bytes.size() > 4:
		var spb: StreamPeerBuffer = StreamPeerBuffer.new()
		spb.data_array = bytes.slice(0, 4)
		var decl_len: int = spb.get_u32()
		if decl_len == bytes.size() - 4:
			var raw_val: Variant = bytes_to_var(bytes.slice(4))
			if raw_val is Dictionary:
				payload = raw_val as Dictionary
	if payload.is_empty() or not payload.has("world_seed"):
		return false
	if not apply_save_payload(payload):
		return false
	return save_world(player_state)


## Imports a `.vweb` / `.json` save file from disk (supports both JSON text and binary `store_var`),
## applies it, and persists it into the active storage backend.
func import_vweb_file(path: String) -> bool:
	if path.is_empty() or not FileAccess.file_exists(path):
		return false
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	return import_vweb_bytes(bytes)


func _sanitize_world_name(raw: String) -> String:
	return SaveNamePolicy.sanitize(raw, "Midgard")
