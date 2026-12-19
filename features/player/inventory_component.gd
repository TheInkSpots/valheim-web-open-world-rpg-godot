class_name InventoryComponent
extends Node
## 32-slot Viking inventory (slots 0..7 are the 1-8 Hotbar), carry weight tracking,
## equipment slots, crafting & recipe auto-discovery, and portal metal-ore restriction check.

const TOTAL_SLOTS: int = 32
const HOTBAR_SIZE: int = 8
const BASE_CARRY_WEIGHT: float = 300.0

signal inventory_changed()
signal active_hotbar_changed(slot_index: int, item_data: ItemData)
signal equipment_changed()

var slots: Array = [] # Array of Dictionary {"id": StringName, "amount": int} or null
var active_hotbar_index: int = 0
var equipped_weapon: StringName = &""
var equipped_shield: StringName = &""
var equipped_helm: StringName = &""
var equipped_chest: StringName = &""
var equipped_legs: StringName = &""
var equipped_cape: StringName = &""
var discovered_recipes: Dictionary = {} # StringName -> true


func _ready() -> void:
	slots.resize(TOTAL_SLOTS)
	for i: int in range(TOTAL_SLOTS):
		slots[i] = null


func grant_starter_kit() -> void:
	add_item(&"stone_axe", 1)
	add_item(&"hammer", 1)
	add_item(&"club", 1)
	add_item(&"wood_shield", 1)
	add_item(&"crude_bow", 1)
	add_item(&"wood_arrow", 25)
	add_item(&"raspberry", 5)
	add_item(&"cooked_boar_meat", 3)
	add_item(&"rag_tunic", 1)
	add_item(&"wood", 16)
	add_item(&"stone", 6)
	equipped_chest = &"rag_tunic"
	equipped_shield = &"wood_shield"
	select_hotbar_slot(0)
	equipment_changed.emit()


func add_item(item_id: StringName, amount: int) -> bool:
	var item_data: ItemData = ItemDatabase.get_item(item_id)
	if item_data == null or amount <= 0:
		return false

	var remaining: int = amount
	# Stack into existing slots first
	for i: int in range(TOTAL_SLOTS):
		if slots[i] != null and slots[i]["id"] == item_id:
			var space: int = item_data.max_stack - int(slots[i]["amount"])
			if space > 0:
				var to_add: int = mini(space, remaining)
				slots[i]["amount"] = int(slots[i]["amount"]) + to_add
				remaining -= to_add
				if remaining <= 0:
					break

	# Fill empty slots
	if remaining > 0:
		for i: int in range(TOTAL_SLOTS):
			if slots[i] == null:
				var to_add: int = mini(item_data.max_stack, remaining)
				slots[i] = {"id": item_id, "amount": to_add}
				remaining -= to_add
				if remaining <= 0:
					break

	var added_any: bool = remaining < amount
	if added_any:
		_discover_recipes_for(item_id)
		inventory_changed.emit()
	return remaining == 0


func remove_item(item_id: StringName, amount: int) -> bool:
	if not has_item(item_id, amount):
		return false
	var remaining: int = amount
	for i: int in range(TOTAL_SLOTS - 1, -1, -1):
		if slots[i] != null and slots[i]["id"] == item_id:
			var take: int = mini(int(slots[i]["amount"]), remaining)
			slots[i]["amount"] = int(slots[i]["amount"]) - take
			remaining -= take
			if int(slots[i]["amount"]) <= 0:
				slots[i] = null
			if remaining <= 0:
				break
	inventory_changed.emit()
	return true


func get_item_count(item_id: StringName) -> int:
	var total: int = 0
	for slot: Variant in slots:
		if slot != null and slot["id"] == item_id:
			total += int(slot["amount"])
	return total


func has_item(item_id: StringName, amount: int = 1) -> bool:
	return get_item_count(item_id) >= amount


func get_total_weight() -> float:
	var w: float = 0.0
	for slot: Variant in slots:
		if slot != null:
			var data: ItemData = ItemDatabase.get_item(slot["id"])
			if data != null:
				w += data.weight * float(slot["amount"])
	return w


func is_encumbered(extra_carry: float = 0.0) -> bool:
	return get_total_weight() > (BASE_CARRY_WEIGHT + extra_carry)


func has_non_teleportable_ore() -> bool:
	for slot: Variant in slots:
		if slot != null:
			var data: ItemData = ItemDatabase.get_item(slot["id"])
			if data != null and data.is_metal_ore:
				return true
	return false


