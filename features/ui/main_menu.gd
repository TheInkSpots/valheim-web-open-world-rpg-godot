extends Control
## Upgraded V7 Starting Menu for Valheim: Web Edition.
## - Live 3D Nordic shoreline campfire diorama (SubViewport w/ terrain & ocean shaders)
## - Landing Overlay: Continue, Play Worlds, Characters, Settings, GM Test Map, Quit (hidden on web)
## - Compact Quick Co-op WebRTC P2P panel kept visible on Landing (_tunnel_url_input, _room_code_input, _status_label)
## - CharacterSelectPanel, WorldSelectPanel, SettingsPanel, and Web-safe async LoadingScreen.

var _backdrop_vp: SubViewport = null
var _backdrop: MainMenuBackdrop = null
var _landing_root: Control = null
var _char_panel: CharacterSelectPanel = null
var _world_panel: WorldSelectPanel = null
var _settings_panel: SettingsPanel = null
var _loading_screen: LoadingScreen = null
var _fade_rect: ColorRect = null

var _continue_btn: Button = null
var _play_btn: Button = null
var _chars_btn: Button = null
var _settings_btn: Button = null
var _gm_btn: Button = null
var _quit_btn: Button = null
var _mute_btn: Button = null
var _lang_btn: Button = null
var _status_is_default: bool = true

var _player_name_input: LineEdit = null
var _custom_url_check: CheckBox = null
var _tunnel_url_input: LineEdit = null
var _room_code_input: LineEdit = null
var _host_world_opt: OptionButton = null
var _import_vweb_btn: Button = null
var _import_dialog: FileDialog = null
var _status_label: Label = null
var _quick_p2p_btn: Button = null
var _host_p2p_btn: Button = null
var _join_p2p_btn: Button = null
var _cancel_p2p_btn: Button = null
var _test_tunnel_btn: Button = null

var _active_drawer: Control = null
var _active_world_name: String = "Midgard"
var _active_seed_text: String = "ODIN-742"
var _host_load_saved: bool = false
var _audio_unlocked: bool = false
var _is_muted: bool = false
var _is_transitioning: bool = false
var _transition_tween: Tween = null
var _settings_cache: Dictionary = {}


func _ready() -> void:
	WebPlatformBridge.release_pointer_lock()
	WebPlatformBridge.set_leave_guard(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_settings_cache = ProfileStore.load_settings()
	ProfileStore.apply_settings(_settings_cache, get_tree())
	_is_muted = bool((_settings_cache.get("audio", {}) as Dictionary).get("muted", false))
	_init_active_character()

	_build_backdrop()
	_build_ui_overlay()
	_apply_launch_query_params()
	var pending_notice: String = NetworkManager.consume_pending_menu_notice()
	if not pending_notice.is_empty() and _status_label != null:
		_status_is_default = false
		_status_label.modulate = Color(1.0, 0.45, 0.38)
		_status_label.text = pending_notice
	_refresh_continue_state()
	_wire_network_signals()
	EventBus.language_changed.connect(_on_language_changed)
	_show_drawer(null)
	_fade_from_black(0.55)


func _exit_tree() -> void:
	if EventBus.language_changed.is_connected(_on_language_changed):
		EventBus.language_changed.disconnect(_on_language_changed)
	if NetworkManager.connection_status_changed.is_connected(_on_net_status):
		NetworkManager.connection_status_changed.disconnect(_on_net_status)
	if NetworkManager.signaling_room_ready.is_connected(_on_signaling_room_ready):
		NetworkManager.signaling_room_ready.disconnect(_on_signaling_room_ready)
	if NetworkManager.signaling_failed.is_connected(_on_signaling_failed):
		NetworkManager.signaling_failed.disconnect(_on_signaling_failed)
	if NetworkManager.join_failed.is_connected(_on_join_failed):
		NetworkManager.join_failed.disconnect(_on_join_failed)
	if NetworkManager.tunnel_test_completed.is_connected(_on_tunnel_test_completed):
		NetworkManager.tunnel_test_completed.disconnect(_on_tunnel_test_completed)


func _input(event: InputEvent) -> void:
	if not _audio_unlocked and (event is InputEventMouseButton or event is InputEventKey):
		_audio_unlocked = true
		ProceduralAudio.unlock_audio()
	if event is InputEventMouseMotion and _backdrop != null:
		var vp_sz: Vector2 = get_viewport_rect().size
		if vp_sz.x > 0.0 and vp_sz.y > 0.0:
			_backdrop.set_mouse_offset(((event as InputEventMouseMotion).position / vp_sz - Vector2(0.5, 0.5)) * 2.0)
	elif event.is_action_pressed(&"ui_cancel") and _active_drawer != null and not _is_transitioning:
		_show_drawer(null)
		get_viewport().set_input_as_handled()


func _init_active_character() -> void:
	var chars: Array[Dictionary] = ProfileStore.list_characters()
	var def_c: Dictionary = ProfileStore.make_default_character("Bjorn")
	if chars.is_empty():
		ProfileStore.save_character(def_c)
		chars = ProfileStore.list_characters()
	var last: Dictionary = ProfileStore.load_last_session()
	var want_id: String = String(last.get("char_id", ""))
	var picked: Dictionary = def_c if chars.is_empty() else chars[0]
	for c: Dictionary in chars:
		if not want_id.is_empty() and String(c.get("id", "")) == want_id:
			picked = c
			break
	ProfileStore.active_character_id = String(picked.get("id", ""))
	ProfileStore.active_character = picked
	NetworkManager.local_player_name = String(picked.get("name", "Bjorn"))


func _build_backdrop() -> void:
	var vpc: SubViewportContainer = SubViewportContainer.new()
	vpc.name = "BackdropContainer"
	vpc.set_anchors_preset(Control.PRESET_FULL_RECT)
	vpc.stretch = true
	vpc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vpc)

	_backdrop_vp = SubViewport.new()
	_backdrop_vp.name = "BackdropViewport"
	_backdrop_vp.own_world_3d = true
	_backdrop_vp.handle_input_locally = false
	_backdrop_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_backdrop_vp.size = Vector2i(1280, 720)
	vpc.add_child(_backdrop_vp)

	_backdrop = MainMenuBackdrop.new()
	_backdrop.name = "MainMenuBackdrop"
	_backdrop_vp.add_child(_backdrop)
	_backdrop.call_deferred(&"apply_character_appearance", ProfileStore.active_character)


