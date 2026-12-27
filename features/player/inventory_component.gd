class_name InventoryComponent
extends Node
## 32-slot Viking inventory (slots 0..7 are the 1-8 Hotbar), carry weight tracking,
## 8 dedicated equipment slots (worn gear does NOT occupy bag space!),
## per-item durability & quality stars, drag-and-drop swap/merge/split/sort,
## atomic crafting, free repair & upgrades, recipe auto-discovery, and portal ore check.

const TOTAL_SLOTS: int = 32
const HOTBAR_SIZE: int = 8
const BASE_CARRY_WEIGHT: float = 300.0
const MAX_QUALITY: int = 4
const EQUIP_SLOT_TYPES: Array[StringName] = [
	&"HEAD", &"CHEST", &"LEGS", &"CAPE", &"ACCESSORY", &"MAIN_HAND", &"OFF_HAND", &"AMMO",
]

signal inventory_changed()
signal active_hotbar_changed(slot_index: int, item_data: ItemData)
signal equipment_changed()

var slots: Array = [] # Array of Dictionary {"id": StringName, "amount": int, "durability": float, "quality": int} or null
var equipped_slots: Dictionary = {} # StringName (EQUIP_SLOT_TYPES) -> Dictionary or null
var active_hotbar_index: int = 0
var _prefer_equipped_main_hand: bool = false

# Convenience synced mirrors (source of truth for worn gear is equipped_slots)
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
	_ensure_containers()


func _ensure_containers() -> void:
	if slots.size() != TOTAL_SLOTS:
		slots.resize(TOTAL_SLOTS)
		for i: int in range(TOTAL_SLOTS):
			slots[i] = null
	for st: StringName in EQUIP_SLOT_TYPES:
		if not equipped_slots.has(st):
			equipped_slots[st] = null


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


func _sync_equip_id_fields() -> void:
	_ensure_containers()
	equipped_helm = _slot_id(equipped_slots[&"HEAD"])
	equipped_chest = _slot_id(equipped_slots[&"CHEST"])
	equipped_legs = _slot_id(equipped_slots[&"LEGS"])
	equipped_cape = _slot_id(equipped_slots[&"CAPE"])
	equipped_accessory = _slot_id(equipped_slots[&"ACCESSORY"])
	equipped_ammo = _slot_id(equipped_slots[&"AMMO"])
	var active: ItemData = get_active_hotbar_item()
	if _prefer_equipped_main_hand and equipped_slots[&"MAIN_HAND"] is Dictionary:
		equipped_weapon = _slot_id(equipped_slots[&"MAIN_HAND"])
	elif active != null and active.is_weapon_or_tool():
		equipped_weapon = active.id
	else:
		equipped_weapon = _slot_id(equipped_slots[&"MAIN_HAND"])
	if equipped_slots[&"OFF_HAND"] is Dictionary:
		equipped_shield = _slot_id(equipped_slots[&"OFF_HAND"])
	elif active != null and active.category == ItemData.Category.SHIELD:
		equipped_shield = active.id
	else:
		equipped_shield = &""


func _slot_id(slot_v: Variant) -> StringName:
	if slot_v is Dictionary:
		return StringName((slot_v as Dictionary).get("id", &""))
	return &""


func grant_starter_kit() -> void:
	_ensure_containers()
	for k_var: Variant in GameConfig.starter_items.keys():
		var item_id: StringName = StringName(String(k_var))
		var amt: int = int(GameConfig.starter_items[k_var])
		if amt > 0:
			add_item(item_id, amt)
	for starter_eq: Array in [[&"rag_tunic", &"CHEST"], [&"wood_shield", &"OFF_HAND"], [&"wood_arrow", &"AMMO"]]:
		var sid: StringName = starter_eq[0] as StringName
		var stype: StringName = starter_eq[1] as StringName
		if equipped_slots[stype] == null:
			var idx: int = find_slot_index_for_item(sid)
			if idx >= 0:
				equip_slot_from_bag(idx, stype)
	select_hotbar_slot(0)
	equipment_changed.emit()


