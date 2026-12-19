class_name PixelMaterialLibrary
extends RefCounted
## Generates and caches Valheim's signature 128x128 low-res stylized pixel-art textures
## using TEXTURE_FILTER_NEAREST for crisp PS1-meets-modern-lighting visuals under WebGL 2.0.

static var _material_cache: Dictionary = {} # StringName -> StandardMaterial3D
static var _texture_cache: Dictionary = {} # StringName -> ImageTexture


static func get_terrain_material() -> StandardMaterial3D:
	if _material_cache.has(&"terrain"):
		return _material_cache[&"terrain"]
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _get_or_make_pixel_texture(&"terrain_detail", Color(0.95, 0.95, 0.95), Color(0.80, 0.80, 0.80), 42)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = Vector3(16.0, 16.0, 16.0)
	mat.roughness = 0.92
	_material_cache[&"terrain"] = mat
	return mat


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
