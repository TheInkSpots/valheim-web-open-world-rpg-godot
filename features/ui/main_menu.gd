extends Control
## Main Menu for Valheim Web Edition:
## - WebRTC P2P (Cloudflare Tunnel WSS Signaling) with ?ws= / ?room= / ?name= URL param support
## - Single-Player & Saved Worlds (Seed + Delta persistence)
## - Direct WebSocket LAN/Dedicated Server option
## - Unlocks browser AudioServer cleanly on user click gesture.

var _world_name_input: LineEdit
var _seed_input: LineEdit
var _player_name_input: LineEdit
var _tunnel_url_input: LineEdit
var _room_code_input: LineEdit
var _ws_url_input: LineEdit
var _status_label: Label
var _saved_worlds_list: ItemList


func _ready() -> void:
	WebPlatformBridge.release_pointer_lock()
	_build_menu_ui()
	_apply_launch_query_params()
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
	card.custom_minimum_size = Vector2(880, 620)
	center.add_child(card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	var title: Label = Label.new()
	title.text = "VALHEIM: WEB EDITION"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.modulate = Color(0.96, 0.80, 0.42)
	vbox.add_child(title)

	var subtitle: Label = Label.new()
	subtitle.text = "Open-World Norse Survival Action-RPG  |  Godot 4 WebGL 2.0  |  WebRTC P2P (1-10 Players)"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.modulate = Color(0.76, 0.82, 0.88)
	vbox.add_child(subtitle)

	var columns: HBoxContainer = HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 20)
	vbox.add_child(columns)

	# Left Column: Viking Profile & WebRTC P2P Co-op (Cloudflare Tunnel)
	var left: VBoxContainer = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 7)
	columns.add_child(left)

	left.add_child(_make_field_label("Viking Name"))
	_player_name_input = LineEdit.new()
	_player_name_input.text = "Bjorn_%d" % randi_range(10, 99)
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
	play_btn.custom_minimum_size = Vector2(0, 38)
	play_btn.pressed.connect(_on_start_single_player)
	left.add_child(play_btn)

	var sep_p2p: HSeparator = HSeparator.new()
	left.add_child(sep_p2p)

	left.add_child(_make_field_label("WebRTC P2P Signaling Tunnel URL (Cloudflare Tunnel)"))
	_tunnel_url_input = LineEdit.new()
	_tunnel_url_input.placeholder_text = "https://testing-web-word.trycloudflare.com or wss://..."
	left.add_child(_tunnel_url_input)

	left.add_child(_make_field_label("P2P Room Code"))
	var room_row: HBoxContainer = HBoxContainer.new()
	room_row.add_theme_constant_override("separation", 6)
	left.add_child(room_row)

	_room_code_input = LineEdit.new()
	_room_code_input.text = NetworkManager.DEFAULT_ROOM_CODE
	_room_code_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_row.add_child(_room_code_input)

	var rnd_btn: Button = Button.new()
	rnd_btn.text = "Random"
	rnd_btn.pressed.connect(_on_random_room_code)
	room_row.add_child(rnd_btn)

	var quick_p2p_btn: Button = Button.new()
	quick_p2p_btn.text = "Quick Co-op P2P (Auto Join or Host Room)"
	quick_p2p_btn.custom_minimum_size = Vector2(0, 40)
	quick_p2p_btn.modulate = Color(0.75, 1.0, 0.80)
	quick_p2p_btn.pressed.connect(_on_quick_coop_webrtc)
	left.add_child(quick_p2p_btn)

	var p2p_row: HBoxContainer = HBoxContainer.new()
	p2p_row.add_theme_constant_override("separation", 8)
	left.add_child(p2p_row)

	var host_p2p_btn: Button = Button.new()
	host_p2p_btn.text = "Host P2P Room (WebRTC)"
	host_p2p_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host_p2p_btn.pressed.connect(_on_host_webrtc)
	p2p_row.add_child(host_p2p_btn)

	var join_p2p_btn: Button = Button.new()
	join_p2p_btn.text = "Join P2P Room (WebRTC)"
	join_p2p_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_p2p_btn.pressed.connect(_on_join_webrtc)
	p2p_row.add_child(join_p2p_btn)

	# Right Column: Saved Worlds, Direct WebSocket Fallback & Controls
	var right: VBoxContainer = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 7)
	columns.add_child(right)

	right.add_child(_make_field_label("Saved Worlds (Delta Persistence)"))
	_saved_worlds_list = ItemList.new()
	_saved_worlds_list.custom_minimum_size = Vector2(0, 150)
	right.add_child(_saved_worlds_list)

	var load_btn: Button = Button.new()
	load_btn.text = "Load Selected World"
	load_btn.pressed.connect(_on_load_selected_world)
	right.add_child(load_btn)

	var sep_ws: HSeparator = HSeparator.new()
	right.add_child(sep_ws)

	right.add_child(_make_field_label("Direct WebSocket Server (LAN / Dedicated Fallback)"))
	var join_row: HBoxContainer = HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 6)
	right.add_child(join_row)

	_ws_url_input = LineEdit.new()
	_ws_url_input.text = "ws://127.0.0.1:8765"
	_ws_url_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_row.add_child(_ws_url_input)

	var join_btn: Button = Button.new()
	join_btn.text = "Join WS"
	join_btn.pressed.connect(_on_join_multiplayer)
	join_row.add_child(join_btn)

	var host_ws_btn: Button = Button.new()
	host_ws_btn.text = "Host Direct WebSocket (:8765)"
	host_ws_btn.pressed.connect(_on_host_multiplayer)
	right.add_child(host_ws_btn)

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
		+ "• Tab Inventory/Craft/PvP | M World Map | Esc Pause\n"
		+ "• O Online Players Board | Enter World Chat"
	)
	right.add_child(controls_box)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.modulate = Color(0.65, 0.90, 0.72)
	_status_label.text = "Enter a Cloudflare Tunnel URL for WebRTC P2P co-op, or play Single-Player."
	vbox.add_child(_status_label)