func select_hotbar_slot(index: int) -> void:
	active_hotbar_index = clampi(index, 0, HOTBAR_SIZE - 1)
	var item_data: ItemData = get_active_hotbar_item()
	if item_data != null:
		if item_data.is_weapon_or_tool():
			equipped_weapon = item_data.id
		elif item_data.category == ItemData.Category.SHIELD:
			equipped_shield = item_data.id
	else:
		equipped_weapon = &""
	active_hotbar_changed.emit(active_hotbar_index, item_data)
	equipment_changed.emit()


func get_active_hotbar_item() -> ItemData:
	var slot: Variant = slots[active_hotbar_index]
	if slot == null:
		return null
	return ItemDatabase.get_item(slot["id"])


func get_equipped_weapon_data() -> ItemData:
	var active: ItemData = get_active_hotbar_item()
	if active != null and active.is_weapon_or_tool():
		return active
	if equipped_weapon != &"" and has_item(equipped_weapon, 1):
		return ItemDatabase.get_item(equipped_weapon)
	return null


func get_equipped_shield_data() -> ItemData:
	if equipped_shield != &"" and has_item(equipped_shield, 1):
		return ItemDatabase.get_item(equipped_shield)
	return null


func get_total_armor() -> float:
	var total: float = 0.0
	for id: StringName in [equipped_helm, equipped_chest, equipped_legs, equipped_cape]:
		if id != &"" and has_item(id, 1):
			var data: ItemData = ItemDatabase.get_item(id)
			if data != null:
				total += data.armor_value
	return total


func has_frost_resist_gear() -> bool:
	for id: StringName in [equipped_helm, equipped_chest, equipped_legs, equipped_cape]:
		if id != &"" and has_item(id, 1):
			var data: ItemData = ItemDatabase.get_item(id)
			if data != null and data.frost_resist:
				return true
	return false


func use_slot(index: int, stats: SurvivalStatsComponent) -> bool:
	if index < 0 or index >= TOTAL_SLOTS or slots[index] == null:
		return false
	var item_id: StringName = slots[index]["id"]
	var data: ItemData = ItemDatabase.get_item(item_id)
	if data == null:
		return false

	if data.category == ItemData.Category.FOOD:
		if stats != null and stats.eat_food(data):
			remove_item(item_id, 1)
			return true
		return false

	match data.category:
		ItemData.Category.SHIELD:
			equipped_shield = item_id
			equipment_changed.emit()
			return true
		ItemData.Category.ARMOR_HELM:
			equipped_helm = item_id
			equipment_changed.emit()
			return true
		ItemData.Category.ARMOR_CHEST:
			equipped_chest = item_id
			equipment_changed.emit()
			return true
		ItemData.Category.ARMOR_LEGS:
			equipped_legs = item_id
			equipment_changed.emit()
			return true
		ItemData.Category.ARMOR_CAPE:
			equipped_cape = item_id
			equipment_changed.emit()
			return true
		_:
			if data.is_weapon_or_tool():
				equipped_weapon = item_id
				if index < HOTBAR_SIZE:
					select_hotbar_slot(index)
				else:
					equipment_changed.emit()
				return true
	return false


func can_fit_after_craft(recipe: RecipeData) -> bool:
	var res_data: ItemData = ItemDatabase.get_item(recipe.result_item_id)
	if res_data == null:
		return false
	var free_slots: int = 0
	var stack_space: int = 0
	for slot: Variant in slots:
		if slot == null:
			free_slots += 1
			continue
		var sid: StringName = slot["id"]
		var amt: int = int(slot["amount"]) - int(recipe.ingredients.get(sid, 0))
		if amt <= 0:
			free_slots += 1
		elif sid == recipe.result_item_id:
			stack_space += maxi(0, res_data.max_stack - amt)
	return (stack_space + free_slots * res_data.max_stack) >= recipe.result_amount


func can_craft(recipe: RecipeData, nearby_stations: Array[StringName]) -> bool:
	if recipe == null:
		return false
	if recipe.required_station != &"" and not nearby_stations.has(recipe.required_station):
		return false
	for mat_id: StringName in recipe.ingredients.keys():
		if not has_item(mat_id, int(recipe.ingredients[mat_id])):
			return false
	return can_fit_after_craft(recipe)


