class_name Projectile
extends Area3D
## Physics projectile for Bows (gravity arc), Crossbows (flat), Fireballs (AoE),
## Frost Bolts, and Thrown Spears.
## Supports Object Pooling via `ProjectilePool` (`activate()` / `reset()`), shares
## Flyweight composite arrow/orb/trail meshes, and emits a shadowless dynamic glow
## light + lightweight impact glint flash for crisp visibility under WebGL 2.0.

static var _arrow_mesh: ArrayMesh = null
static var _trail_mesh: ArrayMesh = null
static var _orb_mesh: SphereMesh = null
static var _flash_mesh: SphereMesh = null
static var _trail_mat_cache: Dictionary = {} # rgba32 -> StandardMaterial3D

var velocity: Vector3 = Vector3.ZERO
var gravity_scale: float = 1.0
var damage_data: DamageData
var aoe_radius: float = 0.0
var max_lifetime: float = 7.0
var shooter: Node = null
var color: Color = Color(0.95, 0.85, 0.5)
var ignore_enemies: bool = false
var net_proj_id: int = 0
var is_visual_only: bool = false
var _age: float = 0.0
var _hit_processed: bool = false
var _pool: Node = null
var _col_shape: CollisionShape3D = null
var _sphere_shape: SphereShape3D = null
var _mesh_inst: MeshInstance3D = null
var _trail_mesh_inst: MeshInstance3D = null
var _glow_light: OmniLight3D = null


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
	if velocity.length_squared() > 0.1 and is_inside_tree():
		look_at(global_position + velocity.normalized(), Vector3.UP)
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
	net_proj_id = 0
	is_visual_only = false
	_age = 0.0
	_hit_processed = true
	if _trail_mesh_inst != null:
		_trail_mesh_inst.visible = false
	if _glow_light != null:
		_glow_light.visible = false
	visible = false
	set_physics_process(false)
	set_deferred(&"monitoring", false)


func _ready() -> void:
	_col_shape = CollisionShape3D.new()
	_sphere_shape = SphereShape3D.new()
	_col_shape.shape = _sphere_shape
	add_child(_col_shape)

	_mesh_inst = MeshInstance3D.new()
	_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh_inst)

	_trail_mesh_inst = MeshInstance3D.new()
	_trail_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail_mesh_inst)

	_glow_light = OmniLight3D.new()
	_glow_light.shadow_enabled = false
	_glow_light.omni_attenuation = 1.6
	add_child(_glow_light)

	_apply_visual_and_collision()
	body_entered.connect(_on_body_entered)


func _apply_visual_and_collision() -> void:
	collision_layer = 32 # Layer 6: Projectile
	collision_mask = (1 | 2 | 4) if ignore_enemies else (1 | 2 | 4 | 8) # Terrain, Building, Player[, Enemy]
	var is_orb: bool = aoe_radius > 0.0
	if _sphere_shape != null:
		_sphere_shape.radius = 0.45 if is_orb else 0.28
	if _mesh_inst != null:
		if is_orb:
			if _orb_mesh == null:
				_orb_mesh = SphereMesh.new()
				_orb_mesh.radius = 0.32
				_orb_mesh.height = 0.64
			_mesh_inst.mesh = _orb_mesh
			_mesh_inst.material_override = PixelMaterialLibrary.get_material(&"magic_orb", color, 0.3, color * 1.4)
		else:
			if _arrow_mesh == null:
				_arrow_mesh = _build_arrow_mesh()
			_mesh_inst.mesh = _arrow_mesh
			_mesh_inst.material_override = PixelMaterialLibrary.get_material(&"arrow", color, 0.32, color * 1.35)
	if _trail_mesh_inst != null:
		if _trail_mesh == null:
			_trail_mesh = _build_trail_mesh()
		_trail_mesh_inst.mesh = _trail_mesh
		_trail_mesh_inst.material_override = _get_trail_material(color)
		_trail_mesh_inst.visible = not is_orb
		var speed_scale: float = clampf(velocity.length() / 32.0, 0.65, 1.85)
		_trail_mesh_inst.scale = Vector3(1.0, 1.0, speed_scale)
	if _glow_light != null:
		_glow_light.light_color = color
		_glow_light.omni_range = 4.5 if is_orb else 4.6
		_glow_light.light_energy = 2.4 if is_orb else 2.1
		_glow_light.shadow_enabled = false
		_glow_light.visible = true


