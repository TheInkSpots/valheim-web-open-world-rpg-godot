class_name MinionAIController
extends RefCounted
## Decoupled 5-state AI controller for Blood Magic summoned skeletons:
## FOLLOW_OWNER (ring formation), WARP_TO_OWNER (failsafe), SCAN_TARGET (priority scoring),
## APPROACH / KITE (melee vs archer band), and ATTACK (windup -> hit/arrow -> cooldown).

const FORMATION_RADIUS: float = 3.2


static func compute_formation_pos(owner_node: Node3D, idx: int, cap: int) -> Vector3:
	if owner_node == null:
		return Vector3.ZERO
	var count: int = maxi(1, cap)
	var angle: float = float(idx) * (TAU / float(count)) + PI * 0.5
	return owner_node.global_position + Vector3(cos(angle) * FORMATION_RADIUS, 0.0, sin(angle) * FORMATION_RADIUS)


static func pick_target(skel: Node3D, owner_node: Node3D, aggro_radius: float) -> Node3D:
	if skel == null or owner_node == null or not skel.is_inside_tree():
		return null
	var last_hit_target: Node3D = null
	var combat: CombatComponent = owner_node.get_node_or_null("CombatComponent") as CombatComponent
	if combat != null and combat.last_attacked_enemy != null and is_instance_valid(combat.last_attacked_enemy):
		var elapsed: float = Time.get_ticks_msec() * 0.001 - combat.last_attacked_time
		if elapsed <= 8.0:
			last_hit_target = combat.last_attacked_enemy

	var best: Node3D = null
	var best_score: float = -1.0
	for node: Node in skel.get_tree().get_nodes_in_group(&"enemies"):
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		if node == owner_node or node.is_in_group(&"players") or node.is_in_group(&"tamed_creatures") or node.is_in_group(&"friendly_minions"):
			continue
		var enemy_hp: HealthComponent = node.get_node_or_null("HealthComponent") as HealthComponent
		if enemy_hp != null and enemy_hp.is_dead:
			continue
		var d: float = skel.global_position.distance_to((node as Node3D).global_position)
		if d > aggro_radius:
			continue
		var score: float = aggro_radius - d
		if node is EnemyBase and (node as EnemyBase).target_player == owner_node:
			score += 100.0 # Highest priority: attacking owner
		elif node == last_hit_target:
			score += 50.0 # Medium priority: last struck by owner
		if score > best_score:
			best_score = score
			best = node as Node3D
	return best


static func step_ai(skel: SummonedSkeleton, delta: float) -> void:
	var owner_n: Node3D = skel.owner_node
	if owner_n == null or not is_instance_valid(owner_n):
		return

	var dist_to_owner: float = skel.global_position.distance_to(owner_n.global_position)
	if dist_to_owner > skel.warp_radius:
		_warp_to_owner(skel, owner_n)
		return
	if dist_to_owner > skel.leash_radius:
		skel._target = null
		skel._state = SummonedSkeleton.AIState.FOLLOW_OWNER

	var target: Node3D = skel._target
	if target == null or not is_instance_valid(target):
		skel._state = SummonedSkeleton.AIState.FOLLOW_OWNER
		_follow_formation(skel, owner_n, delta)
		return

	var is_archer: bool = skel.variant == SummonedSkeleton.VariantType.RANGED_BOW
	var to_t: Vector3 = target.global_position - skel.global_position
	var flat_dist: float = Vector2(to_t.x, to_t.z).length()
	var dir: Vector3 = Vector3(to_t.x, 0.0, to_t.z).normalized()

	if is_archer:
		if flat_dist < 4.5:
			skel._state = SummonedSkeleton.AIState.KITE
			skel.steer_toward(-dir, skel.move_speed * 0.85, delta)
		elif flat_dist > 13.0:
			skel._state = SummonedSkeleton.AIState.APPROACH
			skel.steer_toward(dir, skel.move_speed, delta)
		else:
			skel._state = SummonedSkeleton.AIState.ATTACK
			skel.velocity.x = lerpf(skel.velocity.x, 0.0, 10.0 * delta)
			skel.velocity.z = lerpf(skel.velocity.z, 0.0, 10.0 * delta)
			skel.face_dir(dir, delta)
			skel.try_execute_attack(target)
	else:
		if flat_dist > 2.2:
			skel._state = SummonedSkeleton.AIState.APPROACH
			skel.steer_toward(dir, skel.move_speed, delta)
		else:
			skel._state = SummonedSkeleton.AIState.ATTACK
			skel.velocity.x = lerpf(skel.velocity.x, 0.0, 10.0 * delta)
			skel.velocity.z = lerpf(skel.velocity.z, 0.0, 10.0 * delta)
			skel.face_dir(dir, delta)
			skel.try_execute_attack(target)


static func _follow_formation(skel: SummonedSkeleton, owner_n: Node3D, delta: float) -> void:
	var form_pos: Vector3 = compute_formation_pos(owner_n, skel.formation_index, skel.formation_cap)
	var diff: Vector3 = form_pos - skel.global_position
	diff.y = 0.0
	if diff.length() > 0.7:
		skel.steer_toward(diff.normalized(), skel.move_speed, delta)
	else:
		skel.velocity.x = lerpf(skel.velocity.x, 0.0, 10.0 * delta)
		skel.velocity.z = lerpf(skel.velocity.z, 0.0, 10.0 * delta)


static func _warp_to_owner(skel: SummonedSkeleton, owner_n: Node3D) -> void:
	var dest: Vector3 = compute_formation_pos(owner_n, skel.formation_index, skel.formation_cap)
	if owner_n.global_position.y < WorldSeedGenerator.SEA_LEVEL - 1.2:
		skel.crumble()
		return
	var space: PhysicsDirectSpaceState3D = skel.get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(dest + Vector3(0.0, 8.0, 0.0), dest + Vector3(0.0, -12.0, 0.0), 1 | 2)
	var hit: Dictionary = space.intersect_ray(q)
	if not hit.is_empty():
		dest.y = float((hit["position"] as Vector3).y) + 0.1
	else:
		dest.y = owner_n.global_position.y
	skel.global_position = dest
	skel.velocity = Vector3.ZERO
