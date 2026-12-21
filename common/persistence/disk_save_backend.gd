class_name DiskSaveBackend
extends SaveStorageBackend
## Desktop / headless save strategy: binary `store_var` files in a configurable folder
## (default `user://worlds/`, or any absolute folder the player picks in Save As).
## Writes are atomic (`<name>.vweb.tmp` -> rename) so a crash mid-save never corrupts
## the previous good save.

var root_dir: String = "user://worlds/"


func _init(dir: String = "user://worlds/") -> void:
	root_dir = normalize_dir(dir)


static func normalize_dir(dir: String) -> String:
	var d: String = dir.strip_edges().replace("\\", "/")
	if d.is_empty():
		d = "user://worlds/"
	if not d.ends_with("/"):
		d += "/"
	return d


func get_kind() -> StringName:
	return &"disk"


func ensure_ready() -> bool:
	if DirAccess.dir_exists_absolute(root_dir):
		return true
	return DirAccess.make_dir_recursive_absolute(root_dir) == OK


func get_root_dir() -> String:
	return root_dir


func get_root_display() -> String:
	return ProjectSettings.globalize_path(root_dir)


func path_for(save_name: String) -> String:
	return root_dir + save_name + FILE_EXT


func describe_location(save_name: String) -> String:
	return ProjectSettings.globalize_path(path_for(save_name))


func supports_custom_location() -> bool:
	return true


func write_payload(save_name: String, payload: Dictionary) -> bool:
	if not ensure_ready():
		push_error("DiskSaveBackend: save folder is not writable: " + root_dir)
		return false
	var final_path: String = path_for(save_name)
	var tmp_path: String = final_path + ".tmp"
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_error("DiskSaveBackend: failed to open save file for writing: " + tmp_path)
		return false
	file.store_var(payload, false)
	file.close()
	if FileAccess.file_exists(final_path):
		DirAccess.remove_absolute(final_path)
	if DirAccess.rename_absolute(tmp_path, final_path) != OK:
		push_error("DiskSaveBackend: failed to finalize save: " + final_path)
		return false
	return true


func read_payload(save_name: String) -> Dictionary:
	var path: String = path_for(save_name)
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


func list_saves() -> PackedStringArray:
	var worlds: PackedStringArray = PackedStringArray()
	var dir: DirAccess = DirAccess.open(root_dir)
	if dir == null:
		return worlds
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.ends_with(FILE_EXT):
			worlds.append(fname.trim_suffix(FILE_EXT))
		fname = dir.get_next()
	dir.list_dir_end()
	return worlds


func has_save(save_name: String) -> bool:
	return FileAccess.file_exists(path_for(save_name))


func delete_save(save_name: String) -> bool:
	var path: String = path_for(save_name)
	if not FileAccess.file_exists(path):
		return false
	return DirAccess.remove_absolute(path) == OK


func get_size_bytes(save_name: String) -> int:
	var path: String = path_for(save_name)
	if not FileAccess.file_exists(path):
		return 0
	var rf: FileAccess = FileAccess.open(path, FileAccess.READ)
	if rf == null:
		return 0
	var sz: int = int(rf.get_length())
	rf.close()
	return sz


## Copies every save, meta card and backup into `target_dir` (non-destructive migration
## used when the player moves their save location). Returns the number of files copied.
func copy_all_to(target_dir: String) -> int:
	var dst_root: String = normalize_dir(target_dir)
	if DirAccess.make_dir_recursive_absolute(dst_root) != OK and not DirAccess.dir_exists_absolute(dst_root):
		return 0
	var dir: DirAccess = DirAccess.open(root_dir)
	if dir == null:
		return 0
	var copied: int = 0
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while not fname.is_empty():
		var is_save_file: bool = fname.ends_with(FILE_EXT) or fname.ends_with(".meta.json") or fname.ends_with(".bak")
		if not dir.current_is_dir() and is_save_file and not FileAccess.file_exists(dst_root + fname):
			if DirAccess.copy_absolute(root_dir + fname, dst_root + fname) == OK:
				copied += 1
		fname = dir.get_next()
	dir.list_dir_end()
	return copied
