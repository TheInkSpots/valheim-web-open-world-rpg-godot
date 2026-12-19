class_name Gravestone
extends StaticBody3D
## Dropped upon player death holding all dropped inventory items until retrieved.

var owner_name: String = "Viking"
var stored_items: Array[Dictionary] = [] # [{"id": StringName, "amount": int}]


func _ready() -> void:
	collision_layer = 16
	collision_mask = 0

	var col: CollisionShape3D = CollisionShape3D.new()
	var box_s: BoxShape3D = BoxShape3D.new()
	box_s.size = Vector3(0.9, 1.5, 0.5)
	col.shape = box_s
	col.position.y = 0.75
	add_child(col)

	var gs_glb: String = "res://assets/models/world/altars/gravestone.glb"
	if ResourceLoader.exists(gs_glb):
		var gp: PackedScene = load(gs_glb) as PackedScene
		if gp != null:
			var g_inst: Node3D = gp.instantiate() as Node3D
			VisualRigAdapter.apply_nearest_filter(g_inst)
			add_child(g_inst)
			return

	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.85, 1.45, 0.42)
	mesh_inst.mesh = bm
	mesh_inst.position.y = 0.72
	mesh_inst.material_override = PixelMaterialLibrary.get_material(&"gravestone", Color(0.44, 0.46, 0.52), 0.85, Color(0.28, 0.68, 0.95) * 0.4)
	add_child(mesh_inst)


func get_interact_prompt() -> String:
	return "[E] Retrieve %s's Gravestone (%d stacks)" % [owner_name, stored_items.size()]


func interact(player: Node) -> void:
	if not player.has_method(&"give_item"):
		return
	var remaining: Array[Dictionary] = []
	for entry: Dictionary in stored_items:
		var ok: bool = player.call(&"give_item", StringName(entry["id"]), int(entry["amount"]))
		if not ok:
			remaining.append(entry)
	stored_items = remaining
	ProceduralAudio.play_sfx(&"pickup", -6.0)
	if stored_items.is_empty():
		EventBus.notification_posted.emit("Recovered all items from Gravestone!", Color(0.55, 0.92, 0.65))
		queue_free()
	else:
		EventBus.notification_posted.emit("Inventory full — %d stacks remain in Gravestone." % stored_items.size(), Color(0.95, 0.75, 0.30))
