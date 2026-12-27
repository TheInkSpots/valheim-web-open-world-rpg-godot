class_name PlayerController
extends CharacterBody3D
## Third-Person Viking CharacterController following godot-master composition rules:
## - Separate Yaw/Pitch camera variables (no gimbal lock)
## - All movement in _physics_process (zero jitter, no gravity while is_on_floor())
## - Sprint, Jump, Sneak, Swim, Dodge Roll (Block+Space with i-frames), Softened Fall Damage > 6m
## - Sailing Helm takeover, Gravestone death drop, Bed/Origin respawn, and ZDO network sync.

const WALK_SPEED: float = 5.4
const SPRINT_SPEED: float = 9.0
const SNEAK_SPEED: float = 3.0
const SWIM_SPEED: float = 3.4
const WATER_DAMAGE_DELAY_SECONDS: float = 180.0
const SWIM_STAMINA_DRAIN_PER_SEC: float = 100.0 / 180.0
const DROWN_DAMAGE_PER_SEC: float = 4.0
const JUMP_VELOCITY: float = 6.8
const GRAVITY: float = 18.0
const MOUSE_SENSITIVITY: float = 0.0028
const CAM_DEFAULT_SPRING: float = 4.6
const CAM_AIM_SPRING: float = 1.55
const CAM_DEFAULT_FOV: float = 75.0
const CAM_AIM_FOV: float = 36.0
const CAM_DEFAULT_PIVOT_Y: float = 1.55
const CAM_AIM_PIVOT_Y: float = 1.68
const CAM_AIM_SHOULDER_X: float = 0.62

@onready var camera_pivot: Node3D = %CameraPivot
@onready var spring_arm: SpringArm3D = %SpringArm3D
@onready var camera: Camera3D = %Camera3D
@onready var visual_root: Node3D = %VisualRoot
@onready var health_component: HealthComponent = %HealthComponent
@onready var survival_stats: SurvivalStatsComponent = %SurvivalStatsComponent
@onready var skill_component: SkillComponent = %SkillComponent
@onready var inventory_component: InventoryComponent = %InventoryComponent
@onready var combat_component: CombatComponent = %CombatComponent
@onready var interaction_component: InteractionComponent = %InteractionComponent

var yaw: float = 0.0
var pitch: float = -0.22
var respawn_position: Vector3 = Vector3(0.0, 7.5, 4.0)
var ui_blocking_input: bool = false
var current_ship: Node = null # ShipController when piloting a boat
var current_mount: EnemyBase = null # Tamed Lox when riding
var build_system: Node = null
var is_sneaking: bool = false
var is_swimming: bool = false
var visual_adapter: VisualRigAdapter = null
var sleeping_bed: Node3D = null
var active_dungeon: Dictionary = {}

@export var safe_fall_height: float = 6.0
@export var fall_dmg_per_meter: float = 4.5
@export var fall_quad_factor: float = 0.25
@export var max_fall_damage: float = 65.0
@export var fall_min_air_time: float = 0.22
@export var slope_fall_mult: float = 0.65
@export var crouch_roll_mult: float = 0.75
@export var fall_damage_cooldown: float = 0.40

var _dodge_timer: float = 0.0
var _dodge_direction: Vector3 = Vector3.ZERO
var _is_falling: bool = false
var _air_time: float = 0.0
var _fall_peak_y: float = 0.0
var _fall_cd: float = 0.0
var _env_check_timer: float = 0.0
var _walk_bob_time: float = 0.0
var _anim_blend: float = 0.0
var _was_bow_charging: bool = false
var _swing_anim_timer: float = 0.0
var _encumbered_msg_timer: float = 0.0
var _wishbone_ping_timer: float = 0.0
var _water_submerge_time: float = 0.0
var _drown_tick_timer: float = 0.0
var _right_arm: Node3D
var _left_shield: Node3D
var _pre_sleep_pos: Vector3 = Vector3.ZERO
var _sleep_wake_lock: bool = false
var _visual_rest_pos: Vector3 = Vector3.ZERO
var _nocked_arrow: Node3D = null
var _nocked_tip_mat: StandardMaterial3D = null
var _xp_fx_root: Node3D = null
var _xp_fx_light: OmniLight3D = null
var _xp_fx: Dictionary = {}
var _held_torch: Node3D = null
var _held_torch_light: OmniLight3D = null
var _held_food: MeshInstance3D = null
var _hitstop_until_usec: int = 0
var _hitstop_prev_scale: float = 1.0
var atmosphere_post: CameraAtmospherePost = null


func _ready() -> void:
	add_to_group(&"players")
	collision_layer = 4 # Layer 3: Player
	collision_mask = 1 | 2 | 8 | 64 # Terrain, Building, Enemy, Ship
	floor_max_angle = deg_to_rad(55.0)
	floor_snap_length = 0.35
	floor_constant_speed = true
	floor_stop_on_slope = true
	if visual_root != null:
		_visual_rest_pos = visual_root.position

	survival_stats.initialize(health_component)
	combat_component.initialize(self, survival_stats, skill_component, inventory_component, health_component)

	inventory_component.equipment_changed.connect(_on_equipment_changed)
	health_component.died.connect(_on_player_died)
	health_component.damaged.connect(_on_player_damaged)
	combat_component.attack_performed.connect(_on_attack_performed)
	combat_component.parry_succeeded.connect(_on_parry_succeeded)
	combat_component.bow_charge_changed.connect(_on_bow_charge_changed)
	survival_stats.character_leveled_up.connect(_on_character_leveled_up)
	EventBus.player_xp_earned.connect(_on_player_xp_earned)

	_build_viking_mesh()
	if camera != null and camera.get_node_or_null("CameraAtmospherePost") == null:
		atmosphere_post = CameraAtmospherePost.new()
		atmosphere_post.name = "CameraAtmospherePost"
		camera.add_child(atmosphere_post)
	PixelMaterialLibrary.sync_player_position(global_position)

	# F6-safe fallback if launched in isolation
	if inventory_component.get_item_count(&"stone_axe") == 0 and SaveManager.player_state.is_empty():
		inventory_component.grant_starter_kit()
	_on_equipment_changed()


func _exit_tree() -> void:
	_restore_hit_stop()
	if EventBus.player_xp_earned.is_connected(_on_player_xp_earned):
		EventBus.player_xp_earned.disconnect(_on_player_xp_earned)


func _process(_delta: float) -> void:
	if _hitstop_until_usec > 0 and Time.get_ticks_usec() >= _hitstop_until_usec:
		_restore_hit_stop()
	if _held_torch != null and is_instance_valid(_held_torch) and _held_torch.visible and _held_torch_light != null and is_instance_valid(_held_torch_light):
		var t: float = float(Time.get_ticks_msec()) * 0.001
		_held_torch_light.light_energy = 2.45 + 0.25 * sin(t * 14.0) + 0.14 * sin(t * 23.0)


func trigger_hit_stop(duration_sec: float = 0.045, slow_scale: float = 0.06) -> void:
	if duration_sec <= 0.0:
		return
	if visual_adapter != null:
		visual_adapter.trigger_hitstop(duration_sec)
	# Keep multiplayer simulation unscaled; use local animation freeze instead.
	if NetworkManager.is_multiplayer_active or not is_inside_tree():
		return
	if _hitstop_until_usec == 0:
		_hitstop_prev_scale = Engine.time_scale
	_hitstop_until_usec = maxi(_hitstop_until_usec, Time.get_ticks_usec() + ceili(duration_sec * 1_000_000.0))
	Engine.time_scale = minf(Engine.time_scale, maxf(slow_scale, 0.02))


func _restore_hit_stop() -> void:
	if _hitstop_until_usec > 0:
		Engine.time_scale = _hitstop_prev_scale
		_hitstop_until_usec = 0


