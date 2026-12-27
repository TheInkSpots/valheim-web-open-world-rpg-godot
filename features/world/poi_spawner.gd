class_name POISpawner
extends RefCounted
## Builds all 9 deterministic static ruin archetypes on collision layer 1
## with -2.0m foundation skirts, single-roll RuinLootChest, BreakableCrates,
## optional Beehives/Vegvisirs/Mountain hearth, and snow overlay caps.
## Static ruins NEVER join "build_pieces".


static func build_ruin(chunk_node: Node3D, lm: Dictionary, world_seed: int, chunk_key: String) -> StaticBody3D:
	var wpos: Vector3 = lm["pos"] as Vector3
	var rtype: StringName = lm["type"] as StringName
	var rot_y: float = float(lm.get("rot_y", 0.0))
	var biome: WorldSeedGenerator.Biome = int(lm.get("biome", 0)) as WorldSeedGenerator.Biome
	var cfg_path: String = String(lm.get("config_path", ""))
	var cfg: RuinConfig = load(cfg_path) as RuinConfig if (not cfg_path.is_empty() and ResourceLoader.exists(cfg_path)) else null

	var origin_x: float = chunk_node.position.x
	var origin_z: float = chunk_node.position.z
	var lx: float = wpos.x - origin_x
	var lz: float = wpos.z - origin_z

	var root: StaticBody3D = StaticBody3D.new()
	root.name = "Landmark_%s" % String(rtype)
	root.collision_layer = 1
	root.collision_mask = 0
	root.add_to_group(&"world_ruins")
	root.position = Vector3(lx, wpos.y, lz)
	root.rotation.y = rot_y
	chunk_node.add_child(root)

	var skirt_d: float = cfg.skirt_depth if cfg != null else 2.0
	var is_snowy: bool = biome in [WorldSeedGenerator.Biome.MOUNTAINS, WorldSeedGenerator.Biome.DEEP_NORTH]

	# Always add a -2.0m foundation skirt so walls never float on slopes
	var part_idx: Array[int] = [0]
	_add_box_part(root, Vector3(0.0, -skirt_d * 0.5, 0.0), Vector3(5.6, skirt_d, 5.6), Color(0.38, 0.40, 0.42), &"ruin_skirt", true)

	match rtype:
		&"ruin_meadows_shack":
			# Two-story timber Viking longhouse cabin (~5.6m tall)
			for floor_y: float in [0.0, 2.0]:
				_spawn_piece_mesh(chunk_node, root, chunk_key, rtype, part_idx, &"wood_wall", Vector3(-2.0, floor_y, 0.0), PI * 0.5, Vector3.ONE, Vector3(2.0, 2.0, 0.25), Color(0.48, 0.34, 0.20))
				_spawn_piece_mesh(chunk_node, root, chunk_key, rtype, part_idx, &"wood_wall", Vector3(2.0, floor_y, 0.0), PI * 0.5, Vector3.ONE, Vector3(2.0, 2.0, 0.25), Color(0.48, 0.34, 0.20))
				_spawn_piece_mesh(chunk_node, root, chunk_key, rtype, part_idx, &"wood_wall", Vector3(0.0, floor_y, -2.0), 0.0, Vector3.ONE, Vector3(2.0, 2.0, 0.25), Color(0.48, 0.34, 0.20))
			for px: float in [-2.0, 2.0]:
				for pz: float in [-2.0, 2.0]:
					_spawn_piece_mesh(chunk_node, root, chunk_key, rtype, part_idx, &"wood_pole_4m", Vector3(px, 0.0, pz), 0.0, Vector3(1.0, 1.1, 1.0), Vector3(0.30, 4.4, 0.30), Color(0.42, 0.28, 0.16))
			_spawn_piece_mesh(chunk_node, root, chunk_key, rtype, part_idx, &"wood_roof_45", Vector3(0.0, 4.0, -1.0), 0.0, Vector3(2.2, 1.0, 1.1), Vector3(4.2, 1.8, 2.2), Color(0.62, 0.52, 0.28))
			_spawn_piece_mesh(chunk_node, root, chunk_key, rtype, part_idx, &"wood_roof_45", Vector3(0.0, 4.0, 1.0), PI, Vector3(2.2, 1.0, 1.1), Vector3(4.2, 1.8, 2.2), Color(0.62, 0.52, 0.28))
		&"ruin_standing_stones", &"stone_circle":
			for i: int in range(6):
				var ang: float = float(i) * (TAU / 6.0)
				var mh: float = 4.6 + float(i % 2) * 1.2
				_add_destructible_box_part(chunk_node, root, chunk_key, rtype, part_idx, Vector3(cos(ang) * 4.4, mh * 0.5, sin(ang) * 4.4), Vector3(0.95, mh, 0.65), Color(0.44, 0.46, 0.50), &"ruin_monolith", ang)
			_add_destructible_box_part(chunk_node, root, chunk_key, rtype, part_idx, Vector3(0.0, 5.2, -3.8), Vector3(4.4, 0.75, 0.95), Color(0.42, 0.44, 0.48), &"ruin_monolith")
			_add_destructible_box_part(chunk_node, root, chunk_key, rtype, part_idx, Vector3(0.0, 0.35, 0.0), Vector3(2.4, 0.7, 1.6), Color(0.42, 0.44, 0.46), &"ruin_slab")
		&"ruin_watchtower", &"watchtower_ruin":
			# 3-tier stone & timber watchtower (~8.2m tall)
			for tier_y: float in [0.0, 2.2]:
				for ox: float in [-1.6, 1.6]:
					for oz: float in [-1.6, 1.6]:
						_spawn_piece_mesh(chunk_node, root, chunk_key, rtype, part_idx, &"stone_wall", Vector3(ox, tier_y, oz), 0.0 if absf(oz) > absf(ox) else PI * 0.5, Vector3(0.85, 1.2, 0.85), Vector3(1.8, 2.2, 0.55), Color(0.50, 0.52, 0.55))
			_add_destructible_box_part(chunk_node, root, chunk_key, rtype, part_idx, Vector3(0.0, 4.5, 0.0), Vector3(4.4, 0.30, 4.4), Color(0.44, 0.30, 0.16), &"ruin_deck")
			for px: float in [-1.7, 1.7]:
				for pz: float in [-1.7, 1.7]:
					_spawn_piece_mesh(chunk_node, root, chunk_key, rtype, part_idx, &"wood_post", Vector3(px, 4.6, pz), 0.0, Vector3(1.1, 1.4, 1.1), Vector3(0.32, 2.8, 0.32), Color(0.42, 0.28, 0.16))
			_spawn_piece_mesh(chunk_node, root, chunk_key, rtype, part_idx, &"wood_roof_45", Vector3(0.0, 7.2, 0.0), 0.0, Vector3(2.0, 1.0, 1.4), Vector3(4.2, 1.4, 4.2), Color(0.58, 0.48, 0.26))
		&"ruin_bf_stone_tower":
			# Two-tier hexagonal Black Forest stone tower (~8.0m tall)
			for i: int in range(6):
				var ang: float = float(i) * (TAU / 6.0)
				_spawn_piece_mesh(chunk_node, root, chunk_key, rtype, part_idx, &"stone_wall", Vector3(cos(ang) * 2.4, 0.0, sin(ang) * 2.4), -ang + PI * 0.5, Vector3(0.95, 1.85, 0.95), Vector3(2.0, 3.7, 0.60), Color(0.42, 0.44, 0.48))
				if i != 0:
					_spawn_piece_mesh(chunk_node, root, chunk_key, rtype, part_idx, &"stone_wall", Vector3(cos(ang) * 2.3, 3.6, sin(ang) * 2.3), -ang + PI * 0.5, Vector3(0.92, 1.75, 0.92), Vector3(1.9, 3.5, 0.55), Color(0.40, 0.42, 0.46))
				_add_destructible_box_part(chunk_node, root, chunk_key, rtype, part_idx, Vector3(cos(ang) * 2.3, 7.4, sin(ang) * 2.3), Vector3(0.95, 1.1, 0.60), Color(0.38, 0.40, 0.45), &"ruin_monolith", -ang + PI * 0.5)
		&"ruin_bf_bridge_outpost":
			_add_destructible_box_part(chunk_node, root, chunk_key, rtype, part_idx, Vector3(-2.6, 2.4, 0.0), Vector3(1.5, 4.8, 3.2), Color(0.42, 0.43, 0.46), &"ruin_abut")
			_add_destructible_box_part(chunk_node, root, chunk_key, rtype, part_idx, Vector3(2.6, 2.4, 0.0), Vector3(1.5, 4.8, 3.2), Color(0.42, 0.43, 0.46), &"ruin_abut")
			_add_destructible_box_part(chunk_node, root, chunk_key, rtype, part_idx, Vector3(0.0, 2.4, 0.0), Vector3(4.2, 0.35, 2.8), Color(0.46, 0.32, 0.18), &"ruin_deck")
			_add_destructible_box_part(chunk_node, root, chunk_key, rtype, part_idx, Vector3(0.0, 5.1, 0.0), Vector3(6.8, 0.85, 1.2), Color(0.40, 0.42, 0.46), &"ruin_abut")
		&"ruin_shipwreck":
			_add_destructible_box_part(chunk_node, root, chunk_key, rtype, part_idx, Vector3(0.0, 0.90, 0.0), Vector3(2.8, 1.6, 7.0), Color(0.42, 0.28, 0.16), &"ruin_hull", 0.0, 0.20)
			_add_destructible_box_part(chunk_node, root, chunk_key, rtype, part_idx, Vector3(0.0, 3.8, -0.4), Vector3(0.34, 6.8, 0.34), Color(0.38, 0.24, 0.14), &"ruin_mast", 0.0, -0.22)
			_add_destructible_box_part(chunk_node, root, chunk_key, rtype, part_idx, Vector3(0.6, 5.6, -0.4), Vector3(3.6, 0.22, 0.22), Color(0.40, 0.26, 0.15), &"ruin_mast", 0.0, 0.18)
		&"ruin_swamp_shack":
			for sx: float in [-1.8, 1.8]:
				for sz: float in [-1.8, 1.8]:
					_add_destructible_box_part(chunk_node, root, chunk_key, rtype, part_idx, Vector3(sx, 1.2, sz), Vector3(0.32, 2.4, 0.32), Color(0.28, 0.24, 0.18), &"ruin_stilt")
			_add_destructible_box_part(chunk_node, root, chunk_key, rtype, part_idx, Vector3(0.0, 2.4, 0.0), Vector3(4.2, 0.26, 4.2), Color(0.30, 0.26, 0.20), &"ruin_swamp_floor")
			for wall_y: float in [2.5, 4.4]:
				_spawn_piece_mesh(chunk_node, root, chunk_key, rtype, part_idx, &"wood_wall", Vector3(0.0, wall_y, -1.8), 0.0, Vector3(1.2, 1.0, 1.0), Vector3(2.4, 2.0, 0.25), Color(0.28, 0.26, 0.20))
				_spawn_piece_mesh(chunk_node, root, chunk_key, rtype, part_idx, &"wood_wall", Vector3(-1.8, wall_y, 0.0), PI * 0.5, Vector3(1.1, 1.0, 1.0), Vector3(2.2, 2.0, 0.25), Color(0.28, 0.26, 0.20))
			_spawn_piece_mesh(chunk_node, root, chunk_key, rtype, part_idx, &"wood_roof_45", Vector3(0.0, 6.2, -0.6), 0.0, Vector3(2.0, 1.0, 1.2), Vector3(4.0, 1.4, 2.8), Color(0.32, 0.30, 0.22))
		&"ruin_mountain_keep":
			# Multi-story fortified stone keep (~8.6m chimney/turret)
			for tier_y: float in [0.0, 2.8]:
				for ox: float in [-2.3, 2.3]:
					_spawn_piece_mesh(chunk_node, root, chunk_key, rtype, part_idx, &"stone_wall", Vector3(ox, tier_y, 0.0), PI * 0.5, Vector3(1.15, 1.45, 1.0), Vector3(2.5, 2.9, 0.65), Color(0.56, 0.58, 0.62))
				_spawn_piece_mesh(chunk_node, root, chunk_key, rtype, part_idx, &"stone_wall", Vector3(0.0, tier_y, -2.3), 0.0, Vector3(1.9, 1.55, 1.0), Vector3(3.8, 3.1, 0.65), Color(0.56, 0.58, 0.62))
			_add_destructible_box_part(chunk_node, root, chunk_key, rtype, part_idx, Vector3(0.0, 4.3, -2.5), Vector3(1.35, 8.6, 1.35), Color(0.48, 0.50, 0.56), &"ruin_chimney")
			_add_destructible_box_part(chunk_node, root, chunk_key, rtype, part_idx, Vector3(-2.4, 3.6, -2.4), Vector3(1.1, 7.2, 1.1), Color(0.52, 0.54, 0.58), &"ruin_pillar")
			_add_destructible_box_part(chunk_node, root, chunk_key, rtype, part_idx, Vector3(2.4, 3.6, -2.4), Vector3(1.1, 7.2, 1.1), Color(0.52, 0.54, 0.58), &"ruin_pillar")
			_spawn_piece_mesh(chunk_node, root, chunk_key, rtype, part_idx, &"campfire", Vector3(0.0, 0.0, -0.5), 0.0, Vector3.ONE, Vector3(1.0, 0.4, 1.0), Color(0.48, 0.40, 0.34))
		&"ruin_plains_pillar_camp":
			for i: int in range(4):
				var ang: float = float(i) * (TAU / 4.0) + 0.4
				_add_destructible_box_part(chunk_node, root, chunk_key, rtype, part_idx, Vector3(cos(ang) * 4.5, 4.25, sin(ang) * 4.5), Vector3(1.25, 8.5, 1.25), Color(0.58, 0.54, 0.42), &"ruin_pillar", ang)
			_add_destructible_box_part(chunk_node, root, chunk_key, rtype, part_idx, Vector3(0.0, 8.75, 0.0), Vector3(6.8, 0.85, 1.4), Color(0.55, 0.51, 0.40), &"ruin_pillar", 0.4)
		_:
			_spawn_piece_mesh(chunk_node, root, chunk_key, rtype, part_idx, &"stone_wall", Vector3(0.0, 0.0, -2.0), 0.0, Vector3(1.1, 1.2, 1.0), Vector3(2.2, 2.4, 0.55), Color(0.50, 0.52, 0.55))
			_spawn_piece_mesh(chunk_node, root, chunk_key, rtype, part_idx, &"stone_wall", Vector3(0.0, 2.2, -2.0), 0.0, Vector3(1.0, 1.1, 1.0), Vector3(2.0, 2.2, 0.55), Color(0.48, 0.50, 0.54))

	if is_snowy:
		PixelMaterialLibrary.apply_snow_overlay(root, 22.0, 1.0)

	# Single-roll deterministic RuinLootChest
	var chest_uid: String = "ruin_chest_%s_%s" % [chunk_key, String(rtype)]
	var chest: RuinLootChest = RuinLootChest.new()
	var chest_name: String = (cfg.display_name if cfg != null else String(rtype)) + " Chest"
	var lt_path: String = cfg.loot_table_path if cfg != null else "res://data/loot_tables/ruin_meadows_shack.tres"
	var roll_seed: int = hash("%d:%s" % [world_seed, chest_uid])
	chest.setup_ruin_chest(chest_uid, chest_name, lt_path, roll_seed)
	chest.position = Vector3(0.0, 2.55 if rtype == &"ruin_swamp_shack" else 0.0, -0.8)
	root.add_child(chest)

	# 2 breakable material crates (skipped if already smashed in SaveManager)
	var crate_drops: Array[StringName] = [&"wood", &"coins"]
	if cfg != null:
		crate_drops = cfg.crate_drops
	for ci: int in range(2):
		var cuid: String = "%s_crate_%d" % [chunk_key, ci]
		if SaveManager.is_harvestable_removed(chunk_key, cuid):
			continue
		var crate: BreakableCrate = BreakableCrate.new()
		crate.setup(cuid, chunk_key, crate_drops, 28.0)
		crate.position = Vector3(-1.3 if ci == 0 else 1.3, 0.0, 0.6)
		root.add_child(crate)

	# Optional wild Beehive (Meadows Shack)
	if cfg != null and cfg.has_beehive:
		var buid: String = "%s_ruin_hive" % chunk_key
		if not SaveManager.is_harvestable_removed(chunk_key, buid):
			var hive: HarvestableNode = HarvestableNode.new()
			hive.setup(buid, chunk_key, HarvestableNode.NodeKind.BEEHIVE, "Wild Beehive", &"honey", 3, 15.0, Color(0.95, 0.76, 0.15), 0)
			hive.position = Vector3(1.1, 0.8, -1.2)
			root.add_child(hive)

	# Optional Vegvisir Runestone (Standing Stones)
	if cfg != null and cfg.has_vegvisir:
		var boss: BossData = ItemDatabase.get_boss_for_biome(int(biome))
		if boss != null:
			var veg: HarvestableNode = HarvestableNode.new()
			veg.setup("%s_ruin_veg" % chunk_key, chunk_key, HarvestableNode.NodeKind.VEGVISIR, "Vegvisir", &"", 0, 9999.0, boss.accent_color)
			veg.vegvisir_boss_id = boss.id
			veg.position = Vector3(0.0, 0.0, 2.2)
			root.add_child(veg)

	# Light deterministic biome guard spawn (disabled when GameConfig.bots_enabled is false)
	if cfg != null and cfg.enemy_id != &"" and cfg.enemy_count > 0 and GameConfig.bots_enabled and NetworkManager.is_world_authority():
		for ei: int in range(mini(cfg.enemy_count, 2)):
			var e: EnemyBase = EnemyBase.new()
			e.configure_archetype(cfg.enemy_id, 0)
			e.position = Vector3(float(ei) * 2.2 - 1.0, 0.6, 2.6)
			root.add_child(e)

	return root


