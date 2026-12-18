extends Node
## NetworkManager Autoload: 1-10 player multiplayer via WebSocketMultiplayerPeer (WebGL-safe).
## Supports Single-Player, Dedicated/Listen WebSocket Host, and Client Join via URL/Room Code.
## Implements ZDO 64m x 64m zone interest culling, 20Hz throttled unreliable sync, and RPC rate limiting.

const MAX_PLAYERS: int = 10
const DEFAULT_WS_PORT: int = 8765
const ZONE_SIZE: float = 64.0
const SYNC_INTERVAL: float = 0.05 # 20 Hz
const MAX_RPC_PER_SECOND: int = 25

signal peer_list_changed(peers: Dictionary)
signal connection_status_changed(status_text: String, is_connected: bool)
signal remote_player_state_received(peer_id: int, state: Dictionary)
signal remote_world_delta_received(delta_type: StringName, payload: Dictionary)

var is_multiplayer_active: bool = false
var is_dedicated_server: bool = false
var room_code: String = "ODIN-742"
var local_player_name: String = "Viking"
var connected_peers: Dictionary = {} # peer_id -> {"name": String, "zone": Vector2i, "pvp": bool}
var _rate_limit_counts: Dictionary = {} # peer_id -> int
var _rate_limit_timer: float = 0.0
var _sync_accumulator: float = 0.0
var _local_zone: Vector2i = Vector2i.ZERO


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

	# Auto-start headless dedicated server if launched with --headless --server
	if DisplayServer.get_name() == "headless" and OS.get_cmdline_user_args().has("--server"):
		is_dedicated_server = true
		host_websocket_server(DEFAULT_WS_PORT, "DedicatedMidgard")


func _process(delta: float) -> void:
	_rate_limit_timer += delta
	if _rate_limit_timer >= 1.0:
		_rate_limit_timer = 0.0
		_rate_limit_counts.clear()


func start_single_player() -> void:
	disconnect_session()
	is_multiplayer_active = false
	connected_peers = {1: {"name": local_player_name, "zone": Vector2i.ZERO, "pvp": false}}
	connection_status_changed.emit("Single-Player", true)


func host_websocket_server(port: int = DEFAULT_WS_PORT, room_label: String = "") -> Error:
	disconnect_session()
	var peer: WebSocketMultiplayerPeer = WebSocketMultiplayerPeer.new()
	var err: Error = peer.create_server(port)
	if err != OK:
		connection_status_changed.emit("Host failed (err %d)" % err, false)
		return err
	multiplayer.multiplayer_peer = peer
	is_multiplayer_active = true
	room_code = room_label if not room_label.is_empty() else _generate_room_code()
	connected_peers = {1: {"name": local_player_name, "zone": Vector2i.ZERO, "pvp": false}}
	connection_status_changed.emit("Hosting WebSocket :%d (%s)" % [port, room_code], true)
	peer_list_changed.emit(connected_peers)
	return OK


func join_websocket_server(url: String) -> Error:
	disconnect_session()
	var target_url: String = url.strip_edges()
	if target_url.is_empty():
		target_url = "ws://127.0.0.1:%d" % DEFAULT_WS_PORT
	elif not target_url.begins_with("ws://") and not target_url.begins_with("wss://"):
		target_url = "ws://" + target_url
	var peer: WebSocketMultiplayerPeer = WebSocketMultiplayerPeer.new()
	var err: Error = peer.create_client(target_url)
	if err != OK:
		connection_status_changed.emit("Connect failed (err %d)" % err, false)
		return err
	multiplayer.multiplayer_peer = peer
	is_multiplayer_active = true
	connection_status_changed.emit("Connecting to %s..." % target_url, false)
	return OK


func disconnect_session() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	is_multiplayer_active = false
	connected_peers.clear()


func world_pos_to_zone(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / ZONE_SIZE), floori(pos.z / ZONE_SIZE))


func is_in_interest_grid(zone_a: Vector2i, zone_b: Vector2i) -> bool:
	return absi(zone_a.x - zone_b.x) <= 1 and absi(zone_a.y - zone_b.y) <= 1


func broadcast_local_player_state(delta: float, pos: Vector3, yaw: float, anim_state: StringName, pvp_enabled: bool) -> void:
	if not is_multiplayer_active or multiplayer.multiplayer_peer == null:
		return
	_sync_accumulator += delta
	if _sync_accumulator < SYNC_INTERVAL:
		return
	_sync_accumulator = 0.0
	_local_zone = world_pos_to_zone(pos)

	var packed_state: Dictionary = {
		"x": snappedf(pos.x, 0.02),
		"y": snappedf(pos.y, 0.02),
		"z": snappedf(pos.z, 0.02),
		"yaw": snappedf(yaw, 0.02),
		"anim": String(anim_state),
		"zx": _local_zone.x,
		"zy": _local_zone.y,
		"pvp": pvp_enabled,
	}
	if multiplayer.is_server():
		_relay_player_state(1, packed_state)
	else:
		_rpc_submit_player_state.rpc_id(1, packed_state)