func drop_slot(index: int, drop_pos: Vector3) -> bool:
	if index < 0 or index >= TOTAL_SLOTS or slots[index] == null:
		return false
	var item_id: StringName = slots[index]["id"]
	var amt: int = int(slots[index]["amount"])
	slots[index] = null
	if not has_item(item_id, 1):
		if equipped_weapon == item_id:
			equipped_weapon = &""
		if equipped_shield == item_id:
			equipped_shield = &""
		if equipped_helm == item_id:
			equipped_helm = &""
		if equipped_chest == item_id:
			equipped_chest = &""
		if equipped_legs == item_id:
			equipped_legs = &""
		if equipped_cape == item_id:
			equipped_cape = &""
	var tree: SceneTree = get_tree()
	if tree != null:
		LootPickup.spawn_synced(tree, item_id, amt, drop_pos, "", true)
	inventory_changed.emit()
	equipment_changed.emit()
	return true


func craft_recipe(recipe: RecipeData, nearby_stations: Array[StringName]) -> bool:
	if not can_craft(recipe, nearby_stations):
		if recipe != null and not can_fit_after_craft(recipe):
			EventBus.notification_posted.emit("Inventory full — make room before crafting!", Color(0.95, 0.50, 0.25))
		return false
	for mat_id: StringName in recipe.ingredients.keys():
		remove_item(mat_id, int(recipe.ingredients[mat_id]))
	add_item(recipe.result_item_id, recipe.result_amount)
	ProceduralAudio.play_sfx(&"build_place", -6.0)
	var res_data: ItemData = ItemDatabase.get_item(recipe.result_item_id)
	if res_data != null:
		EventBus.notification_posted.emit("Crafted %s x%d" % [res_data.display_name, recipe.result_amount], Color(0.65, 0.92, 0.58))
	return true


func extract_all_items_for_gravestone() -> Array[Dictionary]:
	var dropped: Array[Dictionary] = []
	for i: int in range(TOTAL_SLOTS):
		if slots[i] != null:
			dropped.append({"id": slots[i]["id"], "amount": int(slots[i]["amount"])})
			slots[i] = null
	equipped_weapon = &""
	equipped_shield = &""
	equipped_helm = &""
	equipped_chest = &""
	equipped_legs = &""
	equipped_cape = &""
	inventory_changed.emit()
	equipment_changed.emit()
	return dropped


func _discover_recipes_for(item_id: StringName) -> void:
	for r: RecipeData in ItemDatabase.recipes:
		if r.unlock_material == item_id and not discovered_recipes.has(r.id):
			discovered_recipes[r.id] = true
			var res: ItemData = ItemDatabase.get_item(r.result_item_id)
			if res != null:
				EventBus.notification_posted.emit("New recipe unlocked: %s" % res.display_name, Color(0.95, 0.85, 0.40))


func serialize() -> Dictionary:
	var out_slots: Array = []
	for slot: Variant in slots:
		if slot == null:
			out_slots.append(null)
		else:
			out_slots.append({"id": String(slot["id"]), "amount": int(slot["amount"])})
	return {
		"slots": out_slots,
		"active_hotbar": active_hotbar_index,
		"weapon": String(equipped_weapon),
		"shield": String(equipped_shield),
		"helm": String(equipped_helm),
		"chest": String(equipped_chest),
		"legs": String(equipped_legs),
		"cape": String(equipped_cape),
		"discovered": discovered_recipes.keys().map(func(k: StringName) -> String: return String(k)),
	}


func deserialize(data: Dictionary) -> void:
	var in_slots: Array = data.get("slots", [])
	for i: int in range(TOTAL_SLOTS):
		if i < in_slots.size() and in_slots[i] is Dictionary:
			slots[i] = {"id": StringName(in_slots[i]["id"]), "amount": int(in_slots[i]["amount"])}
		else:
			slots[i] = null
	equipped_weapon = StringName(data.get("weapon", ""))
	equipped_shield = StringName(data.get("shield", ""))
	equipped_helm = StringName(data.get("helm", ""))
	equipped_chest = StringName(data.get("chest", ""))
	equipped_legs = StringName(data.get("legs", ""))
	equipped_cape = StringName(data.get("cape", ""))
	discovered_recipes.clear()
	for rec: Variant in data.get("discovered", []):
		discovered_recipes[StringName(rec)] = true
	select_hotbar_slot(int(data.get("active_hotbar", 0)))
	inventory_changed.emit()
	equipment_changed.emit()
