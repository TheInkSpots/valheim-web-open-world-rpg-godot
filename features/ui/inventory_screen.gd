class_name InventoryScreen
extends CanvasLayer
## Valheim-inspired 3-column Inventory, Character Equipment (with live rotating 3D Viking preview),
## Crafting / Upgrades / Free Repair, 18-Skill Progression, Chest / Infinite Supply Drawer,
## PvP Toggle, Save World, Drag-and-Drop world-drop backdrop, and Floating Tooltip.

signal closed()

class DropBackdrop extends ColorRect:
	var owner_screen: InventoryScreen = null

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		return data is Dictionary and StringName((data as Dictionary).get("source_container", &"")) == &"bag"

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		if owner_screen != null and data is Dictionary:
			owner_screen.call(&"_handle_backdrop_drop", int((data as Dictionary).get("source_index", -1)))


var _player: PlayerController
var _backdrop: DropBackdrop
var _panel: PanelContainer
var _pvp_button: Button
var _save_status_label: Label

# Left: Character Equipment & Live 3D Preview
var _preview_viewport: SubViewport
var _preview_pivot: Node3D
var _preview_helm: MeshInstance3D
var _preview_cape: MeshInstance3D
var _preview_chest: MeshInstance3D
var _preview_weapon: MeshInstance3D
var _preview_shield: MeshInstance3D
var _preview_rig_adapter: VisualRigAdapter = null
var _equip_slots: Dictionary = {} # StringName -> ItemSlot
var _stats_footer: Label

# Center: 8x4 Bag Grid + Weight + Filters + Chest / Infinite Supply
var _weight_bar: ProgressBar
var _weight_lbl: Label
var _filter_mode: StringName = &"all"
var _filter_btns: Dictionary = {}
var _stack_chest_btn: Button
var _bag_slot_nodes: Array[ItemSlot] = []
var _chest_panel: PanelContainer
var _chest_title_lbl: Label
var _chest_grid: GridContainer

# Right: Station Crafting, Upgrades, Skills & Free Repair
var _station_lbl: Label
var _station_upgrade_btn: Button
var _right_tab: StringName = &"craft" # &"craft", &"upgrade", &"skills"
var _tab_btns: Dictionary = {}
var _list_vbox: VBoxContainer
var _detail_panel: PanelContainer
var _detail_lbl: Label
var _repair_btn: Button
var _action_btn: Button
var _selected_recipe: RecipeData = null
var _selected_upgrade_idx: int = -1
var _selected_upgrade_equip_slot: StringName = &""

# Floating Tooltip
var _tooltip: PanelContainer
var _tooltip_lbl: Label
var _tooltip_dur_bar: ProgressBar

# Active context (keep _station_filter field name for test compatibility)
var _station_filter: StringName = &""
var _station_title: String = ""
var _active_station_node: BuildPiece = null
var _active_station_level: int = 1
var _active_chest: Node = null
var _supply_title: String = ""
var _infinite_supply_items: Array[StringName] = []

const REPAIR_STATIONS: Array[StringName] = [&"workbench", &"forge", &"stonecutter", &"black_forge"]
const LEFT_EQUIP_TYPES: Array[StringName] = [&"HEAD", &"CHEST", &"LEGS", &"CAPE"]
const RIGHT_EQUIP_TYPES: Array[StringName] = [&"MAIN_HAND", &"OFF_HAND", &"ACCESSORY", &"AMMO"]


func _ready() -> void:
	layer = 12
	visible = false
	_build_ui()
	EventBus.language_changed.connect(_on_language_changed)
	EventBus.player_level_changed.connect(_on_player_level_changed)
	NetworkManager.chest_snapshot_received.connect(_on_chest_snapshot_received)
	visibility_changed.connect(_on_visibility_changed)


func _exit_tree() -> void:
	_detach_active_chest()
	if EventBus.language_changed.is_connected(_on_language_changed):
		EventBus.language_changed.disconnect(_on_language_changed)
	if EventBus.player_level_changed.is_connected(_on_player_level_changed):
		EventBus.player_level_changed.disconnect(_on_player_level_changed)
	if NetworkManager.chest_snapshot_received.is_connected(_on_chest_snapshot_received):
		NetworkManager.chest_snapshot_received.disconnect(_on_chest_snapshot_received)


func _on_player_level_changed(_lv: int, _xp: int, _need: int) -> void:
	if visible and _player != null and _panel != null:
		_refresh_equip_panel()


func _on_visibility_changed() -> void:
	if not visible and _active_chest != null:
		_detach_active_chest()


func _get_chest_uid(chest: Node) -> String:
	if chest == null or not is_instance_valid(chest):
		return ""
	if chest is BuildPiece:
		return (chest as BuildPiece).uid
	if chest is RuinLootChest:
		return (chest as RuinLootChest).chest_uid
	return ""


func _detach_active_chest() -> void:
	if _active_chest == null:
		return
	var cuid: String = _get_chest_uid(_active_chest)
	_active_chest = null
	if not cuid.is_empty() and not NetworkManager.is_world_authority():
		NetworkManager.request_close_chest(cuid)


func _on_language_changed(_locale: String) -> void:
	if _save_status_label != null:
		_save_status_label.text = tr("INV_FOOTER_HINT")
	if _pvp_button != null and _player != null:
		_pvp_button.text = tr("INV_PVP_ON") if _player.survival_stats.pvp_enabled else tr("INV_PVP_OFF")
	refresh()


func _item_label(it: ItemData, fallback_id: StringName = &"") -> String:
	if it != null:
		return LocaleManager.tr_key_or("ITEM_" + String(it.id).to_upper(), it.display_name)
	return LocaleManager.tr_key_or("ITEM_" + String(fallback_id).to_upper(), String(fallback_id))


func _station_label(sid: StringName) -> String:
	if sid == &"":
		return tr("INV_HAND_CRAFTING")
	return LocaleManager.tr_key_or("STATION_" + String(sid).to_upper(), String(sid).replace("_", " ").capitalize())


func _process(delta: float) -> void:
	if not visible:
		return
	if _preview_pivot != null:
		_preview_pivot.rotate_y(delta * 0.65)
	if _tooltip != null and _tooltip.visible:
		var vp_size: Vector2 = get_viewport().get_visible_rect().size
		var mp: Vector2 = get_viewport().get_mouse_position() + Vector2(16.0, 14.0)
		var ts: Vector2 = _tooltip.size
		mp.x = clampf(mp.x, 8.0, maxf(8.0, vp_size.x - ts.x - 8.0))
		mp.y = clampf(mp.y, 8.0, maxf(8.0, vp_size.y - ts.y - 8.0))
		_tooltip.position = mp


func _physics_process(_delta: float) -> void:
	if not visible or _active_station_node == null or _player == null:
		return
	if not is_instance_valid(_active_station_node):
		clear_station_context()
		return
	var max_dist: float = _active_station_node.interaction_range + 0.8
	if _player.global_position.distance_to(_active_station_node.global_position) > max_dist:
		clear_station_context()


func bind_player(player: PlayerController) -> void:
	_player = player
	_player.inventory_component.inventory_changed.connect(refresh)
	_player.inventory_component.equipment_changed.connect(refresh)
	_player.skill_component.skills_changed.connect(refresh)


func open_screen() -> void:
	clear_station_context(false)
	_detach_active_chest()
	_infinite_supply_items.clear()
	_right_tab = &"craft"
	visible = true
	refresh()


func open_with_station(station: BuildPiece, level: int) -> void:
	if station == null or station.piece_data == null:
		open_screen()
		return
	open_for_station(station.provides_station, station.piece_data.display_name, station, level)


func open_for_station(station_id: StringName, station_name: String, station_node: BuildPiece = null, station_level: int = 1) -> void:
	_station_filter = station_id
	_station_title = station_name
	_active_station_node = station_node
	_active_station_level = maxi(1, station_level)
	_detach_active_chest()
	_infinite_supply_items.clear()
	_selected_recipe = null
	_selected_upgrade_idx = -1
	_selected_upgrade_equip_slot = &""
	_right_tab = &"craft"
	visible = true
	refresh()


func open_chest(chest_piece: Node) -> void:
	clear_station_context(false)
	_detach_active_chest()
	_active_chest = chest_piece
	_infinite_supply_items.clear()
	if not NetworkManager.is_world_authority():
		var cuid: String = _get_chest_uid(chest_piece)
		if not cuid.is_empty():
			NetworkManager.request_open_chest(cuid)
	visible = true
	refresh()


func open_infinite_supply_chest(title: String, item_ids: Array[StringName]) -> void:
	clear_station_context(false)
	_detach_active_chest()
	_supply_title = title
	_infinite_supply_items = item_ids.duplicate()
	visible = true
	refresh()