func add_item(item_id: StringName, amount: int, quality: int = 1) -> bool:
	_ensure_containers()
	var item_data: ItemData = ItemDatabase.get_item(item_id)
	if item_data == null or amount <= 0:
		return false

	var remaining: int = amount
	# Auto-stack ammo directly into dedicated AMMO slot before filling bag slots
	if item_data.is_ammo and equipped_slots[&"AMMO"] is Dictionary:
		var ammo_d: Dictionary = equipped_slots[&"AMMO"] as Dictionary
		if StringName(ammo_d["id"]) == item_id:
			var space: int = item_data.max_stack - int(ammo_d["amount"])
			if space > 0:
				var to_add: int = mini(space, remaining)
				ammo_d["amount"] = int(ammo_d["amount"]) + to_add
				remaining -= to_add

	if remaining > 0 and item_data.max_stack > 1:
		for i: int in range(TOTAL_SLOTS):
			if slots[i] != null and slots[i]["id"] == item_id:
				var space: int = item_data.max_stack - int(slots[i]["amount"])
				if space > 0:
					var to_add: int = mini(space, remaining)
					slots[i]["amount"] = int(slots[i]["amount"]) + to_add
					remaining -= to_add
					if remaining <= 0:
						break

	if remaining > 0 and item_data.is_ammo and equipped_slots[&"AMMO"] == null:
		var to_add: int = mini(item_data.max_stack, remaining)
		equipped_slots[&"AMMO"] = _make_slot(item_id, to_add, quality)
		remaining -= to_add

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
		_sync_equip_id_fields()
		EventBus.task_event_triggered.emit(&"item_picked_up", item_id, amount - remaining)
		inventory_changed.emit()
		if item_data.is_ammo:
			equipment_changed.emit()
	return remaining == 0


func remove_item(item_id: StringName, amount: int) -> bool:
	_ensure_containers()
	if not has_item(item_id, amount):
		return false
	var item_data: ItemData = ItemDatabase.get_item(item_id)
	var remaining: int = amount
	var eq_changed: bool = false

	if item_data != null and item_data.is_ammo and equipped_slots[&"AMMO"] is Dictionary:
		var ammo_d: Dictionary = equipped_slots[&"AMMO"] as Dictionary
		if StringName(ammo_d["id"]) == item_id:
			var take: int = mini(int(ammo_d["amount"]), remaining)
			ammo_d["amount"] = int(ammo_d["amount"]) - take
			remaining -= take
			if int(ammo_d["amount"]) <= 0:
				equipped_slots[&"AMMO"] = null
			eq_changed = true

	for i: int in range(TOTAL_SLOTS - 1, -1, -1):
		if remaining <= 0:
			break
		if slots[i] != null and slots[i]["id"] == item_id:
			var take: int = mini(int(slots[i]["amount"]), remaining)
			slots[i]["amount"] = int(slots[i]["amount"]) - take
			remaining -= take
			if int(slots[i]["amount"]) <= 0:
				slots[i] = null

	if remaining > 0:
		for st: StringName in EQUIP_SLOT_TYPES:
			if remaining <= 0:
				break
			if equipped_slots[st] is Dictionary and StringName((equipped_slots[st] as Dictionary)["id"]) == item_id:
				var ed: Dictionary = equipped_slots[st] as Dictionary
				var take: int = mini(int(ed["amount"]), remaining)
				ed["amount"] = int(ed["amount"]) - take
				remaining -= take
				if int(ed["amount"]) <= 0:
					equipped_slots[st] = null
				eq_changed = true

	_sync_equip_id_fields()
	inventory_changed.emit()
	if eq_changed:
		equipment_changed.emit()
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
	_sync_equip_id_fields()
	inventory_changed.emit()
	if slot_idx == active_hotbar_index:
		active_hotbar_changed.emit(active_hotbar_index, get_active_hotbar_item())
	return taken


func get_bag_item_count(item_id: StringName) -> int:
	var total: int = 0
	for slot: Variant in slots:
		if slot != null and slot["id"] == item_id:
			total += int(slot["amount"])
	return total


func get_used_bag_slot_count() -> int:
	var used: int = 0
	for slot: Variant in slots:
		if slot != null:
			used += 1
	return used


func get_item_count(item_id: StringName) -> int:
	_ensure_containers()
	var total: int = get_bag_item_count(item_id)
	for st: StringName in EQUIP_SLOT_TYPES:
		if equipped_slots[st] is Dictionary and StringName((equipped_slots[st] as Dictionary)["id"]) == item_id:
			total += int((equipped_slots[st] as Dictionary)["amount"])
	return total


