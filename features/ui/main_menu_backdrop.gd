class_name MainMenuBackdrop
extends Node3D
## Live 3D Nordic shoreline campfire diorama for the Starting Menu (WebGL 2.0 safe).
## Reuses terrain_stylized.gdshader, ocean_water.gdshader, pine_tree.glb, ship_karve.glb,
## campfire.glb, and viking.glb inside a dedicated SubViewport world.

const CAM_LANDING_POS: Vector3 = Vector3(1.6, 2.55, 8.8)
const CAM_LANDING_LOOK: Vector3 = Vector3(-0.3, 1.35, -1.2)
const CAM_CHARACTER_POS: Vector3 = Vector3(-2.3, 1.65, 3.85)
const CAM_CHARACTER_LOOK: Vector3 = Vector3(-1.35, 1.15, 0.25)

var camera: Camera3D = null
var _fire_light: OmniLight3D = null
var _boat_node: Node3D = null
var _viking_rig: VisualRigAdapter = null
var _viking_holder: Node3D = null
var _ocean_mat: ShaderMaterial = null
var _ember_meshes: Array[MeshInstance3D] = []
var _ember_speeds: PackedFloat32Array = PackedFloat32Array()

var _elapsed: float = 0.0
var _focus_character: bool = false
var _mouse_offset: Vector2 = Vector2.ZERO
var _cam_pos: Vector3 = CAM_LANDING_POS
var _cam_look: Vector3 = CAM_LANDING_LOOK
var _cam_fov: float = 56.0
var _pushing_in: bool = false


func _ready() -> void:
	_build_environment()
	_build_terrain_and_ocean()
	_build_props()
	_build_camera()


func set_mouse_offset(offset: Vector2) -> void:
	_mouse_offset = offset.clamp(Vector2(-1.0, -1.0), Vector2(1.0, 1.0))


func set_focus_character(enabled: bool) -> void:
	_focus_character = enabled


func begin_push_in() -> void:
	_pushing_in = true


func cancel_push_in() -> void:
	_pushing_in = false


func apply_character_appearance(char_data: Dictionary) -> void:
	if _viking_rig == null:
		return
	var tunic_c: Color = Color.from_string(String(char_data.get("tunic_hex", "#3b566e")), Color(0.23, 0.34, 0.43))
	var cape_c: Color = Color.from_string(String(char_data.get("cape_hex", "#5c3d28")), Color(0.36, 0.24, 0.16))
	var blend_tint: Color = tunic_c.lerp(cape_c, 0.35).lerp(Color.WHITE, 0.52)
	_viking_rig.variant_tint = blend_tint
	if _viking_rig.is_inside_tree():
		VisualRigAdapter.apply_character_pbr_shader(_viking_rig, blend_tint, Color(0.95, 0.68, 0.42), 0.36)
		_viking_rig.set_move_blend(0.0)


func _process(delta: float) -> void:
	_elapsed += delta
	if _ocean_mat != null:
		_ocean_mat.set_shader_parameter(&"world_time", _elapsed)

	if _fire_light != null:
		_fire_light.light_energy = 2.6 + sin(_elapsed * 7.3) * 0.38 + sin(_elapsed * 13.7) * 0.18

	if _boat_node != null:
		_boat_node.position.y = -0.35 + sin(_elapsed * 1.1) * 0.12
		_boat_node.rotation.z = sin(_elapsed * 0.85) * 0.04
		_boat_node.rotation.x = cos(_elapsed * 0.65) * 0.025

	for i: int in range(_ember_meshes.size()):
		var em: MeshInstance3D = _ember_meshes[i]
		em.position.y += _ember_speeds[i] * delta
		em.position.x += sin(_elapsed * 2.1 + float(i) * 1.3) * 0.18 * delta
		if em.position.y > 3.6:
			em.position = Vector3(sin(float(i) * 2.4) * 0.35, 0.35, cos(float(i) * 1.7) * 0.35)

	if camera != null:
		var orbit_x: float = sin(_elapsed * 0.16) * (0.25 if _focus_character else 1.45)
		var goal_pos: Vector3 = (CAM_CHARACTER_POS if _focus_character else CAM_LANDING_POS) + Vector3(orbit_x + _mouse_offset.x * 0.28, -_mouse_offset.y * 0.12, 0.0)
		var goal_look: Vector3 = CAM_CHARACTER_LOOK if _focus_character else CAM_LANDING_LOOK
		if _pushing_in:
			goal_pos = goal_pos.lerp(goal_look, 0.45)
			_cam_fov = lerpf(_cam_fov, 46.0, clampf(delta * 3.0, 0.0, 1.0))
			camera.fov = _cam_fov
		elif absf(_cam_fov - 56.0) > 0.05:
			_cam_fov = lerpf(_cam_fov, 56.0, clampf(delta * 4.0, 0.0, 1.0))
			camera.fov = _cam_fov
		_cam_pos = _cam_pos.lerp(goal_pos, clampf(delta * 2.2, 0.0, 1.0))
		_cam_look = _cam_look.lerp(goal_look, clampf(delta * 2.5, 0.0, 1.0))
		camera.position = _cam_pos
		camera.look_at(_cam_look, Vector3.UP)


