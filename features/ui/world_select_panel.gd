class_name WorldSelectPanel
extends PanelContainer
## Tabbed World Manager & Launcher (Solo / Host P2P / Join P2P / Direct WS)
## with seed dice, difficulty modifier chips, backup, delete confirmation,
## localized labels, and save-location controls.

signal back_requested()
signal launch_solo_requested(world_name: String, seed_text: String, is_load: bool, modifiers: Dictionary)
signal host_p2p_requested(world_name: String, seed_text: String, tunnel_url: String, room_code: String, modifiers: Dictionary, is_load: bool)
signal join_p2p_requested(tunnel_url: String, room_code: String)
signal host_ws_requested(world_name: String, seed_text: String, room_code: String, modifiers: Dictionary, is_load: bool)
signal join_ws_requested(ws_url: String)
signal world_imported(world_name: String)

const TAB_KEYS: Array[String] = ["WORLD_TAB_SOLO", "WORLD_TAB_HOST", "WORLD_TAB_JOIN", "WORLD_TAB_WS"]
const MOD_VALUE_KEYS: Dictionary = {
	"Casual": "WORLD_MOD_CASUAL",
	"Normal": "WORLD_MOD_NORMAL",
	"Hard": "WORLD_MOD_HARD",
	"Soft": "WORLD_MOD_SOFT",
	"Hardcore": "WORLD_MOD_HARDCORE",
	"All": "WORLD_MOD_ALL",
	"None": "WORLD_MOD_NONE",
	"Frequent": "WORLD_MOD_FREQUENT",
}

var _tabs: TabContainer = null
var _world_list: ItemList = null
var _cards: Array[Dictionary] = []
var _selected_world: String = ""
var _new_name_input: LineEdit = null
var _new_seed_input: LineEdit = null
var _mod_state: Dictionary = {}
var _mod_chips: Array[Dictionary] = []
var _delete_btn: Button = null
var _delete_confirm: bool = false
var _status_lbl: Label = null
var _save_loc_lbl: Label = null
var _dir_dialog: FileDialog = null
var _import_dialog: FileDialog = null

var _host_world_opt: OptionButton = null
var _host_url_input: LineEdit = null
var _host_room_input: LineEdit = null
var _join_url_input: LineEdit = null
var _join_room_input: LineEdit = null
var _ws_url_input: LineEdit = null
var _recent_list: ItemList = null


func _ready() -> void:
	_mod_state = ProfileStore.default_world_modifiers()
	_build_ui()
	refresh_worlds()
	EventBus.language_changed.connect(_on_language_changed)
	SaveManager.save_location_changed.connect(_on_save_location_changed)


func _exit_tree() -> void:
	if EventBus.language_changed.is_connected(_on_language_changed):
		EventBus.language_changed.disconnect(_on_language_changed)
	if SaveManager.save_location_changed.is_connected(_on_save_location_changed):
		SaveManager.save_location_changed.disconnect(_on_save_location_changed)


func focus_default() -> void:
	if _new_name_input != null:
		_new_name_input.grab_focus()


func sync_network_defaults(tunnel_url: String, room_code: String) -> void:
	if _host_url_input != null and not tunnel_url.is_empty():
		_host_url_input.text = tunnel_url
	if _join_url_input != null and not tunnel_url.is_empty():
		_join_url_input.text = tunnel_url
	if _host_room_input != null and not room_code.is_empty():
		_host_room_input.text = room_code
	if _join_room_input != null and not room_code.is_empty():
		_join_room_input.text = room_code


func refresh_worlds() -> void:
	_cards = ProfileStore.list_world_cards(SaveManager.list_saved_worlds())
	_world_list.clear()
	for card: Dictionary in _cards:
		var kb: float = float(card.get("size_bytes", 0)) / 1024.0
		_world_list.add_item(tr("WORLD_LIST_ITEM_FMT") % [
			String(card.get("name", "Midgard")),
			String(card.get("seed_text", "ODIN-742")),
			int(card.get("day", 1)),
			int(card.get("bosses_hung", 0)),
			kb,
		])
	if not _cards.is_empty():
		_world_list.select(0)
		_selected_world = String(_cards[0].get("name", "Midgard"))
	else:
		_selected_world = ""
	_refresh_host_world_dropdown()
	_refresh_save_location_label()
	_refresh_recent_rooms()


