class_name PixelMaterialLibrary
extends RefCounted
## Generates and caches Valheim's signature 128x128 low-res stylized pixel-art textures
## using TEXTURE_FILTER_NEAREST for crisp PS1-meets-modern-lighting visuals under WebGL 2.0.

static var _material_cache: Dictionary = {} # StringName -> Material
static var _texture_cache: Dictionary = {} # StringName -> ImageTexture
static var _wind_materials: Array[ShaderMaterial] = []
static var _foliage_shader: Shader = null
static var _terrain_shader: Shader = null
static var _snow_overlay_shader: Shader = null
static var _char_pbr_shader: Shader = null
static var _atmospheric_post_shader: Shader = null
static var _terrain_tex_cache: Dictionary = {} # String -> Texture2D or null
static var _macro_noise_tex: ImageTexture = null


static func get_atmospheric_post_shader() -> Shader:
	if _atmospheric_post_shader == null:
		_atmospheric_post_shader = load("res://assets/shaders/atmospheric_post.gdshader") as Shader
	return _atmospheric_post_shader


static func get_macro_noise_texture() -> ImageTexture:
	if _macro_noise_tex != null:
		return _macro_noise_tex
	const N_SIZE: int = 128
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = 9041
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4
	noise.frequency = 0.04
	var img: Image = noise.get_seamless_image(N_SIZE, N_SIZE, false, false, 0.2)
	if img == null:
		img = Image.create(N_SIZE, N_SIZE, false, Image.FORMAT_L8)
		img.fill(Color(0.5, 0.5, 0.5, 1.0))
	_macro_noise_tex = ImageTexture.create_from_image(img)
	return _macro_noise_tex


static func load_terrain_tex(filename: String) -> Texture2D:
	if _terrain_tex_cache.has(filename):
		return _terrain_tex_cache[filename] as Texture2D
	var path: String = "res://assets/textures/terrain/%s" % filename
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_terrain_tex_cache[filename] = tex
	return tex


static func _get_snow_overlay_shader() -> Shader:
	if _snow_overlay_shader == null:
		_snow_overlay_shader = load("res://assets/shaders/snow_prop_overlay.gdshader") as Shader
	return _snow_overlay_shader


static func get_character_pbr_shader() -> Shader:
	if _char_pbr_shader == null:
		_char_pbr_shader = load("res://assets/shaders/character_pbr_rim.gdshader") as Shader
	return _char_pbr_shader


static func _get_foliage_shader() -> Shader:
	if _foliage_shader == null:
		_foliage_shader = load("res://assets/shaders/foliage_wind.gdshader") as Shader
	return _foliage_shader


static func _get_terrain_shader() -> Shader:
	if _terrain_shader == null:
		_terrain_shader = load("res://assets/shaders/terrain_stylized.gdshader") as Shader
	return _terrain_shader


static func get_terrain_material() -> Material:
	if _material_cache.has(&"terrain"):
		return _material_cache[&"terrain"] as Material
	var sh: Shader = _get_terrain_shader()
	if sh != null:
		var sm: ShaderMaterial = ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter(&"sea_level", WorldSeedGenerator.SEA_LEVEL)
		sm.set_shader_parameter(&"rain_wetness", 0.0)
		sm.set_shader_parameter(&"uv_scale", 0.14)
		sm.set_shader_parameter(&"slope_threshold", 0.66)
		sm.set_shader_parameter(&"slope_sharpness", 6.5)
		sm.set_shader_parameter(&"macro_noise", get_macro_noise_texture())
		for pair: Array in [
			[&"grass_albedo", "grass_albedo.png"],
			[&"grass_normal", "grass_normal.png"],
			[&"forest_albedo", "forest_albedo.png"],
			[&"forest_normal", "forest_normal.png"],
			[&"path_albedo", "path_albedo.png"],
			[&"path_normal", "path_normal.png"],
			[&"snow_albedo", "snow_albedo.png"],
			[&"snow_normal", "snow_normal.png"],
			[&"rock_albedo", "rock_albedo.png"],
			[&"rock_normal", "rock_normal.png"],
		]:
			var tex: Texture2D = load_terrain_tex(String(pair[1]))
			if tex != null:
				sm.set_shader_parameter(pair[0] as StringName, tex)
		_material_cache[&"terrain"] = sm
		return sm
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _get_or_make_pixel_texture(&"terrain_detail", Color(0.95, 0.95, 0.95), Color(0.80, 0.80, 0.80), 42)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = Vector3(16.0, 16.0, 16.0)
	mat.roughness = 0.92
	_material_cache[&"terrain"] = mat
	return mat


