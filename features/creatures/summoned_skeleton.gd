class_name SummonedSkeleton
extends CharacterBody3D
## Blood Magic summoned skeleton ally registered in "friendly_minions", "shieldable_allies",
## and "summoned_skeletons". Supports melee & archer variants, Staff of Protection bubbles,
## Blood Magic XP signals, and VisualRigAdapter drop-in glTF swap.

signal minion_hit_enemy(owner_peer_id: int, xp_amount: float)
signal minion_expired(skeleton: SummonedSkeleton)

enum VariantType { MELEE_SWORD, MELEE_MACE, RANGED_BOW }
enum AIState { FOLLOW_OWNER, APPROACH, KITE, ATTACK }

@export var owner_peer_id: int = 0
@export var variant: VariantType = VariantType.MELEE_SWORD
@export var formation_index: int = 0
@export var formation_cap: int = 1
@export var max_hp: float = 400.0
@export var move_speed: float = 5.2
@export var aggro_radius: float = 16.0
@export var leash_radius: float = 24.0
@export var warp_radius: float = 32.0

var owner_node: Node3D = null
var hp: float = 400.0
var damage_multiplier: float = 1.0
var bubble_hp: float = 0.0
var bubble_timer: float = 0.0
var visual_rig: VisualRigAdapter = null

var _state: AIState = AIState.FOLLOW_OWNER
var _target: Node3D = null
var _scan_timer: float = 0.0
var _attack_cooldown: float = 0.0
var _windup_timer: float = 0.0
var _pending_target: Node3D = null
var _bubble_mesh: MeshInstance3D = null
var _is_crumbling: bool = false


func _ready() -> void:
	hp = max_hp
	collision_layer = 4 # Allied with Player layer so enemy AoEs hit cleanly
	collision_mask = 1 | 2 | 8 # Terrain, Building, Enemy
	add_to_group(&"friendly_minions")
	add_to_group(&"shieldable_allies")
	add_to_group(&"summoned_skeletons")
	_build_body_and_rig()


func apply_protection_bubble(shield_hp: float, duration: float = 120.0) -> void:
	bubble_hp = maxf(bubble_hp, shield_hp)
	bubble_timer = maxf(bubble_timer, duration)
	if _bubble_mesh == null:
		_bubble_mesh = MeshInstance3D.new()
		_bubble_mesh.name = "ProtectionBubble"
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = 0.95
		sm.height = 1.9
		_bubble_mesh.mesh = sm
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.95, 0.25, 0.55, 0.28)
		mat.emission_enabled = true
		mat.emission = Color(0.95, 0.25, 0.55)
		mat.emission_energy_multiplier = 0.9
		_bubble_mesh.material_override = mat
		var sock: BoneAttachment3D = visual_rig.get_socket(&"Socket_FX_Chest") if visual_rig != null else null
		if sock != null:
			sock.add_child(_bubble_mesh)
		else:
			_bubble_mesh.position = Vector3(0.0, 1.0, 0.0)
			add_child(_bubble_mesh)
	_bubble_mesh.visible = true


func receive_damage(data: DamageData, attacker: Node = null) -> float:
	if data == null:
		return 0.0
	return take_damage(data.amount, attacker as Node3D)


func take_damage(amount: float, attacker: Node3D = null) -> float:
	if _is_crumbling or amount <= 0.0:
		return 0.0
	if attacker == owner_node or (attacker != null and attacker.is_in_group(&"friendly_minions")):
		return 0.0
	if bubble_hp > 0.0:
		var absorbed: float = minf(bubble_hp, amount)
		bubble_hp -= absorbed
		amount -= absorbed
		if bubble_hp <= 0.0:
			bubble_timer = 0.0
			if _bubble_mesh != null:
				_bubble_mesh.visible = false
			minion_hit_enemy.emit(owner_peer_id, 1.5) # Blood Magic XP on bubble break
		if amount <= 0.01:
			return 0.0
	hp -= amount
	if visual_rig != null:
		visual_rig.play_upper_action(&"Hit_Stagger")
	if hp <= 0.0:
		crumble()
	return amount


func crumble() -> void:
	if _is_crumbling:
		return
	_is_crumbling = true
	minion_expired.emit(self)
	if get_tree() != null and get_tree().current_scene != null:
		DamagePopup3D.spawn(get_tree().current_scene, global_position + Vector3(0.0, 1.2, 0.0), "☠", &"normal")
	queue_free()


