class_name VisualRigAdapter
extends Node3D
## Drop-in glTF 2.0 (.glb) skeletal rig adapter with automatic BoneAttachment3D sockets,
## Nearest-filtered low-res materials, AnimationTree (BlendSpace1D locomotion + masked UpperOneShot),
## distance animation culling, spectral/star tinting, and procedural fallback toggle.

signal anim_event(event_name: StringName)

@export var use_gltf_mesh: bool = true
@export var gltf_scene: PackedScene = null
@export var procedural_fallback: Node3D = null
@export var variant_tint: Color = Color.WHITE
@export var is_quadruped: bool = false
@export var cull_anim_distance: float = 55.0

static var _scene_cache: Dictionary = {} # String -> PackedScene
static var _mat_cache: Dictionary = {} # String -> BaseMaterial3D

var _rig_instance: Node3D = null
var _skeleton: Skeleton3D = null
var _anim_player: AnimationPlayer = null
var _anim_tree: AnimationTree = null
var _active_sockets: Dictionary = {} # StringName -> BoneAttachment3D
var _equipped_nodes: Dictionary = {} # StringName -> Node3D
var _equipped_paths: Dictionary = {} # StringName -> String
var _action_clips: Array[StringName] = []
var _last_blend: float = 0.0
var _cull_timer: float = 0.0
var _anim_driver: AnimationDriver = null
var _proc_motion: ProceduralMotion = null
var _uses_2d_blend: bool = false
var _has_swim_blend: bool = false
var _has_bow_aim: bool = false


func _ready() -> void:
	_rebuild_active_visual()


func configure(p_gltf_path: String, p_fallback: Node3D, p_quadruped: bool = false, p_tint: Color = Color.WHITE, p_use_gltf: bool = true) -> void:
	procedural_fallback = p_fallback
	is_quadruped = p_quadruped
	variant_tint = p_tint
	use_gltf_mesh = p_use_gltf
	if not p_gltf_path.is_empty() and ResourceLoader.exists(p_gltf_path):
		var res: Resource = load(p_gltf_path)
		if res is PackedScene:
			gltf_scene = res as PackedScene
	if is_inside_tree():
		_rebuild_active_visual()


func set_use_gltf(enabled: bool) -> void:
	use_gltf_mesh = enabled
	_rebuild_active_visual()


func has_gltf_skeleton() -> bool:
	return _skeleton != null and is_instance_valid(_skeleton)


func get_socket(socket_name: StringName) -> BoneAttachment3D:
	var sock: BoneAttachment3D = _active_sockets.get(socket_name, null) as BoneAttachment3D
	if sock != null and is_instance_valid(sock):
		return sock
	return null


func set_move_blend(norm_speed: float) -> void:
	_last_blend = clampf(norm_speed, 0.0, 1.0)
	if _anim_tree != null and _anim_tree.active:
		if _uses_2d_blend:
			_anim_tree.set("parameters/Locomotion/blend_position", Vector2(0.0, _last_blend))
		else:
			_anim_tree.set("parameters/Locomotion/blend_position", _last_blend)


func update_locomotion(delta: float, world_vel: Vector3, basis: Basis, is_grounded: bool, is_sprinting: bool, is_sneaking: bool = false, is_swimming: bool = false) -> void:
	if _anim_driver != null:
		_anim_driver.update_locomotion(delta, world_vel, basis, is_grounded, is_sprinting, is_sneaking, is_swimming)
	if _proc_motion != null:
		_proc_motion.current_world_vel = world_vel
		_proc_motion.is_swimming = is_swimming


func set_swimming(swimming: bool) -> void:
	if _proc_motion != null:
		_proc_motion.is_swimming = swimming


func set_bow_aiming(active: bool) -> void:
	if _anim_driver != null:
		_anim_driver.set_bow_aiming(active)


func trigger_hitstop(duration_sec: float = 0.055) -> void:
	if _anim_driver != null:
		_anim_driver.trigger_hitstop(duration_sec)


func set_weapon_stance(stance: AnimationDriver.WeaponStance) -> void:
	if _anim_driver != null:
		_anim_driver.set_weapon_stance(stance)


