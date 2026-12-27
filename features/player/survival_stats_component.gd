class_name SurvivalStatsComponent
extends Node
## Owns player survival state: Health (base 25), Stamina (base 100), Eitr (base 0),
## 3-Slot Food System (no duplicates, decays below 50%), Comfort & Rested Buff,
## Environmental Status Effects (Wet, Cold, Freezing, Poison, No Skill Drain),
## PvP toggle, and Forsaken Power activation (F: 5m buff / 20m cooldown).

const BASE_HEALTH: float = 25.0
const BASE_STAMINA: float = 100.0
const BASE_EITR: float = 0.0
const MAX_FOOD_SLOTS: int = 3
const FORSAKEN_DURATION: float = 300.0 # 5 minutes
const FORSAKEN_COOLDOWN: float = 1200.0 # 20 minutes
const NO_SKILL_DRAIN_DURATION: float = 600.0 # 10 minutes
const MAX_CHARACTER_LEVEL: int = 50
const HP_PER_LEVEL: float = 8.0
const STAMINA_PER_LEVEL: float = 10.0
const CARRY_WEIGHT_PER_LEVEL: float = 20.0

signal died(death_pos: Vector3)
signal character_leveled_up(new_level: int, levels_gained: int)

var character_level: int = 1
var character_xp: int = 0

var health_component: HealthComponent
var stamina: float = BASE_STAMINA
var max_stamina: float = BASE_STAMINA
var eitr: float = BASE_EITR
var max_eitr: float = BASE_EITR

var food_slots: Array[FoodSlotState] = []
var active_effects: Dictionary = {} # StringName -> float (seconds remaining)
var comfort_level: int = 1
var is_sheltered: bool = false
var is_near_fire: bool = false
var is_in_smoke: bool = false
var pvp_enabled: bool = false

# Forsaken Power
var equipped_forsaken_power: StringName = &""
var forsaken_active_remaining: float = 0.0
var forsaken_cooldown_remaining: float = 0.0

var _stamina_pause_timer: float = 0.0
var _eitr_pause_timer: float = 0.0
var _rested_charge_timer: float = 0.0
var _dot_accumulator: float = 0.0
var _emit_accumulator: float = 0.0
var temperature_system: TemperatureSystem = null
var _env_ctx: Dictionary = {}
var _chill_managed_stage: int = 0
var _last_emitted_chill: float = -1.0
var _last_emitted_stage: int = -1
var _last_emitted_level: int = -1
var _last_emitted_xp: int = -1
var stat_stack: StatModifierStack = StatModifierStack.new()


func _get_base_health() -> float:
	return GameConfig.base_health if GameConfig != null else BASE_HEALTH


func _get_base_stamina() -> float:
	return GameConfig.base_stamina if GameConfig != null else BASE_STAMINA


func initialize(p_health: HealthComponent) -> void:
	health_component = p_health
	if temperature_system == null:
		temperature_system = TemperatureSystem.new()
		temperature_system.name = "TemperatureSystem"
		add_child(temperature_system)
	var bh: float = _get_base_health()
	var bs: float = _get_base_stamina()
	health_component.max_hp = bh
	health_component.hp = bh
	max_stamina = bs
	stamina = bs
	_recompute_max_pools()
	_emit_hud_update()


func _physics_process(delta: float) -> void:
	if health_component == null or health_component.is_dead:
		return

	_tick_foods(delta)
	_tick_status_effects(delta)
	_tick_temperature(delta)
	_tick_forsaken_power(delta)
	_tick_regeneration(delta)

	_emit_accumulator += delta
	if _emit_accumulator >= 0.1:
		_emit_accumulator = 0.0
		_emit_hud_update()


