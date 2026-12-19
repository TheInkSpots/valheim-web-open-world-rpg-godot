extends Control
## Main Menu for Valheim Web Edition:
## - WebRTC P2P (Cloudflare Tunnel WSS Signaling) ALWAYS visible at the top above the fold
## - ?ws= / ?room= / ?name= URL query parameter support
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
var _quick_p2p_btn: Button
var _host_p2p_btn: Button
var _join_p2p_btn: Button
var _cancel_p2p_btn: Button
var _test_tunnel_btn: Button
var _is_connecting_p2p: bool = false


func _ready() -> void:
	WebPlatformBridge.release_pointer_lock()
	_build_menu_ui()
	_apply_launch_query_params()
	_refresh_saved_worlds()
	NetworkManager.connection_status_changed.connect(_on_net_status)
	NetworkManager.signaling_room_ready.connect(_on_signaling_room_ready)
	NetworkManager.signaling_failed.connect(_on_signaling_failed)
	NetworkManager.tunnel_test_completed.connect(_on_tunnel_test_completed)


func _build_menu_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.06, 0.09, 0.12, 1.0)
	add_child(bg)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bg.add_child(scroll)

	var margin: MarginContainer = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	scroll.add_child(margin)

	var center: CenterContainer = CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(center)

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(900, 0)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.12, 0.16, 0.96), Color(0.62, 0.48, 0.28, 0.85), 10, 18, 2))
	center.add_child(card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	# --- Title ---
	var title: Label = Label.new()
	title.text = "VALHEIM: WEB EDITION"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.modulate = Color(0.96, 0.80, 0.42)
	vbox.add_child(title)

	var subtitle: Label = Label.new()
	subtitle.text = "Open-World Norse Survival Action-RPG  |  Godot 4 WebGL 2.0  |  WebRTC P2P (1-10 Players)"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 12)
	subtitle.modulate = Color(0.74, 0.82, 0.88)
	vbox.add_child(subtitle)

	# --- SECTION 1 (ALWAYS VISIBLE AT TOP): WebRTC P2P (Cloudflare Tunnel) ---
	var p2p_panel: PanelContainer = PanelContainer.new()
	p2p_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.10, 0.13, 0.95), Color(0.86, 0.66, 0.30, 0.95), 8, 12, 2))
	vbox.add_child(p2p_panel)

	var p2p_vbox: VBoxContainer = VBoxContainer.new()
	p2p_vbox.add_theme_constant_override("separation", 8)
	p2p_panel.add_child(p2p_vbox)

	var p2p_hdr: Label = Label.new()
	p2p_hdr.text = "WEBRTC P2P MULTIPLAYER  (Cloudflare Tunnel Signaling Server)"
	p2p_hdr.add_theme_font_size_override("font_size", 14)
	p2p_hdr.modulate = Color(0.98, 0.84, 0.46)
	p2p_vbox.add_child(p2p_hdr)

	# Row 1: Signaling Tunnel URL + Room Code + Random
	var row1: HBoxContainer = HBoxContainer.new()
	row1.add_theme_constant_override("separation", 12)
	p2p_vbox.add_child(row1)

	var tunnel_col: VBoxContainer = VBoxContainer.new()
	tunnel_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tunnel_col.size_flags_stretch_ratio = 2.2
	tunnel_col.add_theme_constant_override("separation", 3)
	row1.add_child(tunnel_col)
	tunnel_col.add_child(_make_field_label("Signaling Server Tunnel URL"))
	var tunnel_input_row: HBoxContainer = HBoxContainer.new()
	tunnel_input_row.add_theme_constant_override("separation", 6)
	tunnel_col.add_child(tunnel_input_row)
	_tunnel_url_input = LineEdit.new()
	_tunnel_url_input.placeholder_text = "https://testing-web-word.trycloudflare.com or wss://..."
	_tunnel_url_input.custom_minimum_size = Vector2(0, 32)
	_tunnel_url_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tunnel_input_row.add_child(_tunnel_url_input)
	_test_tunnel_btn = Button.new()
	_test_tunnel_btn.text = "Test"
	_test_tunnel_btn.custom_minimum_size = Vector2(68, 32)
	_test_tunnel_btn.pressed.connect(_on_test_tunnel)
	tunnel_input_row.add_child(_test_tunnel_btn)

	var room_col: VBoxContainer = VBoxContainer.new()
	room_col.custom_minimum_size = Vector2(240, 0)
	room_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_col.size_flags_stretch_ratio = 1.0
	room_col.add_theme_constant_override("separation", 3)
	row1.add_child(room_col)
	room_col.add_child(_make_field_label("Room Code or Room ID"))
	var room_input_row: HBoxContainer = HBoxContainer.new()
	room_input_row.add_theme_constant_override("separation", 6)
	room_col.add_child(room_input_row)
	_room_code_input = LineEdit.new()
	_room_code_input.text = NetworkManager.DEFAULT_ROOM_CODE
	_room_code_input.placeholder_text = "MIDGARD or RM-XXXXXX"
	_room_code_input.custom_minimum_size = Vector2(0, 32)
	_room_code_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_input_row.add_child(_room_code_input)
	var rnd_btn: Button = Button.new()
	rnd_btn.text = "Random"
	rnd_btn.custom_minimum_size = Vector2(72, 32)
	rnd_btn.pressed.connect(_on_random_room_code)
	room_input_row.add_child(rnd_btn)

	# Row 2: Quick Co-op / Host / Join / Cancel
	var p2p_btn_row: HBoxContainer = HBoxContainer.new()
	p2p_btn_row.add_theme_constant_override("separation", 8)
	p2p_vbox.add_child(p2p_btn_row)

	_quick_p2p_btn = Button.new()
	_quick_p2p_btn.text = "Quick Co-op P2P (Auto Join / Host)"
	_quick_p2p_btn.custom_minimum_size = Vector2(0, 36)
	_quick_p2p_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quick_p2p_btn.size_flags_stretch_ratio = 1.5
	_quick_p2p_btn.modulate = Color(0.75, 1.0, 0.80)
	_quick_p2p_btn.pressed.connect(_on_quick_coop_webrtc)
	p2p_btn_row.add_child(_quick_p2p_btn)

	_host_p2p_btn = Button.new()
	_host_p2p_btn.text = "Host P2P Room"
	_host_p2p_btn.custom_minimum_size = Vector2(0, 36)
	_host_p2p_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_host_p2p_btn.pressed.connect(_on_host_webrtc)
	p2p_btn_row.add_child(_host_p2p_btn)

	_join_p2p_btn = Button.new()
	_join_p2p_btn.text = "Join P2P Room"
	_join_p2p_btn.custom_minimum_size = Vector2(0, 36)
	_join_p2p_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_join_p2p_btn.pressed.connect(_on_join_webrtc)
	p2p_btn_row.add_child(_join_p2p_btn)

	_cancel_p2p_btn = Button.new()
	_cancel_p2p_btn.text = "Cancel"
	_cancel_p2p_btn.custom_minimum_size = Vector2(76, 36)
	_cancel_p2p_btn.visible = false
	_cancel_p2p_btn.pressed.connect(_on_cancel_p2p)
	p2p_btn_row.add_child(_cancel_p2p_btn)

	# --- SECTION 2: Compact 2-Column Body ---
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	vbox.add_child(columns)

	# Left Column: Viking Profile, World & Saved Worlds
	var left: VBoxContainer = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	columns.add_child(left)

	var profile_row: HBoxContainer = HBoxContainer.new()
	profile_row.add_theme_constant_override("separation", 8)
	left.add_child(profile_row)

	var name_col: VBoxContainer = VBoxContainer.new()
	name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_col.add_theme_constant_override("separation", 2)
	profile_row.add_child(name_col)
	name_col.add_child(_make_field_label("Viking Name"))
	_player_name_input = LineEdit.new()
	_player_name_input.text = "Bjorn_%d" % randi_range(10, 99)
	name_col.add_child(_player_name_input)

	var world_col: VBoxContainer = VBoxContainer.new()
	world_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	world_col.add_theme_constant_override("separation", 2)
	profile_row.add_child(world_col)
	world_col.add_child(_make_field_label("World Name"))
	_world_name_input = LineEdit.new()
	_world_name_input.text = "Midgard"
	world_col.add_child(_world_name_input)

	var seed_col: VBoxContainer = VBoxContainer.new()
	seed_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_col.add_theme_constant_override("separation", 2)
	profile_row.add_child(seed_col)
	seed_col.add_child(_make_field_label("World Seed"))
	_seed_input = LineEdit.new()
	_seed_input.text = "ODIN-742"
	seed_col.add_child(_seed_input)

	var play_btn: Button = Button.new()
	play_btn.text = "Enter Valheim (Single-Player)"
	play_btn.custom_minimum_size = Vector2(0, 34)
	play_btn.pressed.connect(_on_start_single_player)
	left.add_child(play_btn)

	if OS.is_debug_build() or GameConfig.gm_console_enabled:
		var gm_btn: Button = Button.new()
		gm_btn.text = "GM Test Map (Debug)"
		gm_btn.custom_minimum_size = Vector2(0, 28)
		gm_btn.modulate = Color(0.98, 0.84, 0.44)
		gm_btn.pressed.connect(func() -> void:
			ProceduralAudio.unlock_audio()
			get_tree().change_scene_to_file("res://scenes/debug/gm_test_map.tscn")
		)
		left.add_child(gm_btn)

	left.add_child(_make_field_label("Saved Worlds (Delta Persistence)"))
	_saved_worlds_list = ItemList.new()
	_saved_worlds_list.custom_minimum_size = Vector2(0, 82)
	left.add_child(_saved_worlds_list)

	var load_btn: Button = Button.new()
	load_btn.text = "Load Selected World"
	load_btn.pressed.connect(_on_load_selected_world)
	left.add_child(load_btn)

	# Right Column: Controls & Direct WebSocket Fallback
	var right: VBoxContainer = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	columns.add_child(right)

	var controls_panel: PanelContainer = PanelContainer.new()
	controls_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.11, 0.85), Color(0.38, 0.34, 0.28, 0.65), 6, 10, 1))
	right.add_child(controls_panel)

	var controls_box: Label = Label.new()
	controls_box.add_theme_font_size_override("font_size", 11)
	controls_box.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls_box.modulate = Color(0.84, 0.86, 0.90)
	controls_box.text = (
		"Controls:\n"
		+ "• WASD Move  |  Shift Sprint  |  Space Jump  |  Ctrl Sneak\n"
		+ "• LMB Attack / Place  |  RMB Block / Parry (0.25s) / Dismantle\n"
		+ "• MMB Secondary  |  Block + Space Dodge Roll\n"
		+ "• 1-8 Hotbar  |  E Interact  |  F Forsaken Power  |  B Build\n"
		+ "• Tab Inventory/Craft/PvP  |  M World Map  |  Esc Pause\n"
		+ "• O Online Board & Debug Log  |  Enter Lower-Right Chat"
	)
	controls_panel.add_child(controls_box)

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
	host_ws_btn.text = "Host WS"
	host_ws_btn.pressed.connect(_on_host_multiplayer)
	join_row.add_child(host_ws_btn)

	# --- SECTION 3: Footer Status ---
	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.modulate = Color(0.65, 0.90, 0.72)
	_status_label.text = "Enter a Cloudflare Tunnel URL for WebRTC P2P co-op, or play Single-Player."
	vbox.add_child(_status_label)


