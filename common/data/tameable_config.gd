class_name TameableConfig
extends Resource
## Data-driven configuration for tameable & breedable creatures (Boar, Wolf, Lox).

@export var species_id: StringName = &""
@export var display_name: String = ""
@export var offspring_name: String = ""
@export var accepted_foods: Array[StringName] = []
@export var tame_seconds: float = 1800.0
@export var fed_duration_seconds: float = 600.0
@export var breed_check_interval: float = 30.0
@export var breed_radius: float = 10.0
@export var max_nearby_count: int = 5
@export var love_points_needed: int = 3
@export var grow_seconds: float = 1800.0
@export var fears_fire_while_wild: bool = false
@export var fears_fire_after_tame: bool = false
@export var can_follow_command: bool = false
@export var can_be_ridden: bool = false
@export var saddle_item_id: StringName = &""
@export var mount_stamina_max: float = 120.0
