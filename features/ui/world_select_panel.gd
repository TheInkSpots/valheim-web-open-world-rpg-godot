class_name WorldSelectPanel
extends PanelContainer
## Tabbed World Manager & Launcher (Solo / Host P2P / Join P2P / Direct WS)
## with seed dice, difficulty modifier chips, backup, and delete confirmation.

signal back_requested()
signal launch_solo_requested(world_name: String, seed_text: String, is_load: bool, modifiers: Dictionary)
signal host_p2p_requested(world_name: String, seed_text: String, tunnel_url: String, room_code: String, modifiers: Dictionary)
signal join_p2p_requested(tunnel_url: String, room_code: String)
signal host_ws_requested(world_name: String, seed_text: String, room_code: String, modifiers: Dictionary)
signal join_ws_requested(ws_url: String)

var _tabs: TabContainer = null
var _world_list: ItemList = null
var _cards: Array[Dictionary] = []
var _selected_world: String = ""
var _new_name_input: LineEdit = null
var _new_seed_input: LineEdit = null
var _mod_state: Dictionary = {}
var _delete_btn: Button = null
var _delete_confirm: bool = false
var _status_lbl: Label = null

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
		_world_list.add_item("%s  |  Seed: %s  |  Day %d  |  Bosses %d/8  |  %.1f KB" % [
			String(card.get("name", "Midgard")),
			String(card.get("seed_text", "ODIN-742")),
			int(card.get("day", 1)),
			int(card.get("bosses_hung", 0)),
			kb,
		])
	if not _cards.is_empty():
		_world_list.select(0)
		_selected_world = String(_cards[0].get("name", "Midgard"))
	_refresh_recent_rooms()


func _refresh_recent_rooms() -> void:
	if _recent_list == null:
		return
	_recent_list.clear()
	for entry: Dictionary in ProfileStore.load_recent_rooms():
		_recent_list.add_item("%s  (%s)" % [String(entry.get("room", "")), String(entry.get("url", ""))])


func _build_ui() -> void:
	custom_minimum_size = Vector2(650, 0)
	add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.10, 0.90), Color(0.73, 0.55, 0.31, 0.95), 8, 16, 2))

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	vb.add_child(hdr)
	var title: Label = Label.new()
	title.text = "REALMS & MULTIPLAYER"
	title.add_theme_font_size_override("font_size", 20)
	title.modulate = Color(0.93, 0.86, 0.72)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	var back_btn: Button = Button.new()
	back_btn.text = "< Back"
	back_btn.pressed.connect(func() -> void: back_requested.emit())
	hdr.add_child(back_btn)

	_tabs = TabContainer.new()
	_tabs.custom_minimum_size = Vector2(0, 320)
	vb.add_child(_tabs)

	_tabs.add_child(_build_solo_tab())
	_tabs.set_tab_title(0, "Solo")
	_tabs.add_child(_build_host_tab())
	_tabs.set_tab_title(1, "Host P2P")
	_tabs.add_child(_build_join_tab())
	_tabs.set_tab_title(2, "Join P2P")
	_tabs.add_child(_build_ws_tab())
	_tabs.set_tab_title(3, "Direct WS")

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.modulate = Color(0.84, 0.78, 0.66)
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_status_lbl)


