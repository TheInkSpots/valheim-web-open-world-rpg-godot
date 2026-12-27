class_name TerrainChunk
extends Node3D
## 64m x 64m procedural terrain zone (ZDO chunk).
## Builds low-poly stylized terrain mesh (20x20) with slope-based cliff rock shading,
## MultiMeshInstance3D batched grass, clustered harvestables, and deterministic landmarks.

const CHUNK_SIZE: float = 64.0
const SUBDIVISIONS: int = 20 # 3.2m grid resolution -> crisp rivers/cliffs, 800 tris/chunk
const TERRAIN_MINE_HP: float = 24.0
const TERRAIN_MINE_MAX_YIELDS: int = 5

static var _prop_scene_cache: Dictionary = {} # String -> PackedScene or null
static var _grass_tuft_mesh: ArrayMesh = null

var chunk_coords: Vector2i = Vector2i.ZERO
var chunk_key: String = "0,0"
var _generator: WorldSeedGenerator
var _harvestables: Dictionary = {} # uid -> HarvestableNode
var _prop_specs: Dictionary = {} # uid -> {"pos": Vector3, "rot_y": float, "biome": Biome, "roll": float}
var _mined_cells: Dictionary = {} # Vector2i -> {"dmg": float, "yields": int}
var _landmark_local_pos: Vector2 = Vector2(-9999.0, -9999.0)


func build_chunk(coords: Vector2i, generator: WorldSeedGenerator) -> void:
	chunk_coords = coords
	chunk_key = "%d,%d" % [coords.x, coords.y]
	_generator = generator
	name = "Chunk_%d_%d" % [coords.x, coords.y]
	position = Vector3(float(coords.x) * CHUNK_SIZE, 0.0, float(coords.y) * CHUNK_SIZE)

	_generate_terrain_mesh()
	_build_chunk_landmark()
	_populate_multimesh_grass()
	_populate_harvestables()
	_spawn_altars_in_chunk()


func remove_harvestable_by_uid(uid: String) -> void:
	if _harvestables.has(uid):
		var node: Node = _harvestables[uid]
		if is_instance_valid(node):
			node.queue_free()
		_harvestables.erase(uid)


func respawn_harvestable_by_uid(uid: String) -> bool:
	if _harvestables.has(uid) and is_instance_valid(_harvestables[uid]):
		return false
	if not _prop_specs.has(uid):
		return false
	var spec: Dictionary = _prop_specs[uid] as Dictionary
	var local_pos: Vector3 = spec["pos"] as Vector3
	var world_pos: Vector3 = position + local_pos
	for bp: Node in get_tree().get_nodes_in_group(&"build_pieces"):
		if bp is Node3D and (bp as Node3D).global_position.distance_squared_to(world_pos) < 6.25:
			return false
	var node: HarvestableNode = _make_biome_harvestable(uid, spec["biome"] as WorldSeedGenerator.Biome, float(spec["roll"]))
	if node == null:
		return false
	add_child(node)
	node.position = local_pos
	node.rotation.y = float(spec["rot_y"])
	_harvestables[uid] = node
	return true


func register_destructible(uid: String, node: Node) -> void:
	_harvestables[uid] = node


func apply_remote_harvestable_damage(uid: String, new_hp: float) -> void:
	if _harvestables.has(uid):
		var node: Node = _harvestables[uid]
		if is_instance_valid(node) and node.has_method(&"apply_remote_damage"):
			node.call(&"apply_remote_damage", new_hp)