func clear_station_context(do_refresh: bool = true) -> void:
	_station_filter = &""
	_station_title = ""
	_active_station_node = null
	_active_station_level = 1
	_selected_recipe = null
	_selected_upgrade_idx = -1
	_selected_upgrade_equip_slot = &""
	if do_refresh and visible:
		refresh()


func close_screen() -> void:
	clear_station_context(false)
	_detach_active_chest()
	_infinite_supply_items.clear()
	if _tooltip != null:
		_tooltip.visible = false
	visible = false
	closed.emit()


func refresh() -> void:
	if not visible or _player == null or _panel == null:
		return
	_refresh_equip_panel()
	_refresh_bag_panel()
	_refresh_chest_panel()
	_refresh_right_panel()
	_refresh_repair_button()
	_pvp_button.text = tr("INV_PVP_ON") if _player.survival_stats.pvp_enabled else tr("INV_PVP_OFF")
	_pvp_button.modulate = Color(1.0, 0.45, 0.38) if _player.survival_stats.pvp_enabled else Color(0.75, 0.94, 0.78)


func _build_ui() -> void:
	_backdrop = DropBackdrop.new()
	_backdrop.owner_screen = self
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.03, 0.04, 0.07, 0.72)
	add_child(_backdrop)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -580
	_panel.offset_top = -310
	_panel.offset_right = 580
	_panel.offset_bottom = 310
	_panel.add_theme_stylebox_override("panel", _make_style(Color(0.09, 0.07, 0.05, 0.94), Color(0.66, 0.50, 0.28, 0.88), 8, 12, 2))
	_backdrop.add_child(_panel)

	var main_vb: VBoxContainer = VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 8)
	_panel.add_child(main_vb)

	# --- Header Row ---
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	main_vb.add_child(header)

	var title: Label = Label.new()
	title.text = "INV_TITLE"
	title.add_theme_font_size_override("font_size", 16)
	title.modulate = Color(0.96, 0.84, 0.54)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	_pvp_button = Button.new()
	_pvp_button.text = tr("INV_PVP_OFF")
	_pvp_button.pressed.connect(_on_pvp_pressed)
	header.add_child(_pvp_button)

	var save_btn: Button = Button.new()
	save_btn.text = "INV_SAVE_WORLD"
	save_btn.pressed.connect(_on_save_pressed)
	header.add_child(save_btn)

	var close_btn: Button = Button.new()
	close_btn.text = "INV_CLOSE"
	close_btn.pressed.connect(close_screen)
	header.add_child(close_btn)

	# --- 3-Column Body ---
	var cols: HBoxContainer = HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	main_vb.add_child(cols)

	cols.add_child(_build_character_equip_column())
	cols.add_child(_build_bag_column())
	cols.add_child(_build_crafting_column())

	# --- Footer ---
	_save_status_label = Label.new()
	_save_status_label.add_theme_font_size_override("font_size", 11)
	_save_status_label.modulate = Color(0.70, 0.90, 0.70)
	_save_status_label.text = tr("INV_FOOTER_HINT")
	main_vb.add_child(_save_status_label)

	_build_tooltip()


func _build_character_equip_column() -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.custom_minimum_size = Vector2(248, 0)
	pc.add_theme_stylebox_override("panel", _make_style(Color(0.11, 0.08, 0.06, 0.92), Color(0.58, 0.44, 0.26, 0.80), 6, 8, 1))

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	pc.add_child(vb)

	var hdr: Label = Label.new()
	hdr.text = "INV_CHAR_GEAR"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 12)
	hdr.modulate = Color(0.96, 0.84, 0.54)
	vb.add_child(hdr)

	var mid_hb: HBoxContainer = HBoxContainer.new()
	mid_hb.add_theme_constant_override("separation", 4)
	mid_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(mid_hb)

	var left_eq: VBoxContainer = VBoxContainer.new()
	left_eq.add_theme_constant_override("separation", 5)
	mid_hb.add_child(left_eq)
	for st: StringName in LEFT_EQUIP_TYPES:
		var slot: ItemSlot = _create_slot(&"equip", InventoryComponent.EQUIP_SLOT_TYPES.find(st), st, 0)
		_equip_slots[st] = slot
		left_eq.add_child(slot)

	var vp_box: PanelContainer = PanelContainer.new()
	vp_box.custom_minimum_size = Vector2(116, 236)
	vp_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vp_box.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.05, 0.04, 0.96), Color(0.56, 0.42, 0.24, 0.80), 5, 2, 1))
	mid_hb.add_child(vp_box)

	var svc: SubViewportContainer = SubViewportContainer.new()
	svc.stretch = true
	svc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp_box.add_child(svc)

	_preview_viewport = SubViewport.new()
	_preview_viewport.size = Vector2i(112, 224)
	_preview_viewport.own_world_3d = true
	_preview_viewport.transparent_bg = true
	_preview_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	svc.add_child(_preview_viewport)
	_populate_preview_viking()

	var right_eq: VBoxContainer = VBoxContainer.new()
	right_eq.add_theme_constant_override("separation", 5)
	mid_hb.add_child(right_eq)
	for st: StringName in RIGHT_EQUIP_TYPES:
		var slot: ItemSlot = _create_slot(&"equip", InventoryComponent.EQUIP_SLOT_TYPES.find(st), st, 0)
		_equip_slots[st] = slot
		right_eq.add_child(slot)

	_stats_footer = Label.new()
	_stats_footer.add_theme_font_size_override("font_size", 11)
	_stats_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_footer.modulate = Color(0.84, 0.90, 0.94)
	vb.add_child(_stats_footer)

	return pc


func _populate_preview_viking() -> void:
	var cam: Camera3D = Camera3D.new()
	cam.fov = 38.0
	_preview_viewport.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 1.05, 3.2), Vector3(0.0, 0.95, 0.0), Vector3.UP)

	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-30.0, 28.0, 0.0)
	light.shadow_enabled = false
	light.light_energy = 1.6
	_preview_viewport.add_child(light)

	_preview_pivot = Node3D.new()
	_preview_viewport.add_child(_preview_pivot)

	var legs: MeshInstance3D = MeshInstance3D.new()
	var lm: BoxMesh = BoxMesh.new()
	lm.size = Vector3(0.46, 0.72, 0.28)
	legs.mesh = lm
	legs.position = Vector3(0.0, 0.36, 0.0)
	legs.material_override = _flat_mat(Color(0.28, 0.22, 0.16))
	_preview_pivot.add_child(legs)

	_preview_chest = MeshInstance3D.new()
	var cm: BoxMesh = BoxMesh.new()
	cm.size = Vector3(0.60, 0.66, 0.34)
	_preview_chest.mesh = cm
	_preview_chest.position = Vector3(0.0, 1.02, 0.0)
	_preview_chest.material_override = _flat_mat(Color(0.48, 0.34, 0.22))
	_preview_pivot.add_child(_preview_chest)

	var head: MeshInstance3D = MeshInstance3D.new()
	var hm: SphereMesh = SphereMesh.new()
	hm.radius = 0.22
	hm.height = 0.44
	head.mesh = hm
	head.position = Vector3(0.0, 1.56, 0.0)
	head.material_override = _flat_mat(Color(0.88, 0.72, 0.56))
	_preview_pivot.add_child(head)

	_preview_helm = MeshInstance3D.new()
	var helm_m: SphereMesh = SphereMesh.new()
	helm_m.radius = 0.245
	helm_m.height = 0.28
	_preview_helm.mesh = helm_m
	_preview_helm.position = Vector3(0.0, 1.66, 0.0)
	_preview_helm.material_override = _flat_mat(Color(0.62, 0.66, 0.72))
	_preview_helm.visible = false
	_preview_pivot.add_child(_preview_helm)

	_preview_cape = MeshInstance3D.new()
	var cape_m: BoxMesh = BoxMesh.new()
	cape_m.size = Vector3(0.56, 0.85, 0.08)
	_preview_cape.mesh = cape_m
	_preview_cape.position = Vector3(0.0, 0.90, -0.22)
	_preview_cape.material_override = _flat_mat(Color(0.45, 0.18, 0.16))
	_preview_cape.visible = false
	_preview_pivot.add_child(_preview_cape)

	_preview_weapon = MeshInstance3D.new()
	var wm: BoxMesh = BoxMesh.new()
	wm.size = Vector3(0.10, 0.95, 0.10)
	_preview_weapon.mesh = wm
	_preview_weapon.position = Vector3(0.44, 1.08, 0.20)
	_preview_weapon.rotation_degrees = Vector3(22.0, 0.0, -14.0)
	_preview_weapon.material_override = _flat_mat(Color(0.72, 0.76, 0.80))
	_preview_weapon.visible = false
	_preview_pivot.add_child(_preview_weapon)

	_preview_shield = MeshInstance3D.new()
	var sm: CylinderMesh = CylinderMesh.new()
	sm.top_radius = 0.30
	sm.bottom_radius = 0.30
	sm.height = 0.06
	_preview_shield.mesh = sm
	_preview_shield.position = Vector3(-0.42, 0.98, 0.22)
	_preview_shield.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_preview_shield.material_override = _flat_mat(Color(0.58, 0.38, 0.20))
	_preview_shield.visible = false
	_preview_pivot.add_child(_preview_shield)

	if ResourceLoader.exists("res://assets/models/characters/viking.glb"):
		var proc_wrap: Node3D = Node3D.new()
		var children: Array[Node] = []
		for ch: Node in _preview_pivot.get_children():
			children.append(ch)
		_preview_pivot.add_child(proc_wrap)
		for ch: Node in children:
			_preview_pivot.remove_child(ch)
			proc_wrap.add_child(ch)
		_preview_rig_adapter = VisualRigAdapter.new()
		_preview_rig_adapter.name = "PreviewRigAdapter"
		_preview_rig_adapter.configure("res://assets/models/characters/viking.glb", proc_wrap, false, Color.WHITE, true)
		_preview_pivot.add_child(_preview_rig_adapter)


