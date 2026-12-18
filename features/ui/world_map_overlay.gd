class_name WorldMapOverlay
extends CanvasLayer
## Full-screen Procedural World Map ([M]) rendering the 10km circular disc,
## biome terrain colors, fog-of-war exploration reveal, player position,
## Sacrificial Stones origin, and Vegvisir-discovered Forsaken Boss Altars.

signal closed()

const MAP_TEX_SIZE: int = 256
const MAP_WORLD_SPAN: float = 10000.0

var _world_streamer: WorldStreamer
var _player: Node3D
var _map_rect: TextureRect
var _legend_label: Label
var _map_image: Image
var _map_texture: ImageTexture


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
		closed.emit()
	else:
		visible = true
		_render_map_texture()


func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.05, 0.07, 0.84)
	add_child(bg)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.offset_left = -300
	vbox.offset_top = -310
	vbox.offset_right = 300
	vbox.offset_bottom = 310
	vbox.add_theme_constant_override("separation", 8)
	bg.add_child(vbox)

	var title: Label = Label.new()
	title.text = "VALHEIM WORLD MAP  (10km Disc — Press [M] to Close)"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 16)
	vbox.add_child(title)

	_map_rect = TextureRect.new()
	_map_rect.custom_minimum_size = Vector2(520, 520)
	_map_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_map_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vbox.add_child(_map_rect)

	_legend_label = Label.new()
	_legend_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_legend_label.add_theme_font_size_override("font_size", 12)
	_legend_label.text = "White Dot: You  |  Gold Cross: Sacrificial Stones  |  Red Markers: Discovered Boss Altars"
	vbox.add_child(_legend_label)


func _render_map_texture() -> void:
	if _world_streamer == null or _world_streamer.generator == null:
		return
	var gen: WorldSeedGenerator = _world_streamer.generator
	if _map_image == null:
		_map_image = Image.create(MAP_TEX_SIZE, MAP_TEX_SIZE, false, Image.FORMAT_RGB8)

	var half: float = float(MAP_TEX_SIZE) * 0.5
	for py: int in range(MAP_TEX_SIZE):
		for px: int in range(MAP_TEX_SIZE):
			var nx: float = (float(px) - half) / half
			var nz: float = (float(py) - half) / half
			var r_norm: float = sqrt(nx * nx + nz * nz)
			if r_norm > 1.0:
				_map_image.set_pixel(px, py, Color(0.05, 0.08, 0.14))
				continue
			var wx: float = nx * MAP_WORLD_SPAN
			var wz: float = nz * MAP_WORLD_SPAN
			var biome: WorldSeedGenerator.Biome = gen.get_biome(wx, wz)
			var col: Color = WorldSeedGenerator.get_biome_color(biome)

			# Fog-of-war darkening outside explored chunks
			var c_coords: Vector2i = Vector2i(floori(wx / TerrainChunk.CHUNK_SIZE), floori(wz / TerrainChunk.CHUNK_SIZE))
			if not SaveManager.is_zone_discovered(c_coords):
				col = col.darkened(0.62)
			_map_image.set_pixel(px, py, col)

	# Draw Sacrificial Stones at origin (center)
	_draw_dot(int(half), int(half), 3, Color(1.0, 0.88, 0.25))

	# Draw Vegvisir-discovered Boss Altars
	var altars: Dictionary = SaveManager.world_deltas.get("discovered_boss_altars", {})
	for boss_id: Variant in altars.keys():
		var a: Dictionary = altars[boss_id]
		var ax: int = clampi(int(half + (float(a["x"]) / MAP_WORLD_SPAN) * half), 2, MAP_TEX_SIZE - 3)
		var az: int = clampi(int(half + (float(a["z"]) / MAP_WORLD_SPAN) * half), 2, MAP_TEX_SIZE - 3)
		_draw_dot(ax, az, 3, Color(0.98, 0.20, 0.18))

	# Draw Player position
	if _player != null and is_instance_valid(_player):
		var px_i: int = clampi(int(half + (_player.global_position.x / MAP_WORLD_SPAN) * half), 2, MAP_TEX_SIZE - 3)
		var pz_i: int = clampi(int(half + (_player.global_position.z / MAP_WORLD_SPAN) * half), 2, MAP_TEX_SIZE - 3)
		_draw_dot(px_i, pz_i, 3, Color.WHITE)
		_legend_label.text = "You: (%d, %d)  |  Seed: %d  |  Gold: Sacrificial Stones  |  Red: Discovered Boss Altars (%d/8)" % [
			int(_player.global_position.x),
			int(_player.global_position.z),
			SaveManager.active_world_seed,
			altars.size(),
		]

	if _map_texture == null:
		_map_texture = ImageTexture.create_from_image(_map_image)
	else:
		_map_texture.update(_map_image)
	_map_rect.texture = _map_texture


func _draw_dot(cx: int, cy: int, rad: int, col: Color) -> void:
	for dy: int in range(-rad, rad + 1):
		for dx: int in range(-rad, rad + 1):
			var x: int = clampi(cx + dx, 0, MAP_TEX_SIZE - 1)
			var y: int = clampi(cy + dy, 0, MAP_TEX_SIZE - 1)
			_map_image.set_pixel(x, y, col)
