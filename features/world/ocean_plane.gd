class_name OceanPlane
extends MeshInstance3D
## WebGL 2.0 Gerstner ocean surface driven by WorldClock wind & storm intensity.
## Bakes shoreline depth (terrain_depth / 15m) into vertex COLOR.r whenever snapped to a new cell
## so shallow turquoise & shore foam work cleanly in gl_compatibility without screen-depth copies.

const OCEAN_SHADER: Shader = preload("res://assets/shaders/ocean_water.gdshader")
const PLANE_SPAN: float = 900.0
const GRID_SUBDIV: int = 48

var follow_target: Node3D
var _shader_mat: ShaderMaterial
var _last_snap: Vector2 = Vector2(999999.0, 999999.0)
var _cached_verts: PackedVector3Array = PackedVector3Array()
var _cached_indices: PackedInt32Array = PackedInt32Array()
var _cached_uvs: PackedVector2Array = PackedVector2Array()
var _cached_normals: PackedVector3Array = PackedVector3Array()


func _ready() -> void:
	_build_base_arrays()
	_rebuild_depth_mesh(global_position.x, global_position.z)

	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = OCEAN_SHADER
	var rip_a: Texture2D = PixelMaterialLibrary.load_terrain_tex("ripple_normal_a.png")
	var rip_b: Texture2D = PixelMaterialLibrary.load_terrain_tex("ripple_normal_b.png")
	var foam_t: Texture2D = PixelMaterialLibrary.load_terrain_tex("water_foam.png")
	if rip_a != null:
		_shader_mat.set_shader_parameter(&"ripple_normal_a", rip_a)
	if rip_b != null:
		_shader_mat.set_shader_parameter(&"ripple_normal_b", rip_b)
	if foam_t != null:
		_shader_mat.set_shader_parameter(&"water_foam", foam_t)
	material_override = _shader_mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(_delta: float) -> void:
	var t_sec: float = Time.get_ticks_msec() * 0.001
	if follow_target != null and is_instance_valid(follow_target):
		var sx: float = snappedf(follow_target.global_position.x, 16.0)
		var sz: float = snappedf(follow_target.global_position.z, 16.0)
		global_position = Vector3(sx, WorldSeedGenerator.SEA_LEVEL, sz)
		var snap_v: Vector2 = Vector2(sx, sz)
		if snap_v != _last_snap:
			_last_snap = snap_v
			_rebuild_depth_mesh(sx, sz)
	if _shader_mat != null:
		var wh: float = WorldClock.get_ocean_wave_height()
		_shader_mat.set_shader_parameter(&"world_time", t_sec)
		_shader_mat.set_shader_parameter(&"wave_height", wh)
		_shader_mat.set_shader_parameter(&"storm_intensity", clampf(maxf(0.18, wh * 0.38), 0.12, 1.0))
		_shader_mat.set_shader_parameter(&"wind_dir", WorldClock.wind_direction)


func _build_base_arrays() -> void:
	var row: int = GRID_SUBDIV + 1
	var half: float = PLANE_SPAN * 0.5
	var step: float = PLANE_SPAN / float(GRID_SUBDIV)
	_cached_verts.resize(row * row)
	_cached_uvs.resize(row * row)
	_cached_normals.resize(row * row)
	for gz: int in range(row):
		for gx: int in range(row):
			var idx: int = gz * row + gx
			_cached_verts[idx] = Vector3(-half + float(gx) * step, 0.0, -half + float(gz) * step)
			_cached_uvs[idx] = Vector2(float(gx) / float(GRID_SUBDIV), float(gz) / float(GRID_SUBDIV))
			_cached_normals[idx] = Vector3.UP
	_cached_indices.resize(GRID_SUBDIV * GRID_SUBDIV * 6)
	var k: int = 0
	for gz: int in range(GRID_SUBDIV):
		for gx: int in range(GRID_SUBDIV):
			var i00: int = gz * row + gx
			var i10: int = i00 + 1
			var i01: int = (gz + 1) * row + gx
			var i11: int = i01 + 1
			_cached_indices[k] = i00; _cached_indices[k + 1] = i10; _cached_indices[k + 2] = i11
			_cached_indices[k + 3] = i00; _cached_indices[k + 4] = i11; _cached_indices[k + 5] = i01
			k += 6


func _rebuild_depth_mesh(origin_x: float, origin_z: float) -> void:
	var colors: PackedColorArray = PackedColorArray()
	colors.resize(_cached_verts.size())
	var streamer: Node = get_tree().get_first_node_in_group(&"world_streamer") if is_inside_tree() else null
	var has_height: bool = streamer != null and streamer.has_method(&"get_height_at")
	for i: int in range(_cached_verts.size()):
		var v: Vector3 = _cached_verts[i]
		var depth_norm: float = 0.65
		if has_height:
			var th: float = float(streamer.call(&"get_height_at", origin_x + v.x, origin_z + v.z))
			depth_norm = clampf((WorldSeedGenerator.SEA_LEVEL - th) / 15.0, 0.0, 1.0)
		colors[i] = Color(depth_norm, 0.0, 0.0, 1.0)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _cached_verts
	arrays[Mesh.ARRAY_NORMAL] = _cached_normals
	arrays[Mesh.ARRAY_TEX_UV] = _cached_uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = _cached_indices
	var am: ArrayMesh = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = am


static func _gerstner_y(xz: Vector2, dir: Vector2, wavelength: float, steep: float, speed: float, t_sec: float, eff_storm: float) -> float:
	var k: float = TAU / wavelength
	var c: float = sqrt(9.81 / k) * speed
	var d: Vector2 = dir.normalized()
	var a: float = (steep * eff_storm) / k
	var f: float = k * (d.dot(xz) - c * t_sec)
	return a * sin(f)


static func sample_wave_height(x: float, z: float, time_sec: float) -> float:
	var wh: float = WorldClock.get_ocean_wave_height()
	var eff_storm: float = clampf(maxf(0.18, wh * 0.38), 0.12, 1.0)
	var wd: Vector2 = WorldClock.wind_direction
	wd = wd.normalized() if wd.length_squared() > 0.001 else Vector2(0.85, 0.52)
	var w_perp: Vector2 = Vector2(-wd.y, wd.x)
	var xz: Vector2 = Vector2(x, z)
	var y: float = 0.0
	y += _gerstner_y(xz, wd, 38.0, 0.28, 1.00, time_sec, eff_storm)
	y += _gerstner_y(xz, wd * -0.45 + w_perp * 0.89, 22.0, 0.22, 1.15, time_sec, eff_storm)
	y += _gerstner_y(xz, wd * 0.20 - w_perp * 0.98, 11.5, 0.14, 1.35, time_sec, eff_storm)
	return WorldSeedGenerator.SEA_LEVEL + y
