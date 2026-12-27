class_name CampfirePanel
extends CanvasLayer
## Campfire Naming & Fast Travel (Teleport) modal opened by pressing [E] on any Campfire.
## Allows naming the interacted campfire and teleporting to any other built & named campfire.

signal closed()

var _player: PlayerController = null
var _world_streamer: WorldStreamer = null
var _active_campfire: BuildPiece = null

var _panel: PanelContainer = null
var _title_lbl: Label = null
var _name_input: LineEdit = null
var _save_name_btn: Button = null
var _status_lbl: Label = null
var _list_vbox: VBoxContainer = null


func _ready() -> void:
	layer = 13
	visible = false
	_build_ui()


func bind_context(player: PlayerController, streamer: WorldStreamer = null) -> void:
	_player = player
	_world_streamer = streamer


func is_open() -> bool:
	return visible


func open_for_campfire(campfire: BuildPiece) -> void:
	if campfire == null or not is_instance_valid(campfire):
		return
	_active_campfire = campfire
	visible = true
	if _name_input != null:
		_name_input.text = campfire.campfire_name
	if _status_lbl != null:
		_status_lbl.text = ""
	_refresh_list()
	if _name_input != null:
		_name_input.grab_focus()
		_name_input.caret_column = _name_input.text.length()


func close_panel() -> void:
	_active_campfire = null
	if _name_input != null:
		_name_input.release_focus()
	visible = false
	closed.emit()


func get_named_destinations(exclude_uid: String = "") -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var seen_uids: Dictionary = {}
	var origin: Vector3 = _active_campfire.global_position if (_active_campfire != null and is_instance_valid(_active_campfire)) else (_player.global_position if _player != null else Vector3.ZERO)

	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(&"campfires"):
			if not (node is BuildPiece) or not is_instance_valid(node):
				continue
			var bp: BuildPiece = node as BuildPiece
			if bp.uid == exclude_uid or bp.campfire_name.is_empty():
				continue
			seen_uids[bp.uid] = true
			results.append({
				"uid": bp.uid,
				"name": bp.campfire_name,
				"pos": bp.global_position,
				"lit": bp.fire_lit,
				"dist": origin.distance_to(bp.global_position),
			})

	# Include any named campfires from SaveManager world_deltas not currently instantiated
	var saved: Array = SaveManager.world_deltas.get("placed_buildings", [])
	for entry_var: Variant in saved:
		if not (entry_var is Dictionary):
			continue
		var entry: Dictionary = entry_var as Dictionary
		var suid: String = String(entry.get("uid", ""))
		var sname: String = String(entry.get("campfire_name", "")).strip_edges()
		if suid.is_empty() or suid == exclude_uid or sname.is_empty() or seen_uids.has(suid):
			continue
		var p_arr: Array = entry.get("pos", [])
		if p_arr.size() != 3:
			continue
		var spos: Vector3 = Vector3(float(p_arr[0]), float(p_arr[1]), float(p_arr[2]))
		seen_uids[suid] = true
		results.append({
			"uid": suid,
			"name": sname,
			"pos": spos,
			"lit": true,
			"dist": origin.distance_to(spos),
		})

	results.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["dist"]) < float(b["dist"])
	)
	return results


func save_active_campfire_name(raw_name: String) -> bool:
	if _active_campfire == null or not is_instance_valid(_active_campfire):
		return false
	var cleaned: String = raw_name.strip_edges().left(28)
	_active_campfire.set_campfire_name(cleaned, true)
	ProceduralAudio.play_sfx(&"ui_click", -8.0)
	if _status_lbl != null:
		if cleaned.is_empty():
			_status_lbl.text = "Cleared campfire name (won't appear in Fast Travel list)."
			_status_lbl.modulate = Color(0.92, 0.78, 0.44)
		else:
			_status_lbl.text = "Saved campfire name: '%s'" % cleaned
			_status_lbl.modulate = Color(0.56, 0.94, 0.62)
	_refresh_list()
	return true


func teleport_to_destination(target_pos: Vector3, target_name: String) -> bool:
	if _player == null or not is_instance_valid(_player):
		return false
	var arrival: Vector3 = target_pos + Vector3(0.0, 0.35, 1.8)
	if _world_streamer != null and is_instance_valid(_world_streamer):
		_world_streamer.update_around_position(arrival)
		var ground_y: float = _world_streamer.get_height_at(arrival.x, arrival.z)
		arrival.y = maxf(arrival.y, ground_y + 0.35)
	_player.snap_to_ground(arrival.y)
	_player.global_position = arrival
	_player.velocity = Vector3.ZERO
	ProceduralAudio.play_sfx(&"forsaken_power", -6.0)
	EventBus.notification_posted.emit("Teleported to campfire '%s'!" % target_name, Color(0.65, 0.90, 1.0))
	close_panel()
	return true


