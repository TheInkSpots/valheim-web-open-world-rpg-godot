class_name BuildPiece
extends StaticBody3D
## Player-built structural piece with Valheim Structural Integrity support graph,
## color-coded stability (Blue -> Green -> Yellow -> Orange -> Dark Red -> Collapse),
## comfort contribution, Crafting Station radius, Bed respawn, Portal travel, and Campfire smoke.

var uid: String = ""
var piece_id: StringName = &"wood_wall"
var piece_data: BuildPieceData
var current_hp: float = 200.0
var is_grounded: bool = false
var support_value: float = 100.0
var provides_station: StringName = &""
var comfort_bonus: int = 0
var comfort_group: StringName = &""
var fire_lit: bool = true

var _mesh_inst: MeshInstance3D
var _flame_mesh: MeshInstance3D
var _smoke_timer: float = 0.0
var _collapse_timer: float = -1.0


func setup(p_uid: String, p_data: BuildPieceData) -> void:
	uid = p_uid
	piece_data = p_data
	piece_id = p_data.id
	current_hp = p_data.max_hp
	provides_station = p_data.provides_station
	comfort_bonus = p_data.comfort_bonus
	comfort_group = p_data.comfort_group
	fire_lit = p_data.emits_heat


func _ready() -> void:
	add_to_group(&"build_pieces")
	if provides_station != &"":
		add_to_group(&"crafting_stations")
	if piece_data != null and piece_data.is_bed:
		add_to_group(&"player_beds")
	if piece_data != null and piece_data.is_portal:
		add_to_group(&"portals")

	collision_layer = 2 | 16 # Layer 2: Building + Layer 5: Interactable
	collision_mask = 0
	_build_geometry()


func _physics_process(delta: float) -> void:
	if _collapse_timer > 0.0:
		_collapse_timer -= delta
		if _collapse_timer <= 0.0:
			collapse_and_drop()
			return

	if piece_data != null and piece_data.emits_smoke:
		_tick_campfire(delta)


func is_lit_fire() -> bool:
	return piece_data != null and piece_data.emits_heat and fire_lit


func get_stability_ratio() -> float:
	if piece_data == null:
		return 1.0
	if is_grounded:
		return 1.0
	var span: float = maxf(1.0, piece_data.get_max_support() - piece_data.get_min_support())
	return clampf((support_value - piece_data.get_min_support()) / span, 0.0, 1.0)


static func get_stability_color(grounded: bool, ratio: float) -> Color:
	if grounded:
		return Color(0.22, 0.56, 0.98) # Blue: Grounded Foundation
	if ratio > 0.72:
		return Color(0.24, 0.86, 0.34) # Green: Strong
	if ratio > 0.45:
		return Color(0.95, 0.88, 0.24) # Yellow: Moderate
	if ratio > 0.20:
		return Color(0.96, 0.52, 0.16) # Orange: Strained
	return Color(0.75, 0.12, 0.12) # Dark Red: Critical


func schedule_collapse_if_unsupported() -> void:
	if piece_data == null:
		return
	if not is_grounded and support_value < piece_data.get_min_support():
		if _collapse_timer < 0.0:
			_collapse_timer = 0.65
	else:
		_collapse_timer = -1.0


func collapse_and_drop() -> void:
	SaveManager.remove_building_by_uid(uid)
	if NetworkManager.is_world_authority():
		NetworkManager.broadcast_world_delta(&"remove_building", {"uid": uid})
		var tree: SceneTree = get_tree()
		if piece_data != null and tree != null:
			var idx: int = 0
			for mat_id: StringName in piece_data.cost.keys():
				var l_uid: String = "col_%s_%d" % [uid, idx]
				idx += 1
				LootPickup.spawn_synced(tree, mat_id, int(piece_data.cost[mat_id]), global_position + Vector3(0.0, 0.5, 0.0), l_uid, true)
	EventBus.notification_posted.emit("%s collapsed (insufficient structural support)!" % (piece_data.display_name if piece_data != null else "Structure"), Color(0.95, 0.36, 0.22))
	queue_free()


func get_interact_prompt() -> String:
	if piece_data == null:
		return ""
	if piece_data.is_bed:
		return "[E] Claim Bed (Set Spawn Point)"
	if piece_data.is_portal:
		return "[E] Enter Runic Portal"
	if piece_data.emits_heat:
		return "[E] %s Campfire" % ("Stoke" if not fire_lit else "Campfire (Warming)")
	if provides_station != &"":
		return "[E] %s (Open Crafting with [Tab])" % piece_data.display_name
	return ""


func interact(player: Node) -> void:
	if piece_data == null:
		return
	if piece_data.is_bed and player.has_method(&"set_respawn_point"):
		player.call(&"set_respawn_point", global_position + Vector3(0.0, 1.0, 0.0))
		return
	if piece_data.emits_heat and not fire_lit:
		fire_lit = true
		_update_flame_visual()
		NetworkManager.broadcast_world_delta(&"set_fire_lit", {"uid": uid, "lit": true})
		EventBus.notification_posted.emit("Relit Campfire.", Color(0.98, 0.65, 0.24))
		return
	if piece_data.is_portal:
		_use_portal(player)


