class_name WorldMapOverlay
extends CanvasLayer
## Interactive topographic World Map ([M]) rendering the 10km disc with zoom (1x-16x),
## drag-pan, hillshading, contour bands, shorelines, fog-of-war, Sacrificial Stones,
## Vegvisir-discovered Boss Altars, Beds/Portals, and Player position.

signal closed()

const MAP_TEX_SIZE: int = 200
const MAP_WORLD_SPAN: float = 10000.0
const ZOOM_LEVELS: Array[float] = [1.0, 2.0, 4.0, 8.0, 16.0]

var _world_streamer: WorldStreamer
var _player: Node3D
var _panel: PanelContainer
var _map_rect: TextureRect
var _legend_label: Label
var _zoom_label: Label
var _map_image: Image
var _map_texture: ImageTexture

var _zoom_index: int = 0
var _center_world: Vector2 = Vector2.ZERO
var _dragging: bool = false
var _last_drag_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	layer = 14
	visible = false
	_build_ui()


func bind_world(streamer: WorldStreamer, player: Node3D) -> void:
	_world_streamer = streamer
	_player = player


func toggle_map() -> void:
	if visible:
		visible = false
		_dragging = false
		closed.emit()
	else:
		visible = true
		if _player != null and is_instance_valid(_player) and _zoom_index > 0:
			_center_world = Vector2(_player.global_position.x, _player.global_position.z)
		_render_map_texture()


func set_zoom_level(idx: int) -> void:
	var clamped: int = clampi(idx, 0, ZOOM_LEVELS.size() - 1)
	if clamped == _zoom_index and _map_texture != null:
		return
	_zoom_index = clamped
	if _zoom_index == 0:
		_center_world = Vector2.ZERO
	_clamp_center()
	_render_map_texture()


func center_on_player() -> void:
	if _player != null and is_instance_valid(_player):
		_center_world = Vector2(_player.global_position.x, _player.global_position.z)
	else:
		_center_world = Vector2.ZERO
	_clamp_center()
	_render_map_texture()


func _clamp_center() -> void:
	var half_span: float = MAP_WORLD_SPAN / ZOOM_LEVELS[_zoom_index]
	var limit: float = maxf(0.0, MAP_WORLD_SPAN - half_span * 0.5)
	_center_world.x = clampf(_center_world.x, -limit, limit)
	_center_world.y = clampf(_center_world.y, -limit, limit)


func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.04, 0.06, 0.84)
	add_child(bg)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -310
	_panel.offset_top = -315
	_panel.offset_right = 310
	_panel.offset_bottom = 315
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.07, 0.05, 0.96)
	sb.border_color = Color(0.66, 0.50, 0.28, 0.90)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", sb)
	bg.add_child(_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_panel.add_child(vbox)

	# Header + zoom controls
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vbox.add_child(hdr)

	var title: Label = Label.new()
	title.text = "WORLD MAP"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 15)
	title.modulate = Color(0.96, 0.84, 0.54)
	hdr.add_child(title)

	var z_out: Button = Button.new()
	z_out.text = "-"
	z_out.custom_minimum_size = Vector2(28, 26)
	z_out.pressed.connect(func() -> void: set_zoom_level(_zoom_index - 1))
	hdr.add_child(z_out)

	_zoom_label = Label.new()
	_zoom_label.text = "1x"
	_zoom_label.custom_minimum_size = Vector2(36, 0)
	_zoom_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zoom_label.add_theme_font_size_override("font_size", 12)
	hdr.add_child(_zoom_label)

	var z_in: Button = Button.new()
	z_in.text = "+"
	z_in.custom_minimum_size = Vector2(28, 26)
	z_in.pressed.connect(func() -> void: set_zoom_level(_zoom_index + 1))
	hdr.add_child(z_in)

	var center_btn: Button = Button.new()
	center_btn.text = "Center"
	center_btn.pressed.connect(center_on_player)
	hdr.add_child(center_btn)

	var close_btn: Button = Button.new()
	close_btn.text = "Close [M]"
	close_btn.pressed.connect(toggle_map)
	hdr.add_child(close_btn)

	var map_center: CenterContainer = CenterContainer.new()
	vbox.add_child(map_center)

	_map_rect = TextureRect.new()
	_map_rect.custom_minimum_size = Vector2(480, 480)
	_map_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_map_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_map_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_rect.gui_input.connect(_on_map_gui_input)
	map_center.add_child(_map_rect)

	# Compact biome color legend
	var legend_row: HFlowContainer = HFlowContainer.new()
	legend_row.alignment = FlowContainer.ALIGNMENT_CENTER
	legend_row.add_theme_constant_override("h_separation", 8)
	legend_row.add_theme_constant_override("v_separation", 2)
	vbox.add_child(legend_row)
	for b_enum: WorldSeedGenerator.Biome in [
		WorldSeedGenerator.Biome.MEADOWS,
		WorldSeedGenerator.Biome.BLACK_FOREST,
		WorldSeedGenerator.Biome.SWAMPS,
		WorldSeedGenerator.Biome.MOUNTAINS,
		WorldSeedGenerator.Biome.PLAINS,
		WorldSeedGenerator.Biome.MISTLANDS,
		WorldSeedGenerator.Biome.ASHLANDS,
		WorldSeedGenerator.Biome.DEEP_NORTH,
	]:
		var chip: HBoxContainer = HBoxContainer.new()
		chip.add_theme_constant_override("separation", 3)
		var sw: ColorRect = ColorRect.new()
		sw.custom_minimum_size = Vector2(8, 8)
		sw.color = WorldSeedGenerator.get_biome_color(b_enum)
		chip.add_child(sw)
		var lbl: Label = Label.new()
		lbl.text = WorldSeedGenerator.get_biome_name(b_enum)
		lbl.add_theme_font_size_override("font_size", 9)
		lbl.modulate = Color(0.84, 0.80, 0.72)
		chip.add_child(lbl)
		legend_row.add_child(chip)

	_legend_label = Label.new()
	_legend_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_legend_label.add_theme_font_size_override("font_size", 11)
	_legend_label.modulate = Color(0.92, 0.88, 0.78)
	_legend_label.text = "White: You  |  Gold: Spawn  |  Red: Altars  |  Cyan: Beds/Portals  |  Wheel: Zoom  |  Drag: Pan"
	vbox.add_child(_legend_label)


