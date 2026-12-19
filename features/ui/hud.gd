class_name GameHUD
extends CanvasLayer
## Minimalist & Diegetic Valheim Web HUD listening exclusively to EventBus & player signals.
## Layout per CONTEXT.md Section 7:
## - Bottom-Left: Dynamic-width Health bar, auto-fade Stamina bar, conditional Eitr bar, 3 Food timers
## - Top-Left: 8-slot Hotbar (1-8)
## - Top-Right: Minimap panel (biome, wind arrow, day/weather, status effects, Forsaken Power)
## - Center-Screen: Reticle, bow draw tension bar, [E] prompt, Boss HP bar, Build/Sailing banners.

var _player: PlayerController
var _hp_bar: ProgressBar
var _hp_label: Label
var _stam_bar: ProgressBar
var _eitr_bar: ProgressBar
var _food_containers: Array[PanelContainer] = []
var _food_labels: Array[Label] = []
var _hotbar_panels: Array[PanelContainer] = []
var _hotbar_labels: Array[Label] = []
var _prompt_label: Label
var _biome_label: Label
var _clock_label: Label
var _wind_label: Label
var _status_label: Label
var _forsaken_label: Label
var _online_label: Label
var _boss_box: VBoxContainer
var _boss_name_label: Label
var _boss_bar: ProgressBar
var _build_banner: Label
var _sailing_banner: Label
var _bow_bar: ProgressBar
var _notif_box: VBoxContainer


func _ready() -> void:
	layer = 5
	_build_hud_tree()
	_connect_signals()


