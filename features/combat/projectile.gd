class_name Projectile
extends Area3D
## Physics projectile for Bows (gravity arc), Crossbows (flat), Fireballs (AoE),
## Frost Bolts, and Thrown Spears.
## V8: Supports Object Pooling via `ProjectilePool` (`activate()` / `reset()`) and
## shares Flyweight arrow/orb meshes across every projectile instance.

static var _arrow_mesh: BoxMesh = null
static var _orb_mesh: SphereMesh = null

var velocity: Vector3 = Vector3.ZERO
var gravity_scale: float = 1.0
var damage_data: DamageData
var aoe_radius: float = 0.0
var max_lifetime: float = 7.0
var shooter: Node = null
var color: Color = Color(0.95, 0.85, 0.5)
var ignore_enemies: bool = false
var _age: float = 0.0
var _hit_processed: bool = false
var _pool: Node = null
var _col_shape: CollisionShape3D = null
var _sphere_shape: SphereShape3D = null
var _mesh_inst: MeshInstance3D = null


func setup(
	p_vel: Vector3,
	p_gravity: float,
	p_damage: DamageData,
	p_shooter: Node,
	p_color: Color,
	p_aoe: float = 0.0
) -> void:
	velocity = p_vel
	gravity_scale = p_gravity
	damage_data = p_damage
	shooter = p_shooter
	color = p_color
	aoe_radius = p_aoe


func activate(
	p_pos: Vector3,
	p_vel: Vector3,
	p_gravity: float,
	p_damage: DamageData,
	p_shooter: Node,
	p_color: Color,
	p_aoe: float = 0.0,
	p_ignore_enemies: bool = false,
	p_lifetime: float = 7.0
) -> void:
	setup(p_vel, p_gravity, p_damage, p_shooter, p_color, p_aoe)
	ignore_enemies = p_ignore_enemies
	max_lifetime = p_lifetime
	_age = 0.0
	_hit_processed = false
	global_position = p_pos
	if _col_shape != null and _mesh_inst != null:
		_apply_visual_and_collision()
	visible = true
	set_physics_process(true)
	set_deferred(&"monitoring", true)


func reset() -> void:
	velocity = Vector3.ZERO
	gravity_scale = 1.0
	damage_data = null
	aoe_radius = 0.0
	max_lifetime = 7.0
	shooter = null
	ignore_enemies = false
	_age = 0.0
	_hit_processed = true
	visible = false
	set_physics_process(false)
	set_deferred(&"monitoring", false)


func _ready() -> void:
	_col_shape = CollisionShape3D.new()
	_sphere_shape = SphereShape3D.new()
	_col_shape.shape = _sphere_shape
	add_child(_col_shape)

	_mesh_inst = MeshInstance3D.new()
	add_child(_mesh_inst)

	_apply_visual_and_collision()
	body_entered.connect(_on_body_entered)


func _apply_visual_and_collision() -> void:
	collision_layer = 32 # Layer 6: Projectile
	collision_mask = (1 | 2 | 4) if ignore_enemies else (1 | 2 | 4 | 8) # Terrain, Building, Player[, Enemy]
	if _sphere_shape != null:
		_sphere_shape.radius = 0.28 if aoe_radius <= 0.0 else 0.45
	if _mesh_inst != null:
		if aoe_radius > 0.0:
			if _orb_mesh == null:
				_orb_mesh = SphereMesh.new()
				_orb_mesh.radius = 0.32
				_orb_mesh.height = 0.64
			_mesh_inst.mesh = _orb_mesh
			_mesh_inst.material_override = PixelMaterialLibrary.get_material(&"magic_orb", color, 0.3, color * 1.4)
		else:
			if _arrow_mesh == null:
				_arrow_mesh = BoxMesh.new()
				_arrow_mesh.size = Vector3(0.08, 0.08, 0.85)
			_mesh_inst.mesh = _arrow_mesh
			_mesh_inst.material_override = PixelMaterialLibrary.get_material(&"arrow", color, 0.5, color * 0.25)


func _physics_process(delta: float) -> void:
	if _hit_processed:
		return
	_age += delta
	if _age >= max_lifetime:
		_release()
		return

	var prev_pos: Vector3 = global_position
	velocity.y -= 16.0 * gravity_scale * delta
	var next_pos: Vector3 = prev_pos + velocity * delta
	if get_world_3d() != null and prev_pos.distance_squared_to(next_pos) > 0.0001:
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(prev_pos, next_pos, collision_mask)
		if is_instance_valid(shooter) and shooter is CollisionObject3D:
			rq.exclude = [(shooter as CollisionObject3D).get_rid()]
		var hit: Dictionary = space.intersect_ray(rq)
		if not hit.is_empty():
			global_position = hit["position"] as Vector3
			_on_body_entered(hit.get("collider") as Node3D)
			return
	global_position = next_pos
	if velocity.length_squared() > 0.1:
		look_at(global_position + velocity.normalized(), Vector3.UP)


func _on_body_entered(body: Node3D) -> void:
	if _hit_processed or body == null or (is_instance_valid(shooter) and body == shooter):
		return
	_hit_processed = true

	if aoe_radius > 0.0:
		_trigger_aoe()
	elif body.has_method(&"receive_damage") and damage_data != null:
		body.call(&"receive_damage", damage_data, shooter)
	elif body.has_method(&"take_damage") and damage_data != null:
		body.call(&"take_damage", damage_data)
	_release()


func _release() -> void:
	if _pool != null and is_instance_valid(_pool) and _pool.has_method(&"recycle"):
		_pool.call(&"recycle", self)
	else:
		queue_free()


func _trigger_aoe() -> void:
	if damage_data == null:
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = aoe_radius
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, global_position)
	query.collision_mask = 4 if ignore_enemies else (4 | 8) # Player [+ Enemy]
	var hits: Array[Dictionary] = space.intersect_shape(query, 24)
	for hit: Dictionary in hits:
		var collider: Object = hit.get("collider")
		if is_instance_valid(shooter) and collider == shooter:
			continue
		if collider != null and collider.has_method(&"receive_damage"):
			collider.call(&"receive_damage", damage_data, shooter)
	ProceduralAudio.play_sfx_3d(&"magic_cast", global_position, -4.0)
