class_name DungeonPortal
extends StaticBody3D
## Surface entrance & sky-pocket dungeon builder/teleporter (y = +800m grid).
## Keeps surface heightfields clean while sharing deterministic layouts across multiplayer peers.

const POCKET_BASE_Y: float = 800.0
const POCKET_STRIDE: float = 200.0

static var _saved_env_state: Dictionary = {}
static var _active_dungeon_interiors: Dictionary = {} # dungeon_id -> Node3D

var dungeon_type: StringName = &"burial_chamber"
var entrance_zx: int = 0
var entrance_zz: int = 0
var world_seed: int = 133742
var dungeon_id: String = ""
var dungeon_seed: int = 0
var config: DungeonConfig = null
var _return_pos: Vector3 = Vector3.ZERO
var _return_yaw: float = 0.0
var _interior_root: Node3D = null


class DungeonExitPad extends StaticBody3D:
	var portal_ref: DungeonPortal = null
	var dungeon_type: StringName = &""
	var display_name: String = ""
	var prompt_label: String = ""
	var return_pos: Vector3 = Vector3.ZERO
	var return_yaw: float = 0.0

	func get_interact_prompt() -> String:
		if dungeon_type != &"":
			var dname: String = LocaleManager.tr_key_or("DUNGEON_" + String(dungeon_type).to_upper(), display_name if not display_name.is_empty() else String(dungeon_type))
			return tr("INTERACT_DUNGEON_EXIT_FMT") % dname
		return prompt_label

	func interact(player: Node) -> void:
		if portal_ref != null and is_instance_valid(portal_ref):
			portal_ref.exit_dungeon(player as PlayerController)
		else:
			DungeonPortal.exit_active_dungeon(player as PlayerController, return_pos, return_yaw, dungeon_type, display_name)


class DungeonDoor extends StaticBody3D:
	var dungeon_id: String = ""
	var door_idx: int = 0
	var is_open: bool = false
	var _pivot: Node3D = null
	var _col: CollisionShape3D = null

	func setup(p_did: String, p_idx: int, p_open: bool) -> void:
		dungeon_id = p_did
		door_idx = p_idx
		is_open = p_open

	func _ready() -> void:
		collision_layer = 1 | 16
		collision_mask = 0
		_pivot = Node3D.new()
		add_child(_pivot)
		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(1.8, 2.3, 0.16)
		mi.mesh = bm
		mi.position = Vector3(0.0, 1.15, 0.0)
		mi.material_override = PixelMaterialLibrary.get_material(&"d_door", Color(0.38, 0.25, 0.14))
		_pivot.add_child(mi)
		_col = CollisionShape3D.new()
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = Vector3(1.8, 2.3, 0.20)
		_col.shape = bs
		_col.position = Vector3(0.0, 1.15, 0.0)
		add_child(_col)
		_apply_state()

	func _apply_state() -> void:
		if _pivot != null:
			_pivot.rotation.y = PI * 0.52 if is_open else 0.0
		if _col != null:
			_col.disabled = is_open

	func get_interact_prompt() -> String:
		return tr("INTERACT_DOOR_CLOSE") if is_open else tr("INTERACT_DOOR_OPEN")

	func interact(_player: Node) -> void:
		is_open = not is_open
		DungeonDeltaStore.set_door_opened(dungeon_id, door_idx, is_open)
		_apply_state()
		ProceduralAudio.play_sfx(&"ui_click", -8.0)


