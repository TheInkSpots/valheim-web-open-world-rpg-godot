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
	var prompt_label: String = ""

	func get_interact_prompt() -> String:
		if dungeon_type != &"":
			var dname: String = LocaleManager.tr_key_or("DUNGEON_" + String(dungeon_type).to_upper(), String(dungeon_type))
			return tr("INTERACT_DUNGEON_EXIT_FMT") % dname
		return prompt_label

	func interact(player: Node) -> void:
		if portal_ref != null and is_instance_valid(portal_ref):
			portal_ref.exit_dungeon(player as PlayerController)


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
	var _taken: bool = false

	func setup(p_did: String, p_idx: int) -> void:
		dungeon_id = p_did
		core_idx = p_idx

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
		orb.material_override = PixelMaterialLibrary.get_material(&"surt_orb", Color(1.0, 0.42, 0.12), 0.2, Color(1.0, 0.36, 0.08) * 2.0)
		add_child(orb)

	func get_interact_prompt() -> String:
		return tr("INTERACT_TAKE_SURTLING_CORE")

	func interact(player: Node) -> void:
		if _taken:
			return
		if player != null and player.has_method(&"give_item") and bool(player.call(&"give_item", &"surtling_core", 1)):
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
	var glb_path: String = "res://assets/models/dungeons/%s.glb" % ("sunken_crypt_entrance" if dungeon_type == &"sunken_crypt" else "burial_entrance")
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
	var base_c: Color = Color(0.24, 0.36, 0.28) if dungeon_type == &"sunken_crypt" else Color(0.38, 0.40, 0.36)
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


func get_pocket_origin() -> Vector3:
	var slot_hash: int = absi(hash(dungeon_id)) % 256
	var gx: int = slot_hash % 16
	var gz: int = slot_hash / 16
	return Vector3(float(gx - 8) * POCKET_STRIDE, POCKET_BASE_Y, float(gz - 8) * POCKET_STRIDE)


func enter_dungeon(player: PlayerController, instant: bool = false) -> bool:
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

	if instant:
		player.snap_to_ground(pocket.y + 0.6)
		player.global_position = pocket + Vector3(0.0, 0.6, 0.0)
	else:
		player.snap_to_ground(pocket.y + 0.6)
		player.global_position = pocket + Vector3(0.0, 0.6, 0.0)
	ProceduralAudio.play_sfx(&"forsaken_power", -8.0)
	var d_title: String = LocaleManager.tr_key_or("DUNGEON_" + String(dungeon_type).to_upper(), config.display_name)
	EventBus.notification_posted.emit(tr("NOTIFY_DUNGEON_ENTER_FMT") % d_title, Color(0.75, 0.90, 1.0))
	return true


func exit_dungeon(player: PlayerController) -> void:
	if player == null:
		return
	_restore_surface_lighting()
	player.snap_to_ground(_return_pos.y + 0.2)
	player.global_position = _return_pos
	player.yaw = _return_yaw
	var d_title: String = LocaleManager.tr_key_or("DUNGEON_" + String(dungeon_type).to_upper(), config.display_name)
	EventBus.notification_posted.emit(tr("NOTIFY_DUNGEON_EXIT_FMT") % d_title, Color(0.85, 0.94, 0.72))


