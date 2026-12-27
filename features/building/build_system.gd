class_name BuildSystem
extends Node3D
## Hammer building system:
## - Free architecture building (no structural support decay or collapse)
## - Contextual edge/corner snapping, ruin surface placement + 16-step rotation (22.5 degree increments)
## - 20m Workbench / Stonecutter / Black Forge station radius enforcement
## - Right-click dismantle with material refund + Vessel spawning on water + SaveManager persistence.

const ROTATION_STEPS: int = 16
const STATION_RADIUS: float = 20.0
const SNAP_DISTANCE: float = 1.25
const PLACE_MAX_DISTANCE: float = 10.0
const GROUND_GRID_STEP: float = 1.0
const GROUND_GRID_HALF_CELLS: int = 5

var selected_piece_id: StringName = &"workbench"
var rotation_index: int = 0
var is_active: bool = false
var grid_snap_enabled: bool = true

var _player: PlayerController
var _world_streamer: WorldStreamer
var _preview_mesh: Node3D
var _preview_material: StandardMaterial3D
var _ground_grid_mesh: MeshInstance3D = null
var _ground_grid_mat: StandardMaterial3D = null
var _last_grid_key: String = ""
var _preview_cache: Dictionary = {} # StringName -> Node3D
var _last_preview_color: Color = Color(-1.0, -1.0, -1.0, -1.0)
var _last_emitted_piece: StringName = &""
var _last_emitted_valid: bool = false
var _warmed_common_pieces: bool = false
var _preview_pos: Vector3 = Vector3.ZERO
var _preview_valid: bool = false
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
	var cur_item: ItemData = _player.inventory_component.get_active_hotbar_item()
	if cur_item != null and cur_item.is_hammer:
		_on_hotbar_changed(_player.inventory_component.active_hotbar_index, cur_item)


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
				if payload.has("door_open"):
					sp.set_door_open(bool(payload["door_open"]), false)
				if payload.has("campfire_name"):
					sp.set_campfire_name(String(payload["campfire_name"]), false)
		&"toggle_door":
			var uid: String = String(payload.get("uid", ""))
			var open_state: bool = bool(payload.get("open", false))
			for existing: BuildPiece in _placed_pieces:
				if is_instance_valid(existing) and existing.uid == uid:
					existing.set_door_open(open_state, true)
					break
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
		&"upgrade_station":
			var uid: String = String(payload.get("uid", ""))
			var slv: int = int(payload.get("station_level", 1))
			for existing: BuildPiece in _placed_pieces:
				if is_instance_valid(existing) and existing.uid == uid:
					existing.set_direct_station_level(slv)
					break
		&"update_cooking_station":
			var uid: String = String(payload.get("uid", ""))
			var st: Dictionary = payload.get("state", {})
			for existing: BuildPiece in _placed_pieces:
				if is_instance_valid(existing) and existing.uid == uid and existing is CookingStation:
					(existing as CookingStation).apply_cooking_state(st)
					break
		&"remove_building":
			var uid: String = String(payload.get("uid", ""))
			SaveManager.remove_building_by_uid(uid)
			for i: int in range(_placed_pieces.size() - 1, -1, -1):
				var existing: BuildPiece = _placed_pieces[i]
				if is_instance_valid(existing) and existing.uid == uid:
					_placed_pieces.remove_at(i)
					existing.queue_free()
		&"set_fire_lit":
			var uid: String = String(payload.get("uid", ""))
			var lit: bool = bool(payload.get("lit", true))
			for existing: BuildPiece in _placed_pieces:
				if is_instance_valid(existing) and existing.uid == uid:
					existing.fire_lit = lit
					existing.refresh_fire_visual()
					break
		&"rename_campfire":
			var uid: String = String(payload.get("uid", ""))
			var cname: String = String(payload.get("name", ""))
			for existing: BuildPiece in _placed_pieces:
				if is_instance_valid(existing) and existing.uid == uid:
					existing.set_campfire_name(cname, false)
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
		if _ground_grid_mesh != null:
			_ground_grid_mesh.visible = false
		return
	_update_preview_placement()


func snap_ground_position(raw_pos: Vector3) -> Vector3:
	if not grid_snap_enabled or GROUND_GRID_STEP <= 0.0:
		return raw_pos
	var sx: float = snappedf(raw_pos.x, GROUND_GRID_STEP)
	var sz: float = snappedf(raw_pos.z, GROUND_GRID_STEP)
	var sy: float = _sample_ground_y(sx, sz, raw_pos.y)
	return Vector3(sx, sy, sz)


