class_name AnimationDriver
extends Node
## Drives layered AnimationTree locomotion (BlendSpace2D or BlendSpace1D fallback),
## ground-speed-matched PaceScale, WeaponStance enum, and brief HitstopScale on crits/parries.

enum WeaponStance {
	UNARMED,
	ONE_HAND_SHIELD,
	TWO_HAND_HEAVY,
	SPEAR,
	BOW,
	CROSSBOW,
	STAFF,
	TOOL_HAMMER,
	TORCH,
}

@export var anim_tree: AnimationTree = null
@export var ref_walk_speed: float = 2.6
@export var ref_run_speed: float = 5.4
@export var ref_sprint_speed: float = 9.0
@export var hitstop_scale: float = 0.08

var uses_2d_blend: bool = false
var has_swim_blend: bool = false
var has_bow_aim: bool = false
var current_stance: WeaponStance = WeaponStance.UNARMED
var _blend_2d: Vector2 = Vector2.ZERO
var _blend_1d: float = 0.0
var _swim_blend: float = 0.0
var _is_swimming: bool = false
var _bow_aim_target: float = 0.0
var _bow_aim_amount: float = 0.0
var _hitstop_timer: float = 0.0


func bind(p_tree: AnimationTree, p_uses_2d: bool, p_has_swim: bool = false, p_has_bow_aim: bool = false) -> void:
	anim_tree = p_tree
	uses_2d_blend = p_uses_2d
	has_swim_blend = p_has_swim
	has_bow_aim = p_has_bow_aim
	_is_swimming = false
	_swim_blend = 0.0
	_bow_aim_target = 0.0
	_bow_aim_amount = 0.0


func set_weapon_stance(stance: WeaponStance) -> void:
	current_stance = stance


func set_bow_aiming(active: bool) -> void:
	_bow_aim_target = 1.0 if active else 0.0
	if not active and anim_tree != null and anim_tree.active and has_bow_aim:
		_bow_aim_amount = 0.0
		anim_tree.set("parameters/BowAimBlend/blend_amount", 0.0)


func trigger_hitstop(duration_sec: float = 0.055) -> void:
	_hitstop_timer = maxf(_hitstop_timer, duration_sec)
	if anim_tree != null and anim_tree.active:
		anim_tree.set("parameters/HitstopScale/scale", hitstop_scale)


func update_locomotion(delta: float, world_vel: Vector3, basis: Basis, is_grounded: bool, is_sprinting: bool, is_sneaking: bool = false, is_swimming: bool = false) -> void:
	if anim_tree == null or not anim_tree.active:
		return

	if _hitstop_timer > 0.0:
		_hitstop_timer -= delta
		if _hitstop_timer <= 0.0:
			anim_tree.set("parameters/HitstopScale/scale", 1.0)

	var horiz: Vector3 = Vector3(world_vel.x, 0.0, world_vel.z)
	var speed: float = horiz.length()
	var k: float = clampf(delta * 12.0, 0.0, 1.0)

	if has_swim_blend:
		if is_swimming != _is_swimming:
			_is_swimming = is_swimming
			anim_tree.set("parameters/LocoMode/transition_request", "Swim" if is_swimming else "Ground")
		var swim_target: float = clampf(speed / 3.2, 0.0, 1.0) if is_swimming else 0.0
		_swim_blend = lerpf(_swim_blend, swim_target, k)
		anim_tree.set("parameters/SwimBlend/blend_position", _swim_blend)

	if has_bow_aim:
		var aim_target: float = 0.0 if is_swimming else _bow_aim_target
		_bow_aim_amount = lerpf(_bow_aim_amount, aim_target, clampf(delta * 14.0, 0.0, 1.0))
		anim_tree.set("parameters/BowAimBlend/blend_amount", _bow_aim_amount)

	if uses_2d_blend:
		var local_v: Vector3 = basis.inverse() * horiz
		var norm_ref: float = ref_sprint_speed if is_sprinting else (ref_walk_speed if is_sneaking else ref_run_speed)
		var target_2d: Vector2 = Vector2(local_v.x, -local_v.z) / maxf(norm_ref, 0.1)
		if is_sneaking:
			target_2d *= 0.45
		target_2d = target_2d.limit_length(1.0)
		_blend_2d = _blend_2d.lerp(target_2d, k)
		anim_tree.set("parameters/Locomotion/blend_position", _blend_2d)
	else:
		var target_1d: float = 0.0
		if speed > 0.25:
			target_1d = 0.28 if is_sneaking else clampf(0.32 + (speed / maxf(ref_sprint_speed, 0.1)) * 0.68, 0.35, 1.0)
		_blend_1d = lerpf(_blend_1d, target_1d, k)
		anim_tree.set("parameters/Locomotion/blend_position", _blend_1d)

	var pace_ratio: float = 1.0
	if is_swimming:
		pace_ratio = clampf(0.85 + speed / 8.0, 0.85, 1.25)
	elif is_grounded and speed > 0.25:
		var base_ref: float = ref_walk_speed if speed < 3.6 else (ref_sprint_speed if is_sprinting else ref_run_speed)
		pace_ratio = clampf(speed / maxf(base_ref, 0.1), 0.65, 1.35)
	anim_tree.set("parameters/PaceScale/scale", pace_ratio)


static func stance_for_item(item: ItemData) -> WeaponStance:
	if item == null:
		return WeaponStance.UNARMED
	if item.is_hammer:
		return WeaponStance.TOOL_HAMMER
	if item.id == &"torch":
		return WeaponStance.TORCH
	match item.category:
		ItemData.Category.BOW:
			return WeaponStance.BOW
		ItemData.Category.CROSSBOW:
			return WeaponStance.CROSSBOW
		ItemData.Category.STAFF_ELEMENTAL, ItemData.Category.STAFF_BLOOD:
			return WeaponStance.STAFF
		ItemData.Category.WEAPON_2H:
			return WeaponStance.TWO_HAND_HEAVY
		_:
			if item.skill_id == &"spears":
				return WeaponStance.SPEAR
			return WeaponStance.ONE_HAND_SHIELD