func _refresh_host_world_dropdown() -> void:
	if _host_world_opt == null:
		return
	var prev_name: String = ""
	var prev_idx: int = _host_world_opt.selected
	if prev_idx > 0:
		var prev_meta: Variant = _host_world_opt.get_item_metadata(prev_idx)
		if prev_meta is Dictionary:
			prev_name = String((prev_meta as Dictionary).get("name", ""))
	if prev_name.is_empty():
		prev_name = String(ProfileStore.load_last_session().get("world_name", ""))
	_host_world_opt.clear()
	_host_world_opt.add_item(tr("WORLD_NEW_WORLD_OPTION"))
	_host_world_opt.set_item_metadata(0, {"name": "", "is_load": false})
	var select_idx: int = 0
	for i: int in range(_cards.size()):
		var card: Dictionary = _cards[i]
		var wn: String = String(card.get("name", "Midgard"))
		var label: String = "%s  (Day %d | %s)" % [wn, int(card.get("day", 1)), String(card.get("seed_text", "ODIN-742"))]
		_host_world_opt.add_item(label)
		var item_i: int = i + 1
		_host_world_opt.set_item_metadata(item_i, {
			"name": wn,
			"seed_text": String(card.get("seed_text", "ODIN-742")),
			"modifiers": card.get("modifiers", ProfileStore.default_world_modifiers()),
			"is_load": true,
		})
		if wn == prev_name:
			select_idx = item_i
	if select_idx == 0 and not _cards.is_empty():
		select_idx = 1
	_host_world_opt.select(select_idx)


func select_world_by_name(world_name: String) -> void:
	for i: int in range(_cards.size()):
		if String(_cards[i].get("name", "")) == world_name:
			_selected_world = world_name
			if _world_list != null:
				_world_list.select(i)
			if _host_world_opt != null and i + 1 < _host_world_opt.item_count:
				_host_world_opt.select(i + 1)
			return


func _get_selected_host_world() -> Dictionary:
	if _host_world_opt != null and _host_world_opt.selected > 0:
		var meta: Variant = _host_world_opt.get_item_metadata(_host_world_opt.selected)
		if meta is Dictionary and bool((meta as Dictionary).get("is_load", false)):
			var md: Dictionary = meta as Dictionary
			return {
				"name": String(md.get("name", "")),
				"seed_text": String(md.get("seed_text", "ODIN-742")),
				"modifiers": md.get("modifiers", ProfileStore.default_world_modifiers()),
				"is_load": true,
			}
	return {
		"name": _new_name_input.text,
		"seed_text": _new_seed_input.text,
		"modifiers": _mod_state,
		"is_load": false,
	}


func _refresh_recent_rooms() -> void:
	if _recent_list == null:
		return
	_recent_list.clear()
	for entry: Dictionary in ProfileStore.load_recent_rooms():
		_recent_list.add_item("%s  (%s)" % [String(entry.get("room", "")), String(entry.get("url", ""))])


func _build_ui() -> void:
	custom_minimum_size = Vector2(660, 0)
	add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.10, 0.90), Color(0.73, 0.55, 0.31, 0.95), 8, 16, 2))

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	vb.add_child(hdr)
	var title: Label = Label.new()
	title.text = "WORLD_TITLE"
	title.add_theme_font_size_override("font_size", 20)
	title.modulate = Color(0.93, 0.86, 0.72)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	var back_btn: Button = Button.new()
	back_btn.text = "UI_BACK"
	back_btn.pressed.connect(func() -> void: back_requested.emit())
	hdr.add_child(back_btn)

	_tabs = TabContainer.new()
	_tabs.custom_minimum_size = Vector2(0, 320)
	vb.add_child(_tabs)

	_tabs.add_child(_build_solo_tab())
	_tabs.add_child(_build_host_tab())
	_tabs.add_child(_build_join_tab())
	_tabs.add_child(_build_ws_tab())

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.modulate = Color(0.84, 0.78, 0.66)
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_status_lbl)

	_refresh_localized_texts()