static func _get_trail_material(col: Color) -> StandardMaterial3D:
	var key: int = col.to_rgba32()
	if _trail_mat_cache.has(key):
		return _trail_mat_cache[key] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	mat.albedo_color = Color(minf(1.0, col.r * 1.35 + 0.12), minf(1.0, col.g * 1.35 + 0.12), minf(1.0, col.b * 1.35 + 0.12), 0.98)
	_trail_mat_cache[key] = mat
	return mat


static func _build_arrow_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Composite arrow oriented along -Z forward (matches Node3D.look_at):
	# 1. Shaft: z from -0.46 to +0.58, radius 0.032
	var segs: int = 6
	var r: float = 0.032
	for i: int in range(segs):
		var a0: float = TAU * float(i) / float(segs)
		var a1: float = TAU * float(i + 1) / float(segs)
		var p00: Vector3 = Vector3(cos(a0) * r, sin(a0) * r, -0.46)
		var p10: Vector3 = Vector3(cos(a1) * r, sin(a1) * r, -0.46)
		var p01: Vector3 = Vector3(cos(a0) * r, sin(a0) * r, 0.58)
		var p11: Vector3 = Vector3(cos(a1) * r, sin(a1) * r, 0.58)
		st.add_vertex(p00); st.add_vertex(p10); st.add_vertex(p11)
		st.add_vertex(p00); st.add_vertex(p11); st.add_vertex(p01)
	# 2. Broadhead cone tip: z from -0.70 (point) to -0.44 (base), radius 0.068
	var tip: Vector3 = Vector3(0.0, 0.0, -0.70)
	var hr: float = 0.068
	for i: int in range(4):
		var a0: float = TAU * float(i) / 4.0 + PI * 0.25
		var a1: float = TAU * float(i + 1) / 4.0 + PI * 0.25
		var b0: Vector3 = Vector3(cos(a0) * hr, sin(a0) * hr, -0.44)
		var b1: Vector3 = Vector3(cos(a1) * hr, sin(a1) * hr, -0.44)
		st.add_vertex(tip); st.add_vertex(b1); st.add_vertex(b0)
	# 3. Crossed fletching vanes at tail: z from +0.34 to +0.62
	var fw: float = 0.115
	for vane: Array in [
		[Vector3(-fw, 0.0, 0.42), Vector3(fw, 0.0, 0.42), Vector3(fw * 0.85, 0.0, 0.62), Vector3(-fw * 0.85, 0.0, 0.62)],
		[Vector3(0.0, -fw, 0.42), Vector3(0.0, fw, 0.42), Vector3(0.0, fw * 0.85, 0.62), Vector3(0.0, -fw * 0.85, 0.62)],
	]:
		st.add_vertex(vane[0] as Vector3); st.add_vertex(vane[1] as Vector3); st.add_vertex(vane[2] as Vector3)
		st.add_vertex(vane[0] as Vector3); st.add_vertex(vane[2] as Vector3); st.add_vertex(vane[3] as Vector3)
		st.add_vertex(vane[0] as Vector3); st.add_vertex(vane[2] as Vector3); st.add_vertex(vane[1] as Vector3)
		st.add_vertex(vane[0] as Vector3); st.add_vertex(vane[3] as Vector3); st.add_vertex(vane[2] as Vector3)
	st.generate_normals()
	return st.commit()


