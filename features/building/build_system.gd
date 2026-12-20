class_name BuildSystem
extends Node3D
## Hammer building system:
## - Contextual edge/corner snapping + 16-step rotation (22.5 degree increments)
## - 20m Workbench / Stonecutter / Black Forge station radius enforcement
## - Iterative Structural Integrity Support Graph (Blue->Green->Yellow->Orange->Dark Red->Collapse)
## - Right-click dismantle with material refund + Vessel spawning on water + SaveManager persistence.

const ROTATION_STEPS: int = 16
const STATION_RADIUS: float = 20.0
const SNAP_DISTANCE: float = 1.25
const PLACE_MAX_DISTANCE: float = 10.0

var selected_piece_id: StringName = &"workbench"
var rotation_index: int = 0
var is_active: bool = false

var _player: PlayerController
var _world_streamer: WorldStreamer
var _preview_mesh: MeshInstance3D
var _preview_material: StandardMaterial3D
var _last_preview_color: Color = Color(-1.0, -1.0, -1.0, -1.0)
var _last_emitted_piece: StringName = &""
var _last_emitted_valid: bool = false
var _last_emitted_stab_pct: int = -1
var _warmed_common_pieces: bool = false
var _preview_pos: Vector3 = Vector3.ZERO
var _preview_valid: bool = false
var _preview_grounded: bool = true
var _preview_support_ratio: float = 1.0
var _placed_pieces: Array[BuildPiece] = []


func initialize(player: PlayerController, streamer: WorldStreamer) -> void:
	_player = player
	_world_streamer = streamer
	_player.build_system = self
	_player.inventory_component.active_hotbar_changed.connect(_on_hotbar_changed)
	if not NetworkManager.remote_world_delta_received.is_connected(_on_remote_world_delta):
		NetworkManager.remote_world_delta_received.connect(_on_remote_world_delta)
	_build_preview_node()
	_restore_saved_buildings()


func reload_saved_buildings() -> void:
	for p: BuildPiece in _placed_pieces:
		if is_instance_valid(p):
			p.queue_free()
	_placed_pieces.clear()
	_restore_saved_buildings()


func _on_remote_world_delta(delta_type: StringName, payload: Dictionary) -> void:
	match delta_type:
		&"place_building":
			var uid: String = String(payload.get("uid", ""))
			for existing: BuildPiece in _placed_pieces:
				if is_instance_valid(existing) and existing.uid == uid:
					return
			var d: BuildPieceData = ItemDatabase.get_build_piece(StringName(payload.get("piece_id", "")))
			var p: Array = payload.get("pos", [])
			if d != null and p.size() == 3:
				SaveManager.record_building_placed(payload)
				var sp: BuildPiece = spawn_piece(uid, d, Vector3(float(p[0]), float(p[1]), float(p[2])), float(payload.get("rot_y", 0.0)))
				if payload.has("chest_items"):
					sp.apply_chest_items(payload["chest_items"])
				recalculate_structural_integrity()
		&"update_chest":
			var uid: String = String(payload.get("uid", ""))
			var items_arr: Array = payload.get("items", [])
			for existing: BuildPiece in _placed_pieces:
				if is_instance_valid(existing) and existing.uid == uid:
					existing.apply_chest_items(items_arr)
					break
		&"update_processor":
			var uid: String = String(payload.get("uid", ""))
			var st: Dictionary = payload.get("state", {})
			for existing: BuildPiece in _placed_pieces:
				if is_instance_valid(existing) and existing.uid == uid and existing is ProcessingStation:
					(existing as ProcessingStation).apply_processor_state(st)
					break
		&"update_beehive":
			var uid: String = String(payload.get("uid", ""))
			var st: Dictionary = payload.get("state", {})
			for existing: BuildPiece in _placed_pieces:
				if is_instance_valid(existing) and existing.uid == uid and existing is Beehive:
					(existing as Beehive).apply_beehive_state(st)
					break
		&"remove_building":
			var uid: String = String(payload.get("uid", ""))
			SaveManager.remove_building_by_uid(uid)
			var removed_any: bool = false
			for i: int in range(_placed_pieces.size() - 1, -1, -1):
				var existing: BuildPiece = _placed_pieces[i]
				if is_instance_valid(existing) and existing.uid == uid:
					_placed_pieces.remove_at(i)
					existing.queue_free()
					removed_any = true
			if removed_any:
				recalculate_structural_integrity()
		&"set_fire_lit":
			var uid: String = String(payload.get("uid", ""))
			var lit: bool = bool(payload.get("lit", true))
			for existing: BuildPiece in _placed_pieces:
				if is_instance_valid(existing) and existing.uid == uid:
					existing.fire_lit = lit
					existing.refresh_fire_visual()
					break
		&"spawn_ship":
			var ship_uid: String = String(payload.get("uid", ""))
			var v_type: StringName = StringName(String(payload.get("vessel_type", "karve")))
			var p: Array = payload.get("pos", [])
			if not ship_uid.is_empty() and p.size() == 3:
				SaveManager.record_ship_spawned(payload)
				var ship_mgr: Node = get_tree().get_first_node_in_group(&"ship_manager")
				if ship_mgr != null and ship_mgr.has_method(&"spawn_synced_ship"):
					ship_mgr.call(&"spawn_synced_ship", ship_uid, v_type, Vector3(float(p[0]), float(p[1]), float(p[2])), float(payload.get("rot_y", 0.0)), false)


