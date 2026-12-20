extends Node
## GameConfig Autoload: Loads configurable default gameplay, bot, clock, survival,
## and GM/debug parameters from res://data/game_config.json.

const CONFIG_PATH: String = "res://data/game_config.json"

var bots_enabled: bool = true
var max_active_bots: int = 16
var bot_spawn_interval_sec: float = 6.5
var start_day: int = 1
var start_time_of_day: float = 0.25
var default_weather: String = "CLEAR"
var time_scale: float = 1.0
var base_health: float = 25.0
var base_stamina: float = 100.0
var player_damage_multiplier: float = 1.0
var starter_items: Dictionary = {
	"stone_axe": 1,
	"hammer": 1,
	"club": 1,
	"wood_shield": 1,
	"crude_bow": 1,
	"wood_arrow": 25,
	"raspberry": 5,
	"cooked_boar_meat": 3,
	"rag_tunic": 1,
	"wood": 16,
	"stone": 6,
}
var gm_console_enabled: bool = true
var godmode: bool = false
var nocost: bool = false
var show_guided_tasks: bool = true


func _ready() -> void:
	reload_config()


func reload_config() -> bool:
	if not FileAccess.file_exists(CONFIG_PATH):
		return false
	var f: FileAccess = FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return false
	var d: Dictionary = parsed as Dictionary
	bots_enabled = bool(d.get("bots_enabled", bots_enabled))
	max_active_bots = maxi(0, int(d.get("max_active_bots", max_active_bots)))
	bot_spawn_interval_sec = maxf(0.5, float(d.get("bot_spawn_interval_sec", bot_spawn_interval_sec)))
	start_day = maxi(1, int(d.get("start_day", start_day)))
	start_time_of_day = clampf(float(d.get("start_time_of_day", start_time_of_day)), 0.0, 0.999)
	default_weather = String(d.get("default_weather", default_weather)).to_upper()
	time_scale = maxf(0.0, float(d.get("time_scale", time_scale)))
	base_health = maxf(1.0, float(d.get("base_health", base_health)))
	base_stamina = maxf(1.0, float(d.get("base_stamina", base_stamina)))
	player_damage_multiplier = maxf(0.05, float(d.get("player_damage_multiplier", player_damage_multiplier)))
	if d.get("starter_items", null) is Dictionary:
		starter_items = (d["starter_items"] as Dictionary).duplicate(true)
	gm_console_enabled = bool(d.get("gm_console_enabled", gm_console_enabled))
	godmode = bool(d.get("godmode", godmode))
	nocost = bool(d.get("nocost", nocost))
	show_guided_tasks = bool(d.get("show_guided_tasks", show_guided_tasks))
	return true
