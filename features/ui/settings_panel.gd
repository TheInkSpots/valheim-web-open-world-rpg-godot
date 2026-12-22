class_name SettingsPanel
extends PanelContainer
## Tabbed Settings Drawer (General / Graphics / Audio / Controls / Gameplay) persisted via ConfigFile.
## V8: Language picker (English / 繁體中文) with live refresh, dev pseudolocalization toggle,
## save-folder location picker/reset/open, and web browser-shortcut rebind guard.

signal back_requested()
signal settings_applied(cfg_data: Dictionary)

const REBIND_ACTIONS: Array[Array] = [
	["move_forward", "ACTION_MOVE_FORWARD"],
	["move_back", "ACTION_MOVE_BACK"],
	["move_left", "ACTION_MOVE_LEFT"],
	["move_right", "ACTION_MOVE_RIGHT"],
	["jump", "ACTION_JUMP"],
	["sprint", "ACTION_SPRINT"],
	["sneak", "ACTION_SNEAK"],
	["interact", "ACTION_INTERACT"],
	["forsaken_power", "ACTION_FORSAKEN_POWER"],
	["toggle_map", "ACTION_TOGGLE_MAP"],
	["toggle_inventory", "ACTION_TOGGLE_INVENTORY"],
]

const TAB_TITLE_KEYS: Array[String] = [
	"SETTINGS_TAB_GENERAL",
	"SETTINGS_TAB_GRAPHICS",
	"SETTINGS_TAB_AUDIO",
	"SETTINGS_TAB_CONTROLS",
	"SETTINGS_TAB_GAMEPLAY",
]

var _draft: Dictionary = {}
var _snapshot: Dictionary = {}
var _capturing_action: String = ""
var _bind_buttons: Dictionary = {}
var _action_labels: Dictionary = {}
var _tabs: TabContainer = null
var _lang_option: OptionButton = null
var _save_loc_lbl: Label = null
var _dir_dialog: FileDialog = null
var _preset_btn: Button = null
var _fps_btn: Button = null
var _status_lbl: Label = null
var _revert_btn: Button = null
var _apply_btn: Button = null
var _revert_timer: float = 0.0
var _revert_active: bool = false


func _ready() -> void:
	_snapshot = ProfileStore.load_settings()
	if not _snapshot.has("general") or not (_snapshot["general"] is Dictionary):
		_snapshot["general"] = {}
	var gen_snap: Dictionary = _snapshot["general"] as Dictionary
	if String(gen_snap.get("language", "")).is_empty():
		gen_snap["language"] = LocaleManager.current_locale
	_draft = _snapshot.duplicate(true)
	_build_ui()
	EventBus.language_changed.connect(_on_language_changed)
	SaveManager.save_location_changed.connect(_on_save_location_changed)


func _exit_tree() -> void:
	if EventBus.language_changed.is_connected(_on_language_changed):
		EventBus.language_changed.disconnect(_on_language_changed)
	if SaveManager.save_location_changed.is_connected(_on_save_location_changed):
		SaveManager.save_location_changed.disconnect(_on_save_location_changed)


func _process(delta: float) -> void:
	if not _revert_active:
		return
	_revert_timer -= delta
	if _revert_timer <= 0.0:
		_on_revert()
	elif _revert_btn != null:
		_revert_btn.text = tr("SETTINGS_REVERT_FMT") % ceili(_revert_timer)


func _input(event: InputEvent) -> void:
	if _capturing_action.is_empty():
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kev: InputEventKey = event as InputEventKey
		var kc: Key = kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
		if kc == KEY_ESCAPE:
			_capturing_action = ""
			_refresh_bind_labels()
			_status_lbl.text = tr("SETTINGS_REBIND_CANCELLED")
			get_viewport().set_input_as_handled()
			return
		var guard_err: String = BrowserShortcutGuard.validate_rebind_key(kc, OS.has_feature("web"))
		if not guard_err.is_empty():
			_status_lbl.text = tr(guard_err)
			_capturing_action = ""
			_refresh_bind_labels()
			get_viewport().set_input_as_handled()
			return
		var conflict_key: String = _find_key_conflict(_capturing_action, int(kc))
		if not conflict_key.is_empty():
			_status_lbl.text = tr("SETTINGS_REBIND_CONFLICT_FMT") % [OS.get_keycode_string(kc), tr(conflict_key)]
			_capturing_action = ""
			_refresh_bind_labels()
			get_viewport().set_input_as_handled()
			return
		var binds: Dictionary = _draft["controls"]["keybinds"]
		binds[_capturing_action] = int(kc)
		_status_lbl.text = tr("SETTINGS_REBIND_BOUND_FMT") % [tr(_action_label_key(_capturing_action)), OS.get_keycode_string(kc)]
		_capturing_action = ""
		_refresh_bind_labels()
		get_viewport().set_input_as_handled()


