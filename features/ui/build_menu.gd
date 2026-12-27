class_name BuildMenu
extends CanvasLayer
## Hammer Build Piece selector ([B]) in Valheim obsidian-bronze style.
## Displays Blender-rendered 64x64 piece icons, category filter tabs, station tags,
## and Web-safe ItemIconLibrary material cost rows with live affordability tinting.

signal piece_selected(piece_id: StringName)
signal closed()

const CATEGORIES: Array[Dictionary] = [
	{"id": &"all", "label": "BUILD_CAT_ALL"},
	{"id": &"structure", "label": "BUILD_CAT_STRUCTURE"},
	{"id": &"crafting", "label": "BUILD_CAT_CRAFTING"},
	{"id": &"furniture", "label": "BUILD_CAT_FURNITURE"},
	{"id": &"ship", "label": "BUILD_CAT_SHIP"},
]

var _player: PlayerController = null
var _selected_piece_id: StringName = &"workbench"
var _active_category: StringName = &"all"

var _panel: PanelContainer
var _active_lbl: Label
var _grid: GridContainer
var _cat_btns: Dictionary = {} # StringName -> Button

var _card_normal: StyleBoxFlat
var _card_hover: StyleBoxFlat
var _card_selected: StyleBoxFlat
var _tab_normal: StyleBoxFlat
var _tab_active: StyleBoxFlat


func _ready() -> void:
	layer = 13
	visible = false
	_card_normal = _make_style(Color(0.11, 0.08, 0.06, 0.92), Color(0.50, 0.38, 0.24, 0.80), 6, 6, 1)
	_card_hover = _make_style(Color(0.16, 0.12, 0.08, 0.96), Color(0.84, 0.66, 0.34, 0.92), 6, 6, 1)
	_card_selected = _make_style(Color(0.20, 0.15, 0.09, 0.98), Color(0.98, 0.80, 0.34, 1.0), 6, 6, 2)
	_tab_normal = _make_style(Color(0.10, 0.08, 0.06, 0.88), Color(0.46, 0.36, 0.22, 0.72), 4, 6, 1)
	_tab_active = _make_style(Color(0.22, 0.16, 0.09, 0.96), Color(0.98, 0.80, 0.34, 0.98), 4, 6, 2)
	_build_ui()
	EventBus.language_changed.connect(_on_language_changed)


func _exit_tree() -> void:
	if EventBus.language_changed.is_connected(_on_language_changed):
		EventBus.language_changed.disconnect(_on_language_changed)


func _on_language_changed(_locale: String) -> void:
	_refresh_category_tabs()
	_refresh_grid()


func bind_player(player: PlayerController) -> void:
	_player = player


func set_selected_piece(pid: StringName) -> void:
	_selected_piece_id = pid
	if visible:
		_refresh_grid()


func open_menu() -> void:
	visible = true
	_refresh_category_tabs()
	_refresh_grid()
	_focus_first_piece()


func close_menu() -> void:
	visible = false
	closed.emit()


func set_category(cat_id: StringName) -> void:
	_active_category = cat_id
	_refresh_category_tabs()
	_refresh_grid()


