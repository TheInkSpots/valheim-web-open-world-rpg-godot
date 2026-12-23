class_name PauseMenuOverlay
extends CanvasLayer
## In-game Pause / Exit menu with embedded SettingsPanel (shared by MainGame & GM Test Map).
## V8: "Save World As..." dialog (save name + resolved save location preview, overwrite
## confirmation, web .vweb download), Fullscreen + Keyboard Lock button, localized labels.
## View only (MVP): it emits intent signals; the owning scene performs the actual save.

signal resume_requested()
signal social_requested()
signal tasks_toggled()
signal admin_console_requested()
signal save_requested()
signal save_as_requested(save_name: String)
signal download_requested()
signal exit_to_menu_requested()
signal quit_requested()
signal settings_changed(cfg_data: Dictionary)

var _main_card: PanelContainer = null
var _settings_panel: SettingsPanel = null
var _save_as_card: PanelContainer = null
var _resume_btn: Button = null
var _save_name_input: LineEdit = null
var _save_preview_lbl: Label = null
var _save_status_lbl: Label = null
var _dir_dialog: FileDialog = null
var _pending_overwrite: String = ""


func _ready() -> void:
	layer = 20
	visible = false
	_build_ui()


func _exit_tree() -> void:
	if EventBus.language_changed.is_connected(_on_language_changed):
		EventBus.language_changed.disconnect(_on_language_changed)
	if SaveManager.save_location_changed.is_connected(_on_save_location_changed):
		SaveManager.save_location_changed.disconnect(_on_save_location_changed)


func is_open() -> bool:
	return visible


func is_settings_open() -> bool:
	return visible and _settings_panel != null and _settings_panel.visible


func is_save_as_open() -> bool:
	return visible and _save_as_card != null and _save_as_card.visible


func open_menu() -> void:
	visible = true
	_show_card(_main_card)
	if _resume_btn != null:
		_resume_btn.grab_focus()


func close_menu() -> void:
	_show_card(_main_card)
	visible = false


func open_settings() -> void:
	visible = true
	_show_card(_settings_panel)
	_settings_panel.focus_default()


func open_save_as() -> void:
	visible = true
	_pending_overwrite = ""
	_save_name_input.text = SaveManager.active_world_name
	_save_status_lbl.text = ""
	_refresh_save_preview()
	_show_card(_save_as_card)
	_save_name_input.grab_focus()
	_save_name_input.select_all()


## Shows the outcome of a Save As request (called back by the owning scene).
func report_save_result(ok: bool) -> void:
	if _save_status_lbl == null:
		return
	if ok:
		_save_status_lbl.modulate = Color(0.62, 0.96, 0.66)
		_save_status_lbl.text = tr("SAVE_OK_FMT") % [SaveManager.active_world_name, SaveManager.last_save_location]
		_pending_overwrite = ""
	else:
		_save_status_lbl.modulate = Color(1.0, 0.48, 0.40)
		_save_status_lbl.text = tr("SAVE_FAILED")


func handle_escape() -> bool:
	if is_settings_open() or is_save_as_open():
		_show_card(_main_card)
		if _resume_btn != null:
			_resume_btn.grab_focus()
		return true
	close_menu()
	return false


func _show_card(card: Control) -> void:
	for c: Control in [_main_card, _settings_panel, _save_as_card]:
		if c != null:
			c.visible = (c == card)


func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.04, 0.06, 0.66)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.add_child(center)

	_main_card = PanelContainer.new()
	_main_card.custom_minimum_size = Vector2(380, 0)
	_main_card.add_theme_stylebox_override("panel", UiStyle.panel(Color(0.06, 0.08, 0.10, 0.94), Color(0.73, 0.55, 0.31, 0.95), 8, 18, 2))
	center.add_child(_main_card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 9)
	_main_card.add_child(vbox)

	var title: Label = Label.new()
	title.text = "PAUSE_TITLE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.modulate = Color(0.96, 0.81, 0.46)
	vbox.add_child(title)

	vbox.add_child(HSeparator.new())

	_resume_btn = _make_btn("PAUSE_RESUME", Color(0.86, 0.96, 0.80), func() -> void: resume_requested.emit())
	vbox.add_child(_resume_btn)
	vbox.add_child(_make_btn("PAUSE_SETTINGS", Color(0.94, 0.88, 0.72), open_settings))
	vbox.add_child(_make_btn("PAUSE_SOCIAL", Color(0.88, 0.90, 0.94), func() -> void: social_requested.emit()))
	vbox.add_child(_make_btn("PAUSE_TASKS", Color(0.88, 0.90, 0.94), func() -> void: tasks_toggled.emit()))
	var admin_btn: Button = _make_btn("PAUSE_ADMIN_CONSOLE", Color(0.98, 0.84, 0.44), func() -> void: admin_console_requested.emit())
	admin_btn.visible = OS.is_debug_build() or GameConfig.gm_console_enabled
	vbox.add_child(admin_btn)
	vbox.add_child(_make_btn("PAUSE_SAVE_NOW", Color(0.84, 0.92, 0.82), func() -> void: save_requested.emit()))
	vbox.add_child(_make_btn("PAUSE_SAVE_AS", Color(0.84, 0.92, 0.82), open_save_as))
	if DisplayServer.get_name() != "headless":
		vbox.add_child(_make_btn("PAUSE_FULLSCREEN", Color(0.86, 0.88, 0.96), WebPlatformBridge.toggle_fullscreen))
	vbox.add_child(_make_btn("PAUSE_SAVE_EXIT", Color(0.96, 0.80, 0.58), func() -> void: exit_to_menu_requested.emit()))
	var quit_btn: Button = _make_btn("PAUSE_QUIT", Color(0.94, 0.70, 0.66), func() -> void: quit_requested.emit())
	quit_btn.visible = not OS.has_feature("web")
	vbox.add_child(quit_btn)

	_settings_panel = SettingsPanel.new()
	_settings_panel.visible = false
	_settings_panel.back_requested.connect(func() -> void:
		_show_card(_main_card)
		_resume_btn.grab_focus()
	)
	_settings_panel.settings_applied.connect(func(cfg: Dictionary) -> void:
		settings_changed.emit(cfg)
	)
	center.add_child(_settings_panel)

	_build_save_as_card(center)


