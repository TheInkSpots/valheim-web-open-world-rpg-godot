class_name GameHUD
extends CanvasLayer
## Nordic Valheim Web HUD modeled after doc/img/HUD1.png.
## Non-overlapping layout at 1280x720:
## - Bottom-Left (x: 16..348): Circular HudVitalsOrb + player name + 3 compact pixel-icon food cards
## - Bottom-Center (x: 378..902): Dark-wood/bronze 8-slot hotbar dock flanked by Gear & Forsaken orbs
## - Top-Center: Live Nordic Compass Strip + Boss Encounter Bar + Toasts
## - Top-Right: Circular Live Biome Minimap, compact Biome/Day/Coords/Wind, Status Pills, Online Pill
## - Center-Screen: Dynamic 4-tick Reticle (tightens on bow draw), Bow Tension bar, [E] Prompt Pill.

var _player: PlayerController
var _world_streamer: WorldStreamer = null
var _remote_avatars_ref: Dictionary = {}

var _compass_bar: HudCompassBar
var _minimap: HudCircularMinimap
var _vitals_orb: HudVitalsOrb

var _last_hp: float = 25.0
var _last_max_hp: float = 25.0
var _last_stam: float = 100.0
var _last_max_stam: float = 100.0
var _last_eitr: float = 0.0
var _last_max_eitr: float = 0.0

var _food_containers: Array[PanelContainer] = []
var _food_icons: Array[TextureRect] = []
var _food_labels: Array[Label] = []
var _food_bars: Array[ProgressBar] = []
var _food_blink_flags: Array[bool] = [false, false, false]

var _hotbar_panels: Array[PanelContainer] = []
var _hotbar_icons: Array[TextureRect] = []
var _hotbar_labels: Array[Label] = []
var _hotbar_dur_bars: Array[ProgressBar] = []
var _dock_left_icon: TextureRect
var _dock_left_bar: ProgressBar
var _dock_right_lbl: Label
var _dock_right_bar: ProgressBar
var _player_name_label: Label
var _xp_bar: ProgressBar
var _gear_strip_label: Label
var _last_char_level: int = 1
var _last_char_xp: int = 0
var _last_char_xp_need: int = 100

var _prompt_panel: PanelContainer
var _prompt_label: Label
var _biome_label: Label
var _coords_label: Label
var _day_bar: ProgressBar
var _clock_label: Label
var _wind_label: Label
var _status_pills_box: HFlowContainer
var _online_label: Label

var _boss_box: PanelContainer
var _boss_name_label: Label
var _boss_bar: ProgressBar
var _boss_hp_label: Label

var _build_panel: PanelContainer
var _build_banner: Label
var _sailing_panel: PanelContainer
var _sailing_banner: Label
var _mount_panel: PanelContainer
var _mount_label: Label
var _mount_bar: ProgressBar
var _bow_bar: ProgressBar
var _reticle_ticks: Array[ColorRect] = []
var _notif_box: VBoxContainer
var _notif_queue: Array[Dictionary] = []
var _active_notifs: Array[Control] = []
var _icon_match_entries: Array[Dictionary] = []
var _icon_match_locale: String = ""
const MAX_VISIBLE_NOTIFS: int = 4
var _frost_overlay: ColorRect
var _target_frost_alpha: float = 0.0
var _sleep_fade_layer: CanvasLayer
var _sleep_fade_rect: ColorRect
var _sleep_fade_label: Label
var _sleep_status_label: Label
var _sleep_blackout_active: bool = false
var _last_sleep_blackout_day: int = -1

var _slot_inactive_style: StyleBoxFlat
var _slot_active_style: StyleBoxFlat
var _hud_refresh_timer: float = 0.0
var _gear_refresh_timer: float = 0.0


func _ready() -> void:
	layer = 5
	_slot_inactive_style = _make_nordic_panel_style(Color(0.11, 0.08, 0.06, 0.88), Color(0.52, 0.40, 0.24, 0.78), 4, 3, 1)
	_slot_active_style = _make_nordic_panel_style(Color(0.17, 0.12, 0.08, 0.96), Color(0.98, 0.80, 0.34, 0.98), 4, 3, 2)
	_build_hud_tree()
	_connect_signals()


func _exit_tree() -> void:
	if EventBus.world_saved.is_connected(_on_world_saved):
		EventBus.world_saved.disconnect(_on_world_saved)
	if EventBus.browser_shortcut_blocked.is_connected(_on_browser_shortcut_blocked):
		EventBus.browser_shortcut_blocked.disconnect(_on_browser_shortcut_blocked)
	if EventBus.language_changed.is_connected(_on_language_changed):
		EventBus.language_changed.disconnect(_on_language_changed)
	if EventBus.player_level_changed.is_connected(_on_player_level_changed):
		EventBus.player_level_changed.disconnect(_on_player_level_changed)
	if EventBus.item_notification_posted.is_connected(_on_item_notification_posted):
		EventBus.item_notification_posted.disconnect(_on_item_notification_posted)
	if NetworkManager.sleep_votes_updated.is_connected(_on_sleep_votes_updated):
		NetworkManager.sleep_votes_updated.disconnect(_on_sleep_votes_updated)
	if NetworkManager.sleep_transition_started.is_connected(_on_sleep_transition_started):
		NetworkManager.sleep_transition_started.disconnect(_on_sleep_transition_started)


func bind_player(player: PlayerController) -> void:
	_player = player
	_player.inventory_component.inventory_changed.connect(_refresh_hotbar)
	_player.inventory_component.active_hotbar_changed.connect(_on_active_hotbar_changed)
	_player.combat_component.bow_charge_changed.connect(_on_bow_charge_changed)
	if _player_name_label != null:
		_player_name_label.text = tr("HUD_LEVEL_FMT") % [_last_char_level, NetworkManager.local_player_name]
	_refresh_hotbar()
	_refresh_gear_strip()


