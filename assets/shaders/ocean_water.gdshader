shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
// Stylized Valheim ocean surface synced with OceanPlane.sample_wave_height().
// Features dual-wave wind displacement, Fresnel sky tint, scrolling pixel ripples & crest foam.

uniform float wave_height : hint_range(0.1, 4.0) = 0.7;
uniform vec2 wind_dir = vec2(0.7, 0.7);
uniform vec3 deep_color : source_color = vec3(0.05, 0.19, 0.36);
uniform vec3 shallow_color : source_color = vec3(0.11, 0.44, 0.58);
uniform vec3 sky_reflect_color : source_color = vec3(0.52, 0.72, 0.88);
uniform vec3 foam_color : source_color = vec3(0.88, 0.94, 0.98);

varying float v_crest;
varying vec3 v_world_pos;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.4;
	float w1 = sin(dot(world_pos.xz, wind_dir) * 0.14 + t);
	float w2 = cos(dot(world_pos.xz, vec2(-wind_dir.y, wind_dir.x)) * 0.22 - t * 0.8);
	float disp = (w1 * 0.65 + w2 * 0.35) * wave_height;
	VERTEX.y += disp;
	v_crest = clamp(disp / max(0.2, wave_height) * 0.5 + 0.5, 0.0, 1.0);
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wd = length(wind_dir) > 0.001 ? normalize(wind_dir) : vec2(0.7071, 0.7071);
	vec2 p1 = v_world_pos.xz * 0.35 + wd * (TIME * 0.42);
	vec2 p2 = v_world_pos.xz * 0.52 - vec2(-wd.y, wd.x) * (TIME * 0.31);
	float ripple = (sin(p1.x) * cos(p1.y) + sin(p2.x + p2.y)) * 0.25 + 0.5;

	vec3 col = mix(deep_color, shallow_color, clamp(v_crest * 0.78 + ripple * 0.22, 0.0, 1.0));
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	col = mix(col, sky_reflect_color, fresnel * 0.42);

	float foam = smoothstep(0.80, 0.96, v_crest + ripple * 0.08);
	col = mix(col, foam_color, foam * 0.88);

	ALBEDO = col;
	ROUGHNESS = mix(0.18, 0.55, foam);
	METALLIC = 0.06;
	ALPHA = 0.88;
}
