class_name WorldSeedGenerator
extends RefCounted
## Deterministic procedural world generator across a 10,000m circular disc.
## Combines domain-warped continents, carved winding rivers, stepped bluffs,
## ridged alpine peaks, two-field (moisture + temperature) biome transitions,
## and deterministic chunk landmarks.

enum Biome {
	MEADOWS = 0,
	BLACK_FOREST = 1,
	SWAMPS = 2,
	MOUNTAINS = 3,
	PLAINS = 4,
	OCEAN = 5,
	MISTLANDS = 6,
	ASHLANDS = 7,
	DEEP_NORTH = 8,
}

const WORLD_RADIUS: float = 10000.0
const WATERFALL_START: float = 9650.0
const SEA_LEVEL: float = 0.0
const CHUNK_SIZE: float = 64.0

var world_seed: int = 133742
var _continent_noise: FastNoiseLite
var _warp_noise: FastNoiseLite
var _detail_noise: FastNoiseLite
var _mountain_noise: FastNoiseLite
var _biome_noise: FastNoiseLite
var _river_noise: FastNoiseLite
var _temp_noise: FastNoiseLite
var _altar_positions: Dictionary = {} # StringName (boss_id) -> Vector3


func _init(p_seed: int = 133742) -> void:
	configure(p_seed)


func configure(p_seed: int) -> void:
	world_seed = p_seed

	_continent_noise = FastNoiseLite.new()
	_continent_noise.seed = world_seed
	_continent_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_continent_noise.frequency = 0.0012
	_continent_noise.fractal_octaves = 5

	_warp_noise = FastNoiseLite.new()
	_warp_noise.seed = world_seed + 53
	_warp_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_warp_noise.frequency = 0.0022
	_warp_noise.fractal_octaves = 2

	_detail_noise = FastNoiseLite.new()
	_detail_noise.seed = world_seed + 101
	_detail_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	_detail_noise.frequency = 0.015
	_detail_noise.fractal_octaves = 4

	_mountain_noise = FastNoiseLite.new()
	_mountain_noise.seed = world_seed + 207
	_mountain_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_mountain_noise.frequency = 0.0030
	_mountain_noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_mountain_noise.fractal_octaves = 4

	_biome_noise = FastNoiseLite.new()
	_biome_noise.seed = world_seed + 313
	_biome_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_biome_noise.frequency = 0.0011
	_biome_noise.fractal_octaves = 3

	_river_noise = FastNoiseLite.new()
	_river_noise.seed = world_seed + 419
	_river_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_river_noise.frequency = 0.0018
	_river_noise.fractal_octaves = 2

	_temp_noise = FastNoiseLite.new()
	_temp_noise.seed = world_seed + 521
	_temp_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_temp_noise.frequency = 0.0013
	_temp_noise.fractal_octaves = 2

	_compute_boss_altars()


func _warp_coords(x: float, z: float) -> Vector2:
	var wx: float = _warp_noise.get_noise_2d(x, z) * 95.0
	var wz: float = _warp_noise.get_noise_2d(x + 731.7, z - 519.3) * 95.0
	return Vector2(x + wx, z + wz)


func get_height(x: float, z: float) -> float:
	var dist: float = sqrt(x * x + z * z)
	# Waterfall edge drop-off at rim of the 10km disc
	if dist > WATERFALL_START:
		var edge_t: float = clampf((dist - WATERFALL_START) / (WORLD_RADIUS - WATERFALL_START), 0.0, 1.0)
		return lerpf(-6.0, -90.0, edge_t * edge_t)

	# Guarantee flat, welcoming central Sacrificial Stones clearing (r < 24m)
	if dist < 24.0:
		return 6.0

	var spawn_island_boost: float = clampf(1.0 - (dist / 240.0), 0.0, 1.0) * 11.5
	var warped: Vector2 = _warp_coords(x, z)
	var sx: float = warped.x
	var sz: float = warped.y

	var continent: float = _continent_noise.get_noise_2d(sx, sz)
	var detail: float = _detail_noise.get_noise_2d(sx, sz) * 5.2
	var ridge: float = maxf(0.0, _mountain_noise.get_noise_2d(sx, sz))

	var base_h: float = continent * 24.0 + detail + spawn_island_boost

	# Subtle stepped plateau bluffs on mid-elevation hills for stronger silhouette relief
	if dist > 60.0 and base_h > 7.5 and base_h < 22.0:
		var terraced: float = roundf(base_h / 4.5) * 4.5
		base_h = lerpf(base_h, terraced, 0.22)

	# Dramatic ridged alpine peaks at outer-mid radii
	if dist > 340.0 and base_h > 2.5 and ridge > 0.50:
		var m_factor: float = clampf((ridge - 0.50) / 0.50, 0.0, 1.0)
		base_h += pow(m_factor, 1.8) * 58.0

	# Winding navigable river channels carved through lowlands and valleys
	if dist > 56.0 and base_h < 14.0:
		var rv: float = absf(_river_noise.get_noise_2d(sx, sz))
		if rv < 0.085:
			var bank_t: float = 1.0 - (rv / 0.085)
			var smooth_bank: float = bank_t * bank_t * (3.0 - 2.0 * bank_t)
			var fade_spawn: float = clampf((dist - 56.0) / 48.0, 0.0, 1.0)
			var fade_alt: float = clampf((14.0 - base_h) / 6.0, 0.0, 1.0)
			base_h = lerpf(base_h, -2.4, smooth_bank * fade_spawn * fade_alt)

	# Blend smoothly out of the Sacrificial Stones clearing
	if dist < 44.0:
		var blend: float = clampf((dist - 24.0) / 20.0, 0.0, 1.0)
		base_h = lerpf(6.0, base_h, blend * blend * (3.0 - 2.0 * blend))

	return base_h