func _on_map_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			set_zoom_level(_zoom_index + 1)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_zoom_level(_zoom_index - 1)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			_last_drag_pos = mb.position
	elif event is InputEventMouseMotion and _dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var delta_px: Vector2 = mm.position - _last_drag_pos
		_last_drag_pos = mm.position
		var world_per_px: float = (MAP_WORLD_SPAN * 2.0 / ZOOM_LEVELS[_zoom_index]) / maxf(1.0, _map_rect.size.x)
		_center_world -= delta_px * world_per_px
		_clamp_center()
		_render_map_texture()


func _world_to_pixel(wx: float, wz: float, half_span: float) -> Vector2i:
	var nx: float = (wx - _center_world.x) / half_span
	var nz: float = (wz - _center_world.y) / half_span
	var half_px: float = float(MAP_TEX_SIZE) * 0.5
	return Vector2i(int(half_px + nx * half_px), int(half_px + nz * half_px))


func _render_map_texture() -> void:
	if _world_streamer == null or _world_streamer.generator == null:
		return
	var gen: WorldSeedGenerator = _world_streamer.generator
	if _map_image == null:
		_map_image = Image.create(MAP_TEX_SIZE, MAP_TEX_SIZE, false, Image.FORMAT_RGB8)

	var zoom: float = ZOOM_LEVELS[_zoom_index]
	var half_span: float = MAP_WORLD_SPAN / zoom
	var half_px: float = float(MAP_TEX_SIZE) * 0.5
	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(MAP_TEX_SIZE * MAP_TEX_SIZE)

	# Pass 1: Sample heights once per map pixel
	for py: int in range(MAP_TEX_SIZE):
		var wz: float = _center_world.y + ((float(py) - half_px) / half_px) * half_span
		for px: int in range(MAP_TEX_SIZE):
			var wx: float = _center_world.x + ((float(px) - half_px) / half_px) * half_span
			heights[py * MAP_TEX_SIZE + px] = gen.get_height(wx, wz)

	# Pass 2: Shaded topographic biome pixels with contours, shorelines & fog-of-war
	for py: int in range(MAP_TEX_SIZE):
		var wz: float = _center_world.y + ((float(py) - half_px) / half_px) * half_span
		for px: int in range(MAP_TEX_SIZE):
			var wx: float = _center_world.x + ((float(px) - half_px) / half_px) * half_span
			if wx * wx + wz * wz > MAP_WORLD_SPAN * MAP_WORLD_SPAN:
				_map_image.set_pixel(px, py, Color(0.05, 0.08, 0.14))
				continue

			var idx: int = py * MAP_TEX_SIZE + px
			var h: float = heights[idx]
			var biome: WorldSeedGenerator.Biome = gen.get_biome_at_height(wx, wz, h)
			var col: Color = WorldSeedGenerator.get_biome_color(biome)

			if h < WorldSeedGenerator.SEA_LEVEL - 0.6:
				var depth_t: float = clampf((-h - 0.6) / 18.0, 0.0, 1.0)
				col = Color(0.16, 0.42, 0.64).lerp(Color(0.06, 0.17, 0.34), depth_t)
			else:
				var h_l: float = heights[py * MAP_TEX_SIZE + maxi(0, px - 1)]
				var h_r: float = heights[py * MAP_TEX_SIZE + mini(MAP_TEX_SIZE - 1, px + 1)]
				var h_u: float = heights[maxi(0, py - 1) * MAP_TEX_SIZE + px]
				var h_d: float = heights[mini(MAP_TEX_SIZE - 1, py + 1) * MAP_TEX_SIZE + px]
				var shade: float = clampf((h_l - h_r + h_u - h_d) * 0.025, -0.28, 0.28)
				col = col.lightened(shade) if shade > 0.0 else col.darkened(-shade)

				# Subtle 8m elevation contour bands
				if h > 1.2 and fmod(h, 8.0) < 0.75:
					col = col.darkened(0.14)
				# Bright coastal shoreline rim
				if h < 1.1:
					col = col.lerp(Color(0.84, 0.76, 0.56), 0.55)

			var c_coords: Vector2i = Vector2i(floori(wx / TerrainChunk.CHUNK_SIZE), floori(wz / TerrainChunk.CHUNK_SIZE))
			if not SaveManager.is_zone_discovered(c_coords):
				col = col.darkened(0.56).lerp(Color(0.14, 0.12, 0.10), 0.22)
			_map_image.set_pixel(px, py, col)

	# Sacrificial Stones origin cross (Gold)
	var sp: Vector2i = _world_to_pixel(0.0, 0.0, half_span)
	_draw_cross_if_visible(sp.x, sp.y, 3, Color(1.0, 0.88, 0.25))

	# Player-built Beds & Portals (Cyan)
	var buildings: Array = SaveManager.world_deltas.get("placed_buildings", [])
	for entry_var: Variant in buildings:
		if not (entry_var is Dictionary):
			continue
		var entry: Dictionary = entry_var as Dictionary
		var pid: String = String(entry.get("piece_id", ""))
		if pid == "bed" or pid == "portal":
			var pos_arr: Array = entry.get("pos", [])
			if pos_arr.size() == 3:
				var bp: Vector2i = _world_to_pixel(float(pos_arr[0]), float(pos_arr[2]), half_span)
				_draw_dot_if_visible(bp.x, bp.y, 2, Color(0.28, 0.94, 0.96))

	# Vegvisir-discovered Boss Altars (Red diamonds)
	var altars: Dictionary = SaveManager.world_deltas.get("discovered_boss_altars", {})
	for boss_id: Variant in altars.keys():
		var a: Dictionary = altars[boss_id]
		var ap: Vector2i = _world_to_pixel(float(a["x"]), float(a["z"]), half_span)
		_draw_diamond_if_visible(ap.x, ap.y, 3, Color(0.98, 0.20, 0.18))

	# Player marker (White)
	if _player != null and is_instance_valid(_player):
		var pp: Vector2i = _world_to_pixel(_player.global_position.x, _player.global_position.z, half_span)
		_draw_dot_if_visible(pp.x, pp.y, 3, Color.WHITE)
		var b_name: String = WorldSeedGenerator.get_biome_name(gen.get_biome(_player.global_position.x, _player.global_position.z))
		_legend_label.text = "You: (%d, %d) %s | Seed: %d | Altars: %d/8 | Gold: Spawn  Red: Altar  Cyan: Bed/Portal" % [
			int(_player.global_position.x),
			int(_player.global_position.z),
			b_name,
			SaveManager.active_world_seed,
			altars.size(),
		]

	if _zoom_label != null:
		_zoom_label.text = "%dx" % int(zoom)

	if _map_texture == null:
		_map_texture = ImageTexture.create_from_image(_map_image)
	else:
		_map_texture.update(_map_image)
	_map_rect.texture = _map_texture