func has_item(item_id: StringName, amount: int = 1) -> bool:
	return get_item_count(item_id) >= amount


func get_total_weight() -> float:
	_ensure_containers()
	var w: float = 0.0
	for slot: Variant in slots:
		if slot != null:
			var data: ItemData = ItemDatabase.get_item(slot["id"])
			if data != null:
				w += data.weight * float(slot["amount"])
	for st: StringName in EQUIP_SLOT_TYPES:
		if equipped_slots[st] is Dictionary:
			var ed: Dictionary = equipped_slots[st] as Dictionary
			var data: ItemData = ItemDatabase.get_item(StringName(ed["id"]))
			if data != null:
				w += data.weight * float(ed["amount"])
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


func get_equipped_slot_dict(slot_type: StringName) -> Variant:
	_ensure_containers()
	return equipped_slots.get(slot_type, null)


func get_slot_max_durability(slot: Dictionary) -> float:
	var it: ItemData = ItemDatabase.get_item(slot["id"])
	if it == null or it.max_durability <= 0.0:
		return 0.0
	var q: int = clampi(int(slot.get("quality", 1)), 1, MAX_QUALITY)
	return it.max_durability * (1.0 + float(q - 1) * 0.25)


func _get_active_weapon_slot_dict() -> Variant:
	_ensure_containers()
	if _prefer_equipped_main_hand and equipped_slots[&"MAIN_HAND"] is Dictionary:
		return equipped_slots[&"MAIN_HAND"]
	var active_s: Variant = slots[active_hotbar_index] if active_hotbar_index < slots.size() else null
	if active_s is Dictionary:
		var it: ItemData = ItemDatabase.get_item(StringName((active_s as Dictionary)["id"]))
		if it != null and it.is_weapon_or_tool():
			return active_s
	return equipped_slots[&"MAIN_HAND"]


func is_equipped_weapon_usable() -> bool:
	var w_slot: Variant = _get_active_weapon_slot_dict()
	if not (w_slot is Dictionary):
		return true
	var wd: Dictionary = w_slot as Dictionary
	var max_d: float = get_slot_max_durability(wd)
	if max_d <= 0.0:
		return true
	return float(wd.get("durability", max_d)) > 0.0


func get_equipped_weapon_quality_mult() -> float:
	var w_slot: Variant = _get_active_weapon_slot_dict()
	if not (w_slot is Dictionary):
		return 1.0
	var q: int = clampi(int((w_slot as Dictionary).get("quality", 1)), 1, MAX_QUALITY)
	return 1.0 + float(q - 1) * 0.20


func damage_equipped_weapon(amount: float) -> bool:
	var w_slot: Variant = _get_active_weapon_slot_dict()
	if not (w_slot is Dictionary):
		return false
	return _wear_slot_dict(w_slot as Dictionary, amount)


func damage_equipped_shield(amount: float) -> void:
	_ensure_containers()
	if equipped_slots[&"OFF_HAND"] is Dictionary:
		_wear_slot_dict(equipped_slots[&"OFF_HAND"] as Dictionary, amount)


func damage_equipped_armor(amount: float) -> void:
	_ensure_containers()
	for st: StringName in [&"HEAD", &"CHEST", &"LEGS", &"CAPE"]:
		if equipped_slots[st] is Dictionary:
			_wear_slot_dict(equipped_slots[st] as Dictionary, amount)


func damage_all_equipped_percent(pct: float) -> void:
	_ensure_containers()
	var changed: bool = false
	for st: StringName in [&"MAIN_HAND", &"OFF_HAND", &"HEAD", &"CHEST", &"LEGS", &"CAPE"]:
		if equipped_slots[st] is Dictionary:
			var ed: Dictionary = equipped_slots[st] as Dictionary
			var max_d: float = get_slot_max_durability(ed)
			if max_d > 0.0:
				ed["durability"] = maxf(0.0, float(ed.get("durability", max_d)) - max_d * pct)
				changed = true
	var active_s: Variant = slots[active_hotbar_index] if active_hotbar_index < slots.size() else null
	if active_s is Dictionary:
		var ad: Dictionary = active_s as Dictionary
		var ait: ItemData = ItemDatabase.get_item(StringName(ad["id"]))
		if ait != null and ait.is_weapon_or_tool():
			var max_d: float = get_slot_max_durability(ad)
			if max_d > 0.0:
				ad["durability"] = maxf(0.0, float(ad.get("durability", max_d)) - max_d * pct)
				changed = true
	if changed:
		inventory_changed.emit()