func eat_food(item: ItemData) -> bool:
	if item == null or item.category != ItemData.Category.FOOD:
		return false

	var dname: String = LocaleManager.tr_key_or("ITEM_" + String(item.id).to_upper(), item.display_name)
	# Check duplicate food rule
	for i: int in range(food_slots.size()):
		if food_slots[i].item_id == item.id:
			if food_slots[i].can_refresh():
				food_slots[i] = FoodSlotState.from_item(item)
				_recompute_max_pools()
				ProceduralAudio.play_sfx(&"eat_food", -7.0)
				EventBus.item_notification_posted.emit(tr("NOTIFY_FOOD_REFRESHED_FMT") % dname, Color(0.65, 0.95, 0.55), item.id)
				_emit_hud_update()
				return true
			EventBus.item_notification_posted.emit(tr("NOTIFY_FOOD_ALREADY_FULL_FMT") % dname, Color(0.95, 0.72, 0.30), item.id)
			return false

	if food_slots.size() >= MAX_FOOD_SLOTS:
		# Replace a slot if one is below 50% duration
		var replaceable_idx: int = -1
		var lowest_ratio: float = 1.0
		for i: int in range(food_slots.size()):
			var r: float = food_slots[i].remaining_time / maxf(1.0, food_slots[i].total_duration)
			if r <= 0.5 and r < lowest_ratio:
				lowest_ratio = r
				replaceable_idx = i
		if replaceable_idx >= 0:
			food_slots[replaceable_idx] = FoodSlotState.from_item(item)
		else:
			EventBus.item_notification_posted.emit(tr("NOTIFY_FOOD_SLOTS_FULL"), Color(0.95, 0.65, 0.28), item.id)
			return false
	else:
		food_slots.append(FoodSlotState.from_item(item))

	_recompute_max_pools()
	if item.id == &"poison_resist_mead":
		add_status_effect(&"poison_resist", 300.0)
	EventBus.task_event_triggered.emit(&"food_eaten", item.id, 1)
	ProceduralAudio.play_sfx(&"eat_food", -7.0)
	var eitr_part: String = (tr("NOTIFY_FOOD_EITR_FMT") % int(item.food_eitr)) if item.food_eitr > 0.0 else ""
	EventBus.item_notification_posted.emit(tr("NOTIFY_FOOD_ATE_FMT") % [
		dname,
		int(item.food_health),
		int(item.food_stamina),
		eitr_part,
	], Color(0.62, 0.95, 0.52), item.id)
	_emit_hud_update()
	return true


func consume_stamina(cost: float) -> bool:
	if GameConfig.godmode or cost <= 0.0:
		return true
	if stamina < cost:
		return false
	stamina = maxf(0.0, stamina - cost)
	_stamina_pause_timer = 0.75
	return true


func drain_stamina_continuous(rate_per_sec: float, delta: float) -> bool:
	if GameConfig.godmode:
		return true
	var amt: float = rate_per_sec * delta
	if stamina < amt:
		stamina = 0.0
		return false
	stamina -= amt
	_stamina_pause_timer = 0.65
	return true


func consume_eitr(cost: float) -> bool:
	if GameConfig.godmode or cost <= 0.0:
		return true
	if eitr < cost:
		return false
	eitr = maxf(0.0, eitr - cost)
	_eitr_pause_timer = 1.1
	return true


func add_status_effect(effect_id: StringName, duration: float) -> void:
	active_effects[effect_id] = maxf(float(active_effects.get(effect_id, 0.0)), duration)
	if effect_id == &"rested":
		EventBus.task_event_triggered.emit(&"status_gained", &"rested", 1)
	_rebuild_stat_stack()
	EventBus.player_status_effects_changed.emit(active_effects.duplicate())


func remove_status_effect(effect_id: StringName) -> void:
	if active_effects.has(effect_id):
		active_effects.erase(effect_id)
		_rebuild_stat_stack()
		EventBus.player_status_effects_changed.emit(active_effects.duplicate())


func has_effect(effect_id: StringName) -> bool:
	return float(active_effects.get(effect_id, 0.0)) > 0.0


func is_rested() -> bool:
	return has_effect(&"rested")


func equip_forsaken_power(boss_id: StringName) -> void:
	equipped_forsaken_power = boss_id
	EventBus.forsaken_power_updated.emit(equipped_forsaken_power, forsaken_active_remaining, forsaken_cooldown_remaining)