static func get_grass_shader_material() -> ShaderMaterial:
	if _material_cache.has(&"grass_wind"):
		return _material_cache[&"grass_wind"] as ShaderMaterial
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = _get_foliage_shader()
	sm.set_shader_parameter(&"has_albedo_tex", false)
	sm.set_shader_parameter(&"use_vertex_color", true)
	sm.set_shader_parameter(&"albedo_tint", Color.WHITE)
	sm.set_shader_parameter(&"roughness_val", 0.88)
	sm.set_shader_parameter(&"sway_start_y", 0.04)
	sm.set_shader_parameter(&"sway_height", 0.62)
	sm.set_shader_parameter(&"sway_amp", 0.14)
	sm.set_shader_parameter(&"flutter_amp", 0.05)
	sm.set_shader_parameter(&"backlight_strength", 0.38)
	sm.set_shader_parameter(&"player_bend_radius", 1.75)
	sm.set_shader_parameter(&"player_bend_strength", 0.65)
	sm.set_shader_parameter(&"use_uv_wind_mask", true)
	sm.set_shader_parameter(&"alpha_scissor_enabled", false)
	_material_cache[&"grass_wind"] = sm
	_wind_materials.append(sm)
	return sm


static func apply_foliage_shader(root_node: Node, is_tree: bool, tint: Color = Color.WHITE) -> void:
	var sh: Shader = _get_foliage_shader()
	if sh == null:
		VisualRigAdapter.apply_nearest_filter(root_node, tint)
		return
	var meshes: Array[Node] = root_node.find_children("*", "MeshInstance3D", true, false)
	if root_node is MeshInstance3D:
		meshes.append(root_node)
	for m_node: Node in meshes:
		var mi: MeshInstance3D = m_node as MeshInstance3D
		if mi.mesh == null:
			continue
		for s: int in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.get_active_material(s)
			if not (mat is BaseMaterial3D):
				continue
			var src: BaseMaterial3D = mat as BaseMaterial3D
			var mat_name: String = src.resource_name.to_lower()
			var is_bark: bool = is_tree and (s == 0 or mat_name.contains("bark") or mat_name.ends_with("_0"))
			var cache_key: StringName = StringName("fw_%d_%d_%s_%s" % [src.get_instance_id(), tint.to_rgba32(), str(is_tree), str(is_bark)])
			var sm: ShaderMaterial = _material_cache.get(cache_key, null) as ShaderMaterial
			if sm == null:
				sm = ShaderMaterial.new()
				sm.shader = sh
				var has_tex: bool = src.albedo_texture != null
				sm.set_shader_parameter(&"has_albedo_tex", has_tex)
				if has_tex:
					sm.set_shader_parameter(&"albedo_tex", src.albedo_texture)
				sm.set_shader_parameter(&"use_vertex_color", false)
				var final_col: Color = src.albedo_color * tint
				sm.set_shader_parameter(&"albedo_tint", Vector3(final_col.r, final_col.g, final_col.b))
				sm.set_shader_parameter(&"roughness_val", src.roughness)
				if src.emission_enabled:
					var ec: Color = src.emission
					sm.set_shader_parameter(&"emission_color", Vector3(ec.r, ec.g, ec.b))
					sm.set_shader_parameter(&"emission_energy", src.emission_energy_multiplier)
				else:
					sm.set_shader_parameter(&"emission_energy", 0.0)
				if is_bark:
					sm.set_shader_parameter(&"sway_start_y", 0.5)
					sm.set_shader_parameter(&"sway_height", 6.0)
					sm.set_shader_parameter(&"sway_amp", 0.05)
					sm.set_shader_parameter(&"flutter_amp", 0.0)
					sm.set_shader_parameter(&"backlight_strength", 0.0)
					sm.set_shader_parameter(&"player_bend_strength", 0.0)
				elif is_tree:
					sm.set_shader_parameter(&"sway_start_y", 1.6)
					sm.set_shader_parameter(&"sway_height", 6.5)
					sm.set_shader_parameter(&"sway_amp", 0.15)
					sm.set_shader_parameter(&"flutter_amp", 0.05)
					sm.set_shader_parameter(&"backlight_strength", 0.35)
					sm.set_shader_parameter(&"player_bend_strength", 0.0)
				else:
					sm.set_shader_parameter(&"sway_start_y", 0.05)
					sm.set_shader_parameter(&"sway_height", 1.1)
					sm.set_shader_parameter(&"sway_amp", 0.10)
					sm.set_shader_parameter(&"flutter_amp", 0.04)
					sm.set_shader_parameter(&"backlight_strength", 0.30)
					sm.set_shader_parameter(&"player_bend_radius", 1.6)
					sm.set_shader_parameter(&"player_bend_strength", 0.42)
				sm.set_shader_parameter(&"use_uv_wind_mask", false)
				sm.set_shader_parameter(&"alpha_scissor_enabled", false)
				_material_cache[cache_key] = sm
				_wind_materials.append(sm)
			mi.set_surface_override_material(s, sm)