func get_biome(x: float, z: float) -> Biome:
	return get_biome_at_height(x, z, get_height(x, z))


func get_biome_at_height(x: float, z: float, h: float) -> Biome:
	if h < SEA_LEVEL - 0.6:
		return Biome.OCEAN

	var dist: float = sqrt(x * x + z * z)
	# Center always spawns Meadows
	if dist < 140.0:
		return Biome.MEADOWS

	# Polar caps: Deep North (-Z) and Ashlands (+Z)
	if dist > 4800.0 and z < -2800.0:
		return Biome.DEEP_NORTH
	if dist > 4800.0 and z > 2800.0:
		return Biome.ASHLANDS

	# High elevation = Mountains (tier 4+)
	if h > 24.0 and dist > 340.0:
		return Biome.MOUNTAINS

	var warped: Vector2 = _warp_coords(x, z)
	var moisture: float = _biome_noise.get_noise_2d(warped.x, warped.y)
	var temp: float = _temp_noise.get_noise_2d(warped.x + 191.3, warped.y + 377.9)

	if dist < 460.0:
		return Biome.BLACK_FOREST if (moisture + temp * 0.35) > -0.08 else Biome.MEADOWS
	if dist < 1350.0:
		if h < 4.5 and moisture > 0.08:
			return Biome.SWAMPS
		if moisture < -0.28 and temp > -0.15:
			return Biome.MEADOWS
		if moisture > 0.30 and temp < 0.25:
			return Biome.SWAMPS
		return Biome.BLACK_FOREST
	if dist < 2700.0:
		if h < 4.2 and moisture > 0.12:
			return Biome.SWAMPS
		if moisture > 0.28 and temp < 0.05:
			return Biome.BLACK_FOREST
		if moisture < -0.18 or temp > 0.12:
			return Biome.PLAINS
		return Biome.SWAMPS if temp < -0.12 else Biome.PLAINS

	# Outer ring: Mistlands & Plains interplay driven by moisture + temperature
	if moisture > -0.10 or temp < 0.08:
		return Biome.MISTLANDS
	return Biome.PLAINS


static func get_biome_name(biome: Biome) -> String:
	match biome:
		Biome.MEADOWS:
			return "Meadows"
		Biome.BLACK_FOREST:
			return "Black Forest"
		Biome.SWAMPS:
			return "Swamps"
		Biome.MOUNTAINS:
			return "Mountains"
		Biome.PLAINS:
			return "Plains"
		Biome.OCEAN:
			return "Ocean"
		Biome.MISTLANDS:
			return "Mistlands"
		Biome.ASHLANDS:
			return "Ashlands"
		Biome.DEEP_NORTH:
			return "Deep North"
	return "Meadows"


static func get_biome_color(biome: Biome) -> Color:
	match biome:
		Biome.MEADOWS:
			return Color(0.32, 0.56, 0.24)
		Biome.BLACK_FOREST:
			return Color(0.16, 0.33, 0.18)
		Biome.SWAMPS:
			return Color(0.24, 0.30, 0.20)
		Biome.MOUNTAINS:
			return Color(0.84, 0.88, 0.94)
		Biome.PLAINS:
			return Color(0.72, 0.62, 0.26)
		Biome.OCEAN:
			return Color(0.12, 0.32, 0.56)
		Biome.MISTLANDS:
			return Color(0.32, 0.26, 0.42)
		Biome.ASHLANDS:
			return Color(0.36, 0.18, 0.14)
		Biome.DEEP_NORTH:
			return Color(0.72, 0.86, 0.96)
	return Color(0.32, 0.56, 0.24)


