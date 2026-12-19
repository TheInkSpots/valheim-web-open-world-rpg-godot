extends Node
## ItemDatabase Autoload: O(1) StringName-keyed registry of all Valheim Web Edition items,
## crafting/cooking recipes, building pieces, ships, and the 8 Forsaken Bosses.

var items: Dictionary = {} # StringName -> ItemData
var recipes: Array[RecipeData] = []
var build_pieces: Dictionary = {} # StringName -> BuildPieceData
var build_piece_order: Array[StringName] = []
var bosses: Dictionary = {} # StringName -> BossData
var boss_order: Array[StringName] = []


func _ready() -> void:
	_populate_items()
	_populate_recipes()
	_populate_build_pieces()
	_populate_bosses()


func get_item(item_id: StringName) -> ItemData:
	return items.get(item_id, null)


func get_build_piece(piece_id: StringName) -> BuildPieceData:
	return build_pieces.get(piece_id, null)


func get_boss(boss_id: StringName) -> BossData:
	return bosses.get(boss_id, null)


func get_boss_for_biome(biome_id: int) -> BossData:
	for bid: StringName in boss_order:
		var b: BossData = bosses[bid]
		if b.biome_id == biome_id:
			return b
	return null


func _add_item(data: ItemData) -> void:
	items[data.id] = data


func _mat(id: StringName, dname: String, desc: String, col: Color, weight: float = 1.0, tier: int = 1, is_ore: bool = false) -> void:
	var it: ItemData = ItemData.new()
	it.id = id
	it.display_name = dname
	it.description = desc
	it.category = ItemData.Category.MATERIAL
	it.weight = weight
	it.icon_color = col
	it.tier = tier
	it.is_metal_ore = is_ore
	_add_item(it)


func _food(id: StringName, dname: String, desc: String, hp: float, stam: float, eitr: float, regen: float, dur: float, col: Color, tier: int = 1) -> void:
	var it: ItemData = ItemData.new()
	it.id = id
	it.display_name = dname
	it.description = desc
	it.category = ItemData.Category.FOOD
	it.max_stack = 20
	it.weight = 0.5
	it.food_health = hp
	it.food_stamina = stam
	it.food_eitr = eitr
	it.food_regen = regen
	it.food_duration = dur
	it.icon_color = col
	it.tier = tier
	_add_item(it)


func _weapon(
	id: StringName,
	dname: String,
	cat: ItemData.Category,
	dmg: float,
	dtype: int,
	skill: StringName,
	stam: float,
	speed: float,
	rng: float,
	col: Color,
	tier: int = 1,
	eitr: float = 0.0,
	chop: bool = false,
	pick: bool = false,
	hammer: bool = false
) -> void:
	var it: ItemData = ItemData.new()
	it.id = id
	it.display_name = dname
	it.category = cat
	it.max_stack = 1
	it.weight = 2.0
	it.damage = dmg
	it.damage_type = dtype
	it.skill_id = skill
	it.stamina_cost = stam
	it.eitr_cost = eitr
	it.attack_speed = speed
	it.attack_range = rng
	it.icon_color = col
	it.tier = tier
	it.is_chop_tool = chop
	it.is_pickaxe_tool = pick
	it.is_hammer = hammer
	_add_item(it)


func _shield(id: StringName, dname: String, block_arm: float, parry_mult: float, col: Color, tier: int = 1) -> void:
	var it: ItemData = ItemData.new()
	it.id = id
	it.display_name = dname
	it.category = ItemData.Category.SHIELD
	it.max_stack = 1
	it.weight = 3.5
	it.block_armor = block_arm
	it.parry_bonus = parry_mult
	it.skill_id = &"blocking"
	it.icon_color = col
	it.tier = tier
	_add_item(it)


func _armor(id: StringName, dname: String, cat: ItemData.Category, arm: float, col: Color, tier: int = 1, frost_res: bool = false) -> void:
	var it: ItemData = ItemData.new()
	it.id = id
	it.display_name = dname
	it.category = cat
	it.max_stack = 1
	it.weight = 4.0
	it.armor_value = arm
	it.frost_resist = frost_res
	it.icon_color = col
	it.tier = tier
	_add_item(it)


func _trophy(id: StringName, dname: String, boss_id: StringName, col: Color, tier: int = 1) -> void:
	var it: ItemData = ItemData.new()
	it.id = id
	it.display_name = dname
	it.category = ItemData.Category.TROPHY
	it.max_stack = 10
	it.weight = 1.5
	it.boss_id = boss_id
	it.icon_color = col
	it.tier = tier
	_add_item(it)


func _key(id: StringName, dname: String, desc: String, col: Color, tier: int = 1) -> void:
	var it: ItemData = ItemData.new()
	it.id = id
	it.display_name = dname
	it.description = desc
	it.category = ItemData.Category.BOSS_KEY
	it.max_stack = 10
	it.weight = 1.0
	it.icon_color = col
	it.tier = tier
	_add_item(it)