static func apply_snow_overlay(root_node: Node, snow_line_y: float = 26.0, snow_strength: float = 1.0) -> void:
	var sh: Shader = _get_snow_overlay_shader()
	if sh == null or root_node == null:
		return
	var meshes: Array[Node] = root_node.find_children("*", "MeshInstance3D", true, false)
	if root_node is MeshInstance3D:
		meshes.append(root_node)
	for m_node: Node in meshes:
		var mi: MeshInstance3D = m_node as MeshInstance3D
		if mi.mesh == null:
			continue
		for s: int in range(mi.mesh.get_surface_count()):
			var src: BaseMaterial3D = mi.get_active_material(s) as BaseMaterial3D
			if src == null:
				continue
			var key: StringName = StringName("snow_ov_%d_%d_%d" % [src.get_instance_id(), int(snow_line_y * 10.0), int(snow_strength * 100.0)])
			var sm: ShaderMaterial = _material_cache.get(key, null) as ShaderMaterial
			if sm == null:
				sm = ShaderMaterial.new()
				sm.shader = sh
				var has_tex: bool = src.albedo_texture != null
				sm.set_shader_parameter(&"has_albedo_tex", has_tex)
				if has_tex:
					sm.set_shader_parameter(&"albedo_tex", src.albedo_texture)
				sm.set_shader_parameter(&"albedo_tint", Vector3(src.albedo_color.r, src.albedo_color.g, src.albedo_color.b))
				sm.set_shader_parameter(&"roughness_val", src.roughness)
				sm.set_shader_parameter(&"snow_line_y", snow_line_y)
				sm.set_shader_parameter(&"snow_strength", snow_strength)
				_material_cache[key] = sm
			mi.set_surface_override_material(s, sm)


static func _set_global_param_safe(param_name: StringName, value: Variant) -> void:
	RenderingServer.global_shader_parameter_set(param_name, value)


static func sync_player_position(world_pos: Vector3) -> void:
	_set_global_param_safe(&"player_position", world_pos)


