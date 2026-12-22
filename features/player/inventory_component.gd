class_name InventoryComponent
extends Node
## 32-slot Viking inventory (slots 0..7 are the 1-8 Hotbar), carry weight tracking,
## 8 equipment slots (including Accessory & Ammo), per-item durability & quality stars,
## drag-and-drop swap/merge/split/sort, atomic crafting, free repair & upgrades,
## recipe auto-discovery, and portal metal-ore restriction check.

const TOTAL_SLOTS: int = 32
const HOTBAR_SIZE: int = 8
const BASE_CARRY_WEIGHT: float = 300.0
const MAX_QUALITY: int = 4

signal inventory_changed()
signal active_hotbar_changed(slot_index: int, item_data: ItemData)
signal equipment_changed()

var slots: Array = [] # Array of Dictionary {"id": StringName, "amount": int, "durability": float, "quality": int} or null
var active_hotbar_index: int = 0
var equipped_weapon: StringName = &""
var equipped_shield: StringName = &""
var equipped_helm: StringName = &""
var equipped_chest: StringName = &""
var equipped_legs: StringName = &""
var equipped_cape: StringName = &""
var equipped_accessory: StringName = &""
var equipped_ammo: StringName = &""
var discovered_recipes: Dictionary = {} # StringName -> true


func _ready() -> void:
	slots.resize(TOTAL_SLOTS)
	for i: int in range(TOTAL_SLOTS):
		slots[i] = null


func _make_slot(item_id: StringName, amount: int, quality: int = 1, durability_override: float = -1.0) -> Dictionary:
	var it: ItemData = ItemDatabase.get_item(item_id)
	var max_d: float = it.max_durability * (1.0 + float(quality - 1) * 0.25) if it != null else 0.0
	var dur: float = durability_override if durability_override >= 0.0 else max_d
	return {
		"id": item_id,
		"amount": amount,
		"durability": dur,
		"quality": clampi(quality, 1, MAX_QUALITY),
	}


func grant_starter_kit() -> void:
	for k_var: Variant in GameConfig.starter_items.keys():
		var item_id: StringName = StringName(String(k_var))
		var amt: int = int(GameConfig.starter_items[k_var])
		if amt > 0:
			add_item(item_id, amt)
	if has_item(&"rag_tunic", 1):
		equipped_chest = &"rag_tunic"
	if has_item(&"wood_shield", 1):
		equipped_shield = &"wood_shield"
	if has_item(&"wood_arrow", 1):
		equipped_ammo = &"wood_arrow"
	select_hotbar_slot(0)
	equipment_changed.emit()


func add_item(item_id: StringName, amount: int, quality: int = 1) -> bool:
	var item_data: ItemData = ItemDatabase.get_item(item_id)
	if item_data == null or amount <= 0:
		return false

	var remaining: int = amount
	if item_data.max_stack > 1:
		for i: int in range(TOTAL_SLOTS):
			if slots[i] != null and slots[i]["id"] == item_id:
				var space: int = item_data.max_stack - int(slots[i]["amount"])
				if space > 0:
					var to_add: int = mini(space, remaining)
					slots[i]["amount"] = int(slots[i]["amount"]) + to_add
					remaining -= to_add
					if remaining <= 0:
						break

	if remaining > 0:
		for i: int in range(TOTAL_SLOTS):
			if slots[i] == null:
				var to_add: int = mini(item_data.max_stack, remaining)
				slots[i] = _make_slot(item_id, to_add, quality)
				remaining -= to_add
				if remaining <= 0:
					break

	var added_any: bool = remaining < amount
	if added_any:
		_discover_recipes_for(item_id)
		if item_data.is_ammo and equipped_ammo == &"":
			equipped_ammo = item_id
		EventBus.task_event_triggered.emit(&"item_picked_up", item_id, amount - remaining)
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
	_cleanup_missing_equips()
	inventory_changed.emit()
	return true


