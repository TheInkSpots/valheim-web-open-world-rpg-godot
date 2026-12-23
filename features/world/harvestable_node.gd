class_name HarvestableNode
extends StaticBody3D
## World resource node (Tree, Core Wood Pine, Stone, Ore Vein, Berry Bush, Beehive, Vegvisir).
## Supports Valheim tool-tier checks, Wood Cutting / Pickaxes skills, tree felling animation,
## and delta persistence via SaveManager.

const REGROW_TREE_SECONDS: float = 900.0 # 15m world time
const REGROW_MINERAL_SECONDS: float = 1200.0 # 20m world time (ores & rocks)
const REGROW_BUSH_SECONDS: float = 600.0 # 10m world time

enum NodeKind {
	TREE,
	ROCK,
	ORE,
	BERRY_BUSH,
	BEEHIVE,
	VEGVISIR,
}

var uid: String = ""
var chunk_key: String = ""
var kind: NodeKind = NodeKind.TREE
var display_name: String = "Beech Tree"
var drop_item_id: StringName = &"wood"
var drop_amount: int = 8
var secondary_drop_id: StringName = &"resin"
var secondary_drop_amount: int = 2
var max_hp: float = 60.0
var hp: float = 60.0
var required_tool_tier: int = 0
var requires_pickaxe: bool = false
var vegvisir_boss_id: StringName = &"eikthyr"
var _visual_root: Node3D
var _is_felling: bool = false
var _warned_no_axe: bool = false


func setup(
	p_uid: String,
	p_chunk_key: String,
	p_kind: NodeKind,
	p_name: String,
	p_drop: StringName,
	p_amount: int,
	p_hp: float,
	p_color: Color,
	p_tier: int = 0,
	p_pickaxe: bool = false
) -> void:
	uid = p_uid
	chunk_key = p_chunk_key
	kind = p_kind
	display_name = p_name
	drop_item_id = p_drop
	drop_amount = p_amount
	max_hp = p_hp
	hp = p_hp
	required_tool_tier = p_tier
	requires_pickaxe = p_pickaxe
	_build_visual(p_color)


func _ready() -> void:
	collision_layer = 1 | 16 # Terrain/Solid + Interactable
	collision_mask = 0


func _try_attach_glb(glb_path: String, tint: Color = Color.WHITE, emission_color: Color = Color.BLACK, p_scale: Vector3 = Vector3.ONE, use_foliage_shader: bool = false, is_tree_foliage: bool = false) -> bool:
	if not ResourceLoader.exists(glb_path):
		return false
	var ps: PackedScene = load(glb_path) as PackedScene
	if ps == null:
		return false
	var inst: Node3D = ps.instantiate() as Node3D
	if inst == null:
		return false
	inst.scale = p_scale
	if use_foliage_shader:
		PixelMaterialLibrary.apply_foliage_shader(inst, is_tree_foliage, tint)
	else:
		VisualRigAdapter.apply_nearest_filter(inst, tint, emission_color)
	_visual_root.add_child(inst)
	return true


