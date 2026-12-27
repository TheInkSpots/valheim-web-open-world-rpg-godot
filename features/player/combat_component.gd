class_name CombatComponent
extends Node
## Valheim tactile action combat:
## - 3-hit melee combo (3rd hit = 2x damage) & specialized secondary attacks (Middle-click)
## - Bow charge-to-aim with gravity arc, Crossbow flat bolt, Elemental & Blood Magic staves
## - Blocking + 0.25-second Parry window (multiplies Block Armor by parry_bonus & staggers attacker)
## - Consensual PvP enforcement (both attacker and target must have pvp_enabled == true)

const PARRY_WINDOW_SECONDS: float = 0.25
const COMBO_RESET_SECONDS: float = 1.35

signal attack_performed(combo_step: int, is_secondary: bool, weapon_name: StringName)
signal parry_succeeded(attacker: Node)
signal bow_charge_changed(charge_ratio: float, active: bool)

var owner_body: CharacterBody3D
var stats: SurvivalStatsComponent
var skills: SkillComponent
var inventory: InventoryComponent
var health: HealthComponent

var is_blocking: bool = false
var last_attacked_enemy: Node3D = null
var last_attacked_time: float = -100.0
var _block_started_at: float = -10.0
var _combo_step: int = 0
var _combo_timer: float = 0.0
var _attack_cooldown: float = 0.0
var _bow_charging: bool = false
var _bow_charge: float = 0.0


func initialize(p_owner: CharacterBody3D, p_stats: SurvivalStatsComponent, p_skills: SkillComponent, p_inv: InventoryComponent, p_health: HealthComponent) -> void:
	owner_body = p_owner
	stats = p_stats
	skills = p_skills
	inventory = p_inv
	health = p_health


func _physics_process(delta: float) -> void:
	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	if _combo_timer > 0.0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_combo_step = 0

	if _bow_charging:
		var active_w: ItemData = inventory.get_equipped_weapon_data() if inventory != null else null
		if active_w == null or active_w.category != ItemData.Category.BOW:
			_bow_charging = false
			_bow_charge = 0.0
			bow_charge_changed.emit(0.0, false)
			return
		var draw_speed: float = skills.get_bow_draw_speed_multiplier() if skills != null else 1.0
		_bow_charge = minf(1.0, _bow_charge + delta * 0.85 * draw_speed)
		if stats != null and not stats.drain_stamina_continuous(8.0 * skills.get_stamina_cost_multiplier(&"bows"), delta):
			if owner_body is PlayerController:
				var pc: PlayerController = owner_body as PlayerController
				release_bow_shot(-pc.camera.global_transform.basis.z, pc.camera.global_position)
			else:
				release_bow_shot(Vector3.FORWARD)
		else:
			bow_charge_changed.emit(_bow_charge, true)


func is_bow_charging() -> bool:
	return _bow_charging


func get_bow_charge() -> float:
	return _bow_charge


func cancel_bow_charge() -> void:
	if not _bow_charging and _bow_charge == 0.0:
		return
	_bow_charging = false
	_bow_charge = 0.0
	bow_charge_changed.emit(0.0, false)


func set_blocking(active: bool) -> void:
	if active and not is_blocking:
		_block_started_at = Time.get_ticks_msec() * 0.001
	is_blocking = active


func is_in_parry_window() -> bool:
	if not is_blocking:
		return false
	var now: float = Time.get_ticks_msec() * 0.001
	return (now - _block_started_at) <= PARRY_WINDOW_SECONDS