func activate_forsaken_power() -> bool:
	if equipped_forsaken_power == &"":
		EventBus.notification_posted.emit(tr("NOTIFY_POWER_NONE"), Color(0.95, 0.72, 0.30))
		return false
	if forsaken_cooldown_remaining > 0.0:
		EventBus.notification_posted.emit(tr("NOTIFY_POWER_COOLDOWN_FMT") % int(forsaken_cooldown_remaining), Color(0.95, 0.55, 0.25))
		return false

	forsaken_active_remaining = FORSAKEN_DURATION
	forsaken_cooldown_remaining = FORSAKEN_COOLDOWN
	var boss: BossData = ItemDatabase.get_boss(equipped_forsaken_power)
	ProceduralAudio.play_sfx(&"forsaken_power", -4.0)
	if boss != null:
		var bkey: String = "BOSS_%s" % String(equipped_forsaken_power).to_upper()
		var pname: String = LocaleManager.tr_key_or(bkey + "_POWER", boss.forsaken_power_name)
		var pdesc: String = LocaleManager.tr_key_or(bkey + "_POWER_DESC", boss.forsaken_power_desc)
		EventBus.notification_posted.emit(tr("NOTIFY_POWER_ACTIVATED_FMT") % [pname, pdesc], boss.accent_color)
	var parent_3d: Node3D = get_parent() as Node3D
	if parent_3d != null:
		NetworkManager.broadcast_world_delta(&"forsaken_power_cast", {
			"boss_id": String(equipped_forsaken_power),
			"pos": [parent_3d.global_position.x, parent_3d.global_position.y, parent_3d.global_position.z],
		})
	EventBus.forsaken_power_updated.emit(equipped_forsaken_power, forsaken_active_remaining, forsaken_cooldown_remaining)
	EventBus.task_event_triggered.emit(&"forsaken_activated", equipped_forsaken_power, 1)
	return true


func apply_shared_forsaken_power(boss_id: StringName) -> void:
	equipped_forsaken_power = boss_id
	forsaken_active_remaining = FORSAKEN_DURATION
	var boss: BossData = ItemDatabase.get_boss(boss_id)
	if boss != null:
		var bkey: String = "BOSS_%s" % String(boss_id).to_upper()
		var pname: String = LocaleManager.tr_key_or(bkey + "_POWER", boss.forsaken_power_name)
		var pdesc: String = LocaleManager.tr_key_or(bkey + "_POWER_DESC", boss.forsaken_power_desc)
		EventBus.notification_posted.emit(tr("NOTIFY_POWER_SHARED_FMT") % [pname, pdesc], boss.accent_color)
	EventBus.forsaken_power_updated.emit(equipped_forsaken_power, forsaken_active_remaining, forsaken_cooldown_remaining)


func is_forsaken_active(boss_id: StringName) -> bool:
	return equipped_forsaken_power == boss_id and forsaken_active_remaining > 0.0


func get_forsaken_resist_flags() -> int:
	var flags: int = 0
	if is_forsaken_active(&"bonemass"):
		flags |= DamageData.DamageType.BLUNT | DamageData.DamageType.SLASH | DamageData.DamageType.PIERCE
	if is_forsaken_active(&"yagluth"):
		flags |= DamageData.DamageType.FIRE | DamageData.DamageType.FROST | DamageData.DamageType.LIGHTNING
	return flags


func get_damage_bonus_multiplier() -> float:
	_rebuild_stat_stack()
	return stat_stack.compute(&"damage_mult", 1.0)


func get_sprint_jump_stamina_multiplier() -> float:
	_rebuild_stat_stack()
	return stat_stack.compute(&"sprint_jump_stamina_mult", 1.0)


func get_extra_carry_weight() -> float:
	_rebuild_stat_stack()
	return stat_stack.compute(&"extra_carry_weight", 0.0)


func get_move_speed_multiplier() -> float:
	_rebuild_stat_stack()
	return stat_stack.compute(&"move_speed_mult", 1.0)


