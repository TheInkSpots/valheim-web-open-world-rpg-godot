class_name CharacterSelectPanel
extends PanelContainer
## Saved Vikings carousel & creator drawer. Updates the live 3D campfire Viking immediately.

signal back_requested()
signal character_selected(char_data: Dictionary)
signal character_preview_changed(char_data: Dictionary)

const SKIN_SWATCHES: Array[String] = ["#e4c09f", "#d9b18c", "#b88760", "#8b5d3f"]
const HAIR_SWATCHES: Array[String] = ["#8c572b", "#d9b366", "#5e331f", "#2e2b29", "#b0482b", "#c9cfd4"]
const TUNIC_SWATCHES: Array[String] = ["#3b566e", "#5b3630", "#3a5437", "#5c4a32", "#474159"]
const CAPE_SWATCHES: Array[String] = ["#5c3d28", "#2d3b42", "#6e2e2a", "#3e4234", "#8a7a68"]

var _list: ItemList = null
var _chars: Array[Dictionary] = []
var _selected_idx: int = -1
var _editing: Dictionary = {}
var _name_input: LineEdit = null
var _beard_check: CheckButton = null
var _hair_btn: Button = null
var _body_btn: Button = null
var _status: Label = null
var _delete_confirm: bool = false
var _delete_btn: Button = null


func _ready() -> void:
	_build_ui()
	refresh_list()
	EventBus.language_changed.connect(_on_language_changed)


func _exit_tree() -> void:
	if EventBus.language_changed.is_connected(_on_language_changed):
		EventBus.language_changed.disconnect(_on_language_changed)


func _on_language_changed(_locale: String) -> void:
	var saved_edit: Dictionary = _editing.duplicate(true)
	var saved_idx: int = _selected_idx
	if _list != null:
		_list.clear()
		for c: Dictionary in _chars:
			var mins: int = int(c.get("playtime_sec", 0)) / 60
			_list.add_item(tr("CHAR_LIST_ITEM_FMT") % [String(c.get("name", "Bjorn")), String(c.get("gear_tier", "Leather")), mins])
		if saved_idx >= 0 and saved_idx < _chars.size():
			_list.select(saved_idx)
	_editing = saved_edit
	_sync_creator_controls()
	if _delete_btn != null:
		_delete_btn.text = tr("UI_CONFIRM_Q") if _delete_confirm else tr("UI_DELETE")


func focus_default() -> void:
	if _name_input != null:
		_name_input.grab_focus()


func refresh_list() -> void:
	_chars = ProfileStore.list_characters()
	if _chars.is_empty():
		var starter: Dictionary = ProfileStore.make_default_character("Bjorn")
		ProfileStore.save_character(starter)
		_chars = ProfileStore.list_characters()
	_list.clear()
	for c: Dictionary in _chars:
		var mins: int = int(c.get("playtime_sec", 0)) / 60
		_list.add_item(tr("CHAR_LIST_ITEM_FMT") % [String(c.get("name", "Bjorn")), String(c.get("gear_tier", "Leather")), mins])
	var target: int = 0
	for i: int in range(_chars.size()):
		if String(_chars[i].get("id", "")) == ProfileStore.active_character_id:
			target = i
			break
	if not _chars.is_empty():
		_list.select(target)
		_select_index(target)


func get_selected_character() -> Dictionary:
	if _selected_idx >= 0 and _selected_idx < _chars.size():
		return _chars[_selected_idx]
	return ProfileStore.make_default_character("Bjorn")


