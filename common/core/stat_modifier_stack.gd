class_name StatModifierStack
extends RefCounted
## Immutable-base stat evaluator using stacked `StatModifier` decorators.
## Base stats are never mutated when equipping food, status effects, or Forsaken powers;
## removing or expiring a buff cleanly drops its `source_id` entries.

var _bases: Dictionary = {} # StringName -> float
var _modifiers: Array[StatModifier] = []


func set_base(stat_id: StringName, value: float) -> void:
	_bases[stat_id] = value


func get_base(stat_id: StringName, default_val: float = 0.0) -> float:
	return float(_bases.get(stat_id, default_val))


func add_modifier(mod: StatModifier) -> void:
	if mod != null and mod.stat_id != &"":
		_modifiers.append(mod)


func remove_by_source(source_id: StringName) -> void:
	for i: int in range(_modifiers.size() - 1, -1, -1):
		if _modifiers[i].source_id == source_id:
			_modifiers.remove_at(i)


func clear_modifiers() -> void:
	_modifiers.clear()


func get_modifier_count() -> int:
	return _modifiers.size()


func compute(stat_id: StringName, default_base: float = 0.0, min_result: float = -INF) -> float:
	var base: float = get_base(stat_id, default_base)
	var flat: float = 0.0
	var pct: float = 0.0
	var mult: float = 1.0
	for mod: StatModifier in _modifiers:
		if mod.stat_id != stat_id:
			continue
		flat += mod.flat_add
		pct += mod.percent_add
		mult *= mod.multiplier
	var result: float = (base + flat) * (1.0 + pct) * mult
	if min_result > -INF:
		return maxf(min_result, result)
	return result
