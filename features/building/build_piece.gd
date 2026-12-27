class_name BuildPiece
extends StaticBody3D
## Player-built piece with free architecture (no support decay/collapse), interactive doors,
## comfort contribution, Crafting Station radius, Bed sleep/respawn, Portal travel, and rain-sensitive Campfires.

enum StationType {
	NONE,
	WORKBENCH,
	FORGE,
	STONECUTTER,
	BLACK_FORGE,
	CAULDRON,
	ARTISAN_TABLE,
}

static var _piece_scene_cache: Dictionary = {} # StringName -> PackedScene or null

var uid: String = ""
var piece_id: StringName = &"wood_wall"
var piece_data: BuildPieceData
var current_hp: float = 200.0
var is_door_open: bool = false
var provides_station: StringName = &""
var station_type: StationType = StationType.NONE
var is_station_upgrade: bool = false
var upgrades_station: StationType = StationType.NONE
var requires_roof: bool = false
var requires_fire_below: bool = false
var interaction_range: float = 4.2
var upgrade_scan_radius: float = 5.0
var comfort_bonus: int = 0
var comfort_group: StringName = &""
var fire_lit: bool = true
var campfire_name: String = ""
var chest_items: Array[Dictionary] = [] # up to get_chest_capacity() stacks {"id": StringName, "amount": int}
var chest_revision: int = 0

const MAX_CHEST_SLOTS: int = 10
const MAX_STATION_LEVEL: int = 5


func get_chest_capacity() -> int:
	if piece_data != null and piece_data.chest_slots > 0:
		return piece_data.chest_slots
	return MAX_CHEST_SLOTS

var direct_station_level: int = 1

var _mesh_inst: MeshInstance3D
var _flame_mesh: MeshInstance3D
var _campfire_name_label: Label3D = null
var _door_leaf_col: CollisionShape3D = null
var _door_leaf_nodes: Array[Node3D] = []
var _door_tween: Tween = null
var _destroyed: bool = false


static func station_name_to_type(sname: StringName) -> StationType:
	match sname:
		&"workbench": return StationType.WORKBENCH
		&"forge": return StationType.FORGE
		&"stonecutter": return StationType.STONECUTTER
		&"black_forge": return StationType.BLACK_FORGE
		&"cauldron": return StationType.CAULDRON
		&"artisan_table": return StationType.ARTISAN_TABLE
		_: return StationType.NONE


static func station_type_to_name(stype: StationType) -> StringName:
	match stype:
		StationType.WORKBENCH: return &"workbench"
		StationType.FORGE: return &"forge"
		StationType.STONECUTTER: return &"stonecutter"
		StationType.BLACK_FORGE: return &"black_forge"
		StationType.CAULDRON: return &"cauldron"
		StationType.ARTISAN_TABLE: return &"artisan_table"
		_: return &""


func setup(p_uid: String, p_data: BuildPieceData) -> void:
	uid = p_uid
	piece_data = p_data
	piece_id = p_data.id
	current_hp = p_data.max_hp
	provides_station = p_data.provides_station
	station_type = station_name_to_type(p_data.provides_station)
	is_station_upgrade = p_data.is_station_upgrade
	upgrades_station = station_name_to_type(p_data.upgrades_station)
	requires_roof = p_data.requires_roof
	requires_fire_below = p_data.requires_fire_below
	comfort_bonus = p_data.comfort_bonus
	comfort_group = p_data.comfort_group
	fire_lit = p_data.emits_heat


func get_effective_station_level() -> int:
	if station_type == StationType.NONE:
		return 1
	if not is_inside_tree():
		return mini(MAX_STATION_LEVEL, direct_station_level)
	var unique_upgrades: Dictionary = {}
	for node: Node in get_tree().get_nodes_in_group(&"build_pieces"):
		if node is BuildPiece:
			var bp: BuildPiece = node as BuildPiece
			if bp.is_station_upgrade and bp.upgrades_station == station_type:
				if global_position.distance_to(bp.global_position) <= upgrade_scan_radius:
					unique_upgrades[bp.piece_id] = true
	return mini(MAX_STATION_LEVEL, direct_station_level + unique_upgrades.size())


