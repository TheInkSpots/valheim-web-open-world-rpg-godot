class_name TemperatureSystem
extends Node
## Continuous exposure-based chill/freezing meter replacing instant snow-boundary debuffs.
## Stages: 0 = COMFORTABLE (<40), 1 = COLD (40..79.9, 0 DPS), 2 = FREEZING (>=80, gentle ramp DPS).

signal chill_changed(value: float, stage: int)

@export var snowline_y: float = 28.0
@export var base_snow_rate: float = 2.5
@export var peak_snow_rate: float = 5.5
@export var blizzard_bonus_rate: float = 2.0
@export var max_buildup_rate: float = 8.5
@export var cool_down_rate: float = 8.0
@export var fire_warm_rate: float = 18.0
@export var wet_multiplier: float = 1.45
@export var shelter_multiplier: float = 0.45
@export var exit_grace_seconds: float = 1.8
@export var cold_threshold: float = 40.0
@export var freeze_threshold: float = 80.0
@export var freeze_dps_start: float = 1.5
@export var freeze_dps_max: float = 3.5

var chill_meter: float = 0.0
var current_stage: int = 0
var _freeze_dwell: float = 0.0
var _exit_grace: float = 0.0


func reset() -> void:
	chill_meter = 0.0
	current_stage = 0
	_freeze_dwell = 0.0
	_exit_grace = 0.0
	chill_changed.emit(0.0, 0)


func tick(delta: float, ctx: Dictionary) -> Dictionary:
	if bool(ctx.get("has_frost_resist", false)) or bool(ctx.get("near_fire", false)):
		chill_meter = maxf(0.0, chill_meter - fire_warm_rate * delta)
		_freeze_dwell = 0.0
		_exit_grace = 0.0
		return _build_status(0.0)

	var alt: float = float(ctx.get("altitude", 0.0))
	var in_cold: bool = bool(ctx.get("in_snow_biome", false)) or (alt >= snowline_y)
	if in_cold:
		_exit_grace = exit_grace_seconds
		var alt_t: float = clampf((alt - snowline_y) / 40.0, 0.0, 1.0)
		var rate: float = lerpf(base_snow_rate, peak_snow_rate, alt_t)
		if bool(ctx.get("is_blizzard", false)) or bool(ctx.get("is_night", false)):
			rate += blizzard_bonus_rate
		if bool(ctx.get("is_wet", false)):
			rate *= wet_multiplier
		if bool(ctx.get("is_sheltered", false)):
			rate *= shelter_multiplier
		chill_meter = minf(100.0, chill_meter + minf(rate, max_buildup_rate) * delta)
	else:
		var rem_delta: float = delta
		if _exit_grace > 0.0:
			var used: float = minf(_exit_grace, rem_delta)
			_exit_grace -= used
			rem_delta -= used
		if rem_delta > 0.0:
			chill_meter = maxf(0.0, chill_meter - cool_down_rate * rem_delta)

	var dps: float = 0.0
	if chill_meter >= freeze_threshold:
		_freeze_dwell += delta
		dps = lerpf(freeze_dps_start, freeze_dps_max, clampf(_freeze_dwell / 15.0, 0.0, 1.0))
	else:
		_freeze_dwell = 0.0
	return _build_status(dps)


func _build_status(dps: float) -> Dictionary:
	var stage: int = 0
	if chill_meter >= freeze_threshold:
		stage = 2
	elif chill_meter >= cold_threshold:
		stage = 1
	current_stage = stage
	chill_changed.emit(chill_meter, stage)
	return {"chill": chill_meter, "stage": stage, "dps": dps}