static func get_biome_tier(biome: Biome) -> int:
	match biome:
		Biome.MEADOWS:
			return 1
		Biome.BLACK_FOREST:
			return 2
		Biome.SWAMPS:
			return 3
		Biome.MOUNTAINS:
			return 4
		Biome.PLAINS:
			return 5
		Biome.MISTLANDS:
			return 6
		Biome.ASHLANDS:
			return 7
		Biome.DEEP_NORTH:
			return 8
		_:
			return 2


func get_landmark_for_chunk(coords: Vector2i) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = (world_seed * 1103515245) ^ (coords.x * 73856093) ^ (coords.y * 19349663) ^ 0x5A17
	if rng.randf() >= 0.28:
		return {}

	var lx: float = rng.randf_range(16.0, CHUNK_SIZE - 16.0)
	var lz: float = rng.randf_range(16.0, CHUNK_SIZE - 16.0)
	var wx: float = float(coords.x) * CHUNK_SIZE + lx
	var wz: float = float(coords.y) * CHUNK_SIZE + lz
	if sqrt(wx * wx + wz * wz) <= 38.0:
		return {}

	var h: float = get_height(wx, wz)
	if h < 1.5:
		return {}
	# Require reasonably gentle ground so ruins do not float off steep cliffs
	if absf(get_height(wx + 4.0, wz) - h) >= 3.0 or absf(get_height(wx, wz + 4.0) - h) >= 3.0:
		return {}

	var pos: Vector3 = Vector3(wx, h, wz)
	for altar_var: Variant in _altar_positions.values():
		var ap: Vector3 = altar_var as Vector3
		if pos.distance_squared_to(ap) < 18.0 * 18.0:
			return {}

	var biome: Biome = get_biome_at_height(wx, wz, h)
	if biome == Biome.OCEAN:
		return {}

	var ltype: StringName
	if h > 9.0 and rng.randf() < 0.45:
		ltype = &"watchtower_ruin"
	else:
		var pick: int = rng.randi_range(0, 2)
		ltype = &"stone_circle" if pick == 0 else (&"viking_ruin" if pick == 1 else &"mineral_grove")

	return {
		"type": ltype,
		"pos": pos,
		"biome": biome,
		"rot_y": rng.randf_range(0.0, TAU),
	}


func get_altar_position(boss_id: StringName) -> Vector3:
	return _altar_positions.get(boss_id, Vector3(95.0, get_height(95.0, 20.0), 20.0))


func get_all_altar_positions() -> Dictionary:
	return _altar_positions


func _compute_boss_altars() -> void:
	_altar_positions.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = world_seed ^ 0xB055
	var targets: Array[Dictionary] = [
		{"id": &"eikthyr", "r_min": 80.0, "r_max": 135.0, "angle_min": 0.0, "angle_max": TAU},
		{"id": &"the_elder", "r_min": 280.0, "r_max": 440.0, "angle_min": 0.0, "angle_max": TAU},
		{"id": &"bonemass", "r_min": 750.0, "r_max": 1150.0, "angle_min": 0.0, "angle_max": TAU},
		{"id": &"moder", "r_min": 1300.0, "r_max": 1900.0, "angle_min": 0.0, "angle_max": TAU},
		{"id": &"yagluth", "r_min": 2100.0, "r_max": 2700.0, "angle_min": 0.0, "angle_max": TAU},
		{"id": &"the_queen", "r_min": 3200.0, "r_max": 4100.0, "angle_min": 0.0, "angle_max": TAU},
		{"id": &"fader", "r_min": 5200.0, "r_max": 6400.0, "angle_min": 0.9, "angle_max": 2.2},
		{"id": &"frost_sovereign", "r_min": 5200.0, "r_max": 6400.0, "angle_min": -2.2, "angle_max": -0.9},
	]
	for t: Dictionary in targets:
		var chosen: Vector3 = Vector3.ZERO
		for _attempt: int in range(48):
			var r: float = rng.randf_range(float(t["r_min"]), float(t["r_max"]))
			var ang: float = rng.randf_range(float(t["angle_min"]), float(t["angle_max"]))
			var wx: float = cos(ang) * r
			var wz: float = sin(ang) * r
			var wy: float = get_height(wx, wz)
			if wy >= SEA_LEVEL + 1.5:
				chosen = Vector3(wx, wy, wz)
				break
		if chosen == Vector3.ZERO:
			var fallback_r: float = float(t["r_min"])
			var fallback_a: float = float(t["angle_min"])
			var fx: float = cos(fallback_a) * fallback_r
			var fz: float = sin(fallback_a) * fallback_r
			chosen = Vector3(fx, maxf(2.0, get_height(fx, fz)), fz)
		_altar_positions[t["id"]] = chosen