func _unhandled_input(event: InputEvent) -> void:
	if ui_blocking_input or health_component.is_dead:
		return

	if DisplayServer.get_name() != "headless" and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			WebPlatformBridge.request_pointer_lock()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey:
			var kev: InputEventKey = event as InputEventKey
			if kev.pressed and not kev.echo:
				var kc: Key = kev.physical_keycode
				if kc not in [KEY_ESCAPE, KEY_TAB, KEY_M, KEY_B, KEY_O, KEY_ENTER, KEY_KP_ENTER, KEY_F5, KEY_QUOTELEFT]:
					WebPlatformBridge.request_pointer_lock()

	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var aim_damp: float = 0.55 if (combat_component != null and combat_component.is_bow_charging()) else 1.0
		var sens: float = MOUSE_SENSITIVITY * ProfileStore.mouse_sensitivity * aim_damp
		var y_sign: float = -1.0 if ProfileStore.invert_y else 1.0
		yaw -= mm.relative.x * sens
		pitch = clampf(pitch - mm.relative.y * sens * y_sign, -1.15, 0.75)
		camera_pivot.rotation = Vector3(pitch, yaw, 0.0)
		return

	if event.is_action_pressed(&"interact"):
		if is_sleeping():
			if not _sleep_wake_lock:
				exit_bed(true)
			get_viewport().set_input_as_handled()
			return
		if current_mount != null and is_instance_valid(current_mount):
			dismount_lox()
		elif current_ship != null and is_instance_valid(current_ship):
			dismount_ship()
		else:
			interaction_component.try_interact(self)
		get_viewport().set_input_as_handled()
		return

	if is_sleeping():
		return

	if event.is_action_pressed(&"forsaken_power"):
		survival_stats.activate_forsaken_power()
		get_viewport().set_input_as_handled()
		return

	# Hotbar 1-8: select / take item out (food is consumed on right-click)
	for i: int in range(8):
		var act: StringName = StringName("hotbar_%d" % (i + 1))
		if event.is_action_pressed(act):
			inventory_component.select_hotbar_slot(i)
			get_viewport().set_input_as_handled()
			return

	# Sailing throttle controls if on a ship
	if current_ship != null and is_instance_valid(current_ship):
		if event.is_action_pressed(&"move_forward"):
			current_ship.call(&"adjust_throttle", 1)
		elif event.is_action_pressed(&"move_back"):
			current_ship.call(&"adjust_throttle", -1)
		return

	# Combat / Building inputs
	var active_item: ItemData = inventory_component.get_active_hotbar_item()
	var hammer_active: bool = active_item != null and active_item.is_hammer

	if hammer_active and build_system != null:
		if event.is_action_pressed(&"attack_primary"):
			build_system.call(&"try_place_piece", self)
		elif event.is_action_pressed(&"block_secondary"):
			build_system.call(&"try_dismantle_piece", self)
		elif event.is_action_pressed(&"rotate_left"):
			build_system.call(&"rotate_step", -1)
		elif event.is_action_pressed(&"rotate_right"):
			build_system.call(&"rotate_step", 1)
		elif event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				build_system.call(&"rotate_step", 1)
			elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				build_system.call(&"rotate_step", -1)
		return

	if event.is_action_pressed(&"block_secondary") and active_item != null and active_item.category == ItemData.Category.FOOD:
		inventory_component.use_slot(inventory_component.active_hotbar_index, survival_stats)
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed(&"attack_primary"):
		combat_component.begin_primary_action(camera.global_position, -camera.global_transform.basis.z)
	elif event.is_action_released(&"attack_primary"):
		combat_component.release_bow_shot(-camera.global_transform.basis.z, camera.global_position)
	elif event.is_action_pressed(&"attack_special"):
		combat_component.perform_secondary_attack(camera.global_position, -camera.global_transform.basis.z)
	elif event.is_action_pressed(&"block_secondary"):
		combat_component.set_blocking(true)
	elif event.is_action_released(&"block_secondary"):
		combat_component.set_blocking(false)


func _physics_process(delta: float) -> void:
	_tick_xp_light_fx(delta)
	PixelMaterialLibrary.sync_player_position(global_position)
	if health_component.is_dead:
		return

	if is_sleeping():
		velocity = Vector3.ZERO
		if not ui_blocking_input and not _sleep_wake_lock:
			var wake_vec: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
			if wake_vec.length_squared() > 0.01 or Input.is_action_just_pressed(&"jump"):
				exit_bed(true)
				return
		_sync_network_player_state(delta)
		return

	if current_mount != null and is_instance_valid(current_mount):
		_process_lox_mount(delta)
		return

	if current_ship != null and is_instance_valid(current_ship):
		_process_sailing_mount(delta)
		return

	_process_movement(delta)
	_update_aim_camera(delta)
	interaction_component.scan(camera, self)

	_env_check_timer += delta
	if _env_check_timer >= 0.5:
		_env_check_timer = 0.0
		_update_environment_status()

	_sync_network_player_state(delta)


func _process_movement(delta: float) -> void:
	var input_vec: Vector2 = Vector2.ZERO
	if not ui_blocking_input:
		input_vec = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")

	var cam_basis: Basis = Basis(Vector3.UP, yaw)
	var move_dir: Vector3 = (cam_basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()

	var water_y: float = OceanPlane.sample_wave_height(global_position.x, global_position.z, Time.get_ticks_msec() * 0.001)
	is_swimming = global_position.y < water_y - 0.65
	if is_swimming:
		_water_submerge_time += delta
	else:
		_water_submerge_time = 0.0
		_drown_tick_timer = 0.0
	if is_swimming and combat_component.is_bow_charging():
		combat_component.cancel_bow_charge()

	# Dodge Roll: Block + Space
	if not ui_blocking_input and combat_component.is_blocking and Input.is_action_just_pressed(&"jump") and _dodge_timer <= 0.0 and is_on_floor():
		if survival_stats.consume_stamina(15.0):
			_dodge_timer = 0.42
			_dodge_direction = move_dir if move_dir.length_squared() > 0.01 else -cam_basis.z
			health_component.grant_iframes(0.38)
			_reset_fall_state()
			ProceduralAudio.play_sfx(&"swing", -9.0)
			NetworkManager.broadcast_player_action(NetworkManager.PlayerActionId.DODGE_ROLL)

	if _dodge_timer > 0.0:
		_dodge_timer -= delta
		velocity.x = _dodge_direction.x * 11.5
		velocity.z = _dodge_direction.z * 11.5
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		else:
			velocity.y = 0.0
		move_and_slide()
		return

	var encumbered: bool = inventory_component.is_encumbered(survival_stats.get_extra_carry_weight())
	var is_aiming_bow: bool = combat_component.is_bow_charging()
	is_sneaking = not ui_blocking_input and Input.is_action_pressed(&"sneak")
	var wants_sprint: bool = not ui_blocking_input and not is_aiming_bow and Input.is_action_pressed(&"sprint") and move_dir.length_squared() > 0.01 and not is_sneaking and not encumbered

	if _encumbered_msg_timer > 0.0:
		_encumbered_msg_timer -= delta
	if _wishbone_ping_timer > 0.0:
		_wishbone_ping_timer -= delta

	var target_speed: float = WALK_SPEED * survival_stats.get_move_speed_multiplier()
	if encumbered:
		target_speed = minf(target_speed * 0.42, 2.0)
		if move_dir.length_squared() > 0.01:
			survival_stats.drain_stamina_continuous(10.0, delta)
			if _encumbered_msg_timer <= 0.0:
				_encumbered_msg_timer = 6.0
				EventBus.notification_posted.emit("Encumbered! Store items in a Chest or drop items.", Color(0.95, 0.62, 0.25))
	elif is_swimming:
		target_speed = SWIM_SPEED * skill_component.get_swim_speed_multiplier()
		if move_dir.length_squared() > 0.01:
			var swim_drain: float = SWIM_STAMINA_DRAIN_PER_SEC * skill_component.get_stamina_cost_multiplier(&"swimming")
			if survival_stats.drain_stamina_continuous(swim_drain, delta):
				skill_component.gain_xp(&"swimming", delta * 0.8, survival_stats.is_rested())
		if _water_submerge_time >= WATER_DAMAGE_DELAY_SECONDS and survival_stats.stamina <= 0.0:
			# Drowning damage only after 3 continuous minutes in water with depleted stamina
			_drown_tick_timer += delta
			if _drown_tick_timer >= 1.0:
				_drown_tick_timer -= 1.0
				var drown: DamageData = DamageData.create(DROWN_DAMAGE_PER_SEC, DamageData.DamageType.BLUNT, 0.0, 0.0)
				health_component.take_damage(drown)
		else:
			_drown_tick_timer = 0.0
	elif wants_sprint:
		var sprint_drain: float = 11.0 * skill_component.get_stamina_cost_multiplier(&"running") * survival_stats.get_sprint_jump_stamina_multiplier()
		if survival_stats.drain_stamina_continuous(sprint_drain, delta):
			target_speed = SPRINT_SPEED * skill_component.get_sprint_speed_multiplier() * survival_stats.get_move_speed_multiplier()
			skill_component.gain_xp(&"running", delta * 0.9, survival_stats.is_rested())
	elif is_sneaking:
		target_speed = SNEAK_SPEED
		if move_dir.length_squared() > 0.01:
			var sneak_drain: float = 4.0 * skill_component.get_stamina_cost_multiplier(&"sneaking")
			if survival_stats.drain_stamina_continuous(sneak_drain, delta):
				skill_component.gain_xp(&"sneaking", delta * 0.7, survival_stats.is_rested())
	if is_aiming_bow:
		target_speed *= 0.55

	if move_dir.length_squared() > 0.01:
		velocity.x = lerpf(velocity.x, move_dir.x * target_speed, 12.0 * delta)
		velocity.z = lerpf(velocity.z, move_dir.z * target_speed, 12.0 * delta)
		var target_yaw: float = yaw if is_aiming_bow else atan2(-move_dir.x, -move_dir.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, 12.0 * delta)
	else:
		velocity.x = lerpf(velocity.x, 0.0, 14.0 * delta)
		velocity.z = lerpf(velocity.z, 0.0, 14.0 * delta)
		if is_aiming_bow:
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, yaw, 1.0 - exp(-16.0 * delta))

	# Vertical physics (strictly no gravity applied when is_on_floor() per godot-master)
	if is_swimming:
		velocity.y = lerpf(velocity.y, (water_y - 0.65 - global_position.y) * 5.0, 8.0 * delta)
	elif is_on_floor():
		velocity.y = 0.0
		if not ui_blocking_input and Input.is_action_just_pressed(&"jump") and not combat_component.is_blocking:
			var jump_cost: float = 10.0 * skill_component.get_stamina_cost_multiplier(&"jumping") * survival_stats.get_sprint_jump_stamina_multiplier()
			if survival_stats.consume_stamina(jump_cost):
				velocity.y = JUMP_VELOCITY * skill_component.get_jump_height_multiplier()
				skill_component.gain_xp(&"jumping", 0.9, survival_stats.is_rested())
	else:
		velocity.y -= GRAVITY * delta

	move_and_slide()
	var in_deep_water: bool = (water_y - global_position.y) >= 0.6
	_update_fall_damage(delta, in_deep_water, current_mount != null or current_ship != null)
	_animate_viking_rig(delta, move_dir.length_squared() > 0.01)