func bind_world(streamer: WorldStreamer, remote_avatars: Dictionary) -> void:
	_world_streamer = streamer
	_remote_avatars_ref = remote_avatars


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return

	_hud_refresh_timer += delta
	if _hud_refresh_timer >= 0.12:
		_hud_refresh_timer = 0.0
		var remotes: Array[Vector3] = []
		for av_var: Variant in _remote_avatars_ref.values():
			if av_var is Node3D and is_instance_valid(av_var):
				remotes.append((av_var as Node3D).global_position)
		var altars: Dictionary = SaveManager.world_deltas.get("discovered_boss_altars", {})
		if _compass_bar != null:
			_compass_bar.update_state(_player.global_position, _player.yaw, WorldClock.wind_direction, altars, remotes)
		if _minimap != null:
			_minimap.update_map(_world_streamer, _player.global_position, _player.yaw, WorldClock.wind_direction, remotes)
		if _coords_label != null:
			_coords_label.text = "(%d, %d)" % [int(_player.global_position.x), int(_player.global_position.z)]

		var ret_col: Color = Color(1.0, 1.0, 1.0, 0.85)
		if _player.combat_component.is_bow_charging() and _player.combat_component.get_bow_charge() >= 0.95:
			ret_col = Color(1.0, 0.86, 0.34, 0.98)
		elif _player.combat_component.is_blocking:
			ret_col = Color(0.45, 0.88, 1.0, 0.95)
		elif _player.build_system != null and bool(_player.build_system.get(&"is_active")):
			ret_col = Color(0.98, 0.82, 0.36, 0.95)
		for tick: ColorRect in _reticle_ticks:
			tick.color = ret_col

	_gear_refresh_timer += delta
	if _gear_refresh_timer >= 0.25:
		_gear_refresh_timer = 0.0
		_refresh_gear_strip()
	var pulse: float = 0.72 + 0.28 * sin(float(Time.get_ticks_msec()) * 0.008)
	for i: int in range(3):
		if i < _food_containers.size() and _food_blink_flags[i]:
			_food_containers[i].modulate = Color(1.0, 0.80, 0.50, pulse)
	if _frost_overlay != null:
		_frost_overlay.color.a = lerpf(_frost_overlay.color.a, _target_frost_alpha, clampf(delta * 3.0, 0.0, 1.0))


func _connect_signals() -> void:
	EventBus.player_vitals_changed.connect(_on_vitals_changed)
	EventBus.player_foods_changed.connect(_on_foods_changed)
	EventBus.player_status_effects_changed.connect(_on_status_effects_changed)
	EventBus.interaction_prompt_changed.connect(_on_prompt_changed)
	EventBus.notification_posted.connect(_on_notification_posted)
	EventBus.item_notification_posted.connect(_on_item_notification_posted)
	EventBus.biome_changed.connect(_on_biome_changed)
	EventBus.boss_encounter_updated.connect(_on_boss_updated)
	EventBus.build_mode_changed.connect(_on_build_mode_changed)
	EventBus.sailing_state_changed.connect(_on_sailing_changed)
	EventBus.mount_state_changed.connect(_on_mount_state_changed)
	EventBus.forsaken_power_updated.connect(_on_forsaken_updated)
	EventBus.player_chill_changed.connect(_on_chill_changed)
	EventBus.world_saved.connect(_on_world_saved)
	EventBus.browser_shortcut_blocked.connect(_on_browser_shortcut_blocked)
	EventBus.language_changed.connect(_on_language_changed)
	EventBus.player_level_changed.connect(_on_player_level_changed)
	WorldClock.time_updated.connect(_on_time_updated)
	WorldClock.wind_changed.connect(_on_wind_changed)
	NetworkManager.peer_list_changed.connect(_on_peers_changed)
	NetworkManager.connection_status_changed.connect(_on_net_status_changed)
	NetworkManager.sleep_votes_updated.connect(_on_sleep_votes_updated)
	NetworkManager.sleep_transition_started.connect(_on_sleep_transition_started)
	_refresh_online_label()


