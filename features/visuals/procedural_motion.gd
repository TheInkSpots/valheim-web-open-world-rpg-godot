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
var is_swimming: bool = false

var _spine_idx: int = -1
var _head_idx: int = -1
var _hips_idx: int = -1
var _cape_idx: int = -1
var _tail_idx: int = -1
var _cape_rest_q: Quaternion = Quaternion.IDENTITY
var _prev_vel: Vector3 = Vector3.ZERO
var _spring_rot: Vector2 = Vector2.ZERO
var _spring_vel: Vector2 = Vector2.ZERO
var _hip_offset_y: float = 0.0
var _lean_q: Quaternion = Quaternion.IDENTITY
var _applied_spine_q: Quaternion = Quaternion.IDENTITY
var _last_written_spine_q: Quaternion = Quaternion.IDENTITY
var _has_written_spine: bool = false
var _applied_head_q: Quaternion = Quaternion.IDENTITY
var _last_written_head_q: Quaternion = Quaternion.IDENTITY
var _has_written_head: bool = false
var _applied_hip_off_y: float = 0.0
var _last_written_hip_pos: Vector3 = Vector3.ZERO
var _has_written_hip: bool = false


func bind(p_skel: Skeleton3D, p_owner: Node3D) -> void:
	skeleton = p_skel
	owner_spatial = p_owner
	_has_written_spine = false
	_has_written_head = false
	_has_written_hip = false
	_spring_rot = Vector2.ZERO
	_spring_vel = Vector2.ZERO
	_lean_q = Quaternion.IDENTITY
	_applied_spine_q = Quaternion.IDENTITY
	_applied_head_q = Quaternion.IDENTITY
	_applied_hip_off_y = 0.0
	_hip_offset_y = 0.0
	if skeleton == null:
		return
	var spine_n: String = VisualRigAdapter.find_bone_any(skeleton, PackedStringArray(["Spine", "spine"]))
	var head_n: String = VisualRigAdapter.find_bone_any(skeleton, PackedStringArray(["Head", "head"]))
	var hips_n: String = VisualRigAdapter.find_bone_any(skeleton, PackedStringArray(["Hips", "hips", "Pelvis", "pelvis"]))
	var cape_n: String = VisualRigAdapter.find_bone_any(skeleton, PackedStringArray(["Cape", "cape"]))
	var tail_n: String = VisualRigAdapter.find_bone_any(skeleton, PackedStringArray(["Tail", "tail"]))
	_spine_idx = skeleton.find_bone(spine_n) if not spine_n.is_empty() else -1
	_head_idx = skeleton.find_bone(head_n) if not head_n.is_empty() else -1
	_hips_idx = skeleton.find_bone(hips_n) if not hips_n.is_empty() else -1
	_cape_idx = skeleton.find_bone(cape_n) if not cape_n.is_empty() else -1
	_tail_idx = skeleton.find_bone(tail_n) if not tail_n.is_empty() else -1
	var sec_idx: int = _cape_idx if _cape_idx >= 0 else _tail_idx
	if sec_idx >= 0:
		_cape_rest_q = skeleton.get_bone_rest(sec_idx).basis.get_rotation_quaternion()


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
	if enable_foot_grounding and not is_swimming and (cam == null or cam.global_position.distance_to(owner_spatial.global_position) <= foot_ik_distance):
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
	var base_q: Quaternion = cur_q * _applied_spine_q.inverse() if (_has_written_spine and cur_q.is_equal_approx(_last_written_spine_q)) else cur_q
	var out_q: Quaternion = (base_q * _lean_q).normalized()
	skeleton.set_bone_pose_rotation(_spine_idx, out_q)
	_applied_spine_q = _lean_q
	_last_written_spine_q = out_q
	_has_written_spine = true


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
	var next_q: Quaternion = _applied_head_q.slerp(target_q, clampf(dt * 7.0, 0.0, 1.0))
	var cur_q: Quaternion = skeleton.get_bone_pose_rotation(_head_idx)
	var base_q: Quaternion = cur_q * _applied_head_q.inverse() if (_has_written_head and cur_q.is_equal_approx(_last_written_head_q)) else cur_q
	var out_q: Quaternion = (base_q * next_q).normalized()
	skeleton.set_bone_pose_rotation(_head_idx, out_q)
	_applied_head_q = next_q
	_last_written_head_q = out_q
	_has_written_head = true


func _apply_secondary_spring(dt: float) -> void:
	var is_cape: bool = _cape_idx >= 0
	var target_idx: int = _cape_idx if is_cape else _tail_idx
	if target_idx < 0:
		return
	var local_v: Vector3 = owner_spatial.global_transform.basis.inverse() * current_world_vel
	var target_pitch: float = 0.0
	var target_roll: float = 0.0
	if is_cape:
		var fwd_speed: float = maxf(0.0, -local_v.z)
		var breeze: float = (WorldClock.wind_strength * 0.04 if WorldClock != null else 0.0) + sin(float(Time.get_ticks_msec()) * 0.004) * 0.015 * clampf(fwd_speed / 5.0 + 0.2, 0.2, 1.0)
		target_pitch = clampf(-(fwd_speed * 0.028 + breeze), -0.26, 0.0)
		target_roll = clampf(local_v.x * 0.014, -0.10, 0.10)
	else:
		var wind_push: Vector2 = WorldClock.wind_direction * (WorldClock.wind_strength * 0.12) if WorldClock != null else Vector2.ZERO
		target_pitch = clampf(local_v.z * -0.03 + wind_push.y * 0.25, -0.22, 0.22)
		target_roll = clampf(local_v.x * 0.02 + wind_push.x * 0.18, -0.18, 0.18)
	var target: Vector2 = Vector2(target_pitch, target_roll)
	var stiffness: float = 38.0
	var damping: float = 10.5
	_spring_vel += ((target - _spring_rot) * stiffness - _spring_vel * damping) * dt
	_spring_rot += _spring_vel * dt
	if is_cape:
		_spring_rot.x = clampf(_spring_rot.x, -0.30, 0.02)
	else:
		_spring_rot.x = clampf(_spring_rot.x, -0.28, 0.28)
	_spring_rot.y = clampf(_spring_rot.y, -0.14, 0.14)
	var sq: Quaternion = Quaternion.from_euler(Vector3(_spring_rot.x, 0.0, _spring_rot.y))
	skeleton.set_bone_pose_rotation(target_idx, (_cape_rest_q * sq).normalized())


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
		var base_y: float = hp.y - _applied_hip_off_y if (_has_written_hip and hp.is_equal_approx(_last_written_hip_pos)) else hp.y
		var out_p: Vector3 = Vector3(hp.x, base_y + _hip_offset_y, hp.z)
		skeleton.set_bone_pose_position(_hips_idx, out_p)
		_applied_hip_off_y = _hip_offset_y
		_last_written_hip_pos = out_p
		_has_written_hip = true
	else:
		_applied_hip_off_y = 0.0
		_has_written_hip = false