func _populate_items() -> void:
	# --- BIOME RESOURCES (Tiers 1-8 + Ocean) ---
	_mat(&"wood", "Wood", "Sturdy timber felled from Meadows trees.", Color(0.55, 0.36, 0.2), 2.0, 1)
	_mat(&"stone", "Stone", "Rough fieldstone for axes, hammers, and hearths.", Color(0.55, 0.56, 0.58), 2.0, 1)
	_mat(&"flint", "Flint", "Sharp river flint for early blades and spears.", Color(0.76, 0.75, 0.72), 1.5, 1)
	_mat(&"leather_scraps", "Leather Scraps", "Tanned boar hide.", Color(0.62, 0.42, 0.28), 0.5, 1)
	_mat(&"deer_hide", "Deer Hide", "Supple hide hunted in the Meadows.", Color(0.68, 0.50, 0.32), 1.0, 1)
	_mat(&"resin", "Resin", "Flammable tree sap for torches and arrows.", Color(0.85, 0.65, 0.18), 0.5, 1)
	_mat(&"deer_trophy", "Deer Trophy", "Antlered trophy used to summon Eikthyr.", Color(0.72, 0.55, 0.34), 2.0, 1)
	_mat(&"core_wood", "Core Wood", "Tall pine timber from the Black Forest.", Color(0.45, 0.28, 0.16), 2.0, 2)
	_mat(&"copper_ore", "Copper Ore", "Heavy ore mined in Black Forest (cannot use portals).", Color(0.80, 0.48, 0.24), 10.0, 2, true)
	_mat(&"tin_ore", "Tin Ore", "Silvery coastal ore (cannot use portals).", Color(0.74, 0.76, 0.80), 8.0, 2, true)
	_mat(&"bronze", "Bronze", "Alloy of Copper and Tin.", Color(0.84, 0.62, 0.28), 10.0, 2, true)
	_mat(&"ancient_seed", "Ancient Seed", "Pulsing forest seed to summon The Elder.", Color(0.32, 0.78, 0.28), 1.0, 2)
	_mat(&"iron_scrap", "Scrap Iron", "Corroded iron from Swamps (cannot use portals).", Color(0.45, 0.48, 0.52), 10.0, 3, true)
	_mat(&"iron", "Iron", "Forged iron bar.", Color(0.64, 0.68, 0.72), 10.0, 3, true)
	_mat(&"ancient_bark", "Ancient Bark", "Swamp timber.", Color(0.38, 0.32, 0.24), 2.0, 3)
	_mat(&"withered_bone", "Withered Bone", "Offering for Bonemass.", Color(0.82, 0.80, 0.72), 1.0, 3)
	_mat(&"silver", "Silver", "Pure mountain silver (cannot use portals).", Color(0.85, 0.90, 0.96), 12.0, 4, true)
	_mat(&"wolf_pelt", "Wolf Pelt", "Thick insulating mountain fur.", Color(0.70, 0.72, 0.76), 1.5, 4)
	_mat(&"dragon_egg", "Dragon Egg", "Heavy crystalline egg to summon Moder.", Color(0.75, 0.42, 0.88), 12.0, 4)
	_mat(&"black_metal", "Black Metal", "Green-tinted Fuling alloy.", Color(0.28, 0.58, 0.36), 12.0, 5, true)
	_mat(&"fuling_totem", "Fuling Totem", "Offering to summon Yagluth.", Color(0.50, 0.82, 0.32), 1.5, 5)
	_mat(&"chitin", "Chitin", "Harvested from Ocean Leviathans.", Color(0.35, 0.48, 0.52), 2.0, 3)
	_mat(&"black_marble", "Black Marble", "Ancient Mistlands masonry.", Color(0.24, 0.25, 0.30), 4.0, 6)
	_mat(&"yggdrasil_wood", "Yggdrasil Wood", "World-tree shoot timber.", Color(0.62, 0.52, 0.36), 2.0, 6)
	_mat(&"refined_eitr", "Refined Eitr", "Crackling magical essence.", Color(0.70, 0.30, 0.95), 2.0, 6)
	_mat(&"sealbreaker", "Sealbreaker", "Opens The Queen's citadel.", Color(0.90, 0.76, 0.28), 2.0, 6)
	_mat(&"flametal", "Flametal", "Volcanic Ashlands metal.", Color(0.92, 0.36, 0.16), 12.0, 7, true)
	_mat(&"ashwood", "Ashwood", "Charred resilient Ashlands timber.", Color(0.32, 0.28, 0.28), 2.0, 7)
	_mat(&"faders_bell", "Fader's Bell", "Bronze bell used to summon Fader.", Color(0.88, 0.55, 0.24), 3.0, 7)
	_mat(&"frost_alloy", "Frost-Forged Alloy", "Deep North glacial metal.", Color(0.60, 0.88, 0.98), 12.0, 8, true)
	_mat(&"jotunn_heart", "Jotunn Heart", "Frozen heart used to summon The Frost Sovereign.", Color(0.45, 0.82, 1.0), 4.0, 8)
	_mat(&"wood_arrow", "Wood Arrow", "Basic wooden arrows for bows.", Color(0.72, 0.58, 0.35), 0.1, 1)
	_mat(&"bone_bolt", "Bone Bolt", "High-velocity crossbow bolts.", Color(0.88, 0.85, 0.75), 0.1, 4)
	_mat(&"raw_meat", "Raw Meat", "Fresh hunted meat. Cook over a Campfire or Cauldron.", Color(0.82, 0.24, 0.22), 1.0, 1)
	_key(&"wisplight", "Wisplight", "Dispels Mistlands fog around you.", Color(0.70, 0.92, 1.0), 5)

	# --- 3-SLOT FOODS (Health, Stamina, Eitr Archetypes) ---
	_food(&"raspberry", "Raspberries", "Sweet Meadows berries (+Stamina).", 7.0, 20.0, 0.0, 1.0, 600.0, Color(0.88, 0.18, 0.28), 1)
	_food(&"honey", "Honey", "Golden Meadows nectar (+Stamina, high regen).", 8.0, 35.0, 0.0, 3.0, 900.0, Color(0.95, 0.76, 0.15), 1)
	_food(&"cooked_boar_meat", "Cooked Boar Meat", "Savory grilled meat (+Health).", 30.0, 10.0, 0.0, 2.0, 1200.0, Color(0.75, 0.34, 0.22), 1)
	_food(&"cooked_deer_meat", "Cooked Deer Meat", "Hearty venison (+Health).", 45.0, 15.0, 0.0, 2.5, 1200.0, Color(0.68, 0.25, 0.18), 1)
	_food(&"queens_jam", "Queen's Jam", "Berry preserve (+Stamina).", 14.0, 40.0, 0.0, 2.0, 1200.0, Color(0.62, 0.20, 0.58), 2)
	_food(&"sausages", "Sausages", "Swamp-tier hearty rations (+Health).", 55.0, 18.0, 0.0, 3.0, 1500.0, Color(0.78, 0.42, 0.32), 3)
	_food(&"lox_meat_pie", "Lox Meat Pie", "Plains feast (+Health).", 75.0, 24.0, 0.0, 4.0, 1800.0, Color(0.85, 0.62, 0.28), 5)
	_food(&"cloudberry", "Cloudberries", "Plains stamina berries (+Stamina).", 15.0, 45.0, 0.0, 2.0, 900.0, Color(0.95, 0.68, 0.20), 5)
	_food(&"seeker_aspic", "Seeker Aspic", "Mistlands delicacy (+Eitr for Magic!).", 28.0, 14.0, 85.0, 3.0, 1500.0, Color(0.68, 0.28, 0.92), 6)
	_food(&"stuffed_mushroom", "Stuffed Mushroom", "Mage food (+Eitr).", 25.0, 12.0, 75.0, 3.0, 1500.0, Color(0.55, 0.35, 0.88), 6)

	# --- TOOLS & WEAPONS ---
	_weapon(&"hammer", "Hammer", ItemData.Category.TOOL, 8.0, DamageData.DamageType.BLUNT, &"clubs", 6.0, 1.0, 2.4, Color(0.72, 0.55, 0.38), 1, 0.0, false, false, true)
	_weapon(&"stone_axe", "Stone Axe", ItemData.Category.WEAPON_1H, 16.0, DamageData.DamageType.SLASH, &"axes", 8.0, 1.0, 2.5, Color(0.65, 0.66, 0.68), 1, 0.0, true, false)
	_weapon(&"club", "Wooden Club", ItemData.Category.WEAPON_1H, 14.0, DamageData.DamageType.BLUNT, &"clubs", 7.0, 1.1, 2.4, Color(0.58, 0.40, 0.22), 1)
	_weapon(&"flint_spear", "Flint Spear", ItemData.Category.WEAPON_1H, 22.0, DamageData.DamageType.PIERCE, &"spears", 8.0, 1.25, 2.7, Color(0.78, 0.76, 0.70), 1)
	_weapon(&"flint_knife", "Flint Knife", ItemData.Category.WEAPON_1H, 15.0, DamageData.DamageType.SLASH, &"knives", 5.0, 1.5, 2.1, Color(0.80, 0.80, 0.78), 1)
	_weapon(&"antler_pickaxe", "Antler Pickaxe", ItemData.Category.TOOL, 18.0, DamageData.DamageType.PIERCE, &"pickaxes", 10.0, 0.95, 2.6, Color(0.76, 0.68, 0.52), 2, 0.0, false, true)
	_weapon(&"bronze_sword", "Bronze Sword", ItemData.Category.WEAPON_1H, 35.0, DamageData.DamageType.SLASH, &"swords", 9.0, 1.15, 2.8, Color(0.88, 0.66, 0.30), 2)
	_weapon(&"bronze_axe", "Bronze Axe", ItemData.Category.WEAPON_1H, 40.0, DamageData.DamageType.SLASH, &"axes", 10.0, 1.0, 2.6, Color(0.85, 0.62, 0.25), 2, 0.0, true, false)
	_weapon(&"bronze_atgeir", "Bronze Atgeir", ItemData.Category.WEAPON_2H, 48.0, DamageData.DamageType.PIERCE, &"polearms", 14.0, 0.85, 3.6, Color(0.86, 0.68, 0.34), 2)
	_weapon(&"iron_mace", "Iron Mace", ItemData.Category.WEAPON_1H, 55.0, DamageData.DamageType.BLUNT, &"clubs", 10.0, 1.0, 2.6, Color(0.68, 0.72, 0.78), 3)
	_weapon(&"silver_sword", "Silver Sword", ItemData.Category.WEAPON_1H, 75.0, DamageData.DamageType.SLASH | DamageData.DamageType.SPIRIT, &"swords", 11.0, 1.15, 2.8, Color(0.86, 0.92, 0.98), 4)
	_weapon(&"blackmetal_sword", "Blackmetal Sword", ItemData.Category.WEAPON_1H, 95.0, DamageData.DamageType.SLASH, &"swords", 12.0, 1.15, 2.9, Color(0.28, 0.68, 0.42), 5)
	_weapon(&"crude_bow", "Crude Bow", ItemData.Category.BOW, 26.0, DamageData.DamageType.PIERCE, &"bows", 12.0, 1.0, 40.0, Color(0.62, 0.44, 0.24), 1)
	_weapon(&"finewood_bow", "Finewood Bow", ItemData.Category.BOW, 42.0, DamageData.DamageType.PIERCE, &"bows", 13.0, 1.15, 50.0, Color(0.80, 0.62, 0.34), 2)
	_weapon(&"arbalest", "Arbalest", ItemData.Category.CROSSBOW, 160.0, DamageData.DamageType.PIERCE, &"crossbows", 16.0, 0.55, 65.0, Color(0.54, 0.56, 0.62), 6)
	_weapon(&"staff_of_embers", "Staff of Embers", ItemData.Category.STAFF_ELEMENTAL, 115.0, DamageData.DamageType.FIRE, &"elemental_magic", 4.0, 0.9, 38.0, Color(0.95, 0.35, 0.14), 6, 35.0)
	_weapon(&"staff_of_frost", "Staff of Frost", ItemData.Category.STAFF_ELEMENTAL, 38.0, DamageData.DamageType.FROST, &"elemental_magic", 2.0, 2.2, 34.0, Color(0.45, 0.85, 1.0), 6, 12.0)
	_weapon(&"staff_of_protection", "Staff of Protection", ItemData.Category.STAFF_BLOOD, 0.0, DamageData.DamageType.SPIRIT, &"blood_magic", 4.0, 0.8, 12.0, Color(0.85, 0.16, 0.34), 6, 55.0)

	# --- SHIELDS ---
	_shield(&"wood_shield", "Wood Shield", 22.0, 1.5, Color(0.62, 0.45, 0.28), 1)
	_shield(&"bronze_buckler", "Bronze Buckler", 36.0, 2.5, Color(0.88, 0.66, 0.30), 2)
	_shield(&"iron_buckler", "Iron Buckler", 54.0, 2.5, Color(0.70, 0.74, 0.78), 3)
	_shield(&"silver_shield", "Silver Shield", 78.0, 1.8, Color(0.86, 0.92, 0.98), 4)

	# --- ARMOR ---
	_armor(&"rag_tunic", "Rag Tunic", ItemData.Category.ARMOR_CHEST, 2.0, Color(0.55, 0.50, 0.44), 1)
	_armor(&"leather_tunic", "Leather Tunic", ItemData.Category.ARMOR_CHEST, 6.0, Color(0.60, 0.40, 0.25), 1)
	_armor(&"leather_helm", "Leather Helmet", ItemData.Category.ARMOR_HELM, 4.0, Color(0.58, 0.38, 0.24), 1)
	_armor(&"bronze_cuirass", "Bronze Plate Cuirass", ItemData.Category.ARMOR_CHEST, 14.0, Color(0.84, 0.62, 0.26), 2)
	_armor(&"wolf_fur_cape", "Wolf Fur Cape", ItemData.Category.ARMOR_CAPE, 6.0, Color(0.78, 0.80, 0.84), 4, true)

	# --- BOSS KEYS & TROPHIES ---
	_key(&"hard_antler", "Hard Antler", "Dropped by Eikthyr. Crafts the Antler Pickaxe.", Color(0.84, 0.76, 0.56), 1)
	_key(&"swamp_key", "Swamp Key", "Dropped by The Elder. Opens Sunken Crypts.", Color(0.42, 0.68, 0.36), 2)
	_key(&"wishbone", "Wishbone", "Dropped by Bonemass. Detects buried Silver.", Color(0.88, 0.90, 0.82), 3)
	_key(&"dragon_tear", "Dragon Tears", "Dropped by Moder. Builds the Artisan Table.", Color(0.52, 0.86, 0.98), 4)
	_key(&"torn_spirit", "Torn Spirit", "Dropped by Yagluth. Crafts Wisplight for Mistlands.", Color(0.68, 0.88, 1.0), 5)
	_key(&"queen_drop", "Majestic Carapace", "Dropped by The Queen. Prepares Ashlands sailing.", Color(0.88, 0.72, 0.28), 6)
	_key(&"ashlands_relic", "Ashlands Relic", "Dropped by Fader. Prepares Deep North ascent.", Color(0.95, 0.40, 0.16), 7)
	_key(&"crown_of_valheim", "Crown of Valheim", "Proof of Odin's favor from The Frost Sovereign.", Color(0.95, 0.90, 0.45), 8)

	_trophy(&"trophy_eikthyr", "Eikthyr Trophy", &"eikthyr", Color(0.82, 0.28, 0.22), 1)
	_trophy(&"trophy_elder", "The Elder Trophy", &"the_elder", Color(0.28, 0.68, 0.26), 2)
	_trophy(&"trophy_bonemass", "Bonemass Trophy", &"bonemass", Color(0.45, 0.75, 0.28), 3)
	_trophy(&"trophy_moder", "Moder Trophy", &"moder", Color(0.62, 0.86, 0.98), 4)
	_trophy(&"trophy_yagluth", "Yagluth Trophy", &"yagluth", Color(0.56, 0.24, 0.78), 5)
	_trophy(&"trophy_queen", "The Queen Trophy", &"the_queen", Color(0.86, 0.62, 0.20), 6)
	_trophy(&"trophy_fader", "Fader Trophy", &"fader", Color(0.92, 0.32, 0.14), 7)
	_trophy(&"trophy_frost_sovereign", "Frost Sovereign Trophy", &"frost_sovereign", Color(0.52, 0.88, 1.0), 8)