func _build_visual(accent: Color) -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "Visual"
	add_child(_visual_root)

	var col_shape: CollisionShape3D = CollisionShape3D.new()
	match kind:
		NodeKind.TREE:
			var cyl_shape: CylinderShape3D = CylinderShape3D.new()
			cyl_shape.radius = 0.45
			cyl_shape.height = 5.5
			col_shape.shape = cyl_shape
			col_shape.position.y = 2.75

			var tree_glb: String = "res://assets/models/world/trees/beech_tree.glb"
			if display_name.contains("Pine") or display_name.contains("Fir"):
				tree_glb = "res://assets/models/world/trees/pine_tree.glb"
			elif display_name.contains("Ancient"):
				tree_glb = "res://assets/models/world/trees/ancient_tree.glb"
			elif display_name.contains("Birch"):
				tree_glb = "res://assets/models/world/trees/birch_tree.glb"
			elif display_name.contains("Yggdrasil"):
				tree_glb = "res://assets/models/world/trees/yggdrasil_shoot.glb"
			elif display_name.contains("Ashwood"):
				tree_glb = "res://assets/models/world/trees/ashwood_tree.glb"
			if not _try_attach_glb(tree_glb, Color.WHITE, Color.BLACK, Vector3.ONE, true, true):
				var trunk: MeshInstance3D = MeshInstance3D.new()
				var t_mesh: CylinderMesh = CylinderMesh.new()
				t_mesh.top_radius = 0.24
				t_mesh.bottom_radius = 0.42
				t_mesh.height = 5.6
				t_mesh.radial_segments = 7
				trunk.mesh = t_mesh
				trunk.position.y = 2.8
				trunk.material_override = PixelMaterialLibrary.get_material(&"bark", Color(0.40, 0.27, 0.16))
				_visual_root.add_child(trunk)

				var canopy: MeshInstance3D = MeshInstance3D.new()
				var c_mesh: CylinderMesh = CylinderMesh.new()
				c_mesh.top_radius = 0.1
				c_mesh.bottom_radius = 2.3
				c_mesh.height = 4.6
				c_mesh.radial_segments = 7
				canopy.mesh = c_mesh
				canopy.position.y = 6.2
				canopy.material_override = PixelMaterialLibrary.get_material(&"foliage", accent, 0.9)
				_visual_root.add_child(canopy)

		NodeKind.ROCK, NodeKind.ORE:
			var sphere_shape: SphereShape3D = SphereShape3D.new()
			sphere_shape.radius = 1.1
			col_shape.shape = sphere_shape
			col_shape.position.y = 0.65

			var rock_glb: String = "res://assets/models/world/ores/ore_boulder.glb"
			var use_tint: Color = accent
			var em: Color = accent * 0.22 if kind == NodeKind.ORE else Color.BLACK
			if display_name.contains("Bone Pile"):
				rock_glb = "res://assets/models/world/rocks/bone_pile.glb"; use_tint = Color.WHITE; em = Color.BLACK
			elif display_name.contains("Dragon Nest"):
				rock_glb = "res://assets/models/world/rocks/dragon_nest.glb"; use_tint = Color.WHITE; em = Color.BLACK
			elif display_name.contains("Jotunn Shrine"):
				rock_glb = "res://assets/models/world/rocks/jotunn_shrine.glb"; use_tint = Color.WHITE; em = Color.BLACK
			elif display_name.contains("Flametal"):
				rock_glb = "res://assets/models/world/ores/flametal_spire.glb"; use_tint = Color.WHITE; em = Color.BLACK
			elif display_name.contains("Frost Alloy"):
				rock_glb = "res://assets/models/world/ores/frost_glacier.glb"; use_tint = Color.WHITE; em = Color.BLACK
			if not _try_attach_glb(rock_glb, use_tint, em):
				var rock: MeshInstance3D = MeshInstance3D.new()
				var r_mesh: SphereMesh = SphereMesh.new()
				r_mesh.radius = 1.2
				r_mesh.height = 1.5
				r_mesh.radial_segments = 7
				r_mesh.rings = 4
				rock.mesh = r_mesh
				rock.position.y = 0.55
				rock.material_override = PixelMaterialLibrary.get_material(&"stone_ore", accent, 0.85, em)
				_visual_root.add_child(rock)
			if display_name.contains("Silver") or display_name.contains("Frost") or display_name.contains("Jotunn"):
				PixelMaterialLibrary.apply_snow_overlay(_visual_root, 24.0, 0.85)

		NodeKind.BERRY_BUSH:
			var bush_shape: SphereShape3D = SphereShape3D.new()
			bush_shape.radius = 0.75
			col_shape.shape = bush_shape
			col_shape.position.y = 0.55

			var bush_glb: String = "res://assets/models/world/bushes/berry_bush.glb"
			if display_name.contains("Sapling"):
				bush_glb = "res://assets/models/world/bushes/ancient_sapling.glb"
			elif display_name.contains("Flax"):
				bush_glb = "res://assets/models/world/bushes/flax_patch.glb"
			elif display_name.contains("Barley"):
				bush_glb = "res://assets/models/world/bushes/barley_patch.glb"
			if not _try_attach_glb(bush_glb, Color.WHITE, Color.BLACK, Vector3.ONE, true, false):
				var bush: MeshInstance3D = MeshInstance3D.new()
				var b_mesh: SphereMesh = SphereMesh.new()
				b_mesh.radius = 0.72
				b_mesh.height = 1.0
				b_mesh.radial_segments = 7
				b_mesh.rings = 4
				bush.mesh = b_mesh
				bush.position.y = 0.5
				bush.material_override = PixelMaterialLibrary.get_material(&"bush", Color(0.20, 0.44, 0.18))
				_visual_root.add_child(bush)

				for i: int in range(4):
					var berry: MeshInstance3D = MeshInstance3D.new()
					var bm: SphereMesh = SphereMesh.new()
					bm.radius = 0.12
					bm.height = 0.24
					berry.mesh = bm
					var a: float = float(i) * PI * 0.5
					berry.position = Vector3(cos(a) * 0.55, 0.65, sin(a) * 0.55)
					berry.material_override = PixelMaterialLibrary.get_material(&"berry", accent, 0.5)
					_visual_root.add_child(berry)

		NodeKind.BEEHIVE:
			var h_shape: SphereShape3D = SphereShape3D.new()
			h_shape.radius = 0.55
			col_shape.shape = h_shape
			col_shape.position.y = 0.55
			if not _try_attach_glb("res://assets/models/buildings/processors/beehive.glb", Color.WHITE, Color.BLACK, Vector3(0.85, 0.85, 0.85)):
				var hive: MeshInstance3D = MeshInstance3D.new()
				var hm: SphereMesh = SphereMesh.new()
				hm.radius = 0.5
				hm.height = 0.85
				hive.mesh = hm
				hive.position.y = 0.55
				hive.material_override = PixelMaterialLibrary.get_material(&"honey", Color(0.92, 0.72, 0.18), 0.7)
				_visual_root.add_child(hive)

		NodeKind.VEGVISIR:
			var v_shape: BoxShape3D = BoxShape3D.new()
			v_shape.size = Vector3(0.9, 2.4, 0.5)
			col_shape.shape = v_shape
			col_shape.position.y = 1.2
			if not _try_attach_glb("res://assets/models/world/altars/vegvisir.glb"):
				var stone: MeshInstance3D = MeshInstance3D.new()
				var vm: BoxMesh = BoxMesh.new()
				vm.size = Vector3(0.85, 2.3, 0.42)
				stone.mesh = vm
				stone.position.y = 1.15
				stone.material_override = PixelMaterialLibrary.get_material(&"runestone", Color(0.38, 0.40, 0.44), 0.85, Color(0.95, 0.25, 0.15) * 0.45)
				_visual_root.add_child(stone)

	add_child(col_shape)


