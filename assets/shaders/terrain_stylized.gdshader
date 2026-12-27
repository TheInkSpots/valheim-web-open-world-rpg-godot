shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;
// WebGL 2.0 / GL Compatibility opaque PBR multi-layer triplanar terrain shader (11 samplers <= 16 limit):
// - Photo-scanned CC0 albedo + OpenGL normal maps (Poly Haven)
// - Dual-scale rotated anti-tiling + procedural macro-variation noise texture break up repetition
// - World-space triplanar cliff rock albedo & properly unpacked/blended world-space normals (no UV stretching)
// - Configurable slope_threshold & slope_sharpness plus per-layer roughness controls
// - Biome splatting driven by CUSTOM0 (R=Forest, G=Swamp, B=Snow, A=Path/Sand)
// - Shoreline/rain wetness sheen & alpine snow micro-sparkle (NO ALPHA writes; opaque pass).

uniform float sea_level = 0.0;
uniform float rain_wetness : hint_range(0.0, 1.0) = 0.0;
uniform float uv_scale : hint_range(0.02, 1.0) = 0.14;
uniform float albedo_exposure : hint_range(0.4, 1.4) = 0.76;

group_uniforms SlopeBlending;
uniform float slope_threshold : hint_range(0.0, 1.0) = 0.66;
uniform float slope_sharpness : hint_range(1.0, 20.0) = 6.5;

group_uniforms MacroVariation;
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform float macro_scale : hint_range(0.002, 0.1) = 0.016;
uniform float macro_strength : hint_range(0.0, 0.5) = 0.16;

group_uniforms LayerRoughness;
uniform float grass_roughness : hint_range(0.1, 1.0) = 0.85;
uniform float rock_roughness : hint_range(0.1, 1.0) = 0.88;
uniform float snow_roughness : hint_range(0.1, 1.0) = 0.58;
uniform float path_roughness : hint_range(0.1, 1.0) = 0.82;

group_uniforms TerrainTextures;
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

vec3 sample_dual(sampler2D tex, vec2 wp_xz, float scale, float macro_mix) {
	vec2 uv1 = wp_xz * scale;
	const mat2 rot37 = mat2(vec2(0.7986, -0.6018), vec2(0.6018, 0.7986));
	vec2 uv2 = (rot37 * wp_xz) * (scale * 0.29) + vec2(0.37, 0.19);
	return mix(texture(tex, uv1).rgb, texture(tex, uv2).rgb, macro_mix * 0.45);
}

vec3 triplanar_weights(vec3 wn) {
	vec3 b = pow(abs(wn), vec3(4.0));
	return b / max(dot(b, vec3(1.0)), 0.0001);
}

vec3 sample_triplanar(sampler2D tex, vec3 wp, vec3 blend, float scale) {
	vec3 x = texture(tex, wp.zy * scale).rgb;
	vec3 y = texture(tex, wp.xz * scale).rgb;
	vec3 z = texture(tex, wp.xy * scale).rgb;
	return x * blend.x + y * blend.y + z * blend.z;
}