func focus_default() -> void:
	if _apply_btn != null:
		_apply_btn.grab_focus()


func _build_ui() -> void:
	custom_minimum_size = Vector2(580, 0)
	add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.10, 0.90), Color(0.73, 0.55, 0.31, 0.95), 8, 16, 2))

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	vb.add_child(hdr)
	var title: Label = Label.new()
	title.text = "SETTINGS_TITLE"
	title.add_theme_font_size_override("font_size", 20)
	title.modulate = Color(0.93, 0.86, 0.72)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	var back_btn: Button = Button.new()
	back_btn.text = "UI_BACK"
	back_btn.pressed.connect(func() -> void: back_requested.emit())
	hdr.add_child(back_btn)

	_tabs = TabContainer.new()
	_tabs.custom_minimum_size = Vector2(0, 300)
	vb.add_child(_tabs)

	_tabs.add_child(_build_general_tab())
	_tabs.add_child(_build_graphics_tab())
	_tabs.add_child(_build_audio_tab())
	_tabs.add_child(_build_controls_tab())
	_tabs.add_child(_build_gameplay_tab())

	var foot: HBoxContainer = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	vb.add_child(foot)
	_revert_btn = Button.new()
	_revert_btn.text = tr("SETTINGS_REVERT")
	_revert_btn.pressed.connect(_on_revert)
	foot.add_child(_revert_btn)
	_apply_btn = Button.new()
	_apply_btn.text = tr("SETTINGS_APPLY")
	_apply_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_btn.modulate = Color(0.84, 0.96, 0.78)
	_apply_btn.pressed.connect(_on_apply)
	foot.add_child(_apply_btn)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.modulate = Color(0.86, 0.80, 0.68)
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_status_lbl)

	_refresh_localized_texts()


func _build_general_tab() -> VBoxContainer:
	var t: VBoxContainer = VBoxContainer.new()
	t.add_theme_constant_override("separation", 10)

	var lang_row: HBoxContainer = HBoxContainer.new()
	lang_row.add_theme_constant_override("separation", 10)
	t.add_child(lang_row)
	var lang_lbl: Label = Label.new()
	lang_lbl.text = "SETTINGS_LANGUAGE"
	lang_lbl.custom_minimum_size = Vector2(130, 0)
	lang_row.add_child(lang_lbl)
	_lang_option = OptionButton.new()
	_lang_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var locales: PackedStringArray = LocaleManager.get_supported_locales()
	for i: int in range(locales.size()):
		var loc: String = locales[i]
		_lang_option.add_item(LocaleManager.get_locale_display_name(loc), i)
		_lang_option.set_item_metadata(i, loc)
	_lang_option.item_selected.connect(_on_lang_selected)
	lang_row.add_child(_lang_option)
	_sync_lang_option()

	if OS.is_debug_build() or GameConfig.gm_console_enabled:
		var pseudo_chk: CheckButton = CheckButton.new()
		pseudo_chk.text = "SETTINGS_PSEUDO"
		pseudo_chk.button_pressed = TranslationServer.pseudolocalization_enabled
		pseudo_chk.toggled.connect(func(on: bool) -> void: LocaleManager.set_pseudolocalization(on))
		t.add_child(pseudo_chk)

	t.add_child(HSeparator.new())
	var save_hdr: Label = Label.new()
	save_hdr.text = "SAVE_LOCATION_HEADER"
	save_hdr.add_theme_font_size_override("font_size", 13)
	save_hdr.modulate = Color(0.92, 0.84, 0.66)
	t.add_child(save_hdr)

	_save_loc_lbl = Label.new()
	_save_loc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save_loc_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_save_loc_lbl.add_theme_font_size_override("font_size", 11)
	_save_loc_lbl.modulate = Color(0.80, 0.84, 0.88)
	t.add_child(_save_loc_lbl)

	if SaveManager.supports_custom_location():
		var btn_row: HBoxContainer = HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 6)
		t.add_child(btn_row)
		var open_btn: Button = Button.new()
		open_btn.text = "SAVE_OPEN_FOLDER"
		open_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		open_btn.pressed.connect(func() -> void: SaveManager.open_save_folder())
		btn_row.add_child(open_btn)
		var chg_btn: Button = Button.new()
		chg_btn.text = "SAVE_CHANGE_FOLDER"
		chg_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chg_btn.pressed.connect(_on_change_folder_pressed)
		btn_row.add_child(chg_btn)
		var rst_btn: Button = Button.new()
		rst_btn.text = "SAVE_RESET_FOLDER"
		rst_btn.pressed.connect(_on_reset_folder_pressed)
		btn_row.add_child(rst_btn)
	else:
		var hint_lbl: Label = Label.new()
		hint_lbl.text = "SAVE_LOCATION_WEB_HINT"
		hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint_lbl.add_theme_font_size_override("font_size", 11)
		hint_lbl.modulate = Color(0.76, 0.80, 0.84)
		t.add_child(hint_lbl)
	return t