func _sample_ground_y(wx: float, wz: float, fallback_y: float) -> float:
	if _world_streamer != null and is_instance_valid(_world_streamer):
		return _world_streamer.get_height_at(wx, wz)
	if is_inside_tree() and get_world_3d() != null and get_world_3d().direct_space_state != null:
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			Vector3(wx, fallback_y + 6.0, wz),
			Vector3(wx, fallback_y - 6.0, wz),
			1 # Terrain layer only
		)
		var h: Dictionary = space.intersect_ray(q)
		if not h.is_empty():
			return (h["position"] as Vector3).y
	return fallback_y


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
	var placing_on_ground: bool = false

	# Ships place at water level
	if data.is_ship:
		target_pos.y = WorldSeedGenerator.SEA_LEVEL
	elif hit_piece != null:
		# Snap onto neighbor edge/top socket
		target_pos = _snap_to_piece(hit_piece, target_pos, data, rot_y)
	elif not hit.is_empty():
		var col_node: Node = hit["collider"] as Node
		if col_node != null and col_node.is_in_group(&"world_ruins"):
			var nrm: Vector3 = hit.get("normal", Vector3.UP) as Vector3
			if nrm.y < 0.5:
				var hn: Vector3 = Vector3(nrm.x, 0.0, nrm.z).normalized()
				target_pos = (hit["position"] as Vector3) + hn * (minf(data.size.x, data.size.z) * 0.5)
			else:
				target_pos = Vector3(snappedf(target_pos.x, GROUND_GRID_STEP), target_pos.y, snappedf(target_pos.z, GROUND_GRID_STEP)) if grid_snap_enabled else target_pos
				placing_on_ground = true
		else:
			target_pos = snap_ground_position(target_pos)
			placing_on_ground = true
	else:
		target_pos = snap_ground_position(target_pos)
		placing_on_ground = true

	_preview_pos = target_pos
	_preview_mesh.visible = true
	_preview_mesh.global_position = _preview_pos
	_preview_mesh.rotation = Vector3(0.0, rot_y, 0.0)

	# Validate station requirement, materials, and ship water depth (free architecture: no support check)
	var has_station: bool = _check_station_requirement(data, _preview_pos)
	var has_mats: bool = _has_materials(_player.inventory_component, data)
	var terrain_y: float = _world_streamer.get_height_at(_preview_pos.x, _preview_pos.z) if _world_streamer != null else 0.0
	var water_ok: bool = (not data.is_ship) or (terrain_y < WorldSeedGenerator.SEA_LEVEL - 0.5)
	_preview_valid = has_station and has_mats and water_ok

	_update_ground_grid_visual(placing_on_ground and not data.is_ship, _preview_pos, data.size, rot_y, _preview_valid)

	var final_col: Color = Color(0.28, 0.88, 0.56, 0.52) if _preview_valid else Color(0.95, 0.18, 0.18, 0.52)
	if _preview_material != null and not final_col.is_equal_approx(_last_preview_color):
		_last_preview_color = final_col
		_preview_material.albedo_color = final_col
		_preview_material.emission = final_col
	if selected_piece_id != _last_emitted_piece or _preview_valid != _last_emitted_valid:
		_last_emitted_piece = selected_piece_id
		_last_emitted_valid = _preview_valid
		EventBus.build_mode_changed.emit(true, selected_piece_id, 1.0, _preview_valid)


