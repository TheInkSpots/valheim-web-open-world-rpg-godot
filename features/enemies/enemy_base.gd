class_name EnemyBase
extends CharacterBody3D
## Modular Valheim enemy with FSM (IDLE, PATROL, CHASE, ATTACK, STAGGERED, DEAD),
## starred night variants (0-2 stars), damage-type weaknesses/resistances,
## parry stagger handling, floating HP bar, and loot drops.

enum AIState {
	IDLE,
	PATROL,
	CHASE,
	ATTACK,
	STAGGERED,
	DEAD,
}

var archetype_id: StringName = &"greyling"
var display_name: String = "Greyling"
var star_level: int = 0 # 0, 1, or 2 stars (night spawns)
var net_id: int = 0
var is_network_puppet: bool = false
var move_speed: float = 4.2
var detect_range: float = 16.0
var attack_range: float = 2.3
var attack_damage: float = 9.0
var attack_damage_type: int = DamageData.DamageType.BLUNT
var attack_cooldown: float = 1.6
var body_scale: float = 1.0
var body_color: Color = Color(0.32, 0.36, 0.28)
var is_passive: bool = false
var loot_table: Array[Dictionary] = [] # [{"id": StringName, "min": int, "max": int, "chance": float}]

var health: HealthComponent
var state: AIState = AIState.IDLE
var target_player: Node3D = null
var tameable: TameableComponent = null
var rider: Node3D = null

static var _hp_bar_shader: Shader = null
static var _hp_bar_quad: QuadMesh = null

var _state_timer: float = 0.0
var _attack_timer: float = 0.0
var _patrol_target: Vector3 = Vector3.ZERO
var _home_pos: Vector3 = Vector3.ZERO
var _hp_label: Label3D
var _hp_bar_mesh: MeshInstance3D = null
var _hp_bar_mat: ShaderMaterial = null
var _visual_root: Node3D
var _visual_adapter: VisualRigAdapter = null
var _net_target_pos: Vector3 = Vector3.ZERO
var _net_target_yaw: float = 0.0
var _net_vel: Vector3 = Vector3.ZERO
var _net_has_state: bool = false
var _stomp_cooldown: float = 0.0
var _last_attacker_is_player: bool = false
var _last_attacker_peer_id: int = 0
var _damage_peers: Dictionary = {} # peer_id (int) -> true


func configure_archetype(arch_id: StringName, p_stars: int = 0) -> void:
	archetype_id = arch_id
	star_level = clampi(p_stars, 0, 2)
	var star_hp_mult: float = 1.0 + float(star_level)
	var star_dmg_mult: float = 1.0 + float(star_level) * 0.5

	var cfg: Dictionary = _get_archetype_config(arch_id)
	display_name = String(cfg["name"])
	if star_level > 0:
		display_name += " " + "★".repeat(star_level)
	move_speed = float(cfg["speed"])
	detect_range = float(cfg["detect"])
	attack_range = float(cfg["range"])
	attack_damage = float(cfg["damage"]) * star_dmg_mult
	attack_damage_type = int(cfg["dtype"])
	body_scale = float(cfg["scale"]) * (1.0 + float(star_level) * 0.14)
	body_color = cfg["color"]
	is_passive = bool(cfg.get("passive", false))
	loot_table.clear()
	var cfg_loot: Array = cfg["loot"]
	for entry_var: Variant in cfg_loot:
		if entry_var is Dictionary:
			loot_table.append(entry_var as Dictionary)

	health = HealthComponent.new()
	health.name = "HealthComponent"
	health.max_hp = float(cfg["hp"]) * star_hp_mult
	health.hp = health.max_hp
	health.stagger_threshold = health.max_hp * 0.35
	health.weak_types = int(cfg.get("weak", 0))
	health.resist_types = int(cfg.get("resist", 0))
	add_child(health)
	health.died.connect(_on_died)
	health.health_changed.connect(_on_health_changed)
	health.staggered.connect(_on_staggered)

	if arch_id in [&"boar", &"wolf", &"lox"] and tameable == null:
		tameable = TameableComponent.new()
		tameable.name = "TameableComponent"
		tameable.load_config_for_species(arch_id)
		tameable.star_level = star_level
		add_child(tameable)
		tameable.tamed.connect(_on_tamed)
		tameable.offspring_spawned.connect(_on_offspring_spawned)
		tameable.matured.connect(_on_matured)


func configure_as_offspring(species_id: StringName, p_star: int, mature_at: float) -> void:
	configure_archetype(species_id, p_star)
	body_scale *= 0.5
	if tameable != null:
		tameable.is_tamed = true
		tameable.is_offspring = true
		tameable.mature_world_time = mature_at
		tameable.prevent_dawn_despawn = true
	if is_inside_tree():
		_apply_tamed_groups()


func _ready() -> void:
	add_to_group(&"enemies")
	collision_layer = 8 | (16 if tameable != null else 0) # Layer 4: Enemy [+ Layer 5: Interactable]
	collision_mask = 1 | 2 | 4 | 8 # Terrain, Building, Player, Enemy

	if health == null:
		configure_archetype(archetype_id, star_level)
	if tameable != null:
		add_to_group(&"tameable_creatures")
		if tameable.is_tamed:
			_apply_tamed_groups()

	_home_pos = global_position
	_patrol_target = _home_pos
	_build_body_and_mesh()
	if is_network_puppet:
		set_physics_process(false)


func _apply_tamed_groups() -> void:
	remove_from_group(&"enemies")
	add_to_group(&"tamed_creatures")
	add_to_group(&"shieldable_allies")


func _on_tamed(_c: Node3D) -> void:
	_apply_tamed_groups()
	state = AIState.IDLE
	target_player = null
	ProceduralAudio.play_sfx(&"forsaken_power", -8.0)
	EventBus.notification_posted.emit("%s is tame!" % display_name, Color(1.0, 0.58, 0.78))