func _build_ui_overlay() -> void:
	var overlay: Control = Control.new()
	overlay.name = "MenuOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)

	# Soft atmospheric vignette for readability
	var tint: ColorRect = ColorRect.new()
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.color = Color(0.03, 0.05, 0.08, 0.24)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(tint)

	# Top-right Language, Mute & Version bar
	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_bar.offset_left = -360
	top_bar.offset_top = 14
	top_bar.offset_right = -16
	top_bar.offset_bottom = 44
	top_bar.alignment = BoxContainer.ALIGNMENT_END
	top_bar.add_theme_constant_override("separation", 8)
	overlay.add_child(top_bar)

	var ver_lbl: Label = Label.new()
	ver_lbl.text = "v17.5 WebGL2"
	ver_lbl.add_theme_font_size_override("font_size", 11)
	ver_lbl.modulate = Color(0.82, 0.78, 0.68, 0.85)
	top_bar.add_child(ver_lbl)

	_lang_btn = Button.new()
	_lang_btn.custom_minimum_size = Vector2(116, 28)
	_lang_btn.text = tr("MENU_LANGUAGE_FMT") % LocaleManager.get_locale_display_name(LocaleManager.current_locale)
	_lang_btn.pressed.connect(_on_cycle_language)
	top_bar.add_child(_lang_btn)

	_mute_btn = Button.new()
	_mute_btn.custom_minimum_size = Vector2(88, 28)
	_mute_btn.text = tr("MENU_AUDIO_OFF") if _is_muted else tr("MENU_AUDIO_ON")
	_mute_btn.pressed.connect(_on_toggle_mute)
	top_bar.add_child(_mute_btn)

	# Landing Overlay (Left-aligned compact stack + Bottom-right Quick Co-op P2P card)
	_landing_root = Control.new()
	_landing_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_landing_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(_landing_root)

	var left_panel: PanelContainer = PanelContainer.new()
	left_panel.position = Vector2(36, 48)
	left_panel.custom_minimum_size = Vector2(320, 0)
	left_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.10, 0.82), Color(0.73, 0.55, 0.31, 0.92), 8, 18, 2))
	_landing_root.add_child(left_panel)

	var lbox: VBoxContainer = VBoxContainer.new()
	lbox.add_theme_constant_override("separation", 9)
	left_panel.add_child(lbox)

	var title: Label = Label.new()
	title.text = "VALHEIM"
	title.add_theme_font_size_override("font_size", 32)
	title.modulate = Color(0.96, 0.81, 0.46)
	lbox.add_child(title)

	var subtitle: Label = Label.new()
	subtitle.text = "MENU_SUBTITLE"
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.modulate = Color(0.84, 0.82, 0.75)
	lbox.add_child(subtitle)

	lbox.add_child(HSeparator.new())

	_continue_btn = _make_nav_button(tr("MENU_CONTINUE"), Color(0.88, 0.96, 0.80))
	_continue_btn.pressed.connect(_on_continue_pressed)
	lbox.add_child(_continue_btn)

	_play_btn = _make_nav_button("MENU_PLAY_WORLDS", Color(0.95, 0.88, 0.72))
	_play_btn.pressed.connect(func() -> void: _show_drawer(_world_panel))
	lbox.add_child(_play_btn)

	_chars_btn = _make_nav_button("MENU_CHARACTERS", Color(0.90, 0.88, 0.82))
	_chars_btn.pressed.connect(func() -> void: _show_drawer(_char_panel))
	lbox.add_child(_chars_btn)

	_settings_btn = _make_nav_button("MENU_SETTINGS", Color(0.88, 0.88, 0.86))
	_settings_btn.pressed.connect(func() -> void: _show_drawer(_settings_panel))
	lbox.add_child(_settings_btn)

	if OS.is_debug_build() or GameConfig.gm_console_enabled:
		_gm_btn = _make_nav_button("MENU_GM_TEST_MAP", Color(0.98, 0.82, 0.46))
		_gm_btn.pressed.connect(func() -> void:
			ProceduralAudio.unlock_audio()
			if DisplayServer.get_name() != "headless" and OS.has_feature("web"):
				WebPlatformBridge.request_pointer_lock()
			get_tree().change_scene_to_file("res://scenes/debug/gm_test_map.tscn")
		)
		lbox.add_child(_gm_btn)

	_quit_btn = _make_nav_button("MENU_QUIT", Color(0.94, 0.72, 0.68))
	_quit_btn.visible = not OS.has_feature("web")
	_quit_btn.pressed.connect(func() -> void: get_tree().quit())
	lbox.add_child(_quit_btn)

	# Wire vertical keyboard/gamepad focus chain
	var nav_list: Array[Button] = [_continue_btn, _play_btn, _chars_btn, _settings_btn]
	if _gm_btn != null:
		nav_list.append(_gm_btn)
	if _quit_btn.visible:
		nav_list.append(_quit_btn)
	for i: int in range(nav_list.size()):
		var b: Button = nav_list[i]
		b.focus_neighbor_top = nav_list[(i - 1 + nav_list.size()) % nav_list.size()].get_path()
		b.focus_neighbor_bottom = nav_list[(i + 1) % nav_list.size()].get_path()

	# Quick Co-op WebRTC P2P Card (ALWAYS visible on Landing for direct URL/room joins)
	var coop_card: PanelContainer = PanelContainer.new()
	coop_card.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	coop_card.offset_left = -456
	coop_card.offset_top = -274
	coop_card.offset_right = -24
	coop_card.offset_bottom = -20
	coop_card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.11, 0.86), Color(0.73, 0.55, 0.31, 0.90), 8, 12, 2))
	_landing_root.add_child(coop_card)

	var cvb: VBoxContainer = VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 6)
	coop_card.add_child(cvb)

	var hdr_row: HBoxContainer = HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 6)
	cvb.add_child(hdr_row)
	var chdr: Label = Label.new()
	chdr.text = "MENU_COOP_HEADER"
	chdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chdr.add_theme_font_size_override("font_size", 12)
	chdr.modulate = Color(0.95, 0.82, 0.46)
	hdr_row.add_child(chdr)
	_custom_url_check = CheckBox.new()
	_custom_url_check.text = "Custom Server URL"
	_custom_url_check.add_theme_font_size_override("font_size", 10)
	_custom_url_check.button_pressed = false
	hdr_row.add_child(_custom_url_check)

	_player_name_input = LineEdit.new()
	_player_name_input.placeholder_text = "Your Name (empty = random Viking_XXXX)"
	_player_name_input.max_length = 20
	_player_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cvb.add_child(_player_name_input)

	var url_row: HBoxContainer = HBoxContainer.new()
	url_row.add_theme_constant_override("separation", 6)
	url_row.visible = false
	cvb.add_child(url_row)
	_custom_url_check.toggled.connect(func(on: bool) -> void:
		url_row.visible = on
	)
	_tunnel_url_input = LineEdit.new()
	_tunnel_url_input.placeholder_text = "MENU_TUNNEL_PLACEHOLDER"
	_tunnel_url_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	url_row.add_child(_tunnel_url_input)
	_test_tunnel_btn = Button.new()
	_test_tunnel_btn.text = "MENU_TEST"
	_test_tunnel_btn.custom_minimum_size = Vector2(54, 0)
	_test_tunnel_btn.pressed.connect(_on_test_tunnel)
	url_row.add_child(_test_tunnel_btn)

	var room_row: HBoxContainer = HBoxContainer.new()
	room_row.add_theme_constant_override("separation", 6)
	cvb.add_child(room_row)
	_room_code_input = LineEdit.new()
	_room_code_input.text = NetworkManager.DEFAULT_ROOM_CODE
	_room_code_input.placeholder_text = "MENU_ROOM_CODE"
	_room_code_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_row.add_child(_room_code_input)
	var rnd_btn: Button = Button.new()
	rnd_btn.text = "MENU_RANDOM_SHORT"
	rnd_btn.custom_minimum_size = Vector2(48, 0)
	rnd_btn.pressed.connect(func() -> void:
		var pref: PackedStringArray = PackedStringArray(["ODIN", "THOR", "FREYA", "VALK", "TYR"])
		_room_code_input.text = "%s-%03d" % [pref[randi() % pref.size()], randi_range(100, 999)]
	)
	room_row.add_child(rnd_btn)

	var world_row: HBoxContainer = HBoxContainer.new()
	world_row.add_theme_constant_override("separation", 6)
	cvb.add_child(world_row)
	_host_world_opt = OptionButton.new()
	_host_world_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_host_world_opt.add_theme_font_size_override("font_size", 11)
	world_row.add_child(_host_world_opt)
	_import_vweb_btn = Button.new()
	_import_vweb_btn.text = "MENU_IMPORT_VWEB"
	_import_vweb_btn.add_theme_font_size_override("font_size", 11)
	_import_vweb_btn.pressed.connect(_on_import_vweb_pressed)
	world_row.add_child(_import_vweb_btn)
	_refresh_host_world_options()

	var act_row: HBoxContainer = HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	cvb.add_child(act_row)
	_quick_p2p_btn = Button.new()
	_quick_p2p_btn.text = "MENU_QUICK_COOP"
	_quick_p2p_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quick_p2p_btn.pressed.connect(_on_quick_coop_webrtc)
	act_row.add_child(_quick_p2p_btn)
	_host_p2p_btn = Button.new()
	_host_p2p_btn.text = "MENU_HOST"
	_host_p2p_btn.pressed.connect(_on_host_quick)
	act_row.add_child(_host_p2p_btn)
	_join_p2p_btn = Button.new()
	_join_p2p_btn.text = "MENU_JOIN"
	_join_p2p_btn.pressed.connect(_on_join_quick)
	act_row.add_child(_join_p2p_btn)
	_cancel_p2p_btn = Button.new()
	_cancel_p2p_btn.text = "UI_CANCEL"
	_cancel_p2p_btn.visible = false
	_cancel_p2p_btn.pressed.connect(_on_cancel_p2p)
	act_row.add_child(_cancel_p2p_btn)

	_status_label = Label.new()
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.modulate = Color(0.76, 0.90, 0.78)
	_status_label.text = tr("MENU_STATUS_READY")
	_status_is_default = true
	cvb.add_child(_status_label)

	# Sub-panel Drawers (positioned cleanly inside 1280x720)
	_char_panel = CharacterSelectPanel.new()
	_char_panel.position = Vector2(36, 48)
	_char_panel.visible = false
	_char_panel.back_requested.connect(func() -> void: _show_drawer(null))
	_char_panel.character_preview_changed.connect(func(cd: Dictionary) -> void:
		if _backdrop != null:
			_backdrop.apply_character_appearance(cd)
	)
	_char_panel.character_selected.connect(func(cd: Dictionary) -> void:
		NetworkManager.local_player_name = String(cd.get("name", "Bjorn"))
		NetworkManager.local_char_id = String(cd.get("id", ""))
		if _player_name_input != null:
			_player_name_input.text = NetworkManager.local_player_name
		_refresh_continue_state()
		_status_is_default = false
		_status_label.text = tr("MENU_STATUS_ACTIVE_VIKING_FMT") % NetworkManager.local_player_name
	)
	overlay.add_child(_char_panel)

	_world_panel = WorldSelectPanel.new()
	_world_panel.position = Vector2(36, 48)
	_world_panel.visible = false
	_world_panel.back_requested.connect(func() -> void: _show_drawer(null))
	_world_panel.launch_solo_requested.connect(_on_launch_solo)
	_world_panel.host_p2p_requested.connect(_on_host_p2p_panel)
	_world_panel.join_p2p_requested.connect(_on_join_p2p_panel)
	_world_panel.host_ws_requested.connect(_on_host_ws_panel)
	_world_panel.join_ws_requested.connect(_on_join_ws_panel)
	_world_panel.world_imported.connect(func(wname: String) -> void:
		_refresh_continue_state()
		_refresh_host_world_options(wname)
	)
	overlay.add_child(_world_panel)

	_settings_panel = SettingsPanel.new()
	_settings_panel.position = Vector2(36, 48)
	_settings_panel.visible = false
	_settings_panel.back_requested.connect(func() -> void: _show_drawer(null))
	_settings_panel.settings_applied.connect(func(cfg: Dictionary) -> void:
		_settings_cache = cfg
		_is_muted = bool((cfg.get("audio", {}) as Dictionary).get("muted", false))
		_mute_btn.text = tr("MENU_AUDIO_OFF") if _is_muted else tr("MENU_AUDIO_ON")
		if _lang_btn != null:
			_lang_btn.text = tr("MENU_LANGUAGE_FMT") % LocaleManager.get_locale_display_name(LocaleManager.current_locale)
	)
	overlay.add_child(_settings_panel)

	_loading_screen = LoadingScreen.new()
	_loading_screen.load_failed.connect(func(reason: String) -> void:
		if NetworkManager.is_joining_host():
			NetworkManager.disconnect_session()
		_abort_transition_to_menu(reason, true)
	)
	_loading_screen.join_cancelled.connect(_on_loading_join_cancelled)
	overlay.add_child(_loading_screen)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.visible = false
	overlay.add_child(_fade_rect)