func _wear_slot_dict(sd: Dictionary, amount: float) -> bool:
	if amount <= 0.0:
		return false
	var max_d: float = get_slot_max_durability(sd)
	if max_d <= 0.0:
		return false
	var cur: float = float(sd.get("durability", max_d))
	sd["durability"] = maxf(0.0, cur - amount)
	if float(sd["durability"]) <= 0.0 and cur > 0.0:
		var it: ItemData = ItemDatabase.get_item(StringName(sd["id"]))
		var iname: String = LocaleManager.tr_key_or("ITEM_" + String(sd["id"]).to_upper(), it.display_name if it != null else String(sd["id"]))
		EventBus.item_notification_posted.emit(tr("NOTIFY_ITEM_BROKE_FMT") % iname, Color(1.0, 0.42, 0.25), StringName(sd["id"]))
	inventory_changed.emit()
	return float(sd["durability"]) > 0.0


func find_repairable_slot_indices(station: StringName, level: int) -> Array[int]:
	var out: Array[int] = []
	for i: int in range(TOTAL_SLOTS):
		var slot: Variant = slots[i]
		if slot == null:
			continue
		var sd: Dictionary = slot as Dictionary
		var it: ItemData = ItemDatabase.get_item(StringName(sd["id"]))
		if it == null or it.max_durability <= 0.0:
			continue
		var max_d: float = get_slot_max_durability(sd)
		var cur_d: float = float(sd.get("durability", max_d))
		if cur_d < max_d - 0.01 and it.repair_station == station and it.repair_level <= level:
			out.append(i)
	return out


func find_repairable_equip_slots(station: StringName, level: int) -> Array[StringName]:
	_ensure_containers()
	var out: Array[StringName] = []
	for st: StringName in EQUIP_SLOT_TYPES:
		if not (equipped_slots[st] is Dictionary):
			continue
		var sd: Dictionary = equipped_slots[st] as Dictionary
		var it: ItemData = ItemDatabase.get_item(StringName(sd["id"]))
		if it == null or it.max_durability <= 0.0:
			continue
		var max_d: float = get_slot_max_durability(sd)
		var cur_d: float = float(sd.get("durability", max_d))
		if cur_d < max_d - 0.01 and it.repair_station == station and it.repair_level <= level:
			out.append(st)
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


func repair_equip_slot(slot_type: StringName) -> bool:
	_ensure_containers()
	if not (equipped_slots.get(slot_type, null) is Dictionary):
		return false
	var sd: Dictionary = equipped_slots[slot_type] as Dictionary
	var max_d: float = get_slot_max_durability(sd)
	if max_d <= 0.0:
		return false
	sd["durability"] = max_d
	inventory_changed.emit()
	equipment_changed.emit()
	return true


func repair_all_slots() -> int:
	_ensure_containers()
	var repaired: int = 0
	for i: int in range(TOTAL_SLOTS):
		if slots[i] == null:
			continue
		var max_d: float = get_slot_max_durability(slots[i])
		if max_d > 0.0 and float(slots[i].get("durability", max_d)) < max_d - 0.01:
			slots[i]["durability"] = max_d
			repaired += 1
	for st: StringName in EQUIP_SLOT_TYPES:
		if equipped_slots[st] is Dictionary:
			var ed: Dictionary = equipped_slots[st] as Dictionary
			var max_d: float = get_slot_max_durability(ed)
			if max_d > 0.0 and float(ed.get("durability", max_d)) < max_d - 0.01:
				ed["durability"] = max_d
				repaired += 1
	if repaired > 0:
		inventory_changed.emit()
		equipment_changed.emit()
	return repaired


func _upgrade_slot_dict(sd: Dictionary, station: StringName, station_level: int) -> bool:
	var it: ItemData = ItemDatabase.get_item(StringName(sd["id"]))
	if it == null or it.max_durability <= 0.0 or it.repair_station != station:
		return false
	var cur_q: int = clampi(int(sd.get("quality", 1)), 1, MAX_QUALITY)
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
	sd["quality"] = cur_q + 1
	sd["durability"] = get_slot_max_durability(sd)
	inventory_changed.emit()
	equipment_changed.emit()
	var upg_name: String = LocaleManager.tr_key_or("ITEM_" + String(it.id).to_upper(), it.display_name)
	EventBus.item_notification_posted.emit(tr("NOTIFY_ITEM_UPGRADED_FMT") % [upg_name, cur_q + 1], Color(0.98, 0.85, 0.36), it.id)
	return true