func _build_save_as_card(parent: Control) -> void:
	_save_as_card = PanelContainer.new()
	_save_as_card.custom_minimum_size = Vector2(520, 0)
	_save_as_card.visible = false
	_save_as_card.add_theme_stylebox_override("panel", UiStyle.panel(Color(0.06, 0.08, 0.10, 0.96), Color(0.73, 0.55, 0.31, 0.95), 8, 18, 2))
	parent.add_child(_save_as_card)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_save_as_card.add_child(vb)

	var title: Label = Label.new()
	title.text = "SAVE_AS_TITLE"
	title.add_theme_font_size_override("font_size", 20)
	title.modulate = Color(0.96, 0.81, 0.46)
	vb.add_child(title)

	var name_lbl: Label = Label.new()
	name_lbl.text = "SAVE_AS_NAME"
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.modulate = Color(0.88, 0.80, 0.64)
	vb.add_child(name_lbl)

	_save_name_input = LineEdit.new()
	_save_name_input.max_length = SaveNamePolicy.MAX_LENGTH
	_save_name_input.placeholder_text = "SAVE_AS_NAME_PLACEHOLDER"
	_save_name_input.text_changed.connect(func(_t: String) -> void:
		_pending_overwrite = ""
		_refresh_save_preview()
	)
	_save_name_input.text_submitted.connect(func(_t: String) -> void: _on_save_as_pressed())
	vb.add_child(_save_name_input)

	_save_preview_lbl = Label.new()
	_save_preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_save_preview_lbl.add_theme_font_size_override("font_size", 11)
	_save_preview_lbl.modulate = Color(0.80, 0.84, 0.88)
	vb.add_child(_save_preview_lbl)

	_save_status_lbl = Label.new()
	_save_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_save_status_lbl.add_theme_font_size_override("font_size", 11)
	vb.add_child(_save_status_lbl)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)
	var cancel_btn: Button = _make_btn("UI_CANCEL", Color(0.94, 0.80, 0.72), func() -> void:
		_show_card(_main_card)
		_resume_btn.grab_focus()
	)
	row.add_child(cancel_btn)
	if OS.has_feature("web"):
		row.add_child(_make_btn("SAVE_DOWNLOAD_VWEB", Color(0.86, 0.88, 0.96), func() -> void: download_requested.emit()))
	elif SaveManager.supports_custom_location():
		row.add_child(_make_btn("SAVE_CHANGE_FOLDER", Color(0.86, 0.88, 0.96), _on_change_folder_pressed))
	var save_btn: Button = _make_btn("UI_SAVE", Color(0.84, 0.96, 0.78), _on_save_as_pressed)
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(save_btn)

	EventBus.language_changed.connect(_on_language_changed)
	SaveManager.save_location_changed.connect(_on_save_location_changed)


func _on_language_changed(_locale: String) -> void:
	if is_save_as_open():
		_refresh_save_preview()


func _on_save_location_changed(_display_path: String) -> void:
	if is_save_as_open():
		_refresh_save_preview()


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
		_save_status_lbl.modulate = Color(0.62, 0.96, 0.66)
		_save_status_lbl.text = tr("SAVE_LOCATION_CHANGED_FMT") % SaveManager.get_save_directory_display()
		_refresh_save_preview()
	else:
		_save_status_lbl.modulate = Color(1.0, 0.48, 0.40)
		_save_status_lbl.text = tr(err_key)


func _refresh_save_preview() -> void:
	var clean: String = SaveNamePolicy.sanitize(_save_name_input.text, SaveManager.active_world_name)
	_save_preview_lbl.text = tr("SAVE_AS_PREVIEW_FMT") % [clean, SaveManager.get_save_path_display(clean)]


func _on_save_as_pressed() -> void:
	var clean: String = SaveNamePolicy.sanitize(_save_name_input.text, SaveManager.active_world_name)
	var exists: bool = clean != SaveManager.active_world_name and SaveManager.has_saved_world(clean)
	if exists and _pending_overwrite != clean:
		_pending_overwrite = clean
		_save_status_lbl.modulate = Color(0.98, 0.84, 0.45)
		_save_status_lbl.text = tr("SAVE_AS_OVERWRITE_FMT") % clean
		return
	save_as_requested.emit(clean)


func _make_btn(txt: String, col: Color, cb: Callable) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, 36)
	b.modulate = col
	b.pressed.connect(cb)
	return b
