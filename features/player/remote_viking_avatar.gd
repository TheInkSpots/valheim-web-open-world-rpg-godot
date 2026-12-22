class_name RemoteVikingAvatar
extends StaticBody3D
## Stylized 3D remote player Viking character matching PlayerController visuals,
## with deterministic per-peer cloak color, floating nameplate, smooth interpolation,
## and walk/swing animation.

const CAPE_PALETTE: Array[Color] = [
	Color(0.68, 0.22, 0.20),
	Color(0.22, 0.48, 0.78),
	Color(0.24, 0.62, 0.34),
	Color(0.84, 0.56, 0.18),
	Color(0.56, 0.28, 0.72),
	Color(0.18, 0.64, 0.66),
	Color(0.78, 0.32, 0.52),
	Color(0.64, 0.68, 0.24),
	Color(0.45, 0.48, 0.80),
	Color(0.74, 0.42, 0.28),
]

var peer_id: int = 0
var player_name: String = "Viking"
var is_host: bool = false
var pvp_enabled: bool = false

var _visual_root: Node3D
var _right_arm: Node3D
var _rig_adapter: VisualRigAdapter = null
var _nameplate: Label3D
var _target_pos: Vector3 = Vector3.ZERO
var _target_yaw: float = 0.0
var _anim_state: StringName = &"idle"
var _has_received_state: bool = false
var _walk_bob_time: float = 0.0


func setup(p_peer_id: int, p_name: String, p_is_host: bool, p_pvp: bool) -> void:
	peer_id = p_peer_id
	name = "RemoteViking_%d" % p_peer_id
	collision_layer = 4 # Layer 3: Player (allows consensual PvP hit detection)
	collision_mask = 0
	add_to_group(&"players")
	add_to_group(&"remote_players")
	var col: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.85
	col.shape = cap
	col.position.y = 0.925
	add_child(col)
	_build_visuals()
	update_profile(p_name, p_is_host, p_pvp)


func receive_damage(data: DamageData, _attacker: Node = null) -> float:
	if not pvp_enabled:
		return 0.0
	NetworkManager.request_pvp_damage(peer_id, data)
	return data.amount


func update_profile(p_name: String, p_is_host: bool, p_pvp: bool) -> void:
	player_name = p_name
	is_host = p_is_host
	pvp_enabled = p_pvp
	if _nameplate == null:
		return
	var suffix: String = ""
	if is_host:
		suffix += " [HOST]"
	if pvp_enabled:
		suffix += " ⚔"
	_nameplate.text = "%s%s" % [player_name, suffix]
	_nameplate.modulate = Color(1.0, 0.45, 0.35) if pvp_enabled else (Color(1.0, 0.88, 0.45) if is_host else Color(0.82, 0.94, 1.0))


func apply_network_state(state: Dictionary) -> void:
	var new_pos: Vector3 = Vector3(
		float(state.get("x", 0.0)),
		float(state.get("y", 0.0)),
		float(state.get("z", 0.0))
	)
	_target_pos = new_pos
	_target_yaw = float(state.get("yaw", 0.0))
	_anim_state = StringName(String(state.get("anim", "idle")))

	var is_dead_state: bool = _anim_state == &"dead"
	visible = not is_dead_state
	collision_layer = 0 if is_dead_state else 4

	var state_pvp: bool = bool(state.get("pvp", pvp_enabled))
	if state_pvp != pvp_enabled:
		update_profile(player_name, is_host, state_pvp)

	if not _has_received_state or global_position.distance_to(_target_pos) > 40.0:
		_has_received_state = true
		global_position = _target_pos
		rotation.y = _target_yaw


func _process(delta: float) -> void:
	if not _has_received_state:
		return
	if _anim_state == &"dead":
		visible = false
		collision_layer = 0
		return
	visible = true
	collision_layer = 4
	var alpha: float = clampf(14.0 * delta, 0.0, 1.0)
	var prev_pos: Vector3 = global_position
	global_position = global_position.lerp(_target_pos, alpha)
	rotation.y = lerp_angle(rotation.y, _target_yaw, alpha)

	var is_sleeping: bool = _anim_state == &"sleep"
	var is_swim: bool = _anim_state == &"swim_idle" or _anim_state == &"swim_move"
	var est_vel: Vector3 = (global_position - prev_pos) / maxf(delta, 0.001)
	if is_swim and _anim_state == &"swim_move" and Vector2(est_vel.x, est_vel.z).length() < 0.5:
		est_vel = -global_transform.basis.z * 2.8
	var moving: bool = not is_sleeping and (_anim_state == &"run" or _anim_state == &"swim_move" or Vector2(global_position.x - _target_pos.x, global_position.z - _target_pos.z).length() > 0.08)
	if _rig_adapter != null and _rig_adapter.has_gltf_skeleton():
		_rig_adapter.set_sleeping_pose(is_sleeping)
		_rig_adapter.set_swimming(is_swim)
		_rig_adapter.update_locomotion(delta, est_vel if moving else Vector3.ZERO, global_transform.basis, not is_swim, false, false, is_swim)
	if _visual_root != null:
		var target_rx: float = PI * 0.5 if is_sleeping else 0.0
		_visual_root.rotation.x = lerp_angle(_visual_root.rotation.x, target_rx, 10.0 * delta)
		if is_sleeping:
			_visual_root.position.y = lerpf(_visual_root.position.y, 0.06, 10.0 * delta)
		elif _rig_adapter != null and _rig_adapter.has_gltf_skeleton():
			_visual_root.position.y = lerpf(_visual_root.position.y, 0.0, 10.0 * delta)
		elif moving:
			_walk_bob_time += delta * 10.0
			_visual_root.position.y = absf(sin(_walk_bob_time)) * 0.07
		else:
			_visual_root.position.y = lerpf(_visual_root.position.y, 0.0, 10.0 * delta)
	if _right_arm != null:
		if moving:
			_right_arm.rotation_degrees.x = sin(_walk_bob_time) * 22.0
		else:
			_right_arm.rotation_degrees.x = lerpf(_right_arm.rotation_degrees.x, 0.0, 10.0 * delta)


