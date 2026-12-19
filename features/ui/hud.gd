class_name GameHUD
extends CanvasLayer
## Advanced Nordic Valheim Web HUD listening to EventBus & player signals.
## Layout (strictly non-overlapping at 1280x720):
## - Top-Left: Stylized 8-slot Hotbar with item color swatches + Gear/Armor/Weight/Comfort strip
## - Top-Center: Live Nordic Compass Strip + Boss Encounter Bar + Toasts
## - Top-Right: Circular Live Biome Minimap, Biome/Coords, Day/Night bar, Status Pills, Forsaken Power bar, Online Pill
## - Bottom-Left: 3 Food Timer Cards (with progress bars), Dynamic HP (+Blood Shield), Stamina, and Eitr bars
## - Center-Screen: 4-tick Crosshair Reticle, Bow Tension bar, Styled [E] Prompt, Build/Sailing banners.

var _player: PlayerController
var _world_streamer: WorldStreamer = null
var _remote_avatars_ref: Dictionary = {}

var _compass_bar: HudCompassBar
var _minimap: HudCircularMinimap

var _hp_bar: ProgressBar
var _hp_label: Label
var _stam_bar: ProgressBar
var _stam_label: Label
var _eitr_bar: ProgressBar
var _eitr_label: Label

var _food_containers: Array[PanelContainer] = []
var _food_dots: Array[ColorRect] = []
var _food_labels: Array[Label] = []
var _food_bars: Array[ProgressBar] = []

var _hotbar_panels: Array[PanelContainer] = []
var _hotbar_accents: Array[ColorRect] = []
var _hotbar_labels: Array[Label] = []
var _hotbar_dur_bars: Array[ProgressBar] = []
var _gear_strip_label: Label
var _food_blink_flags: Array[bool] = [false, false, false]

var _prompt_panel: PanelContainer
var _prompt_label: Label
var _biome_label: Label
var _coords_label: Label
var _day_bar: ProgressBar
var _clock_label: Label
var _wind_label: Label
var _status_pills_box: HFlowContainer
var _forsaken_label: Label
var _forsaken_bar: ProgressBar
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

var _slot_inactive_style: StyleBoxFlat
var _slot_active_style: StyleBoxFlat
var _hud_refresh_timer: float = 0.0
var _gear_refresh_timer: float = 0.0


func _ready() -> void:
	layer = 5
	_slot_inactive_style = _make_nordic_panel_style(Color(0.06, 0.08, 0.11, 0.78), Color(0.45, 0.40, 0.32, 0.70), 5, 4, 1)
	_slot_active_style = _make_nordic_panel_style(Color(0.11, 0.13, 0.16, 0.92), Color(0.98, 0.80, 0.34, 0.98), 5, 4, 2)
	_build_hud_tree()
	_connect_signals()


func bind_player(player: PlayerController) -> void:
	_player = player
	_player.inventory_component.inventory_changed.connect(_refresh_hotbar)
	_player.inventory_component.active_hotbar_changed.connect(_on_active_hotbar_changed)
	_player.combat_component.bow_charge_changed.connect(_on_bow_charge_changed)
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

		# Dynamic crosshair color tint based on state
		var ret_col: Color = Color(1.0, 1.0, 1.0, 0.85)
		if _player.combat_component.is_blocking:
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


func _connect_signals() -> void:
	EventBus.player_vitals_changed.connect(_on_vitals_changed)
	EventBus.player_foods_changed.connect(_on_foods_changed)
	EventBus.player_status_effects_changed.connect(_on_status_effects_changed)
	EventBus.interaction_prompt_changed.connect(_on_prompt_changed)
	EventBus.notification_posted.connect(_on_notification_posted)
	EventBus.biome_changed.connect(_on_biome_changed)
	EventBus.boss_encounter_updated.connect(_on_boss_updated)
	EventBus.build_mode_changed.connect(_on_build_mode_changed)
	EventBus.sailing_state_changed.connect(_on_sailing_changed)
	EventBus.mount_state_changed.connect(_on_mount_state_changed)
	EventBus.forsaken_power_updated.connect(_on_forsaken_updated)
	WorldClock.time_updated.connect(_on_time_updated)
	WorldClock.wind_changed.connect(_on_wind_changed)
	NetworkManager.peer_list_changed.connect(_on_peers_changed)
	NetworkManager.connection_status_changed.connect(_on_net_status_changed)
	_refresh_online_label()


