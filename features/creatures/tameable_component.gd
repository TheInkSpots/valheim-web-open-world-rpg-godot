class_name TameableComponent
extends Node
## Reusable Valheim taming, hunger, breeding, star inheritance, maturation catch-up,
## Wolf Follow/Stay command, and Lox Saddle mount stamina component.

signal tamed(creature: Node3D)
signal offspring_spawned(species_id: StringName, star_level: int, pos: Vector3)
signal matured(creature: Node3D)

@export var config: TameableConfig = null
@export var is_tamed: bool = false
@export var is_offspring: bool = false
@export var star_level: int = 0
@export var taming_progress: float = 0.0 # 0.0 .. 1.0
@export var fed_until_time: float = 0.0
@export var mature_world_time: float = 0.0
@export var love_points: int = 0
@export var command_state: int = 0 # 0 = STAY, 1 = FOLLOW
@export var has_saddle: bool = false
@export var custom_name: String = ""
@export var prevent_dawn_despawn: bool = false
@export var owner_peer_id: int = 0

var mount_stamina: float = 120.0
var mount_stamina_max: float = 120.0

var _tick_accum: float = 0.0
var _love_accum: float = 0.0
var _heart_accum: float = 0.0


func load_config_for_species(species_id: StringName) -> bool:
	var path: String = "res://data/creatures/%s.tres" % String(species_id)
	if not ResourceLoader.exists(path):
		return false
	var res: Resource = load(path)
	if not (res is TameableConfig):
		return false
	config = (res as TameableConfig).duplicate(true) as TameableConfig
	mount_stamina_max = maxf(1.0, config.mount_stamina_max)
	mount_stamina = mount_stamina_max
	return true


func tick_simulation(dt: float, world_time: float, is_alerted: bool, near_fire: bool) -> void:
	if config == null:
		return
	if is_offspring:
		if world_time >= mature_world_time:
			is_offspring = false
			matured.emit(get_parent() as Node3D)
		return

	_tick_accum += dt
	if _tick_accum < 1.0:
		return
	var step: float = _tick_accum
	_tick_accum = 0.0

	var is_fed: bool = world_time < fed_until_time
	if not is_fed:
		_try_consume_nearby_food(world_time)
		return

	var frightened: bool = near_fire and config.fears_fire_while_wild and not is_tamed
	if not is_tamed:
		if not is_alerted and not frightened:
			taming_progress = minf(1.0, taming_progress + step / maxf(1.0, config.tame_seconds))
			prevent_dawn_despawn = true
			_heart_accum += step
			if _heart_accum >= 6.0:
				_heart_accum = 0.0
				_spawn_heart_popup("♥", Color(1.0, 0.88, 0.30))
			if taming_progress >= 1.0:
				is_tamed = true
				_spawn_heart_popup("♥♥", Color(1.0, 0.45, 0.72))
				EventBus.task_event_triggered.emit(&"creature_tamed", config.species_id, 1)
				tamed.emit(get_parent() as Node3D)
		return

	# Breeding roll for fed, tame adults
	_love_accum += step
	if _love_accum >= config.breed_check_interval and not is_alerted:
		_love_accum = 0.0
		_attempt_breed(world_time)


func _try_consume_nearby_food(world_time: float) -> bool:
	var owner_node: Node3D = get_parent() as Node3D
	if owner_node == null or not is_inside_tree():
		return false
	for node: Node in get_tree().get_nodes_in_group(&"loot_pickups"):
		if not (node is LootPickup) or not is_instance_valid(node):
			continue
		var pickup: LootPickup = node as LootPickup
		if not config.accepted_foods.has(pickup.item_id):
			continue
		if owner_node.global_position.distance_to(pickup.global_position) <= 5.0:
			if pickup.consume_one():
				fed_until_time = world_time + config.fed_duration_seconds
				prevent_dawn_despawn = true
				_spawn_heart_popup("♥", Color(1.0, 0.86, 0.25))
				return true
	return false