func _make_panel_style(bg_col: Color, border_col: Color, radius: int, pad: int, border_w: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	return sb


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
	l.add_theme_font_size_override("font_size", 11)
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


func _on_test_tunnel() -> void:
	ProceduralAudio.unlock_audio()
	if _test_tunnel_btn != null:
		_test_tunnel_btn.disabled = true
	if _status_label != null:
		_status_label.modulate = Color(0.98, 0.84, 0.45)
		_status_label.text = "Testing signaling tunnel /health..."
	NetworkManager.test_signaling_tunnel(_tunnel_url_input.text)


func _on_tunnel_test_completed(ok: bool, message: String) -> void:
	if _test_tunnel_btn != null:
		_test_tunnel_btn.disabled = false
	if _status_label != null:
		_status_label.modulate = Color(0.60, 0.96, 0.68) if ok else Color(1.0, 0.45, 0.38)
		_status_label.text = message


func _on_start_single_player() -> void:
	ProceduralAudio.unlock_audio()
	NetworkManager.local_player_name = _player_name_input.text.strip_edges()
	var world_seed: int = SaveManager.start_new_world(_world_name_input.text, _seed_input.text)
	WorldClock.reset_clock(world_seed)
	NetworkManager.start_single_player()
	EventBus.game_started.emit(world_seed, SaveManager.active_world_name)
	get_tree().change_scene_to_file("res://scenes/main_game.tscn")


func _set_connecting_state(connecting: bool, status_text: String) -> void:
	_is_connecting_p2p = connecting
	if _quick_p2p_btn != null:
		_quick_p2p_btn.disabled = connecting
	if _host_p2p_btn != null:
		_host_p2p_btn.disabled = connecting
	if _join_p2p_btn != null:
		_join_p2p_btn.disabled = connecting
	if _cancel_p2p_btn != null:
		_cancel_p2p_btn.visible = connecting
	if not status_text.is_empty() and _status_label != null:
		_status_label.modulate = Color(0.98, 0.84, 0.45) if connecting else Color(0.65, 0.90, 0.72)
		_status_label.text = status_text


func _on_cancel_p2p() -> void:
	NetworkManager.disconnect_session()
	_set_connecting_state(false, "Cancelled.")


func _on_quick_coop_webrtc() -> void:
	ProceduralAudio.unlock_audio()
	NetworkManager.local_player_name = _player_name_input.text.strip_edges()
	var err: Error = NetworkManager.quick_play_webrtc_room(_tunnel_url_input.text, _room_code_input.text)
	if err == OK:
		_set_connecting_state(true, "Connecting to signaling server (%s)..." % NetworkManager.signaling_url)


func _on_host_webrtc() -> void:
	ProceduralAudio.unlock_audio()
	NetworkManager.local_player_name = _player_name_input.text.strip_edges()
	var err: Error = NetworkManager.host_webrtc_room(_tunnel_url_input.text, _room_code_input.text)
	if err == OK:
		_set_connecting_state(true, "Connecting to signaling server (%s)..." % NetworkManager.signaling_url)


func _on_join_webrtc() -> void:
	ProceduralAudio.unlock_audio()
	NetworkManager.local_player_name = _player_name_input.text.strip_edges()
	var err: Error = NetworkManager.join_webrtc_room(_tunnel_url_input.text, _room_code_input.text)
	if err == OK:
		_set_connecting_state(true, "Connecting to signaling server (%s)..." % NetworkManager.signaling_url)


func _on_signaling_room_ready(is_host: bool, _r_code: String, _r_id: String) -> void:
	_is_connecting_p2p = false
	if is_host:
		var world_seed: int = SaveManager.start_new_world(_world_name_input.text, _seed_input.text)
		WorldClock.reset_clock(world_seed)
	get_tree().change_scene_to_file("res://scenes/main_game.tscn")


func _on_signaling_failed(reason: String) -> void:
	_set_connecting_state(false, "")
	if _status_label != null:
		_status_label.modulate = Color(1.0, 0.45, 0.38)
		_status_label.text = reason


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