func _build_hud_tree() -> void:
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- TOP-LEFT: Stylized 8-Slot Hotbar + Gear/Weight Strip ---
	var top_left: VBoxContainer = VBoxContainer.new()
	top_left.position = Vector2(16, 14)
	top_left.add_theme_constant_override("separation", 5)
	top_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_left)

	var hotbar: HBoxContainer = HBoxContainer.new()
	hotbar.add_theme_constant_override("separation", 4)
	hotbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left.add_child(hotbar)

	for i: int in range(8):
		var panel: PanelContainer = PanelContainer.new()
		panel.custom_minimum_size = Vector2(54, 58)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_theme_stylebox_override("panel", _slot_inactive_style)

		var slot_vb: VBoxContainer = VBoxContainer.new()
		slot_vb.add_theme_constant_override("separation", 1)
		slot_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(slot_vb)

		var key_lbl: Label = Label.new()
		key_lbl.text = "%d" % (i + 1)
		key_lbl.add_theme_font_size_override("font_size", 9)
		key_lbl.modulate = Color(0.95, 0.82, 0.45)
		key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_vb.add_child(key_lbl)

		var accent: ColorRect = ColorRect.new()
		accent.custom_minimum_size = Vector2(0, 4)
		accent.color = Color(0.3, 0.3, 0.34, 0.4)
		accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_vb.add_child(accent)

		var lbl: Label = Label.new()
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.text = "-"
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_apply_text_shadow(lbl)
		slot_vb.add_child(lbl)

		var dur_bar: ProgressBar = ProgressBar.new()
		dur_bar.custom_minimum_size = Vector2(0, 3)
		dur_bar.max_value = 1.0
		dur_bar.show_percentage = false
		dur_bar.visible = false
		dur_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_vb.add_child(dur_bar)

		hotbar.add_child(panel)
		_hotbar_panels.append(panel)
		_hotbar_accents.append(accent)
		_hotbar_labels.append(lbl)
		_hotbar_dur_bars.append(dur_bar)

	var gear_panel: PanelContainer = PanelContainer.new()
	gear_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gear_panel.add_theme_stylebox_override("panel", _make_nordic_panel_style(Color(0.05, 0.07, 0.10, 0.72), Color(0.45, 0.38, 0.26, 0.55), 4, 5, 1))
	top_left.add_child(gear_panel)

	_gear_strip_label = Label.new()
	_gear_strip_label.text = "Armor: 0  |  Weight: 0/300  |  Comfort: 1"
	_gear_strip_label.add_theme_font_size_override("font_size", 10)
	_gear_strip_label.modulate = Color(0.86, 0.88, 0.92)
	_gear_strip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gear_panel.add_child(_gear_strip_label)

	# --- TOP-CENTER: Nordic Compass Strip ---
	_compass_bar = HudCompassBar.new()
	_compass_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_compass_bar.offset_left = -140
	_compass_bar.offset_top = 14
	_compass_bar.offset_right = 140
	_compass_bar.offset_bottom = 48
	root.add_child(_compass_bar)

	# --- TOP-RIGHT: Circular Biome Minimap, Status Pills, Forsaken Power & Online Pill ---
	var top_right: PanelContainer = PanelContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -244
	top_right.offset_top = 14
	top_right.offset_right = -16
	top_right.offset_bottom = 352
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right.add_theme_stylebox_override("panel", _make_nordic_panel_style(Color(0.05, 0.07, 0.10, 0.74), Color(0.68, 0.52, 0.28, 0.75), 8, 8, 1))
	root.add_child(top_right)

	var tr_vbox: VBoxContainer = VBoxContainer.new()
	tr_vbox.add_theme_constant_override("separation", 4)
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
	_biome_label.text = "MEADOWS"
	_biome_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_biome_label.add_theme_font_size_override("font_size", 14)
	_biome_label.modulate = Color(0.98, 0.86, 0.52)
	_apply_text_shadow(_biome_label)
	biome_row.add_child(_biome_label)

	_coords_label = Label.new()
	_coords_label.text = "(0, 0)"
	_coords_label.add_theme_font_size_override("font_size", 11)
	_coords_label.modulate = Color(0.76, 0.82, 0.88)
	biome_row.add_child(_coords_label)

	_day_bar = _make_vital_bar(Color(0.96, 0.78, 0.30), 180.0, 5.0)
	_day_bar.max_value = 1.0
	_day_bar.value = 0.25
	tr_vbox.add_child(_day_bar)

	_clock_label = Label.new()
	_clock_label.text = "Day 1  |  06:00  |  Clear"
	_clock_label.add_theme_font_size_override("font_size", 11)
	tr_vbox.add_child(_clock_label)

	_wind_label = Label.new()
	_wind_label.text = "Wind: NE (55%)"
	_wind_label.add_theme_font_size_override("font_size", 11)
	_wind_label.modulate = Color(0.58, 0.88, 1.0)
	tr_vbox.add_child(_wind_label)

	_status_pills_box = HFlowContainer.new()
	_status_pills_box.add_theme_constant_override("h_separation", 4)
	_status_pills_box.add_theme_constant_override("v_separation", 3)
	_status_pills_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_vbox.add_child(_status_pills_box)

	_forsaken_label = Label.new()
	_forsaken_label.text = "[F] Forsaken: None"
	_forsaken_label.add_theme_font_size_override("font_size", 11)
	_forsaken_label.modulate = Color(0.98, 0.78, 0.38)
	tr_vbox.add_child(_forsaken_label)

	_forsaken_bar = _make_vital_bar(Color(0.95, 0.65, 0.22), 180.0, 5.0)
	_forsaken_bar.max_value = 1.0
	_forsaken_bar.value = 0.0
	tr_vbox.add_child(_forsaken_bar)

	_online_label = Label.new()
	_online_label.text = "● Online: 1/10 (Solo)"
	_online_label.add_theme_font_size_override("font_size", 11)
	_online_label.modulate = Color(0.58, 0.96, 0.74)
	tr_vbox.add_child(_online_label)

	var map_hint: Label = Label.new()
	map_hint.text = "[M] Map  [Tab] Bag  [O] Players"
	map_hint.add_theme_font_size_override("font_size", 10)
	map_hint.modulate = Color(0.70, 0.74, 0.78)
	tr_vbox.add_child(map_hint)

	# --- BOTTOM-LEFT: Nordic Vitals Frame (3 Food Cards + HP / Stamina / Eitr) ---
	var bl_panel: PanelContainer = PanelContainer.new()
	bl_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl_panel.offset_left = 16
	bl_panel.offset_top = -172
	bl_panel.offset_right = 428
	bl_panel.offset_bottom = -16
	bl_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bl_panel.add_theme_stylebox_override("panel", _make_nordic_panel_style(Color(0.05, 0.07, 0.10, 0.68), Color(0.60, 0.46, 0.26, 0.65), 7, 9, 1))
	root.add_child(bl_panel)

	var bottom_left: VBoxContainer = VBoxContainer.new()
	bottom_left.add_theme_constant_override("separation", 6)
	bottom_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bl_panel.add_child(bottom_left)

	var food_row: HBoxContainer = HBoxContainer.new()
	food_row.add_theme_constant_override("separation", 6)
	food_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_left.add_child(food_row)
	for i: int in range(3):
		var fp: PanelContainer = PanelContainer.new()
		fp.custom_minimum_size = Vector2(114, 46)
		fp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fp.add_theme_stylebox_override("panel", _make_nordic_panel_style(Color(0.08, 0.10, 0.13, 0.85), Color(0.42, 0.36, 0.28, 0.75), 4, 4, 1))

		var fvb: VBoxContainer = VBoxContainer.new()
		fvb.add_theme_constant_override("separation", 2)
		fvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fp.add_child(fvb)

		var top_food_row: HBoxContainer = HBoxContainer.new()
		top_food_row.add_theme_constant_override("separation", 4)
		top_food_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fvb.add_child(top_food_row)

		var dot: ColorRect = ColorRect.new()
		dot.custom_minimum_size = Vector2(8, 8)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.color = Color(0.35, 0.35, 0.38, 0.6)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_food_row.add_child(dot)

		var fl: Label = Label.new()
		fl.text = "Empty"
		fl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fl.add_theme_font_size_override("font_size", 10)
		fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_food_row.add_child(fl)

		var fbar: ProgressBar = _make_vital_bar(Color(0.85, 0.65, 0.25), 96.0, 4.0)
		fbar.max_value = 1.0
		fbar.value = 0.0
		fvb.add_child(fbar)

		food_row.add_child(fp)
		_food_containers.append(fp)
		_food_dots.append(dot)
		_food_labels.append(fl)
		_food_bars.append(fbar)

	_hp_bar = _make_vital_bar(Color(0.82, 0.16, 0.18), 180.0, 22.0)
	_hp_label = _make_bar_overlay_label("25 / 25 HP")
	_hp_bar.add_child(_hp_label)
	bottom_left.add_child(_hp_bar)

	_stam_bar = _make_vital_bar(Color(0.92, 0.76, 0.16), 200.0, 17.0)
	_stam_label = _make_bar_overlay_label("50 / 50")
	_stam_bar.add_child(_stam_label)
	bottom_left.add_child(_stam_bar)

	_eitr_bar = _make_vital_bar(Color(0.66, 0.24, 0.92), 180.0, 15.0)
	_eitr_label = _make_bar_overlay_label("0 / 0 Eitr")
	_eitr_bar.add_child(_eitr_label)
	_eitr_bar.visible = false
	bottom_left.add_child(_eitr_bar)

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
	_prompt_panel.add_theme_stylebox_override("panel", _make_nordic_panel_style(Color(0.05, 0.07, 0.10, 0.82), Color(0.85, 0.68, 0.32, 0.85), 5, 6, 1))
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
	_boss_box.add_theme_stylebox_override("panel", _make_nordic_panel_style(Color(0.08, 0.04, 0.04, 0.86), Color(0.92, 0.32, 0.24, 0.92), 6, 6, 2))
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

	# --- BUILD & SAILING BANNERS (Bottom Center) ---
	_build_panel = PanelContainer.new()
	_build_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_build_panel.offset_left = -260
	_build_panel.offset_top = -54
	_build_panel.offset_right = 260
	_build_panel.offset_bottom = -20
	_build_panel.visible = false
	_build_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_panel.add_theme_stylebox_override("panel", _make_nordic_panel_style(Color(0.05, 0.07, 0.10, 0.84), Color(0.75, 0.62, 0.32, 0.85), 5, 6, 1))
	root.add_child(_build_panel)

	_build_banner = Label.new()
	_build_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_banner.add_theme_font_size_override("font_size", 12)
	_build_panel.add_child(_build_banner)

	_sailing_panel = PanelContainer.new()
	_sailing_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_sailing_panel.offset_left = -260
	_sailing_panel.offset_top = -94
	_sailing_panel.offset_right = 260
	_sailing_panel.offset_bottom = -60
	_sailing_panel.visible = false
	_sailing_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sailing_panel.add_theme_stylebox_override("panel", _make_nordic_panel_style(Color(0.04, 0.09, 0.14, 0.86), Color(0.45, 0.82, 0.98, 0.88), 5, 6, 1))
	root.add_child(_sailing_panel)

	_sailing_banner = Label.new()
	_sailing_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sailing_banner.add_theme_font_size_override("font_size", 13)
	_sailing_banner.modulate = Color(0.60, 0.92, 1.0)
	_sailing_panel.add_child(_sailing_banner)

	_mount_panel = PanelContainer.new()
	_mount_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_mount_panel.offset_left = -160
	_mount_panel.offset_top = -132
	_mount_panel.offset_right = 160
	_mount_panel.offset_bottom = -96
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
	_mount_label.add_theme_font_size_override("font_size", 11)
	_mount_label.modulate = Color(0.98, 0.86, 0.48)
	m_vb.add_child(_mount_label)
	_mount_bar = _make_vital_bar(Color(0.95, 0.78, 0.24), 280.0, 10.0)
	m_vb.add_child(_mount_bar)

	# --- NOTIFICATIONS FEED (below Boss Bar) ---
	_notif_box = VBoxContainer.new()
	_notif_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_notif_box.offset_left = -250
	_notif_box.offset_top = 122
	_notif_box.offset_right = 250
	_notif_box.offset_bottom = 260
	_notif_box.add_theme_constant_override("separation", 4)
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
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	return sb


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
	var sb_bg: StyleBoxFlat = StyleBoxFlat.new()
	sb_bg.bg_color = Color(0.08, 0.09, 0.12, 0.86)
	sb_bg.border_color = Color(0.45, 0.40, 0.32, 0.65)
	sb_bg.set_border_width_all(1)
	sb_bg.set_corner_radius_all(3)
	var sb_fill: StyleBoxFlat = StyleBoxFlat.new()
	sb_fill.bg_color = fill_col
	sb_fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", sb_bg)
	bar.add_theme_stylebox_override("fill", sb_fill)
	return bar


