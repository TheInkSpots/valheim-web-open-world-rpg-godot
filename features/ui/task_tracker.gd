class_name TaskTracker
extends CanvasLayer
## Collapsible Hugin-inspired Viking Objectives tracker anchored below the minimap,
## plus an expandable Full Saga Quest Journal ([All]) grouping all 45 tasks across 9 Phases.
## Keeps HUD tracker capped at <= 3 cards (1 Primary + max 2 Hints) and strictly event-driven.

signal journal_toggled(is_open: bool)

var _player: PlayerController = null
var _root: Control = null
var _panel: PanelContainer = null
var _cards_vbox: VBoxContainer = null
var _toggle_btn: Button = null
var _journal_btn: Button = null
var _dismiss_btn: Button = null
var _collapsed: bool = false
var _completed: Dictionary = {} # task_id (String) -> true
var _tasks: Array[Dictionary] = []

# Full Saga Quest Journal modal
var _journal_bg: ColorRect = null
var _journal_panel: PanelContainer = null
var _journal_title_lbl: Label = null
var _journal_close_btn: Button = null
var _journal_progress_bar: ProgressBar = null
var _journal_progress_lbl: Label = null
var _journal_list_vbox: VBoxContainer = null
var _journal_filter: StringName = &"all" # &"all", &"active", &"done"
var _journal_filter_btns: Dictionary = {}


func _ready() -> void:
	layer = 6
	_tasks = ProgressionTasks.get_all_tasks()
	visible = GameConfig.show_guided_tasks
	_collapsed = false
	var saved_done: Array = SaveManager.world_deltas.get("completed_tasks", [])
	for tid_var: Variant in saved_done:
		_completed[String(tid_var)] = true
	_build_ui()
	_build_journal_ui()
	EventBus.task_event_triggered.connect(_on_task_event)
	EventBus.player_foods_changed.connect(_on_foods_changed)
	EventBus.language_changed.connect(_on_language_changed)
	refresh_ui()


func _exit_tree() -> void:
	if EventBus.language_changed.is_connected(_on_language_changed):
		EventBus.language_changed.disconnect(_on_language_changed)


func _on_language_changed(_locale: String) -> void:
	_apply_static_texts()
	refresh_ui()


func bind_player(player: PlayerController) -> void:
	_player = player
	if _player != null:
		_player.inventory_component.inventory_changed.connect(_on_inventory_changed)
	_evaluate_inventory_tasks(false)
	refresh_ui()


func toggle_tracker() -> void:
	if not visible:
		visible = true
		_collapsed = false
		GameConfig.show_guided_tasks = true
		refresh_ui()
		return
	_collapsed = not _collapsed
	GameConfig.show_guided_tasks = not _collapsed
	refresh_ui()


func dismiss_tracker() -> void:
	visible = false
	GameConfig.show_guided_tasks = false
	EventBus.notification_posted.emit(tr("TASKS_DISMISSED_NOTIFY"), Color(0.86, 0.84, 0.78))


func open_journal() -> void:
	if _journal_bg == null:
		return
	_journal_bg.visible = true
	_refresh_journal()
	journal_toggled.emit(true)


func close_journal() -> void:
	if _journal_bg == null or not _journal_bg.visible:
		return
	_journal_bg.visible = false
	journal_toggled.emit(false)


func is_journal_open() -> bool:
	return _journal_bg != null and _journal_bg.visible


func reset_tasks() -> void:
	_completed.clear()
	SaveManager.world_deltas["completed_tasks"] = []
	_evaluate_inventory_tasks()
	refresh_ui()


static func get_task_xp_reward(task: Dictionary) -> int:
	var phase: int = maxi(0, int(task.get("phase", 0)))
	var base_xp: float = 40.0 + float(phase) * 55.0 + float(phase * phase) * 18.0
	var prio_mult: float = 1.5 if String(task.get("priority", "hint")) == "primary" else 1.0
	var cond_mult: float = 1.0
	match String(task.get("condition", "")):
		"boss_defeated":
			cond_mult = 1.6
		"trophy_hung", "mount_ridden":
			cond_mult = 1.25
		"item_crafted", "piece_placed", "own_items", "creature_tamed":
			cond_mult = 1.1
	return roundi(base_xp * prio_mult * cond_mult)


