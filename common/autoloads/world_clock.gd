extends Node
## WorldClock Autoload: Manages Valheim's 30-minute day/night cycle (21m day, 9m night),
## dynamic weather states, wind vector, and ambient temperature.

enum WeatherState {
	CLEAR,
	RAIN,
	THUNDERSTORM,
	FOG,
	SNOWSTORM,
	ASH_RAIN,
}

const DAY_DURATION_SECONDS: float = 1800.0 # 30 real-time minutes
const DAYLIGHT_FRACTION: float = 0.70 # 21 minutes day, 9 minutes night
const SLEEP_ALLOWED_TIME: float = 0.50 # 12:00 noon onward
const WEATHER_CHANGE_INTERVAL: float = 240.0

signal time_updated(day_number: int, normalized_time: float, is_night: bool)
signal weather_changed(new_weather: WeatherState)
signal wind_changed(wind_direction: Vector2, wind_strength: float)

var day_number: int = 1
var time_of_day: float = 0.25 # Start at morning (0.0 = dawn, 0.7 = dusk, 1.0 = next dawn)
var time_scale: float = 1.0
var is_paused: bool = false
var total_world_seconds: float = 0.0

var current_weather: WeatherState = WeatherState.CLEAR
var wind_direction: Vector2 = Vector2(0.7, 0.7).normalized()
var wind_strength: float = 0.55
var _weather_timer: float = 0.0
var _wind_timer: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 4201
	day_number = GameConfig.start_day
	time_of_day = GameConfig.start_time_of_day
	time_scale = GameConfig.time_scale
	current_weather = _weather_from_name(GameConfig.default_weather)


func reset_clock(world_seed: int, saved_day: int = -1, saved_time: float = -1.0) -> void:
	_rng.seed = world_seed ^ 0x5A17
	day_number = maxi(1, saved_day if saved_day > 0 else GameConfig.start_day)
	time_of_day = clampf(saved_time if saved_time >= 0.0 else GameConfig.start_time_of_day, 0.0, 0.999)
	time_scale = GameConfig.time_scale
	current_weather = _weather_from_name(GameConfig.default_weather)
	_weather_timer = 0.0
	_wind_timer = 0.0
	_randomize_wind()
	time_updated.emit(day_number, time_of_day, is_night())
	weather_changed.emit(current_weather)


func get_total_world_seconds() -> float:
	return total_world_seconds


func skip_seconds(seconds: float) -> void:
	var sec: float = maxf(0.0, seconds)
	total_world_seconds += sec
	var step: float = sec / DAY_DURATION_SECONDS
	time_of_day += step
	while time_of_day >= 1.0:
		time_of_day -= 1.0
		day_number += 1
	time_updated.emit(day_number, time_of_day, is_night())
	NetworkManager.broadcast_clock_now()


func set_wind_override(dir: Vector2, strength: float) -> void:
	if dir.length_squared() > 0.001:
		wind_direction = dir.normalized()
	wind_strength = clampf(strength, 0.0, 1.0)
	wind_changed.emit(wind_direction, wind_strength)
	NetworkManager.broadcast_clock_now()


func _weather_from_name(wname: String) -> WeatherState:
	match wname.to_upper():
		"RAIN": return WeatherState.RAIN
		"THUNDERSTORM": return WeatherState.THUNDERSTORM
		"FOG": return WeatherState.FOG
		"SNOWSTORM": return WeatherState.SNOWSTORM
		"ASH_RAIN": return WeatherState.ASH_RAIN
		_: return WeatherState.CLEAR


func _process(delta: float) -> void:
	if is_paused:
		return

	total_world_seconds += delta * time_scale
	var step: float = (delta * time_scale) / DAY_DURATION_SECONDS
	time_of_day += step
	if time_of_day >= 1.0:
		time_of_day -= 1.0
		day_number += 1

	time_updated.emit(day_number, time_of_day, is_night())

	if NetworkManager.is_world_authority():
		_weather_timer += delta * time_scale
		if _weather_timer >= WEATHER_CHANGE_INTERVAL:
			_weather_timer = 0.0
			_roll_next_weather()
			NetworkManager.broadcast_clock_now()

		_wind_timer += delta * time_scale
		if _wind_timer >= 90.0:
			_wind_timer = 0.0
			_randomize_wind()
			NetworkManager.broadcast_clock_now()


func is_night() -> bool:
	return time_of_day >= DAYLIGHT_FRACTION