func _build_ui() -> void:
	custom_minimum_size = Vector2(460, 0)
	add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.10, 0.88), Color(0.73, 0.55, 0.31, 0.95), 8, 16, 2))

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	vb.add_child(hdr)
	var title: Label = Label.new()
	title.text = "CHAR_TITLE"
	title.add_theme_font_size_override("font_size", 20)
	title.modulate = Color(0.93, 0.86, 0.72)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	var back_btn: Button = Button.new()
	back_btn.text = "UI_BACK"
	back_btn.pressed.connect(func() -> void: back_requested.emit())
	hdr.add_child(back_btn)

	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(0, 118)
	_list.item_selected.connect(_select_index)
	vb.add_child(_list)

	var action_row: HBoxContainer = HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 6)
	vb.add_child(action_row)
	var new_btn: Button = Button.new()
	new_btn.text = "CHAR_NEW"
	new_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_btn.pressed.connect(_on_new_viking)
	action_row.add_child(new_btn)
	_delete_btn = Button.new()
	_delete_btn.text = tr("UI_DELETE")
	_delete_btn.pressed.connect(_on_delete_pressed)
	action_row.add_child(_delete_btn)

	var sep: HSeparator = HSeparator.new()
	vb.add_child(sep)

	var name_row: HBoxContainer = HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	vb.add_child(name_row)
	var nl: Label = Label.new()
	nl.text = "CHAR_NAME"
	nl.custom_minimum_size = Vector2(64, 0)
	nl.modulate = Color(0.88, 0.80, 0.64)
	name_row.add_child(nl)
	_name_input = LineEdit.new()
	_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_input.max_length = 20
	_name_input.text_changed.connect(func(txt: String) -> void:
		_editing["name"] = txt
	)
	name_row.add_child(_name_input)

	var opts_row: HBoxContainer = HBoxContainer.new()
	opts_row.add_theme_constant_override("separation", 8)
	vb.add_child(opts_row)
	_body_btn = Button.new()
	_body_btn.text = tr("CHAR_BUILD_FMT") % tr("CHAR_BUILD_BROAD")
	_body_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_btn.pressed.connect(func() -> void:
		_editing["body_type"] = (int(_editing.get("body_type", 0)) + 1) % 2
		_sync_creator_controls()
	)
	opts_row.add_child(_body_btn)
	_hair_btn = Button.new()
	_hair_btn.text = tr("CHAR_HAIR_FMT") % tr("CHAR_HAIR_BRAID")
	_hair_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hair_btn.pressed.connect(func() -> void:
		_editing["hair_style"] = (int(_editing.get("hair_style", 0)) + 1) % 3
		_sync_creator_controls()
	)
	opts_row.add_child(_hair_btn)
	_beard_check = CheckButton.new()
	_beard_check.text = "CHAR_BEARD"
	_beard_check.toggled.connect(func(on: bool) -> void:
		_editing["beard"] = on
		character_preview_changed.emit(_editing)
	)
	opts_row.add_child(_beard_check)

	vb.add_child(_make_swatch_row("CHAR_SKIN", "skin_hex", SKIN_SWATCHES))
	vb.add_child(_make_swatch_row("CHAR_HAIR_COLOR", "hair_hex", HAIR_SWATCHES))
	vb.add_child(_make_swatch_row("CHAR_TUNIC", "tunic_hex", TUNIC_SWATCHES))
	vb.add_child(_make_swatch_row("CHAR_CAPE", "cape_hex", CAPE_SWATCHES))

	var foot_row: HBoxContainer = HBoxContainer.new()
	foot_row.add_theme_constant_override("separation", 8)
	vb.add_child(foot_row)
	var rnd_btn: Button = Button.new()
	rnd_btn.text = "CHAR_RANDOMIZE"
	rnd_btn.pressed.connect(_on_randomize)
	foot_row.add_child(rnd_btn)
	var save_btn: Button = Button.new()
	save_btn.text = "CHAR_SAVE_SELECT"
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.modulate = Color(0.84, 0.96, 0.78)
	save_btn.pressed.connect(_on_save_and_select)
	foot_row.add_child(save_btn)

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 11)
	_status.modulate = Color(0.82, 0.78, 0.68)
	vb.add_child(_status)


func _make_swatch_row(lbl_key: String, field: String, hexes: Array[String]) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var lbl: Label = Label.new()
	lbl.text = lbl_key
	lbl.custom_minimum_size = Vector2(64, 0)
	lbl.modulate = Color(0.86, 0.78, 0.62)
	row.add_child(lbl)
	for hx: String in hexes:
		var sw: Button = Button.new()
		sw.custom_minimum_size = Vector2(30, 24)
		var col: Color = Color.from_string(hx, Color.WHITE)
		sw.add_theme_stylebox_override("normal", _make_style(col, Color(0.85, 0.72, 0.45, 0.7), 3, 2, 1))
		sw.add_theme_stylebox_override("hover", _make_style(col.lightened(0.14), Color(1.0, 0.88, 0.56), 3, 2, 2))
		sw.pressed.connect(func() -> void:
			_editing[field] = hx
			character_preview_changed.emit(_editing)
		)
		row.add_child(sw)
	return row