static func get_station_upgrade_cost(stype: StationType, next_direct_level: int) -> Dictionary:
	if next_direct_level < 2 or next_direct_level > MAX_STATION_LEVEL:
		return {}
	match stype:
		StationType.WORKBENCH:
			match next_direct_level:
				2: return {&"wood": 10, &"flint": 6}
				3: return {&"wood": 15, &"deer_hide": 6, &"bronze": 4}
				4: return {&"core_wood": 15, &"iron": 6}
				5: return {&"fine_wood": 15, &"silver": 6}
		StationType.FORGE:
			match next_direct_level:
				2: return {&"wood": 10, &"copper": 4}
				3: return {&"wood": 8, &"iron": 8}
				4: return {&"iron": 10, &"silver": 6}
				5: return {&"iron": 10, &"black_metal": 8}
		StationType.CAULDRON:
			match next_direct_level:
				2: return {&"wood": 6, &"honey": 4}
				3: return {&"tin": 6, &"iron": 4}
				4: return {&"silver": 6, &"obsidian": 6}
				5: return {&"black_marble": 6, &"refined_eitr": 4}
		StationType.STONECUTTER:
			match next_direct_level:
				2: return {&"stone": 10, &"iron": 4}
				3: return {&"stone": 12, &"silver": 4}
				4: return {&"black_marble": 8, &"iron": 6}
				5: return {&"black_marble": 12, &"black_metal": 6}
		StationType.BLACK_FORGE:
			match next_direct_level:
				2: return {&"iron": 6, &"black_marble": 6}
				3: return {&"black_marble": 10, &"refined_eitr": 6}
				4: return {&"flametal": 6, &"ashwood": 10}
				5: return {&"frost_alloy": 8, &"black_marble": 12}
		StationType.ARTISAN_TABLE:
			match next_direct_level:
				2: return {&"wood": 10, &"iron": 4}
				3: return {&"fine_wood": 12, &"silver": 4}
				4: return {&"black_marble": 8, &"refined_eitr": 4}
				5: return {&"ashwood": 12, &"flametal": 6}
	return {}


func can_upgrade_station(inv: InventoryComponent = null) -> Dictionary:
	if station_type == StationType.NONE:
		return {"ok": false, "next_level": direct_station_level, "cost": {}, "reason": "Not a crafting station."}
	if direct_station_level >= MAX_STATION_LEVEL or get_effective_station_level() >= MAX_STATION_LEVEL:
		return {"ok": false, "next_level": MAX_STATION_LEVEL, "cost": {}, "reason": tr("INV_STATION_MAX")}
	var next_direct: int = direct_station_level + 1
	var eff_next: int = mini(MAX_STATION_LEVEL, get_effective_station_level() + 1)
	var cost: Dictionary = get_station_upgrade_cost(station_type, next_direct)
	if cost.is_empty():
		return {"ok": false, "next_level": eff_next, "cost": {}, "reason": tr("INV_STATION_MAX")}
	if inv != null and not GameConfig.nocost:
		for mat_var: Variant in cost.keys():
			var mid: StringName = StringName(mat_var)
			var need: int = int(cost[mat_var])
			if not inv.has_item(mid, need):
				var mi: ItemData = ItemDatabase.get_item(mid)
				var mname: String = mi.display_name if mi != null else String(mid)
				return {"ok": false, "next_level": eff_next, "cost": cost, "reason": "Need %s x%d" % [mname, need]}
	return {"ok": true, "next_level": eff_next, "cost": cost, "reason": ""}


func upgrade_station(inv: InventoryComponent) -> bool:
	var check: Dictionary = can_upgrade_station(inv)
	if not bool(check["ok"]):
		return false
	var cost: Dictionary = check["cost"] as Dictionary
	if inv != null and not GameConfig.nocost:
		for mat_var: Variant in cost.keys():
			inv.remove_item(StringName(mat_var), int(cost[mat_var]))
	direct_station_level = mini(MAX_STATION_LEVEL, direct_station_level + 1)
	var eff_lv: int = get_effective_station_level()
	_persist_station_level()
	NetworkManager.broadcast_world_delta(&"upgrade_station", {"uid": uid, "station_level": direct_station_level})
	ProceduralAudio.play_sfx(&"build_place", -5.0)
	EventBus.task_event_triggered.emit(&"station_upgraded", provides_station, eff_lv)
	var dname: String = piece_data.display_name if piece_data != null else String(provides_station)
	EventBus.notification_posted.emit(tr("NOTIFY_STATION_UPGRADED_FMT") % [dname, eff_lv], Color(0.98, 0.85, 0.36))
	return true


