class_name ShipController
extends CharacterBody3D
## Valheim Sailing & Naval Navigation supporting all 4 vessels:
## Raft (0 cargo), Karve (4 cargo), Longship (18 cargo), Drakkar (32 cargo, Ashlands boiling-water resistant).
## Implements Wind Mechanics (3 Chevrons Full Sail with/perpendicular to wind, 1 Chevron Paddle/Tack
## within 45° headwind dead-zone, and Moder's guaranteed tailwind Forsaken Power).

var vessel_type: StringName = &"karve"
var ship_uid: String = ""
var pilot_peer_id: int = 0
var is_network_puppet: bool = false
var display_name: String = "Karve"
var max_speed: float = 11.0
var paddle_speed: float = 3.2
var turn_speed: float = 0.95
var cargo_slots: int = 4
var max_hp: float = 500.0
var hp: float = 500.0
var boiling_water_resistant: bool = false

# Throttle: -1 (Reverse Paddle), 0 (Stop), 1 (Forward Paddle), 2 (Half Sail), 3 (Full Sail)
var throttle: int = 0
var rudder_input: float = 0.0
var moder_tailwind_active: bool = false
var pilot: PlayerController = null
var cargo_items: Array[Dictionary] = []

var _sail_mesh: MeshInstance3D
var _helm_marker: Node3D
var _net_target_pos: Vector3 = Vector3.ZERO
var _net_target_yaw: float = 0.0
var _net_has_state: bool = false


func configure_vessel(v_type: StringName) -> void:
	vessel_type = v_type
	match v_type:
		&"raft":
			display_name = "Raft"
			max_speed = 5.5
			paddle_speed = 2.4
			turn_speed = 0.85
			cargo_slots = 0
			max_hp = 300.0
		&"karve":
			display_name = "Karve"
			max_speed = 11.5
			paddle_speed = 3.4
			turn_speed = 1.25
			cargo_slots = 4
			max_hp = 500.0
		&"longship":
			display_name = "Longship"
			max_speed = 16.5
			paddle_speed = 4.0
			turn_speed = 0.78
			cargo_slots = 18
			max_hp = 1000.0
		&"drakkar":
			display_name = "Drakkar"
			max_speed = 18.0
			paddle_speed = 4.6
			turn_speed = 0.68
			cargo_slots = 32
			max_hp = 2400.0
			boiling_water_resistant = true
	hp = max_hp


func _ready() -> void:
	add_to_group(&"ships")
	collision_layer = 64 | 16 # Layer 7: Ship + Interactable
	collision_mask = 1 | 64
	_build_ship_visuals()


func _physics_process(delta: float) -> void:
	if is_network_puppet:
		if _net_has_state:
			var alpha: float = clampf(10.0 * delta, 0.0, 1.0)
			global_position = global_position.lerp(_net_target_pos, alpha)
			rotation.y = lerp_angle(rotation.y, _net_target_yaw, alpha)
		if _sail_mesh != null:
			_sail_mesh.visible = throttle >= 2
			_sail_mesh.scale.y = 1.0 if throttle == 3 else 0.55
		if pilot != null and is_instance_valid(pilot):
			var p_fwd_3d: Vector3 = -global_transform.basis.z
			var p_fwd_2d: Vector2 = Vector2(p_fwd_3d.x, p_fwd_3d.z).normalized()
			var p_wind: Vector2 = p_fwd_2d if moder_tailwind_active else WorldClock.wind_direction.normalized()
			var p_ang: float = rad_to_deg(p_fwd_2d.angle_to(p_wind))
			EventBus.sailing_state_changed.emit(true, display_name, throttle, p_ang, Vector2(velocity.x, velocity.z).length())
		return

	var t_sec: float = Time.get_ticks_msec() * 0.001
	var wave_y: float = OceanPlane.sample_wave_height(global_position.x, global_position.z, t_sec)
	global_position.y = lerpf(global_position.y, wave_y + 0.15, 5.0 * delta)

	# Rudder turning
	if not is_zero_approx(rudder_input):
		rotation.y += rudder_input * turn_speed * delta

	var forward_3d: Vector3 = -global_transform.basis.z
	var forward_2d: Vector2 = Vector2(forward_3d.x, forward_3d.z).normalized()
	var wind_dir: Vector2 = forward_2d if moder_tailwind_active else WorldClock.wind_direction.normalized()

	var speed_target: float = compute_wind_speed(forward_2d, wind_dir, throttle, max_speed, paddle_speed, WorldClock.wind_strength)
	var target_vel: Vector3 = forward_3d * speed_target
	velocity.x = lerpf(velocity.x, target_vel.x, 2.2 * delta)
	velocity.z = lerpf(velocity.z, target_vel.z, 2.2 * delta)
	velocity.y = 0.0
	move_and_slide()

	if _sail_mesh != null:
		_sail_mesh.visible = throttle >= 2
		_sail_mesh.scale.y = 1.0 if throttle == 3 else 0.55

	if pilot != null and is_instance_valid(pilot):
		var rel_angle_deg: float = rad_to_deg(forward_2d.angle_to(wind_dir))
		EventBus.sailing_state_changed.emit(true, display_name, throttle, rel_angle_deg, Vector2(velocity.x, velocity.z).length())