func _show_drawer(target: Control) -> void:
	_active_drawer = target
	_landing_root.visible = (target == null)
	for p: Control in [_char_panel, _world_panel, _settings_panel]:
		if p == null:
			continue
		var is_target: bool = (p == target)
		p.visible = is_target
		if is_target:
			p.modulate.a = 0.0
			var tw: Tween = create_tween()
			tw.tween_property(p, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			if p == _world_panel:
				_world_panel.sync_network_defaults(_tunnel_url_input.text, _room_code_input.text)
				_world_panel.refresh_worlds()
				_world_panel.focus_default()
			elif p == _char_panel:
				_char_panel.refresh_list()
				_char_panel.focus_default()
			elif p == _settings_panel:
				_settings_panel.focus_default()
	if _backdrop != null:
		_backdrop.set_focus_character(target == _char_panel)
	if target == null:
		_refresh_continue_state()
		_refresh_host_world_options()
		if _continue_btn != null and not _continue_btn.disabled:
			_continue_btn.grab_focus()
		elif _play_btn != null:
			_play_btn.grab_focus()


func _refresh_continue_state() -> void:
	if _continue_btn == null:
		return
	var saved: PackedStringArray = SaveManager.list_saved_worlds()
	var can_cont: bool = ProfileStore.has_valid_continue(saved)
	_continue_btn.disabled = not can_cont
	if can_cont:
		var last: Dictionary = ProfileStore.load_last_session()
		var wn: String = String(last.get("world_name", "Midgard"))
		var meta: Dictionary = ProfileStore.load_world_meta(wn)
		_continue_btn.text = tr("MENU_CONTINUE_FMT") % [wn.left(12), int(meta.get("day", 1))]
	else:
		_continue_btn.text = tr("MENU_CONTINUE_NONE")


func _on_cycle_language() -> void:
	var locs: PackedStringArray = LocaleManager.get_supported_locales()
	if locs.is_empty():
		return
	var idx: int = locs.find(LocaleManager.current_locale)
	var next_loc: String = locs[(idx + 1) % locs.size()]
	if not _settings_cache.has("general") or not (_settings_cache["general"] is Dictionary):
		_settings_cache["general"] = {}
	(_settings_cache["general"] as Dictionary)["language"] = next_loc
	ProfileStore.save_settings(_settings_cache)
	LocaleManager.apply_locale(next_loc, true)


func _on_language_changed(_locale: String) -> void:
	if _lang_btn != null:
		_lang_btn.text = tr("MENU_LANGUAGE_FMT") % LocaleManager.get_locale_display_name(LocaleManager.current_locale)
	if _mute_btn != null:
		_mute_btn.text = tr("MENU_AUDIO_OFF") if _is_muted else tr("MENU_AUDIO_ON")
	_refresh_continue_state()
	_refresh_host_world_options()
	if _status_is_default and _status_label != null:
		_status_label.text = tr("MENU_STATUS_READY")


func _resolve_player_name() -> String:
	var raw: String = _player_name_input.text.strip_edges().left(20) if _player_name_input != null else ""
	if raw.is_empty():
		raw = "Viking_%04d" % randi_range(1000, 9999)
		if _player_name_input != null:
			_player_name_input.text = raw
	NetworkManager.local_player_name = raw
	NetworkManager.local_char_id = ProfileStore.active_character_id
	if not ProfileStore.active_character.is_empty():
		ProfileStore.active_character["name"] = raw
	return raw


func _apply_launch_query_params() -> void:
	var url_ws: String = WebPlatformBridge.get_query_param("ws", WebPlatformBridge.get_query_param("signal", ""))
	var url_room: String = WebPlatformBridge.get_query_param("room", "")
	var url_name: String = WebPlatformBridge.get_query_param("name", "")
	if not url_name.is_empty():
		var clean_name: String = url_name.strip_edges().left(20)
		NetworkManager.local_player_name = clean_name
		if _player_name_input != null:
			_player_name_input.text = clean_name
	if not url_room.is_empty():
		_room_code_input.text = url_room.strip_edges().to_upper()
	if not url_ws.is_empty():
		_tunnel_url_input.text = url_ws
		_status_is_default = false
		_status_label.text = tr("MENU_STATUS_TUNNEL_LOADED")
	elif not NetworkManager.signaling_url.is_empty():
		_tunnel_url_input.text = NetworkManager.signaling_url
	else:
		_tunnel_url_input.text = NetworkManager.DEFAULT_SIGNALING_URL


func _wire_network_signals() -> void:
	NetworkManager.connection_status_changed.connect(_on_net_status)
	NetworkManager.signaling_room_ready.connect(_on_signaling_room_ready)
	NetworkManager.signaling_failed.connect(_on_signaling_failed)
	NetworkManager.join_failed.connect(_on_join_failed)
	NetworkManager.tunnel_test_completed.connect(_on_tunnel_test_completed)


func _on_toggle_mute() -> void:
	_is_muted = not _is_muted
	var aud: Dictionary = _settings_cache.get("audio", {})
	aud["muted"] = _is_muted
	_settings_cache["audio"] = aud
	ProfileStore.save_settings(_settings_cache)
	ProfileStore.apply_settings(_settings_cache, get_tree())
	_mute_btn.text = tr("MENU_AUDIO_OFF") if _is_muted else tr("MENU_AUDIO_ON")


func _on_continue_pressed() -> void:
	var last: Dictionary = ProfileStore.load_last_session()
	var wn: String = String(last.get("world_name", ""))
	if wn.is_empty():
		return
	var meta: Dictionary = ProfileStore.load_world_meta(wn)
	_on_launch_solo(wn, String(meta.get("seed_text", "ODIN-742")), true, meta.get("modifiers", ProfileStore.default_world_modifiers()))


func _on_launch_solo(wname: String, seed_txt: String, is_load: bool, modifiers: Dictionary) -> void:
	ProceduralAudio.unlock_audio()
	if DisplayServer.get_name() != "headless" and OS.has_feature("web"):
		WebPlatformBridge.request_pointer_lock()
	ProfileStore.active_world_modifiers = modifiers.duplicate(true)
	_resolve_player_name()
	var w_seed: int = 0
	if is_load and SaveManager.load_world(wname):
		w_seed = SaveManager.active_world_seed
	else:
		w_seed = SaveManager.start_new_world(wname, seed_txt)
		WorldClock.reset_clock(w_seed)
		ProfileStore.save_world_meta(SaveManager.active_world_name, seed_txt, modifiers, WorldClock.day_number, 0)
	ProfileStore.save_last_session(ProfileStore.active_character_id, SaveManager.active_world_name)
	NetworkManager.start_single_player()
	EventBus.game_started.emit(w_seed, SaveManager.active_world_name)
	_begin_world_transition("res://scenes/main_game.tscn")


func _on_test_tunnel() -> void:
	ProceduralAudio.unlock_audio()
	_test_tunnel_btn.disabled = true
	_status_is_default = false
	_status_label.modulate = Color(0.98, 0.84, 0.45)
	_status_label.text = tr("MENU_STATUS_TESTING_TUNNEL")
	NetworkManager.test_signaling_tunnel(_tunnel_url_input.text)


func _on_tunnel_test_completed(ok: bool, message: String) -> void:
	if _test_tunnel_btn != null:
		_test_tunnel_btn.disabled = false
	if _status_label != null:
		_status_is_default = false
		_status_label.modulate = Color(0.60, 0.96, 0.68) if ok else Color(1.0, 0.45, 0.38)
		_status_label.text = message


func _set_connecting_state(connecting: bool, status_text: String) -> void:
	for b: Button in [_quick_p2p_btn, _host_p2p_btn, _join_p2p_btn]:
		if b != null:
			b.disabled = connecting
	if _cancel_p2p_btn != null:
		_cancel_p2p_btn.visible = connecting
	if not status_text.is_empty() and _status_label != null:
		_status_is_default = false
		_status_label.modulate = Color(0.98, 0.84, 0.45) if connecting else Color(0.76, 0.90, 0.78)
		_status_label.text = status_text


func _on_cancel_p2p() -> void:
	WebPlatformBridge.release_pointer_lock()
	NetworkManager.disconnect_session()
	_set_connecting_state(false, tr("MENU_STATUS_CANCELLED"))


func _on_quick_coop_webrtc() -> void:
	ProceduralAudio.unlock_audio()
	_resolve_player_name()
	if NetworkManager.quick_play_webrtc_room(_tunnel_url_input.text, _room_code_input.text) == OK:
		_set_connecting_state(true, tr("MENU_STATUS_CONNECTING_FMT") % NetworkManager.signaling_url)


func _refresh_host_world_options(prefer_world: String = "") -> void:
	if _host_world_opt == null:
		return
	var target: String = prefer_world
	if target.is_empty():
		var sel: int = _host_world_opt.selected
		if sel > 0:
			var meta: Variant = _host_world_opt.get_item_metadata(sel)
			if meta is Dictionary:
				target = String((meta as Dictionary).get("name", ""))
	if target.is_empty():
		target = String(ProfileStore.load_last_session().get("world_name", ""))
	var cards: Array[Dictionary] = ProfileStore.list_world_cards(SaveManager.list_saved_worlds())
	_host_world_opt.clear()
	_host_world_opt.add_item(tr("MENU_HOST_WORLD_NEW"))
	_host_world_opt.set_item_metadata(0, {"name": "", "is_load": false})
	var pick_idx: int = 0
	for i: int in range(cards.size()):
		var c: Dictionary = cards[i]
		var wn: String = String(c.get("name", "Midgard"))
		_host_world_opt.add_item("%s (Day %d)" % [wn, int(c.get("day", 1))])
		var idx: int = i + 1
		_host_world_opt.set_item_metadata(idx, {
			"name": wn,
			"seed_text": String(c.get("seed_text", "ODIN-742")),
			"modifiers": c.get("modifiers", ProfileStore.default_world_modifiers()),
			"is_load": true,
		})
		if wn == target:
			pick_idx = idx
	if pick_idx == 0 and not cards.is_empty():
		pick_idx = 1
	_host_world_opt.select(pick_idx)


func _on_import_vweb_pressed() -> void:
	if OS.has_feature("web"):
		WebPlatformBridge.pick_vweb_file(func(_fname: String, bytes: PackedByteArray) -> void:
			_finish_landing_import(SaveManager.import_vweb_bytes(bytes))
		)
		return
	if _import_dialog == null:
		_import_dialog = FileDialog.new()
		_import_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_import_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_import_dialog.filters = PackedStringArray(["*.vweb ; Valheim Web Save", "*.json ; JSON Save"])
		_import_dialog.size = Vector2i(760, 480)
		_import_dialog.file_selected.connect(func(path: String) -> void:
			_finish_landing_import(SaveManager.import_vweb_file(path))
		)
		add_child(_import_dialog)
	_import_dialog.title = tr("SAVE_PICK_VWEB_TITLE")
	_import_dialog.current_dir = SaveManager.get_save_directory_display()
	_import_dialog.popup_centered()


func _finish_landing_import(ok: bool) -> void:
	_status_is_default = false
	if not ok:
		if _status_label != null:
			_status_label.modulate = Color(1.0, 0.45, 0.38)
			_status_label.text = tr("SAVE_IMPORT_FAILED")
		return
	var wname: String = SaveManager.active_world_name
	var day: int = WorldClock.day_count if WorldClock.day_count > 0 else 1
	var hung: int = (SaveManager.world_deltas.get("hung_trophies", []) as Array).size()
	ProfileStore.save_world_meta(wname, str(SaveManager.active_world_seed), ProfileStore.default_world_modifiers(), day, hung)
	ProfileStore.save_last_session(ProfileStore.active_character_id, wname)
	_active_world_name = wname
	_refresh_continue_state()
	_refresh_host_world_options(wname)
	if _world_panel != null:
		_world_panel.refresh_worlds()
		_world_panel.select_world_by_name(wname)
	if _status_label != null:
		_status_label.modulate = Color(0.76, 0.90, 0.78)
		_status_label.text = tr("SAVE_IMPORT_OK_FMT") % wname


func _on_host_quick() -> void:
	if _host_world_opt != null and _host_world_opt.selected > 0:
		var meta: Variant = _host_world_opt.get_item_metadata(_host_world_opt.selected)
		if meta is Dictionary and bool((meta as Dictionary).get("is_load", false)):
			var md: Dictionary = meta as Dictionary
			_on_host_p2p_panel(
				String(md.get("name", _active_world_name)),
				String(md.get("seed_text", _active_seed_text)),
				_tunnel_url_input.text,
				_room_code_input.text,
				md.get("modifiers", ProfileStore.default_world_modifiers()),
				true
			)
			return
	_on_host_p2p_panel(_active_world_name, _active_seed_text, _tunnel_url_input.text, _room_code_input.text, ProfileStore.default_world_modifiers(), false)


func _on_join_quick() -> void:
	_on_join_p2p_panel(_tunnel_url_input.text, _room_code_input.text)


func _on_host_p2p_panel(wname: String, seed_txt: String, tunnel_url: String, room_code: String, modifiers: Dictionary, is_load: bool = false) -> void:
	ProceduralAudio.unlock_audio()
	if is_load and not SaveManager.has_saved_world(wname):
		_status_is_default = false
		if _status_label != null:
			_status_label.modulate = Color(1.0, 0.45, 0.38)
			_status_label.text = tr("SAVE_IMPORT_FAILED")
		return
	if DisplayServer.get_name() != "headless" and OS.has_feature("web"):
		WebPlatformBridge.request_pointer_lock()
	_active_world_name = wname
	_active_seed_text = seed_txt
	_host_load_saved = is_load
	_tunnel_url_input.text = tunnel_url
	_room_code_input.text = room_code
	ProfileStore.active_world_modifiers = modifiers.duplicate(true)
	_resolve_player_name()
	if NetworkManager.host_webrtc_room(tunnel_url, room_code) == OK:
		_set_connecting_state(true, tr("MENU_STATUS_HOSTING_FMT") % room_code)


func _on_join_p2p_panel(tunnel_url: String, room_code: String) -> void:
	ProceduralAudio.unlock_audio()
	if DisplayServer.get_name() != "headless" and OS.has_feature("web"):
		WebPlatformBridge.request_pointer_lock()
	_tunnel_url_input.text = tunnel_url
	_room_code_input.text = room_code
	_resolve_player_name()
	if NetworkManager.join_webrtc_room(tunnel_url, room_code) == OK:
		_set_connecting_state(true, tr("MENU_STATUS_JOINING_FMT") % room_code)


func _on_signaling_room_ready(is_host: bool, _r_code: String, _r_id: String) -> void:
	if is_host:
		if _host_load_saved and SaveManager.load_world(_active_world_name):
			ProfileStore.save_last_session(ProfileStore.active_character_id, SaveManager.active_world_name)
		else:
			var w_seed: int = SaveManager.start_new_world(_active_world_name, _active_seed_text)
			WorldClock.reset_clock(w_seed)
			ProfileStore.save_world_meta(SaveManager.active_world_name, _active_seed_text, ProfileStore.active_world_modifiers, 1, 0)
			ProfileStore.save_last_session(ProfileStore.active_character_id, SaveManager.active_world_name)
		_host_load_saved = false
	_begin_world_transition("res://scenes/main_game.tscn", not is_host)


func _on_signaling_failed(reason: String) -> void:
	_abort_transition_to_menu(reason, true)


func _on_join_failed(reason: String) -> void:
	NetworkManager.consume_pending_menu_notice()
	_abort_transition_to_menu(reason, true)


func _on_loading_join_cancelled() -> void:
	NetworkManager.disconnect_session()
	_abort_transition_to_menu(tr("MENU_STATUS_CANCELLED"), false)


func _abort_transition_to_menu(reason: String, is_error: bool = true) -> void:
	if _transition_tween != null and _transition_tween.is_valid():
		_transition_tween.kill()
	_transition_tween = null
	_is_transitioning = false
	if _loading_screen != null:
		_loading_screen.cancel_loading()
	if _fade_rect != null:
		_fade_rect.visible = false
	if _backdrop != null:
		_backdrop.cancel_push_in()
	WebPlatformBridge.release_pointer_lock()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_connecting_state(false, "")
	if _status_label != null and not reason.is_empty():
		_status_is_default = false
		_status_label.modulate = Color(1.0, 0.45, 0.38) if is_error else Color(0.76, 0.90, 0.78)
		_status_label.text = reason


func _on_host_ws_panel(wname: String, seed_txt: String, room_code: String, modifiers: Dictionary, is_load: bool = false) -> void:
	ProceduralAudio.unlock_audio()
	if is_load and not SaveManager.has_saved_world(wname):
		_status_is_default = false
		if _status_label != null:
			_status_label.modulate = Color(1.0, 0.45, 0.38)
			_status_label.text = tr("SAVE_IMPORT_FAILED")
		return
	if DisplayServer.get_name() != "headless" and OS.has_feature("web"):
		WebPlatformBridge.request_pointer_lock()
	ProfileStore.active_world_modifiers = modifiers.duplicate(true)
	_resolve_player_name()
	var w_seed: int = 0
	if is_load and SaveManager.load_world(wname):
		w_seed = SaveManager.active_world_seed
		ProfileStore.save_last_session(ProfileStore.active_character_id, SaveManager.active_world_name)
	else:
		w_seed = SaveManager.start_new_world(wname, seed_txt)
		WorldClock.reset_clock(w_seed)
		ProfileStore.save_world_meta(SaveManager.active_world_name, seed_txt, modifiers, 1, 0)
		ProfileStore.save_last_session(ProfileStore.active_character_id, SaveManager.active_world_name)
	if NetworkManager.host_websocket_server(NetworkManager.DEFAULT_WS_PORT, room_code) == OK:
		EventBus.game_started.emit(w_seed, SaveManager.active_world_name)
		_begin_world_transition("res://scenes/main_game.tscn")


func _on_join_ws_panel(ws_url: String) -> void:
	ProceduralAudio.unlock_audio()
	if DisplayServer.get_name() != "headless" and OS.has_feature("web"):
		WebPlatformBridge.request_pointer_lock()
	_resolve_player_name()
	if NetworkManager.join_websocket_server(ws_url) == OK:
		_set_connecting_state(true, tr("MENU_STATUS_CONNECTING_FMT") % ws_url)
		_begin_world_transition("res://scenes/main_game.tscn", true)


func _on_net_status(status_text: String, _connected: bool) -> void:
	if _status_label != null:
		_status_label.text = status_text


func _begin_world_transition(scene_path: String, require_network_sync: bool = false) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	if _backdrop != null:
		_backdrop.begin_push_in()
	_fade_rect.visible = true
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_transition_tween = create_tween()
	_transition_tween.tween_property(_fade_rect, "color:a", 1.0, 0.50).set_trans(Tween.TRANS_SINE)
	_transition_tween.finished.connect(func() -> void:
		_transition_tween = null
		if not _is_transitioning:
			return
		_loading_screen.begin_async_load(scene_path, require_network_sync)
	)


func _fade_from_black(duration: float) -> void:
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_fade_rect.visible = true
	var tw: Tween = create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.0, duration)
	tw.finished.connect(func() -> void:
		_fade_rect.visible = false
	)


func _make_nav_button(label_txt: String, col: Color) -> Button:
	var b: Button = Button.new()
	b.text = label_txt
	b.custom_minimum_size = Vector2(0, 38)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 14)
	b.modulate = col
	return b


func _make_panel_style(bg_col: Color, border_col: Color, radius: int, pad: int, border_w: int) -> StyleBoxFlat:
	return UiStyle.panel(bg_col, border_col, radius, pad, border_w)