// Unpacks tangent-space normal maps on all 3 triplanar axes and blends them properly in world space (UDN/Whiteout).
vec3 sample_triplanar_world_normal(sampler2D norm_tex, vec3 wp, vec3 wn, vec3 blend, float scale, float strength) {
	vec3 tn_x = texture(norm_tex, wp.zy * scale).rgb * 2.0 - 1.0;
	vec3 tn_y = texture(norm_tex, wp.xz * scale).rgb * 2.0 - 1.0;
	vec3 tn_z = texture(norm_tex, wp.xy * scale).rgb * 2.0 - 1.0;

	tn_x.xy *= strength;
	tn_y.xy *= strength;
	tn_z.xy *= strength;

	vec3 axis_sign = sign(wn);
	axis_sign.x = axis_sign.x == 0.0 ? 1.0 : axis_sign.x;
	axis_sign.y = axis_sign.y == 0.0 ? 1.0 : axis_sign.y;
	axis_sign.z = axis_sign.z == 0.0 ? 1.0 : axis_sign.z;

	vec3 nx = vec3(abs(tn_x.z) * axis_sign.x, tn_x.y + wn.y, tn_x.x + wn.z);
	vec3 ny = vec3(tn_y.x + wn.x, abs(tn_y.z) * axis_sign.y, tn_y.y + wn.z);
	vec3 nz = vec3(tn_z.x + wn.x, tn_z.y + wn.y, abs(tn_z.z) * axis_sign.z);

	return normalize(nx * blend.x + ny * blend.y + nz * blend.z);
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 wp_xz = v_world_pos.xz;
	vec3 wn = normalize(v_world_normal);
	vec3 tri_b = triplanar_weights(wn);

	// Dual-octave macro noise breaks up distant tiling repetition across albedo and roughness
	float macro_hi = texture(macro_noise, wp_xz * macro_scale).r;
	float macro_lo = texture(macro_noise, wp_xz * (macro_scale * 0.37) + vec2(0.41, 0.73)).r;
	float macro_val = clamp(macro_hi * 0.65 + macro_lo * 0.35, 0.0, 1.0);

	float w_forest = clamp(v_splat.r, 0.0, 1.0);
	float w_swamp = clamp(v_splat.g, 0.0, 1.0);
	float w_snow = clamp(v_splat.b, 0.0, 1.0);
	float w_path = clamp(v_splat.a, 0.0, 1.0);
	float splat_sum = w_forest + w_swamp + w_snow;
	float w_grass = max(0.0, 1.0 - splat_sum);
	float norm_sum = max(w_grass + splat_sum, 0.001);

	vec3 c_grass = sample_dual(grass_albedo, wp_xz, uv_scale, macro_val);
	vec3 c_forest = sample_dual(forest_albedo, wp_xz, uv_scale, macro_val);
	vec3 c_snow = sample_dual(snow_albedo, wp_xz, uv_scale * 0.9, macro_val);
	vec3 c_path = sample_dual(path_albedo, wp_xz, uv_scale * 1.15, macro_val);
	vec3 c_rock = sample_triplanar(rock_albedo, v_world_pos, tri_b, uv_scale * 0.85);

	vec3 n_grass = sample_dual(grass_normal, wp_xz, uv_scale, macro_val);
	vec3 n_forest = sample_dual(forest_normal, wp_xz, uv_scale, macro_val);
	vec3 n_snow = sample_dual(snow_normal, wp_xz, uv_scale * 0.9, macro_val);
	vec3 n_path = sample_dual(path_normal, wp_xz, uv_scale * 1.15, macro_val);

	vec3 tex_col = (
		c_grass * w_grass
		+ c_forest * w_forest
		+ (c_forest * vec3(0.56, 0.62, 0.44)) * w_swamp
		+ c_snow * w_snow
	) / norm_sum;
	tex_col = mix(tex_col, c_path, w_path);

	vec3 n_planar_raw = (
		n_grass * w_grass
		+ n_forest * (w_forest + w_swamp)
		+ n_snow * w_snow
	) / norm_sum;
	n_planar_raw = mix(n_planar_raw, n_path, w_path);

	// Unpack horizontal biome normal into world space (X->+X, Y->+Z, Z->+Y)
	vec3 tn_planar = n_planar_raw * 2.0 - 1.0;
	vec3 wn_planar = normalize(vec3(
		wn.x + tn_planar.x * 0.92,
		max(0.15, wn.y) * max(0.35, tn_planar.z),
		wn.z + tn_planar.y * 0.92
	));

	// Let photo-scanned texture lead while preserving Plains/Mistlands/Ashlands biome identity
	float col_lum = max(dot(tex_col, vec3(0.299, 0.587, 0.114)), 0.12);
	vec3 tint_col = COLOR.rgb * clamp(col_lum * 1.38, 0.65, 1.30);
	vec3 col = mix(tint_col, tex_col, 0.78);

	// Configurable slope-driven triplanar cliff rock albedo & world-space normal blend
	float slope_half = 0.5 / max(slope_sharpness, 0.5);
	float slope_rock = 1.0 - smoothstep(
		clamp(slope_threshold - slope_half, 0.0, 0.98),
		clamp(slope_threshold + slope_half, 0.02, 1.0),
		wn.y
	);
	vec3 wn_rock = sample_triplanar_world_normal(rock_normal, v_world_pos, wn, tri_b, uv_scale * 0.85, 1.15);
	col = mix(col, c_rock, slope_rock * 0.94);
	vec3 wn_final = normalize(mix(wn_planar, wn_rock, slope_rock));

	// Ground photo-scanned albedo under PhysicalSky HDR irradiance (snow retains crisp highlights)
	float snow_mask = max(w_snow, smoothstep(26.0, 34.0, v_world_pos.y) * smoothstep(0.55, 0.85, wn.y));
	float macro_tint = 1.0 + (macro_val - 0.5) * 2.0 * macro_strength;
	col *= macro_tint * mix(albedo_exposure, 0.90, snow_mask * (1.0 - slope_rock));

	// Shoreline & rain wetness sheen
	float shore_wet = 1.0 - smoothstep(sea_level - 0.25, sea_level + 1.8, v_world_pos.y);
	float wet = clamp(max(shore_wet, rain_wetness * 0.65), 0.0, 1.0);
	col *= mix(1.0, 0.62, wet * 0.85);

	// Crisp alpine snow micro-sparkle glints
	float glint_cell = hash21(floor(wp_xz * 18.0));
	float sparkle = step(0.986, glint_cell) * snow_mask * (1.0 - slope_rock);
	col += vec3(0.20, 0.26, 0.36) * sparkle;

	float flat_rough = mix(grass_roughness, snow_roughness, w_snow);
	flat_rough = mix(flat_rough, path_roughness, w_path);
	float base_rough = clamp(mix(flat_rough, rock_roughness, slope_rock) + (macro_val - 0.5) * 0.14, 0.18, 0.98);

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn_final, 0.0)).xyz);
	ROUGHNESS = mix(base_rough, 0.22, wet);
	SPECULAR = mix(mix(0.16, 0.42, snow_mask), 0.58, wet);
}