func _build_hud_tree() -> void:
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_frost_overlay = ColorRect.new()
	_frost_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frost_overlay.color = Color(0.55, 0.84, 1.0, 0.0)
	_frost_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_frost_overlay)

	_sleep_status_label = Label.new()
	_sleep_status_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_sleep_status_label.offset_left = -280
	_sleep_status_label.offset_top = -132
	_sleep_status_label.offset_right = 280
	_sleep_status_label.offset_bottom = -104
	_sleep_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sleep_status_label.add_theme_font_size_override("font_size", 14)
	_sleep_status_label.modulate = Color(0.98, 0.90, 0.56)
	_sleep_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sleep_status_label.visible = false
	_apply_text_shadow(_sleep_status_label)
	root.add_child(_sleep_status_label)

	_sleep_fade_layer = CanvasLayer.new()
	_sleep_fade_layer.name = "SleepFadeLayer"
	_sleep_fade_layer.layer = 25
	add_child(_sleep_fade_layer)

	_sleep_fade_rect = ColorRect.new()
	_sleep_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sleep_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_sleep_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sleep_fade_rect.visible = false
	_sleep_fade_layer.add_child(_sleep_fade_rect)

	_sleep_fade_label = Label.new()
	_sleep_fade_label.set_anchors_preset(Control.PRESET_CENTER)
	_sleep_fade_label.offset_left = -220
	_sleep_fade_label.offset_top = -22
	_sleep_fade_label.offset_right = 220
	_sleep_fade_label.offset_bottom = 22
	_sleep_fade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sleep_fade_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sleep_fade_label.add_theme_font_size_override("font_size", 22)
	_sleep_fade_label.modulate = Color(0.98, 0.88, 0.52)
	_sleep_fade_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sleep_fade_rect.add_child(_sleep_fade_label)

	# --- TOP-CENTER: Nordic Compass Strip ---
	_compass_bar = HudCompassBar.new()
	_compass_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_compass_bar.offset_left = -140
	_compass_bar.offset_top = 14
	_compass_bar.offset_right = 140
	_compass_bar.offset_bottom = 48
	root.add_child(_compass_bar)

	# --- TOP-RIGHT: Circular Biome Minimap, Biome/Day/Wind, Status Pills & Online Pill ---
	var top_right: PanelContainer = PanelContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -244
	top_right.offset_top = 14
	top_right.offset_right = -16
	top_right.offset_bottom = 308
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right.add_theme_stylebox_override("panel", _make_nordic_panel_style(Color(0.09, 0.07, 0.05, 0.78), Color(0.68, 0.52, 0.28, 0.80), 8, 8, 1))
	root.add_child(top_right)

	var tr_vbox: VBoxContainer = VBoxContainer.new()
	tr_vbox.add_theme_constant_override("separation", 3)
	tr_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right.add_child(tr_vbox)

	var map_center: CenterContainer = CenterContainer.new()
	map_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_vbox.add_child(map_center)
	_minimap = HudCircularMinimap.new()
	map_center.add_child(_minimap)

	var biome_row: HBoxContainer = HBoxContainer.new()
	biome_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_vbox.add_child(biome_row)

	_biome_label = Label.new()
	_biome_label.text = LocaleManager.tr_key_or("BIOME_MEADOWS", "MEADOWS").to_upper()
	_biome_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_biome_label.add_theme_font_size_override("font_size", 13)
	_biome_label.modulate = Color(0.98, 0.84, 0.50)
	_apply_text_shadow(_biome_label)
	biome_row.add_child(_biome_label)

	_coords_label = Label.new()
	_coords_label.text = "(0, 0)"
	_coords_label.add_theme_font_size_override("font_size", 10)
	_coords_label.modulate = Color(0.78, 0.74, 0.66)
	biome_row.add_child(_coords_label)

	_day_bar = _make_vital_bar(Color(0.94, 0.74, 0.26), 180.0, 4.0)
	_day_bar.max_value = 1.0
	_day_bar.value = 0.25
	tr_vbox.add_child(_day_bar)

	_clock_label = Label.new()
	_clock_label.text = "Day 1 | 06:00 | Clear"
	_clock_label.add_theme_font_size_override("font_size", 10)
	tr_vbox.add_child(_clock_label)

	_wind_label = Label.new()
	_wind_label.text = "Wind: NE (55%)"
	_wind_label.add_theme_font_size_override("font_size", 10)
	_wind_label.modulate = Color(0.58, 0.86, 0.98)
	tr_vbox.add_child(_wind_label)

	_status_pills_box = HFlowContainer.new()
	_status_pills_box.add_theme_constant_override("h_separation", 4)
	_status_pills_box.add_theme_constant_override("v_separation", 2)
	_status_pills_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_vbox.add_child(_status_pills_box)

	_online_label = Label.new()
	_online_label.text = "Online: 1/10 (Solo)"
	_online_label.add_theme_font_size_override("font_size", 10)
	_online_label.modulate = Color(0.58, 0.94, 0.70)
	tr_vbox.add_child(_online_label)

	var map_hint: Label = Label.new()
	map_hint.text = "HUD_MAP_HINT"
	map_hint.add_theme_font_size_override("font_size", 9)
	map_hint.modulate = Color(0.76, 0.72, 0.64)
	tr_vbox.add_child(map_hint)

	# --- BOTTOM-LEFT: Circular Vitals Orb + Player Name + 3 Compact Food Cards (HUD1.png) ---
	var bl_panel: PanelContainer = PanelContainer.new()
	bl_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl_panel.offset_left = 16
	bl_panel.offset_top = -148
	bl_panel.offset_right = 356
	bl_panel.offset_bottom = -14
	bl_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bl_panel.add_theme_stylebox_override("panel", _make_nordic_panel_style(Color(0.08, 0.06, 0.04, 0.78), Color(0.64, 0.48, 0.26, 0.80), 8, 6, 1))
	root.add_child(bl_panel)

	var bl_vbox: VBoxContainer = VBoxContainer.new()
	bl_vbox.add_theme_constant_override("separation", 3)
	bl_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bl_panel.add_child(bl_vbox)

	var bl_row: HBoxContainer = HBoxContainer.new()
	bl_row.add_theme_constant_override("separation", 6)
	bl_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bl_vbox.add_child(bl_row)

	_vitals_orb = HudVitalsOrb.new()
	bl_row.add_child(_vitals_orb)

	var food_vb: VBoxContainer = VBoxContainer.new()
	food_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	food_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	food_vb.add_theme_constant_override("separation", 4)
	food_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bl_row.add_child(food_vb)

	_player_name_label = Label.new()
	_player_name_label.text = tr("HUD_LEVEL_FMT") % [_last_char_level, NetworkManager.local_player_name]
	_player_name_label.add_theme_font_size_override("font_size", 12)
	_player_name_label.modulate = Color(0.68, 0.96, 0.66)
	_apply_text_shadow(_player_name_label)
	food_vb.add_child(_player_name_label)

	_xp_bar = _make_vital_bar(Color(0.98, 0.84, 0.30), 180.0, 4.0)
	_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xp_bar.max_value = float(maxi(1, _last_char_xp_need))
	_xp_bar.value = float(_last_char_xp)
	food_vb.add_child(_xp_bar)

	var food_row: HBoxContainer = HBoxContainer.new()
	food_row.add_theme_constant_override("separation", 4)
	food_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	food_vb.add_child(food_row)
	for i: int in range(3):
		var fp: PanelContainer = PanelContainer.new()
		fp.custom_minimum_size = Vector2(68, 56)
		fp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fp.add_theme_stylebox_override("panel", _make_nordic_panel_style(Color(0.11, 0.08, 0.06, 0.90), Color(0.50, 0.39, 0.24, 0.78), 5, 3, 1))

		var fvb: VBoxContainer = VBoxContainer.new()
		fvb.add_theme_constant_override("separation", 1)
		fvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fp.add_child(fvb)

		var ic_wrap: CenterContainer = CenterContainer.new()
		ic_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fvb.add_child(ic_wrap)

		var f_icon: TextureRect = TextureRect.new()
		f_icon.custom_minimum_size = Vector2(22, 22)
		f_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		f_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		f_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		f_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic_wrap.add_child(f_icon)

		var fl: Label = Label.new()
		fl.text = "--"
		fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fl.add_theme_font_size_override("font_size", 9)
		fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fvb.add_child(fl)

		var fbar: ProgressBar = _make_vital_bar(Color(0.88, 0.68, 0.24), 56.0, 4.0)
		fbar.max_value = 1.0
		fbar.value = 0.0
		fvb.add_child(fbar)

		food_row.add_child(fp)
		_food_containers.append(fp)
		_food_icons.append(f_icon)
		_food_labels.append(fl)
		_food_bars.append(fbar)

	_gear_strip_label = Label.new()
	_gear_strip_label.text = "Armor: 0  |  Wt: 0/300  |  Comf: 1"
	_gear_strip_label.add_theme_font_size_override("font_size", 10)
	_gear_strip_label.modulate = Color(0.86, 0.80, 0.70)
	bl_vbox.add_child(_gear_strip_label)

	# --- BOTTOM-CENTER: Dark-Wood Hotbar Dock Flanked by Gear & Forsaken Orbs (HUD1.png) ---
	var dock: PanelContainer = PanelContainer.new()
	dock.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dock.offset_left = -262
	dock.offset_top = -76
	dock.offset_right = 262
	dock.offset_bottom = -14
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock.add_theme_stylebox_override("panel", _make_nordic_panel_style(Color(0.08, 0.06, 0.04, 0.84), Color(0.68, 0.50, 0.26, 0.88), 10, 6, 2))
	root.add_child(dock)

	var dock_hb: HBoxContainer = HBoxContainer.new()
	dock_hb.add_theme_constant_override("separation", 4)
	dock_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	dock_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock.add_child(dock_hb)

	# Left flank medallion: active gear / HP status
	var left_orb: PanelContainer = PanelContainer.new()
	left_orb.custom_minimum_size = Vector2(44, 48)
	left_orb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_orb.add_theme_stylebox_override("panel", _make_nordic_panel_style(Color(0.18, 0.06, 0.06, 0.94), Color(0.82, 0.34, 0.24, 0.92), 22, 4, 2))
	dock_hb.add_child(left_orb)

	var lo_vb: VBoxContainer = VBoxContainer.new()
	lo_vb.add_theme_constant_override("separation", 1)
	lo_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	lo_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_orb.add_child(lo_vb)

	var lo_cc: CenterContainer = CenterContainer.new()
	lo_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lo_vb.add_child(lo_cc)

	_dock_left_icon = TextureRect.new()
	_dock_left_icon.custom_minimum_size = Vector2(22, 22)
	_dock_left_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dock_left_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_dock_left_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_dock_left_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lo_cc.add_child(_dock_left_icon)

	_dock_left_bar = _make_vital_bar(Color(0.88, 0.20, 0.18), 32.0, 4.0)
	_dock_left_bar.max_value = 1.0
	_dock_left_bar.value = 1.0
	lo_vb.add_child(_dock_left_bar)

	# 8 hotbar slots
	for i: int in range(8):
		var panel: PanelContainer = PanelContainer.new()
		panel.custom_minimum_size = Vector2(48, 48)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_theme_stylebox_override("panel", _slot_inactive_style)

		var slot_vb: VBoxContainer = VBoxContainer.new()
		slot_vb.add_theme_constant_override("separation", 0)
		slot_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(slot_vb)

		var top_row: HBoxContainer = HBoxContainer.new()
		top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_vb.add_child(top_row)

		var key_lbl: Label = Label.new()
		key_lbl.text = "%d" % (i + 1)
		key_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		key_lbl.add_theme_font_size_override("font_size", 8)
		key_lbl.modulate = Color(0.96, 0.82, 0.44)
		key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_row.add_child(key_lbl)

		var amt_lbl: Label = Label.new()
		amt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		amt_lbl.add_theme_font_size_override("font_size", 8)
		amt_lbl.modulate = Color(0.96, 0.94, 0.88)
		amt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_apply_text_shadow(amt_lbl)
		top_row.add_child(amt_lbl)

		var ic_c: CenterContainer = CenterContainer.new()
		ic_c.size_flags_vertical = Control.SIZE_EXPAND_FILL
		ic_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_vb.add_child(ic_c)

		var s_icon: TextureRect = TextureRect.new()
		s_icon.custom_minimum_size = Vector2(26, 26)
		s_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		s_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		s_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		s_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic_c.add_child(s_icon)

		var dur_bar: ProgressBar = ProgressBar.new()
		dur_bar.custom_minimum_size = Vector2(0, 3)
		dur_bar.max_value = 1.0
		dur_bar.show_percentage = false
		dur_bar.visible = false
		dur_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_vb.add_child(dur_bar)

		dock_hb.add_child(panel)
		_hotbar_panels.append(panel)
		_hotbar_icons.append(s_icon)
		_hotbar_labels.append(amt_lbl)
		_hotbar_dur_bars.append(dur_bar)

	# Right flank medallion: Forsaken Power [F]
	var right_orb: PanelContainer = PanelContainer.new()
	right_orb.custom_minimum_size = Vector2(44, 48)
	right_orb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_orb.add_theme_stylebox_override("panel", _make_nordic_panel_style(Color(0.06, 0.12, 0.18, 0.94), Color(0.38, 0.72, 0.92, 0.92), 22, 4, 2))
	dock_hb.add_child(right_orb)

	var ro_vb: VBoxContainer = VBoxContainer.new()
	ro_vb.add_theme_constant_override("separation", 1)
	ro_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	ro_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_orb.add_child(ro_vb)

	_dock_right_lbl = Label.new()
	_dock_right_lbl.text = "[F]\n--"
	_dock_right_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dock_right_lbl.add_theme_font_size_override("font_size", 9)
	_dock_right_lbl.modulate = Color(0.76, 0.92, 1.0)
	_dock_right_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ro_vb.add_child(_dock_right_lbl)

	_dock_right_bar = _make_vital_bar(Color(0.36, 0.80, 0.98), 32.0, 4.0)
	_dock_right_bar.max_value = 1.0
	_dock_right_bar.value = 0.0
	ro_vb.add_child(_dock_right_bar)

	# --- CENTER-SCREEN: 4-tick Crosshair Reticle, Bow Tension, Prompt Pill ---
	_add_reticle_tick(root, -11, -1, 7, 2)
	_add_reticle_tick(root, 4, -1, 7, 2)
	_add_reticle_tick(root, -1, -11, 2, 7)
	_add_reticle_tick(root, -1, 4, 2, 7)

	_bow_bar = _make_vital_bar(Color(0.98, 0.86, 0.34), 96.0, 7.0)
	_bow_bar.set_anchors_preset(Control.PRESET_CENTER)
	_bow_bar.offset_left = -48
	_bow_bar.offset_top = 20
	_bow_bar.offset_right = 48
	_bow_bar.offset_bottom = 27
	_bow_bar.visible = false
	root.add_child(_bow_bar)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER)
	_prompt_panel.offset_left = -210
	_prompt_panel.offset_top = 36
	_prompt_panel.offset_right = 210
	_prompt_panel.offset_bottom = 68
	_prompt_panel.visible = false
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.add_theme_stylebox_override("panel", _make_nordic_panel_style(Color(0.08, 0.06, 0.04, 0.86), Color(0.85, 0.68, 0.32, 0.88), 5, 6, 1))
	root.add_child(_prompt_panel)

	_prompt_label = Label.new()
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 13)
	_prompt_label.modulate = Color(1.0, 0.95, 0.80)
	_prompt_panel.add_child(_prompt_label)

	# --- BOSS ENCOUNTER BAR (below Compass) ---
	_boss_box = PanelContainer.new()
	_boss_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_box.offset_left = -220
	_boss_box.offset_top = 56
	_boss_box.offset_right = 220
	_boss_box.offset_bottom = 112
	_boss_box.visible = false
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.add_theme_stylebox_override("panel", _make_nordic_panel_style(Color(0.09, 0.04, 0.04, 0.88), Color(0.92, 0.32, 0.24, 0.92), 6, 6, 2))
	root.add_child(_boss_box)

	var boss_vb: VBoxContainer = VBoxContainer.new()
	boss_vb.add_theme_constant_override("separation", 3)
	_boss_box.add_child(boss_vb)

	_boss_name_label = Label.new()
	_boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name_label.add_theme_font_size_override("font_size", 15)
	_boss_name_label.modulate = Color(1.0, 0.45, 0.32)
	boss_vb.add_child(_boss_name_label)

	_boss_bar = _make_vital_bar(Color(0.86, 0.14, 0.14), 416.0, 18.0)
	_boss_hp_label = _make_bar_overlay_label("")
	_boss_bar.add_child(_boss_hp_label)
	boss_vb.add_child(_boss_bar)

	# --- BUILD, SAILING & MOUNT BANNERS (stacked cleanly above bottom hotbar dock) ---
	_build_panel = PanelContainer.new()
	_build_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_build_panel.offset_left = -260
	_build_panel.offset_top = -112
	_build_panel.offset_right = 260
	_build_panel.offset_bottom = -80
	_build_panel.visible = false
	_build_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_panel.add_theme_stylebox_override("panel", _make_nordic_panel_style(Color(0.08, 0.06, 0.04, 0.86), Color(0.75, 0.60, 0.30, 0.86), 5, 6, 1))
	root.add_child(_build_panel)

	_build_banner = Label.new()
	_build_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_banner.add_theme_font_size_override("font_size", 11)
	_build_panel.add_child(_build_banner)

	_sailing_panel = PanelContainer.new()
	_sailing_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_sailing_panel.offset_left = -260
	_sailing_panel.offset_top = -148
	_sailing_panel.offset_right = 260
	_sailing_panel.offset_bottom = -116
	_sailing_panel.visible = false
	_sailing_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sailing_panel.add_theme_stylebox_override("panel", _make_nordic_panel_style(Color(0.04, 0.09, 0.14, 0.86), Color(0.45, 0.82, 0.98, 0.88), 5, 6, 1))
	root.add_child(_sailing_panel)

	_sailing_banner = Label.new()
	_sailing_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sailing_banner.add_theme_font_size_override("font_size", 12)
	_sailing_banner.modulate = Color(0.60, 0.92, 1.0)
	_sailing_panel.add_child(_sailing_banner)

	_mount_panel = PanelContainer.new()
	_mount_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_mount_panel.offset_left = -160
	_mount_panel.offset_top = -186
	_mount_panel.offset_right = 160
	_mount_panel.offset_bottom = -150
	_mount_panel.visible = false
	_mount_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mount_panel.add_theme_stylebox_override("panel", _make_nordic_panel_style(Color(0.11, 0.08, 0.05, 0.88), Color(0.95, 0.72, 0.28, 0.90), 5, 5, 1))
	root.add_child(_mount_panel)
	var m_vb: VBoxContainer = VBoxContainer.new()
	m_vb.add_theme_constant_override("separation", 2)
	m_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mount_panel.add_child(m_vb)
	_mount_label = Label.new()
	_mount_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mount_label.add_theme_font_size_override("font_size", 10)
	_mount_label.modulate = Color(0.98, 0.86, 0.48)
	m_vb.add_child(_mount_label)
	_mount_bar = _make_vital_bar(Color(0.95, 0.78, 0.24), 280.0, 9.0)
	m_vb.add_child(_mount_bar)

	# --- NOTIFICATIONS FEED (below Boss Bar) ---
	_notif_box = VBoxContainer.new()
	_notif_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_notif_box.offset_left = -240
	_notif_box.offset_top = 118
	_notif_box.offset_right = 240
	_notif_box.offset_bottom = 320
	_notif_box.add_theme_constant_override("separation", 6)
	_notif_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_notif_box)


