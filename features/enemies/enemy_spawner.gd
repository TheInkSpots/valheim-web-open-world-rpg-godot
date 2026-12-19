class_name EnemySpawner
extends Node3D
## Zone-aware, Host-Authoritative enemy & Forsaken Boss spawner.
## Authority (Single-Player or Host Peer #1) runs spawning/despawning/AI and broadcasts ~15 Hz snapshots.
## Clients spawn smooth network puppets (`is_network_puppet = true`) and forward hits/parries/summons to Host.

const MAX_ACTIVE_ENEMIES: int = 16
const SAFE_ZONE_RADIUS: float = 24.0
const SPAWN_INTERVAL: float = 6.5
const NETWORK_SYNC_INTERVAL: float = 0.066 # ~15 Hz

var world_streamer: WorldStreamer
var player_target: Node3D
var _timer: float = 2.0
var _sync_timer: float = 0.0
var _next_net_id: int = 1
var _enemies_by_id: Dictionary = {} # int -> EnemyBase


func _ready() -> void:
	add_to_group(&"boss_spawner_listeners")
	NetworkManager.enemy_snapshot_received.connect(apply_enemy_snapshot)
	NetworkManager.enemy_event_received.connect(_on_enemy_event_received)
	NetworkManager.enemy_damage_requested.connect(_on_enemy_damage_requested)
	NetworkManager.enemy_parry_requested.connect(_on_enemy_parry_requested)
	NetworkManager.boss_summon_requested.connect(_on_boss_summon_requested)
	NetworkManager.full_world_state_requested.connect(_on_full_world_state_requested)


func initialize(streamer: WorldStreamer, player: Node3D) -> void:
	world_streamer = streamer
	player_target = player


func _process(delta: float) -> void:
	if world_streamer == null or player_target == null or not is_instance_valid(player_target):
		return
	if not NetworkManager.is_world_authority():
		return

	_timer -= delta
	if _timer <= 0.0:
		_timer = GameConfig.bot_spawn_interval_sec
		_prune_invalid_enemies()
		if GameConfig.bots_enabled:
			_despawn_far_enemies()
			_try_spawn_near_any_player()

	if NetworkManager.is_multiplayer_active and NetworkManager.connected_peers.size() > 1:
		_sync_timer += delta
		if _sync_timer >= NETWORK_SYNC_INTERVAL:
			_sync_timer = 0.0
			_broadcast_snapshot()


func clear_all_enemies() -> void:
	for eid_var: Variant in _enemies_by_id.keys():
		var e: EnemyBase = _enemies_by_id[eid_var]
		if e != null and is_instance_valid(e):
			e.queue_free()
	_enemies_by_id.clear()
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		if is_instance_valid(node):
			node.queue_free()


func get_enemy_by_id(net_id: int) -> EnemyBase:
	var e: EnemyBase = _enemies_by_id.get(net_id, null)
	if e != null and is_instance_valid(e):
		return e
	return null


func spawn_forsaken_boss(boss_id: StringName, spawn_pos: Vector3) -> BossController:
	var boss: BossController = BossController.new()
	boss.net_id = _next_net_id
	_next_net_id += 1
	boss.configure_boss(boss_id)
	add_child(boss)
	var ground_y: float = world_streamer.get_height_at(spawn_pos.x, spawn_pos.z) if world_streamer != null else spawn_pos.y
	boss.global_position = Vector3(spawn_pos.x, maxf(spawn_pos.y, ground_y + 0.5), spawn_pos.z)
	_enemies_by_id[boss.net_id] = boss
	if NetworkManager.is_multiplayer_active and NetworkManager.connected_peers.size() > 1:
		_broadcast_snapshot()
	return boss