func _build_solo_tab() -> VBoxContainer:
	var tab: VBoxContainer = VBoxContainer.new()
	tab.add_theme_constant_override("separation", 6)

	var list_lbl: Label = Label.new()
	list_lbl.text = "WORLD_SAVED_LIST"
	list_lbl.add_theme_font_size_override("font_size", 12)
	list_lbl.modulate = Color(0.90, 0.82, 0.66)
	tab.add_child(list_lbl)

	_world_list = ItemList.new()
	_world_list.custom_minimum_size = Vector2(0, 96)
	_world_list.item_selected.connect(func(idx: int) -> void:
		_delete_confirm = false
		_delete_btn.text = tr("UI_DELETE")
		if idx >= 0 and idx < _cards.size():
			_selected_world = String(_cards[idx].get("name", ""))
			_status_lbl.text = tr("WORLD_STATUS_SELECTED_FMT") % [_selected_world, SaveManager.get_save_path_display(_selected_world)]
	)
	tab.add_child(_world_list)

	var w_btns: HBoxContainer = HBoxContainer.new()
	w_btns.add_theme_constant_override("separation", 6)
	tab.add_child(w_btns)
	var load_btn: Button = Button.new()
	load_btn.text = "WORLD_LOAD_SELECTED"
	load_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_btn.pressed.connect(func() -> void:
		if _selected_world.is_empty():
			_status_lbl.text = tr("WORLD_STATUS_SELECT_FIRST")
			return
		var meta: Dictionary = ProfileStore.load_world_meta(_selected_world)
		launch_solo_requested.emit(_selected_world, String(meta.get("seed_text", "ODIN-742")), true, meta.get("modifiers", ProfileStore.default_world_modifiers()))
	)
	w_btns.add_child(load_btn)
	var imp_btn: Button = Button.new()
	imp_btn.text = "WORLD_IMPORT_VWEB"
	imp_btn.pressed.connect(_on_import_vweb_pressed)
	w_btns.add_child(imp_btn)
	var bak_btn: Button = Button.new()
	bak_btn.text = "WORLD_BACKUP"
	bak_btn.pressed.connect(func() -> void:
		if _selected_world.is_empty():
			return
		_status_lbl.text = tr("WORLD_STATUS_BACKUP_OK") if ProfileStore.backup_world(_selected_world) else tr("WORLD_STATUS_BACKUP_NONE")
	)
	w_btns.add_child(bak_btn)
	_delete_btn = Button.new()
	_delete_btn.text = tr("UI_DELETE")
	_delete_btn.pressed.connect(_on_delete_world)
	w_btns.add_child(_delete_btn)

	# Save location compact row
	var loc_row: HBoxContainer = HBoxContainer.new()
	loc_row.add_theme_constant_override("separation", 6)
	tab.add_child(loc_row)
	_save_loc_lbl = Label.new()
	_save_loc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save_loc_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_save_loc_lbl.add_theme_font_size_override("font_size", 10)
	_save_loc_lbl.modulate = Color(0.78, 0.84, 0.88)
	loc_row.add_child(_save_loc_lbl)
	if SaveManager.supports_custom_location():
		var open_dir_btn: Button = Button.new()
		open_dir_btn.text = "SAVE_OPEN_FOLDER"
		open_dir_btn.add_theme_font_size_override("font_size", 10)
		open_dir_btn.pressed.connect(func() -> void: SaveManager.open_save_folder())
		loc_row.add_child(open_dir_btn)
		var chg_dir_btn: Button = Button.new()
		chg_dir_btn.text = "SAVE_CHANGE_FOLDER"
		chg_dir_btn.add_theme_font_size_override("font_size", 10)
		chg_dir_btn.pressed.connect(_on_change_folder_pressed)
		loc_row.add_child(chg_dir_btn)

	tab.add_child(HSeparator.new())
	var create_row: HBoxContainer = HBoxContainer.new()
	create_row.add_theme_constant_override("separation", 8)
	tab.add_child(create_row)
	_new_name_input = LineEdit.new()
	_new_name_input.text = "Midgard"
	_new_name_input.max_length = SaveNamePolicy.MAX_LENGTH
	_new_name_input.placeholder_text = "WORLD_NEW_NAME"
	_new_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create_row.add_child(_new_name_input)
	_new_seed_input = LineEdit.new()
	_new_seed_input.text = "ODIN-742"
	_new_seed_input.placeholder_text = "WORLD_SEED"
	_new_seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create_row.add_child(_new_seed_input)
	var dice_btn: Button = Button.new()
	dice_btn.text = "WORLD_RANDOM_SEED"
	dice_btn.pressed.connect(func() -> void:
		var pref: PackedStringArray = PackedStringArray(["ODIN", "FREYA", "THOR", "SKADI", "TYR", "VALK"])
		_new_seed_input.text = "%s-%03d" % [pref[randi() % pref.size()], randi_range(100, 999)]
	)
	create_row.add_child(dice_btn)

	# Difficulty modifier chips
	var mods_row: HBoxContainer = HBoxContainer.new()
	mods_row.add_theme_constant_override("separation", 6)
	tab.add_child(mods_row)
	_add_mod_chip(mods_row, "combat", "WORLD_MOD_COMBAT", ["Casual", "Normal", "Hard"])
	_add_mod_chip(mods_row, "death_penalty", "WORLD_MOD_DEATH", ["Soft", "Normal", "Hardcore"])
	_add_mod_chip(mods_row, "resource_rate", "WORLD_MOD_DROPS", ["1x", "1.5x", "2x"])
	_add_mod_chip(mods_row, "portal_rules", "WORLD_MOD_PORTALS", ["Normal", "All"])
	_add_mod_chip(mods_row, "raids", "WORLD_MOD_RAIDS", ["None", "Normal", "Frequent"])

	var start_new_btn: Button = Button.new()
	start_new_btn.text = "WORLD_CREATE_ENTER"
	start_new_btn.custom_minimum_size = Vector2(0, 34)
	start_new_btn.modulate = Color(0.84, 0.96, 0.78)
	start_new_btn.pressed.connect(func() -> void:
		launch_solo_requested.emit(_new_name_input.text, _new_seed_input.text, false, _mod_state)
	)
	tab.add_child(start_new_btn)
	return tab


