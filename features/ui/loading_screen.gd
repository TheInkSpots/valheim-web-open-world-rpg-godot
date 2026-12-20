class_name LoadingScreen
extends ColorRect
## Web-safe async ResourceLoader transition screen with progress bar, stages, and Norse tips.

signal load_failed(reason: String)

const TIPS: Array[String] = [
	"Warm by a campfire to banish mountain chill before entering the snowline.",
	"A Shield Parry right as an enemy strikes exposes them for bonus crit damage.",
	"Bring a Swamp Key to unlock Sunken Crypts and mine Muddy Scrap Piles.",
	"Ruin chests lock their loot on first discovery; mark rich sites on your map.",
	"Rest beneath a roof near a lit fire to earn longer stamina regeneration.",
]
const STAGES: Array[String] = [
	"Carving coastlines and fjord basins...",
	"Raising ruins and ancient shrines...",
	"Stirring winds across the Midgard sea...",
	"Waking Eikthyr in the deep woods...",
]

var _bar: ProgressBar = null
var _stage_lbl: Label = null
var _tip_lbl: Label = null
var _error_lbl: Label = null
var _target_path: String = ""
var _loading: bool = false
var _shown_pct: float = 0.0
var _progress_arr: Array = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	color = Color(0.04, 0.06, 0.08, 0.98)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func begin_async_load(scene_path: String) -> void:
	_target_path = scene_path
	_shown_pct = 0.05
	_error_lbl.visible = false
	_tip_lbl.text = "Tip: %s" % TIPS[randi() % TIPS.size()]
	_stage_lbl.text = STAGES[0]
	_bar.value = 5.0
	visible = true

	var err: Error = ResourceLoader.load_threaded_request(scene_path, "PackedScene")
	if err != OK:
		# Fallback to synchronous load if threaded request isn't available
		var ps: PackedScene = load(scene_path) as PackedScene
		if ps != null:
			get_tree().change_scene_to_packed(ps)
		else:
			_show_error("Failed to load world scene '%s'." % scene_path)
		return
	_loading = true


func _process(delta: float) -> void:
	if not _loading or _target_path.is_empty():
		return
	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(_target_path, _progress_arr)
	var raw_p: float = float(_progress_arr[0]) if not _progress_arr.is_empty() else 0.5
	_shown_pct = lerpf(_shown_pct, clampf(raw_p, 0.08, 1.0), clampf(delta * 5.0, 0.0, 1.0))
	_bar.value = _shown_pct * 100.0
	var si: int = clampi(int(_shown_pct * float(STAGES.size())), 0, STAGES.size() - 1)
	_stage_lbl.text = STAGES[si]

	if status == ResourceLoader.THREAD_LOAD_LOADED:
		_loading = false
		_bar.value = 100.0
		var packed: PackedScene = ResourceLoader.load_threaded_get(_target_path) as PackedScene
		if packed != null:
			get_tree().change_scene_to_packed(packed)
		else:
			_show_error("Loaded resource was not a valid scene.")
	elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_loading = false
		_show_error("World load failed. Returning to menu.")


func _show_error(msg: String) -> void:
	_error_lbl.text = msg
	_error_lbl.visible = true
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

	var title: Label = Label.new()
	title.text = "ENTERING MIDGARD"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.modulate = Color(0.95, 0.80, 0.44)
	box.add_child(title)

	_stage_lbl = Label.new()
	_stage_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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

	_error_lbl = Label.new()
	_error_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_error_lbl.visible = false
	_error_lbl.modulate = Color(1.0, 0.44, 0.36)
	box.add_child(_error_lbl)