func _build_bag_column() -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.custom_minimum_size = Vector2(476, 0)
	pc.add_theme_stylebox_override("panel", _make_style(Color(0.11, 0.08, 0.06, 0.92), Color(0.58, 0.44, 0.26, 0.80), 6, 8, 1))

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	pc.add_child(vb)

	# Weight bar row
	var wt_hb: HBoxContainer = HBoxContainer.new()
	wt_hb.add_theme_constant_override("separation", 8)
	vb.add_child(wt_hb)

	_weight_lbl = Label.new()
	_weight_lbl.add_theme_font_size_override("font_size", 11)
	_weight_lbl.text = "Weight: 0 / 300"
	wt_hb.add_child(_weight_lbl)

	_weight_bar = ProgressBar.new()
	_weight_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weight_bar.custom_minimum_size = Vector2(0, 14)
	_weight_bar.show_percentage = false
	_weight_bar.max_value = 300.0
	wt_hb.add_child(_weight_bar)

	# Controls row: Filter pills + Sort + Stack->Chest
	var ctrl_hb: HBoxContainer = HBoxContainer.new()
	ctrl_hb.add_theme_constant_override("separation", 4)
	vb.add_child(ctrl_hb)

	for pair: Array in [[&"all", "INV_FILTER_ALL"], [&"gear", "INV_FILTER_GEAR"], [&"food", "INV_FILTER_FOOD"], [&"mats", "INV_FILTER_MATS"]]:
		var key: StringName = pair[0] as StringName
		var btn: Button = Button.new()
		btn.text = String(pair[1])
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(func() -> void:
			_filter_mode = key
			refresh()
		)
		_filter_btns[key] = btn
		ctrl_hb.add_child(btn)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_hb.add_child(spacer)

	var sort_btn: Button = Button.new()
	sort_btn.text = "INV_SORT"
	sort_btn.add_theme_font_size_override("font_size", 11)
	sort_btn.pressed.connect(func() -> void:
		if _player != null:
			_player.inventory_component.sort_bag()
	)
	ctrl_hb.add_child(sort_btn)

	_stack_chest_btn = Button.new()
	_stack_chest_btn.text = "INV_STACK_CHEST"
	_stack_chest_btn.add_theme_font_size_override("font_size", 11)
	_stack_chest_btn.visible = false
	_stack_chest_btn.pressed.connect(_on_stack_all_to_chest)
	ctrl_hb.add_child(_stack_chest_btn)

	var bag_hdr: Label = Label.new()
	bag_hdr.text = "INV_BAG_HDR"
	bag_hdr.add_theme_font_size_override("font_size", 10)
	bag_hdr.modulate = Color(0.76, 0.80, 0.86)
	vb.add_child(bag_hdr)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	vb.add_child(grid)

	_bag_slot_nodes.clear()
	for i: int in range(InventoryComponent.TOTAL_SLOTS):
		var slot: ItemSlot = _create_slot(&"bag", i, &"", i + 1 if i < InventoryComponent.HOTBAR_SIZE else 0)
		_bag_slot_nodes.append(slot)
		grid.add_child(slot)

	# Optional Open Chest / Infinite Supply Panel
	_chest_panel = PanelContainer.new()
	_chest_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chest_panel.visible = false
	_chest_panel.add_theme_stylebox_override("panel", _make_style(Color(0.09, 0.07, 0.05, 0.94), Color(0.70, 0.56, 0.30, 0.82), 5, 6, 1))
	vb.add_child(_chest_panel)

	var cvb: VBoxContainer = VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 4)
	_chest_panel.add_child(cvb)

	_chest_title_lbl = Label.new()
	_chest_title_lbl.add_theme_font_size_override("font_size", 11)
	_chest_title_lbl.modulate = Color(0.98, 0.84, 0.46)
	cvb.add_child(_chest_title_lbl)

	var cscroll: ScrollContainer = ScrollContainer.new()
	cscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cvb.add_child(cscroll)

	_chest_grid = GridContainer.new()
	_chest_grid.columns = 4
	_chest_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chest_grid.add_theme_constant_override("h_separation", 4)
	_chest_grid.add_theme_constant_override("v_separation", 4)
	cscroll.add_child(_chest_grid)

	return pc


func _build_crafting_column() -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_theme_stylebox_override("panel", _make_style(Color(0.11, 0.08, 0.06, 0.92), Color(0.58, 0.44, 0.26, 0.80), 6, 8, 1))

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	pc.add_child(vb)

	var st_hdr: HBoxContainer = HBoxContainer.new()
	st_hdr.add_theme_constant_override("separation", 6)
	vb.add_child(st_hdr)

	_station_lbl = Label.new()
	_station_lbl.text = tr("INV_HAND_CRAFTING")
	_station_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_station_lbl.add_theme_font_size_override("font_size", 13)
	_station_lbl.modulate = Color(0.98, 0.84, 0.46)
	st_hdr.add_child(_station_lbl)

	_station_upgrade_btn = Button.new()
	_station_upgrade_btn.visible = false
	_station_upgrade_btn.custom_minimum_size = Vector2(118, 24)
	_station_upgrade_btn.add_theme_font_size_override("font_size", 10)
	_station_upgrade_btn.pressed.connect(_on_station_upgrade_pressed)
	st_hdr.add_child(_station_upgrade_btn)

	var tabs_hb: HBoxContainer = HBoxContainer.new()
	tabs_hb.add_theme_constant_override("separation", 4)
	vb.add_child(tabs_hb)
	for pair: Array in [[&"craft", "INV_TAB_CRAFT"], [&"upgrade", "INV_TAB_UPGRADE"], [&"skills", "INV_TAB_SKILLS"]]:
		var key: StringName = pair[0] as StringName
		var btn: Button = Button.new()
		btn.text = String(pair[1])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void:
			_right_tab = key
			refresh()
		)
		_tab_btns[key] = btn
		tabs_hb.add_child(btn)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 3)
	scroll.add_child(_list_vbox)

	_detail_panel = PanelContainer.new()
	_detail_panel.custom_minimum_size = Vector2(0, 74)
	_detail_panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.05, 0.04, 0.92), Color(0.52, 0.40, 0.24, 0.76), 5, 6, 1))
	vb.add_child(_detail_panel)

	_detail_lbl = Label.new()
	_detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_lbl.add_theme_font_size_override("font_size", 11)
	_detail_lbl.text = tr("INV_DETAIL_SELECT")
	_detail_panel.add_child(_detail_lbl)

	var act_hb: HBoxContainer = HBoxContainer.new()
	act_hb.add_theme_constant_override("separation", 8)
	vb.add_child(act_hb)

	_repair_btn = Button.new()
	_repair_btn.text = tr("INV_REPAIR_FMT") % 0
	_repair_btn.custom_minimum_size = Vector2(124, 34)
	_repair_btn.visible = false
	_repair_btn.pressed.connect(_on_repair_pressed)
	act_hb.add_child(_repair_btn)

	_action_btn = Button.new()
	_action_btn.text = tr("INV_CRAFT_BTN")
	_action_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_action_btn.custom_minimum_size = Vector2(0, 34)
	_action_btn.pressed.connect(_on_primary_action_pressed)
	act_hb.add_child(_action_btn)

	return pc


func _build_tooltip() -> void:
	_tooltip = PanelContainer.new()
	_tooltip.visible = false
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.z_index = 40
	_tooltip.custom_minimum_size = Vector2(210, 0)
	_tooltip.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.07, 0.10, 0.97), Color(0.84, 0.68, 0.34, 0.95), 6, 8, 2))
	add_child(_tooltip)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.add_child(vb)

	_tooltip_lbl = Label.new()
	_tooltip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_lbl.add_theme_font_size_override("font_size", 11)
	_tooltip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_tooltip_lbl)

	_tooltip_dur_bar = ProgressBar.new()
	_tooltip_dur_bar.custom_minimum_size = Vector2(0, 5)
	_tooltip_dur_bar.show_percentage = false
	_tooltip_dur_bar.max_value = 1.0
	_tooltip_dur_bar.visible = false
	_tooltip_dur_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_tooltip_dur_bar)


