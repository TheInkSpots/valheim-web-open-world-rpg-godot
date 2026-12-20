class_name BuildPieceData
extends Resource
## Data-driven structural building piece with material tier, support values, comfort, and utility tags.

enum MaterialTier {
	WOOD,
	CORE_WOOD,
	STONE,
	WOOD_IRON,
	BLACK_MARBLE,
}

enum PieceCategory {
	STRUCTURE,
	ROOF,
	CRAFTING,
	FURNITURE,
	SHIP,
}

@export var id: StringName = &""
@export var display_name: String = ""
@export var emoji_icon: String = ""
@export var category: PieceCategory = PieceCategory.STRUCTURE
@export var material_tier: MaterialTier = MaterialTier.WOOD
@export var size: Vector3 = Vector3(2.0, 2.0, 0.25)
@export var max_hp: float = 200.0
@export var cost: Dictionary = {} # StringName -> int
@export var required_station: StringName = &"" # &"", &"workbench", &"stonecutter", &"black_forge"
@export var provides_station: StringName = &""
@export var comfort_bonus: int = 0
@export var comfort_group: StringName = &"" # Bed, Rug, Banner, Table, Fire
@export var emits_heat: bool = false
@export var emits_smoke: bool = false
@export var is_roof: bool = false
@export var is_bed: bool = false
@export var is_portal: bool = false
@export var is_chest: bool = false
@export var is_beehive: bool = false
@export var is_ship: bool = false
@export var ship_type: StringName = &""
@export var requires_roof: bool = false
@export var requires_fire_below: bool = false
@export var is_station_upgrade: bool = false
@export var upgrades_station: StringName = &""
@export var is_processor: bool = false
@export var processor_config_path: String = ""
@export var color: Color = Color(0.55, 0.38, 0.22)
@export var texture_key: StringName = &"wood"


func get_max_support() -> float:
	match material_tier:
		MaterialTier.WOOD:
			return 100.0
		MaterialTier.CORE_WOOD:
			return 140.0
		MaterialTier.STONE:
			return 1000.0
		MaterialTier.WOOD_IRON:
			return 1500.0
		MaterialTier.BLACK_MARBLE:
			return 1800.0
	return 100.0


func get_min_support() -> float:
	match material_tier:
		MaterialTier.WOOD:
			return 10.0
		MaterialTier.CORE_WOOD:
			return 10.0
		MaterialTier.STONE:
			return 100.0
		MaterialTier.WOOD_IRON:
			return 20.0
		MaterialTier.BLACK_MARBLE:
			return 100.0
	return 10.0


func get_vertical_loss() -> float:
	match material_tier:
		MaterialTier.WOOD:
			return 0.14
		MaterialTier.CORE_WOOD:
			return 0.10
		MaterialTier.STONE:
			return 0.125
		MaterialTier.WOOD_IRON:
			return 0.075
		MaterialTier.BLACK_MARBLE:
			return 0.10
	return 0.14


func get_horizontal_loss() -> float:
	match material_tier:
		MaterialTier.WOOD:
			return 0.22
		MaterialTier.CORE_WOOD:
			return 0.18
		MaterialTier.STONE:
			return 1.0 # Stone cannot cantilever horizontally without iron/arch
		MaterialTier.WOOD_IRON:
			return 0.12
		MaterialTier.BLACK_MARBLE:
			return 0.45
	return 0.22
