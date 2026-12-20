shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
// Opaque pass wind sway, leaf flutter, vertical AO & backlit crown translucency for trees, bushes & grass.

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform bool has_albedo_tex = true;
uniform bool use_vertex_color = false;
uniform vec3 albedo_tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float roughness_val : hint_range(0.0, 1.0) = 0.88;
uniform vec3 emission_color : source_color = vec3(0.0, 0.0, 0.0);
uniform float emission_energy : hint_range(0.0, 4.0) = 0.0;

uniform vec2 wind_dir = vec2(0.7, 0.7);
uniform float wind_strength : hint_range(0.0, 2.0) = 0.55;
uniform float sway_start_y : hint_range(0.0, 4.0) = 1.4;
uniform float sway_height : hint_range(0.2, 12.0) = 6.0;
uniform float sway_amp : hint_range(0.0, 0.6) = 0.14;
uniform float flutter_amp : hint_range(0.0, 0.2) = 0.045;
uniform float backlight_strength : hint_range(0.0, 1.0) = 0.32;

varying float v_height_t;
varying vec3 v_world_pos;

void vertex() {
	vec3 world_origin = MODEL_MATRIX[3].xyz;
	float h_raw = clamp((VERTEX.y - sway_start_y) / max(0.05, sway_height), 0.0, 1.0);
	v_height_t = h_raw;
	float flex = h_raw * h_raw;

	vec2 wd = length(wind_dir) > 0.001 ? normalize(wind_dir) : vec2(0.7071, 0.7071);
	float phase = dot(world_origin.xz + VERTEX.xz * 0.45, wd) * 0.22;
	float gust = sin(TIME * 1.35 + phase) * 0.65 + sin(TIME * 2.4 + phase * 1.7 + 1.3) * 0.35;
	float flutter = sin(TIME * 4.8 + VERTEX.x * 5.2 + VERTEX.z * 4.7 + world_origin.x * 0.9);

	float strength = (0.35 + wind_strength * 0.85);
	vec3 world_disp = vec3(wd.x, 0.0, wd.y) * (gust * sway_amp * strength * flex);
	world_disp.xz += vec2(-wd.y, wd.x) * (flutter * flutter_amp * strength * h_raw);

	mat3 inv_model = transpose(mat3(MODEL_MATRIX));
	vec3 local_disp = inv_model * world_disp;
	VERTEX.xz += local_disp.xz;
	VERTEX.y -= abs(gust) * sway_amp * 0.18 * strength * flex;

	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base = albedo_tint;
	if (has_albedo_tex) {
		base *= texture(albedo_tex, UV).rgb;
	}
	if (use_vertex_color) {
		base *= COLOR.rgb;
	}

	// Vertical ambient occlusion at base + subtle crown lift + world-space dappled tone
	float ao = mix(0.72, 1.08, v_height_t);
	float dapple = 0.94 + 0.08 * sin(v_world_pos.x * 1.3 + v_world_pos.z * 1.1) * cos(v_world_pos.y * 0.8);
	ALBEDO = clamp(base * ao * dapple, vec3(0.0), vec3(1.0));
	ROUGHNESS = roughness_val;

	if (backlight_strength > 0.001) {
		BACKLIGHT = ALBEDO * backlight_strength * (0.45 + 0.55 * v_height_t);
	}
	if (emission_energy > 0.001) {
		EMISSION = emission_color * emission_energy;
	}
}