class MuddyScrapPile extends StaticBody3D:
	var dungeon_id: String = ""
	var blocker_idx: int = 0
	var hp: float = 55.0

	func setup(p_did: String, p_idx: int) -> void:
		dungeon_id = p_did
		blocker_idx = p_idx

	func _ready() -> void:
		collision_layer = 1 | 16
		collision_mask = 0
		var col: CollisionShape3D = CollisionShape3D.new()
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = Vector3(2.8, 2.4, 0.9)
		col.shape = bs
		col.position.y = 1.2
		add_child(col)
		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(2.8, 2.4, 0.9)
		mi.mesh = bm
		mi.position.y = 1.2
		mi.material_override = PixelMaterialLibrary.get_material(&"muddy_pile", Color(0.34, 0.28, 0.21))
		add_child(mi)

	func take_damage(data: DamageData) -> float:
		if data == null or not data.is_pickaxe:
			EventBus.notification_posted.emit(tr("NOTIFY_SCRAP_NEED_PICKAXE"), Color(0.95, 0.72, 0.28))
			return 0.0
		var dealt: float = maxf(10.0, data.amount)
		hp -= dealt
		ProceduralAudio.play_sfx_3d(&"mine_rock", global_position)
		if hp <= 0.0:
			DungeonDeltaStore.mark_blocker_cleared(dungeon_id, blocker_idx)
			var tree: SceneTree = get_tree()
			if tree != null:
				LootPickup.spawn_synced(tree, &"iron_scrap", 3, global_position + Vector3(0.0, 0.8, 0.0), "%s_b%d_iron" % [dungeon_id, blocker_idx], true)
				LootPickup.spawn_synced(tree, &"leather_scraps", 1, global_position + Vector3(0.4, 0.8, 0.0), "%s_b%d_ls" % [dungeon_id, blocker_idx], true)
				LootPickup.spawn_synced(tree, &"withered_bone", 1, global_position + Vector3(-0.4, 0.8, 0.0), "%s_b%d_wb" % [dungeon_id, blocker_idx], true)
			queue_free()
		return dealt


class SurtlingPedestal extends StaticBody3D:
	var dungeon_id: String = ""
	var core_idx: int = 0
	var item_id: StringName = &"surtling_core"
	var orb_color: Color = Color(1.0, 0.42, 0.12)
	var _taken: bool = false

	func setup(p_did: String, p_idx: int, p_item_id: StringName = &"surtling_core", p_orb_color: Color = Color(1.0, 0.42, 0.12)) -> void:
		dungeon_id = p_did
		core_idx = p_idx
		item_id = p_item_id if p_item_id != &"" else &"surtling_core"
		orb_color = p_orb_color

	func _ready() -> void:
		collision_layer = 1 | 16
		collision_mask = 0
		var col: CollisionShape3D = CollisionShape3D.new()
		var cs: CylinderShape3D = CylinderShape3D.new()
		cs.radius = 0.45
		cs.height = 1.4
		col.shape = cs
		col.position.y = 0.7
		add_child(col)
		var base: MeshInstance3D = MeshInstance3D.new()
		var bm: CylinderMesh = CylinderMesh.new()
		bm.top_radius = 0.30
		bm.bottom_radius = 0.40
		bm.height = 1.0
		base.mesh = bm
		base.position.y = 0.5
		base.material_override = PixelMaterialLibrary.get_material(&"core_ped", Color(0.42, 0.43, 0.46))
		add_child(base)
		var orb: MeshInstance3D = MeshInstance3D.new()
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = 0.22
		sm.height = 0.44
		orb.mesh = sm
		orb.position.y = 1.25
		orb.material_override = PixelMaterialLibrary.get_material(StringName("ped_orb_" + String(item_id)), orb_color, 0.2, orb_color * 1.9)
		add_child(orb)

	func get_interact_prompt() -> String:
		if item_id == &"surtling_core":
			return tr("INTERACT_TAKE_SURTLING_CORE")
		var fb: String = String(item_id).replace("_", " ").capitalize()
		var iname: String = LocaleManager.tr_key_or("ITEM_" + String(item_id).to_upper(), fb)
		return tr("INTERACT_TAKE_PEDESTAL_FMT") % iname

	func interact(player: Node) -> void:
		if _taken:
			return
		if player != null and player.has_method(&"give_item") and bool(player.call(&"give_item", item_id, 1)):
			_taken = true
			DungeonDeltaStore.mark_core_taken(dungeon_id, core_idx)
			ProceduralAudio.play_sfx(&"pickup", -6.0)
			queue_free()


