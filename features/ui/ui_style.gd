class_name UiStyle
extends RefCounted
## Flyweight factory for the Nordic panel StyleBoxFlat used by every menu / HUD panel.
## Identical parameter sets share ONE StyleBoxFlat instance (previously 9 UI scripts each
## carried a private copy-pasted `_make_style()` that allocated a new box per call).
## Returned boxes are shared — never mutate them; call `panel_unique()` if you must.

static var _cache: Dictionary = {}


static func panel(bg_col: Color, border_col: Color, radius: int, pad: int, border_w: int) -> StyleBoxFlat:
	var key: String = "%s|%s|%d|%d|%d" % [bg_col.to_html(), border_col.to_html(), radius, pad, border_w]
	var cached: StyleBoxFlat = _cache.get(key, null) as StyleBoxFlat
	if cached != null:
		return cached
	var sb: StyleBoxFlat = panel_unique(bg_col, border_col, radius, pad, border_w)
	_cache[key] = sb
	return sb


static func panel_unique(bg_col: Color, border_col: Color, radius: int, pad: int, border_w: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	return sb


static func cache_size() -> int:
	return _cache.size()
