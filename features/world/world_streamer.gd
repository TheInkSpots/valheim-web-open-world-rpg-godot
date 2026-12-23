class_name WorldStreamer
extends Node3D
## Zone-based (64m x 64m ZDO) procedural world streamer.
## Maintains a 3x3 (radius=1) or 5x5 (radius=2) active chunk grid around the player,
## keeping memory well under WebGL budgets while tracking biome transitions and fog-of-war.

const REGROW_CHECK_INTERVAL: float = 2.0

@export var view_radius_chunks: int = 2 # 5x5 chunks = 320m x 320m active area

var generator: WorldSeedGenerator
var active_chunks: Dictionary = {} # Vector2i -> TerrainChunk
var _last_player_chunk: Vector2i = Vector2i(999999, 999999)
var _last_biome: int = -1
var _target_node: Node3D
var _regrow_check_timer: float = 0.0


func _ready() -> void:
	add_to_group(&"world_streamer")
	NetworkManager.remote_world_delta_received.connect(_on_remote_world_delta)


func initialize(world_seed: int, target: Node3D) -> void:
	clear_chunks()
	generator = WorldSeedGenerator.new(world_seed)
	_target_node = target
	_last_player_chunk = Vector2i(999999, 999999)
	_last_biome = -1
	if _target_node != null:
		update_around_position(_target_node.global_position)


func _process(delta: float) -> void:
	if generator == null or _target_node == null or not is_instance_valid(_target_node):
		return
	if _target_node.global_position.y >= DungeonPortal.POCKET_BASE_Y - 100.0:
		return
	update_around_position(_target_node.global_position)
	_regrow_check_timer += delta
	if _regrow_check_timer >= REGROW_CHECK_INTERVAL:
		_regrow_check_timer = 0.0
		check_harvestable_regrowth()


func check_harvestable_regrowth() -> int:
	var now_s: float = WorldClock.get_total_world_seconds()
	var respawned: int = 0
	for chunk: TerrainChunk in active_chunks.values():
		if not is_instance_valid(chunk):
			continue
		var due: PackedStringArray = SaveManager.pop_regrown_harvestables(chunk.chunk_key, now_s)
		for uid: String in due:
			if chunk.respawn_harvestable_by_uid(uid):
				respawned += 1
	return respawned


func update_around_position(world_pos: Vector3) -> void:
	var current_chunk: Vector2i = Vector2i(
		floori(world_pos.x / TerrainChunk.CHUNK_SIZE),
		floori(world_pos.z / TerrainChunk.CHUNK_SIZE)
	)
	var current_biome: WorldSeedGenerator.Biome = generator.get_biome(world_pos.x, world_pos.z)
	if int(current_biome) != _last_biome:
		_last_biome = int(current_biome)
		EventBus.biome_changed.emit(_last_biome, WorldSeedGenerator.get_biome_name(current_biome))

	if current_chunk == _last_player_chunk:
		return
	_last_player_chunk = current_chunk

	var needed: Dictionary = {}
	for dz: int in range(-view_radius_chunks, view_radius_chunks + 1):
		for dx: int in range(-view_radius_chunks, view_radius_chunks + 1):
			var c: Vector2i = Vector2i(current_chunk.x + dx, current_chunk.y + dz)
			needed[c] = true
			if absi(dx) <= 1 and absi(dz) <= 1:
				SaveManager.mark_zone_discovered(c)
			if not active_chunks.has(c):
				_load_chunk(c)

	# Unload distant chunks immediately to preserve WebGL memory budget
	var to_unload: Array[Vector2i] = []
	for existing: Vector2i in active_chunks.keys():
		if not needed.has(existing):
			to_unload.append(existing)
	for c: Vector2i in to_unload:
		var chunk: TerrainChunk = active_chunks[c]
		if is_instance_valid(chunk):
			chunk.queue_free()
		active_chunks.erase(c)


func get_height_at(x: float, z: float) -> float:
	if generator == null:
		return 0.0
	return generator.get_height(x, z)


func get_biome_at(x: float, z: float) -> WorldSeedGenerator.Biome:
	if generator == null:
		return WorldSeedGenerator.Biome.MEADOWS
	return generator.get_biome(x, z)


func reveal_boss_altar(boss_id: StringName) -> void:
	if generator == null:
		return
	var boss: BossData = ItemDatabase.get_boss(boss_id)
	var altar_pos: Vector3 = generator.get_altar_position(boss_id)
	SaveManager.discover_boss_altar(boss_id, altar_pos)
	NetworkManager.broadcast_world_delta(&"discover_altar", {"boss_id": String(boss_id)})
	var bname: String = LocaleManager.tr_key_or("BOSS_%s_NAME" % String(boss_id).to_upper(), boss.display_name if boss != null else String(boss_id))
	EventBus.notification_posted.emit(
		tr("NOTIFY_VEGVISIR_REVEAL_FMT") % [bname, int(altar_pos.x), int(altar_pos.z)],
		boss.accent_color if boss != null else Color.GOLD
	)


func clear_chunks() -> void:
	for c: Vector2i in active_chunks.keys():
		var chunk: TerrainChunk = active_chunks[c]
		if is_instance_valid(chunk):
			chunk.queue_free()
	active_chunks.clear()


func _load_chunk(coords: Vector2i) -> void:
	var chunk: TerrainChunk = TerrainChunk.new()
	add_child(chunk)
	chunk.build_chunk(coords, generator)
	active_chunks[coords] = chunk


func _on_remote_world_delta(delta_type: StringName, payload: Dictionary) -> void:
	match delta_type:
		&"remove_harvestable":
			var ckey: String = String(payload.get("chunk", ""))
			var uid: String = String(payload.get("uid", ""))
			var regrow_s: float = float(payload.get("regrow_s", -1.0))
			SaveManager.record_harvestable_removed(ckey, uid, regrow_s)
			for chunk: TerrainChunk in active_chunks.values():
				if chunk.chunk_key == ckey:
					chunk.remove_harvestable_by_uid(uid)
					break
		&"damage_harvestable":
			var ckey: String = String(payload.get("chunk", ""))
			var uid: String = String(payload.get("uid", ""))
			var new_hp: float = float(payload.get("hp", 0.0))
			for chunk: TerrainChunk in active_chunks.values():
				if chunk.chunk_key == ckey:
					chunk.apply_remote_harvestable_damage(uid, new_hp)
					break
		&"discover_altar":
			if generator != null:
				var boss_id: StringName = StringName(String(payload.get("boss_id", "")))
				if boss_id != &"":
					SaveManager.discover_boss_altar(boss_id, generator.get_altar_position(boss_id))
		&"defeat_boss":
			var boss_id: StringName = StringName(String(payload.get("boss_id", "")))
			if boss_id != &"":
				SaveManager.mark_boss_defeated(boss_id)
