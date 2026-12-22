shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;
// WebGL 2.0 Gerstner ocean surface synced bit-for-bit with OceanPlane.sample_wave_height().
// Uses 3 directional Gerstner waves, 3-scale tangent-space UDN ripple normal blending
// (mrdoob/three.js water normal maps), exponential depth absorption, Schlick Fresnel (F0=0.02),
// textured shore surf & crest whitecaps (`water_foam`), and shallow beach caustics.

uniform float world_time = 0.0;
uniform float wave_height : hint_range(0.1, 4.0) = 0.7;
uniform float storm_intensity : hint_range(0.1, 1.0) = 0.35;
uniform vec2 wind_dir = vec2(0.7, 0.7);
uniform sampler2D ripple_normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D ripple_normal_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D water_foam : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 shallow_color : source_color = vec3(0.10, 0.42, 0.46);
uniform vec3 deep_color : source_color = vec3(0.015, 0.08, 0.16);
uniform vec3 sky_tint : source_color = vec3(0.46, 0.66, 0.80);
uniform vec3 foam_color : source_color = vec3(0.92, 0.96, 1.0);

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

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_depth_m = clamp(COLOR.r, 0.0, 1.0) * 15.0;
	float t_sec = world_time > 0.001 ? world_time : TIME;
	float eff_storm = clamp(max(storm_intensity, wave_height * 0.35), 0.12, 1.0);
	vec2 wd = length(wind_dir) > 0.001 ? normalize(wind_dir) : vec2(0.85, 0.52);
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
	float eff_storm = clamp(max(storm_intensity, wave_height * 0.35), 0.12, 1.0);
	vec2 wd = length(wind_dir) > 0.001 ? normalize(wind_dir) : vec2(0.85, 0.52);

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

	// Exponential shallow-to-deep Beer-Lambert color absorption
	float absorb = 1.0 - exp(-v_depth_m * 0.34);
	vec3 water_col = mix(shallow_color, deep_color, clamp(absorb, 0.0, 1.0));

	// Subtle animated shallow beach caustics
	float caustic_a = texture(water_foam, v_world_pos.xz * 0.22 + vec2(t_sec * 0.032, t_sec * 0.021)).r;
	float caustic_b = texture(water_foam, v_world_pos.xz * 0.18 - vec2(t_sec * 0.027, -t_sec * 0.035)).r;
	float shallow_mask = 1.0 - smoothstep(0.4, 4.8, v_depth_m);
	water_col += vec3(0.08, 0.20, 0.22) * pow(caustic_a * caustic_b, 1.1) * shallow_mask * 1.6;

	// Physical Schlick Fresnel (F0 = 0.02 for air->water)
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);
	vec3 col = mix(water_col, sky_tint, clamp(fresnel * 0.85, 0.0, 0.82));

	// Textured animated shore surf lace & storm crest whitecaps
	float foam_tex_a = texture(water_foam, v_world_pos.xz * 0.16 + wd * (t_sec * 0.04)).r;
	float foam_tex_b = texture(water_foam, v_world_pos.xz * 0.31 - wd * (t_sec * 0.025)).r;
	float foam_lace = clamp(foam_tex_a * 0.65 + foam_tex_b * 0.55, 0.0, 1.0);

	float shore_wave = 1.0 - smoothstep(0.0, 1.8 + 0.45 * sin(t_sec * 2.1 + v_world_pos.x * 0.35 + v_world_pos.z * 0.25), v_depth_m);
	float shore_foam = smoothstep(0.28, 0.78, shore_wave * (0.55 + foam_lace * 0.95));
	float crest_mask = smoothstep(0.58 * eff_storm, 1.45 * eff_storm, v_crest);
	float crest_foam = smoothstep(0.32, 0.82, crest_mask * (0.45 + foam_lace * 1.05));
	float foam = clamp(max(shore_foam * 0.92, crest_foam * 0.80), 0.0, 1.0);

	ALBEDO = mix(col, foam_color, foam);
	NORMAL_MAP = n_udn * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = mix(0.82, 0.28, foam);
	ROUGHNESS = mix(0.06, 0.55, foam);
	SPECULAR = mix(0.85, 0.25, foam);
	ALPHA = mix(0.72, 0.98, clamp(absorb * 0.92 + fresnel * 0.35 + foam, 0.0, 1.0));
}