func _use_portal(player: Node) -> void:
	var inv: Node = player.get_node_or_null("InventoryComponent")
	if inv != null and bool(inv.call(&"has_non_teleportable_ore")):
		EventBus.notification_posted.emit("Metal ores cannot pass through Portals! Sail them by ship instead.", Color(0.95, 0.38, 0.25))
		return

	var portals: Array[Node] = get_tree().get_nodes_in_group(&"portals")
	for p: Node in portals:
		if p != self and p is Node3D:
			(player as Node3D).global_position = (p as Node3D).global_position + Vector3(0.0, 1.2, 2.0)
			ProceduralAudio.play_sfx(&"forsaken_power", -6.0)
			EventBus.notification_posted.emit("Teleported through Runic Portal!", Color(0.65, 0.85, 1.0))
			return
	EventBus.notification_posted.emit("No paired Portal found! Build a second Runic Portal elsewhere.", Color(0.95, 0.72, 0.30))


func _tick_campfire(delta: float) -> void:
	# Check rain without roof & trapped smoke suffocation
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var roof_ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0.0, 0.5, 0.0),
		global_position + Vector3(0.0, 10.0, 0.0),
		2
	)
	var has_roof: bool = not space.intersect_ray(roof_ray).is_empty()

	if fire_lit and WorldClock.is_raining_or_storm() and not has_roof:
		if NetworkManager.is_world_authority():
			fire_lit = false
			_update_flame_visual()
			NetworkManager.broadcast_world_delta(&"set_fire_lit", {"uid": uid, "lit": false})
			EventBus.notification_posted.emit("Rain extinguished an unsheltered Campfire!", Color(0.60, 0.78, 0.95))
		return

	if not fire_lit:
		return

	_smoke_timer += delta
	if _smoke_timer >= 2.2:
		_smoke_timer = 0.0
		var trapped_count: int = 0
		for sm: Node in get_tree().get_nodes_in_group(&"smoke_volumes"):
			if sm is SmokeVolume and (sm as SmokeVolume).source_fire_uid == uid and (sm as SmokeVolume).is_trapped:
				trapped_count += 1
		if trapped_count >= 4:
			if NetworkManager.is_world_authority():
				fire_lit = false
				_update_flame_visual()
				NetworkManager.broadcast_world_delta(&"set_fire_lit", {"uid": uid, "lit": false})
				EventBus.notification_posted.emit("Campfire smothered by trapped smoke! Build a roof chimney vent.", Color(0.85, 0.65, 0.45))
			return
		var puff: SmokeVolume = SmokeVolume.new()
		puff.source_fire_uid = uid
		get_tree().current_scene.add_child(puff)
		puff.global_position = global_position + Vector3(0.0, 0.65, 0.0)


func refresh_fire_visual() -> void:
	_update_flame_visual()


func _update_flame_visual() -> void:
	if _flame_mesh != null:
		_flame_mesh.visible = fire_lit


func _build_geometry() -> void:
	var sz: Vector3 = piece_data.size if piece_data != null else Vector3(2.0, 2.0, 0.25)
	var col: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	col.position.y = sz.y * 0.5
	add_child(col)

	_mesh_inst = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	_mesh_inst.mesh = bm
	_mesh_inst.position.y = sz.y * 0.5
	var tex_key: StringName = piece_data.texture_key if piece_data != null else &"wood"
	var base_col: Color = piece_data.color if piece_data != null else Color(0.55, 0.38, 0.22)
	var em: Color = base_col * 0.35 if (piece_data != null and piece_data.is_portal) else Color.BLACK
	_mesh_inst.material_override = PixelMaterialLibrary.get_material(tex_key, base_col, 0.85, em)
	add_child(_mesh_inst)

	if piece_data != null and piece_data.emits_heat:
		_flame_mesh = MeshInstance3D.new()
		var fm: SphereMesh = SphereMesh.new()
		fm.radius = 0.36
		fm.height = 0.65
		_flame_mesh.mesh = fm
		_flame_mesh.position.y = 0.55
		_flame_mesh.material_override = PixelMaterialLibrary.get_material(&"flame", Color(1.0, 0.52, 0.14), 0.2, Color(1.0, 0.45, 0.08) * 1.8)
		add_child(_flame_mesh)

		var light: OmniLight3D = OmniLight3D.new()
		light.position.y = 1.1
		light.light_color = Color(1.0, 0.64, 0.28)
		light.light_energy = 1.8
		light.omni_range = 11.0
		light.shadow_enabled = false # WebGL 2.0 budget
		_flame_mesh.add_child(light)


func serialize() -> Dictionary:
	return {
		"uid": uid,
		"piece_id": String(piece_id),
		"pos": [global_position.x, global_position.y, global_position.z],
		"rot_y": rotation.y,
	}
