class_name MultiplayerSocialPanel
extends CanvasLayer
## Persistent Lower-Right Corner Chatroom + Online Vikings Board & Debug Log modal ([O]).
## - Always displays live chat messages in a styled translucent Nordic panel in the lower-right corner.
## - Pressing [Enter] activates inline lower-right chat typing without hiding the 3D world.
## - Pressing [O] opens the Online Vikings Board + Network Debug Log modal while keeping lower-right chat visible.

signal closed()

var _corner_chat_panel: PanelContainer
var _corner_chat_root: VBoxContainer
var _chat_hdr_row: HBoxContainer
var _chat_title_lbl: Label
var _chat_scroll: ScrollContainer
var _chat_vbox: VBoxContainer
var _chat_input_row: HBoxContainer
var _chat_input: LineEdit
var _chat_hint_label: Label
var _chat_typing_active: bool = false

var _board_modal: ColorRect
var _session_label: Label
var _copy_link_btn: Button
var _players_vbox: VBoxContainer
var _debug_scroll: ScrollContainer
var _debug_vbox: VBoxContainer

var _passive_style: StyleBoxFlat
var _active_style: StyleBoxFlat


func _ready() -> void:
	layer = 10
	_passive_style = _make_style(Color(0.05, 0.07, 0.10, 0.62), Color(0.55, 0.45, 0.28, 0.55), 6, 8, 1)
	_active_style = _make_style(Color(0.06, 0.08, 0.12, 0.92), Color(0.95, 0.78, 0.36, 0.95), 6, 8, 2)
	_build_ui()
	NetworkManager.peer_list_changed.connect(_on_peers_changed)
	NetworkManager.connection_status_changed.connect(_on_status_changed)
	NetworkManager.chat_message_received.connect(_on_chat_received)
	NetworkManager.chat_history_synced.connect(_refresh_chat_history)
	NetworkManager.debug_log_added.connect(_on_debug_log_added)
	refresh_all()


func _exit_tree() -> void:
	if NetworkManager.peer_list_changed.is_connected(_on_peers_changed):
		NetworkManager.peer_list_changed.disconnect(_on_peers_changed)
	if NetworkManager.connection_status_changed.is_connected(_on_status_changed):
		NetworkManager.connection_status_changed.disconnect(_on_status_changed)
	if NetworkManager.chat_message_received.is_connected(_on_chat_received):
		NetworkManager.chat_message_received.disconnect(_on_chat_received)
	if NetworkManager.chat_history_synced.is_connected(_refresh_chat_history):
		NetworkManager.chat_history_synced.disconnect(_refresh_chat_history)
	if NetworkManager.debug_log_added.is_connected(_on_debug_log_added):
		NetworkManager.debug_log_added.disconnect(_on_debug_log_added)


func is_open() -> bool:
	return (_board_modal != null and _board_modal.visible) or _chat_typing_active


func open_panel(focus_chat: bool = false) -> void:
	if _corner_chat_panel == null:
		return
	if focus_chat:
		_board_modal.visible = false
		_chat_typing_active = true
		_set_chat_interactive(true)
		refresh_all()
		_chat_input.grab_focus()
	else:
		_board_modal.visible = true
		_chat_typing_active = false
		_set_chat_interactive(true)
		refresh_all()


func close_panel() -> void:
	if _corner_chat_panel == null:
		return
	if _chat_input != null:
		_chat_input.release_focus()
	_board_modal.visible = false
	_chat_typing_active = false
	_set_chat_interactive(false)
	closed.emit()


func refresh_all() -> void:
	_refresh_header()
	_refresh_players()
	_refresh_chat_history()
	_refresh_debug_logs()


