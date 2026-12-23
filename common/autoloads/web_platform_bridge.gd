extends Node
## WebPlatformBridge Autoload: Handles HTML5 / WebGL 2.0 browser constraints safely.
## - Pointer Lock management with clean release on UI open & recovery notification
## - visibilitychange auto-pause for audio/clock
## - beforeunload guard when unsaved changes exist
## - Suppresses browser context menu and spacebar scrolling
## - V8 browser shortcut protection (Ctrl+W tab-close etc., see BrowserShortcutGuard):
##   web-safe InputMap, in-world "Leave site?" guard, fullscreen + Keyboard Lock ([F11]).
## Keeps JS callback references alive as required by Godot's JavaScriptBridge.

signal pointer_lock_changed(is_locked: bool)
signal browser_visibility_changed(is_visible: bool)
signal fullscreen_changed(is_fullscreen: bool)

var is_pointer_locked: bool = false
var launch_query_params: Dictionary = {}
## While true (player is in a world), closing/reloading the tab asks for confirmation.
var leave_guard_enabled: bool = false
var _last_blocked_notice_ms: int = -100000
var _visibility_cb: JavaScriptObject
var _beforeunload_cb: JavaScriptObject
var _contextmenu_cb: JavaScriptObject
var _file_pick_cb: JavaScriptObject
var _file_pick_handler: Callable = Callable()


func _ready() -> void:
	_parse_launch_args()
	if OS.has_feature("web"):
		BrowserShortcutGuard.sanitize_input_map_for_web()
		_read_browser_query_params()
		_setup_web_listeners()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	if kev.physical_keycode == KEY_F11 and not kev.ctrl_pressed and not kev.alt_pressed:
		# On web, web/index.html toggles DOM Fullscreen directly in the user gesture.
		if not OS.has_feature("web"):
			toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return
	# Swallow browser-reserved combos so they never double as gameplay input, and tell
	# the player once in a while why nothing happened.
	if OS.has_feature("web") and BrowserShortcutGuard.is_browser_reserved(kev) and (kev.ctrl_pressed or kev.meta_pressed or kev.alt_pressed):
		get_viewport().set_input_as_handled()
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - _last_blocked_notice_ms > 4000:
			_last_blocked_notice_ms = now_ms
			EventBus.browser_shortcut_blocked.emit(BrowserShortcutGuard.combo_text(kev))


## Enables/disables the "Leave site?" confirmation (call with true when entering a world).
func set_leave_guard(enabled: bool) -> void:
	leave_guard_enabled = enabled
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.valheimGuard && (window.valheimGuard.leaveGuard = %s);" % ("true" if enabled else "false"), true)


func is_fullscreen() -> bool:
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


## Fullscreen toggle. On Chromium web builds this also engages the Keyboard Lock API, which
## lets the game receive Ctrl+W / Ctrl+T / Ctrl+N instead of the browser closing the tab.
func toggle_fullscreen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var going_full: bool = not is_fullscreen()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.valheimGuard && window.valheimGuard.toggleFullscreen();", true)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if going_full else DisplayServer.WINDOW_MODE_WINDOWED)
	fullscreen_changed.emit(going_full)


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


## Opens a browser `<input type="file">` picker for `.vweb` / `.json` saves and calls
## `on_loaded.call(filename: String, bytes: PackedByteArray)` when the player selects a file.
func pick_vweb_file(on_loaded: Callable) -> void:
	if not OS.has_feature("web"):
		return
	_file_pick_handler = on_loaded
	if _file_pick_cb == null:
		_file_pick_cb = JavaScriptBridge.create_callback(_on_web_file_picked)
		var win: JavaScriptObject = JavaScriptBridge.get_interface("window")
		if win != null:
			win.valheimOnVwebPicked = _file_pick_cb
	JavaScriptBridge.eval("""
(function() {
	var inp = document.createElement('input');
	inp.type = 'file';
	inp.accept = '.vweb,.json';
	inp.onchange = function() {
		if (!inp.files || !inp.files[0]) return;
		var file = inp.files[0];
		var reader = new FileReader();
		reader.onload = function(e) {
			var arr = new Uint8Array(e.target.result);
			var bin = '';
			var chunk = 0x8000;
			for (var i = 0; i < arr.length; i += chunk) {
				bin += String.fromCharCode.apply(null, arr.subarray(i, i + chunk));
			}
			if (window.valheimOnVwebPicked) {
				window.valheimOnVwebPicked(file.name, btoa(bin));
			}
		};
		reader.readAsArrayBuffer(file);
	};
	inp.click();
})();
""", true)


func _on_web_file_picked(args: Array) -> void:
	if not _file_pick_handler.is_valid() or args.size() < 2:
		return
	var fname: String = String(args[0])
	var b64: String = String(args[1])
	var bytes: PackedByteArray = Marshalls.base64_to_raw(b64)
	_file_pick_handler.call(fname, bytes)


func request_pointer_lock() -> void:
	if DisplayServer.get_name() == "headless":
		return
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
	if (SaveManager.has_unsaved_changes or leave_guard_enabled) and args.size() > 0:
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