func _process_sailing_mount(delta: float) -> void:
	var steer: float = 0.0
	if not ui_blocking_input:
		steer = Input.get_axis(&"move_right", &"move_left")
	current_ship.call(&"set_rudder_input", steer, survival_stats.is_forsaken_active(&"moder"))
	var helm_pos: Vector3 = current_ship.call(&"get_helm_world_position")
	global_position = helm_pos
	visual_root.rotation.y = (current_ship as Node3D).rotation.y
	_sync_network_player_state(delta)


func mount_ship(ship: Node) -> void:
	current_ship = ship
	_reset_fall_state()
	EventBus.task_event_triggered.emit(&"ship_sailed", StringName(String(ship.get(&"vessel_type"))), 1)
	EventBus.notification_posted.emit("Piloting %s — [W/S] Sail Throttle, [A/D] Rudder, [E] Leave Helm" % String(ship.get(&"display_name")), Color(0.55, 0.88, 1.0))


func dismount_ship() -> void:
	if current_ship != null and is_instance_valid(current_ship):
		current_ship.call(&"release_helm")
		global_position += Vector3(0.0, 1.2, 0.0)
	current_ship = null
	EventBus.sailing_state_changed.emit(false, "", 0, 0.0, 0.0)


func mount_lox(lox: EnemyBase) -> void:
	if lox == null or lox.tameable == null:
		return
	current_mount = lox
	lox.rider = self
	_reset_fall_state()
	EventBus.mount_state_changed.emit(true, lox.display_name, lox.tameable.mount_stamina, lox.tameable.mount_stamina_max)
	EventBus.task_event_triggered.emit(&"mount_ridden", &"lox", 1)
	EventBus.notification_posted.emit("Riding %s — [WASD] Move, [Shift] Sprint, [Space/LMB] Stomp, [E] Dismount" % lox.display_name, Color(0.95, 0.84, 0.45))


func dismount_lox() -> void:
	if current_mount != null and is_instance_valid(current_mount):
		current_mount.rider = null
		global_position = current_mount.global_position + Vector3(1.6, 0.8, 0.0)
	current_mount = null
	EventBus.mount_state_changed.emit(false, "", 0.0, 1.0)