func _build_ui() -> void:
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- Online Vikings Board & Debug Log Modal ([O]) ---
	_board_modal = ColorRect.new()
	_board_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_board_modal.color = Color(0.03, 0.04, 0.07, 0.65)
	_board_modal.visible = false
	root.add_child(_board_modal)

	var board_panel: PanelContainer = PanelContainer.new()
	board_panel.set_anchors_preset(Control.PRESET_CENTER)
	board_panel.offset_left = -390
	board_panel.offset_top = -225
	board_panel.offset_right = 390
	board_panel.offset_bottom = 205
	board_panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.10, 0.14, 0.96), Color(0.76, 0.58, 0.30, 0.90), 8, 14, 2))
	_board_modal.add_child(board_panel)

	var outer_vbox: VBoxContainer = VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 10)
	board_panel.add_child(outer_vbox)

	# Header Row
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	outer_vbox.add_child(header)

	_session_label = Label.new()
	_session_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_session_label.add_theme_font_size_override("font_size", 15)
	_session_label.modulate = Color(0.96, 0.84, 0.48)
	header.add_child(_session_label)

	_copy_link_btn = Button.new()
	_copy_link_btn.text = "Copy Invite Link"
	_copy_link_btn.pressed.connect(_on_copy_invite_pressed)
	header.add_child(_copy_link_btn)

	var close_btn: Button = Button.new()
	close_btn.text = "Close [Esc]"
	close_btn.pressed.connect(close_panel)
	header.add_child(close_btn)

	# Split body: Online Vikings (left) + Network Debug Log (right)
	var split: HBoxContainer = HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	outer_vbox.add_child(split)

	var players_col: VBoxContainer = VBoxContainer.new()
	players_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	players_col.add_theme_constant_override("separation", 6)
	split.add_child(players_col)

	var players_hdr: Label = Label.new()
	players_hdr.text = "ONLINE VIKINGS"
	players_hdr.add_theme_font_size_override("font_size", 13)
	players_hdr.modulate = Color(0.75, 0.90, 1.0)
	players_col.add_child(players_hdr)

	var players_scroll: ScrollContainer = ScrollContainer.new()
	players_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	players_col.add_child(players_scroll)

	_players_vbox = VBoxContainer.new()
	_players_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_players_vbox.add_theme_constant_override("separation", 4)
	players_scroll.add_child(_players_vbox)

	var debug_col: VBoxContainer = VBoxContainer.new()
	debug_col.custom_minimum_size = Vector2(340, 0)
	debug_col.add_theme_constant_override("separation", 6)
	split.add_child(debug_col)

	var debug_hdr: Label = Label.new()
	debug_hdr.text = "NETWORK DEBUG LOG"
	debug_hdr.add_theme_font_size_override("font_size", 13)
	debug_hdr.modulate = Color(0.95, 0.78, 0.45)
	debug_col.add_child(debug_hdr)

	_debug_scroll = ScrollContainer.new()
	_debug_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	debug_col.add_child(_debug_scroll)

	_debug_vbox = VBoxContainer.new()
	_debug_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_debug_vbox.add_theme_constant_override("separation", 2)
	_debug_scroll.add_child(_debug_vbox)

	# --- Persistent Lower-Right Corner Chatbox (compact 4-line feed!) ---
	_corner_chat_panel = PanelContainer.new()
	_corner_chat_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_corner_chat_panel.offset_left = -336
	_corner_chat_panel.offset_top = -126
	_corner_chat_panel.offset_right = -16
	_corner_chat_panel.offset_bottom = -16
	_corner_chat_panel.add_theme_stylebox_override("panel", _passive_style)
	root.add_child(_corner_chat_panel)

	_corner_chat_root = VBoxContainer.new()
	_corner_chat_root.add_theme_constant_override("separation", 5)
	_corner_chat_panel.add_child(_corner_chat_root)

	_chat_hdr_row = HBoxContainer.new()
	_chat_hdr_row.add_theme_constant_override("separation", 8)
	_corner_chat_root.add_child(_chat_hdr_row)

	_chat_title_lbl = Label.new()
	_chat_title_lbl.text = "WORLD CHAT"
	_chat_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_title_lbl.add_theme_font_size_override("font_size", 12)
	_chat_title_lbl.modulate = Color(0.96, 0.84, 0.48)
	_chat_hdr_row.add_child(_chat_title_lbl)

	_chat_hint_label = Label.new()
	_chat_hint_label.text = "[Enter] Type  |  [O] Players"
	_chat_hint_label.add_theme_font_size_override("font_size", 10)
	_chat_hint_label.modulate = Color(0.76, 0.82, 0.88, 0.82)
	_chat_hdr_row.add_child(_chat_hint_label)

	_chat_scroll = ScrollContainer.new()
	_chat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_corner_chat_root.add_child(_chat_scroll)

	_chat_vbox = VBoxContainer.new()
	_chat_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_vbox.add_theme_constant_override("separation", 2)
	_chat_scroll.add_child(_chat_vbox)

	_chat_input_row = HBoxContainer.new()
	_chat_input_row.add_theme_constant_override("separation", 6)
	_chat_input_row.visible = false
	_corner_chat_root.add_child(_chat_input_row)

	_chat_input = LineEdit.new()
	_chat_input.placeholder_text = "Say something... (Enter send, Esc close)"
	_chat_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_input.max_length = NetworkManager.MAX_CHAT_LEN
	_chat_input.text_submitted.connect(_on_chat_submitted)
	_chat_input_row.add_child(_chat_input)

	var send_btn: Button = Button.new()
	send_btn.text = "Send"
	send_btn.pressed.connect(_submit_chat)
	_chat_input_row.add_child(send_btn)

	_set_chat_interactive(false)