func _add_recipe(id: StringName, res_id: StringName, amt: int, station: StringName, ing: Dictionary, unlock: StringName) -> void:
	var r: RecipeData = RecipeData.new()
	r.id = id
	r.result_item_id = res_id
	r.result_amount = amt
	r.required_station = station
	r.ingredients = ing
	r.unlock_material = unlock
	recipes.append(r)


func _populate_recipes() -> void:
	_add_recipe(&"rec_hammer", &"hammer", 1, &"", {&"wood": 3, &"stone": 2}, &"wood")
	_add_recipe(&"rec_stone_axe", &"stone_axe", 1, &"", {&"wood": 5, &"stone": 4}, &"wood")
	_add_recipe(&"rec_club", &"club", 1, &"", {&"wood": 6}, &"wood")
	_add_recipe(&"rec_flint_spear", &"flint_spear", 1, &"workbench", {&"wood": 5, &"flint": 6, &"leather_scraps": 2}, &"flint")
	_add_recipe(&"rec_flint_knife", &"flint_knife", 1, &"workbench", {&"wood": 2, &"flint": 4, &"leather_scraps": 2}, &"flint")
	_add_recipe(&"rec_crude_bow", &"crude_bow", 1, &"workbench", {&"wood": 10, &"leather_scraps": 6}, &"leather_scraps")
	_add_recipe(&"rec_wood_arrow", &"wood_arrow", 20, &"workbench", {&"wood": 8}, &"wood")
	_add_recipe(&"rec_wood_shield", &"wood_shield", 1, &"workbench", {&"wood": 10, &"resin": 4}, &"wood")
	_add_recipe(&"rec_leather_tunic", &"leather_tunic", 1, &"workbench", {&"deer_hide": 6}, &"deer_hide")
	_add_recipe(&"rec_leather_helm", &"leather_helm", 1, &"workbench", {&"deer_hide": 4}, &"deer_hide")
	_add_recipe(&"rec_antler_pickaxe", &"antler_pickaxe", 1, &"workbench", {&"wood": 10, &"hard_antler": 1}, &"hard_antler")
	_add_recipe(&"rec_cooked_boar", &"cooked_boar_meat", 2, &"", {&"leather_scraps": 1, &"wood": 1}, &"leather_scraps")
	_add_recipe(&"rec_cooked_deer", &"cooked_deer_meat", 2, &"", {&"deer_hide": 1, &"wood": 1}, &"deer_hide")
	_add_recipe(&"rec_queens_jam", &"queens_jam", 4, &"workbench", {&"raspberry": 6, &"honey": 2}, &"raspberry")
	_add_recipe(&"rec_bronze", &"bronze", 2, &"forge", {&"copper_ore": 2, &"tin_ore": 1}, &"copper_ore")
	_add_recipe(&"rec_bronze_sword", &"bronze_sword", 1, &"forge", {&"wood": 2, &"bronze": 6, &"leather_scraps": 2}, &"bronze")
	_add_recipe(&"rec_bronze_axe", &"bronze_axe", 1, &"forge", {&"wood": 4, &"bronze": 6, &"leather_scraps": 2}, &"bronze")
	_add_recipe(&"rec_bronze_buckler", &"bronze_buckler", 1, &"forge", {&"wood": 4, &"bronze": 8}, &"bronze")
	_add_recipe(&"rec_bronze_atgeir", &"bronze_atgeir", 1, &"forge", {&"core_wood": 8, &"bronze": 8}, &"bronze")
	_add_recipe(&"rec_iron", &"iron", 2, &"forge", {&"iron_scrap": 2, &"wood": 2}, &"iron_scrap")
	_add_recipe(&"rec_iron_mace", &"iron_mace", 1, &"forge", {&"wood": 4, &"iron": 12, &"leather_scraps": 3}, &"iron")
	_add_recipe(&"rec_iron_buckler", &"iron_buckler", 1, &"forge", {&"iron": 10, &"wood": 4}, &"iron")
	_add_recipe(&"rec_wolf_cape", &"wolf_fur_cape", 1, &"workbench", {&"wolf_pelt": 6, &"silver": 2}, &"wolf_pelt")
	_add_recipe(&"rec_silver_sword", &"silver_sword", 1, &"forge", {&"wood": 2, &"silver": 16, &"iron": 4}, &"silver")
	_add_recipe(&"rec_blackmetal_sword", &"blackmetal_sword", 1, &"forge", {&"wood": 2, &"black_metal": 16}, &"black_metal")
	_add_recipe(&"rec_arbalest", &"arbalest", 1, &"black_forge", {&"yggdrasil_wood": 10, &"iron": 8}, &"yggdrasil_wood")
	_add_recipe(&"rec_staff_embers", &"staff_of_embers", 1, &"black_forge", {&"yggdrasil_wood": 12, &"refined_eitr": 10}, &"refined_eitr")
	_add_recipe(&"rec_staff_frost", &"staff_of_frost", 1, &"black_forge", {&"yggdrasil_wood": 12, &"refined_eitr": 10}, &"refined_eitr")
	_add_recipe(&"rec_staff_protection", &"staff_of_protection", 1, &"black_forge", {&"yggdrasil_wood": 12, &"refined_eitr": 10}, &"refined_eitr")
	_add_recipe(&"rec_seeker_aspic", &"seeker_aspic", 2, &"workbench", {&"refined_eitr": 2, &"honey": 2}, &"refined_eitr")
	_add_recipe(&"rec_cook_boar_raw", &"cooked_boar_meat", 2, &"", {&"raw_meat": 2}, &"raw_meat")
	_add_recipe(&"rec_sausages", &"sausages", 4, &"cauldron", {&"raw_meat": 2, &"withered_bone": 1}, &"withered_bone")
	_add_recipe(&"rec_lox_pie", &"lox_meat_pie", 2, &"cauldron", {&"raw_meat": 4, &"cloudberry": 4}, &"cloudberry")
	_add_recipe(&"rec_stuffed_mushroom", &"stuffed_mushroom", 2, &"cauldron", {&"refined_eitr": 2, &"raspberry": 4}, &"refined_eitr")
	_add_recipe(&"rec_wisplight", &"wisplight", 1, &"artisan_table", {&"torn_spirit": 1, &"silver": 1}, &"torn_spirit")


