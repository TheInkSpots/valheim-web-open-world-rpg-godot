class_name LootPickup
extends Area3D
## World-dropped item pickup with gentle hover animation and [E] or auto-pickup support.

var item_id: StringName = &"wood"
var amount: int = 1
var loot_uid: String = ""
var _claim_pending: bool = false
var _picked_up: bool = false
var _pickup_delay: float = 0.4
var _bob_phase: float = 0.0
var _mesh_pivot: Node3D


static func spawn_synced(
	tree: SceneTree,
	p_item_id: StringName,
	p_amount: int,
	world_pos: Vector3,
	uid_override: String = "",
	broadcast: bool = true
) -> LootPickup:
	if tree == null:
		return null
	var mgr: Node = tree.get_first_node_in_group(&"loot_manager")
	var final_uid: String = uid_override if not uid_override.is_empty() else "loot_%d_%d" % [Time.get_ticks_msec(), randi() % 100000]
	if mgr != null and mgr.has_method(&"spawn_world_loot"):
		return mgr.call(&"spawn_world_loot", final_uid, p_item_id, p_amount, world_pos, broadcast) as LootPickup
	var parent_node: Node = tree.current_scene
	if parent_node == null:
		return null
	var pickup: LootPickup = LootPickup.new()
	pickup.loot_uid = final_uid
	pickup.item_id = p_item_id
	pickup.amount = p_amount
	parent_node.add_child(pickup)
	pickup.global_position = world_pos
	return pickup


func _ready() -> void:
	add_to_group(&"loot_pickups")
	collision_layer = 16 # Layer 5: Interactable
	collision_mask = 4 # Layer 3: Player (walk-over auto-pickup)
	_bob_phase = randf() * TAU
	body_entered.connect(_on_body_entered)

	var col_shape: CollisionShape3D = CollisionShape3D.new()
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = 0.65
	col_shape.shape = sphere
	add_child(col_shape)

	_mesh_pivot = Node3D.new()
	add_child(_mesh_pivot)

	var item_data: ItemData = ItemDatabase.get_item(item_id)
	var color: Color = item_data.icon_color if item_data != null else Color(0.9, 0.8, 0.5)

	var bag_glb: String = "res://assets/models/items/materials/loot_bag.glb"
	if ResourceLoader.exists(bag_glb):
		var bp: PackedScene = load(bag_glb) as PackedScene
		if bp != null:
			var b_inst: Node3D = bp.instantiate() as Node3D
			VisualRigAdapter.apply_nearest_filter(b_inst, color.lerp(Color.WHITE, 0.45))
			_mesh_pivot.add_child(b_inst)
			return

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
	if _pickup_delay > 0.0:
		_pickup_delay -= delta
		if _pickup_delay <= 0.0 and not _picked_up:
			for b: Node3D in get_overlapping_bodies():
				if b is PlayerController:
					interact(b)
					break


func _on_body_entered(body: Node3D) -> void:
	if _pickup_delay <= 0.0 and not _picked_up and body is PlayerController:
		interact(body)


func get_interact_prompt() -> String:
	var data: ItemData = ItemDatabase.get_item(item_id)
	var fallback: String = data.display_name if data != null else String(item_id)
	var dname: String = LocaleManager.tr_key_or("ITEM_" + String(item_id).to_upper(), fallback)
	return tr("INTERACT_PICKUP_AMT_FMT") % [dname, amount]


func consume_one() -> bool:
	if _picked_up or amount <= 0:
		return false
	amount -= 1
	if amount <= 0:
		_picked_up = true
		if not loot_uid.is_empty():
			NetworkManager.broadcast_world_delta(&"remove_loot", {"uid": loot_uid})
			var mgr: Node = get_tree().get_first_node_in_group(&"loot_manager") if get_tree() != null else null
			if mgr != null and mgr.has_method(&"untrack_world_loot"):
				mgr.call(&"untrack_world_loot", loot_uid)
		queue_free()
	return true


func interact(player: Node) -> void:
	if _picked_up:
		return
	if NetworkManager.is_world_authority():
		if player.has_method(&"give_item"):
			var added: bool = player.call(&"give_item", item_id, amount)
			if added:
				_picked_up = true
				ProceduralAudio.play_sfx(&"pickup", -10.0)
				var data: ItemData = ItemDatabase.get_item(item_id)
				var dname: String = LocaleManager.tr_key_or("ITEM_" + String(item_id).to_upper(), data.display_name if data != null else String(item_id))
				EventBus.item_notification_posted.emit(tr("NOTIFY_PICKED_UP_FMT") % [amount, dname], Color(0.84, 0.96, 0.72), item_id)
				if not loot_uid.is_empty():
					NetworkManager.broadcast_world_delta(&"remove_loot", {"uid": loot_uid})
					var mgr: Node = get_tree().get_first_node_in_group(&"loot_manager")
					if mgr != null and mgr.has_method(&"untrack_world_loot"):
						mgr.call(&"untrack_world_loot", loot_uid)
				queue_free()
	else:
		if _claim_pending or loot_uid.is_empty():
			return
		_claim_pending = true
		NetworkManager.request_pickup_loot(loot_uid)
