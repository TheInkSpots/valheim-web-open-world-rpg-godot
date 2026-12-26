class_name BossController
extends EnemyBase
## Controller for all Eight Forsaken Bosses (Eikthyr -> The Frost Sovereign).
## Emits Boss HUD updates, executes elemental special attacks in Phase 2 (<50% HP),
## and drops both the Biome Progression Key Item and the Boss Trophy on defeat.

var boss_data: BossData
var _special_cooldown: float = 4.5


func configure_boss(boss_id: StringName) -> void:
	boss_data = ItemDatabase.get_boss(boss_id)
	if boss_data == null:
		return

	archetype_id = boss_id
	display_name = boss_data.display_name
	move_speed = 5.4
	detect_range = 42.0
	attack_range = 4.0
	attack_damage = boss_data.attack_damage
	attack_damage_type = boss_data.damage_type
	attack_cooldown = 1.9
	body_scale = boss_data.scale_multiplier
	body_color = boss_data.accent_color
	loot_table = [
		{"id": boss_data.key_drop_item_id, "min": 3 if boss_id == &"eikthyr" else 1, "max": 3 if boss_id == &"eikthyr" else 1, "chance": 1.0},
		{"id": boss_data.trophy_item_id, "min": 1, "max": 1, "chance": 1.0},
	]

	health = HealthComponent.new()
	health.name = "HealthComponent"
	health.max_hp = boss_data.max_hp
	health.hp = boss_data.max_hp
	health.stagger_threshold = boss_data.max_hp * 0.45
	health.weak_types = boss_data.weak_type
	health.resist_types = boss_data.resist_type
	add_child(health)
	health.died.connect(_on_died)
	health.health_changed.connect(_on_boss_health_changed)
	health.staggered.connect(_on_staggered)


func _ready() -> void:
	super._ready()
	if boss_data != null:
		EventBus.boss_encounter_updated.emit("%s — %s" % [boss_data.display_name, boss_data.title], health.hp, health.max_hp, true)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if is_network_puppet:
		return
	if state == AIState.DEAD or target_player == null or not is_instance_valid(target_player) or boss_data == null:
		return
	_special_cooldown -= delta
	if _special_cooldown <= 0.0:
		if not has_line_of_sight(target_player) or absf(target_player.global_position.y - global_position.y) > maxf(4.5, 2.2 * body_scale):
			_special_cooldown = 0.5
			return
		var phase_2: bool = health.hp <= health.max_hp * 0.5
		_special_cooldown = 4.0 if phase_2 else 6.5
		_cast_boss_special(target_player, phase_2)


func apply_network_state(d: Dictionary) -> void:
	super.apply_network_state(d)
	if boss_data != null and health != null:
		EventBus.boss_encounter_updated.emit("%s — %s" % [boss_data.display_name, boss_data.title], health.hp, health.max_hp, health.hp > 0.0)


func _cast_boss_special(target: Node3D, phase_2: bool) -> void:
	var dir: Vector3 = (target.global_position + Vector3(0.0, 1.0, 0.0) - (global_position + Vector3(0.0, 2.0, 0.0))).normalized()
	var dmg_amt: float = attack_damage * (1.35 if phase_2 else 1.0)
	var dmg: DamageData = DamageData.create(dmg_amt, boss_data.damage_type, dmg_amt * 0.9, 6.0, dir, false)
	var vel: Vector3 = dir * 22.0
	var spawn_p: Vector3 = global_position + Vector3(0.0, 2.2, 0.0) + dir * 1.4
	ProjectilePool.spawn(get_tree().current_scene, spawn_p, vel, 0.2, dmg, self, boss_data.accent_color, 3.2)
	ProceduralAudio.play_sfx_3d(&"boss_horn", global_position, -6.0)
	if NetworkManager.is_multiplayer_active:
		NetworkManager.broadcast_enemy_event(&"boss_special", {
			"id": net_id,
			"pos": [spawn_p.x, spawn_p.y, spawn_p.z],
			"vel": [vel.x, vel.y, vel.z],
			"dmg": NetworkManager.pack_damage_data(dmg),
			"col": [boss_data.accent_color.r, boss_data.accent_color.g, boss_data.accent_color.b],
			"aoe": 3.2,
		}, global_position)


func _on_boss_health_changed(cur_hp: float, m_hp: float) -> void:
	_on_health_changed(cur_hp, m_hp)
	if boss_data != null:
		EventBus.boss_encounter_updated.emit("%s — %s" % [boss_data.display_name, boss_data.title], cur_hp, m_hp, cur_hp > 0.0)


func get_xp_reward() -> int:
	if boss_data == null:
		return super.get_xp_reward()
	return roundi(300.0 + boss_data.max_hp * 0.22 + boss_data.attack_damage * 5.0 + float(boss_data.order_index) * 150.0)


func _on_died(killer: DamageData) -> void:
	if boss_data != null:
		SaveManager.mark_boss_defeated(boss_data.id)
		EventBus.task_event_triggered.emit(&"boss_defeated", boss_data.id, 1)
		if not is_network_puppet:
			var xp_amt: int = get_xp_reward()
			if _damage_peers.is_empty():
				var fallback_peer: int = _last_attacker_peer_id if _last_attacker_peer_id > 0 else (maxi(1, killer.attacker_peer_id) if killer != null else 1)
				NetworkManager.grant_xp_to_peer(fallback_peer, xp_amt, boss_data.display_name)
			else:
				for pid_var: Variant in _damage_peers.keys():
					NetworkManager.grant_xp_to_peer(int(pid_var), xp_amt, boss_data.display_name)
			if NetworkManager.is_multiplayer_active:
				NetworkManager.broadcast_world_delta(&"defeat_boss", {"boss_id": String(boss_data.id)})
		EventBus.boss_encounter_updated.emit(boss_data.display_name, 0.0, health.max_hp, false)
		EventBus.notification_posted.emit(
			"%s VANQUISHED! Bring the %s Trophy to the Sacrificial Stones!" % [boss_data.display_name.to_upper(), boss_data.display_name],
			Color(1.0, 0.88, 0.35)
		)
	super._on_died(killer)
