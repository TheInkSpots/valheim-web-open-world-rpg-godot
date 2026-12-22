class_name ProjectilePool
extends Node
## Object Pool for `Projectile` nodes (Object Pooling pattern).
## Recycles arrows, bolts, spears, fireballs, and boss orbs to avoid WebAssembly/GDScript
## node allocation churn during heavy combat.

const MAX_POOL_SIZE: int = 48
const POOL_NODE_NAME: String = "__ProjectilePool"

var _idle: Array[Projectile] = []
var total_spawned: int = 0
var total_reused: int = 0


static func get_or_create(parent: Node) -> ProjectilePool:
	if parent == null:
		return null
	var existing: ProjectilePool = parent.get_node_or_null(POOL_NODE_NAME) as ProjectilePool
	if existing != null and is_instance_valid(existing):
		return existing
	var pool: ProjectilePool = ProjectilePool.new()
	pool.name = POOL_NODE_NAME
	parent.add_child(pool)
	return pool


static func spawn(
	parent: Node,
	p_pos: Vector3,
	p_vel: Vector3,
	p_gravity: float,
	p_damage: DamageData,
	p_shooter: Node,
	p_color: Color,
	p_aoe: float = 0.0,
	p_ignore_enemies: bool = false,
	p_lifetime: float = 7.0
) -> Projectile:
	var pool: ProjectilePool = get_or_create(parent)
	if pool == null:
		return null
	return pool.acquire(p_pos, p_vel, p_gravity, p_damage, p_shooter, p_color, p_aoe, p_ignore_enemies, p_lifetime)


func acquire(
	p_pos: Vector3,
	p_vel: Vector3,
	p_gravity: float,
	p_damage: DamageData,
	p_shooter: Node,
	p_color: Color,
	p_aoe: float = 0.0,
	p_ignore_enemies: bool = false,
	p_lifetime: float = 7.0
) -> Projectile:
	var proj: Projectile = null
	while not _idle.is_empty():
		var cand: Projectile = _idle.pop_back()
		if cand != null and is_instance_valid(cand):
			proj = cand
			total_reused += 1
			break
	if proj == null:
		proj = Projectile.new()
		proj._pool = self
		add_child(proj)
		total_spawned += 1
	proj.activate(p_pos, p_vel, p_gravity, p_damage, p_shooter, p_color, p_aoe, p_ignore_enemies, p_lifetime)
	return proj


func recycle(proj: Projectile) -> void:
	if proj == null or not is_instance_valid(proj):
		return
	proj.reset()
	if _idle.size() < MAX_POOL_SIZE and not _idle.has(proj):
		_idle.append(proj)
	else:
		proj.queue_free()


func get_idle_count() -> int:
	return _idle.size()
