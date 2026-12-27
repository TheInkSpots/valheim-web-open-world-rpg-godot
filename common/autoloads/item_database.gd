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
	_assign_item_metadata()
	_populate_recipes()
	_populate_build_pieces()
	_populate_bosses()


func _assign_item_metadata() -> void:
	var emoji_map: Dictionary = {
		&"wood": "🪵", &"stone": "🪨", &"flint": "🔺", &"leather_scraps": "🟫", &"deer_hide": "🦌",
		&"resin": "💧", &"deer_trophy": "🏆", &"core_wood": "🌲", &"copper_ore": "🥉", &"tin_ore": "⬜",
		&"copper": "🟧", &"tin": "🔩", &"bronze": "🟡", &"ancient_seed": "🌱", &"iron_scrap": "⛓️",
		&"iron": "🧱", &"ancient_bark": "🌿", &"withered_bone": "🦴", &"silver_ore": "🪨", &"silver": "⚪",
		&"wolf_pelt": "🐺", &"dragon_egg": "🥚", &"black_metal_scrap": "🟩", &"black_metal": "💎",
		&"fuling_totem": "🗿", &"chitin": "🐚", &"black_marble": "⬛", &"yggdrasil_wood": "🌳",
		&"refined_eitr": "🔮", &"sealbreaker": "🗝️", &"flametal_ore": "🌋", &"flametal": "🔥",
		&"ashwood": "🪵", &"faders_bell": "🔔", &"frost_alloy": "❄️", &"jotunn_heart": "💙",
		&"coal": "🔥", &"surtling_core": "☄️", &"flax": "🌾", &"linen_thread": "🧵",
		&"barley": "🌾", &"barley_flour": "🥖", &"wood_arrow": "🏹", &"bone_bolt": "➹",
		&"raw_meat": "🥩", &"raw_deer_meat": "🥩", &"raw_wolf_meat": "🥩", &"raw_lox_meat": "🥩",
		&"raspberry": "🍓", &"honey": "🍯", &"cooked_boar_meat": "🍖",
		&"cooked_deer_meat": "🥩", &"grilled_neck_tail": "🍖", &"cooked_wolf_meat": "🍖", &"cooked_lox_meat": "🥩",
		&"boar_jerky": "🍖", &"deer_stew": "🍲", &"wolf_skewer": "🍢",
		&"queens_jam": "🫙", &"sausages": "🌭", &"lox_meat_pie": "🥧",
		&"cloudberry": "🫐", &"seeker_aspic": "🍮", &"stuffed_mushroom": "🍄", &"poison_resist_mead": "🧪",
		&"hammer": "🔨", &"torch": "🔥", &"stone_axe": "🪓", &"stone_pickaxe": "⛏️", &"club": "🏏", &"flint_spear": "🔱", &"flint_knife": "🗡️",
		&"antler_pickaxe": "⛏️", &"bronze_sword": "⚔️", &"bronze_axe": "🪓", &"bronze_atgeir": "🔱",
		&"iron_mace": "🔨", &"silver_sword": "⚔️", &"blackmetal_sword": "⚔️", &"crude_bow": "🏹",
		&"finewood_bow": "🏹", &"arbalest": "🏹", &"staff_of_embers": "🔥", &"staff_of_frost": "❄️",
		&"staff_of_protection": "🛡️", &"wood_shield": "🛡️", &"bronze_buckler": "🛡️",
		&"iron_buckler": "🛡️", &"silver_shield": "🛡️", &"rag_tunic": "👕", &"leather_tunic": "🧥",
		&"leather_helm": "🪖", &"bronze_cuirass": "🦺", &"wolf_fur_cape": "🧣",
		&"hard_antler": "🦌", &"swamp_key": "🗝️", &"wishbone": "🦴", &"dragon_tear": "💧",
		&"torn_spirit": "👻", &"queen_drop": "👑", &"ashlands_relic": "🏺", &"crown_of_valheim": "👑",
		&"wisplight": "✨",
		&"queen_bee": "🐝", &"red_mushroom": "🍄", &"blueberry": "🫐", &"carrot": "🥕",
		&"turnip": "🥔", &"onion": "🧅", &"neck_tail": "🦎",
		&"butcher_knife": "🔪", &"lox_saddle": "🐴", &"dead_raiser": "💀",
		&"coins": "🪙", &"amber": "🟠", &"amber_pearl": "🟡", &"ruby": "♦️",
		&"feathers": "🪶", &"fine_wood": "🪵", &"chain": "⛓️", &"entrails": "🥩",
		&"obsidian": "⬛", &"yellow_mushroom": "🍄", &"bronze_nails": "🔩",
		&"flint_arrow": "🏹", &"frost_arrow": "🏹", &"needle": "📌",
		&"turnip_seeds": "🌱", &"onion_seeds": "🌱",
	}
	for id_var: Variant in items.keys():
		var id: StringName = id_var as StringName
		var it: ItemData = items[id]
		if emoji_map.has(id):
			it.emoji_icon = String(emoji_map[id])
		elif it.category == ItemData.Category.TROPHY:
			it.emoji_icon = "🏆"
		if id == &"wood_arrow" or id == &"bone_bolt" or id == &"flint_arrow" or id == &"frost_arrow":
			it.is_ammo = true
		if id == &"wishbone" or id == &"wisplight":
			it.is_accessory = true
		if it.is_equippable() and not it.is_ammo and not it.is_accessory:
			it.max_durability = 100.0 + float(it.tier - 1) * 35.0
			if it.tier >= 6:
				it.repair_station = &"black_forge"
			elif it.tier >= 2 and id != &"antler_pickaxe" and id != &"finewood_bow" and id != &"wolf_fur_cape":
				it.repair_station = &"forge"
			else:
				it.repair_station = &"workbench"
			it.repair_level = 1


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
	_mat(&"flint_arrow", "Flint Arrow", "Sharp flint-tipped arrows.", Color(0.78, 0.77, 0.74), 0.1, 1)
	_mat(&"frost_arrow", "Frost Arrow", "Glacial arrows chilled with obsidian and freeze glands.", Color(0.56, 0.86, 1.0), 0.1, 4)
	_mat(&"coins", "Gold Coins", "Stamped Norse trade coins found in ruins and chests.", Color(0.95, 0.78, 0.24), 0.05, 1)
	_mat(&"amber", "Amber", "Fossilized golden resin prized by traders.", Color(0.90, 0.58, 0.18), 0.1, 1)
	_mat(&"amber_pearl", "Amber Pearl", "Smooth sea-worn amber sphere.", Color(0.96, 0.72, 0.26), 0.1, 2)
	_mat(&"ruby", "Ruby", "Cut crimson gemstone from ancient vaults.", Color(0.86, 0.16, 0.26), 0.1, 2)
	_mat(&"feathers", "Feathers", "Light fletching feathers for arrows.", Color(0.88, 0.86, 0.82), 0.1, 1)
	_mat(&"fine_wood", "Fine Wood", "Dense pale hardwood salvaged from wrecks and birch.", Color(0.76, 0.64, 0.44), 2.0, 2)
	_mat(&"chain", "Chain", "Forged iron links scavenged from Sunken Crypts.", Color(0.46, 0.48, 0.52), 2.0, 3)
	_mat(&"entrails", "Entrails", "Grisly sausage casing dropped by Draugr.", Color(0.68, 0.34, 0.32), 0.5, 3)
	_mat(&"obsidian", "Obsidian", "Volcanic black glass quarried on high peaks.", Color(0.18, 0.18, 0.24), 2.0, 4)
	_mat(&"bronze_nails", "Bronze Nails", "Sturdy fasteners used in ships and outpost carpentry.", Color(0.86, 0.64, 0.28), 0.5, 2)
	_mat(&"needle", "Needle", "Razor-sharp Plains chiten needle.", Color(0.28, 0.26, 0.24), 0.2, 5)
	_mat(&"turnip_seeds", "Turnip Seeds", "Hard swamp root seeds ready to cultivate.", Color(0.72, 0.68, 0.42), 0.1, 3)
	_mat(&"onion_seeds", "Onion Seeds", "Crisp alpine bulb seeds found in Mountain Keeps.", Color(0.88, 0.82, 0.62), 0.1, 4)
	_food(&"yellow_mushroom", "Yellow Mushroom", "Glowing subterranean fungus (+Stamina).", 10.0, 25.0, 0.0, 1.0, 600.0, Color(0.96, 0.86, 0.28), 2)
	_mat(&"raw_meat", "Raw Boar Meat", "Fresh hunted meat. Cook on a Cooking Station or Cauldron.", Color(0.82, 0.24, 0.22), 1.0, 1)
	_mat(&"raw_deer_meat", "Raw Deer Meat", "Fresh venison. Grill on a Cooking Station or cook in a Cauldron.", Color(0.76, 0.22, 0.24), 1.0, 1)
	_mat(&"raw_wolf_meat", "Raw Wolf Meat", "Lean mountain meat. Grill on a Cooking Station or cook in a Cauldron.", Color(0.66, 0.24, 0.28), 1.0, 4)
	_mat(&"raw_lox_meat", "Raw Lox Meat", "Prime Plains cut. Grill on a Cooking Station or bake into Lox Meat Pie.", Color(0.74, 0.28, 0.18), 2.0, 5)
	_key(&"wisplight", "Wisplight", "Dispels Mistlands fog around you.", Color(0.70, 0.92, 1.0), 5)
	_mat(&"coal", "Coal", "Fuel for Smelters and Blast Furnaces.", Color(0.22, 0.22, 0.24), 1.0, 2)
	_mat(&"surtling_core", "Surtling Core", "Fiery core used to build Kilns and Smelters.", Color(0.98, 0.36, 0.12), 1.0, 2)
	_mat(&"copper", "Copper Bar", "Refined copper ingot from a Smelter.", Color(0.88, 0.52, 0.26), 10.0, 2, true)
	_mat(&"tin", "Tin Bar", "Refined tin ingot from a Smelter.", Color(0.82, 0.84, 0.88), 8.0, 2, true)
	_mat(&"silver_ore", "Silver Ore", "Unrefined silver vein ore (smelt in Smelter).", Color(0.74, 0.80, 0.88), 12.0, 4, true)
	_mat(&"black_metal_scrap", "Black Metal Scrap", "Fuling scrap (refine in Blast Furnace).", Color(0.32, 0.56, 0.38), 12.0, 5, true)
	_mat(&"flametal_ore", "Flametal Ore", "Volcanic ore (refine in Blast Furnace).", Color(0.86, 0.30, 0.14), 12.0, 7, true)
	_mat(&"flax", "Flax", "Plains fiber (spin into Linen Thread).", Color(0.86, 0.80, 0.42), 0.2, 5)
	_mat(&"linen_thread", "Linen Thread", "Woven thread spun on a Spinning Wheel.", Color(0.92, 0.90, 0.78), 0.2, 5)
	_mat(&"barley", "Barley", "Plains grain (grind in Windmill).", Color(0.88, 0.74, 0.30), 0.2, 5)
	_mat(&"barley_flour", "Barley Flour", "Milled flour for late-game feasts.", Color(0.96, 0.92, 0.76), 0.2, 5)
	_mat(&"queen_bee", "Queen Bee", "Used to craft a Beehive (Workbench).", Color(0.96, 0.78, 0.16), 0.5, 1)
	_mat(&"lox_saddle", "Lox Saddle", "Equips a tamed Lox for riding.", Color(0.58, 0.36, 0.20), 8.0, 5)
	items[&"lox_saddle"].max_stack = 1
	_food(&"poison_resist_mead", "Poison Resist Mead", "Grants 5m resistance to Swamp poison.", 10.0, 10.0, 0.0, 1.0, 300.0, Color(0.42, 0.92, 0.46), 3)
	_food(&"red_mushroom", "Red Mushroom", "Forest cap (+HP/Stam; Boar food).", 15.0, 15.0, 0.0, 1.0, 900.0, Color(0.86, 0.22, 0.18), 1)
	_food(&"blueberry", "Blueberries", "Black Forest berries (+Stamina; Boar food).", 8.0, 25.0, 0.0, 1.0, 600.0, Color(0.24, 0.42, 0.88), 2)
	_food(&"carrot", "Carrot", "Crisp garden root (+Stamina; Boar food).", 10.0, 32.0, 0.0, 1.0, 900.0, Color(0.95, 0.52, 0.16), 2)
	_food(&"turnip", "Turnip", "Swamp root crop (+HP/Stam; Boar food).", 18.0, 18.0, 0.0, 1.0, 900.0, Color(0.86, 0.76, 0.58), 3)
	_food(&"onion", "Onion", "Mountain bulb (+Stamina; Boar food).", 13.0, 40.0, 0.0, 1.0, 900.0, Color(0.92, 0.84, 0.66), 4)
	_mat(&"neck_tail", "Raw Neck Tail", "Raw amphibian tail. Grill on a Cooking Station (also Wolf food).", Color(0.32, 0.62, 0.34), 0.5, 1)

	# --- 3-SLOT FOODS (Health, Stamina, Eitr Archetypes) ---
	_food(&"raspberry", "Raspberries", "Sweet Meadows berries (+Stamina).", 7.0, 20.0, 0.0, 1.0, 600.0, Color(0.88, 0.18, 0.28), 1)
	_food(&"honey", "Honey", "Golden Meadows nectar (+Stamina, high regen).", 8.0, 35.0, 0.0, 3.0, 900.0, Color(0.95, 0.76, 0.15), 1)
	_food(&"cooked_boar_meat", "Cooked Boar Meat", "Savory grilled meat (+Health).", 30.0, 10.0, 0.0, 2.0, 1200.0, Color(0.75, 0.34, 0.22), 1)
	_food(&"cooked_deer_meat", "Cooked Deer Meat", "Hearty venison (+Health).", 45.0, 15.0, 0.0, 2.5, 1200.0, Color(0.68, 0.25, 0.18), 1)
	_food(&"grilled_neck_tail", "Grilled Neck Tail", "Crisp roasted tail (+Health).", 25.0, 8.0, 0.0, 2.0, 1200.0, Color(0.78, 0.48, 0.22), 1)
	_food(&"cooked_wolf_meat", "Cooked Wolf Meat", "Savory alpine roast (+Health).", 50.0, 18.0, 0.0, 3.0, 1500.0, Color(0.62, 0.28, 0.20), 4)
	_food(&"cooked_lox_meat", "Cooked Lox Meat", "Thick seared Plains steak (+Health).", 65.0, 22.0, 0.0, 4.0, 1800.0, Color(0.72, 0.36, 0.18), 5)
	_food(&"boar_jerky", "Boar Jerky", "Honey-cured travel rations (+Balanced).", 25.0, 25.0, 0.0, 2.0, 1800.0, Color(0.72, 0.30, 0.22), 1)
	_food(&"deer_stew", "Deer Stew", "Hearty forest venison stew (+Health).", 45.0, 15.0, 0.0, 3.0, 1500.0, Color(0.78, 0.42, 0.22), 2)
	_food(&"wolf_skewer", "Wolf Skewer", "Spiced mountain skewer (+Health).", 65.0, 21.0, 0.0, 3.5, 1500.0, Color(0.84, 0.50, 0.24), 4)
	_food(&"queens_jam", "Queen's Jam", "Berry preserve (+Stamina).", 14.0, 40.0, 0.0, 2.0, 1200.0, Color(0.62, 0.20, 0.58), 2)
	_food(&"sausages", "Sausages", "Swamp-tier hearty rations (+Health).", 55.0, 18.0, 0.0, 3.0, 1500.0, Color(0.78, 0.42, 0.32), 3)
	_food(&"lox_meat_pie", "Lox Meat Pie", "Plains feast (+Health).", 75.0, 24.0, 0.0, 4.0, 1800.0, Color(0.85, 0.62, 0.28), 5)
	_food(&"cloudberry", "Cloudberries", "Plains stamina berries (+Stamina).", 15.0, 45.0, 0.0, 2.0, 900.0, Color(0.95, 0.68, 0.20), 5)
	_food(&"seeker_aspic", "Seeker Aspic", "Mistlands delicacy (+Eitr for Magic!).", 28.0, 14.0, 85.0, 3.0, 1500.0, Color(0.68, 0.28, 0.92), 6)
	_food(&"stuffed_mushroom", "Stuffed Mushroom", "Mage food (+Eitr).", 25.0, 12.0, 75.0, 3.0, 1500.0, Color(0.55, 0.35, 0.88), 6)

	# --- TOOLS & WEAPONS ---
	_weapon(&"hammer", "Hammer", ItemData.Category.TOOL, 8.0, DamageData.DamageType.BLUNT, &"clubs", 6.0, 1.0, 2.4, Color(0.72, 0.55, 0.38), 1, 0.0, false, false, true)
	_weapon(&"torch", "Torch", ItemData.Category.TOOL, 6.0, DamageData.DamageType.FIRE | DamageData.DamageType.BLUNT, &"clubs", 6.0, 1.15, 2.3, Color(1.0, 0.62, 0.18), 1)
	_weapon(&"stone_axe", "Stone Axe", ItemData.Category.WEAPON_1H, 16.0, DamageData.DamageType.SLASH, &"axes", 8.0, 1.0, 2.5, Color(0.65, 0.66, 0.68), 1, 0.0, true, false)
	_weapon(&"stone_pickaxe", "Stone Pickaxe", ItemData.Category.TOOL, 12.0, DamageData.DamageType.PIERCE, &"pickaxes", 9.0, 0.95, 2.5, Color(0.62, 0.64, 0.68), 1, 0.0, false, true)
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
	_weapon(&"butcher_knife", "Butcher Knife", ItemData.Category.WEAPON_1H, 10.0, DamageData.DamageType.SLASH, &"knives", 5.0, 1.4, 2.1, Color(0.76, 0.78, 0.82), 2)
	_weapon(&"dead_raiser", "Dead Raiser", ItemData.Category.STAFF_BLOOD, 0.0, DamageData.DamageType.SPIRIT, &"blood_magic", 6.0, 0.7, 12.0, Color(0.48, 0.18, 0.64), 6, 100.0)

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


