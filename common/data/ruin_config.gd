class_name RuinConfig
extends Resource
## Data-driven ruin archetype configuration with flattening apron & foundation skirt depth.

@export var ruin_id: StringName = &""
@export var display_name: String = ""
@export var allowed_biomes: Array[int] = []
@export var flatten_radius: float = 7.5
@export var max_slope_deg: float = 22.0
@export var skirt_depth: float = 2.0
@export var loot_table_path: String = ""
@export var has_beehive: bool = false
@export var has_vegvisir: bool = false
@export var coastal_only: bool = false
@export var crate_drops: Array[StringName] = []
@export var enemy_id: StringName = &""
@export var enemy_count: int = 0
