class_name ItemIconLibrary
extends RefCounted
## Generates and caches crisp 16x16 nearest-neighbor pixel-art item icons at runtime.
## Renders identically on Web (WebGL 2.0 / single-threaded WASM) and desktop with zero font/emoji dependencies.

static var _icon_cache: Dictionary = {} # StringName -> Texture2D
static var _build_icon_cache: Dictionary = {} # StringName -> Texture2D


static func get_build_icon(piece_id: StringName) -> Texture2D:
	if _build_icon_cache.has(piece_id):
		return _build_icon_cache[piece_id] as Texture2D
	var path: String = "res://assets/icons/build/%s.png" % String(piece_id)
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path) as Texture2D
		if tex != null:
			_build_icon_cache[piece_id] = tex
			return tex
	var piece: BuildPieceData = ItemDatabase.get_build_piece(piece_id)
	var col: Color = piece.color if piece != null else Color(0.68, 0.56, 0.36)
	var fallback: ImageTexture = _get_or_build(StringName("bp_" + String(piece_id)), &"hammer", col)
	_build_icon_cache[piece_id] = fallback
	return fallback


static func get_icon_by_id(item_id: StringName) -> Texture2D:
	var loaded: Texture2D = _load_open_icon(item_id)
	if loaded != null:
		return loaded
	var it: ItemData = ItemDatabase.get_item(item_id)
	if it != null:
		return get_icon(it)
	return _get_or_build(item_id, &"bag", Color(0.75, 0.70, 0.58))


static func get_icon(item: ItemData) -> Texture2D:
	if item == null:
		return _get_or_build(&"_empty", &"bag", Color(0.55, 0.55, 0.58))
	var loaded: Texture2D = _load_open_icon(item.id)
	if loaded != null:
		return loaded
	var shape: StringName = _resolve_shape(item)
	return _get_or_build(item.id, shape, item.icon_color)


static func _load_open_icon(item_id: StringName) -> Texture2D:
	if _icon_cache.has(item_id):
		var cached: Texture2D = _icon_cache[item_id] as Texture2D
		if cached != null:
			return cached
	var path: String = "res://assets/icons/items/%s.png" % String(item_id)
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path) as Texture2D
		if tex != null:
			_icon_cache[item_id] = tex
			return tex
	return null


static func _resolve_shape(item: ItemData) -> StringName:
	var sid: String = String(item.id)
	if sid.contains("axe") and not sid.contains("pickaxe"):
		return &"axe"
	if sid.contains("pickaxe"):
		return &"pickaxe"
	if sid.contains("sword") or sid.contains("atgeir"):
		return &"sword"
	if sid.contains("hammer"):
		return &"hammer"
	if sid.contains("club"):
		return &"club"
	if sid.contains("mace"):
		return &"mace"
	if sid.contains("spear"):
		return &"spear"
	if sid.contains("knife"):
		return &"knife"
	if sid.contains("crossbow") or sid == "arbalest":
		return &"crossbow"
	if sid.contains("bow"):
		return &"bow"
	if sid.contains("staff") or sid == "dead_raiser":
		return &"staff"
	if sid.contains("shield") or sid.contains("buckler"):
		return &"shield"
	if sid.contains("helm") or sid.contains("crown"):
		return &"helm"
	if sid.contains("tunic") or sid.contains("cuirass"):
		return &"armor"
	if sid.contains("cape"):
		return &"cape"
	if sid.contains("arrow") or sid.contains("bolt") or sid.contains("feather") or sid.contains("needle"):
		return &"arrow"
	if sid.contains("key") or sid == "sealbreaker":
		return &"key"
	if sid.contains("trophy") or sid == "fuling_totem":
		return &"trophy"
	if sid.contains("saddle"):
		return &"saddle"
	if sid.contains("mead"):
		return &"potion"
	if sid.contains("honey") or sid.contains("jam"):
		return &"honey"
	if sid.contains("berry"):
		return &"berry"
	if sid.contains("mushroom"):
		return &"mushroom"
	if sid.contains("pie") or sid.contains("aspic"):
		return &"pie"
	if sid.contains("meat") or sid.contains("sausages") or sid.contains("tail") or sid.contains("entrails"):
		return &"meat"
	if sid.contains("flax") or sid.contains("barley") or sid.contains("carrot") or sid.contains("turnip") or sid.contains("onion") or sid.contains("seed"):
		return &"crop"
	if sid.contains("bee"):
		return &"bee"
	if sid.contains("hide") or sid.contains("pelt") or sid.contains("leather"):
		return &"hide"
	if sid.contains("bone") or sid.contains("antler"):
		return &"bone"
	if sid.contains("wood") or sid.contains("bark"):
		return &"wood"
	if sid.contains("ore") or sid.contains("scrap"):
		return &"ore"
	if sid in ["copper", "tin", "bronze", "iron", "silver", "black_metal", "flametal", "frost_alloy"] or sid.contains("chain") or sid.contains("nail"):
		return &"ingot"
	if sid.contains("stone") or sid.contains("flint") or sid.contains("marble") or sid.contains("coal") or sid.contains("obsidian"):
		return &"stone"
	if sid.contains("eitr") or sid.contains("core") or sid.contains("tear") or sid.contains("heart") or sid.contains("wisp") or sid.contains("resin") or sid.contains("egg") or sid.contains("coin") or sid.contains("amber") or sid.contains("ruby") or sid.contains("pearl"):
		return &"orb"
	match item.category:
		ItemData.Category.FOOD:
			return &"meat"
		ItemData.Category.CONSUMABLE:
			return &"potion"
		ItemData.Category.TROPHY:
			return &"trophy"
		ItemData.Category.BOSS_KEY:
			return &"key"
		_:
			return &"bag"