func _build_visuals() -> void:
	if _visual_root != null:
		return
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	var cape_col: Color = CAPE_PALETTE[absi(peer_id) % CAPE_PALETTE.size()]

	var torso: MeshInstance3D = MeshInstance3D.new()
	var tm: BoxMesh = BoxMesh.new()
	tm.size = Vector3(0.62, 0.85, 0.36)
	torso.mesh = tm
	torso.position = Vector3(0.0, 1.05, 0.0)
	torso.material_override = PixelMaterialLibrary.get_material(&"remote_tunic", cape_col.darkened(0.32))
	_visual_root.add_child(torso)

	var cape: MeshInstance3D = MeshInstance3D.new()
	var cm: BoxMesh = BoxMesh.new()
	cm.size = Vector3(0.68, 0.95, 0.08)
	cape.mesh = cm
	cape.position = Vector3(0.0, 0.98, 0.22)
	cape.material_override = PixelMaterialLibrary.get_material(&"remote_cape", cape_col)
	_visual_root.add_child(cape)

	var head: MeshInstance3D = MeshInstance3D.new()
	var hm: BoxMesh = BoxMesh.new()
	hm.size = Vector3(0.38, 0.40, 0.38)
	head.mesh = hm
	head.position = Vector3(0.0, 1.68, 0.0)
	head.material_override = PixelMaterialLibrary.get_material(&"viking_skin", Color(0.86, 0.68, 0.54))
	_visual_root.add_child(head)

	var helm: MeshInstance3D = MeshInstance3D.new()
	var hlm: SphereMesh = SphereMesh.new()
	hlm.radius = 0.24
	hlm.height = 0.28
	helm.mesh = hlm
	helm.position = Vector3(0.0, 1.84, 0.0)
	helm.material_override = PixelMaterialLibrary.get_material(&"viking_helm", Color(0.58, 0.62, 0.68), 0.45)
	_visual_root.add_child(helm)

	_right_arm = Node3D.new()
	_right_arm.position = Vector3(0.42, 1.32, 0.0)
	_visual_root.add_child(_right_arm)

	var weapon_mesh: MeshInstance3D = MeshInstance3D.new()
	var wm: BoxMesh = BoxMesh.new()
	wm.size = Vector3(0.12, 0.95, 0.12)
	weapon_mesh.mesh = wm
	weapon_mesh.position = Vector3(0.0, -0.15, -0.35)
	weapon_mesh.rotation_degrees.x = -65.0
	weapon_mesh.material_override = PixelMaterialLibrary.get_material(&"viking_weapon", Color(0.76, 0.72, 0.64), 0.4)
	_right_arm.add_child(weapon_mesh)

	var left_shield: Node3D = Node3D.new()
	left_shield.position = Vector3(-0.44, 1.15, -0.22)
	_visual_root.add_child(left_shield)
	var shield_mesh: MeshInstance3D = MeshInstance3D.new()
	var sm: CylinderMesh = CylinderMesh.new()
	sm.top_radius = 0.38
	sm.bottom_radius = 0.38
	sm.height = 0.08
	sm.radial_segments = 10
	shield_mesh.mesh = sm
	shield_mesh.rotation_degrees.x = 90.0
	shield_mesh.material_override = PixelMaterialLibrary.get_material(&"wood_shield", Color(0.64, 0.44, 0.24))
	left_shield.add_child(shield_mesh)

	if ResourceLoader.exists("res://assets/models/characters/viking.glb"):
		var proc_group: Node3D = Node3D.new()
		proc_group.name = "ProceduralViking"
		var to_move: Array[Node] = []
		for ch: Node in _visual_root.get_children():
			to_move.append(ch)
		_visual_root.add_child(proc_group)
		for ch: Node in to_move:
			_visual_root.remove_child(ch)
			proc_group.add_child(ch)
		_rig_adapter = VisualRigAdapter.new()
		_rig_adapter.name = "VisualRigAdapter"
		var tint: Color = Color.WHITE.lerp(cape_col, 0.16)
		_rig_adapter.configure("res://assets/models/characters/viking.glb", proc_group, false, tint, true)
		_visual_root.add_child(_rig_adapter)

	_nameplate = Label3D.new()
	_nameplate.position = Vector3(0.0, 2.35, 0.0)
	_nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_nameplate.no_depth_test = true
	_nameplate.font_size = 32
	_nameplate.outline_size = 8
	_nameplate.text = player_name
	add_child(_nameplate)