func upgrade_gear_slot(idx: int, station: StringName, station_level: int) -> bool:
	if idx < 0 or idx >= TOTAL_SLOTS or slots[idx] == null:
		return false
	return _upgrade_slot_dict(slots[idx] as Dictionary, station, station_level)


func upgrade_equip_slot(slot_type: StringName, station: StringName, station_level: int) -> bool:
	_ensure_containers()
	if not (equipped_slots.get(slot_type, null) is Dictionary):
		return false
	return _upgrade_slot_dict(equipped_slots[slot_type] as Dictionary, station, station_level)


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
	_sync_equip_id_fields()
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
	_ensure_containers()
	return _slot_id(equipped_slots.get(slot_type, null))


func equip_slot_from_bag(bag_idx: int, target_slot: StringName) -> bool:
	_ensure_containers()
	if bag_idx < 0 or bag_idx >= TOTAL_SLOTS or slots[bag_idx] == null:
		return false
	if not EQUIP_SLOT_TYPES.has(target_slot):
		return false
	var src: Dictionary = slots[bag_idx] as Dictionary
	var item_id: StringName = StringName(src["id"])
	var it: ItemData = ItemDatabase.get_item(item_id)
	if it == null or it.get_equip_slot_type() != target_slot:
		return false

	var cur_eq: Variant = equipped_slots[target_slot]
	if cur_eq is Dictionary and it.max_stack > 1 and StringName((cur_eq as Dictionary)["id"]) == item_id:
		var eq_d: Dictionary = cur_eq as Dictionary
		var space: int = it.max_stack - int(eq_d["amount"])
		var moved: int = mini(space, int(src["amount"]))
		if moved <= 0:
			return false
		eq_d["amount"] = int(eq_d["amount"]) + moved
		src["amount"] = int(src["amount"]) - moved
		if int(src["amount"]) <= 0:
			slots[bag_idx] = null
	else:
		equipped_slots[target_slot] = src
		slots[bag_idx] = cur_eq

	if target_slot == &"MAIN_HAND":
		_prefer_equipped_main_hand = true
	_sync_equip_id_fields()
	inventory_changed.emit()
	equipment_changed.emit()
	if bag_idx == active_hotbar_index:
		active_hotbar_changed.emit(active_hotbar_index, get_active_hotbar_item())
	return true


func unequip_slot(slot_type: StringName, target_bag_idx: int = -1) -> bool:
	_ensure_containers()
	if not EQUIP_SLOT_TYPES.has(slot_type):
		return false
	var cur_eq: Variant = equipped_slots.get(slot_type, null)
	if not (cur_eq is Dictionary):
		return false
	var eq_d: Dictionary = cur_eq as Dictionary
	var eq_id: StringName = StringName(eq_d["id"])
	var eq_it: ItemData = ItemDatabase.get_item(eq_id)

	var placed: bool = false
	if target_bag_idx >= 0 and target_bag_idx < TOTAL_SLOTS:
		var dst: Variant = slots[target_bag_idx]
		if dst == null:
			slots[target_bag_idx] = eq_d
			equipped_slots[slot_type] = null
			placed = true
		elif dst is Dictionary and eq_it != null:
			var dst_d: Dictionary = dst as Dictionary
			var dst_it: ItemData = ItemDatabase.get_item(StringName(dst_d["id"]))
			if dst_it != null and dst_it.id == eq_id and eq_it.max_stack > 1:
				var space: int = eq_it.max_stack - int(dst_d["amount"])
				var moved: int = mini(space, int(eq_d["amount"]))
				if moved > 0:
					dst_d["amount"] = int(dst_d["amount"]) + moved
					eq_d["amount"] = int(eq_d["amount"]) - moved
					if int(eq_d["amount"]) <= 0:
						equipped_slots[slot_type] = null
					placed = true
			elif dst_it != null and dst_it.get_equip_slot_type() == slot_type:
				equipped_slots[slot_type] = dst_d
				slots[target_bag_idx] = eq_d
				placed = true

	if not placed:
		if eq_it != null and eq_it.max_stack > 1:
			for i: int in range(TOTAL_SLOTS):
				if slots[i] is Dictionary and StringName((slots[i] as Dictionary)["id"]) == eq_id:
					var sd: Dictionary = slots[i] as Dictionary
					var space: int = eq_it.max_stack - int(sd["amount"])
					if space > 0:
						var moved: int = mini(space, int(eq_d["amount"]))
						sd["amount"] = int(sd["amount"]) + moved
						eq_d["amount"] = int(eq_d["amount"]) - moved
						if int(eq_d["amount"]) <= 0:
							equipped_slots[slot_type] = null
							placed = true
							break
		if not placed:
			var free_idx: int = -1
			for i: int in range(TOTAL_SLOTS):
				if slots[i] == null:
					free_idx = i
					break
			if free_idx < 0:
				EventBus.notification_posted.emit(tr("NOTIFY_INV_FULL_UNEQUIP"), Color(0.95, 0.50, 0.25))
				return false
			slots[free_idx] = eq_d
			equipped_slots[slot_type] = null

	if slot_type == &"MAIN_HAND":
		_prefer_equipped_main_hand = false
	_sync_equip_id_fields()
	inventory_changed.emit()
	equipment_changed.emit()
	return true


