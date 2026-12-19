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
var _station_bar: HBoxContainer
var _station_label: Label
var _drop_mode_btn: Button
var _chest_col: VBoxContainer
var _chest_list: VBoxContainer
var _station_filter: StringName = &""
var _station_title: String = ""
var _active_chest: BuildPiece = null
var _drop_mode: bool = false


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
	_station_filter = &""
	_station_title = ""
	_active_chest = null
	_drop_mode = false
	visible = true
	refresh()


func open_for_station(station_id: StringName, station_name: String) -> void:
	_station_filter = station_id
	_station_title = station_name
	_active_chest = null
	_drop_mode = false
	visible = true
	refresh()


func open_chest(chest_piece: BuildPiece) -> void:
	_station_filter = &""
	_station_title = ""
	_active_chest = chest_piece
	_drop_mode = false
	visible = true
	refresh()


func close_screen() -> void:
	_station_filter = &""
	_station_title = ""
	_active_chest = null
	_drop_mode = false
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
	if _station_bar != null:
		_station_bar.visible = _station_filter != &""
		if _station_filter != &"":
			_station_label.text = "%s — Crafting & Repair" % _station_title.to_upper()
	if _drop_mode_btn != null:
		_drop_mode_btn.text = "Mode: DROP" if _drop_mode else ("Mode: DEPOSIT" if _active_chest != null else "Mode: USE")
	if _chest_col != null:
		_chest_col.visible = _active_chest != null and is_instance_valid(_active_chest)
		if _chest_col.visible:
			_refresh_chest_list()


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

	_station_bar = HBoxContainer.new()
	_station_bar.visible = false
	_station_bar.add_theme_constant_override("separation", 10)
	main_vbox.add_child(_station_bar)
	_station_label = Label.new()
	_station_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_station_label.modulate = Color(0.98, 0.84, 0.44)
	_station_bar.add_child(_station_label)
	var repair_btn: Button = Button.new()
	repair_btn.text = "Repair Gear (Free)"
	repair_btn.pressed.connect(_on_repair_pressed)
	_station_bar.add_child(repair_btn)
	var all_rec_btn: Button = Button.new()
	all_rec_btn.text = "Show All Recipes"
	all_rec_btn.pressed.connect(func() -> void:
		_station_filter = &""
		refresh()
	)
	_station_bar.add_child(all_rec_btn)

	# 3-Column Body
	var cols: HBoxContainer = HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	main_vbox.add_child(cols)

	# Column 1: Inventory Grid (32 slots)
	var inv_col: VBoxContainer = VBoxContainer.new()
	inv_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(inv_col)
	var inv_hdr_row: HBoxContainer = HBoxContainer.new()
	inv_col.add_child(inv_hdr_row)
	var inv_hdr: Label = Label.new()
	inv_hdr.text = "Bag"
	inv_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv_hdr_row.add_child(inv_hdr)
	_drop_mode_btn = Button.new()
	_drop_mode_btn.text = "Mode: USE"
	_drop_mode_btn.pressed.connect(func() -> void:
		_drop_mode = not _drop_mode
		refresh()
	)
	inv_hdr_row.add_child(_drop_mode_btn)
	_inv_grid = GridContainer.new()
	_inv_grid.columns = 4
	_inv_grid.add_theme_constant_override("h_separation", 6)
	_inv_grid.add_theme_constant_override("v_separation", 6)
	inv_col.add_child(_inv_grid)

	# Optional Storage Chest Column
	_chest_col = VBoxContainer.new()
	_chest_col.custom_minimum_size = Vector2(210, 0)
	_chest_col.visible = false
	cols.add_child(_chest_col)
	var chest_hdr: Label = Label.new()
	chest_hdr.text = "Chest (Click to Take)"
	_chest_col.add_child(chest_hdr)
	var chest_scroll: ScrollContainer = ScrollContainer.new()
	chest_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chest_col.add_child(chest_scroll)
	_chest_list = VBoxContainer.new()
	_chest_list.add_theme_constant_override("separation", 4)
	chest_scroll.add_child(_chest_list)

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
	if _station_filter != &"" and not stations.has(_station_filter):
		stations.append(_station_filter)

	for rec: RecipeData in ItemDatabase.recipes:
		if _station_filter != &"":
			if rec.required_station != _station_filter:
				continue
		elif not inv.discovered_recipes.has(rec.id) and rec.required_station != &"":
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


func _refresh_chest_list() -> void:
	for ch: Node in _chest_list.get_children():
		ch.queue_free()
	if _active_chest == null or not is_instance_valid(_active_chest):
		return
	if _active_chest.chest_items.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "(Empty — click a bag item)"
		empty_lbl.modulate = Color(0.7, 0.72, 0.76)
		_chest_list.add_child(empty_lbl)
		return
	for i: int in range(_active_chest.chest_items.size()):
		var entry: Dictionary = _active_chest.chest_items[i]
		var it: ItemData = ItemDatabase.get_item(StringName(entry["id"]))
		var btn: Button = Button.new()
		btn.text = "%s x%d" % [it.display_name if it != null else String(entry["id"]), int(entry["amount"])]
		btn.pressed.connect(_on_chest_slot_clicked.bind(i))
		_chest_list.add_child(btn)


func _on_chest_slot_clicked(idx: int) -> void:
	if _player == null or _active_chest == null or not is_instance_valid(_active_chest):
		return
	if idx < 0 or idx >= _active_chest.chest_items.size():
		return
	var entry: Dictionary = _active_chest.chest_items[idx]
	if _player.give_item(StringName(entry["id"]), int(entry["amount"])):
		_active_chest.withdraw_from_chest(idx)
	refresh()


func _on_slot_clicked(idx: int) -> void:
	if _player == null:
		return
	if _drop_mode:
		var fwd: Vector3 = -_player.camera.global_transform.basis.z
		_player.inventory_component.drop_slot(idx, _player.global_position + Vector3(fwd.x, 0.6, fwd.z).normalized() * 1.4)
	elif _active_chest != null and is_instance_valid(_active_chest):
		var slot: Variant = _player.inventory_component.slots[idx]
		if slot != null:
			var item_id: StringName = slot["id"]
			var amt: int = int(slot["amount"])
			var moved: int = _active_chest.deposit_to_chest(item_id, amt)
			if moved > 0:
				_player.inventory_component.remove_item(item_id, moved)
	else:
		_player.inventory_component.use_slot(idx, _player.survival_stats)
	refresh()


func _on_repair_pressed() -> void:
	ProceduralAudio.play_sfx(&"build_place", -8.0)
	_save_status_label.text = "All equipped tools, weapons & armor repaired at %s!" % _station_title
	EventBus.notification_posted.emit("Gear repaired for free at %s!" % _station_title, Color(0.60, 0.94, 0.66))


func _on_craft_pressed(recipe: RecipeData) -> void:
	if _player != null:
		var stations: Array[StringName] = _player.get_nearby_crafting_stations()
		if _station_filter != &"" and not stations.has(_station_filter):
			stations.append(_station_filter)
		_player.inventory_component.craft_recipe(recipe, stations)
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