class DungeonSpawnerPile extends StaticBody3D:
	var dungeon_id: String = ""
	var spawner_idx: int = 0
	var hp: float = 85.0
	var display_name: String = "Evil Bone Pile"

	func setup(p_did: String, p_idx: int, p_name: String) -> void:
		dungeon_id = p_did
		spawner_idx = p_idx
		display_name = p_name

	func _ready() -> void:
		collision_layer = 1 | 16
		collision_mask = 0
		var col: CollisionShape3D = CollisionShape3D.new()
		var cs: CylinderShape3D = CylinderShape3D.new()
		cs.radius = 0.85
		cs.height = 1.1
		col.shape = cs
		col.position.y = 0.55
		add_child(col)
		var mi: MeshInstance3D = MeshInstance3D.new()
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = 0.82
		sm.height = 0.9
		mi.mesh = sm
		mi.position.y = 0.45
		mi.material_override = PixelMaterialLibrary.get_material(&"spawner_pile", Color(0.55, 0.22, 0.72), 0.6, Color(0.62, 0.24, 0.88) * 1.1)
		add_child(mi)

	func take_damage(data: DamageData) -> float:
		if data == null:
			return 0.0
		var dealt: float = maxf(8.0, data.amount)
		hp -= dealt
		if hp <= 0.0:
			DungeonDeltaStore.mark_spawner_killed(dungeon_id, spawner_idx)
			EventBus.notification_posted.emit(tr("NOTIFY_SPAWNER_DESTROYED_FMT") % display_name, Color(0.95, 0.78, 0.35))
			queue_free()
		return dealt


func setup(p_dungeon_type: StringName, p_zx: int, p_zz: int, p_world_seed: int) -> void:
	dungeon_type = p_dungeon_type
	entrance_zx = p_zx
	entrance_zz = p_zz
	world_seed = p_world_seed
	dungeon_id = "%s_%d_%d_%d" % [String(dungeon_type), world_seed, entrance_zx, entrance_zz]
	dungeon_seed = DungeonGenerator.compute_seed(world_seed, dungeon_type, entrance_zx, entrance_zz)
	var cfg_path: String = "res://data/dungeons/%s.tres" % String(dungeon_type)
	if ResourceLoader.exists(cfg_path):
		config = load(cfg_path) as DungeonConfig
	if config == null:
		config = DungeonConfig.new()
		config.dungeon_type = dungeon_type


func _ready() -> void:
	collision_layer = 1 | 16
	collision_mask = 0
	var glb_path: String = config.entrance_glb_path if (config != null and not config.entrance_glb_path.is_empty()) else ("res://assets/models/dungeons/%s_entrance.glb" % String(dungeon_type))
	if not ResourceLoader.exists(glb_path):
		glb_path = "res://assets/models/dungeons/%s.glb" % ("sunken_crypt_entrance" if dungeon_type == &"sunken_crypt" else "burial_entrance")
	var col: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = Vector3(3.6, 3.0, 2.8)
	col.shape = bs
	col.position.y = 1.5
	add_child(col)

	if ResourceLoader.exists(glb_path):
		var ps: PackedScene = load(glb_path) as PackedScene
		if ps != null:
			var inst: Node3D = ps.instantiate() as Node3D
			if inst != null:
				VisualRigAdapter.apply_nearest_filter(inst)
				add_child(inst)
				return
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(3.4, 2.8, 2.4)
	mi.mesh = bm
	mi.position.y = 1.4
	var base_c: Color = config.wall_color if config != null else Color(0.38, 0.40, 0.36)
	mi.material_override = PixelMaterialLibrary.get_material(dungeon_type, base_c)
	add_child(mi)


func get_interact_prompt() -> String:
	var fallback: String = config.display_name if config != null else String(dungeon_type)
	var title: String = LocaleManager.tr_key_or("DUNGEON_" + String(dungeon_type).to_upper(), fallback)
	if config != null and config.required_key_item != &"":
		var key_fb: String = String(config.required_key_item).replace("_", " ").capitalize()
		var key_name: String = LocaleManager.tr_key_or("ITEM_" + String(config.required_key_item).to_upper(), key_fb)
		return tr("INTERACT_DUNGEON_ENTER_KEY_FMT") % [title, key_name]
	return tr("INTERACT_DUNGEON_ENTER_FMT") % title


func interact(player: Node) -> void:
	if player is PlayerController:
		enter_dungeon(player as PlayerController, false)


static func compute_pocket_origin(p_dungeon_id: String) -> Vector3:
	var slot_hash: int = absi(hash(p_dungeon_id)) % 256
	var gx: int = slot_hash % 16
	var gz: int = slot_hash / 16
	return Vector3(float(gx - 8) * POCKET_STRIDE, POCKET_BASE_Y, float(gz - 8) * POCKET_STRIDE)