func _generate_terrain_mesh() -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA8_UNORM)

	var step: float = CHUNK_SIZE / float(SUBDIVISIONS)
	var origin_x: float = float(chunk_coords.x) * CHUNK_SIZE
	var origin_z: float = float(chunk_coords.y) * CHUNK_SIZE

	var nearby_lms: Array[Dictionary] = []
	for dz_n: int in range(-1, 2):
		for dx_n: int in range(-1, 2):
			var n_lm: Dictionary = _generator.get_landmark_for_chunk(chunk_coords + Vector2i(dx_n, dz_n))
			if not n_lm.is_empty():
				nearby_lms.append(n_lm)

	var heights: PackedFloat32Array = PackedFloat32Array()
	var colors: PackedColorArray = PackedColorArray()
	var splats: PackedColorArray = PackedColorArray()
	var verts_per_row: int = SUBDIVISIONS + 1
	heights.resize(verts_per_row * verts_per_row)
	colors.resize(verts_per_row * verts_per_row)
	splats.resize(verts_per_row * verts_per_row)

	# Pass 1: Sample heightfield once per vertex + cosine foundation apron flattening around ruins
	for gz: int in range(verts_per_row):
		for gx: int in range(verts_per_row):
			var wx: float = origin_x + float(gx) * step
			var wz: float = origin_z + float(gz) * step
			var h: float = _generator.get_height(wx, wz)
			for n_lm: Dictionary in nearby_lms:
				var lp: Vector3 = n_lm["pos"] as Vector3
				var flat_r: float = float(n_lm.get("flatten_radius", 7.0))
				var d: float = Vector2(wx - lp.x, wz - lp.z).length()
				if d < flat_r + 4.0:
					var t: float = clampf((d - flat_r) / 4.0, 0.0, 1.0)
					var blend: float = 0.5 + 0.5 * cos(t * PI)
					h = lerpf(h, lp.y, blend)
			heights[gz * verts_per_row + gx] = h

	# Pass 2: Compute biome colors, slope cliff blending, shorelines, and elevation tint
	for gz: int in range(verts_per_row):
		for gx: int in range(verts_per_row):
			var idx: int = gz * verts_per_row + gx
			var wx: float = origin_x + float(gx) * step
			var wz: float = origin_z + float(gz) * step
			var h: float = heights[idx]
			var biome: WorldSeedGenerator.Biome = _generator.get_biome_at_height(wx, wz, h)
			var col: Color = WorldSeedGenerator.get_biome_color(biome)

			var h_l: float = heights[gz * verts_per_row + (gx - 1)] if gx > 0 else _generator.get_height(wx - step, wz)
			var h_r: float = heights[gz * verts_per_row + (gx + 1)] if gx < SUBDIVISIONS else _generator.get_height(wx + step, wz)
			var h_u: float = heights[(gz - 1) * verts_per_row + gx] if gz > 0 else _generator.get_height(wx, wz - step)
			var h_d: float = heights[(gz + 1) * verts_per_row + gx] if gz < SUBDIVISIONS else _generator.get_height(wx, wz + step)
			var slope: float = Vector2(h_r - h_l, h_d - h_u).length() / (2.0 * step)

			if h < -1.0:
				var depth_t: float = clampf((-h - 1.0) / 14.0, 0.0, 1.0)
				col = Color(0.20, 0.27, 0.34).lerp(Color(0.08, 0.12, 0.18), depth_t)
			elif h > -0.8 and h < 1.3 and biome != WorldSeedGenerator.Biome.SWAMPS and biome != WorldSeedGenerator.Biome.ASHLANDS:
				var sand_t: float = clampf(1.0 - absf(h - 0.25) / 1.15, 0.0, 1.0)
				col = col.lerp(Color(0.76, 0.68, 0.48), sand_t * 0.72)
			else:
				var elev_t: float = clampf((h - 4.0) / 40.0, -0.08, 0.14)
				col = col.lightened(elev_t) if elev_t > 0.0 else col.darkened(-elev_t)

			if slope > 0.46 and h > -0.5:
				var rock_col: Color = Color(0.36, 0.37, 0.40)
				if biome == WorldSeedGenerator.Biome.ASHLANDS:
					rock_col = Color(0.22, 0.16, 0.15)
				elif biome == WorldSeedGenerator.Biome.DEEP_NORTH:
					rock_col = Color(0.56, 0.66, 0.74)
				var rock_t: float = clampf((slope - 0.46) / 0.42, 0.0, 0.92)
				col = col.lerp(rock_col, rock_t)

			colors[idx] = col
			splats[idx] = _generator.get_biome_weights(wx, wz, h)

	for gz: int in range(SUBDIVISIONS):
		for gx: int in range(SUBDIVISIONS):
			var i00: int = gz * verts_per_row + gx
			var i10: int = gz * verts_per_row + (gx + 1)
			var i01: int = (gz + 1) * verts_per_row + gx
			var i11: int = (gz + 1) * verts_per_row + (gx + 1)

			var p00: Vector3 = Vector3(float(gx) * step, heights[i00], float(gz) * step)
			var p10: Vector3 = Vector3(float(gx + 1) * step, heights[i10], float(gz) * step)
			var p01: Vector3 = Vector3(float(gx) * step, heights[i01], float(gz + 1) * step)
			var p11: Vector3 = Vector3(float(gx + 1) * step, heights[i11], float(gz + 1) * step)

			var uv00: Vector2 = Vector2(float(gx) / float(SUBDIVISIONS), float(gz) / float(SUBDIVISIONS))
			var uv10: Vector2 = Vector2(float(gx + 1) / float(SUBDIVISIONS), float(gz) / float(SUBDIVISIONS))
			var uv01: Vector2 = Vector2(float(gx) / float(SUBDIVISIONS), float(gz + 1) / float(SUBDIVISIONS))
			var uv11: Vector2 = Vector2(float(gx + 1) / float(SUBDIVISIONS), float(gz + 1) / float(SUBDIVISIONS))

			# Triangle 1 (winding CCW facing +Y)
			st.set_color(colors[i00]); st.set_custom(0, splats[i00]); st.set_uv(uv00); st.add_vertex(p00)
			st.set_color(colors[i10]); st.set_custom(0, splats[i10]); st.set_uv(uv10); st.add_vertex(p10)
			st.set_color(colors[i11]); st.set_custom(0, splats[i11]); st.set_uv(uv11); st.add_vertex(p11)

			# Triangle 2
			st.set_color(colors[i00]); st.set_custom(0, splats[i00]); st.set_uv(uv00); st.add_vertex(p00)
			st.set_color(colors[i11]); st.set_custom(0, splats[i11]); st.set_uv(uv11); st.add_vertex(p11)
			st.set_color(colors[i01]); st.set_custom(0, splats[i01]); st.set_uv(uv01); st.add_vertex(p01)

	st.generate_normals()
	var array_mesh: ArrayMesh = st.commit()

	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	mesh_inst.name = "TerrainMesh"
	mesh_inst.mesh = array_mesh
	mesh_inst.material_override = PixelMaterialLibrary.get_terrain_material()
	add_child(mesh_inst)

	var body: StaticBody3D = StaticBody3D.new()
	body.name = "TerrainCollision"
	body.add_to_group(&"terrain_ground")
	body.collision_layer = 1 # Layer 1: Terrain
	body.collision_mask = 0
	var col_shape: CollisionShape3D = CollisionShape3D.new()
	col_shape.shape = array_mesh.create_trimesh_shape()
	body.add_child(col_shape)
	add_child(body)


