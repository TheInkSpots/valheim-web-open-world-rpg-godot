class_name ItemData
extends Resource
## Unified data-driven item Resource covering Materials, Weapons, Tools, Shields, Armor,
## Food (3-slot nutrition), Trophies, Boss Keys, and Magic Staves.

enum Category {
	MATERIAL,
	FOOD,
	WEAPON_1H,
	WEAPON_2H,
	BOW,
	CROSSBOW,
	STAFF_ELEMENTAL,
	STAFF_BLOOD,
	SHIELD,
	TOOL,
	ARMOR_HELM,
	ARMOR_CHEST,
	ARMOR_LEGS,
	ARMOR_CAPE,
	TROPHY,
	BOSS_KEY,
	CONSUMABLE,
}

@export var id: StringName = &""
@export var display_name: String = ""
@export var description: String = ""
@export var category: Category = Category.MATERIAL
@export var max_stack: int = 50
@export var weight: float = 1.0
@export var icon_color: Color = Color(0.85, 0.78, 0.65)
@export var emoji_icon: String = "📦"
@export var tier: int = 1
@export var max_durability: float = 0.0
@export var repair_station: StringName = &"workbench"
@export var repair_level: int = 1
@export var is_accessory: bool = false
@export var is_ammo: bool = false

# Combat / Tool stats
@export var damage: float = 0.0
@export var damage_type: int = DamageData.DamageType.BLUNT
@export var stamina_cost: float = 8.0
@export var eitr_cost: float = 0.0
@export var attack_speed: float = 1.0
@export var attack_range: float = 2.6
@export var skill_id: StringName = &"unarmed"
@export var block_armor: float = 0.0
@export var parry_bonus: float = 1.5
@export var armor_value: float = 0.0
@export var frost_resist: bool = false
@export var is_hammer: bool = false
@export var is_chop_tool: bool = false
@export var is_pickaxe_tool: bool = false
@export var is_metal_ore: bool = false # Cannot pass through standard Portals

# Food stats (3-Slot Food System)
@export var food_health: float = 0.0
@export var food_stamina: float = 0.0
@export var food_eitr: float = 0.0
@export var food_regen: float = 0.0
@export var food_duration: float = 600.0

# Boss Trophy link
@export var boss_id: StringName = &""


func is_equippable() -> bool:
	return get_equip_slot_type() != &""


func get_equip_slot_type() -> StringName:
	if is_accessory:
		return &"ACCESSORY"
	if is_ammo:
		return &"AMMO"
	match category:
		Category.ARMOR_HELM: return &"HEAD"
		Category.ARMOR_CHEST: return &"CHEST"
		Category.ARMOR_LEGS: return &"LEGS"
		Category.ARMOR_CAPE: return &"CAPE"
		Category.SHIELD: return &"OFF_HAND"
		Category.WEAPON_1H, Category.WEAPON_2H, Category.BOW, Category.CROSSBOW, Category.STAFF_ELEMENTAL, Category.STAFF_BLOOD, Category.TOOL:
			return &"MAIN_HAND"
	return &""


func is_weapon_or_tool() -> bool:
	return category in [
		Category.WEAPON_1H,
		Category.WEAPON_2H,
		Category.BOW,
		Category.CROSSBOW,
		Category.STAFF_ELEMENTAL,
		Category.STAFF_BLOOD,
		Category.TOOL,
	]
