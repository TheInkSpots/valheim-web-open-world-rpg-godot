shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;
// WebGL 2.0 Gerstner ocean surface synced with OceanPlane.sample_wave_height().
// Uses 3 directional Gerstner waves, dual-scrolling ripple normal maps, Fresnel sky tint,
// vertex-baked analytic shore depth (COLOR.r * 15m) & storm crest whitecaps.

uniform float world_time = 0.0;
uniform float wave_height : hint_range(0.1, 4.0) = 0.7;
uniform float storm_intensity : hint_range(0.1, 1.0) = 0.35;
uniform vec2 wind_dir = vec2(0.7, 0.7);
uniform sampler2D ripple_normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D ripple_normal_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 shallow_color : source_color = vec3(0.12, 0.44, 0.48);
uniform vec3 deep_color : source_color = vec3(0.02, 0.11, 0.20);
uniform vec3 sky_tint : source_color = vec3(0.42, 0.62, 0.76);
uniform vec3 foam_color : source_color = vec3(0.88, 0.94, 0.98);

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
	vec2 uv1 = v_world_pos.xz * 0.09 + vec2(t_sec * 0.025, t_sec * 0.014);
	vec2 uv2 = v_world_pos.xz * 0.13 + vec2(-t_sec * 0.019, t_sec * 0.031);
	vec3 n_detail = normalize(mix(texture(ripple_normal_a, uv1).rgb, texture(ripple_normal_b, uv2).rgb, 0.5));

	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 4.0);
	float depth_t = smoothstep(0.3, 9.0, v_depth_m);
	vec3 col = mix(shallow_color, deep_color, depth_t);
	col = mix(col, sky_tint, fresnel * 0.65);

	float shore_band = 1.0 - smoothstep(0.0, 1.35 + 0.35 * sin(t_sec * 2.2 + v_world_pos.x * 0.4), v_depth_m);
	float crest_foam = smoothstep(0.75 * eff_storm, 1.65 * eff_storm, v_crest);
	float foam = clamp(max(shore_band * 0.9, crest_foam * 0.75), 0.0, 1.0);

	ALBEDO = mix(col, foam_color, foam);
	NORMAL_MAP = n_detail;
	NORMAL_MAP_DEPTH = 0.55;
	ROUGHNESS = mix(0.14, 0.65, foam);
	ALPHA = mix(0.76, 0.97, clamp(depth_t + foam, 0.0, 1.0));
}