func select_piece(piece_id: StringName) -> void:
	if ItemDatabase.get_build_piece(piece_id) == null:
		return
	selected_piece_id = piece_id
	_update_preview_mesh_shape()


func rotate_step(dir: int) -> void:
	rotation_index = posmod(rotation_index + dir, ROTATION_STEPS)
	ProceduralAudio.play_sfx(&"ui_click", -14.0)


func _physics_process(_delta: float) -> void:
	if not is_active or _player == null or not is_instance_valid(_player):
		if _preview_mesh != null:
			_preview_mesh.visible = false
		return
	_update_preview_placement()


func _update_preview_placement() -> void:
	var data: BuildPieceData = ItemDatabase.get_build_piece(selected_piece_id)
	if data == null or _preview_mesh == null:
		return

	var cam: Camera3D = _player.camera
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var origin: Vector3 = cam.global_position
	var forward: Vector3 = -cam.global_transform.basis.z
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin,
		origin + forward * (PLACE_MAX_DISTANCE + 4.0),
		1 | 2 # Terrain + Building
	)
	ray.exclude = [_player.get_rid()]
	var hit: Dictionary = space.intersect_ray(ray)

	var target_pos: Vector3
	var hit_piece: BuildPiece = null
	if not hit.is_empty():
		target_pos = hit["position"]
		if hit["collider"] is BuildPiece:
			hit_piece = hit["collider"] as BuildPiece
	else:
		target_pos = _player.global_position + Vector3(forward.x, 0.0, forward.z).normalized() * 5.0
		if _world_streamer != null:
			target_pos.y = _world_streamer.get_height_at(target_pos.x, target_pos.z)

	var rot_y: float = float(rotation_index) * (TAU / float(ROTATION_STEPS))

	# Ships place at water level
	if data.is_ship:
		target_pos.y = WorldSeedGenerator.SEA_LEVEL
	elif hit_piece != null:
		# Snap onto neighbor edge/top socket
		target_pos = _snap_to_piece(hit_piece, target_pos, data)

	_preview_pos = target_pos
	_preview_mesh.visible = true
	_preview_mesh.global_position = _preview_pos + Vector3(0.0, data.size.y * 0.5, 0.0)
	_preview_mesh.rotation = Vector3(0.0, rot_y, 0.0)

	# Validate station requirement, materials, and preview structural support
	var has_station: bool = _check_station_requirement(data, _preview_pos)
	var has_mats: bool = _has_materials(_player.inventory_component, data)
	var terrain_y: float = _world_streamer.get_height_at(_preview_pos.x, _preview_pos.z) if _world_streamer != null else 0.0
	_preview_grounded = (_preview_pos.y <= terrain_y + 0.45) or data.is_ship
	_preview_support_ratio = 1.0 if _preview_grounded else _estimate_support_ratio(_preview_pos, data)
	var water_ok: bool = (not data.is_ship) or (terrain_y < WorldSeedGenerator.SEA_LEVEL - 0.5)
	_preview_valid = has_station and has_mats and water_ok

	var stab_col: Color = BuildPiece.get_stability_color(_preview_grounded, _preview_support_ratio)
	var final_col: Color = stab_col if _preview_valid else Color(0.95, 0.15, 0.15)
	final_col.a = 0.52
	if _preview_material != null and not final_col.is_equal_approx(_last_preview_color):
		_last_preview_color = final_col
		_preview_material.albedo_color = final_col
		_preview_material.emission = final_col
	var stab_pct: int = int(_preview_support_ratio * 100.0)
	if selected_piece_id != _last_emitted_piece or _preview_valid != _last_emitted_valid or stab_pct != _last_emitted_stab_pct:
		_last_emitted_piece = selected_piece_id
		_last_emitted_valid = _preview_valid
		_last_emitted_stab_pct = stab_pct
		EventBus.build_mode_changed.emit(true, selected_piece_id, _preview_support_ratio, _preview_valid)