func _add_reticle_tick(parent_node: Control, x: float, y: float, w: float, h: float) -> void:
	var r: ColorRect = ColorRect.new()
	r.set_anchors_preset(Control.PRESET_CENTER)
	r.offset_left = x
	r.offset_top = y
	r.offset_right = x + w
	r.offset_bottom = y + h
	r.color = Color(1.0, 1.0, 1.0, 0.85)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent_node.add_child(r)
	_reticle_ticks.append(r)


func _make_nordic_panel_style(bg_col: Color, border_col: Color, radius: int, pad: int, border_w: int) -> StyleBoxFlat:
	return UiStyle.panel(bg_col, border_col, radius, pad, border_w)


func _apply_text_shadow(lbl: Label) -> void:
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


func _make_bar_overlay_label(initial_text: String) -> Label:
	var lbl: Label = Label.new()
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.text = initial_text
	_apply_text_shadow(lbl)
	return lbl


func _make_vital_bar(fill_col: Color, width: float, height: float) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(width, height)
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb_bg: StyleBoxFlat = UiStyle.panel(Color(0.08, 0.07, 0.05, 0.88), Color(0.48, 0.38, 0.24, 0.65), 3, 0, 1)
	var sb_fill: StyleBoxFlat = UiStyle.panel(fill_col, fill_col, 3, 0, 0)
	bar.add_theme_stylebox_override("background", sb_bg)
	bar.add_theme_stylebox_override("fill", sb_fill)
	return bar


