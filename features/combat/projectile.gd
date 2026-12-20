class_name Projectile
extends Area3D
## Physics projectile for Bows (gravity arc), Crossbows (flat), Fireballs (AoE),
## Frost Bolts, and Thrown Spears.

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


func _ready() -> void:
	collision_layer = 32 # Layer 6: Projectile
	collision_mask = (1 | 2 | 4) if ignore_enemies else (1 | 2 | 4 | 8) # Terrain, Building, Player[, Enemy]

	var col: CollisionShape3D = CollisionShape3D.new()
	var s: SphereShape3D = SphereShape3D.new()
	s.radius = 0.28 if aoe_radius <= 0.0 else 0.45
	col.shape = s
	add_child(col)

	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	if aoe_radius > 0.0:
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = 0.32
		sm.height = 0.64
		mesh_inst.mesh = sm
		mesh_inst.material_override = PixelMaterialLibrary.get_material(&"magic_orb", color, 0.3, color * 1.4)
	else:
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(0.08, 0.08, 0.85)
		mesh_inst.mesh = bm
		mesh_inst.material_override = PixelMaterialLibrary.get_material(&"arrow", color, 0.5, color * 0.25)
	add_child(mesh_inst)

	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _hit_processed:
		return
	_age += delta
	if _age >= max_lifetime:
		queue_free()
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