func complete_task(task_id: String, grant_xp: bool = true) -> void:
	if task_id.is_empty() or _completed.has(task_id):
		return
	_completed[task_id] = true
	SaveManager.world_deltas["completed_tasks"] = _completed.keys()
	SaveManager.has_unsaved_changes = true
	for t: Dictionary in _tasks:
		if String(t["id"]) == task_id:
			var t_title: String = ProgressionTasks.get_task_title(t)
			var task_xp: int = get_task_xp_reward(t) if grant_xp else 0
			var msg: String = tr("TASKS_COMPLETE_NOTIFY_FMT") % t_title
			if task_xp > 0:
				msg += " (+%d XP)" % task_xp
			EventBus.notification_posted.emit(msg, Color(0.62, 0.98, 0.68))
			if task_xp > 0:
				EventBus.player_xp_earned.emit(task_xp, t_title)
			break
	refresh_ui()


func _prereqs_met(task: Dictionary) -> bool:
	for pr_var: Variant in task.get("prereqs", []):
		if not _completed.has(String(pr_var)):
			return false
	return true


func get_active_tasks() -> Array[Dictionary]:
	var primaries: Array[Dictionary] = []
	var hints: Array[Dictionary] = []
	for t: Dictionary in _tasks:
		var tid: String = String(t["id"])
		if _completed.has(tid) or not _prereqs_met(t):
			continue
		if String(t.get("priority", "hint")) == "primary":
			primaries.append(t)
		else:
			hints.append(t)
	var out: Array[Dictionary] = []
	if not primaries.is_empty():
		out.append(primaries[0])
	for i: int in range(mini(2, hints.size())):
		out.append(hints[i])
	return out


func _get_item_progress_suffix(task: Dictionary) -> String:
	if _player == null or _player.inventory_component == null:
		return ""
	if String(task.get("condition", "")) != "own_items":
		return ""
	var inv: InventoryComponent = _player.inventory_component
	var parts: PackedStringArray = PackedStringArray()
	for req_part: String in String(task["target"]).split(","):
		var pair: PackedStringArray = req_part.split(":")
		if pair.size() == 2:
			var iid: StringName = StringName(pair[0])
			var need: int = int(pair[1])
			var have: int = mini(need, inv.get_item_count(iid))
			var it_fb: String = pair[0].replace("_", " ")
			var it_name: String = LocaleManager.tr_key_or("ITEM_" + pair[0].to_upper(), it_fb)
			parts.append("%s %d/%d" % [it_name, have, need])
	return " [%s]" % ", ".join(parts) if not parts.is_empty() else ""


func refresh_ui() -> void:
	if _cards_vbox == null:
		return
	for ch: Node in _cards_vbox.get_children():
		ch.queue_free()
	var active: Array[Dictionary] = get_active_tasks()
	var done_cnt: int = _completed.size()
	var total_cnt: int = _tasks.size()
	_cards_vbox.visible = not _collapsed
	_toggle_btn.text = tr("TASKS_HDR_FMT") % [done_cnt, total_cnt, "[v]" if not _collapsed else "[>]"]
	if not _collapsed:
		if active.is_empty():
			var done_lbl: Label = Label.new()
			done_lbl.text = tr("TASKS_ALL_COMPLETE_FMT") % total_cnt
			done_lbl.add_theme_font_size_override("font_size", 10)
			done_lbl.modulate = Color(0.62, 0.96, 0.68)
			_cards_vbox.add_child(done_lbl)
		else:
			for t: Dictionary in active:
				var card: Button = Button.new()
				card.alignment = HORIZONTAL_ALIGNMENT_LEFT
				card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				card.add_theme_font_size_override("font_size", 10)
				var is_prim: bool = String(t.get("priority", "hint")) == "primary"
				var icon: String = "[!]" if is_prim else "[-]"
				card.text = "%s %s%s\n%s" % [icon, ProgressionTasks.get_task_title(t), _get_item_progress_suffix(t), ProgressionTasks.get_task_hint(t)]
				card.modulate = Color(1.0, 0.90, 0.56) if is_prim else Color(0.84, 0.92, 0.98)
				card.pressed.connect(_on_task_card_clicked.bind(t))
				_cards_vbox.add_child(card)
	if is_journal_open():
		_refresh_journal()