func _on_vitals_changed(hp: float, max_hp: float, stam: float, max_stam: float, eitr: float, max_eitr: float) -> void:
	_last_hp = hp
	_last_max_hp = max_hp
	_last_stam = stam
	_last_max_stam = max_stam
	_last_eitr = eitr
	_last_max_eitr = max_eitr
	var shield_hp: float = _player.health_component.blood_shield_hp if (_player != null and _player.health_component != null) else 0.0
	var armor_v: float = _player.inventory_component.get_total_armor() if (_player != null and _player.inventory_component != null) else 0.0
	if _vitals_orb != null:
		_vitals_orb.set_vitals(hp, max_hp, shield_hp, stam, max_stam, eitr, max_eitr, armor_v)
	if _dock_left_bar != null:
		_dock_left_bar.value = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)


func _on_foods_changed(food_slots: Array) -> void:
	for i: int in range(3):
		if i < food_slots.size():
			var f: Dictionary = food_slots[i]
			var rem: float = float(f.get("remaining", 0.0))
			var total: float = maxf(1.0, float(f.get("total", 600.0)))
			var mins: int = int(rem / 60.0)
			var secs: int = int(rem) % 60
			var food_id: StringName = StringName(String(f.get("id", "")))
			if food_id != &"":
				_food_icons[i].texture = ItemIconLibrary.get_icon_by_id(food_id)
				_food_icons[i].visible = true
			else:
				_food_icons[i].visible = false
			_food_labels[i].text = "%d:%02d" % [mins, secs]
			_food_bars[i].value = clampf(rem / total, 0.0, 1.0)
			var blink: bool = (rem / total) < 0.25
			_food_blink_flags[i] = blink
			_food_containers[i].modulate = Color(1.0, 0.78, 0.45) if blink else Color.WHITE
		else:
			_food_blink_flags[i] = false
			_food_icons[i].texture = null
			_food_icons[i].visible = false
			_food_labels[i].text = "--"
			_food_bars[i].value = 0.0
			_food_containers[i].modulate = Color(0.75, 0.72, 0.68, 0.72)