func _attempt_breed(world_time: float) -> void:
	var owner_node: Node3D = get_parent() as Node3D
	if owner_node == null or not is_inside_tree():
		return
	var nearby_same: int = 0
	var mate_star: int = -1
	for node: Node in get_tree().get_nodes_in_group(&"tameable_creatures"):
		if node == owner_node or not is_instance_valid(node):
			continue
		var other: TameableComponent = node.get_node_or_null("TameableComponent") as TameableComponent
		if other == null or other.config == null or other.config.species_id != config.species_id:
			continue
		if owner_node.global_position.distance_to((node as Node3D).global_position) <= config.breed_radius:
			nearby_same += 1
			if other.is_tamed and not other.is_offspring and other.fed_until_time > world_time:
				mate_star = other.star_level
	# Include self in local density cap to prevent WebGL entity runaway
	if (nearby_same + 1) >= config.max_nearby_count or mate_star < 0:
		return
	love_points += 1
	_spawn_heart_popup("♥", Color(1.0, 0.45, 0.72))
	if love_points >= config.love_points_needed:
		love_points = 0
		var child_star: int = star_level if randf() < 0.5 else mate_star
		offspring_spawned.emit(config.species_id, child_star, owner_node.global_position + Vector3(0.9, 0.2, 0.9))


func get_status_text(world_time: float, near_fire: bool) -> String:
	var label: String = custom_name
	if label.is_empty():
		if config != null:
			var skey: String = "CREATURE_" + String(config.species_id).to_upper()
			label = LocaleManager.tr_key_or(skey + "_OFFSPRING", config.offspring_name) if is_offspring else LocaleManager.tr_key_or(skey, config.display_name)
		else:
			label = tr("CREATURE_GENERIC")
	if is_offspring:
		var rem: int = maxi(0, int(ceil(mature_world_time - world_time)))
		return tr("TAME_GROWING_FMT") % [label, rem]
	if is_tamed:
		if config != null and config.can_follow_command:
			return tr("TAME_CMD_FMT") % [label, tr("TAME_FOLLOWING") if command_state == 1 else tr("TAME_STAYING")]
		if config != null and config.can_be_ridden:
			return tr("TAME_CMD_FMT") % [label, tr("TAME_RIDEABLE") if has_saddle else tr("TAME_NEEDS_SADDLE")]
		return tr("TAME_DONE_FMT") % label
	if near_fire and config != null and config.fears_fire_while_wild:
		return tr("TAME_FRIGHTENED_FMT") % label
	if world_time >= fed_until_time:
		return tr("TAME_HUNGRY_FMT") % label
	return tr("TAME_PROGRESS_FMT") % [label, int(round(taming_progress * 100.0))]


func _spawn_heart_popup(txt: String, _col: Color) -> void:
	var owner_node: Node3D = get_parent() as Node3D
	var tree: SceneTree = get_tree()
	if owner_node == null or tree == null or tree.current_scene == null:
		return
	DamagePopup3D.spawn(tree.current_scene, owner_node.global_position + Vector3(0.0, 1.5, 0.0), txt, &"weak")


func serialize() -> Dictionary:
	return {
		"species_id": String(config.species_id) if config != null else "",
		"is_tamed": is_tamed,
		"is_offspring": is_offspring,
		"star_level": star_level,
		"taming_progress": taming_progress,
		"fed_until_time": fed_until_time,
		"mature_world_time": mature_world_time,
		"love_points": love_points,
		"command_state": command_state,
		"has_saddle": has_saddle,
		"custom_name": custom_name,
		"prevent_dawn_despawn": prevent_dawn_despawn,
		"owner_peer_id": owner_peer_id,
	}


func deserialize(d: Dictionary) -> void:
	var sid: StringName = StringName(String(d.get("species_id", "")))
	if sid != &"" and config == null:
		load_config_for_species(sid)
	is_tamed = bool(d.get("is_tamed", false))
	is_offspring = bool(d.get("is_offspring", false))
	star_level = clampi(int(d.get("star_level", 0)), 0, 2)
	taming_progress = clampf(float(d.get("taming_progress", 0.0)), 0.0, 1.0)
	fed_until_time = float(d.get("fed_until_time", 0.0))
	mature_world_time = float(d.get("mature_world_time", 0.0))
	love_points = int(d.get("love_points", 0))
	command_state = int(d.get("command_state", 0))
	has_saddle = bool(d.get("has_saddle", false))
	custom_name = String(d.get("custom_name", ""))
	prevent_dawn_despawn = bool(d.get("prevent_dawn_despawn", false))
	owner_peer_id = int(d.get("owner_peer_id", 0))