func try_place_piece(player: PlayerController) -> bool:
	var data: BuildPieceData = ItemDatabase.get_build_piece(selected_piece_id)
	if data == null:
		return false
	if not _check_station_requirement(data, _preview_pos):
		var st_name: String = LocaleManager.tr_key_or("STATION_" + String(data.required_station).to_upper(), String(data.required_station).replace("_", " ").capitalize())
		EventBus.item_notification_posted.emit(tr("NOTIFY_NEED_STATION_FMT") % st_name, Color(0.95, 0.42, 0.25), data.required_station)
		return false
	if not _has_materials(player.inventory_component, data):
		var pname: String = LocaleManager.tr_key_or("PIECE_" + String(data.id).to_upper(), data.display_name)
		EventBus.item_notification_posted.emit(tr("NOTIFY_MISSING_MATS_FMT") % pname, Color(0.95, 0.42, 0.25), data.id)
		return false

	var rot_y: float = float(rotation_index) * (TAU / float(ROTATION_STEPS))

	if data.is_ship:
		var ty: float = _world_streamer.get_height_at(_preview_pos.x, _preview_pos.z) if _world_streamer != null else -2.0
		if ty >= WorldSeedGenerator.SEA_LEVEL - 0.4:
			EventBus.item_notification_posted.emit(tr("NOTIFY_SHIP_DEEP_WATER"), Color(0.95, 0.55, 0.25), data.id)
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
		var ship_name: String = LocaleManager.tr_key_or("PIECE_" + String(data.id).to_upper(), data.display_name)
		EventBus.item_notification_posted.emit(tr("NOTIFY_SHIP_LAUNCHED_FMT") % ship_name, Color(0.55, 0.92, 1.0), data.id)
		return true

	_consume_materials(player.inventory_component, data)
	var uid: String = "bp_%d_%d" % [Time.get_ticks_msec(), randi() % 10000]
	var piece: BuildPiece = spawn_piece(uid, data, _preview_pos, rot_y)
	SaveManager.record_building_placed(piece.serialize())
	NetworkManager.broadcast_world_delta(&"place_building", piece.serialize())
	EventBus.task_event_triggered.emit(&"piece_placed", data.id, 1)
	ProceduralAudio.play_sfx(&"build_place", -6.0)
	return true


func spawn_piece(uid: String, data: BuildPieceData, world_pos: Vector3, rot_y: float) -> BuildPiece:
	var piece: BuildPiece
	if data.is_processor:
		piece = ProcessingStation.new()
	elif data.is_beehive:
		piece = Beehive.new()
	elif data.is_cooking_station:
		piece = CookingStation.new()
	else:
		piece = BuildPiece.new()
	piece.setup(uid, data)
	add_child(piece)
	piece.global_position = world_pos
	piece.rotation.y = rot_y
	_placed_pieces.append(piece)
	return piece


func untrack_piece(piece: BuildPiece) -> void:
	_placed_pieces.erase(piece)


func try_dismantle_piece(player: PlayerController) -> bool:
	var cam: Camera3D = player.camera
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		cam.global_position,
		cam.global_position - cam.global_transform.basis.z * (PLACE_MAX_DISTANCE + 4.0),
		1 | 2 # Layer 1: World Ruins + Layer 2: Player Buildings
	)
	ray.exclude = [player.get_rid()]
	var hit: Dictionary = space.intersect_ray(ray)
	if hit.is_empty():
		return false
	var col: Object = hit["collider"]
	if col is BuildPiece:
		(col as BuildPiece).destroy_and_recycle(player)
		return true
	if col is RuinPart:
		(col as RuinPart).destroy_and_recycle(player)
		return true
	return false


func _snap_to_piece(existing: BuildPiece, raw_pos: Vector3, data: BuildPieceData, rot_y: float = 0.0) -> Vector3:
	var ex_pos: Vector3 = existing.global_position
	var ex_sz: Vector3 = existing.piece_data.size
	if existing.piece_data.is_stair:
		var local_hit: Vector3 = existing.to_local(raw_pos)
		var rot_b: Basis = Basis(Vector3.UP, rot_y)
		if data.is_stair:
			if absf(local_hit.x) > ex_sz.x * 0.40 and absf(local_hit.z) < ex_sz.z * 0.35:
				var side_x: float = signf(local_hit.x)
				return existing.to_global(Vector3(side_x * (ex_sz.x * 0.5 + data.size.x * 0.5), 0.0, 0.0))
			if local_hit.y < ex_sz.y * 0.45 and local_hit.z > 0.0:
				var bottom_world: Vector3 = existing.to_global(Vector3(0.0, 0.0, ex_sz.z * 0.5))
				return bottom_world - rot_b * Vector3(0.0, data.size.y, -data.size.z * 0.5)
			var top_world: Vector3 = existing.to_global(Vector3(0.0, ex_sz.y, -ex_sz.z * 0.5))
			return top_world - rot_b * Vector3(0.0, 0.0, data.size.z * 0.5)
		if local_hit.y > ex_sz.y * 0.55:
			var top_landing: Vector3 = existing.to_global(Vector3(0.0, ex_sz.y, -ex_sz.z * 0.5))
			var fwd: Vector3 = -existing.global_transform.basis.z
			fwd.y = 0.0
			fwd = fwd.normalized()
			var half_proj: float = absf(fwd.dot(rot_b.x)) * (data.size.x * 0.5) + absf(fwd.dot(rot_b.z)) * (data.size.z * 0.5)
			return top_landing + fwd * half_proj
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
		EventBus.build_mode_changed.emit(false, &"", 1.0, false)
	else:
		if not _warmed_common_pieces:
			_warmed_common_pieces = true
			for common_id: StringName in [&"workbench", &"wood_floor", &"wood_wall", &"wood_post", &"wood_roof", &"campfire"]:
				BuildPiece.preload_piece_scene(common_id)
		_update_preview_mesh_shape()