func _create_slot(cid: StringName, idx: int, eq_type: StringName, hk: int) -> ItemSlot:
	var slot: ItemSlot = ItemSlot.new()
	slot.container_id = cid
	slot.slot_index = idx
	slot.accepted_equip_slot = eq_type
	slot.hotbar_key = hk
	slot.slot_dropped.connect(_on_slot_dropped)
	slot.slot_action.connect(_on_slot_action)
	slot.slot_hovered.connect(_on_slot_hovered)
	slot.slot_unhovered.connect(_on_slot_unhovered)
	return slot


func _refresh_equip_panel() -> void:
	var inv: InventoryComponent = _player.inventory_component
	for st_var: Variant in _equip_slots.keys():
		var st: StringName = st_var as StringName
		var slot_node: ItemSlot = _equip_slots[st]
		var eq_v: Variant = inv.get_equipped_slot_dict(st)
		if eq_v is Dictionary:
			var sd: Dictionary = eq_v as Dictionary
			var iid: StringName = StringName(sd["id"])
			slot_node.set_slot_content(ItemDatabase.get_item(iid), sd)
		else:
			slot_node.set_slot_content(null, {}, "·")

	# Update 3D preview visibility & tint
	_preview_helm.visible = inv.equipped_helm != &""
	_preview_cape.visible = inv.equipped_cape != &""
	_preview_weapon.visible = inv.equipped_weapon != &""
	_preview_shield.visible = inv.equipped_shield != &""
	var chest_it: ItemData = ItemDatabase.get_item(inv.equipped_chest)
	_preview_chest.material_override = _flat_mat(chest_it.icon_color if chest_it != null else Color(0.48, 0.34, 0.22))
	var cape_it: ItemData = ItemDatabase.get_item(inv.equipped_cape)
	if cape_it != null:
		_preview_cape.material_override = _flat_mat(cape_it.icon_color)
	VisualRigAdapter.sync_player_equipment(_preview_rig_adapter, inv)

	var max_w: float = InventoryComponent.BASE_CARRY_WEIGHT + _player.survival_stats.get_extra_carry_weight()
	var res_list: PackedStringArray = PackedStringArray()
	if inv.has_frost_resist_gear():
		res_list.append(tr("INV_RES_FROST"))
	if _player.survival_stats.active_effects.has(&"poison_resist"):
		res_list.append(tr("INV_RES_POISON"))
	var move_pct: int = 80 if inv.is_encumbered(_player.survival_stats.get_extra_carry_weight()) else 100
	var stats_line: String = tr("INV_LEVEL_STATS_FMT") % [
		_player.survival_stats.character_level,
		_player.survival_stats.character_xp,
		_player.survival_stats.get_xp_to_next_level(),
		_player.skill_component.skill_points,
	]
	_stats_footer.text = "%s\n%s" % [stats_line, tr("INV_STATS_FMT") % [
		inv.get_total_armor(),
		move_pct,
		inv.get_total_weight(),
		max_w,
		_player.survival_stats.comfort_level,
		", ".join(res_list) if not res_list.is_empty() else tr("INV_RES_NONE"),
	]]


func _refresh_bag_panel() -> void:
	var inv: InventoryComponent = _player.inventory_component
	var cur_w: float = inv.get_total_weight()
	var max_w: float = InventoryComponent.BASE_CARRY_WEIGHT + _player.survival_stats.get_extra_carry_weight()
	_weight_lbl.text = tr("INV_WEIGHT_FMT") % [cur_w, max_w]
	_weight_bar.max_value = max_w
	_weight_bar.value = minf(cur_w, max_w)
	_weight_bar.modulate = Color(0.95, 0.32, 0.26) if cur_w > max_w else (Color(0.96, 0.80, 0.28) if cur_w > max_w * 0.8 else Color(0.45, 0.88, 0.52))

	for k_var: Variant in _filter_btns.keys():
		var k: StringName = k_var as StringName
		(_filter_btns[k] as Button).modulate = Color(1.0, 0.88, 0.45) if k == _filter_mode else Color.WHITE

	_stack_chest_btn.visible = _active_chest != null and is_instance_valid(_active_chest)

	for i: int in range(InventoryComponent.TOTAL_SLOTS):
		var snode: ItemSlot = _bag_slot_nodes[i]
		var slot: Variant = inv.slots[i]
		if slot is Dictionary:
			var sd: Dictionary = slot as Dictionary
			var it: ItemData = ItemDatabase.get_item(StringName(sd["id"]))
			snode.set_slot_content(it, sd)
			snode.modulate = Color.WHITE if _matches_filter(it) else Color(1.0, 1.0, 1.0, 0.24)
		else:
			snode.set_slot_content(null, {})
			snode.modulate = Color.WHITE


func _matches_filter(it: ItemData) -> bool:
	if it == null or _filter_mode == &"all":
		return true
	match _filter_mode:
		&"gear":
			return it.is_equippable()
		&"food":
			return it.category == ItemData.Category.FOOD or it.category == ItemData.Category.CONSUMABLE
		&"mats":
			return it.category == ItemData.Category.MATERIAL or it.category == ItemData.Category.TROPHY or it.category == ItemData.Category.BOSS_KEY
	return true


func _refresh_chest_panel() -> void:
	for ch: Node in _chest_grid.get_children():
		_chest_grid.remove_child(ch)
		ch.queue_free()

	if not _infinite_supply_items.is_empty():
		_chest_panel.visible = true
		_chest_grid.columns = 4
		_chest_title_lbl.text = tr("INV_SUPPLY_TITLE_FMT") % _supply_title
		for iid: StringName in _infinite_supply_items:
			var it: ItemData = ItemDatabase.get_item(iid)
			if it == null:
				continue
			var btn: Button = Button.new()
			btn.add_theme_font_size_override("font_size", 10)
			btn.icon = ItemIconLibrary.get_icon(it)
			btn.expand_icon = true
			var give_amt: int = 1 if it.is_equippable() else mini(it.max_stack, 25)
			btn.text = "%s x%d" % [_item_label(it, iid).left(9), give_amt]
			btn.pressed.connect(func() -> void:
				if _player != null:
					_player.give_item(iid, give_amt)
					ProceduralAudio.play_sfx(&"pickup", -10.0)
			)
			_chest_grid.add_child(btn)
		return

	if _active_chest != null and is_instance_valid(_active_chest):
		_chest_panel.visible = true
		var cap: int = BuildPiece.MAX_CHEST_SLOTS
		if _active_chest is BuildPiece:
			cap = (_active_chest as BuildPiece).get_chest_capacity()
		elif _active_chest is RuinLootChest:
			cap = RuinLootChest.MAX_CHEST_SLOTS
		_chest_grid.columns = 6 if cap > 10 else 5
		var slot_sz: Vector2 = Vector2(50, 50) if cap > 10 else Vector2(56, 56)
		var items: Array = _active_chest.get(&"chest_items") as Array
		if items == null:
			items = []
		_chest_title_lbl.text = tr("INV_CHEST_TITLE_FMT") % [items.size(), cap]
		for i: int in range(cap):
			var slot: ItemSlot = ItemSlot.new()
			slot.container_id = &"chest"
			slot.slot_index = i
			slot.custom_minimum_size = slot_sz
			if i < items.size() and items[i] is Dictionary:
				var entry: Dictionary = items[i] as Dictionary
				var iid: StringName = StringName(entry["id"])
				var it: ItemData = ItemDatabase.get_item(iid)
				slot.set_slot_content(it, entry)
				slot.tooltip_text = "%s x%d — Click / Drag to Inventory" % [_item_label(it, iid), int(entry["amount"])]
			else:
				slot.set_slot_content(null, {})
				slot.tooltip_text = "Empty Chest Slot — Drag or Shift+Click from Inventory"
			slot.slot_dropped.connect(_on_slot_dropped)
			slot.slot_action.connect(_on_slot_action)
			slot.slot_hovered.connect(_on_slot_hovered)
			slot.slot_unhovered.connect(_on_slot_unhovered)
			_chest_grid.add_child(slot)
		return

	_chest_panel.visible = false