func _localized_name() -> String:
	var key: String = "NODE_" + display_name.to_upper().replace(" ", "_")
	return LocaleManager.tr_key_or(key, display_name)


func get_interact_prompt() -> String:
	match kind:
		NodeKind.BERRY_BUSH:
			return tr("INTERACT_PICK_FMT") % _localized_name()
		NodeKind.BEEHIVE:
			return tr("INTERACT_GATHER_HONEY")
		NodeKind.VEGVISIR:
			return tr("INTERACT_READ_VEGVISIR")
		NodeKind.ROCK:
			if required_tool_tier == 0:
				return tr("INTERACT_PICKUP_FMT") % _localized_name()
	return ""


func get_regrow_seconds() -> float:
	match kind:
		NodeKind.TREE:
			return REGROW_TREE_SECONDS
		NodeKind.ROCK, NodeKind.ORE:
			return REGROW_MINERAL_SECONDS
		NodeKind.BERRY_BUSH:
			return REGROW_BUSH_SECONDS
		_:
			return -1.0


func interact(player: Node) -> void:
	if kind == NodeKind.VEGVISIR:
		var world_streamer: Node = get_tree().get_first_node_in_group(&"world_streamer")
		if world_streamer != null and world_streamer.has_method(&"reveal_boss_altar"):
			world_streamer.call(&"reveal_boss_altar", vegvisir_boss_id)
		EventBus.task_event_triggered.emit(&"vegvisir_read", vegvisir_boss_id, 1)
		ProceduralAudio.play_sfx(&"forsaken_power", -9.0)
		return

	if kind in [NodeKind.BERRY_BUSH, NodeKind.BEEHIVE] or (kind == NodeKind.ROCK and required_tool_tier == 0):
		if player.has_method(&"give_item"):
			if player.call(&"give_item", drop_item_id, drop_amount):
				if kind == NodeKind.BEEHIVE:
					player.call(&"give_item", &"queen_bee", 1)
				ProceduralAudio.play_sfx(&"pickup", -8.0)
				var regrow_s: float = get_regrow_seconds()
				SaveManager.record_harvestable_removed(chunk_key, uid, regrow_s)
				NetworkManager.broadcast_world_delta(&"remove_harvestable", {"chunk": chunk_key, "uid": uid, "regrow_s": regrow_s})
				queue_free()


