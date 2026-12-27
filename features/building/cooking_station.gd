class_name CookingStation
extends BuildPiece
## Physical campfire cooking rack with 2 hanging meat slots:
## requires a lit Campfire underneath, grills raw meats over 12s, burns to Coal at 28s,
## and supports deterministic timestamp catch-up (`simulate_to_time`) + multiplayer sync.

const MAX_COOK_SLOTS: int = 2
const COOK_TIME_SECONDS: float = 12.0
const BURN_TIME_SECONDS: float = 28.0
const RAW_TO_COOKED: Dictionary = {
	&"raw_meat": &"cooked_boar_meat",
	&"raw_deer_meat": &"cooked_deer_meat",
	&"neck_tail": &"grilled_neck_tail",
	&"raw_wolf_meat": &"cooked_wolf_meat",
	&"raw_lox_meat": &"cooked_lox_meat",
}

var cook_slots: Array = [null, null] # null or {"raw_id": StringName, "elapsed": float, "state": StringName}
var last_world_time: float = 0.0

var _meat_meshes: Array[MeshInstance3D] = []
var _status_label: Label3D = null
var _sim_timer: float = 0.0


func setup(p_uid: String, p_data: BuildPieceData) -> void:
	super.setup(p_uid, p_data)
	cook_slots = [null, null]
	last_world_time = WorldClock.get_total_world_seconds()


func _ready() -> void:
	super._ready()
	add_to_group(&"cooking_stations")
	_build_cooking_extras()
	_refresh_visuals()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_sim_timer += delta
	if _sim_timer >= 0.4:
		_sim_timer = 0.0
		var before_sig: String = _state_signature()
		simulate_to_time(WorldClock.get_total_world_seconds())
		if _state_signature() != before_sig and NetworkManager.is_world_authority():
			_persist_cooking_state()


func simulate_to_time(now_world_time: float, fire_override: int = -1) -> void:
	var dt: float = maxf(0.0, now_world_time - last_world_time)
	last_world_time = now_world_time
	var fire_ok: bool = _has_lit_fire_below() if fire_override < 0 else (fire_override == 1)
	if dt <= 0.0 or not fire_ok:
		_refresh_visuals()
		return
	var changed_stage: bool = false
	for i: int in range(MAX_COOK_SLOTS):
		if not (cook_slots[i] is Dictionary):
			continue
		var slot: Dictionary = cook_slots[i] as Dictionary
		var prev_state: StringName = StringName(slot.get("state", &"raw"))
		var elapsed: float = float(slot.get("elapsed", 0.0)) + dt
		slot["elapsed"] = elapsed
		if elapsed >= BURN_TIME_SECONDS:
			slot["state"] = &"burned"
		elif elapsed >= COOK_TIME_SECONDS:
			slot["state"] = &"cooked"
		else:
			slot["state"] = &"raw"
		if slot["state"] != prev_state:
			changed_stage = true
	if changed_stage and DisplayServer.get_name() != "headless":
		ProceduralAudio.play_sfx_3d(&"ui_click", global_position, -10.0)
	_refresh_visuals()


func get_interact_prompt() -> String:
	for i: int in range(MAX_COOK_SLOTS):
		if cook_slots[i] is Dictionary:
			var slot: Dictionary = cook_slots[i] as Dictionary
			var st: StringName = StringName(slot.get("state", &"raw"))
			if st == &"cooked" or st == &"burned":
				var out_id: StringName = _get_output_item_id(slot)
				var out_it: ItemData = ItemDatabase.get_item(out_id)
				var out_name: String = LocaleManager.tr_key_or("ITEM_" + String(out_id).to_upper(), out_it.display_name if out_it != null else String(out_id))
				return tr("INTERACT_COOK_TAKE_FMT") % out_name
	var empty_idx: int = _find_empty_slot()
	var used: int = MAX_COOK_SLOTS - _count_empty_slots()
	if not _has_lit_fire_below():
		return tr("INTERACT_COOK_NEED_FIRE")
	if empty_idx >= 0:
		return tr("INTERACT_COOK_HANG_FMT") % [used, MAX_COOK_SLOTS]
	var min_left: int = 999
	for i: int in range(MAX_COOK_SLOTS):
		if cook_slots[i] is Dictionary:
			var el: float = float((cook_slots[i] as Dictionary).get("elapsed", 0.0))
			min_left = mini(min_left, maxi(0, int(ceil(COOK_TIME_SECONDS - el))))
	return tr("INTERACT_COOK_WAIT_FMT") % (0 if min_left == 999 else min_left)