func _on_status_effects_changed(effects: Dictionary) -> void:
	for ch: Node in _status_pills_box.get_children():
		ch.queue_free()
	if effects.is_empty():
		return
	for k: Variant in effects.keys():
		var eff_name: String = String(k)
		var pill: PanelContainer = PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var col: Color = Color(0.45, 0.78, 0.95)
		match eff_name:
			"rested": col = Color(0.45, 0.92, 0.52)
			"wet": col = Color(0.38, 0.72, 0.98)
			"cold": col = Color(0.62, 0.86, 1.0)
			"freezing": col = Color(0.32, 0.76, 1.0)
			"poison": col = Color(0.62, 0.92, 0.28)
			"burning": col = Color(1.0, 0.36, 0.14)
			"poison_resist": col = Color(0.45, 0.94, 0.56)
			"no_skill_drain": col = Color(0.98, 0.86, 0.42)
		pill.add_theme_stylebox_override("panel", _make_nordic_panel_style(col.darkened(0.68), col, 3, 3, 1))
		var lbl: Label = Label.new()
		lbl.text = "%s %ds" % [LocaleManager.tr_key_or("EFFECT_" + eff_name.to_upper(), eff_name.replace("_", " ").capitalize().left(8)), int(effects[k])]
		lbl.add_theme_font_size_override("font_size", 9)
		lbl.modulate = col.lightened(0.25)
		pill.add_child(lbl)
		_status_pills_box.add_child(pill)


func _on_prompt_changed(prompt_text: String) -> void:
	_prompt_panel.visible = not prompt_text.is_empty()
	_prompt_label.text = prompt_text


var _last_biome_name: String = "Meadows"
var _last_wind_dir: Vector2 = Vector2(1.0, -1.0)
var _last_wind_strength: float = 0.55
var _last_day_num: int = 1
var _last_norm_time: float = 0.25
var _last_is_night: bool = false


func _on_language_changed(_locale: String) -> void:
	_on_biome_changed(0, _last_biome_name)
	_on_time_updated(_last_day_num, _last_norm_time, _last_is_night)
	_on_wind_changed(_last_wind_dir, _last_wind_strength)
	_refresh_online_label()
	_refresh_gear_strip()


func _on_biome_changed(_biome_id: int, biome_name: String) -> void:
	_last_biome_name = biome_name
	var bkey: String = "BIOME_" + biome_name.to_upper().replace(" ", "_")
	_biome_label.text = LocaleManager.tr_key_or(bkey, biome_name).to_upper()


func _on_time_updated(day_num: int, norm_time: float, is_night: bool) -> void:
	_last_day_num = day_num
	_last_norm_time = norm_time
	_last_is_night = is_night
	var hour: int = int(norm_time * 24.0)
	var w_raw: String = WorldClock.get_weather_name()
	var w_txt: String = LocaleManager.tr_key_or("WEATHER_" + w_raw.to_upper().replace(" ", "_"), w_raw)
	_clock_label.text = tr("HUD_CLOCK_FMT") % [day_num, hour, tr("HUD_TIME_NIGHT") if is_night else tr("HUD_TIME_DAY"), w_txt]
	if _day_bar != null:
		_day_bar.value = clampf(norm_time, 0.0, 1.0)


func _on_wind_changed(wind_dir: Vector2, strength: float) -> void:
	_last_wind_dir = wind_dir
	_last_wind_strength = strength
	var deg: float = fposmod(rad_to_deg(atan2(wind_dir.y, wind_dir.x)) + 360.0, 360.0)
	var dir_keys: PackedStringArray = PackedStringArray(["DIR_E", "DIR_SE", "DIR_S", "DIR_SW", "DIR_W", "DIR_NW", "DIR_N", "DIR_NE"])
	var idx: int = int(round(deg / 45.0)) % 8
	_wind_label.text = tr("HUD_WIND_FMT") % [tr(dir_keys[idx]), int(strength * 100.0)]


func _on_boss_updated(boss_name: String, hp: float, max_hp: float, active: bool) -> void:
	_boss_box.visible = active
	_boss_name_label.text = boss_name
	_boss_bar.max_value = maxf(1.0, max_hp)
	_boss_bar.value = hp
	_boss_hp_label.text = "%d / %d" % [int(ceil(hp)), int(round(max_hp))]


func _on_build_mode_changed(active: bool, piece_id: StringName, _support_ratio: float, can_place: bool) -> void:
	_build_panel.visible = active
	if not active:
		return
	var p: BuildPieceData = ItemDatabase.get_build_piece(piece_id)
	var pname: String = LocaleManager.tr_key_or("PIECE_" + String(piece_id).to_upper(), p.display_name if p != null else String(piece_id))
	_build_banner.text = tr("HUD_BUILD_BANNER_FMT") % pname
	_build_banner.modulate = Color(0.65, 0.96, 0.65) if can_place else Color(0.98, 0.45, 0.35)


func _on_sailing_changed(active: bool, ship_name: String, throttle: int, wind_angle_deg: float, speed_knots: float) -> void:
	_sailing_panel.visible = active
	if not active:
		return
	var chevrons: String = tr("HUD_SAIL_STOP")
	match throttle:
		-1: chevrons = tr("HUD_SAIL_REVERSE")
		1: chevrons = tr("HUD_SAIL_PADDLE")
		2: chevrons = tr("HUD_SAIL_HALF")
		3: chevrons = tr("HUD_SAIL_FULL")
	var headwind: bool = absf(wind_angle_deg) > 135.0
	_sailing_banner.text = tr("HUD_SAIL_FMT") % [ship_name, chevrons, speed_knots, tr("HUD_SAIL_HEADWIND") if headwind else tr("HUD_SAIL_GOODWIND")]


func _on_forsaken_updated(power_id: StringName, active_rem: float, cd_rem: float) -> void:
	if _dock_right_lbl == null:
		return
	if power_id == &"":
		_dock_right_lbl.text = "[F]\n--"
		_dock_right_bar.value = 0.0
		return
	if active_rem > 0.0:
		_dock_right_lbl.text = "[F]\n%ds" % int(active_rem)
		_dock_right_bar.value = clampf(active_rem / SurvivalStatsComponent.FORSAKEN_DURATION, 0.0, 1.0)
	elif cd_rem > 0.0:
		_dock_right_lbl.text = "[F]\n%dm" % int(ceil(cd_rem / 60.0))
		_dock_right_bar.value = clampf(1.0 - (cd_rem / SurvivalStatsComponent.FORSAKEN_COOLDOWN), 0.0, 1.0)
	else:
		_dock_right_lbl.text = "[F]\n%s" % tr("HUD_FORSAKEN_RDY")
		_dock_right_bar.value = 1.0


func _on_player_level_changed(level: int, xp: int, xp_needed: int) -> void:
	_last_char_level = level
	_last_char_xp = xp
	_last_char_xp_need = maxi(1, xp_needed)
	if _player_name_label != null:
		_player_name_label.text = tr("HUD_LEVEL_FMT") % [level, NetworkManager.local_player_name]
	if _xp_bar != null:
		_xp_bar.max_value = float(_last_char_xp_need)
		_xp_bar.value = clampf(float(xp), 0.0, float(_last_char_xp_need))


