class_name PauseMenuOverlay
extends CanvasLayer
## In-game Pause / Exit menu with embedded V7 SettingsPanel (shared by MainGame & GM Test Map).

signal resume_requested()
signal social_requested()
signal tasks_toggled()
signal save_requested()
signal exit_to_menu_requested()
signal quit_requested()
signal settings_changed(cfg_data: Dictionary)

var _main_card: PanelContainer = null
var _settings_panel: SettingsPanel = null
var _resume_btn: Button = null


func _ready() -> void:
	layer = 20
	visible = false
	_build_ui()


func is_open() -> bool:
	return visible


func is_settings_open() -> bool:
	return visible and _settings_panel != null and _settings_panel.visible


func open_menu() -> void:
	visible = true
	if _main_card != null:
		_main_card.visible = true
	if _settings_panel != null:
		_settings_panel.visible = false
	if _resume_btn != null:
		_resume_btn.grab_focus()


func close_menu() -> void:
	if _settings_panel != null:
		_settings_panel.visible = false
	if _main_card != null:
		_main_card.visible = true
	visible = false


func open_settings() -> void:
	visible = true
	if _main_card != null:
		_main_card.visible = false
	if _settings_panel != null:
		_settings_panel.visible = true
		_settings_panel.focus_default()


func handle_escape() -> bool:
	if is_settings_open():
		if _settings_panel != null:
			_settings_panel.visible = false
		if _main_card != null:
			_main_card.visible = true
		if _resume_btn != null:
			_resume_btn.grab_focus()
		return true
	close_menu()
	return false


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
	_main_card.custom_minimum_size = Vector2(360, 0)
	_main_card.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.10, 0.94), Color(0.73, 0.55, 0.31, 0.95), 8, 18, 2))
	center.add_child(_main_card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 9)
	_main_card.add_child(vbox)

	var title: Label = Label.new()
	title.text = "PAUSED — MENU"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.modulate = Color(0.96, 0.81, 0.46)
	vbox.add_child(title)

	vbox.add_child(HSeparator.new())

	_resume_btn = _make_btn("Resume Game", Color(0.86, 0.96, 0.80), func() -> void: resume_requested.emit())
	vbox.add_child(_resume_btn)
	vbox.add_child(_make_btn("Settings", Color(0.94, 0.88, 0.72), open_settings))
	vbox.add_child(_make_btn("Online Players & Chat [O]", Color(0.88, 0.90, 0.94), func() -> void: social_requested.emit()))
	vbox.add_child(_make_btn("Toggle Guided Tasks [J]", Color(0.88, 0.90, 0.94), func() -> void: tasks_toggled.emit()))
	vbox.add_child(_make_btn("Save World Now", Color(0.84, 0.92, 0.82), func() -> void: save_requested.emit()))
	vbox.add_child(_make_btn("Save & Exit to Main Menu", Color(0.96, 0.80, 0.58), func() -> void: exit_to_menu_requested.emit()))
	var quit_btn: Button = _make_btn("Quit Game", Color(0.94, 0.70, 0.66), func() -> void: quit_requested.emit())
	quit_btn.visible = not OS.has_feature("web")
	vbox.add_child(quit_btn)

	_settings_panel = SettingsPanel.new()
	_settings_panel.visible = false
	_settings_panel.back_requested.connect(func() -> void:
		_settings_panel.visible = false
		_main_card.visible = true
		_resume_btn.grab_focus()
	)
	_settings_panel.settings_applied.connect(func(cfg: Dictionary) -> void:
		settings_changed.emit(cfg)
	)
	center.add_child(_settings_panel)


func _make_btn(txt: String, col: Color, cb: Callable) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, 36)
	b.modulate = col
	b.pressed.connect(cb)
	return b


func _make_style(bg_col: Color, border_col: Color, radius: int, pad: int, border_w: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	return sb
