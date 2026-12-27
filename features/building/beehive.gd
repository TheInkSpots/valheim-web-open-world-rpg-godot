class_name Beehive
extends BuildPiece
## Passive honey-producing Beehive extending BuildPiece.
## Uses deterministic last_world_time catch-up matching ProcessingStation.

enum HiveState { HAPPY, NEED_OPEN_SPACE, SLEEPING, FULL }

@export var max_honey: int = 4
@export var seconds_per_honey: float = 1200.0 # ~20 min daytime baseline
var honey_count: int = 0
var progress_seconds: float = 0.0
var last_world_time: float = 0.0
var state: HiveState = HiveState.HAPPY

var _status_label: Label3D = null
var _bee_particles: GPUParticles3D = null
var _sim_timer: float = 0.0


func setup(p_uid: String, p_data: BuildPieceData) -> void:
	super.setup(p_uid, p_data)
	last_world_time = WorldClock.get_total_world_seconds()


func _ready() -> void:
	super._ready()
	add_to_group(&"beehives")
	_build_beehive_extras()
	simulate_to_time(WorldClock.get_total_world_seconds(), 0.0)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_sim_timer += delta
	if _sim_timer >= 1.0:
		_sim_timer = 0.0
		var now_t: float = WorldClock.get_total_world_seconds()
		var dt_world: float = maxf(0.0, now_t - last_world_time)
		var active_weather: bool = not (WorldClock.current_weather in [WorldClock.WeatherState.THUNDERSTORM, WorldClock.WeatherState.SNOWSTORM])
		var daytime_dt: float = dt_world if (not WorldClock.is_night() and active_weather) else 0.0
		var prev_count: int = honey_count
		simulate_to_time(now_t, daytime_dt)
		if honey_count != prev_count and NetworkManager.is_world_authority():
			_persist_beehive()


func _has_open_sky_and_space() -> bool:
	if not is_inside_tree() or get_world_3d() == null:
		return true
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var origin: Vector3 = global_position + Vector3(0.0, 0.9, 0.0)
	var sky_dirs: Array[Vector3] = [
		Vector3.UP,
		Vector3(0.57, 0.82, 0.0),
		Vector3(-0.57, 0.82, 0.0),
		Vector3(0.0, 0.82, 0.57),
		Vector3(0.0, 0.82, -0.57),
	]
	var clear_sky: int = 0
	for d: Vector3 in sky_dirs:
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + d.normalized() * 10.0, 1 | 2)
		q.exclude = [get_rid()]
		if space.intersect_ray(q).is_empty():
			clear_sky += 1
	if clear_sky < 4:
		return false

	var side_dirs: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]
	var clear_sides: int = 0
	for sd: Vector3 in side_dirs:
		var sq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + sd * 1.5, 1 | 2)
		sq.exclude = [get_rid()]
		if space.intersect_ray(sq).is_empty():
			clear_sides += 1
	return clear_sides >= 3


func simulate_to_time(now_world_time: float, daytime_seconds_elapsed: float = -1.0) -> void:
	var dt_total: float = maxf(0.0, now_world_time - last_world_time)
	last_world_time = now_world_time
	var eff_day_dt: float = daytime_seconds_elapsed if daytime_seconds_elapsed >= 0.0 else (dt_total if not WorldClock.is_night() else 0.0)

	if honey_count >= max_honey:
		state = HiveState.FULL
		_refresh_visuals()
		return
	if not _has_open_sky_and_space():
		state = HiveState.NEED_OPEN_SPACE
		_refresh_visuals()
		return
	if WorldClock.is_night() and daytime_seconds_elapsed < 0.0:
		state = HiveState.SLEEPING
		_refresh_visuals()
		return
	if eff_day_dt <= 0.0 and WorldClock.is_night():
		state = HiveState.SLEEPING
		_refresh_visuals()
		return

	state = HiveState.HAPPY
	if eff_day_dt > 0.0:
		progress_seconds += eff_day_dt
		while progress_seconds >= seconds_per_honey and honey_count < max_honey:
			progress_seconds -= seconds_per_honey
			honey_count += 1
	if honey_count >= max_honey:
		progress_seconds = 0.0
		state = HiveState.FULL
	_refresh_visuals()


