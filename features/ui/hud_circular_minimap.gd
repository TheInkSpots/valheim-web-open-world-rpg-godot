class_name HudCircularMinimap
extends Control
## Custom-drawn Circular Live Biome Minimap in the top-right HUD corner.
## Renders sampled biome colors inside a bronze-framed circle, player heading arrow,
## wind direction rim arrow, Sacrificial Stones marker, and remote co-op Viking dots.

const MAP_WORLD_RADIUS: float = 160.0
const GRID_STEPS: int = 9 # 9x9 cached biome sample cells (cheap for WebGL 2.0)

var player_pos: Vector3 = Vector3.ZERO
var player_yaw: float = 0.0
var wind_dir: Vector2 = Vector2(0.7, 0.7)
var remote_positions: Array[Vector3] = []
var _last_sample_pos: Vector3 = Vector3(999999.0, 0.0, 999999.0)
var _cached_colors: PackedColorArray = PackedColorArray()


func _ready() -> void:
	custom_minimum_size = Vector2(136, 136)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func update_map(streamer: WorldStreamer, p_pos: Vector3, p_yaw: float, p_wind: Vector2, p_remotes: Array[Vector3]) -> void:
	player_pos = p_pos
	player_yaw = p_yaw
	wind_dir = p_wind
	remote_positions = p_remotes

	if streamer != null and streamer.generator != null:
		if _cached_colors.is_empty() or _last_sample_pos.distance_to(p_pos) >= 4.0:
			_last_sample_pos = p_pos
			_resample_biomes(streamer)
	queue_redraw()


func _resample_biomes(streamer: WorldStreamer) -> void:
	var gen: WorldSeedGenerator = streamer.generator
	_cached_colors.resize(GRID_STEPS * GRID_STEPS)
	var half: float = float(GRID_STEPS - 1) * 0.5
	for gz: int in range(GRID_STEPS):
		for gx: int in range(GRID_STEPS):
			var wx: float = player_pos.x + ((float(gx) - half) / half) * MAP_WORLD_RADIUS
			var wz: float = player_pos.z + ((float(gz) - half) / half) * MAP_WORLD_RADIUS
			var biome: WorldSeedGenerator.Biome = gen.get_biome(wx, wz)
			var col: Color = WorldSeedGenerator.get_biome_color(biome)
			_cached_colors[gz * GRID_STEPS + gx] = col


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.5 - 6.0

	# Base ocean/slate circle backing
	draw_circle(center, radius, Color(0.08, 0.16, 0.24, 0.94))

	# Draw sampled biome tiles clipped within the radar circle
	if _cached_colors.size() == GRID_STEPS * GRID_STEPS:
		var cell_px: float = (radius * 2.0) / float(GRID_STEPS)
		var half: float = float(GRID_STEPS) * 0.5
		for gz: int in range(GRID_STEPS):
			for gx: int in range(GRID_STEPS):
				var lx: float = (float(gx) + 0.5 - half) * cell_px
				var lz: float = (float(gz) + 0.5 - half) * cell_px
				var dist: float = sqrt(lx * lx + lz * lz)
				if dist <= radius - 2.0:
					var col: Color = _cached_colors[gz * GRID_STEPS + gx]
					var tile_r: float = clampf(radius - dist, 2.0, cell_px * 0.72)
					draw_circle(center + Vector2(lx, lz), tile_r, col)

	# Subtle radar ring lines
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
