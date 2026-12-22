class_name HudCircularMinimap
extends Control
## Custom-drawn Circular Live Topographic Minimap in the top-right HUD corner.
## Renders a cached 32x32 shaded biome/elevation ImageTexture inside a bronze bezel,
## with player heading arrow, wind direction rim arrow, origin cross, and remote Viking dots.

const MAP_WORLD_RADIUS: float = 160.0
const TEX_SIZE: int = 32

var player_pos: Vector3 = Vector3.ZERO
var player_yaw: float = 0.0
var wind_dir: Vector2 = Vector2(0.7, 0.7)
var remote_positions: Array[Vector3] = []
var _last_sample_pos: Vector3 = Vector3(999999.0, 0.0, 999999.0)
var _map_image: Image = null
var _map_texture: ImageTexture = null


func _ready() -> void:
	custom_minimum_size = Vector2(136, 136)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func update_map(streamer: WorldStreamer, p_pos: Vector3, p_yaw: float, p_wind: Vector2, p_remotes: Array[Vector3]) -> void:
	player_pos = p_pos
	player_yaw = p_yaw
	wind_dir = p_wind
	remote_positions = p_remotes

	if streamer != null and streamer.generator != null:
		if _map_texture == null or _last_sample_pos.distance_to(p_pos) >= 4.0:
			_last_sample_pos = p_pos
			_resample_biomes(streamer)
	queue_redraw()