func _on_offspring_spawned(species_id: StringName, child_star: int, spawn_pos: Vector3) -> void:
	var tree: SceneTree = get_tree()
	if tree == null or tree.current_scene == null:
		return
	var child: EnemyBase = EnemyBase.new()
	var grow_s: float = tameable.config.grow_seconds if (tameable != null and tameable.config != null) else 1800.0
	child.configure_as_offspring(species_id, child_star, WorldClock.get_total_world_seconds() + grow_s)
	tree.current_scene.add_child(child)
	child.global_position = spawn_pos
	var spawner: Node = tree.get_first_node_in_group(&"boss_spawner_listeners")
	if spawner != null and spawner.has_method(&"register_spawned_enemy"):
		spawner.call(&"register_spawned_enemy", child)


func _on_matured(_c: Node3D) -> void:
	body_scale *= 2.0
	if _visual_root != null:
		_visual_root.scale = Vector3.ONE
	EventBus.notification_posted.emit("%s has grown into an adult!" % display_name, Color(0.65, 0.96, 0.68))


func apply_protection_bubble(shield_hp: float, _duration: float = 120.0) -> void:
	if health != null:
		health.blood_shield_hp = maxf(health.blood_shield_hp, shield_hp)


func get_interact_prompt() -> String:
	if tameable == null:
		return ""
	var near_fire: bool = _is_near_lit_fire(6.0)
	var st: String = tameable.get_status_text(WorldClock.get_total_world_seconds(), near_fire)
	if tameable.is_tamed and tameable.config != null:
		if tameable.config.can_follow_command:
			return tr("INTERACT_TAME_CMD_FMT") % st
		if tameable.config.can_be_ridden:
			return tr("INTERACT_LOX_MOUNT") if tameable.has_saddle else tr("INTERACT_LOX_NEED_SADDLE")
	return st


func interact(player: Node) -> void:
	if tameable == null:
		return
	if not tameable.is_tamed:
		EventBus.notification_posted.emit(get_interact_prompt(), Color(0.96, 0.86, 0.48))
		return
	if tameable.config != null and tameable.config.can_follow_command:
		tameable.command_state = 0 if tameable.command_state == 1 else 1
		tameable.owner_peer_id = NetworkManager.local_peer_id
		target_player = player as Node3D if tameable.command_state == 1 else null
		EventBus.notification_posted.emit(
			"%s is %s!" % [display_name, "following" if tameable.command_state == 1 else "staying"],
			Color(0.68, 0.95, 0.72)
		)
	elif tameable.config != null and tameable.config.can_be_ridden:
		if not tameable.has_saddle:
			var inv: InventoryComponent = player.get_node_or_null("InventoryComponent") as InventoryComponent
			if inv != null and inv.remove_item(tameable.config.saddle_item_id, 1):
				tameable.has_saddle = true
				EventBus.notification_posted.emit("Equipped Lox Saddle! Press [E] again to ride.", Color(0.98, 0.84, 0.42))
			else:
				EventBus.notification_posted.emit("Craft a Lox Saddle at Workbench first.", Color(0.96, 0.56, 0.28))
		elif player.has_method(&"mount_lox"):
			player.call(&"mount_lox", self)


func get_saddle_world_position() -> Vector3:
	if _visual_adapter != null:
		var sock: BoneAttachment3D = _visual_adapter.get_socket(&"Socket_Saddle")
		if sock != null:
			return sock.global_position + Vector3(0.0, 0.45, 0.0)
	return global_position + Vector3(0.0, 1.9 * body_scale, 0.0)


func apply_rider_control(move_dir: Vector3, wants_sprint: bool, wants_stomp: bool, delta: float) -> void:
	if tameable == null:
		return
	if _stomp_cooldown > 0.0:
		_stomp_cooldown -= delta
	var speed: float = move_speed
	if wants_sprint and move_dir.length_squared() > 0.01 and tameable.mount_stamina > 1.0:
		speed = move_speed * 1.85
		tameable.mount_stamina = maxf(0.0, tameable.mount_stamina - 22.0 * delta)
	else:
		tameable.mount_stamina = minf(tameable.mount_stamina_max, tameable.mount_stamina + 14.0 * delta)
	if move_dir.length_squared() > 0.01:
		_steer_toward(move_dir, speed, delta)
	else:
		velocity.x = lerpf(velocity.x, 0.0, 10.0 * delta)
		velocity.z = lerpf(velocity.z, 0.0, 10.0 * delta)
	if wants_stomp and _stomp_cooldown <= 0.0 and tameable.mount_stamina >= 25.0:
		tameable.mount_stamina -= 25.0
		_stomp_cooldown = 1.6
		DamagePopup3D.spawn(get_tree().current_scene, global_position + Vector3(0.0, 1.0, 0.0), "STOMP!", &"crit")
		for e: Node in get_tree().get_nodes_in_group(&"enemies"):
			if e != self and e is Node3D and (e as Node3D).global_position.distance_to(global_position) <= 4.2:
				if e.has_method(&"receive_damage"):
					e.call(&"receive_damage", DamageData.create(65.0, DamageData.DamageType.BLUNT, 55.0, 7.0), self)
	_apply_vertical_and_slide(delta)
	if _visual_adapter != null:
		_visual_adapter.set_move_blend(clampf(Vector2(velocity.x, velocity.z).length() / maxf(0.1, move_speed * 1.85), 0.0, 1.0))


func _is_near_lit_fire(radius: float) -> bool:
	if not is_inside_tree():
		return false
	for bp: Node in get_tree().get_nodes_in_group(&"build_pieces"):
		if bp is BuildPiece and (bp as BuildPiece).is_lit_fire():
			if (bp as Node3D).global_position.distance_to(global_position) <= radius:
				return true
	return false