func _add_recipe(id: StringName, res_id: StringName, amt: int, station: StringName, ing: Dictionary, unlock: StringName, req_lv: int = 1) -> void:
	var r: RecipeData = RecipeData.new()
	r.id = id
	r.result_item_id = res_id
	r.result_amount = amt
	r.required_station = station
	r.required_level = req_lv
	r.ingredients = ing
	r.unlock_material = unlock
	recipes.append(r)


func _populate_recipes() -> void:
	_add_recipe(&"rec_hammer", &"hammer", 1, &"", {&"wood": 3, &"stone": 2}, &"wood")
	_add_recipe(&"rec_torch", &"torch", 1, &"", {&"wood": 1, &"resin": 1}, &"wood")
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
	_add_recipe(&"rec_cooked_boar", &"cooked_boar_meat", 2, &"cauldron", {&"raw_meat": 2}, &"raw_meat")
	_add_recipe(&"rec_cooked_deer", &"cooked_deer_meat", 2, &"cauldron", {&"raw_deer_meat": 2}, &"raw_deer_meat")
	_add_recipe(&"rec_boar_jerky", &"boar_jerky", 2, &"cauldron", {&"raw_meat": 2, &"honey": 1}, &"raw_meat")
	_add_recipe(&"rec_deer_stew", &"deer_stew", 1, &"cauldron", {&"cooked_deer_meat": 1, &"blueberry": 1, &"carrot": 1}, &"cooked_deer_meat")
	_add_recipe(&"rec_wolf_skewer", &"wolf_skewer", 1, &"cauldron", {&"raw_wolf_meat": 1, &"red_mushroom": 2, &"onion": 1}, &"raw_wolf_meat", 2)
	_add_recipe(&"rec_queens_jam", &"queens_jam", 4, &"workbench", {&"raspberry": 6, &"honey": 2}, &"raspberry")
	_add_recipe(&"rec_bronze", &"bronze", 1, &"forge", {&"copper": 2, &"tin": 1}, &"copper")
	_add_recipe(&"rec_bronze_sword", &"bronze_sword", 1, &"forge", {&"wood": 2, &"bronze": 6, &"leather_scraps": 2}, &"bronze")
	_add_recipe(&"rec_bronze_axe", &"bronze_axe", 1, &"forge", {&"wood": 4, &"bronze": 6, &"leather_scraps": 2}, &"bronze")
	_add_recipe(&"rec_bronze_buckler", &"bronze_buckler", 1, &"forge", {&"wood": 4, &"bronze": 8}, &"bronze")
	_add_recipe(&"rec_bronze_atgeir", &"bronze_atgeir", 1, &"forge", {&"core_wood": 8, &"bronze": 8}, &"bronze", 2)
	_add_recipe(&"rec_iron_mace", &"iron_mace", 1, &"forge", {&"wood": 4, &"iron": 12, &"leather_scraps": 3}, &"iron", 2)
	_add_recipe(&"rec_iron_buckler", &"iron_buckler", 1, &"forge", {&"iron": 10, &"wood": 4}, &"iron")
	_add_recipe(&"rec_wolf_cape", &"wolf_fur_cape", 1, &"workbench", {&"wolf_pelt": 6, &"silver": 2}, &"wolf_pelt", 2)
	_add_recipe(&"rec_silver_sword", &"silver_sword", 1, &"forge", {&"wood": 2, &"silver": 16, &"iron": 4}, &"silver", 2)
	_add_recipe(&"rec_blackmetal_sword", &"blackmetal_sword", 1, &"forge", {&"wood": 2, &"black_metal": 16}, &"black_metal", 2)
	_add_recipe(&"rec_arbalest", &"arbalest", 1, &"black_forge", {&"yggdrasil_wood": 10, &"iron": 8}, &"yggdrasil_wood")
	_add_recipe(&"rec_staff_embers", &"staff_of_embers", 1, &"black_forge", {&"yggdrasil_wood": 12, &"refined_eitr": 10}, &"refined_eitr", 2)
	_add_recipe(&"rec_staff_frost", &"staff_of_frost", 1, &"black_forge", {&"yggdrasil_wood": 12, &"refined_eitr": 10}, &"refined_eitr")
	_add_recipe(&"rec_staff_protection", &"staff_of_protection", 1, &"black_forge", {&"yggdrasil_wood": 12, &"refined_eitr": 10}, &"refined_eitr")
	_add_recipe(&"rec_seeker_aspic", &"seeker_aspic", 2, &"cauldron", {&"refined_eitr": 2, &"honey": 2}, &"refined_eitr")
	_add_recipe(&"rec_sausages", &"sausages", 4, &"cauldron", {&"raw_meat": 2, &"withered_bone": 1}, &"withered_bone")
	_add_recipe(&"rec_lox_pie", &"lox_meat_pie", 2, &"cauldron", {&"raw_lox_meat": 2, &"barley_flour": 2}, &"barley_flour", 2)
	_add_recipe(&"rec_stuffed_mushroom", &"stuffed_mushroom", 2, &"cauldron", {&"refined_eitr": 2, &"raspberry": 4}, &"refined_eitr")
	_add_recipe(&"rec_poison_mead", &"poison_resist_mead", 2, &"cauldron", {&"honey": 2, &"coal": 2, &"raspberry": 4}, &"withered_bone")
	_add_recipe(&"rec_wisplight", &"wisplight", 1, &"artisan_table", {&"torn_spirit": 1, &"silver": 1}, &"torn_spirit")
	_add_recipe(&"rec_butcher_knife", &"butcher_knife", 1, &"forge", {&"tin": 4, &"wood": 2}, &"tin")
	_add_recipe(&"rec_lox_saddle", &"lox_saddle", 1, &"workbench", {&"leather_scraps": 10, &"linen_thread": 20, &"black_metal": 15}, &"linen_thread")
	_add_recipe(&"rec_stone_pickaxe", &"stone_pickaxe", 1, &"", {&"wood": 4, &"stone": 5}, &"wood")
	_add_recipe(&"rec_stone_pickaxe_wb", &"stone_pickaxe", 1, &"workbench", {&"wood": 4, &"stone": 5}, &"wood")
	_add_recipe(&"rec_dead_raiser", &"dead_raiser", 1, &"black_forge", {&"yggdrasil_wood": 10, &"withered_bone": 10, &"refined_eitr": 16}, &"refined_eitr")