func set_look_target(world_pos: Vector3, active: bool = true) -> void:
	if _proc_motion != null:
		_proc_motion.set_look_target(world_pos, active)


func set_fatigue_ratio(ratio: float) -> void:
	if _proc_motion != null:
		_proc_motion.fatigue_ratio = clampf(ratio, 0.0, 1.0)


func set_sleeping_pose(sleeping: bool) -> void:
	if _proc_motion != null:
		_proc_motion.set_physics_process(not sleeping)
	if sleeping:
		set_move_blend(0.0)


func play_directional_hit(local_dir: Vector3) -> void:
	var clip: StringName = &"Hit_Stagger"
	if local_dir.z > 0.25 and _action_clips.has(&"Hit_Back"):
		clip = &"Hit_Back"
	elif local_dir.z < -0.25 and _action_clips.has(&"Hit_Front"):
		clip = &"Hit_Front"
	play_upper_action(clip)


func play_upper_action(clip_name: StringName) -> void:
	if _anim_tree == null or not _anim_tree.active:
		return
	if not _action_clips.has(clip_name):
		return
	_anim_tree.set("parameters/ActionState/transition_request", String(clip_name))
	_anim_tree.set("parameters/UpperOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func equip_socket_mesh(socket_name: StringName, item_scene: PackedScene) -> void:
	if _equipped_nodes.has(socket_name):
		var old_node: Node = _equipped_nodes[socket_name] as Node
		if old_node != null and is_instance_valid(old_node):
			old_node.queue_free()
		_equipped_nodes.erase(socket_name)
	_equipped_paths.erase(socket_name)
	var sock: BoneAttachment3D = get_socket(socket_name)
	if sock == null or item_scene == null:
		return
	var mesh_node: Node3D = item_scene.instantiate() as Node3D
	if mesh_node == null:
		return
	_enforce_nearest_and_tint(mesh_node, Color.WHITE)
	sock.add_child(mesh_node)
	_equipped_nodes[socket_name] = mesh_node


func equip_socket_path(socket_name: StringName, glb_path: String) -> void:
	if String(_equipped_paths.get(socket_name, "")) == glb_path:
		return
	var scene: PackedScene = load_cached_scene(glb_path) if not glb_path.is_empty() else null
	equip_socket_mesh(socket_name, scene)
	_equipped_paths[socket_name] = glb_path


static func resolve_gear_glb_path(item_id: StringName) -> String:
	if item_id == &"":
		return ""
	match item_id:
		&"stone_axe":
			return "res://assets/models/weapons/weapon_axe.glb"
		&"stone_pickaxe":
			return "res://assets/models/weapons/antler_pickaxe.glb"
		&"wood_shield":
			return "res://assets/models/weapons/shield_round.glb"
		&"leather_helm":
			return "res://assets/models/weapons/helm_viking.glb"
	var candidate: String = "res://assets/models/weapons/%s.glb" % String(item_id)
	return candidate if ResourceLoader.exists(candidate) else ""


static func load_cached_scene(path: String) -> PackedScene:
	if path.is_empty():
		return null
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		_scene_cache[path] = null
		return null
	var ps: PackedScene = load(path) as PackedScene
	_scene_cache[path] = ps
	return ps


static func sync_player_equipment(adapter: VisualRigAdapter, inv: InventoryComponent) -> void:
	if adapter == null or inv == null or not adapter.has_gltf_skeleton():
		return
	var w: ItemData = inv.get_equipped_weapon_data()
	var s: ItemData = inv.get_equipped_shield_data()
	if w != null and w.category == ItemData.Category.BOW:
		adapter.equip_socket_path(&"Socket_Hand_R", "")
		adapter.equip_socket_path(&"Socket_Hand_L", resolve_gear_glb_path(w.id))
	else:
		adapter.equip_socket_path(&"Socket_Hand_R", resolve_gear_glb_path(w.id) if w != null else "")
		adapter.equip_socket_path(&"Socket_Hand_L", resolve_gear_glb_path(s.id) if s != null else "")
	adapter.equip_socket_path(&"Socket_Head", resolve_gear_glb_path(inv.equipped_helm))


func emit_anim_event(event_name: StringName) -> void:
	anim_event.emit(event_name)


func _process(delta: float) -> void:
	if _anim_tree == null:
		return
	_cull_timer += delta
	if _cull_timer < 0.5:
		return
	_cull_timer = 0.0
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
	if cam == null:
		return
	var dist: float = cam.global_position.distance_to(global_position)
	_anim_tree.active = dist <= cull_anim_distance


func _rebuild_active_visual() -> void:
	if _rig_instance != null and is_instance_valid(_rig_instance):
		_rig_instance.queue_free()
		_rig_instance = null
	_skeleton = null
	_anim_player = null
	_anim_tree = null
	_anim_driver = null
	_proc_motion = null
	_uses_2d_blend = false
	_has_swim_blend = false
	_has_bow_aim = false
	_active_sockets.clear()
	_equipped_nodes.clear()
	_equipped_paths.clear()
	_action_clips.clear()

	if use_gltf_mesh and gltf_scene != null:
		if procedural_fallback != null:
			procedural_fallback.visible = false
		var inst: Node = gltf_scene.instantiate()
		if inst is Node3D:
			_rig_instance = inst as Node3D
			add_child(_rig_instance)
			_bind_rig(_rig_instance)
	elif procedural_fallback != null:
		procedural_fallback.visible = true


func _bind_rig(rig_root: Node3D) -> void:
	apply_character_pbr_shader(rig_root, variant_tint)

	var found_skels: Array[Node] = rig_root.find_children("*", "Skeleton3D", true, false)
	if not found_skels.is_empty():
		_skeleton = found_skels[0] as Skeleton3D
		_ensure_sockets(_skeleton)

	for existing_sock: Node in rig_root.find_children("Socket_*", "BoneAttachment3D", true, false):
		if existing_sock is BoneAttachment3D:
			_active_sockets[StringName(existing_sock.name)] = existing_sock as BoneAttachment3D

	var existing_tree: AnimationTree = rig_root.find_child("AnimationTree", true, false) as AnimationTree
	var anim_players: Array[Node] = rig_root.find_children("*", "AnimationPlayer", true, false)
	if not anim_players.is_empty():
		_anim_player = anim_players[0] as AnimationPlayer
	elif _skeleton != null:
		_anim_player = _attach_shared_anim_libraries(rig_root, _skeleton)
	if _anim_player != null:
		if existing_tree != null:
			_anim_tree = existing_tree
			_anim_tree.active = true
		else:
			_build_animation_tree(rig_root, _anim_player)

	if _anim_tree != null:
		_anim_driver = AnimationDriver.new()
		_anim_driver.name = "AnimationDriver"
		rig_root.add_child(_anim_driver)
		_anim_driver.bind(_anim_tree, _uses_2d_blend, _has_swim_blend, _has_bow_aim)

	if _skeleton != null:
		_proc_motion = ProceduralMotion.new()
		_proc_motion.name = "ProceduralMotion"
		rig_root.add_child(_proc_motion)
		_proc_motion.bind(_skeleton, self)


func _attach_shared_anim_libraries(rig_root: Node3D, skel: Skeleton3D) -> AnimationPlayer:
	var libs: Array[String] = []
	if not is_quadruped and skel.find_bone("Hips") >= 0 and skel.find_bone("UpperArm.L") >= 0:
		libs = ["res://assets/animations/humanoid_locomotion.res", "res://assets/animations/humanoid_combat.res"]
	elif is_quadruped and skel.find_bone("Pelvis") >= 0 and skel.find_bone("Hip.FL") >= 0:
		libs = ["res://assets/animations/quadruped_wolf.res"]
	if libs.is_empty():
		return null
	var ap: AnimationPlayer = AnimationPlayer.new()
	ap.name = "SharedAnimPlayer"
	rig_root.add_child(ap)
	var target_skel_path: String = String(rig_root.get_path_to(skel))
	var default_lib: AnimationLibrary = AnimationLibrary.new()
	for lib_path: String in libs:
		if not ResourceLoader.exists(lib_path):
			continue
		var res: Resource = load(lib_path)
		if res is AnimationLibrary:
			var src_lib: AnimationLibrary = res as AnimationLibrary
			for anim_name: StringName in src_lib.get_animation_list():
				if default_lib.has_animation(anim_name):
					continue
				var dup: Animation = src_lib.get_animation(anim_name).duplicate(true) as Animation
				# Retarget bone track prefixes to this rig's Skeleton3D path and drop method tracks
				for t: int in range(dup.get_track_count() - 1, -1, -1):
					if dup.track_get_type(t) == Animation.TYPE_METHOD:
						dup.remove_track(t)
						continue
					var tp: String = String(dup.track_get_path(t))
					var colon_idx: int = tp.find(":")
					if colon_idx >= 0:
						dup.track_set_path(t, NodePath("%s%s" % [target_skel_path, tp.substr(colon_idx)]))
				default_lib.add_animation(anim_name, dup)
	if default_lib.get_animation_list().is_empty():
		ap.queue_free()
		return null
	ap.add_animation_library(&"", default_lib)
	return ap


static func find_bone_any(skel: Skeleton3D, candidates: PackedStringArray) -> String:
	if skel == null:
		return ""
	for cand: String in candidates:
		if skel.find_bone(cand) >= 0:
			return cand
	var bc: int = skel.get_bone_count()
	for cand: String in candidates:
		var cl: String = cand.to_lower()
		for i: int in range(bc):
			var bn: String = skel.get_bone_name(i)
			if bn.to_lower() == cl:
				return bn
	return ""


func _ensure_sockets(skel: Skeleton3D) -> void:
	var socket_candidates: Dictionary = {
		&"Socket_FX_Chest": PackedStringArray(["Chest", "chest", "Spine", "spine"]),
		&"Socket_Head": PackedStringArray(["Head", "head"]),
		&"Socket_Back": PackedStringArray(["Chest", "chest", "Spine", "spine"]),
	}
	if is_quadruped:
		socket_candidates[&"Socket_Saddle"] = PackedStringArray(["Spine", "spine"])
	else:
		socket_candidates[&"Socket_Hand_R"] = PackedStringArray(["Hand.R", "handslot.r", "hand.r", "RightHand"])
		socket_candidates[&"Socket_Hand_L"] = PackedStringArray(["Hand.L", "handslot.l", "hand.l", "LeftHand"])

	for sock_var: Variant in socket_candidates.keys():
		var sock_name: StringName = sock_var as StringName
		var bone_name: String = find_bone_any(skel, socket_candidates[sock_var] as PackedStringArray)
		var existing: Node = skel.get_node_or_null(NodePath(String(sock_name)))
		if existing is BoneAttachment3D:
			_active_sockets[sock_name] = existing as BoneAttachment3D
			continue
		if bone_name.is_empty():
			continue
		var ba: BoneAttachment3D = BoneAttachment3D.new()
		ba.name = String(sock_name)
		ba.bone_name = bone_name
		skel.add_child(ba)
		_active_sockets[sock_name] = ba


func _build_animation_tree(rig_root: Node3D, anim_player: AnimationPlayer) -> void:
	var avail: PackedStringArray = anim_player.get_animation_list()
	if avail.is_empty():
		return

	# Ensure looping on locomotion & sustained bow draw clips
	for loop_clip: String in ["Idle", "Walk", "Walk_B", "Walk_L", "Walk_R", "Sneak_Idle", "Sneak_Walk", "Run", "Sprint", "Swim_Idle", "Swim_Move", "Bow_Draw"]:
		if anim_player.has_animation(loop_clip):
			anim_player.get_animation(loop_clip).loop_mode = Animation.LOOP_LINEAR

	var bt: AnimationNodeBlendTree = AnimationNodeBlendTree.new()

	var has_dir_clips: bool = anim_player.has_animation("Walk_B") and anim_player.has_animation("Walk_L") and anim_player.has_animation("Walk_R")
	_uses_2d_blend = has_dir_clips
	if has_dir_clips:
		var loco2: AnimationNodeBlendSpace2D = AnimationNodeBlendSpace2D.new()
		loco2.min_space = Vector2(-1.0, -1.0)
		loco2.max_space = Vector2(1.0, 1.0)
		for pt: Array in [
			["Idle", Vector2(0.0, 0.0)],
			["Walk", Vector2(0.0, 0.45)],
			["Run", Vector2(0.0, 0.72)],
			["Sprint", Vector2(0.0, 1.0)],
			["Walk_B", Vector2(0.0, -0.55)],
			["Walk_L", Vector2(-0.6, 0.0)],
			["Walk_R", Vector2(0.6, 0.0)],
		]:
			var cn: String = String(pt[0])
			if anim_player.has_animation(cn):
				var an2: AnimationNodeAnimation = AnimationNodeAnimation.new()
				an2.animation = StringName(cn)
				loco2.add_blend_point(an2, pt[1] as Vector2, -1, StringName(cn))
		bt.add_node(&"Locomotion", loco2)
	else:
		var loco: AnimationNodeBlendSpace1D = AnimationNodeBlendSpace1D.new()
		loco.min_space = 0.0
		loco.max_space = 1.0
		var loco_points: Array[Array] = [["Idle", 0.0], ["Walk", 0.35], ["Run", 0.70], ["Sprint", 1.0]]
		var added_loco: int = 0
		for pair: Array in loco_points:
			var cname: String = String(pair[0])
			if anim_player.has_animation(cname):
				var an: AnimationNodeAnimation = AnimationNodeAnimation.new()
				an.animation = StringName(cname)
				loco.add_blend_point(an, float(pair[1]), -1, StringName(cname))
				added_loco += 1
		if added_loco == 0:
			var fallback_an: AnimationNodeAnimation = AnimationNodeAnimation.new()
			fallback_an.animation = StringName(avail[0])
			loco.add_blend_point(fallback_an, 0.0, -1, &"Idle")
		bt.add_node(&"Locomotion", loco)

	var pace_scale: AnimationNodeTimeScale = AnimationNodeTimeScale.new()
	bt.add_node(&"PaceScale", pace_scale)

	_has_swim_blend = anim_player.has_animation("Swim_Idle") or anim_player.has_animation("Swim_Move")
	if _has_swim_blend:
		var swim_bs: AnimationNodeBlendSpace1D = AnimationNodeBlendSpace1D.new()
		swim_bs.min_space = 0.0
		swim_bs.max_space = 1.0
		if anim_player.has_animation("Swim_Idle"):
			var si: AnimationNodeAnimation = AnimationNodeAnimation.new()
			si.animation = &"Swim_Idle"
			swim_bs.add_blend_point(si, 0.0, -1, &"Swim_Idle")
		if anim_player.has_animation("Swim_Move"):
			var sm_an: AnimationNodeAnimation = AnimationNodeAnimation.new()
			sm_an.animation = &"Swim_Move"
			swim_bs.add_blend_point(sm_an, 1.0, -1, &"Swim_Move")
		bt.add_node(&"SwimBlend", swim_bs)

		var loco_mode: AnimationNodeTransition = AnimationNodeTransition.new()
		loco_mode.xfade_time = 0.22
		loco_mode.input_count = 2
		loco_mode.set_input_name(0, "Ground")
		loco_mode.set_input_name(1, "Swim")
		bt.add_node(&"LocoMode", loco_mode)
		bt.connect_node(&"LocoMode", 0, &"Locomotion")
		bt.connect_node(&"LocoMode", 1, &"SwimBlend")
		bt.connect_node(&"PaceScale", 0, &"LocoMode")
	else:
		bt.connect_node(&"PaceScale", 0, &"Locomotion")

	var upper_bones: PackedStringArray = PackedStringArray([
		"Spine", "Chest", "Neck", "Head",
		"Shoulder.L", "UpperArm.L", "LowerArm.L", "Hand.L",
		"Shoulder.R", "UpperArm.R", "LowerArm.R", "Hand.R",
		"spine", "chest", "head",
		"upperarm.l", "lowerarm.l", "wrist.l", "hand.l", "handslot.l",
		"upperarm.r", "lowerarm.r", "wrist.r", "hand.r", "handslot.r",
	])
	var skel_path: String = String(rig_root.get_path_to(_skeleton)) if _skeleton != null else ""

	var base_chain: StringName = &"PaceScale"
	_has_bow_aim = not is_quadruped and anim_player.has_animation("Bow_Draw")
	if _has_bow_aim:
		var bow_anim: AnimationNodeAnimation = AnimationNodeAnimation.new()
		bow_anim.animation = &"Bow_Draw"
		bt.add_node(&"BowAimAnim", bow_anim)
		var bow_blend: AnimationNodeBlend2 = AnimationNodeBlend2.new()
		if _skeleton != null:
			bow_blend.filter_enabled = true
			for bone_n: String in upper_bones:
				if _skeleton.find_bone(bone_n) >= 0:
					bow_blend.set_filter_path(NodePath("%s:%s" % [skel_path, bone_n]), true)
		bt.add_node(&"BowAimBlend", bow_blend)
		bt.connect_node(&"BowAimBlend", 0, base_chain)
		bt.connect_node(&"BowAimBlend", 1, &"BowAimAnim")
		base_chain = &"BowAimBlend"

	var hitstop_scale: AnimationNodeTimeScale = AnimationNodeTimeScale.new()
	bt.add_node(&"HitstopScale", hitstop_scale)

	var candidate_actions: Array[StringName] = [
		&"Attack_1", &"Attack_2", &"Attack_3", &"Attack_Heavy",
		&"Bow_Draw", &"Bow_Shoot", &"Cast_Magic", &"Block_Hold", &"Dodge_Roll",
		&"Hit_Stagger", &"Hit_Front", &"Hit_Back", &"Death",
	]
	for cname: StringName in candidate_actions:
		if anim_player.has_animation(String(cname)):
			_action_clips.append(cname)

	if _action_clips.is_empty():
		bt.connect_node(&"HitstopScale", 0, base_chain)
		bt.connect_node(&"output", 0, &"HitstopScale")
	else:
		var trans: AnimationNodeTransition = AnimationNodeTransition.new()
		trans.input_count = _action_clips.size()
		bt.add_node(&"ActionState", trans)
		for i: int in range(_action_clips.size()):
			var cname: StringName = _action_clips[i]
			trans.set_input_name(i, String(cname))
			var an_node_name: StringName = StringName("Act_%s" % String(cname))
			var act_anim: AnimationNodeAnimation = AnimationNodeAnimation.new()
			act_anim.animation = cname
			bt.add_node(an_node_name, act_anim)
			bt.connect_node(&"ActionState", i, an_node_name)

		var oneshot: AnimationNodeOneShot = AnimationNodeOneShot.new()
		oneshot.fadein_time = 0.08
		oneshot.fadeout_time = 0.14
		if not is_quadruped and _skeleton != null:
			oneshot.filter_enabled = true
			for bone_n: String in upper_bones:
				if _skeleton.find_bone(bone_n) >= 0:
					oneshot.set_filter_path(NodePath("%s:%s" % [skel_path, bone_n]), true)
		bt.add_node(&"UpperOneShot", oneshot)
		bt.connect_node(&"UpperOneShot", 0, base_chain)
		bt.connect_node(&"UpperOneShot", 1, &"ActionState")
		bt.connect_node(&"HitstopScale", 0, &"UpperOneShot")
		bt.connect_node(&"output", 0, &"HitstopScale")

	_anim_tree = AnimationTree.new()
	_anim_tree.name = "AnimationTree"
	rig_root.add_child(_anim_tree)
	_anim_tree.root_node = _anim_tree.get_path_to(rig_root)
	_anim_tree.anim_player = _anim_tree.get_path_to(anim_player)
	_anim_tree.tree_root = bt
	_anim_tree.active = true
	_anim_tree.set("parameters/PaceScale/scale", 1.0)
	_anim_tree.set("parameters/HitstopScale/scale", 1.0)
	if _has_swim_blend:
		_anim_tree.set("parameters/LocoMode/transition_request", "Ground")
		_anim_tree.set("parameters/SwimBlend/blend_position", 0.0)
	if _has_bow_aim:
		_anim_tree.set("parameters/BowAimBlend/blend_amount", 0.0)
	set_move_blend(_last_blend)


func _enforce_nearest_and_tint(root_node: Node, tint: Color) -> void:
	apply_nearest_filter(root_node, tint)


static func apply_character_pbr_shader(root_node: Node, tint: Color = Color.WHITE, rim_color: Color = Color(0.62, 0.74, 0.88), rim_strength: float = 0.28) -> void:
	var sh: Shader = PixelMaterialLibrary.get_character_pbr_shader()
	if sh == null:
		apply_nearest_filter(root_node, tint)
		return
	var meshes: Array[Node] = root_node.find_children("*", "MeshInstance3D", true, false)
	if root_node is MeshInstance3D:
		meshes.append(root_node)
	for m_node: Node in meshes:
		var mi: MeshInstance3D = m_node as MeshInstance3D
		if mi.mesh == null:
			continue
		for s: int in range(mi.mesh.get_surface_count()):
			var src_bm: BaseMaterial3D = mi.get_active_material(s) as BaseMaterial3D
			if src_bm == null:
				continue
			var cache_key: String = "pbr_%d_%d_%d" % [src_bm.get_instance_id(), tint.to_rgba32(), rim_color.to_rgba32()]
			var sm: ShaderMaterial = _mat_cache.get(cache_key, null) as ShaderMaterial
			if sm == null:
				sm = ShaderMaterial.new()
				sm.shader = sh
				var has_alb: bool = src_bm.albedo_texture != null
				sm.set_shader_parameter(&"has_albedo_tex", has_alb)
				if has_alb:
					sm.set_shader_parameter(&"albedo_tex", src_bm.albedo_texture)
				var has_nrm: bool = src_bm.normal_enabled and src_bm.normal_texture != null
				sm.set_shader_parameter(&"has_normal_tex", has_nrm)
				if has_nrm:
					sm.set_shader_parameter(&"normal_tex", src_bm.normal_texture)
				var orm_tex: Texture2D = src_bm.roughness_texture if src_bm.roughness_texture != null else src_bm.metallic_texture
				var has_orm: bool = orm_tex != null
				sm.set_shader_parameter(&"has_orm_tex", has_orm)
				if has_orm:
					sm.set_shader_parameter(&"orm_tex", orm_tex)
				var fc: Color = src_bm.albedo_color * tint
				sm.set_shader_parameter(&"albedo_tint", Vector3(fc.r, fc.g, fc.b))
				sm.set_shader_parameter(&"roughness_val", src_bm.roughness)
				sm.set_shader_parameter(&"metallic_val", src_bm.metallic)
				sm.set_shader_parameter(&"rim_color", Vector3(rim_color.r, rim_color.g, rim_color.b))
				sm.set_shader_parameter(&"rim_strength", rim_strength)
				if src_bm.emission_enabled:
					var ec: Color = src_bm.emission
					sm.set_shader_parameter(&"emission_color", Vector3(ec.r, ec.g, ec.b))
					sm.set_shader_parameter(&"emission_energy", src_bm.emission_energy_multiplier)
				else:
					sm.set_shader_parameter(&"emission_energy", 0.0)
				_mat_cache[cache_key] = sm
			mi.set_surface_override_material(s, sm)


static func apply_nearest_filter(root_node: Node, tint: Color = Color.WHITE, emission_color: Color = Color.BLACK) -> void:
	var needs_override: bool = tint != Color.WHITE or emission_color != Color.BLACK
	var meshes: Array[Node] = root_node.find_children("*", "MeshInstance3D", true, false)
	if root_node is MeshInstance3D:
		meshes.append(root_node)
	for m_node: Node in meshes:
		var mi: MeshInstance3D = m_node as MeshInstance3D
		if mi.mesh == null:
			continue
		for s: int in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.get_active_material(s)
			if not (mat is BaseMaterial3D):
				continue
			var src_bm: BaseMaterial3D = mat as BaseMaterial3D
			if not needs_override:
				src_bm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				continue
			var cache_key: String = "%d_%d_%d" % [src_bm.get_instance_id(), tint.to_rgba32(), emission_color.to_rgba32()]
			var bm: BaseMaterial3D = _mat_cache.get(cache_key, null) as BaseMaterial3D
			if bm == null:
				bm = src_bm.duplicate() as BaseMaterial3D
				bm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				if tint != Color.WHITE:
					bm.albedo_color = bm.albedo_color * tint
				if emission_color != Color.BLACK:
					bm.emission_enabled = true
					bm.emission = emission_color
				_mat_cache[cache_key] = bm
			mi.set_surface_override_material(s, bm)