func _process(delta: float) -> void:
	if not is_network_puppet or state == AIState.DEAD or not _net_has_state:
		return
	var alpha: float = clampf(14.0 * delta, 0.0, 1.0)
	var prev_pos: Vector3 = global_position
	global_position = global_position.lerp(_net_target_pos, alpha)
	rotation.y = lerp_angle(rotation.y, _net_target_yaw, alpha)
	if _visual_adapter != null:
		var est_vel: Vector3 = (global_position - prev_pos) / maxf(delta, 0.001)
		var drive_vel: Vector3 = _net_vel if Vector2(_net_vel.x, _net_vel.z).length() > 0.2 else est_vel
		_visual_adapter.update_locomotion(delta, drive_vel, global_transform.basis, true, false, false)


func _physics_process(delta: float) -> void:
	if state == AIState.DEAD or is_network_puppet:
		return

	if _attack_timer > 0.0:
		_attack_timer -= delta

	if rider != null:
		return

	if tameable != null:
		var near_fire: bool = _is_near_lit_fire(6.0)
		var alerted: bool = state == AIState.CHASE or state == AIState.ATTACK
		tameable.tick_simulation(delta, WorldClock.get_total_world_seconds(), alerted, near_fire)
		if near_fire and tameable.config != null and tameable.config.fears_fire_while_wild and not tameable.is_tamed:
			_steer_toward(Vector3.BACK, move_speed * 1.2, delta)
			_apply_vertical_and_slide(delta)
			return
		if tameable.is_tamed:
			_tick_tamed_ai(delta)
			_apply_vertical_and_slide(delta)
			if _visual_adapter != null:
				_visual_adapter.set_move_blend(clampf(Vector2(velocity.x, velocity.z).length() / maxf(0.1, move_speed), 0.0, 1.0))
			return

	if health.is_staggered():
		state = AIState.STAGGERED
		velocity.x = lerpf(velocity.x, 0.0, 8.0 * delta)
		velocity.z = lerpf(velocity.z, 0.0, 8.0 * delta)
		_apply_vertical_and_slide(delta)
		return
	elif state == AIState.STAGGERED:
		state = AIState.CHASE if target_player != null else AIState.IDLE

	_update_target()
	_tick_ai(delta)
	_apply_vertical_and_slide(delta)
	if _visual_adapter != null:
		_visual_adapter.update_locomotion(delta, velocity, global_transform.basis, is_on_floor(), false, false)
		if target_player != null and is_instance_valid(target_player):
			_visual_adapter.set_look_target(target_player.global_position, true)


func has_line_of_sight(target: Node3D) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if not is_inside_tree() or get_world_3d() == null:
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var eye_y: float = clampf(0.95 * body_scale, 0.55, 2.0)
	var from_pos: Vector3 = global_position + Vector3(0.0, eye_y, 0.0)
	var to_pos: Vector3 = target.global_position + Vector3(0.0, 0.95, 0.0)
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from_pos, to_pos, 1 | 2)
	var excl: Array[RID] = [get_rid()]
	if target is CollisionObject3D:
		excl.append((target as CollisionObject3D).get_rid())
	q.exclude = excl
	return space.intersect_ray(q).is_empty()


func can_melee_reach(target: Node3D, range_mult: float = 1.0) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	var diff: Vector3 = target.global_position - global_position
	var max_vert: float = maxf(1.8, 1.35 * body_scale)
	if absf(diff.y) > max_vert:
		return false
	var horiz_dist: float = Vector2(diff.x, diff.z).length()
	if horiz_dist > attack_range * range_mult:
		return false
	return has_line_of_sight(target)


func _tick_tamed_ai(delta: float) -> void:
	# Tamed wolves in FOLLOW mode track the player and fight hostile enemies
	var enemy_target: Node3D = null
	if tameable != null and tameable.config != null and tameable.config.can_follow_command:
		var best_d: float = 14.0
		for en: Node in get_tree().get_nodes_in_group(&"enemies"):
			if en != self and en is Node3D and is_instance_valid(en):
				var d: float = (en as Node3D).global_position.distance_to(global_position)
				if d < best_d and has_line_of_sight(en as Node3D):
					best_d = d
					enemy_target = en as Node3D
	if enemy_target != null:
		var to_e: Vector3 = enemy_target.global_position - global_position
		if can_melee_reach(enemy_target, 1.05):
			if _attack_timer <= 0.0:
				_execute_attack(enemy_target)
				_attack_timer = attack_cooldown
		else:
			_steer_toward(to_e.normalized(), move_speed, delta)
		return
	if tameable != null and tameable.command_state == 1 and target_player != null and is_instance_valid(target_player):
		var to_owner: Vector3 = target_player.global_position - global_position
		to_owner.y = 0.0
		if to_owner.length() > 3.5:
			_steer_toward(to_owner.normalized(), move_speed, delta)
			return
	velocity.x = lerpf(velocity.x, 0.0, 8.0 * delta)
	velocity.z = lerpf(velocity.z, 0.0, 8.0 * delta)


func serialize_network_state() -> Dictionary:
	var out: Dictionary = {
		"id": net_id,
		"arch": String(archetype_id),
		"stars": star_level,
		"boss": self is BossController,
		"x": snappedf(global_position.x, 0.02),
		"y": snappedf(global_position.y, 0.02),
		"z": snappedf(global_position.z, 0.02),
		"vx": snappedf(velocity.x, 0.05),
		"vz": snappedf(velocity.z, 0.05),
		"yaw": snappedf(rotation.y, 0.02),
		"hp": snappedf(health.hp, 0.1) if health != null else 1.0,
		"mhp": snappedf(health.max_hp, 0.1) if health != null else 1.0,
		"st": int(state),
		"stg": health.is_staggered() if health != null else false,
	}
	if tameable != null and tameable.is_tamed:
		out["tame"] = true
	return out