func mine_terrain_rock(world_hit_pos: Vector3, dmg: DamageData, _miner: Node = null) -> float:
	if dmg == null or not dmg.is_pickaxe or dmg.amount <= 0.0 or _generator == null:
		return 0.0
	var h: float = _generator.get_height(world_hit_pos.x, world_hit_pos.z)
	if h < -0.35:
		return 0.0
	var step: float = 2.0
	var slope: float = Vector2(
		_generator.get_height(world_hit_pos.x + step, world_hit_pos.z) - _generator.get_height(world_hit_pos.x - step, world_hit_pos.z),
		_generator.get_height(world_hit_pos.x, world_hit_pos.z + step) - _generator.get_height(world_hit_pos.x, world_hit_pos.z - step)
	).length() / (2.0 * step)
	var biome: WorldSeedGenerator.Biome = _generator.get_biome_at_height(world_hit_pos.x, world_hit_pos.z, h)
	var cell: Vector2i = Vector2i(floori(world_hit_pos.x * 0.5), floori(world_hit_pos.z * 0.5))
	var st: Dictionary = _mined_cells.get(cell, {"dmg": 0.0, "yields": 0}) as Dictionary
	if int(st["yields"]) >= TERRAIN_MINE_MAX_YIELDS:
		EventBus.notification_posted.emit(tr("NOTIFY_ROCK_DEPLETED"), Color(0.85, 0.78, 0.62))
		return 0.0

	st["dmg"] = float(st["dmg"]) + dmg.amount
	_mined_cells[cell] = st
	var tree: SceneTree = get_tree()
	if tree != null and tree.current_scene != null:
		DamagePopup3D.spawn(tree.current_scene, world_hit_pos + Vector3(0.0, 0.35, 0.0), "%d" % int(round(dmg.amount)), &"normal")
		_spawn_rock_chip_fx(tree.current_scene, world_hit_pos)
	ProceduralAudio.play_sfx_3d(&"mine_rock", world_hit_pos, -5.0)

	while float(st["dmg"]) >= TERRAIN_MINE_HP and int(st["yields"]) < TERRAIN_MINE_MAX_YIELDS:
		st["dmg"] = float(st["dmg"]) - TERRAIN_MINE_HP
		st["yields"] = int(st["yields"]) + 1
		var is_mountain_or_cliff: bool = biome == WorldSeedGenerator.Biome.MOUNTAINS or slope >= 0.35
		var stone_amt: int = 2 if is_mountain_or_cliff else randi_range(1, 2)
		if tree != null:
			var drop_pos: Vector3 = world_hit_pos + Vector3(randf_range(-0.4, 0.4), 0.55, randf_range(-0.4, 0.4))
			LootPickup.spawn_synced(tree, &"stone", stone_amt, drop_pos, "", true)
			var bonus_id: StringName = _roll_terrain_bonus_mineral(biome, h, slope, dmg.tool_tier)
			if bonus_id != &"":
				var bpos: Vector3 = world_hit_pos + Vector3(randf_range(-0.45, 0.45), 0.65, randf_range(-0.45, 0.45))
				LootPickup.spawn_synced(tree, bonus_id, 1, bpos, "", true)
		EventBus.task_event_triggered.emit(&"node_harvested", &"stone", stone_amt)
	return dmg.amount