static func compute_wind_speed(
	ship_forward: Vector2,
	wind_dir: Vector2,
	p_throttle: int,
	p_max_speed: float,
	p_paddle_speed: float,
	p_wind_strength: float
) -> float:
	if p_throttle == 0:
		return 0.0
	if p_throttle == -1:
		return -p_paddle_speed * 0.65
	if p_throttle == 1:
		return p_paddle_speed

	# Check headwind dead-zone (within 45 degrees of sailing directly INTO the wind)
	# wind_dir points in the direction wind is blowing; headwind means ship_forward == -wind_dir (dot < -cos(45°))
	var dot_val: float = ship_forward.normalized().dot(wind_dir.normalized())
	var deadzone_cos: float = -cos(deg_to_rad(45.0)) # ~ -0.7071
	if dot_val <= deadzone_cos:
		return p_paddle_speed * 0.35 # Stalled sail in headwind -> must tack or paddle!

	# Sail efficiency scales from perpendicular (0.78) to pure tailwind (1.0)
	var sail_efficiency: float = clampf(remap(dot_val, deadzone_cos, 1.0, 0.55, 1.0), 0.55, 1.0)
	var throttle_factor: float = 0.6 if p_throttle == 2 else 1.0
	var wind_factor: float = lerpf(0.65, 1.15, clampf(p_wind_strength, 0.0, 1.0))
	return p_max_speed * sail_efficiency * throttle_factor * wind_factor


func serialize_network_state() -> Dictionary:
	return {
		"uid": ship_uid,
		"vtype": String(vessel_type),
		"x": snappedf(global_position.x, 0.02),
		"y": snappedf(global_position.y, 0.02),
		"z": snappedf(global_position.z, 0.02),
		"yaw": snappedf(rotation.y, 0.02),
		"thr": throttle,
		"pilot": pilot_peer_id,
		"hp": snappedf(hp, 1.0),
	}


func apply_network_state(d: Dictionary) -> void:
	_net_target_pos = Vector3(float(d.get("x", 0.0)), float(d.get("y", 0.0)), float(d.get("z", 0.0)))
	_net_target_yaw = float(d.get("yaw", 0.0))
	throttle = int(d.get("thr", throttle))
	pilot_peer_id = int(d.get("pilot", pilot_peer_id))
	hp = float(d.get("hp", hp))
	if not _net_has_state or global_position.distance_to(_net_target_pos) > 25.0:
		_net_has_state = true
		global_position = _net_target_pos
		rotation.y = _net_target_yaw


func adjust_throttle(step: int) -> void:
	throttle = clampi(throttle + step, -1, 3)
	if is_network_puppet and not ship_uid.is_empty():
		NetworkManager.request_ship_control(ship_uid, {"act": "throttle", "step": step}, true)


