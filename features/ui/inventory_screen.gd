class_name InventoryScreen
extends CanvasLayer
## Tab Inventory, Crafting & Discovery, 18-Skill Progression panel, PvP Crossed-Swords Toggle,
## and World Save / `.vweb` Export screen.

signal closed()

var _player: PlayerController
var _panel: PanelContainer
var _inv_grid: GridContainer
var _craft_list: VBoxContainer
var _skills_list: VBoxContainer
var _weight_label: Label
var _equip_label: Label
var _pvp_button: Button
var _save_status_label: Label


func _ready() -> void:
	layer = 12
	visible = false
	_build_ui()


func bind_player(player: PlayerController) -> void:
	_player = player
	_player.inventory_component.inventory_changed.connect(refresh)
	_player.inventory_component.equipment_changed.connect(refresh)
	_player.skill_component.skills_changed.connect(refresh)


func open_screen() -> void:
	visible = true
	refresh()


func close_screen() -> void:
	visible = false
	closed.emit()


func refresh() -> void:
	if not visible or _player == null:
		return
	_refresh_inventory_grid()
	_refresh_crafting_list()
	_refresh_skills_list()
	var inv: InventoryComponent = _player.inventory_component
	var max_w: float = InventoryComponent.BASE_CARRY_WEIGHT + _player.survival_stats.get_extra_carry_weight()
	_weight_label.text = "Weight: %.1f / %.0f  |  Armor: %.0f  |  Comfort: %d" % [
		inv.get_total_weight(),
		max_w,
		inv.get_total_armor(),
		_player.survival_stats.comfort_level,
	]
	_equip_label.text = "Weapon: %s | Shield: %s | Armor: %s" % [
		String(inv.equipped_weapon) if inv.equipped_weapon != &"" else "Unarmed",
		String(inv.equipped_shield) if inv.equipped_shield != &"" else "None",
		String(inv.equipped_chest) if inv.equipped_chest != &"" else "None",
	]
	_pvp_button.text = "⚔ PvP: ON (Consensual)" if _player.survival_stats.pvp_enabled else "⚔ PvP: OFF (Safe)"
	_pvp_button.modulate = Color(1.0, 0.45, 0.38) if _player.survival_stats.pvp_enabled else Color(0.75, 0.92, 0.78)


