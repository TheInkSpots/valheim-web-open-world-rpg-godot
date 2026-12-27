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
var _left_shield: Node3D
var _bubble_mesh: MeshInstance3D = null
var _rig_adapter: VisualRigAdapter = null
var _nameplate: Label3D
var _target_pos: Vector3 = Vector3.ZERO
var _target_yaw: float = 0.0
var _synced_vel: Vector3 = Vector3.ZERO
var _state_flags: int = NetworkManager.PlayerStateFlag.GROUNDED
var _weapon_stance: int = 0
var _hp: int = 0
var _max_hp: int = 0
var _visual_buffs: int = 0
var _equipped_visuals: PackedStringArray = PackedStringArray()
var _on_ship_uid: String = ""
var _target_local_pos: Vector3 = Vector3.ZERO
var _cur_local_pos: Vector3 = Vector3.ZERO
var _target_local_yaw: float = 0.0
var _cur_local_yaw: float = 0.0
var _swing_anim_timer: float = 0.0
var _has_received_state: bool = false
var _walk_bob_time: float = 0.0
var _xp_fx: Dictionary = {}
var _held_torch: Node3D = null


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
	_refresh_nameplate()


func _refresh_nameplate() -> void:
	if _nameplate == null:
		return
	var suffix: String = ""
	if is_host:
		suffix += " [HOST]"
	if pvp_enabled:
		suffix += " [PvP]"
	if (_visual_buffs & NetworkManager.VisualBuffFlag.BURNING) != 0:
		suffix += " [BURN]"
	if (_visual_buffs & NetworkManager.VisualBuffFlag.POISONED) != 0:
		suffix += " [PSN]"
	if (_visual_buffs & NetworkManager.VisualBuffFlag.FROSTED) != 0:
		suffix += " [ICE]"
	if (_visual_buffs & NetworkManager.VisualBuffFlag.FORSAKEN_ACTIVE) != 0:
		suffix += " [PWR]"
	var hp_line: String = ("\n%d / %d HP" % [_hp, _max_hp]) if (_max_hp > 0 and _hp < _max_hp) else ""
	_nameplate.text = "%s%s%s" % [player_name, suffix, hp_line]
	_nameplate.modulate = Color(1.0, 0.45, 0.35) if pvp_enabled else (Color(1.0, 0.88, 0.45) if is_host else Color(0.82, 0.94, 1.0))


func apply_network_state(state: Dictionary) -> void:
	var new_pos: Vector3 = Vector3(
		float(state.get("x", 0.0)),
		float(state.get("y", 0.0)),
		float(state.get("z", 0.0))
	)
	_target_pos = new_pos
	_target_yaw = float(state.get("yaw", 0.0))
	if state.has("vx") or state.has("vy") or state.has("vz"):
		_synced_vel = Vector3(float(state.get("vx", 0.0)), float(state.get("vy", 0.0)), float(state.get("vz", 0.0)))
	if state.has("fl"):
		_state_flags = int(state["fl"])
	else:
		# Backward-compatibility mapping for legacy "anim" string payloads.
		var anim_s: String = String(state.get("anim", "idle"))
		_state_flags = NetworkManager.PlayerStateFlag.NONE
		match anim_s:
			"dead":
				_state_flags = NetworkManager.PlayerStateFlag.DEAD
			"sleep":
				_state_flags = NetworkManager.PlayerStateFlag.SLEEPING
			"swim_idle":
				_state_flags = NetworkManager.PlayerStateFlag.SWIMMING
			"swim_move":
				_state_flags = NetworkManager.PlayerStateFlag.SWIMMING
				_synced_vel = -Basis(Vector3.UP, _target_yaw).z * 2.8
			"sail":
				_state_flags = NetworkManager.PlayerStateFlag.ON_SHIP | NetworkManager.PlayerStateFlag.GROUNDED
			"run":
				_state_flags = NetworkManager.PlayerStateFlag.GROUNDED
				_synced_vel = -Basis(Vector3.UP, _target_yaw).z * 5.0
			_:
				_state_flags = NetworkManager.PlayerStateFlag.GROUNDED
				_synced_vel = Vector3.ZERO

	if (_state_flags & NetworkManager.PlayerStateFlag.ON_SHIP) != 0 and state.has("ship"):
		_on_ship_uid = String(state.get("ship", ""))
		_target_local_pos = Vector3(float(state.get("lx", 0.0)), float(state.get("ly", 0.0)), float(state.get("lz", 0.0)))
		_target_local_yaw = float(state.get("lyaw", 0.0))
		if not _has_received_state or _cur_local_pos.distance_to(_target_local_pos) > 12.0:
			_cur_local_pos = _target_local_pos
			_cur_local_yaw = _target_local_yaw
	else:
		_on_ship_uid = ""

	var is_dead_state: bool = (_state_flags & NetworkManager.PlayerStateFlag.DEAD) != 0
	visible = not is_dead_state
	collision_layer = 0 if is_dead_state else 4

	if state.has("pvp"):
		var state_pvp: bool = bool(state.get("pvp", pvp_enabled))
		if state_pvp != pvp_enabled:
			update_profile(player_name, is_host, state_pvp)

	if not _has_received_state or global_position.distance_to(_target_pos) > 40.0:
		_has_received_state = true
		global_position = _target_pos
		rotation.y = _target_yaw