func steer_toward(dir: Vector3, speed: float, delta: float) -> void:
	velocity.x = lerpf(velocity.x, dir.x * speed, 9.0 * delta)
	velocity.z = lerpf(velocity.z, dir.z * speed, 9.0 * delta)
	face_dir(dir, delta)


func face_dir(dir: Vector3, delta: float) -> void:
	if dir.length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 10.0 * delta)


func try_execute_attack(target: Node3D) -> void:
	if _attack_cooldown > 0.0 or _windup_timer > 0.0:
		return
	_pending_target = target
	_windup_timer = 0.65 if variant == VariantType.RANGED_BOW else 0.45
	_attack_cooldown = 1.65 if variant == VariantType.RANGED_BOW else 1.35
	if visual_rig != null:
		visual_rig.play_upper_action(&"Bow_Draw" if variant == VariantType.RANGED_BOW else &"Attack_1")


func _resolve_pending_attack() -> void:
	var target: Node3D = _pending_target
	_pending_target = null
	if target == null or not is_instance_valid(target):
		return
	var base_dmg: float = (28.0 if variant == VariantType.RANGED_BOW else (42.0 if variant == VariantType.MELEE_MACE else 36.0)) * damage_multiplier
	var dir: Vector3 = (target.global_position - global_position).normalized()
	var dtype: int = DamageData.DamageType.PIERCE if variant == VariantType.RANGED_BOW else (DamageData.DamageType.BLUNT if variant == VariantType.MELEE_MACE else DamageData.DamageType.SLASH)
	var dmg: DamageData = DamageData.create(base_dmg, dtype, base_dmg * 0.7, 3.0, dir, false)
	dmg.source_name = &"summoned_skeleton"

	if variant == VariantType.RANGED_BOW:
		var proj: Projectile = Projectile.new()
		proj.setup(dir * 32.0, 0.35, dmg, self, Color(0.55, 0.92, 1.0))
		get_tree().current_scene.add_child(proj)
		proj.global_position = global_position + Vector3(0.0, 1.35, 0.0) + dir * 0.7
		minion_hit_enemy.emit(owner_peer_id, 0.8)
	elif target.has_method(&"receive_damage"):
		var dealt: float = float(target.call(&"receive_damage", dmg, self))
		if dealt > 0.0:
			minion_hit_enemy.emit(owner_peer_id, 1.0)


func _physics_process(delta: float) -> void:
	if _is_crumbling:
		return
	if owner_node == null or not is_instance_valid(owner_node):
		crumble()
		return
	if bubble_timer > 0.0:
		bubble_timer -= delta
		if bubble_timer <= 0.0:
			bubble_hp = 0.0
			if _bubble_mesh != null:
				_bubble_mesh.visible = false

	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	if _windup_timer > 0.0:
		_windup_timer -= delta
		if _windup_timer <= 0.0:
			_resolve_pending_attack()

	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = 0.25 + randf() * 0.08
		_target = MinionAIController.pick_target(self, owner_node, aggro_radius)

	MinionAIController.step_ai(self, delta)
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = 0.0
	move_and_slide()

	if visual_rig != null:
		var spd_norm: float = clampf(Vector2(velocity.x, velocity.z).length() / maxf(0.1, move_speed), 0.0, 1.0)
		visual_rig.set_move_blend(spd_norm)


func _build_body_and_rig() -> void:
	var col: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.65
	col.shape = cap
	col.position.y = 0.825
	add_child(col)

	var fallback: Node3D = Node3D.new()
	fallback.name = "ProceduralFallback"
	var body: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.48, 1.25, 0.32)
	body.mesh = bm
	body.position.y = 0.8
	body.material_override = PixelMaterialLibrary.get_material(&"skel_ally", Color(0.55, 0.90, 0.96), 0.5, Color(0.28, 0.65, 0.85) * 0.5)
	fallback.add_child(body)
	add_child(fallback)

	visual_rig = VisualRigAdapter.new()
	visual_rig.name = "VisualRoot"
	visual_rig.configure("res://assets/models/creatures/skeleton_minion.glb", fallback, false, Color(0.55, 0.92, 1.0), true)
	add_child(visual_rig)
	if variant != VariantType.RANGED_BOW and ResourceLoader.exists("res://assets/models/weapons/weapon_axe.glb"):
		visual_rig.equip_socket_mesh(&"Socket_Hand_R", load("res://assets/models/weapons/weapon_axe.glb") as PackedScene)
