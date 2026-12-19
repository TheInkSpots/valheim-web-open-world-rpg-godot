class_name HudCompassBar
extends Control
## Custom-drawn Nordic Compass Strip at top-center showing cardinal headings,
## wind direction tick, Sacrificial Stones origin, Vegvisir-discovered Boss Altars,
## and nearby remote co-op Vikings.

const HALF_FOV_RAD: float = deg_to_rad(75.0)
const CARDINALS: Array[Dictionary] = [
	{"label": "N", "yaw": 0.0, "major": true},
	{"label": "NW", "yaw": PI * 0.25, "major": false},
	{"label": "W", "yaw": PI * 0.5, "major": true},
	{"label": "SW", "yaw": PI * 0.75, "major": false},
	{"label": "S", "yaw": PI, "major": true},
	{"label": "SE", "yaw": -PI * 0.75, "major": false},
	{"label": "E", "yaw": -PI * 0.5, "major": true},
	{"label": "NE", "yaw": -PI * 0.25, "major": false},
]

var player_pos: Vector3 = Vector3.ZERO
var player_yaw: float = 0.0
var wind_dir: Vector2 = Vector2(0.7, 0.7)
var boss_altars: Dictionary = {} # boss_id -> {"x": float, "z": float}
var remote_positions: Array[Vector3] = []


func _ready() -> void:
	custom_minimum_size = Vector2(280, 34)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func update_state(p_pos: Vector3, p_yaw: float, p_wind: Vector2, p_altars: Dictionary, p_remotes: Array[Vector3]) -> void:
	player_pos = p_pos
	player_yaw = p_yaw
	wind_dir = p_wind
	boss_altars = p_altars
	remote_positions = p_remotes
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var cx: float = w * 0.5

	# Dark Nordic backdrop with bronze hairline borders
	draw_rect(Rect2(0.0, 0.0, w, h), Color(0.06, 0.08, 0.11, 0.78), true)
	draw_line(Vector2(0.0, 0.5), Vector2(w, 0.5), Color(0.74, 0.58, 0.30, 0.85), 1.5)
	draw_line(Vector2(0.0, h - 0.5), Vector2(w, h - 0.5), Color(0.74, 0.58, 0.30, 0.85), 1.5)

	var font: Font = ThemeDB.fallback_font

	# Cardinal & intercardinal headings
	for entry: Dictionary in CARDINALS:
		var ang: float = float(entry["yaw"])
		var diff: float = wrapf(player_yaw - ang, -PI, PI)
		if absf(diff) > HALF_FOV_RAD:
			continue
		var px: float = cx + (diff / HALF_FOV_RAD) * (cx - 14.0)
		var is_major: bool = bool(entry["major"])
		var lbl: String = String(entry["label"])
		var col: Color = Color(0.98, 0.82, 0.42) if lbl == "N" else (Color(0.92, 0.90, 0.84) if is_major else Color(0.68, 0.72, 0.76, 0.85))
		draw_line(Vector2(px, h - 6.0), Vector2(px, h - 2.0), col, 1.5 if is_major else 1.0)
		if font != null:
			var fsize: int = 12 if is_major else 10
			var tw: float = font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
			draw_string(font, Vector2(px - tw * 0.5, 19.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)

	# Wind direction tick (cyan)
	var wind_yaw: float = atan2(-wind_dir.x, -wind_dir.y)
	var w_diff: float = wrapf(player_yaw - wind_yaw, -PI, PI)
	if absf(w_diff) <= HALF_FOV_RAD:
		var wx: float = cx + (w_diff / HALF_FOV_RAD) * (cx - 14.0)
		draw_circle(Vector2(wx, 5.5), 3.0, Color(0.45, 0.86, 1.0))

	# Sacrificial Stones origin (0, 0) gold marker
	var origin_dx: float = -player_pos.x
	var origin_dz: float = -player_pos.z
	if (origin_dx * origin_dx + origin_dz * origin_dz) > 16.0:
		var o_yaw: float = atan2(-origin_dx, -origin_dz)
		var o_diff: float = wrapf(player_yaw - o_yaw, -PI, PI)
		if absf(o_diff) <= HALF_FOV_RAD:
			var ox: float = cx + (o_diff / HALF_FOV_RAD) * (cx - 14.0)
			draw_circle(Vector2(ox, h - 7.0), 3.5, Color(1.0, 0.86, 0.25))

	# Discovered Boss Altars (red diamonds)
	for bid: Variant in boss_altars.keys():
		var altar: Variant = boss_altars[bid]
		if not (altar is Dictionary):
			continue
		var ad: Dictionary = altar as Dictionary
		var adx: float = float(ad.get("x", 0.0)) - player_pos.x
		var adz: float = float(ad.get("z", 0.0)) - player_pos.z
		var a_yaw: float = atan2(-adx, -adz)
		var a_diff: float = wrapf(player_yaw - a_yaw, -PI, PI)
		if absf(a_diff) <= HALF_FOV_RAD:
			var ax: float = cx + (a_diff / HALF_FOV_RAD) * (cx - 14.0)
			var pts: PackedVector2Array = PackedVector2Array([
				Vector2(ax, h - 12.0),
				Vector2(ax + 4.0, h - 7.5),
				Vector2(ax, h - 3.0),
				Vector2(ax - 4.0, h - 7.5),
			])
			draw_colored_polygon(pts, Color(0.96, 0.26, 0.22))

	# Remote Co-op Players (bright teal dots)
	for rpos: Vector3 in remote_positions:
		var rdx: float = rpos.x - player_pos.x
		var rdz: float = rpos.z - player_pos.z
		if (rdx * rdx + rdz * rdz) < 1.0:
			continue
		var r_yaw: float = atan2(-rdx, -rdz)
		var r_diff: float = wrapf(player_yaw - r_yaw, -PI, PI)
		if absf(r_diff) <= HALF_FOV_RAD:
			var rx: float = cx + (r_diff / HALF_FOV_RAD) * (cx - 14.0)
			draw_circle(Vector2(rx, h - 7.5), 3.6, Color(0.32, 0.96, 0.86))

	# Center facing notch
	var notch: PackedVector2Array = PackedVector2Array([
		Vector2(cx - 4.0, 0.0),
		Vector2(cx + 4.0, 0.0),
		Vector2(cx, 6.0),
	])
	draw_colored_polygon(notch, Color(0.98, 0.88, 0.56))