func _add_mod_chip(row: HBoxContainer, key: String, prefix_key: String, values: Array) -> void:
	var btn: Button = Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 11)
	var entry: Dictionary = {"btn": btn, "key": key, "prefix_key": prefix_key, "values": values}
	_mod_chips.append(entry)
	btn.pressed.connect(func() -> void:
		var cur: String = String(_mod_state.get(key, values[0]))
		var next_i: int = (values.find(cur) + 1) % values.size()
		_mod_state[key] = values[next_i]
		_refresh_mod_chip(entry)
	)
	row.add_child(btn)
	_refresh_mod_chip(entry)


func _refresh_mod_chip(entry: Dictionary) -> void:
	var btn: Button = entry["btn"] as Button
	var key: String = String(entry["key"])
	var prefix_key: String = String(entry["prefix_key"])
	var values: Array = entry["values"] as Array
	var val: String = String(_mod_state.get(key, values[0]))
	btn.text = "%s: %s" % [tr(prefix_key), _translate_mod_value(val)]


func _translate_mod_value(val: String) -> String:
	if MOD_VALUE_KEYS.has(val):
		return tr(String(MOD_VALUE_KEYS[val]))
	return val


func _build_host_tab() -> VBoxContainer:
	var tab: VBoxContainer = VBoxContainer.new()
	tab.add_theme_constant_override("separation", 8)
	var w_row: HBoxContainer = HBoxContainer.new()
	w_row.add_theme_constant_override("separation", 6)
	_host_world_opt = OptionButton.new()
	_host_world_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w_row.add_child(_host_world_opt)
	var imp_btn: Button = Button.new()
	imp_btn.text = "WORLD_IMPORT_VWEB"
	imp_btn.pressed.connect(_on_import_vweb_pressed)
	w_row.add_child(imp_btn)
	tab.add_child(_labeled("WORLD_HOST_SELECT_WORLD", w_row))
	_host_url_input = LineEdit.new()
	_host_url_input.placeholder_text = "MENU_TUNNEL_PLACEHOLDER"
	tab.add_child(_labeled("WORLD_SIGNALING_URL", _host_url_input))
	_host_room_input = LineEdit.new()
	_host_room_input.text = NetworkManager.DEFAULT_ROOM_CODE
	tab.add_child(_labeled("WORLD_ROOM_CODE_PLAYERS", _host_room_input))
	var host_btn: Button = Button.new()
	host_btn.text = "WORLD_HOST_ROOM"
	host_btn.custom_minimum_size = Vector2(0, 36)
	host_btn.modulate = Color(0.84, 0.96, 0.78)
	host_btn.pressed.connect(func() -> void:
		ProfileStore.save_recent_room(_host_room_input.text, _host_url_input.text)
		var hw: Dictionary = _get_selected_host_world()
		host_p2p_requested.emit(
			String(hw["name"]),
			String(hw["seed_text"]),
			_host_url_input.text,
			_host_room_input.text,
			hw["modifiers"] as Dictionary,
			bool(hw["is_load"])
		)
	)
	tab.add_child(host_btn)
	return tab


