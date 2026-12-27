@tool
class_name OutdoorAtmosphereRig
extends Node3D
## @tool outdoor Sun/Moon, Nordic Sky Shader & Atmospheric Lighting rig for Godot 4 (GL Compatibility / WebGL 2.0 safe).
## Creates or updates a DirectionalLight3D ("SunLight") and WorldEnvironment with:
## - Custom Nordic Sky Shader (day Rayleigh/Mie scattering + golden hour + full Moon, Stars, Milky Way & Aurora at night)
## - ACES Filmic tone mapping, subtle Soft-Light Glow/Bloom, and Exponential Height Fog + Aerial Perspective
## - Balanced daytime terrain exposure and bright silver-blue Moon + Starlight + Milky Way illumination at night
## - Soft shadows with realistic bias and WebGL-safe 2-split CSM default (configurable up to 4 splits).
## Never enables Forward+-only features (SDFGI, VoxelGI, SSIL, SSR, VolumetricFog).

const NORDIC_SKY_SHADER: Shader = preload("res://assets/shaders/nordic_sky.gdshader")

@export_group("Sun & Shadows")
@export_range(-45.0, 89.0, 0.5) var sun_elevation_deg: float = 28.0:
	set(value):
		sun_elevation_deg = clampf(value, -45.0, 89.0)
		_apply_settings()

@export_range(-180.0, 180.0, 1.0) var sun_azimuth_deg: float = -35.0:
	set(value):
		sun_azimuth_deg = value
		_apply_settings()

@export_range(2, 4, 2) var shadow_splits: int = 2:
	set(value):
		shadow_splits = 4 if value >= 4 else 2
		_apply_settings()

@export_range(30.0, 250.0, 5.0) var shadow_max_distance: float = 115.0:
	set(value):
		shadow_max_distance = clampf(value, 30.0, 250.0)
		_apply_settings()

@export_group("Sky Scattering & Night Celestial")
@export_range(0.2, 4.0, 0.1) var rayleigh_coefficient: float = 1.6:
	set(value):
		rayleigh_coefficient = clampf(value, 0.2, 4.0)
		_apply_settings()

@export_range(0.0, 2.0, 0.05) var mie_coefficient: float = 0.55:
	set(value):
		mie_coefficient = clampf(value, 0.0, 2.0)
		_apply_settings()

@export_range(0.0, 3.0, 0.05) var star_intensity: float = 1.75:
	set(value):
		star_intensity = clampf(value, 0.0, 3.0)
		_apply_settings()

@export_range(0.0, 2.5, 0.05) var milky_way_intensity: float = 1.25:
	set(value):
		milky_way_intensity = clampf(value, 0.0, 2.5)
		_apply_settings()

@export_range(0.015, 0.12, 0.002) var moon_angular_size: float = 0.052:
	set(value):
		moon_angular_size = clampf(value, 0.015, 0.12)
		_apply_settings()

@export_range(0.0, 1.0, 0.02) var aurora_strength: float = 0.24:
	set(value):
		aurora_strength = clampf(value, 0.0, 1.0)
		_apply_settings()

@export_group("Height Fog & Glow")
@export_range(0.0, 0.08, 0.0005) var fog_density: float = 0.0042:
	set(value):
		fog_density = clampf(value, 0.0, 0.08)
		_apply_settings()

@export_range(-30.0, 60.0, 0.5) var fog_height: float = -4.0:
	set(value):
		fog_height = value
		_apply_settings()

@export_range(0.0, 0.25, 0.002) var fog_height_density: float = 0.018:
	set(value):
		fog_height_density = clampf(value, 0.0, 0.25)
		_apply_settings()

@export_range(0.0, 1.5, 0.05) var glow_intensity: float = 0.22:
	set(value):
		glow_intensity = clampf(value, 0.0, 1.5)
		_apply_settings()

@export_group("Editor Actions")
@export var run_setup: bool = false:
	set(value):
		if value:
			ensure_rig()
		run_setup = false

var sun_light: DirectionalLight3D = null
var world_env: WorldEnvironment = null
var sky_material: ShaderMaterial = null
var _weather_fog_density: float = -1.0
var _weather_fog_height_density: float = -1.0


func _ready() -> void:
	ensure_rig()