func begin_primary_action(aim_origin: Vector3, aim_dir: Vector3) -> void:
	if _attack_cooldown > 0.0 or health.is_dead:
		return
	var weapon: ItemData = inventory.get_equipped_weapon_data()
	if weapon != null and weapon.is_hammer:
		return # Hammer left-click is handled by BuildSystem
	if weapon != null and not inventory.is_equipped_weapon_usable():
		EventBus.notification_posted.emit("%s broken! Repair it for free at a Crafting Station." % weapon.display_name, Color(0.95, 0.42, 0.25))
		return

	if weapon != null and weapon.category == ItemData.Category.BOW:
		if _find_available_arrow_id() == &"":
			EventBus.notification_posted.emit("Out of Arrows!", Color(0.95, 0.45, 0.25))
			return
		_bow_charging = true
		_bow_charge = 0.05
		bow_charge_changed.emit(_bow_charge, true)
		return

	if weapon != null and weapon.category == ItemData.Category.CROSSBOW:
		_fire_crossbow(weapon, aim_origin, aim_dir)
		return

	if weapon != null and weapon.category in [ItemData.Category.STAFF_ELEMENTAL, ItemData.Category.STAFF_BLOOD]:
		_cast_staff(weapon, aim_origin, aim_dir)
		return

	_perform_melee_attack(weapon, aim_origin, aim_dir, false)


func release_bow_shot(aim_dir: Vector3, aim_origin: Vector3 = Vector3.ZERO) -> void:
	if not _bow_charging:
		return
	_bow_charging = false
	bow_charge_changed.emit(0.0, false)

	var weapon: ItemData = inventory.get_equipped_weapon_data()
	if weapon == null or weapon.category != ItemData.Category.BOW:
		return
	var arrow_id: StringName = _find_available_arrow_id()
	if arrow_id == &"" or not inventory.remove_item(arrow_id, 1):
		return

	var bow_speed: float = lerpf(30.0, 76.0, _bow_charge)
	var bow_grav: float = 0.35
	var launch: Dictionary = _resolve_projectile_launch(aim_origin, aim_dir, 180.0, bow_speed, bow_grav, clampf(_bow_charge, 0.4, 1.0))
	var launch_dir: Vector3 = launch["dir"]
	var spawn_pos: Vector3 = launch["pos"]
	var charge_factor: float = clampf(0.35 + _bow_charge * 0.95, 0.35, 1.3)
	var skill_mult: float = skills.get_damage_multiplier(&"bows")
	var dmg_amt: float = weapon.damage * charge_factor * skill_mult * stats.get_damage_bonus_multiplier()
	var dmg: DamageData = DamageData.create(dmg_amt, weapon.damage_type, dmg_amt * 0.65, 3.0, launch_dir, true)
	dmg.tool_tier = weapon.tier
	dmg.is_ranged = true

	var arrow_color: Color = get_arrow_color(arrow_id)
	var proj_vel: Vector3 = launch_dir * bow_speed
	var proj: Projectile = ProjectilePool.spawn(get_tree().current_scene, spawn_pos, proj_vel, bow_grav, dmg, owner_body, arrow_color, 0.0, false, 7.0)
	_sync_spawned_projectile(proj, spawn_pos, proj_vel, bow_grav, arrow_color, 0.0)

	skills.gain_xp(&"bows", 1.2, stats.is_rested())
	ProceduralAudio.play_sfx(&"bow_shoot", -6.0)
	_attack_cooldown = 0.45
	attack_performed.emit(1, false, weapon.id)


func _find_available_arrow_id() -> StringName:
	if inventory == null:
		return &""
	if inventory.equipped_ammo != &"" and inventory.has_item(inventory.equipped_ammo, 1):
		return inventory.equipped_ammo
	for aid: StringName in [&"frost_arrow", &"flint_arrow", &"wood_arrow"]:
		if inventory.has_item(aid, 1):
			return aid
	return &""


static func get_arrow_color(arrow_id: StringName) -> Color:
	if arrow_id == &"frost_arrow":
		return Color(0.42, 0.88, 1.0)
	if arrow_id == &"flint_arrow":
		return Color(0.92, 0.94, 0.86)
	return Color(1.0, 0.78, 0.36)