func _try_spawn_near_any_player() -> void:
	var active: Array[Node] = get_tree().get_nodes_in_group(&"enemies")
	if not GameConfig.bots_enabled or active.size() >= GameConfig.max_active_bots:
		return

	var players: Array[Node3D] = _get_active_players()
	if players.is_empty():
		return
	var anchor: Node3D = players[randi() % players.size()]

	var ang: float = randf() * TAU
	var dist: float = randf_range(22.0, 48.0)
	var wx: float = anchor.global_position.x + cos(ang) * dist
	var wz: float = anchor.global_position.z + sin(ang) * dist

	# Enforce Safe Zones around Sacrificial Stones origin & placed Beds
	if Vector2(wx, wz).length() < SAFE_ZONE_RADIUS:
		return
	for bp: Node in get_tree().get_nodes_in_group(&"player_beds"):
		if bp is Node3D and (bp as Node3D).global_position.distance_to(Vector3(wx, anchor.global_position.y, wz)) < SAFE_ZONE_RADIUS:
			return

	var wy: float = world_streamer.get_height_at(wx, wz)
	var biome: WorldSeedGenerator.Biome = world_streamer.get_biome_at(wx, wz)
	if biome == WorldSeedGenerator.Biome.OCEAN and wy > -2.5:
		return

	var arch: StringName = _pick_enemy_for_biome(biome)
	if arch == &"":
		return

	# Starred variants spawn more frequently at night (CONTEXT.md)
	var stars: int = 0
	var star_roll: float = randf()
	if WorldClock.is_night():
		if star_roll < 0.14:
			stars = 2
		elif star_roll < 0.42:
			stars = 1
	elif star_roll < 0.08:
		stars = 1

	var enemy: EnemyBase = EnemyBase.new()
	enemy.net_id = _next_net_id
	_next_net_id += 1
	enemy.configure_archetype(arch, stars)
	add_child(enemy)
	enemy.global_position = Vector3(wx, maxf(wy + 0.5, WorldSeedGenerator.SEA_LEVEL + 0.5), wz)
	_enemies_by_id[enemy.net_id] = enemy


func _get_active_players() -> Array[Node3D]:
	var result: Array[Node3D] = []
	for p: Node in get_tree().get_nodes_in_group(&"players"):
		if p is Node3D and is_instance_valid(p):
			result.append(p as Node3D)
	if result.is_empty() and player_target != null and is_instance_valid(player_target):
		result.append(player_target)
	return result


func _pick_enemy_for_biome(biome: WorldSeedGenerator.Biome) -> StringName:
	var r: float = randf()
	match biome:
		WorldSeedGenerator.Biome.MEADOWS:
			if r < 0.34:
				return &"greyling"
			if r < 0.58:
				return &"boar"
			if r < 0.78:
				return &"neck"
			return &"deer"
		WorldSeedGenerator.Biome.BLACK_FOREST:
			if r < 0.52:
				return &"greydwarf"
			if r < 0.84:
				return &"skeleton"
			return &"troll"
		WorldSeedGenerator.Biome.SWAMPS:
			if r < 0.52:
				return &"draugr"
			if r < 0.84:
				return &"blob"
			return &"abomination"
		WorldSeedGenerator.Biome.MOUNTAINS:
			return &"wolf" if r < 0.65 else &"drake"
		WorldSeedGenerator.Biome.PLAINS:
			if r < 0.55:
				return &"fuling"
			if r < 0.80:
				return &"deathsquito"
			return &"lox"
		WorldSeedGenerator.Biome.MISTLANDS:
			return &"seeker"
		WorldSeedGenerator.Biome.ASHLANDS:
			return &"charred"
		WorldSeedGenerator.Biome.DEEP_NORTH:
			return &"frost_giant"
		WorldSeedGenerator.Biome.OCEAN:
			return &"sea_serpent" if r < 0.25 else &""
	return &"greyling"


func _despawn_far_enemies() -> void:
	var players: Array[Node3D] = _get_active_players()
	if players.is_empty():
		return
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		if node is BossController or not (node is EnemyBase):
			continue
		var enemy: EnemyBase = node as EnemyBase
		if enemy.tameable != null and (enemy.tameable.is_tamed or enemy.tameable.prevent_dawn_despawn):
			continue
		var far_from_all: bool = true
		for p: Node3D in players:
			if enemy.global_position.distance_to(p.global_position) <= 95.0:
				far_from_all = false
				break
		if far_from_all:
			_enemies_by_id.erase(enemy.net_id)
			enemy.queue_free()