func _on_chill_changed(chill_value: float, stage: int) -> void:
	if _vitals_orb != null:
		_vitals_orb.set_chill(chill_value, stage)
	_target_frost_alpha = 0.0 if stage == 0 else (0.10 if stage == 1 else 0.22)


func _on_bow_charge_changed(charge_ratio: float, active: bool) -> void:
	_bow_bar.visible = active
	_bow_bar.max_value = 1.0
	_bow_bar.value = charge_ratio
	# Tighten crosshair ticks toward center while drawing bow like Valheim
	var gap: float = lerpf(11.0, 1.5, charge_ratio) if active else 4.0
	if _reticle_ticks.size() == 4:
		_reticle_ticks[0].offset_left = -(gap + 7.0)
		_reticle_ticks[0].offset_right = -gap
		_reticle_ticks[1].offset_left = gap
		_reticle_ticks[1].offset_right = gap + 7.0
		_reticle_ticks[2].offset_top = -(gap + 7.0)
		_reticle_ticks[2].offset_bottom = -gap
		_reticle_ticks[3].offset_top = gap
		_reticle_ticks[3].offset_bottom = gap + 7.0


func _on_mount_state_changed(active: bool, mount_name: String, stamina: float, max_stam: float) -> void:
	if _mount_panel == null:
		return
	_mount_panel.visible = active
	if active:
		_mount_label.text = tr("HUD_MOUNT_FMT") % [mount_name, int(round(stamina)), int(round(max_stam))]
		_mount_bar.max_value = maxf(1.0, max_stam)
		_mount_bar.value = stamina


func _on_active_hotbar_changed(_slot: int, _item: ItemData) -> void:
	_refresh_hotbar()


func _refresh_hotbar() -> void:
	if _player == null:
		return
	var inv: InventoryComponent = _player.inventory_component
	for i: int in range(8):
		var slot: Variant = inv.slots[i]
		if slot != null:
			var it: ItemData = ItemDatabase.get_item(slot["id"])
			_hotbar_icons[i].texture = ItemIconLibrary.get_icon(it) if it != null else ItemIconLibrary.get_icon_by_id(StringName(slot["id"]))
			_hotbar_icons[i].visible = true
			var amt: int = int(slot["amount"])
			var q: int = int(slot.get("quality", 1))
			_hotbar_labels[i].text = "%d" % amt if (it == null or it.max_stack > 1) else ("*%d" % q if q > 1 else "")
			var max_d: float = inv.get_slot_max_durability(slot)
			if max_d > 0.0:
				var r: float = clampf(float(slot.get("durability", max_d)) / max_d, 0.0, 1.0)
				_hotbar_dur_bars[i].visible = true
				_hotbar_dur_bars[i].value = r
				_hotbar_dur_bars[i].modulate = Color(0.32, 0.92, 0.42) if r > 0.5 else (Color(0.98, 0.80, 0.25) if r > 0.2 else Color(0.96, 0.28, 0.24))
			else:
				_hotbar_dur_bars[i].visible = false
		else:
			_hotbar_icons[i].texture = null
			_hotbar_icons[i].visible = false
			_hotbar_labels[i].text = ""
			_hotbar_dur_bars[i].visible = false
		_hotbar_panels[i].add_theme_stylebox_override("panel", _slot_active_style if i == inv.active_hotbar_index else _slot_inactive_style)

	# Update left medallion with active weapon/shield icon
	if _dock_left_icon != null:
		var eq_w: ItemData = inv.get_equipped_weapon_data()
		var eq_s: ItemData = inv.get_equipped_shield_data()
		var show_it: ItemData = eq_w if eq_w != null else eq_s
		_dock_left_icon.texture = ItemIconLibrary.get_icon(show_it) if show_it != null else null
		_dock_left_icon.visible = show_it != null


func _refresh_gear_strip() -> void:
	if _player == null or _gear_strip_label == null:
		return
	var inv: InventoryComponent = _player.inventory_component
	var stats: SurvivalStatsComponent = _player.survival_stats
	var armor_v: float = inv.get_total_armor()
	var max_w: float = InventoryComponent.BASE_CARRY_WEIGHT + stats.get_extra_carry_weight()
	var pvp_tag: String = "  |  PvP" if stats.pvp_enabled else ""
	_gear_strip_label.text = tr("HUD_GEAR_FMT") % [
		int(round(armor_v)),
		inv.get_total_weight(),
		max_w,
		stats.comfort_level,
		pvp_tag,
	]
	if _vitals_orb != null:
		var sh: float = _player.health_component.blood_shield_hp if _player.health_component != null else 0.0
		_vitals_orb.set_vitals(_last_hp, _last_max_hp, sh, _last_stam, _last_max_stam, _last_eitr, _last_max_eitr, armor_v)


func _on_world_saved(world_name: String, location: String, success: bool) -> void:
	if success:
		_on_notification_posted(tr("SAVE_OK_FMT") % [world_name, location], Color(0.60, 0.96, 0.66))
	else:
		_on_notification_posted(tr("SAVE_FAILED"), Color(1.0, 0.44, 0.36))


func _on_browser_shortcut_blocked(combo_text: String) -> void:
	_on_notification_posted(tr("NOTIFY_SHORTCUT_BLOCKED_FMT") % combo_text, Color(0.98, 0.80, 0.36))


func _on_notification_posted(message: String, color: Color) -> void:
	_enqueue_notification(message, color, &"")


func _on_item_notification_posted(message: String, color: Color, icon_id: StringName) -> void:
	_enqueue_notification(message, color, icon_id)


func _enqueue_notification(message: String, color: Color, icon_id: StringName) -> void:
	if message.is_empty():
		return
	if _notif_queue.size() >= 16:
		_notif_queue.pop_front()
	_notif_queue.append({"msg": message, "col": color, "icon_id": icon_id})
	_drain_notif_queue()


func _ensure_icon_match_cache() -> void:
	var cur_loc: String = TranslationServer.get_locale()
	if not _icon_match_entries.is_empty() and _icon_match_locale == cur_loc:
		return
	_icon_match_locale = cur_loc
	_icon_match_entries.clear()
	for id_var: Variant in ItemDatabase.items.keys():
		var iid: StringName = id_var as StringName
		var it: ItemData = ItemDatabase.items[iid] as ItemData
		if it == null:
			continue
		var en_name: String = it.display_name.to_lower()
		if en_name.length() >= 3:
			_icon_match_entries.append({"name": en_name, "id": iid, "is_build": false})
		var tr_name: String = LocaleManager.tr_key_or("ITEM_" + String(iid).to_upper(), "").to_lower()
		if tr_name.length() >= 2 and tr_name != en_name:
			_icon_match_entries.append({"name": tr_name, "id": iid, "is_build": false})
	for pid_var: Variant in ItemDatabase.build_pieces.keys():
		var pid: StringName = pid_var as StringName
		var bp: BuildPieceData = ItemDatabase.build_pieces[pid] as BuildPieceData
		if bp == null:
			continue
		var en_p: String = bp.display_name.to_lower()
		if en_p.length() >= 3:
			_icon_match_entries.append({"name": en_p, "id": pid, "is_build": true})
		var tr_p: String = LocaleManager.tr_key_or("PIECE_" + String(pid).to_upper(), "").to_lower()
		if tr_p.length() >= 2 and tr_p != en_p:
			_icon_match_entries.append({"name": tr_p, "id": pid, "is_build": true})
	_icon_match_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a["name"]).length() > String(b["name"]).length()
	)