func interact(player: Node) -> void:
	var inv: InventoryComponent = player.get_node_or_null("InventoryComponent") as InventoryComponent
	if inv == null:
		return

	# Priority 1: collect first cooked or burned slot
	for i: int in range(MAX_COOK_SLOTS):
		if cook_slots[i] is Dictionary:
			var slot: Dictionary = cook_slots[i] as Dictionary
			var st: StringName = StringName(slot.get("state", &"raw"))
			if st == &"cooked" or st == &"burned":
				var out_id: StringName = _get_output_item_id(slot)
				if inv.add_item(out_id, 1):
					cook_slots[i] = null
					var out_it: ItemData = ItemDatabase.get_item(out_id)
					var out_name: String = LocaleManager.tr_key_or("ITEM_" + String(out_id).to_upper(), out_it.display_name if out_it != null else String(out_id))
					ProceduralAudio.play_sfx(&"pickup", -7.0)
					if st == &"cooked":
						EventBus.task_event_triggered.emit(&"food_cooked", out_id, 1)
					EventBus.item_notification_posted.emit(tr("NOTIFY_COOK_TOOK_FMT") % out_name, Color(0.68, 0.96, 0.65) if st == &"cooked" else Color(0.75, 0.72, 0.68), out_id)
					_sync_cooking_state()
				else:
					EventBus.notification_posted.emit(tr("NOTIFY_INV_FULL"), Color(0.95, 0.50, 0.25))
				return

	# Priority 2: hang first available raw meat over a lit fire
	if not _has_lit_fire_below():
		EventBus.notification_posted.emit(tr("INTERACT_COOK_NEED_FIRE"), Color(0.96, 0.56, 0.28))
		return
	var empty_idx: int = _find_empty_slot()
	if empty_idx < 0:
		EventBus.notification_posted.emit(tr("NOTIFY_COOK_FULL"), Color(0.95, 0.72, 0.30))
		return
	for raw_var: Variant in RAW_TO_COOKED.keys():
		var raw_id: StringName = raw_var as StringName
		if inv.has_item(raw_id, 1):
			inv.remove_item(raw_id, 1)
			cook_slots[empty_idx] = {"raw_id": raw_id, "elapsed": 0.0, "state": &"raw"}
			last_world_time = WorldClock.get_total_world_seconds()
			var raw_it: ItemData = ItemDatabase.get_item(raw_id)
			var raw_name: String = LocaleManager.tr_key_or("ITEM_" + String(raw_id).to_upper(), raw_it.display_name if raw_it != null else String(raw_id))
			ProceduralAudio.play_sfx(&"ui_click", -8.0)
			EventBus.item_notification_posted.emit(tr("NOTIFY_COOK_STARTED_FMT") % raw_name, Color(0.98, 0.80, 0.40), raw_id)
			_sync_cooking_state()
			return
	EventBus.notification_posted.emit(tr("NOTIFY_COOK_NO_MEAT"), Color(0.95, 0.62, 0.28))


func try_hang_meat(raw_id: StringName) -> bool:
	if not RAW_TO_COOKED.has(raw_id):
		return false
	var empty_idx: int = _find_empty_slot()
	if empty_idx < 0:
		return false
	cook_slots[empty_idx] = {"raw_id": raw_id, "elapsed": 0.0, "state": &"raw"}
	last_world_time = WorldClock.get_total_world_seconds()
	_sync_cooking_state()
	return true


func serialize_cooking_state() -> Dictionary:
	var slots_arr: Array = []
	for i: int in range(MAX_COOK_SLOTS):
		if cook_slots[i] is Dictionary:
			var s: Dictionary = cook_slots[i] as Dictionary
			slots_arr.append({
				"raw_id": String(s.get("raw_id", "")),
				"elapsed": float(s.get("elapsed", 0.0)),
				"state": String(s.get("state", "raw")),
			})
		else:
			slots_arr.append(null)
	return {"slots": slots_arr, "last_world_time": last_world_time}


func apply_cooking_state(state: Dictionary) -> void:
	cook_slots = [null, null]
	var in_slots: Array = state.get("slots", [])
	for i: int in range(mini(MAX_COOK_SLOTS, in_slots.size())):
		if in_slots[i] is Dictionary:
			var d: Dictionary = in_slots[i] as Dictionary
			var raw_id: StringName = StringName(String(d.get("raw_id", "")))
			if RAW_TO_COOKED.has(raw_id):
				cook_slots[i] = {
					"raw_id": raw_id,
					"elapsed": float(d.get("elapsed", 0.0)),
					"state": StringName(String(d.get("state", "raw"))),
				}
	last_world_time = float(state.get("last_world_time", WorldClock.get_total_world_seconds()))
	simulate_to_time(WorldClock.get_total_world_seconds())