func apply_network_state(d: Dictionary) -> void:
	var new_pos: Vector3 = Vector3(float(d.get("x", 0.0)), float(d.get("y", 0.0)), float(d.get("z", 0.0)))
	_net_target_pos = new_pos
	_net_target_yaw = float(d.get("yaw", 0.0))
	_net_vel = Vector3(float(d.get("vx", 0.0)), 0.0, float(d.get("vz", 0.0)))
	state = int(d.get("st", int(AIState.IDLE))) as AIState
	if bool(d.get("tame", false)) and tameable != null and not tameable.is_tamed:
		tameable.is_tamed = true
		_apply_tamed_groups()
	if not _net_has_state or global_position.distance_to(_net_target_pos) > 20.0:
		_net_has_state = true
		global_position = _net_target_pos
		rotation.y = _net_target_yaw
	if health != null:
		var m_hp: float = maxf(1.0, float(d.get("mhp", health.max_hp)))
		var c_hp: float = clampf(float(d.get("hp", health.hp)), 0.0, m_hp)
		health.max_hp = m_hp
		health.hp = c_hp
		_on_health_changed(c_hp, m_hp)
	if _hp_label != null:
		_hp_label.modulate = Color(1.0, 0.78, 0.25) if bool(d.get("stg", false)) else Color.WHITE


func play_attack_lunge() -> void:
	if _visual_adapter != null:
		_visual_adapter.play_upper_action(&"Attack_1")
	if _visual_root != null:
		var tw: Tween = create_tween()
		tw.tween_property(_visual_root, "position:z", -0.35, 0.09)
		tw.tween_property(_visual_root, "position:z", 0.0, 0.14)


func _resolve_attacker_peer_id(data: DamageData, attacker: Node) -> int:
	if attacker is RemoteVikingAvatar:
		return (attacker as RemoteVikingAvatar).peer_id
	if attacker is SummonedSkeleton:
		return maxi(1, (attacker as SummonedSkeleton).owner_peer_id)
	if attacker is EnemyBase:
		var eb: EnemyBase = attacker as EnemyBase
		if eb.tameable != null and eb.tameable.is_tamed:
			return maxi(1, eb.tameable.owner_peer_id)
		if eb.rider != null:
			return _resolve_attacker_peer_id(data, eb.rider)
		return 0
	if attacker != null and attacker.is_in_group(&"players"):
		return 1
	if data != null and data.is_from_player:
		return maxi(1, data.attacker_peer_id)
	return 0


func receive_damage(data: DamageData, attacker: Node = null) -> float:
	if state == AIState.DEAD:
		return 0.0
	if tameable != null and tameable.is_tamed and attacker != null and attacker.is_in_group(&"players"):
		if data == null or data.source_name != &"butcher_knife":
			return 0.0
	if is_network_puppet:
		NetworkManager.request_enemy_damage(net_id, data)
		return maxf(1.0, data.amount)
	# Record killer peer before health.take_damage() because lethal hits emit died() synchronously.
	var prev_attacker_is_player: bool = _last_attacker_is_player
	var prev_attacker_peer_id: int = _last_attacker_peer_id
	var hit_peer_id: int = _resolve_attacker_peer_id(data, attacker)
	var added_contributor: bool = false
	if hit_peer_id > 0:
		_last_attacker_is_player = true
		_last_attacker_peer_id = hit_peer_id
		if not _damage_peers.has(hit_peer_id):
			_damage_peers[hit_peer_id] = true
			added_contributor = true
	var dealt: float = health.take_damage(data)
	if dealt <= 0.0:
		_last_attacker_is_player = prev_attacker_is_player
		_last_attacker_peer_id = prev_attacker_peer_id
		if added_contributor:
			_damage_peers.erase(hit_peer_id)
	var tag: StringName = &"normal"
	if health.is_staggered() or data.is_crit:
		tag = &"crit"
	elif (data.damage_type & health.weak_types) != 0:
		tag = &"weak"
	elif (data.damage_type & health.resist_types) != 0:
		tag = &"resist"
	if _visual_adapter != null:
		var local_hit: Vector3 = global_transform.basis.inverse() * data.knockback_direction
		_visual_adapter.play_directional_hit(local_hit)
	if dealt > 0.0:
		DamagePopup3D.spawn(get_tree().current_scene, global_position, "%d" % int(round(dealt)), tag)
		velocity += data.knockback_direction * data.knockback_force
		if attacker is Node3D:
			target_player = attacker as Node3D
			if not is_passive:
				state = AIState.CHASE
		if NetworkManager.is_multiplayer_active:
			NetworkManager.broadcast_enemy_event(&"hit", {
				"id": net_id,
				"dealt": snappedf(dealt, 0.1),
				"tag": String(tag),
				"hp": snappedf(health.hp, 0.1),
				"mhp": snappedf(health.max_hp, 0.1),
				"pos": [snappedf(global_position.x, 0.05), snappedf(global_position.y, 0.05), snappedf(global_position.z, 0.05)],
			}, global_position)
	return dealt


func on_parried(stagger_duration: float) -> void:
	if is_network_puppet:
		NetworkManager.request_enemy_parry(net_id, stagger_duration)
		return
	health.apply_stagger(stagger_duration)
	state = AIState.STAGGERED
	DamagePopup3D.spawn(get_tree().current_scene, global_position, "STAGGERED!", &"parry")
	if NetworkManager.is_multiplayer_active:
		NetworkManager.broadcast_enemy_event(&"stagger", {"id": net_id, "dur": stagger_duration}, global_position)