func _process_lox_mount(delta: float) -> void:
	var input_vec: Vector2 = Vector2.ZERO
	var wants_sprint: bool = false
	var wants_stomp: bool = false
	if not ui_blocking_input:
		input_vec = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
		wants_sprint = Input.is_action_pressed(&"sprint")
		wants_stomp = Input.is_action_just_pressed(&"jump") or Input.is_action_just_pressed(&"attack_primary")
	var cam_basis: Basis = Basis(Vector3.UP, yaw)
	var move_dir: Vector3 = (cam_basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()
	current_mount.apply_rider_control(move_dir, wants_sprint, wants_stomp, delta)
	global_position = current_mount.get_saddle_world_position()
	visual_root.rotation.y = current_mount.rotation.y
	if current_mount.tameable != null:
		EventBus.mount_state_changed.emit(true, current_mount.display_name, current_mount.tameable.mount_stamina, current_mount.tameable.mount_stamina_max)
	_sync_network_player_state(delta)


func receive_damage(data: DamageData, attacker: Node = null) -> float:
	var dealt: float = combat_component.process_incoming_attack(data, attacker)
	if dealt > 0.0:
		DamagePopup3D.spawn(get_tree().current_scene, global_position, "-%d" % int(round(dealt)), &"normal")
	return dealt


func give_item(item_id: StringName, amount: int) -> bool:
	return inventory_component.add_item(item_id, amount)


func get_nearby_crafting_stations() -> Array[StringName]:
	var stations: Array[StringName] = []
	for node: Node in get_tree().get_nodes_in_group(&"crafting_stations"):
		if node is Node3D and (node as Node3D).global_position.distance_to(global_position) <= 20.0:
			var st: StringName = node.get(&"provides_station")
			if st != &"" and not stations.has(st):
				stations.append(st)
	return stations


func set_respawn_point(pos: Vector3) -> void:
	respawn_position = pos
	EventBus.notification_posted.emit("Spawn point set to Bed!", Color(0.65, 0.95, 0.65))


func is_sleeping() -> bool:
	return sleeping_bed != null and is_instance_valid(sleeping_bed)


func set_sleep_wake_lock(locked: bool) -> void:
	_sleep_wake_lock = locked


func enter_bed(bed: Node3D) -> void:
	if bed == null or is_sleeping() or health_component.is_dead:
		return
	dismount_lox()
	dismount_ship()
	_pre_sleep_pos = global_position
	sleeping_bed = bed
	velocity = Vector3.ZERO
	_reset_fall_state()
	global_position = bed.global_position + Vector3(0.0, 0.54, 0.0)
	if visual_root != null:
		var bed_yaw: float = bed.global_rotation.y
		visual_root.global_basis = Basis(Vector3.UP, bed_yaw) * Basis(Vector3.RIGHT, PI * 0.5)
		visual_root.position = Basis(Vector3.UP, bed_yaw) * Vector3(0.0, 0.06, -0.82)
	if visual_adapter != null:
		visual_adapter.set_sleeping_pose(true)


func exit_bed(notify_network: bool = true) -> void:
	if sleeping_bed == null:
		return
	var bed_ref: Node3D = sleeping_bed
	sleeping_bed = null
	if visual_root != null:
		visual_root.position = _visual_rest_pos
		visual_root.rotation = Vector3.ZERO
	if visual_adapter != null:
		visual_adapter.set_sleeping_pose(false)
	if is_instance_valid(bed_ref):
		if _pre_sleep_pos.distance_to(bed_ref.global_position) <= 4.5:
			global_position = _pre_sleep_pos
		else:
			global_position = bed_ref.global_position + Vector3(1.2, 0.25, 0.0)
	velocity = Vector3.ZERO
	_reset_fall_state()
	if notify_network:
		NetworkManager.set_local_sleeping(false)


func snap_to_ground(target_y: float) -> void:
	global_position.y = target_y
	velocity = Vector3.ZERO
	_reset_fall_state()


static func compute_fall_damage(
	raw_drop: float,
	floor_normal_y: float,
	is_crouching: bool,
	safe_h: float = 6.0,
	per_m: float = 4.5,
	quad: float = 0.25,
	max_dmg: float = 65.0,
	slope_m: float = 0.65,
	crouch_m: float = 0.75
) -> int:
	var eff_drop: float = maxf(0.0, raw_drop) * (slope_m if (floor_normal_y > 0.55 and floor_normal_y < 0.85) else 1.0)
	if eff_drop <= safe_h:
		return 0
	var excess: float = eff_drop - safe_h
	var dmg: float = excess * per_m + (excess * excess) * quad
	if is_crouching:
		dmg *= crouch_m
	dmg = clampf(dmg, 0.0, max_dmg)
	return roundi(dmg) if dmg >= 1.0 else 0


func _update_fall_damage(delta: float, in_deep_water: bool, is_mounted: bool) -> void:
	_fall_cd = maxf(0.0, _fall_cd - delta)
	if in_deep_water or is_mounted:
		_reset_fall_state()
		return
	if is_on_floor():
		if _is_falling and _air_time >= fall_min_air_time and _fall_cd <= 0.0:
			var raw_drop: float = maxf(0.0, _fall_peak_y - global_position.y)
			var crouching: bool = not ui_blocking_input and Input.is_action_pressed(&"sneak")
			var dmg_int: int = compute_fall_damage(
				raw_drop, get_floor_normal().y, crouching,
				safe_fall_height, fall_dmg_per_meter, fall_quad_factor,
				max_fall_damage, slope_fall_mult, crouch_roll_mult
			)
			if dmg_int > 0:
				apply_fall_damage(dmg_int)
				_fall_cd = fall_damage_cooldown
		_reset_fall_state()
	else:
		_air_time += delta
		if not _is_falling:
			_is_falling = true
			_fall_peak_y = global_position.y
		elif global_position.y > _fall_peak_y:
			_fall_peak_y = global_position.y


func _reset_fall_state() -> void:
	_is_falling = false
	_air_time = 0.0
	_fall_peak_y = global_position.y


func apply_fall_damage(amount: int) -> void:
	if amount <= 0:
		return
	var dmg: DamageData = DamageData.create(float(amount), DamageData.DamageType.BLUNT, 0.0, 0.0)
	health_component.take_damage(dmg)
	DamagePopup3D.spawn(get_tree().current_scene, global_position, "FALL -%d" % amount, &"normal")


func _update_environment_status() -> void:
	if not active_dungeon.is_empty():
		var d_near_fire: bool = false
		var d_comfort_groups: Dictionary = {}
		var d_comfort_total: int = 1
		for p: Node in get_tree().get_nodes_in_group(&"build_pieces"):
			if not (p is Node3D):
				continue
			if (p as Node3D).global_position.distance_to(global_position) <= 10.0:
				if p.has_method(&"is_lit_fire") and bool(p.call(&"is_lit_fire")):
					d_near_fire = true
				var dc_bonus: int = int(p.get(&"comfort_bonus"))
				var dc_group: StringName = p.get(&"comfort_group")
				if dc_bonus > 0 and dc_group != &"":
					d_comfort_groups[dc_group] = maxi(int(d_comfort_groups.get(dc_group, 0)), dc_bonus)
		for dv: Variant in d_comfort_groups.values():
			d_comfort_total += int(dv)
		survival_stats.update_environment(
			WorldSeedGenerator.Biome.MEADOWS,
			false,
			inventory_component.has_frost_resist_gear(),
			d_near_fire,
			true,
			false,
			d_comfort_total,
			0.0
		)
		return

	var streamer: Node = get_tree().get_first_node_in_group(&"world_streamer")
	var biome: WorldSeedGenerator.Biome = WorldSeedGenerator.Biome.MEADOWS
	if streamer != null and streamer.has_method(&"get_biome_at"):
		biome = streamer.call(&"get_biome_at", global_position.x, global_position.z)

	var in_water: bool = global_position.y < WorldSeedGenerator.SEA_LEVEL - 0.1
	var near_fire: bool = false
	var comfort_groups: Dictionary = {}
	var comfort_total: int = 1

	for p: Node in get_tree().get_nodes_in_group(&"build_pieces"):
		if not (p is Node3D):
			continue
		var dist: float = (p as Node3D).global_position.distance_to(global_position)
		if dist <= 10.0:
			if p.has_method(&"is_lit_fire") and bool(p.call(&"is_lit_fire")):
				near_fire = true
			var c_bonus: int = int(p.get(&"comfort_bonus"))
			var c_group: StringName = p.get(&"comfort_group")
			if c_bonus > 0 and c_group != &"":
				comfort_groups[c_group] = maxi(int(comfort_groups.get(c_group, 0)), c_bonus)

	for v: Variant in comfort_groups.values():
		comfort_total += int(v)

	# Roof shelter raycast upward (includes Layer 1 ruins and Layer 2 buildings)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0.0, 1.5, 0.0),
		global_position + Vector3(0.0, 8.0, 0.0),
		1 | 2
	)
	var sheltered: bool = not space.intersect_ray(ray).is_empty()

	if in_water and biome == WorldSeedGenerator.Biome.ASHLANDS and current_ship == null:
		survival_stats.add_status_effect(&"burning", 2.0)

	if biome == WorldSeedGenerator.Biome.MOUNTAINS and inventory_component.has_item(&"wishbone", 1) and _wishbone_ping_timer <= 0.0:
		_wishbone_ping_timer = 12.0
		EventBus.notification_posted.emit("Wishbone resonates — Silver veins lie nearby in the Mountains!", Color(0.84, 0.94, 1.0))

	survival_stats.update_environment(
		biome,
		in_water,
		inventory_component.has_frost_resist_gear(),
		near_fire,
		sheltered,
		false,
		comfort_total,
		global_position.y
	)


func _update_aim_camera(delta: float) -> void:
	if spring_arm == null or camera == null or camera_pivot == null:
		return
	var aiming: bool = combat_component != null and combat_component.is_bow_charging()
	var charge_t: float = clampf(0.45 + combat_component.get_bow_charge() * 0.55, 0.0, 1.0) if aiming else 0.0
	var rate: float = 11.0 if aiming else 9.0
	var k: float = 1.0 - exp(-rate * delta)
	var target_spring: float = lerpf(CAM_DEFAULT_SPRING, CAM_AIM_SPRING, charge_t) if aiming else CAM_DEFAULT_SPRING
	var target_fov: float = lerpf(CAM_DEFAULT_FOV, CAM_AIM_FOV, charge_t) if aiming else CAM_DEFAULT_FOV
	var target_pivot_y: float = CAM_AIM_PIVOT_Y if aiming else CAM_DEFAULT_PIVOT_Y
	var target_shoulder_x: float = CAM_AIM_SHOULDER_X if aiming else 0.0
	spring_arm.spring_length = lerpf(spring_arm.spring_length, target_spring, k)
	spring_arm.position.x = lerpf(spring_arm.position.x, target_shoulder_x, k)
	camera_pivot.position.y = lerpf(camera_pivot.position.y, target_pivot_y, k)
	camera.fov = lerpf(camera.fov, target_fov, k)