func _refresh_right_panel() -> void:
	if _station_filter != &"":
		if _active_station_node != null and is_instance_valid(_active_station_node):
			_active_station_level = _active_station_node.get_effective_station_level()
		_station_lbl.text = tr("INV_STATION_LV_FMT") % [_station_label(_station_filter).to_upper(), _active_station_level]
	else:
		_station_lbl.text = tr("INV_HAND_CRAFTING")

	if _station_upgrade_btn != null:
		var show_upg: bool = _active_station_node != null and is_instance_valid(_active_station_node) and _station_filter != &""
		_station_upgrade_btn.visible = show_upg
		if show_upg:
			var check: Dictionary = _active_station_node.can_upgrade_station(_player.inventory_component)
			var cost: Dictionary = check["cost"] as Dictionary
			if _active_station_level >= BuildPiece.MAX_STATION_LEVEL or _active_station_node.direct_station_level >= BuildPiece.MAX_STATION_LEVEL:
				_station_upgrade_btn.text = tr("INV_STATION_MAX")
				_station_upgrade_btn.disabled = true
				_station_upgrade_btn.tooltip_text = tr("INV_STATION_MAX")
			else:
				_station_upgrade_btn.text = tr("INV_UPGRADE_STATION_FMT") % int(check["next_level"])
				_station_upgrade_btn.disabled = not bool(check["ok"])
				var cost_parts: PackedStringArray = PackedStringArray()
				for mk_var: Variant in cost.keys():
					var mid: StringName = StringName(mk_var)
					var need: int = int(cost[mk_var])
					var have: int = _player.inventory_component.get_item_count(mid)
					cost_parts.append("%s %d/%d" % [_item_label(ItemDatabase.get_item(mid), mid), have, need])
				_station_upgrade_btn.tooltip_text = ", ".join(cost_parts)

	for k_var: Variant in _tab_btns.keys():
		var k: StringName = k_var as StringName
		var tb: Button = _tab_btns[k] as Button
		tb.modulate = Color(1.0, 0.88, 0.45) if k == _right_tab else Color.WHITE
		if k == &"skills":
			var sp: int = _player.skill_component.skill_points
			tb.text = (tr("INV_TAB_SKILLS_SP_FMT") % sp) if sp > 0 else tr("INV_TAB_SKILLS")

	if _tooltip != null:
		_tooltip.visible = false
	for ch: Node in _list_vbox.get_children():
		_list_vbox.remove_child(ch)
		ch.queue_free()

	if _right_tab == &"craft":
		_build_craft_tab()
	elif _right_tab == &"upgrade":
		_build_upgrade_tab()
	else:
		_build_skills_tab()


func _build_craft_tab() -> void:
	var inv: InventoryComponent = _player.inventory_component
	var stations: Array[StringName] = _player.get_nearby_crafting_stations()
	if _station_filter != &"" and not stations.has(_station_filter):
		stations.append(_station_filter)

	var matching: Array[RecipeData] = []
	for rec: RecipeData in ItemDatabase.recipes:
		if rec.required_station != _station_filter:
			continue
		if _station_filter == &"" and not inv.discovered_recipes.has(rec.id):
			# Always keep starter hand recipes visible so new players are never stuck
			if not (rec.result_item_id in [&"hammer", &"stone_axe", &"stone_pickaxe", &"club", &"torch"]):
				continue
		matching.append(rec)

	matching.sort_custom(func(a: RecipeData, b: RecipeData) -> bool:
		var ca: bool = inv.can_craft(a, stations, _active_station_level)
		var cb: bool = inv.can_craft(b, stations, _active_station_level)
		if ca != cb:
			return ca
		return a.required_level < b.required_level
	)

	if _selected_recipe == null and not matching.is_empty():
		_selected_recipe = matching[0]

	for rec: RecipeData in matching:
		var res: ItemData = ItemDatabase.get_item(rec.result_item_id)
		if res == null:
			continue
		var can_do: bool = inv.can_craft(rec, stations, _active_station_level)
		var level_locked: bool = rec.required_station != &"" and _active_station_level < rec.required_level and not GameConfig.nocost
		var btn: Button = Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 11)
		btn.icon = ItemIconLibrary.get_icon(res)
		btn.expand_icon = true
		var badge: String = (tr("INV_LV_REQ_FMT") % rec.required_level) if level_locked else ""
		btn.text = "%s x%d%s" % [_item_label(res, rec.result_item_id), rec.result_amount, badge]
		if level_locked:
			btn.modulate = Color(0.96, 0.72, 0.34, 0.72)
		elif not can_do:
			btn.modulate = Color(0.75, 0.78, 0.84, 0.75)
		else:
			btn.modulate = Color(0.84, 1.0, 0.84)
		if _selected_recipe == rec:
			btn.text = "> " + btn.text
		btn.pressed.connect(func() -> void:
			_selected_recipe = rec
			refresh()
		)
		btn.mouse_entered.connect(_on_recipe_hovered.bind(rec, res))
		btn.mouse_exited.connect(_on_slot_unhovered)
		_list_vbox.add_child(btn)

	_detail_panel.visible = true
	_action_btn.visible = true
	_action_btn.text = tr("INV_CRAFT_BTN")
	if _selected_recipe == null:
		_detail_lbl.text = tr("INV_CRAFT_EMPTY")
		_action_btn.disabled = true
		return
	var r_it: ItemData = ItemDatabase.get_item(_selected_recipe.result_item_id)
	var lines: PackedStringArray = PackedStringArray()
	lines.append(tr("INV_RECIPE_HDR_FMT") % [_item_label(r_it, _selected_recipe.result_item_id), _selected_recipe.result_amount, _selected_recipe.required_level])
	for mk: StringName in _selected_recipe.ingredients.keys():
		var need: int = int(_selected_recipe.ingredients[mk])
		var have: int = inv.get_item_count(mk)
		var mi: ItemData = ItemDatabase.get_item(mk)
		var mark: String = "[OK]" if (have >= need or GameConfig.nocost) else "[X]"
		lines.append(" %s %s: %d / %d" % [mark, _item_label(mi, mk), have, need])
	_detail_lbl.text = "\n".join(lines)
	_action_btn.disabled = not inv.can_craft(_selected_recipe, stations, _active_station_level)


func _build_upgrade_tab() -> void:
	var inv: InventoryComponent = _player.inventory_component
	var entries: Array[Dictionary] = []
	for st: StringName in InventoryComponent.EQUIP_SLOT_TYPES:
		var ev: Variant = inv.get_equipped_slot_dict(st)
		if ev is Dictionary:
			var esd: Dictionary = ev as Dictionary
			var eit: ItemData = ItemDatabase.get_item(StringName(esd["id"]))
			if eit != null and eit.max_durability > 0.0 and (_station_filter == &"" or eit.repair_station == _station_filter):
				entries.append({"equip_slot": st, "bag_idx": -1, "dict": esd, "item": eit})
	for i: int in range(InventoryComponent.TOTAL_SLOTS):
		if inv.slots[i] == null:
			continue
		var sd: Dictionary = inv.slots[i] as Dictionary
		var it: ItemData = ItemDatabase.get_item(StringName(sd["id"]))
		if it != null and it.max_durability > 0.0 and (_station_filter == &"" or it.repair_station == _station_filter):
			entries.append({"equip_slot": &"", "bag_idx": i, "dict": sd, "item": it})

	if _selected_upgrade_equip_slot == &"" and _selected_upgrade_idx < 0 and not entries.is_empty():
		_selected_upgrade_equip_slot = entries[0]["equip_slot"] as StringName
		_selected_upgrade_idx = int(entries[0]["bag_idx"])

	var sel_entry: Dictionary = {}
	for ent: Dictionary in entries:
		var eq_s: StringName = ent["equip_slot"] as StringName
		var b_idx: int = int(ent["bag_idx"])
		var sd: Dictionary = ent["dict"] as Dictionary
		var it: ItemData = ent["item"] as ItemData
		var q: int = int(sd.get("quality", 1))
		var is_sel: bool = (eq_s != &"" and eq_s == _selected_upgrade_equip_slot) or (eq_s == &"" and _selected_upgrade_equip_slot == &"" and b_idx == _selected_upgrade_idx)
		if is_sel:
			sel_entry = ent
		var btn: Button = Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 11)
		btn.icon = ItemIconLibrary.get_icon(it)
		btn.expand_icon = true
		var worn_tag: String = "[Worn] " if eq_s != &"" else ""
		btn.text = "%s%s  *%d -> *%d" % [worn_tag, _item_label(it), q, mini(InventoryComponent.MAX_QUALITY, q + 1)]
		if is_sel:
			btn.text = "> " + btn.text
		btn.pressed.connect(func() -> void:
			_selected_upgrade_equip_slot = eq_s
			_selected_upgrade_idx = b_idx
			refresh()
		)
		btn.mouse_entered.connect(_on_upgrade_hovered.bind(it, sd))
		btn.mouse_exited.connect(_on_slot_unhovered)
		_list_vbox.add_child(btn)

	_detail_panel.visible = true
	_action_btn.visible = true
	_action_btn.text = tr("INV_UPGRADE_BTN")
	if sel_entry.is_empty():
		_detail_lbl.text = tr("INV_UPGRADE_EMPTY")
		_action_btn.disabled = true
		return
	var sel: Dictionary = sel_entry["dict"] as Dictionary
	var sit: ItemData = sel_entry["item"] as ItemData
	var cur_q: int = int(sel.get("quality", 1))
	var req_lv: int = cur_q + 1
	var mat_id: StringName = &"wood" if sit.tier <= 1 else (&"bronze" if sit.tier == 2 else (&"iron" if sit.tier == 3 else &"silver"))
	var mat_cost: int = cur_q * 4
	var have: int = inv.get_item_count(mat_id)
	_detail_lbl.text = tr("INV_UPGRADE_DETAIL_FMT") % [
		_item_label(sit), cur_q, cur_q + 1,
		_station_label(sit.repair_station), req_lv,
		_item_label(ItemDatabase.get_item(mat_id), mat_id), have, mat_cost,
	]
	_action_btn.disabled = cur_q >= InventoryComponent.MAX_QUALITY or (not GameConfig.nocost and (_active_station_level < req_lv or have < mat_cost or sit.repair_station != _station_filter))


