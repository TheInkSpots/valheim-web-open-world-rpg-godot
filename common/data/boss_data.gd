class_name BossData
extends Resource
## Data definition for each of the Eight Forsaken Bosses from CONTEXT.md.

@export var id: StringName = &""
@export var order_index: int = 1
@export var display_name: String = ""
@export var title: String = ""
@export var biome_id: int = 0
@export var summoning_item_id: StringName = &""
@export var summoning_count: int = 2
@export var key_drop_item_id: StringName = &""
@export var trophy_item_id: StringName = &""
@export var forsaken_power_name: String = ""
@export var forsaken_power_desc: String = ""
@export var max_hp: float = 500.0
@export var attack_damage: float = 20.0
@export var damage_type: int = DamageData.DamageType.LIGHTNING
@export var weak_type: int = 0
@export var resist_type: int = 0
@export var scale_multiplier: float = 2.4
@export var accent_color: Color = Color(0.85, 0.2, 0.2)
