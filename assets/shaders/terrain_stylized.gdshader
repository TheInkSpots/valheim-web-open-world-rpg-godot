shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;
// WebGL 2.0 / GL Compatibility opaque multi-layer terrain shader:
// - Normal-mapped biome splatting driven by CUSTOM0 (R=Forest, G=Swamp, B=Snow, A=Path/Sand)
// - Triplanar cliff rock blending on steep slopes (no vertical stretching)
// - World-space macro variation, shoreline wetness sheen, rain wetness & alpine snow micro-sparkle.

uniform sampler2D detail_tex : source_color, filter_nearest, repeat_enable;
uniform float detail_scale : hint_range(0.02, 2.0) = 0.25;
uniform float sea_level = 0.0;
uniform float rain_wetness : hint_range(0.0, 1.0) = 0.0;
uniform float uv_scale : hint_range(0.02, 1.0) = 0.16;

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D forest_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D path_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec4 v_splat;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_splat = CUSTOM0;
}

vec3 sample_triplanar(sampler2D tex, vec3 wp, vec3 wn, float scale) {
	vec3 blend = pow(abs(wn), vec3(4.0));
	blend /= max(dot(blend, vec3(1.0)), 0.0001);
	vec3 x = texture(tex, wp.zy * scale).rgb;
	vec3 y = texture(tex, wp.xz * scale).rgb;
	vec3 z = texture(tex, wp.xy * scale).rgb;
	return x * blend.x + y * blend.y + z * blend.z;
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = v_world_pos.xz * uv_scale;
	vec2 d_uv = v_world_pos.xz * detail_scale;
	float grain = texture(detail_tex, d_uv).r;

	float w_forest = clamp(v_splat.r, 0.0, 1.0);
	float w_swamp = clamp(v_splat.g, 0.0, 1.0);
	float w_snow = clamp(v_splat.b, 0.0, 1.0);
	float w_path = clamp(v_splat.a, 0.0, 1.0);
	float splat_sum = w_forest + w_swamp + w_snow;
	float w_grass = max(0.0, 1.0 - splat_sum);
	float norm_sum = max(w_grass + splat_sum, 0.001);

	vec3 c_grass = texture(grass_albedo, uv).rgb;
	vec3 c_forest = texture(forest_albedo, uv).rgb;
	vec3 c_snow = texture(snow_albedo, uv).rgb;
	vec3 c_path = texture(path_albedo, uv).rgb;
	vec3 c_rock = sample_triplanar(rock_albedo, v_world_pos, v_world_normal, uv_scale * 0.9);

	vec3 tex_col = (
		c_grass * w_grass
		+ c_forest * w_forest
		+ (c_forest * vec3(0.58, 0.62, 0.46)) * w_swamp
		+ c_snow * w_snow
	) / norm_sum;
	tex_col = mix(tex_col, c_path, w_path);

	// Blend textured biome splat with vertex biome tint so Plains/Mistlands/Ashlands keep identity
	float col_lum = max(dot(tex_col, vec3(0.299, 0.587, 0.114)), 0.12);
	vec3 tint_col = COLOR.rgb * clamp(col_lum * 1.45, 0.68, 1.28);
	vec3 col = mix(tint_col, tex_col, 0.62) * mix(0.92, 1.08, grain);

	// Slope-driven triplanar cliff rock & normal blend
	vec3 n_map = mix(texture(grass_normal, uv).rgb, texture(snow_normal, uv).rgb, w_snow);
	float slope_rock = 1.0 - smoothstep(0.56, 0.80, v_world_normal.y);
	col = mix(col, c_rock, slope_rock * 0.92);
	n_map = mix(n_map, sample_triplanar(rock_normal, v_world_pos, v_world_normal, uv_scale * 0.9), slope_rock);

	// Subtle world-space macro tint breakup to prevent visible tiling
	float macro = 0.88 + 0.20 * sin(v_world_pos.x * 0.035) * cos(v_world_pos.z * 0.035);
	col *= macro;

	// Shoreline & rain wetness sheen
	float shore_wet = 1.0 - smoothstep(sea_level - 0.2, sea_level + 1.6, v_world_pos.y);
	float wet = clamp(max(shore_wet, rain_wetness * 0.65), 0.0, 1.0);
	col *= mix(1.0, 0.64, wet * 0.85);

	// Crisp alpine snow micro-sparkle glints
	float glint_cell = hash21(floor(v_world_pos.xz * 18.0));
	float snow_mask = max(w_snow, smoothstep(26.0, 34.0, v_world_pos.y) * smoothstep(0.55, 0.85, v_world_normal.y));
	float sparkle = step(0.985, glint_cell) * snow_mask * (1.0 - slope_rock);
	col += vec3(0.28, 0.34, 0.45) * sparkle;

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	NORMAL_MAP = n_map;
	NORMAL_MAP_DEPTH = 0.85;
	ROUGHNESS = mix(mix(0.92, 0.72, w_snow), 0.24, wet);
	SPECULAR = mix(0.25, 0.55, max(snow_mask, wet));
}