func set_direct_station_level(lv: int) -> void:
	direct_station_level = clampi(lv, 1, MAX_STATION_LEVEL)
	_persist_station_level()


func _persist_station_level() -> void:
	var saved: Array = SaveManager.world_deltas.get("placed_buildings", [])
	for i: int in range(saved.size()):
		if saved[i] is Dictionary and String((saved[i] as Dictionary).get("uid", "")) == uid:
			(saved[i] as Dictionary)["station_level"] = direct_station_level
			SaveManager.has_unsaved_changes = true
			return


func _has_roof_cover() -> bool:
	if not is_inside_tree() or get_world_3d() == null:
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var origin: Vector3 = global_position + Vector3(0.0, 0.9, 0.0)
	var dirs: Array[Vector3] = [
		Vector3.UP,
		Vector3(0.5, 0.866, 0.0),
		Vector3(-0.5, 0.866, 0.0),
		Vector3(0.0, 0.866, 0.5),
		Vector3(0.0, 0.866, -0.5),
	]
	var hits: int = 0
	for d: Vector3 in dirs:
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + d.normalized() * 12.0, 1 | 2)
		q.exclude = [get_rid()]
		if not space.intersect_ray(q).is_empty():
			hits += 1
	return hits >= 4


func _has_lit_fire_below() -> bool:
	if not is_inside_tree():
		return false
	for node: Node in get_tree().get_nodes_in_group(&"build_pieces"):
		if node is BuildPiece:
			var bp: BuildPiece = node as BuildPiece
			if bp != self and bp.is_lit_fire():
				var dx: float = bp.global_position.x - global_position.x
				var dz: float = bp.global_position.z - global_position.z
				var dy: float = bp.global_position.y - global_position.y
				if Vector2(dx, dz).length() <= 1.4 and dy >= -1.5 and dy <= 0.4:
					return true
	return false


func can_interact(_player: Node3D = null) -> Dictionary:
	if station_type == StationType.NONE:
		return {"ok": false, "reason": ""}
	var dname: String = LocaleManager.tr_key_or("PIECE_" + String(piece_data.id).to_upper(), piece_data.display_name) if piece_data != null else LocaleManager.tr_key_or("STATION_" + String(provides_station).to_upper(), String(provides_station))
	if requires_roof and not _has_roof_cover():
		return {"ok": false, "reason": tr("STATION_NEED_ROOF_FMT") % dname}
	if requires_fire_below and not _has_lit_fire_below():
		return {"ok": false, "reason": tr("STATION_NEED_FIRE_FMT") % dname}
	return {"ok": true, "reason": ""}


func _ready() -> void:
	add_to_group(&"build_pieces")
	if provides_station != &"":
		add_to_group(&"crafting_stations")
	if piece_data != null and piece_data.is_bed:
		add_to_group(&"player_beds")
	if piece_data != null and piece_data.is_portal:
		add_to_group(&"portals")
	if piece_data != null and piece_data.emits_heat:
		add_to_group(&"campfires")

	collision_layer = 2 | 16 # Layer 2: Building + Layer 5: Interactable
	collision_mask = 0
	_build_geometry()


func _physics_process(delta: float) -> void:
	if piece_data != null and piece_data.emits_heat:
		_tick_campfire(delta)


func is_lit_fire() -> bool:
	return piece_data != null and piece_data.emits_heat and fire_lit


func get_extra_recycle_items() -> Dictionary:
	var extra: Dictionary = {}
	for entry: Dictionary in chest_items:
		var iid: StringName = StringName(entry.get("id", &""))
		var amt: int = int(entry.get("amount", 0))
		if iid != &"" and amt > 0:
			extra[iid] = int(extra.get(iid, 0)) + amt
	for lv: int in range(2, direct_station_level + 1):
		var upg_cost: Dictionary = get_station_upgrade_cost(station_type, lv)
		for mat_var: Variant in upg_cost.keys():
			var mid: StringName = StringName(mat_var)
			extra[mid] = int(extra.get(mid, 0)) + int(upg_cost[mat_var])
	return extra


