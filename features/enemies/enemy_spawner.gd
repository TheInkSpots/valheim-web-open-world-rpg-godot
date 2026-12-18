class_name EnemySpawner
extends Node3D
## Zone-aware enemy & Forsaken Boss spawner.
## Enforces Safe Zone radius around origin & player Beds, spawns starred variants at night,
## and caps active enemies to protect WebGL 2.0 frame budgets.

const MAX_ACTIVE_ENEMIES: int = 16
const SAFE_ZONE_RADIUS: float = 24.0
const SPAWN_INTERVAL: float = 6.5

var world_streamer: WorldStreamer
var player_target: Node3D
var _timer: float = 2.0


func _ready() -> void:
	add_to_group(&"boss_spawner_listeners")


func initialize(streamer: WorldStreamer, player: Node3D) -> void:
	world_streamer = streamer
	player_target = player


func _process(delta: float) -> void:
	if world_streamer == null or player_target == null or not is_instance_valid(player_target):
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = SPAWN_INTERVAL
	_despawn_far_enemies()
	_try_spawn_near_player()


func spawn_forsaken_boss(boss_id: StringName, spawn_pos: Vector3) -> BossController:
	var boss: BossController = BossController.new()
	boss.configure_boss(boss_id)
	add_child(boss)
	var ground_y: float = world_streamer.get_height_at(spawn_pos.x, spawn_pos.z) if world_streamer != null else spawn_pos.y
	boss.global_position = Vector3(spawn_pos.x, maxf(spawn_pos.y, ground_y + 0.5), spawn_pos.z)
	return boss


func _try_spawn_near_player() -> void:
	var active: Array[Node] = get_tree().get_nodes_in_group(&"enemies")
	if active.size() >= MAX_ACTIVE_ENEMIES:
		return

	var ang: float = randf() * TAU
	var dist: float = randf_range(22.0, 48.0)
	var wx: float = player_target.global_position.x + cos(ang) * dist
	var wz: float = player_target.global_position.z + sin(ang) * dist

	# Enforce Safe Zones around Sacrificial Stones origin & placed Beds
	if Vector2(wx, wz).length() < SAFE_ZONE_RADIUS:
		return
	for bp: Node in get_tree().get_nodes_in_group(&"player_beds"):
		if bp is Node3D and (bp as Node3D).global_position.distance_to(Vector3(wx, player_target.global_position.y, wz)) < SAFE_ZONE_RADIUS:
			return

	var wy: float = world_streamer.get_height_at(wx, wz)
	var biome: WorldSeedGenerator.Biome = world_streamer.get_biome_at(wx, wz)
	if biome == WorldSeedGenerator.Biome.OCEAN and wy > -2.5:
		return

	var arch: StringName = _pick_enemy_for_biome(biome)
	if arch == &"":
		return

	# Starred variants spawn more frequently at night (CONTEXT.md)
	var stars: int = 0
	var star_roll: float = randf()
	if WorldClock.is_night():
		if star_roll < 0.14:
			stars = 2
		elif star_roll < 0.42:
			stars = 1
	elif star_roll < 0.08:
		stars = 1

	var enemy: EnemyBase = EnemyBase.new()
	enemy.configure_archetype(arch, stars)
	add_child(enemy)
	enemy.global_position = Vector3(wx, maxf(wy + 0.5, WorldSeedGenerator.SEA_LEVEL + 0.5), wz)


func _pick_enemy_for_biome(biome: WorldSeedGenerator.Biome) -> StringName:
	var r: float = randf()
	match biome:
		WorldSeedGenerator.Biome.MEADOWS:
			if r < 0.42:
				return &"greyling"
			if r < 0.72:
				return &"boar"
			return &"deer"
		WorldSeedGenerator.Biome.BLACK_FOREST:
			if r < 0.52:
				return &"greydwarf"
			if r < 0.84:
				return &"skeleton"
			return &"troll"
		WorldSeedGenerator.Biome.SWAMPS:
			return &"draugr" if r < 0.65 else &"blob"
		WorldSeedGenerator.Biome.MOUNTAINS:
			return &"wolf"
		WorldSeedGenerator.Biome.PLAINS:
			return &"fuling"
		WorldSeedGenerator.Biome.MISTLANDS:
			return &"seeker"
		WorldSeedGenerator.Biome.ASHLANDS:
			return &"charred"
		WorldSeedGenerator.Biome.DEEP_NORTH:
			return &"frost_giant"
		WorldSeedGenerator.Biome.OCEAN:
			return &"sea_serpent" if r < 0.25 else &""
	return &"greyling"


func _despawn_far_enemies() -> void:
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		if node is BossController:
			continue
		if node is Node3D and (node as Node3D).global_position.distance_to(player_target.global_position) > 95.0:
			node.queue_free()