func _on_vitals_changed(hp: float, max_hp: float, stam: float, max_stam: float, eitr: float, max_eitr: float) -> void:
	_hp_bar.custom_minimum_size.x = clampf(140.0 + max_hp * 1.25, 160.0, 388.0)
	_hp_bar.max_value = maxf(1.0, max_hp)
	_hp_bar.value = hp
	var shield_txt: String = ""
	if _player != null and _player.health_component != null and _player.health_component.blood_shield_hp > 0.5:
		shield_txt = "  (+%d Shield)" % int(ceil(_player.health_component.blood_shield_hp))
	_hp_label.text = "%d / %d HP%s" % [int(ceil(hp)), int(round(max_hp)), shield_txt]

	_stam_bar.custom_minimum_size.x = clampf(150.0 + max_stam * 1.0, 170.0, 388.0)
	_stam_bar.max_value = maxf(1.0, max_stam)
	_stam_bar.value = stam
	_stam_label.text = "%d / %d" % [int(round(stam)), int(round(max_stam))]
	var low_stam: bool = stam < max_stam * 0.2
	_stam_bar.modulate = Color(1.0, 0.55, 0.35, 1.0) if low_stam else Color(1.0, 1.0, 1.0, 0.55 if stam >= max_stam - 0.5 else 1.0)

	_eitr_bar.visible = max_eitr > 0.0
	if _eitr_bar.visible:
		_eitr_bar.max_value = maxf(1.0, max_eitr)
		_eitr_bar.value = eitr
		_eitr_label.text = "%d / %d Eitr" % [int(round(eitr)), int(round(max_eitr))]


