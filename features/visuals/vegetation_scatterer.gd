@tool
class_name VegetationScatterer
extends MultiMeshInstance3D
## @tool High-Density MultiMeshInstance3D Vegetation Scatterer using PhysicsDirectSpaceState3D raycasting.
## Scatters foliage across terrain colliders within spawn_radius, filters steep slopes,
## partially aligns instances to terrain normals, applies random Y rotation/scale,
## and writes per-instance random values to INSTANCE_CUSTOM for foliage_wind.gdshader variation.

@export_group("Scatter Mesh & Material")
@export var scatter_mesh: Mesh = null
@export var scatter_material: Material = null
@export var tint_color: Color = Color(0.46, 0.64, 0.34)

@export_group("Distribution")
@export_range(1, 5000, 1) var instance_count: int = 320
@export_range(1.0, 200.0, 1.0) var spawn_radius: float = 20.0
@export_range(0.1, 4.0, 0.05) var min_scale: float = 0.75
@export_range(0.1, 6.0, 0.05) var max_scale: float = 1.45
@export_range(0.0, 89.0, 1.0) var max_slope_angle: float = 35.0
@export_range(0.0, 1.0, 0.05) var normal_align_weight: float = 0.45
@export_range(5.0, 300.0, 5.0) var ray_height: float = 60.0
@export_flags_3d_physics var collision_mask: int = 1
@export var scatter_seed: int = 1337
@export var sink_offset: float = 0.03

@export_group("Actions")
@export var generate_now: bool = false:
	set(value):
		if value:
			scatter()
		generate_now = false


func scatter() -> int:
	if not is_inside_tree() or get_world_3d() == null:
		return 0
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space_state == null:
		return 0

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = scatter_seed

	var max_slope_rad: float = deg_to_rad(clampf(max_slope_angle, 0.0, 89.0))
	var min_s: float = minf(min_scale, max_scale)
	var max_s: float = maxf(min_scale, max_scale)
	var inv_xform: Transform3D = global_transform.affine_inverse()
	var origin: Vector3 = global_position

	var placed_transforms: Array[Transform3D] = []
	var placed_colors: Array[Color] = []
	var placed_custom: Array[Color] = []

	var attempts: int = maxi(instance_count, int(float(instance_count) * 1.75))
	for _i: int in range(attempts):
		if placed_transforms.size() >= instance_count:
			break
		var r: float = sqrt(rng.randf()) * spawn_radius
		var theta: float = rng.randf() * TAU
		var wx: float = origin.x + cos(theta) * r
		var wz: float = origin.z + sin(theta) * r

		var ray_from: Vector3 = Vector3(wx, origin.y + ray_height, wz)
		var ray_to: Vector3 = Vector3(wx, origin.y - ray_height, wz)
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_from, ray_to, collision_mask)
		var hit: Dictionary = space_state.intersect_ray(query)
		if hit.is_empty():
			continue

		var hit_pos: Vector3 = hit.get("position", Vector3.ZERO) as Vector3
		var hit_normal: Vector3 = (hit.get("normal", Vector3.UP) as Vector3).normalized()
		var slope_rad: float = acos(clampf(hit_normal.dot(Vector3.UP), -1.0, 1.0))
		if slope_rad > max_slope_rad:
			continue

		var up_dir: Vector3 = Vector3.UP.slerp(hit_normal, clampf(normal_align_weight, 0.0, 1.0)).normalized()
		var align_basis: Basis = _basis_from_up(up_dir)
		var yaw_basis: Basis = Basis(Vector3.UP, rng.randf() * TAU)
		var s: float = rng.randf_range(min_s, max_s)
		var world_basis: Basis = (align_basis * yaw_basis).scaled(Vector3(s, s, s))
		var world_xform: Transform3D = Transform3D(world_basis, hit_pos - hit_normal * sink_offset)
		var local_xform: Transform3D = inv_xform * world_xform

		placed_transforms.append(local_xform)
		placed_colors.append(tint_color)
		var s_norm: float = inverse_lerp(min_s, max_s, s) if max_s > min_s else 0.5
		# INSTANCE_CUSTOM: R=tint variation, G=wind phase, B=normalized scale, A=1.0 (active flag)
		placed_custom.append(Color(rng.randf(), rng.randf(), clampf(s_norm, 0.0, 1.0), 1.0))

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = scatter_mesh if scatter_mesh != null else _build_default_grass_mesh()
	mm.instance_count = placed_transforms.size()

	for idx: int in range(placed_transforms.size()):
		mm.set_instance_transform(idx, placed_transforms[idx])
		mm.set_instance_color(idx, placed_colors[idx])
		mm.set_instance_custom_data(idx, placed_custom[idx])

	multimesh = mm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if scatter_material != null:
		material_override = scatter_material
	elif not Engine.is_editor_hint():
		material_override = PixelMaterialLibrary.get_grass_shader_material()
	return placed_transforms.size()


static func _basis_from_up(up_dir: Vector3) -> Basis:
	var u: Vector3 = up_dir.normalized()
	var ref_fwd: Vector3 = Vector3.FORWARD if absf(u.dot(Vector3.FORWARD)) < 0.98 else Vector3.RIGHT
	var x_axis: Vector3 = ref_fwd.cross(u).normalized()
	var z_axis: Vector3 = u.cross(x_axis).normalized()
	return Basis(x_axis, u, z_axis).orthonormalized()


static func _build_default_grass_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(3):
		var yaw: float = float(i) * (TAU / 3.0) + 0.25
		var fwd: Vector3 = Vector3(cos(yaw), 0.0, sin(yaw))
		var side: Vector3 = Vector3(-fwd.z, 0.0, fwd.x)
		var h: float = 0.58 if i == 0 else (0.48 if i == 1 else 0.42)
		var lean: float = 0.14 if i == 0 else 0.19
		var b0: Vector3 = fwd * 0.05
		var b_l: Vector3 = b0 - side * 0.075
		var b_r: Vector3 = b0 + side * 0.075
		var m_l: Vector3 = b0 + fwd * (lean * 0.45) + Vector3(0.0, h * 0.55, 0.0) - side * 0.048
		var m_r: Vector3 = b0 + fwd * (lean * 0.45) + Vector3(0.0, h * 0.55, 0.0) + side * 0.048
		var tip: Vector3 = b0 + fwd * lean + Vector3(0.0, h, 0.0)
		var col_base: Color = Color(0.72, 0.78, 0.70)
		var col_mid: Color = Color(0.92, 0.96, 0.88)
		var col_tip: Color = Color(1.0, 1.0, 0.94)
		st.set_uv(Vector2(0.0, 0.0)); st.set_color(col_base); st.add_vertex(b_l)
		st.set_uv(Vector2(1.0, 0.0)); st.set_color(col_base); st.add_vertex(b_r)
		st.set_uv(Vector2(1.0, 0.55)); st.set_color(col_mid); st.add_vertex(m_r)
		st.set_uv(Vector2(0.0, 0.0)); st.set_color(col_base); st.add_vertex(b_l)
		st.set_uv(Vector2(1.0, 0.55)); st.set_color(col_mid); st.add_vertex(m_r)
		st.set_uv(Vector2(0.0, 0.55)); st.set_color(col_mid); st.add_vertex(m_l)
		st.set_uv(Vector2(0.0, 0.55)); st.set_color(col_mid); st.add_vertex(m_l)
		st.set_uv(Vector2(1.0, 0.55)); st.set_color(col_mid); st.add_vertex(m_r)
		st.set_uv(Vector2(0.5, 1.0)); st.set_color(col_tip); st.add_vertex(tip)
	st.generate_normals()
	return st.commit()