func _on_bow_charge_changed(ratio: float, active: bool) -> void:
	if visual_adapter != null:
		visual_adapter.set_bow_aiming(active)
		if active and not _was_bow_charging and not visual_adapter._has_bow_aim:
			visual_adapter.play_upper_action(&"Bow_Draw")
	_update_nocked_arrow(ratio, active)
	_was_bow_charging = active


func _update_nocked_arrow(ratio: float, active: bool) -> void:
	if not active:
		if _nocked_arrow != null and is_instance_valid(_nocked_arrow):
			_nocked_arrow.visible = false
		return
	if visual_adapter == null or not visual_adapter.has_gltf_skeleton():
		return
	var hand_l: BoneAttachment3D = visual_adapter.get_socket(&"Socket_Hand_L")
	if hand_l == null:
		return
	if _nocked_arrow == null or not is_instance_valid(_nocked_arrow) or _nocked_arrow.get_parent() != hand_l:
		if _nocked_arrow != null and is_instance_valid(_nocked_arrow):
			_nocked_arrow.queue_free()
		_nocked_arrow = Node3D.new()
		_nocked_arrow.name = "NockedArrow"
		var shaft: MeshInstance3D = MeshInstance3D.new()
		var sm: CylinderMesh = CylinderMesh.new()
		sm.top_radius = 0.018
		sm.bottom_radius = 0.018
		sm.height = 0.92
		sm.radial_segments = 6
		shaft.mesh = sm
		shaft.rotation_degrees.x = 90.0
		shaft.material_override = PixelMaterialLibrary.get_material(&"nocked_shaft", Color(0.58, 0.40, 0.22))
		_nocked_arrow.add_child(shaft)

		var tip: MeshInstance3D = MeshInstance3D.new()
		var tm: CylinderMesh = CylinderMesh.new()
		tm.top_radius = 0.0
		tm.bottom_radius = 0.048
		tm.height = 0.18
		tm.radial_segments = 4
		tip.mesh = tm
		tip.position = Vector3(0.0, 0.0, -0.52)
		tip.rotation_degrees.x = -90.0
		_nocked_tip_mat = StandardMaterial3D.new()
		_nocked_tip_mat.albedo_color = Color(0.95, 0.88, 0.65)
		_nocked_tip_mat.emission_enabled = true
		_nocked_tip_mat.emission = Color(1.0, 0.78, 0.34)
		_nocked_tip_mat.emission_energy_multiplier = 0.8
		tip.material_override = _nocked_tip_mat
		_nocked_arrow.add_child(tip)
		hand_l.add_child(_nocked_arrow)
	_nocked_arrow.visible = true
	_nocked_arrow.position = Vector3(0.0, 0.04, lerpf(-0.08, 0.22, clampf(ratio, 0.0, 1.0)))
	if _nocked_tip_mat != null:
		var charged: bool = ratio >= 0.85
		_nocked_tip_mat.emission_energy_multiplier = lerpf(0.6, 2.8 if charged else 1.5, clampf(ratio, 0.0, 1.0))


func _on_player_xp_earned(amount: int, reason: String) -> void:
	if survival_stats == null or amount <= 0:
		return
	var gained: int = survival_stats.add_character_xp(amount, reason)
	play_xp_light_effect(gained > 0, amount)


func _on_character_leveled_up(_new_level: int, levels_gained: int) -> void:
	if skill_component != null and levels_gained > 0:
		skill_component.add_skill_points(levels_gained * SkillComponent.SKILL_POINTS_PER_LEVEL)


func play_xp_light_effect(is_level_up: bool, xp_amount: int = 0) -> void:
	_ensure_xp_light_fx()
	PlayerController.start_xp_light_fx(_xp_fx, is_level_up)
	if is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		var label_txt: String = ("LEVEL UP! LV.%d" % survival_stats.character_level) if is_level_up else ("+%d XP" % xp_amount)
		DamagePopup3D.spawn(get_tree().current_scene, global_position + Vector3(0.0, 1.35, 0.0), label_txt, &"crit" if is_level_up else &"parry")
	NetworkManager.broadcast_player_action(NetworkManager.PlayerActionId.LEVEL_UP if is_level_up else NetworkManager.PlayerActionId.XP_GAIN)


func _ensure_xp_light_fx() -> void:
	if _xp_fx_root != null and is_instance_valid(_xp_fx_root):
		return
	_xp_fx = PlayerController.create_xp_light_fx(self)
	_xp_fx_root = _xp_fx["root"] as Node3D
	_xp_fx_light = _xp_fx["light"] as OmniLight3D


func _tick_xp_light_fx(delta: float) -> void:
	PlayerController.tick_xp_light_fx(_xp_fx, delta)


static func create_xp_light_fx(parent: Node3D) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "XpLightFx"
	root.visible = false
	parent.add_child(root)

	var light: OmniLight3D = OmniLight3D.new()
	light.position = Vector3(0.0, 1.15, 0.0)
	light.shadow_enabled = false
	light.light_color = Color(1.0, 0.84, 0.34)
	light.omni_range = 4.5
	light.light_energy = 0.0
	root.add_child(light)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(1.0, 0.82, 0.28, 0.32)

	var pillar: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.62
	cm.bottom_radius = 0.62
	cm.height = 2.0
	cm.radial_segments = 16
	cm.cap_top = false
	cm.cap_bottom = false
	pillar.mesh = cm
	pillar.position = Vector3(0.0, 1.0, 0.0)
	pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pillar.material_override = mat
	root.add_child(pillar)

	var ring: MeshInstance3D = MeshInstance3D.new()
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = 0.52
	tm.outer_radius = 0.68
	ring.mesh = tm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.material_override = mat
	root.add_child(ring)

	var motes: Array[MeshInstance3D] = []
	var mm: SphereMesh = SphereMesh.new()
	mm.radius = 0.05
	mm.height = 0.10
	for _i: int in range(6):
		var mote: MeshInstance3D = MeshInstance3D.new()
		mote.mesh = mm
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mote.material_override = mat
		root.add_child(mote)
		motes.append(mote)

	return {
		"root": root,
		"light": light,
		"pillar": pillar,
		"ring": ring,
		"motes": motes,
		"mat": mat,
		"timer": 0.0,
		"duration": 0.85,
		"is_level_up": false,
	}


static func start_xp_light_fx(fx: Dictionary, is_level_up: bool) -> void:
	if fx.is_empty():
		return
	var dur: float = 1.65 if is_level_up else 0.85
	fx["is_level_up"] = is_level_up
	fx["duration"] = dur
	fx["timer"] = dur
	var root: Node3D = fx.get("root", null) as Node3D
	if root != null and is_instance_valid(root):
		root.visible = true
	var light: OmniLight3D = fx.get("light", null) as OmniLight3D
	if light != null and is_instance_valid(light):
		light.light_color = Color(1.0, 0.96, 0.62) if is_level_up else Color(1.0, 0.84, 0.34)
		light.omni_range = 7.5 if is_level_up else 4.5
		light.light_energy = 3.2 if is_level_up else 1.8
	var mat: StandardMaterial3D = fx.get("mat", null) as StandardMaterial3D
	if mat != null:
		mat.albedo_color = Color(1.0, 0.94, 0.48, 0.48) if is_level_up else Color(1.0, 0.82, 0.28, 0.30)