func _on_task_card_clicked(task: Dictionary) -> void:
	var msg: String = "%s — %s" % [ProgressionTasks.get_task_title(task), ProgressionTasks.get_task_hint(task)]
	EventBus.notification_posted.emit(msg, Color(0.96, 0.86, 0.48))


func _on_inventory_changed() -> void:
	_evaluate_inventory_tasks()
	refresh_ui()


func _on_foods_changed(food_slots: Array) -> void:
	if food_slots.size() >= 3:
		complete_task("t_eat_three")


func _on_task_event(event_kind: StringName, target_id: StringName, _amount: int) -> void:
	var ev_s: String = String(event_kind)
	var tgt_s: String = String(target_id)
	if ev_s == "station_upgraded" and tgt_s == "workbench":
		complete_task("t_upgrade_workbench")
	for t: Dictionary in _tasks:
		var tid: String = String(t["id"])
		if _completed.has(tid):
			continue
		var t_tgt: String = String(t["target"])
		if String(t["condition"]) == ev_s and (t_tgt == tgt_s or t_tgt == "*"):
			complete_task(tid)
	if ev_s in ["boss_defeated", "ore_smelted", "item_crafted", "trophy_hung", "piece_placed"]:
		_evaluate_inventory_tasks(true)


func _evaluate_inventory_tasks(grant_xp: bool = true) -> void:
	var inv: InventoryComponent = _player.inventory_component if _player != null else null
	var defeated: Array = SaveManager.world_deltas.get("defeated_bosses", [])
	var hung: Array = SaveManager.world_deltas.get("hung_trophies", [])
	var placed: Array = SaveManager.world_deltas.get("placed_buildings", [])
	var placed_ids: Dictionary = {}
	for entry_var: Variant in placed:
		if entry_var is Dictionary:
			placed_ids[String((entry_var as Dictionary).get("piece_id", ""))] = true

	for t: Dictionary in _tasks:
		var tid: String = String(t["id"])
		if _completed.has(tid):
			continue
		var cond: String = String(t["condition"])
		var tgt: String = String(t["target"])
		if cond == "own_items" and inv != null:
			var all_met: bool = true
			for req_part: String in tgt.split(","):
				var pair: PackedStringArray = req_part.split(":")
				if pair.size() == 2 and not inv.has_item(StringName(pair[0]), int(pair[1])):
					all_met = false
					break
			if all_met:
				complete_task(tid, grant_xp)
		elif cond == "boss_defeated":
			if defeated.has(tgt):
				complete_task(tid, grant_xp)
		elif cond == "trophy_hung":
			if hung.has(tgt):
				complete_task(tid, grant_xp)
		elif cond == "piece_placed":
			if placed_ids.has(tgt):
				complete_task(tid, grant_xp)


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_panel.offset_left = -244
	_panel.offset_top = 318
	_panel.offset_right = -16
	_panel.offset_bottom = 524
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = _make_style(Color(0.09, 0.07, 0.05, 0.78), Color(0.68, 0.52, 0.28, 0.80), 6, 6, 1)
	_panel.add_theme_stylebox_override("panel", sb)
	_root.add_child(_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 4)
	vb.add_child(hdr)

	_toggle_btn = Button.new()
	_toggle_btn.text = "Tasks [J] (0/%d) [v]" % _tasks.size()
	_toggle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_toggle_btn.add_theme_font_size_override("font_size", 10)
	_toggle_btn.pressed.connect(toggle_tracker)
	hdr.add_child(_toggle_btn)

	_journal_btn = Button.new()
	_journal_btn.text = tr("TASKS_BTN_ALL")
	_journal_btn.custom_minimum_size = Vector2(34, 0)
	_journal_btn.add_theme_font_size_override("font_size", 10)
	_journal_btn.pressed.connect(open_journal)
	hdr.add_child(_journal_btn)

	_dismiss_btn = Button.new()
	_dismiss_btn.text = "X"
	_dismiss_btn.tooltip_text = tr("TASKS_DISMISS_TIP")
	_dismiss_btn.custom_minimum_size = Vector2(22, 0)
	_dismiss_btn.add_theme_font_size_override("font_size", 10)
	_dismiss_btn.pressed.connect(dismiss_tracker)
	hdr.add_child(_dismiss_btn)

	_cards_vbox = VBoxContainer.new()
	_cards_vbox.add_theme_constant_override("separation", 4)
	vb.add_child(_cards_vbox)