func apply_public_status(status: Dictionary) -> void:
	_hp = int(status.get("hp", _hp))
	_max_hp = int(status.get("mhp", _max_hp))
	pvp_enabled = bool(status.get("pvp", pvp_enabled))
	_visual_buffs = int(status.get("bf", _visual_buffs))
	_weapon_stance = int(status.get("st", _weapon_stance))
	if status.has("pfl"):
		var pfl: int = int(status["pfl"]) & NetworkManager.PERSISTENT_POSTURE_MASK
		_state_flags = (_state_flags & ~NetworkManager.PERSISTENT_POSTURE_MASK) | pfl
		var is_dead_state: bool = (_state_flags & NetworkManager.PlayerStateFlag.DEAD) != 0
		visible = not is_dead_state
		collision_layer = 0 if is_dead_state else 4

	if status.has("eq") and status["eq"] is Array:
		var eq_arr: Array = status["eq"] as Array
		var next_eq: PackedStringArray = PackedStringArray()
		for i: int in range(3):
			next_eq.append(String(eq_arr[i]) if i < eq_arr.size() else "")
		_equipped_visuals = next_eq
		_sync_equipped_visuals()

	if _rig_adapter != null:
		_rig_adapter.set_weapon_stance(_weapon_stance as AnimationDriver.WeaponStance)
	_update_bubble_mesh((_visual_buffs & NetworkManager.VisualBuffFlag.BUBBLE_SHIELD) != 0)
	_refresh_nameplate()


func _sync_equipped_visuals() -> void:
	if _rig_adapter == null or not _rig_adapter.has_gltf_skeleton():
		return
	var w_id: StringName = StringName(_equipped_visuals[0]) if _equipped_visuals.size() > 0 else &""
	var s_id: StringName = StringName(_equipped_visuals[1]) if _equipped_visuals.size() > 1 else &""
	var h_id: StringName = StringName(_equipped_visuals[2]) if _equipped_visuals.size() > 2 else &""
	var w_data: ItemData = ItemDatabase.get_item(w_id) if w_id != &"" else null
	if w_data != null and w_data.category == ItemData.Category.BOW:
		_rig_adapter.equip_socket_path(&"Socket_Hand_R", "")
		_rig_adapter.equip_socket_path(&"Socket_Hand_L", VisualRigAdapter.resolve_gear_glb_path(w_id))
	else:
		_rig_adapter.equip_socket_path(&"Socket_Hand_R", VisualRigAdapter.resolve_gear_glb_path(w_id) if w_id != &"" else "")
		_rig_adapter.equip_socket_path(&"Socket_Hand_L", VisualRigAdapter.resolve_gear_glb_path(s_id) if s_id != &"" else "")
	_rig_adapter.equip_socket_path(&"Socket_Head", VisualRigAdapter.resolve_gear_glb_path(h_id) if h_id != &"" else "")
	var holding_torch: bool = w_id == &"torch"
	var hand_parent: Node3D = _rig_adapter.get_socket(&"Socket_Hand_R")
	if hand_parent == null:
		hand_parent = _right_arm
	if holding_torch and hand_parent != null:
		if _held_torch == null or not is_instance_valid(_held_torch):
			_held_torch = PlayerController.create_held_torch_node()
			hand_parent.add_child(_held_torch)
		_held_torch.visible = true
	elif _held_torch != null and is_instance_valid(_held_torch):
		_held_torch.visible = false


