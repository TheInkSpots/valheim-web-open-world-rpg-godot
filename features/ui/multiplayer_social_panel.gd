class_name MultiplayerSocialPanel
extends CanvasLayer
## Online Players Board & Live World Chatroom ([O] / [Enter]).
## Includes an always-on fading bottom-right mini chat feed during gameplay
## and a full interactive modal with peer roster, Invite Link copy, and live chatroom.

signal closed()

var _mini_feed_box: VBoxContainer
var _modal_root: ColorRect
var _session_label: Label
var _copy_link_btn: Button
var _players_vbox: VBoxContainer
var _chat_scroll: ScrollContainer
var _chat_vbox: VBoxContainer
var _chat_input: LineEdit


func _ready() -> void:
	layer = 15
	_build_ui()
	NetworkManager.peer_list_changed.connect(_on_peers_changed)
	NetworkManager.connection_status_changed.connect(_on_status_changed)
	NetworkManager.chat_message_received.connect(_on_chat_received)
	refresh_all()


func is_open() -> bool:
	return _modal_root != null and _modal_root.visible


func open_panel(focus_chat: bool = false) -> void:
	if _modal_root == null:
		return
	_modal_root.visible = true
	_mini_feed_box.visible = false
	refresh_all()
	if focus_chat and _chat_input != null:
		_chat_input.grab_focus()


func close_panel() -> void:
	if _modal_root == null:
		return
	if _chat_input != null:
		_chat_input.release_focus()
	_modal_root.visible = false
	_mini_feed_box.visible = true
	closed.emit()


func refresh_all() -> void:
	_refresh_header()
	_refresh_players()
	_refresh_chat_history()


func _build_ui() -> void:
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- Always-on bottom-right mini chat feed ---
	_mini_feed_box = VBoxContainer.new()
	_mini_feed_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_mini_feed_box.offset_left = -420
	_mini_feed_box.offset_top = -220
	_mini_feed_box.offset_right = -18
	_mini_feed_box.offset_bottom = -18
	_mini_feed_box.alignment = BoxContainer.ALIGNMENT_END
	_mini_feed_box.add_theme_constant_override("separation", 3)
	_mini_feed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_mini_feed_box)

	# --- Full modal (Online Players Board + Chatroom) ---
	_modal_root = ColorRect.new()
	_modal_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_root.color = Color(0.04, 0.05, 0.08, 0.72)
	_modal_root.visible = false
	root.add_child(_modal_root)

	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -430
	panel.offset_top = -250
	panel.offset_right = 430
	panel.offset_bottom = 250
	_modal_root.add_child(panel)

	var outer_vbox: VBoxContainer = VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 10)
	panel.add_child(outer_vbox)

	# Header Row
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	outer_vbox.add_child(header)

	_session_label = Label.new()
	_session_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_session_label.add_theme_font_size_override("font_size", 16)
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

	# Split body
	var split: HBoxContainer = HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	outer_vbox.add_child(split)

	# Left column: Online Players Board
	var players_col: VBoxContainer = VBoxContainer.new()
	players_col.custom_minimum_size = Vector2(310, 0)
	players_col.add_theme_constant_override("separation", 6)
	split.add_child(players_col)

	var players_hdr: Label = Label.new()
	players_hdr.text = "ONLINE VIKINGS"
	players_hdr.add_theme_font_size_override("font_size", 14)
	players_hdr.modulate = Color(0.75, 0.90, 1.0)
	players_col.add_child(players_hdr)

	var players_scroll: ScrollContainer = ScrollContainer.new()
	players_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	players_col.add_child(players_scroll)

	_players_vbox = VBoxContainer.new()
	_players_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_players_vbox.add_theme_constant_override("separation", 4)
	players_scroll.add_child(_players_vbox)

	# Right column: World Chatroom
	var chat_col: VBoxContainer = VBoxContainer.new()
	chat_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_col.add_theme_constant_override("separation", 6)
	split.add_child(chat_col)

	var chat_hdr: Label = Label.new()
	chat_hdr.text = "VALHEIM CHATROOM"
	chat_hdr.add_theme_font_size_override("font_size", 14)
	chat_hdr.modulate = Color(0.95, 0.88, 0.65)
	chat_col.add_child(chat_hdr)

	_chat_scroll = ScrollContainer.new()
	_chat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chat_col.add_child(_chat_scroll)

	_chat_vbox = VBoxContainer.new()
	_chat_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_vbox.add_theme_constant_override("separation", 3)
	_chat_scroll.add_child(_chat_vbox)

	var input_row: HBoxContainer = HBoxContainer.new()
	input_row.add_theme_constant_override("separation", 6)
	chat_col.add_child(input_row)

	_chat_input = LineEdit.new()
	_chat_input.placeholder_text = "Type message and press Enter..."
	_chat_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_input.max_length = NetworkManager.MAX_CHAT_LEN
	_chat_input.text_submitted.connect(_on_chat_submitted)
	input_row.add_child(_chat_input)

	var send_btn: Button = Button.new()
	send_btn.text = "Send"
	send_btn.pressed.connect(_submit_chat)
	input_row.add_child(send_btn)