func get_status_message() -> String:
	match state:
		HiveState.FULL:
			return tr("BEEHIVE_READY_FMT") % [honey_count, max_honey]
		HiveState.NEED_OPEN_SPACE:
			return tr("BEEHIVE_NEED_SPACE")
		HiveState.SLEEPING:
			return tr("BEEHIVE_SLEEPING")
		_:
			return tr("BEEHIVE_HAPPY_FMT") % [honey_count, max_honey]


func get_interact_prompt() -> String:
	if honey_count > 0:
		return tr("INTERACT_HONEY_COLLECT_FMT") % [honey_count, max_honey]
	return tr("INTERACT_GENERIC_FMT") % get_status_message()


func interact(player: Node) -> void:
	if honey_count <= 0:
		EventBus.notification_posted.emit(get_status_message(), Color(0.95, 0.84, 0.42))
		return
	var collected: int = 0
	var inv: InventoryComponent = player.get_node_or_null("InventoryComponent") as InventoryComponent
	if inv != null:
		for _i: int in range(honey_count):
			if inv.add_item(&"honey", 1):
				collected += 1
			else:
				break
	var leftover: int = honey_count - collected
	if leftover > 0 and get_tree() != null:
		LootPickup.spawn_synced(get_tree(), &"honey", leftover, global_position + Vector3(0.0, 0.8, 0.8), "", true)
		honey_count = 0
	else:
		honey_count = leftover
	if collected > 0:
		ProceduralAudio.play_sfx(&"pickup", -7.0)
		EventBus.item_notification_posted.emit(tr("NOTIFY_COLLECTED_HONEY_FMT") % collected, Color(0.98, 0.84, 0.28), &"honey")
	if honey_count < max_honey and _has_open_sky_and_space():
		state = HiveState.HAPPY
	_sync_state()


func serialize_beehive_state() -> Dictionary:
	return {
		"honey_count": honey_count,
		"progress_seconds": progress_seconds,
		"last_world_time": last_world_time,
	}


func apply_beehive_state(d: Dictionary) -> void:
	honey_count = clampi(int(d.get("honey_count", 0)), 0, max_honey)
	progress_seconds = maxf(0.0, float(d.get("progress_seconds", 0.0)))
	last_world_time = float(d.get("last_world_time", WorldClock.get_total_world_seconds()))
	simulate_to_time(WorldClock.get_total_world_seconds(), -1.0)


func serialize() -> Dictionary:
	var out: Dictionary = super.serialize()
	out["beehive_state"] = serialize_beehive_state()
	return out


func _persist_beehive() -> void:
	var saved: Array = SaveManager.world_deltas.get("placed_buildings", [])
	for i: int in range(saved.size()):
		if saved[i] is Dictionary and String((saved[i] as Dictionary).get("uid", "")) == uid:
			(saved[i] as Dictionary)["beehive_state"] = serialize_beehive_state()
			SaveManager.has_unsaved_changes = true
			break


func _sync_state() -> void:
	_persist_beehive()
	NetworkManager.broadcast_world_delta(&"update_beehive", {"uid": uid, "state": serialize_beehive_state()})
	_refresh_visuals()


func _refresh_visuals() -> void:
	if _status_label != null:
		_status_label.text = get_status_message()
	if _bee_particles != null:
		_bee_particles.emitting = state == HiveState.HAPPY or state == HiveState.FULL


func _build_beehive_extras() -> void:
	_status_label = Label3D.new()
	_status_label.position = Vector3(0.0, 1.75, 0.0)
	_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_status_label.font_size = 20
	_status_label.outline_size = 5
	_status_label.visibility_range_end = 12.0
	add_child(_status_label)

	_bee_particles = GPUParticles3D.new()
	_bee_particles.position = Vector3(0.0, 0.9, 0.0)
	_bee_particles.amount = 6
	_bee_particles.lifetime = 1.6
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.7
	pm.gravity = Vector3.ZERO
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 0.9
	pm.orbit_velocity_min = 0.35
	pm.orbit_velocity_max = 0.65
	_bee_particles.process_material = pm
	var dot: SphereMesh = SphereMesh.new()
	dot.radius = 0.04
	dot.height = 0.08
	_bee_particles.draw_pass_1 = dot
	add_child(_bee_particles)


func get_extra_recycle_items() -> Dictionary:
	var extra: Dictionary = super.get_extra_recycle_items()
	if honey_count > 0:
		extra[&"honey"] = int(extra.get(&"honey", 0)) + honey_count
	return extra