func _roll_terrain_bonus_mineral(biome: WorldSeedGenerator.Biome, h: float, slope: float, tool_tier: int) -> StringName:
	var r: float = randf()
	match biome:
		WorldSeedGenerator.Biome.MOUNTAINS:
			if (h >= 24.0 or tool_tier >= 2) and r < 0.20:
				return &"silver_ore"
			if r < 0.52:
				return &"obsidian"
		WorldSeedGenerator.Biome.BLACK_FOREST:
			if r < 0.26:
				return &"copper_ore"
			if r < 0.46:
				return &"flint"
		WorldSeedGenerator.Biome.SWAMPS:
			if r < 0.20:
				return &"iron_scrap"
		WorldSeedGenerator.Biome.MISTLANDS:
			if r < 0.34:
				return &"black_marble"
		WorldSeedGenerator.Biome.ASHLANDS:
			if r < 0.22:
				return &"flametal_ore"
		WorldSeedGenerator.Biome.DEEP_NORTH:
			if r < 0.24:
				return &"silver_ore"
		_:
			if (h < 4.5 or slope >= 0.35) and r < 0.28:
				return &"flint"
	return &""


func _spawn_rock_chip_fx(host: Node, hit_pos: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mat: Material = PixelMaterialLibrary.get_material(&"stone_chip", Color(0.50, 0.52, 0.55), 0.92)
	for i: int in range(3):
		var chip: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(0.11, 0.09, 0.11)
		chip.mesh = bm
		chip.material_override = mat
		chip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.add_child(chip)
		chip.global_position = hit_pos + Vector3(0.0, 0.12, 0.0)
		var ang: float = float(i) * (TAU / 3.0) + randf_range(-0.4, 0.4)
		var end_pos: Vector3 = hit_pos + Vector3(cos(ang) * 0.65, 0.38 + randf_range(0.0, 0.25), sin(ang) * 0.65)
		var tw: Tween = chip.create_tween().set_parallel(true)
		tw.tween_property(chip, "global_position", end_pos, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(chip, "scale", Vector3.ONE * 0.05, 0.28)
		tw.chain().tween_callback(chip.queue_free)


static func _get_cached_prop_scene(path: String) -> PackedScene:
	if _prop_scene_cache.has(path):
		return _prop_scene_cache[path] as PackedScene
	var ps: PackedScene = load(path) as PackedScene if ResourceLoader.exists(path) else null
	_prop_scene_cache[path] = ps
	return ps


func _spawn_landmark_prop(parent: Node3D, piece_id: StringName, local_pos: Vector3, rot_y: float, p_scale: Vector3 = Vector3.ONE, fallback_size: Vector3 = Vector3(1.5, 2.0, 1.5), fallback_col: Color = Color(0.45, 0.46, 0.50)) -> void:
	var ps: PackedScene = null
	if piece_id == &"ore_boulder":
		ps = _get_cached_prop_scene("res://assets/models/world/ores/ore_boulder.glb")
	else:
		ps = BuildPiece.preload_piece_scene(piece_id)

	var visual: Node3D = null
	if ps != null:
		visual = ps.instantiate() as Node3D
		if visual != null:
			VisualRigAdapter.apply_nearest_filter(visual)
	if visual == null:
		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = fallback_size
		mi.mesh = bm
		mi.position.y = fallback_size.y * 0.5
		mi.material_override = PixelMaterialLibrary.get_material(piece_id, fallback_col)
		visual = mi

	visual.position = local_pos
	visual.rotation.y = rot_y
	visual.scale = p_scale
	parent.add_child(visual)

	var col: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = fallback_size * p_scale
	col.shape = bs
	col.position = local_pos + Vector3(0.0, bs.size.y * 0.5, 0.0)
	col.rotation.y = rot_y
	parent.add_child(col)


func _build_chunk_landmark() -> void:
	var lm: Dictionary = _generator.get_landmark_for_chunk(chunk_coords)
	if not lm.is_empty():
		var wpos: Vector3 = lm["pos"] as Vector3
		var origin_x: float = float(chunk_coords.x) * CHUNK_SIZE
		var origin_z: float = float(chunk_coords.y) * CHUNK_SIZE
		_landmark_local_pos = Vector2(wpos.x - origin_x, wpos.z - origin_z)
		POISpawner.build_ruin(self, lm, _generator.world_seed, chunk_key)

	var d_info: Dictionary = _generator.get_dungeon_entrance_for_chunk(chunk_coords)
	if not d_info.is_empty():
		var dpos: Vector3 = d_info["pos"] as Vector3
		var portal: DungeonPortal = DungeonPortal.new()
		portal.setup(d_info["dungeon_type"] as StringName, int(d_info["zx"]), int(d_info["zz"]), _generator.world_seed)
		portal.position = Vector3(dpos.x - float(chunk_coords.x) * CHUNK_SIZE, dpos.y, dpos.z - float(chunk_coords.y) * CHUNK_SIZE)
		portal.rotation.y = float(d_info.get("rot_y", 0.0))
		add_child(portal)


static func _get_grass_tuft_mesh() -> ArrayMesh:
	if _grass_tuft_mesh != null:
		return _grass_tuft_mesh
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 3-blade curved tapered grass tuft (9 tris total, base rooted at y = 0.0)
	for i: int in range(3):
		var yaw: float = float(i) * (TAU / 3.0) + 0.25
		var fwd: Vector3 = Vector3(cos(yaw), 0.0, sin(yaw))
		var side: Vector3 = Vector3(-fwd.z, 0.0, fwd.x)
		var h: float = 0.56 if i == 0 else (0.48 if i == 1 else 0.42)
		var lean: float = 0.14 if i == 0 else 0.19
		var b0: Vector3 = fwd * 0.05
		var b_l: Vector3 = b0 - side * 0.075
		var b_r: Vector3 = b0 + side * 0.075
		var m_l: Vector3 = b0 + fwd * (lean * 0.45) + Vector3(0.0, h * 0.55, 0.0) - side * 0.048
		var m_r: Vector3 = b0 + fwd * (lean * 0.45) + Vector3(0.0, h * 0.55, 0.0) + side * 0.048
		var tip: Vector3 = b0 + fwd * lean + Vector3(0.0, h, 0.0)
		var col_base: Color = Color(0.72, 0.78, 0.70)
		var col_mid: Color = Color(0.92, 0.96, 0.88)
		var col_tip: Color = Color(1.0, 1.0, 0.94)
		st.set_uv(Vector2(0.0, 0.0)); st.set_color(col_base); st.add_vertex(b_l)
		st.set_uv(Vector2(1.0, 0.0)); st.set_color(col_base); st.add_vertex(b_r)
		st.set_uv(Vector2(1.0, 0.55)); st.set_color(col_mid); st.add_vertex(m_r)
		st.set_uv(Vector2(0.0, 0.0)); st.set_color(col_base); st.add_vertex(b_l)
		st.set_uv(Vector2(1.0, 0.55)); st.set_color(col_mid); st.add_vertex(m_r)
		st.set_uv(Vector2(0.0, 0.55)); st.set_color(col_mid); st.add_vertex(m_l)
		st.set_uv(Vector2(0.0, 0.55)); st.set_color(col_mid); st.add_vertex(m_l)
		st.set_uv(Vector2(1.0, 0.55)); st.set_color(col_mid); st.add_vertex(m_r)
		st.set_uv(Vector2(0.5, 1.0)); st.set_color(col_tip); st.add_vertex(tip)
	st.generate_normals()
	_grass_tuft_mesh = st.commit()
	return _grass_tuft_mesh


func _populate_multimesh_grass() -> void:
	# Batch curved 3-blade grass tufts into a single MultiMeshInstance3D draw call per chunk
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("%d_%d_%d_grass" % [_generator.world_seed, chunk_coords.x, chunk_coords.y])

	var origin_x: float = float(chunk_coords.x) * CHUNK_SIZE
	var origin_z: float = float(chunk_coords.y) * CHUNK_SIZE
	var transforms: Array[Transform3D] = []
	var tuft_colors: Array[Color] = []
	var tuft_custom: Array[Color] = []

	for _i: int in range(84):
		var lx: float = rng.randf_range(1.0, CHUNK_SIZE - 1.0)
		var lz: float = rng.randf_range(1.0, CHUNK_SIZE - 1.0)
		if Vector2(lx, lz).distance_squared_to(_landmark_local_pos) < 36.0:
			continue
		var wx: float = origin_x + lx
		var wz: float = origin_z + lz
		var h: float = _generator.get_height(wx, wz)
		if h < 1.0:
			continue
		var biome: WorldSeedGenerator.Biome = _generator.get_biome_at_height(wx, wz, h)
		if biome in [WorldSeedGenerator.Biome.OCEAN, WorldSeedGenerator.Biome.MOUNTAINS, WorldSeedGenerator.Biome.DEEP_NORTH]:
			continue
		# Skip steep rock cliffs and partially align tuft to terrain normal
		var hx: float = _generator.get_height(wx + 1.0, wz)
		var hz: float = _generator.get_height(wx, wz + 1.0)
		var surf_n: Vector3 = Vector3(h - hx, 1.0, h - hz).normalized()
		if surf_n.y < 0.74:
			continue
		var up_dir: Vector3 = Vector3.UP.slerp(surf_n, 0.4).normalized()
		var align_b: Basis = VegetationScatterer._basis_from_up(up_dir)
		var s: float = rng.randf_range(0.75, 1.45)
		var basis: Basis = (align_b * Basis(Vector3.UP, rng.randf_range(0.0, TAU))).scaled(Vector3(s, s, s))
		transforms.append(Transform3D(basis, Vector3(lx, h - 0.04, lz)))
		tuft_colors.append(WorldSeedGenerator.get_biome_color(biome).lightened(0.14))
		tuft_custom.append(Color(rng.randf(), rng.randf(), inverse_lerp(0.75, 1.45, s), 1.0))

	if transforms.is_empty():
		return

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _get_grass_tuft_mesh()
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_color(i, tuft_colors[i])
		mm.set_instance_custom_data(i, tuft_custom[i])

	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "GrassMultiMesh"
	mmi.multimesh = mm
	mmi.material_override = PixelMaterialLibrary.get_grass_shader_material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _populate_harvestables() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("%d_%d_%d_props" % [_generator.world_seed, chunk_coords.x, chunk_coords.y])

	var origin_x: float = float(chunk_coords.x) * CHUNK_SIZE
	var origin_z: float = float(chunk_coords.y) * CHUNK_SIZE
	var placed_pts: Array[Vector2] = []

	for i: int in range(22):
		var lx: float = rng.randf_range(3.0, CHUNK_SIZE - 3.0)
		var lz: float = rng.randf_range(3.0, CHUNK_SIZE - 3.0)
		var local_v: Vector2 = Vector2(lx, lz)
		if local_v.distance_squared_to(_landmark_local_pos) < 64.0:
			continue

		var wx: float = origin_x + lx
		var wz: float = origin_z + lz

		# Keep central Sacrificial Stones clearing unobstructed
		if Vector2(wx, wz).length() < 18.0:
			continue

		# Subtle grove clustering to form natural clearings and denser woods
		var cluster: float = sin(wx * 0.08) * cos(wz * 0.08)
		if cluster < -0.45 and rng.randf() < 0.65:
			continue

		# Enforce minimum spacing between harvestable props
		var too_close: bool = false
		for p: Vector2 in placed_pts:
			if local_v.distance_squared_to(p) < 10.24: # 3.2m^2
				too_close = true
				break
		if too_close:
			continue

		var h: float = _generator.get_height(wx, wz)
		if h < 0.8:
			continue

		var uid: String = "%s_p%d" % [chunk_key, i]
		var biome: WorldSeedGenerator.Biome = _generator.get_biome_at_height(wx, wz, h)
		var roll: float = rng.randf()
		var rot_y: float = rng.randf_range(0.0, TAU)
		_prop_specs[uid] = {"pos": Vector3(lx, h, lz), "rot_y": rot_y, "biome": biome, "roll": roll}
		placed_pts.append(local_v)
		if SaveManager.is_harvestable_removed(chunk_key, uid):
			continue

		var node: HarvestableNode = _make_biome_harvestable(uid, biome, roll)
		if node == null:
			continue
		add_child(node)
		node.position = Vector3(lx, h, lz)
		node.rotation.y = rot_y
		_harvestables[uid] = node

	# Chance to place a Vegvisir Runestone POI pointing to the biome's boss altar
	if (absi(chunk_coords.x) + absi(chunk_coords.y)) % 3 == 1:
		var vx: float = origin_x + 32.0
		var vz: float = origin_z + 32.0
		if Vector2(32.0, 32.0).distance_squared_to(_landmark_local_pos) >= 64.0:
			var vh: float = _generator.get_height(vx, vz)
			if vh >= 1.2 and Vector2(vx, vz).length() > 26.0:
				var biome: WorldSeedGenerator.Biome = _generator.get_biome_at_height(vx, vz, vh)
				var boss: BossData = ItemDatabase.get_boss_for_biome(int(biome))
				if boss != null:
					var veg: HarvestableNode = HarvestableNode.new()
					veg.setup("%s_veg" % chunk_key, chunk_key, HarvestableNode.NodeKind.VEGVISIR, "Vegvisir", &"", 0, 9999.0, boss.accent_color)
					veg.vegvisir_boss_id = boss.id
					add_child(veg)
					veg.position = Vector3(32.0, vh, 32.0)


func _make_biome_harvestable(uid: String, biome: WorldSeedGenerator.Biome, roll: float) -> HarvestableNode:
	var node: HarvestableNode = HarvestableNode.new()

	match biome:
		WorldSeedGenerator.Biome.MEADOWS:
			if roll < 0.52:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.TREE, "Beech Tree", &"wood", 10, 55.0, Color(0.24, 0.52, 0.20), 0)
			elif roll < 0.68:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.BERRY_BUSH, "Raspberry Bush", &"raspberry", 4, 15.0, Color(0.88, 0.16, 0.26), 0)
			elif roll < 0.80:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.ROCK, "Field Stone", &"stone", 4, 30.0, Color(0.56, 0.58, 0.60), 0)
			elif roll < 0.92:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.ROCK, "River Flint", &"flint", 3, 20.0, Color(0.76, 0.75, 0.72), 0)
			else:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.BEEHIVE, "Wild Beehive", &"honey", 3, 15.0, Color(0.95, 0.76, 0.15), 0)

		WorldSeedGenerator.Biome.BLACK_FOREST:
			if roll < 0.52:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.TREE, "Pine Tree", &"core_wood", 10, 80.0, Color(0.14, 0.34, 0.16), 1)
			elif roll < 0.74:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.ORE, "Copper Deposit", &"copper_ore", 8, 95.0, Color(0.82, 0.48, 0.24), 1, true)
			elif roll < 0.90:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.ORE, "Tin Deposit", &"tin_ore", 6, 75.0, Color(0.75, 0.78, 0.84), 1, true)
			else:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.BERRY_BUSH, "Ancient Sapling", &"ancient_seed", 2, 20.0, Color(0.32, 0.82, 0.28), 0)

		WorldSeedGenerator.Biome.SWAMPS:
			if roll < 0.55:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.TREE, "Ancient Tree", &"ancient_bark", 8, 95.0, Color(0.24, 0.32, 0.18), 1)
			elif roll < 0.85:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.ORE, "Muddy Scrap Pile", &"iron_scrap", 8, 110.0, Color(0.46, 0.50, 0.54), 1, true)
			else:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.ROCK, "Bone Pile", &"withered_bone", 4, 30.0, Color(0.84, 0.82, 0.74), 0)

		WorldSeedGenerator.Biome.MOUNTAINS:
			if roll < 0.45:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.ORE, "Silver Vein", &"silver_ore", 8, 140.0, Color(0.86, 0.92, 0.98), 2, true)
			elif roll < 0.80:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.TREE, "Frost Fir", &"core_wood", 10, 90.0, Color(0.55, 0.68, 0.74), 1)
			else:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.ROCK, "Dragon Nest", &"dragon_egg", 1, 30.0, Color(0.76, 0.42, 0.90), 0)

		WorldSeedGenerator.Biome.PLAINS:
			if roll < 0.30:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.BERRY_BUSH, "Cloudberry Patch", &"cloudberry", 5, 15.0, Color(0.95, 0.68, 0.18), 0)
			elif roll < 0.45:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.BERRY_BUSH, "Wild Flax Patch", &"flax", 6, 15.0, Color(0.86, 0.80, 0.42), 0)
			elif roll < 0.60:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.BERRY_BUSH, "Wild Barley Patch", &"barley", 6, 15.0, Color(0.88, 0.72, 0.28), 0)
			elif roll < 0.80:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.TREE, "Birch Tree", &"wood", 12, 95.0, Color(0.76, 0.66, 0.24), 1)
			else:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.ORE, "Fuling Scrap Ore", &"black_metal_scrap", 6, 130.0, Color(0.28, 0.65, 0.38), 2, true)

		WorldSeedGenerator.Biome.MISTLANDS:
			if roll < 0.45:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.TREE, "Yggdrasil Shoot", &"yggdrasil_wood", 10, 140.0, Color(0.46, 0.36, 0.60), 2)
			elif roll < 0.80:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.ORE, "Black Marble Monolith", &"black_marble", 10, 150.0, Color(0.24, 0.26, 0.32), 2, true)
			else:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.ORE, "Eitr Sap Root", &"refined_eitr", 5, 100.0, Color(0.72, 0.30, 0.96), 1, true)

		WorldSeedGenerator.Biome.ASHLANDS:
			if roll < 0.45:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.TREE, "Ashwood Tree", &"ashwood", 10, 140.0, Color(0.32, 0.26, 0.26), 2)
			else:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.ORE, "Flametal Spire", &"flametal_ore", 8, 180.0, Color(0.94, 0.36, 0.14), 2, true)

		WorldSeedGenerator.Biome.DEEP_NORTH:
			if roll < 0.55:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.ORE, "Frost Alloy Glacier", &"frost_alloy", 8, 190.0, Color(0.56, 0.88, 1.0), 2, true)
			else:
				node.setup(uid, chunk_key, HarvestableNode.NodeKind.ROCK, "Jotunn Shrine", &"jotunn_heart", 1, 50.0, Color(0.42, 0.82, 1.0), 0)

		_:
			node.queue_free()
			return null

	return node


func _spawn_altars_in_chunk() -> void:
	var all_altars: Dictionary = _generator.get_all_altar_positions()
	var origin_x: float = float(chunk_coords.x) * CHUNK_SIZE
	var origin_z: float = float(chunk_coords.y) * CHUNK_SIZE

	for boss_id: StringName in all_altars.keys():
		var pos: Vector3 = all_altars[boss_id]
		if pos.x >= origin_x and pos.x < origin_x + CHUNK_SIZE and pos.z >= origin_z and pos.z < origin_z + CHUNK_SIZE:
			var altar: ForsakenAltar = ForsakenAltar.new()
			altar.setup(boss_id)
			add_child(altar)
			altar.position = Vector3(pos.x - origin_x, pos.y, pos.z - origin_z)