static func reset_runtime_state() -> void:
	_saved_env_state.clear()
	_active_dungeon_interiors.clear()


static func restore_surface_lighting(tree: SceneTree) -> void:
	if _saved_env_state.is_empty() or tree == null:
		return
	var scene_root: Node = tree.current_scene
	if scene_root == null:
		return
	var sun: DirectionalLight3D = scene_root.get_node_or_null("SunLight") as DirectionalLight3D
	var we: WorldEnvironment = scene_root.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if sun != null:
		sun.visible = bool(_saved_env_state["sun_visible"])
	if we != null and we.environment != null:
		we.environment.ambient_light_source = int(_saved_env_state["ambient_source"]) as Environment.AmbientSource
		we.environment.ambient_light_energy = float(_saved_env_state["ambient_energy"])
		we.environment.fog_density = float(_saved_env_state["fog_density"])
		we.environment.fog_light_color = _saved_env_state["fog_color"] as Color
	_saved_env_state.clear()


static func exit_active_dungeon(player: PlayerController, return_pos: Vector3, return_yaw: float, p_dungeon_type: StringName, p_display_name: String) -> void:
	if player == null:
		return
	var tree: SceneTree = player.get_tree()
	restore_surface_lighting(tree)
	player.active_dungeon.clear()
	var safe_y: float = return_pos.y + 0.2
	if tree != null:
		var streamer: Node = tree.get_first_node_in_group(&"world_streamer")
		if streamer != null:
			if streamer.has_method(&"update_around_position"):
				streamer.call(&"update_around_position", return_pos)
			if streamer.has_method(&"get_height_at"):
				safe_y = maxf(return_pos.y, float(streamer.call(&"get_height_at", return_pos.x, return_pos.z)) + 0.35)
	player.global_position = Vector3(return_pos.x, safe_y, return_pos.z)
	player.snap_to_ground(safe_y)
	player.yaw = return_yaw
	var fallback_name: String = p_display_name if not p_display_name.is_empty() else String(p_dungeon_type)
	var d_title: String = LocaleManager.tr_key_or("DUNGEON_" + String(p_dungeon_type).to_upper(), fallback_name)
	EventBus.notification_posted.emit(player.tr("NOTIFY_DUNGEON_EXIT_FMT") % d_title, Color(0.85, 0.94, 0.72))


static func restore_saved_dungeon(scene_host: Node, player: PlayerController, dungeon_info: Dictionary) -> bool:
	if scene_host == null or player == null or dungeon_info.is_empty():
		return false
	var dtype_s: String = String(dungeon_info.get("dungeon_type", ""))
	var rpos_arr: Variant = dungeon_info.get("return_pos", [])
	if dtype_s.is_empty() or not (rpos_arr is Array) or (rpos_arr as Array).size() != 3:
		return false
	var ra: Array = rpos_arr as Array
	var dtype: StringName = StringName(dtype_s)
	var zx: int = int(dungeon_info.get("entrance_zx", 0))
	var zz: int = int(dungeon_info.get("entrance_zz", 0))
	var wseed: int = int(dungeon_info.get("world_seed", SaveManager.active_world_seed))
	var return_pos: Vector3 = Vector3(float(ra[0]), float(ra[1]), float(ra[2]))
	var return_yaw: float = float(dungeon_info.get("return_yaw", 0.0))

	var cfg_path: String = "res://data/dungeons/%s.tres" % dtype_s
	var cfg: DungeonConfig = load(cfg_path) as DungeonConfig if ResourceLoader.exists(cfg_path) else null
	if cfg == null:
		cfg = DungeonConfig.new()
		cfg.dungeon_type = dtype
	var did: String = "%s_%d_%d_%d" % [dtype_s, wseed, zx, zz]
	var dseed: int = DungeonGenerator.compute_seed(wseed, dtype, zx, zz)
	var pocket: Vector3 = compute_pocket_origin(did)
	_build_or_get_interior(scene_host, did, dseed, cfg, pocket, return_pos, return_yaw, null)
	_apply_interior_lighting_static(scene_host, cfg)

	var cur: Vector3 = player.global_position
	var h_dist: float = Vector2(cur.x - pocket.x, cur.z - pocket.z).length()
	if cur.y < pocket.y + 0.35 or h_dist > 180.0:
		player.global_position = pocket + Vector3(0.0, 0.6, 0.0)
	player.snap_to_ground(player.global_position.y)
	return true