func _build_preview_node() -> void:
	_preview_mesh = Node3D.new()
	_preview_mesh.name = "BuildPreview"
	_preview_mesh.visible = false
	_preview_material = StandardMaterial3D.new()
	_preview_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_preview_material.render_priority = 5
	_preview_material.emission_enabled = true
	_preview_material.emission_energy_multiplier = 0.8
	_preview_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	add_child(_preview_mesh)
	_update_preview_mesh_shape()

	_ground_grid_mesh = MeshInstance3D.new()
	_ground_grid_mesh.name = "GroundBuildGrid"
	_ground_grid_mesh.visible = false
	_ground_grid_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground_grid_mat = StandardMaterial3D.new()
	_ground_grid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ground_grid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ground_grid_mat.vertex_color_use_as_albedo = true
	_ground_grid_mat.render_priority = 4 # Above CameraAtmospherePost (-120), below build hologram (5)
	_ground_grid_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ground_grid_mesh.material_override = _ground_grid_mat
	add_child(_ground_grid_mesh)


func _update_ground_grid_visual(show_grid: bool, center_pos: Vector3, piece_size: Vector3, rot_y: float, is_valid: bool) -> void:
	if _ground_grid_mesh == null:
		return
	if not show_grid:
		_ground_grid_mesh.visible = false
		return
	_ground_grid_mesh.visible = true
	var cx: float = snappedf(center_pos.x, GROUND_GRID_STEP)
	var cz: float = snappedf(center_pos.z, GROUND_GRID_STEP)
	var grid_key: String = "%.1f_%.1f_%.1f_%.1f_%d_%s" % [cx, cz, piece_size.x, piece_size.z, rotation_index, str(is_valid)]
	if grid_key == _last_grid_key and _ground_grid_mesh.mesh != null:
		return
	_last_grid_key = grid_key

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	var base_col: Color = Color(0.38, 0.88, 0.68) if is_valid else Color(0.95, 0.34, 0.30)
	var hi_col: Color = Color(0.55, 1.0, 0.72, 0.92) if is_valid else Color(1.0, 0.32, 0.28, 0.92)
	var span: float = float(GROUND_GRID_HALF_CELLS) * GROUND_GRID_STEP
	var max_r: float = maxf(1.0, span * 1.15)
	var y_lift: float = 0.06

	# Terrain-conforming grid lines in X and Z directions
	for gz: int in range(-GROUND_GRID_HALF_CELLS, GROUND_GRID_HALF_CELLS + 1):
		var wz: float = cz + float(gz) * GROUND_GRID_STEP
		for gx: int in range(-GROUND_GRID_HALF_CELLS, GROUND_GRID_HALF_CELLS):
			var wx0: float = cx + float(gx) * GROUND_GRID_STEP
			var wx1: float = cx + float(gx + 1) * GROUND_GRID_STEP
			var y0: float = _sample_ground_y(wx0, wz, center_pos.y) + y_lift
			var y1: float = _sample_ground_y(wx1, wz, center_pos.y) + y_lift
			var a0: float = clampf(1.0 - Vector2(wx0 - cx, wz - cz).length() / max_r, 0.05, 1.0) * 0.52
			var a1: float = clampf(1.0 - Vector2(wx1 - cx, wz - cz).length() / max_r, 0.05, 1.0) * 0.52
			st.set_color(Color(base_col.r, base_col.g, base_col.b, a0))
			st.add_vertex(Vector3(wx0, y0, wz))
			st.set_color(Color(base_col.r, base_col.g, base_col.b, a1))
			st.add_vertex(Vector3(wx1, y1, wz))

	for gx: int in range(-GROUND_GRID_HALF_CELLS, GROUND_GRID_HALF_CELLS + 1):
		var wx: float = cx + float(gx) * GROUND_GRID_STEP
		for gz: int in range(-GROUND_GRID_HALF_CELLS, GROUND_GRID_HALF_CELLS):
			var wz0: float = cz + float(gz) * GROUND_GRID_STEP
			var wz1: float = cz + float(gz + 1) * GROUND_GRID_STEP
			var y0: float = _sample_ground_y(wx, wz0, center_pos.y) + y_lift
			var y1: float = _sample_ground_y(wx, wz1, center_pos.y) + y_lift
			var a0: float = clampf(1.0 - Vector2(wx - cx, wz0 - cz).length() / max_r, 0.05, 1.0) * 0.52
			var a1: float = clampf(1.0 - Vector2(wx - cx, wz1 - cz).length() / max_r, 0.05, 1.0) * 0.52
			st.set_color(Color(base_col.r, base_col.g, base_col.b, a0))
			st.add_vertex(Vector3(wx, y0, wz0))
			st.set_color(Color(base_col.r, base_col.g, base_col.b, a1))
			st.add_vertex(Vector3(wx, y1, wz1))

	# Bright footprint outline + center locator cross matching the piece size & rotation
	var hx: float = maxf(0.45, piece_size.x * 0.5)
	var hz: float = maxf(0.45, piece_size.z * 0.5)
	var rot_b: Basis = Basis(Vector3.UP, rot_y)
	var corners: Array[Vector3] = [
		Vector3(-hx, 0.0, -hz),
		Vector3(hx, 0.0, -hz),
		Vector3(hx, 0.0, hz),
		Vector3(-hx, 0.0, hz),
	]
	for i: int in range(4):
		var c0: Vector3 = center_pos + rot_b * corners[i]
		var c1: Vector3 = center_pos + rot_b * corners[(i + 1) % 4]
		c0.y = _sample_ground_y(c0.x, c0.z, center_pos.y) + y_lift + 0.03
		c1.y = _sample_ground_y(c1.x, c1.z, center_pos.y) + y_lift + 0.03
		st.set_color(hi_col); st.add_vertex(c0)
		st.set_color(hi_col); st.add_vertex(c1)

	var cy: float = _sample_ground_y(center_pos.x, center_pos.z, center_pos.y) + y_lift + 0.035
	st.set_color(hi_col); st.add_vertex(Vector3(center_pos.x - 0.25, cy, center_pos.z))
	st.set_color(hi_col); st.add_vertex(Vector3(center_pos.x + 0.25, cy, center_pos.z))
	st.set_color(hi_col); st.add_vertex(Vector3(center_pos.x, cy, center_pos.z - 0.25))
	st.set_color(hi_col); st.add_vertex(Vector3(center_pos.x, cy, center_pos.z + 0.25))

	_ground_grid_mesh.global_transform = Transform3D.IDENTITY
	_ground_grid_mesh.mesh = st.commit()