func perform_secondary_attack(aim_origin: Vector3, aim_dir: Vector3) -> void:
	if _attack_cooldown > 0.0 or health.is_dead:
		return
	var weapon: ItemData = inventory.get_equipped_weapon_data()
	if weapon == null or weapon.is_hammer:
		return

	# Spear secondary: throw spear projectile!
	if weapon.skill_id == &"spears":
		var stam_cost: float = weapon.stamina_cost * 1.4 * skills.get_stamina_cost_multiplier(&"spears")
		if not stats.consume_stamina(stam_cost):
			return
		var launch: Dictionary = _resolve_projectile_launch(aim_origin, aim_dir)
		var launch_dir: Vector3 = launch["dir"]
		var dmg_amt: float = weapon.damage * 1.65 * skills.get_damage_multiplier(&"spears") * stats.get_damage_bonus_multiplier()
		var dmg: DamageData = DamageData.create(dmg_amt, DamageData.DamageType.PIERCE, dmg_amt * 1.2, 5.0, launch_dir, true)
		dmg.is_ranged = true
		var sp_pos: Vector3 = launch["pos"] as Vector3
		var sp_vel: Vector3 = launch_dir * 30.0
		var sp_col: Color = Color(0.84, 0.82, 0.76)
		var sp_proj: Projectile = ProjectilePool.spawn(get_tree().current_scene, sp_pos, sp_vel, 0.85, dmg, owner_body, sp_col)
		_sync_spawned_projectile(sp_proj, sp_pos, sp_vel, 0.85, sp_col, 0.0)
		skills.gain_xp(&"spears", 1.5, stats.is_rested())
		ProceduralAudio.play_sfx(&"swing", -5.0)
		_attack_cooldown = 0.75
		attack_performed.emit(3, true, weapon.id)
		return

	_perform_melee_attack(weapon, aim_origin, aim_dir, true)


func _fire_crossbow(weapon: ItemData, aim_origin: Vector3, aim_dir: Vector3) -> void:
	var stam_cost: float = weapon.stamina_cost * skills.get_stamina_cost_multiplier(&"crossbows")
	if not stats.consume_stamina(stam_cost):
		return
	var launch: Dictionary = _resolve_projectile_launch(aim_origin, aim_dir)
	var launch_dir: Vector3 = launch["dir"]
	var dmg_amt: float = weapon.damage * skills.get_damage_multiplier(&"crossbows") * stats.get_damage_bonus_multiplier()
	var dmg: DamageData = DamageData.create(dmg_amt, DamageData.DamageType.PIERCE, dmg_amt * 1.3, 8.0, launch_dir, true)
	dmg.is_ranged = true
	var cb_pos: Vector3 = launch["pos"] as Vector3
	var cb_vel: Vector3 = launch_dir * 58.0
	var cb_col: Color = Color(0.92, 0.90, 0.82)
	var cb_proj: Projectile = ProjectilePool.spawn(get_tree().current_scene, cb_pos, cb_vel, 0.12, dmg, owner_body, cb_col)
	_sync_spawned_projectile(cb_proj, cb_pos, cb_vel, 0.12, cb_col, 0.0)
	skills.gain_xp(&"crossbows", 1.6, stats.is_rested())
	ProceduralAudio.play_sfx(&"bow_shoot", -4.0)
	_attack_cooldown = 1.65 / maxf(0.5, skills.get_crossbow_reload_multiplier())
	attack_performed.emit(1, false, weapon.id)