func _refresh_header() -> void:
	if _session_label == null:
		return
	var online_count: int = maxi(1, NetworkManager.connected_peers.size())
	_session_label.text = "%s  |  Room: %s  |  %d / %d Vikings Online" % [
		NetworkManager.get_transport_label(),
		NetworkManager.room_code,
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

	var local_id: int = 1
	if NetworkManager.is_multiplayer_active and multiplayer.multiplayer_peer != null:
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

		var tag_parts: String = ""
		if pid == local_id:
			tag_parts += " (You)"
		if is_h:
			tag_parts += " [HOST]"

		var row_lbl: Label = Label.new()
		row_lbl.text = "• %s%s  |  Zone (%d, %d)  |  %s" % [
			pname,
			tag_parts,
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
		ch.queue_free()
	for entry: Dictionary in NetworkManager.chat_history:
		_add_chat_line(entry)
	_scroll_chat_to_bottom()


func _add_chat_line(entry: Dictionary) -> void:
	var lbl: Label = _make_chat_label(entry)
	_chat_vbox.add_child(lbl)


func _add_mini_feed_line(entry: Dictionary) -> void:
	var lbl: Label = _make_chat_label(entry)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini_feed_box.add_child(lbl)
	while _mini_feed_box.get_child_count() > 5:
		_mini_feed_box.get_child(0).queue_free()
	var tw: Tween = create_tween()
	tw.tween_interval(8.0)
	tw.tween_property(lbl, "modulate:a", 0.0, 1.0)
	tw.tween_callback(lbl.queue_free)


func _make_chat_label(entry: Dictionary) -> Label:
	var lbl: Label = Label.new()
	var time_s: String = String(entry.get("time", ""))
	var sender_s: String = String(entry.get("sender_name", "Viking"))
	var text_s: String = String(entry.get("text", ""))
	var is_sys: bool = bool(entry.get("is_system", false))
	lbl.text = "[%s] %s: %s" % [time_s, sender_s, text_s] if not is_sys else "[%s] * %s" % [time_s, text_s]
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.modulate = Color(0.95, 0.85, 0.45) if is_sys else Color(0.92, 0.94, 0.96)
	return lbl


func _scroll_chat_to_bottom() -> void:
	if _chat_scroll == null or not is_inside_tree():
		return
	await get_tree().process_frame
	if is_instance_valid(_chat_scroll):
		var vbar: VScrollBar = _chat_scroll.get_v_scroll_bar()
		if vbar != null:
			_chat_scroll.scroll_vertical = int(vbar.max_value)


func _on_chat_submitted(_text: String) -> void:
	_submit_chat()


func _submit_chat() -> void:
	if _chat_input == null:
		return
	var msg: String = _chat_input.text
	_chat_input.text = ""
	if not msg.strip_edges().is_empty():
		NetworkManager.send_chat_message(msg)


func _on_copy_invite_pressed() -> void:
	var invite_url: String = WebPlatformBridge.build_shareable_invite_url(NetworkManager.signaling_url, NetworkManager.room_code)
	WebPlatformBridge.copy_to_clipboard(invite_url)
	EventBus.notification_posted.emit("Copied invite URL to clipboard!", Color(0.55, 0.95, 0.65))


func _on_peers_changed(_peers: Dictionary) -> void:
	_refresh_header()
	if is_open():
		_refresh_players()


func _on_status_changed(_status: String, _connected: bool) -> void:
	_refresh_header()


func _on_chat_received(entry: Dictionary) -> void:
	if _chat_vbox != null:
		_add_chat_line(entry)
		while _chat_vbox.get_child_count() > NetworkManager.MAX_CHAT_HISTORY:
			_chat_vbox.get_child(0).queue_free()
	if is_open():
		_scroll_chat_to_bottom()
	elif _mini_feed_box != null:
		_add_mini_feed_line(entry)