func _on_foods_changed(food_slots: Array) -> void:
	for i: int in range(3):
		if i < food_slots.size():
			var f: Dictionary = food_slots[i]
			var rem: float = float(f.get("remaining", 0.0))
			var total: float = maxf(1.0, float(f.get("total", 600.0)))
			var mins: int = int(rem / 60.0)
			var secs: int = int(rem) % 60
			_food_labels[i].text = "%s\n%d:%02d" % [String(f.get("name", "Food")).left(11), mins, secs]
			_food_dots[i].color = f.get("color", Color(0.95, 0.65, 0.25)) as Color
			_food_bars[i].value = clampf(rem / total, 0.0, 1.0)
			var blink: bool = (rem / total) < 0.25
			_food_blink_flags[i] = blink
			_food_containers[i].modulate = Color(1.0, 0.78, 0.45) if blink else Color.WHITE
		else:
			_food_blink_flags[i] = false
			_food_labels[i].text = "Empty"
			_food_dots[i].color = Color(0.35, 0.35, 0.38, 0.5)
			_food_bars[i].value = 0.0
			_food_containers[i].modulate = Color(0.7, 0.7, 0.7, 0.75)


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
			"smoked": col = Color(0.78, 0.62, 0.42)
			"burning": col = Color(1.0, 0.36, 0.14)
			"poison_resist": col = Color(0.45, 0.94, 0.56)
			"no_skill_drain": col = Color(0.98, 0.86, 0.42)
		pill.add_theme_stylebox_override("panel", _make_nordic_panel_style(col.darkened(0.68), col, 3, 3, 1))
		var lbl: Label = Label.new()
		lbl.text = "%s %ds" % [eff_name.replace("_", " ").capitalize().left(8), int(effects[k])]
		lbl.add_theme_font_size_override("font_size", 9)
		lbl.modulate = col.lightened(0.25)
		pill.add_child(lbl)
		_status_pills_box.add_child(pill)