func remove_from_slot(slot_idx: int, amount: int) -> int:
	if slot_idx < 0 or slot_idx >= TOTAL_SLOTS or slots[slot_idx] == null or amount <= 0:
		return 0
	var cur: int = int(slots[slot_idx]["amount"])
	var taken: int = mini(cur, amount)
	var rem: int = cur - taken
	if rem <= 0:
		slots[slot_idx] = null
	else:
		slots[slot_idx]["amount"] = rem
	_cleanup_missing_equips()
	inventory_changed.emit()
	if slot_idx == active_hotbar_index:
		active_hotbar_changed.emit(active_hotbar_index, get_active_hotbar_item())
	return taken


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


func find_slot_index_for_item(item_id: StringName) -> int:
	for i: int in range(TOTAL_SLOTS):
		if slots[i] != null and slots[i]["id"] == item_id:
			return i
	return -1


func get_slot_max_durability(slot: Dictionary) -> float:
	var it: ItemData = ItemDatabase.get_item(slot["id"])
	if it == null or it.max_durability <= 0.0:
		return 0.0
	var q: int = clampi(int(slot.get("quality", 1)), 1, MAX_QUALITY)
	return it.max_durability * (1.0 + float(q - 1) * 0.25)


func is_equipped_weapon_usable() -> bool:
	var w_id: StringName = equipped_weapon
	var active: ItemData = get_active_hotbar_item()
	if active != null and active.is_weapon_or_tool():
		w_id = active.id
	var idx: int = find_slot_index_for_item(w_id)
	if idx < 0:
		return true
	var max_d: float = get_slot_max_durability(slots[idx])
	if max_d <= 0.0:
		return true
	return float(slots[idx].get("durability", max_d)) > 0.0


func get_equipped_weapon_quality_mult() -> float:
	var active: ItemData = get_active_hotbar_item()
	var w_id: StringName = active.id if (active != null and active.is_weapon_or_tool()) else equipped_weapon
	var idx: int = find_slot_index_for_item(w_id)
	if idx < 0:
		return 1.0
	var q: int = clampi(int(slots[idx].get("quality", 1)), 1, MAX_QUALITY)
	return 1.0 + float(q - 1) * 0.20


func damage_equipped_weapon(amount: float) -> bool:
	var active: ItemData = get_active_hotbar_item()
	var w_id: StringName = active.id if (active != null and active.is_weapon_or_tool()) else equipped_weapon
	return _wear_item_by_id(w_id, amount)


func damage_equipped_shield(amount: float) -> void:
	_wear_item_by_id(equipped_shield, amount)


func damage_equipped_armor(amount: float) -> void:
	for id: StringName in [equipped_helm, equipped_chest, equipped_legs, equipped_cape]:
		if id != &"":
			_wear_item_by_id(id, amount)


func damage_all_equipped_percent(pct: float) -> void:
	var changed: bool = false
	for id: StringName in [equipped_weapon, equipped_shield, equipped_helm, equipped_chest, equipped_legs, equipped_cape]:
		var idx: int = find_slot_index_for_item(id)
		if idx < 0:
			continue
		var max_d: float = get_slot_max_durability(slots[idx])
		if max_d > 0.0:
			var cur: float = float(slots[idx].get("durability", max_d))
			slots[idx]["durability"] = maxf(0.0, cur - max_d * pct)
			changed = true
	if changed:
		inventory_changed.emit()


func _wear_item_by_id(item_id: StringName, amount: float) -> bool:
	if item_id == &"" or amount <= 0.0:
		return false
	var idx: int = find_slot_index_for_item(item_id)
	if idx < 0:
		return false
	var max_d: float = get_slot_max_durability(slots[idx])
	if max_d <= 0.0:
		return false
	var cur: float = float(slots[idx].get("durability", max_d))
	slots[idx]["durability"] = maxf(0.0, cur - amount)
	if float(slots[idx]["durability"]) <= 0.0 and cur > 0.0:
		var it: ItemData = ItemDatabase.get_item(item_id)
		EventBus.notification_posted.emit("%s broke! Repair it for free at a Crafting Station." % (it.display_name if it != null else String(item_id)), Color(1.0, 0.42, 0.25))
	inventory_changed.emit()
	return float(slots[idx]["durability"]) > 0.0


