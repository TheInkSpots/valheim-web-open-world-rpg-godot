shader_type sky;
// WebGL 2.0 / GL Compatibility procedural Nordic day & night sky shader:
// - Daytime: Rayleigh zenith-to-horizon scattering, golden Mie sun halo, sun disc, soft drifting clouds
// - Dusk/Dawn: Warm Valheim amber-violet twilight horizon band
// - Nighttime: Textured luminous full Moon with halo (aligned to moonlight DirectionalLight3D),
//   multi-layer twinkling starfield, domain-warped Milky Way galactic band, and subtle Nordic aurora.
// Also outputs clean moonlit/starlit radiance during AT_CUBEMAP_PASS so the night sky actively lights the world.

uniform float day_factor : hint_range(0.0, 1.0) = 1.0;
uniform float twilight_factor : hint_range(0.0, 1.0) = 0.0;
uniform vec3 sun_dir = vec3(0.45, 0.68, 0.57);
uniform vec3 moon_dir = vec3(-0.35, 0.64, -0.68);

group_uniforms DayScattering;
uniform float rayleigh_strength : hint_range(0.2, 4.0) = 1.6;
uniform float mie_strength : hint_range(0.0, 2.0) = 0.55;
uniform vec3 day_zenith_color : source_color = vec3(0.16, 0.36, 0.68);
uniform vec3 day_horizon_color : source_color = vec3(0.58, 0.72, 0.86);
uniform vec3 twilight_horizon_color : source_color = vec3(0.95, 0.50, 0.26);
uniform vec3 day_ground_color : source_color = vec3(0.15, 0.19, 0.16);
uniform vec3 sun_disc_color : source_color = vec3(1.0, 0.94, 0.80);

group_uniforms NightCelestial;
uniform vec3 night_zenith_color : source_color = vec3(0.035, 0.065, 0.15);
uniform vec3 night_horizon_color : source_color = vec3(0.11, 0.18, 0.32);
uniform vec3 night_ground_color : source_color = vec3(0.05, 0.08, 0.14);
uniform vec3 moon_color : source_color = vec3(0.86, 0.92, 1.0);
uniform float moon_angular_size : hint_range(0.015, 0.12) = 0.048;
uniform float moon_halo_strength : hint_range(0.0, 2.5) = 0.85;
uniform float star_intensity : hint_range(0.0, 3.0) = 1.65;
uniform float milky_way_intensity : hint_range(0.0, 2.5) = 1.15;
uniform float aurora_strength : hint_range(0.0, 1.0) = 0.22;
uniform float sky_energy : hint_range(0.2, 2.0) = 0.78;

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

vec3 hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float noise3d(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	float nxy0 = mix(nx00, nx10, f.y);
	float nxy1 = mix(nx01, nx11, f.y);
	return mix(nxy0, nxy1, f.z);
}

float fbm3(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise3d(p);
		p = p * 2.04 + vec3(17.1, 31.7, 11.3);
		a *= 0.5;
	}
	return v;
}

