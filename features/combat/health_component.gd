class_name HealthComponent
extends Node
## Reusable combat health, armor, damage-type weakness/resistance, stagger (2x crit for 1.5s),
## and i-frame gate following godot-master's combat-system contract.

signal health_changed(current_hp: float, max_hp: float)
signal damaged(final_damage: float, data: DamageData, modifier_tag: StringName)
signal staggered(duration: float)
signal died(killer_data: DamageData)

@export var max_hp: float = 100.0
@export var armor: float = 0.0
@export var stagger_threshold: float = 50.0
@export var invuln_duration: float = 0.12
@export var weak_types: int = 0
@export var resist_types: int = 0
@export var immune_types: int = 0

var hp: float = 100.0
var stagger_meter: float = 0.0
var staggered_remaining: float = 0.0
var invuln_remaining: float = 0.0
var is_dead: bool = false
var blood_shield_hp: float = 0.0 # Staff of Protection Blood Magic bubble


func _ready() -> void:
	hp = max_hp


func _physics_process(delta: float) -> void:
	if invuln_remaining > 0.0:
		invuln_remaining = maxf(0.0, invuln_remaining - delta)
	if staggered_remaining > 0.0:
		staggered_remaining = maxf(0.0, staggered_remaining - delta)
		if staggered_remaining <= 0.0:
			stagger_meter = 0.0
	elif stagger_meter > 0.0:
		stagger_meter = maxf(0.0, stagger_meter - stagger_threshold * 0.25 * delta)


func set_max_hp(new_max: float, preserve_ratio: bool = false) -> void:
	var old_max: float = maxf(1.0, max_hp)
	max_hp = maxf(1.0, new_max)
	if preserve_ratio:
		hp = clampf((hp / old_max) * max_hp, 0.0, max_hp)
	else:
		hp = minf(hp, max_hp)
	health_changed.emit(hp, max_hp)


func heal(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	var prev: float = hp
	hp = minf(max_hp, hp + amount)
	if not is_equal_approx(prev, hp):
		health_changed.emit(hp, max_hp)


func apply_stagger(duration: float = 1.5) -> void:
	staggered_remaining = maxf(staggered_remaining, duration)
	stagger_meter = stagger_threshold
	staggered.emit(staggered_remaining)


func is_staggered() -> bool:
	return staggered_remaining > 0.0


func grant_iframes(duration: float) -> void:
	invuln_remaining = maxf(invuln_remaining, duration)


func take_damage(data: DamageData, extra_resist_types: int = 0) -> float:
	if is_dead or data == null or data.amount <= 0.0:
		return 0.0
	if invuln_remaining > 0.0:
		return 0.0

	if (data.damage_type & immune_types) != 0:
		damaged.emit(0.0, data, &"immune")
		return 0.0

	var mult: float = 1.0
	var tag: StringName = &"normal"
	var combined_resist: int = resist_types | extra_resist_types

	if (data.damage_type & weak_types) != 0:
		mult = 1.5
		tag = &"weak"
	elif (data.damage_type & combined_resist) != 0:
		mult = 0.5
		tag = &"resist"

	if is_staggered() or data.is_crit:
		mult *= 2.0
		tag = &"crit"

	var raw: float = data.amount * mult
	# Valheim-style armor formula: when armor < raw/2 -> raw - armor, else raw^2 / (4 * armor)
	var after_armor: float = raw
	if armor > 0.0:
		if armor < raw * 0.5:
			after_armor = raw - armor
		else:
			after_armor = (raw * raw) / (4.0 * armor)
	after_armor = maxf(1.0, after_armor)

	# Blood Magic protective bubble absorbs damage first
	if blood_shield_hp > 0.0:
		var absorbed: float = minf(blood_shield_hp, after_armor)
		blood_shield_hp -= absorbed
		after_armor -= absorbed
		if after_armor <= 0.01:
			damaged.emit(0.0, data, &"shield")
			return 0.0

	hp = maxf(0.0, hp - after_armor)
	invuln_remaining = invuln_duration

	if not is_staggered() and stagger_threshold > 0.0:
		stagger_meter += data.stagger_damage * (1.2 if tag == &"weak" else 1.0)
		if stagger_meter >= stagger_threshold:
			apply_stagger(1.5)

	health_changed.emit(hp, max_hp)
	damaged.emit(after_armor, data, tag)

	if hp <= 0.0:
		is_dead = true
		died.emit(data)
	return after_armor


func revive(restore_hp: float = -1.0) -> void:
	is_dead = false
	stagger_meter = 0.0
	staggered_remaining = 0.0
	invuln_remaining = 1.5
	hp = max_hp if restore_hp < 0.0 else clampf(restore_hp, 1.0, max_hp)
	health_changed.emit(hp, max_hp)