func find_repairable_slot_indices(station: StringName, level: int) -> Array[int]:
	var out: Array[int] = []
	for i: int in range(TOTAL_SLOTS):
		var slot: Variant = slots[i]
		if slot == null:
			continue
		var it: ItemData = ItemDatabase.get_item(slot["id"])
		if it == null or it.max_durability <= 0.0:
			continue
		var max_d: float = get_slot_max_durability(slot)
		var cur_d: float = float(slot.get("durability", max_d))
		if cur_d < max_d - 0.01 and it.repair_station == station and it.repair_level <= level:
			out.append(i)
	return out


func repair_slot_index(idx: int) -> bool:
	if idx < 0 or idx >= TOTAL_SLOTS or slots[idx] == null:
		return false
	var max_d: float = get_slot_max_durability(slots[idx])
	if max_d <= 0.0:
		return false
	slots[idx]["durability"] = max_d
	inventory_changed.emit()
	return true


func repair_all_slots() -> int:
	var repaired: int = 0
	for i: int in range(TOTAL_SLOTS):
		if slots[i] == null:
			continue
		var max_d: float = get_slot_max_durability(slots[i])
		if max_d > 0.0 and float(slots[i].get("durability", max_d)) < max_d - 0.01:
			slots[i]["durability"] = max_d
			repaired += 1
	if repaired > 0:
		inventory_changed.emit()
	return repaired


func upgrade_gear_slot(idx: int, station: StringName, station_level: int) -> bool:
	if idx < 0 or idx >= TOTAL_SLOTS or slots[idx] == null:
		return false
	var it: ItemData = ItemDatabase.get_item(slots[idx]["id"])
	if it == null or it.max_durability <= 0.0 or it.repair_station != station:
		return false
	var cur_q: int = clampi(int(slots[idx].get("quality", 1)), 1, MAX_QUALITY)
	if cur_q >= MAX_QUALITY:
		return false
	var req_lv: int = cur_q + 1
	if station_level < req_lv and not GameConfig.nocost:
		return false
	var mat_id: StringName = &"wood" if it.tier <= 1 else (&"bronze" if it.tier == 2 else (&"iron" if it.tier == 3 else &"silver"))
	var mat_cost: int = cur_q * 4
	if not GameConfig.nocost and not has_item(mat_id, mat_cost):
		return false
	if not GameConfig.nocost:
		remove_item(mat_id, mat_cost)
	slots[idx]["quality"] = cur_q + 1
	slots[idx]["durability"] = get_slot_max_durability(slots[idx])
	inventory_changed.emit()
	equipment_changed.emit()
	EventBus.notification_posted.emit("Upgraded %s to ★%d!" % [it.display_name, cur_q + 1], Color(0.98, 0.85, 0.36))
	return true


func swap_or_merge_slots(from_idx: int, to_idx: int) -> void:
	if from_idx == to_idx or from_idx < 0 or to_idx < 0 or from_idx >= TOTAL_SLOTS or to_idx >= TOTAL_SLOTS:
		return
	var src: Variant = slots[from_idx]
	if src == null:
		return
	var dst: Variant = slots[to_idx]
	if dst == null:
		slots[to_idx] = src
		slots[from_idx] = null
	elif src["id"] == dst["id"]:
		var it: ItemData = ItemDatabase.get_item(src["id"])
		if it != null and it.max_stack > 1:
			var space: int = it.max_stack - int(dst["amount"])
			var moved: int = mini(space, int(src["amount"]))
			if moved > 0:
				dst["amount"] = int(dst["amount"]) + moved
				src["amount"] = int(src["amount"]) - moved
				if int(src["amount"]) <= 0:
					slots[from_idx] = null
		else:
			slots[to_idx] = src
			slots[from_idx] = dst
	else:
		slots[to_idx] = src
		slots[from_idx] = dst
	active_hotbar_changed.emit(active_hotbar_index, get_active_hotbar_item())
	inventory_changed.emit()


func split_slot(idx: int) -> bool:
	if idx < 0 or idx >= TOTAL_SLOTS or slots[idx] == null:
		return false
	var amt: int = int(slots[idx]["amount"])
	if amt < 2:
		return false
	var empty_idx: int = -1
	for i: int in range(TOTAL_SLOTS):
		if slots[i] == null:
			empty_idx = i
			break
	if empty_idx < 0:
		return false
	var half: int = int(amt / 2.0)
	slots[idx]["amount"] = amt - half
	slots[empty_idx] = _make_slot(slots[idx]["id"], half, int(slots[idx].get("quality", 1)))
	inventory_changed.emit()
	return true