static func _add_box_part(parent: StaticBody3D, pos: Vector3, sz: Vector3, col: Color, key: StringName, with_col: bool, yaw: float = 0.0, roll: float = 0.0) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.rotation = Vector3(0.0, yaw, roll)
	mi.material_override = PixelMaterialLibrary.get_material(key, col)
	parent.add_child(mi)
	if with_col:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		cs.position = pos
		cs.rotation = Vector3(0.0, yaw, roll)
		parent.add_child(cs)


static func _add_destructible_box_part(
	chunk_node: Node3D,
	parent: StaticBody3D,
	chunk_key: String,
	rtype: StringName,
	part_idx: Array[int],
	pos: Vector3,
	sz: Vector3,
	col: Color,
	key: StringName,
	yaw: float = 0.0,
	roll: float = 0.0
) -> void:
	var idx: int = part_idx[0]
	part_idx[0] = idx + 1
	var part_uid: String = "%s_%s_p%d" % [chunk_key, String(rtype), idx]
	if SaveManager.is_harvestable_removed(chunk_key, part_uid):
		return
	var mats: Dictionary = {&"wood": 3}
	var hp_val: float = 50.0
	var is_stone: bool = false
	var label: String = "Ruin Timber"
	if key in [&"ruin_monolith", &"ruin_slab", &"ruin_abut", &"ruin_chimney", &"ruin_pillar"]:
		mats = {&"stone": 4}
		hp_val = 90.0
		is_stone = true
		label = "Ruin Stone"
	elif key in [&"ruin_hull", &"ruin_mast"]:
		mats = {&"wood": 4, &"core_wood": 2}
		hp_val = 70.0
		label = "Shipwreck Timber"

	var part: RuinPart = RuinPart.new()
	part.name = "RuinPart_%d" % idx
	part.position = pos
	part.rotation = Vector3(0.0, yaw, roll)
	part.setup(part_uid, chunk_key, label, mats, hp_val, is_stone)
	parent.add_child(part)
	_add_box_part(part, Vector3.ZERO, sz, col, key, true)
	if chunk_node != null and chunk_node.has_method(&"register_destructible"):
		chunk_node.call(&"register_destructible", part_uid, part)