func try_place_piece(player: PlayerController) -> bool:
	var data: BuildPieceData = ItemDatabase.get_build_piece(selected_piece_id)
	if data == null:
		return false
	if not _check_station_requirement(data, _preview_pos):
		EventBus.notification_posted.emit("Requires %s within 20m!" % String(data.required_station).capitalize(), Color(0.95, 0.42, 0.25))
		return false
	if not _has_materials(player.inventory_component, data):
		EventBus.notification_posted.emit("Missing materials for %s!" % data.display_name, Color(0.95, 0.42, 0.25))
		return false

	var rot_y: float = float(rotation_index) * (TAU / float(ROTATION_STEPS))

	if data.is_ship:
		var ty: float = _world_streamer.get_height_at(_preview_pos.x, _preview_pos.z) if _world_streamer != null else -2.0
		if ty >= WorldSeedGenerator.SEA_LEVEL - 0.4:
			EventBus.notification_posted.emit("Ships must be placed in deep water!", Color(0.95, 0.55, 0.25))
			return false
		_consume_materials(player.inventory_component, data)
		var ship_uid: String = "ship_%d_%d" % [Time.get_ticks_msec(), randi() % 10000]
		var spawn_pos: Vector3 = Vector3(_preview_pos.x, WorldSeedGenerator.SEA_LEVEL, _preview_pos.z)
		var ship_entry: Dictionary = {
			"uid": ship_uid,
			"vessel_type": String(data.ship_type),
			"pos": [spawn_pos.x, spawn_pos.y, spawn_pos.z],
			"rot_y": rot_y,
		}
		SaveManager.record_ship_spawned(ship_entry)
		var ship_mgr: Node = get_tree().get_first_node_in_group(&"ship_manager")
		if ship_mgr != null and ship_mgr.has_method(&"spawn_synced_ship"):
			ship_mgr.call(&"spawn_synced_ship", ship_uid, data.ship_type, spawn_pos, rot_y, true)
		else:
			var ship: ShipController = ShipController.new()
			ship.ship_uid = ship_uid
			ship.configure_vessel(data.ship_type)
			get_tree().current_scene.add_child(ship)
			ship.global_position = spawn_pos
			ship.rotation.y = rot_y
		EventBus.task_event_triggered.emit(&"piece_placed", data.id, 1)
		ProceduralAudio.play_sfx(&"build_place", -4.0)
		EventBus.notification_posted.emit("Launched %s! Press [E] at the helm to sail." % data.display_name, Color(0.55, 0.92, 1.0))
		return true

	_consume_materials(player.inventory_component, data)
	var uid: String = "bp_%d_%d" % [Time.get_ticks_msec(), randi() % 10000]
	var piece: BuildPiece = spawn_piece(uid, data, _preview_pos, rot_y)
	SaveManager.record_building_placed(piece.serialize())
	NetworkManager.broadcast_world_delta(&"place_building", piece.serialize())
	EventBus.task_event_triggered.emit(&"piece_placed", data.id, 1)
	ProceduralAudio.play_sfx(&"build_place", -6.0)
	recalculate_structural_integrity()
	return true


func spawn_piece(uid: String, data: BuildPieceData, world_pos: Vector3, rot_y: float) -> BuildPiece:
	var piece: BuildPiece
	if data.is_processor:
		piece = ProcessingStation.new()
	elif data.is_beehive:
		piece = Beehive.new()
	else:
		piece = BuildPiece.new()
	piece.setup(uid, data)
	add_child(piece)
	piece.global_position = world_pos
	piece.rotation.y = rot_y
	_placed_pieces.append(piece)
	return piece


