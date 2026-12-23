class_name SkillComponent
extends Node
## Valheim's organic "learn by doing" Skill Progression System (Levels 0 to 100).
## Covers all 18 Weapon, Magic, Utility, and Movement skills + 5% death penalty (guarded by NoSkillDrain).

signal skill_leveled_up(skill_id: StringName, new_level: int)
signal skills_changed()

const MAX_LEVEL: int = 100
const SKILL_POINTS_PER_LEVEL: int = 3

const ALL_SKILLS: Array[StringName] = [
	&"swords", &"axes", &"clubs", &"knives", &"polearms", &"spears",
	&"bows", &"crossbows", &"unarmed", &"elemental_magic", &"blood_magic",
	&"running", &"jumping", &"sneaking", &"swimming", &"blocking",
	&"wood_cutting", &"pickaxes",
]

var levels: Dictionary = {} # StringName -> int (0..100)
var xp: Dictionary = {} # StringName -> float
var skill_points: int = 0


func _ready() -> void:
	for s: StringName in ALL_SKILLS:
		if not levels.has(s):
			levels[s] = 0
			xp[s] = 0.0


func get_level(skill_id: StringName) -> int:
	return int(levels.get(skill_id, 0))


func get_xp_for_next_level(current_level: int) -> float:
	return pow(float(current_level + 1), 1.5) * 0.5 + 1.0


func gain_xp(skill_id: StringName, base_amount: float, rested_active: bool = false) -> void:
	if not levels.has(skill_id):
		levels[skill_id] = 0
		xp[skill_id] = 0.0
	var cur_lvl: int = int(levels[skill_id])
	if cur_lvl >= MAX_LEVEL:
		return

	var mult: float = 1.5 if rested_active else 1.0 # Rested Buff: +50% Skill XP gain
	var cur_xp: float = float(xp[skill_id]) + base_amount * mult
	var needed: float = get_xp_for_next_level(cur_lvl)

	while cur_xp >= needed and cur_lvl < MAX_LEVEL:
		cur_xp -= needed
		cur_lvl += 1
		levels[skill_id] = cur_lvl
		needed = get_xp_for_next_level(cur_lvl)
		skill_leveled_up.emit(skill_id, cur_lvl)
		ProceduralAudio.play_sfx(&"skill_up", -8.0, 0.02)
		var sname: String = LocaleManager.tr_key_or("SKILL_" + String(skill_id).to_upper(), format_skill_name(skill_id))
		EventBus.notification_posted.emit(
			tr("NOTIFY_SKILL_UP_FMT") % [sname, cur_lvl],
			Color(0.98, 0.86, 0.35)
		)

	xp[skill_id] = cur_xp
	skills_changed.emit()


func add_skill_points(amount: int) -> void:
	if amount <= 0:
		return
	skill_points += amount
	skills_changed.emit()


func spend_skill_point(skill_id: StringName) -> bool:
	if skill_points < 1 or not ALL_SKILLS.has(skill_id):
		return false
	var cur_lvl: int = get_level(skill_id)
	if cur_lvl >= MAX_LEVEL:
		return false
	skill_points -= 1
	var new_lvl: int = cur_lvl + 1
	levels[skill_id] = new_lvl
	skill_leveled_up.emit(skill_id, new_lvl)
	ProceduralAudio.play_sfx(&"skill_up", -8.0, 0.02)
	var sname: String = LocaleManager.tr_key_or("SKILL_" + String(skill_id).to_upper(), format_skill_name(skill_id))
	EventBus.notification_posted.emit(tr("NOTIFY_SKILL_UP_FMT") % [sname, new_lvl], Color(0.98, 0.86, 0.35))
	skills_changed.emit()
	return true


func get_damage_multiplier(skill_id: StringName) -> float:
	# Scales from 1.0x at lvl 0 up to 2.0x at lvl 100 (+1% per level)
	var lvl: float = float(get_level(skill_id)) / 100.0
	return 1.0 + lvl * 1.0