func _resolve_notification_icon(icon_id: StringName, message: String) -> Texture2D:
	if icon_id != &"":
		if ItemDatabase.get_item(icon_id) != null:
			return ItemIconLibrary.get_icon_by_id(icon_id)
		if ItemDatabase.get_build_piece(icon_id) != null:
			return ItemIconLibrary.get_build_icon(icon_id)
	_ensure_icon_match_cache()
	var low_msg: String = message.to_lower()
	for entry: Dictionary in _icon_match_entries:
		if low_msg.contains(String(entry["name"])):
			var eid: StringName = entry["id"] as StringName
			return ItemIconLibrary.get_build_icon(eid) if bool(entry["is_build"]) else ItemIconLibrary.get_icon_by_id(eid)
	return null


func _drain_notif_queue() -> void:
	if _notif_box == null or not is_instance_valid(_notif_box):
		return
	for i: int in range(_active_notifs.size() - 1, -1, -1):
		if not is_instance_valid(_active_notifs[i]):
			_active_notifs.remove_at(i)
	while _active_notifs.size() < MAX_VISIBLE_NOTIFS and not _notif_queue.is_empty():
		var entry: Dictionary = _notif_queue.pop_front() as Dictionary
		_spawn_notification_card(String(entry["msg"]), entry["col"] as Color, entry["icon_id"] as StringName)


func _spawn_notification_card(message: String, color: Color, icon_id: StringName) -> void:
	var pill: PanelContainer = PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pill.custom_minimum_size = Vector2(280.0, 32.0)
	pill.add_theme_stylebox_override("panel", _make_nordic_panel_style(Color(0.08, 0.06, 0.04, 0.90), color.darkened(0.20), 6, 6, 1))

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(row)

	var accent: ColorRect = ColorRect.new()
	accent.custom_minimum_size = Vector2(3.0, 22.0)
	accent.color = color
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(accent)

	var icon_tex: Texture2D = _resolve_notification_icon(icon_id, message)
	if icon_tex != null:
		var icon_rect: TextureRect = TextureRect.new()
		icon_rect.name = "NotifIcon"
		icon_rect.texture = icon_tex
		icon_rect.custom_minimum_size = Vector2(24.0, 24.0)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon_rect)

	var lbl: Label = Label.new()
	lbl.text = message
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(220.0, 0.0)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.modulate = color.lightened(0.14)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_text_shadow(lbl)
	row.add_child(lbl)

	pill.modulate.a = 0.0
	_notif_box.add_child(pill)
	_active_notifs.append(pill)

	var tw: Tween = pill.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(pill, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.8)
	tw.tween_property(pill, "modulate:a", 0.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		_active_notifs.erase(pill)
		if is_instance_valid(pill):
			pill.queue_free()
		_drain_notif_queue()
	)


func _on_peers_changed(_peers: Dictionary) -> void:
	_refresh_online_label()


func _on_net_status_changed(_status: String, _connected: bool) -> void:
	_refresh_online_label()


func _refresh_online_label() -> void:
	if _online_label == null:
		return
	var count: int = maxi(1, NetworkManager.connected_peers.size())
	if NetworkManager.is_multiplayer_active:
		var id_s: String = " (%s)" % NetworkManager.room_id if not NetworkManager.room_id.is_empty() else ""
		_online_label.text = tr("HUD_ONLINE_MP_FMT") % [count, NetworkManager.MAX_PLAYERS, NetworkManager.room_code, id_s]
		_online_label.modulate = Color(0.55, 0.96, 0.70)
	else:
		_online_label.text = tr("HUD_ONLINE_SOLO_FMT") % NetworkManager.MAX_PLAYERS
		_online_label.modulate = Color(0.78, 0.74, 0.66)


func _on_sleep_votes_updated(sleeping_count: int, total_players: int, _sleeping_peer_ids: Array) -> void:
	if _sleep_status_label == null:
		return
	if sleeping_count > 0 and total_players > 1:
		_sleep_status_label.text = tr("HUD_SLEEP_WAITING_FMT") % [sleeping_count, total_players]
		_sleep_status_label.visible = true
	else:
		_sleep_status_label.visible = false


func _apply_sleep_dawn(next_day: int, morning_time: float) -> void:
	WorldClock.apply_sleep_dawn(next_day, morning_time)
	if _player != null and is_instance_valid(_player):
		_player.health_component.heal(999.0)
		_player.survival_stats.add_status_effect(&"rested", 480.0 + float(_player.survival_stats.comfort_level) * 60.0)
		_player.set_sleep_wake_lock(false)
		_player.exit_bed(false)
		if SaveManager.active_world_name != "GM_Test_Arena":
			GameSession.save_now(_player)
	EventBus.notification_posted.emit(tr("NOTIFY_SLEEP_DAWN_FMT") % WorldClock.day_number, Color(1.0, 0.90, 0.50))


func _on_sleep_transition_started(next_day: int, morning_time: float) -> void:
	if _sleep_blackout_active:
		return
	_sleep_blackout_active = true
	_last_sleep_blackout_day = next_day
	if _sleep_status_label != null:
		_sleep_status_label.visible = false
	if _player != null and is_instance_valid(_player):
		_player.set_sleep_wake_lock(true)
	if DisplayServer.get_name() == "headless":
		_apply_sleep_dawn(next_day, morning_time)
		_sleep_blackout_active = false
		return
	if _sleep_fade_rect != null:
		_sleep_fade_label.text = tr("HUD_SLEEP_BLACKOUT_FMT") % next_day
		_sleep_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
		_sleep_fade_rect.visible = true
		var tw: Tween = create_tween()
		tw.tween_property(_sleep_fade_rect, "color:a", 1.0, 0.25)
		tw.tween_interval(0.45)
		tw.tween_callback(_apply_sleep_dawn.bind(next_day, morning_time))
		tw.tween_interval(0.45)
		tw.tween_property(_sleep_fade_rect, "color:a", 0.0, 0.30)
		tw.tween_callback(func() -> void:
			if _sleep_fade_rect != null:
				_sleep_fade_rect.visible = false
			_sleep_blackout_active = false
		)
	else:
		_apply_sleep_dawn(next_day, morning_time)
		_sleep_blackout_active = false