func _cast_staff(weapon: ItemData, aim_origin: Vector3, aim_dir: Vector3) -> void:
	if weapon.id == &"dead_raiser":
		var summoned: SummonedSkeleton = DeadRaiserStaff.cast_summon(owner_body, stats, skills, health)
		if summoned != null:
			_attack_cooldown = 1.25
			attack_performed.emit(1, false, weapon.id)
		return

	var skill_id: StringName = weapon.skill_id
	var eitr_cost: float = weapon.eitr_cost * skills.get_stamina_cost_multiplier(skill_id)
	if not stats.consume_eitr(eitr_cost):
		EventBus.notification_posted.emit("Not enough Eitr! Eat Mistlands Eitr food (e.g. Seeker Aspic).", Color(0.75, 0.35, 0.95))
		return

	if weapon.category == ItemData.Category.STAFF_BLOOD:
		# Blood Magic Protective Bubble — wraps caster AND all "shieldable_allies" within 12m!
		var shield_amt: float = 200.0 * skills.get_damage_multiplier(&"blood_magic")
		health.blood_shield_hp = shield_amt
		var shielded_allies: int = 0
		for ally: Node in owner_body.get_tree().get_nodes_in_group(&"shieldable_allies"):
			if ally is Node3D and is_instance_valid(ally) and (ally as Node3D).global_position.distance_to(owner_body.global_position) <= 12.0:
				if ally.has_method(&"apply_protection_bubble"):
					ally.call(&"apply_protection_bubble", shield_amt, 120.0)
					shielded_allies += 1
		skills.gain_xp(&"blood_magic", 2.0, stats.is_rested())
		ProceduralAudio.play_sfx(&"magic_cast", -5.0)
		var extra_txt: String = " (+%d allies)" % shielded_allies if shielded_allies > 0 else ""
		EventBus.notification_posted.emit("Blood Bubble active (+%d Shield HP)%s!" % [int(shield_amt), extra_txt], Color(0.92, 0.25, 0.45))
		_attack_cooldown = 1.1
		attack_performed.emit(1, false, weapon.id)
		return

	var is_fire: bool = (weapon.damage_type & DamageData.DamageType.FIRE) != 0
	var launch: Dictionary = _resolve_projectile_launch(aim_origin, aim_dir)
	var launch_dir: Vector3 = launch["dir"]
	var dmg_amt: float = weapon.damage * skills.get_damage_multiplier(&"elemental_magic") * stats.get_damage_bonus_multiplier()
	var dmg: DamageData = DamageData.create(dmg_amt, weapon.damage_type, dmg_amt * 0.8, 5.5, launch_dir, true)
	dmg.is_ranged = true
	var st_pos: Vector3 = launch["pos"] as Vector3
	var st_vel: Vector3 = launch_dir * (28.0 if is_fire else 36.0)
	var st_grav: float = 0.45 if is_fire else 0.1
	var st_col: Color = Color(1.0, 0.40, 0.14) if is_fire else Color(0.45, 0.88, 1.0)
	var st_aoe: float = 3.8 if is_fire else 0.0
	var st_proj: Projectile = ProjectilePool.spawn(
		get_tree().current_scene,
		st_pos,
		st_vel,
		st_grav,
		dmg,
		owner_body,
		st_col,
		st_aoe
	)
	_sync_spawned_projectile(st_proj, st_pos, st_vel, st_grav, st_col, st_aoe)
	skills.gain_xp(&"elemental_magic", 1.5, stats.is_rested())
	ProceduralAudio.play_sfx(&"magic_cast", -6.0)
	_attack_cooldown = 0.9 / maxf(0.4, weapon.attack_speed)
	attack_performed.emit(1, false, weapon.id)


func _sync_spawned_projectile(proj: Projectile, origin: Vector3, vel: Vector3, grav: float, col: Color, aoe: float) -> void:
	if proj == null or not NetworkManager.is_multiplayer_active:
		return
	proj.net_proj_id = NetworkManager.allocate_local_projectile_id()
	NetworkManager.broadcast_projectile_spawn(proj.net_proj_id, origin, vel, grav, col, aoe)


