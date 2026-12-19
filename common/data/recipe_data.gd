class_name RecipeData
extends Resource
## Data-driven crafting, cooking, or smelting recipe with station & discovery gating.

@export var id: StringName = &""
@export var result_item_id: StringName = &""
@export var result_amount: int = 1
@export var required_station: StringName = &"" # &"", &"workbench", &"forge", &"cauldron", &"artisan_table", &"black_forge"
@export var required_level: int = 1
@export var ingredients: Dictionary = {} # StringName -> int
@export var unlock_material: StringName = &"" # Auto-discovers when player obtains this material
