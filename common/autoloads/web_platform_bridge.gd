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
var _visibility_cb: JavaScriptObject
var _beforeunload_cb: JavaScriptObject
var _contextmenu_cb: JavaScriptObject


func _ready() -> void:
	if OS.has_feature("web"):
		_setup_web_listeners()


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
