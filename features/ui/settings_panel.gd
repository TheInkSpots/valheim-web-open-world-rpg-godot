class_name SettingsPanel
extends PanelContainer
## Tabbed Settings Drawer (Graphics / Audio / Controls / Gameplay) persisted via ConfigFile.
## Includes duplicate-key conflict detection and Apply / Revert (10 s) guard on display changes.

signal back_requested()
signal settings_applied(cfg_data: Dictionary)

const REBIND_ACTIONS: Array[Array] = [
	["move_forward", "Move Forward"],
	["move_back", "Move Back"],
	["move_left", "Move Left"],
	["move_right", "Move Right"],
	["jump", "Jump"],
	["sprint", "Sprint"],
	["sneak", "Sneak / Crouch"],
	["interact", "Interact"],
	["forsaken_power", "Forsaken Power"],
	["toggle_map", "World Map"],
	["toggle_inventory", "Inventory"],
]

var _draft: Dictionary = {}
var _snapshot: Dictionary = {}
var _capturing_action: String = ""
var _bind_buttons: Dictionary = {}
var _status_lbl: Label = null
var _revert_btn: Button = null
var _apply_btn: Button = null
var _revert_timer: float = 0.0
var _revert_active: bool = false


func _ready() -> void:
	_snapshot = ProfileStore.load_settings()
	_draft = _snapshot.duplicate(true)
	_build_ui()


func _process(delta: float) -> void:
	if not _revert_active:
		return
	_revert_timer -= delta
	if _revert_timer <= 0.0:
		_on_revert()
	elif _revert_btn != null:
		_revert_btn.text = "Revert (%ds)" % ceili(_revert_timer)


func _input(event: InputEvent) -> void:
	if _capturing_action.is_empty():
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: Key = (event as InputEventKey).physical_keycode
		if kc == KEY_ESCAPE:
			_capturing_action = ""
			_refresh_bind_labels()
			_status_lbl.text = "Rebind cancelled."
			get_viewport().set_input_as_handled()
			return
		var conflict: String = _find_key_conflict(_capturing_action, int(kc))
		if not conflict.is_empty():
			_status_lbl.text = "Conflict: key %s is already bound to %s." % [OS.get_keycode_string(kc), conflict]
			_capturing_action = ""
			_refresh_bind_labels()
			get_viewport().set_input_as_handled()
			return
		var binds: Dictionary = _draft["controls"]["keybinds"]
		binds[_capturing_action] = int(kc)
		_status_lbl.text = "Bound %s to %s." % [_capturing_action, OS.get_keycode_string(kc)]
		_capturing_action = ""
		_refresh_bind_labels()
		get_viewport().set_input_as_handled()


func focus_default() -> void:
	if _apply_btn != null:
		_apply_btn.grab_focus()


func _build_ui() -> void:
	custom_minimum_size = Vector2(560, 0)
	add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.10, 0.90), Color(0.73, 0.55, 0.31, 0.95), 8, 16, 2))

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	vb.add_child(hdr)
	var title: Label = Label.new()
	title.text = "SETTINGS"
	title.add_theme_font_size_override("font_size", 20)
	title.modulate = Color(0.93, 0.86, 0.72)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	var back_btn: Button = Button.new()
	back_btn.text = "< Back"
	back_btn.pressed.connect(func() -> void: back_requested.emit())
	hdr.add_child(back_btn)

	var tabs: TabContainer = TabContainer.new()
	tabs.custom_minimum_size = Vector2(0, 290)
	vb.add_child(tabs)

	tabs.add_child(_build_graphics_tab())
	tabs.set_tab_title(0, "Graphics")
	tabs.add_child(_build_audio_tab())
	tabs.set_tab_title(1, "Audio")
	tabs.add_child(_build_controls_tab())
	tabs.set_tab_title(2, "Controls")
	tabs.add_child(_build_gameplay_tab())
	tabs.set_tab_title(3, "Gameplay")

	var foot: HBoxContainer = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	vb.add_child(foot)
	_revert_btn = Button.new()
	_revert_btn.text = "Revert"
	_revert_btn.pressed.connect(_on_revert)
	foot.add_child(_revert_btn)
	_apply_btn = Button.new()
	_apply_btn.text = "Apply & Save"
	_apply_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_btn.modulate = Color(0.84, 0.96, 0.78)
	_apply_btn.pressed.connect(_on_apply)
	foot.add_child(_apply_btn)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.modulate = Color(0.86, 0.80, 0.68)
	vb.add_child(_status_lbl)