func _build_graphics_tab() -> VBoxContainer:
	var t: VBoxContainer = VBoxContainer.new()
	t.add_theme_constant_override("separation", 10)
	var gfx: Dictionary = _draft["graphics"]
	_preset_btn = Button.new()
	_preset_btn.pressed.connect(func() -> void:
		var opts: PackedStringArray = PackedStringArray(["Low", "Medium", "High"])
		var ni: int = (opts.find(String(gfx.get("preset", "Medium"))) + 1) % opts.size()
		gfx["preset"] = opts[ni]
		_preset_btn.text = tr("SETTINGS_PRESET_FMT") % _preset_label(opts[ni])
	)
	t.add_child(_preset_btn)
	t.add_child(_make_slider_row("SETTINGS_RENDER_SCALE", 0.5, 1.0, 0.05, float(gfx.get("render_scale", 1.0)), func(v: float) -> void: gfx["render_scale"] = v))
	t.add_child(_make_slider_row("SETTINGS_DRAW_DISTANCE", 0.6, 1.4, 0.1, float(gfx.get("draw_distance", 1.0)), func(v: float) -> void: gfx["draw_distance"] = v))
	var sh_chk: CheckButton = CheckButton.new()
	sh_chk.text = "SETTINGS_SHADOWS"
	sh_chk.button_pressed = bool(gfx.get("shadows", true))
	sh_chk.toggled.connect(func(on: bool) -> void: gfx["shadows"] = on)
	t.add_child(sh_chk)
	var fog_chk: CheckButton = CheckButton.new()
	fog_chk.text = "SETTINGS_FOG"
	fog_chk.button_pressed = bool(gfx.get("fog_enabled", true))
	fog_chk.toggled.connect(func(on: bool) -> void: gfx["fog_enabled"] = on)
	t.add_child(fog_chk)
	_fps_btn = Button.new()
	_fps_btn.pressed.connect(func() -> void:
		var caps: Array[int] = [30, 60, 0]
		var ni: int = (caps.find(int(gfx.get("fps_cap", 60))) + 1) % caps.size()
		gfx["fps_cap"] = caps[ni]
		_fps_btn.text = tr("SETTINGS_FPS_FMT") % (tr("SETTINGS_FPS_UNLIMITED") if caps[ni] == 0 else str(caps[ni]))
	)
	t.add_child(_fps_btn)
	return t


func _build_audio_tab() -> VBoxContainer:
	var t: VBoxContainer = VBoxContainer.new()
	t.add_theme_constant_override("separation", 10)
	var aud: Dictionary = _draft["audio"]
	t.add_child(_make_slider_row("SETTINGS_MASTER", 0.0, 1.0, 0.05, float(aud.get("master", 0.85)), func(v: float) -> void: aud["master"] = v))
	t.add_child(_make_slider_row("SETTINGS_MUSIC", 0.0, 1.0, 0.05, float(aud.get("music", 0.65)), func(v: float) -> void: aud["music"] = v))
	t.add_child(_make_slider_row("SETTINGS_SFX", 0.0, 1.0, 0.05, float(aud.get("sfx", 0.85)), func(v: float) -> void: aud["sfx"] = v))
	t.add_child(_make_slider_row("SETTINGS_AMBIENT", 0.0, 1.0, 0.05, float(aud.get("ambient", 0.70)), func(v: float) -> void: aud["ambient"] = v))
	return t


