class_name ProcessorConfig
extends Resource
## Data-driven config for automated processing stations (Kiln, Smelter, Blast Furnace,
## Spinning Wheel, Windmill).

@export var processor_id: StringName = &""
@export var display_name: String = ""
@export var requires_fuel: bool = false
@export var fuel_item: StringName = &"coal"
@export var max_fuel: int = 20
@export var fuel_per_item: int = 2
@export var max_input_queue: int = 10
@export var max_output_buffer: int = 10
@export var base_cycle_seconds: float = 30.0
@export var uses_wind: bool = false
@export var emits_smoke: bool = false
@export var reject_hint: String = ""
@export var recipe_map: Dictionary = {} # StringName -> StringName
