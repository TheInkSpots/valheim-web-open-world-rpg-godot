shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
// World-space stylized terrain shader: seamless pixel grain, cliff strata, wet shoreline sheen,
// alpine snow glint, and dynamic rain wetness (WebGL 2.0 / GL Compatibility safe).

uniform sampler2D detail_tex : source_color, filter_nearest, repeat_enable;
uniform float detail_scale : hint_range(0.02, 2.0) = 0.25;
uniform float sea_level = 0.0;
uniform float rain_wetness : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 col = COLOR.rgb;

	// Seamless world-space crisp pixel grain (zero chunk UV seams)
	vec2 xz_uv = v_world_pos.xz * detail_scale;
	float grain = texture(detail_tex, xz_uv).r;
	col *= mix(0.86, 1.10, grain);

	// Horizontal cliff strata on steep slopes
	float steep = clamp((1.0 - clamp(v_world_normal.y, 0.0, 1.0)) * 2.4, 0.0, 1.0);
	float strata = sin(v_world_pos.y * 2.2 + sin(v_world_pos.x * 0.25 + v_world_pos.z * 0.22) * 1.4) * 0.5 + 0.5;
	vec3 rock_col = vec3(0.30, 0.31, 0.34) * mix(0.82, 1.16, strata);
	col = mix(col, rock_col, smoothstep(0.28, 0.78, steep) * 0.65);

	// Wet shoreline darkening & specular sheen near sea level
	float shore_wet = 1.0 - smoothstep(sea_level - 0.2, sea_level + 1.5, v_world_pos.y);
	float wet = clamp(max(shore_wet, rain_wetness * 0.65), 0.0, 1.0);
	col *= mix(1.0, 0.76, wet * 0.75);

	// Subtle alpine snow sparkle on high peaks
	float snow_mask = smoothstep(22.0, 34.0, v_world_pos.y) * smoothstep(0.55, 0.85, v_world_normal.y);
	float glint = step(0.96, fract(sin(dot(floor(v_world_pos.xz * 4.0), vec2(12.9898, 78.233))) * 43758.5453));
	col += vec3(0.18, 0.22, 0.26) * snow_mask * glint * 0.45;

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ROUGHNESS = mix(0.92, 0.34, wet);
	METALLIC = 0.02 * wet;
}
