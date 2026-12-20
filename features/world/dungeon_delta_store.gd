class_name DungeonDeltaStore
extends RefCounted
## Sparse delta persistence for procedural dungeons inside SaveManager.world_deltas["dungeons"].
## Untouched dungeons create no entry (zero save bytes).


static func _ensure_bucket(dungeon_id: String) -> Dictionary:
	if not SaveManager.world_deltas.has("dungeons"):
		SaveManager.world_deltas["dungeons"] = {}
	var all_d: Dictionary = SaveManager.world_deltas["dungeons"] as Dictionary
	if not all_d.has(dungeon_id):
		all_d[dungeon_id] = {
			"chests": {},
			"opened_doors": [],
			"cleared_blockers": [],
			"killed_spawners": [],
			"taken_cores": [],
		}
	return all_d[dungeon_id] as Dictionary


static func _get_bucket(dungeon_id: String) -> Dictionary:
	var all_d: Dictionary = SaveManager.world_deltas.get("dungeons", {}) as Dictionary
	return all_d.get(dungeon_id, {}) as Dictionary


static func get_chest_items(dungeon_id: String, idx: int) -> Variant:
	var b: Dictionary = _get_bucket(dungeon_id)
	var chests: Dictionary = b.get("chests", {}) as Dictionary
	var key: String = str(idx)
	return chests.get(key, null)


static func set_chest_items(dungeon_id: String, idx: int, items_arr: Array) -> void:
	var b: Dictionary = _ensure_bucket(dungeon_id)
	(b["chests"] as Dictionary)[str(idx)] = items_arr
	SaveManager.has_unsaved_changes = true


static func is_door_opened(dungeon_id: String, idx: int) -> bool:
	return (_get_bucket(dungeon_id).get("opened_doors", []) as Array).has(idx)


static func set_door_opened(dungeon_id: String, idx: int, opened: bool = true) -> void:
	var b: Dictionary = _ensure_bucket(dungeon_id)
	var arr: Array = b["opened_doors"] as Array
	if opened and not arr.has(idx):
		arr.append(idx)
		SaveManager.has_unsaved_changes = true
	elif not opened and arr.has(idx):
		arr.erase(idx)
		SaveManager.has_unsaved_changes = true


static func is_blocker_cleared(dungeon_id: String, idx: int) -> bool:
	return (_get_bucket(dungeon_id).get("cleared_blockers", []) as Array).has(idx)


static func mark_blocker_cleared(dungeon_id: String, idx: int) -> void:
	var b: Dictionary = _ensure_bucket(dungeon_id)
	var arr: Array = b["cleared_blockers"] as Array
	if not arr.has(idx):
		arr.append(idx)
		SaveManager.has_unsaved_changes = true


static func is_spawner_killed(dungeon_id: String, idx: int) -> bool:
	return (_get_bucket(dungeon_id).get("killed_spawners", []) as Array).has(idx)


static func mark_spawner_killed(dungeon_id: String, idx: int) -> void:
	var b: Dictionary = _ensure_bucket(dungeon_id)
	var arr: Array = b["killed_spawners"] as Array
	if not arr.has(idx):
		arr.append(idx)
		SaveManager.has_unsaved_changes = true


static func is_core_taken(dungeon_id: String, idx: int) -> bool:
	return (_get_bucket(dungeon_id).get("taken_cores", []) as Array).has(idx)


static func mark_core_taken(dungeon_id: String, idx: int) -> void:
	var b: Dictionary = _ensure_bucket(dungeon_id)
	var arr: Array = b["taken_cores"] as Array
	if not arr.has(idx):
		arr.append(idx)
		SaveManager.has_unsaved_changes = true