func get_pocket_origin() -> Vector3:
	return compute_pocket_origin(dungeon_id)


func enter_dungeon(player: PlayerController, _instant: bool = false) -> bool:
	if player == null:
		return false
	if config != null and config.required_key_item != &"":
		if not player.inventory_component.has_item(config.required_key_item, 1):
			EventBus.notification_posted.emit("Locked! Requires %s (not consumed)." % String(config.required_key_item).replace("_", " ").capitalize(), Color(0.96, 0.48, 0.26))
			return false

	_return_pos = player.global_position
	_return_yaw = player.yaw
	var pocket: Vector3 = get_pocket_origin()
	_ensure_interior(pocket)
	_apply_interior_lighting()

	player.active_dungeon = {
		"dungeon_type": String(dungeon_type),
		"entrance_zx": entrance_zx,
		"entrance_zz": entrance_zz,
		"world_seed": world_seed,
		"return_pos": [_return_pos.x, _return_pos.y, _return_pos.z],
		"return_yaw": _return_yaw,
	}
	player.global_position = pocket + Vector3(0.0, 0.6, 0.0)
	player.snap_to_ground(pocket.y + 0.6)
	ProceduralAudio.play_sfx(&"forsaken_power", -8.0)
	var d_title: String = LocaleManager.tr_key_or("DUNGEON_" + String(dungeon_type).to_upper(), config.display_name)
	EventBus.notification_posted.emit(tr("NOTIFY_DUNGEON_ENTER_FMT") % d_title, Color(0.75, 0.90, 1.0))
	return true


func exit_dungeon(player: PlayerController) -> void:
	exit_active_dungeon(player, _return_pos, _return_yaw, dungeon_type, config.display_name if config != null else String(dungeon_type))


func _ensure_interior(pocket: Vector3) -> void:
	if _interior_root != null and is_instance_valid(_interior_root):
		var old_pad: DungeonExitPad = _interior_root.get_node_or_null("DungeonExitPad") as DungeonExitPad
		if old_pad != null:
			old_pad.portal_ref = self
			old_pad.return_pos = _return_pos
			old_pad.return_yaw = _return_yaw
		return
	var scene_host: Node = get_tree().current_scene if (get_tree() != null and get_tree().current_scene != null) else self
	_interior_root = _build_or_get_interior(scene_host, dungeon_id, dungeon_seed, config, pocket, _return_pos, _return_yaw, self)