func serialize() -> Dictionary:
	var out: Dictionary = super.serialize()
	out["cooking_state"] = serialize_cooking_state()
	return out


func get_extra_recycle_items() -> Dictionary:
	var extra: Dictionary = super.get_extra_recycle_items()
	for i: int in range(MAX_COOK_SLOTS):
		if cook_slots[i] is Dictionary:
			var slot: Dictionary = cook_slots[i] as Dictionary
			var st: StringName = StringName(slot.get("state", &"raw"))
			var refund_id: StringName = StringName(slot.get("raw_id", &"")) if st == &"raw" else _get_output_item_id(slot)
			if refund_id != &"":
				extra[refund_id] = int(extra.get(refund_id, 0)) + 1
	return extra


func _get_output_item_id(slot: Dictionary) -> StringName:
	if StringName(slot.get("state", &"raw")) == &"burned":
		return &"coal"
	var raw_id: StringName = StringName(slot.get("raw_id", &""))
	return StringName(RAW_TO_COOKED.get(raw_id, &"cooked_boar_meat"))


func _find_empty_slot() -> int:
	for i: int in range(MAX_COOK_SLOTS):
		if cook_slots[i] == null:
			return i
	return -1


func _count_empty_slots() -> int:
	var n: int = 0
	for i: int in range(MAX_COOK_SLOTS):
		if cook_slots[i] == null:
			n += 1
	return n


func _state_signature() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for i: int in range(MAX_COOK_SLOTS):
		if cook_slots[i] is Dictionary:
			var s: Dictionary = cook_slots[i] as Dictionary
			parts.append("%s:%s" % [String(s.get("raw_id", "")), String(s.get("state", ""))])
		else:
			parts.append("-")
	return ",".join(parts)


func _sync_cooking_state() -> void:
	_persist_cooking_state()
	_refresh_visuals()
	NetworkManager.broadcast_world_delta(&"update_cooking_station", {"uid": uid, "state": serialize_cooking_state()})


func _persist_cooking_state() -> void:
	var saved: Array = SaveManager.world_deltas.get("placed_buildings", [])
	for i: int in range(saved.size()):
		if saved[i] is Dictionary and String((saved[i] as Dictionary).get("uid", "")) == uid:
			(saved[i] as Dictionary)["cooking_state"] = serialize_cooking_state()
			SaveManager.has_unsaved_changes = true
			return


func _build_cooking_extras() -> void:
	_meat_meshes.clear()
	for i: int in range(MAX_COOK_SLOTS):
		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(0.24, 0.14, 0.18)
		mi.mesh = bm
		mi.position = Vector3(-0.22 if i == 0 else 0.22, 0.50, 0.0)
		mi.visible = false
		add_child(mi)
		_meat_meshes.append(mi)

	_status_label = Label3D.new()
	_status_label.position = Vector3(0.0, 1.32, 0.0)
	_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_status_label.font_size = 22
	_status_label.outline_size = 5
	_status_label.visibility_range_end = 12.0
	add_child(_status_label)


func _refresh_visuals() -> void:
	var lines: PackedStringArray = PackedStringArray()
	for i: int in range(MAX_COOK_SLOTS):
		var slot_v: Variant = cook_slots[i]
		if slot_v is Dictionary:
			var slot: Dictionary = slot_v as Dictionary
			var st: StringName = StringName(slot.get("state", &"raw"))
			var el: float = float(slot.get("elapsed", 0.0))
			if i < _meat_meshes.size():
				var col: Color = Color(0.84, 0.22, 0.22) if st == &"raw" else (Color(0.68, 0.36, 0.16) if st == &"cooked" else Color(0.14, 0.13, 0.12))
				_meat_meshes[i].material_override = PixelMaterialLibrary.get_material(StringName("cook_" + String(st)), col, 0.72)
				_meat_meshes[i].visible = true
			if st == &"raw":
				lines.append("%ds" % maxi(0, int(ceil(COOK_TIME_SECONDS - el))))
			elif st == &"cooked":
				lines.append("READY!")
			else:
				lines.append("COAL")
		elif i < _meat_meshes.size():
			_meat_meshes[i].visible = false
	if _status_label != null:
		_status_label.text = " | ".join(lines)
		_status_label.visible = not lines.is_empty()
