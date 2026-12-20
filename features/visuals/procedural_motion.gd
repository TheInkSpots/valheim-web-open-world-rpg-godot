class_name ProceduralMotion
extends Node
## Lightweight post-AnimationTree procedural layer for grounded Nordic motion:
## - Momentum lean & banking on Spine (accel pitch + turn roll)
## - Clamped Head look-at tracking toward aim/target
## - Dual-raycast foot-to-terrain hip offset (near camera only)
## - Damped secondary spring sway on Cape / Tail bones driven by velocity + WorldClock wind
## - Strict LOD cutoff (>28m skips raycasts & secondary springs for WebGL 2.0 budget).

@export var lean_strength_rad: float = 0.14
@export var lod_distance: float = 28.0
@export var foot_ik_distance: float = 22.0
@export var enable_foot_grounding: bool = true

var skeleton: Skeleton3D = null
var owner_spatial: Node3D = null
var look_target_world: Vector3 = Vector3.ZERO
var has_look_target: bool = false
var current_world_vel: Vector3 = Vector3.ZERO
var fatigue_ratio: float = 0.0 # 0.0 fresh -> 1.0 exhausted

var _spine_idx: int = -1
var _head_idx: int = -1
var _hips_idx: int = -1
var _cape_idx: int = -1
var _tail_idx: int = -1
var _prev_vel: Vector3 = Vector3.ZERO
var _spring_rot: Vector2 = Vector2.ZERO
var _spring_vel: Vector2 = Vector2.ZERO
var _hip_offset_y: float = 0.0
var _lean_q: Quaternion = Quaternion.IDENTITY


func bind(p_skel: Skeleton3D, p_owner: Node3D) -> void:
	skeleton = p_skel
	owner_spatial = p_owner
	if skeleton == null:
		return
	_spine_idx = skeleton.find_bone("Spine")
	_head_idx = skeleton.find_bone("Head")
	_hips_idx = skeleton.find_bone("Hips")
	if _hips_idx < 0:
		_hips_idx = skeleton.find_bone("Pelvis")
	_cape_idx = skeleton.find_bone("Cape")
	_tail_idx = skeleton.find_bone("Tail")


func set_look_target(world_pos: Vector3, active: bool = true) -> void:
	look_target_world = world_pos
	has_look_target = active


func _process(delta: float) -> void:
	if skeleton == null or not is_instance_valid(skeleton) or owner_spatial == null or not is_instance_valid(owner_spatial):
		return
	var dt: float = clampf(delta, 0.001, 0.05)

	var vp: Viewport = get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam != null and cam.global_position.distance_to(owner_spatial.global_position) > lod_distance:
		return

	_apply_momentum_lean(dt)
	_apply_look_at(dt)
	_apply_secondary_spring(dt)
	if enable_foot_grounding and (cam == null or cam.global_position.distance_to(owner_spatial.global_position) <= foot_ik_distance):
		_apply_foot_grounding(dt)
	_prev_vel = current_world_vel


func _apply_momentum_lean(dt: float) -> void:
	if _spine_idx < 0:
		return
	var horiz: Vector3 = Vector3(current_world_vel.x, 0.0, current_world_vel.z)
	var prev_h: Vector3 = Vector3(_prev_vel.x, 0.0, _prev_vel.z)
	var accel: Vector3 = (horiz - prev_h) / dt
	var local_acc: Vector3 = owner_spatial.global_transform.basis.inverse() * accel
	var fatigue_pitch: float = -0.10 * clampf(fatigue_ratio, 0.0, 1.0)
	var pitch: float = clampf(-local_acc.z * 0.006 + fatigue_pitch, -lean_strength_rad, lean_strength_rad)
	var roll: float = clampf(-local_acc.x * 0.006, -lean_strength_rad, lean_strength_rad)
	var target_q: Quaternion = Quaternion.from_euler(Vector3(pitch, 0.0, roll))
	_lean_q = _lean_q.slerp(target_q, clampf(dt * 8.0, 0.0, 1.0))
	var cur_q: Quaternion = skeleton.get_bone_pose_rotation(_spine_idx)
	skeleton.set_bone_pose_rotation(_spine_idx, cur_q * _lean_q)