static func _build_or_get_interior(
	scene_host: Node,
	p_dungeon_id: String,
	p_dungeon_seed: int,
	p_config: DungeonConfig,
	pocket: Vector3,
	return_pos: Vector3,
	return_yaw: float,
	p_portal_ref: DungeonPortal
) -> Node3D:
	if _active_dungeon_interiors.has(p_dungeon_id):
		var cached: Node3D = _active_dungeon_interiors[p_dungeon_id] as Node3D
		if cached != null and is_instance_valid(cached):
			var c_pad: DungeonExitPad = cached.get_node_or_null("DungeonExitPad") as DungeonExitPad
			if c_pad != null:
				c_pad.portal_ref = p_portal_ref
				c_pad.return_pos = return_pos
				c_pad.return_yaw = return_yaw
			return cached

	var dtype: StringName = p_config.dungeon_type
	var layout: Dictionary = DungeonGenerator.generate_layout(p_dungeon_seed, p_config)
	var cells: Dictionary = layout["cells"] as Dictionary
	var root: Node3D = Node3D.new()
	root.name = "Dungeon_%s" % p_dungeon_id
	root.position = pocket
	scene_host.add_child(root)
	_active_dungeon_interiors[p_dungeon_id] = root

	var cs: float = p_config.cell_size
	var h: float = p_config.room_height
	var floor_mat: StandardMaterial3D = PixelMaterialLibrary.get_material(StringName(String(dtype) + "_floor"), p_config.floor_color)
	var wall_mat: StandardMaterial3D = PixelMaterialLibrary.get_material(StringName(String(dtype) + "_wall"), p_config.wall_color)

	var chest_idx: int = 0
	var door_idx: int = 0
	var core_idx: int = 0
	var spawner_idx: int = 0
	var cell_counter: int = 0
	var spawn_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	spawn_rng.seed = p_dungeon_seed ^ 0xB075
	var ped_item: StringName = p_config.pedestal_item_id if p_config.pedestal_item_id != &"" else &"surtling_core"
	var ped_color: Color = Color(1.0, 0.42, 0.12)
	if ped_item == &"obsidian":
		ped_color = Color(0.28, 0.72, 0.98)
	elif ped_item == &"refined_eitr":
		ped_color = Color(0.72, 0.34, 1.0)

	for p_var: Variant in cells.keys():
		var gp: Vector2i = p_var as Vector2i
		var info: Dictionary = cells[gp] as Dictionary
		var rtype: StringName = info["type"] as StringName
		var dirs: Array = info["dirs"] as Array
		var cell_pos: Vector3 = Vector3(float(gp.x) * cs, 0.0, float(gp.y) * cs)

		# Floor + ceiling static slab (Layer 1)
		_add_static_slab(root, cell_pos + Vector3(0.0, -0.15, 0.0), Vector3(cs, 0.3, cs), floor_mat)
		_add_static_slab(root, cell_pos + Vector3(0.0, h + 0.15, 0.0), Vector3(cs, 0.3, cs), wall_mat)

		# Flooded water plane for Sunken Crypts
		if p_config.flooded_floor_offset > 0.0:
			var wm: MeshInstance3D = MeshInstance3D.new()
			var wbm: BoxMesh = BoxMesh.new()
			wbm.size = Vector3(cs, 0.08, cs)
			wm.mesh = wbm
			wm.position = cell_pos + Vector3(0.0, p_config.flooded_floor_offset, 0.0)
			var wmat: StandardMaterial3D = StandardMaterial3D.new()
			wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			wmat.albedo_color = Color(0.10, 0.28, 0.26, 0.62)
			wm.material_override = wmat
			root.add_child(wm)

		# Solid walls on closed sides & mismatched sockets
		for d: int in range(4):
			var nb: Vector2i = gp + DungeonGenerator.CARDINALS[d]
			var opp: int = (d + 2) % 4
			var open_mutual: bool = dirs.has(d) and cells.has(nb) and (cells[nb]["dirs"] as Array).has(opp)
			var offset: Vector3 = Vector3(float(DungeonGenerator.CARDINALS[d].x) * (cs * 0.5), h * 0.5, float(DungeonGenerator.CARDINALS[d].y) * (cs * 0.5))
			var wsize: Vector3 = Vector3(cs, h, 0.35) if (d == 0 or d == 2) else Vector3(0.35, h, cs)
			if not open_mutual:
				_add_static_slab(root, cell_pos + offset, wsize, wall_mat)
			elif d == 0 or d == 1:
				# Single doorway prop shared between mutual cells
				if p_config.uses_muddy_blockers:
					if not DungeonDeltaStore.is_blocker_cleared(p_dungeon_id, door_idx):
						var pile: MuddyScrapPile = MuddyScrapPile.new()
						pile.setup(p_dungeon_id, door_idx)
						pile.position = cell_pos + Vector3(offset.x, 0.0, offset.z)
						pile.rotation.y = 0.0 if d == 0 else PI * 0.5
						root.add_child(pile)
				else:
					var door: DungeonDoor = DungeonDoor.new()
					door.setup(p_dungeon_id, door_idx, DungeonDeltaStore.is_door_opened(p_dungeon_id, door_idx))
					door.position = cell_pos + Vector3(offset.x, 0.0, offset.z)
					door.rotation.y = 0.0 if d == 0 else PI * 0.5
					root.add_child(door)
				door_idx += 1

		# Budgeted shadowless OmniLight3D every ~3 modules (distance culled > 26m)
		if cell_counter % 3 == 0:
			var light: OmniLight3D = OmniLight3D.new()
			light.position = cell_pos + Vector3(0.0, h * 0.72, 0.0)
			light.light_color = p_config.torch_color
			light.light_energy = 1.9
			light.omni_range = cs * 2.2
			light.shadow_enabled = false
			light.distance_fade_enabled = true
			light.distance_fade_begin = 22.0
			light.distance_fade_length = 4.0
			root.add_child(light)
		cell_counter += 1

		if rtype == &"ENTRANCE":
			var pad: DungeonExitPad = DungeonExitPad.new()
			pad.name = "DungeonExitPad"
			pad.portal_ref = p_portal_ref
			pad.dungeon_type = dtype
			pad.display_name = p_config.display_name
			pad.return_pos = return_pos
			pad.return_yaw = return_yaw
			pad.prompt_label = "[E] Exit %s" % p_config.display_name
			pad.collision_layer = 16
			pad.collision_mask = 0
			var pcs: CollisionShape3D = CollisionShape3D.new()
			var pbs: BoxShape3D = BoxShape3D.new()
			pbs.size = Vector3(2.0, 2.3, 0.8)
			pcs.shape = pbs
			pcs.position.y = 1.15
			pad.add_child(pcs)
			var floor_mi: MeshInstance3D = MeshInstance3D.new()
			var floor_bm: BoxMesh = BoxMesh.new()
			floor_bm.size = Vector3(1.8, 0.14, 1.2)
			floor_mi.mesh = floor_bm
			floor_mi.position = Vector3(0.0, 0.07, -0.2)
			floor_mi.material_override = PixelMaterialLibrary.get_material(&"exit_pad", Color(0.76, 0.86, 0.98), 0.3, Color(0.45, 0.72, 1.0) * 0.9)
			pad.add_child(floor_mi)
			var door_mi: MeshInstance3D = MeshInstance3D.new()
			var door_bm: BoxMesh = BoxMesh.new()
			door_bm.size = Vector3(1.8, 2.2, 0.14)
			door_mi.mesh = door_bm
			door_mi.position = Vector3(0.0, 1.1, 0.25)
			door_mi.material_override = PixelMaterialLibrary.get_material(&"exit_pad", Color(0.76, 0.86, 0.98), 0.3, Color(0.45, 0.72, 1.0) * 0.9)
			pad.add_child(door_mi)
			pad.position = cell_pos + Vector3(0.0, 0.0, cs * 0.5 - 0.55)
			root.add_child(pad)
		elif rtype == &"ROOM_TREASURE":
			var chest: RuinLootChest = RuinLootChest.new()
			chest.setup_dungeon_chest(p_dungeon_id, chest_idx, p_config.display_name + " Vault", p_config.loot_table_path, p_dungeon_seed + chest_idx * 97)
			chest.position = cell_pos
			root.add_child(chest)
			chest_idx += 1
			if not DungeonDeltaStore.is_core_taken(p_dungeon_id, core_idx):
				var ped: SurtlingPedestal = SurtlingPedestal.new()
				ped.setup(p_dungeon_id, core_idx, ped_item, ped_color)
				ped.position = cell_pos + Vector3(1.0, 0.0, -0.6)
				root.add_child(ped)
			core_idx += 1
			_spawn_dungeon_bots(scene_host, root, cell_pos, cs, spawn_rng.randi_range(2, 3), p_config, spawn_rng, 0.15)
		elif rtype == &"ROOM_VEGVISIR":
			var veg: HarvestableNode = HarvestableNode.new()
			veg.setup("%s_veg" % p_dungeon_id, p_dungeon_id, HarvestableNode.NodeKind.VEGVISIR, "Vegvisir", &"", 0, 9999.0, Color(0.95, 0.35, 0.24))
			veg.vegvisir_boss_id = p_config.vegvisir_boss_id
			veg.position = cell_pos
			root.add_child(veg)
		elif rtype == &"ROOM_HALL":
			var p_off: float = cs * 0.24
			for sgn: float in [-1.0, 1.0]:
				_add_static_slab(root, cell_pos + Vector3(sgn * p_off, h * 0.5, 0.0), Vector3(0.55, h, 0.55), wall_mat)
			var hall_max: int = maxi(p_config.room_enemies_min, p_config.room_enemies_max + 1)
			_spawn_dungeon_bots(scene_host, root, cell_pos, cs, spawn_rng.randi_range(p_config.room_enemies_min, hall_max), p_config, spawn_rng, 0.10)
		elif rtype == &"ROOM_SMALL":
			if not DungeonDeltaStore.is_spawner_killed(p_dungeon_id, spawner_idx):
				var sp: DungeonSpawnerPile = DungeonSpawnerPile.new()
				sp.setup(p_dungeon_id, spawner_idx, p_config.spawner_name)
				sp.position = cell_pos
				root.add_child(sp)
			spawner_idx += 1
			var rm_max: int = maxi(p_config.room_enemies_min, p_config.room_enemies_max)
			_spawn_dungeon_bots(scene_host, root, cell_pos, cs, spawn_rng.randi_range(p_config.room_enemies_min, rm_max), p_config, spawn_rng, 0.0)
		elif rtype in [&"CORRIDOR_STRAIGHT", &"CORRIDOR_CORNER", &"T_JUNCTION", &"CROSS"]:
			if spawn_rng.randf() < p_config.corridor_enemy_chance:
				_spawn_dungeon_bots(scene_host, root, cell_pos, cs, spawn_rng.randi_range(1, 2), p_config, spawn_rng, 0.0)
	return root