func _update_preview_mesh_shape() -> void:
	if _preview_mesh == null:
		return
	for ch: Node in _preview_mesh.get_children():
		if ch is Node3D:
			(ch as Node3D).visible = false
	var cached: Node3D = _preview_cache.get(selected_piece_id, null) as Node3D
	if cached == null or not is_instance_valid(cached):
		var ps: PackedScene = BuildPiece.preload_piece_scene(selected_piece_id)
		if ps != null:
			var inst: Node = ps.instantiate()
			if inst is Node3D:
				cached = inst as Node3D
		if cached == null:
			var data: BuildPieceData = ItemDatabase.get_build_piece(selected_piece_id)
			var sz: Vector3 = data.size if data != null else Vector3(2.0, 2.0, 0.25)
			var box_node: MeshInstance3D = MeshInstance3D.new()
			var bm: BoxMesh = BoxMesh.new()
			bm.size = sz
			box_node.mesh = bm
			box_node.position.y = sz.y * 0.5
			cached = box_node
		for m: Node in cached.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = m as MeshInstance3D
			mi.material_override = _preview_material
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if cached is MeshInstance3D:
			(cached as MeshInstance3D).material_override = _preview_material
			(cached as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_preview_mesh.add_child(cached)
		_preview_cache[selected_piece_id] = cached
	cached.visible = true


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
			if entry.has("cooking_state") and sp is CookingStation:
				(sp as CookingStation).apply_cooking_state(entry["cooking_state"])
			if entry.has("station_level"):
				sp.set_direct_station_level(int(entry["station_level"]))
			if entry.has("door_open"):
				sp.set_door_open(bool(entry["door_open"]), false)
			if entry.has("campfire_name"):
				sp.set_campfire_name(String(entry["campfire_name"]), false)
