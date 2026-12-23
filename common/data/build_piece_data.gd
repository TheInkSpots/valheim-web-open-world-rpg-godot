class_name BuildPieceData
extends Resource
## Data-driven building piece with material tier metadata, comfort, doors, and utility tags.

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
@export var is_roof: bool = false
@export var is_door: bool = false
@export var is_bed: bool = false
@export var is_portal: bool = false
@export var is_chest: bool = false
@export var chest_slots: int = 0 # 0 = BuildPiece.MAX_CHEST_SLOTS (10)
@export var is_stair: bool = false
@export var is_beehive: bool = false
@export var is_ship: bool = false
@export var ship_type: StringName = &""
@export var requires_roof: bool = false
@export var requires_fire_below: bool = false
@export var is_station_upgrade: bool = false
@export var upgrades_station: StringName = &""
@export var is_processor: bool = false
@export var processor_config_path: String = ""
@export var is_cooking_station: bool = false
@export var beam_pitch_deg: float = 0.0
@export var beam_length: float = 0.0
@export var color: Color = Color(0.55, 0.38, 0.22)
@export var texture_key: StringName = &"wood"
