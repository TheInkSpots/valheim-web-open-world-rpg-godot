extends Control
## Main Menu for Valheim Web Edition:
## Create/Load worlds by Seed, choose Single-Player / Host WebSocket / Join Room URL,
## and unlock browser AudioServer cleanly on user click gesture.

var _world_name_input: LineEdit
var _seed_input: LineEdit
var _player_name_input: LineEdit
var _ws_url_input: LineEdit
var _status_label: Label
var _saved_worlds_list: ItemList


func _ready() -> void:
	WebPlatformBridge.release_pointer_lock()
	_build_menu_ui()
	_refresh_saved_worlds()
	NetworkManager.connection_status_changed.connect(_on_net_status)


func _build_menu_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.08, 0.11, 0.14, 1.0)
	add_child(bg)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.add_child(center)

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(780, 560)
	center.add_child(card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	var title: Label = Label.new()
	title.text = "VALHEIM: WEB EDITION"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.modulate = Color(0.96, 0.80, 0.42)
	vbox.add_child(title)

	var subtitle: Label = Label.new()
	subtitle.text = "Open-World Norse Survival Action-RPG  |  Godot 4 WebGL 2.0  |  1-10 Players Co-op"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.modulate = Color(0.76, 0.82, 0.88)
	vbox.add_child(subtitle)

	var columns: HBoxContainer = HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 18)
	vbox.add_child(columns)

	# Left Column: World & Multiplayer Setup
	var left: VBoxContainer = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	columns.add_child(left)

	left.add_child(_make_field_label("Viking Name"))
	_player_name_input = LineEdit.new()
	_player_name_input.text = "Bjorn"
	left.add_child(_player_name_input)

	left.add_child(_make_field_label("World Name"))
	_world_name_input = LineEdit.new()
	_world_name_input.text = "Midgard"
	left.add_child(_world_name_input)

	left.add_child(_make_field_label("World Seed (Alphanumeric 64-bit Hash)"))
	_seed_input = LineEdit.new()
	_seed_input.text = "ODIN-742"
	left.add_child(_seed_input)

	var play_btn: Button = Button.new()
	play_btn.text = "Enter Valheim (Single-Player)"
	play_btn.custom_minimum_size = Vector2(0, 42)
	play_btn.pressed.connect(_on_start_single_player)
	left.add_child(play_btn)

	var host_btn: Button = Button.new()
	host_btn.text = "Host Co-op WebSocket Server (:8765)"
	host_btn.custom_minimum_size = Vector2(0, 38)
	host_btn.pressed.connect(_on_host_multiplayer)
	left.add_child(host_btn)

	left.add_child(_make_field_label("Join Dedicated / Host WebSocket URL"))
	var join_row: HBoxContainer = HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 6)
	left.add_child(join_row)

	_ws_url_input = LineEdit.new()
	_ws_url_input.text = "ws://127.0.0.1:8765"
	_ws_url_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_row.add_child(_ws_url_input)

	var join_btn: Button = Button.new()
	join_btn.text = "Join"
	join_btn.pressed.connect(_on_join_multiplayer)
	join_row.add_child(join_btn)

	# Right Column: Saved Worlds & Controls Reference
	var right: VBoxContainer = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	columns.add_child(right)

	right.add_child(_make_field_label("Saved Worlds (Delta Persistence)"))
	_saved_worlds_list = ItemList.new()
	_saved_worlds_list.custom_minimum_size = Vector2(0, 145)
	right.add_child(_saved_worlds_list)

	var load_btn: Button = Button.new()
	load_btn.text = "Load Selected World"
	load_btn.pressed.connect(_on_load_selected_world)
	right.add_child(load_btn)

	var controls_box: Label = Label.new()
	controls_box.add_theme_font_size_override("font_size", 12)
	controls_box.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls_box.modulate = Color(0.84, 0.86, 0.90)
	controls_box.text = (
		"Controls:\n"
		+ "• WASD Move | Shift Sprint | Space Jump | Ctrl Sneak\n"
		+ "• LMB Attack / Place | RMB Block / Parry (0.25s) / Dismantle\n"
		+ "• MMB Secondary Attack | Block + Space Dodge Roll\n"
		+ "• 1-8 Hotbar | E Interact | F Forsaken Power | B Build Menu\n"
		+ "• Tab Inventory/Craft/PvP | M World Map | Esc Pause"
	)
	right.add_child(controls_box)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.modulate = Color(0.65, 0.90, 0.72)
	_status_label.text = "Click a mode above to unlock Web Audio & enter Valheim."
	vbox.add_child(_status_label)


func _make_field_label(txt: String) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 12)
	l.modulate = Color(0.88, 0.82, 0.66)
	return l


func _refresh_saved_worlds() -> void:
	_saved_worlds_list.clear()
	var saved: PackedStringArray = SaveManager.list_saved_worlds()
	for w: String in saved:
		_saved_worlds_list.add_item(w)


func _on_start_single_player() -> void:
	ProceduralAudio.unlock_audio()
	NetworkManager.local_player_name = _player_name_input.text.strip_edges()
	var world_seed: int = SaveManager.start_new_world(_world_name_input.text, _seed_input.text)
	WorldClock.reset_clock(world_seed)
	NetworkManager.start_single_player()
	EventBus.game_started.emit(world_seed, SaveManager.active_world_name)
	get_tree().change_scene_to_file("res://scenes/main_game.tscn")


func _on_host_multiplayer() -> void:
	ProceduralAudio.unlock_audio()
	NetworkManager.local_player_name = _player_name_input.text.strip_edges()
	var world_seed: int = SaveManager.start_new_world(_world_name_input.text, _seed_input.text)
	WorldClock.reset_clock(world_seed)
	var err: Error = NetworkManager.host_websocket_server(NetworkManager.DEFAULT_WS_PORT, _seed_input.text.strip_edges())
	if err == OK:
		EventBus.game_started.emit(world_seed, SaveManager.active_world_name)
		get_tree().change_scene_to_file("res://scenes/main_game.tscn")


func _on_join_multiplayer() -> void:
	ProceduralAudio.unlock_audio()
	NetworkManager.local_player_name = _player_name_input.text.strip_edges()
	var err: Error = NetworkManager.join_websocket_server(_ws_url_input.text)
	if err == OK:
		get_tree().change_scene_to_file("res://scenes/main_game.tscn")


func _on_load_selected_world() -> void:
	var sel: PackedInt32Array = _saved_worlds_list.get_selected_items()
	if sel.is_empty():
		_status_label.text = "Select a saved world first."
		return
	ProceduralAudio.unlock_audio()
	var wname: String = _saved_worlds_list.get_item_text(sel[0])
	if SaveManager.load_world(wname):
		NetworkManager.local_player_name = _player_name_input.text.strip_edges()
		NetworkManager.start_single_player()
		EventBus.game_started.emit(SaveManager.active_world_seed, SaveManager.active_world_name)
		get_tree().change_scene_to_file("res://scenes/main_game.tscn")
	else:
		_status_label.text = "Failed to load saved world '%s'." % wname


func _on_net_status(status_text: String, _connected: bool) -> void:
	if _status_label != null:
		_status_label.text = status_text
