class_name HudVitalsOrb
extends Control
## Custom-drawn circular Nordic vitals medallion inspired by doc/img/HUD1.png.
## Renders left crimson HP arc (+ blood shield halo), right gold Stamina arc,
## optional bottom violet Eitr arc, double bronze bezel, and crisp numeric center text.

var hp: float = 25.0
var max_hp: float = 25.0
var blood_shield: float = 0.0
var stamina: float = 100.0
var max_stamina: float = 100.0
var eitr: float = 0.0
var max_eitr: float = 0.0
var armor_val: float = 0.0
var chill_ratio: float = 0.0
var chill_stage: int = 0


func _ready() -> void:
	custom_minimum_size = Vector2(104, 104)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_vitals(p_hp: float, p_max_hp: float, p_shield: float, p_stam: float, p_max_stam: float, p_eitr: float, p_max_eitr: float, p_armor: float = -1.0) -> void:
	hp = p_hp
	max_hp = maxf(1.0, p_max_hp)
	blood_shield = p_shield
	stamina = p_stam
	max_stamina = maxf(1.0, p_max_stam)
	eitr = p_eitr
	max_eitr = maxf(0.0, p_max_eitr)
	if p_armor >= 0.0:
		armor_val = p_armor
	queue_redraw()


func set_chill(value: float, stage: int) -> void:
	chill_ratio = clampf(value / 100.0, 0.0, 1.0)
	chill_stage = stage
	queue_redraw()


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * 0.5 - 6.0

	# Dark obsidian medallion backing
	draw_circle(c, r + 3.0, Color(0.04, 0.03, 0.02, 0.88))
	draw_circle(c, r - 2.0, Color(0.09, 0.07, 0.05, 0.94))

	var hp_ratio: float = clampf(hp / max_hp, 0.0, 1.0)
	var st_ratio: float = clampf(stamina / max_stamina, 0.0, 1.0)
	var arc_r: float = r - 7.0
	var arc_w: float = 8.0

	# Track grooves
	draw_arc(c, arc_r, deg_to_rad(108.0), deg_to_rad(252.0), 24, Color(0.20, 0.08, 0.08, 0.85), arc_w)
	draw_arc(c, arc_r, deg_to_rad(-72.0), deg_to_rad(72.0), 24, Color(0.20, 0.16, 0.06, 0.85), arc_w)

	# Left semicircle: HP (fills bottom -> top)
	if hp_ratio > 0.01:
		var hp_start: float = deg_to_rad(108.0)
		var hp_end: float = lerpf(hp_start, deg_to_rad(252.0), hp_ratio)
		draw_arc(c, arc_r, hp_start, hp_end, 24, Color(0.84, 0.18, 0.16), arc_w)
	if blood_shield > 0.5:
		draw_arc(c, arc_r + 5.5, deg_to_rad(108.0), deg_to_rad(252.0), 24, Color(0.95, 0.28, 0.56, 0.92), 2.5)

	# Right semicircle: Stamina (fills bottom -> top)
	if st_ratio > 0.01:
		var st_col: Color = Color(1.0, 0.48, 0.28) if st_ratio < 0.2 else Color(0.92, 0.74, 0.18)
		var st_start: float = deg_to_rad(72.0)
		var st_end: float = lerpf(st_start, deg_to_rad(-72.0), st_ratio)
		draw_arc(c, arc_r, st_end, st_start, 24, st_col, arc_w)

	# Optional inner bottom arc: Eitr
	if max_eitr > 0.0:
		var ei_ratio: float = clampf(eitr / max_eitr, 0.0, 1.0)
		draw_arc(c, arc_r - 9.0, deg_to_rad(40.0), deg_to_rad(140.0), 20, Color(0.18, 0.08, 0.28, 0.85), 4.0)
		if ei_ratio > 0.01:
			draw_arc(c, arc_r - 9.0, deg_to_rad(140.0) - deg_to_rad(100.0) * ei_ratio, deg_to_rad(140.0), 20, Color(0.68, 0.30, 0.96), 4.0)

	# Double gilded bronze bezel + 4 cardinal ticks
	draw_arc(c, r, 0.0, TAU, 40, Color(0.76, 0.58, 0.30, 0.95), 2.4)
	if chill_ratio > 0.01:
		var frost_col: Color = Color(0.42, 0.86, 1.0, 0.92) if chill_stage < 2 else Color(0.72, 0.95, 1.0, 0.98)
		draw_arc(c, r + 4.0, deg_to_rad(-90.0), deg_to_rad(-90.0) + TAU * chill_ratio, 32, frost_col, 3.0)
	draw_arc(c, r - 12.5, 0.0, TAU, 36, Color(0.50, 0.38, 0.22, 0.70), 1.2)
	for i: int in range(4):
		var ang: float = float(i) * PI * 0.5
		var dir: Vector2 = Vector2(cos(ang), sin(ang))
		draw_line(c + dir * (r - 2.0), c + dir * (r + 3.0), Color(0.96, 0.80, 0.44), 2.0)

	# Center numbers
	var font: Font = ThemeDB.fallback_font
	if font != null:
		var top_txt: String = "%d | %d" % [int(ceil(hp)), int(round(stamina))]
		var tw: float = font.get_string_size(top_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(font, c + Vector2(-tw * 0.5, 3.0), top_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.98, 0.94, 0.86))
		var sub_txt: String = "%dE" % int(round(eitr)) if max_eitr > 0.0 else "A%d" % int(round(armor_val))
		var sw: float = font.get_string_size(sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var sub_col: Color = Color(0.80, 0.52, 1.0) if max_eitr > 0.0 else Color(0.78, 0.72, 0.60)
		draw_string(font, c + Vector2(-sw * 0.5, 17.0), sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, sub_col)
