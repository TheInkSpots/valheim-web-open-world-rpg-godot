shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;
// WebGL 2.0 / GL Compatibility Gerstner ocean surface synced bit-for-bit with OceanPlane.sample_wave_height().
// Features:
// - View-space water depth via hint_depth_texture vs FRAGCOORD.z (with vertex COLOR.r bathymetry fallback)
// - Beer-Lambert exponential absorption between shallow turquoise & deep navy
// - Depth-masked screen-space refraction distortion via hint_screen_texture
// - 3-scale tangent-space UDN ripple normal maps, Schlick Fresnel (F0=0.02), caustics
// - Noise-modulated animated white shore foam below foam_distance & storm crest whitecaps.

global uniform vec2 wind_direction;
global uniform float wind_strength;

uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;

uniform float world_time = 0.0;
uniform float wave_height : hint_range(0.1, 4.0) = 0.7;
uniform float storm_intensity : hint_range(0.1, 1.0) = 0.35;
uniform vec2 wind_dir = vec2(0.7, 0.7);
uniform sampler2D ripple_normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D ripple_normal_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D water_foam : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 shallow_color : source_color = vec3(0.10, 0.48, 0.52);
uniform vec3 deep_color : source_color = vec3(0.015, 0.08, 0.16);
uniform vec3 sky_tint : source_color = vec3(0.46, 0.66, 0.80);
uniform vec3 foam_color : source_color = vec3(0.92, 0.96, 1.0);
uniform float beer_factor : hint_range(0.05, 2.0) = 0.36;
uniform float foam_distance : hint_range(0.1, 6.0) = 1.85;
uniform float refraction_strength : hint_range(0.0, 0.08) = 0.022;

varying vec3 v_world_pos;
varying float v_crest;
varying float v_depth_m;

vec3 gerstner(vec2 xz, vec2 dir, float wavelength, float steep, float speed, float t_sec, float eff_storm, inout vec3 tangent, inout vec3 binormal) {
	float k = 6.2831853 / wavelength;
	float c = sqrt(9.81 / k) * speed;
	vec2 d = normalize(dir);
	float q = steep * eff_storm;
	float a = q / k;
	float f = k * (dot(d, xz) - c * t_sec);
	float cp = cos(f);
	float sp = sin(f);
	tangent += vec3(-d.x * d.x * q * sp, d.x * q * cp, -d.x * d.y * q * sp);
	binormal += vec3(-d.x * d.y * q * sp, d.y * q * cp, -d.y * d.y * q * sp);
	return vec3(d.x * a * cp, a * sp, d.y * a * cp);
}

vec3 unpack_n(vec3 s) {
	return s * 2.0 - 1.0;
}

float depth_to_view_z(vec2 screen_uv, float raw_depth, mat4 inv_proj) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(screen_uv * 2.0 - 1.0, raw_depth * 2.0 - 1.0);
#else
	vec3 ndc = vec3(screen_uv * 2.0 - 1.0, raw_depth);
#endif
	vec4 view_pos = inv_proj * vec4(ndc, 1.0);
	return view_pos.z / max(abs(view_pos.w), 0.0001);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_depth_m = clamp(COLOR.r, 0.0, 1.0) * 15.0;
	float t_sec = world_time > 0.001 ? world_time : TIME;
	float eff_storm = clamp(max(storm_intensity, wave_height * 0.35), 0.12, 1.0);
	vec2 active_wind = length(wind_dir) > 0.001 ? wind_dir : wind_direction;
	vec2 wd = length(active_wind) > 0.001 ? normalize(active_wind) : vec2(0.85, 0.52);
	vec2 w_perp = vec2(-wd.y, wd.x);

	vec3 t = vec3(1.0, 0.0, 0.0);
	vec3 b = vec3(0.0, 0.0, 1.0);
	vec3 disp = vec3(0.0);
	disp += gerstner(wp.xz, wd, 38.0, 0.28, 1.00, t_sec, eff_storm, t, b);
	disp += gerstner(wp.xz, wd * -0.45 + w_perp * 0.89, 22.0, 0.22, 1.15, t_sec, eff_storm, t, b);
	disp += gerstner(wp.xz, wd * 0.20 - w_perp * 0.98, 11.5, 0.14, 1.35, t_sec, eff_storm, t, b);
	VERTEX += disp;
	v_crest = disp.y;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize(cross(b, t));
}

