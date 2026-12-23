class_name DungeonConfig
extends Resource
## Data-driven configuration for procedural sky-pocket dungeons.

@export var dungeon_type: StringName = &"burial_chamber"
@export var display_name: String = "Burial Chambers"
@export var cell_size: float = 4.0
@export var room_height: float = 3.6
@export var min_rooms: int = 10
@export var max_rooms: int = 18
@export var required_key_item: StringName = &""
@export var vegvisir_boss_id: StringName = &"the_elder"
@export var vegvisir_chance: float = 0.35
@export var flooded_floor_offset: float = -1.0 # >0 enables shallow water plane (Sunken Crypts)
@export var uses_muddy_blockers: bool = false
@export var enemy_ids: Array[StringName] = [&"skeleton"]
@export var spawner_name: String = "Evil Bone Pile"
@export var loot_table_path: String = "res://data/loot_tables/burial_chamber.tres"
@export var ambient_color: Color = Color(0.14, 0.12, 0.10)
@export var torch_color: Color = Color(1.0, 0.56, 0.22)
@export var fog_density: float = 0.045
@export var floor_color: Color = Color(0.28, 0.27, 0.26)
@export var wall_color: Color = Color(0.34, 0.32, 0.30)
@export var entrance_glb_path: String = ""
@export var treasure_rooms: int = 2
@export var loop_chance: float = 0.30
@export var room_enemies_min: int = 2
@export var room_enemies_max: int = 4
@export var corridor_enemy_chance: float = 0.45
@export var starred_enemy_chance: float = 0.25
@export var pedestal_item_id: StringName = &"surtling_core"