func _update_target() -> void:
	if target_player != null:
		if not is_instance_valid(target_player):
			target_player = null
		else:
			var th: Node = target_player.get_node_or_null("HealthComponent")
			if th != null and bool(th.get(&"is_dead")):
				target_player = null
			elif target_player.global_position.distance_to(global_position) > detect_range * 1.9:
				target_player = null
			elif not has_line_of_sight(target_player) and (
				target_player.global_position.distance_to(global_position) > attack_range
				or absf(target_player.global_position.y - global_position.y) > maxf(3.0, 1.8 * body_scale)
			):
				target_player = null

	if target_player == null:
		var best_dist: float = detect_range
		var best_node: Node3D = null
		var max_aggro_vert: float = maxf(6.0, 2.5 * body_scale)
		for p: Node in get_tree().get_nodes_in_group(&"players"):
			if not (p is Node3D) or not is_instance_valid(p):
				continue
			var pn: Node3D = p as Node3D
			var ph: Node = pn.get_node_or_null("HealthComponent")
			if ph != null and ph.get(&"is_dead") == true:
				continue
			if absf(pn.global_position.y - global_position.y) > max_aggro_vert:
				continue
			var d: float = pn.global_position.distance_to(global_position)
			var eff_range: float = detect_range
			if pn.get(&"is_sneaking") == true:
				var sneak_mult: float = 0.45
				var sk: Node = pn.get_node_or_null("SkillComponent")
				if sk != null and sk.has_method(&"get_level"):
					sneak_mult = maxf(0.22, 0.45 - float(int(sk.call(&"get_level", &"sneaking"))) * 0.0023)
				eff_range *= sneak_mult
			if d <= eff_range and d < best_dist and has_line_of_sight(pn):
				best_dist = d
				best_node = pn
		target_player = best_node


func _tick_ai(delta: float) -> void:
	match state:
		AIState.IDLE:
			_state_timer -= delta
			velocity.x = lerpf(velocity.x, 0.0, 8.0 * delta)
			velocity.z = lerpf(velocity.z, 0.0, 8.0 * delta)
			if target_player != null:
				state = AIState.CHASE
			elif _state_timer <= 0.0:
				var ang: float = randf() * TAU
				var dist: float = randf_range(4.0, 12.0)
				_patrol_target = _home_pos + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
				state = AIState.PATROL
				_state_timer = randf_range(3.0, 6.0)

		AIState.PATROL:
			_state_timer -= delta
			if target_player != null:
				state = AIState.CHASE
				return
			var to_patrol: Vector3 = _patrol_target - global_position
			to_patrol.y = 0.0
			if to_patrol.length() < 1.2 or _state_timer <= 0.0:
				state = AIState.IDLE
				_state_timer = randf_range(1.5, 4.0)
			else:
				_steer_toward(to_patrol.normalized(), move_speed * 0.55, delta)

		AIState.CHASE:
			if target_player == null or not is_instance_valid(target_player):
				target_player = null
				state = AIState.IDLE
				return
			var to_target: Vector3 = target_player.global_position - global_position
			if is_passive:
				# Deer flee from the player
				_steer_toward((-to_target).normalized(), move_speed * 1.25, delta)
				return
			if can_melee_reach(target_player, 0.95):
				state = AIState.ATTACK
			else:
				_steer_toward(to_target.normalized(), move_speed, delta)

		AIState.ATTACK:
			if target_player == null or not is_instance_valid(target_player):
				target_player = null
				state = AIState.IDLE
				return
			velocity.x = lerpf(velocity.x, 0.0, 10.0 * delta)
			velocity.z = lerpf(velocity.z, 0.0, 10.0 * delta)
			if not can_melee_reach(target_player, 1.30):
				state = AIState.CHASE
				return
			if _attack_timer <= 0.0:
				_execute_attack(target_player)
				_attack_timer = attack_cooldown


func _execute_attack(target: Node3D) -> void:
	if not can_melee_reach(target, 1.35):
		return
	var dir: Vector3 = (target.global_position - global_position).normalized()
	var dmg: DamageData = DamageData.create(attack_damage, attack_damage_type, attack_damage * 0.8, 4.0, dir, false)
	dmg.source_name = archetype_id
	play_attack_lunge()
	if NetworkManager.is_multiplayer_active:
		NetworkManager.broadcast_enemy_event(&"attack", {"id": net_id}, global_position)
	if target is RemoteVikingAvatar:
		NetworkManager.notify_enemy_attack_player((target as RemoteVikingAvatar).peer_id, net_id, dmg)
	elif target.has_method(&"receive_damage"):
		target.call(&"receive_damage", dmg, self)


func _steer_toward(dir: Vector3, speed: float, delta: float) -> void:
	var flat: Vector3 = Vector3(dir.x, 0.0, dir.z).normalized()
	velocity.x = lerpf(velocity.x, flat.x * speed, 8.0 * delta)
	velocity.z = lerpf(velocity.z, flat.z * speed, 8.0 * delta)
	if flat.length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-flat.x, -flat.z), 9.0 * delta)


func _apply_vertical_and_slide(delta: float) -> void:
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= 18.0 * delta
	move_and_slide()


func _on_health_changed(cur_hp: float, m_hp: float) -> void:
	var ratio: float = clampf(cur_hp / maxf(1.0, m_hp), 0.0, 1.0)
	if _hp_bar_mat != null:
		_hp_bar_mat.set_shader_parameter(&"hp_ratio", ratio)
	if _hp_bar_mesh != null:
		_hp_bar_mesh.visible = cur_hp < m_hp and cur_hp > 0.0
	if _hp_label != null:
		_hp_label.text = "%s\n%d / %d" % [display_name, int(ceil(cur_hp)), int(m_hp)]
		_hp_label.visible = cur_hp < m_hp


func _on_staggered(_dur: float) -> void:
	if _hp_label != null:
		_hp_label.modulate = Color(1.0, 0.78, 0.25)


func get_xp_reward() -> int:
	var m_hp: float = health.max_hp if health != null else 20.0
	var star_mult: float = 1.0 + float(star_level) * 0.35
	return maxi(8, roundi((m_hp * 0.35 + attack_damage * 1.6) * star_mult))