static func _get_or_build(key: StringName, shape: StringName, base_col: Color) -> ImageTexture:
	if _icon_cache.has(key):
		return _icon_cache[key] as ImageTexture
	var rows: PackedStringArray = _get_mask(shape)
	var img: Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var outline_col: Color = Color(0.06, 0.05, 0.04, 1.0)
	var dark_col: Color = base_col.darkened(0.32)
	var hi_col: Color = base_col.lightened(0.34)
	var wood_col: Color = Color(0.56, 0.36, 0.18, 1.0)
	var metal_col: Color = Color(0.76, 0.80, 0.86, 1.0)
	var accent_col: Color = Color(0.95, 0.80, 0.34, 1.0)

	# Pass 1: filled silhouette
	for y: int in range(16):
		var row: String = rows[y] if y < rows.size() else ""
		for x: int in range(16):
			var ch: String = row[x] if x < row.length() else "."
			match ch:
				"F": img.set_pixel(x, y, base_col)
				"D": img.set_pixel(x, y, dark_col)
				"H": img.set_pixel(x, y, hi_col)
				"W": img.set_pixel(x, y, wood_col)
				"M": img.set_pixel(x, y, metal_col)
				"A": img.set_pixel(x, y, accent_col)
				_: img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))

	# Pass 2: 1px dark outline around non-transparent pixels for instant readability
	var outlined: Image = img.duplicate() as Image
	for y: int in range(16):
		for x: int in range(16):
			if img.get_pixel(x, y).a > 0.1:
				continue
			var adj: bool = false
			for dy: int in [-1, 0, 1]:
				for dx: int in [-1, 0, 1]:
					if dx == 0 and dy == 0:
						continue
					var nx: int = x + dx
					var ny: int = y + dy
					if nx >= 0 and nx < 16 and ny >= 0 and ny < 16 and img.get_pixel(nx, ny).a > 0.1:
						adj = true
						break
				if adj:
					break
			if adj:
				outlined.set_pixel(x, y, outline_col)

	var tex: ImageTexture = ImageTexture.create_from_image(outlined)
	_icon_cache[key] = tex
	return tex


