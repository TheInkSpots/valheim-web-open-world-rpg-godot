class_name WorldSeedGenerator
extends RefCounted
## Deterministic procedural world generator using FastNoiseLite + radial biome progression
## across a 10,000m circular disc surrounded by an endless waterfall edge.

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
var _detail_noise: FastNoiseLite
var _mountain_noise: FastNoiseLite
var _biome_noise: FastNoiseLite
var _altar_positions: Dictionary = {} # StringName (boss_id) -> Vector3


func _init(p_seed: int = 133742) -> void:
	configure(p_seed)


func configure(p_seed: int) -> void:
	world_seed = p_seed

	_continent_noise = FastNoiseLite.new()
	_continent_noise.seed = world_seed
	_continent_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_continent_noise.frequency = 0.0014
	_continent_noise.fractal_octaves = 4

	_detail_noise = FastNoiseLite.new()
	_detail_noise.seed = world_seed + 101
	_detail_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	_detail_noise.frequency = 0.014
	_detail_noise.fractal_octaves = 3

	_mountain_noise = FastNoiseLite.new()
	_mountain_noise.seed = world_seed + 207
	_mountain_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_mountain_noise.frequency = 0.0032
	_mountain_noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_mountain_noise.fractal_octaves = 3

	_biome_noise = FastNoiseLite.new()
	_biome_noise.seed = world_seed + 313
	_biome_noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	_biome_noise.frequency = 0.0009

	_compute_boss_altars()


func get_height(x: float, z: float) -> float:
	var dist: float = sqrt(x * x + z * z)
	# Waterfall edge drop-off at rim of the 10km disc
	if dist > WATERFALL_START:
		var edge_t: float = clampf((dist - WATERFALL_START) / (WORLD_RADIUS - WATERFALL_START), 0.0, 1.0)
		return lerpf(-6.0, -90.0, edge_t * edge_t)

	# Guarantee flat, welcoming central Sacrificial Stones clearing (r < 32m)
	if dist < 24.0:
		return 6.0
	var spawn_island_boost: float = clampf(1.0 - (dist / 260.0), 0.0, 1.0) * 11.0

	var continent: float = _continent_noise.get_noise_2d(x, z) # -1..1
	var detail: float = _detail_noise.get_noise_2d(x, z) * 4.2
	var ridge: float = maxf(0.0, _mountain_noise.get_noise_2d(x, z))

	var base_h: float = continent * 22.0 + detail + spawn_island_boost

	# Mountains rise sharply at mid-outer radii where ridge noise peaks
	if dist > 420.0 and base_h > 4.0 and ridge > 0.56:
		var m_factor: float = clampf((ridge - 0.56) / 0.44, 0.0, 1.0)
		base_h += m_factor * m_factor * 46.0

	# Blend smoothly out of the Sacrificial Stones clearing
	if dist < 44.0:
		var blend: float = clampf((dist - 24.0) / 20.0, 0.0, 1.0)
		base_h = lerpf(6.0, base_h, blend * blend * (3.0 - 2.0 * blend))

	return base_h


func get_biome(x: float, z: float) -> Biome:
	var dist: float = sqrt(x * x + z * z)
	var h: float = get_height(x, z)

	if h < SEA_LEVEL - 0.6:
		return Biome.OCEAN

	# Center always spawns Meadows
	if dist < 170.0:
		return Biome.MEADOWS

	# Polar caps: Deep North (-Z) and Ashlands (+Z)
	if dist > 4800.0 and z < -2800.0:
		return Biome.DEEP_NORTH
	if dist > 4800.0 and z > 2800.0:
		return Biome.ASHLANDS

	# High elevation = Mountains (tier 4+)
	if h > 25.0 and dist > 420.0:
		return Biome.MOUNTAINS

	var b_val: float = _biome_noise.get_noise_2d(x, z) # roughly -1..1

	if dist < 480.0:
		return Biome.BLACK_FOREST if b_val > -0.1 else Biome.MEADOWS
	if dist < 1300.0:
		if b_val < -0.35:
			return Biome.MEADOWS
		if b_val < 0.25:
			return Biome.BLACK_FOREST
		return Biome.SWAMPS
	if dist < 2600.0:
		if b_val < -0.25:
			return Biome.SWAMPS
		if b_val < 0.35:
			return Biome.PLAINS
		return Biome.BLACK_FOREST
	# Outer ring: Mistlands & Plains
	if b_val < 0.25:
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
		for _attempt: int in range(24):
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