func broadcast_world_delta(delta_type: StringName, payload: Dictionary) -> void:
	if not is_multiplayer_active or multiplayer.multiplayer_peer == null:
		return
	if multiplayer.is_server():
		_rpc_apply_world_delta.rpc(String(delta_type), payload)
	else:
		_rpc_request_world_delta.rpc_id(1, String(delta_type), payload)


@rpc("any_peer", "unreliable_ordered")
func _rpc_submit_player_state(state: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not _check_rate_limit(sender_id):
		return
	_relay_player_state(sender_id, state)


func _relay_player_state(sender_id: int, state: Dictionary) -> void:
	var sender_zone: Vector2i = Vector2i(int(state.get("zx", 0)), int(state.get("zy", 0)))
	if connected_peers.has(sender_id):
		connected_peers[sender_id]["zone"] = sender_zone
		connected_peers[sender_id]["pvp"] = bool(state.get("pvp", false))

	for peer_id: int in connected_peers.keys():
		if peer_id == sender_id:
			continue
		var target_zone: Vector2i = connected_peers[peer_id].get("zone", Vector2i.ZERO)
		if is_in_interest_grid(sender_zone, target_zone):
			if peer_id == 1:
				remote_player_state_received.emit(sender_id, state)
			else:
				_rpc_receive_player_state.rpc_id(peer_id, sender_id, state)


@rpc("authority", "unreliable_ordered")
func _rpc_receive_player_state(peer_id: int, state: Dictionary) -> void:
	remote_player_state_received.emit(peer_id, state)


@rpc("any_peer", "reliable")
func _rpc_request_world_delta(delta_type: String, payload: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not _check_rate_limit(sender_id):
		return
	# Server validates basic payload before relaying
	if delta_type.is_empty() or payload.size() > 32:
		return
	_rpc_apply_world_delta.rpc(delta_type, payload)


@rpc("authority", "call_remote", "reliable")
func _rpc_apply_world_delta(delta_type: String, payload: Dictionary) -> void:
	remote_world_delta_received.emit(StringName(delta_type), payload)


@rpc("any_peer", "reliable")
func _rpc_register_profile(player_name: String) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	var safe_name: String = player_name.strip_edges().left(20)
	if safe_name.is_empty():
		safe_name = "Viking_%d" % sender_id
	connected_peers[sender_id] = {"name": safe_name, "zone": Vector2i.ZERO, "pvp": false}
	peer_list_changed.emit(connected_peers)
	_rpc_sync_world_seed.rpc_id(sender_id, SaveManager.active_world_seed, SaveManager.active_world_name, SaveManager.world_deltas)


@rpc("authority", "reliable")
func _rpc_sync_world_seed(world_seed: int, world_name: String, deltas: Dictionary) -> void:
	SaveManager.active_world_seed = world_seed
	SaveManager.active_world_name = world_name
	SaveManager.world_deltas = deltas.duplicate(true)
	EventBus.game_started.emit(world_seed, world_name)


func _check_rate_limit(peer_id: int) -> bool:
	var count: int = int(_rate_limit_counts.get(peer_id, 0)) + 1
	_rate_limit_counts[peer_id] = count
	return count <= MAX_RPC_PER_SECOND


func _on_peer_connected(peer_id: int) -> void:
	if multiplayer.is_server():
		if connected_peers.size() >= MAX_PLAYERS:
			multiplayer.multiplayer_peer.disconnect_peer(peer_id)
			return
		connected_peers[peer_id] = {"name": "Viking_%d" % peer_id, "zone": Vector2i.ZERO, "pvp": false}
		peer_list_changed.emit(connected_peers)


func _on_peer_disconnected(peer_id: int) -> void:
	connected_peers.erase(peer_id)
	peer_list_changed.emit(connected_peers)


func _on_connected_to_server() -> void:
	connection_status_changed.emit("Connected to Host", true)
	_rpc_register_profile.rpc_id(1, local_player_name)


func _on_connection_failed() -> void:
	connection_status_changed.emit("Connection Failed", false)
	is_multiplayer_active = false


func _on_server_disconnected() -> void:
	connection_status_changed.emit("Server Disconnected", false)
	is_multiplayer_active = false


func _generate_room_code() -> String:
	var prefixes: PackedStringArray = PackedStringArray(["ODIN", "THOR", "FREYA", "VALK", "LOKI", "TYR"])
	return "%s-%03d" % [prefixes[randi() % prefixes.size()], randi_range(100, 999)]