func _update_bubble_mesh(active: bool) -> void:
	if not active:
		if _bubble_mesh != null:
			_bubble_mesh.visible = false
		return
	if _bubble_mesh == null:
		_bubble_mesh = MeshInstance3D.new()
		_bubble_mesh.name = "ProtectionBubble"
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = 0.98
		sm.height = 1.95
		_bubble_mesh.mesh = sm
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.95, 0.25, 0.55, 0.26)
		mat.emission_enabled = true
		mat.emission = Color(0.95, 0.25, 0.55)
		mat.emission_energy_multiplier = 0.85
		_bubble_mesh.material_override = mat
		_bubble_mesh.position = Vector3(0.0, 1.0, 0.0)
		add_child(_bubble_mesh)
	_bubble_mesh.visible = true


func play_network_action(action_id: int) -> void:
	var clip: StringName = &""
	match action_id:
		NetworkManager.PlayerActionId.ATTACK_1:
			clip = &"Attack_1"
			_swing_anim_timer = 0.28
		NetworkManager.PlayerActionId.ATTACK_2:
			clip = &"Attack_2"
			_swing_anim_timer = 0.28
		NetworkManager.PlayerActionId.ATTACK_3:
			clip = &"Attack_3"
			_swing_anim_timer = 0.30
		NetworkManager.PlayerActionId.ATTACK_HEAVY:
			clip = &"Attack_Heavy"
			_swing_anim_timer = 0.34
		NetworkManager.PlayerActionId.BOW_SHOOT:
			clip = &"Bow_Shoot" if (_rig_adapter != null and _rig_adapter._action_clips.has(&"Bow_Shoot")) else &"Bow_Draw"
		NetworkManager.PlayerActionId.CAST_MAGIC:
			clip = &"Cast_Magic"
			_swing_anim_timer = 0.30
		NetworkManager.PlayerActionId.DODGE_ROLL:
			clip = &"Dodge_Roll"
		NetworkManager.PlayerActionId.PARRY_SUCCESS:
			clip = &"Block_Hold"
		NetworkManager.PlayerActionId.HIT_FRONT:
			clip = &"Hit_Front"
		NetworkManager.PlayerActionId.HIT_BACK:
			clip = &"Hit_Back"
		NetworkManager.PlayerActionId.HIT_STAGGER:
			clip = &"Hit_Stagger"
		NetworkManager.PlayerActionId.XP_GAIN:
			play_xp_light_effect(false)
			return
		NetworkManager.PlayerActionId.LEVEL_UP:
			play_xp_light_effect(true)
			return
	if _rig_adapter != null and clip != &"":
		_rig_adapter.play_upper_action(clip)


func play_xp_light_effect(is_level_up: bool) -> void:
	if _xp_fx.is_empty():
		_xp_fx = PlayerController.create_xp_light_fx(self)
	PlayerController.start_xp_light_fx(_xp_fx, is_level_up)


func _find_ship_by_uid(ship_uid: String) -> ShipController:
	if ship_uid.is_empty() or not is_inside_tree():
		return null
	for node: Node in get_tree().get_nodes_in_group(&"ships"):
		if node is ShipController and (node as ShipController).ship_uid == ship_uid:
			return node as ShipController
	return null