func bind_player(player: PlayerController) -> void:
	_player = player
	_player.inventory_component.inventory_changed.connect(_refresh_hotbar)
	_player.inventory_component.active_hotbar_changed.connect(_on_active_hotbar_changed)
	_player.combat_component.bow_charge_changed.connect(_on_bow_charge_changed)
	_refresh_hotbar()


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

	# --- TOP-LEFT: 8-Slot Hotbar ---
	var hotbar: HBoxContainer = HBoxContainer.new()
	hotbar.position = Vector2(18, 16)
	hotbar.add_theme_constant_override("separation", 6)
	hotbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hotbar)

	for i: int in range(8):
		var panel: PanelContainer = PanelContainer.new()
		panel.custom_minimum_size = Vector2(68, 56)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lbl: Label = Label.new()
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.text = "%d" % (i + 1)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(lbl)
		hotbar.add_child(panel)
		_hotbar_panels.append(panel)
		_hotbar_labels.append(lbl)

	# --- TOP-RIGHT: Minimap / Wind / Status / Forsaken Power ---
	var top_right: PanelContainer = PanelContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -245
	top_right.offset_top = 16
	top_right.offset_right = -16
	top_right.offset_bottom = 202
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_right)

	var tr_vbox: VBoxContainer = VBoxContainer.new()
	tr_vbox.add_theme_constant_override("separation", 4)
	tr_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right.add_child(tr_vbox)

	_biome_label = Label.new()
	_biome_label.text = "MEADOWS"
	_biome_label.add_theme_font_size_override("font_size", 16)
	_biome_label.modulate = Color(0.95, 0.88, 0.62)
	tr_vbox.add_child(_biome_label)

	_clock_label = Label.new()
	_clock_label.text = "Day 1  |  Clear"
	_clock_label.add_theme_font_size_override("font_size", 12)
	tr_vbox.add_child(_clock_label)

	_wind_label = Label.new()
	_wind_label.text = "Wind: NE (55%)"
	_wind_label.add_theme_font_size_override("font_size", 12)
	_wind_label.modulate = Color(0.70, 0.88, 1.0)
	tr_vbox.add_child(_wind_label)

	_status_label = Label.new()
	_status_label.text = "Status: Healthy"
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tr_vbox.add_child(_status_label)

	_forsaken_label = Label.new()
	_forsaken_label.text = "[F] Forsaken: None"
	_forsaken_label.add_theme_font_size_override("font_size", 12)
	_forsaken_label.modulate = Color(0.96, 0.76, 0.40)
	tr_vbox.add_child(_forsaken_label)

	_online_label = Label.new()
	_online_label.text = "Online: 1/10 (Single-Player)"
	_online_label.add_theme_font_size_override("font_size", 12)
	_online_label.modulate = Color(0.65, 0.94, 0.76)
	tr_vbox.add_child(_online_label)

	var map_hint: Label = Label.new()
	map_hint.text = "[M] Map  [Tab] Bag  [O] Players  [Enter] Chat"
	map_hint.add_theme_font_size_override("font_size", 11)
	map_hint.modulate = Color(0.75, 0.75, 0.78)
	tr_vbox.add_child(map_hint)

	# --- BOTTOM-LEFT: 3 Food Slots + Health / Stamina / Eitr Bars ---
	var bottom_left: VBoxContainer = VBoxContainer.new()
	bottom_left.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bottom_left.offset_left = 18
	bottom_left.offset_top = -155
	bottom_left.offset_right = 440
	bottom_left.offset_bottom = -16
	bottom_left.add_theme_constant_override("separation", 6)
	bottom_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom_left)

	var food_row: HBoxContainer = HBoxContainer.new()
	food_row.add_theme_constant_override("separation", 6)
	food_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_left.add_child(food_row)
	for i: int in range(3):
		var fp: PanelContainer = PanelContainer.new()
		fp.custom_minimum_size = Vector2(96, 40)
		fp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fl: Label = Label.new()
		fl.text = "Food %d" % (i + 1)
		fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fl.add_theme_font_size_override("font_size", 11)
		fp.add_child(fl)
		food_row.add_child(fp)
		_food_containers.append(fp)
		_food_labels.append(fl)

	_hp_bar = _make_vital_bar(Color(0.82, 0.16, 0.16), 160.0, 22.0)
	_hp_label = Label.new()
	_hp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.add_theme_font_size_override("font_size", 12)
	_hp_bar.add_child(_hp_label)
	bottom_left.add_child(_hp_bar)

	_stam_bar = _make_vital_bar(Color(0.92, 0.78, 0.18), 190.0, 16.0)
	bottom_left.add_child(_stam_bar)

	_eitr_bar = _make_vital_bar(Color(0.68, 0.25, 0.92), 160.0, 14.0)
	_eitr_bar.visible = false
	bottom_left.add_child(_eitr_bar)

	# --- CENTER-SCREEN: Reticle, Bow Tension, Prompt, Boss Bar, Build/Sail ---
	var reticle: ColorRect = ColorRect.new()
	reticle.set_anchors_preset(Control.PRESET_CENTER)
	reticle.offset_left = -3
	reticle.offset_top = -3
	reticle.offset_right = 3
	reticle.offset_bottom = 3
	reticle.color = Color(1.0, 1.0, 1.0, 0.8)
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(reticle)

	_bow_bar = _make_vital_bar(Color(0.95, 0.85, 0.35), 90.0, 8.0)
	_bow_bar.set_anchors_preset(Control.PRESET_CENTER)
	_bow_bar.offset_left = -45
	_bow_bar.offset_top = 18
	_bow_bar.offset_right = 45
	_bow_bar.offset_bottom = 26
	_bow_bar.visible = false
	root.add_child(_bow_bar)

	_prompt_label = Label.new()
	_prompt_label.set_anchors_preset(Control.PRESET_CENTER)
	_prompt_label.offset_left = -240
	_prompt_label.offset_top = 34
	_prompt_label.offset_right = 240
	_prompt_label.offset_bottom = 68
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 15)
	_prompt_label.modulate = Color(1.0, 0.96, 0.82)
	root.add_child(_prompt_label)

	_boss_box = VBoxContainer.new()
	_boss_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_box.offset_left = -220
	_boss_box.offset_top = 78
	_boss_box.offset_right = 220
	_boss_box.offset_bottom = 132
	_boss_box.visible = false
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_boss_box)

	_boss_name_label = Label.new()
	_boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name_label.add_theme_font_size_override("font_size", 18)
	_boss_name_label.modulate = Color(1.0, 0.42, 0.30)
	_boss_box.add_child(_boss_name_label)

	_boss_bar = _make_vital_bar(Color(0.86, 0.14, 0.14), 440.0, 20.0)
	_boss_box.add_child(_boss_bar)

	_build_banner = Label.new()
	_build_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_build_banner.offset_left = -280
	_build_banner.offset_top = -90
	_build_banner.offset_right = 280
	_build_banner.offset_bottom = -55
	_build_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_banner.add_theme_font_size_override("font_size", 14)
	_build_banner.visible = false
	root.add_child(_build_banner)

	_sailing_banner = Label.new()
	_sailing_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_sailing_banner.offset_left = -280
	_sailing_banner.offset_top = -130
	_sailing_banner.offset_right = 280
	_sailing_banner.offset_bottom = -92
	_sailing_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sailing_banner.add_theme_font_size_override("font_size", 15)
	_sailing_banner.modulate = Color(0.55, 0.90, 1.0)
	_sailing_banner.visible = false
	root.add_child(_sailing_banner)

	# --- NOTIFICATIONS FEED ---
	_notif_box = VBoxContainer.new()
	_notif_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_notif_box.offset_left = -260
	_notif_box.offset_top = 140
	_notif_box.offset_right = 260
	_notif_box.offset_bottom = 290
	_notif_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_notif_box)