func _build_skills_tab() -> void:
	_detail_panel.visible = false
	_action_btn.visible = false
	var sc: SkillComponent = _player.skill_component
	var sp_hdr: Label = Label.new()
	sp_hdr.text = tr("INV_SKILL_POINTS_FMT") % sc.skill_points
	sp_hdr.add_theme_font_size_override("font_size", 11)
	sp_hdr.modulate = Color(0.98, 0.86, 0.36) if sc.skill_points > 0 else Color(0.76, 0.78, 0.82)
	_list_vbox.add_child(sp_hdr)
	for s: StringName in SkillComponent.ALL_SKILLS:
		var lv: int = sc.get_level(s)
		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 4)
		var lbl: Label = Label.new()
		lbl.text = "%s: %d" % [LocaleManager.tr_key_or("SKILL_" + String(s).to_upper(), SkillComponent.format_skill_name(s)), lv]
		lbl.custom_minimum_size = Vector2(118, 0)
		lbl.add_theme_font_size_override("font_size", 10)
		hb.add_child(lbl)
		var pb: ProgressBar = ProgressBar.new()
		pb.max_value = 100.0
		pb.value = float(lv)
		pb.show_percentage = false
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(40, 10)
		hb.add_child(pb)
		var bonus_lbl: Label = Label.new()
		bonus_lbl.text = sc.get_skill_strength_text(s)
		bonus_lbl.custom_minimum_size = Vector2(64, 0)
		bonus_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		bonus_lbl.add_theme_font_size_override("font_size", 9)
		bonus_lbl.modulate = Color(0.68, 0.94, 0.68)
		hb.add_child(bonus_lbl)
		var plus_btn: Button = Button.new()
		plus_btn.text = "+"
		plus_btn.custom_minimum_size = Vector2(24, 20)
		plus_btn.add_theme_font_size_override("font_size", 10)
		plus_btn.disabled = sc.skill_points <= 0 or lv >= SkillComponent.MAX_LEVEL
		plus_btn.pressed.connect(func() -> void:
			sc.spend_skill_point(s)
			refresh()
		)
		hb.add_child(plus_btn)
		_list_vbox.add_child(hb)


func _on_station_upgrade_pressed() -> void:
	if _player == null or _active_station_node == null or not is_instance_valid(_active_station_node):
		return
	if _active_station_node.upgrade_station(_player.inventory_component):
		_active_station_level = _active_station_node.get_effective_station_level()
		refresh()


func _refresh_repair_button() -> void:
	if _repair_btn == null or _player == null:
		return
	var show_repair: bool = _station_filter in REPAIR_STATIONS
	_repair_btn.visible = show_repair
	if not show_repair:
		return
	var inv: InventoryComponent = _player.inventory_component
	var repairable_eq: Array[StringName] = inv.find_repairable_equip_slots(_station_filter, _active_station_level)
	var repairable: Array[int] = inv.find_repairable_slot_indices(_station_filter, _active_station_level)
	var total_rep: int = repairable_eq.size() + repairable.size()
	_repair_btn.text = tr("INV_REPAIR_FMT") % total_rep
	_repair_btn.disabled = total_rep == 0
	if total_rep == 0:
		var wrong_station_hint: String = ""
		for st: StringName in InventoryComponent.EQUIP_SLOT_TYPES:
			var ev: Variant = inv.get_equipped_slot_dict(st)
			if ev is Dictionary:
				var esd: Dictionary = ev as Dictionary
				var eit: ItemData = ItemDatabase.get_item(StringName(esd["id"]))
				if eit != null and eit.max_durability > 0.0 and float(esd.get("durability", eit.max_durability)) < inv.get_slot_max_durability(esd) - 0.01:
					if eit.repair_station != _station_filter:
						wrong_station_hint = tr("INV_REPAIR_NEEDS_FMT") % [_station_label(eit.repair_station), _item_label(eit)]
						break
		if wrong_station_hint.is_empty():
			for slot: Variant in inv.slots:
				if slot is Dictionary:
					var sd: Dictionary = slot as Dictionary
					var it: ItemData = ItemDatabase.get_item(StringName(sd["id"]))
					if it != null and it.max_durability > 0.0 and float(sd.get("durability", it.max_durability)) < inv.get_slot_max_durability(sd) - 0.01:
						if it.repair_station != _station_filter:
							wrong_station_hint = tr("INV_REPAIR_NEEDS_FMT") % [_station_label(it.repair_station), _item_label(it)]
							break
		_repair_btn.tooltip_text = wrong_station_hint if not wrong_station_hint.is_empty() else tr("INV_REPAIR_NONE")
	else:
		_repair_btn.tooltip_text = tr("INV_REPAIR_TIP_FMT") % total_rep


func _on_repair_pressed() -> void:
	if _player == null:
		return
	var inv: InventoryComponent = _player.inventory_component
	var repairable_eq: Array[StringName] = inv.find_repairable_equip_slots(_station_filter, _active_station_level)
	var repairable: Array[int] = inv.find_repairable_slot_indices(_station_filter, _active_station_level)
	if repairable_eq.is_empty() and repairable.is_empty():
		return
	var repair_all: bool = Input.is_key_pressed(KEY_SHIFT)
	var count: int = 0
	if repair_all:
		for st: StringName in repairable_eq:
			if inv.repair_equip_slot(st):
				count += 1
		for idx: int in repairable:
			if inv.repair_slot_index(idx):
				count += 1
	elif not repairable_eq.is_empty():
		if inv.repair_equip_slot(repairable_eq[0]):
			count = 1
	else:
		if inv.repair_slot_index(repairable[0]):
			count = 1
	ProceduralAudio.play_sfx(&"build_place", -6.0)
	var st_disp: String = _station_label(_station_filter)
	_save_status_label.text = tr("INV_REPAIRED_FMT") % [count, st_disp]
	EventBus.notification_posted.emit(tr("INV_REPAIRED_NOTIFY_FMT") % [count, st_disp], Color(0.62, 0.96, 0.68))
	refresh()


func _on_primary_action_pressed() -> void:
	if _player == null:
		return
	if _right_tab == &"craft" and _selected_recipe != null:
		var stations: Array[StringName] = _player.get_nearby_crafting_stations()
		if _station_filter != &"" and not stations.has(_station_filter):
			stations.append(_station_filter)
		_player.inventory_component.craft_recipe(_selected_recipe, stations, _active_station_level)
		refresh()
	elif _right_tab == &"upgrade":
		if _selected_upgrade_equip_slot != &"":
			_player.inventory_component.upgrade_equip_slot(_selected_upgrade_equip_slot, _station_filter, _active_station_level)
		elif _selected_upgrade_idx >= 0:
			_player.inventory_component.upgrade_gear_slot(_selected_upgrade_idx, _station_filter, _active_station_level)
		refresh()


