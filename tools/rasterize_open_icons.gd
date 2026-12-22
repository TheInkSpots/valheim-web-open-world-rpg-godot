extends SceneTree
## Rasterizes CC-BY 3.0 game-icons SVGs into 64x64 RGBA8 stylized embossed PNGs
## with TRUE alpha transparency and dark outlines into assets/icons/items/<id>.png.

const MANIFEST_PATH: String = "res://assets/raw_imports/game_icons/manifest.json"
const SVG_DIR: String = "res://assets/raw_imports/game_icons/"
const OUT_DIR: String = "res://assets/icons/items/"
const SIZE: int = 64


func _initialize() -> void:
	var txt: String = FileAccess.get_file_as_string(MANIFEST_PATH)
	if txt.is_empty():
		push_error("Missing manifest: %s" % MANIFEST_PATH)
		quit(1)
		return
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		push_error("Invalid manifest JSON")
		quit(1)
		return
	var root_d: Dictionary = parsed as Dictionary
	var items_d: Dictionary = root_d.get("items", {}) as Dictionary

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	var mask_cache: Dictionary = {} # svg_name -> Image (64x64 white mask w/ real alpha)
	var ok_count: int = 0
	var fail_count: int = 0

	for id_var: Variant in items_d.keys():
		var item_id: String = String(id_var)
		var entry: Dictionary = items_d[id_var] as Dictionary
		var svg_name: String = String(entry.get("svg", ""))
		var col_arr: Array = entry.get("color", [0.85, 0.80, 0.72]) as Array
		var base_col: Color = Color(float(col_arr[0]), float(col_arr[1]), float(col_arr[2]), 1.0)

		var mask: Image = mask_cache.get(svg_name, null) as Image
		if mask == null:
			mask = _rasterize_svg_mask(SVG_DIR + svg_name)
			if mask == null:
				push_error("Failed to rasterize SVG %s for %s" % [svg_name, item_id])
				fail_count += 1
				continue
			mask_cache[svg_name] = mask

		var styled: Image = _style_icon(mask, base_col)
		var out_path: String = ProjectSettings.globalize_path(OUT_DIR + item_id + ".png")
		var err: Error = styled.save_png(out_path)
		if err != OK:
			push_error("Failed to save PNG %s (err=%d)" % [out_path, err])
			fail_count += 1
			continue
		ok_count += 1

	print("[RASTER] Saved %d/%d 64x64 item PNGs (failed=%d, unique_svgs=%d)" % [ok_count, items_d.size(), fail_count, mask_cache.size()])
	quit(0 if fail_count == 0 else 1)


func _rasterize_svg_mask(res_path: String) -> Image:
	var svg: String = FileAccess.get_file_as_string(res_path)
	if svg.is_empty():
		return null
	# Strip game-icons solid black background path so background renders truly transparent
	var bg_re: RegEx = RegEx.new()
	bg_re.compile("<path[^>]*d=\"M0 0h512v512H0z\"[^>]*/?>")
	svg = bg_re.sub(svg, "", true)
	# Also strip rect full-canvas backgrounds if present
	var rect_re: RegEx = RegEx.new()
	rect_re.compile("<rect[^>]*width=\"512\"[^>]*height=\"512\"[^>]*/?>")
	svg = rect_re.sub(svg, "", true)
	# Force remaining path fills to pure white for clean colorization
	var fill_re: RegEx = RegEx.new()
	fill_re.compile("fill=\"#[0-9a-fA-F]{3,8}\"")
	svg = fill_re.sub(svg, "fill=\"#ffffff\"", true)

	# 512x512 * 0.115 = ~59px inside 64x64 gives crisp 2px breathing room for outline
	var img: Image = Image.new()
	var err: Error = img.load_svg_from_string(svg, 0.11)
	if err != OK or img.is_empty():
		return null
	img.convert(Image.FORMAT_RGBA8)

	var canvas: Image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0.0, 0.0, 0.0, 0.0))
	var ox: int = (SIZE - img.get_width()) / 2
	var oy: int = (SIZE - img.get_height()) / 2
	canvas.blit_rect(img, Rect2i(0, 0, img.get_width(), img.get_height()), Vector2i(ox, oy))
	return canvas


func _style_icon(mask: Image, base_col: Color) -> Image:
	var out: Image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.0, 0.0, 0.0, 0.0))

	# Keep brightness legible on dark Nordic inventory slots
	var bright: Color = base_col
	if bright.get_luminance() < 0.22:
		bright = bright.lightened(0.28)
	var hi: Color = bright.lightened(0.38)
	var mid: Color = bright
	var lo: Color = bright.darkened(0.38)
	var outline_rgb: Color = Color(0.05, 0.04, 0.03, 1.0)

	# Pass 1: 1-2px dark outline around non-transparent pixels
	for y: int in range(SIZE):
		for x: int in range(SIZE):
			var ma: float = mask.get_pixel(x, y).a
			if ma > 0.15:
				continue
			var max_nb: float = 0.0
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					var nx: int = x + dx
					var ny: int = y + dy
					if nx >= 0 and nx < SIZE and ny >= 0 and ny < SIZE:
						max_nb = maxf(max_nb, mask.get_pixel(nx, ny).a)
			if max_nb > 0.12:
				out.set_pixel(x, y, Color(outline_rgb.r, outline_rgb.g, outline_rgb.b, clampf(max_nb * 1.15, 0.0, 0.96)))

	# Pass 2: Embossed top-left lit fill blended over outline
	for y: int in range(SIZE):
		var vy: float = float(y) / float(SIZE - 1)
		for x: int in range(SIZE):
			var mp: Color = mask.get_pixel(x, y)
			if mp.a <= 0.02:
				continue
			var vx: float = float(x) / float(SIZE - 1)
			# Vertical + slight diagonal gradient
			var grad: float = clampf(vy * 0.78 + vx * 0.22, 0.0, 1.0)
			var col: Color = hi.lerp(mid, grad * 1.35) if grad < 0.5 else mid.lerp(lo, (grad - 0.5) * 1.6)
			# Bevel highlight along top-left edge, shade along bottom-right edge
			var a_ul: float = mask.get_pixel(maxi(0, x - 1), maxi(0, y - 1)).a
			var a_dr: float = mask.get_pixel(mini(SIZE - 1, x + 1), mini(SIZE - 1, y + 1)).a
			if a_ul < mp.a - 0.25:
				col = col.lightened(0.28)
			elif a_dr < mp.a - 0.25:
				col = col.darkened(0.28)
			var dst: Color = out.get_pixel(x, y)
			var out_a: float = mp.a + dst.a * (1.0 - mp.a)
			var rgb: Color = col * mp.a + dst * (dst.a * (1.0 - mp.a))
			if out_a > 0.001:
				out.set_pixel(x, y, Color(rgb.r / out_a, rgb.g / out_a, rgb.b / out_a, out_a))
	return out