func ensure_rig() -> void:
	sun_light = get_node_or_null("SunLight") as DirectionalLight3D
	if sun_light == null:
		sun_light = DirectionalLight3D.new()
		sun_light.name = "SunLight"
		add_child(sun_light)
		if Engine.is_editor_hint() and get_tree() != null and get_tree().edited_scene_root != null:
			sun_light.owner = get_tree().edited_scene_root

	world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env == null:
		world_env = WorldEnvironment.new()
		world_env.name = "WorldEnvironment"
		add_child(world_env)
		if Engine.is_editor_hint() and get_tree() != null and get_tree().edited_scene_root != null:
			world_env.owner = get_tree().edited_scene_root

	if world_env.environment == null:
		world_env.environment = Environment.new()
	var env: Environment = world_env.environment

	if env.sky == null:
		env.sky = Sky.new()
	if not (env.sky.sky_material is ShaderMaterial) or (env.sky.sky_material as ShaderMaterial).shader != NORDIC_SKY_SHADER:
		sky_material = ShaderMaterial.new()
		sky_material.shader = NORDIC_SKY_SHADER
		env.sky.sky_material = sky_material
	else:
		sky_material = env.sky.sky_material as ShaderMaterial

	_configure_static_defaults(env)
	_apply_settings()


func _configure_static_defaults(env: Environment) -> void:
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.36, 0.42, 0.50)
	env.ambient_light_sky_contribution = 0.45
	env.ambient_light_energy = 0.36
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	# ACES Filmic tone mapping with balanced exposure so sunlit terrain stays grounded
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.90
	env.tonemap_white = 6.0

	# Subtle Soft-Light Bloom/Glow (100% GL Compatibility supported)
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.glow_strength = 0.52
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.25
	env.glow_hdr_scale = 1.6

	# Exponential Height Fog + Aerial Perspective + Sun/Moon Scatter (GL Compatibility native)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.62, 0.71, 0.80)
	env.fog_light_energy = 0.92
	env.fog_sun_scatter = 0.30
	env.fog_aerial_perspective = 0.58

	# Subtle cinematic color grading
	env.adjustment_enabled = true
	env.adjustment_brightness = 0.99
	env.adjustment_contrast = 1.02
	env.adjustment_saturation = 1.05

	# Explicit safety: keep Forward+-only effects off for WebGL 2.0 / GL Compatibility
	env.sdfgi_enabled = false
	env.ssil_enabled = false
	env.ssr_enabled = false
	env.volumetric_fog_enabled = false


func _apply_settings() -> void:
	if sun_light == null or world_env == null or world_env.environment == null or sky_material == null:
		return

	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = (
		DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		if shadow_splits >= 4
		else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	)
	sun_light.directional_shadow_max_distance = shadow_max_distance
	sun_light.directional_shadow_blend_splits = true
	sun_light.shadow_bias = 0.03
	sun_light.shadow_normal_bias = 1.35
	sun_light.shadow_blur = 1.6

	var is_night_angle: bool = sun_elevation_deg < 0.0
	var pitch_deg: float = -clampf(absf(sun_elevation_deg), 32.0 if is_night_angle else 12.0, 82.0)
	sun_light.rotation_degrees = Vector3(pitch_deg, sun_azimuth_deg, 0.0)

	var day_t: float = clampf((sun_elevation_deg + 4.0) / 14.0, 0.0, 1.0)
	var elev_t: float = clampf((sun_elevation_deg - 4.0) / 38.0, 0.0, 1.0)
	var twilight_t: float = clampf(1.0 - absf(sun_elevation_deg - 4.0) / 14.0, 0.0, 1.0)
	_apply_lighting_state(day_t, elev_t, twilight_t, is_night_angle)


func apply_time_of_day(norm_time: float, elev_rad: float, is_night: bool) -> void:
	if sun_light == null or world_env == null or world_env.environment == null or sky_material == null:
		return
	# At night, the DirectionalLight3D becomes the Moon arcing high (32..56 deg) so moonlight
	# visibly illuminates the terrain and aligns directly with the Moon disc in nordic_sky.gdshader.
	var pitch_rad: float = -maxf(deg_to_rad(32.0), absf(elev_rad)) if is_night else -maxf(0.14, absf(elev_rad))
	sun_light.rotation.x = pitch_rad
	sun_light.rotation.y = norm_time * TAU

	var day_t: float = 0.0 if is_night else clampf((sin(elev_rad) + 0.08) / 0.36, 0.0, 1.0)
	var high_t: float = clampf(sin(maxf(0.0, elev_rad)), 0.0, 1.0)
	var twilight_t: float = 0.0
	if not is_night:
		twilight_t = clampf(1.0 - high_t * 2.4, 0.0, 1.0)
	else:
		# Soft twilight glow right after sunset (0.70..0.76) and before dawn (0.94..1.0)
		var post_dusk: float = clampf(1.0 - (norm_time - 0.70) / 0.07, 0.0, 1.0)
		var pre_dawn: float = clampf((norm_time - 0.93) / 0.07, 0.0, 1.0)
		twilight_t = maxf(post_dusk, pre_dawn) * 0.55

	_apply_lighting_state(day_t, high_t, twilight_t, is_night)


