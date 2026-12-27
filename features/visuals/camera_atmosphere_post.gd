@tool
class_name CameraAtmospherePost
extends MeshInstance3D
## Full-screen atmospheric post-processing quad parented to Camera3D.
## Uses extra_cull_margin = 16384.0 and atmospheric_post.gdshader for height-based sun/shadow haze,
## subtle edge chromatic aberration, animated film grain, and vignette (WebGL 2.0 compatible).

const POST_SHADER: Shader = preload("res://assets/shaders/atmospheric_post.gdshader")

@export var post_enabled: bool = true:
	set(value):
		post_enabled = value
		visible = post_enabled

@export_range(0.0, 0.03, 0.0005) var haze_density: float = 0.0022:
	set(value):
		haze_density = value
		_sync_params()

@export_range(0.0, 120.0, 1.0) var haze_start_distance: float = 40.0:
	set(value):
		haze_start_distance = value
		_sync_params()

@export_range(0.005, 0.25, 0.005) var haze_height_falloff: float = 0.045:
	set(value):
		haze_height_falloff = value
		_sync_params()

@export_range(0.0, 0.012, 0.0002) var ca_strength: float = 0.0016:
	set(value):
		ca_strength = value
		_sync_params()

@export_range(0.0, 0.08, 0.001) var grain_strength: float = 0.012:
	set(value):
		grain_strength = value
		_sync_params()

@export_range(0.0, 1.0, 0.02) var vignette_strength: float = 0.20:
	set(value):
		vignette_strength = value
		_sync_params()

var _post_mat: ShaderMaterial = null


func _ready() -> void:
	_ensure_quad()


func _ensure_quad() -> void:
	if mesh == null or not (mesh is QuadMesh):
		var qm: QuadMesh = QuadMesh.new()
		qm.size = Vector2(2.0, 2.0)
		qm.flip_faces = true
		mesh = qm
	extra_cull_margin = 16384.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED

	if _post_mat == null:
		_post_mat = ShaderMaterial.new()
		_post_mat.shader = POST_SHADER
		# Draw first in transparent pass (after opaque screen/depth copy, BEFORE water, flames, particles & build holograms)
		_post_mat.render_priority = -120
	material_override = _post_mat
	visible = post_enabled
	_sync_params()


func _sync_params() -> void:
	if _post_mat == null:
		return
	_post_mat.set_shader_parameter(&"haze_density", haze_density)
	_post_mat.set_shader_parameter(&"haze_start_distance", haze_start_distance)
	_post_mat.set_shader_parameter(&"haze_height_falloff", haze_height_falloff)
	_post_mat.set_shader_parameter(&"ca_strength", ca_strength)
	_post_mat.set_shader_parameter(&"grain_strength", grain_strength)
	_post_mat.set_shader_parameter(&"vignette_strength", vignette_strength)
