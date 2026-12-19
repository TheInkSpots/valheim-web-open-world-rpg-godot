class_name ItemSlot
extends PanelContainer
## Reusable Valheim-style inventory/hotbar/equip/chest slot with Emoji icon, stack count,
## quality stars, durability bar, full Drag-and-Drop (_get_drag_data / _can_drop_data / _drop_data),
## RMB quick-use/equip, Shift+Click split/move, Ctrl+Click drop, and hover tooltip signals.

signal slot_dropped(src_container: StringName, src_index: int, dst_container: StringName, dst_index: int, dst_equip_slot: StringName)
signal slot_action(container_id: StringName, slot_index: int, equip_slot: StringName, action_name: StringName)
signal slot_hovered(slot_node: Control, item_data: ItemData, slot_dict: Dictionary)
signal slot_unhovered()

var container_id: StringName = &"bag"
var slot_index: int = 0
var accepted_equip_slot: StringName = &""
var hotbar_key: int = 0

var item_data: ItemData = null
var slot_dict: Dictionary = {}

var _normal_style: StyleBoxFlat
var _valid_style: StyleBoxFlat
var _merge_style: StyleBoxFlat
var _invalid_style: StyleBoxFlat
var _key_lbl: Label
var _emoji_lbl: Label
var _meta_lbl: Label
var _dur_bar: ProgressBar


func _ready() -> void:
	custom_minimum_size = Vector2(54, 56)
	_normal_style = _make_style(Color(0.09, 0.11, 0.15, 0.90), Color(0.45, 0.39, 0.30, 0.80), 1)
	_valid_style = _make_style(Color(0.10, 0.16, 0.12, 0.95), Color(0.32, 0.92, 0.45, 0.98), 2)
	_merge_style = _make_style(Color(0.17, 0.14, 0.08, 0.95), Color(0.98, 0.78, 0.25, 0.98), 2)
	_invalid_style = _make_style(Color(0.18, 0.08, 0.08, 0.95), Color(0.95, 0.30, 0.25, 0.98), 2)
	add_theme_stylebox_override("panel", _normal_style)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vb)

	_key_lbl = Label.new()
	_key_lbl.add_theme_font_size_override("font_size", 8)
	_key_lbl.modulate = Color(0.96, 0.82, 0.44)
	_key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_key_lbl)

	_emoji_lbl = Label.new()
	_emoji_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_emoji_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_emoji_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_emoji_lbl.add_theme_font_size_override("font_size", 18)
	_emoji_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_emoji_lbl)

	_meta_lbl = Label.new()
	_meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_meta_lbl.add_theme_font_size_override("font_size", 8)
	_meta_lbl.modulate = Color(0.95, 0.95, 0.96)
	_meta_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_meta_lbl)

	_dur_bar = ProgressBar.new()
	_dur_bar.custom_minimum_size = Vector2(0, 3)
	_dur_bar.show_percentage = false
	_dur_bar.max_value = 1.0
	_dur_bar.visible = false
	_dur_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_dur_bar)

	mouse_entered.connect(func() -> void:
		if item_data != null:
			slot_hovered.emit(self, item_data, slot_dict)
	)
	mouse_exited.connect(func() -> void:
		add_theme_stylebox_override("panel", _normal_style)
		slot_unhovered.emit()
	)
	_refresh_visuals()


func set_slot_content(p_item: ItemData, p_dict: Dictionary, label_override: String = "") -> void:
	item_data = p_item
	slot_dict = p_dict
	if _emoji_lbl == null:
		return
	_refresh_visuals(label_override)


func _refresh_visuals(label_override: String = "") -> void:
	if _key_lbl == null:
		return
	if hotbar_key > 0:
		_key_lbl.text = "%d" % hotbar_key
	elif accepted_equip_slot != &"":
		_key_lbl.text = String(accepted_equip_slot).left(5)
	else:
		_key_lbl.text = ""

	if item_data == null:
		_emoji_lbl.text = label_override if not label_override.is_empty() else "·"
		_emoji_lbl.modulate = Color(0.55, 0.58, 0.64, 0.45)
		_meta_lbl.text = ""
		_dur_bar.visible = false
		return

	_emoji_lbl.text = item_data.emoji_icon
	_emoji_lbl.modulate = Color.WHITE
	var amt: int = int(slot_dict.get("amount", 1))
	var q: int = int(slot_dict.get("quality", 1))
	if item_data.max_stack > 1:
		_meta_lbl.text = "x%d" % amt
	elif q > 1:
		_meta_lbl.text = "★%d" % q
	else:
		_meta_lbl.text = item_data.display_name.left(6)

	var max_d: float = item_data.max_durability * (1.0 + float(maxi(0, q - 1)) * 0.25)
	if max_d > 0.0 and slot_dict.has("durability"):
		var ratio: float = clampf(float(slot_dict.get("durability", max_d)) / max_d, 0.0, 1.0)
		_dur_bar.visible = true
		_dur_bar.value = ratio
		_dur_bar.modulate = Color(0.32, 0.92, 0.42) if ratio > 0.5 else (Color(0.98, 0.80, 0.25) if ratio > 0.2 else Color(0.96, 0.28, 0.24))
	else:
		_dur_bar.visible = false


func _get_drag_data(_at_position: Vector2) -> Variant:
	if item_data == null:
		return null
	var preview: Label = Label.new()
	preview.text = "%s %s" % [item_data.emoji_icon, item_data.display_name]
	preview.add_theme_font_size_override("font_size", 18)
	preview.modulate = Color(1.0, 1.0, 1.0, 0.85)
	set_drag_preview(preview)
	return {
		"source_container": container_id,
		"source_index": slot_index,
		"item": item_data,
	}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	var d: Dictionary = data as Dictionary
	var drag_item: ItemData = d.get("item", null) as ItemData
	if drag_item == null:
		return false
	if accepted_equip_slot != &"":
		var ok: bool = drag_item.get_equip_slot_type() == accepted_equip_slot
		add_theme_stylebox_override("panel", _valid_style if ok else _invalid_style)
		return ok
	var mergeable: bool = item_data != null and item_data.id == drag_item.id and item_data.max_stack > 1
	add_theme_stylebox_override("panel", _merge_style if mergeable else _valid_style)
	return true


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	add_theme_stylebox_override("panel", _normal_style)
	if not (data is Dictionary):
		return
	var d: Dictionary = data as Dictionary
	slot_dropped.emit(
		StringName(d.get("source_container", &"bag")),
		int(d.get("source_index", -1)),
		container_id,
		slot_index,
		accepted_equip_slot
	)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if not mb.pressed:
		return
	if item_data == null:
		return
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		slot_action.emit(container_id, slot_index, accepted_equip_slot, &"use")
		accept_event()
	elif mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.ctrl_pressed:
			slot_action.emit(container_id, slot_index, accepted_equip_slot, &"drop")
			accept_event()
		elif mb.shift_pressed:
			slot_action.emit(container_id, slot_index, accepted_equip_slot, &"shift")
			accept_event()


func _make_style(bg_col: Color, border_col: Color, border_w: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(5)
	sb.set_content_margin_all(3)
	return sb