static func _spawn_dungeon_bots(
	scene_host: Node,
	root: Node3D,
	cell_pos: Vector3,
	cs: float,
	count: int,
	p_config: DungeonConfig,
	spawn_rng: RandomNumberGenerator,
	bonus_star_chance: float
) -> void:
	if not GameConfig.bots_enabled or p_config.enemy_ids.is_empty() or count <= 0:
		return
	var spawner: Node = scene_host.get_node_or_null("EnemySpawner") if scene_host != null else null
	var radius: float = cs * 0.26
	for bi: int in range(count):
		var ang: float = float(bi) * TAU / float(maxi(1, count)) + spawn_rng.randf_range(-0.35, 0.35)
		var arch_id: StringName = p_config.enemy_ids[spawn_rng.randi_range(0, p_config.enemy_ids.size() - 1)]
		var stars: int = 1 if spawn_rng.randf() < (p_config.starred_enemy_chance + bonus_star_chance) else 0
		var e: EnemyBase = EnemyBase.new()
		e.configure_archetype(arch_id, stars)
		e.position = cell_pos + Vector3(cos(ang) * radius, 0.4, sin(ang) * radius)
		root.add_child(e)
		if spawner != null and NetworkManager.is_world_authority() and spawner.has_method(&"register_spawned_enemy"):
			spawner.call(&"register_spawned_enemy", e)


