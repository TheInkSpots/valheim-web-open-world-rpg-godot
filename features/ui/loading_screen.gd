class_name LoadingScreen
extends ColorRect
## Web-safe async ResourceLoader transition screen with progress bar, stages, Norse tips,
## and multiplayer join handshake gating (waits for Host P2P connection + WorldMeta sync
## before entering MainGame, with cancel button & timeout redirect to Main Menu).

signal load_failed(reason: String)
signal join_cancelled()

const TIP_KEYS: Array[String] = [
	"LOADING_TIP_1",
	"LOADING_TIP_2",
	"LOADING_TIP_3",
	"LOADING_TIP_4",
	"LOADING_TIP_5",
	"LOADING_TIP_6",
]
const STAGE_KEYS: Array[String] = [
	"LOADING_STAGE_1",
	"LOADING_STAGE_2",
	"LOADING_STAGE_3",
	"LOADING_STAGE_4",
]

var _title_lbl: Label = null
var _bar: ProgressBar = null
var _stage_lbl: Label = null
var _tip_lbl: Label = null
var _error_lbl: Label = null
var _cancel_btn: Button = null
var _target_path: String = ""
var _loading: bool = false
var _require_network_sync: bool = false
var _packed_scene: PackedScene = null
var _shown_pct: float = 0.0
var _progress_arr: Array = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	color = Color(0.04, 0.06, 0.08, 0.98)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func _input(event: InputEvent) -> void:
	if visible and _loading and _require_network_sync and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		join_cancelled.emit()


func is_loading() -> bool:
	return _loading


func is_waiting_for_network() -> bool:
	return _loading and _require_network_sync


func begin_async_load(scene_path: String, require_network_sync: bool = false) -> void:
	_target_path = scene_path
	_require_network_sync = require_network_sync
	_packed_scene = null
	_shown_pct = 0.05
	_error_lbl.visible = false
	_title_lbl.text = "LOADING_JOIN_TITLE" if require_network_sync else "LOADING_TITLE"
	_cancel_btn.visible = require_network_sync
	_tip_lbl.text = tr("LOADING_TIP_FMT") % tr(TIP_KEYS[randi() % TIP_KEYS.size()])
	_stage_lbl.text = _compute_network_stage_text() if require_network_sync else tr(STAGE_KEYS[0])
	_bar.value = 5.0
	visible = true

	var err: Error = ResourceLoader.load_threaded_request(scene_path, "PackedScene")
	if err != OK:
		# Fallback to synchronous load if threaded request isn't available
		var ps: PackedScene = load(scene_path) as PackedScene
		if ps == null:
			_show_error(tr("LOADING_ERR_SCENE_FMT") % scene_path)
			return
		if not require_network_sync:
			get_tree().change_scene_to_packed(ps)
			return
		_packed_scene = ps
	_loading = true


func cancel_loading() -> void:
	_loading = false
	_require_network_sync = false
	_target_path = ""
	_packed_scene = null
	if _cancel_btn != null:
		_cancel_btn.visible = false
	visible = false