static func _build_trail_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Crossed tapered ribbon extending 3.0m behind arrow tail (+Z), bright luminous head -> fading wake
	var c_head: Color = Color(1.0, 1.0, 1.0, 0.96)
	var c_mid: Color = Color(1.0, 0.98, 0.92, 0.58)
	var c_tail: Color = Color(1.0, 0.94, 0.85, 0.0)
	var w_h: float = 0.115
	var w_m: float = 0.068
	var w_t: float = 0.014
	var z0: float = 0.02
	var zm: float = 1.05
	var z1: float = 3.05
	# Horizontal ribbon (2 segments for smooth bright core falloff)
	st.set_color(c_head); st.add_vertex(Vector3(-w_h, 0.0, z0))
	st.set_color(c_head); st.add_vertex(Vector3(w_h, 0.0, z0))
	st.set_color(c_mid); st.add_vertex(Vector3(w_m, 0.0, zm))
	st.set_color(c_head); st.add_vertex(Vector3(-w_h, 0.0, z0))
	st.set_color(c_mid); st.add_vertex(Vector3(w_m, 0.0, zm))
	st.set_color(c_mid); st.add_vertex(Vector3(-w_m, 0.0, zm))
	st.set_color(c_mid); st.add_vertex(Vector3(-w_m, 0.0, zm))
	st.set_color(c_mid); st.add_vertex(Vector3(w_m, 0.0, zm))
	st.set_color(c_tail); st.add_vertex(Vector3(w_t, 0.0, z1))
	st.set_color(c_mid); st.add_vertex(Vector3(-w_m, 0.0, zm))
	st.set_color(c_tail); st.add_vertex(Vector3(w_t, 0.0, z1))
	st.set_color(c_tail); st.add_vertex(Vector3(-w_t, 0.0, z1))
	# Vertical ribbon
	st.set_color(c_head); st.add_vertex(Vector3(0.0, -w_h, z0))
	st.set_color(c_head); st.add_vertex(Vector3(0.0, w_h, z0))
	st.set_color(c_mid); st.add_vertex(Vector3(0.0, w_m, zm))
	st.set_color(c_head); st.add_vertex(Vector3(0.0, -w_h, z0))
	st.set_color(c_mid); st.add_vertex(Vector3(0.0, w_m, zm))
	st.set_color(c_mid); st.add_vertex(Vector3(0.0, -w_m, zm))
	st.set_color(c_mid); st.add_vertex(Vector3(0.0, -w_m, zm))
	st.set_color(c_mid); st.add_vertex(Vector3(0.0, w_m, zm))
	st.set_color(c_tail); st.add_vertex(Vector3(0.0, w_t, z1))
	st.set_color(c_mid); st.add_vertex(Vector3(0.0, -w_m, zm))
	st.set_color(c_tail); st.add_vertex(Vector3(0.0, w_t, z1))
	st.set_color(c_tail); st.add_vertex(Vector3(0.0, -w_t, z1))
	return st.commit()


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
		if _trail_mesh_inst != null and _trail_mesh_inst.visible:
			_trail_mesh_inst.scale.z = clampf(velocity.length() / 32.0, 0.65, 1.85)


func _on_body_entered(body: Node3D) -> void:
	if _hit_processed or body == null or (is_instance_valid(shooter) and body == shooter):
		return
	_hit_processed = true

	_spawn_impact_flash()
	if not is_visual_only:
		if net_proj_id > 0 and NetworkManager.is_multiplayer_active:
			NetworkManager.broadcast_projectile_hit(net_proj_id, global_position)
		if aoe_radius > 0.0:
			_trigger_aoe()
		elif body.has_method(&"receive_damage") and damage_data != null:
			body.call(&"receive_damage", damage_data, shooter)
		elif body.has_method(&"take_damage") and damage_data != null:
			body.call(&"take_damage", damage_data)
	_release()


func _spawn_impact_flash() -> void:
	if not is_inside_tree() or get_tree().current_scene == null:
		return
	var host: Node = get_tree().current_scene
	var flash: MeshInstance3D = MeshInstance3D.new()
	if _flash_mesh == null:
		_flash_mesh = SphereMesh.new()
		_flash_mesh.radius = 0.18
		_flash_mesh.height = 0.36
		_flash_mesh.radial_segments = 8
		_flash_mesh.rings = 4
	flash.mesh = _flash_mesh
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fm: StandardMaterial3D = StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.albedo_color = Color(minf(1.0, color.r + 0.25), minf(1.0, color.g + 0.25), minf(1.0, color.b + 0.25), 0.90)
	flash.material_override = fm
	host.add_child(flash)
	flash.global_position = global_position
	var tw: Tween = flash.create_tween().set_parallel(true)
	tw.tween_property(flash, "scale", Vector3.ONE * (2.8 if aoe_radius > 0.0 else 1.7), 0.16)
	tw.tween_property(fm, "albedo_color:a", 0.0, 0.16)
	tw.chain().tween_callback(flash.queue_free)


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