func set_rudder_input(steer: float, moder_active: bool) -> void:
	rudder_input = clampf(steer, -1.0, 1.0)
	moder_tailwind_active = moder_active
	if is_network_puppet and not ship_uid.is_empty():
		NetworkManager.request_ship_control(ship_uid, {"act": "rudder", "steer": rudder_input, "moder": moder_active}, false)


func release_helm() -> void:
	pilot = null
	pilot_peer_id = 0
	rudder_input = 0.0
	if is_network_puppet and not ship_uid.is_empty():
		NetworkManager.request_ship_control(ship_uid, {"act": "release"}, true)


func get_helm_world_position() -> Vector3:
	if _helm_marker != null:
		return _helm_marker.global_position
	return global_position + Vector3(0.0, 1.2, 1.5)


func get_interact_prompt() -> String:
	var sname: String = LocaleManager.tr_key_or("PIECE_SHIP_" + String(vessel_type).to_upper(), display_name)
	return tr("INTERACT_SHIP_HELM_FMT") % [sname, cargo_slots]


func interact(player: Node) -> void:
	if player is PlayerController:
		pilot = player as PlayerController
		pilot_peer_id = NetworkManager.local_peer_id
		pilot.mount_ship(self)
		if is_network_puppet and not ship_uid.is_empty():
			NetworkManager.request_ship_control(ship_uid, {"act": "mount"}, true)


func _build_ship_visuals() -> void:
	var hull_len: float = 3.8
	var hull_w: float = 2.4
	var hull_col: Color = Color(0.56, 0.38, 0.22)
	match vessel_type:
		&"karve":
			hull_len = 6.2; hull_w = 2.8; hull_col = Color(0.62, 0.42, 0.22)
		&"longship":
			hull_len = 10.5; hull_w = 3.6; hull_col = Color(0.48, 0.28, 0.16)
		&"drakkar":
			hull_len = 13.5; hull_w = 4.4; hull_col = Color(0.28, 0.20, 0.20)

	var col: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = Vector3(hull_w, 1.0, hull_len)
	col.shape = bs
	col.position.y = 0.4
	add_child(col)

	var hull_glb_path: String = "res://assets/models/world/ships/ship_%s.glb" % String(vessel_type)
	var loaded_hull: bool = false
	if ResourceLoader.exists(hull_glb_path):
		var ps: PackedScene = load(hull_glb_path) as PackedScene
		if ps != null:
			var hull_inst: Node3D = ps.instantiate() as Node3D
			if hull_inst != null:
				VisualRigAdapter.apply_nearest_filter(hull_inst)
				add_child(hull_inst)
				loaded_hull = true

	if not loaded_hull:
		var hull: MeshInstance3D = MeshInstance3D.new()
		var hm: BoxMesh = BoxMesh.new()
		hm.size = Vector3(hull_w, 0.8, hull_len)
		hull.mesh = hm
		hull.position.y = 0.35
		hull.material_override = PixelMaterialLibrary.get_material(&"ship_hull", hull_col)
		add_child(hull)

	var mast: MeshInstance3D = MeshInstance3D.new()
	var mm: CylinderMesh = CylinderMesh.new()
	mm.top_radius = 0.10
	mm.bottom_radius = 0.14
	mm.height = 5.4
	mast.mesh = mm
	mast.position = Vector3(0.0, 3.0, -0.4)
	mast.material_override = PixelMaterialLibrary.get_material(&"bark", Color(0.42, 0.26, 0.14))
	add_child(mast)

	_sail_mesh = MeshInstance3D.new()
	var sm: BoxMesh = BoxMesh.new()
	sm.size = Vector3(hull_w * 1.15, 3.2, 0.12)
	_sail_mesh.mesh = sm
	_sail_mesh.position = Vector3(0.0, 3.4, -0.6)
	_sail_mesh.material_override = PixelMaterialLibrary.get_material(&"sail", Color(0.86, 0.24, 0.20))
	_sail_mesh.visible = false
	add_child(_sail_mesh)

	_helm_marker = Node3D.new()
	_helm_marker.position = Vector3(0.0, 0.95, hull_len * 0.34)
	add_child(_helm_marker)