func select_hotbar_slot(index: int) -> void:
	_ensure_containers()
	active_hotbar_index = clampi(index, 0, HOTBAR_SIZE - 1)
	var item_data: ItemData = get_active_hotbar_item()
	_prefer_equipped_main_hand = (item_data == null or not item_data.is_weapon_or_tool())
	_sync_equip_id_fields()
	active_hotbar_changed.emit(active_hotbar_index, item_data)
	equipment_changed.emit()


func get_active_hotbar_item() -> ItemData:
	if active_hotbar_index < 0 or active_hotbar_index >= slots.size():
		return null
	var slot: Variant = slots[active_hotbar_index]
	if slot == null:
		return null
	return ItemDatabase.get_item(slot["id"])


func get_equipped_weapon_data() -> ItemData:
	var w_slot: Variant = _get_active_weapon_slot_dict()
	if w_slot is Dictionary:
		return ItemDatabase.get_item(StringName((w_slot as Dictionary)["id"]))
	return null


func get_equipped_shield_data() -> ItemData:
	_ensure_containers()
	if equipped_slots[&"OFF_HAND"] is Dictionary:
		return ItemDatabase.get_item(StringName((equipped_slots[&"OFF_HAND"] as Dictionary)["id"]))
	var active: ItemData = get_active_hotbar_item()
	if active != null and active.category == ItemData.Category.SHIELD:
		return active
	return null


func get_total_armor() -> float:
	_ensure_containers()
	var total: float = 0.0
	for st: StringName in [&"HEAD", &"CHEST", &"LEGS", &"CAPE"]:
		if equipped_slots[st] is Dictionary:
			var ed: Dictionary = equipped_slots[st] as Dictionary
			var data: ItemData = ItemDatabase.get_item(StringName(ed["id"]))
			if data != null:
				var q: int = clampi(int(ed.get("quality", 1)), 1, MAX_QUALITY)
				total += data.armor_value + float(q - 1) * 2.0
	return total


func has_frost_resist_gear() -> bool:
	_ensure_containers()
	for st: StringName in [&"HEAD", &"CHEST", &"LEGS", &"CAPE"]:
		if equipped_slots[st] is Dictionary:
			var data: ItemData = ItemDatabase.get_item(StringName((equipped_slots[st] as Dictionary)["id"]))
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
			remove_from_slot(index, 1)
			equipment_changed.emit()
			return true
		return false

	var eq_type: StringName = data.get_equip_slot_type()
	if eq_type != &"":
		return equip_slot_from_bag(index, eq_type)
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
	_sync_equip_id_fields()
	var tree: SceneTree = get_tree()
	if tree != null:
		LootPickup.spawn_synced(tree, item_id, amt, drop_pos, "", true)
	inventory_changed.emit()
	equipment_changed.emit()
	return true


