shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled;
// Full-screen post-processing quad shader (extra_cull_margin = 16384.0) parented to Camera3D.
// WebGL 2.0 / GL Compatibility + Forward+ safe:
// - Reads hint_depth_texture & hint_screen_texture for custom height-based atmospheric distance haze
//   shifting toward cool blue in shadows and warm gold toward global sun_direction
// - Edge chromatic aberration, animated subtle film grain, and cinematic vignette.

global uniform vec3 sun_direction;
global uniform vec3 sun_color;

uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;

group_uniforms AtmosphericHaze;
uniform float haze_density : hint_range(0.0, 0.03) = 0.0022;
uniform float haze_start_distance : hint_range(0.0, 120.0) = 40.0;
uniform float haze_max_opacity : hint_range(0.0, 0.85) = 0.28;
uniform float haze_base_height = 2.0;
uniform float haze_height_falloff : hint_range(0.005, 0.25) = 0.045;
uniform vec3 shadow_haze_color : source_color = vec3(0.26, 0.38, 0.58);
uniform vec3 sun_haze_color : source_color = vec3(0.92, 0.72, 0.44);
uniform float sun_scatter_power : hint_range(1.0, 16.0) = 4.5;

group_uniforms LensAndFilm;
uniform float ca_strength : hint_range(0.0, 0.012) = 0.0018;
uniform float grain_strength : hint_range(0.0, 0.08) = 0.014;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.22;
uniform float vignette_softness : hint_range(0.1, 1.2) = 0.55;

void vertex() {
	// Place fullscreen quad directly in clip space; depth_test_disabled guarantees draw on all renderers
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv * 2.0 - 1.0;
	float edge_r2 = dot(centered, centered);

	// 1. Subtle edge-weighted chromatic aberration
	vec2 ca_offset = centered * (ca_strength * edge_r2);
	float r_ch = texture(screen_texture, clamp(uv + ca_offset, vec2(0.001), vec2(0.999))).r;
	float g_ch = texture(screen_texture, uv).g;
	float b_ch = texture(screen_texture, clamp(uv - ca_offset, vec2(0.001), vec2(0.999))).b;
	vec3 col = vec3(r_ch, g_ch, b_ch);

	// 2. Depth-driven height-based atmospheric distance haze (cool blue shadows -> warm gold toward sun)
	float raw_depth = texture(depth_texture, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	bool is_sky = raw_depth >= 0.9995;
	vec3 ndc = vec3(centered, raw_depth * 2.0 - 1.0);
#else
	bool is_sky = raw_depth <= 0.0005;
	vec3 ndc = vec3(centered, raw_depth);
#endif

	if (!is_sky && haze_density > 0.00001) {
		vec4 view_pos = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
		view_pos.xyz /= max(abs(view_pos.w), 0.0001);
		vec3 world_pos = (INV_VIEW_MATRIX * vec4(view_pos.xyz, 1.0)).xyz;
		vec3 to_frag = world_pos - CAMERA_POSITION_WORLD;
		float dist = length(to_frag);
		vec3 view_dir_w = dist > 0.001 ? (to_frag / dist) : vec3(0.0, 0.0, -1.0);

		float eff_dist = max(0.0, dist - haze_start_distance);
		float height_above = max(0.0, world_pos.y - haze_base_height);
		float height_factor = exp(-height_above * haze_height_falloff);
		float haze_amount = clamp((1.0 - exp(-eff_dist * haze_density)) * height_factor, 0.0, haze_max_opacity);

		vec3 s_dir = length(sun_direction) > 0.001 ? normalize(sun_direction) : normalize(vec3(0.45, 0.68, 0.57));
		float sun_align = pow(max(dot(view_dir_w, s_dir), 0.0), sun_scatter_power);
		// Shift smoothly from warm sunlit day haze to silver-blue moonlit night mist
		float day_luma = clamp((sun_color.r - sun_color.b * 0.72) * 2.6, 0.0, 1.0);
		vec3 night_haze = mix(vec3(0.11, 0.17, 0.29), vec3(0.28, 0.38, 0.58), sun_align * 0.75);
		vec3 warm_haze = sun_haze_color * (length(sun_color) > 0.05 ? mix(vec3(1.0), sun_color, 0.65) : vec3(1.0));
		vec3 day_haze = mix(shadow_haze_color, warm_haze, sun_align);
		vec3 haze_col = mix(night_haze, day_haze, day_luma);
		col = mix(col, haze_col, haze_amount);
	}

	// 3. Subtle animated film grain
	if (grain_strength > 0.0001) {
		float n = hash12(FRAGCOORD.xy + fract(TIME * 17.31) * 251.0) - 0.5;
		col += vec3(n * grain_strength);
	}

	// 4. Subtle cinematic vignette
	if (vignette_strength > 0.0001) {
		float r = length(centered * vec2(0.82, 1.0));
		float vig = smoothstep(1.05 - vignette_softness, 1.38, r);
		col *= 1.0 - vig * vignette_strength;
	}

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ALPHA = 1.0;
}