const BUILD_PIECE_EMOJIS: Dictionary = {
	&"workbench": "🔨",
	&"wood_floor": "🪵",
	&"wood_floor_1x1": "🪵",
	&"wood_wall": "🪵",
	&"wood_half_wall": "🪵",
	&"wood_stair": "🪜",
	&"wood_ladder": "🪜",
	&"stone_stair": "🧱",
	&"wood_post": "🪵",
	&"wood_beam_h": "🪵",
	&"wood_beam_26": "🪵",
	&"wood_beam_45": "🪵",
	&"wood_pole_1m": "🪵",
	&"wood_pole_4m": "🪵",
	&"wood_roof": "🏠",
	&"wood_roof_26": "🏠",
	&"wood_roof_45": "🏠",
	&"core_wood_pole": "🪵",
	&"core_wood_beam_h": "🪵",
	&"core_wood_beam_26": "🪵",
	&"stone_wall": "🧱",
	&"wood_iron_beam": "🔩",
	&"wood_iron_beam_h": "🔩",
	&"wood_iron_beam_45": "🔩",
	&"black_marble_block": "🧱",
	&"cooking_station": "🍖",
	&"wood_door": "🚪",
	&"iron_gate": "🚪",
	&"darkwood_gate": "🚪",
	&"wood_window": "🪟",
	&"glass_window": "🪟",
	&"stone_arch_window": "🪟",
	&"campfire": "🔥",
	&"bed": "🛏️",
	&"deer_rug": "🦌",
	&"wood_table": "🪵",
	&"wood_bench": "🪑",
	&"forge": "⚒️",
	&"stonecutter": "🪨",
	&"black_forge": "⚒️",
	&"wood_chest": "📦",
	&"reinforced_chest": "🧰",
	&"blackmetal_chest": "🗄️",
	&"cauldron": "🍲",
	&"artisan_table": "📐",
	&"chopping_block": "🪓",
	&"tanning_rack": "🧥",
	&"forge_cooler": "💧",
	&"smiths_anvil": "⚒️",
	&"black_forge_cooler": "💧",
	&"spice_rack": "🍲",
	&"charcoal_kiln": "🏭",
	&"smelter": "🏭",
	&"blast_furnace": "🏭",
	&"spinning_wheel": "🧵",
	&"windmill": "🌬️",
	&"beehive": "🐝",
	&"portal": "🌀",
	&"ship_raft": "🛶",
	&"ship_karve": "⛵",
	&"ship_longship": "🚢",
	&"ship_drakkar": "🚢",
}