func _build_solo_tab() -> VBoxContainer:
	var tab: VBoxContainer = VBoxContainer.new()
	tab.add_theme_constant_override("separation", 8)

	var list_lbl: Label = Label.new()
	list_lbl.text = "Saved Worlds (Seed + Delta Persistence)"
	list_lbl.add_theme_font_size_override("font_size", 12)
	list_lbl.modulate = Color(0.90, 0.82, 0.66)
	tab.add_child(list_lbl)

	_world_list = ItemList.new()
	_world_list.custom_minimum_size = Vector2(0, 108)
	_world_list.item_selected.connect(func(idx: int) -> void:
		_delete_confirm = false
		_delete_btn.text = "Delete"
		if idx >= 0 and idx < _cards.size():
			_selected_world = String(_cards[idx].get("name", ""))
	)
	tab.add_child(_world_list)

	var w_btns: HBoxContainer = HBoxContainer.new()
	w_btns.add_theme_constant_override("separation", 6)
	tab.add_child(w_btns)
	var load_btn: Button = Button.new()
	load_btn.text = "Load Selected"
	load_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_btn.pressed.connect(func() -> void:
		if _selected_world.is_empty():
			_status_lbl.text = "Select a saved world first."
			return
		var meta: Dictionary = ProfileStore.load_world_meta(_selected_world)
		launch_solo_requested.emit(_selected_world, String(meta.get("seed_text", "ODIN-742")), true, meta.get("modifiers", ProfileStore.default_world_modifiers()))
	)
	w_btns.add_child(load_btn)
	var bak_btn: Button = Button.new()
	bak_btn.text = "Backup (.bak)"
	bak_btn.pressed.connect(func() -> void:
		if _selected_world.is_empty():
			return
		_status_lbl.text = "Backup saved." if ProfileStore.backup_world(_selected_world) else "No save file to back up yet."
	)
	w_btns.add_child(bak_btn)
	_delete_btn = Button.new()
	_delete_btn.text = "Delete"
	_delete_btn.pressed.connect(_on_delete_world)
	w_btns.add_child(_delete_btn)

	tab.add_child(HSeparator.new())
	var create_row: HBoxContainer = HBoxContainer.new()
	create_row.add_theme_constant_override("separation", 8)
	tab.add_child(create_row)
	_new_name_input = LineEdit.new()
	_new_name_input.text = "Midgard"
	_new_name_input.placeholder_text = "New World Name"
	_new_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create_row.add_child(_new_name_input)
	_new_seed_input = LineEdit.new()
	_new_seed_input.text = "ODIN-742"
	_new_seed_input.placeholder_text = "World Seed"
	_new_seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create_row.add_child(_new_seed_input)
	var dice_btn: Button = Button.new()
	dice_btn.text = "Random Seed"
	dice_btn.pressed.connect(func() -> void:
		var pref: PackedStringArray = PackedStringArray(["ODIN", "FREYA", "THOR", "SKADI", "TYR", "VALK"])
		_new_seed_input.text = "%s-%03d" % [pref[randi() % pref.size()], randi_range(100, 999)]
	)
	create_row.add_child(dice_btn)

	# Difficulty modifier chips
	var mods_row: HBoxContainer = HBoxContainer.new()
	mods_row.add_theme_constant_override("separation", 6)
	tab.add_child(mods_row)
	_add_mod_chip(mods_row, "combat", "Combat", ["Casual", "Normal", "Hard"])
	_add_mod_chip(mods_row, "death_penalty", "Death", ["Soft", "Normal", "Hardcore"])
	_add_mod_chip(mods_row, "resource_rate", "Drops", ["1x", "1.5x", "2x"])
	_add_mod_chip(mods_row, "portal_rules", "Portals", ["Normal", "All"])
	_add_mod_chip(mods_row, "raids", "Raids", ["None", "Normal", "Frequent"])

	var start_new_btn: Button = Button.new()
	start_new_btn.text = "+ Create & Enter World"
	start_new_btn.custom_minimum_size = Vector2(0, 34)
	start_new_btn.modulate = Color(0.84, 0.96, 0.78)
	start_new_btn.pressed.connect(func() -> void:
		launch_solo_requested.emit(_new_name_input.text, _new_seed_input.text, false, _mod_state)
	)
	tab.add_child(start_new_btn)
	return tab


func _add_mod_chip(row: HBoxContainer, key: String, label_prefix: String, values: Array) -> void:
	var btn: Button = Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 11)
	btn.text = "%s: %s" % [label_prefix, String(_mod_state.get(key, values[0]))]
	btn.pressed.connect(func() -> void:
		var cur: String = String(_mod_state.get(key, values[0]))
		var next_i: int = (values.find(cur) + 1) % values.size()
		_mod_state[key] = values[next_i]
		btn.text = "%s: %s" % [label_prefix, String(values[next_i])]
	)
	row.add_child(btn)