func _build_environment() -> void:
	var we: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.08, 0.13, 0.20)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.42, 0.56)
	env.ambient_light_energy = 0.72
	env.fog_enabled = true
	env.fog_light_color = Color(0.14, 0.21, 0.30)
	env.fog_density = 0.022
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)

	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-32.0, 138.0, 0.0)
	moon.light_color = Color(0.68, 0.80, 0.98)
	moon.light_energy = 1.15
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(moon)


func _build_terrain_and_ocean() -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA8_UNORM)
	var half: float = 28.0
	var segs: int = 24
	for gz: int in range(segs):
		for gx: int in range(segs):
			var u0: float = float(gx) / float(segs)
			var v0: float = float(gz) / float(segs)
			var u1: float = float(gx + 1) / float(segs)
			var v1: float = float(gz + 1) / float(segs)
			var p00: Vector3 = _sample_diorama_pos(lerpf(-half, half, u0), lerpf(-half, half, v0))
			var p10: Vector3 = _sample_diorama_pos(lerpf(-half, half, u1), lerpf(-half, half, v0))
			var p01: Vector3 = _sample_diorama_pos(lerpf(-half, half, u0), lerpf(-half, half, v1))
			var p11: Vector3 = _sample_diorama_pos(lerpf(-half, half, u1), lerpf(-half, half, v1))
			_emit_tri(st, p00, p10, p11)
			_emit_tri(st, p00, p11, p01)
	st.generate_normals()
	var terrain_mi: MeshInstance3D = MeshInstance3D.new()
	terrain_mi.mesh = st.commit()
	terrain_mi.material_override = PixelMaterialLibrary.get_terrain_material()
	add_child(terrain_mi)

	# Ocean bay plane using actual ocean_water.gdshader
	var ost: SurfaceTool = SurfaceTool.new()
	ost.begin(Mesh.PRIMITIVE_TRIANGLES)
	var om_half: float = 40.0
	var o_segs: int = 16
	for oz: int in range(o_segs):
		for ox: int in range(o_segs):
			var x0: float = lerpf(-om_half, om_half, float(ox) / float(o_segs))
			var x1: float = lerpf(-om_half, om_half, float(ox + 1) / float(o_segs))
			var z0: float = lerpf(-48.0, 10.0, float(oz) / float(o_segs))
			var z1: float = lerpf(-48.0, 10.0, float(oz + 1) / float(o_segs))
			var a: Vector3 = Vector3(x0, -0.45, z0)
			var b: Vector3 = Vector3(x1, -0.45, z0)
			var c: Vector3 = Vector3(x1, -0.45, z1)
			var d: Vector3 = Vector3(x0, -0.45, z1)
			for pt: Vector3 in [a, b, c, a, c, d]:
				var th: float = _sample_diorama_pos(pt.x, pt.z).y
				var depth_n: float = clampf((-0.45 - th) / 15.0, 0.0, 1.0)
				ost.set_color(Color(depth_n, 0.0, 0.0, 1.0))
				ost.add_vertex(pt)
	ost.generate_normals()
	var ocean_mi: MeshInstance3D = MeshInstance3D.new()
	ocean_mi.mesh = ost.commit()
	var osh: Shader = load("res://assets/shaders/ocean_water.gdshader") as Shader
	if osh != null:
		_ocean_mat = ShaderMaterial.new()
		_ocean_mat.shader = osh
		_ocean_mat.set_shader_parameter(&"ripple_normal_a", PixelMaterialLibrary.load_terrain_tex("ripple_normal_a.png"))
		_ocean_mat.set_shader_parameter(&"ripple_normal_b", PixelMaterialLibrary.load_terrain_tex("ripple_normal_b.png"))
		_ocean_mat.set_shader_parameter(&"water_foam", PixelMaterialLibrary.load_terrain_tex("water_foam.png"))
		_ocean_mat.set_shader_parameter(&"storm_intensity", 0.25)
		ocean_mi.material_override = _ocean_mat
	add_child(ocean_mi)