void fragment() {
	float t_sec = world_time > 0.001 ? world_time : TIME;
	float eff_storm = clamp(max(max(storm_intensity, wave_height * 0.35), wind_strength * 0.35), 0.12, 1.0);
	vec2 active_wind = length(wind_dir) > 0.001 ? wind_dir : wind_direction;
	vec2 wd = length(active_wind) > 0.001 ? normalize(active_wind) : vec2(0.85, 0.52);

	// 3-scale tangent-space UDN normal blending (swell + cross-chop + micro-ripples)
	vec2 uv_swell = v_world_pos.xz * 0.045 + wd * (t_sec * 0.028);
	vec2 uv_chop = v_world_pos.xz * 0.11 + vec2(-t_sec * 0.024, t_sec * 0.033);
	vec2 uv_micro = v_world_pos.xz * 0.27 + vec2(t_sec * 0.041, -t_sec * 0.029);

	vec3 n1 = unpack_n(texture(ripple_normal_a, uv_swell).rgb);
	vec3 n2 = unpack_n(texture(ripple_normal_b, uv_chop).rgb);
	vec3 n3 = unpack_n(texture(ripple_normal_a, uv_micro).rgb);
	vec3 n_udn = normalize(vec3(
		n1.xy * 0.85 + n2.xy * 0.65 + n3.xy * 0.35,
		max(0.25, n1.z)
	));

	// Reconstruct view-space water depth from hint_depth_texture vs FRAGCOORD.z
	float raw_bg_depth = texture(depth_texture, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	bool is_sky_bg = raw_bg_depth >= 0.9995;
#else
	bool is_sky_bg = raw_bg_depth <= 0.0005;
#endif
	float bg_view_z = depth_to_view_z(SCREEN_UV, raw_bg_depth, INV_PROJECTION_MATRIX);
	float water_view_z = depth_to_view_z(SCREEN_UV, FRAGCOORD.z, INV_PROJECTION_MATRIX);
	float depth_from_buffer = max(0.0, water_view_z - bg_view_z);
	float water_depth = is_sky_bg ? v_depth_m : min(max(depth_from_buffer, 0.0), 30.0);

	// Beer's Law exponential absorption between shallow turquoise & deep navy
	float transmittance = exp(-water_depth * beer_factor);
	float absorb = 1.0 - transmittance;
	vec3 water_col = mix(shallow_color, deep_color, clamp(absorb, 0.0, 1.0));

	// Depth-masked screen-space refraction distortion (prevents sampling above-water foreground silhouettes)
	float refract_fade = clamp(water_depth * 0.65, 0.0, 1.0) * (1.0 - clamp(absorb * 0.75, 0.0, 0.85));
	vec2 ref_uv = clamp(SCREEN_UV + n_udn.xy * refraction_strength * refract_fade, vec2(0.002), vec2(0.998));
	float ref_bg_depth = texture(depth_texture, ref_uv).r;
	float ref_view_z = depth_to_view_z(ref_uv, ref_bg_depth, INV_PROJECTION_MATRIX);
	if (ref_view_z > water_view_z) {
		ref_uv = SCREEN_UV;
	}
	vec3 refracted_bg = texture(screen_texture, ref_uv).rgb;
	vec3 subsurface_col = mix(water_col, refracted_bg * mix(vec3(1.0), shallow_color * 1.45, clamp(absorb * 0.7, 0.0, 0.7)), transmittance * 0.78);

	// Subtle animated shallow beach caustics
	float caustic_a = texture(water_foam, v_world_pos.xz * 0.22 + vec2(t_sec * 0.032, t_sec * 0.021)).r;
	float caustic_b = texture(water_foam, v_world_pos.xz * 0.18 - vec2(t_sec * 0.027, -t_sec * 0.035)).r;
	float shallow_mask = 1.0 - smoothstep(0.4, 4.8, water_depth);
	subsurface_col += vec3(0.08, 0.20, 0.22) * pow(caustic_a * caustic_b, 1.1) * shallow_mask * 1.5;

	// Physical Schlick Fresnel (F0 = 0.02 for air->water)
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);
	vec3 col = mix(subsurface_col, sky_tint, clamp(fresnel * 0.85, 0.0, 0.82));

	// Noise-modulated animated white shore foam below foam_distance & storm crest whitecaps
	float foam_tex_a = texture(water_foam, v_world_pos.xz * 0.16 + wd * (t_sec * 0.04)).r;
	float foam_tex_b = texture(water_foam, v_world_pos.xz * 0.31 - wd * (t_sec * 0.025)).r;
	float foam_lace = clamp(foam_tex_a * 0.65 + foam_tex_b * 0.55, 0.0, 1.0);

	float shore_span = max(0.15, foam_distance + 0.42 * sin(t_sec * 2.1 + v_world_pos.x * 0.35 + v_world_pos.z * 0.25));
	float shore_wave = 1.0 - smoothstep(0.0, shore_span, water_depth);
	float shore_foam = smoothstep(0.24, 0.76, shore_wave * (0.55 + foam_lace * 0.95));
	float crest_mask = smoothstep(0.58 * eff_storm, 1.45 * eff_storm, v_crest);
	float crest_foam = smoothstep(0.32, 0.82, crest_mask * (0.45 + foam_lace * 1.05));
	float foam = clamp(max(shore_foam * 0.94, crest_foam * 0.80), 0.0, 1.0);

	ALBEDO = mix(col, foam_color, foam);
	NORMAL_MAP = n_udn * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = mix(0.82, 0.28, foam);
	ROUGHNESS = mix(0.06, 0.55, foam);
	SPECULAR = mix(0.85, 0.25, foam);
	// Smooth shoreline alpha feather prevents hard intersection seams while refraction carries interior transparency
	ALPHA = clamp(max(smoothstep(0.0, 0.18, water_depth), foam), 0.0, 1.0);
}