func toggle_pvp() -> bool:
	pvp_enabled = not pvp_enabled
	EventBus.pvp_toggled.emit(pvp_enabled)
	EventBus.notification_posted.emit("PvP %s" % ("ENABLED" if pvp_enabled else "DISABLED"), Color(0.95, 0.35, 0.25) if pvp_enabled else Color(0.6, 0.85, 0.65))
	return pvp_enabled


func update_environment(biome: WorldSeedGenerator.Biome, is_in_water: bool, has_frost_resist_gear: bool, near_fire: bool, sheltered: bool, in_smoke: bool, shelter_comfort: int, altitude: float = 0.0) -> void:
	is_near_fire = near_fire
	is_sheltered = sheltered
	is_in_smoke = in_smoke
	comfort_level = maxi(1, shelter_comfort)

	if is_in_water or (WorldClock.is_raining_or_storm() and not sheltered) or (biome == WorldSeedGenerator.Biome.SWAMPS and not sheltered):
		add_status_effect(&"wet", 15.0)

	var immune_freeze: bool = has_frost_resist_gear or near_fire or is_forsaken_active(&"frost_sovereign")
	var in_snow: bool = biome in [WorldSeedGenerator.Biome.MOUNTAINS, WorldSeedGenerator.Biome.DEEP_NORTH]
	_env_ctx = {
		"altitude": altitude,
		"in_snow_biome": in_snow,
		"is_night": WorldClock.is_night(),
		"is_blizzard": WorldClock.current_weather == WorldClock.WeatherState.SNOWSTORM,
		"is_wet": has_effect(&"wet"),
		"is_sheltered": sheltered,
		"near_fire": near_fire,
		"has_frost_resist": has_frost_resist_gear or is_forsaken_active(&"frost_sovereign"),
	}
	if immune_freeze and _chill_managed_stage > 0:
		remove_status_effect(&"freezing")
		remove_status_effect(&"cold")
		_chill_managed_stage = 0


func _tick_temperature(delta: float) -> void:
	if temperature_system == null or _env_ctx.is_empty():
		return
	var res: Dictionary = temperature_system.tick(delta, _env_ctx)
	var stage: int = int(res["stage"])
	var dps: float = float(res["dps"])
	var chill_val: float = float(res["chill"])

	if stage == 2:
		active_effects[&"freezing"] = maxf(float(active_effects.get(&"freezing", 0.0)), 1.5)
		if _chill_managed_stage == 1:
			active_effects.erase(&"cold")
		_chill_managed_stage = 2
	elif stage == 1:
		active_effects[&"cold"] = maxf(float(active_effects.get(&"cold", 0.0)), 1.5)
		if _chill_managed_stage == 2:
			active_effects.erase(&"freezing")
		_chill_managed_stage = 1
	elif _chill_managed_stage > 0:
		# Clear only chill-managed effects so manual GM climate pad timers remain intact
		active_effects.erase(&"cold")
		active_effects.erase(&"freezing")
		_chill_managed_stage = 0

	if dps > 0.0 and health_component != null and not GameConfig.godmode:
		var f_dmg: DamageData = DamageData.create(dps * delta, DamageData.DamageType.FROST, 0.0, 0.0)
		health_component.take_damage(f_dmg, get_forsaken_resist_flags())

	if absf(chill_val - _last_emitted_chill) >= 0.5 or stage != _last_emitted_stage:
		_last_emitted_chill = chill_val
		_last_emitted_stage = stage
		EventBus.player_chill_changed.emit(chill_val, stage)


static func xp_for_level(lv: int) -> int:
	return roundi(100.0 * pow(float(maxi(1, lv)), 1.35))


func get_xp_to_next_level() -> int:
	return xp_for_level(character_level)


func _emit_level_if_changed() -> void:
	if character_level == _last_emitted_level and character_xp == _last_emitted_xp:
		return
	_last_emitted_level = character_level
	_last_emitted_xp = character_xp
	EventBus.player_level_changed.emit(character_level, character_xp, get_xp_to_next_level())