func _on_prompt_changed(prompt_text: String) -> void:
	_prompt_panel.visible = not prompt_text.is_empty()
	_prompt_label.text = prompt_text


func _on_biome_changed(_biome_id: int, biome_name: String) -> void:
	_biome_label.text = biome_name.to_upper()


func _on_time_updated(day_num: int, norm_time: float, is_night: bool) -> void:
	var hour: int = int(norm_time * 24.0)
	_clock_label.text = "Day %d  |  %02d:00 (%s)  |  %s" % [day_num, hour, "Night" if is_night else "Day", WorldClock.get_weather_name()]
	if _day_bar != null:
		_day_bar.value = clampf(norm_time, 0.0, 1.0)


func _on_wind_changed(wind_dir: Vector2, strength: float) -> void:
	var deg: float = fposmod(rad_to_deg(atan2(wind_dir.y, wind_dir.x)) + 360.0, 360.0)
	var dirs: PackedStringArray = PackedStringArray(["E", "SE", "S", "SW", "W", "NW", "N", "NE"])
	var idx: int = int(round(deg / 45.0)) % 8
	_wind_label.text = "Wind: %s (%d%%)" % [dirs[idx], int(strength * 100.0)]


func _on_boss_updated(boss_name: String, hp: float, max_hp: float, active: bool) -> void:
	_boss_box.visible = active
	_boss_name_label.text = boss_name
	_boss_bar.max_value = maxf(1.0, max_hp)
	_boss_bar.value = hp
	_boss_hp_label.text = "%d / %d" % [int(ceil(hp)), int(round(max_hp))]