func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.04, 0.06, 0.72)
	add_child(bg)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -470
	_panel.offset_top = -300
	_panel.offset_right = 470
	_panel.offset_bottom = 300
	_panel.add_theme_stylebox_override("panel", _make_style(Color(0.09, 0.07, 0.05, 0.95), Color(0.66, 0.50, 0.28, 0.90), 8, 12, 2))
	bg.add_child(_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_panel.add_child(vbox)

	# Header
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vbox.add_child(hdr)

	var title: Label = Label.new()
	title.text = "BUILD_TITLE"
	title.add_theme_font_size_override("font_size", 16)
	title.modulate = Color(0.96, 0.84, 0.54)
	hdr.add_child(title)

	_active_lbl = Label.new()
	_active_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_active_lbl.add_theme_font_size_override("font_size", 12)
	_active_lbl.modulate = Color(0.82, 0.76, 0.64)
	hdr.add_child(_active_lbl)

	var close_btn: Button = Button.new()
	close_btn.text = "BUILD_CLOSE"
	close_btn.focus_mode = Control.FOCUS_ALL
	close_btn.pressed.connect(close_menu)
	hdr.add_child(close_btn)

	# Category filter bar (ASCII-safe text labels for WebGL export)
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	vbox.add_child(tabs)

	for c: Dictionary in CATEGORIES:
		var cid: StringName = c["id"] as StringName
		var btn: Button = Button.new()
		btn.text = String(c["label"])
		btn.custom_minimum_size = Vector2(92, 30)
		btn.focus_mode = Control.FOCUS_ALL
		btn.add_theme_font_size_override("font_size", 12)
		btn.pressed.connect(set_category.bind(cid))
		tabs.add_child(btn)
		_cat_btns[cid] = btn

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_grid)

	_refresh_category_tabs()
	_refresh_grid()


func _refresh_category_tabs() -> void:
	for cid_var: Variant in _cat_btns.keys():
		var cid: StringName = cid_var as StringName
		var btn: Button = _cat_btns[cid] as Button
		var active: bool = cid == _active_category
		btn.add_theme_stylebox_override("normal", _tab_active if active else _tab_normal)
		btn.add_theme_stylebox_override("hover", _tab_active if active else _card_hover)
		btn.add_theme_stylebox_override("pressed", _tab_active)
		btn.modulate = Color(1.0, 0.90, 0.62) if active else Color(0.84, 0.80, 0.72)


func _matches_category(p: BuildPieceData) -> bool:
	match _active_category:
		&"structure":
			return p.category == BuildPieceData.PieceCategory.STRUCTURE or p.category == BuildPieceData.PieceCategory.ROOF
		&"crafting":
			return p.category == BuildPieceData.PieceCategory.CRAFTING
		&"furniture":
			return p.category == BuildPieceData.PieceCategory.FURNITURE
		&"ship":
			return p.category == BuildPieceData.PieceCategory.SHIP
		_:
			return true


func _station_tag(req: StringName) -> String:
	if req == &"":
		return tr("STATION_FREE")
	return LocaleManager.tr_key_or("STATION_" + String(req).to_upper(), String(req).replace("_", " ").capitalize())


func _piece_label(pid: StringName, fallback: String) -> String:
	return LocaleManager.tr_key_or("PIECE_" + String(pid).to_upper(), fallback)


func _material_label(mat_id: StringName) -> String:
	var it: ItemData = ItemDatabase.get_item(mat_id)
	var fallback: String = it.display_name if it != null else String(mat_id).replace("_", " ").capitalize()
	return LocaleManager.tr_key_or("ITEM_" + String(mat_id).to_upper(), fallback)


func _refresh_grid() -> void:
	if _grid == null:
		return
	for ch: Node in _grid.get_children():
		_grid.remove_child(ch)
		ch.queue_free()

	var sel_data: BuildPieceData = ItemDatabase.get_build_piece(_selected_piece_id)
	var sel_name: String = _piece_label(_selected_piece_id, sel_data.display_name) if sel_data != null else tr("BUILD_NONE")
	_active_lbl.text = tr("BUILD_SELECTED_FMT") % sel_name

	var inv: InventoryComponent = _player.inventory_component if (_player != null and is_instance_valid(_player)) else null
	for pid: StringName in ItemDatabase.build_piece_order:
		var p: BuildPieceData = ItemDatabase.get_build_piece(pid)
		if p == null or not _matches_category(p):
			continue
		_grid.add_child(_create_piece_card(pid, p, inv))