func _select_index(idx: int) -> void:
	_delete_confirm = false
	_delete_btn.text = tr("UI_DELETE")
	if idx < 0 or idx >= _chars.size():
		return
	_selected_idx = idx
	_editing = _chars[idx].duplicate(true)
	_sync_creator_controls()
	character_preview_changed.emit(_editing)


func _sync_creator_controls() -> void:
	if _name_input != null:
		_name_input.text = String(_editing.get("name", "Bjorn"))
	if _body_btn != null:
		var b_key: String = "CHAR_BUILD_BROAD" if int(_editing.get("body_type", 0)) == 0 else "CHAR_BUILD_LITHE"
		_body_btn.text = tr("CHAR_BUILD_FMT") % tr(b_key)
	if _hair_btn != null:
		var style_keys: PackedStringArray = PackedStringArray(["CHAR_HAIR_BRAID", "CHAR_HAIR_SWEPT", "CHAR_HAIR_SHAVED"])
		var s_key: String = style_keys[clampi(int(_editing.get("hair_style", 0)), 0, style_keys.size() - 1)]
		_hair_btn.text = tr("CHAR_HAIR_FMT") % tr(s_key)
	if _beard_check != null:
		_beard_check.button_pressed = bool(_editing.get("beard", true))


func _on_new_viking() -> void:
	var names: PackedStringArray = PackedStringArray(["Astrid", "Eirik", "Freya", "Ragnar", "Sigrid", "Leif", "Torsten"])
	_editing = ProfileStore.make_default_character(names[randi() % names.size()])
	_selected_idx = -1
	_sync_creator_controls()
	character_preview_changed.emit(_editing)
	_status.text = tr("CHAR_STATUS_DRAFT")


func _on_randomize() -> void:
	_editing["hair_style"] = randi() % 3
	_editing["body_type"] = randi() % 2
	_editing["beard"] = randf() > 0.35
	_editing["skin_hex"] = SKIN_SWATCHES[randi() % SKIN_SWATCHES.size()]
	_editing["hair_hex"] = HAIR_SWATCHES[randi() % HAIR_SWATCHES.size()]
	_editing["tunic_hex"] = TUNIC_SWATCHES[randi() % TUNIC_SWATCHES.size()]
	_editing["cape_hex"] = CAPE_SWATCHES[randi() % CAPE_SWATCHES.size()]
	_sync_creator_controls()
	character_preview_changed.emit(_editing)


func _on_save_and_select() -> void:
	var cid: String = ProfileStore.save_character(_editing)
	if cid.is_empty():
		_status.text = tr("CHAR_STATUS_SAVE_FAILED")
		return
	ProfileStore.active_character_id = cid
	ProfileStore.active_character = ProfileStore.load_character(cid)
	refresh_list()
	_status.text = tr("CHAR_STATUS_SELECTED_FMT") % String(ProfileStore.active_character.get("name", "Bjorn"))
	character_selected.emit(ProfileStore.active_character)


func _on_delete_pressed() -> void:
	if _selected_idx < 0 or _selected_idx >= _chars.size():
		return
	if _chars.size() <= 1:
		_status.text = tr("CHAR_STATUS_KEEP_ONE")
		return
	if not _delete_confirm:
		_delete_confirm = true
		_delete_btn.text = tr("UI_CONFIRM_Q")
		_status.text = tr("CHAR_STATUS_DELETE_CONFIRM")
		return
	var cid: String = String(_chars[_selected_idx].get("id", ""))
	ProfileStore.delete_character(cid)
	_delete_confirm = false
	_delete_btn.text = tr("UI_DELETE")
	refresh_list()


func _make_style(bg_col: Color, border_col: Color, radius: int, pad: int, border_w: int) -> StyleBoxFlat:
	return UiStyle.panel(bg_col, border_col, radius, pad, border_w)