func can_sleep_now() -> bool:
	return time_of_day >= SLEEP_ALLOWED_TIME


func apply_sleep_dawn(target_day: int, morning_t: float = 0.22) -> void:
	if target_day > day_number:
		var rem_day: float = maxf(0.0, (1.0 - time_of_day) + morning_t)
		total_world_seconds += rem_day * DAY_DURATION_SECONDS
		day_number = target_day
	time_of_day = clampf(morning_t, 0.0, 0.999)
	time_updated.emit(day_number, time_of_day, false)
	if NetworkManager.is_world_authority():
		NetworkManager.broadcast_clock_now()


func advance_to_morning() -> void:
	var morning_t: float = 0.22
	var rem_day: float = (1.0 - time_of_day) + morning_t
	total_world_seconds += rem_day * DAY_DURATION_SECONDS
	day_number += 1
	time_of_day = morning_t
	time_updated.emit(day_number, time_of_day, false)
	NetworkManager.broadcast_clock_now()


func get_sun_elevation_rad() -> float:
	if time_of_day < DAYLIGHT_FRACTION:
		var day_progress: float = time_of_day / DAYLIGHT_FRACTION
		return sin(day_progress * PI) * deg_to_rad(72.0)
	var night_progress: float = (time_of_day - DAYLIGHT_FRACTION) / (1.0 - DAYLIGHT_FRACTION)
	return -sin(night_progress * PI) * deg_to_rad(55.0)


func get_ocean_wave_height() -> float:
	match current_weather:
		WeatherState.THUNDERSTORM:
			return 2.4
		WeatherState.RAIN, WeatherState.SNOWSTORM:
			return 1.35
		WeatherState.FOG, WeatherState.ASH_RAIN:
			return 0.9
		_:
			return 0.55 + wind_strength * 0.4


func is_raining_or_storm() -> bool:
	return current_weather == WeatherState.RAIN or current_weather == WeatherState.THUNDERSTORM


func get_weather_name() -> String:
	match current_weather:
		WeatherState.CLEAR:
			return "Clear"
		WeatherState.RAIN:
			return "Rain"
		WeatherState.THUNDERSTORM:
			return "Thunderstorm"
		WeatherState.FOG:
			return "Fog"
		WeatherState.SNOWSTORM:
			return "Snowstorm"
		WeatherState.ASH_RAIN:
			return "Ash Rain"
	return "Clear"


func set_weather(state: WeatherState) -> void:
	if current_weather == state:
		return
	current_weather = state
	weather_changed.emit(current_weather)
	get_tree().call_group(&"weather_listeners", &"on_weather_changed", current_weather)


func _roll_next_weather() -> void:
	var roll: float = _rng.randf()
	if roll < 0.52:
		set_weather(WeatherState.CLEAR)
	elif roll < 0.72:
		set_weather(WeatherState.RAIN)
	elif roll < 0.84:
		set_weather(WeatherState.FOG)
	else:
		set_weather(WeatherState.THUNDERSTORM)


func _randomize_wind() -> void:
	var angle: float = _rng.randf_range(0.0, TAU)
	wind_direction = Vector2(cos(angle), sin(angle)).normalized()
	wind_strength = _rng.randf_range(0.35, 1.0)
	wind_changed.emit(wind_direction, wind_strength)


func get_wind_angle_deg() -> float:
	return rad_to_deg(atan2(wind_direction.y, wind_direction.x))


func serialize() -> Dictionary:
	return {
		"day_number": day_number,
		"time_of_day": time_of_day,
		"total_world_seconds": total_world_seconds,
		"weather": int(current_weather),
		"wind_x": wind_direction.x,
		"wind_y": wind_direction.y,
		"wind_strength": wind_strength,
	}


func deserialize(data: Dictionary) -> void:
	day_number = int(data.get("day_number", 1))
	time_of_day = clampf(float(data.get("time_of_day", 0.25)), 0.0, 0.999)
	total_world_seconds = float(data.get("total_world_seconds", total_world_seconds))
	current_weather = int(data.get("weather", WeatherState.CLEAR)) as WeatherState
	wind_direction = Vector2(float(data.get("wind_x", 0.7)), float(data.get("wind_y", 0.7))).normalized()
	wind_strength = clampf(float(data.get("wind_strength", 0.55)), 0.0, 1.0)
	time_updated.emit(day_number, time_of_day, is_night())
	weather_changed.emit(current_weather)
	wind_changed.emit(wind_direction, wind_strength)
