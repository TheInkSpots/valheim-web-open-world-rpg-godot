class_name StatModifier
extends Resource
## Single Decorator entry in a `StatModifierStack` (Decorator / Stat Modifier Stack pattern).
## Evaluation order for a stat is: (base + sum(flat_add)) * (1.0 + sum(percent_add)) * prod(multiplier).

@export var stat_id: StringName = &""
@export var source_id: StringName = &""
@export var flat_add: float = 0.0
@export var percent_add: float = 0.0
@export var multiplier: float = 1.0


static func create(p_stat: StringName, p_source: StringName, p_flat: float = 0.0, p_pct: float = 0.0, p_mult: float = 1.0) -> StatModifier:
	var m: StatModifier = StatModifier.new()
	m.stat_id = p_stat
	m.source_id = p_source
	m.flat_add = p_flat
	m.percent_add = p_pct
	m.multiplier = p_mult
	return m