func _make_vital_bar(fill_col: Color, width: float, height: float) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(width, height)
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb_bg: StyleBoxFlat = StyleBoxFlat.new()
	sb_bg.bg_color = Color(0.10, 0.10, 0.12, 0.78)
	sb_bg.set_corner_radius_all(3)
	var sb_fill: StyleBoxFlat = StyleBoxFlat.new()
	sb_fill.bg_color = fill_col
	sb_fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", sb_bg)
	bar.add_theme_stylebox_override("fill", sb_fill)
	return bar


func _on_vitals_changed(hp: float, max_hp: float, stam: float, max_stam: float, eitr: float, max_eitr: float) -> void:
	# Dynamic width scaling with max HP (Valheim hallmark)
	_hp_bar.custom_minimum_size.x = clampf(120.0 + max_hp * 1.4, 140.0, 410.0)
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_hp_label.text = "%d / %d HP" % [int(ceil(hp)), int(round(max_hp))]

	_stam_bar.custom_minimum_size.x = clampf(140.0 + max_stam * 1.1, 150.0, 390.0)
	_stam_bar.max_value = max_stam
	_stam_bar.value = stam
	_stam_bar.modulate.a = 0.42 if stam >= max_stam - 0.5 else 1.0

	_eitr_bar.visible = max_eitr > 0.0
	if _eitr_bar.visible:
		_eitr_bar.max_value = max_eitr
		_eitr_bar.value = eitr


func _on_foods_changed(food_slots: Array) -> void:
	for i: int in range(3):
		if i < food_slots.size():
			var f: Dictionary = food_slots[i]
			var mins: int = int(float(f["remaining"]) / 60.0)
			var secs: int = int(f["remaining"]) % 60
			_food_labels[i].text = "%s\n%d:%02d" % [String(f["name"]).left(12), mins, secs]
			_food_containers[i].modulate = Color(1.0, 0.75, 0.45) if bool(f["blinking"]) else Color.WHITE
		else:
			_food_labels[i].text = "Empty Slot"
			_food_containers[i].modulate = Color(0.6, 0.6, 0.6, 0.7)