func _on_build_mode_changed(active: bool, piece_id: StringName, support_ratio: float, can_place: bool) -> void:
	_build_panel.visible = active
	if not active:
		return
	var p: BuildPieceData = ItemDatabase.get_build_piece(piece_id)
	var pname: String = p.display_name if p != null else String(piece_id)
	_build_banner.text = "BUILD: %s  |  Stability: %d%%  |  [LMB] Place  [RMB] Dismantle  [Q/R] Rotate  [B] Pieces" % [pname, int(support_ratio * 100.0)]
	_build_banner.modulate = Color(0.65, 0.96, 0.65) if can_place else Color(0.98, 0.45, 0.35)


func _on_sailing_changed(active: bool, ship_name: String, throttle: int, wind_angle_deg: float, speed_knots: float) -> void:
	_sailing_panel.visible = active
	if not active:
		return
	var chevrons: String = "STOP"
	match throttle:
		-1: chevrons = "REVERSE"
		1: chevrons = "> PADDLE"
		2: chevrons = ">> HALF SAIL"
		3: chevrons = ">>> FULL SAIL"
	var headwind: bool = absf(wind_angle_deg) > 135.0
	_sailing_banner.text = "%s  |  %s  |  %.1f kt  |  %s" % [ship_name, chevrons, speed_knots, "HEADWIND (TACK/PADDLE!)" if headwind else "GOOD WIND"]