func _build_join_tab() -> VBoxContainer:
	var tab: VBoxContainer = VBoxContainer.new()
	tab.add_theme_constant_override("separation", 8)
	_join_url_input = LineEdit.new()
	_join_url_input.placeholder_text = "MENU_TUNNEL_PLACEHOLDER"
	tab.add_child(_labeled("WORLD_SIGNALING_URL", _join_url_input))
	_join_room_input = LineEdit.new()
	_join_room_input.text = NetworkManager.DEFAULT_ROOM_CODE
	tab.add_child(_labeled("MENU_ROOM_CODE", _join_room_input))
	var join_btn: Button = Button.new()
	join_btn.text = "WORLD_JOIN_ROOM"
	join_btn.custom_minimum_size = Vector2(0, 36)
	join_btn.pressed.connect(func() -> void:
		var code: String = _join_room_input.text.strip_edges().to_upper()
		if code.length() < 2:
			_status_lbl.text = tr("WORLD_STATUS_ROOM_INVALID")
			return
		ProfileStore.save_recent_room(code, _join_url_input.text)
		join_p2p_requested.emit(_join_url_input.text, code)
	)
	tab.add_child(join_btn)
	var rec_lbl: Label = Label.new()
	rec_lbl.text = "WORLD_RECENT_ROOMS"
	rec_lbl.add_theme_font_size_override("font_size", 11)
	rec_lbl.modulate = Color(0.88, 0.80, 0.64)
	tab.add_child(rec_lbl)
	_recent_list = ItemList.new()
	_recent_list.custom_minimum_size = Vector2(0, 96)
	_recent_list.item_selected.connect(func(idx: int) -> void:
		var recs: Array[Dictionary] = ProfileStore.load_recent_rooms()
		if idx >= 0 and idx < recs.size():
			_join_room_input.text = String(recs[idx].get("room", ""))
			_join_url_input.text = String(recs[idx].get("url", ""))
	)
	tab.add_child(_recent_list)
	return tab


func _build_ws_tab() -> VBoxContainer:
	var tab: VBoxContainer = VBoxContainer.new()
	tab.add_theme_constant_override("separation", 8)
	_ws_url_input = LineEdit.new()
	_ws_url_input.text = "ws://127.0.0.1:8765"
	tab.add_child(_labeled("WORLD_DIRECT_WS", _ws_url_input))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	tab.add_child(row)
	var jbtn: Button = Button.new()
	jbtn.text = "WORLD_JOIN_WS"
	jbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jbtn.pressed.connect(func() -> void: join_ws_requested.emit(_ws_url_input.text))
	row.add_child(jbtn)
	var hbtn: Button = Button.new()
	hbtn.text = "WORLD_HOST_WS"
	hbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbtn.pressed.connect(func() -> void:
		var hw: Dictionary = _get_selected_host_world()
		host_ws_requested.emit(
			String(hw["name"]),
			String(hw["seed_text"]),
			_host_room_input.text,
			hw["modifiers"] as Dictionary,
			bool(hw["is_load"])
		)
	)
	row.add_child(hbtn)
	return tab