func _build_graphics_tab() -> VBoxContainer:
	var t: VBoxContainer = VBoxContainer.new()
	t.add_theme_constant_override("separation", 10)
	var gfx: Dictionary = _draft["graphics"]
	var preset_btn: Button = Button.new()
	preset_btn.text = "Preset: %s" % String(gfx.get("preset", "Medium"))
	preset_btn.pressed.connect(func() -> void:
		var opts: PackedStringArray = PackedStringArray(["Low", "Medium", "High"])
		var ni: int = (opts.find(String(gfx.get("preset", "Medium"))) + 1) % opts.size()
		gfx["preset"] = opts[ni]
		preset_btn.text = "Preset: %s" % opts[ni]
	)
	t.add_child(preset_btn)
	t.add_child(_make_slider_row("Render Scale", 0.5, 1.0, 0.05, float(gfx.get("render_scale", 1.0)), func(v: float) -> void: gfx["render_scale"] = v))
	t.add_child(_make_slider_row("Draw Distance", 0.6, 1.4, 0.1, float(gfx.get("draw_distance", 1.0)), func(v: float) -> void: gfx["draw_distance"] = v))
	var sh_chk: CheckButton = CheckButton.new()
	sh_chk.text = "Sun Shadows (2-split WebGL)"
	sh_chk.button_pressed = bool(gfx.get("shadows", true))
	sh_chk.toggled.connect(func(on: bool) -> void: gfx["shadows"] = on)
	t.add_child(sh_chk)
	var fog_chk: CheckButton = CheckButton.new()
	fog_chk.text = "Atmospheric Fog"
	fog_chk.button_pressed = bool(gfx.get("fog_enabled", true))
	fog_chk.toggled.connect(func(on: bool) -> void: gfx["fog_enabled"] = on)
	t.add_child(fog_chk)
	var fps_btn: Button = Button.new()
	fps_btn.text = "FPS Cap: %s" % ("Unlimited" if int(gfx.get("fps_cap", 60)) == 0 else str(int(gfx.get("fps_cap", 60))))
	fps_btn.pressed.connect(func() -> void:
		var caps: Array[int] = [30, 60, 0]
		var ni: int = (caps.find(int(gfx.get("fps_cap", 60))) + 1) % caps.size()
		gfx["fps_cap"] = caps[ni]
		fps_btn.text = "FPS Cap: %s" % ("Unlimited" if caps[ni] == 0 else str(caps[ni]))
	)
	t.add_child(fps_btn)
	return t


func _build_audio_tab() -> VBoxContainer:
	var t: VBoxContainer = VBoxContainer.new()
	t.add_theme_constant_override("separation", 10)
	var aud: Dictionary = _draft["audio"]
	t.add_child(_make_slider_row("Master", 0.0, 1.0, 0.05, float(aud.get("master", 0.85)), func(v: float) -> void: aud["master"] = v))
	t.add_child(_make_slider_row("Music", 0.0, 1.0, 0.05, float(aud.get("music", 0.65)), func(v: float) -> void: aud["music"] = v))
	t.add_child(_make_slider_row("SFX", 0.0, 1.0, 0.05, float(aud.get("sfx", 0.85)), func(v: float) -> void: aud["sfx"] = v))
	t.add_child(_make_slider_row("Ambient", 0.0, 1.0, 0.05, float(aud.get("ambient", 0.70)), func(v: float) -> void: aud["ambient"] = v))
	return t


func _build_controls_tab() -> ScrollContainer:
	var sc: ScrollContainer = ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var t: VBoxContainer = VBoxContainer.new()
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_constant_override("separation", 6)
	sc.add_child(t)
	var ctl: Dictionary = _draft["controls"]
	t.add_child(_make_slider_row("Mouse Sens", 0.2, 2.5, 0.1, float(ctl.get("mouse_sens", 1.0)), func(v: float) -> void: ctl["mouse_sens"] = v))
	var inv_chk: CheckButton = CheckButton.new()
	inv_chk.text = "Invert Y Axis"
	inv_chk.button_pressed = bool(ctl.get("invert_y", false))
	inv_chk.toggled.connect(func(on: bool) -> void: ctl["invert_y"] = on)
	t.add_child(inv_chk)
	for pair: Array in REBIND_ACTIONS:
		var act_id: String = String(pair[0])
		var row: HBoxContainer = HBoxContainer.new()
		var lbl: Label = Label.new()
		lbl.text = String(pair[1])
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(120, 26)
		btn.pressed.connect(func() -> void:
			_capturing_action = act_id
			btn.text = "Press key..."
			_status_lbl.text = "Press a key for %s (Esc cancels)." % String(pair[1])
		)
		row.add_child(btn)
		_bind_buttons[act_id] = btn
		t.add_child(row)
	_refresh_bind_labels()
	return sc