func take_damage(data: DamageData) -> float:
	if data == null or _is_felling or kind == NodeKind.VEGVISIR:
		return 0.0
	if kind == NodeKind.TREE and data.is_ranged:
		return 0.0

	if kind == NodeKind.TREE and required_tool_tier > 0 and not data.is_chop:
		EventBus.notification_posted.emit(tr("NOTIFY_NODE_NEED_AXE_FMT") % _localized_name(), Color(0.95, 0.72, 0.28))
		return 0.0
	if requires_pickaxe and not data.is_pickaxe:
		EventBus.notification_posted.emit(tr("NOTIFY_NODE_NEED_PICKAXE_FMT") % _localized_name(), Color(0.95, 0.72, 0.28))
		return 0.0
	if data.tool_tier < required_tool_tier:
		EventBus.notification_posted.emit(tr("NOTIFY_NODE_TIER_LOW_FMT") % _localized_name(), Color(0.95, 0.45, 0.25))
		return 0.0

	var mult: float = 1.0
	if kind == NodeKind.TREE:
		if data.is_chop:
			mult = 1.85 # Axes chop trees significantly faster
		else:
			mult = 0.40 # Tier-0 trees can still be chopped bare-handed/non-axe, slowly
			if not _warned_no_axe:
				_warned_no_axe = true
				EventBus.notification_posted.emit(tr("NOTIFY_NODE_AXE_TIP"), Color(0.95, 0.80, 0.35))

	var dealt: float = maxf(4.0, data.amount * mult)
	hp -= dealt
	DamagePopup3D.spawn(get_tree().current_scene, global_position + Vector3(0.0, 1.4, 0.0), "%d" % int(round(dealt)), &"weak" if data.is_chop and kind == NodeKind.TREE else &"normal")
	if kind == NodeKind.TREE:
		ProceduralAudio.play_sfx_3d(&"chop_wood", global_position)
	else:
		ProceduralAudio.play_sfx_3d(&"mine_rock", global_position)

	# Shake feedback via short tween
	if _visual_root != null:
		var tw: Tween = create_tween()
		tw.tween_property(_visual_root, "rotation_degrees:z", 5.0, 0.05)
		tw.tween_property(_visual_root, "rotation_degrees:z", -3.0, 0.06)
		tw.tween_property(_visual_root, "rotation_degrees:z", 0.0, 0.06)

	if hp <= 0.0:
		_complete_harvest()
	else:
		NetworkManager.broadcast_world_delta(&"damage_harvestable", {"chunk": chunk_key, "uid": uid, "hp": snappedf(hp, 0.5)})
	return dealt


func apply_remote_damage(new_hp: float) -> void:
	if _is_felling or kind == NodeKind.VEGVISIR:
		return
	hp = minf(hp, maxf(0.0, new_hp))
	if _visual_root != null:
		var tw: Tween = create_tween()
		tw.tween_property(_visual_root, "rotation_degrees:z", 5.0, 0.05)
		tw.tween_property(_visual_root, "rotation_degrees:z", -3.0, 0.06)
		tw.tween_property(_visual_root, "rotation_degrees:z", 0.0, 0.06)


func _complete_harvest() -> void:
	_is_felling = true
	var regrow_s: float = get_regrow_seconds()
	SaveManager.record_harvestable_removed(chunk_key, uid, regrow_s)
	NetworkManager.broadcast_world_delta(&"remove_harvestable", {"chunk": chunk_key, "uid": uid, "regrow_s": regrow_s})

	if kind == NodeKind.TREE and _visual_root != null:
		# Classic Valheim falling tree tilt before bursting into wood drops
		var tw: Tween = create_tween()
		tw.tween_property(_visual_root, "rotation_degrees:x", 82.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(_spawn_drops_and_free)
	else:
		_spawn_drops_and_free()


func _spawn_drops_and_free() -> void:
	var tree: SceneTree = get_tree()
	if tree != null:
		_spawn_loot(tree, drop_item_id, drop_amount, Vector3(0.0, 0.6, 0.0), "%s_d0" % uid)
		if kind == NodeKind.BEEHIVE:
			_spawn_loot(tree, &"queen_bee", 1, Vector3(0.4, 0.6, 0.2), "%s_qb" % uid)
		if secondary_drop_id != &"" and secondary_drop_amount > 0 and kind == NodeKind.TREE:
			_spawn_loot(tree, secondary_drop_id, secondary_drop_amount, Vector3(0.6, 0.6, 0.3), "%s_d1" % uid)
	queue_free()


func _spawn_loot(tree: SceneTree, id: StringName, amt: int, offset: Vector3, drop_uid: String) -> void:
	LootPickup.spawn_synced(tree, id, amt, global_position + offset, drop_uid, true)