static func _add_static_slab(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material) -> void:
	var sb: StaticBody3D = StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	sb.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)
	parent.add_child(sb)


func _apply_interior_lighting() -> void:
	var scene_root: Node = get_tree().current_scene if get_tree() != null else null
	_apply_interior_lighting_static(scene_root, config)


static func _apply_interior_lighting_static(scene_root: Node, p_config: DungeonConfig) -> void:
	if scene_root == null or p_config == null:
		return
	var sun: DirectionalLight3D = scene_root.get_node_or_null("SunLight") as DirectionalLight3D
	var we: WorldEnvironment = scene_root.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if _saved_env_state.is_empty():
		_saved_env_state = {
			"sun_visible": sun.visible if sun != null else true,
			"ambient_source": we.environment.ambient_light_source if (we != null and we.environment != null) else Environment.AMBIENT_SOURCE_SKY,
			"ambient_energy": we.environment.ambient_light_energy if (we != null and we.environment != null) else 0.65,
			"fog_density": we.environment.fog_density if (we != null and we.environment != null) else 0.0045,
			"fog_color": we.environment.fog_light_color if (we != null and we.environment != null) else Color(0.66, 0.75, 0.82),
		}
	if sun != null:
		sun.visible = false
	if we != null and we.environment != null:
		we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		we.environment.ambient_light_color = p_config.ambient_color
		we.environment.ambient_light_energy = 0.85
		we.environment.fog_density = p_config.fog_density
		we.environment.fog_light_color = p_config.ambient_color


func _restore_surface_lighting() -> void:
	restore_surface_lighting(get_tree())