func _add_piece(p: BuildPieceData) -> void:
	build_pieces[p.id] = p
	build_piece_order.append(p.id)


func _populate_build_pieces() -> void:
	var p: BuildPieceData

	p = BuildPieceData.new()
	p.id = &"workbench"
	p.display_name = "Workbench"
	p.category = BuildPieceData.PieceCategory.CRAFTING
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(2.0, 1.1, 1.1)
	p.cost = {&"wood": 10}
	p.provides_station = &"workbench"
	p.color = Color(0.58, 0.39, 0.22)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"wood_floor"
	p.display_name = "Wood Floor 2x2"
	p.category = BuildPieceData.PieceCategory.STRUCTURE
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(2.0, 0.2, 2.0)
	p.cost = {&"wood": 2}
	p.required_station = &"workbench"
	p.color = Color(0.56, 0.38, 0.22)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"wood_wall"
	p.display_name = "Wood Wall"
	p.category = BuildPieceData.PieceCategory.STRUCTURE
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(2.0, 2.0, 0.24)
	p.cost = {&"wood": 2}
	p.required_station = &"workbench"
	p.color = Color(0.52, 0.35, 0.20)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"wood_post"
	p.display_name = "Wood Beam 2m"
	p.category = BuildPieceData.PieceCategory.STRUCTURE
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(0.28, 2.0, 0.28)
	p.cost = {&"wood": 1}
	p.required_station = &"workbench"
	p.color = Color(0.46, 0.30, 0.16)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"wood_roof"
	p.display_name = "Thatch Roof 2x2"
	p.category = BuildPieceData.PieceCategory.ROOF
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(2.1, 0.35, 2.1)
	p.cost = {&"wood": 2}
	p.required_station = &"workbench"
	p.is_roof = true
	p.color = Color(0.68, 0.56, 0.30)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"core_wood_pole"
	p.display_name = "Core Wood Pole 4m"
	p.category = BuildPieceData.PieceCategory.STRUCTURE
	p.material_tier = BuildPieceData.MaterialTier.CORE_WOOD
	p.size = Vector3(0.32, 4.0, 0.32)
	p.max_hp = 350.0
	p.cost = {&"core_wood": 2}
	p.required_station = &"workbench"
	p.color = Color(0.42, 0.25, 0.14)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"stone_wall"
	p.display_name = "Stone Wall 2x2"
	p.category = BuildPieceData.PieceCategory.STRUCTURE
	p.material_tier = BuildPieceData.MaterialTier.STONE
	p.size = Vector3(2.0, 2.0, 0.6)
	p.max_hp = 900.0
	p.cost = {&"stone": 6}
	p.required_station = &"stonecutter"
	p.color = Color(0.50, 0.52, 0.55)
	p.texture_key = &"stone"
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"wood_iron_beam"
	p.display_name = "Wood-Iron Beam"
	p.category = BuildPieceData.PieceCategory.STRUCTURE
	p.material_tier = BuildPieceData.MaterialTier.WOOD_IRON
	p.size = Vector3(0.35, 2.0, 0.35)
	p.max_hp = 1200.0
	p.cost = {&"wood": 2, &"iron": 1}
	p.required_station = &"workbench"
	p.color = Color(0.38, 0.35, 0.36)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"black_marble_block"
	p.display_name = "Black Marble Block"
	p.category = BuildPieceData.PieceCategory.STRUCTURE
	p.material_tier = BuildPieceData.MaterialTier.BLACK_MARBLE
	p.size = Vector3(2.0, 2.0, 0.8)
	p.max_hp = 1500.0
	p.cost = {&"black_marble": 6}
	p.required_station = &"black_forge"
	p.color = Color(0.22, 0.24, 0.28)
	p.texture_key = &"stone"
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"campfire"
	p.display_name = "Campfire"
	p.category = BuildPieceData.PieceCategory.FURNITURE
	p.material_tier = BuildPieceData.MaterialTier.STONE
	p.size = Vector3(1.1, 0.45, 1.1)
	p.cost = {&"stone": 4, &"wood": 2}
	p.emits_heat = true
	p.emits_smoke = true
	p.comfort_bonus = 1
	p.comfort_group = &"fire"
	p.color = Color(0.95, 0.48, 0.14)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"bed"
	p.display_name = "Viking Bed"
	p.category = BuildPieceData.PieceCategory.FURNITURE
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(1.2, 0.65, 2.2)
	p.cost = {&"wood": 8}
	p.required_station = &"workbench"
	p.is_bed = true
	p.comfort_bonus = 2
	p.comfort_group = &"bed"
	p.color = Color(0.68, 0.30, 0.24)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"deer_rug"
	p.display_name = "Deer Hide Rug"
	p.category = BuildPieceData.PieceCategory.FURNITURE
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(1.8, 0.08, 1.4)
	p.cost = {&"deer_hide": 4}
	p.required_station = &"workbench"
	p.comfort_bonus = 1
	p.comfort_group = &"rug"
	p.color = Color(0.72, 0.56, 0.36)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"forge"
	p.display_name = "Forge"
	p.category = BuildPieceData.PieceCategory.CRAFTING
	p.material_tier = BuildPieceData.MaterialTier.STONE
	p.size = Vector3(1.6, 1.2, 1.2)
	p.cost = {&"stone": 4, &"wood": 6, &"copper_ore": 4}
	p.required_station = &"workbench"
	p.provides_station = &"forge"
	p.color = Color(0.45, 0.40, 0.38)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"stonecutter"
	p.display_name = "Stonecutter"
	p.category = BuildPieceData.PieceCategory.CRAFTING
	p.material_tier = BuildPieceData.MaterialTier.STONE
	p.size = Vector3(1.5, 1.1, 1.0)
	p.cost = {&"wood": 10, &"stone": 4, &"iron": 2}
	p.required_station = &"workbench"
	p.provides_station = &"stonecutter"
	p.color = Color(0.58, 0.58, 0.62)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"black_forge"
	p.display_name = "Black Forge"
	p.category = BuildPieceData.PieceCategory.CRAFTING
	p.material_tier = BuildPieceData.MaterialTier.BLACK_MARBLE
	p.size = Vector3(1.8, 1.3, 1.3)
	p.cost = {&"black_marble": 8, &"yggdrasil_wood": 8}
	p.required_station = &"workbench"
	p.provides_station = &"black_forge"
	p.color = Color(0.28, 0.22, 0.34)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"wood_chest"
	p.display_name = "Wooden Chest"
	p.category = BuildPieceData.PieceCategory.FURNITURE
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(1.2, 0.75, 0.75)
	p.cost = {&"wood": 10}
	p.required_station = &"workbench"
	p.is_chest = true
	p.color = Color(0.52, 0.34, 0.18)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"cauldron"
	p.display_name = "Cauldron"
	p.category = BuildPieceData.PieceCategory.CRAFTING
	p.material_tier = BuildPieceData.MaterialTier.STONE
	p.size = Vector3(1.1, 0.9, 1.1)
	p.cost = {&"wood": 6, &"stone": 6, &"tin_ore": 4}
	p.required_station = &"workbench"
	p.provides_station = &"cauldron"
	p.color = Color(0.28, 0.28, 0.32)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"artisan_table"
	p.display_name = "Artisan Table"
	p.category = BuildPieceData.PieceCategory.CRAFTING
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(1.8, 1.1, 1.2)
	p.cost = {&"wood": 10, &"dragon_tear": 2}
	p.required_station = &"workbench"
	p.provides_station = &"artisan_table"
	p.color = Color(0.46, 0.62, 0.72)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"portal"
	p.display_name = "Runic Portal"
	p.category = BuildPieceData.PieceCategory.FURNITURE
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(2.2, 2.8, 0.5)
	p.cost = {&"wood": 12, &"core_wood": 6}
	p.required_station = &"workbench"
	p.is_portal = true
	p.color = Color(0.95, 0.45, 0.16)
	_add_piece(p)

	# --- VESSELS (Raft, Karve, Longship, Drakkar) ---
	for ship_def: Dictionary in [
		{"id": &"ship_raft", "name": "Raft", "size": Vector3(2.8, 0.5, 3.8), "cost": {&"wood": 20, &"leather_scraps": 6}, "col": Color(0.60, 0.44, 0.25), "type": &"raft"},
		{"id": &"ship_karve", "name": "Karve", "size": Vector3(3.0, 1.0, 6.2), "cost": {&"wood": 30, &"bronze": 4, &"deer_hide": 8}, "col": Color(0.68, 0.46, 0.24), "type": &"karve"},
		{"id": &"ship_longship", "name": "Longship", "size": Vector3(3.8, 1.4, 11.0), "cost": {&"wood": 40, &"iron": 10, &"deer_hide": 10}, "col": Color(0.52, 0.32, 0.18), "type": &"longship"},
		{"id": &"ship_drakkar", "name": "Drakkar", "size": Vector3(4.8, 1.8, 14.5), "cost": {&"ashwood": 50, &"flametal": 12}, "col": Color(0.32, 0.22, 0.22), "type": &"drakkar"},
	]:
		p = BuildPieceData.new()
		p.id = ship_def["id"]
		p.display_name = ship_def["name"]
		p.category = BuildPieceData.PieceCategory.SHIP
		p.size = ship_def["size"]
		p.cost = ship_def["cost"]
		p.required_station = &"workbench"
		p.is_ship = true
		p.ship_type = ship_def["type"]
		p.color = ship_def["col"]
		_add_piece(p)