func take_damage(data: DamageData) -> float:
	if _destroyed or data == null:
		return 0.0
	var is_stone: bool = piece_data != null and piece_data.material_tier in [
		BuildPieceData.MaterialTier.STONE,
		BuildPieceData.MaterialTier.WOOD_IRON,
		BuildPieceData.MaterialTier.BLACK_MARBLE,
	]
	var tool_bonus: float = 1.5 if ((is_stone and data.is_pickaxe) or (not is_stone and data.is_chop)) else 1.0
	var dealt: float = maxf(6.0, data.amount * tool_bonus)
	current_hp -= dealt
	var tree: SceneTree = get_tree()
	if tree != null and tree.current_scene != null:
		DamagePopup3D.spawn(tree.current_scene, global_position + Vector3(0.0, 0.8, 0.0), "%d" % int(round(dealt)), &"normal")
	ProceduralAudio.play_sfx_3d(&"mine_rock" if is_stone else &"chop_wood", global_position, -6.0)
	if current_hp <= 0.0:
		destroy_and_recycle(null)
	return dealt


func destroy_and_recycle(refund_player: PlayerController = null) -> Dictionary:
	if _destroyed:
		return {}
	_destroyed = true
	var recycled: Dictionary = {}
	if piece_data != null:
		for mat_var: Variant in piece_data.cost.keys():
			var mid: StringName = StringName(mat_var)
			recycled[mid] = int(recycled.get(mid, 0)) + int(piece_data.cost[mat_var])
	var extras: Dictionary = get_extra_recycle_items()
	for ex_var: Variant in extras.keys():
		var eid: StringName = StringName(ex_var)
		recycled[eid] = int(recycled.get(eid, 0)) + int(extras[ex_var])

	var tree: SceneTree = get_tree()
	var summary: PackedStringArray = PackedStringArray()
	var idx: int = 0
	for mat_var: Variant in recycled.keys():
		var mat_id: StringName = StringName(mat_var)
		var amt: int = int(recycled[mat_var])
		if amt <= 0:
			continue
		summary.append("%s x%d" % [String(mat_id).replace("_", " ").capitalize(), amt])
		var leftover: int = amt
		if refund_player != null and is_instance_valid(refund_player) and refund_player.inventory_component != null:
			var inv: InventoryComponent = refund_player.inventory_component
			var before: int = inv.get_item_count(mat_id)
			inv.add_item(mat_id, amt)
			leftover = maxi(0, amt - (inv.get_item_count(mat_id) - before))
		if leftover > 0 and tree != null:
			var offset: Vector3 = Vector3(float(idx % 3 - 1) * 0.45, 0.6, float(idx / 3) * 0.45)
			LootPickup.spawn_synced(tree, mat_id, leftover, global_position + offset, "rec_%s_%d" % [uid, idx], true)
		idx += 1

	chest_items.clear()
	SaveManager.remove_building_by_uid(uid)
	NetworkManager.broadcast_world_delta(&"remove_building", {"uid": uid})
	if get_parent() != null and get_parent().has_method(&"untrack_piece"):
		get_parent().call(&"untrack_piece", self)
	var is_stone: bool = piece_data != null and piece_data.material_tier in [
		BuildPieceData.MaterialTier.STONE,
		BuildPieceData.MaterialTier.WOOD_IRON,
		BuildPieceData.MaterialTier.BLACK_MARBLE,
	]
	ProceduralAudio.play_sfx_3d(&"mine_rock" if is_stone else &"chop_wood", global_position, -4.0)
	if not summary.is_empty():
		var dname: String = piece_data.display_name if piece_data != null else String(piece_id)
		EventBus.notification_posted.emit("Recycled %s (%s)" % [dname, ", ".join(summary)], Color(0.68, 0.94, 0.68))
	queue_free()
	return recycled


