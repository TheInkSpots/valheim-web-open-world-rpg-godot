class_name TerrainChunk
extends Node3D
## 64m x 64m procedural terrain zone (ZDO chunk).
## Builds low-poly stylized terrain mesh + collision, MultiMeshInstance3D batched grass,
## and deterministic harvestables respecting SaveManager delta removals.

const CHUNK_SIZE: float = 64.0
const SUBDIVISIONS: int = 16 # 4m grid resolution -> crisp Valheim low-poly look & fast WebGL gen

var chunk_coords: Vector2i = Vector2i.ZERO
var chunk_key: String = "0,0"
var _generator: WorldSeedGenerator
var _harvestables: Dictionary = {} # uid -> HarvestableNode


func build_chunk(coords: Vector2i, generator: WorldSeedGenerator) -> void:
	chunk_coords = coords
	chunk_key = "%d,%d" % [coords.x, coords.y]
	_generator = generator
	name = "Chunk_%d_%d" % [coords.x, coords.y]
	position = Vector3(float(coords.x) * CHUNK_SIZE, 0.0, float(coords.y) * CHUNK_SIZE)

	_generate_terrain_mesh()
	_populate_multimesh_grass()
	_populate_harvestables()
	_spawn_altars_in_chunk()


func remove_harvestable_by_uid(uid: String) -> void:
	if _harvestables.has(uid):
		var node: Node = _harvestables[uid]
		if is_instance_valid(node):
			node.queue_free()
		_harvestables.erase(uid)


func apply_remote_harvestable_damage(uid: String, new_hp: float) -> void:
	if _harvestables.has(uid):
		var node: Node = _harvestables[uid]
		if is_instance_valid(node) and node.has_method(&"apply_remote_damage"):
			node.call(&"apply_remote_damage", new_hp)


func _generate_terrain_mesh() -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var step: float = CHUNK_SIZE / float(SUBDIVISIONS)
	var origin_x: float = float(chunk_coords.x) * CHUNK_SIZE
	var origin_z: float = float(chunk_coords.y) * CHUNK_SIZE

	var heights: PackedFloat32Array = PackedFloat32Array()
	var colors: PackedColorArray = PackedColorArray()
	var verts_per_row: int = SUBDIVISIONS + 1
	heights.resize(verts_per_row * verts_per_row)
	colors.resize(verts_per_row * verts_per_row)

	for gz: int in range(verts_per_row):
		for gx: int in range(verts_per_row):
			var lx: float = float(gx) * step
			var lz: float = float(gz) * step
			var wx: float = origin_x + lx
			var wz: float = origin_z + lz
			var h: float = _generator.get_height(wx, wz)
			var biome: WorldSeedGenerator.Biome = _generator.get_biome(wx, wz)
			var col: Color = WorldSeedGenerator.get_biome_color(biome)
			# Beach sand tint near sea level
			if h > -0.7 and h < 1.3 and biome != WorldSeedGenerator.Biome.SWAMPS and biome != WorldSeedGenerator.Biome.ASHLANDS:
				col = col.lerp(Color(0.76, 0.68, 0.48), 0.65)
			elif h < -1.0:
				col = Color(0.18, 0.24, 0.30)
			var idx: int = gz * verts_per_row + gx
			heights[idx] = h
			colors[idx] = col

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
			st.set_color(colors[i00]); st.set_uv(uv00); st.add_vertex(p00)
			st.set_color(colors[i10]); st.set_uv(uv10); st.add_vertex(p10)
			st.set_color(colors[i11]); st.set_uv(uv11); st.add_vertex(p11)

			# Triangle 2
			st.set_color(colors[i00]); st.set_uv(uv00); st.add_vertex(p00)
			st.set_color(colors[i11]); st.set_uv(uv11); st.add_vertex(p11)
			st.set_color(colors[i01]); st.set_uv(uv01); st.add_vertex(p01)

	st.generate_normals()
	var array_mesh: ArrayMesh = st.commit()

	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	mesh_inst.name = "TerrainMesh"
	mesh_inst.mesh = array_mesh
	mesh_inst.material_override = PixelMaterialLibrary.get_terrain_material()
	add_child(mesh_inst)

	var body: StaticBody3D = StaticBody3D.new()
	body.name = "TerrainCollision"
	body.collision_layer = 1 # Layer 1: Terrain
	body.collision_mask = 0
	var col_shape: CollisionShape3D = CollisionShape3D.new()
	col_shape.shape = array_mesh.create_trimesh_shape()
	body.add_child(col_shape)
	add_child(body)