func try_dismantle_piece(player: PlayerController) -> bool:
	var cam: Camera3D = player.camera
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		cam.global_position,
		cam.global_position - cam.global_transform.basis.z * (PLACE_MAX_DISTANCE + 4.0),
		2 # Layer 2: Building
	)
	var hit: Dictionary = space.intersect_ray(ray)
	if hit.is_empty() or not (hit["collider"] is BuildPiece):
		return false
	var piece: BuildPiece = hit["collider"] as BuildPiece
	if piece.piece_data != null:
		for mat_id: StringName in piece.piece_data.cost.keys():
			player.inventory_component.add_item(mat_id, int(piece.piece_data.cost[mat_id]))
	SaveManager.remove_building_by_uid(piece.uid)
	NetworkManager.broadcast_world_delta(&"remove_building", {"uid": piece.uid})
	_placed_pieces.erase(piece)
	piece.queue_free()
	ProceduralAudio.play_sfx(&"chop_wood", -8.0)
	recalculate_structural_integrity()
	return true


func recalculate_structural_integrity() -> void:
	# Clean freed entries
	for i: int in range(_placed_pieces.size() - 1, -1, -1):
		if not is_instance_valid(_placed_pieces[i]):
			_placed_pieces.remove_at(i)

	var count: int = _placed_pieces.size()
	var positions: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	positions.resize(count)
	radii.resize(count)

	# Pass 1: Identify grounded foundations (Blue) using cached terrain height
	for i: int in range(count):
		var piece: BuildPiece = _placed_pieces[i]
		var pos: Vector3 = piece.global_position
		positions[i] = pos
		radii[i] = piece.piece_data.size.length() if piece.piece_data != null else 2.0
		if is_inf(piece._cached_terrain_y):
			piece._cached_terrain_y = _world_streamer.get_height_at(pos.x, pos.z) if _world_streamer != null else 0.0
		piece.is_grounded = pos.y <= piece._cached_terrain_y + 0.55
		piece.support_value = piece.piece_data.get_max_support() if piece.is_grounded else 0.0

	# Pass 2: Iterative relaxation through connected graph using squared distance checks
	for _iter: int in range(6):
		for i: int in range(count):
			var piece: BuildPiece = _placed_pieces[i]
			if piece.is_grounded:
				continue
			var pos_i: Vector3 = positions[i]
			var rad_i: float = radii[i]
			var best_support: float = 0.0
			for j: int in range(count):
				if i == j:
					continue
				var neighbor: BuildPiece = _placed_pieces[j]
				if neighbor.support_value <= 0.0:
					continue
				var reach: float = maxf(rad_i, radii[j]) * 0.65 + 0.6
				if pos_i.distance_squared_to(positions[j]) > reach * reach:
					continue
				var propagated: float = compute_propagated_support(neighbor.support_value, positions[j], pos_i, piece.piece_data)
				best_support = maxf(best_support, propagated)
			piece.support_value = minf(piece.piece_data.get_max_support(), best_support)

	# Pass 3: Collapse any piece below its material minimum support threshold
	for piece: BuildPiece in _placed_pieces:
		piece.schedule_collapse_if_unsupported()


static func compute_propagated_support(neighbor_support: float, neighbor_pos: Vector3, target_pos: Vector3, target_data: BuildPieceData) -> float:
	var delta_v: Vector3 = target_pos - neighbor_pos
	var horiz: float = Vector2(delta_v.x, delta_v.z).length()
	var vert: float = absf(delta_v.y)
	var dist: float = maxf(0.5, delta_v.length())
	var loss_rate: float = target_data.get_vertical_loss() if vert >= horiz else target_data.get_horizontal_loss()
	var decayed: float = neighbor_support * maxf(0.0, 1.0 - loss_rate * (dist / 2.0))
	return decayed


func _are_pieces_connected(a: BuildPiece, b: BuildPiece) -> bool:
	var reach: float = maxf(a.piece_data.size.length(), b.piece_data.size.length()) * 0.65 + 0.6
	return a.global_position.distance_to(b.global_position) <= reach


func _estimate_support_ratio(pos: Vector3, data: BuildPieceData) -> float:
	var best: float = 0.0
	for p: BuildPiece in _placed_pieces:
		if not is_instance_valid(p):
			continue
		if p.global_position.distance_to(pos) <= maxf(data.size.length(), p.piece_data.size.length()) * 0.7 + 0.7:
			best = maxf(best, compute_propagated_support(p.support_value, p.global_position, pos, data))
	var span: float = maxf(1.0, data.get_max_support() - data.get_min_support())
	return clampf((best - data.get_min_support()) / span, 0.0, 1.0)