func _on_died(killer: DamageData) -> void:
	state = AIState.DEAD
	var col: Node = get_node_or_null("CollisionShape3D")
	if col is CollisionShape3D:
		(col as CollisionShape3D).set_deferred(&"disabled", true)
	if not is_network_puppet:
		if not (self is BossController) and (tameable == null or not tameable.is_tamed) and (_last_attacker_is_player or (killer != null and killer.is_from_player)):
			var target_peer: int = _last_attacker_peer_id if _last_attacker_peer_id > 0 else (maxi(1, killer.attacker_peer_id) if killer != null else 1)
			NetworkManager.grant_xp_to_peer(target_peer, get_xp_reward(), display_name)
		if NetworkManager.is_multiplayer_active:
			NetworkManager.broadcast_enemy_event(&"death", {
				"id": net_id,
				"boss": self is BossController,
				"boss_id": String(archetype_id),
			}, Vector3.INF if self is BossController else global_position)
		_drop_loot()
	queue_free()


func _drop_loot() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var star_mult: int = 1 + star_level
	var drop_idx: int = 0
	for entry: Dictionary in loot_table:
		if randf() <= float(entry.get("chance", 1.0)):
			var amt: int = randi_range(int(entry.get("min", 1)), int(entry.get("max", 1))) * star_mult
			var pos: Vector3 = global_position + Vector3(randf_range(-0.6, 0.6), 0.5, randf_range(-0.6, 0.6))
			var uid: String = "eloot_%d_%d_%d" % [net_id, drop_idx, Time.get_ticks_msec()]
			drop_idx += 1
			LootPickup.spawn_synced(tree, StringName(entry["id"]), amt, pos, uid, true)


func _build_body_and_mesh() -> void:
	var col: CollisionShape3D = CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.45 * body_scale
	cap.height = 1.65 * body_scale
	col.shape = cap
	col.position.y = cap.height * 0.5
	add_child(col)

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	var body_mesh: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.75, 1.25, 0.55) * body_scale
	body_mesh.mesh = bm
	body_mesh.position.y = 0.8 * body_scale
	body_mesh.material_override = PixelMaterialLibrary.get_material(archetype_id, body_color)
	_visual_root.add_child(body_mesh)

	var eye: MeshInstance3D = MeshInstance3D.new()
	var em: BoxMesh = BoxMesh.new()
	em.size = Vector3(0.45, 0.14, 0.12) * body_scale
	eye.mesh = em
	eye.position = Vector3(0.0, 1.22 * body_scale, -0.28 * body_scale)
	var eye_col: Color = Color(0.3, 0.95, 0.35) if not is_passive else Color(0.95, 0.85, 0.65)
	eye.material_override = PixelMaterialLibrary.get_material(&"enemy_eye", eye_col, 0.2, eye_col * 1.4)
	_visual_root.add_child(eye)

	var glb_map: Dictionary = {
		&"greyling": ["res://assets/models/creatures/greyling.glb", false],
		&"boar": ["res://assets/models/creatures/boar.glb", true],
		&"neck": ["res://assets/models/creatures/neck.glb", true],
		&"deer": ["res://assets/models/creatures/deer.glb", true],
		&"greydwarf": ["res://assets/models/creatures/greydwarf.glb", false],
		&"skeleton": ["res://assets/models/creatures/skeleton_minion.glb", false],
		&"troll": ["res://assets/models/creatures/troll.glb", false],
		&"draugr": ["res://assets/models/creatures/draugr.glb", false],
		&"blob": ["res://assets/models/creatures/blob.glb", false],
		&"abomination": ["res://assets/models/creatures/abomination.glb", false],
		&"wolf": ["res://assets/models/creatures/wolf.glb", true],
		&"drake": ["res://assets/models/creatures/drake.glb", false],
		&"fuling": ["res://assets/models/creatures/fuling.glb", false],
		&"deathsquito": ["res://assets/models/creatures/deathsquito.glb", false],
		&"lox": ["res://assets/models/creatures/lox.glb", true],
		&"seeker": ["res://assets/models/creatures/seeker.glb", false],
		&"charred": ["res://assets/models/creatures/charred.glb", false],
		&"frost_giant": ["res://assets/models/creatures/frost_giant.glb", false],
		&"sea_serpent": ["res://assets/models/creatures/sea_serpent.glb", false],
		&"eikthyr": ["res://assets/models/bosses/eikthyr.glb", true],
		&"the_elder": ["res://assets/models/bosses/the_elder.glb", false],
		&"bonemass": ["res://assets/models/bosses/bonemass.glb", false],
		&"moder": ["res://assets/models/bosses/moder.glb", false],
		&"yagluth": ["res://assets/models/bosses/yagluth.glb", false],
		&"the_queen": ["res://assets/models/bosses/the_queen.glb", false],
		&"fader": ["res://assets/models/bosses/fader.glb", false],
		&"frost_sovereign": ["res://assets/models/bosses/frost_sovereign.glb", false],
	}
	if glb_map.has(archetype_id):
		var ginfo: Array = glb_map[archetype_id]
		var gpath: String = String(ginfo[0])
		if ResourceLoader.exists(gpath):
			_visual_adapter = VisualRigAdapter.new()
			_visual_adapter.name = "RigAdapter"
			_visual_adapter.scale = Vector3.ONE * (body_scale if archetype_id != &"lox" else body_scale * 0.52)
			var star_tint: Color = Color.WHITE if star_level == 0 else (Color(1.0, 0.90, 0.72) if star_level == 1 else Color(1.0, 0.68, 0.68))
			_visual_adapter.configure(gpath, _visual_root, bool(ginfo[1]), star_tint, true)
			add_child(_visual_adapter)

	if _hp_bar_shader == null:
		_hp_bar_shader = load("res://assets/shaders/enemy_hp_bar.gdshader") as Shader
	if _hp_bar_quad == null:
		_hp_bar_quad = QuadMesh.new()
		_hp_bar_quad.size = Vector2(1.25, 0.15)
	_hp_bar_mesh = MeshInstance3D.new()
	_hp_bar_mesh.name = "HpBar"
	_hp_bar_mesh.mesh = _hp_bar_quad
	_hp_bar_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_bar_mesh.scale = Vector3(clampf(body_scale, 0.85, 1.9), clampf(body_scale, 0.85, 1.4), 1.0)
	_hp_bar_mesh.position = Vector3(0.0, 1.95 * body_scale + 0.16, 0.0)
	if _hp_bar_shader != null:
		_hp_bar_mat = ShaderMaterial.new()
		_hp_bar_mat.shader = _hp_bar_shader
		_hp_bar_mat.set_shader_parameter(&"hp_ratio", 1.0)
		_hp_bar_mesh.material_override = _hp_bar_mat
	_hp_bar_mesh.visible = false
	add_child(_hp_bar_mesh)

	_hp_label = Label3D.new()
	_hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_label.position = Vector3(0.0, 1.95 * body_scale + 0.44, 0.0)
	_hp_label.font_size = 26
	_hp_label.visible = false
	add_child(_hp_label)