func _resolve_projectile_launch(aim_origin: Vector3, aim_dir: Vector3, max_range: float = 180.0, proj_speed: float = 0.0, grav_scale: float = 0.0, comp_weight: float = 0.0) -> Dictionary:
	var dir_n: Vector3 = aim_dir.normalized()
	var spawn_origin: Vector3 = owner_body.global_position + Vector3(0.0, 1.55, 0.0)
	var target_pos: Vector3 = spawn_origin + dir_n * max_range
	if aim_origin != Vector3.ZERO:
		var space: PhysicsDirectSpaceState3D = owner_body.get_world_3d().direct_space_state
		var cam_to_player: float = maxf(0.0, (spawn_origin - aim_origin).dot(dir_n))
		var ray_start: Vector3 = aim_origin + dir_n * (cam_to_player + 0.45)
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_start, aim_origin + dir_n * max_range, 1 | 2 | 4 | 8)
		ray.exclude = [owner_body.get_rid()]
		var hit: Dictionary = space.intersect_ray(ray)
		target_pos = hit["position"] if not hit.is_empty() else (aim_origin + dir_n * max_range)
	if proj_speed > 0.1 and grav_scale > 0.0 and comp_weight > 0.0:
		var dist: float = clampf(spawn_origin.distance_to(target_pos), 4.0, 140.0)
		var t_flight: float = dist / proj_speed
		target_pos.y += minf(0.5 * 16.0 * grav_scale * t_flight * t_flight * comp_weight, dist * 0.18)
	var launch_dir: Vector3 = (target_pos - spawn_origin).normalized()
	if launch_dir.length_squared() < 0.01:
		launch_dir = dir_n
	return {"pos": spawn_origin + launch_dir * 0.85, "dir": launch_dir}