func _in_bounds(x: int, y: int) -> bool:
	return x >= 0 and x < MAP_TEX_SIZE and y >= 0 and y < MAP_TEX_SIZE


func _draw_dot_if_visible(cx: int, cy: int, rad: int, col: Color) -> void:
	if cx < -rad or cx >= MAP_TEX_SIZE + rad or cy < -rad or cy >= MAP_TEX_SIZE + rad:
		return
	for dy: int in range(-rad, rad + 1):
		for dx: int in range(-rad, rad + 1):
			if _in_bounds(cx + dx, cy + dy):
				_map_image.set_pixel(cx + dx, cy + dy, col)


func _draw_cross_if_visible(cx: int, cy: int, rad: int, col: Color) -> void:
	if cx < -rad or cx >= MAP_TEX_SIZE + rad or cy < -rad or cy >= MAP_TEX_SIZE + rad:
		return
	for d: int in range(-rad, rad + 1):
		if _in_bounds(cx + d, cy):
			_map_image.set_pixel(cx + d, cy, col)
		if _in_bounds(cx, cy + d):
			_map_image.set_pixel(cx, cy + d, col)


func _draw_diamond_if_visible(cx: int, cy: int, rad: int, col: Color) -> void:
	if cx < -rad or cx >= MAP_TEX_SIZE + rad or cy < -rad or cy >= MAP_TEX_SIZE + rad:
		return
	for dy: int in range(-rad, rad + 1):
		for dx: int in range(-rad, rad + 1):
			if absi(dx) + absi(dy) <= rad and _in_bounds(cx + dx, cy + dy):
				_map_image.set_pixel(cx + dx, cy + dy, col)