static func tick_xp_light_fx(fx: Dictionary, delta: float) -> void:
	if fx.is_empty():
		return
	var timer: float = float(fx.get("timer", 0.0))
	if timer <= 0.0:
		return
	timer = maxf(0.0, timer - delta)
	fx["timer"] = timer
	var dur: float = maxf(0.01, float(fx.get("duration", 0.85)))
	var is_lv: bool = bool(fx.get("is_level_up", false))
	var t: float = 1.0 - (timer / dur)
	var fade: float = maxf(0.0, 1.0 - t)
	var light: OmniLight3D = fx.get("light", null) as OmniLight3D
	if light != null and is_instance_valid(light):
		light.light_energy = (3.2 if is_lv else 1.8) * fade
	var mat: StandardMaterial3D = fx.get("mat", null) as StandardMaterial3D
	if mat != null:
		mat.albedo_color.a = (0.48 if is_lv else 0.30) * fade
	var ring: MeshInstance3D = fx.get("ring", null) as MeshInstance3D
	if ring != null and is_instance_valid(ring):
		ring.position.y = lerpf(0.15, 2.35 if is_lv else 1.75, t)
		var rs: float = lerpf(0.85, 1.65 if is_lv else 1.25, t)
		ring.scale = Vector3(rs, 1.0, rs)
	var pillar: MeshInstance3D = fx.get("pillar", null) as MeshInstance3D
	if pillar != null and is_instance_valid(pillar):
		var ps: float = lerpf(0.9, 1.25 if is_lv else 1.05, t)
		pillar.scale = Vector3(ps, 1.0, ps)
	var motes: Array = fx.get("motes", []) as Array
	for i: int in range(motes.size()):
		var mote: MeshInstance3D = motes[i] as MeshInstance3D
		if mote != null and is_instance_valid(mote):
			var ang: float = t * TAU * 1.8 + float(i) * (TAU / float(motes.size()))
			var r: float = 0.72 + (0.28 * t if is_lv else 0.12 * t)
			mote.position = Vector3(cos(ang) * r, 0.25 + t * 2.0 + float(i % 2) * 0.2, sin(ang) * r)
	if timer <= 0.0:
		var root: Node3D = fx.get("root", null) as Node3D
		if root != null and is_instance_valid(root):
			root.visible = false
		if light != null and is_instance_valid(light):
			light.light_energy = 0.0


func _on_equipment_changed() -> void:
	health_component.armor = inventory_component.get_total_armor()
	var active_it: ItemData = inventory_component.get_active_hotbar_item()
	var holding_food: bool = active_it != null and active_it.category == ItemData.Category.FOOD
	var eq_w: ItemData = inventory_component.get_equipped_weapon_data()
	var holding_torch: bool = (not holding_food) and eq_w != null and eq_w.id == &"torch"
	if _right_arm != null:
		_right_arm.visible = holding_food or eq_w != null
	if _left_shield != null:
		_left_shield.visible = inventory_component.get_equipped_shield_data() != null
	if visual_adapter != null and visual_adapter.has_gltf_skeleton():
		VisualRigAdapter.sync_player_equipment(visual_adapter, inventory_component)
		if holding_food or holding_torch:
			visual_adapter.equip_socket_path(&"Socket_Hand_R", "")
		visual_adapter.set_weapon_stance(AnimationDriver.WeaponStance.UNARMED if holding_food else AnimationDriver.stance_for_item(eq_w))
	_sync_held_torch_and_food(holding_torch, holding_food, active_it)


func _get_hand_prop_parent() -> Node3D:
	if visual_adapter != null and visual_adapter.has_gltf_skeleton():
		var sock: BoneAttachment3D = visual_adapter.get_socket(&"Socket_Hand_R")
		if sock != null:
			return sock
	return _right_arm if _right_arm != null else visual_root


func _sync_held_torch_and_food(holding_torch: bool, holding_food: bool, food_item: ItemData) -> void:
	var parent_node: Node3D = _get_hand_prop_parent()
	if parent_node == null:
		return
	if holding_torch:
		if _held_torch == null or not is_instance_valid(_held_torch):
			_held_torch = PlayerController.create_held_torch_node()
			_held_torch_light = _held_torch.get_node_or_null("TorchLight") as OmniLight3D
			parent_node.add_child(_held_torch)
		_held_torch.visible = true
	elif _held_torch != null and is_instance_valid(_held_torch):
		_held_torch.visible = false

	if holding_food and food_item != null:
		if _held_food == null or not is_instance_valid(_held_food):
			_held_food = MeshInstance3D.new()
			_held_food.name = "HeldFoodProp"
			var fm: SphereMesh = SphereMesh.new()
			fm.radius = 0.11
			fm.height = 0.18
			fm.radial_segments = 10
			fm.rings = 6
			_held_food.mesh = fm
			_held_food.position = Vector3(0.0, 0.04, -0.14)
			_held_food.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent_node.add_child(_held_food)
		_held_food.material_override = PixelMaterialLibrary.get_material(food_item.id, food_item.icon_color, 0.75)
		_held_food.visible = true
	elif _held_food != null and is_instance_valid(_held_food):
		_held_food.visible = false


static func create_held_torch_node() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "HeldTorch"
	root.position = Vector3(0.0, 0.08, -0.14)
	root.rotation_degrees = Vector3(-28.0, 0.0, 0.0)

	var shaft: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.036
	cm.bottom_radius = 0.026
	cm.height = 0.62
	cm.radial_segments = 8
	shaft.mesh = cm
	shaft.position = Vector3(0.0, 0.18, 0.0)
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shaft.material_override = PixelMaterialLibrary.get_material(&"torch_wood", Color(0.42, 0.25, 0.12), 0.9)
	root.add_child(shaft)

	var flame: MeshInstance3D = MeshInstance3D.new()
	var fm: SphereMesh = SphereMesh.new()
	fm.radius = 0.085
	fm.height = 0.20
	fm.radial_segments = 8
	fm.rings = 6
	flame.mesh = fm
	flame.position = Vector3(0.0, 0.54, 0.0)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fmat: StandardMaterial3D = StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color(1.0, 0.78, 0.24)
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.56, 0.14)
	fmat.emission_energy_multiplier = 2.4
	flame.material_override = fmat
	root.add_child(flame)

	var light: OmniLight3D = OmniLight3D.new()
	light.name = "TorchLight"
	light.position = Vector3(0.0, 0.62, 0.0)
	light.shadow_enabled = false
	light.light_color = Color(1.0, 0.64, 0.24)
	light.light_energy = 2.6
	light.omni_range = 15.0
	light.omni_attenuation = 1.4
	root.add_child(light)
	return root


func _on_player_damaged(final_dmg: float, data: DamageData, _tag: StringName) -> void:
	if final_dmg > 0.0:
		ProceduralAudio.play_sfx(&"hit_flesh", -5.0)
		var action_id: int = NetworkManager.PlayerActionId.HIT_STAGGER
		if data != null and visual_root != null:
			var local_dir: Vector3 = visual_root.global_transform.basis.inverse() * data.knockback_direction
			if local_dir.z > 0.25:
				action_id = NetworkManager.PlayerActionId.HIT_BACK
			elif local_dir.z < -0.25:
				action_id = NetworkManager.PlayerActionId.HIT_FRONT
			if visual_adapter != null:
				visual_adapter.play_directional_hit(local_dir)
		NetworkManager.broadcast_player_action(action_id)


func _on_parry_succeeded(_attacker: Node) -> void:
	NetworkManager.broadcast_player_action(NetworkManager.PlayerActionId.PARRY_SUCCESS)


func _on_attack_performed(_step: int, _secondary: bool, _wname: StringName) -> void:
	_swing_anim_timer = 0.28
	if visual_root != null:
		visual_root.rotation.y = yaw
	var action_id: int = NetworkManager.PlayerActionId.ATTACK_1 if _step <= 1 else (NetworkManager.PlayerActionId.ATTACK_2 if _step == 2 else NetworkManager.PlayerActionId.ATTACK_3)
	if _secondary:
		action_id = NetworkManager.PlayerActionId.ATTACK_HEAVY
	var clip: StringName = &"Attack_1" if _step <= 1 else (&"Attack_2" if _step == 2 else &"Attack_3")
	var active_w: ItemData = inventory_component.get_equipped_weapon_data()
	if active_w != null and active_w.category in [ItemData.Category.STAFF_ELEMENTAL, ItemData.Category.STAFF_BLOOD]:
		clip = &"Cast_Magic"
		action_id = NetworkManager.PlayerActionId.CAST_MAGIC
	elif active_w != null and active_w.category == ItemData.Category.BOW:
		clip = &"Bow_Shoot" if (visual_adapter != null and visual_adapter._action_clips.has(&"Bow_Shoot")) else &"Bow_Draw"
		action_id = NetworkManager.PlayerActionId.BOW_SHOOT
	if visual_adapter != null:
		visual_adapter.play_upper_action(clip)
	NetworkManager.broadcast_player_action(action_id)