func sort_bag() -> void:
	# Keep Hotbar row (0..7) untouched; sort slots 8..31 by category then name
	var bag_items: Array[Dictionary] = []
	for i: int in range(HOTBAR_SIZE, TOTAL_SLOTS):
		if slots[i] != null:
			bag_items.append(slots[i])
		slots[i] = null
	bag_items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ia: ItemData = ItemDatabase.get_item(a["id"])
		var ib: ItemData = ItemDatabase.get_item(b["id"])
		var ca: int = int(ia.category) if ia != null else 99
		var cb: int = int(ib.category) if ib != null else 99
		if ca != cb:
			return ca < cb
		return String(a["id"]) < String(b["id"])
	)
	for i: int in range(bag_items.size()):
		slots[HOTBAR_SIZE + i] = bag_items[i]
	inventory_changed.emit()


func get_equipped_slot_item_id(slot_type: StringName) -> StringName:
	match slot_type:
		&"HEAD": return equipped_helm
		&"CHEST": return equipped_chest
		&"LEGS": return equipped_legs
		&"CAPE": return equipped_cape
		&"ACCESSORY": return equipped_accessory
		&"MAIN_HAND": return equipped_weapon
		&"OFF_HAND": return equipped_shield
		&"AMMO": return equipped_ammo
		_: return &""


func equip_slot_from_bag(bag_idx: int, target_slot: StringName) -> bool:
	if bag_idx < 0 or bag_idx >= TOTAL_SLOTS or slots[bag_idx] == null:
		return false
	var item_id: StringName = slots[bag_idx]["id"]
	var it: ItemData = ItemDatabase.get_item(item_id)
	if it == null or it.get_equip_slot_type() != target_slot:
		return false
	match target_slot:
		&"HEAD": equipped_helm = item_id
		&"CHEST": equipped_chest = item_id
		&"LEGS": equipped_legs = item_id
		&"CAPE": equipped_cape = item_id
		&"ACCESSORY": equipped_accessory = item_id
		&"MAIN_HAND": equipped_weapon = item_id
		&"OFF_HAND": equipped_shield = item_id
		&"AMMO": equipped_ammo = item_id
		_: return false
	equipment_changed.emit()
	return true


func unequip_slot(slot_type: StringName) -> void:
	match slot_type:
		&"HEAD": equipped_helm = &""
		&"CHEST": equipped_chest = &""
		&"LEGS": equipped_legs = &""
		&"CAPE": equipped_cape = &""
		&"ACCESSORY": equipped_accessory = &""
		&"MAIN_HAND": equipped_weapon = &""
		&"OFF_HAND": equipped_shield = &""
		&"AMMO": equipped_ammo = &""
	equipment_changed.emit()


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
		var idx: int = find_slot_index_for_item(id)
		if idx >= 0:
			var data: ItemData = ItemDatabase.get_item(id)
			if data != null:
				var q: int = clampi(int(slots[idx].get("quality", 1)), 1, MAX_QUALITY)
				total += data.armor_value + float(q - 1) * 2.0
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

	var eq_type: StringName = data.get_equip_slot_type()
	if eq_type != &"":
		equip_slot_from_bag(index, eq_type)
		if eq_type == &"MAIN_HAND" and index < HOTBAR_SIZE:
			select_hotbar_slot(index)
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
		var deduct: int = 0 if GameConfig.nocost else int(recipe.ingredients.get(sid, 0))
		var amt: int = int(slot["amount"]) - deduct
		if amt <= 0:
			free_slots += 1
		elif sid == recipe.result_item_id:
			stack_space += maxi(0, res_data.max_stack - amt)
	return (stack_space + free_slots * res_data.max_stack) >= recipe.result_amount