func set_door_open(open_state: bool, animate: bool = true) -> void:
	is_door_open = open_state
	if _door_leaf_col != null:
		_door_leaf_col.disabled = is_door_open
	if _door_tween != null and _door_tween.is_valid():
		_door_tween.kill()
		_door_tween = null
	var should_anim: bool = animate and is_inside_tree() and DisplayServer.get_name() != "headless"
	if should_anim and not _door_leaf_nodes.is_empty():
		_door_tween = create_tween().set_parallel(true)
	for leaf: Node3D in _door_leaf_nodes:
		if not is_instance_valid(leaf):
			continue
		var target_yaw: float = 0.0
		if is_door_open:
			target_yaw = deg_to_rad(-95.0) if leaf.name.ends_with("_R") else deg_to_rad(95.0)
		if should_anim and _door_tween != null:
			_door_tween.tween_property(leaf, "rotation:y", target_yaw, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		else:
			leaf.rotation.y = target_yaw


func _persist_door_state() -> void:
	var saved: Array = SaveManager.world_deltas.get("placed_buildings", [])
	for i: int in range(saved.size()):
		if saved[i] is Dictionary and String((saved[i] as Dictionary).get("uid", "")) == uid:
			(saved[i] as Dictionary)["door_open"] = is_door_open
			SaveManager.has_unsaved_changes = true
			return


var bed_claimed: bool = false


func get_interact_prompt() -> String:
	if piece_data == null:
		return ""
	var dname: String = LocaleManager.tr_key_or("PIECE_" + String(piece_data.id).to_upper(), piece_data.display_name)
	if piece_data.is_bed:
		if not WorldClock.can_sleep_now():
			return tr("INTERACT_BED_AFTER_NOON") if bed_claimed else tr("INTERACT_BED_CLAIM")
		if bed_claimed:
			return tr("INTERACT_BED_SLEEP")
		return tr("INTERACT_BED_SLEEP_SPAWN")
	if piece_data.is_door:
		return tr("INTERACT_DOOR_CLOSE") if is_door_open else tr("INTERACT_DOOR_OPEN")
	if piece_data.is_chest:
		return tr("INTERACT_OPEN_CHEST_FMT") % [dname, chest_items.size(), get_chest_capacity()]
	if piece_data.is_portal:
		return tr("INTERACT_ENTER_PORTAL")
	if piece_data.emits_heat:
		if not campfire_name.is_empty():
			return "[E] %s (%s) - Fast Travel / Rename" % [campfire_name, "Lit" if fire_lit else "Unlit"]
		return "[E] Relight / Name Campfire" if not fire_lit else "[E] Campfire - Name & Fast Travel"
	if provides_station != &"":
		var check: Dictionary = can_interact(null)
		if not bool(check["ok"]):
			return tr("INTERACT_STATION_REASON_FMT") % [dname, String(check["reason"])]
		return tr("INTERACT_STATION_USE_FMT") % [dname, get_effective_station_level()]
	return ""


func interact(player: Node) -> void:
	if piece_data == null:
		return
	if piece_data.is_bed and player.has_method(&"set_respawn_point"):
		var spawn_pos: Vector3 = global_position + Vector3(0.0, 1.0, 0.0)
		var already_claimed: bool = bed_claimed or (player.get(&"respawn_position") is Vector3 and (player.get(&"respawn_position") as Vector3).distance_to(spawn_pos) <= 1.5)
		if not already_claimed:
			player.call(&"set_respawn_point", spawn_pos)
		bed_claimed = true
		if not WorldClock.can_sleep_now():
			var msg_key: String = "NOTIFY_SLEEP_AFTER_NOON" if already_claimed else "NOTIFY_SLEEP_CLAIMED_AFTER_NOON"
			EventBus.notification_posted.emit(tr(msg_key), Color(0.95, 0.88, 0.56))
			return
		if player.has_method(&"enter_bed"):
			player.call(&"enter_bed", self)
		NetworkManager.set_local_sleeping(true)
		return
	if piece_data.is_door:
		set_door_open(not is_door_open, true)
		ProceduralAudio.play_sfx(&"ui_click", -8.0)
		_persist_door_state()
		NetworkManager.broadcast_world_delta(&"toggle_door", {"uid": uid, "open": is_door_open})
		return
	if piece_data.is_chest:
		ProceduralAudio.play_sfx(&"ui_click", -10.0)
		EventBus.chest_interacted.emit(self)
		return
	if provides_station != &"":
		var check: Dictionary = can_interact(player as Node3D)
		if not bool(check["ok"]):
			EventBus.notification_posted.emit(String(check["reason"]), Color(0.96, 0.56, 0.28))
			return
		ProceduralAudio.play_sfx(&"ui_click", -10.0)
		var lv: int = get_effective_station_level()
		EventBus.crafting_station_interacted.emit(provides_station, piece_data.display_name, self, lv)
		EventBus.task_event_triggered.emit(&"station_opened", provides_station, 1)
		return
	if piece_data.emits_heat:
		if not fire_lit:
			fire_lit = true
			_update_flame_visual()
			NetworkManager.broadcast_world_delta(&"set_fire_lit", {"uid": uid, "lit": true})
			EventBus.notification_posted.emit("Relit Campfire.", Color(0.98, 0.65, 0.24))
		ProceduralAudio.play_sfx(&"ui_click", -10.0)
		EventBus.campfire_interacted.emit(self)
		return
	if piece_data.is_portal:
		_use_portal(player)


func set_campfire_name(new_name: String, sync_network: bool = true) -> void:
	var cleaned: String = new_name.strip_edges().left(28)
	campfire_name = cleaned
	_update_campfire_name_label()
	_persist_campfire_name()
	if sync_network:
		NetworkManager.broadcast_world_delta(&"rename_campfire", {"uid": uid, "name": campfire_name})


func _persist_campfire_name() -> void:
	var saved: Array = SaveManager.world_deltas.get("placed_buildings", [])
	for i: int in range(saved.size()):
		if saved[i] is Dictionary and String((saved[i] as Dictionary).get("uid", "")) == uid:
			(saved[i] as Dictionary)["campfire_name"] = campfire_name
			SaveManager.has_unsaved_changes = true
			return


func _update_campfire_name_label() -> void:
	if _campfire_name_label == null:
		return
	_campfire_name_label.text = campfire_name
	_campfire_name_label.visible = not campfire_name.is_empty()


func deposit_to_chest(item_id: StringName, amount: int) -> int:
	if piece_data == null or not piece_data.is_chest or amount <= 0:
		return 0
	var it: ItemData = ItemDatabase.get_item(item_id)
	if it == null:
		return 0
	var remaining: int = amount
	for entry: Dictionary in chest_items:
		if StringName(entry["id"]) == item_id:
			var space: int = it.max_stack - int(entry["amount"])
			if space > 0:
				var add_amt: int = mini(space, remaining)
				entry["amount"] = int(entry["amount"]) + add_amt
				remaining -= add_amt
				if remaining <= 0:
					break
	while remaining > 0 and chest_items.size() < get_chest_capacity():
		var add_amt: int = mini(it.max_stack, remaining)
		chest_items.append({"id": item_id, "amount": add_amt})
		remaining -= add_amt
	var deposited: int = amount - remaining
	if deposited > 0:
		chest_revision += 1
		_persist_chest()
		if NetworkManager.is_world_authority() and NetworkManager.is_multiplayer_active:
			NetworkManager.notify_chest_watchers(uid, chest_revision, serialize_chest_items())
	return deposited


func withdraw_from_chest(index: int) -> Dictionary:
	if index < 0 or index >= chest_items.size():
		return {}
	var taken: Dictionary = chest_items[index].duplicate()
	chest_items.remove_at(index)
	chest_revision += 1
	_persist_chest()
	if NetworkManager.is_world_authority() and NetworkManager.is_multiplayer_active:
		NetworkManager.notify_chest_watchers(uid, chest_revision, serialize_chest_items())
	return taken


func serialize_chest_items() -> Array:
	var out: Array = []
	for entry: Dictionary in chest_items:
		out.append({"id": String(entry["id"]), "amount": int(entry["amount"])})
	return out


func apply_chest_items(items_arr: Array, new_revision: int = -1) -> void:
	chest_items.clear()
	var cap: int = get_chest_capacity()
	for entry_var: Variant in items_arr:
		if entry_var is Dictionary and chest_items.size() < cap:
			var d: Dictionary = entry_var as Dictionary
			chest_items.append({"id": StringName(String(d.get("id", ""))), "amount": int(d.get("amount", 1))})
	if new_revision >= 0:
		chest_revision = new_revision
	_persist_chest()


func _persist_chest() -> void:
	var saved: Array = SaveManager.world_deltas.get("placed_buildings", [])
	for i: int in range(saved.size()):
		if saved[i] is Dictionary and String((saved[i] as Dictionary).get("uid", "")) == uid:
			(saved[i] as Dictionary)["chest_items"] = serialize_chest_items()
			SaveManager.has_unsaved_changes = true
			return


func _use_portal(player: Node) -> void:
	var inv: Node = player.get_node_or_null("InventoryComponent")
	if inv != null and bool(inv.call(&"has_non_teleportable_ore")):
		EventBus.notification_posted.emit("Metal ores cannot pass through Portals! Sail them by ship instead.", Color(0.95, 0.38, 0.25))
		return

	var portals: Array[Node] = get_tree().get_nodes_in_group(&"portals")
	for p: Node in portals:
		if p != self and p is Node3D:
			(player as Node3D).global_position = (p as Node3D).global_position + Vector3(0.0, 1.2, 2.0)
			ProceduralAudio.play_sfx(&"forsaken_power", -6.0)
			EventBus.notification_posted.emit("Teleported through Runic Portal!", Color(0.65, 0.85, 1.0))
			return
	EventBus.notification_posted.emit("No paired Portal found! Build a second Runic Portal elsewhere.", Color(0.95, 0.72, 0.30))


func _tick_campfire(_delta: float) -> void:
	# Extinguish unsheltered campfires during rain (Layer 1 ruins + Layer 2 buildings shelter)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var roof_ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0.0, 0.5, 0.0),
		global_position + Vector3(0.0, 10.0, 0.0),
		1 | 2
	)
	roof_ray.exclude = [get_rid()]
	var has_roof: bool = not space.intersect_ray(roof_ray).is_empty()

	if fire_lit and WorldClock.is_raining_or_storm() and not has_roof:
		if NetworkManager.is_world_authority():
			fire_lit = false
			_update_flame_visual()
			NetworkManager.broadcast_world_delta(&"set_fire_lit", {"uid": uid, "lit": false})
			EventBus.notification_posted.emit("Rain extinguished an unsheltered Campfire!", Color(0.60, 0.78, 0.95))


