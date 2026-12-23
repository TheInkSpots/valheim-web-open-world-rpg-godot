class_name DamageData
extends RefCounted
## Typed damage payload matching Valheim's physical & elemental damage types.
## Never uses raw strings for damage types (godot-master combat-system contract).

enum DamageType {
	BLUNT = 1,
	SLASH = 2,
	PIERCE = 4,
	FIRE = 8,
	FROST = 16,
	LIGHTNING = 32,
	POISON = 64,
	SPIRIT = 128,
}

var amount: float = 0.0
var damage_type: int = DamageType.BLUNT
var stagger_damage: float = 0.0
var knockback_force: float = 0.0
var knockback_direction: Vector3 = Vector3.ZERO
var is_crit: bool = false
var is_backstab: bool = false
var is_chop: bool = false
var is_pickaxe: bool = false
var tool_tier: int = 0
var attacker_peer_id: int = 1
var is_from_player: bool = false
var is_ranged: bool = false
var source_name: StringName = &""


static func create(
	p_amount: float,
	p_type: int,
	p_stagger: float = 0.0,
	p_knockback: float = 2.0,
	p_dir: Vector3 = Vector3.ZERO,
	p_from_player: bool = false
) -> DamageData:
	var d: DamageData = DamageData.new()
	d.amount = p_amount
	d.damage_type = p_type
	d.stagger_damage = p_stagger if p_stagger > 0.0 else p_amount
	d.knockback_force = p_knockback
	d.knockback_direction = p_dir.normalized() if p_dir.length_squared() > 0.0001 else Vector3.ZERO
	d.is_from_player = p_from_player
	return d