func _process(delta: float) -> void:
	PlayerController.tick_xp_light_fx(_xp_fx, delta)
	if not _has_received_state:
		return
	if (_state_flags & NetworkManager.PlayerStateFlag.DEAD) != 0:
		visible = false
		collision_layer = 0
		return
	visible = true
	collision_layer = 4
	var alpha: float = clampf(14.0 * delta, 0.0, 1.0)
	var prev_pos: Vector3 = global_position
	var on_ship: bool = (_state_flags & NetworkManager.PlayerStateFlag.ON_SHIP) != 0
	var ship: ShipController = _find_ship_by_uid(_on_ship_uid) if on_ship else null
	if ship != null:
		_cur_local_pos = _cur_local_pos.lerp(_target_local_pos, alpha)
		_cur_local_yaw = lerp_angle(_cur_local_yaw, _target_local_yaw, alpha)
		global_position = ship.to_global(_cur_local_pos)
		rotation.y = ship.rotation.y + _cur_local_yaw
	else:
		global_position = global_position.lerp(_target_pos, alpha)
		rotation.y = lerp_angle(rotation.y, _target_yaw, alpha)

	var is_sleeping: bool = (_state_flags & NetworkManager.PlayerStateFlag.SLEEPING) != 0
	var is_swim: bool = (_state_flags & NetworkManager.PlayerStateFlag.SWIMMING) != 0
	var is_crouching: bool = (_state_flags & NetworkManager.PlayerStateFlag.CROUCHING) != 0
	var is_blocking: bool = (_state_flags & NetworkManager.PlayerStateFlag.BLOCKING) != 0
	var is_bow_drawn: bool = (_state_flags & NetworkManager.PlayerStateFlag.BOW_DRAWN) != 0
	var is_sprinting: bool = (_state_flags & NetworkManager.PlayerStateFlag.SPRINTING) != 0
	var is_grounded: bool = (_state_flags & NetworkManager.PlayerStateFlag.GROUNDED) != 0 and not is_swim

	var est_vel: Vector3 = (global_position - prev_pos) / maxf(delta, 0.001)
	var drive_vel: Vector3 = _synced_vel if Vector2(_synced_vel.x, _synced_vel.z).length() > 0.25 else est_vel
	var moving: bool = not is_sleeping and Vector2(drive_vel.x, drive_vel.z).length() > 0.25
	if _rig_adapter != null and _rig_adapter.has_gltf_skeleton():
		_rig_adapter.set_sleeping_pose(is_sleeping)
		_rig_adapter.set_swimming(is_swim)
		_rig_adapter.set_bow_aiming(is_bow_drawn)
		_rig_adapter.update_locomotion(delta, drive_vel if moving else Vector3.ZERO, global_transform.basis, is_grounded, is_sprinting, is_crouching, is_swim)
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
		if _swing_anim_timer > 0.0:
			_swing_anim_timer = maxf(0.0, _swing_anim_timer - delta)
			_right_arm.rotation_degrees.x = lerpf(65.0, -55.0, _swing_anim_timer / 0.28)
		elif moving:
			_right_arm.rotation_degrees.x = sin(_walk_bob_time) * 22.0
		else:
			_right_arm.rotation_degrees.x = lerpf(_right_arm.rotation_degrees.x, 0.0, 10.0 * delta)
	if _left_shield != null:
		var target_z: float = -0.45 if is_blocking else -0.22
		_left_shield.position.z = lerpf(_left_shield.position.z, target_z, 14.0 * delta)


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

	_left_shield = Node3D.new()
	_left_shield.position = Vector3(-0.44, 1.15, -0.22)
	_visual_root.add_child(_left_shield)
	var shield_mesh: MeshInstance3D = MeshInstance3D.new()
	var sm: CylinderMesh = CylinderMesh.new()
	sm.top_radius = 0.38
	sm.bottom_radius = 0.38
	sm.height = 0.08
	sm.radial_segments = 10
	shield_mesh.mesh = sm
	shield_mesh.rotation_degrees.x = 90.0
	shield_mesh.material_override = PixelMaterialLibrary.get_material(&"wood_shield", Color(0.64, 0.44, 0.24))
	_left_shield.add_child(shield_mesh)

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
		_sync_equipped_visuals()

	_nameplate = Label3D.new()
	_nameplate.position = Vector3(0.0, 2.35, 0.0)
	_nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_nameplate.no_depth_test = true
	_nameplate.font_size = 32
	_nameplate.outline_size = 8
	_nameplate.text = player_name
	add_child(_nameplate)