func _apply_static_texts() -> void:
	if _journal_btn != null:
		_journal_btn.text = tr("TASKS_BTN_ALL")
	if _dismiss_btn != null:
		_dismiss_btn.tooltip_text = tr("TASKS_DISMISS_TIP")
	if _journal_title_lbl != null:
		_journal_title_lbl.text = tr("JOURNAL_TITLE")
	if _journal_close_btn != null:
		_journal_close_btn.text = tr("JOURNAL_CLOSE")
	var f_keys: Dictionary = {&"all": "JOURNAL_FILTER_ALL", &"active": "JOURNAL_FILTER_ACTIVE", &"done": "JOURNAL_FILTER_DONE"}
	for fid_var: Variant in _journal_filter_btns.keys():
		var fid: StringName = fid_var as StringName
		var fb: Button = _journal_filter_btns[fid] as Button
		if f_keys.has(fid):
			fb.text = tr(String(f_keys[fid]))


func _build_journal_ui() -> void:
	_journal_bg = ColorRect.new()
	_journal_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_journal_bg.color = Color(0.03, 0.04, 0.06, 0.76)
	_journal_bg.visible = false
	add_child(_journal_bg)

	_journal_panel = PanelContainer.new()
	_journal_panel.set_anchors_preset(Control.PRESET_CENTER)
	_journal_panel.offset_left = -380
	_journal_panel.offset_top = -270
	_journal_panel.offset_right = 380
	_journal_panel.offset_bottom = 270
	_journal_panel.add_theme_stylebox_override("panel", _make_style(Color(0.09, 0.07, 0.05, 0.96), Color(0.68, 0.52, 0.28, 0.92), 8, 12, 2))
	_journal_bg.add_child(_journal_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_journal_panel.add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	vb.add_child(hdr)

	_journal_title_lbl = Label.new()
	_journal_title_lbl.text = tr("JOURNAL_TITLE")
	_journal_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_journal_title_lbl.add_theme_font_size_override("font_size", 16)
	_journal_title_lbl.modulate = Color(0.96, 0.84, 0.54)
	hdr.add_child(_journal_title_lbl)

	_journal_progress_lbl = Label.new()
	_journal_progress_lbl.add_theme_font_size_override("font_size", 12)
	_journal_progress_lbl.modulate = Color(0.84, 0.92, 0.78)
	hdr.add_child(_journal_progress_lbl)

	_journal_close_btn = Button.new()
	_journal_close_btn.text = tr("JOURNAL_CLOSE")
	_journal_close_btn.pressed.connect(close_journal)
	hdr.add_child(_journal_close_btn)

	_journal_progress_bar = ProgressBar.new()
	_journal_progress_bar.custom_minimum_size = Vector2(0, 8)
	_journal_progress_bar.max_value = maxf(1.0, float(_tasks.size()))
	_journal_progress_bar.show_percentage = false
	vb.add_child(_journal_progress_bar)

	var f_row: HBoxContainer = HBoxContainer.new()
	f_row.add_theme_constant_override("separation", 6)
	vb.add_child(f_row)
	for pair: Array in [[&"all", "JOURNAL_FILTER_ALL"], [&"active", "JOURNAL_FILTER_ACTIVE"], [&"done", "JOURNAL_FILTER_DONE"]]:
		var fid: StringName = pair[0] as StringName
		var btn: Button = Button.new()
		btn.text = tr(String(pair[1]))
		btn.custom_minimum_size = Vector2(72, 26)
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(func() -> void:
			_journal_filter = fid
			_refresh_journal()
		)
		f_row.add_child(btn)
		_journal_filter_btns[fid] = btn

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)

	_journal_list_vbox = VBoxContainer.new()
	_journal_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_journal_list_vbox.add_theme_constant_override("separation", 4)
	scroll.add_child(_journal_list_vbox)


