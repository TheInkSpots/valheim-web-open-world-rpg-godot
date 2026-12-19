class_name TaskTracker
extends CanvasLayer
## Collapsible Hugin-inspired Viking Objectives tracker anchored below the minimap.
## Shows at most 1 Primary Path task + 2 Context Hints; toggle anytime with [J].
## Strictly event-driven (no per-frame inventory polling).

var _player: PlayerController = null
var _root: Control = null
var _panel: PanelContainer = null
var _cards_vbox: VBoxContainer = null
var _toggle_btn: Button = null
var _collapsed: bool = false
var _completed: Dictionary = {} # task_id (String) -> true
var _tasks: Array[Dictionary] = []


func _ready() -> void:
	layer = 6
	_tasks = ProgressionTasks.get_all_tasks()
	_collapsed = not GameConfig.show_guided_tasks
	var saved_done: Array = SaveManager.world_deltas.get("completed_tasks", [])
	for tid_var: Variant in saved_done:
		_completed[String(tid_var)] = true
	_build_ui()
	EventBus.task_event_triggered.connect(_on_task_event)
	EventBus.player_foods_changed.connect(_on_foods_changed)
	refresh_ui()


func bind_player(player: PlayerController) -> void:
	_player = player
	if _player != null:
		_player.inventory_component.inventory_changed.connect(_on_inventory_changed)
	_evaluate_inventory_tasks()
	refresh_ui()


func toggle_tracker() -> void:
	_collapsed = not _collapsed
	GameConfig.show_guided_tasks = not _collapsed
	refresh_ui()


func reset_tasks() -> void:
	_completed.clear()
	SaveManager.world_deltas["completed_tasks"] = []
	_evaluate_inventory_tasks()
	refresh_ui()


func complete_task(task_id: String) -> void:
	if task_id.is_empty() or _completed.has(task_id):
		return
	_completed[task_id] = true
	SaveManager.world_deltas["completed_tasks"] = _completed.keys()
	SaveManager.has_unsaved_changes = true
	for t: Dictionary in _tasks:
		if String(t["id"]) == task_id:
			EventBus.notification_posted.emit("Objective Complete: %s!" % String(t["title"]), Color(0.62, 0.98, 0.68))
			break
	refresh_ui()


func get_active_tasks() -> Array[Dictionary]:
	var primaries: Array[Dictionary] = []
	var hints: Array[Dictionary] = []
	for t: Dictionary in _tasks:
		var tid: String = String(t["id"])
		if _completed.has(tid):
			continue
		var prereqs_ok: bool = true
		for pr_var: Variant in t.get("prereqs", []):
			if not _completed.has(String(pr_var)):
				prereqs_ok = false
				break
		if not prereqs_ok:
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


func refresh_ui() -> void:
	if _cards_vbox == null:
		return
	for ch: Node in _cards_vbox.get_children():
		ch.queue_free()
	var active: Array[Dictionary] = get_active_tasks()
	_cards_vbox.visible = not _collapsed
	_toggle_btn.text = "Tasks [J] [v]" if not _collapsed else "Tasks [J] [>] (%d)" % active.size()
	if _collapsed:
		return
	if active.is_empty():
		var done_lbl: Label = Label.new()
		done_lbl.text = "All guided tasks complete!"
		done_lbl.add_theme_font_size_override("font_size", 10)
		done_lbl.modulate = Color(0.62, 0.96, 0.68)
		_cards_vbox.add_child(done_lbl)
		return
	for t: Dictionary in active:
		var card: Button = Button.new()
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_theme_font_size_override("font_size", 10)
		var is_prim: bool = String(t.get("priority", "hint")) == "primary"
		var icon: String = "[!]" if is_prim else "[-]"
		card.text = "%s %s\n%s" % [icon, String(t["title"]), String(t["hint"])]
		card.modulate = Color(1.0, 0.90, 0.56) if is_prim else Color(0.84, 0.92, 0.98)
		card.pressed.connect(_on_task_card_clicked.bind(t))
		_cards_vbox.add_child(card)


func _on_task_card_clicked(task: Dictionary) -> void:
	var msg: String = "%s — %s" % [String(task["title"]), String(task["hint"])]
	EventBus.notification_posted.emit(msg, Color(0.96, 0.86, 0.48))


func _on_inventory_changed() -> void:
	_evaluate_inventory_tasks()


func _on_foods_changed(food_slots: Array) -> void:
	if food_slots.size() >= 3:
		complete_task("t_eat_three")


func _on_task_event(event_kind: StringName, target_id: StringName, _amount: int) -> void:
	var ev_s: String = String(event_kind)
	var tgt_s: String = String(target_id)
	for t: Dictionary in _tasks:
		var tid: String = String(t["id"])
		if _completed.has(tid):
			continue
		if String(t["condition"]) == ev_s and String(t["target"]) == tgt_s:
			complete_task(tid)
	if ev_s == "boss_defeated" or ev_s == "ore_smelted" or ev_s == "item_crafted":
		_evaluate_inventory_tasks()


func _evaluate_inventory_tasks() -> void:
	if _player == null or _player.inventory_component == null:
		return
	var inv: InventoryComponent = _player.inventory_component
	var defeated: Array = SaveManager.world_deltas.get("defeated_bosses", [])
	for t: Dictionary in _tasks:
		var tid: String = String(t["id"])
		if _completed.has(tid):
			continue
		var cond: String = String(t["condition"])
		if cond == "own_items":
			var all_met: bool = true
			for req_part: String in String(t["target"]).split(","):
				var pair: PackedStringArray = req_part.split(":")
				if pair.size() == 2 and not inv.has_item(StringName(pair[0]), int(pair[1])):
					all_met = false
					break
			if all_met:
				complete_task(tid)
		elif cond == "boss_defeated":
			if defeated.has(String(t["target"])):
				complete_task(tid)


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
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.07, 0.05, 0.78)
	sb.border_color = Color(0.68, 0.52, 0.28, 0.80)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(6)
	_panel.add_theme_stylebox_override("panel", sb)
	_root.add_child(_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(vb)

	_toggle_btn = Button.new()
	_toggle_btn.text = "Tasks [J] [v]"
	_toggle_btn.add_theme_font_size_override("font_size", 11)
	_toggle_btn.pressed.connect(toggle_tracker)
	vb.add_child(_toggle_btn)

	_cards_vbox = VBoxContainer.new()
	_cards_vbox.add_theme_constant_override("separation", 4)
	vb.add_child(_cards_vbox)