func _find_standing_ship() -> ShipController:
	if current_ship is ShipController and is_instance_valid(current_ship):
		return current_ship as ShipController
	for i: int in range(get_slide_collision_count()):
		var col: KinematicCollision3D = get_slide_collision(i)
		if col != null and col.get_collider() is ShipController:
			return col.get_collider() as ShipController
	return null


func _build_state_flags(standing_ship: ShipController) -> int:
	var fl: int = NetworkManager.PlayerStateFlag.NONE
	if health_component != null and health_component.is_dead:
		return NetworkManager.PlayerStateFlag.DEAD
	if is_sleeping():
		fl |= NetworkManager.PlayerStateFlag.SLEEPING
	if is_sneaking:
		fl |= NetworkManager.PlayerStateFlag.CROUCHING
	if combat_component != null:
		if combat_component.is_blocking:
			fl |= NetworkManager.PlayerStateFlag.BLOCKING
		if combat_component.is_bow_charging():
			fl |= NetworkManager.PlayerStateFlag.BOW_DRAWN
	if is_swimming:
		fl |= NetworkManager.PlayerStateFlag.SWIMMING
	if current_mount != null and is_instance_valid(current_mount):
		fl |= NetworkManager.PlayerStateFlag.MOUNTED
	if standing_ship != null:
		fl |= NetworkManager.PlayerStateFlag.ON_SHIP
	if is_on_floor() and not is_swimming:
		fl |= NetworkManager.PlayerStateFlag.GROUNDED
	if not ui_blocking_input and not is_sneaking and not is_swimming and Input.is_action_pressed(&"sprint") and Vector2(velocity.x, velocity.z).length() > WALK_SPEED * 1.15:
		fl |= NetworkManager.PlayerStateFlag.SPRINTING
	return fl


func _compute_visual_buffs() -> int:
	var bf: int = NetworkManager.VisualBuffFlag.NONE
	if survival_stats != null:
		if survival_stats.has_effect(&"burning"):
			bf |= NetworkManager.VisualBuffFlag.BURNING
		if survival_stats.has_effect(&"poison"):
			bf |= NetworkManager.VisualBuffFlag.POISONED
		if survival_stats.has_effect(&"freezing") or survival_stats.has_effect(&"cold"):
			bf |= NetworkManager.VisualBuffFlag.FROSTED
		if survival_stats.forsaken_active_remaining > 0.0:
			bf |= NetworkManager.VisualBuffFlag.FORSAKEN_ACTIVE
	if health_component != null and health_component.blood_shield_hp > 0.0:
		bf |= NetworkManager.VisualBuffFlag.BUBBLE_SHIELD
	return bf


func _sync_network_player_state(delta: float, force: bool = false) -> void:
	if not NetworkManager.is_multiplayer_active:
		return
	var standing_ship: ShipController = _find_standing_ship()
	var fl: int = _build_state_flags(standing_ship)
	var yaw_val: float = visual_root.rotation.y if visual_root != null else yaw
	var ship_uid: String = ""
	var local_pos: Vector3 = Vector3.ZERO
	var local_yaw: float = 0.0
	if standing_ship != null and not standing_ship.ship_uid.is_empty():
		ship_uid = standing_ship.ship_uid
		local_pos = standing_ship.to_local(global_position)
		local_yaw = yaw_val - standing_ship.rotation.y
	NetworkManager.broadcast_local_player_state(1.0 if force else delta, global_position, yaw_val, velocity, fl, ship_uid, local_pos, local_yaw)
	var w: ItemData = inventory_component.get_equipped_weapon_data() if inventory_component != null else null
	var s: ItemData = inventory_component.get_equipped_shield_data() if inventory_component != null else null
	var eq_ids: PackedStringArray = PackedStringArray([
		String(w.id) if w != null else "",
		String(s.id) if s != null else "",
		String(inventory_component.equipped_helm) if inventory_component != null else "",
	])
	var stance: int = int(AnimationDriver.stance_for_item(w))
	NetworkManager.broadcast_public_player_status(
		int(ceil(health_component.hp)) if health_component != null else 0,
		int(ceil(health_component.max_hp)) if health_component != null else 25,
		eq_ids,
		stance,
		survival_stats.pvp_enabled if survival_stats != null else false,
		_compute_visual_buffs(),
		fl
	)


func _on_player_died(_killer: DamageData) -> void:
	if combat_component != null:
		combat_component.cancel_bow_charge()
	if is_sleeping():
		exit_bed(true)
	dismount_lox()
	dismount_ship()
	var death_pos: Vector3 = global_position
	# Immediately hide Viking mesh & disable player hitbox upon death
	if visual_root != null:
		visual_root.visible = false
	collision_layer = 0
	_sync_network_player_state(1.0, true)
	SaveManager.set_last_death_position(death_pos)
	var no_drain: bool = survival_stats.has_effect(&"no_skill_drain")
	skill_component.apply_death_penalty(no_drain)

	var dropped: Array[Dictionary] = inventory_component.extract_all_items_for_gravestone()
	if not dropped.is_empty() and get_tree().current_scene != null:
		var grave: Gravestone = Gravestone.new()
		grave.owner_name = NetworkManager.local_player_name
		grave.stored_items = dropped
		get_tree().current_scene.add_child(grave)
		grave.global_position = death_pos

	EventBus.player_died.emit(death_pos)
	EventBus.notification_posted.emit("YOU DIED — Respawning with 10m No Skill Drain...", Color(0.95, 0.24, 0.22))

	# Respawn cleanly after brief delay
	var timer: SceneTreeTimer = get_tree().create_timer(2.2)
	timer.timeout.connect(_respawn_player, CONNECT_ONE_SHOT)


func _respawn_player() -> void:
	if not active_dungeon.is_empty() or global_position.y >= DungeonPortal.POCKET_BASE_Y - 100.0:
		active_dungeon.clear()
		DungeonPortal.restore_surface_lighting(get_tree())
		var r_streamer: Node = get_tree().get_first_node_in_group(&"world_streamer")
		if r_streamer != null and r_streamer.has_method(&"update_around_position"):
			r_streamer.call(&"update_around_position", respawn_position)
	global_position = respawn_position
	velocity = Vector3.ZERO
	_water_submerge_time = 0.0
	_drown_tick_timer = 0.0
	_reset_fall_state()
	if visual_root != null:
		visual_root.visible = true
	collision_layer = 4
	survival_stats.on_player_respawned()
	_sync_network_player_state(1.0, true)
	EventBus.player_respawned.emit(respawn_position)