static func sync_sun_globals(sun_dir: Vector3, sun_col: Color) -> void:
	var dir_n: Vector3 = sun_dir.normalized() if sun_dir.length_squared() > 0.0001 else Vector3(0.45, 0.68, 0.57)
	_set_global_param_safe(&"sun_direction", dir_n)
	_set_global_param_safe(&"sun_color", sun_col)


static func sync_environment_shaders(wind_dir: Vector2, wind_strength: float, rain_wetness: float) -> void:
	var wd: Vector2 = wind_dir.normalized() if wind_dir.length_squared() > 0.0001 else Vector2(0.7071, 0.7071)
	var ws: float = clampf(wind_strength, 0.0, 2.0)
	_set_global_param_safe(&"wind_direction", wd)
	_set_global_param_safe(&"wind_strength", ws)
	var tm: Material = _material_cache.get(&"terrain", null) as Material
	if tm is ShaderMaterial:
		(tm as ShaderMaterial).set_shader_parameter(&"rain_wetness", clampf(rain_wetness, 0.0, 1.0))
	for sm: ShaderMaterial in _wind_materials:
		if sm != null and is_instance_valid(sm):
			sm.set_shader_parameter(&"wind_dir", wd)
			sm.set_shader_parameter(&"wind_strength", ws)
			sm.set_shader_parameter(&"wind_strength_local", ws)


static func get_material(key: StringName, base_color: Color, roughness: float = 0.85, emission: Color = Color.BLACK, alpha_scissor: bool = false) -> StandardMaterial3D:
	var cache_key: StringName = StringName("%s_%s_%s" % [String(key), base_color.to_html(false), "as" if alpha_scissor else "op"])
	if _material_cache.has(cache_key):
		return _material_cache[cache_key]

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	var dark_color: Color = base_color.darkened(0.22)
	mat.albedo_texture = _get_or_make_pixel_texture(cache_key, base_color, dark_color, hash(String(cache_key)))
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = roughness
	if emission != Color.BLACK:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = 1.6
	if alpha_scissor:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.5
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material_cache[cache_key] = mat
	return mat


static func get_hologram_material(valid: bool, support_color: Color) -> StandardMaterial3D:
	var cache_key: StringName = StringName("holo_%s_%s" % [str(valid), support_color.to_html(false)])
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.render_priority = 5
	var col: Color = support_color if valid else Color(0.95, 0.15, 0.15)
	col.a = 0.52
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.8
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material_cache[cache_key] = mat
	return mat


static func _get_or_make_pixel_texture(key: StringName, col_a: Color, col_b: Color, seed_val: int) -> ImageTexture:
	if _texture_cache.has(key):
		return _texture_cache[key]
	const TEX_SIZE: int = 64 # Ultra-low VRAM crisp nearest-neighbor pixel art (64x64 tiled)
	var img: Image = Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGB8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val

	var is_wood: bool = String(key).contains("wood") or String(key).contains("bark")
	var is_stone: bool = String(key).contains("stone") or String(key).contains("rock") or String(key).contains("marble")

	for y: int in range(TEX_SIZE):
		for x: int in range(TEX_SIZE):
			var n: float = rng.randf()
			var t: float = n
			if is_wood:
				# Horizontal wood grain streaks
				var grain: float = sin(float(y) * 0.65 + sin(float(x) * 0.15) * 2.0) * 0.5 + 0.5
				t = grain * 0.72 + n * 0.28
				if y % 16 == 0:
					t *= 0.45
			elif is_stone:
				var brick_row: int = y / 16
				var offset_x: int = (x + (brick_row % 2) * 16) % 32
				if y % 16 == 0 or offset_x == 0:
					t = 0.08
				else:
					t = 0.45 + n * 0.55
			var px: Color = col_b.lerp(col_a, clampf(t, 0.0, 1.0))
			img.set_pixel(x, y, px)

	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_texture_cache[key] = tex
	return tex