func _on_slot_dropped(src_c: StringName, src_idx: int, dst_c: StringName, dst_idx: int, dst_eq: StringName) -> void:
	if _player == null:
		return
	var inv: InventoryComponent = _player.inventory_component
	if src_c == &"bag" and dst_c == &"bag":
		inv.swap_or_merge_slots(src_idx, dst_idx)
	elif src_c == &"bag" and dst_c == &"equip":
		if inv.equip_slot_from_bag(src_idx, dst_eq):
			ProceduralAudio.play_sfx(&"ui_click", -8.0)
	elif src_c == &"equip" and dst_c == &"bag":
		if src_idx >= 0 and src_idx < InventoryComponent.EQUIP_SLOT_TYPES.size():
			if inv.unequip_slot(InventoryComponent.EQUIP_SLOT_TYPES[src_idx], dst_idx):
				ProceduralAudio.play_sfx(&"ui_click", -8.0)
	elif src_c == &"bag" and dst_c == &"chest" and _active_chest != null and is_instance_valid(_active_chest):
		if src_idx >= 0 and src_idx < InventoryComponent.TOTAL_SLOTS and inv.slots[src_idx] is Dictionary:
			var sd: Dictionary = inv.slots[src_idx] as Dictionary
			if NetworkManager.is_world_authority():
				var moved: int = int(_active_chest.call(&"deposit_to_chest", StringName(sd["id"]), int(sd["amount"])))
				if moved > 0:
					inv.remove_from_slot(src_idx, moved)
					ProceduralAudio.play_sfx(&"ui_click", -8.0)
			else:
				NetworkManager.request_chest_transfer(
					_get_chest_uid(_active_chest),
					int(_active_chest.get(&"chest_revision")),
					"deposit",
					{"item_id": String(sd["id"]), "amount": int(sd["amount"]), "bag_idx": src_idx}
				)
				return
	elif src_c == &"chest" and dst_c == &"bag" and _active_chest != null and is_instance_valid(_active_chest):
		if not NetworkManager.is_world_authority():
			NetworkManager.request_chest_transfer(
				_get_chest_uid(_active_chest),
				int(_active_chest.get(&"chest_revision")),
				"withdraw",
				{"index": src_idx, "dst_idx": dst_idx}
			)
			return
		var taken: Dictionary = _active_chest.call(&"withdraw_from_chest", src_idx)
		if not taken.is_empty():
			_place_withdrawn_item_in_bag(inv, StringName(taken["id"]), int(taken["amount"]), dst_idx)
			ProceduralAudio.play_sfx(&"pickup", -10.0)
	refresh()


func _place_withdrawn_item_in_bag(inv: InventoryComponent, iid: StringName, amt_in: int, dst_idx: int) -> void:
	var amt: int = amt_in
	var it: ItemData = ItemDatabase.get_item(iid)
	var placed_all: bool = false
	if dst_idx >= 0 and dst_idx < InventoryComponent.TOTAL_SLOTS and it != null:
		if inv.slots[dst_idx] == null and amt <= it.max_stack:
			inv.slots[dst_idx] = {"id": iid, "amount": amt, "quality": 1, "durability": it.max_durability}
			inv.inventory_changed.emit()
			placed_all = true
		elif inv.slots[dst_idx] is Dictionary and StringName((inv.slots[dst_idx] as Dictionary)["id"]) == iid and it.max_stack > 1:
			var dst_d: Dictionary = inv.slots[dst_idx] as Dictionary
			var space: int = it.max_stack - int(dst_d["amount"])
			if space >= amt:
				dst_d["amount"] = int(dst_d["amount"]) + amt
				inv.inventory_changed.emit()
				placed_all = true
			elif space > 0:
				dst_d["amount"] = int(dst_d["amount"]) + space
				amt -= space
				inv.inventory_changed.emit()
	if not placed_all and amt > 0 and not inv.add_item(iid, amt) and _active_chest != null and is_instance_valid(_active_chest) and NetworkManager.is_world_authority():
		_active_chest.call(&"deposit_to_chest", iid, amt)


func _on_chest_snapshot_received(
	chest_uid: String,
	revision: int,
	items: Array,
	ok: bool,
	message: String,
	ack_action: String,
	ack_payload: Dictionary
) -> void:
	if _active_chest == null or not is_instance_valid(_active_chest) or _get_chest_uid(_active_chest) != chest_uid:
		return
	if _active_chest is RuinLootChest:
		(_active_chest as RuinLootChest).apply_chest_items(items, true, revision)
	elif _active_chest is BuildPiece:
		(_active_chest as BuildPiece).apply_chest_items(items, revision)
	if not ok:
		if not message.is_empty():
			EventBus.notification_posted.emit(message, Color(0.95, 0.62, 0.28))
		refresh()
		return
	if _player != null:
		var inv: InventoryComponent = _player.inventory_component
		if ack_action == "deposit":
			var moved: int = int(ack_payload.get("moved", 0))
			var bag_idx: int = int(ack_payload.get("bag_idx", -1))
			var iid: StringName = StringName(String(ack_payload.get("item_id", "")))
			if moved > 0:
				if bag_idx >= 0 and bag_idx < InventoryComponent.TOTAL_SLOTS:
					inv.remove_from_slot(bag_idx, moved)
				elif iid != &"":
					inv.remove_item(iid, moved)
				ProceduralAudio.play_sfx(&"ui_click", -8.0)
		elif ack_action == "withdraw":
			var wiid: StringName = StringName(String(ack_payload.get("id", "")))
			var wamt: int = int(ack_payload.get("amount", 0))
			if wiid != &"" and wamt > 0:
				_place_withdrawn_item_in_bag(inv, wiid, wamt, int(ack_payload.get("dst_idx", -1)))
				ProceduralAudio.play_sfx(&"pickup", -10.0)
	refresh()


func _on_slot_action(cid: StringName, idx: int, eq_slot: StringName, action_name: StringName) -> void:
	if _player == null:
		return
	var inv: InventoryComponent = _player.inventory_component
	if cid == &"equip":
		if action_name == &"use":
			inv.unequip_slot(eq_slot)
			refresh()
		return
	if cid == &"chest":
		if action_name in [&"use", &"shift"]:
			_on_chest_withdraw(idx)
		return
	match action_name:
		&"use":
			inv.use_slot(idx, _player.survival_stats)
		&"drop":
			_handle_backdrop_drop(idx)
		&"shift":
			if _active_chest != null and is_instance_valid(_active_chest):
				var slot: Variant = inv.slots[idx]
				if slot is Dictionary:
					var sd: Dictionary = slot as Dictionary
					if NetworkManager.is_world_authority():
						var moved: int = int(_active_chest.call(&"deposit_to_chest", StringName(sd["id"]), int(sd["amount"])))
						if moved > 0:
							inv.remove_from_slot(idx, moved)
					else:
						NetworkManager.request_chest_transfer(
							_get_chest_uid(_active_chest),
							int(_active_chest.get(&"chest_revision")),
							"deposit",
							{"item_id": String(sd["id"]), "amount": int(sd["amount"]), "bag_idx": idx}
						)
						return
			else:
				inv.split_slot(idx)
	refresh()


func _handle_backdrop_drop(bag_idx: int) -> void:
	if _player == null or bag_idx < 0:
		return
	var fwd: Vector3 = -_player.camera.global_transform.basis.z
	_player.inventory_component.drop_slot(bag_idx, _player.global_position + Vector3(fwd.x, 0.6, fwd.z).normalized() * 1.4)
	refresh()


func _on_chest_withdraw(idx: int) -> void:
	if _player == null or _active_chest == null or not is_instance_valid(_active_chest):
		return
	if not NetworkManager.is_world_authority():
		NetworkManager.request_chest_transfer(
			_get_chest_uid(_active_chest),
			int(_active_chest.get(&"chest_revision")),
			"withdraw",
			{"index": idx, "dst_idx": -1}
		)
		return
	if idx < 0 or idx >= _active_chest.chest_items.size():
		return
	var entry: Dictionary = _active_chest.chest_items[idx]
	if _player.give_item(StringName(entry["id"]), int(entry["amount"])):
		_active_chest.withdraw_from_chest(idx)
	refresh()


func _on_stack_all_to_chest() -> void:
	if _player == null or _active_chest == null or not is_instance_valid(_active_chest):
		return
	var inv: InventoryComponent = _player.inventory_component
	var existing_ids: Dictionary = {}
	for entry: Dictionary in _active_chest.chest_items:
		existing_ids[StringName(entry["id"])] = true
	for i: int in range(InventoryComponent.HOTBAR_SIZE, InventoryComponent.TOTAL_SLOTS):
		if inv.slots[i] == null:
			continue
		var sd: Dictionary = inv.slots[i] as Dictionary
		var iid: StringName = StringName(sd["id"])
		if existing_ids.has(iid):
			if NetworkManager.is_world_authority():
				var moved: int = int(_active_chest.call(&"deposit_to_chest", iid, int(sd["amount"])))
				if moved > 0:
					inv.remove_item(iid, moved)
			else:
				NetworkManager.request_chest_transfer(
					_get_chest_uid(_active_chest),
					int(_active_chest.get(&"chest_revision")),
					"deposit",
					{"item_id": String(iid), "amount": int(sd["amount"]), "bag_idx": i}
				)
				return
	refresh()