func _apply_lighting_state(day_t: float, high_t: float, twilight_t: float, is_night: bool) -> void:
	var golden_col: Color = Color(1.0, 0.74, 0.46)
	var noon_col: Color = Color(1.0, 0.95, 0.86)
	var moon_col: Color = Color(0.64, 0.78, 1.0)
	var day_col: Color = golden_col.lerp(noon_col, high_t)

	# Moonlit night uses crisp silver-blue directional moonlight (0.62) + star/Milky Way sky ambient (0.58)
	# so terrain, paths, trees & water remain clearly readable under ACES Filmic while torches pop warmly.
	sun_light.light_color = moon_col.lerp(day_col, day_t)
	sun_light.light_energy = lerpf(0.62, lerpf(0.70, 0.98, high_t), day_t)

	var env: Environment = world_env.environment
	env.ambient_light_color = Color(0.32, 0.44, 0.70).lerp(Color(0.36, 0.42, 0.48), day_t)
	env.ambient_light_sky_contribution = lerpf(0.50, 0.45, day_t)
	env.ambient_light_energy = lerpf(0.58, 0.36, day_t)
	env.fog_density = _weather_fog_density if _weather_fog_density >= 0.0 else fog_density
	env.fog_height = fog_height
	env.fog_height_density = _weather_fog_height_density if _weather_fog_height_density >= 0.0 else fog_height_density
	env.fog_light_color = Color(0.14, 0.22, 0.36).lerp(
		Color(0.78, 0.64, 0.50).lerp(Color(0.62, 0.71, 0.80), high_t),
		day_t
	)
	env.fog_sun_scatter = lerpf(0.22, 0.34, day_t)
	env.glow_intensity = lerpf(glow_intensity * 1.15, glow_intensity, day_t)

	# Sync celestial sky shader: align Moon disc with DirectionalLight3D at night
	var light_dir_to_sky: Vector3 = get_sun_direction_to_sky()
	var s_dir: Vector3 = light_dir_to_sky if not is_night else Vector3(-light_dir_to_sky.x, -0.35, -light_dir_to_sky.z).normalized()
	var m_dir: Vector3 = light_dir_to_sky if is_night else Vector3(-light_dir_to_sky.x, 0.48, -light_dir_to_sky.z).normalized()

	sky_material.set_shader_parameter(&"day_factor", day_t)
	sky_material.set_shader_parameter(&"twilight_factor", twilight_t)
	sky_material.set_shader_parameter(&"sun_dir", s_dir)
	sky_material.set_shader_parameter(&"moon_dir", m_dir)
	sky_material.set_shader_parameter(&"rayleigh_strength", rayleigh_coefficient)
	sky_material.set_shader_parameter(&"mie_strength", mie_coefficient)
	sky_material.set_shader_parameter(&"star_intensity", star_intensity)
	sky_material.set_shader_parameter(&"milky_way_intensity", milky_way_intensity)
	sky_material.set_shader_parameter(&"moon_angular_size", moon_angular_size)
	sky_material.set_shader_parameter(&"aurora_strength", aurora_strength)
	sky_material.set_shader_parameter(&"sky_energy", lerpf(0.92, 0.72, day_t))

	_sync_sun_globals()


func apply_weather(weather_state: WorldClock.WeatherState, biome_id: int = -1, has_wisplight: bool = false) -> void:
	if world_env == null or world_env.environment == null:
		return
	var base_density: float = 0.0042
	var base_height_density: float = 0.018
	match weather_state:
		WorldClock.WeatherState.FOG:
			base_density = 0.018
			base_height_density = 0.045
		WorldClock.WeatherState.THUNDERSTORM:
			base_density = 0.011
			base_height_density = 0.028
		WorldClock.WeatherState.RAIN, WorldClock.WeatherState.SNOWSTORM:
			base_density = 0.0085
			base_height_density = 0.024
	if biome_id == int(WorldSeedGenerator.Biome.MISTLANDS):
		base_density = 0.008 if has_wisplight else 0.045
		base_height_density = 0.025 if has_wisplight else 0.065
	_weather_fog_density = base_density
	_weather_fog_height_density = base_height_density
	world_env.environment.fog_density = base_density
	world_env.environment.fog_height_density = base_height_density


func get_sun_direction_to_sky() -> Vector3:
	if sun_light == null:
		return Vector3(0.45, 0.68, 0.57).normalized()
	# DirectionalLight3D shines along local -Z, so +Z points FROM surface TOWARD sun/moon
	return sun_light.global_transform.basis.z.normalized() if sun_light.is_inside_tree() else sun_light.transform.basis.z.normalized()


func _sync_sun_globals() -> void:
	if sun_light == null:
		return
	PixelMaterialLibrary.sync_sun_globals(get_sun_direction_to_sky(), sun_light.light_color)