func _build_ui() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.04, 0.05, 0.08, 0.72)
	add_child(backdrop)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -500
	_panel.offset_top = -290
	_panel.offset_right = 500
	_panel.offset_bottom = 290
	backdrop.add_child(_panel)

	var main_vbox: VBoxContainer = VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 10)
	_panel.add_child(main_vbox)

	# Header Row
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	main_vbox.add_child(header)

	var title: Label = Label.new()
	title.text = "VIKING INVENTORY, CRAFTING & SKILLS"
	title.add_theme_font_size_override("font_size", 18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	_pvp_button = Button.new()
	_pvp_button.text = "⚔ PvP: OFF"
	_pvp_button.pressed.connect(_on_pvp_pressed)
	header.add_child(_pvp_button)

	var save_btn: Button = Button.new()
	save_btn.text = "Save World"
	save_btn.pressed.connect(_on_save_pressed)
	header.add_child(save_btn)

	var close_btn: Button = Button.new()
	close_btn.text = "Close [Tab]"
	close_btn.pressed.connect(close_screen)
	header.add_child(close_btn)

	_weight_label = Label.new()
	_weight_label.add_theme_font_size_override("font_size", 13)
	main_vbox.add_child(_weight_label)

	_equip_label = Label.new()
	_equip_label.add_theme_font_size_override("font_size", 12)
	_equip_label.modulate = Color(0.85, 0.88, 0.94)
	main_vbox.add_child(_equip_label)

	# 3-Column Body
	var cols: HBoxContainer = HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	main_vbox.add_child(cols)

	# Column 1: Inventory Grid (32 slots)
	var inv_col: VBoxContainer = VBoxContainer.new()
	inv_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(inv_col)
	var inv_hdr: Label = Label.new()
	inv_hdr.text = "Bag (Click to Eat / Equip)"
	inv_col.add_child(inv_hdr)
	_inv_grid = GridContainer.new()
	_inv_grid.columns = 4
	_inv_grid.add_theme_constant_override("h_separation", 6)
	_inv_grid.add_theme_constant_override("v_separation", 6)
	inv_col.add_child(_inv_grid)

	# Column 2: Crafting & Discovery
	var craft_col: VBoxContainer = VBoxContainer.new()
	craft_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(craft_col)
	var craft_hdr: Label = Label.new()
	craft_hdr.text = "Crafting (Discovered Recipes)"
	craft_col.add_child(craft_hdr)
	var craft_scroll: ScrollContainer = ScrollContainer.new()
	craft_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	craft_col.add_child(craft_scroll)
	_craft_list = VBoxContainer.new()
	_craft_list.add_theme_constant_override("separation", 4)
	craft_scroll.add_child(_craft_list)

	# Column 3: 18 Skills
	var skill_col: VBoxContainer = VBoxContainer.new()
	skill_col.custom_minimum_size = Vector2(220, 0)
	cols.add_child(skill_col)
	var skill_hdr: Label = Label.new()
	skill_hdr.text = "Skills (0 - 100)"
	skill_col.add_child(skill_hdr)
	var skill_scroll: ScrollContainer = ScrollContainer.new()
	skill_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	skill_col.add_child(skill_scroll)
	_skills_list = VBoxContainer.new()
	_skills_list.add_theme_constant_override("separation", 3)
	skill_scroll.add_child(_skills_list)

	_save_status_label = Label.new()
	_save_status_label.add_theme_font_size_override("font_size", 12)
	_save_status_label.modulate = Color(0.68, 0.92, 0.68)
	main_vbox.add_child(_save_status_label)


func _refresh_inventory_grid() -> void:
	for ch: Node in _inv_grid.get_children():
		ch.queue_free()
	var inv: InventoryComponent = _player.inventory_component
	for i: int in range(InventoryComponent.TOTAL_SLOTS):
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(88, 44)
		btn.add_theme_font_size_override("font_size", 11)
		var slot: Variant = inv.slots[i]
		if slot != null:
			var it: ItemData = ItemDatabase.get_item(slot["id"])
			var dname: String = it.display_name if it != null else String(slot["id"])
			btn.text = "%s\nx%d" % [dname.left(11), int(slot["amount"])]
			btn.tooltip_text = "%s\n%s" % [dname, it.description if it != null else ""]
			btn.pressed.connect(_on_slot_clicked.bind(i))
		else:
			btn.text = "-"
			btn.disabled = true
		_inv_grid.add_child(btn)


func _refresh_crafting_list() -> void:
	for ch: Node in _craft_list.get_children():
		ch.queue_free()
	var inv: InventoryComponent = _player.inventory_component
	var stations: Array[StringName] = _player.get_nearby_crafting_stations()

	for rec: RecipeData in ItemDatabase.recipes:
		if not inv.discovered_recipes.has(rec.id) and rec.required_station != &"":
			continue
		var res: ItemData = ItemDatabase.get_item(rec.result_item_id)
		if res == null:
			continue
		var row: HBoxContainer = HBoxContainer.new()
		var cost_parts: PackedStringArray = PackedStringArray()
		for k: StringName in rec.ingredients.keys():
			cost_parts.append("%s:%d" % [String(k), int(rec.ingredients[k])])
		var st_txt: String = " [%s]" % String(rec.required_station) if rec.required_station != &"" else ""
		var lbl: Label = Label.new()
		lbl.text = "%s x%d (%s)%s" % [res.display_name, rec.result_amount, ", ".join(cost_parts), st_txt]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 12)
		row.add_child(lbl)

		var btn: Button = Button.new()
		btn.text = "Craft"
		btn.disabled = not inv.can_craft(rec, stations)
		btn.pressed.connect(_on_craft_pressed.bind(rec))
		row.add_child(btn)
		_craft_list.add_child(row)


func _refresh_skills_list() -> void:
	for ch: Node in _skills_list.get_children():
		ch.queue_free()
	for s: StringName in SkillComponent.ALL_SKILLS:
		var lbl: Label = Label.new()
		lbl.text = "%s: %d / 100" % [SkillComponent.format_skill_name(s), _player.skill_component.get_level(s)]
		lbl.add_theme_font_size_override("font_size", 12)
		_skills_list.add_child(lbl)


func _on_slot_clicked(idx: int) -> void:
	if _player != null:
		_player.inventory_component.use_slot(idx, _player.survival_stats)
		refresh()


func _on_craft_pressed(recipe: RecipeData) -> void:
	if _player != null:
		_player.inventory_component.craft_recipe(recipe, _player.get_nearby_crafting_stations())
		refresh()


func _on_pvp_pressed() -> void:
	if _player != null:
		_player.survival_stats.toggle_pvp()
		refresh()


func _on_save_pressed() -> void:
	if _player == null:
		return
	var ok: bool = SaveManager.save_world(_player.serialize_player())
	_save_status_label.text = "Saved world '%s' (Seed %d)!" % [SaveManager.active_world_name, SaveManager.active_world_seed] if ok else "Save failed!"