func add_character_xp(amount: int, _reason: String = "") -> int:
	if amount <= 0:
		return 0
	if character_level >= MAX_CHARACTER_LEVEL:
		character_xp = 0
		_emit_level_if_changed()
		return 0
	character_xp += amount
	var levels_gained: int = 0
	while character_level < MAX_CHARACTER_LEVEL and character_xp >= xp_for_level(character_level):
		character_xp -= xp_for_level(character_level)
		character_level += 1
		levels_gained += 1
	if character_level >= MAX_CHARACTER_LEVEL:
		character_xp = 0
	if levels_gained > 0:
		_recompute_max_pools()
		if health_component != null:
			health_component.heal(health_component.max_hp)
		stamina = max_stamina
		character_leveled_up.emit(character_level, levels_gained)
		ProceduralAudio.play_sfx(&"skill_up", -4.0, 0.0)
		EventBus.notification_posted.emit(tr("NOTIFY_LEVEL_UP_FMT") % character_level, Color(1.0, 0.90, 0.34))
		_emit_hud_update()
	else:
		_emit_level_if_changed()
	return levels_gained


func on_player_respawned() -> void:
	food_slots.clear()
	active_effects.clear()
	_chill_managed_stage = 0
	if temperature_system != null:
		temperature_system.reset()
	add_status_effect(&"no_skill_drain", NO_SKILL_DRAIN_DURATION)
	_recompute_max_pools()
	health_component.revive(health_component.max_hp)
	stamina = max_stamina
	eitr = 0.0
	_emit_hud_update()


func _tick_foods(delta: float) -> void:
	var changed: bool = false
	for i: int in range(food_slots.size() - 1, -1, -1):
		food_slots[i].remaining_time -= delta
		if food_slots[i].remaining_time <= 0.0:
			food_slots.remove_at(i)
			changed = true
	if changed or not food_slots.is_empty():
		_recompute_max_pools()


func _tick_status_effects(delta: float) -> void:
	var expired: Array[StringName] = []
	for key: StringName in active_effects.keys():
		active_effects[key] = float(active_effects[key]) - delta
		if float(active_effects[key]) <= 0.0:
			expired.append(key)
	for k: StringName in expired:
		active_effects.erase(k)

	# Grant Rested Buff when sitting near fire under shelter
	if is_near_fire and is_sheltered:
		_rested_charge_timer += delta
		if _rested_charge_timer >= 4.0:
			_rested_charge_timer = 0.0
			var rested_dur: float = 480.0 + float(comfort_level) * 60.0 # 8m + 1m per Comfort
			add_status_effect(&"rested", rested_dur)
	else:
		_rested_charge_timer = 0.0

	# Continuous DoTs (Freezing, Poison, Burning)
	_dot_accumulator += delta
	if _dot_accumulator >= 1.0:
		_dot_accumulator = 0.0
		# Chill-driven freezing applies smooth per-frame ramp DPS in _tick_temperature().
		if has_effect(&"freezing") and _chill_managed_stage != 2:
			var f_dmg: DamageData = DamageData.create(3.0, DamageData.DamageType.FROST, 0.0, 0.0)
			health_component.take_damage(f_dmg, get_forsaken_resist_flags())
		if has_effect(&"poison") and not has_effect(&"poison_resist"):
			var p_dmg: DamageData = DamageData.create(4.0, DamageData.DamageType.POISON, 0.0, 0.0)
			health_component.take_damage(p_dmg, get_forsaken_resist_flags())
		if has_effect(&"burning"):
			var b_dmg: DamageData = DamageData.create(4.0, DamageData.DamageType.FIRE, 0.0, 0.0)
			health_component.take_damage(b_dmg, get_forsaken_resist_flags())


func _tick_forsaken_power(delta: float) -> void:
	if forsaken_active_remaining > 0.0:
		forsaken_active_remaining = maxf(0.0, forsaken_active_remaining - delta)
	if forsaken_cooldown_remaining > 0.0:
		forsaken_cooldown_remaining = maxf(0.0, forsaken_cooldown_remaining - delta)