func _refresh_journal() -> void:
	if _journal_list_vbox == null:
		return
	for ch: Node in _journal_list_vbox.get_children():
		_journal_list_vbox.remove_child(ch)
		ch.queue_free()

	var done_cnt: int = _completed.size()
	var total_cnt: int = _tasks.size()
	_journal_progress_bar.max_value = maxf(1.0, float(total_cnt))
	_journal_progress_bar.value = float(done_cnt)
	_journal_progress_lbl.text = "%d / %d" % [done_cnt, total_cnt]

	for fid_var: Variant in _journal_filter_btns.keys():
		var fid: StringName = fid_var as StringName
		var fb: Button = _journal_filter_btns[fid] as Button
		fb.modulate = Color(1.0, 0.88, 0.50) if fid == _journal_filter else Color(0.82, 0.80, 0.74)

	var last_phase: int = -1
	for t: Dictionary in _tasks:
		var tid: String = String(t["id"])
		var is_done: bool = _completed.has(tid)
		var is_unlocked: bool = _prereqs_met(t)
		var is_active: bool = (not is_done) and is_unlocked

		if _journal_filter == &"active" and not is_active:
			continue
		if _journal_filter == &"done" and not is_done:
			continue

		var ph: int = int(t.get("phase", 0))
		if ph != last_phase:
			last_phase = ph
			var ph_lbl: Label = Label.new()
			ph_lbl.text = ProgressionTasks.get_phase_name(ph)
			ph_lbl.add_theme_font_size_override("font_size", 13)
			ph_lbl.modulate = Color(0.96, 0.80, 0.42)
			_journal_list_vbox.add_child(ph_lbl)

		var row: PanelContainer = PanelContainer.new()
		var is_prim: bool = String(t.get("priority", "hint")) == "primary"
		var border_col: Color = Color(0.36, 0.78, 0.42, 0.75) if is_done else (Color(0.96, 0.78, 0.30, 0.85) if (is_active and is_prim) else (Color(0.45, 0.72, 0.92, 0.72) if is_active else Color(0.30, 0.28, 0.26, 0.50)))
		row.add_theme_stylebox_override("panel", _make_style(Color(0.12, 0.10, 0.08, 0.88), border_col, 4, 5, 1))
		var lbl: Label = Label.new()
		var badge: String = tr("JOURNAL_BADGE_DONE") if is_done else (tr("JOURNAL_BADGE_ACTIVE") if is_active else tr("JOURNAL_BADGE_LOCKED"))
		var suffix: String = _get_item_progress_suffix(t) if is_active else ""
		lbl.text = "%s %s%s — %s" % [badge, ProgressionTasks.get_task_title(t), suffix, ProgressionTasks.get_task_hint(t)]
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.modulate = Color(0.62, 0.94, 0.66) if is_done else (Color(1.0, 0.90, 0.58) if (is_active and is_prim) else (Color(0.84, 0.92, 0.98) if is_active else Color(0.56, 0.54, 0.50)))
		row.add_child(lbl)
		_journal_list_vbox.add_child(row)


func _make_style(bg_col: Color, border_col: Color, radius: int, pad: int, border_w: int) -> StyleBoxFlat:
	return UiStyle.panel(bg_col, border_col, radius, pad, border_w)