func refresh_fire_visual() -> void:
	_update_flame_visual()


func _update_flame_visual() -> void:
	if _flame_mesh != null:
		_flame_mesh.visible = fire_lit


static func preload_piece_scene(id: StringName) -> PackedScene:
	if _piece_scene_cache.has(id):
		return _piece_scene_cache[id] as PackedScene
	var glb_path: String = _find_piece_glb_path(id)
	var ps: PackedScene = load(glb_path) as PackedScene if not glb_path.is_empty() else null
	_piece_scene_cache[id] = ps
	return ps


static func _find_piece_glb_path(id: StringName) -> String:
	var s_id: String = String(id)
	for dir_path: String in [
		"res://assets/models/buildings/stations/",
		"res://assets/models/buildings/processors/",
		"res://assets/models/buildings/furniture/",
		"res://assets/models/buildings/structures/",
		"res://assets/models/buildings/upgrades/",
	]:
		var candidate: String = "%s%s.glb" % [dir_path, s_id]
		if ResourceLoader.exists(candidate):
			return candidate
	return ""


func _build_geometry() -> void:
	var sz: Vector3 = piece_data.size if piece_data != null else Vector3(2.0, 2.0, 0.25)
	if piece_data != null and piece_data.is_door:
		var jamb_w: float = 0.22
		for side: float in [-1.0, 1.0]:
			var jcol: CollisionShape3D = CollisionShape3D.new()
			var jbs: BoxShape3D = BoxShape3D.new()
			jbs.size = Vector3(jamb_w, sz.y, sz.z)
			jcol.shape = jbs
			jcol.position = Vector3(side * (sz.x * 0.5 - jamb_w * 0.5), sz.y * 0.5, 0.0)
			add_child(jcol)
		# Omit overhead lintel collider so the 1.85m player walks cleanly through open 2.0m doors.
		_door_leaf_col = CollisionShape3D.new()
		var dbs: BoxShape3D = BoxShape3D.new()
		dbs.size = Vector3(maxf(0.4, sz.x - jamb_w * 2.0), sz.y, sz.z)
		_door_leaf_col.shape = dbs
		_door_leaf_col.position = Vector3(0.0, sz.y * 0.5, 0.0)
		add_child(_door_leaf_col)
	elif piece_data != null and piece_data.is_stair:
		# Flush sloped ramp whose top surface meets (0, 0, +sz.z/2) and (0, sz.y, -sz.z/2) with zero step lip.
		var scol: CollisionShape3D = CollisionShape3D.new()
		var sbs: BoxShape3D = BoxShape3D.new()
		var ang: float = atan2(sz.y, sz.z)
		var thick: float = 0.16
		var slope_len: float = sqrt(sz.y * sz.y + sz.z * sz.z) + 0.06
		var ramp_normal: Vector3 = Vector3(0.0, cos(ang), sin(ang))
		sbs.size = Vector3(sz.x, thick, slope_len)
		scol.shape = sbs
		scol.position = Vector3(0.0, sz.y * 0.5, 0.0) - ramp_normal * (thick * 0.5)
		scol.rotation.x = ang
		add_child(scol)
	elif piece_data != null and not is_zero_approx(piece_data.beam_pitch_deg) and piece_data.beam_length > 0.0:
		var bcol: CollisionShape3D = CollisionShape3D.new()
		var bbs: BoxShape3D = BoxShape3D.new()
		bbs.size = Vector3(piece_data.beam_length, sz.z, sz.z)
		bcol.shape = bbs
		bcol.position.y = sz.y * 0.5
		bcol.rotation.z = deg_to_rad(piece_data.beam_pitch_deg)
		add_child(bcol)
	else:
		var col: CollisionShape3D = CollisionShape3D.new()
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = sz
		col.shape = bs
		col.position.y = sz.y * 0.5
		add_child(col)

	var ps: PackedScene = preload_piece_scene(piece_id)
	var loaded_glb: bool = false
	_door_leaf_nodes.clear()
	if ps != null:
		var inst: Node3D = ps.instantiate() as Node3D
		if inst != null:
			var em_glb: Color = piece_data.color * 0.25 if (piece_data != null and piece_data.is_portal) else Color.BLACK
			VisualRigAdapter.apply_nearest_filter(inst, Color.WHITE, em_glb)
			add_child(inst)
			if piece_data != null and piece_data.is_door:
				for node: Node in inst.find_children("DoorLeaf*", "Node3D", true, false):
					if node is Node3D:
						_door_leaf_nodes.append(node as Node3D)
			var first_mesh: Array[Node] = inst.find_children("*", "MeshInstance3D", true, false)
			if not first_mesh.is_empty():
				_mesh_inst = first_mesh[0] as MeshInstance3D
			loaded_glb = true

	if not loaded_glb:
		_mesh_inst = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = sz
		_mesh_inst.mesh = bm
		_mesh_inst.position.y = sz.y * 0.5
		var tex_key: StringName = piece_data.texture_key if piece_data != null else &"wood"
		var base_col: Color = piece_data.color if piece_data != null else Color(0.55, 0.38, 0.22)
		var em: Color = base_col * 0.35 if (piece_data != null and piece_data.is_portal) else Color.BLACK
		_mesh_inst.material_override = PixelMaterialLibrary.get_material(tex_key, base_col, 0.85, em)
		add_child(_mesh_inst)

	if piece_data != null and piece_data.emits_heat:
		_flame_mesh = MeshInstance3D.new()
		var fm: SphereMesh = SphereMesh.new()
		fm.radius = 0.36
		fm.height = 0.65
		_flame_mesh.mesh = fm
		_flame_mesh.position.y = 0.55
		_flame_mesh.material_override = PixelMaterialLibrary.get_material(&"flame", Color(1.0, 0.52, 0.14), 0.2, Color(1.0, 0.45, 0.08) * 1.8)
		add_child(_flame_mesh)

		var light: OmniLight3D = OmniLight3D.new()
		light.position.y = 1.1
		light.light_color = Color(1.0, 0.64, 0.28)
		light.light_energy = 1.8
		light.omni_range = 11.0
		light.shadow_enabled = false # WebGL 2.0 budget
		_flame_mesh.add_child(light)

		_campfire_name_label = Label3D.new()
		_campfire_name_label.name = "CampfireNameLabel"
		_campfire_name_label.position = Vector3(0.0, 1.55, 0.0)
		_campfire_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_campfire_name_label.font_size = 26
		_campfire_name_label.outline_size = 6
		_campfire_name_label.modulate = Color(1.0, 0.86, 0.48)
		_campfire_name_label.visible = not campfire_name.is_empty()
		_campfire_name_label.text = campfire_name
		add_child(_campfire_name_label)


	if piece_data != null and piece_data.is_door:
		set_door_open(is_door_open, false)


func serialize() -> Dictionary:
	var out: Dictionary = {
		"uid": uid,
		"piece_id": String(piece_id),
		"pos": [global_position.x, global_position.y, global_position.z],
		"rot_y": rotation.y,
	}
	if piece_data != null and piece_data.is_chest:
		out["chest_items"] = serialize_chest_items()
	if piece_data != null and piece_data.is_door:
		out["door_open"] = is_door_open
	if direct_station_level > 1:
		out["station_level"] = direct_station_level
	if not campfire_name.is_empty():
		out["campfire_name"] = campfire_name
	return out