func craft_recipe(recipe: RecipeData, nearby_stations: Array[StringName], station_level: int = 1) -> bool:
	if not can_craft(recipe, nearby_stations, station_level):
		if recipe != null and not can_fit_after_craft(recipe):
			EventBus.notification_posted.emit(tr("NOTIFY_INV_FULL_CRAFT"), Color(0.95, 0.50, 0.25))
		return false
	if not GameConfig.nocost:
		for mat_id: StringName in recipe.ingredients.keys():
			remove_item(mat_id, int(recipe.ingredients[mat_id]))
	add_item(recipe.result_item_id, recipe.result_amount)
	EventBus.task_event_triggered.emit(&"item_crafted", recipe.result_item_id, recipe.result_amount)
	ProceduralAudio.play_sfx(&"build_place", -6.0)
	var res_data: ItemData = ItemDatabase.get_item(recipe.result_item_id)
	if res_data != null:
		var rname: String = LocaleManager.tr_key_or("ITEM_" + String(res_data.id).to_upper(), res_data.display_name)
		EventBus.item_notification_posted.emit(tr("NOTIFY_CRAFTED_FMT") % [rname, recipe.result_amount], Color(0.65, 0.92, 0.58), res_data.id)
	return true


func extract_all_items_for_gravestone() -> Array[Dictionary]:
	_ensure_containers()
	var dropped: Array[Dictionary] = []
	for i: int in range(TOTAL_SLOTS):
		if slots[i] != null:
			dropped.append({"id": slots[i]["id"], "amount": int(slots[i]["amount"])})
			slots[i] = null
	for st: StringName in EQUIP_SLOT_TYPES:
		if equipped_slots[st] is Dictionary:
			var ed: Dictionary = equipped_slots[st] as Dictionary
			dropped.append({"id": StringName(ed["id"]), "amount": int(ed["amount"])})
			equipped_slots[st] = null
	_prefer_equipped_main_hand = false
	_sync_equip_id_fields()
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
	_ensure_containers()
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
	var out_eq: Dictionary = {}
	for st: StringName in EQUIP_SLOT_TYPES:
		if equipped_slots[st] is Dictionary:
			var ed: Dictionary = equipped_slots[st] as Dictionary
			out_eq[String(st)] = {
				"id": String(ed["id"]),
				"amount": int(ed["amount"]),
				"durability": float(ed.get("durability", 0.0)),
				"quality": int(ed.get("quality", 1)),
			}
		else:
			out_eq[String(st)] = null
	return {
		"slots": out_slots,
		"equipped_slots": out_eq,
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
	_ensure_containers()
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

	for st: StringName in EQUIP_SLOT_TYPES:
		equipped_slots[st] = null

	if data.has("equipped_slots") and data["equipped_slots"] is Dictionary:
		var in_eq: Dictionary = data["equipped_slots"] as Dictionary
		for st: StringName in EQUIP_SLOT_TYPES:
			var k: String = String(st)
			if in_eq.get(k, null) is Dictionary:
				var ed: Dictionary = in_eq[k] as Dictionary
				equipped_slots[st] = _make_slot(
					StringName(String(ed["id"])),
					int(ed.get("amount", 1)),
					int(ed.get("quality", 1)),
					float(ed.get("durability", -1.0))
				)
	else:
		# Legacy pre-V13 migration: move worn gear out of bag slots into dedicated equipped_slots
		var legacy_map: Dictionary = {
			&"HEAD": StringName(data.get("helm", "")),
			&"CHEST": StringName(data.get("chest", "")),
			&"LEGS": StringName(data.get("legs", "")),
			&"CAPE": StringName(data.get("cape", "")),
			&"ACCESSORY": StringName(data.get("accessory", "")),
			&"OFF_HAND": StringName(data.get("shield", "")),
			&"AMMO": StringName(data.get("ammo", "")),
		}
		for st_var: Variant in legacy_map.keys():
			var st: StringName = st_var as StringName
			var lid: StringName = legacy_map[st] as StringName
			if lid != &"":
				var bidx: int = find_slot_index_for_item(lid)
				if bidx >= 0:
					equipped_slots[st] = slots[bidx]
					slots[bidx] = null

	discovered_recipes.clear()
	for rec: Variant in data.get("discovered", []):
		discovered_recipes[StringName(rec)] = true
	select_hotbar_slot(int(data.get("active_hotbar", 0)))
	inventory_changed.emit()
	equipment_changed.emit()
