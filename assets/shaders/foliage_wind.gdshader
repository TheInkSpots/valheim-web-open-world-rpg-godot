shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert, specular_schlick_ggx;
// Opaque-pass (alpha-scissor) interactive wind sway, radial player bending,
// INSTANCE_CUSTOM tint/phase variation, vertical AO & backlit crown translucency.

global uniform vec3 player_position;
global uniform vec2 wind_direction;
global uniform float wind_strength;
global uniform vec3 sun_color;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform bool has_albedo_tex = true;
uniform bool alpha_scissor_enabled = false;
uniform float alpha_scissor_threshold : hint_range(0.0, 1.0) = 0.5;
uniform bool use_vertex_color = false;
uniform bool use_uv_wind_mask = false;
uniform bool use_vertex_color_mask = false;
uniform vec3 albedo_tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float roughness_val : hint_range(0.0, 1.0) = 0.88;
uniform vec3 emission_color : source_color = vec3(0.0, 0.0, 0.0);
uniform float emission_energy : hint_range(0.0, 4.0) = 0.0;

uniform vec2 wind_dir = vec2(0.7, 0.7);
uniform float wind_strength_local : hint_range(0.0, 2.0) = 0.55;
uniform float sway_start_y : hint_range(0.0, 4.0) = 1.4;
uniform float sway_height : hint_range(0.2, 12.0) = 6.0;
uniform float sway_amp : hint_range(0.0, 0.6) = 0.14;
uniform float flutter_amp : hint_range(0.0, 0.2) = 0.045;
uniform float backlight_strength : hint_range(0.0, 1.0) = 0.35;

group_uniforms PlayerInteraction;
uniform float player_bend_radius : hint_range(0.0, 5.0) = 1.75;
uniform float player_bend_strength : hint_range(0.0, 1.5) = 0.55;

varying float v_height_t;
varying vec3 v_world_pos;
varying vec4 v_inst_custom;

void vertex() {
	// Combine node & instance world origin so MultiMesh blades and trees sway asynchronously
	vec3 inst_world_origin = MODEL_MATRIX[3].xyz;
	vec3 async_seed = NODE_POSITION_WORLD * 0.25 + inst_world_origin;
	v_inst_custom = INSTANCE_CUSTOM;

	float h_raw = clamp((VERTEX.y - sway_start_y) / max(0.05, sway_height), 0.0, 1.0);
	if (use_uv_wind_mask) {
		h_raw = clamp(UV.y, 0.0, 1.0);
	} else if (use_vertex_color_mask) {
		h_raw = clamp(COLOR.r, 0.0, 1.0);
	}
	v_height_t = h_raw;
	float flex = h_raw * h_raw;

	vec2 active_dir = length(wind_direction) > 0.001 ? wind_direction : wind_dir;
	vec2 wd = length(active_dir) > 0.001 ? normalize(active_dir) : vec2(0.7071, 0.7071);
	float active_strength = max(wind_strength, wind_strength_local);

	float inst_phase = INSTANCE_CUSTOM.g * 6.2831853;
	float phase = dot(async_seed.xz + VERTEX.xz * 0.45, wd) * 0.24 + inst_phase;
	float gust = sin(TIME * 1.35 + phase) * 0.60
		+ sin(TIME * 2.55 + phase * 1.73 + 1.3) * 0.28
		+ sin(TIME * 4.10 + phase * 2.31 + 2.7) * 0.12;
	float flutter = sin(TIME * 5.2 + VERTEX.x * 5.2 + VERTEX.z * 4.7 + async_seed.x * 0.9 + inst_phase);

	float strength = 0.35 + active_strength * 0.85;
	vec3 world_disp = vec3(wd.x, 0.0, wd.y) * (gust * sway_amp * strength * flex);
	world_disp.xz += vec2(-wd.y, wd.x) * (flutter * flutter_amp * strength * h_raw);
	world_disp.y -= abs(gust) * sway_amp * 0.18 * strength * flex;

	// Radial interactive displacement away from global player_position
	vec3 vert_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (player_bend_strength > 0.001 && player_bend_radius > 0.05) {
		vec3 delta_p = vert_world - (player_position + vec3(0.0, 0.45, 0.0));
		float dist_xz = length(delta_p.xz);
		float dist_y = abs(delta_p.y);
		if (dist_xz < player_bend_radius && dist_y < 2.2) {
			float falloff = 1.0 - smoothstep(0.0, player_bend_radius, dist_xz);
			float y_fade = 1.0 - smoothstep(1.2, 2.2, dist_y);
			vec2 push_dir = dist_xz > 0.001 ? (delta_p.xz / dist_xz) : wd;
			float push = falloff * falloff * y_fade * player_bend_strength * flex;
			world_disp.xz += push_dir * push;
			world_disp.y -= push * 0.42;
		}
	}

	mat3 inv_model = transpose(mat3(MODEL_MATRIX));
	vec3 local_disp = inv_model * world_disp;
	VERTEX += local_disp;

	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base = albedo_tint;
	float tex_alpha = 1.0;
	if (has_albedo_tex) {
		vec4 tex_s = texture(albedo_tex, UV);
		base *= tex_s.rgb;
		tex_alpha = tex_s.a;
	}
	if (use_vertex_color) {
		base *= COLOR.rgb;
	}

	// Per-instance tint variation from INSTANCE_CUSTOM (enabled when alpha flag > 0.01)
	if (v_inst_custom.a > 0.01) {
		float rand_t = clamp(v_inst_custom.r, 0.0, 1.0);
		vec3 cool_var = vec3(0.86, 0.96, 0.88);
		vec3 warm_var = vec3(1.12, 1.04, 0.84);
		base *= mix(cool_var, warm_var, rand_t);
	}

	// Vertical ambient occlusion at base + subtle crown lift + world-space dappled tone
	float ao = mix(0.72, 1.08, v_height_t);
	float dapple = 0.94 + 0.08 * sin(v_world_pos.x * 1.3 + v_world_pos.z * 1.1) * cos(v_world_pos.y * 0.8);
	ALBEDO = clamp(base * ao * dapple, vec3(0.0), vec3(1.0));
	ROUGHNESS = roughness_val;

	// Stays strictly in the opaque shadow-casting pass via ALPHA_SCISSOR_THRESHOLD
	ALPHA = alpha_scissor_enabled ? tex_alpha : 1.0;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor_threshold;

	if (backlight_strength > 0.001) {
		vec3 sun_tint = length(sun_color) > 0.05 ? sun_color : vec3(1.0, 0.92, 0.78);
		BACKLIGHT = ALBEDO * sun_tint * backlight_strength * (0.45 + 0.55 * v_height_t);
	}
	if (emission_energy > 0.001) {
		EMISSION = emission_color * emission_energy;
	}
}
