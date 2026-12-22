shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;
// WebGL 2.0 / GL Compatibility opaque PBR multi-layer terrain shader (10 samplers <= 16 limit):
// - Photo-scanned CC0 albedo + OpenGL normal maps (Poly Haven)
// - Dual-scale rotated anti-tiling eliminates grid repetition on meadows/forest/snow/path
// - Triplanar cliff rock blending on steep slopes (no vertical stretching)
// - Biome splatting driven by CUSTOM0 (R=Forest, G=Swamp, B=Snow, A=Path/Sand)
// - Shoreline/rain wetness sheen & alpine snow micro-sparkle (NO ALPHA writes).

uniform float sea_level = 0.0;
uniform float rain_wetness : hint_range(0.0, 1.0) = 0.0;
uniform float uv_scale : hint_range(0.02, 1.0) = 0.14;

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D forest_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D forest_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D path_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D path_normal : hint_normal, filter_linear_mipmap, repeat_enable;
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

vec3 sample_dual(sampler2D tex, vec2 wp_xz, float scale) {
	vec2 uv1 = wp_xz * scale;
	const mat2 rot37 = mat2(vec2(0.7986, -0.6018), vec2(0.6018, 0.7986));
	vec2 uv2 = (rot37 * wp_xz) * (scale * 0.29) + vec2(0.37, 0.19);
	float blend = smoothstep(0.25, 0.75, sin(wp_xz.x * 0.028) * cos(wp_xz.y * 0.024) * 0.5 + 0.5);
	return mix(texture(tex, uv1).rgb, texture(tex, uv2).rgb, blend * 0.42);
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
	vec2 wp_xz = v_world_pos.xz;

	float w_forest = clamp(v_splat.r, 0.0, 1.0);
	float w_swamp = clamp(v_splat.g, 0.0, 1.0);
	float w_snow = clamp(v_splat.b, 0.0, 1.0);
	float w_path = clamp(v_splat.a, 0.0, 1.0);
	float splat_sum = w_forest + w_swamp + w_snow;
	float w_grass = max(0.0, 1.0 - splat_sum);
	float norm_sum = max(w_grass + splat_sum, 0.001);

	vec3 c_grass = sample_dual(grass_albedo, wp_xz, uv_scale);
	vec3 c_forest = sample_dual(forest_albedo, wp_xz, uv_scale);
	vec3 c_snow = sample_dual(snow_albedo, wp_xz, uv_scale * 0.9);
	vec3 c_path = sample_dual(path_albedo, wp_xz, uv_scale * 1.15);
	vec3 c_rock = sample_triplanar(rock_albedo, v_world_pos, v_world_normal, uv_scale * 0.85);

	vec3 n_grass = sample_dual(grass_normal, wp_xz, uv_scale);
	vec3 n_forest = sample_dual(forest_normal, wp_xz, uv_scale);
	vec3 n_snow = sample_dual(snow_normal, wp_xz, uv_scale * 0.9);
	vec3 n_path = sample_dual(path_normal, wp_xz, uv_scale * 1.15);

	vec3 tex_col = (
		c_grass * w_grass
		+ c_forest * w_forest
		+ (c_forest * vec3(0.56, 0.62, 0.44)) * w_swamp
		+ c_snow * w_snow
	) / norm_sum;
	tex_col = mix(tex_col, c_path, w_path);

	vec3 n_map = (
		n_grass * w_grass
		+ n_forest * (w_forest + w_swamp)
		+ n_snow * w_snow
	) / norm_sum;
	n_map = mix(n_map, n_path, w_path);

	// Let photo-scanned texture lead while preserving Plains/Mistlands/Ashlands biome identity
	float col_lum = max(dot(tex_col, vec3(0.299, 0.587, 0.114)), 0.12);
	vec3 tint_col = COLOR.rgb * clamp(col_lum * 1.38, 0.65, 1.30);
	vec3 col = mix(tint_col, tex_col, 0.78);

	// Slope-driven triplanar cliff rock albedo & normal blend
	float slope_rock = 1.0 - smoothstep(0.54, 0.78, v_world_normal.y);
	col = mix(col, c_rock, slope_rock * 0.94);
	n_map = mix(n_map, sample_triplanar(rock_normal, v_world_pos, v_world_normal, uv_scale * 0.85), slope_rock);

	// Gentle broad macro variation so distant vistas read naturally
	float macro = 0.90 + 0.18 * sin(wp_xz.x * 0.021) * cos(wp_xz.y * 0.019);
	col *= macro;

	// Shoreline & rain wetness sheen
	float shore_wet = 1.0 - smoothstep(sea_level - 0.25, sea_level + 1.8, v_world_pos.y);
	float wet = clamp(max(shore_wet, rain_wetness * 0.65), 0.0, 1.0);
	col *= mix(1.0, 0.62, wet * 0.85);

	// Crisp alpine snow micro-sparkle glints
	float glint_cell = hash21(floor(wp_xz * 18.0));
	float snow_mask = max(w_snow, smoothstep(26.0, 34.0, v_world_pos.y) * smoothstep(0.55, 0.85, v_world_normal.y));
	float sparkle = step(0.986, glint_cell) * snow_mask * (1.0 - slope_rock);
	col += vec3(0.24, 0.30, 0.42) * sparkle;

	float base_rough = mix(mix(0.85, 0.62, w_snow), 0.88, slope_rock);
	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	NORMAL_MAP = normalize(n_map * 2.0 - 1.0) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = mix(0.95, 1.20, slope_rock);
	ROUGHNESS = mix(base_rough, 0.20, wet);
	SPECULAR = mix(mix(0.28, 0.52, snow_mask), 0.62, wet);
}
