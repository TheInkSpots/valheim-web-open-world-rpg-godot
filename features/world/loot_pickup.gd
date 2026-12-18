class_name LootPickup
extends Area3D
## World-dropped item pickup with gentle hover animation and [E] or auto-pickup support.

var item_id: StringName = &"wood"
var amount: int = 1
var _bob_phase: float = 0.0
var _mesh_pivot: Node3D


func _ready() -> void:
	collision_layer = 16 # Layer 5: Interactable
	collision_mask = 0
	_bob_phase = randf() * TAU

	var col_shape: CollisionShape3D = CollisionShape3D.new()
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = 0.65
	col_shape.shape = sphere
	add_child(col_shape)

	_mesh_pivot = Node3D.new()
	add_child(_mesh_pivot)

	var item_data: ItemData = ItemDatabase.get_item(item_id)
	var color: Color = item_data.icon_color if item_data != null else Color(0.9, 0.8, 0.5)

	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.36, 0.36, 0.36)
	mesh_inst.mesh = box
	mesh_inst.material_override = PixelMaterialLibrary.get_material(item_id, color, 0.6, color * 0.25)
	_mesh_pivot.add_child(mesh_inst)


func _process(delta: float) -> void:
	_bob_phase += delta * 2.5
	if _mesh_pivot != null:
		_mesh_pivot.position.y = 0.35 + sin(_bob_phase) * 0.12
		_mesh_pivot.rotate_y(delta * 1.4)


func get_interact_prompt() -> String:
	var data: ItemData = ItemDatabase.get_item(item_id)
	var dname: String = data.display_name if data != null else String(item_id)
	return "[E] Pick up %s x%d" % [dname, amount]


func interact(player: Node) -> void:
	if player.has_method(&"give_item"):
		var added: bool = player.call(&"give_item", item_id, amount)
		if added:
			ProceduralAudio.play_sfx(&"pickup", -10.0)
			queue_free()
