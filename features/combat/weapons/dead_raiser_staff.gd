class_name DeadRaiserStaff
extends RefCounted
## Cast handler for the Blood Magic Dead Raiser staff:
## - Consumes ~100 Eitr (reduced up to 33% by Blood Magic skill) + non-lethal 40% Max HP
## - Skill-scaled summon cap (1/2/3/4) with FIFO replacement of oldest skeleton
## - Rolls ~66% Melee / ~34% Archer variant and hooks Blood Magic XP + owner death cleanup.

static var _active_by_owner: Dictionary = {} # owner instance_id (int) -> Array[SummonedSkeleton]
static var _death_hooked: Dictionary = {}


static func get_summon_cap(blood_magic_level: int) -> int:
	if blood_magic_level >= 75:
		return 4
	if blood_magic_level >= 50:
		return 3
	if blood_magic_level >= 25:
		return 2
	return 1


static func get_eitr_cost(blood_magic_level: int) -> float:
	return 100.0 * (1.0 - 0.33 * clampf(float(blood_magic_level) / 100.0, 0.0, 1.0))


static func get_active_skeletons(owner_body: Node) -> Array[SummonedSkeleton]:
	var out: Array[SummonedSkeleton] = []
	if owner_body == null:
		return out
	var key: int = owner_body.get_instance_id()
	var list: Array = _active_by_owner.get(key, [])
	for sk_var: Variant in list:
		if sk_var is SummonedSkeleton and is_instance_valid(sk_var):
			out.append(sk_var as SummonedSkeleton)
	_active_by_owner[key] = out
	return out


static func cast_summon(
	owner_body: CharacterBody3D,
	stats: SurvivalStatsComponent,
	skills: SkillComponent,
	health: HealthComponent
) -> SummonedSkeleton:
	if owner_body == null or stats == null or skills == null or health == null:
		return null
	var bm_lv: int = skills.get_level(&"blood_magic")
	var eitr_cost: float = get_eitr_cost(bm_lv)
	if not stats.consume_eitr(eitr_cost):
		EventBus.notification_posted.emit("Need %.0f Eitr to summon a Skeleton!" % eitr_cost, Color(0.75, 0.35, 0.95))
		return null

	# Non-lethal 40% Max HP blood sacrifice (keeps caster at >= 1 HP)
	var hp_cost: float = minf(maxf(0.0, health.hp - 1.0), health.max_hp * 0.40)
	if hp_cost > 0.0:
		health.hp = maxf(1.0, health.hp - hp_cost)
		health.health_changed.emit(health.hp, health.max_hp)

	var cap: int = get_summon_cap(bm_lv)
	var active: Array[SummonedSkeleton] = get_active_skeletons(owner_body)
	while active.size() >= cap:
		var oldest: SummonedSkeleton = active.pop_front()
		if oldest != null and is_instance_valid(oldest):
			oldest.crumble()

	var skel: SummonedSkeleton = SummonedSkeleton.new()
	skel.owner_node = owner_body
	skel.owner_peer_id = NetworkManager.local_peer_id
	skel.max_hp = 400.0 * (1.0 + float(bm_lv) * 0.01)
	skel.hp = skel.max_hp
	skel.damage_multiplier = 1.0 + float(bm_lv) * 0.015
	var roll: float = randf()
	if roll < 0.34:
		skel.variant = SummonedSkeleton.VariantType.RANGED_BOW
	elif roll < 0.67:
		skel.variant = SummonedSkeleton.VariantType.MELEE_SWORD
	else:
		skel.variant = SummonedSkeleton.VariantType.MELEE_MACE
	skel.formation_index = active.size()
	skel.formation_cap = cap

	var parent_node: Node = owner_body.get_tree().current_scene if owner_body.get_tree() != null else owner_body.get_parent()
	parent_node.add_child(skel)
	skel.global_position = MinionAIController.compute_formation_pos(owner_body, skel.formation_index, cap) + Vector3(0.0, 0.25, 0.0)

	skel.minion_hit_enemy.connect(func(peer_id: int, xp: float) -> void:
		skills.gain_xp(&"blood_magic", xp, stats.is_rested())
		EventBus.blood_magic_xp_earned.emit(peer_id, xp)
	)
	skel.minion_expired.connect(func(expired_sk: SummonedSkeleton) -> void:
		var cur: Array[SummonedSkeleton] = get_active_skeletons(owner_body)
		cur.erase(expired_sk)
		_active_by_owner[owner_body.get_instance_id()] = cur
	)

	active.append(skel)
	for i: int in range(active.size()):
		active[i].formation_index = i
		active[i].formation_cap = cap
	_active_by_owner[owner_body.get_instance_id()] = active

	var key: int = owner_body.get_instance_id()
	if not _death_hooked.has(key):
		_death_hooked[key] = true
		health.died.connect(func(_k: DamageData) -> void:
			for s: SummonedSkeleton in get_active_skeletons(owner_body):
				s.crumble()
		)

	skills.gain_xp(&"blood_magic", 1.8, stats.is_rested())
	ProceduralAudio.play_sfx(&"magic_cast", -5.0)
	EventBus.notification_posted.emit("Summoned Skeleton (%d/%d)!" % [active.size(), cap], Color(0.55, 0.90, 1.0))
	return skel