func _add_piece(p: BuildPieceData) -> void:
	if p.emoji_icon.is_empty():
		p.emoji_icon = String(BUILD_PIECE_EMOJIS.get(p.id, "🔨"))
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
	p.requires_roof = true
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
	p.id = &"wood_floor_1x1"
	p.display_name = "Wood Floor 1x1"
	p.category = BuildPieceData.PieceCategory.STRUCTURE
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(1.0, 0.2, 1.0)
	p.cost = {&"wood": 1}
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
	p.id = &"wood_half_wall"
	p.display_name = "Wood Half Wall"
	p.category = BuildPieceData.PieceCategory.STRUCTURE
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(2.0, 1.0, 0.24)
	p.cost = {&"wood": 1}
	p.required_station = &"workbench"
	p.color = Color(0.52, 0.35, 0.20)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"wood_stair"
	p.display_name = "Wood Stairs"
	p.category = BuildPieceData.PieceCategory.STRUCTURE
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(2.0, 2.0, 2.0)
	p.cost = {&"wood": 4}
	p.required_station = &"workbench"
	p.is_stair = true
	p.color = Color(0.54, 0.36, 0.20)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"wood_ladder"
	p.display_name = "Wood Ladder"
	p.category = BuildPieceData.PieceCategory.STRUCTURE
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(1.0, 2.0, 2.0)
	p.cost = {&"wood": 2}
	p.required_station = &"workbench"
	p.is_stair = true
	p.color = Color(0.50, 0.34, 0.18)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"stone_stair"
	p.display_name = "Stone Stairs"
	p.category = BuildPieceData.PieceCategory.STRUCTURE
	p.material_tier = BuildPieceData.MaterialTier.STONE
	p.size = Vector3(2.0, 2.0, 2.0)
	p.max_hp = 900.0
	p.cost = {&"stone": 8}
	p.required_station = &"stonecutter"
	p.is_stair = true
	p.color = Color(0.52, 0.54, 0.58)
	p.texture_key = &"stone"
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

	# Angled beams & poles
	for beam_def: Dictionary in [
		{"id": &"wood_beam_h", "name": "Wood Beam 2m (Horiz)", "tier": BuildPieceData.MaterialTier.WOOD, "hp": 200.0, "size": Vector3(2.0, 0.24, 0.24), "cost": {&"wood": 2}, "pitch": 0.0, "len": 0.0, "col": Color(0.48, 0.32, 0.17)},
		{"id": &"wood_beam_26", "name": "Wood Beam 26°", "tier": BuildPieceData.MaterialTier.WOOD, "hp": 200.0, "size": Vector3(2.0, 1.0, 0.24), "cost": {&"wood": 2}, "pitch": 26.565, "len": 2.24, "col": Color(0.50, 0.33, 0.18)},
		{"id": &"wood_beam_45", "name": "Wood Beam 45°", "tier": BuildPieceData.MaterialTier.WOOD, "hp": 200.0, "size": Vector3(2.0, 2.0, 0.24), "cost": {&"wood": 2}, "pitch": 45.0, "len": 2.83, "col": Color(0.50, 0.33, 0.18)},
		{"id": &"wood_pole_1m", "name": "Wood Pole 1m", "tier": BuildPieceData.MaterialTier.WOOD, "hp": 200.0, "size": Vector3(0.26, 1.0, 0.26), "cost": {&"wood": 1}, "pitch": 0.0, "len": 0.0, "col": Color(0.46, 0.30, 0.16)},
		{"id": &"wood_pole_4m", "name": "Wood Pole 4m", "tier": BuildPieceData.MaterialTier.WOOD, "hp": 200.0, "size": Vector3(0.28, 4.0, 0.28), "cost": {&"wood": 2}, "pitch": 0.0, "len": 0.0, "col": Color(0.46, 0.30, 0.16)},
		{"id": &"core_wood_beam_h", "name": "Log Beam 4m", "tier": BuildPieceData.MaterialTier.CORE_WOOD, "hp": 350.0, "size": Vector3(4.0, 0.30, 0.30), "cost": {&"core_wood": 2}, "pitch": 0.0, "len": 0.0, "col": Color(0.42, 0.25, 0.14)},
		{"id": &"core_wood_beam_26", "name": "Log Beam 26°", "tier": BuildPieceData.MaterialTier.CORE_WOOD, "hp": 350.0, "size": Vector3(3.6, 1.8, 0.30), "cost": {&"core_wood": 2}, "pitch": 26.565, "len": 4.02, "col": Color(0.42, 0.25, 0.14)},
		{"id": &"wood_iron_beam_h", "name": "Iron-Wood Beam (Horiz)", "tier": BuildPieceData.MaterialTier.WOOD_IRON, "hp": 1200.0, "size": Vector3(2.0, 0.32, 0.32), "cost": {&"wood": 2, &"iron": 1}, "pitch": 0.0, "len": 0.0, "col": Color(0.38, 0.35, 0.36)},
		{"id": &"wood_iron_beam_45", "name": "Iron-Wood Beam 45°", "tier": BuildPieceData.MaterialTier.WOOD_IRON, "hp": 1200.0, "size": Vector3(2.0, 2.0, 0.32), "cost": {&"wood": 2, &"iron": 1}, "pitch": 45.0, "len": 2.83, "col": Color(0.38, 0.35, 0.36)},
	]:
		p = BuildPieceData.new()
		p.id = beam_def["id"]
		p.display_name = String(beam_def["name"])
		p.category = BuildPieceData.PieceCategory.STRUCTURE
		p.material_tier = int(beam_def["tier"]) as BuildPieceData.MaterialTier
		p.max_hp = float(beam_def["hp"])
		p.size = beam_def["size"] as Vector3
		p.cost = beam_def["cost"] as Dictionary
		p.required_station = &"workbench"
		p.beam_pitch_deg = float(beam_def["pitch"])
		p.beam_length = float(beam_def["len"])
		p.color = beam_def["col"] as Color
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
	p.id = &"wood_roof_26"
	p.display_name = "Thatch Roof 26°"
	p.category = BuildPieceData.PieceCategory.ROOF
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(2.1, 1.0, 2.1)
	p.cost = {&"wood": 2}
	p.required_station = &"workbench"
	p.is_roof = true
	p.color = Color(0.68, 0.56, 0.30)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"wood_roof_45"
	p.display_name = "Thatch Roof 45°"
	p.category = BuildPieceData.PieceCategory.ROOF
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(2.1, 2.0, 2.1)
	p.cost = {&"wood": 2}
	p.required_station = &"workbench"
	p.is_roof = true
	p.color = Color(0.66, 0.54, 0.28)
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

	# --- DOORS & WINDOWS ---
	p = BuildPieceData.new()
	p.id = &"wood_door"
	p.display_name = "Wood Door"
	p.category = BuildPieceData.PieceCategory.STRUCTURE
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(2.0, 2.0, 0.24)
	p.max_hp = 200.0
	p.cost = {&"wood": 4}
	p.required_station = &"workbench"
	p.is_door = true
	p.color = Color(0.54, 0.36, 0.20)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"iron_gate"
	p.display_name = "Iron Gate"
	p.category = BuildPieceData.PieceCategory.STRUCTURE
	p.material_tier = BuildPieceData.MaterialTier.WOOD_IRON
	p.size = Vector3(2.0, 2.0, 0.24)
	p.max_hp = 800.0
	p.cost = {&"iron": 4, &"wood": 2}
	p.required_station = &"forge"
	p.is_door = true
	p.color = Color(0.32, 0.35, 0.40)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"darkwood_gate"
	p.display_name = "Carved Double Door"
	p.category = BuildPieceData.PieceCategory.STRUCTURE
	p.material_tier = BuildPieceData.MaterialTier.CORE_WOOD
	p.size = Vector3(2.4, 2.2, 0.28)
	p.max_hp = 500.0
	p.cost = {&"core_wood": 6, &"bronze": 2}
	p.required_station = &"workbench"
	p.is_door = true
	p.color = Color(0.36, 0.24, 0.14)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"wood_window"
	p.display_name = "Wood Window Wall"
	p.category = BuildPieceData.PieceCategory.STRUCTURE
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(2.0, 2.0, 0.24)
	p.max_hp = 180.0
	p.cost = {&"wood": 3}
	p.required_station = &"workbench"
	p.color = Color(0.56, 0.40, 0.24)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"glass_window"
	p.display_name = "Crystal Window Wall"
	p.category = BuildPieceData.PieceCategory.STRUCTURE
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(2.0, 2.0, 0.24)
	p.max_hp = 220.0
	p.cost = {&"wood": 2, &"resin": 4}
	p.required_station = &"workbench"
	p.color = Color(0.58, 0.78, 0.88)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"stone_arch_window"
	p.display_name = "Stone Arch Window"
	p.category = BuildPieceData.PieceCategory.STRUCTURE
	p.material_tier = BuildPieceData.MaterialTier.STONE
	p.size = Vector3(2.0, 2.0, 0.60)
	p.max_hp = 850.0
	p.cost = {&"stone": 5}
	p.required_station = &"stonecutter"
	p.color = Color(0.52, 0.54, 0.58)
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
	p.id = &"wood_table"
	p.display_name = "Wood Table"
	p.category = BuildPieceData.PieceCategory.FURNITURE
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(2.0, 0.82, 1.1)
	p.cost = {&"wood": 6}
	p.required_station = &"workbench"
	p.comfort_bonus = 1
	p.comfort_group = &"table"
	p.color = Color(0.56, 0.38, 0.22)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"wood_bench"
	p.display_name = "Wood Bench"
	p.category = BuildPieceData.PieceCategory.FURNITURE
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(1.8, 0.50, 0.55)
	p.cost = {&"wood": 4}
	p.required_station = &"workbench"
	p.comfort_bonus = 1
	p.comfort_group = &"bench"
	p.color = Color(0.52, 0.35, 0.20)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"forge"
	p.display_name = "Forge"
	p.category = BuildPieceData.PieceCategory.CRAFTING
	p.material_tier = BuildPieceData.MaterialTier.STONE
	p.size = Vector3(1.6, 1.2, 1.2)
	p.cost = {&"stone": 4, &"wood": 6, &"copper": 4}
	p.required_station = &"workbench"
	p.provides_station = &"forge"
	p.requires_roof = true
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
	p.requires_roof = true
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
	p.chest_slots = 10
	p.color = Color(0.52, 0.34, 0.18)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"reinforced_chest"
	p.display_name = "Iron-Reinforced Chest"
	p.category = BuildPieceData.PieceCategory.FURNITURE
	p.material_tier = BuildPieceData.MaterialTier.WOOD_IRON
	p.size = Vector3(1.4, 0.85, 0.85)
	p.max_hp = 500.0
	p.cost = {&"wood": 10, &"iron": 2}
	p.required_station = &"forge"
	p.is_chest = true
	p.chest_slots = 24
	p.color = Color(0.42, 0.34, 0.28)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"blackmetal_chest"
	p.display_name = "Blackmetal Chest"
	p.category = BuildPieceData.PieceCategory.FURNITURE
	p.material_tier = BuildPieceData.MaterialTier.BLACK_MARBLE
	p.size = Vector3(1.5, 0.90, 0.90)
	p.max_hp = 900.0
	p.cost = {&"wood": 10, &"black_metal": 6}
	p.required_station = &"artisan_table"
	p.is_chest = true
	p.chest_slots = 32
	p.color = Color(0.24, 0.34, 0.28)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"cauldron"
	p.display_name = "Cauldron"
	p.category = BuildPieceData.PieceCategory.CRAFTING
	p.material_tier = BuildPieceData.MaterialTier.STONE
	p.size = Vector3(1.1, 0.9, 1.1)
	p.cost = {&"wood": 6, &"stone": 6, &"tin": 4}
	p.required_station = &"workbench"
	p.provides_station = &"cauldron"
	p.requires_fire_below = true
	p.color = Color(0.28, 0.28, 0.32)
	_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"cooking_station"
	p.display_name = "Cooking Station"
	p.category = BuildPieceData.PieceCategory.CRAFTING
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(1.1, 0.9, 0.7)
	p.cost = {&"wood": 2}
	p.requires_fire_below = true
	p.is_cooking_station = true
	p.color = Color(0.58, 0.40, 0.22)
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
	p.requires_roof = true
	p.color = Color(0.46, 0.62, 0.72)
	_add_piece(p)

	# --- STATION UPGRADES (+1 Lv within 5m, unique by piece_id) ---
	for upg_def: Dictionary in [
		{"id": &"chopping_block", "name": "Chopping Block", "target": &"workbench", "req": &"workbench", "cost": {&"wood": 10, &"flint": 6}, "col": Color(0.62, 0.44, 0.24)},
		{"id": &"tanning_rack", "name": "Tanning Rack", "target": &"workbench", "req": &"workbench", "cost": {&"wood": 10, &"deer_hide": 4}, "col": Color(0.72, 0.54, 0.34)},
		{"id": &"forge_cooler", "name": "Forge Cooler", "target": &"forge", "req": &"forge", "cost": {&"wood": 10, &"copper": 4}, "col": Color(0.32, 0.48, 0.62)},
		{"id": &"smiths_anvil", "name": "Smith's Anvil", "target": &"forge", "req": &"forge", "cost": {&"iron": 10, &"wood": 4}, "col": Color(0.38, 0.40, 0.46)},
		{"id": &"black_forge_cooler", "name": "Black Forge Cooler", "target": &"black_forge", "req": &"black_forge", "cost": {&"iron": 6, &"black_marble": 6}, "col": Color(0.36, 0.26, 0.48)},
		{"id": &"spice_rack", "name": "Spice Rack", "target": &"cauldron", "req": &"cauldron", "cost": {&"wood": 6, &"honey": 4}, "col": Color(0.78, 0.56, 0.28)},
	]:
		p = BuildPieceData.new()
		p.id = upg_def["id"]
		p.display_name = upg_def["name"]
		p.category = BuildPieceData.PieceCategory.CRAFTING
		p.material_tier = BuildPieceData.MaterialTier.WOOD
		p.size = Vector3(1.0, 0.9, 0.8)
		p.cost = upg_def["cost"]
		p.required_station = upg_def["req"]
		p.is_station_upgrade = true
		p.upgrades_station = upg_def["target"]
		p.color = upg_def["col"]
		_add_piece(p)

	# --- DEDICATED PROCESSING QUEUES ---
	for proc_def: Dictionary in [
		{"id": &"charcoal_kiln", "name": "Charcoal Kiln", "req": &"workbench", "cost": {&"stone": 12, &"surtling_core": 2}, "sz": Vector3(1.8, 2.2, 1.8), "col": Color(0.42, 0.40, 0.38), "cfg": "res://data/processors/charcoal_kiln.tres"},
		{"id": &"smelter", "name": "Smelter", "req": &"workbench", "cost": {&"stone": 14, &"surtling_core": 2}, "sz": Vector3(2.0, 2.1, 2.0), "col": Color(0.48, 0.36, 0.32), "cfg": "res://data/processors/smelter.tres"},
		{"id": &"blast_furnace", "name": "Blast Furnace", "req": &"artisan_table", "cost": {&"stone": 16, &"iron": 8, &"surtling_core": 2}, "sz": Vector3(2.2, 2.6, 2.2), "col": Color(0.30, 0.32, 0.36), "cfg": "res://data/processors/blast_furnace.tres"},
		{"id": &"spinning_wheel", "name": "Spinning Wheel", "req": &"artisan_table", "cost": {&"wood": 12, &"iron": 4}, "sz": Vector3(1.4, 1.4, 1.0), "col": Color(0.68, 0.50, 0.28), "cfg": "res://data/processors/spinning_wheel.tres"},
		{"id": &"windmill", "name": "Windmill", "req": &"artisan_table", "cost": {&"stone": 16, &"wood": 20, &"iron": 8}, "sz": Vector3(2.4, 4.2, 2.4), "col": Color(0.76, 0.68, 0.54), "cfg": "res://data/processors/windmill.tres"},
	]:
		p = BuildPieceData.new()
		p.id = proc_def["id"]
		p.display_name = proc_def["name"]
		p.category = BuildPieceData.PieceCategory.CRAFTING
		p.material_tier = BuildPieceData.MaterialTier.STONE
		p.size = proc_def["sz"]
		p.cost = proc_def["cost"]
		p.required_station = proc_def["req"]
		p.is_processor = true
		p.processor_config_path = String(proc_def["cfg"])
		p.color = proc_def["col"]
		_add_piece(p)

	p = BuildPieceData.new()
	p.id = &"beehive"
	p.display_name = "Beehive"
	p.category = BuildPieceData.PieceCategory.CRAFTING
	p.material_tier = BuildPieceData.MaterialTier.WOOD
	p.size = Vector3(0.95, 1.15, 0.95)
	p.cost = {&"wood": 10, &"queen_bee": 1}
	p.required_station = &"workbench"
	p.is_beehive = true
	p.color = Color(0.92, 0.74, 0.24)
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
