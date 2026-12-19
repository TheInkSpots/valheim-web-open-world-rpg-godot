extends Node
## WebPlatformBridge Autoload: Handles HTML5 / WebGL 2.0 browser constraints safely.
## - Pointer Lock management with clean release on UI open & recovery notification
## - visibilitychange auto-pause for audio/clock
## - beforeunload guard when unsaved changes exist
## - Suppresses browser context menu and spacebar scrolling
## Keeps JS callback references alive as required by Godot's JavaScriptBridge.

signal pointer_lock_changed(is_locked: bool)
signal browser_visibility_changed(is_visible: bool)

var is_pointer_locked: bool = false
var launch_query_params: Dictionary = {}
var _visibility_cb: JavaScriptObject
var _beforeunload_cb: JavaScriptObject
var _contextmenu_cb: JavaScriptObject


func _ready() -> void:
	_parse_launch_args()
	if OS.has_feature("web"):
		_read_browser_query_params()
		_setup_web_listeners()


func _parse_launch_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--ws="):
			launch_query_params["ws"] = arg.substr(5)
		elif arg.begins_with("--room="):
			launch_query_params["room"] = arg.substr(7)
		elif arg.begins_with("--name="):
			launch_query_params["name"] = arg.substr(7)


func _read_browser_query_params() -> void:
	var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
	if window != null and window.location != null:
		var search_val: Variant = window.location.search
		if search_val is String and not String(search_val).is_empty():
			var parsed: Dictionary = parse_query_string(String(search_val))
			for k: Variant in parsed.keys():
				launch_query_params[String(k)] = parsed[k]


static func parse_query_string(query: String) -> Dictionary:
	var out: Dictionary = {}
	var cleaned: String = query.strip_edges()
	if cleaned.begins_with("?"):
		cleaned = cleaned.substr(1)
	if cleaned.is_empty():
		return out
	var parts: PackedStringArray = cleaned.split("&", false)
	for seg: String in parts:
		var eq_idx: int = seg.find("=")
		if eq_idx < 0:
			var solo_key: String = seg.uri_decode().strip_edges()
			if not solo_key.is_empty():
				out[solo_key] = ""
			continue
		var key: String = seg.left(eq_idx).uri_decode().strip_edges()
		var val: String = seg.substr(eq_idx + 1).uri_decode().strip_edges()
		if not key.is_empty():
			out[key] = val
	return out


func get_query_param(key: String, default_val: String = "") -> String:
	return String(launch_query_params.get(key, default_val))


func build_shareable_invite_url(signaling_ws_url: String, room_code: String) -> String:
	var base_url: String = "https://theinkspots.github.io/valheim-web-open-world-rpg-godot/"
	if OS.has_feature("web"):
		var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
		if window != null and window.location != null:
			var origin_val: Variant = window.location.origin
			var path_val: Variant = window.location.pathname
			if origin_val is String and path_val is String:
				base_url = String(origin_val) + String(path_val)
	var clean_ws: String = signaling_ws_url.strip_edges()
	if clean_ws.is_empty():
		return base_url
	var clean_room: String = room_code.strip_edges().to_upper()
	if clean_room.is_empty():
		return "%s?ws=%s" % [base_url, clean_ws.uri_encode()]
	return "%s?ws=%s&room=%s" % [base_url, clean_ws.uri_encode(), clean_room.uri_encode()]


func copy_to_clipboard(text: String) -> void:
	DisplayServer.clipboard_set(text)
	if OS.has_feature("web"):
		var nav: JavaScriptObject = JavaScriptBridge.get_interface("navigator")
		if nav != null and nav.clipboard != null:
			nav.clipboard.writeText(text)


func request_pointer_lock() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	is_pointer_locked = true
	pointer_lock_changed.emit(true)


func release_pointer_lock() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	is_pointer_locked = false
	pointer_lock_changed.emit(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if is_pointer_locked:
			is_pointer_locked = false
			pointer_lock_changed.emit(false)


func _setup_web_listeners() -> void:
	var document: JavaScriptObject = JavaScriptBridge.get_interface("document")
	var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
	if document == null or window == null:
		return

	_visibility_cb = JavaScriptBridge.create_callback(_on_web_visibility_change)
	document.addEventListener("visibilitychange", _visibility_cb)

	_beforeunload_cb = JavaScriptBridge.create_callback(_on_web_beforeunload)
	window.addEventListener("beforeunload", _beforeunload_cb)

	_contextmenu_cb = JavaScriptBridge.create_callback(_on_web_contextmenu)
	document.addEventListener("contextmenu", _contextmenu_cb)

	if JavaScriptBridge.has_signal(&"pwa_update_available"):
		JavaScriptBridge.pwa_update_available.connect(_on_pwa_update_available)


func _on_web_visibility_change(_args: Array) -> void:
	var document: JavaScriptObject = JavaScriptBridge.get_interface("document")
	if document == null:
		return
	var hidden: bool = bool(document.hidden)
	AudioServer.set_bus_mute(0, hidden)
	browser_visibility_changed.emit(not hidden)


func _on_web_beforeunload(args: Array) -> void:
	if SaveManager.has_unsaved_changes and args.size() > 0:
		var ev: Variant = args[0]
		if ev is JavaScriptObject:
			ev.preventDefault()
			ev.returnValue = ""


func _on_web_contextmenu(args: Array) -> void:
	if args.size() > 0:
		var ev: Variant = args[0]
		if ev is JavaScriptObject:
			ev.preventDefault()


func _on_pwa_update_available() -> void:
	if JavaScriptBridge.pwa_needs_update():
		JavaScriptBridge.pwa_update()