func _prune_invalid_enemies() -> void:
	var stale: Array[int] = []
	for eid_var: Variant in _enemies_by_id.keys():
		var eid: int = int(eid_var)
		var e: EnemyBase = _enemies_by_id[eid]
		if e == null or not is_instance_valid(e):
			stale.append(eid)
	for eid: int in stale:
		_enemies_by_id.erase(eid)


func _serialize_all_enemies() -> Array:
	_prune_invalid_enemies()
	var list: Array = []
	for eid_var: Variant in _enemies_by_id.keys():
		var e: EnemyBase = _enemies_by_id[eid_var]
		if e != null and is_instance_valid(e) and e.state != EnemyBase.AIState.DEAD:
			list.append(e.serialize_network_state())
	return list


func _broadcast_snapshot() -> void:
	NetworkManager.broadcast_enemy_snapshot(_serialize_all_enemies())


func apply_enemy_snapshot(enemies: Array) -> void:
	if NetworkManager.is_world_authority():
		return
	var seen_ids: Dictionary = {}
	for entry_var: Variant in enemies:
		if not (entry_var is Dictionary):
			continue
		var d: Dictionary = entry_var as Dictionary
		var eid: int = int(d.get("id", 0))
		if eid <= 0:
			continue
		seen_ids[eid] = true
		var enemy: EnemyBase = _enemies_by_id.get(eid, null)
		if enemy == null or not is_instance_valid(enemy):
			enemy = _spawn_puppet_from_state(eid, d)
		if enemy != null:
			enemy.apply_network_state(d)

	var to_remove: Array[int] = []
	for eid_var: Variant in _enemies_by_id.keys():
		var eid: int = int(eid_var)
		if not seen_ids.has(eid):
			to_remove.append(eid)
	for eid: int in to_remove:
		var old_enemy: EnemyBase = _enemies_by_id[eid]
		if old_enemy != null and is_instance_valid(old_enemy):
			old_enemy.queue_free()
		_enemies_by_id.erase(eid)


func _spawn_puppet_from_state(eid: int, d: Dictionary) -> EnemyBase:
	var arch_id: StringName = StringName(String(d.get("arch", "greyling")))
	var is_boss: bool = bool(d.get("boss", false))
	var stars: int = int(d.get("stars", 0))
	var enemy: EnemyBase = null
	if is_boss:
		var boss: BossController = BossController.new()
		boss.net_id = eid
		boss.is_network_puppet = true
		boss.configure_boss(arch_id)
		enemy = boss
	else:
		enemy = EnemyBase.new()
		enemy.net_id = eid
		enemy.is_network_puppet = true
		enemy.configure_archetype(arch_id, stars)
	add_child(enemy)
	enemy.global_position = Vector3(float(d.get("x", 0.0)), float(d.get("y", 0.0)), float(d.get("z", 0.0)))
	enemy.rotation.y = float(d.get("yaw", 0.0))
	_enemies_by_id[eid] = enemy
	return enemy