func _labeled(txt_key: String, ctrl: Control) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var lbl: Label = Label.new()
	lbl.text = txt_key
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.modulate = Color(0.88, 0.80, 0.64)
	box.add_child(lbl)
	box.add_child(ctrl)
	return box


func _refresh_save_location_label() -> void:
	if _save_loc_lbl == null:
		return
	var disp: String = SaveManager.get_save_directory_display()
	_save_loc_lbl.text = tr("SAVE_LOCATION_FMT") % disp
	_save_loc_lbl.tooltip_text = disp if SaveManager.supports_custom_location() else tr("SAVE_LOCATION_WEB_HINT")


func _refresh_localized_texts() -> void:
	if _tabs != null:
		for i: int in range(mini(_tabs.get_tab_count(), TAB_KEYS.size())):
			_tabs.set_tab_title(i, tr(TAB_KEYS[i]))
	for entry: Dictionary in _mod_chips:
		_refresh_mod_chip(entry)
	if _delete_btn != null:
		_delete_btn.text = tr("UI_CONFIRM_Q") if _delete_confirm else tr("UI_DELETE")
	_refresh_save_location_label()


func _on_language_changed(_locale: String) -> void:
	_refresh_localized_texts()
	refresh_worlds()


func _on_save_location_changed(_display_path: String) -> void:
	refresh_worlds()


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
		_status_lbl.text = tr("SAVE_LOCATION_CHANGED_FMT") % SaveManager.get_save_directory_display()
		refresh_worlds()
	else:
		_status_lbl.text = tr(err_key)


func _on_import_vweb_pressed() -> void:
	if OS.has_feature("web"):
		WebPlatformBridge.pick_vweb_file(func(_fname: String, bytes: PackedByteArray) -> void:
			_finish_import_ok(SaveManager.import_vweb_bytes(bytes))
		)
		return
	if _import_dialog == null:
		_import_dialog = FileDialog.new()
		_import_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_import_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_import_dialog.filters = PackedStringArray(["*.vweb ; Valheim Web Save", "*.json ; JSON Save"])
		_import_dialog.size = Vector2i(760, 480)
		_import_dialog.file_selected.connect(func(path: String) -> void:
			_finish_import_ok(SaveManager.import_vweb_file(path))
		)
		add_child(_import_dialog)
	_import_dialog.title = tr("SAVE_PICK_VWEB_TITLE")
	_import_dialog.current_dir = SaveManager.get_save_directory_display()
	_import_dialog.popup_centered()


func _finish_import_ok(ok: bool) -> void:
	if not ok:
		if _status_lbl != null:
			_status_lbl.text = tr("SAVE_IMPORT_FAILED")
		return
	var wname: String = SaveManager.active_world_name
	var day: int = WorldClock.day_count if WorldClock.day_count > 0 else 1
	var hung: int = (SaveManager.world_deltas.get("hung_trophies", []) as Array).size()
	ProfileStore.save_world_meta(wname, str(SaveManager.active_world_seed), ProfileStore.default_world_modifiers(), day, hung)
	ProfileStore.save_last_session(ProfileStore.active_character_id, wname)
	refresh_worlds()
	select_world_by_name(wname)
	if _status_lbl != null:
		_status_lbl.text = tr("SAVE_IMPORT_OK_FMT") % wname
	world_imported.emit(wname)


func _on_delete_world() -> void:
	if _selected_world.is_empty():
		return
	if not _delete_confirm:
		_delete_confirm = true
		_delete_btn.text = tr("UI_CONFIRM_Q")
		_status_lbl.text = tr("WORLD_STATUS_DELETE_CONFIRM_FMT") % _selected_world
		return
	var target: String = _selected_world
	ProfileStore.delete_world(target)
	_delete_confirm = false
	_delete_btn.text = tr("UI_DELETE")
	_status_lbl.text = tr("WORLD_STATUS_DELETED_FMT") % target
	refresh_worlds()


func _make_style(bg_col: Color, border_col: Color, radius: int, pad: int, border_w: int) -> StyleBoxFlat:
	return UiStyle.panel(bg_col, border_col, radius, pad, border_w)
