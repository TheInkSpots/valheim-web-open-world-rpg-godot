shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;
// Opaque snow-cap overlay shader for Mountain/Deep North rocks, trees & masonry ruins.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_albedo_tex = false;
uniform vec3 albedo_tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float roughness_val : hint_range(0.0, 1.0) = 0.85;
uniform float snow_line_y : hint_range(-10.0, 100.0) = 26.0;
uniform vec3 snow_color : source_color = vec3(0.86, 0.90, 0.97);
uniform float snow_strength : hint_range(0.0, 1.0) = 1.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 base = albedo_tint;
	if (has_albedo_tex) {
		base *= texture(albedo_tex, UV).rgb;
	}
	float height_t = smoothstep(snow_line_y - 3.0, snow_line_y + 4.0, v_world_pos.y);
	float up_t = smoothstep(0.45, 0.78, v_world_normal.y);
	float snow_mask = clamp(height_t * up_t * snow_strength, 0.0, 1.0);
	ALBEDO = mix(base, snow_color, snow_mask);
	ROUGHNESS = mix(roughness_val, 0.68, snow_mask);
	SPECULAR = mix(0.28, 0.52, snow_mask);
}