func _set_chat_interactive(active: bool) -> void:
	if _corner_chat_panel == null:
		return
	_corner_chat_panel.add_theme_stylebox_override("panel", _active_style if active else _passive_style)
	_chat_input_row.visible = active
	_chat_hint_label.text = "[Esc] Close  |  [O] Players" if active else "[Enter] Type  |  [O] Players"
	var filter: Control.MouseFilter = Control.MOUSE_FILTER_STOP if active else Control.MOUSE_FILTER_IGNORE
	_corner_chat_panel.mouse_filter = filter
	_corner_chat_root.mouse_filter = filter
	_chat_scroll.mouse_filter = filter
	_chat_vbox.mouse_filter = filter
	if _chat_hdr_row != null:
		_chat_hdr_row.mouse_filter = filter
	if _chat_title_lbl != null:
		_chat_title_lbl.mouse_filter = filter
	if _chat_hint_label != null:
		_chat_hint_label.mouse_filter = filter
	var vbar: VScrollBar = _chat_scroll.get_v_scroll_bar()
	if vbar != null:
		vbar.mouse_filter = filter


func _make_style(bg_col: Color, border_col: Color, radius: int, pad: int, border_w: int) -> StyleBoxFlat:
	return UiStyle.panel(bg_col, border_col, radius, pad, border_w)


func _refresh_header() -> void:
	if _session_label == null:
		return
	var online_count: int = maxi(1, NetworkManager.connected_peers.size())
	var id_txt: String = " (%s)" % NetworkManager.room_id if not NetworkManager.room_id.is_empty() else ""
	_session_label.text = "%s  |  Room: %s%s  |  %d / %d Vikings" % [
		NetworkManager.get_transport_label(),
		NetworkManager.room_code,
		id_txt,
		online_count,
		NetworkManager.MAX_PLAYERS,
	]
	if _copy_link_btn != null:
		_copy_link_btn.disabled = NetworkManager.signaling_url.is_empty()


func _refresh_players() -> void:
	if _players_vbox == null:
		return
	for ch: Node in _players_vbox.get_children():
		ch.queue_free()

	var local_id: int = NetworkManager.local_peer_id
	if local_id <= 0 and NetworkManager.is_multiplayer_active and multiplayer.multiplayer_peer != null:
		local_id = multiplayer.get_unique_id()

	var peer_ids: Array[int] = []
	for pid_var: Variant in NetworkManager.connected_peers.keys():
		peer_ids.append(int(pid_var))
	peer_ids.sort()

	for pid: int in peer_ids:
		var info: Dictionary = NetworkManager.connected_peers[pid]
		var pname: String = String(info.get("name", "Viking_%d" % pid))
		var z_val: Variant = info.get("zone", Vector2i.ZERO)
		var zone: Vector2i = z_val as Vector2i if z_val is Vector2i else Vector2i.ZERO
		var pvp: bool = bool(info.get("pvp", false))
		var is_h: bool = pid == 1 or bool(info.get("is_host", false))

		var tags: String = " (Peer #%d)" % pid
		if pid == local_id:
			tags += " (You)"
		if is_h:
			tags += " [HOST]"

		var row_lbl: Label = Label.new()
		row_lbl.text = "• %s%s  |  Zone (%d, %d)  |  %s" % [
			pname,
			tags,
			zone.x,
			zone.y,
			"⚔ PvP" if pvp else "Safe",
		]
		row_lbl.add_theme_font_size_override("font_size", 12)
		row_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row_lbl.modulate = Color(1.0, 0.55, 0.45) if pvp else (Color(1.0, 0.88, 0.52) if is_h else Color(0.86, 0.92, 0.96))
		_players_vbox.add_child(row_lbl)