func _format_category_name(cat: ItemData.Category) -> String:
	match cat:
		ItemData.Category.MATERIAL: return "Material"
		ItemData.Category.FOOD: return "Food"
		ItemData.Category.WEAPON_1H: return "1H Weapon"
		ItemData.Category.WEAPON_2H: return "2H Weapon"
		ItemData.Category.BOW: return "Bow"
		ItemData.Category.CROSSBOW: return "Crossbow"
		ItemData.Category.STAFF_ELEMENTAL: return "Elemental Staff"
		ItemData.Category.STAFF_BLOOD: return "Blood Staff"
		ItemData.Category.SHIELD: return "Shield"
		ItemData.Category.TOOL: return "Tool"
		ItemData.Category.ARMOR_HELM: return "Helmet"
		ItemData.Category.ARMOR_CHEST: return "Chest Armor"
		ItemData.Category.ARMOR_LEGS: return "Leg Armor"
		ItemData.Category.ARMOR_CAPE: return "Cape"
		ItemData.Category.TROPHY: return "Trophy"
		ItemData.Category.BOSS_KEY: return "Boss Key"
		ItemData.Category.CONSUMABLE: return "Consumable"
	return "Item"


func _format_damage_type(dtype: int) -> String:
	var parts: PackedStringArray = PackedStringArray()
	if (dtype & DamageData.DamageType.BLUNT) != 0: parts.append("Blunt")
	if (dtype & DamageData.DamageType.SLASH) != 0: parts.append("Slash")
	if (dtype & DamageData.DamageType.PIERCE) != 0: parts.append("Pierce")
	if (dtype & DamageData.DamageType.FIRE) != 0: parts.append("Fire")
	if (dtype & DamageData.DamageType.FROST) != 0: parts.append("Frost")
	if (dtype & DamageData.DamageType.LIGHTNING) != 0: parts.append("Lightning")
	if (dtype & DamageData.DamageType.POISON) != 0: parts.append("Poison")
	if (dtype & DamageData.DamageType.SPIRIT) != 0: parts.append("Spirit")
	return " + ".join(parts) if not parts.is_empty() else "Physical"


func build_item_spec_text(it: ItemData, quality: int = 1, rec: RecipeData = null) -> String:
	if it == null:
		return ""
	var lines: PackedStringArray = PackedStringArray()
	var qty_str: String = (" x%d" % rec.result_amount) if (rec != null and rec.result_amount > 1) else ""
	var qual_str: String = ("  *%d" % quality) if quality > 1 else ""
	lines.append("%s%s%s" % [_item_label(it), qty_str, qual_str])
	lines.append("[%s  |  Tier %d]" % [_format_category_name(it.category), it.tier])
	if not it.description.is_empty():
		lines.append(it.description)

	var dmg_mult: float = 1.0 + float(maxi(0, quality - 1)) * 0.2
	if it.damage > 0.0:
		lines.append("Damage: %.0f (%s)" % [it.damage * dmg_mult, _format_damage_type(it.damage_type)])
		lines.append("Speed: %.2fx  |  Range: %.1fm" % [it.attack_speed, it.attack_range])
	if it.is_weapon_or_tool():
		var costs: PackedStringArray = PackedStringArray()
		if it.stamina_cost > 0.0:
			costs.append("Stamina %.0f" % it.stamina_cost)
		if it.eitr_cost > 0.0:
			costs.append("Eitr %.0f" % it.eitr_cost)
		if not costs.is_empty():
			lines.append("Use Cost: %s" % " / ".join(costs))
	var traits: PackedStringArray = PackedStringArray()
	if it.is_hammer:
		traits.append("Building Hammer")
	if it.is_chop_tool:
		traits.append("Chops Trees")
	if it.is_pickaxe_tool:
		traits.append("Mines Stone/Ore")
	if it.is_ammo:
		traits.append("Bow Ammo")
	if it.is_metal_ore:
		traits.append("Non-Teleportable Ore")
	if not traits.is_empty():
		lines.append("Traits: %s" % ", ".join(traits))
	if it.block_armor > 0.0:
		lines.append("Block: %.0f  |  Parry: %.1fx" % [it.block_armor * (1.0 + float(maxi(0, quality - 1)) * 0.15), it.parry_bonus])
	if it.armor_value > 0.0:
		var fr: String = "  (+Frost Resist)" if it.frost_resist else ""
		lines.append("Armor: %.0f%s" % [it.armor_value + float(maxi(0, quality - 1)) * 2.0, fr])
	elif it.frost_resist:
		lines.append("Resist: Frost Resist")
	if it.category == ItemData.Category.FOOD:
		var mins: int = int(round(it.food_duration / 60.0))
		lines.append("Food: +%d HP  +%d Stam  +%d Eitr" % [int(it.food_health), int(it.food_stamina), int(it.food_eitr)])
		lines.append("Regen: +%.1f/t  |  Duration: %dm" % [it.food_regen, mins])
	if it.max_durability > 0.0:
		var max_d: float = it.max_durability * (1.0 + float(maxi(0, quality - 1)) * 0.25)
		lines.append("Durability: %.0f  |  Repair: %s" % [max_d, _station_label(it.repair_station)])
	lines.append("Weight: %.1f  |  Max Stack: %d" % [it.weight, it.max_stack])

	if rec != null:
		if rec.required_station != &"":
			lines.append("Station: %s (Lv.%d)" % [_station_label(rec.required_station), rec.required_level])
		var inv: InventoryComponent = _player.inventory_component if _player != null else null
		var req_parts: PackedStringArray = PackedStringArray()
		for mk: StringName in rec.ingredients.keys():
			var need: int = int(rec.ingredients[mk])
			var have: int = inv.get_item_count(mk) if inv != null else 0
			req_parts.append("%s %d/%d" % [_item_label(ItemDatabase.get_item(mk), mk), have, need])
		if not req_parts.is_empty():
			lines.append("Needs: %s" % ", ".join(req_parts))
	return "\n".join(lines)


func _on_recipe_hovered(rec: RecipeData, it: ItemData) -> void:
	if _tooltip == null or it == null:
		return
	_tooltip_dur_bar.visible = false
	_tooltip_lbl.text = build_item_spec_text(it, 1, rec)
	_tooltip.visible = true


func _on_upgrade_hovered(it: ItemData, sd: Dictionary) -> void:
	if _tooltip == null or it == null:
		return
	var cur_q: int = int(sd.get("quality", 1))
	var next_q: int = mini(InventoryComponent.MAX_QUALITY, cur_q + 1)
	_tooltip_dur_bar.visible = false
	_tooltip_lbl.text = "Upgrade Preview (*%d -> *%d):\n%s" % [cur_q, next_q, build_item_spec_text(it, next_q, null)]
	_tooltip.visible = true


func _on_slot_hovered(_node: Control, it: ItemData, sd: Dictionary) -> void:
	if _tooltip == null or it == null:
		return
	var lines: PackedStringArray = PackedStringArray()
	var q: int = int(sd.get("quality", 1))
	lines.append("%s%s" % [_item_label(it), ("  *%d" % q) if q > 1 else ""])
	if not it.description.is_empty():
		lines.append(it.description)
	lines.append(tr("INV_TIP_WEIGHT_TIER_FMT") % [it.weight * float(sd.get("amount", 1)), it.tier])
	if it.damage > 0.0:
		lines.append(tr("INV_TIP_DMG_BLOCK_FMT") % [it.damage * (1.0 + float(q - 1) * 0.2), it.block_armor, it.parry_bonus])
	if it.armor_value > 0.0:
		lines.append(tr("INV_TIP_ARMOR_FMT") % [it.armor_value + float(q - 1) * 2.0, tr("INV_TIP_FROST_RESIST") if it.frost_resist else ""])
	if it.category == ItemData.Category.FOOD:
		lines.append(tr("INV_TIP_FOOD_FMT") % [it.food_health, it.food_stamina, it.food_eitr, int(it.food_duration)])
	if it.max_durability > 0.0:
		var max_d: float = it.max_durability * (1.0 + float(q - 1) * 0.25)
		var cur_d: float = float(sd.get("durability", max_d))
		_tooltip_dur_bar.visible = true
		_tooltip_dur_bar.value = clampf(cur_d / max_d, 0.0, 1.0)
		lines.append(tr("INV_TIP_DUR_FMT") % [cur_d, max_d, _station_label(it.repair_station)])
	else:
		_tooltip_dur_bar.visible = false
	lines.append(tr("INV_TIP_CONTROLS"))
	_tooltip_lbl.text = "\n".join(lines)
	_tooltip.visible = true


func _on_slot_unhovered() -> void:
	if _tooltip != null:
		_tooltip.visible = false


func _on_pvp_pressed() -> void:
	if _player != null:
		_player.survival_stats.toggle_pvp()
		refresh()


func _on_save_pressed() -> void:
	if _player == null:
		return
	var ok: bool = GameSession.save_now(_player)
	_save_status_label.text = (tr("INV_SAVED_FMT") % [SaveManager.active_world_name, SaveManager.active_world_seed]) if ok else tr("SAVE_FAILED")


func _flat_mat(col: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.85
	return m


func _make_style(bg_col: Color, border_col: Color, radius: int, pad: int, border_w: int) -> StyleBoxFlat:
	return UiStyle.panel(bg_col, border_col, radius, pad, border_w)