func _create_piece_card(pid: StringName, p: BuildPieceData, inv: InventoryComponent) -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(210, 124)
	btn.focus_mode = Control.FOCUS_ALL
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var is_sel: bool = pid == _selected_piece_id
	btn.add_theme_stylebox_override("normal", _card_selected if is_sel else _card_normal)
	btn.add_theme_stylebox_override("hover", _card_selected if is_sel else _card_hover)
	btn.add_theme_stylebox_override("pressed", _card_selected)
	btn.add_theme_stylebox_override("focus", _card_selected)
	btn.pressed.connect(_on_pick.bind(pid))

	var inner: VBoxContainer = VBoxContainer.new()
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 6
	inner.offset_top = 6
	inner.offset_right = -6
	inner.offset_bottom = -6
	inner.add_theme_constant_override("separation", 5)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(inner)

	# Top row: Blender-rendered 44x44 isometric icon + piece name & station tag
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(top)

	var icon_rect: TextureRect = TextureRect.new()
	icon_rect.texture = ItemIconLibrary.get_build_icon(pid)
	icon_rect.custom_minimum_size = Vector2(44, 44)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(icon_rect)

	var meta: VBoxContainer = VBoxContainer.new()
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta.alignment = BoxContainer.ALIGNMENT_CENTER
	meta.add_theme_constant_override("separation", 2)
	meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(meta)

	var name_lbl: Label = Label.new()
	name_lbl.text = _piece_label(pid, p.display_name)
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.max_lines_visible = 2
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.modulate = Color(0.98, 0.92, 0.78) if is_sel else Color(0.94, 0.90, 0.84)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta.add_child(name_lbl)

	var st_lbl: Label = Label.new()
	st_lbl.text = _station_tag(p.required_station)
	st_lbl.add_theme_font_size_override("font_size", 10)
	st_lbl.modulate = Color(0.70, 0.66, 0.56)
	st_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta.add_child(st_lbl)

	# Bottom section: Web-safe ItemIconLibrary material icons + material names + quantities
	var cost_flow: HFlowContainer = HFlowContainer.new()
	cost_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cost_flow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cost_flow.add_theme_constant_override("h_separation", 6)
	cost_flow.add_theme_constant_override("v_separation", 2)
	cost_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(cost_flow)

	var tip_lines: PackedStringArray = PackedStringArray()
	tip_lines.append("%s (%s)" % [_piece_label(pid, p.display_name), _station_tag(p.required_station)])
	for mat_id_var: Variant in p.cost.keys():
		var mat_id: StringName = mat_id_var as StringName
		var qty: int = int(p.cost[mat_id])
		var have: int = inv.get_item_count(mat_id) if inv != null else qty
		var can_afford: bool = GameConfig.nocost or inv == null or inv.has_item(mat_id, qty)
		var mat_name: String = _material_label(mat_id)
		var pill: HBoxContainer = HBoxContainer.new()
		pill.add_theme_constant_override("separation", 3)
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cost_flow.add_child(pill)

		var m_icon: TextureRect = TextureRect.new()
		m_icon.texture = ItemIconLibrary.get_icon_by_id(mat_id)
		m_icon.custom_minimum_size = Vector2(14, 14)
		m_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		m_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		m_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		m_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_child(m_icon)

		var m_lbl: Label = Label.new()
		m_lbl.text = "%s x%d" % [mat_name, qty]
		m_lbl.add_theme_font_size_override("font_size", 10)
		m_lbl.modulate = Color(0.56, 0.94, 0.60) if can_afford else Color(0.96, 0.44, 0.38)
		m_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_child(m_lbl)

		tip_lines.append("  %s: %d / %d" % [mat_name, have, qty])

	btn.tooltip_text = "\n".join(tip_lines)
	return btn


func _focus_first_piece() -> void:
	if _grid != null and _grid.get_child_count() > 0:
		var first: Control = _grid.get_child(0) as Control
		if first != null:
			first.grab_focus()


func _on_pick(pid: StringName) -> void:
	_selected_piece_id = pid
	piece_selected.emit(pid)
	close_menu()


func _make_style(bg_col: Color, border_col: Color, radius: int, pad: int, border_w: int) -> StyleBoxFlat:
	return UiStyle.panel(bg_col, border_col, radius, pad, border_w)