func _apply_launch_query_params() -> void:
	var url_ws: String = WebPlatformBridge.get_query_param("ws", WebPlatformBridge.get_query_param("signal", ""))
	var url_room: String = WebPlatformBridge.get_query_param("room", "")
	var url_name: String = WebPlatformBridge.get_query_param("name", "")

	if not url_name.is_empty():
		_player_name_input.text = url_name.strip_edges().left(20)
	if not url_room.is_empty():
		_room_code_input.text = url_room.strip_edges().to_upper()
	if not url_ws.is_empty():
		_tunnel_url_input.text = url_ws
		_status_label.text = "Cloudflare Tunnel loaded from ?ws= parameter! Click Quick Co-op, Host, or Join."
	elif not NetworkManager.signaling_url.is_empty():
		_tunnel_url_input.text = NetworkManager.signaling_url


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


func _on_random_room_code() -> void:
	var prefixes: PackedStringArray = PackedStringArray(["ODIN", "THOR", "FREYA", "VALK", "LOKI", "TYR"])
	_room_code_input.text = "%s-%03d" % [prefixes[randi() % prefixes.size()], randi_range(100, 999)]


func _on_start_single_player() -> void:
	ProceduralAudio.unlock_audio()
	NetworkManager.local_player_name = _player_name_input.text.strip_edges()
	var world_seed: int = SaveManager.start_new_world(_world_name_input.text, _seed_input.text)
	WorldClock.reset_clock(world_seed)
	NetworkManager.start_single_player()
	EventBus.game_started.emit(world_seed, SaveManager.active_world_name)
	get_tree().change_scene_to_file("res://scenes/main_game.tscn")


func _on_quick_coop_webrtc() -> void:
	ProceduralAudio.unlock_audio()
	NetworkManager.local_player_name = _player_name_input.text.strip_edges()
	var world_seed: int = SaveManager.start_new_world(_world_name_input.text, _seed_input.text)
	WorldClock.reset_clock(world_seed)
	var err: Error = NetworkManager.quick_play_webrtc_room(_tunnel_url_input.text, _room_code_input.text)
	if err == OK:
		get_tree().change_scene_to_file("res://scenes/main_game.tscn")


func _on_host_webrtc() -> void:
	ProceduralAudio.unlock_audio()
	NetworkManager.local_player_name = _player_name_input.text.strip_edges()
	var world_seed: int = SaveManager.start_new_world(_world_name_input.text, _seed_input.text)
	WorldClock.reset_clock(world_seed)
	var err: Error = NetworkManager.host_webrtc_room(_tunnel_url_input.text, _room_code_input.text)
	if err == OK:
		get_tree().change_scene_to_file("res://scenes/main_game.tscn")


func _on_join_webrtc() -> void:
	ProceduralAudio.unlock_audio()
	NetworkManager.local_player_name = _player_name_input.text.strip_edges()
	var err: Error = NetworkManager.join_webrtc_room(_tunnel_url_input.text, _room_code_input.text)
	if err == OK:
		get_tree().change_scene_to_file("res://scenes/main_game.tscn")


func _on_host_multiplayer() -> void:
	ProceduralAudio.unlock_audio()
	NetworkManager.local_player_name = _player_name_input.text.strip_edges()
	var world_seed: int = SaveManager.start_new_world(_world_name_input.text, _seed_input.text)
	WorldClock.reset_clock(world_seed)
	var err: Error = NetworkManager.host_websocket_server(NetworkManager.DEFAULT_WS_PORT, _room_code_input.text.strip_edges())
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