func _build_gameplay_tab() -> VBoxContainer:
	var t: VBoxContainer = VBoxContainer.new()
	t.add_theme_constant_override("separation", 10)
	var gmp: Dictionary = _draft["gameplay"]
	var task_chk: CheckButton = CheckButton.new()
	task_chk.text = "Show Guided Task List"
	task_chk.button_pressed = bool(gmp.get("show_tasks", true))
	task_chk.toggled.connect(func(on: bool) -> void: gmp["show_tasks"] = on)
	t.add_child(task_chk)
	t.add_child(_make_slider_row("HUD Scale", 0.75, 1.25, 0.05, float(gmp.get("hud_scale", 1.0)), func(v: float) -> void: gmp["hud_scale"] = v))
	t.add_child(_make_slider_row("Camera Shake", 0.0, 1.5, 0.1, float(gmp.get("cam_shake", 1.0)), func(v: float) -> void: gmp["cam_shake"] = v))
	return t


func _make_slider_row(lbl_txt: String, min_v: float, max_v: float, step_v: float, cur_v: float, on_change: Callable) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var lbl: Label = Label.new()
	lbl.text = lbl_txt
	lbl.custom_minimum_size = Vector2(124, 0)
	row.add_child(lbl)
	var sl: HSlider = HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.value = cur_v
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var val_lbl: Label = Label.new()
	val_lbl.custom_minimum_size = Vector2(46, 0)
	val_lbl.text = "%.2f" % cur_v
	sl.value_changed.connect(func(v: float) -> void:
		val_lbl.text = "%.2f" % v
		on_change.call(v)
	)
	row.add_child(sl)
	row.add_child(val_lbl)
	return row


func _refresh_bind_labels() -> void:
	var binds: Dictionary = _draft["controls"]["keybinds"]
	for pair: Array in REBIND_ACTIONS:
		var act_id: String = String(pair[0])
		var btn: Button = _bind_buttons.get(act_id, null) as Button
		if btn == null:
			continue
		var kc: int = int(binds.get(act_id, 0))
		if kc > 0:
			btn.text = OS.get_keycode_string(kc as Key)
		elif InputMap.has_action(StringName(act_id)):
			var evs: Array[InputEvent] = InputMap.action_get_events(StringName(act_id))
			if not evs.is_empty() and evs[0] is InputEventKey:
				btn.text = OS.get_keycode_string((evs[0] as InputEventKey).physical_keycode)
			else:
				btn.text = "Unbound"
		else:
			btn.text = "Unbound"


func _find_key_conflict(target_act: String, keycode: int) -> String:
	var binds: Dictionary = _draft["controls"]["keybinds"]
	for pair: Array in REBIND_ACTIONS:
		var act_id: String = String(pair[0])
		if act_id == target_act:
			continue
		var kc: int = int(binds.get(act_id, 0))
		if kc == 0 and InputMap.has_action(StringName(act_id)):
			var evs: Array[InputEvent] = InputMap.action_get_events(StringName(act_id))
			if not evs.is_empty() and evs[0] is InputEventKey:
				kc = int((evs[0] as InputEventKey).physical_keycode)
		if kc == keycode:
			return String(pair[1])
	return ""


func _on_apply() -> void:
	if _revert_active:
		_snapshot = _draft.duplicate(true)
		_revert_active = false
		_apply_btn.text = "Apply & Save"
		_revert_btn.text = "Revert"
		_status_lbl.text = "Display settings confirmed."
		return
	var prev_gfx: Dictionary = _snapshot.get("graphics", {})
	var new_gfx: Dictionary = _draft.get("graphics", {})
	var gfx_changed: bool = prev_gfx != new_gfx
	ProfileStore.save_settings(_draft)
	ProfileStore.apply_settings(_draft, get_tree())
	settings_applied.emit(_draft)
	if gfx_changed:
		_revert_active = true
		_revert_timer = 10.0
		_apply_btn.text = "Keep Changes"
		_status_lbl.text = "Applied! Click Keep Changes or wait 10s to revert display changes."
	else:
		_snapshot = _draft.duplicate(true)
		_revert_active = false
		_apply_btn.text = "Apply & Save"
		_revert_btn.text = "Revert"
		_status_lbl.text = "Settings saved."


func _on_revert() -> void:
	_draft = _snapshot.duplicate(true)
	ProfileStore.save_settings(_draft)
	ProfileStore.apply_settings(_draft, get_tree())
	_revert_active = false
	_apply_btn.text = "Apply & Save"
	_revert_btn.text = "Revert"
	_refresh_bind_labels()
	_status_lbl.text = "Reverted to previous settings."


func _make_style(bg_col: Color, border_col: Color, radius: int, pad: int, border_w: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	return sb