func can_craft(recipe: RecipeData, nearby_stations: Array[StringName], station_level: int = 1) -> bool:
	if recipe == null:
		return false
	if not GameConfig.nocost:
		if recipe.required_station != &"" and not nearby_stations.has(recipe.required_station):
			return false
		if recipe.required_station != &"" and station_level < recipe.required_level:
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
	_cleanup_missing_equips()
	var tree: SceneTree = get_tree()
	if tree != null:
		LootPickup.spawn_synced(tree, item_id, amt, drop_pos, "", true)
	inventory_changed.emit()
	equipment_changed.emit()
	return true


func craft_recipe(recipe: RecipeData, nearby_stations: Array[StringName], station_level: int = 1) -> bool:
	if not can_craft(recipe, nearby_stations, station_level):
		if recipe != null and not can_fit_after_craft(recipe):
			EventBus.notification_posted.emit("Inventory full — make room before crafting!", Color(0.95, 0.50, 0.25))
		return false
	if not GameConfig.nocost:
		for mat_id: StringName in recipe.ingredients.keys():
			remove_item(mat_id, int(recipe.ingredients[mat_id]))
	add_item(recipe.result_item_id, recipe.result_amount)
	EventBus.task_event_triggered.emit(&"item_crafted", recipe.result_item_id, recipe.result_amount)
	ProceduralAudio.play_sfx(&"build_place", -6.0)
	var res_data: ItemData = ItemDatabase.get_item(recipe.result_item_id)
	if res_data != null:
		EventBus.notification_posted.emit("Crafted %s x%d" % [res_data.display_name, recipe.result_amount], Color(0.65, 0.92, 0.58))
	return true


func _cleanup_missing_equips() -> void:
	if not has_item(equipped_weapon, 1): equipped_weapon = &""
	if not has_item(equipped_shield, 1): equipped_shield = &""
	if not has_item(equipped_helm, 1): equipped_helm = &""
	if not has_item(equipped_chest, 1): equipped_chest = &""
	if not has_item(equipped_legs, 1): equipped_legs = &""
	if not has_item(equipped_cape, 1): equipped_cape = &""
	if not has_item(equipped_accessory, 1): equipped_accessory = &""
	if not has_item(equipped_ammo, 1): equipped_ammo = &""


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
	equipped_accessory = &""
	equipped_ammo = &""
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
			out_slots.append({
				"id": String(slot["id"]),
				"amount": int(slot["amount"]),
				"durability": float(slot.get("durability", 0.0)),
				"quality": int(slot.get("quality", 1)),
			})
	return {
		"slots": out_slots,
		"active_hotbar": active_hotbar_index,
		"weapon": String(equipped_weapon),
		"shield": String(equipped_shield),
		"helm": String(equipped_helm),
		"chest": String(equipped_chest),
		"legs": String(equipped_legs),
		"cape": String(equipped_cape),
		"accessory": String(equipped_accessory),
		"ammo": String(equipped_ammo),
		"discovered": discovered_recipes.keys().map(func(k: StringName) -> String: return String(k)),
	}


func deserialize(data: Dictionary) -> void:
	var in_slots: Array = data.get("slots", [])
	for i: int in range(TOTAL_SLOTS):
		if i < in_slots.size() and in_slots[i] is Dictionary:
			var sd: Dictionary = in_slots[i] as Dictionary
			var iid: StringName = StringName(String(sd["id"]))
			var q: int = int(sd.get("quality", 1))
			var d_val: float = float(sd.get("durability", -1.0))
			slots[i] = _make_slot(iid, int(sd["amount"]), q, d_val)
		else:
			slots[i] = null
	equipped_weapon = StringName(data.get("weapon", ""))
	equipped_shield = StringName(data.get("shield", ""))
	equipped_helm = StringName(data.get("helm", ""))
	equipped_chest = StringName(data.get("chest", ""))
	equipped_legs = StringName(data.get("legs", ""))
	equipped_cape = StringName(data.get("cape", ""))
	equipped_accessory = StringName(data.get("accessory", ""))
	equipped_ammo = StringName(data.get("ammo", ""))
	discovered_recipes.clear()
	for rec: Variant in data.get("discovered", []):
		discovered_recipes[StringName(rec)] = true
	select_hotbar_slot(int(data.get("active_hotbar", 0)))
	inventory_changed.emit()
	equipment_changed.emit()
