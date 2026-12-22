class_name RuinPart
extends StaticBody3D
## Destructible structural piece of a world-generated ruin (collision layer 1, group "world_ruins").
## NEVER joins "build_pieces" or SaveManager placed_buildings; removals persist in removed_harvestables.

var uid: String = ""
var chunk_key: String = ""
var display_name: String = "Ruin"
var hp: float = 60.0
var max_hp: float = 60.0
var is_stone: bool = false
var recycle_materials: Dictionary = {} # StringName -> int
var _destroyed: bool = false


func setup(p_uid: String, p_chunk_key: String, p_name: String, p_materials: Dictionary, p_hp: float, p_is_stone: bool) -> void:
	uid = p_uid
	chunk_key = p_chunk_key
	display_name = p_name
	recycle_materials = p_materials.duplicate()
	max_hp = p_hp
	hp = p_hp
	is_stone = p_is_stone


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group(&"world_ruins")


func take_damage(data: DamageData) -> float:
	if _destroyed or data == null:
		return 0.0
	var tool_bonus: float = 1.5 if ((is_stone and data.is_pickaxe) or (not is_stone and data.is_chop)) else 1.0
	var dealt: float = maxf(6.0, data.amount * tool_bonus)
	hp -= dealt
	var tree: SceneTree = get_tree()
	if tree != null and tree.current_scene != null:
		DamagePopup3D.spawn(tree.current_scene, global_position + Vector3(0.0, 0.8, 0.0), "%d" % int(round(dealt)), &"normal")
	ProceduralAudio.play_sfx_3d(&"mine_rock" if is_stone else &"chop_wood", global_position, -6.0)
	if hp <= 0.0:
		destroy_and_recycle(null)
	return dealt


func destroy_and_recycle(refund_player: PlayerController = null) -> Dictionary:
	if _destroyed:
		return {}
	_destroyed = true
	var out: Dictionary = recycle_materials.duplicate()
	var tree: SceneTree = get_tree()
	var summary: PackedStringArray = PackedStringArray()
	var idx: int = 0
	for mat_var: Variant in out.keys():
		var mat_id: StringName = StringName(mat_var)
		var amt: int = int(out[mat_var])
		if amt <= 0:
			continue
		summary.append("%s x%d" % [String(mat_id).replace("_", " ").capitalize(), amt])
		var leftover: int = amt
		if refund_player != null and is_instance_valid(refund_player) and refund_player.inventory_component != null:
			var inv: InventoryComponent = refund_player.inventory_component
			var before: int = inv.get_item_count(mat_id)
			inv.add_item(mat_id, amt)
			leftover = maxi(0, amt - (inv.get_item_count(mat_id) - before))
		if leftover > 0 and tree != null:
			var offset: Vector3 = Vector3(float(idx % 3 - 1) * 0.45, 0.6, float(idx / 3) * 0.45)
			LootPickup.spawn_synced(tree, mat_id, leftover, global_position + offset, "ruin_%s_%d" % [uid, idx], true)
		idx += 1

	if not uid.is_empty() and not chunk_key.is_empty():
		SaveManager.record_harvestable_removed(chunk_key, uid)
		NetworkManager.broadcast_world_delta(&"remove_harvestable", {"chunk": chunk_key, "uid": uid})
	ProceduralAudio.play_sfx_3d(&"mine_rock" if is_stone else &"chop_wood", global_position, -4.0)
	if not summary.is_empty():
		EventBus.notification_posted.emit("Recycled %s (%s)" % [display_name, ", ".join(summary)], Color(0.68, 0.94, 0.68))
	queue_free()
	return out