static func _get_archetype_config(arch_id: StringName) -> Dictionary:
	match arch_id:
		&"greyling":
			return {"name": "Greyling", "hp": 25.0, "damage": 6.0, "dtype": DamageData.DamageType.BLUNT, "speed": 4.2, "detect": 14.0, "range": 2.1, "scale": 0.95, "color": Color(0.32, 0.40, 0.26), "weak": DamageData.DamageType.FIRE, "loot": [{"id": &"wood", "min": 1, "max": 2, "chance": 0.9}, {"id": &"resin", "min": 1, "max": 2, "chance": 0.8}]}
		&"boar":
			return {"name": "Boar", "hp": 20.0, "damage": 8.0, "dtype": DamageData.DamageType.BLUNT, "speed": 5.0, "detect": 12.0, "range": 2.0, "scale": 0.78, "color": Color(0.48, 0.32, 0.22), "loot": [{"id": &"leather_scraps", "min": 1, "max": 2, "chance": 1.0}, {"id": &"raw_meat", "min": 1, "max": 2, "chance": 0.9}]}
		&"neck":
			return {"name": "Neck", "hp": 14.0, "damage": 5.0, "dtype": DamageData.DamageType.BLUNT, "speed": 4.4, "detect": 11.0, "range": 1.9, "scale": 0.65, "color": Color(0.22, 0.58, 0.30), "loot": [{"id": &"neck_tail", "min": 1, "max": 2, "chance": 0.85}]}
		&"deer":
			return {"name": "Stag", "hp": 18.0, "damage": 0.0, "dtype": DamageData.DamageType.BLUNT, "speed": 6.8, "detect": 15.0, "range": 1.0, "scale": 1.0, "color": Color(0.66, 0.48, 0.30), "passive": true, "loot": [{"id": &"deer_hide", "min": 2, "max": 3, "chance": 1.0}, {"id": &"raw_deer_meat", "min": 1, "max": 2, "chance": 0.95}, {"id": &"deer_trophy", "min": 1, "max": 1, "chance": 0.65}]}
		&"greydwarf":
			return {"name": "Greydwarf", "hp": 50.0, "damage": 14.0, "dtype": DamageData.DamageType.BLUNT, "speed": 4.8, "detect": 16.0, "range": 2.3, "scale": 1.05, "color": Color(0.22, 0.34, 0.24), "weak": DamageData.DamageType.FIRE, "loot": [{"id": &"wood", "min": 2, "max": 3, "chance": 1.0}, {"id": &"stone", "min": 1, "max": 2, "chance": 0.8}, {"id": &"ancient_seed", "min": 1, "max": 1, "chance": 0.35}]}
		&"skeleton":
			return {"name": "Skeleton", "hp": 45.0, "damage": 18.0, "dtype": DamageData.DamageType.SLASH, "speed": 4.4, "detect": 16.0, "range": 2.3, "scale": 1.0, "color": Color(0.84, 0.82, 0.74), "weak": DamageData.DamageType.BLUNT | DamageData.DamageType.FIRE, "resist": DamageData.DamageType.PIERCE, "loot": [{"id": &"withered_bone", "min": 1, "max": 2, "chance": 0.75}, {"id": &"surtling_core", "min": 1, "max": 1, "chance": 0.35}]}
		&"troll":
			return {"name": "Forest Troll", "hp": 320.0, "damage": 42.0, "dtype": DamageData.DamageType.BLUNT, "speed": 5.2, "detect": 22.0, "range": 3.8, "scale": 2.2, "color": Color(0.24, 0.46, 0.62), "weak": DamageData.DamageType.PIERCE, "resist": DamageData.DamageType.BLUNT, "loot": [{"id": &"leather_scraps", "min": 5, "max": 8, "chance": 1.0}, {"id": &"ancient_seed", "min": 1, "max": 2, "chance": 0.6}]}
		&"draugr":
			return {"name": "Draugr", "hp": 110.0, "damage": 32.0, "dtype": DamageData.DamageType.SLASH, "speed": 4.8, "detect": 18.0, "range": 2.5, "scale": 1.12, "color": Color(0.26, 0.42, 0.32), "resist": DamageData.DamageType.POISON, "loot": [{"id": &"withered_bone", "min": 2, "max": 3, "chance": 0.85}, {"id": &"sausages", "min": 1, "max": 1, "chance": 0.45}]}
		&"blob":
			return {"name": "Swamp Blob", "hp": 75.0, "damage": 24.0, "dtype": DamageData.DamageType.POISON, "speed": 3.5, "detect": 14.0, "range": 2.4, "scale": 1.05, "color": Color(0.42, 0.76, 0.24), "weak": DamageData.DamageType.BLUNT, "resist": DamageData.DamageType.SLASH | DamageData.DamageType.PIERCE, "loot": [{"id": &"iron_scrap", "min": 1, "max": 2, "chance": 0.55}]}
		&"abomination":
			return {"name": "Abomination", "hp": 420.0, "damage": 52.0, "dtype": DamageData.DamageType.BLUNT, "speed": 4.2, "detect": 20.0, "range": 3.6, "scale": 2.3, "color": Color(0.28, 0.24, 0.18), "weak": DamageData.DamageType.FIRE, "resist": DamageData.DamageType.PIERCE | DamageData.DamageType.POISON, "loot": [{"id": &"ancient_bark", "min": 4, "max": 6, "chance": 1.0}, {"id": &"withered_bone", "min": 2, "max": 3, "chance": 0.8}]}
		&"wolf":
			return {"name": "Mountain Wolf", "hp": 120.0, "damage": 46.0, "dtype": DamageData.DamageType.SLASH, "speed": 7.0, "detect": 20.0, "range": 2.3, "scale": 0.95, "color": Color(0.74, 0.76, 0.80), "loot": [{"id": &"wolf_pelt", "min": 2, "max": 3, "chance": 1.0}, {"id": &"raw_wolf_meat", "min": 1, "max": 2, "chance": 0.90}]}
		&"drake":
			return {"name": "Frost Drake", "hp": 95.0, "damage": 42.0, "dtype": DamageData.DamageType.FROST, "speed": 6.2, "detect": 22.0, "range": 3.0, "scale": 1.15, "color": Color(0.55, 0.78, 0.96), "weak": DamageData.DamageType.FIRE, "resist": DamageData.DamageType.FROST, "loot": [{"id": &"silver", "min": 1, "max": 2, "chance": 0.4}]}
		&"fuling":
			return {"name": "Fuling", "hp": 185.0, "damage": 62.0, "dtype": DamageData.DamageType.SLASH, "speed": 6.2, "detect": 20.0, "range": 2.4, "scale": 0.9, "color": Color(0.48, 0.72, 0.28), "loot": [{"id": &"black_metal_scrap", "min": 1, "max": 2, "chance": 1.0}, {"id": &"fuling_totem", "min": 1, "max": 1, "chance": 0.35}]}
		&"deathsquito":
			return {"name": "Deathsquito", "hp": 25.0, "damage": 70.0, "dtype": DamageData.DamageType.PIERCE, "speed": 9.0, "detect": 24.0, "range": 2.2, "scale": 0.6, "color": Color(0.65, 0.22, 0.16), "loot": [{"id": &"cloudberry", "min": 1, "max": 2, "chance": 0.5}]}
		&"lox":
			return {"name": "Plains Lox", "hp": 520.0, "damage": 76.0, "dtype": DamageData.DamageType.BLUNT, "speed": 4.4, "detect": 16.0, "range": 3.4, "scale": 2.1, "color": Color(0.58, 0.42, 0.26), "weak": DamageData.DamageType.FIRE, "loot": [{"id": &"raw_lox_meat", "min": 3, "max": 5, "chance": 1.0}]}
		&"seeker":
			return {"name": "Seeker", "hp": 260.0, "damage": 78.0, "dtype": DamageData.DamageType.PIERCE, "speed": 6.6, "detect": 22.0, "range": 2.6, "scale": 1.25, "color": Color(0.36, 0.24, 0.52), "resist": DamageData.DamageType.BLUNT | DamageData.DamageType.SLASH | DamageData.DamageType.PIERCE, "weak": DamageData.DamageType.FIRE | DamageData.DamageType.FROST, "loot": [{"id": &"refined_eitr", "min": 1, "max": 2, "chance": 0.65}, {"id": &"sealbreaker", "min": 1, "max": 1, "chance": 0.15}]}
		&"charred":
			return {"name": "Charred Warrior", "hp": 340.0, "damage": 94.0, "dtype": DamageData.DamageType.FIRE, "speed": 5.8, "detect": 22.0, "range": 2.8, "scale": 1.2, "color": Color(0.28, 0.18, 0.16), "resist": DamageData.DamageType.FIRE, "weak": DamageData.DamageType.SPIRIT, "loot": [{"id": &"flametal", "min": 1, "max": 2, "chance": 0.6}, {"id": &"faders_bell", "min": 1, "max": 1, "chance": 0.25}]}
		&"frost_giant":
			return {"name": "Frost Giant", "hp": 460.0, "damage": 110.0, "dtype": DamageData.DamageType.FROST, "speed": 5.2, "detect": 24.0, "range": 3.5, "scale": 2.4, "color": Color(0.56, 0.84, 0.96), "resist": DamageData.DamageType.FROST, "weak": DamageData.DamageType.FIRE, "loot": [{"id": &"frost_alloy", "min": 2, "max": 3, "chance": 0.75}, {"id": &"jotunn_heart", "min": 1, "max": 1, "chance": 0.30}]}
		&"sea_serpent":
			return {"name": "Sea Serpent", "hp": 360.0, "damage": 55.0, "dtype": DamageData.DamageType.PIERCE, "speed": 6.4, "detect": 28.0, "range": 3.6, "scale": 2.0, "color": Color(0.14, 0.56, 0.54), "weak": DamageData.DamageType.FROST, "loot": [{"id": &"chitin", "min": 3, "max": 5, "chance": 1.0}]}
		_:
			return {"name": "Greyling", "hp": 25.0, "damage": 6.0, "dtype": DamageData.DamageType.BLUNT, "speed": 4.2, "detect": 14.0, "range": 2.1, "scale": 0.95, "color": Color(0.32, 0.40, 0.26), "loot": [{"id": &"wood", "min": 1, "max": 2, "chance": 1.0}]}