func _sample_diorama_pos(x: float, z: float) -> Vector3:
	var shore_slope: float = clampf((z + 5.0) * 0.14, -1.6, 1.2)
	var peak: float = 0.0
	if z < -14.0:
		peak = maxf(0.0, (absf(x) - 4.0) * 0.28 + (-z - 14.0) * 0.42)
	var hill: float = sin(x * 0.19) * cos(z * 0.17) * 0.45
	var y: float = maxf(-2.5, shore_slope + hill * 0.5 + peak)
	if z > -2.5 and z < 3.5 and absf(x) < 4.2:
		y = lerpf(y, 0.05, 0.85)
	return Vector3(x, y, z)


func _emit_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	for p: Vector3 in [a, b, c]:
		var w_snow: float = clampf((p.y - 3.6) / 2.2, 0.0, 1.0)
		var w_forest: float = clampf(0.45 - w_snow, 0.0, 1.0)
		st.set_custom(0, Color(w_forest, 0.0, w_snow, 0.0))
		st.set_color(Color(0.32, 0.40, 0.24).lerp(Color(0.82, 0.87, 0.94), w_snow))
		st.set_uv(Vector2(p.x * 0.18, p.z * 0.18))
		st.add_vertex(p)


func _build_props() -> void:
	# Campfire + flickering shadowless warm light + ember motes
	_spawn_glb("res://assets/models/buildings/furniture/campfire.glb", Vector3(0.0, 0.05, 0.0), 0.0, 1.25)
	_fire_light = OmniLight3D.new()
	_fire_light.position = Vector3(0.0, 1.05, 0.0)
	_fire_light.light_color = Color(1.0, 0.58, 0.22)
	_fire_light.light_energy = 2.8
	_fire_light.omni_range = 10.5
	_fire_light.shadow_enabled = false
	add_child(_fire_light)

	var ember_mat: StandardMaterial3D = StandardMaterial3D.new()
	ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember_mat.albedo_color = Color(1.0, 0.66, 0.24)
	ember_mat.emission_enabled = true
	ember_mat.emission = Color(1.0, 0.55, 0.18)
	var em_mesh: BoxMesh = BoxMesh.new()
	em_mesh.size = Vector3(0.06, 0.06, 0.06)
	for i: int in range(10):
		var em: MeshInstance3D = MeshInstance3D.new()
		em.mesh = em_mesh
		em.material_override = ember_mat
		em.position = Vector3(sin(float(i) * 1.9) * 0.35, 0.4 + float(i) * 0.3, cos(float(i) * 1.5) * 0.35)
		add_child(em)
		_ember_meshes.append(em)
		_ember_speeds.append(0.45 + float(i % 4) * 0.18)

	# Pine silhouettes framing shoreline
	for td: Array in [
		[Vector3(-6.4, 0.0, -2.5), 0.6, 1.15],
		[Vector3(-8.5, 0.1, 1.8), 2.1, 0.95],
		[Vector3(6.2, 0.0, -2.8), 1.4, 1.2],
		[Vector3(8.8, 0.1, 2.2), 3.7, 1.0],
		[Vector3(-12.0, 0.6, -12.0), 0.9, 1.35],
		[Vector3(12.5, 0.7, -14.0), 2.8, 1.3],
	]:
		var p: Vector3 = td[0] as Vector3
		p.y = maxf(-0.2, _sample_diorama_pos(p.x, p.z).y - 0.15)
		_spawn_glb("res://assets/models/world/trees/pine_tree.glb", p, float(td[1]), float(td[2]))

	# Moored Viking Karve bobbing gently in bay
	_boat_node = _spawn_glb("res://assets/models/world/ships/ship_karve.glb", Vector3(3.8, -0.35, -10.5), -0.65, 1.0)

	# Player Viking hero beside campfire
	_viking_holder = Node3D.new()
	_viking_holder.position = Vector3(-1.35, 0.05, 0.25)
	_viking_holder.rotation.y = 0.72
	add_child(_viking_holder)
	_viking_rig = VisualRigAdapter.new()
	_viking_rig.configure("res://assets/models/characters/viking.glb", null, false, Color.WHITE, true)
	_viking_holder.add_child(_viking_rig)


func _spawn_glb(path: String, pos: Vector3, yaw: float, sc: float) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var ps: PackedScene = load(path) as PackedScene
	if ps == null:
		return null
	var inst: Node3D = ps.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation.y = yaw
	inst.scale = Vector3.ONE * sc
	add_child(inst)
	return inst


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "MenuCamera3D"
	camera.fov = _cam_fov
	camera.position = CAM_LANDING_POS
	camera.current = true
	add_child(camera)
	camera.look_at(CAM_LANDING_LOOK, Vector3.UP)
