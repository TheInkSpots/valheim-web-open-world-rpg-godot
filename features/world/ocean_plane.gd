class_name OceanPlane
extends MeshInstance3D
## WebGL 2.0 stylized Ocean surface driven by WorldClock wind & storm wave height.
## Follows the player horizontally so the ocean extends seamlessly to the horizon.

var follow_target: Node3D
var _shader_mat: ShaderMaterial


func _ready() -> void:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(900.0, 900.0)
	plane.subdivide_width = 48
	plane.subdivide_depth = 48
	mesh = plane

	var shader: Shader = Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;

uniform float wave_height : hint_range(0.1, 4.0) = 0.7;
uniform vec2 wind_dir = vec2(0.7, 0.7);
uniform vec3 deep_color : source_color = vec3(0.06, 0.22, 0.38);
uniform vec3 shallow_color : source_color = vec3(0.12, 0.44, 0.58);

varying float v_crest;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.4;
	float w1 = sin(dot(world_pos.xz, wind_dir) * 0.14 + t);
	float w2 = cos(dot(world_pos.xz, vec2(-wind_dir.y, wind_dir.x)) * 0.22 - t * 0.8);
	float disp = (w1 * 0.65 + w2 * 0.35) * wave_height;
	VERTEX.y += disp;
	v_crest = clamp(disp / max(0.2, wave_height) * 0.5 + 0.5, 0.0, 1.0);
}

void fragment() {
	vec3 col = mix(deep_color, shallow_color, v_crest);
	if (v_crest > 0.86) {
		col = mix(col, vec3(0.86, 0.92, 0.96), (v_crest - 0.86) * 5.0);
	}
	ALBEDO = col;
	ROUGHNESS = 0.25;
	METALLIC = 0.05;
	ALPHA = 0.88;
}
"""
	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = shader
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