func _build_viking_mesh() -> void:
	# Stylized low-poly Norse warrior avatar
	var torso: MeshInstance3D = MeshInstance3D.new()
	var tm: BoxMesh = BoxMesh.new()
	tm.size = Vector3(0.62, 0.85, 0.36)
	torso.mesh = tm
	torso.position = Vector3(0.0, 1.05, 0.0)
	torso.material_override = PixelMaterialLibrary.get_material(&"viking_tunic", Color(0.42, 0.28, 0.18))
	visual_root.add_child(torso)

	var cape: MeshInstance3D = MeshInstance3D.new()
	var cm: BoxMesh = BoxMesh.new()
	cm.size = Vector3(0.68, 0.95, 0.08)
	cape.mesh = cm
	cape.position = Vector3(0.0, 0.98, 0.22)
	cape.material_override = PixelMaterialLibrary.get_material(&"viking_cape", Color(0.55, 0.18, 0.16))
	visual_root.add_child(cape)

	var head: MeshInstance3D = MeshInstance3D.new()
	var hm: BoxMesh = BoxMesh.new()
	hm.size = Vector3(0.38, 0.40, 0.38)
	head.mesh = hm
	head.position = Vector3(0.0, 1.68, 0.0)
	head.material_override = PixelMaterialLibrary.get_material(&"viking_skin", Color(0.86, 0.68, 0.54))
	visual_root.add_child(head)

	var helm: MeshInstance3D = MeshInstance3D.new()
	var hlm: SphereMesh = SphereMesh.new()
	hlm.radius = 0.24
	hlm.height = 0.28
	helm.mesh = hlm
	helm.position = Vector3(0.0, 1.84, 0.0)
	helm.material_override = PixelMaterialLibrary.get_material(&"viking_helm", Color(0.58, 0.62, 0.68), 0.45)
	visual_root.add_child(helm)

	_right_arm = Node3D.new()
	_right_arm.position = Vector3(0.42, 1.32, 0.0)
	visual_root.add_child(_right_arm)

	var weapon_mesh: MeshInstance3D = MeshInstance3D.new()
	var wm: BoxMesh = BoxMesh.new()
	wm.size = Vector3(0.12, 0.95, 0.12)
	weapon_mesh.mesh = wm
	weapon_mesh.position = Vector3(0.0, -0.15, -0.35)
	weapon_mesh.rotation_degrees.x = -65.0
	weapon_mesh.material_override = PixelMaterialLibrary.get_material(&"viking_weapon", Color(0.76, 0.72, 0.64), 0.4)
	_right_arm.add_child(weapon_mesh)

	_left_shield = Node3D.new()
	_left_shield.position = Vector3(-0.44, 1.15, -0.22)
	visual_root.add_child(_left_shield)
	var shield_mesh: MeshInstance3D = MeshInstance3D.new()
	var sm: CylinderMesh = CylinderMesh.new()
	sm.top_radius = 0.38
	sm.bottom_radius = 0.38
	sm.height = 0.08
	sm.radial_segments = 10
	shield_mesh.mesh = sm
	shield_mesh.rotation_degrees.x = 90.0
	shield_mesh.material_override = PixelMaterialLibrary.get_material(&"wood_shield", Color(0.64, 0.44, 0.24))
	_left_shield.add_child(shield_mesh)

	if ResourceLoader.exists("res://assets/models/characters/viking.glb"):
		var proc_group: Node3D = Node3D.new()
		proc_group.name = "ProceduralViking"
		var to_move: Array[Node] = []
		for ch: Node in visual_root.get_children():
			to_move.append(ch)
		visual_root.add_child(proc_group)
		for ch: Node in to_move:
			visual_root.remove_child(ch)
			proc_group.add_child(ch)
		visual_adapter = VisualRigAdapter.new()
		visual_adapter.name = "VisualRigAdapter"
		visual_adapter.configure("res://assets/models/characters/viking.glb", proc_group, false, Color.WHITE, true)
		visual_root.add_child(visual_adapter)


func _animate_viking_rig(delta: float, moving: bool) -> void:
	var has_rig: bool = visual_adapter != null and visual_adapter.has_gltf_skeleton()
	if visual_adapter != null:
		var flat_speed: float = Vector2(velocity.x, velocity.z).length()
		var sprinting: bool = Input.is_action_pressed(&"sprint") and not is_sneaking and not is_swimming and flat_speed > WALK_SPEED * 1.15
		visual_adapter.set_swimming(is_swimming)
		visual_adapter.update_locomotion(delta, velocity, visual_root.global_transform.basis, is_on_floor(), sprinting, is_sneaking, is_swimming)
		visual_adapter.set_look_target(global_position + (-camera.global_transform.basis.z) * 12.0 + Vector3(0.0, 1.5, 0.0), true)
		var st_ratio: float = survival_stats.stamina / maxf(1.0, survival_stats.max_stamina)
		visual_adapter.set_fatigue_ratio(clampf((0.25 - st_ratio) / 0.25, 0.0, 1.0))
	if has_rig:
		visual_root.position.y = lerpf(visual_root.position.y, 0.0, 1.0 - exp(-12.0 * delta))
	elif moving:
		_walk_bob_time += delta * 10.0
		visual_root.position.y = absf(sin(_walk_bob_time)) * 0.07
	else:
		visual_root.position.y = lerpf(visual_root.position.y, 0.0, 10.0 * delta)

	if _right_arm != null:
		if _swing_anim_timer > 0.0:
			_swing_anim_timer = maxf(0.0, _swing_anim_timer - delta)
			_right_arm.rotation_degrees.x = lerpf(65.0, -55.0, _swing_anim_timer / 0.28)
		else:
			_right_arm.rotation_degrees.x = lerpf(_right_arm.rotation_degrees.x, 0.0, 12.0 * delta)

	if _left_shield != null:
		var target_z: float = -0.45 if combat_component.is_blocking else -0.22
		_left_shield.position.z = lerpf(_left_shield.position.z, target_z, 14.0 * delta)


func serialize_character_progression() -> Dictionary:
	return {
		"saved_at": int(Time.get_unix_time_from_system()),
		"stats": survival_stats.serialize(),
		"skills": skill_component.serialize(),
		"inventory": inventory_component.serialize(),
	}


func deserialize_character_progression(data: Dictionary) -> void:
	if data.is_empty():
		return
	if data.has("stats"):
		survival_stats.deserialize(data["stats"])
	if data.has("skills"):
		skill_component.deserialize(data["skills"])
	if data.has("inventory"):
		inventory_component.deserialize(data["inventory"])
	_on_equipment_changed()


func serialize_world_bookmark() -> Dictionary:
	var out: Dictionary = {
		"world_name": SaveManager.active_world_name,
		"pos": [global_position.x, global_position.y, global_position.z],
		"respawn": [respawn_position.x, respawn_position.y, respawn_position.z],
		"discovered_zones": (SaveManager.world_deltas.get("discovered_zones", {}) as Dictionary).duplicate(true),
		"last_death_pos": (SaveManager.world_deltas.get("last_death_pos", []) as Array).duplicate(),
		"last_played": int(Time.get_unix_time_from_system()),
	}
	if not active_dungeon.is_empty():
		out["active_dungeon"] = active_dungeon.duplicate(true)
	return out


func apply_world_bookmark(bm: Dictionary) -> bool:
	if bm.is_empty():
		return false
	var p: Variant = bm.get("pos", [])
	if p is Array and (p as Array).size() == 3:
		var pa: Array = p as Array
		global_position = Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
	var rp: Variant = bm.get("respawn", [])
	if rp is Array and (rp as Array).size() == 3:
		var ra: Array = rp as Array
		respawn_position = Vector3(float(ra[0]), float(ra[1]), float(ra[2]))
	var ad: Variant = bm.get("active_dungeon", null)
	if ad is Dictionary:
		active_dungeon = (ad as Dictionary).duplicate(true)
	else:
		active_dungeon.clear()
	var dz: Variant = bm.get("discovered_zones", null)
	if dz is Dictionary:
		SaveManager.world_deltas["discovered_zones"] = (dz as Dictionary).duplicate(true)
	var ldp: Variant = bm.get("last_death_pos", null)
	if ldp is Array and (ldp as Array).size() == 3:
		SaveManager.world_deltas["last_death_pos"] = (ldp as Array).duplicate()
	return true


func serialize_player() -> Dictionary:
	var out: Dictionary = {
		"char_id": ProfileStore.active_character_id,
		"pos": [global_position.x, global_position.y, global_position.z],
		"respawn": [respawn_position.x, respawn_position.y, respawn_position.z],
		"stats": survival_stats.serialize(),
		"skills": skill_component.serialize(),
		"inventory": inventory_component.serialize(),
	}
	if not active_dungeon.is_empty():
		out["active_dungeon"] = active_dungeon.duplicate(true)
	return out


func deserialize_player(data: Dictionary) -> void:
	if data.is_empty():
		return
	var p: Array = data.get("pos", [])
	if p.size() == 3:
		global_position = Vector3(float(p[0]), float(p[1]), float(p[2]))
	var rp: Array = data.get("respawn", [])
	if rp.size() == 3:
		respawn_position = Vector3(float(rp[0]), float(rp[1]), float(rp[2]))
	var ad: Variant = data.get("active_dungeon", null)
	if ad is Dictionary:
		active_dungeon = (ad as Dictionary).duplicate(true)
	else:
		active_dungeon.clear()
	deserialize_character_progression(data)