func _apply_look_at(dt: float) -> void:
	if _head_idx < 0 or not has_look_target:
		return
	var local_dir: Vector3 = owner_spatial.global_transform.basis.inverse() * (look_target_world - owner_spatial.global_position)
	if local_dir.length_squared() < 0.01:
		return
	var yaw: float = clampf(atan2(-local_dir.x, -local_dir.z), deg_to_rad(-55.0), deg_to_rad(55.0))
	var flat_d: float = maxf(0.1, Vector2(local_dir.x, local_dir.z).length())
	var pitch: float = clampf(atan2(local_dir.y - 1.5, flat_d), deg_to_rad(-35.0), deg_to_rad(35.0))
	var target_q: Quaternion = Quaternion.from_euler(Vector3(pitch * 0.55, yaw * 0.55, 0.0))
	var cur_q: Quaternion = skeleton.get_bone_pose_rotation(_head_idx)
	skeleton.set_bone_pose_rotation(_head_idx, cur_q.slerp(cur_q * target_q, clampf(dt * 7.0, 0.0, 1.0)))


func _apply_secondary_spring(dt: float) -> void:
	var target_idx: int = _cape_idx if _cape_idx >= 0 else _tail_idx
	if target_idx < 0:
		return
	var wind_push: Vector2 = Vector2.ZERO
	if WorldClock != null:
		wind_push = WorldClock.wind_direction * (WorldClock.wind_strength * 0.32)
	var local_v: Vector3 = owner_spatial.global_transform.basis.inverse() * current_world_vel
	var target_pitch: float = clampf(local_v.z * -0.055 + wind_push.y * 0.45, -0.55, 0.45)
	var target_roll: float = clampf(local_v.x * 0.035 + wind_push.x * 0.28, -0.35, 0.35)
	var target: Vector2 = Vector2(target_pitch, target_roll)
	var stiffness: float = 42.0
	var damping: float = 7.5
	_spring_vel += ((target - _spring_rot) * stiffness - _spring_vel * damping) * dt
	_spring_rot += _spring_vel * dt
	var sq: Quaternion = Quaternion.from_euler(Vector3(_spring_rot.x, 0.0, _spring_rot.y))
	var cur_q: Quaternion = skeleton.get_bone_pose_rotation(target_idx)
	skeleton.set_bone_pose_rotation(target_idx, cur_q * sq)


func _apply_foot_grounding(dt: float) -> void:
	if _hips_idx < 0 or owner_spatial.get_world_3d() == null:
		return
	var space: PhysicsDirectSpaceState3D = owner_spatial.get_world_3d().direct_space_state
	var base: Vector3 = owner_spatial.global_position
	var side: Vector3 = owner_spatial.global_transform.basis.x * 0.16
	var ql: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(base - side + Vector3(0.0, 0.6, 0.0), base - side - Vector3(0.0, 0.6, 0.0), 1 | 2)
	var qr: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(base + side + Vector3(0.0, 0.6, 0.0), base + side - Vector3(0.0, 0.6, 0.0), 1 | 2)
	var hl: Dictionary = space.intersect_ray(ql)
	var hr: Dictionary = space.intersect_ray(qr)
	var target_off: float = 0.0
	if not hl.is_empty() and not hr.is_empty():
		var diff: float = absf((hl["position"] as Vector3).y - (hr["position"] as Vector3).y)
		if diff > 0.03 and diff < 0.45:
			target_off = -diff * 0.45
	_hip_offset_y = lerpf(_hip_offset_y, target_off, clampf(dt * 10.0, 0.0, 1.0))
	if absf(_hip_offset_y) > 0.004:
		var hp: Vector3 = skeleton.get_bone_pose_position(_hips_idx)
		skeleton.set_bone_pose_position(_hips_idx, Vector3(hp.x, hp.y + _hip_offset_y, hp.z))