func _tick_regeneration(delta: float) -> void:
	_rebuild_stat_stack()
	var hp_regen_mult: float = stat_stack.compute(&"hp_regen_mult", 1.0, 0.1)
	var stam_regen_mult: float = stat_stack.compute(&"stam_regen_mult", 1.0, 0.2)
	var eitr_regen_mult: float = stat_stack.compute(&"eitr_regen_mult", 1.0)

	if GameConfig.godmode:
		health_component.hp = health_component.max_hp
		stamina = max_stamina
		eitr = max_eitr
		return

	# Food HP regen per sec
	var food_hp_regen: float = 0.35
	for slot: FoodSlotState in food_slots:
		food_hp_regen += slot.regen_per_sec
	health_component.heal(food_hp_regen * hp_regen_mult * delta)

	if _stamina_pause_timer > 0.0:
		_stamina_pause_timer -= delta
	else:
		stamina = minf(max_stamina, stamina + 18.0 * stam_regen_mult * delta)

	if max_eitr > 0.0:
		if _eitr_pause_timer > 0.0:
			_eitr_pause_timer -= delta
		else:
			eitr = minf(max_eitr, eitr + 9.0 * eitr_regen_mult * delta)


func _rebuild_stat_stack() -> void:
	stat_stack.set_base(&"max_hp", _get_base_health())
	stat_stack.set_base(&"max_stamina", _get_base_stamina())
	stat_stack.set_base(&"max_eitr", BASE_EITR)
	stat_stack.set_base(&"hp_regen_mult", 1.0)
	stat_stack.set_base(&"stam_regen_mult", 1.0)
	stat_stack.set_base(&"eitr_regen_mult", 1.0)
	stat_stack.set_base(&"damage_mult", 1.0)
	stat_stack.set_base(&"sprint_jump_stamina_mult", 1.0)
	stat_stack.set_base(&"extra_carry_weight", 0.0)
	stat_stack.set_base(&"move_speed_mult", 1.0)

	stat_stack.remove_by_source(&"food")
	stat_stack.remove_by_source(&"status")
	stat_stack.remove_by_source(&"forsaken")
	stat_stack.remove_by_source(&"char_level")

	if character_level > 1:
		var lv_bonus: float = float(character_level - 1)
		stat_stack.add_modifier(StatModifier.create(&"max_hp", &"char_level", lv_bonus * HP_PER_LEVEL))
		stat_stack.add_modifier(StatModifier.create(&"max_stamina", &"char_level", lv_bonus * STAMINA_PER_LEVEL))
		stat_stack.add_modifier(StatModifier.create(&"extra_carry_weight", &"char_level", lv_bonus * CARRY_WEIGHT_PER_LEVEL))

	for slot: FoodSlotState in food_slots:
		var f_hp: float = slot.get_effective_health()
		var f_st: float = slot.get_effective_stamina()
		var f_ei: float = slot.get_effective_eitr()
		if f_hp != 0.0:
			stat_stack.add_modifier(StatModifier.create(&"max_hp", &"food", f_hp))
		if f_st != 0.0:
			stat_stack.add_modifier(StatModifier.create(&"max_stamina", &"food", f_st))
		if f_ei != 0.0:
			stat_stack.add_modifier(StatModifier.create(&"max_eitr", &"food", f_ei))

	if is_rested():
		stat_stack.add_modifier(StatModifier.create(&"hp_regen_mult", &"status", 0.50))
		stat_stack.add_modifier(StatModifier.create(&"stam_regen_mult", &"status", 1.00))
		stat_stack.add_modifier(StatModifier.create(&"eitr_regen_mult", &"status", 1.00))
	if has_effect(&"wet"):
		stat_stack.add_modifier(StatModifier.create(&"hp_regen_mult", &"status", -0.25))
		stat_stack.add_modifier(StatModifier.create(&"stam_regen_mult", &"status", -0.15))
	if has_effect(&"freezing") or _chill_managed_stage == 2:
		stat_stack.add_modifier(StatModifier.create(&"hp_regen_mult", &"status", -0.50))
		stat_stack.add_modifier(StatModifier.create(&"stam_regen_mult", &"status", -0.50))
	elif has_effect(&"cold") or _chill_managed_stage == 1:
		stat_stack.add_modifier(StatModifier.create(&"hp_regen_mult", &"status", -0.25))
		stat_stack.add_modifier(StatModifier.create(&"stam_regen_mult", &"status", -0.25))

	if is_forsaken_active(&"the_queen"):
		stat_stack.add_modifier(StatModifier.create(&"eitr_regen_mult", &"forsaken", 1.00))
	if is_forsaken_active(&"frost_sovereign"):
		stat_stack.add_modifier(StatModifier.create(&"damage_mult", &"forsaken", 0.0, 0.0, 1.25))
	if is_forsaken_active(&"eikthyr"):
		stat_stack.add_modifier(StatModifier.create(&"sprint_jump_stamina_mult", &"forsaken", 0.0, 0.0, 0.40))
	if is_forsaken_active(&"fader"):
		stat_stack.add_modifier(StatModifier.create(&"extra_carry_weight", &"forsaken", 300.0))
		stat_stack.add_modifier(StatModifier.create(&"move_speed_mult", &"forsaken", 0.0, 0.0, 1.10))