func _populate_multimesh_grass() -> void:
	# Batch grass tufts into a single MultiMeshInstance3D draw call per chunk
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("%d_%d_%d_grass" % [_generator.world_seed, chunk_coords.x, chunk_coords.y])

	var origin_x: float = float(chunk_coords.x) * CHUNK_SIZE
	var origin_z: float = float(chunk_coords.y) * CHUNK_SIZE
	var transforms: Array[Transform3D] = []
	var tuft_colors: Array[Color] = []

	for _i: int in range(72):
		var lx: float = rng.randf_range(1.0, CHUNK_SIZE - 1.0)
		var lz: float = rng.randf_range(1.0, CHUNK_SIZE - 1.0)
		var wx: float = origin_x + lx
		var wz: float = origin_z + lz
		var h: float = _generator.get_height(wx, wz)
		if h < 1.0:
			continue
		var biome: WorldSeedGenerator.Biome = _generator.get_biome(wx, wz)
		if biome in [WorldSeedGenerator.Biome.OCEAN, WorldSeedGenerator.Biome.MOUNTAINS, WorldSeedGenerator.Biome.DEEP_NORTH]:
			continue
		var s: float = rng.randf_range(0.65, 1.35)
		var basis: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s))
		transforms.append(Transform3D(basis, Vector3(lx, h + 0.25 * s, lz)))
		tuft_colors.append(WorldSeedGenerator.get_biome_color(biome).lightened(0.12))

	if transforms.is_empty():
		return

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var blade: BoxMesh = BoxMesh.new()
	blade.size = Vector3(0.28, 0.55, 0.28)
	mm.mesh = blade
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_color(i, tuft_colors[i])

	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "GrassMultiMesh"
	mmi.multimesh = mm
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _populate_harvestables() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("%d_%d_%d_props" % [_generator.world_seed, chunk_coords.x, chunk_coords.y])

	var origin_x: float = float(chunk_coords.x) * CHUNK_SIZE
	var origin_z: float = float(chunk_coords.y) * CHUNK_SIZE

	for i: int in range(18):
		var lx: float = rng.randf_range(3.0, CHUNK_SIZE - 3.0)
		var lz: float = rng.randf_range(3.0, CHUNK_SIZE - 3.0)
		var wx: float = origin_x + lx
		var wz: float = origin_z + lz

		# Keep central Sacrificial Stones clearing unobstructed
		if Vector2(wx, wz).length() < 18.0:
			continue

		var h: float = _generator.get_height(wx, wz)
		if h < 0.8:
			continue

		var uid: String = "%s_p%d" % [chunk_key, i]
		if SaveManager.is_harvestable_removed(chunk_key, uid):
			continue

		var biome: WorldSeedGenerator.Biome = _generator.get_biome(wx, wz)
		var node: HarvestableNode = _make_biome_harvestable(uid, biome, rng)
		if node == null:
			continue
		add_child(node)
		node.position = Vector3(lx, h, lz)
		node.rotation.y = rng.randf_range(0.0, TAU)
		_harvestables[uid] = node

	# Chance to place a Vegvisir Runestone POI pointing to the biome's boss altar
	if (absi(chunk_coords.x) + absi(chunk_coords.y)) % 3 == 1:
		var vx: float = origin_x + 32.0
		var vz: float = origin_z + 32.0
		var vh: float = _generator.get_height(vx, vz)
		if vh >= 1.2 and Vector2(vx, vz).length() > 26.0:
			var biome: WorldSeedGenerator.Biome = _generator.get_biome(vx, vz)
			var boss: BossData = ItemDatabase.get_boss_for_biome(int(biome))
			if boss != null:
				var veg: HarvestableNode = HarvestableNode.new()
				veg.setup("%s_veg" % chunk_key, chunk_key, HarvestableNode.NodeKind.VEGVISIR, "Vegvisir", &"", 0, 9999.0, boss.accent_color)
				veg.vegvisir_boss_id = boss.id
				add_child(veg)
				veg.position = Vector3(32.0, vh, 32.0)


func _make_biome_harvestable(uid: String, biome: WorldSeedGenerator.Biome, rng: RandomNumberGenerator) -> HarvestableNode:
	var roll: float = rng.randf()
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