func _perform_melee_attack(weapon: ItemData, _aim_origin: Vector3, aim_dir: Vector3, is_secondary: bool) -> void:
	var skill_id: StringName = weapon.skill_id if weapon != null else &"unarmed"
	var base_stam: float = weapon.stamina_cost if weapon != null else 5.0
	var base_dmg: float = weapon.damage if weapon != null else 8.0
	var dmg_type: int = weapon.damage_type if weapon != null else DamageData.DamageType.BLUNT
	var reach: float = weapon.attack_range if weapon != null else 2.2
	var speed: float = weapon.attack_speed if weapon != null else 1.2

	var stam_mult: float = 1.6 if is_secondary else 1.0
	var stam_cost: float = base_stam * stam_mult * skills.get_stamina_cost_multiplier(skill_id)
	if not stats.consume_stamina(stam_cost):
		return

	if is_secondary:
		_combo_step = 0
	else:
		_combo_step = (_combo_step % 3) + 1
		_combo_timer = COMBO_RESET_SECONDS

	# 3rd hit of primary combo deals 2x damage; secondary deals 2.2x cleave/thrust
	var combo_mult: float = 2.2 if is_secondary else (2.0 if _combo_step == 3 else 1.0)
	var skill_mult: float = skills.get_damage_multiplier(skill_id)
	var q_mult: float = inventory.get_equipped_weapon_quality_mult()
	var final_dmg: float = base_dmg * combo_mult * skill_mult * q_mult * stats.get_damage_bonus_multiplier() * GameConfig.player_damage_multiplier

	var is_chop: bool = weapon != null and weapon.is_chop_tool
	var is_pick: bool = weapon != null and weapon.is_pickaxe_tool
	if is_chop and stats.is_forsaken_active(&"the_elder"):
		final_dmg *= 1.60
	if is_pick and stats.is_forsaken_active(&"the_queen"):
		final_dmg *= 1.50

	var dmg_data: DamageData = DamageData.create(final_dmg, dmg_type, final_dmg * (1.4 if is_secondary else 0.9), 4.5 if is_secondary else 2.6, aim_dir, true)
	dmg_data.is_chop = is_chop
	dmg_data.is_pickaxe = is_pick
	dmg_data.tool_tier = weapon.tier if weapon != null else 0
	dmg_data.source_name = weapon.id if weapon != null else &"unarmed"

	# Sweep in front of the player body (not the pulled-back SpringArm camera)
	var space: PhysicsDirectSpaceState3D = owner_body.get_world_3d().direct_space_state
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = 1.65 if (weapon != null and weapon.category == ItemData.Category.WEAPON_2H) or is_secondary else 1.35
	query.shape = sphere
	var chest_pos: Vector3 = owner_body.global_position + Vector3(0.0, 1.15, 0.0)
	var forward: Vector3 = aim_dir.normalized()
	var hit_center: Vector3 = chest_pos + forward * (reach * 0.65)
	query.transform = Transform3D(Basis.IDENTITY, hit_center)
	query.collision_mask = 1 | 2 | 4 | 8 | 16 # Terrain/Trees, Building, Player, Enemy, Interactables
	query.exclude = [owner_body.get_rid()]

	var results: Array[Dictionary] = space.intersect_shape(query, 16)
	var hit_nodes: Dictionary = {}
	var hit_any_enemy: bool = false
	var hit_any_resource: bool = false
	var hit_crit: bool = false
	var hit_enemies: Array[EnemyBase] = []
	var player_sneaking: bool = bool(owner_body.get(&"is_sneaking"))

	for res: Dictionary in results:
		var col: Object = res.get("collider")
		if col == null or hit_nodes.has(col.get_instance_id()):
			continue
		hit_nodes[col.get_instance_id()] = true

		# Consensual PvP gate
		if col.is_in_group(&"players") and col != owner_body:
			if not stats.pvp_enabled:
				continue
			if col is RemoteVikingAvatar:
				if not (col as RemoteVikingAvatar).pvp_enabled:
					continue
			else:
				var target_stats: Node = (col as Node).get_node_or_null("SurvivalStatsComponent")
				if target_stats == null or not bool(target_stats.get(&"pvp_enabled")):
					continue

		if col.has_method(&"receive_damage"):
			var applied_dmg: DamageData = dmg_data
			if player_sneaking and col is EnemyBase and (col as EnemyBase).state in [EnemyBase.AIState.IDLE, EnemyBase.AIState.PATROL]:
				var bs_mult: float = skills.get_sneak_backstab_multiplier() if skills != null else 2.5
				applied_dmg = DamageData.create(final_dmg * bs_mult, dmg_type, dmg_data.stagger_damage * 2.0, dmg_data.knockback_force, forward, true)
				applied_dmg.is_crit = true
				applied_dmg.source_name = dmg_data.source_name
			col.call(&"receive_damage", applied_dmg, owner_body)
			if col is EnemyBase:
				var eb: EnemyBase = col as EnemyBase
				last_attacked_enemy = eb
				last_attacked_time = Time.get_ticks_msec() * 0.001
				hit_enemies.append(eb)
				if applied_dmg.is_crit or (eb.health != null and eb.health.is_staggered()):
					hit_crit = true
			hit_any_enemy = true
		elif col.has_method(&"take_damage"):
			var res_dmg: DamageData = dmg_data
			if is_chop:
				res_dmg = DamageData.create(final_dmg * skills.get_damage_multiplier(&"wood_cutting"), dmg_type, dmg_data.stagger_damage, dmg_data.knockback_force, forward, true)
				res_dmg.is_chop = true
				res_dmg.tool_tier = dmg_data.tool_tier
			elif is_pick:
				res_dmg = DamageData.create(final_dmg * skills.get_damage_multiplier(&"pickaxes"), dmg_type, dmg_data.stagger_damage, dmg_data.knockback_force, forward, true)
				res_dmg.is_pickaxe = true
				res_dmg.tool_tier = dmg_data.tool_tier
			var dealt: float = float(col.call(&"take_damage", res_dmg))
			if dealt > 0.0:
				hit_any_resource = true

	if is_pick and not hit_any_enemy and not hit_any_resource:
		var terrain_chunk: TerrainChunk = null
		var terrain_hit_pos: Vector3 = hit_center
		var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			chest_pos,
			chest_pos + forward * (reach + 1.35),
			1 # Layer 1: Terrain
		)
		rq.exclude = [owner_body.get_rid()]
		var rhit: Dictionary = space.intersect_ray(rq)
		if not rhit.is_empty():
			var rcol: Object = rhit.get("collider")
			if rcol is Node and (rcol as Node).get_parent() is TerrainChunk:
				terrain_chunk = (rcol as Node).get_parent() as TerrainChunk
				terrain_hit_pos = rhit["position"] as Vector3
		if terrain_chunk == null:
			for res: Dictionary in results:
				var col_t: Object = res.get("collider")
				if col_t is Node and (col_t as Node).get_parent() is TerrainChunk:
					terrain_chunk = (col_t as Node).get_parent() as TerrainChunk
					break
		if terrain_chunk != null:
			var mine_dmg: DamageData = DamageData.create(final_dmg * skills.get_damage_multiplier(&"pickaxes"), dmg_type, dmg_data.stagger_damage, dmg_data.knockback_force, forward, true)
			mine_dmg.is_pickaxe = true
			mine_dmg.tool_tier = dmg_data.tool_tier
			if terrain_chunk.mine_terrain_rock(terrain_hit_pos, mine_dmg, owner_body) > 0.0:
				hit_any_resource = true

	if hit_any_enemy:
		skills.gain_xp(skill_id, 1.5, stats.is_rested())
		inventory.damage_equipped_weapon(1.5)
		ProceduralAudio.play_sfx(&"hit_flesh", -6.0)
		var heavy_hit: bool = is_secondary or _combo_step == 3 or hit_crit
		var stop_dur: float = 0.075 if heavy_hit else 0.045
		var stop_scale: float = 0.04 if heavy_hit else 0.06
		if owner_body is PlayerController:
			(owner_body as PlayerController).trigger_hit_stop(stop_dur, stop_scale)
		for eb: EnemyBase in hit_enemies:
			if is_instance_valid(eb) and eb._visual_adapter != null:
				eb._visual_adapter.trigger_hitstop(stop_dur)
	elif hit_any_resource:
		inventory.damage_equipped_weapon(2.0)
		if is_chop:
			skills.gain_xp(&"wood_cutting", 1.4, stats.is_rested())
		elif is_pick:
			skills.gain_xp(&"pickaxes", 1.4, stats.is_rested())
	else:
		ProceduralAudio.play_sfx(&"swing", -10.0)

	_attack_cooldown = (0.58 if is_secondary else 0.42) / maxf(0.4, speed)
	attack_performed.emit(_combo_step, is_secondary, dmg_data.source_name)