static func _get_mask(shape: StringName) -> PackedStringArray:
	match shape:
		&"axe":
			return PackedStringArray([
				"................",
				"......FFFFH.....",
				".....FFFFFFH....",
				"....FFFFWFFH....",
				"....DDDFWFFF....",
				".....DDW..FF....",
				"......WW........",
				".....WW.........",
				"....WW..........",
				"...WW...........",
				"..WW............",
				".WW.............",
				".W..............",
				"................",
				"................",
				"................",
			])
		&"pickaxe":
			return PackedStringArray([
				"................",
				"...HHHHHFFFF....",
				"..FF...WW..FF...",
				".DF...WW....FD..",
				".....WW.........",
				"....WW..........",
				"...WW...........",
				"...WW...........",
				"..WW............",
				"..WW............",
				".WW.............",
				".WW.............",
				".W..............",
				"................",
				"................",
				"................",
			])
		&"sword":
			return PackedStringArray([
				"................",
				"............HH..",
				"...........HFH..",
				"..........HFH...",
				".........HFH....",
				"........HFH.....",
				".......DFH......",
				"......DFH.......",
				"..AA.DFH........",
				"...AAAA.........",
				"...WWAA.........",
				"..WW..A.........",
				".AW.............",
				"................",
				"................",
				"................",
			])
		&"hammer":
			return PackedStringArray([
				"................",
				"...FFFFFHH......",
				"...FFFFFFFF.....",
				"...DDDDWDDD.....",
				"......WW........",
				"......WW........",
				"......WW........",
				"......WW........",
				"......WW........",
				"......WW........",
				"......WW........",
				"......WW........",
				".....AWWA.......",
				"................",
				"................",
				"................",
			])
		&"club":
			return PackedStringArray([
				"................",
				".........FFFF...",
				"........FFHFF...",
				".......FFFFFF...",
				"......DDFFFFD...",
				"......WWDDDD....",
				".....WW.........",
				"....WW..........",
				"...WW...........",
				"..WW............",
				"..W.............",
				".W..............",
				"................",
				"................",
				"................",
				"................",
			])
		&"mace":
			return PackedStringArray([
				"................",
				".........F..F...",
				"........FFHHFF..",
				".......FFFFFFFF.",
				"........FFDDFF..",
				".......WW.F..F..",
				"......WW........",
				".....WW.........",
				"....WW..........",
				"...WW...........",
				"..WW............",
				"..W.............",
				"................",
				"................",
				"................",
				"................",
			])
		&"spear":
			return PackedStringArray([
				"................",
				".............H..",
				"............HF..",
				"...........FFF..",
				"..........DFD...",
				".........WW.....",
				"........WW......",
				".......WW.......",
				"......WW........",
				".....WW.........",
				"....WW..........",
				"...WW...........",
				"..WW............",
				".W..............",
				"................",
				"................",
			])
		&"knife":
			return PackedStringArray([
				"................",
				"................",
				"...........HH...",
				"..........HFH...",
				".........HFF....",
				"........DFF.....",
				".......DFF......",
				"......AD........",
				".....WWA........",
				"....WW..........",
				"...WW...........",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		&"bow":
			return PackedStringArray([
				"................",
				".....WW.........",
				"....WW.M........",
				"...WW...M.......",
				"...W.....M......",
				"..WW......M.....",
				"..W.......M.....",
				"..WW......M.....",
				"...W.....M......",
				"...WW...M.......",
				"....WW.M........",
				".....WW.........",
				"................",
				"................",
				"................",
				"................",
			])
		&"crossbow":
			return PackedStringArray([
				"................",
				".......WW.......",
				"..FFFFFWWFFFFF..",
				".DD...MWWM...DD.",
				".....M.WW.M.....",
				"....M..WW..M....",
				"...M...WW...M...",
				".......WW.......",
				".......WW.......",
				"......WWWW......",
				"......W..W......",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		&"staff":
			return PackedStringArray([
				"................",
				".......HHH......",
				"......HFFFH.....",
				"......FFFFD.....",
				".......DDD......",
				"......AWWA......",
				".......WW.......",
				".......WW.......",
				".......WW.......",
				".......WW.......",
				".......WW.......",
				".......WW.......",
				".......WW.......",
				"................",
				"................",
				"................",
			])
		&"shield":
			return PackedStringArray([
				"................",
				".....MMMMMM.....",
				"...MMFFFFHFMM...",
				"..MFFFFFFFFHHM..",
				"..MFFFFAAFFFFM..",
				".MFFFFAAAAFFFFM.",
				".MFFFFAAAAFFFFM.",
				".MFFFFFAAFFFFFM.",
				"..MFFFFFFFFFFM..",
				"..MDFFFFFFFFDM..",
				"...MMDDDDDDMM...",
				".....MMMMMM.....",
				"................",
				"................",
				"................",
				"................",
			])
		&"helm":
			return PackedStringArray([
				"................",
				"..M..........M..",
				"..MM.HHHHHH.MM..",
				"...MFFFFFFFFM...",
				"...FFFFFFFFFF...",
				"...DDDDAAADDD...",
				"...FF.AAAA.FF...",
				"...FF..AA..FF...",
				"...DF..AA..FD...",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		&"armor":
			return PackedStringArray([
				"................",
				"...FFF....FFF...",
				"..FFFFFHHFFFFF..",
				".FFFFFFFFFFFFFF.",
				".DD.FFFFFFFF.DD.",
				"....FFFFFFFF....",
				"....FFAAAAFF....",
				"....FFFFFFFF....",
				"....DDDDDDDD....",
				"....FFFFFFFF....",
				"....DDDDDDDD....",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		&"cape":
			return PackedStringArray([
				"................",
				"....MMMMMM......",
				"...FFFFFFFF.....",
				"...FFHHHHFF.....",
				"...FFFFFFFF.....",
				"..FFFFFFFFFF....",
				"..FFFFFFFFFF....",
				"..DDFFFFFFDD....",
				".DDDFFFFFFDDD...",
				".DD..FFFF..DD...",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		&"wood":
			return PackedStringArray([
				"................",
				"................",
				".....HHHFFFF....",
				"....FFFFHFFFA...",
				"...FFFFDFFFAA...",
				"..FFFFDDFFFA....",
				"..FFDDDFFDD.....",
				"..DDDDDDD.......",
				"...DDDDD........",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		&"stone":
			return PackedStringArray([
				"................",
				"................",
				".....HHHHH......",
				"...HHFFFFFF.....",
				"..FFFFFFFFFD....",
				"..FFFFFFFFDD....",
				"..DFFFFFFDDD....",
				"...DDDDDDDD.....",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		&"ore":
			return PackedStringArray([
				"................",
				"................",
				".....MMMMM......",
				"...MMHFFFMM.....",
				"..MMFFHHFFMM....",
				"..MFFFFDDFFDM...",
				"..MMDDDDDDFMM...",
				"...MMMMMMMMM....",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		&"ingot":
			return PackedStringArray([
				"................",
				"................",
				"................",
				".....HHHHHHH....",
				"....HHHHHHHHH...",
				"...FFFFFFFFFF...",
				"..FFDDDDDDDDDF..",
				"..DDDDDDDDDDDD..",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		&"hide":
			return PackedStringArray([
				"................",
				"...FF.FFFF.FF...",
				"...FFFFFFFFFF...",
				"..FFHHHFFFFDFF..",
				"..FFFFFFFFFFFF..",
				"...FFFFFFFFFF...",
				"..DDFFFFFFFFDD..",
				"..FF..DDDD..FF..",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		&"bone":
			return PackedStringArray([
				"................",
				"................",
				"..........HHH...",
				".........HHFFH..",
				"........FFFFF...",
				".......FFFF.....",
				"......FFFF......",
				".....FFFF.......",
				"...HFFFF........",
				"..HHFFH.........",
				"...HHH..........",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		&"meat":
			return PackedStringArray([
				"................",
				"................",
				".....HHHHH......",
				"...HHFFFFFFF....",
				"..FFFFHHFFFFD...",
				"..FFFFFFFFFFDD..",
				"..DFFFFFFFFDDD..",
				"...DDMMMMMDDD...",
				".....MMMMM......",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		&"berry":
			return PackedStringArray([
				"................",
				"......WW.WW.....",
				".....FFHHFF.....",
				"....FFFFFFFF....",
				"....FFFFFFFF....",
				"....DFFHHFFD....",
				".....FFFFFF.....",
				"......DDDD......",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		&"honey":
			return PackedStringArray([
				"................",
				".....WWWWW......",
				"....AAAAAAA.....",
				"....FFHHHFF.....",
				"...FFFFFFFFF....",
				"...FFFFFFFFF....",
				"...DFFFFFFFD....",
				"....DDDDDDD.....",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		&"mushroom":
			return PackedStringArray([
				"................",
				".....HHHHH......",
				"...HHFFHFFFF....",
				"..FFFFFFFFFFF...",
				"..DDDDDDDDDDD...",
				".....MMMMM......",
				".....MMMMM......",
				".....MMMMM......",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		&"pie":
			return PackedStringArray([
				"................",
				"................",
				"....HHHHHHH.....",
				"..WWFFFFFFFWW...",
				"..WFFHFFFHFFW...",
				"..WFFFFFFFFFW...",
				"..DDDDDDDDDDD...",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		&"potion":
			return PackedStringArray([
				"................",
				"......WWWW......",
				"......MMMM......",
				"......MMMM......",
				".....HHFFHH.....",
				"....FFFFFFFF....",
				"...FFFFFFFFFD...",
				"...FFFFFFFFFF...",
				"...DFFFFFFFFD...",
				"....DDDDDDDD....",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		&"crop":
			return PackedStringArray([
				"................",
				"....FF..HH..FF..",
				"...FFFF.FF.FFFF.",
				"....FF..FF..FF..",
				".....W..WW..W...",
				"......WW..WW....",
				".......WWWW.....",
				"........WW......",
				"........WW......",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		&"arrow":
			return PackedStringArray([
				"................",
				"............MM..",
				"...........MMM..",
				"..........WWW...",
				".........WW.....",
				"........WW......",
				".......WW.......",
				"......WW........",
				".....WW.........",
				"...HWW..........",
				"..HHW...........",
				"...H............",
				"................",
				"................",
				"................",
				"................",
			])
		&"trophy":
			return PackedStringArray([
				"................",
				"..AA........AA..",
				"..AA.HHHHHH.AA..",
				"...AFFFFFFFFA...",
				"....FFAAAAFF....",
				"....DFFFFFFD....",
				".....DDFFDD.....",
				"......AAAA......",
				".....AAAAAA.....",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		&"key":
			return PackedStringArray([
				"................",
				".....HHHHH......",
				"....FF...FF.....",
				"....FF...FF.....",
				".....FFFFF......",
				".......FF.......",
				".......FFF......",
				".......FF.......",
				".......FFFF.....",
				".......DD.......",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		&"orb":
			return PackedStringArray([
				"................",
				".....HHHHH......",
				"...HHFFFFFHH....",
				"..FFHHHFFFFFF...",
				"..FFFFFFFFFFD...",
				"..DFFFFFFFFFD...",
				"...DDFFFFFDD....",
				".....DDDDD......",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		&"saddle":
			return PackedStringArray([
				"................",
				"...FF....FF.....",
				"..FFFFAAFFFF....",
				"..FFFFFFFFFD....",
				"..DDFFWWFFDD....",
				"...WW.AA.WW.....",
				"...WW....WW.....",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		&"bee":
			return PackedStringArray([
				"................",
				"....MM..MM......",
				"...MMM..MMM.....",
				"...AAFFFFAA.....",
				"..AFDFDFDFDA....",
				"...AAFFFFAA.....",
				"....DD..DD......",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
		_:
			return PackedStringArray([
				"................",
				"......AAAA......",
				".....WWWWWW.....",
				"....FFFFFFFF....",
				"...FFHHHFFFFD...",
				"...FFFFFFFFFF...",
				"...FFFFFFFFFF...",
				"...DFFFFFFFFD...",
				"....DDDDDDDD....",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
				"................",
			])
