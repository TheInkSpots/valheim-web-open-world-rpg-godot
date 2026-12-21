class_name WebStorageSaveBackend
extends SaveStorageBackend
## Browser save strategy: JSON payloads in `window.localStorage` under
## `valheim_web_save_<name>` plus a `__index` key. World meta cards stay in the
## IndexedDB-backed `user://worlds/` folder. If localStorage is unavailable (privacy
## mode), it transparently falls back to a DiskSaveBackend on `user://`.

const STORAGE_PREFIX: String = "valheim_web_save_"
const INDEX_KEY: String = "__index"

var _fallback: DiskSaveBackend = null


func _init(meta_dir: String = "user://worlds/") -> void:
	_fallback = DiskSaveBackend.new(meta_dir)


func get_kind() -> StringName:
	return &"web_local_storage"


func _storage() -> JavaScriptObject:
	if not OS.has_feature("web"):
		return null
	return JavaScriptBridge.get_interface("localStorage")


func ensure_ready() -> bool:
	_fallback.ensure_ready()
	return true


func get_root_dir() -> String:
	return _fallback.get_root_dir()


func get_root_display() -> String:
	if _storage() == null:
		return _fallback.get_root_display()
	return "Browser localStorage (%s*)" % STORAGE_PREFIX


func describe_location(save_name: String) -> String:
	if _storage() == null:
		return _fallback.describe_location(save_name)
	return "Browser localStorage > %s%s" % [STORAGE_PREFIX, save_name]


func write_payload(save_name: String, payload: Dictionary) -> bool:
	var storage: JavaScriptObject = _storage()
	if storage == null:
		return _fallback.write_payload(save_name, payload)
	storage.setItem(STORAGE_PREFIX + save_name, JSON.stringify(payload))
	var existing: PackedStringArray = list_saves()
	if not existing.has(save_name):
		existing.append(save_name)
		storage.setItem(STORAGE_PREFIX + INDEX_KEY, JSON.stringify(Array(existing)))
	return true


func read_payload(save_name: String) -> Dictionary:
	var storage: JavaScriptObject = _storage()
	if storage == null:
		return _fallback.read_payload(save_name)
	var raw: Variant = storage.getItem(STORAGE_PREFIX + save_name)
	if raw is String and not String(raw).is_empty():
		var parsed: Variant = JSON.parse_string(String(raw))
		if parsed is Dictionary:
			return parsed as Dictionary
	return {}


func list_saves() -> PackedStringArray:
	var storage: JavaScriptObject = _storage()
	if storage == null:
		return _fallback.list_saves()
	var worlds: PackedStringArray = PackedStringArray()
	var index_raw: Variant = storage.getItem(STORAGE_PREFIX + INDEX_KEY)
	if index_raw is String and not String(index_raw).is_empty():
		var parsed: Variant = JSON.parse_string(String(index_raw))
		if parsed is Array:
			for item: Variant in parsed:
				worlds.append(String(item))
	return worlds


func delete_save(save_name: String) -> bool:
	var storage: JavaScriptObject = _storage()
	if storage == null:
		return _fallback.delete_save(save_name)
	storage.removeItem(STORAGE_PREFIX + save_name)
	var existing: PackedStringArray = list_saves()
	var idx: int = existing.find(save_name)
	if idx < 0:
		return false
	existing.remove_at(idx)
	storage.setItem(STORAGE_PREFIX + INDEX_KEY, JSON.stringify(Array(existing)))
	return true


func get_size_bytes(save_name: String) -> int:
	var storage: JavaScriptObject = _storage()
	if storage == null:
		return _fallback.get_size_bytes(save_name)
	var raw: Variant = storage.getItem(STORAGE_PREFIX + save_name)
	if raw is String:
		return String(raw).to_utf8_buffer().size()
	return 0