func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.04, 0.06, 0.72)
	add_child(bg)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -270
	_panel.offset_top = -220
	_panel.offset_right = 270
	_panel.offset_bottom = 220
	_panel.add_theme_stylebox_override("panel", UiStyle.panel(Color(0.09, 0.07, 0.05, 0.96), Color(0.76, 0.56, 0.28, 0.92), 8, 14, 2))
	bg.add_child(_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_panel.add_child(vb)

	# Header
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	vb.add_child(hdr)

	_title_lbl = Label.new()
	_title_lbl.text = "CAMPFIRE — NAME & FAST TRAVEL"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 15)
	_title_lbl.modulate = Color(0.98, 0.84, 0.48)
	hdr.add_child(_title_lbl)

	var close_btn: Button = Button.new()
	close_btn.text = "Close [Esc]"
	close_btn.focus_mode = Control.FOCUS_ALL
	close_btn.pressed.connect(close_panel)
	hdr.add_child(close_btn)

	# Naming row
	var name_hdr: Label = Label.new()
	name_hdr.text = "Campfire Name (required for other campfires to teleport here):"
	name_hdr.add_theme_font_size_override("font_size", 11)
	name_hdr.modulate = Color(0.86, 0.80, 0.68)
	vb.add_child(name_hdr)

	var name_row: HBoxContainer = HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	vb.add_child(name_row)

	_name_input = LineEdit.new()
	_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_input.placeholder_text = "e.g. Meadows Base, Black Forest Outpost..."
	_name_input.max_length = 28
	_name_input.text_submitted.connect(func(txt: String) -> void:
		save_active_campfire_name(txt)
	)
	name_row.add_child(_name_input)

	_save_name_btn = Button.new()
	_save_name_btn.text = "Save Name"
	_save_name_btn.custom_minimum_size = Vector2(96, 30)
	_save_name_btn.focus_mode = Control.FOCUS_ALL
	_save_name_btn.pressed.connect(func() -> void:
		save_active_campfire_name(_name_input.text)
	)
	name_row.add_child(_save_name_btn)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.modulate = Color(0.56, 0.94, 0.62)
	vb.add_child(_status_lbl)

	# Fast Travel List Section
	var sep: HSeparator = HSeparator.new()
	vb.add_child(sep)

	var list_hdr: Label = Label.new()
	list_hdr.text = "Teleport to Named Campfire:"
	list_hdr.add_theme_font_size_override("font_size", 12)
	list_hdr.modulate = Color(0.74, 0.88, 1.0)
	vb.add_child(list_hdr)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(_list_vbox)


func _refresh_list() -> void:
	if _list_vbox == null:
		return
	for ch: Node in _list_vbox.get_children():
		_list_vbox.remove_child(ch)
		ch.queue_free()

	var cur_uid: String = _active_campfire.uid if (_active_campfire != null and is_instance_valid(_active_campfire)) else ""
	var cur_label: String = _active_campfire.campfire_name if (_active_campfire != null and is_instance_valid(_active_campfire) and not _active_campfire.campfire_name.is_empty()) else "Unnamed Campfire"
	if _title_lbl != null:
		_title_lbl.text = "CAMPFIRE: %s" % cur_label

	var destinations: Array[Dictionary] = get_named_destinations(cur_uid)
	if destinations.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "No other named campfires yet.\nBuild and name another campfire elsewhere to fast travel!"
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_font_size_override("font_size", 11)
		empty_lbl.modulate = Color(0.72, 0.72, 0.76)
		_list_vbox.add_child(empty_lbl)
		return

	for dest: Dictionary in destinations:
		var d_name: String = String(dest["name"])
		var d_pos: Vector3 = dest["pos"] as Vector3
		var d_dist: float = float(dest["dist"])
		var d_lit: bool = bool(dest["lit"])

		var row_panel: PanelContainer = PanelContainer.new()
		row_panel.add_theme_stylebox_override("panel", UiStyle.panel(Color(0.13, 0.10, 0.07, 0.92), Color(0.56, 0.44, 0.26, 0.80), 5, 6, 1))
		_list_vbox.add_child(row_panel)

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row_panel.add_child(row)

		var info_lbl: Label = Label.new()
		info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_lbl.add_theme_font_size_override("font_size", 12)
		info_lbl.text = "%s   (%.0fm)  [%s]" % [d_name, d_dist, "Lit" if d_lit else "Unlit"]
		info_lbl.modulate = Color(0.98, 0.90, 0.72) if d_lit else Color(0.76, 0.78, 0.82)
		row.add_child(info_lbl)

		var tp_btn: Button = Button.new()
		tp_btn.text = "Teleport"
		tp_btn.custom_minimum_size = Vector2(88, 28)
		tp_btn.focus_mode = Control.FOCUS_ALL
		tp_btn.pressed.connect(teleport_to_destination.bind(d_pos, d_name))
		row.add_child(tp_btn)