func _refresh_chat_history() -> void:
	if _chat_vbox == null:
		return
	for ch: Node in _chat_vbox.get_children():
		_chat_vbox.remove_child(ch)
		ch.queue_free()
	var total: int = NetworkManager.chat_history.size()
	var start_idx: int = maxi(0, total - 4) if not _chat_typing_active else 0
	for i: int in range(start_idx, total):
		_add_chat_line(NetworkManager.chat_history[i])
	_scroll_chat_to_bottom()


func _refresh_debug_logs() -> void:
	if _debug_vbox == null:
		return
	for ch: Node in _debug_vbox.get_children():
		ch.queue_free()
	for line: String in NetworkManager.debug_logs:
		_add_debug_line(line)
	_scroll_debug_to_bottom()


func _add_chat_line(entry: Dictionary) -> void:
	var lbl: Label = _make_chat_label(entry)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chat_vbox.add_child(lbl)


func _add_debug_line(line: String) -> void:
	var lbl: Label = Label.new()
	lbl.text = line
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.modulate = Color(1.0, 0.50, 0.40) if line.contains("[ERROR]") else (Color(0.60, 0.96, 0.72) if line.contains("[P2P JOINED]") or line.contains("[ROOM OPENED]") else Color(0.76, 0.82, 0.90))
	_debug_vbox.add_child(lbl)
	while _debug_vbox.get_child_count() > NetworkManager.MAX_DEBUG_LOGS:
		var oldest_dbg: Node = _debug_vbox.get_child(0)
		_debug_vbox.remove_child(oldest_dbg)
		oldest_dbg.queue_free()


func _make_chat_label(entry: Dictionary) -> Label:
	var lbl: Label = Label.new()
	var time_s: String = String(entry.get("time", ""))
	var sender_s: String = String(entry.get("sender_name", "Viking"))
	var text_s: String = String(entry.get("text", ""))
	var is_sys: bool = bool(entry.get("is_system", false))
	lbl.text = "[%s] %s: %s" % [time_s, sender_s, text_s] if not is_sys else "[%s] * %s" % [time_s, text_s]
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	lbl.modulate = Color(0.98, 0.86, 0.46) if is_sys else Color(0.93, 0.95, 0.98)
	return lbl


func _scroll_chat_to_bottom() -> void:
	if _chat_scroll == null or not is_inside_tree():
		return
	await get_tree().process_frame
	if is_instance_valid(_chat_scroll):
		var vbar: VScrollBar = _chat_scroll.get_v_scroll_bar()
		if vbar != null:
			_chat_scroll.scroll_vertical = int(vbar.max_value)


func _scroll_debug_to_bottom() -> void:
	if _debug_scroll == null or not is_inside_tree():
		return
	await get_tree().process_frame
	if is_instance_valid(_debug_scroll):
		var vbar: VScrollBar = _debug_scroll.get_v_scroll_bar()
		if vbar != null:
			_debug_scroll.scroll_vertical = int(vbar.max_value)


func _on_chat_submitted(text: String) -> void:
	if text.strip_edges().is_empty():
		close_panel()
		return
	_submit_chat()


func _submit_chat() -> void:
	if _chat_input == null:
		return
	var msg: String = _chat_input.text
	_chat_input.text = ""
	if not msg.strip_edges().is_empty():
		NetworkManager.send_chat_message(msg)
		_chat_input.grab_focus()


func _on_copy_invite_pressed() -> void:
	var invite_url: String = WebPlatformBridge.build_shareable_invite_url(NetworkManager.signaling_url, NetworkManager.room_code)
	WebPlatformBridge.copy_to_clipboard(invite_url)
	EventBus.notification_posted.emit("Copied invite URL to clipboard!", Color(0.55, 0.95, 0.65))


func _on_peers_changed(_peers: Dictionary) -> void:
	_refresh_header()
	if _board_modal != null and _board_modal.visible:
		_refresh_players()


func _on_status_changed(_status: String, _connected: bool) -> void:
	_refresh_header()


func _on_chat_received(entry: Dictionary) -> void:
	if _chat_vbox != null:
		_add_chat_line(entry)
		var max_lines: int = NetworkManager.MAX_CHAT_HISTORY if _chat_typing_active else 4
		while _chat_vbox.get_child_count() > max_lines:
			var oldest: Node = _chat_vbox.get_child(0)
			_chat_vbox.remove_child(oldest)
			oldest.queue_free()
		_scroll_chat_to_bottom()


func _on_debug_log_added(line: String) -> void:
	if _debug_vbox != null:
		_add_debug_line(line)
		if _board_modal != null and _board_modal.visible:
			_scroll_debug_to_bottom()