func _populate_bosses() -> void:
	var defs: Array[Dictionary] = [
		{
			"id": &"eikthyr", "order": 1, "name": "Eikthyr", "title": "The Storm Stag", "biome": 0,
			"offering": &"deer_trophy", "count": 2, "key": &"hard_antler", "trophy": &"trophy_eikthyr",
			"power": "Eikthyr's Stride", "power_desc": "-60% Sprint & Jump stamina cost",
			"hp": 500.0, "dmg": 18.0, "dtype": DamageData.DamageType.LIGHTNING, "weak": DamageData.DamageType.PIERCE, "resist": DamageData.DamageType.LIGHTNING,
			"scale": 2.3, "col": Color(0.85, 0.24, 0.20),
		},
		{
			"id": &"the_elder", "order": 2, "name": "The Elder", "title": "Warden of the Black Forest", "biome": 1,
			"offering": &"ancient_seed", "count": 3, "key": &"swamp_key", "trophy": &"trophy_elder",
			"power": "Elder's Timber", "power_desc": "+60% Wood-chopping speed",
			"hp": 1800.0, "dmg": 34.0, "dtype": DamageData.DamageType.PIERCE, "weak": DamageData.DamageType.FIRE, "resist": DamageData.DamageType.POISON,
			"scale": 3.4, "col": Color(0.28, 0.65, 0.24),
		},
		{
			"id": &"bonemass", "order": 3, "name": "Bonemass", "title": "Scourge of the Swamps", "biome": 2,
			"offering": &"withered_bone", "count": 10, "key": &"wishbone", "trophy": &"trophy_bonemass",
			"power": "Bonemass Ward", "power_desc": "Resistance to Blunt, Slash, and Pierce damage",
			"hp": 3200.0, "dmg": 48.0, "dtype": DamageData.DamageType.POISON, "weak": DamageData.DamageType.BLUNT, "resist": DamageData.DamageType.PIERCE | DamageData.DamageType.POISON,
			"scale": 3.6, "col": Color(0.45, 0.72, 0.25),
		},
		{
			"id": &"moder", "order": 4, "name": "Moder", "title": "Mother of Tears", "biome": 3,
			"offering": &"dragon_egg", "count": 3, "key": &"dragon_tear", "trophy": &"trophy_moder",
			"power": "Moder's Tailwind", "power_desc": "Guaranteed tailwind while sailing",
			"hp": 4500.0, "dmg": 62.0, "dtype": DamageData.DamageType.FROST, "weak": DamageData.DamageType.FIRE, "resist": DamageData.DamageType.FROST,
			"scale": 3.8, "col": Color(0.60, 0.85, 0.98),
		},
		{
			"id": &"yagluth", "order": 5, "name": "Yagluth", "title": "Fallen King of the Plains", "biome": 4,
			"offering": &"fuling_totem", "count": 5, "key": &"torn_spirit", "trophy": &"trophy_yagluth",
			"power": "Yagluth's Aegis", "power_desc": "Resistance to Fire, Frost, and Lightning",
			"hp": 6000.0, "dmg": 78.0, "dtype": DamageData.DamageType.FIRE, "weak": DamageData.DamageType.SPIRIT, "resist": DamageData.DamageType.PIERCE | DamageData.DamageType.FIRE,
			"scale": 4.0, "col": Color(0.58, 0.22, 0.82),
		},
		{
			"id": &"the_queen", "order": 6, "name": "The Queen", "title": "Broodmother of the Mistlands", "biome": 6,
			"offering": &"sealbreaker", "count": 1, "key": &"queen_drop", "trophy": &"trophy_queen",
			"power": "Queen's Insight", "power_desc": "Faster mining speed & +100% Eitr regen",
			"hp": 7800.0, "dmg": 92.0, "dtype": DamageData.DamageType.SLASH, "weak": DamageData.DamageType.FIRE, "resist": DamageData.DamageType.PIERCE,
			"scale": 4.2, "col": Color(0.85, 0.60, 0.22),
		},
		{
			"id": &"fader", "order": 7, "name": "Fader", "title": "Emerald Flame of Ashlands", "biome": 7,
			"offering": &"faders_bell", "count": 3, "key": &"ashlands_relic", "trophy": &"trophy_fader",
			"power": "Fader's Might", "power_desc": "+300 Carry Weight & +10% Movement Speed",
			"hp": 9600.0, "dmg": 110.0, "dtype": DamageData.DamageType.FIRE, "weak": DamageData.DamageType.SPIRIT, "resist": DamageData.DamageType.FIRE,
			"scale": 4.4, "col": Color(0.95, 0.34, 0.14),
		},
		{
			"id": &"frost_sovereign", "order": 8, "name": "The Frost Sovereign", "title": "Lord of the Deep North", "biome": 8,
			"offering": &"jotunn_heart", "count": 3, "key": &"crown_of_valheim", "trophy": &"trophy_frost_sovereign",
			"power": "Sovereign's Wrath", "power_desc": "Immunity to Freezing & +25% Melee/Magic Damage",
			"hp": 12000.0, "dmg": 130.0, "dtype": DamageData.DamageType.FROST, "weak": DamageData.DamageType.FIRE, "resist": DamageData.DamageType.FROST,
			"scale": 4.6, "col": Color(0.42, 0.88, 1.0),
		},
	]
	for d: Dictionary in defs:
		var b: BossData = BossData.new()
		b.id = d["id"]
		b.order_index = d["order"]
		b.display_name = d["name"]
		b.title = d["title"]
		b.biome_id = d["biome"]
		b.summoning_item_id = d["offering"]
		b.summoning_count = d["count"]
		b.key_drop_item_id = d["key"]
		b.trophy_item_id = d["trophy"]
		b.forsaken_power_name = d["power"]
		b.forsaken_power_desc = d["power_desc"]
		b.max_hp = d["hp"]
		b.attack_damage = d["dmg"]
		b.damage_type = d["dtype"]
		b.weak_type = d["weak"]
		b.resist_type = d["resist"]
		b.scale_multiplier = d["scale"]
		b.accent_color = d["col"]
		bosses[b.id] = b
		boss_order.append(b.id)