func _ensure_interior(pocket: Vector3) -> void:
	if _interior_root != null and is_instance_valid(_interior_root):
		return
	if _active_dungeon_interiors.has(dungeon_id):
		var cached: Node3D = _active_dungeon_interiors[dungeon_id] as Node3D
		if cached != null and is_instance_valid(cached):
			_interior_root = cached
			return

	var layout: Dictionary = DungeonGenerator.generate_layout(dungeon_seed, config)
	var cells: Dictionary = layout["cells"] as Dictionary
	var root: Node3D = Node3D.new()
	root.name = "Dungeon_%s" % dungeon_id
	root.position = pocket
	var scene_host: Node = get_tree().current_scene if get_tree() != null else self
	scene_host.add_child(root)
	_interior_root = root
	_active_dungeon_interiors[dungeon_id] = root

	var cs: float = config.cell_size
	var h: float = config.room_height
	var floor_mat: StandardMaterial3D = PixelMaterialLibrary.get_material(StringName(String(dungeon_type) + "_floor"), config.floor_color)
	var wall_mat: StandardMaterial3D = PixelMaterialLibrary.get_material(StringName(String(dungeon_type) + "_wall"), config.wall_color)

	var chest_idx: int = 0
	var door_idx: int = 0
	var core_idx: int = 0
	var spawner_idx: int = 0
	var cell_counter: int = 0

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
		if config.flooded_floor_offset > 0.0:
			var wm: MeshInstance3D = MeshInstance3D.new()
			var wbm: BoxMesh = BoxMesh.new()
			wbm.size = Vector3(cs, 0.08, cs)
			wm.mesh = wbm
			wm.position = cell_pos + Vector3(0.0, config.flooded_floor_offset, 0.0)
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
				if config.uses_muddy_blockers:
					if not DungeonDeltaStore.is_blocker_cleared(dungeon_id, door_idx):
						var pile: MuddyScrapPile = MuddyScrapPile.new()
						pile.setup(dungeon_id, door_idx)
						pile.position = cell_pos + Vector3(offset.x, 0.0, offset.z)
						pile.rotation.y = 0.0 if d == 0 else PI * 0.5
						root.add_child(pile)
				else:
					var door: DungeonDoor = DungeonDoor.new()
					door.setup(dungeon_id, door_idx, DungeonDeltaStore.is_door_opened(dungeon_id, door_idx))
					door.position = cell_pos + Vector3(offset.x, 0.0, offset.z)
					door.rotation.y = 0.0 if d == 0 else PI * 0.5
					root.add_child(door)
				door_idx += 1

		# Budgeted shadowless OmniLight3D every ~3 modules (distance culled > 26m)
		if cell_counter % 3 == 0:
			var light: OmniLight3D = OmniLight3D.new()
			light.position = cell_pos + Vector3(0.0, h * 0.72, 0.0)
			light.light_color = config.torch_color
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
			pad.portal_ref = self
			pad.dungeon_type = dungeon_type
			pad.prompt_label = "[E] Exit %s" % config.display_name
			pad.collision_layer = 1 | 16
			var pcs: CollisionShape3D = CollisionShape3D.new()
			var pbs: BoxShape3D = BoxShape3D.new()
			pbs.size = Vector3(1.8, 0.35, 1.8)
			pcs.shape = pbs
			pcs.position.y = 0.18
			pad.add_child(pcs)
			var pmi: MeshInstance3D = MeshInstance3D.new()
			var pbm: BoxMesh = BoxMesh.new()
			pbm.size = pbs.size
			pmi.mesh = pbm
			pmi.position.y = 0.18
			pmi.material_override = PixelMaterialLibrary.get_material(&"exit_pad", Color(0.76, 0.86, 0.98), 0.3, Color(0.45, 0.72, 1.0) * 0.9)
			pad.add_child(pmi)
			pad.position = cell_pos + Vector3(0.0, 0.0, 0.9)
			root.add_child(pad)
		elif rtype == &"ROOM_TREASURE":
			var chest: RuinLootChest = RuinLootChest.new()
			chest.setup_dungeon_chest(dungeon_id, chest_idx, config.display_name + " Vault", config.loot_table_path, dungeon_seed + chest_idx * 97)
			chest.position = cell_pos
			root.add_child(chest)
			chest_idx += 1
			if not DungeonDeltaStore.is_core_taken(dungeon_id, core_idx):
				var ped: SurtlingPedestal = SurtlingPedestal.new()
				ped.setup(dungeon_id, core_idx)
				ped.position = cell_pos + Vector3(1.0, 0.0, -0.6)
				root.add_child(ped)
			core_idx += 1
		elif rtype == &"ROOM_VEGVISIR":
			var veg: HarvestableNode = HarvestableNode.new()
			veg.setup("%s_veg" % dungeon_id, dungeon_id, HarvestableNode.NodeKind.VEGVISIR, "Vegvisir", &"", 0, 9999.0, Color(0.95, 0.35, 0.24))
			veg.vegvisir_boss_id = config.vegvisir_boss_id
			veg.position = cell_pos
			root.add_child(veg)
		elif rtype == &"ROOM_SMALL":
			if not DungeonDeltaStore.is_spawner_killed(dungeon_id, spawner_idx):
				var sp: DungeonSpawnerPile = DungeonSpawnerPile.new()
				sp.setup(dungeon_id, spawner_idx, config.spawner_name)
				sp.position = cell_pos
				root.add_child(sp)
			spawner_idx += 1
			if GameConfig.bots_enabled and not config.enemy_ids.is_empty():
				var e: EnemyBase = EnemyBase.new()
				e.configure_archetype(config.enemy_ids[spawner_idx % config.enemy_ids.size()], 0)
				e.position = cell_pos + Vector3(0.8, 0.4, 0.6)
				root.add_child(e)


func _add_static_slab(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material) -> void:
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
	if scene_root == null:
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
		we.environment.ambient_light_color = config.ambient_color
		we.environment.ambient_light_energy = 0.85
		we.environment.fog_density = config.fog_density
		we.environment.fog_light_color = config.ambient_color


func _restore_surface_lighting() -> void:
	if _saved_env_state.is_empty():
		return
	var scene_root: Node = get_tree().current_scene if get_tree() != null else null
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