func _build_host_tab() -> VBoxContainer:
	var tab: VBoxContainer = VBoxContainer.new()
	tab.add_theme_constant_override("separation", 8)
	_host_url_input = LineEdit.new()
	_host_url_input.placeholder_text = "https://your-tunnel.trycloudflare.com or wss://..."
	tab.add_child(_labeled("Signaling Server URL", _host_url_input))
	_host_room_input = LineEdit.new()
	_host_room_input.text = NetworkManager.DEFAULT_ROOM_CODE
	tab.add_child(_labeled("Room Code (1-10 Players)", _host_room_input))
	var host_btn: Button = Button.new()
	host_btn.text = "Host P2P Room"
	host_btn.custom_minimum_size = Vector2(0, 36)
	host_btn.modulate = Color(0.84, 0.96, 0.78)
	host_btn.pressed.connect(func() -> void:
		ProfileStore.save_recent_room(_host_room_input.text, _host_url_input.text)
		host_p2p_requested.emit(_new_name_input.text, _new_seed_input.text, _host_url_input.text, _host_room_input.text, _mod_state)
	)
	tab.add_child(host_btn)
	return tab


func _build_join_tab() -> VBoxContainer:
	var tab: VBoxContainer = VBoxContainer.new()
	tab.add_theme_constant_override("separation", 8)
	_join_url_input = LineEdit.new()
	_join_url_input.placeholder_text = "https://your-tunnel.trycloudflare.com or wss://..."
	tab.add_child(_labeled("Signaling Server URL", _join_url_input))
	_join_room_input = LineEdit.new()
	_join_room_input.text = NetworkManager.DEFAULT_ROOM_CODE
	tab.add_child(_labeled("Room Code", _join_room_input))
	var join_btn: Button = Button.new()
	join_btn.text = "Join P2P Room"
	join_btn.custom_minimum_size = Vector2(0, 36)
	join_btn.pressed.connect(func() -> void:
		var code: String = _join_room_input.text.strip_edges().to_upper()
		if code.length() < 2:
			_status_lbl.text = "Enter a valid room code first."
			return
		ProfileStore.save_recent_room(code, _join_url_input.text)
		join_p2p_requested.emit(_join_url_input.text, code)
	)
	tab.add_child(join_btn)
	var rec_lbl: Label = Label.new()
	rec_lbl.text = "Recent Rooms"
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
	tab.add_child(_labeled("Direct WebSocket Server (LAN / Dedicated)", _ws_url_input))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	tab.add_child(row)
	var jbtn: Button = Button.new()
	jbtn.text = "Join WS"
	jbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jbtn.pressed.connect(func() -> void: join_ws_requested.emit(_ws_url_input.text))
	row.add_child(jbtn)
	var hbtn: Button = Button.new()
	hbtn.text = "Host WS"
	hbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbtn.pressed.connect(func() -> void:
		host_ws_requested.emit(_new_name_input.text, _new_seed_input.text, _host_room_input.text, _mod_state)
	)
	row.add_child(hbtn)
	return tab


func _labeled(txt: String, ctrl: Control) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var lbl: Label = Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.modulate = Color(0.88, 0.80, 0.64)
	box.add_child(lbl)
	box.add_child(ctrl)
	return box


func _on_delete_world() -> void:
	if _selected_world.is_empty():
		return
	if not _delete_confirm:
		_delete_confirm = true
		_delete_btn.text = "Confirm?"
		_status_lbl.text = "Click Confirm? to permanently delete '%s'." % _selected_world
		return
	ProfileStore.delete_world(_selected_world)
	_delete_confirm = false
	_delete_btn.text = "Delete"
	_status_lbl.text = "Deleted '%s'." % _selected_world
	refresh_worlds()


func _make_style(bg_col: Color, border_col: Color, radius: int, pad: int, border_w: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	return sb
