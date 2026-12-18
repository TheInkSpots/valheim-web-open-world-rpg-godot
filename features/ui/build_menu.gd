class_name BuildMenu
extends CanvasLayer
## Hammer Build Piece selector ([B]) listing Wood, Core Wood, Stone, Wood-Iron,
## Black Marble structures, Furniture, Crafting Stations, Portals, and all 4 Ships.

signal piece_selected(piece_id: StringName)
signal closed()

var _grid: GridContainer


func _ready() -> void:
	layer = 13
	visible = false
	_build_ui()


func open_menu() -> void:
	visible = true


func close_menu() -> void:
	visible = false
	closed.emit()


func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.05, 0.07, 0.65)
	add_child(bg)

	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -380
	panel.offset_top = -240
	panel.offset_right = 380
	panel.offset_bottom = 240
	bg.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var hdr: HBoxContainer = HBoxContainer.new()
	vbox.add_child(hdr)
	var title: Label = Label.new()
	title.text = "HAMMER BUILD MENU — Select Structure, Station, or Vessel"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 16)
	hdr.add_child(title)
	var close_btn: Button = Button.new()
	close_btn.text = "Close [B]"
	close_btn.pressed.connect(close_menu)
	hdr.add_child(close_btn)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_grid)

	for pid: StringName in ItemDatabase.build_piece_order:
		var p: BuildPieceData = ItemDatabase.get_build_piece(pid)
		if p == null:
			continue
		var cost_parts: PackedStringArray = PackedStringArray()
		for mat_id: StringName in p.cost.keys():
			cost_parts.append("%s x%d" % [String(mat_id), int(p.cost[mat_id])])
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(220, 56)
		btn.add_theme_font_size_override("font_size", 12)
		btn.text = "%s\n(%s)" % [p.display_name, ", ".join(cost_parts)]
		btn.pressed.connect(_on_pick.bind(pid))
		_grid.add_child(btn)


func _on_pick(pid: StringName) -> void:
	piece_selected.emit(pid)
	close_menu()