func process_incoming_attack(data: DamageData, attacker: Node) -> float:
	if health == null or health.is_dead:
		return 0.0

	if is_blocking:
		inventory.damage_equipped_shield(1.5)
		var shield: ItemData = inventory.get_equipped_shield_data()
		var weapon: ItemData = inventory.get_equipped_weapon_data()
		var base_block: float = shield.block_armor if shield != null else (weapon.damage * 0.45 if weapon != null else 8.0)
		var parry_mult: float = shield.parry_bonus if shield != null else 1.5
		var block_armor: float = base_block * skills.get_block_armor_multiplier()

		if is_in_parry_window():
			var parry_power: float = block_armor * parry_mult
			if data.amount <= parry_power:
				# Perfect Parry! Zero damage, stagger attacker for 1.5s -> 2x crit!
				stats.consume_stamina(8.0)
				skills.gain_xp(&"blocking", 2.5, stats.is_rested())
				ProceduralAudio.play_sfx(&"parry_clang", -4.0, 0.03)
				DamagePopup3D.spawn(get_tree().current_scene, owner_body.global_position, "PARRY!", &"parry")
				if attacker != null and attacker.has_method(&"on_parried"):
					attacker.call(&"on_parried", 1.5)
				if owner_body is PlayerController and (owner_body as PlayerController).visual_adapter != null:
					(owner_body as PlayerController).visual_adapter.trigger_hitstop(0.065)
				parry_succeeded.emit(attacker)
				return 0.0

		# Standard Block
		var blocked_excess: float = maxf(0.0, data.amount - block_armor)
		stats.consume_stamina(12.0)
		skills.gain_xp(&"blocking", 1.2, stats.is_rested())
		ProceduralAudio.play_sfx(&"block_thud", -6.0)
		if blocked_excess <= 0.01:
			return 0.0
		var reduced: DamageData = DamageData.create(blocked_excess, data.damage_type, blocked_excess * 1.4, data.knockback_force * 0.5, data.knockback_direction)
		return health.take_damage(reduced, stats.get_forsaken_resist_flags())

	return health.take_damage(data, stats.get_forsaken_resist_flags())
