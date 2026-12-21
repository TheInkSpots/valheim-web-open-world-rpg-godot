class_name SaveStorageBackend
extends RefCounted
## Strategy interface for where world saves physically live.
## SaveManager talks only to this API, so desktop disk folders, browser localStorage,
## a temp folder in tests, or a future dedicated-server DB are all swappable without
## touching gameplay code (Strategy + Repository pattern, see doc/design/refactor_v8.md).

const FILE_EXT: String = ".vweb"


## Short machine id of the backend (`&"disk"`, `&"web_local_storage"`).
func get_kind() -> StringName:
	return &"abstract"


## Create folders / probe storage. Returns false if the location is unusable.
func ensure_ready() -> bool:
	return false


## Directory that also hosts `<name>.meta.json` cards and `.bak` backups.
func get_root_dir() -> String:
	return "user://worlds/"


## Human-readable location shown in the UI (absolute OS path or browser storage key).
func get_root_display() -> String:
	return get_root_dir()


func describe_location(_save_name: String) -> String:
	return ""


func write_payload(_save_name: String, _payload: Dictionary) -> bool:
	return false


func read_payload(_save_name: String) -> Dictionary:
	return {}


func list_saves() -> PackedStringArray:
	return PackedStringArray()


func has_save(save_name: String) -> bool:
	return list_saves().has(save_name)


func delete_save(_save_name: String) -> bool:
	return false


func get_size_bytes(_save_name: String) -> int:
	return 0


## Whether the player may pick a different folder for this backend.
func supports_custom_location() -> bool:
	return false