func _on_status_effects_changed(effects: Dictionary) -> void:
	if effects.is_empty():
		_status_label.text = "Status: Clear"
		return
	var parts: PackedStringArray = PackedStringArray()
	for k: Variant in effects.keys():
		parts.append("%s (%ds)" % [String(k).replace("_", " ").capitalize(), int(effects[k])])
	_status_label.text = " | ".join(parts)


func _on_prompt_changed(prompt_text: String) -> void:
	_prompt_label.text = prompt_text


func _on_biome_changed(_biome_id: int, biome_name: String) -> void:
	_biome_label.text = biome_name.to_upper()


func _on_time_updated(day_num: int, norm_time: float, is_night: bool) -> void:
	var hour: int = int(norm_time * 24.0)
	_clock_label.text = "Day %d  |  %02d:00 (%s)  |  %s" % [day_num, hour, "Night" if is_night else "Day", WorldClock.get_weather_name()]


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


func _on_build_mode_changed(active: bool, piece_id: StringName, support_ratio: float, can_place: bool) -> void:
	_build_banner.visible = active
	if not active:
		return
	var p: BuildPieceData = ItemDatabase.get_build_piece(piece_id)
	var pname: String = p.display_name if p != null else String(piece_id)
	_build_banner.text = "BUILD: %s  |  Stability: %d%%  |  [LMB] Place  [RMB] Dismantle  [Q/R] Rotate  [B] Pieces" % [pname, int(support_ratio * 100.0)]
	_build_banner.modulate = Color(0.65, 0.96, 0.65) if can_place else Color(0.98, 0.45, 0.35)


func _on_sailing_changed(active: bool, ship_name: String, throttle: int, wind_angle_deg: float, speed_knots: float) -> void:
	_sailing_banner.visible = active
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
		return
	var boss: BossData = ItemDatabase.get_boss(power_id)
	var pname: String = boss.forsaken_power_name if boss != null else String(power_id)
	if active_rem > 0.0:
		_forsaken_label.text = "[F] %s ACTIVE (%ds)" % [pname, int(active_rem)]
	elif cd_rem > 0.0:
		_forsaken_label.text = "[F] %s CD (%dm%02ds)" % [pname, int(cd_rem / 60.0), int(cd_rem) % 60]
	else:
		_forsaken_label.text = "[F] %s READY" % pname


func _on_bow_charge_changed(charge_ratio: float, active: bool) -> void:
	_bow_bar.visible = active
	_bow_bar.max_value = 1.0
	_bow_bar.value = charge_ratio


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
			var dname: String = it.display_name if it != null else String(slot["id"])
			_hotbar_labels[i].text = "[%d]\n%s\nx%d" % [i + 1, dname.left(9), int(slot["amount"])]
		else:
			_hotbar_labels[i].text = "[%d]\n-" % (i + 1)
		_hotbar_panels[i].modulate = Color(1.0, 0.90, 0.45) if i == inv.active_hotbar_index else Color(0.85, 0.85, 0.88)


func _on_notification_posted(message: String, color: Color) -> void:
	var lbl: Label = Label.new()
	lbl.text = message
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.modulate = color
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notif_box.add_child(lbl)
	if _notif_box.get_child_count() > 5:
		_notif_box.get_child(0).queue_free()
	var tw: Tween = create_tween()
	tw.tween_interval(3.2)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.8)
	tw.tween_callback(lbl.queue_free)


func _on_peers_changed(_peers: Dictionary) -> void:
	_refresh_online_label()


func _on_net_status_changed(_status: String, _connected: bool) -> void:
	_refresh_online_label()


func _refresh_online_label() -> void:
	if _online_label == null:
		return
	var count: int = maxi(1, NetworkManager.connected_peers.size())
	if NetworkManager.is_multiplayer_active:
		_online_label.text = "Online: %d/%d | Room: %s" % [count, NetworkManager.MAX_PLAYERS, NetworkManager.room_code]
	else:
		_online_label.text = "Online: 1/%d (Single-Player)" % NetworkManager.MAX_PLAYERS