func _build_controls_tab() -> ScrollContainer:
	var sc: ScrollContainer = ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var t: VBoxContainer = VBoxContainer.new()
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_constant_override("separation", 6)
	sc.add_child(t)
	var ctl: Dictionary = _draft["controls"]
	t.add_child(_make_slider_row("SETTINGS_MOUSE_SENS", 0.2, 2.5, 0.1, float(ctl.get("mouse_sens", 1.0)), func(v: float) -> void: ctl["mouse_sens"] = v))
	var inv_chk: CheckButton = CheckButton.new()
	inv_chk.text = "SETTINGS_INVERT_Y"
	inv_chk.button_pressed = bool(ctl.get("invert_y", false))
	inv_chk.toggled.connect(func(on: bool) -> void: ctl["invert_y"] = on)
	t.add_child(inv_chk)
	for pair: Array in REBIND_ACTIONS:
		var act_id: String = String(pair[0])
		var act_key: String = String(pair[1])
		var row: HBoxContainer = HBoxContainer.new()
		var lbl: Label = Label.new()
		lbl.text = act_key
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		_action_labels[act_id] = lbl
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(120, 26)
		btn.pressed.connect(func() -> void:
			_capturing_action = act_id
			btn.text = tr("SETTINGS_PRESS_KEY")
			_status_lbl.text = tr("SETTINGS_PRESS_KEY_FMT") % tr(act_key)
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
	task_chk.text = "SETTINGS_SHOW_TASKS"
	task_chk.button_pressed = bool(gmp.get("show_tasks", true))
	task_chk.toggled.connect(func(on: bool) -> void: gmp["show_tasks"] = on)
	t.add_child(task_chk)
	t.add_child(_make_slider_row("SETTINGS_HUD_SCALE", 0.75, 1.25, 0.05, float(gmp.get("hud_scale", 1.0)), func(v: float) -> void: gmp["hud_scale"] = v))
	t.add_child(_make_slider_row("SETTINGS_CAM_SHAKE", 0.0, 1.5, 0.1, float(gmp.get("cam_shake", 1.0)), func(v: float) -> void: gmp["cam_shake"] = v))
	return t


func _make_slider_row(lbl_key: String, min_v: float, max_v: float, step_v: float, cur_v: float, on_change: Callable) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var lbl: Label = Label.new()
	lbl.text = lbl_key
	lbl.custom_minimum_size = Vector2(130, 0)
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


func _preset_label(preset: String) -> String:
	match preset:
		"Low":
			return tr("SETTINGS_PRESET_LOW")
		"High":
			return tr("SETTINGS_PRESET_HIGH")
		_:
			return tr("SETTINGS_PRESET_MEDIUM")


func _action_label_key(act_id: String) -> String:
	for pair: Array in REBIND_ACTIONS:
		if String(pair[0]) == act_id:
			return String(pair[1])
	return act_id


func _sync_lang_option() -> void:
	if _lang_option == null:
		return
	var target_loc: String = String((_draft.get("general", {}) as Dictionary).get("language", LocaleManager.current_locale))
	for i: int in range(_lang_option.item_count):
		if String(_lang_option.get_item_metadata(i)) == target_loc:
			_lang_option.select(i)
			return


func _on_lang_selected(idx: int) -> void:
	if _lang_option == null:
		return
	var loc: String = String(_lang_option.get_item_metadata(idx))
	if not _draft.has("general"):
		_draft["general"] = {}
	(_draft["general"] as Dictionary)["language"] = loc
	LocaleManager.apply_locale(loc, false)


func _on_language_changed(_locale: String) -> void:
	_refresh_localized_texts()


func _on_save_location_changed(_display_path: String) -> void:
	_refresh_save_location_label()


func _refresh_save_location_label() -> void:
	if _save_loc_lbl == null:
		return
	var path_disp: String = SaveManager.get_save_directory_display()
	_save_loc_lbl.text = tr("SAVE_LOCATION_FMT") % path_disp
	_save_loc_lbl.tooltip_text = path_disp


func _refresh_localized_texts() -> void:
	if _tabs != null:
		for i: int in range(mini(_tabs.get_tab_count(), TAB_TITLE_KEYS.size())):
			_tabs.set_tab_title(i, tr(TAB_TITLE_KEYS[i]))
	if _preset_btn != null:
		var gfx: Dictionary = _draft.get("graphics", {})
		_preset_btn.text = tr("SETTINGS_PRESET_FMT") % _preset_label(String(gfx.get("preset", "Medium")))
	if _fps_btn != null:
		var cap: int = int((_draft.get("graphics", {}) as Dictionary).get("fps_cap", 60))
		_fps_btn.text = tr("SETTINGS_FPS_FMT") % (tr("SETTINGS_FPS_UNLIMITED") if cap == 0 else str(cap))
	if _revert_btn != null and not _revert_active:
		_revert_btn.text = tr("SETTINGS_REVERT")
	if _apply_btn != null:
		_apply_btn.text = tr("SETTINGS_KEEP") if _revert_active else tr("SETTINGS_APPLY")
	_refresh_save_location_label()
	_refresh_bind_labels()
	_sync_lang_option()


func _on_change_folder_pressed() -> void:
	if _dir_dialog == null:
		_dir_dialog = FileDialog.new()
		_dir_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
		_dir_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_dir_dialog.size = Vector2i(760, 480)
		_dir_dialog.dir_selected.connect(_on_dir_selected)
		add_child(_dir_dialog)
	_dir_dialog.title = tr("SAVE_PICK_FOLDER_TITLE")
	_dir_dialog.current_dir = SaveManager.get_save_directory_display()
	_dir_dialog.popup_centered()


func _on_dir_selected(dir: String) -> void:
	var err_key: String = SaveManager.set_save_directory(dir)
	if err_key.is_empty():
		_status_lbl.modulate = Color(0.62, 0.96, 0.66)
		_status_lbl.text = tr("SAVE_LOCATION_CHANGED_FMT") % SaveManager.get_save_directory_display()
	else:
		_status_lbl.modulate = Color(1.0, 0.48, 0.40)
		_status_lbl.text = tr(err_key)


func _on_reset_folder_pressed() -> void:
	var err_key: String = SaveManager.reset_save_directory()
	if err_key.is_empty():
		_status_lbl.modulate = Color(0.62, 0.96, 0.66)
		_status_lbl.text = tr("SAVE_LOCATION_CHANGED_FMT") % SaveManager.get_save_directory_display()
	else:
		_status_lbl.modulate = Color(1.0, 0.48, 0.40)
		_status_lbl.text = tr(err_key)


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
				btn.text = tr("UI_UNBOUND")
		else:
			btn.text = tr("UI_UNBOUND")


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
		_apply_btn.text = tr("SETTINGS_APPLY")
		_revert_btn.text = tr("SETTINGS_REVERT")
		_status_lbl.modulate = Color(0.86, 0.80, 0.68)
		_status_lbl.text = tr("SETTINGS_STATUS_DISPLAY_CONFIRMED")
		return
	var prev_gfx: Dictionary = _snapshot.get("graphics", {})
	var new_gfx: Dictionary = _draft.get("graphics", {})
	var gfx_changed: bool = prev_gfx != new_gfx
	ProfileStore.save_settings(_draft)
	ProfileStore.apply_settings(_draft, get_tree())
	settings_applied.emit(_draft)
	_status_lbl.modulate = Color(0.86, 0.80, 0.68)
	if gfx_changed:
		_revert_active = true
		_revert_timer = 10.0
		_apply_btn.text = tr("SETTINGS_KEEP")
		_status_lbl.text = tr("SETTINGS_STATUS_APPLIED_REVERT")
	else:
		_snapshot = _draft.duplicate(true)
		_revert_active = false
		_apply_btn.text = tr("SETTINGS_APPLY")
		_revert_btn.text = tr("SETTINGS_REVERT")
		_status_lbl.text = tr("SETTINGS_STATUS_SAVED")


func _on_revert() -> void:
	_draft = _snapshot.duplicate(true)
	ProfileStore.save_settings(_draft)
	ProfileStore.apply_settings(_draft, get_tree())
	_revert_active = false
	_apply_btn.text = tr("SETTINGS_APPLY")
	_revert_btn.text = tr("SETTINGS_REVERT")
	_refresh_localized_texts()
	_status_lbl.modulate = Color(0.86, 0.80, 0.68)
	_status_lbl.text = tr("SETTINGS_STATUS_REVERTED")


func _make_style(bg_col: Color, border_col: Color, radius: int, pad: int, border_w: int) -> StyleBoxFlat:
	return UiStyle.panel(bg_col, border_col, radius, pad, border_w)