func _process(delta: float) -> void:
	if not _loading or _target_path.is_empty():
		return

	var raw_p: float = 1.0
	if _packed_scene == null:
		var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(_target_path, _progress_arr)
		raw_p = float(_progress_arr[0]) if not _progress_arr.is_empty() else 0.5
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_packed_scene = ResourceLoader.load_threaded_get(_target_path) as PackedScene
			if _packed_scene == null:
				_loading = false
				_show_error(tr("LOADING_ERR_INVALID"))
				return
			raw_p = 1.0
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_loading = false
			_show_error(tr("LOADING_ERR_FAILED"))
			return

	if not _require_network_sync:
		_shown_pct = lerpf(_shown_pct, clampf(raw_p, 0.08, 1.0), clampf(delta * 5.0, 0.0, 1.0))
		_bar.value = _shown_pct * 100.0
		var si: int = clampi(int(_shown_pct * float(STAGE_KEYS.size())), 0, STAGE_KEYS.size() - 1)
		_stage_lbl.text = tr(STAGE_KEYS[si])
		if _packed_scene != null:
			_loading = false
			_bar.value = 100.0
			get_tree().change_scene_to_packed(_packed_scene)
		return

	# Multiplayer Guest Join Gate: never enter MainGame until Host P2P + WorldMeta sync succeeds.
	var target_pct: float = 0.12
	if NetworkManager.is_world_meta_synced():
		target_pct = 0.85 + 0.15 * clampf(raw_p, 0.0, 1.0)
		_stage_lbl.text = LocaleManager.tr_key_or("LOADING_JOIN_STAGE_ENTER", "World synced! Entering Midgard...")
		if _packed_scene != null:
			_loading = false
			_bar.value = 100.0
			get_tree().change_scene_to_packed(_packed_scene)
			return
	elif not NetworkManager.is_multiplayer_active and not NetworkManager.is_joining_host():
		_loading = false
		var reason: String = NetworkManager.consume_pending_menu_notice()
		if reason.is_empty():
			reason = LocaleManager.tr_key_or("NET_ERR_CONNECTION_FAILED", "Connection to Host failed. Returning to main menu.")
		_show_error(reason)
		return
	elif NetworkManager.is_p2p_peer_connected():
		target_pct = lerpf(0.60, 0.84, NetworkManager.get_join_timeout_ratio())
		_stage_lbl.text = LocaleManager.tr_key_or("LOADING_JOIN_STAGE_SYNC", "Connected to Host! Syncing world data...")
	else:
		target_pct = lerpf(0.10, 0.56, NetworkManager.get_join_timeout_ratio())
		_stage_lbl.text = _compute_network_stage_text()

	_shown_pct = lerpf(_shown_pct, clampf(target_pct, 0.08, 0.99), clampf(delta * 5.0, 0.0, 1.0))
	_bar.value = _shown_pct * 100.0


func _compute_network_stage_text() -> String:
	var secs_left: int = maxi(1, ceili(NetworkManager.get_join_time_remaining()))
	var rcode: String = NetworkManager.room_code if not NetworkManager.room_code.is_empty() else NetworkManager.DEFAULT_ROOM_CODE
	var fmt: String = LocaleManager.tr_key_or("LOADING_JOIN_STAGE_P2P_FMT", "Connecting to Host in '%s' (NAT/ICE handshake)... (%ds)")
	return fmt % [rcode, secs_left]


func _show_error(msg: String) -> void:
	_error_lbl.text = msg
	_error_lbl.visible = true
	if _cancel_btn != null:
		_cancel_btn.visible = false
	visible = false
	load_failed.emit(msg)


func _build_ui() -> void:
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box: VBoxContainer = VBoxContainer.new()
	box.custom_minimum_size = Vector2(540, 0)
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)

	_title_lbl = Label.new()
	_title_lbl.text = "LOADING_TITLE"
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 26)
	_title_lbl.modulate = Color(0.95, 0.80, 0.44)
	box.add_child(_title_lbl)

	_stage_lbl = Label.new()
	_stage_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stage_lbl.modulate = Color(0.86, 0.88, 0.90)
	box.add_child(_stage_lbl)

	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(0, 18)
	_bar.min_value = 0.0
	_bar.max_value = 100.0
	box.add_child(_bar)

	_tip_lbl = Label.new()
	_tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_lbl.add_theme_font_size_override("font_size", 12)
	_tip_lbl.modulate = Color(0.76, 0.72, 0.62)
	box.add_child(_tip_lbl)

	var btn_center: CenterContainer = CenterContainer.new()
	box.add_child(btn_center)
	_cancel_btn = Button.new()
	_cancel_btn.text = "UI_CANCEL"
	_cancel_btn.custom_minimum_size = Vector2(140, 34)
	_cancel_btn.visible = false
	_cancel_btn.pressed.connect(func() -> void: join_cancelled.emit())
	btn_center.add_child(_cancel_btn)

	_error_lbl = Label.new()
	_error_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_error_lbl.visible = false
	_error_lbl.modulate = Color(1.0, 0.44, 0.36)
	box.add_child(_error_lbl)
