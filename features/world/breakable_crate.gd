class_name BreakableCrate
extends StaticBody3D
## Destructible material crate/barrel inside ruins (collision layer 1|16, off "build_pieces").

var uid: String = ""
var chunk_key: String = ""
var hp: float = 28.0
var drop_items: Array[StringName] = [&"wood", &"coins"]
var _broken: bool = false


func setup(p_uid: String, p_chunk_key: String, p_drops: Array[StringName], p_hp: float = 28.0) -> void:
	uid = p_uid
	chunk_key = p_chunk_key
	hp = p_hp
	if not p_drops.is_empty():
		drop_items = p_drops.duplicate()


func _ready() -> void:
	collision_layer = 1 | 16
	collision_mask = 0
	var col: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = Vector3(0.85, 0.82, 0.85)
	col.shape = bs
	col.position.y = 0.41
	add_child(col)

	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.85, 0.82, 0.85)
	mi.mesh = bm
	mi.position.y = 0.41
	mi.material_override = PixelMaterialLibrary.get_material(&"ruin_crate_wood", Color(0.56, 0.39, 0.22))
	add_child(mi)


func take_damage(data: DamageData) -> float:
	if _broken or data == null:
		return 0.0
	var dealt: float = maxf(6.0, data.amount)
	hp -= dealt
	ProceduralAudio.play_sfx_3d(&"chop_wood", global_position)
	if hp <= 0.0:
		_broken = true
		if not uid.is_empty() and not chunk_key.is_empty():
			SaveManager.record_harvestable_removed(chunk_key, uid)
		var tree: SceneTree = get_tree()
		if tree != null:
			var pick: StringName = drop_items[absi(hash(uid)) % drop_items.size()]
			var amt: int = 3 if pick in [&"wood", &"core_wood", &"fine_wood", &"stone", &"coins"] else 1
			LootPickup.spawn_synced(tree, pick, amt, global_position + Vector3(0.0, 0.5, 0.0), "%s_drop" % uid, true)
		queue_free()
	return dealt
