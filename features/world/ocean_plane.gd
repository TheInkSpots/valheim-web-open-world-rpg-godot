class_name OceanPlane
extends MeshInstance3D
## WebGL 2.0 stylized Ocean surface driven by WorldClock wind & storm wave height.
## Follows the player horizontally so the ocean extends seamlessly to the horizon.

const OCEAN_SHADER: Shader = preload("res://assets/shaders/ocean_water.gdshader")

var follow_target: Node3D
var _shader_mat: ShaderMaterial


func _ready() -> void:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(900.0, 900.0)
	plane.subdivide_width = 48
	plane.subdivide_depth = 48
	mesh = plane

	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = OCEAN_SHADER
	material_override = _shader_mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(_delta: float) -> void:
	if follow_target != null and is_instance_valid(follow_target):
		global_position = Vector3(
			snappedf(follow_target.global_position.x, 16.0),
			WorldSeedGenerator.SEA_LEVEL,
			snappedf(follow_target.global_position.z, 16.0)
		)
	if _shader_mat != null:
		_shader_mat.set_shader_parameter(&"wave_height", WorldClock.get_ocean_wave_height())
		_shader_mat.set_shader_parameter(&"wind_dir", WorldClock.wind_direction)


static func sample_wave_height(x: float, z: float, time_sec: float) -> float:
	var wh: float = WorldClock.get_ocean_wave_height()
	var wd: Vector2 = WorldClock.wind_direction
	var t: float = time_sec * 1.4
	var w1: float = sin((x * wd.x + z * wd.y) * 0.14 + t)
	var w2: float = cos((x * -wd.y + z * wd.x) * 0.22 - t * 0.8)
	return WorldSeedGenerator.SEA_LEVEL + (w1 * 0.65 + w2 * 0.35) * wh