func _recompute_max_pools() -> void:
	_rebuild_stat_stack()
	if health_component != null:
		health_component.set_max_hp(stat_stack.compute(&"max_hp", _get_base_health()), false)
	max_stamina = stat_stack.compute(&"max_stamina", _get_base_stamina())
	stamina = minf(stamina, max_stamina)
	max_eitr = stat_stack.compute(&"max_eitr", BASE_EITR)
	eitr = minf(eitr, max_eitr)


func _emit_hud_update() -> void:
	if health_component == null:
		return
	EventBus.player_vitals_changed.emit(health_component.hp, health_component.max_hp, stamina, max_stamina, eitr, max_eitr)
	var food_payload: Array = []
	for slot: FoodSlotState in food_slots:
		food_payload.append({
			"id": slot.item_id,
			"name": slot.display_name,
			"remaining": slot.remaining_time,
			"total": slot.total_duration,
			"color": slot.icon_color,
			"blinking": slot.can_refresh(),
		})
	EventBus.player_foods_changed.emit(food_payload)
	EventBus.player_status_effects_changed.emit(active_effects.duplicate())
	EventBus.forsaken_power_updated.emit(equipped_forsaken_power, forsaken_active_remaining, forsaken_cooldown_remaining)
	_emit_level_if_changed()
	if temperature_system != null:
		EventBus.player_chill_changed.emit(temperature_system.chill_meter, temperature_system.current_stage)


func serialize() -> Dictionary:
	var foods_arr: Array = []
	for slot: FoodSlotState in food_slots:
		foods_arr.append(slot.serialize())
	return {
		"hp": health_component.hp if health_component != null else _get_base_health(),
		"stamina": stamina,
		"eitr": eitr,
		"foods": foods_arr,
		"equipped_forsaken": String(equipped_forsaken_power),
		"pvp": pvp_enabled,
		"char_level": character_level,
		"char_xp": character_xp,
	}


func deserialize(data: Dictionary) -> void:
	character_level = clampi(int(data.get("char_level", 1)), 1, MAX_CHARACTER_LEVEL)
	character_xp = maxi(0, int(data.get("char_xp", 0)))
	food_slots.clear()
	for f: Variant in data.get("foods", []):
		if f is Dictionary:
			var it: ItemData = ItemDatabase.get_item(StringName(f.get("item_id", "")))
			if it != null:
				var slot: FoodSlotState = FoodSlotState.from_item(it)
				slot.remaining_time = clampf(float(f.get("remaining_time", it.food_duration)), 1.0, it.food_duration)
				food_slots.append(slot)
	_recompute_max_pools()
	if health_component != null:
		health_component.hp = clampf(float(data.get("hp", health_component.max_hp)), 1.0, health_component.max_hp)
	stamina = clampf(float(data.get("stamina", max_stamina)), 0.0, max_stamina)
	eitr = clampf(float(data.get("eitr", 0.0)), 0.0, max_eitr)
	equipped_forsaken_power = StringName(data.get("equipped_forsaken", ""))
	pvp_enabled = bool(data.get("pvp", false))
	_emit_hud_update()