func _on_forsaken_updated(power_id: StringName, active_rem: float, cd_rem: float) -> void:
	if power_id == &"":
		_forsaken_label.text = "[F] Forsaken: None"
		_forsaken_bar.value = 0.0
		return
	var boss: BossData = ItemDatabase.get_boss(power_id)
	var pname: String = boss.forsaken_power_name if boss != null else String(power_id)
	if active_rem > 0.0:
		_forsaken_label.text = "[F] %s ACTIVE (%ds)" % [pname, int(active_rem)]
		_forsaken_bar.value = clampf(active_rem / SurvivalStatsComponent.FORSAKEN_DURATION, 0.0, 1.0)
	elif cd_rem > 0.0:
		_forsaken_label.text = "[F] %s CD (%dm%02ds)" % [pname, int(cd_rem / 60.0), int(cd_rem) % 60]
		_forsaken_bar.value = clampf(1.0 - (cd_rem / SurvivalStatsComponent.FORSAKEN_COOLDOWN), 0.0, 1.0)
	else:
		_forsaken_label.text = "[F] %s READY" % pname
		_forsaken_bar.value = 1.0


func _on_bow_charge_changed(charge_ratio: float, active: bool) -> void:
	_bow_bar.visible = active
	_bow_bar.max_value = 1.0
	_bow_bar.value = charge_ratio


func _on_mount_state_changed(active: bool, mount_name: String, stamina: float, max_stam: float) -> void:
	if _mount_panel == null:
		return
	_mount_panel.visible = active
	if active:
		_mount_label.text = "%s Stamina (%d / %d)  [E] Dismount" % [mount_name, int(round(stamina)), int(round(max_stam))]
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
			var icon: String = it.emoji_icon if it != null else "📦"
			var amt: int = int(slot["amount"])
			_hotbar_labels[i].text = "%s\nx%d" % [icon, amt] if (it == null or it.max_stack > 1) else icon
			_hotbar_accents[i].color = it.icon_color if it != null else Color(0.75, 0.72, 0.65)
			var max_d: float = inv.get_slot_max_durability(slot)
			if max_d > 0.0:
				var r: float = clampf(float(slot.get("durability", max_d)) / max_d, 0.0, 1.0)
				_hotbar_dur_bars[i].visible = true
				_hotbar_dur_bars[i].value = r
				_hotbar_dur_bars[i].modulate = Color(0.32, 0.92, 0.42) if r > 0.5 else (Color(0.98, 0.80, 0.25) if r > 0.2 else Color(0.96, 0.28, 0.24))
			else:
				_hotbar_dur_bars[i].visible = false
		else:
			_hotbar_labels[i].text = "-"
			_hotbar_accents[i].color = Color(0.30, 0.32, 0.36, 0.35)
			_hotbar_dur_bars[i].visible = false
		_hotbar_panels[i].add_theme_stylebox_override("panel", _slot_active_style if i == inv.active_hotbar_index else _slot_inactive_style)


func _refresh_gear_strip() -> void:
	if _player == null or _gear_strip_label == null:
		return
	var inv: InventoryComponent = _player.inventory_component
	var stats: SurvivalStatsComponent = _player.survival_stats
	var max_w: float = InventoryComponent.BASE_CARRY_WEIGHT + stats.get_extra_carry_weight()
	var pvp_tag: String = "  |  ⚔ PvP" if stats.pvp_enabled else ""
	_gear_strip_label.text = "Armor: %d  |  Weight: %.0f/%.0f  |  Comfort: %d%s" % [
		int(round(inv.get_total_armor())),
		inv.get_total_weight(),
		max_w,
		stats.comfort_level,
		pvp_tag,
	]


func _on_notification_posted(message: String, color: Color) -> void:
	var pill: PanelContainer = PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", _make_nordic_panel_style(Color(0.05, 0.07, 0.10, 0.78), color.darkened(0.25), 4, 5, 1))
	var lbl: Label = Label.new()
	lbl.text = message
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.modulate = color
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(lbl)
	_notif_box.add_child(pill)
	if _notif_box.get_child_count() > 4:
		_notif_box.get_child(0).queue_free()
	var tw: Tween = create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(pill, "modulate:a", 0.0, 0.7)
	tw.tween_callback(pill.queue_free)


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
		_online_label.text = "● Online %d/%d | %s%s" % [count, NetworkManager.MAX_PLAYERS, NetworkManager.room_code, id_s]
		_online_label.modulate = Color(0.55, 0.98, 0.72)
	else:
		_online_label.text = "● Online: 1/%d (Solo)" % NetworkManager.MAX_PLAYERS
		_online_label.modulate = Color(0.76, 0.84, 0.90)