vec3 star_layer(vec3 dir, float grid_scale, float threshold, float t_sec) {
	vec3 p = dir * grid_scale;
	vec3 cell = floor(p);
	vec3 f = fract(p);
	vec3 rnd = hash33(cell);
	if (rnd.x < threshold) {
		return vec3(0.0);
	}
	vec3 center = 0.18 + 0.64 * rnd;
	float d = length(f - center);
	float brightness = smoothstep(0.24, 0.015, d);
	brightness = pow(brightness, 2.2);
	float twinkle = 0.72 + 0.28 * sin(t_sec * (1.8 + rnd.y * 3.8) + rnd.z * 42.0);
	// Subtle stellar temperature: blue-white, pure white, pale gold
	vec3 star_col = mix(vec3(0.76, 0.86, 1.0), vec3(1.0, 0.90, 0.74), rnd.z);
	return star_col * brightness * twinkle * (0.45 + 0.85 * fract(rnd.x * 13.7));
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = dir.y;
	float horizon_t = pow(1.0 - clamp(up, 0.0, 1.0), 2.4);
	float night_t = clamp(1.0 - day_factor, 0.0, 1.0);

	vec3 s_dir = length(sun_dir) > 0.001 ? normalize(sun_dir) : normalize(vec3(0.45, 0.68, 0.57));
	vec3 m_dir = length(moon_dir) > 0.001 ? normalize(moon_dir) : normalize(vec3(-0.35, 0.64, -0.68));

	// 1. Base Rayleigh Sky Dome Gradient (Day -> Twilight -> Moonlit Night)
	vec3 day_sky = mix(day_zenith_color, day_horizon_color, clamp(horizon_t * (0.75 + 0.25 * rayleigh_strength), 0.0, 1.0));
	vec3 twilight_band = twilight_horizon_color * pow(1.0 - abs(up), 5.0) * twilight_factor;
	day_sky += twilight_band * (0.55 + 0.45 * max(dot(dir, s_dir), 0.0));

	vec3 night_sky = mix(night_zenith_color, night_horizon_color, pow(1.0 - clamp(up, 0.0, 1.0), 1.8));
	vec3 col = mix(night_sky, day_sky, day_factor);

	// 2. Daytime Mie Sun Halo & Sun Disc
	if (day_factor > 0.01 && up > -0.15) {
		float sun_dot = clamp(dot(dir, s_dir), 0.0, 1.0);
		float mie_wide = pow(sun_dot, 8.0) * 0.24 * mie_strength;
		float mie_core = pow(sun_dot, 96.0) * 0.65 * mie_strength;
		float sun_disc = smoothstep(0.9986, 0.9994, sun_dot) * 2.4;
		vec3 sun_glow_col = mix(twilight_horizon_color, sun_disc_color, clamp(day_factor * 1.15 - twilight_factor * 0.4, 0.0, 1.0));
		col += sun_glow_col * (mie_wide + mie_core + sun_disc) * day_factor;
	}

	// 3. Soft Drifting Clouds (warm-lit by day, silver-rimmed by moon at night)
	if (up > 0.02) {
		vec2 cloud_uv = dir.xz / (up + 0.18);
		float c_val = fbm3(vec3(cloud_uv * 0.32 + vec2(TIME * 0.004, TIME * 0.002), 1.4));
		float cloud_mask = smoothstep(0.54, 0.80, c_val) * smoothstep(0.02, 0.24, up);
		vec3 cloud_day = mix(vec3(0.84, 0.88, 0.92), twilight_horizon_color * 1.1, twilight_factor * 0.65);
		vec3 cloud_night = vec3(0.16, 0.23, 0.36) + moon_color * pow(max(dot(dir, m_dir), 0.0), 6.0) * 0.28;
		vec3 cloud_col = mix(cloud_night, cloud_day, day_factor);
		col = mix(col, cloud_col, cloud_mask * mix(0.28, 0.42, day_factor));
	}

	// 4. Night Sky: Milky Way Band, Moon + Halo, Twinkling Stars, Subtle Aurora
	if (night_t > 0.02 && up > -0.05) {
		float horizon_fade = smoothstep(-0.02, 0.16, up);

		// Tilted galactic coordinate frame for the Milky Way arch
		vec3 gal_normal = normalize(vec3(0.58, 0.42, -0.70));
		float gal_lat = abs(dot(dir, gal_normal));
		float band = exp(-gal_lat * gal_lat * 26.0);
		float mw_cloud = fbm3(dir * 4.5 + vec3(2.1, -1.3, 4.7));
		float dust_lane = smoothstep(0.42, 0.70, fbm3(dir * 9.0 + vec3(-3.4, 5.2, 1.8)));
		float mw_core_boost = 0.65 + 0.65 * max(0.0, dot(dir, normalize(vec3(-0.62, 0.55, -0.56))));
		vec3 mw_col = mix(vec3(0.24, 0.34, 0.58), vec3(0.62, 0.54, 0.78), mw_cloud);
		mw_col = mix(mw_col, vec3(0.82, 0.76, 0.66), smoothstep(0.62, 0.88, mw_cloud) * 0.45);
		float mw_mask = band * smoothstep(0.28, 0.84, mw_cloud) * (1.0 - dust_lane * 0.55) * mw_core_boost;
		col += mw_col * mw_mask * milky_way_intensity * night_t * horizon_fade;

		// Luminous Moon Halo & Textured Lunar Disc
		float moon_dot = clamp(dot(dir, m_dir), -1.0, 1.0);
		float moon_angle = acos(moon_dot);
		float halo_broad = pow(max(moon_dot, 0.0), 6.0) * 0.30 * moon_halo_strength;
		float halo_inner = pow(max(moon_dot, 0.0), 48.0) * 0.68 * moon_halo_strength;
		col += moon_color * (halo_broad + halo_inner) * night_t * smoothstep(-0.05, 0.08, up);

		float moon_disc_mask = 1.0 - smoothstep(moon_angular_size * 0.90, moon_angular_size * 1.06, moon_angle);
		if (moon_disc_mask > 0.001) {
			// Local tangent frame on Moon disc for subtle crater/maria detail
			vec3 m_up = normalize(abs(m_dir.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0));
			vec3 m_right = normalize(cross(m_up, m_dir));
			vec3 m_ortho_up = cross(m_dir, m_right);
			vec2 m_uv = vec2(dot(dir, m_right), dot(dir, m_ortho_up)) / max(moon_angular_size, 0.001);
			float limb = clamp(1.0 - dot(m_uv, m_uv) * 0.25, 0.65, 1.0);
			float maria = fbm3(vec3(m_uv * 2.4 + vec2(1.3, -0.7), 0.8));
			float crater_shade = mix(0.76, 1.08, smoothstep(0.32, 0.72, maria));
			vec3 disc_col = moon_color * crater_shade * limb * 2.35;
			col = mix(col, disc_col, moon_disc_mask * night_t);
		}

		// Multi-layer twinkling starfield (skip high-freq stars in radiance cubemap to avoid flicker)
		if (!AT_CUBEMAP_PASS) {
			float star_vis = night_t * horizon_fade * (1.0 - moon_disc_mask);
			// Dim stars slightly right inside the bright moon glare (monotonic smoothstep edges)
			float moon_glare_dim = 0.25 + 0.75 * smoothstep(moon_angular_size * 1.0, moon_angular_size * 3.5, moon_angle);
			vec3 stars = star_layer(dir, 58.0, 0.915, TIME) * 1.25
				+ star_layer(dir + vec3(0.37, 0.19, 0.61), 112.0, 0.945, TIME) * 0.78;
			// Extra fine stardust concentrated along the Milky Way
			stars += star_layer(dir + vec3(0.71, -0.29, 0.13), 165.0, 0.935, TIME) * (0.35 + band * 1.35);
			col += stars * star_intensity * star_vis * moon_glare_dim;
		} else {
			// Smooth sky radiance boost at night so AMBIENT_SOURCE_SKY carries crisp starlight + moonlight
			col += vec3(0.10, 0.15, 0.26) * night_t * horizon_fade;
		}

		// Subtle Nordic Aurora Borealis ribbon toward the northern sky (-Z)
		if (aurora_strength > 0.001 && up > 0.06) {
			float north_mask = smoothstep(0.10, 0.68, -dir.z) * smoothstep(0.06, 0.24, up) * (1.0 - smoothstep(0.45, 0.78, up));
			float ribbon_wave = sin(dir.x * 7.5 + TIME * 0.25 + fbm3(dir * 3.2 + vec3(0.0, TIME * 0.06, 0.0)) * 4.0);
			float aurora_band = pow(max(0.0, ribbon_wave), 3.0) * north_mask;
			vec3 aurora_col = mix(vec3(0.18, 0.85, 0.56), vec3(0.36, 0.48, 0.96), clamp(up * 1.6, 0.0, 1.0));
			col += aurora_col * aurora_band * aurora_strength * night_t * 0.55;
		}
	}

	// 5. Ground hemisphere blend below horizon
	if (up < 0.0) {
		vec3 g_col = mix(night_ground_color, day_ground_color, day_factor);
		float g_t = smoothstep(0.0, -0.22, up);
		col = mix(col, g_col, g_t);
	}

	COLOR = col * sky_energy;
}