func _snap_to_piece(existing: BuildPiece, raw_pos: Vector3, data: BuildPieceData) -> Vector3:
	var ex_pos: Vector3 = existing.global_position
	var ex_sz: Vector3 = existing.piece_data.size
	var diff: Vector3 = raw_pos - ex_pos
	if diff.y > ex_sz.y * 0.65:
		return Vector3(ex_pos.x, ex_pos.y + ex_sz.y, ex_pos.z)
	if absf(diff.x) >= absf(diff.z):
		var sx: float = signf(diff.x) if not is_zero_approx(diff.x) else 1.0
		return Vector3(ex_pos.x + sx * (ex_sz.x * 0.5 + data.size.x * 0.5), ex_pos.y, ex_pos.z)
	var sz_dir: float = signf(diff.z) if not is_zero_approx(diff.z) else 1.0
	return Vector3(ex_pos.x, ex_pos.y, ex_pos.z + sz_dir * (ex_sz.z * 0.5 + data.size.z * 0.5))


func _check_station_requirement(data: BuildPieceData, pos: Vector3) -> bool:
	if GameConfig.nocost or data.required_station == &"":
		return true
	for st: Node in get_tree().get_nodes_in_group(&"crafting_stations"):
		if st is Node3D and st.get(&"provides_station") == data.required_station:
			if (st as Node3D).global_position.distance_to(pos) <= STATION_RADIUS:
				return true
	return false


func _has_materials(inv: InventoryComponent, data: BuildPieceData) -> bool:
	if GameConfig.nocost:
		return true
	for mat_id: StringName in data.cost.keys():
		if not inv.has_item(mat_id, int(data.cost[mat_id])):
			return false
	return true


func _consume_materials(inv: InventoryComponent, data: BuildPieceData) -> void:
	if GameConfig.nocost:
		return
	for mat_id: StringName in data.cost.keys():
		inv.remove_item(mat_id, int(data.cost[mat_id]))


func _on_hotbar_changed(_slot: int, item_data: ItemData) -> void:
	is_active = item_data != null and item_data.is_hammer
	if not is_active:
		_last_emitted_piece = &""
		_last_emitted_stab_pct = -1
		EventBus.build_mode_changed.emit(false, &"", 1.0, false)
	else:
		if not _warmed_common_pieces:
			_warmed_common_pieces = true
			for common_id: StringName in [&"workbench", &"wood_floor", &"wood_wall", &"wood_post", &"wood_roof", &"campfire"]:
				BuildPiece.preload_piece_scene(common_id)
		_update_preview_mesh_shape()


func _build_preview_node() -> void:
	_preview_mesh = MeshInstance3D.new()
	_preview_mesh.name = "BuildPreview"
	_preview_mesh.visible = false
	_preview_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview_material = StandardMaterial3D.new()
	_preview_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_preview_material.emission_enabled = true
	_preview_material.emission_energy_multiplier = 0.8
	_preview_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_preview_mesh.material_override = _preview_material
	add_child(_preview_mesh)
	_update_preview_mesh_shape()


func _update_preview_mesh_shape() -> void:
	if _preview_mesh == null:
		return
	var data: BuildPieceData = ItemDatabase.get_build_piece(selected_piece_id)
	var bm: BoxMesh = BoxMesh.new()
	bm.size = data.size if data != null else Vector3(2.0, 2.0, 0.25)
	_preview_mesh.mesh = bm


func _restore_saved_buildings() -> void:
	var saved: Array = SaveManager.world_deltas.get("placed_buildings", [])
	for entry: Variant in saved:
		if not (entry is Dictionary):
			continue
		var d: BuildPieceData = ItemDatabase.get_build_piece(StringName(entry.get("piece_id", "")))
		var p: Array = entry.get("pos", [])
		if d != null and p.size() == 3:
			var sp: BuildPiece = spawn_piece(String(entry.get("uid", "")), d, Vector3(float(p[0]), float(p[1]), float(p[2])), float(entry.get("rot_y", 0.0)))
			if entry.has("chest_items"):
				sp.apply_chest_items(entry["chest_items"])
			if entry.has("processor_state") and sp is ProcessingStation:
				(sp as ProcessingStation).apply_processor_state(entry["processor_state"])
			if entry.has("beehive_state") and sp is Beehive:
				(sp as Beehive).apply_beehive_state(entry["beehive_state"])
	recalculate_structural_integrity()