static func _spawn_piece_mesh(
	chunk_node: Node3D,
	parent: StaticBody3D,
	chunk_key: String,
	rtype: StringName,
	part_idx: Array[int],
	piece_id: StringName,
	pos: Vector3,
	rot_y: float,
	p_scale: Vector3,
	fb_size: Vector3,
	fb_col: Color
) -> void:
	var idx: int = part_idx[0]
	part_idx[0] = idx + 1
	var part_uid: String = "%s_%s_p%d" % [chunk_key, String(rtype), idx]
	if SaveManager.is_harvestable_removed(chunk_key, part_uid):
		return

	var pd: BuildPieceData = ItemDatabase.get_build_piece(piece_id)
	var is_stone: bool = pd != null and pd.material_tier in [
		BuildPieceData.MaterialTier.STONE,
		BuildPieceData.MaterialTier.WOOD_IRON,
		BuildPieceData.MaterialTier.BLACK_MARBLE,
	]
	var mats: Dictionary = pd.cost.duplicate() if (pd != null and not pd.cost.is_empty()) else ({&"stone": 4} if is_stone else {&"wood": 3})
	var hp_val: float = clampf(pd.max_hp * 0.45, 40.0, 140.0) if pd != null else (90.0 if is_stone else 55.0)
	var label: String = ("Ruin " + pd.display_name) if pd != null else ("Ruin " + String(piece_id).replace("_", " ").capitalize())

	var part: RuinPart = RuinPart.new()
	part.name = "RuinPart_%s_%d" % [String(piece_id), idx]
	part.position = pos
	part.rotation.y = rot_y
	part.setup(part_uid, chunk_key, label, mats, hp_val, is_stone)
	parent.add_child(part)

	var ps: PackedScene = BuildPiece.preload_piece_scene(piece_id)
	var vis: Node3D = null
	if ps != null:
		vis = ps.instantiate() as Node3D
		if vis != null:
			VisualRigAdapter.apply_nearest_filter(vis)
	if vis == null:
		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = fb_size
		mi.mesh = bm
		mi.position.y = fb_size.y * 0.5
		mi.material_override = PixelMaterialLibrary.get_material(piece_id, fb_col)
		vis = mi
	vis.scale = p_scale
	part.add_child(vis)

	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = fb_size * p_scale
	cs.shape = bs
	cs.position = Vector3(0.0, bs.size.y * 0.5, 0.0)
	part.add_child(cs)
	if chunk_node != null and chunk_node.has_method(&"register_destructible"):
		chunk_node.call(&"register_destructible", part_uid, part)