func _resample_biomes(streamer: WorldStreamer) -> void:
	var gen: WorldSeedGenerator = streamer.generator
	if _map_image == null:
		_map_image = Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)

	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(TEX_SIZE * TEX_SIZE)
	var half: float = float(TEX_SIZE - 1) * 0.5

	for gz: int in range(TEX_SIZE):
		var wz: float = player_pos.z + ((float(gz) - half) / half) * MAP_WORLD_RADIUS
		for gx: int in range(TEX_SIZE):
			var wx: float = player_pos.x + ((float(gx) - half) / half) * MAP_WORLD_RADIUS
			heights[gz * TEX_SIZE + gx] = gen.get_height(wx, wz)

	for gz: int in range(TEX_SIZE):
		var nz: float = (float(gz) - half) / half
		var wz: float = player_pos.z + nz * MAP_WORLD_RADIUS
		for gx: int in range(TEX_SIZE):
			var nx: float = (float(gx) - half) / half
			if nx * nx + nz * nz > 1.0:
				_map_image.set_pixel(gx, gz, Color(0.0, 0.0, 0.0, 0.0))
				continue
			var wx: float = player_pos.x + nx * MAP_WORLD_RADIUS
			var h: float = heights[gz * TEX_SIZE + gx]
			var biome: WorldSeedGenerator.Biome = gen.get_biome_at_height(wx, wz, h)
			var col: Color = WorldSeedGenerator.get_biome_color(biome)
			if h < WorldSeedGenerator.SEA_LEVEL - 0.6:
				var dt: float = clampf((-h - 0.6) / 14.0, 0.0, 1.0)
				col = Color(0.16, 0.42, 0.64).lerp(Color(0.07, 0.19, 0.36), dt)
			else:
				var h_l: float = heights[gz * TEX_SIZE + maxi(0, gx - 1)]
				var h_r: float = heights[gz * TEX_SIZE + mini(TEX_SIZE - 1, gx + 1)]
				var h_u: float = heights[maxi(0, gz - 1) * TEX_SIZE + gx]
				var h_d: float = heights[mini(TEX_SIZE - 1, gz + 1) * TEX_SIZE + gx]
				var shade: float = clampf((h_l - h_r + h_u - h_d) * 0.032, -0.26, 0.26)
				col = col.lightened(shade) if shade > 0.0 else col.darkened(-shade)
				if h < 1.1:
					col = col.lerp(Color(0.84, 0.76, 0.56), 0.50)
			col.a = 1.0
			_map_image.set_pixel(gx, gz, col)

	if _map_texture == null:
		_map_texture = ImageTexture.create_from_image(_map_image)
	else:
		_map_texture.update(_map_image)


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.5 - 6.0

	# Base ocean/slate circle backing
	draw_circle(center, radius, Color(0.08, 0.16, 0.24, 0.94))

	if _map_texture != null:
		var map_rect: Rect2 = Rect2(center - Vector2(radius, radius), Vector2(radius * 2.0, radius * 2.0))
		draw_texture_rect(_map_texture, map_rect, false)

	# Subtle radar ring lines & bronze bezel
	draw_arc(center, radius * 0.5, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.12), 1.0)
	draw_arc(center, radius, 0.0, TAU, 40, Color(0.78, 0.60, 0.30, 0.95), 2.5)
	draw_arc(center, radius + 2.0, 0.0, TAU, 40, Color(0.05, 0.06, 0.08, 0.85), 1.5)

	# Sacrificial Stones origin cross (gold)
	var ox: float = (-player_pos.x / MAP_WORLD_RADIUS) * radius
	var oz: float = (-player_pos.z / MAP_WORLD_RADIUS) * radius
	var o_vec: Vector2 = Vector2(ox, oz)
	if o_vec.length() <= radius - 5.0:
		var op: Vector2 = center + o_vec
		draw_line(op + Vector2(-4.0, 0.0), op + Vector2(4.0, 0.0), Color(1.0, 0.88, 0.25), 2.0)
		draw_line(op + Vector2(0.0, -4.0), op + Vector2(0.0, 4.0), Color(1.0, 0.88, 0.25), 2.0)

	# Remote co-op players (teal dots)
	for rpos: Vector3 in remote_positions:
		var rv: Vector2 = Vector2(
			((rpos.x - player_pos.x) / MAP_WORLD_RADIUS) * radius,
			((rpos.z - player_pos.z) / MAP_WORLD_RADIUS) * radius
		)
		if rv.length() > radius - 5.0:
			rv = rv.normalized() * (radius - 5.0)
		draw_circle(center + rv, 3.6, Color(0.28, 0.96, 0.88))
		draw_arc(center + rv, 4.2, 0.0, TAU, 12, Color(0.0, 0.0, 0.0, 0.7), 1.0)

	# Last death marker (bright magenta X, clamped to rim if outside minimap)
	if SaveManager.has_last_death_position():
		var dpos: Vector3 = SaveManager.get_last_death_position()
		var dv: Vector2 = Vector2(
			((dpos.x - player_pos.x) / MAP_WORLD_RADIUS) * radius,
			((dpos.z - player_pos.z) / MAP_WORLD_RADIUS) * radius
		)
		if dv.length() > radius - 6.0:
			dv = dv.normalized() * (radius - 6.0)
		var dc: Vector2 = center + dv
		var xr: float = 4.0
		draw_line(dc + Vector2(-xr, -xr), dc + Vector2(xr, xr), Color(0.08, 0.0, 0.06, 0.85), 3.0)
		draw_line(dc + Vector2(-xr, xr), dc + Vector2(xr, -xr), Color(0.08, 0.0, 0.06, 0.85), 3.0)
		draw_line(dc + Vector2(-xr, -xr), dc + Vector2(xr, xr), Color(1.0, 0.25, 0.72), 1.6)
		draw_line(dc + Vector2(-xr, xr), dc + Vector2(xr, -xr), Color(1.0, 0.25, 0.72), 1.6)

	# Rotating player heading arrow at center
	var fwd: Vector2 = Vector2(-sin(player_yaw), -cos(player_yaw)).normalized()
	var right: Vector2 = Vector2(-fwd.y, fwd.x)
	var arrow: PackedVector2Array = PackedVector2Array([
		center + fwd * 8.0,
		center - fwd * 5.0 + right * 4.5,
		center - fwd * 2.5,
		center - fwd * 5.0 - right * 4.5,
	])
	draw_colored_polygon(arrow, Color.WHITE)

	# Wind direction pointer on rim (sky blue)
	var w_norm: Vector2 = wind_dir.normalized() if wind_dir.length_squared() > 0.001 else Vector2(0.0, -1.0)
	var w_tip: Vector2 = center + w_norm * (radius + 1.0)
	var w_perp: Vector2 = Vector2(-w_norm.y, w_norm.x)
	var wind_tri: PackedVector2Array = PackedVector2Array([
		w_tip + w_norm * 4.0,
		w_tip - w_norm * 5.0 + w_perp * 3.5,
		w_tip - w_norm * 5.0 - w_perp * 3.5,
	])
	draw_colored_polygon(wind_tri, Color(0.45, 0.88, 1.0))

	# North indicator
	var font: Font = ThemeDB.fallback_font
	if font != null:
		draw_string(font, center + Vector2(-4.0, -radius + 12.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.88, 0.45))