func _on_enemy_event_received(event_type: StringName, payload: Dictionary) -> void:
	if NetworkManager.is_world_authority():
		return
	var eid: int = int(payload.get("id", 0))
	match event_type:
		&"hit":
			var pos_arr: Array = payload.get("pos", [])
			var popup_pos: Vector3 = Vector3.ZERO
			if pos_arr.size() == 3:
				popup_pos = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
			elif _enemies_by_id.has(eid) and is_instance_valid(_enemies_by_id[eid]):
				popup_pos = (_enemies_by_id[eid] as EnemyBase).global_position
			DamagePopup3D.spawn(get_tree().current_scene, popup_pos, "%d" % int(round(float(payload.get("dealt", 0.0)))), StringName(String(payload.get("tag", "normal"))))
			var e: EnemyBase = get_enemy_by_id(eid)
			if e != null and e.health != null:
				e.health.max_hp = maxf(1.0, float(payload.get("mhp", e.health.max_hp)))
				e.health.hp = clampf(float(payload.get("hp", e.health.hp)), 0.0, e.health.max_hp)
				if e is BossController:
					var b: BossController = e as BossController
					if b.boss_data != null:
						EventBus.boss_encounter_updated.emit("%s — %s" % [b.boss_data.display_name, b.boss_data.title], b.health.hp, b.health.max_hp, b.health.hp > 0.0)
				e.call(&"_on_health_changed", e.health.hp, e.health.max_hp)

		&"attack":
			var e: EnemyBase = get_enemy_by_id(eid)
			if e != null:
				e.play_attack_lunge()

		&"stagger":
			var e: EnemyBase = get_enemy_by_id(eid)
			if e != null:
				e.state = EnemyBase.AIState.STAGGERED
				DamagePopup3D.spawn(get_tree().current_scene, e.global_position, "STAGGERED!", &"parry")
				e.call(&"_on_staggered", float(payload.get("dur", 1.5)))

		&"death":
			var e: EnemyBase = get_enemy_by_id(eid)
			if e != null:
				if bool(payload.get("boss", false)):
					var b_data: BossData = ItemDatabase.get_boss(StringName(String(payload.get("boss_id", ""))))
					if b_data != null:
						SaveManager.mark_boss_defeated(b_data.id)
						EventBus.boss_encounter_updated.emit(b_data.display_name, 0.0, b_data.max_hp, false)
						EventBus.notification_posted.emit(
							"%s VANQUISHED! Bring the %s Trophy to the Sacrificial Stones!" % [b_data.display_name.to_upper(), b_data.display_name],
							Color(1.0, 0.88, 0.35)
						)
				_enemies_by_id.erase(eid)
				e.queue_free()

		&"boss_special":
			var p_arr: Array = payload.get("pos", [])
			var v_arr: Array = payload.get("vel", [])
			var c_arr: Array = payload.get("col", [1.0, 0.4, 0.2])
			var dmg_dict: Dictionary = payload.get("dmg", {})
			if p_arr.size() == 3 and v_arr.size() == 3:
				var proj: Projectile = Projectile.new()
				proj.ignore_enemies = true
				var col: Color = Color(float(c_arr[0]), float(c_arr[1]), float(c_arr[2])) if c_arr.size() == 3 else Color(1.0, 0.4, 0.2)
				var boss_ref: Node = get_enemy_by_id(eid)
				proj.setup(
					Vector3(float(v_arr[0]), float(v_arr[1]), float(v_arr[2])),
					0.2,
					NetworkManager.unpack_damage_data(dmg_dict),
					boss_ref,
					col,
					float(payload.get("aoe", 3.2))
				)
				get_tree().current_scene.add_child(proj)
				var sp: Vector3 = Vector3(float(p_arr[0]), float(p_arr[1]), float(p_arr[2]))
				proj.global_position = sp
				ProceduralAudio.play_sfx_3d(&"boss_horn", sp, -6.0)


func _on_enemy_damage_requested(sender_id: int, net_id: int, dmg_payload: Dictionary) -> void:
	if not NetworkManager.is_world_authority():
		return
	var enemy: EnemyBase = get_enemy_by_id(net_id)
	if enemy == null:
		return
	var dmg: DamageData = NetworkManager.unpack_damage_data(dmg_payload)
	var attacker_node: Node = null
	var scene_root: Node = get_tree().current_scene
	if scene_root != null:
		attacker_node = scene_root.get_node_or_null("RemoteViking_%d" % sender_id)
	enemy.receive_damage(dmg, attacker_node)


func _on_enemy_parry_requested(_sender_id: int, net_id: int, duration: float) -> void:
	if not NetworkManager.is_world_authority():
		return
	var enemy: EnemyBase = get_enemy_by_id(net_id)
	if enemy != null:
		enemy.on_parried(duration)


func _on_boss_summon_requested(_sender_id: int, boss_id: StringName, spawn_pos: Vector3) -> void:
	if not NetworkManager.is_world_authority():
		return
	spawn_forsaken_boss(boss_id, spawn_pos)


func _on_full_world_state_requested(peer_id: int) -> void:
	if not NetworkManager.is_world_authority():
		return
	NetworkManager.send_enemy_snapshot_to_peer(peer_id, _serialize_all_enemies())