func get_stamina_cost_multiplier(skill_id: StringName) -> float:
	# Reduces stamina/Eitr cost by up to -33% at level 100
	var lvl: float = float(get_level(skill_id)) / 100.0
	return 1.0 - lvl * 0.33


func get_block_armor_multiplier() -> float:
	# Blocking skill increases block armor value up to +75% at level 100
	var lvl: float = float(get_level(&"blocking")) / 100.0
	return 1.0 + lvl * 0.75


func get_sprint_speed_multiplier() -> float:
	var lvl: float = float(get_level(&"running")) / 100.0
	return 1.0 + lvl * 0.35


func get_jump_height_multiplier() -> float:
	var lvl: float = float(get_level(&"jumping")) / 100.0
	return 1.0 + lvl * 0.30


func get_swim_speed_multiplier() -> float:
	var lvl: float = float(get_level(&"swimming")) / 100.0
	return 1.0 + lvl * 0.40


func get_sneak_backstab_multiplier() -> float:
	var lvl: float = float(get_level(&"sneaking")) / 100.0
	return 2.5 + lvl * 1.0


func get_crossbow_reload_multiplier() -> float:
	var lvl: float = float(get_level(&"crossbows")) / 100.0
	return 1.0 + lvl * 0.50


func get_bow_draw_speed_multiplier() -> float:
	var lvl: float = float(get_level(&"bows")) / 100.0
	return 1.0 + lvl * 0.70


func get_skill_strength_text(skill_id: StringName) -> String:
	var lv: int = get_level(skill_id)
	match skill_id:
		&"blocking": return "+%d%% Block" % roundi((get_block_armor_multiplier() - 1.0) * 100.0)
		&"running": return "+%d%% Spd" % roundi((get_sprint_speed_multiplier() - 1.0) * 100.0)
		&"jumping": return "+%d%% Jump" % roundi((get_jump_height_multiplier() - 1.0) * 100.0)
		&"swimming": return "+%d%% Swim" % roundi((get_swim_speed_multiplier() - 1.0) * 100.0)
		&"sneaking": return "%.1fx Crit" % get_sneak_backstab_multiplier()
		&"bows": return "+%d%% Draw" % roundi((get_bow_draw_speed_multiplier() - 1.0) * 100.0)
		&"crossbows": return "+%d%% Rel" % roundi((get_crossbow_reload_multiplier() - 1.0) * 100.0)
		_: return "+%d%% Dmg" % lv


func apply_death_penalty(has_no_skill_drain: bool) -> void:
	if has_no_skill_drain:
		return
	for s: StringName in ALL_SKILLS:
		var lvl: int = int(levels.get(s, 0))
		if lvl > 0:
			var loss: int = maxi(1, int(floor(float(lvl) * 0.05)))
			levels[s] = maxi(0, lvl - loss)
			xp[s] = 0.0
	skills_changed.emit()


static func format_skill_name(skill_id: StringName) -> String:
	return String(skill_id).replace("_", " ").capitalize()


func serialize() -> Dictionary:
	var out_levels: Dictionary = {}
	var out_xp: Dictionary = {}
	for s: StringName in ALL_SKILLS:
		out_levels[String(s)] = int(levels.get(s, 0))
		out_xp[String(s)] = float(xp.get(s, 0.0))
	return {"levels": out_levels, "xp": out_xp, "skill_points": skill_points}


func deserialize(data: Dictionary) -> void:
	var in_l: Dictionary = data.get("levels", {})
	var in_x: Dictionary = data.get("xp", {})
	for s: StringName in ALL_SKILLS:
		var k: String = String(s)
		levels[s] = clampi(int(in_l.get(k, 0)), 0, MAX_LEVEL)
		xp[s] = maxf(0.0, float(in_x.get(k, 0.0)))
	skill_points = maxi(0, int(data.get("skill_points", 0)))
	skills_changed.emit()
