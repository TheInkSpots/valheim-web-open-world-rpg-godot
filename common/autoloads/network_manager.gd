extends Node
## NetworkManager Autoload: 1-10 player multiplayer supporting:
## - Single-Player
## - WebRTC P2P Star Topology (WebRTCMultiplayerPeer) via lightweight WSS Signaling Server
##   (ideal for GitHub Pages + Cloudflare Tunnel — zero gameplay traffic on the server)
## - Direct WebSocket (WebSocketMultiplayerPeer) for dedicated/LAN hosting
## Implements 64m ZDO zone interest culling, 20Hz unreliable sync, full peer roster sync,
## live world chatroom RPCs, and per-peer RPC rate limiting.

enum TransportMode {
	SINGLE_PLAYER,
	WEBSOCKET,
	WEBRTC_P2P,
}

const MAX_PLAYERS: int = 10
const DEFAULT_WS_PORT: int = 8765
const ZONE_SIZE: float = 64.0
const INTEREST_RADIUS_ZONES: int = 3
const SYNC_INTERVAL: float = 0.05 # 20 Hz
const ROSTER_SYNC_INTERVAL: float = 2.0
const CLOCK_SYNC_INTERVAL: float = 5.0
const SIGNALING_KEEPALIVE_SEC: float = 25.0
const SIGNALING_CONNECT_TIMEOUT_SEC: float = 10.0
const MAX_STATE_RPC_PER_SECOND: int = 35
const MAX_ACTION_RPC_PER_SECOND: int = 45
const MAX_CHAT_HISTORY: int = 100
const MAX_CHAT_LEN: int = 180
const MAX_DEBUG_LOGS: int = 40
const DEFAULT_ROOM_CODE: String = "MIDGARD"
const DEFAULT_ICE_SERVERS: Array = [
	{"urls": ["stun:stun.l.google.com:19302", "stun:stun1.l.google.com:19302", "stun:stun.cloudflare.com:3478"]},
]

signal peer_list_changed(peers: Dictionary)
signal connection_status_changed(status_text: String, is_connected: bool)
signal remote_player_state_received(peer_id: int, state: Dictionary)
signal remote_world_delta_received(delta_type: StringName, payload: Dictionary)
signal chat_message_received(entry: Dictionary)
signal chat_history_synced()
signal sleep_votes_updated(sleeping_count: int, total_players: int, sleeping_peer_ids: Array)
signal sleep_transition_started(next_day: int, morning_time: float)
signal room_hosted(room_code: String, signaling_url: String)
signal debug_log_added(line: String)
signal signaling_room_ready(is_host: bool, room_code: String, room_id: String)
signal signaling_failed(reason: String)
signal tunnel_test_completed(ok: bool, message: String)
signal enemy_snapshot_received(enemies: Array)
signal enemy_event_received(event_type: StringName, payload: Dictionary)
signal enemy_damage_requested(sender_id: int, net_id: int, dmg_payload: Dictionary)
signal enemy_parry_requested(sender_id: int, net_id: int, duration: float)
signal enemy_attack_player_received(enemy_net_id: int, dmg_payload: Dictionary)
signal pvp_damage_received(attacker_peer_id: int, dmg_payload: Dictionary)
signal boss_summon_requested(sender_id: int, boss_id: StringName, spawn_pos: Vector3)
signal ship_snapshot_received(ships: Array)
signal ship_control_requested(sender_id: int, ship_uid: String, control: Dictionary)
signal loot_grant_received(item_id: StringName, amount: int)
signal world_clock_synced(clock_data: Dictionary)
signal full_world_state_requested(peer_id: int)

var transport_mode: TransportMode = TransportMode.SINGLE_PLAYER
var is_multiplayer_active: bool = false
var is_dedicated_server: bool = false
var signaling_url: String = ""
var room_code: String = DEFAULT_ROOM_CODE
var room_id: String = ""
var local_peer_id: int = 1
var local_player_name: String = "Viking"
var connected_peers: Dictionary = {} # peer_id (int) -> {"id": int, "name": String, "zone": Vector2i, "pvp": bool, "is_host": bool}
var chat_history: Array[Dictionary] = []
var sleeping_peers: Dictionary = {} # peer_id (int) -> bool
var debug_logs: PackedStringArray = PackedStringArray()

var _state_rate_counts: Dictionary = {} # peer_id -> int
var _action_rate_counts: Dictionary = {} # peer_id -> int
var _rate_limit_timer: float = 0.0
var _sync_accumulator: float = 0.0
var _roster_sync_timer: float = 0.0
var _clock_sync_timer: float = 0.0
var _force_immediate_sync: bool = false
var _local_zone: Vector2i = Vector2i.ZERO
var _last_peer_states: Dictionary = {} # peer_id (int) -> Dictionary

# WebRTC P2P signaling state
var _sig_ws: WebSocketPeer = null
var _sig_was_open: bool = false
var _sig_keepalive_timer: float = 0.0
var _sig_connect_timer: float = 0.0
var _rtc_mp: WebRTCMultiplayerPeer = null
var _rtc_peers: Dictionary = {} # peer_id (int) -> WebRTCPeerConnection
var _remote_desc_set: Dictionary = {} # peer_id (int) -> bool
var _pending_ice: Dictionary = {} # peer_id (int) -> Array[Dictionary]
var _ice_flush_timers: Dictionary = {} # peer_id (int) -> float
var _ice_servers: Array = []
var _pending_role: String = "" # "host", "join", or "join_or_host"
var _pending_room: String = DEFAULT_ROOM_CODE
var _diag_http: HTTPRequest = null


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
		_state_rate_counts.clear()
		_action_rate_counts.clear()

	_poll_signaling(delta)
	_tick_ice_flush_timers(delta)

	if is_multiplayer_active and multiplayer.multiplayer_peer != null and multiplayer.is_server():
		_roster_sync_timer += delta
		if _roster_sync_timer >= ROSTER_SYNC_INTERVAL:
			_roster_sync_timer = 0.0
			if connected_peers.size() > 1:
				_rpc_sync_peer_roster.rpc(connected_peers)
		_clock_sync_timer += delta
		if _clock_sync_timer >= CLOCK_SYNC_INTERVAL:
			_clock_sync_timer = 0.0
			if connected_peers.size() > 1:
				_rpc_sync_world_clock.rpc(WorldClock.serialize())


func is_world_authority() -> bool:
	if not is_multiplayer_active or multiplayer.multiplayer_peer == null:
		return true
	return multiplayer.is_server()


static func normalize_signaling_url(raw_url: String) -> String:
	var trimmed: String = raw_url.strip_edges()
	while (trimmed.begins_with("\"") and trimmed.ends_with("\"")) or (trimmed.begins_with("'") and trimmed.ends_with("'")):
		if trimmed.length() < 2:
			break
		trimmed = trimmed.substr(1, trimmed.length() - 2).strip_edges()
	if trimmed.is_empty():
		return ""
	# If the user pasted a full GitHub Pages invite link containing ?ws= or &ws=, extract it.
	if trimmed.contains("?ws=") or trimmed.contains("&ws="):
		var q_idx: int = trimmed.find("?")
		if q_idx >= 0:
			var query_part: String = trimmed.substr(q_idx)
			var parsed_params: Dictionary = WebPlatformBridge.parse_query_string(query_part)
			var extracted_ws: String = String(parsed_params.get("ws", "")).strip_edges()
			if not extracted_ws.is_empty():
				return normalize_signaling_url(extracted_ws)
	while trimmed.ends_with("/"):
		trimmed = trimmed.left(trimmed.length() - 1)
	if trimmed.to_lower().ends_with("/health"):
		trimmed = trimmed.left(trimmed.length() - 7)
	while trimmed.ends_with("/"):
		trimmed = trimmed.left(trimmed.length() - 1)
	if trimmed.is_empty():
		return ""
	if trimmed.begins_with("https://"):
		return "wss://" + trimmed.substr(8)
	if trimmed.begins_with("http://"):
		return "ws://" + trimmed.substr(7)
	if trimmed.begins_with("wss://") or trimmed.begins_with("ws://"):
		return trimmed
	if (
		trimmed.begins_with("localhost")
		or trimmed.begins_with("127.0.0.1")
		or trimmed.begins_with("192.168.")
		or trimmed.begins_with("10.")
	):
		return "ws://" + trimmed
	return "wss://" + trimmed


static func signaling_url_to_health_url(raw_url: String) -> String:
	var norm: String = normalize_signaling_url(raw_url)
	if norm.is_empty():
		return ""
	if norm.begins_with("wss://"):
		return "https://" + norm.substr(6) + "/health"
	if norm.begins_with("ws://"):
		return "http://" + norm.substr(5) + "/health"
	return norm + "/health"


func _cleanup_diag_http() -> void:
	if _diag_http != null:
		if is_instance_valid(_diag_http):
			_diag_http.cancel_request()
			_diag_http.queue_free()
		_diag_http = null


func test_signaling_tunnel(raw_url: String) -> void:
	_cleanup_diag_http()
	var health_url: String = signaling_url_to_health_url(raw_url)
	if health_url.is_empty():
		tunnel_test_completed.emit(false, "Enter a Signaling Tunnel URL first.")
		return
	var req: HTTPRequest = HTTPRequest.new()
	req.timeout = 6.0
	add_child(req)
	_diag_http = req
	req.request_completed.connect(_on_tunnel_test_completed.bind(health_url))
	var err: Error = req.request(health_url)
	if err != OK:
		_cleanup_diag_http()
		tunnel_test_completed.emit(false, "Could not start tunnel test (err %d)." % err)


func _on_tunnel_test_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, health_url: String) -> void:
	_cleanup_diag_http()
	var text: String = body.get_string_from_utf8()
	if result == HTTPRequest.RESULT_SUCCESS and response_code == 200 and text.contains("valheim-webrtc-signaling"):
		var active_rooms: int = 0
		var parsed: Variant = JSON.parse_string(text)
		if parsed is Dictionary:
			active_rooms = int((parsed as Dictionary).get("activeRooms", 0))
		var ok_msg: String = "Tunnel OK (200) — Signaling server online (active rooms: %d)." % active_rooms
		_log_debug("DIAG", ok_msg)
		tunnel_test_completed.emit(true, ok_msg)
		return
	if result == HTTPRequest.RESULT_SUCCESS and response_code == 404:
		var msg_404: String = "Tunnel returned HTTP 404 (not signaling server). If ~/.cloudflared/config.yml exists, run: cd server && pnpm run tunnel"
		_log_debug("DIAG", msg_404)
		tunnel_test_completed.emit(false, msg_404)
		return
	if result == HTTPRequest.RESULT_SUCCESS and response_code >= 500:
		var msg_5xx: String = "Tunnel returned HTTP %d — check that 'pnpm start' is running on port 8080 and cloudflared is connected." % response_code
		_log_debug("DIAG", msg_5xx)
		tunnel_test_completed.emit(false, msg_5xx)
		return
	var msg_fail: String = "Cannot reach %s (DNS/CORS/404). Open it in a browser tab: HTTP 404 means ~/.cloudflared/config.yml hijacked quick tunnel — run 'cd server && pnpm run tunnel'." % health_url
	_log_debug("DIAG", msg_fail)
	tunnel_test_completed.emit(false, msg_fail)


func _run_signaling_health_probe(sig_url: String, close_code: int) -> void:
	_cleanup_diag_http()
	var health_url: String = signaling_url_to_health_url(sig_url)
	if health_url.is_empty():
		return
	var req: HTTPRequest = HTTPRequest.new()
	req.timeout = 6.0
	add_child(req)
	_diag_http = req
	req.request_completed.connect(_on_diag_health_completed.bind(health_url, close_code))
	var err: Error = req.request(health_url)
	if err != OK:
		_cleanup_diag_http()


func _on_diag_health_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, health_url: String, close_code: int) -> void:
	_cleanup_diag_http()
	if _rtc_mp != null or _sig_ws != null:
		return
	var text: String = body.get_string_from_utf8()
	var diag_msg: String = ""
	if result == HTTPRequest.RESULT_SUCCESS and response_code == 200 and text.contains("valheim-webrtc-signaling"):
		diag_msg = "Signaling closed (code %d), though /health returned 200 OK — retry in a few seconds or check WebSocket proxy/firewall." % close_code
	elif result == HTTPRequest.RESULT_SUCCESS and response_code == 404:
		diag_msg = "Signaling closed (code %d): Tunnel returned HTTP 404 (not signaling server). If ~/.cloudflared/config.yml exists, run: cd server && pnpm run tunnel" % close_code
	elif result == HTTPRequest.RESULT_SUCCESS and response_code >= 500:
		diag_msg = "Signaling closed (code %d): Tunnel returned HTTP %d — check that 'pnpm start' is running on port 8080 and cloudflared is connected." % [close_code, response_code]
	else:
		diag_msg = "Signaling closed (code %d): Cannot reach %s (DNS/CORS/404). Open it in a browser tab: HTTP 404 means ~/.cloudflared/config.yml hijacked quick tunnel — run 'cd server && pnpm run tunnel'." % [close_code, health_url]
	_log_debug("DIAG", diag_msg)
	connection_status_changed.emit(diag_msg, false)
	signaling_failed.emit(diag_msg)


func get_transport_label() -> String:
	match transport_mode:
		TransportMode.WEBRTC_P2P:
			return "WebRTC P2P"
		TransportMode.WEBSOCKET:
			return "WebSocket"
		_:
			return "Single-Player"


func start_single_player() -> void:
	disconnect_session()
	transport_mode = TransportMode.SINGLE_PLAYER
	is_multiplayer_active = false
	local_peer_id = 1
	connected_peers = {1: _make_peer_entry(1, local_player_name, Vector2i.ZERO, false)}
	connection_status_changed.emit("Single-Player", true)
	peer_list_changed.emit(connected_peers)


func host_webrtc_room(raw_signaling_url: String, room_label: String = DEFAULT_ROOM_CODE) -> Error:
	_pending_role = "host"
	return _connect_signaling(raw_signaling_url, room_label)


func join_webrtc_room(raw_signaling_url: String, room_label: String = DEFAULT_ROOM_CODE) -> Error:
	_pending_role = "join"
	return _connect_signaling(raw_signaling_url, room_label)


func quick_play_webrtc_room(raw_signaling_url: String, room_label: String = DEFAULT_ROOM_CODE) -> Error:
	_pending_role = "join_or_host"
	return _connect_signaling(raw_signaling_url, room_label)


func _connect_signaling(raw_url: String, room_label: String) -> Error:
	var role: String = _pending_role
	disconnect_session()
	_pending_role = role

	var norm_url: String = normalize_signaling_url(raw_url)
	if norm_url.is_empty():
		connection_status_changed.emit("Enter a Signaling Tunnel URL first", false)
		return ERR_INVALID_PARAMETER

	signaling_url = norm_url
	var clean_room: String = room_label.strip_edges().to_upper()
	room_code = clean_room if not clean_room.is_empty() else DEFAULT_ROOM_CODE
	_pending_room = room_code
	_ice_servers = DEFAULT_ICE_SERVERS.duplicate(true)

	_sig_ws = WebSocketPeer.new()
	_sig_was_open = false
	_sig_keepalive_timer = 0.0
	_sig_connect_timer = 0.0
	var err: Error = _sig_ws.connect_to_url(signaling_url)
	if err != OK:
		_sig_ws = null
		var fail_msg: String = "Signaling connect failed (err %d)" % err
		connection_status_changed.emit(fail_msg, false)
		signaling_failed.emit(fail_msg)
		return err

	transport_mode = TransportMode.WEBRTC_P2P
	is_multiplayer_active = true
	local_peer_id = 1 if _pending_role == "host" else 0
	connected_peers.clear()
	_log_debug("SIGNAL", "Connecting to %s (role=%s, room=%s, name=%s)" % [signaling_url, _pending_role, room_code, local_player_name])
	connection_status_changed.emit("Connecting to signaling %s..." % signaling_url, false)
	return OK


func host_websocket_server(port: int = DEFAULT_WS_PORT, room_label: String = "") -> Error:
	disconnect_session()
	var peer: WebSocketMultiplayerPeer = WebSocketMultiplayerPeer.new()
	var err: Error = peer.create_server(port)
	if err != OK:
		connection_status_changed.emit("Host failed (err %d)" % err, false)
		return err
	multiplayer.multiplayer_peer = peer
	transport_mode = TransportMode.WEBSOCKET
	is_multiplayer_active = true
	local_peer_id = 1
	room_code = room_label if not room_label.is_empty() else _generate_room_code()
	connected_peers = {1: _make_peer_entry(1, local_player_name, _local_zone, false)}
	connection_status_changed.emit("Hosting WebSocket :%d (%s)" % [port, room_code], true)
	peer_list_changed.emit(connected_peers)
	return OK


func join_websocket_server(url: String) -> Error:
	disconnect_session()
	var target_url: String = url.strip_edges()
	if target_url.is_empty():
		target_url = "ws://127.0.0.1:%d" % DEFAULT_WS_PORT
	elif not target_url.begins_with("ws://") and not target_url.begins_with("wss://"):
		target_url = normalize_signaling_url(target_url)
	var peer: WebSocketMultiplayerPeer = WebSocketMultiplayerPeer.new()
	var err: Error = peer.create_client(target_url)
	if err != OK:
		connection_status_changed.emit("Connect failed (err %d)" % err, false)
		return err
	multiplayer.multiplayer_peer = peer
	transport_mode = TransportMode.WEBSOCKET
	is_multiplayer_active = true
	connection_status_changed.emit("Connecting to %s..." % target_url, false)
	return OK


func disconnect_session() -> void:
	_cleanup_diag_http()
	if _sig_ws != null:
		_sig_ws.close()
		_sig_ws = null
	_sig_was_open = false
	_sig_keepalive_timer = 0.0
	_sig_connect_timer = 0.0

	var peer_ids: Array = _rtc_peers.keys()
	for pid_var: Variant in peer_ids:
		_cleanup_rtc_peer(int(pid_var))
	_rtc_peers.clear()
	_remote_desc_set.clear()
	_pending_ice.clear()
	_ice_flush_timers.clear()
	_rtc_mp = null

	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null

	is_multiplayer_active = false
	transport_mode = TransportMode.SINGLE_PLAYER
	room_id = ""
	local_peer_id = 1
	_force_immediate_sync = false
	_roster_sync_timer = 0.0
	_last_peer_states.clear()
	connected_peers.clear()
	chat_history.clear()
	sleeping_peers.clear()


func world_pos_to_zone(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / ZONE_SIZE), floori(pos.z / ZONE_SIZE))


func is_in_interest_grid(zone_a: Vector2i, zone_b: Vector2i) -> bool:
	return absi(zone_a.x - zone_b.x) <= INTEREST_RADIUS_ZONES and absi(zone_a.y - zone_b.y) <= INTEREST_RADIUS_ZONES


func broadcast_local_player_state(delta: float, pos: Vector3, yaw: float, anim_state: StringName, pvp_enabled: bool) -> void:
	if not is_multiplayer_active or multiplayer.multiplayer_peer == null:
		return
	_sync_accumulator += delta
	if not _force_immediate_sync and _sync_accumulator < SYNC_INTERVAL:
		return
	_sync_accumulator = 0.0
	_force_immediate_sync = false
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
		if not connected_peers.has(1):
			connected_peers[1] = _make_peer_entry(1, local_player_name, _local_zone, pvp_enabled)
		else:
			connected_peers[1]["name"] = local_player_name
			connected_peers[1]["zone"] = _local_zone
			connected_peers[1]["pvp"] = pvp_enabled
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


func send_world_delta_to_peer(peer_id: int, delta_type: StringName, payload: Dictionary) -> void:
	if not is_multiplayer_active or multiplayer.multiplayer_peer == null or not multiplayer.is_server():
		return
	if peer_id > 1:
		_rpc_apply_world_delta.rpc_id(peer_id, String(delta_type), payload)


func broadcast_clock_now() -> void:
	if is_multiplayer_active and multiplayer.multiplayer_peer != null and multiplayer.is_server() and connected_peers.size() > 1:
		_rpc_sync_world_clock.rpc(WorldClock.serialize())


static func pack_damage_data(d: DamageData) -> Dictionary:
	if d == null:
		return {}
	return {
		"amt": snappedf(d.amount, 0.05),
		"type": d.damage_type,
		"stg": snappedf(d.stagger_damage, 0.05),
		"kb": snappedf(d.knockback_force, 0.05),
		"dx": snappedf(d.knockback_direction.x, 0.01),
		"dy": snappedf(d.knockback_direction.y, 0.01),
		"dz": snappedf(d.knockback_direction.z, 0.01),
		"pl": d.is_from_player,
		"chop": d.is_chop,
		"pick": d.is_pickaxe,
		"tier": d.tool_tier,
		"crit": d.is_crit,
		"src": String(d.source_name),
	}


static func unpack_damage_data(dict: Dictionary) -> DamageData:
	var dir: Vector3 = Vector3(float(dict.get("dx", 0.0)), float(dict.get("dy", 0.0)), float(dict.get("dz", 0.0)))
	var d: DamageData = DamageData.create(
		float(dict.get("amt", 0.0)),
		int(dict.get("type", DamageData.DamageType.BLUNT)),
		float(dict.get("stg", 0.0)),
		float(dict.get("kb", 0.0)),
		dir,
		bool(dict.get("pl", false))
	)
	d.is_chop = bool(dict.get("chop", false))
	d.is_pickaxe = bool(dict.get("pick", false))
	d.tool_tier = int(dict.get("tier", 0))
	d.is_crit = bool(dict.get("crit", false))
	d.source_name = StringName(String(dict.get("src", "")))
	return d


func broadcast_enemy_snapshot(enemies: Array) -> void:
	if is_multiplayer_active and multiplayer.multiplayer_peer != null and multiplayer.is_server() and connected_peers.size() > 1:
		_rpc_sync_enemies.rpc(enemies)


func send_enemy_snapshot_to_peer(peer_id: int, enemies: Array) -> void:
	if is_multiplayer_active and multiplayer.multiplayer_peer != null and multiplayer.is_server() and peer_id > 1:
		_rpc_sync_enemies_reliable.rpc_id(peer_id, enemies)


func broadcast_enemy_event(event_type: StringName, payload: Dictionary) -> void:
	if is_multiplayer_active and multiplayer.multiplayer_peer != null and multiplayer.is_server() and connected_peers.size() > 1:
		_rpc_enemy_event.rpc(String(event_type), payload)


func request_enemy_damage(net_id: int, dmg: DamageData) -> void:
	if is_multiplayer_active and multiplayer.multiplayer_peer != null and not multiplayer.is_server():
		_rpc_request_enemy_damage.rpc_id(1, net_id, pack_damage_data(dmg))


func request_enemy_parry(net_id: int, stagger_duration: float) -> void:
	if is_multiplayer_active and multiplayer.multiplayer_peer != null and not multiplayer.is_server():
		_rpc_request_enemy_parry.rpc_id(1, net_id, stagger_duration)


func notify_enemy_attack_player(target_peer_id: int, enemy_net_id: int, dmg: DamageData) -> void:
	if is_multiplayer_active and multiplayer.multiplayer_peer != null and multiplayer.is_server() and target_peer_id > 1:
		_rpc_enemy_attack_player.rpc_id(target_peer_id, enemy_net_id, pack_damage_data(dmg))


func request_pvp_damage(target_peer_id: int, dmg: DamageData) -> void:
	if not is_multiplayer_active or multiplayer.multiplayer_peer == null:
		return
	var packed: Dictionary = pack_damage_data(dmg)
	if multiplayer.is_server():
		if bool(connected_peers.get(1, {}).get("pvp", false)) and bool(connected_peers.get(target_peer_id, {}).get("pvp", false)):
			_rpc_receive_pvp_damage.rpc_id(target_peer_id, 1, packed)
	else:
		_rpc_request_pvp_damage.rpc_id(1, target_peer_id, packed)


func request_summon_boss(boss_id: StringName, spawn_pos: Vector3) -> void:
	if is_multiplayer_active and multiplayer.multiplayer_peer != null and not multiplayer.is_server():
		_rpc_request_summon_boss.rpc_id(1, String(boss_id), [spawn_pos.x, spawn_pos.y, spawn_pos.z])


func request_pickup_loot(loot_uid: String) -> void:
	if is_multiplayer_active and multiplayer.multiplayer_peer != null and not multiplayer.is_server():
		_rpc_request_pickup_loot.rpc_id(1, loot_uid)


func grant_loot_to_peer(peer_id: int, item_id: StringName, amount: int) -> void:
	if not is_multiplayer_active or multiplayer.multiplayer_peer == null or not multiplayer.is_server():
		return
	if peer_id == 1:
		loot_grant_received.emit(item_id, amount)
	elif peer_id > 1:
		_rpc_grant_loot.rpc_id(peer_id, String(item_id), amount)


func broadcast_ship_snapshot(ships: Array) -> void:
	if is_multiplayer_active and multiplayer.multiplayer_peer != null and multiplayer.is_server() and connected_peers.size() > 1:
		_rpc_sync_ships.rpc(ships)


func send_ship_snapshot_to_peer(peer_id: int, ships: Array) -> void:
	if is_multiplayer_active and multiplayer.multiplayer_peer != null and multiplayer.is_server() and peer_id > 1:
		_rpc_sync_ships_reliable.rpc_id(peer_id, ships)


func request_ship_control(ship_uid: String, control: Dictionary, reliable: bool = false) -> void:
	if is_multiplayer_active and multiplayer.multiplayer_peer != null and not multiplayer.is_server():
		if reliable:
			_rpc_request_ship_control_reliable.rpc_id(1, ship_uid, control)
		else:
			_rpc_request_ship_control_unreliable.rpc_id(1, ship_uid, control)


func send_chat_message(raw_text: String) -> void:
	var clean: String = _sanitize_chat_text(raw_text)
	if clean.is_empty():
		return
	if not is_multiplayer_active or multiplayer.multiplayer_peer == null:
		_append_chat_entry({
			"sender_id": 1,
			"sender_name": local_player_name,
			"text": clean,
			"time": _time_str(),
			"is_system": false,
		})
	elif multiplayer.is_server():
		_broadcast_chat(1, local_player_name, clean, false)
	else:
		_rpc_submit_chat_message.rpc_id(1, clean)


@rpc("any_peer", "unreliable_ordered")
func _rpc_submit_player_state(state: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not _check_state_rate_limit(sender_id):
		return
	_relay_player_state(sender_id, state)


func _relay_player_state(sender_id: int, state: Dictionary) -> void:
	var sender_zone: Vector2i = Vector2i(int(state.get("zx", 0)), int(state.get("zy", 0)))
	_last_peer_states[sender_id] = state
	if connected_peers.has(sender_id):
		connected_peers[sender_id]["zone"] = sender_zone
		connected_peers[sender_id]["pvp"] = bool(state.get("pvp", false))

	for peer_id_var: Variant in connected_peers.keys():
		var peer_id: int = int(peer_id_var)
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
	if not _check_action_rate_limit(sender_id):
		return
	if delta_type.is_empty() or payload.size() > 32:
		return
	# Apply locally on Host AND relay to all other connected clients (avoiding sender echo).
	remote_world_delta_received.emit(StringName(delta_type), payload)
	for peer_id_var: Variant in connected_peers.keys():
		var pid: int = int(peer_id_var)
		if pid != 1 and pid != sender_id:
			_rpc_apply_world_delta.rpc_id(pid, delta_type, payload)


@rpc("authority", "call_remote", "reliable")
func _rpc_apply_world_delta(delta_type: String, payload: Dictionary) -> void:
	remote_world_delta_received.emit(StringName(delta_type), payload)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_sync_world_clock(clock_data: Dictionary) -> void:
	WorldClock.deserialize(clock_data)
	world_clock_synced.emit(clock_data)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_sync_enemies(enemies: Array) -> void:
	enemy_snapshot_received.emit(enemies)


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_enemies_reliable(enemies: Array) -> void:
	enemy_snapshot_received.emit(enemies)


@rpc("authority", "call_remote", "reliable")
func _rpc_enemy_event(event_type: String, payload: Dictionary) -> void:
	enemy_event_received.emit(StringName(event_type), payload)


@rpc("any_peer", "reliable")
func _rpc_request_enemy_damage(net_id: int, dmg_payload: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not _check_action_rate_limit(sender_id):
		return
	enemy_damage_requested.emit(sender_id, net_id, dmg_payload)


@rpc("any_peer", "reliable")
func _rpc_request_enemy_parry(net_id: int, duration: float) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not _check_action_rate_limit(sender_id):
		return
	enemy_parry_requested.emit(sender_id, net_id, clampf(duration, 0.2, 4.0))


@rpc("authority", "call_remote", "reliable")
func _rpc_enemy_attack_player(enemy_net_id: int, dmg_payload: Dictionary) -> void:
	enemy_attack_player_received.emit(enemy_net_id, dmg_payload)


@rpc("any_peer", "reliable")
func _rpc_request_pvp_damage(target_peer_id: int, dmg_payload: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not _check_action_rate_limit(sender_id):
		return
	if not bool(connected_peers.get(sender_id, {}).get("pvp", false)) or not bool(connected_peers.get(target_peer_id, {}).get("pvp", false)):
		return
	if target_peer_id == 1:
		pvp_damage_received.emit(sender_id, dmg_payload)
	else:
		_rpc_receive_pvp_damage.rpc_id(target_peer_id, sender_id, dmg_payload)


@rpc("authority", "call_remote", "reliable")
func _rpc_receive_pvp_damage(attacker_peer_id: int, dmg_payload: Dictionary) -> void:
	pvp_damage_received.emit(attacker_peer_id, dmg_payload)


@rpc("any_peer", "reliable")
func _rpc_request_summon_boss(boss_id: String, pos_arr: Array) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not _check_action_rate_limit(sender_id):
		return
	if boss_id.is_empty() or pos_arr.size() != 3:
		return
	boss_summon_requested.emit(sender_id, StringName(boss_id), Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2])))


@rpc("any_peer", "reliable")
func _rpc_request_pickup_loot(loot_uid: String) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not _check_action_rate_limit(sender_id):
		return
	if loot_uid.is_empty():
		return
	remote_world_delta_received.emit(&"claim_loot", {"uid": loot_uid, "peer_id": sender_id})


@rpc("authority", "call_remote", "reliable")
func _rpc_grant_loot(item_id: String, amount: int) -> void:
	if amount > 0 and not item_id.is_empty():
		loot_grant_received.emit(StringName(item_id), amount)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_sync_ships(ships: Array) -> void:
	ship_snapshot_received.emit(ships)


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_ships_reliable(ships: Array) -> void:
	ship_snapshot_received.emit(ships)


@rpc("any_peer", "reliable")
func _rpc_request_ship_control_reliable(ship_uid: String, control: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not _check_action_rate_limit(sender_id):
		return
	if not ship_uid.is_empty():
		ship_control_requested.emit(sender_id, ship_uid, control)


@rpc("any_peer", "unreliable_ordered")
func _rpc_request_ship_control_unreliable(ship_uid: String, control: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not _check_state_rate_limit(sender_id):
		return
	if not ship_uid.is_empty():
		ship_control_requested.emit(sender_id, ship_uid, control)


@rpc("any_peer", "reliable")
func _rpc_register_profile(player_name: String) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	var safe_name: String = player_name.strip_edges().left(20)
	if safe_name.is_empty():
		safe_name = "Viking_%d" % sender_id
	connected_peers[sender_id] = _make_peer_entry(sender_id, safe_name, Vector2i.ZERO, false)
	peer_list_changed.emit(connected_peers)

	_rpc_sync_world_seed.rpc_id(sender_id, SaveManager.active_world_seed, SaveManager.active_world_name, SaveManager.world_deltas, WorldClock.serialize())
	_rpc_sync_peer_roster.rpc(connected_peers)

	# Replay latest known positions of all currently active peers so joiners see everyone immediately
	for pid_var: Variant in _last_peer_states.keys():
		var pid: int = int(pid_var)
		if pid != sender_id:
			_rpc_receive_player_state.rpc_id(sender_id, pid, _last_peer_states[pid])
	_force_immediate_sync = true

	full_world_state_requested.emit(sender_id)
	if not chat_history.is_empty():
		var start_idx: int = maxi(0, chat_history.size() - 30)
		var recent: Array = []
		for ci: int in range(start_idx, chat_history.size()):
			recent.append(chat_history[ci])
		_rpc_sync_chat_history.rpc_id(sender_id, recent)
	_broadcast_chat(0, "Valheim", "%s arrived in Midgard!" % safe_name, true)


@rpc("authority", "reliable")
func _rpc_sync_world_seed(world_seed: int, world_name: String, deltas: Dictionary, clock_data: Dictionary) -> void:
	SaveManager.active_world_seed = world_seed
	SaveManager.active_world_name = world_name
	SaveManager.world_deltas = deltas.duplicate(true)
	if not clock_data.is_empty():
		WorldClock.deserialize(clock_data)
		world_clock_synced.emit(clock_data)
	EventBus.game_started.emit(world_seed, world_name)


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_peer_roster(roster: Dictionary) -> void:
	connected_peers = roster.duplicate(true)
	peer_list_changed.emit(connected_peers)


@rpc("any_peer", "reliable")
func _rpc_submit_chat_message(text: String) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not _check_action_rate_limit(sender_id):
		return
	var clean: String = _sanitize_chat_text(text)
	if clean.is_empty():
		return
	var peer_info: Dictionary = connected_peers.get(sender_id, {})
	var sname: String = String(peer_info.get("name", "Viking_%d" % sender_id))
	_broadcast_chat(sender_id, sname, clean, false)


@rpc("authority", "call_remote", "reliable")
func _rpc_receive_chat_message(entry: Dictionary) -> void:
	_append_chat_entry(entry)


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_chat_history(entries: Array) -> void:
	chat_history.clear()
	for entry_var: Variant in entries:
		if entry_var is Dictionary:
			chat_history.append(entry_var as Dictionary)
	while chat_history.size() > MAX_CHAT_HISTORY:
		chat_history.pop_front()
	chat_history_synced.emit()


func _broadcast_chat(sender_id: int, sender_name: String, text: String, is_system: bool) -> void:
	var entry: Dictionary = {
		"sender_id": sender_id,
		"sender_name": sender_name,
		"text": text,
		"time": _time_str(),
		"is_system": is_system,
	}
	_append_chat_entry(entry)
	if is_multiplayer_active and multiplayer.multiplayer_peer != null and multiplayer.is_server():
		for pid: int in multiplayer.get_peers():
			_rpc_receive_chat_message.rpc_id(pid, entry)


func set_local_sleeping(is_sleeping: bool) -> void:
	if not is_multiplayer_active or connected_peers.size() <= 1:
		sleeping_peers.clear()
		if is_sleeping:
			sleep_transition_started.emit(WorldClock.day_number + 1, 0.22)
		else:
			sleep_votes_updated.emit(0, 1, [])
		return
	if is_world_authority():
		_update_peer_sleep_vote(1, is_sleeping)
	else:
		_rpc_set_sleep_vote.rpc_id(1, is_sleeping)


@rpc("any_peer", "reliable")
func _rpc_set_sleep_vote(is_sleeping: bool) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	_update_peer_sleep_vote(sender_id, is_sleeping)


func _update_peer_sleep_vote(peer_id: int, is_sleeping: bool) -> void:
	if is_sleeping:
		sleeping_peers[peer_id] = true
	else:
		sleeping_peers.erase(peer_id)
	_broadcast_sleep_votes()
	_check_unanimous_sleep()


func _broadcast_sleep_votes() -> void:
	var ids: Array = []
	for pid_var: Variant in sleeping_peers.keys():
		ids.append(int(pid_var))
	var total: int = maxi(1, connected_peers.size())
	sleep_votes_updated.emit(ids.size(), total, ids)
	if is_multiplayer_active and multiplayer.multiplayer_peer != null and multiplayer.is_server():
		for pid: int in multiplayer.get_peers():
			_rpc_sync_sleep_votes.rpc_id(pid, ids.size(), total, ids)


func _check_unanimous_sleep() -> void:
	if not connected_peers.is_empty():
		var stale: Array[int] = []
		for pid_var: Variant in sleeping_peers.keys():
			if not connected_peers.has(int(pid_var)):
				stale.append(int(pid_var))
		for s: int in stale:
			sleeping_peers.erase(s)
	var total: int = maxi(1, connected_peers.size())
	if sleeping_peers.size() >= total and WorldClock.can_sleep_now():
		var next_day: int = WorldClock.day_number + 1
		sleeping_peers.clear()
		_broadcast_sleep_votes()
		if is_multiplayer_active and multiplayer.multiplayer_peer != null and multiplayer.is_server():
			for pid: int in multiplayer.get_peers():
				_rpc_begin_sleep_transition.rpc_id(pid, next_day, 0.22)
		sleep_transition_started.emit(next_day, 0.22)


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_sleep_votes(sleeping_count: int, total_players: int, sleeping_peer_ids: Array) -> void:
	sleep_votes_updated.emit(sleeping_count, total_players, sleeping_peer_ids)


@rpc("authority", "call_remote", "reliable")
func _rpc_begin_sleep_transition(next_day: int, morning_time: float) -> void:
	sleeping_peers.clear()
	sleep_transition_started.emit(next_day, morning_time)


func _append_system_chat(text: String) -> void:
	_append_chat_entry({
		"sender_id": 0,
		"sender_name": "Valheim",
		"text": text,
		"time": _time_str(),
		"is_system": true,
	})


func _append_chat_entry(entry: Dictionary) -> void:
	chat_history.append(entry)
	while chat_history.size() > MAX_CHAT_HISTORY:
		chat_history.pop_front()
	chat_message_received.emit(entry)


func _poll_signaling(delta: float) -> void:
	if _sig_ws == null:
		return
	_sig_ws.poll()
	var state: WebSocketPeer.State = _sig_ws.get_ready_state()
	if state == WebSocketPeer.STATE_CONNECTING:
		_sig_connect_timer += delta
		if _sig_connect_timer >= SIGNALING_CONNECT_TIMEOUT_SEC:
			_sig_ws.close()
			_sig_ws = null
			_sig_was_open = false
			_sig_connect_timer = 0.0
			is_multiplayer_active = false
			var timeout_msg: String = "Signaling timed out after 10s (%s). Check Tunnel URL & server." % signaling_url
			_log_debug("ERROR", timeout_msg)
			connection_status_changed.emit(timeout_msg, false)
			signaling_failed.emit(timeout_msg)
		return
	if state == WebSocketPeer.STATE_OPEN:
		if not _sig_was_open:
			_sig_was_open = true
			_sig_connect_timer = 0.0
			_log_debug("SIGNAL", "WebSocket open — sending '%s' for room '%s'" % [_pending_role, _pending_room])
			_send_signaling({"type": _pending_role, "room": _pending_room, "name": local_player_name})
		while _sig_ws != null and _sig_ws.get_available_packet_count() > 0:
			var pkt: PackedByteArray = _sig_ws.get_packet()
			var parsed: Variant = JSON.parse_string(pkt.get_string_from_utf8())
			if parsed is Dictionary:
				_handle_signaling_message(parsed as Dictionary)
		_sig_keepalive_timer += delta
		if _sig_keepalive_timer >= SIGNALING_KEEPALIVE_SEC:
			_sig_keepalive_timer = 0.0
			_send_signaling({"type": "ping"})
	elif state == WebSocketPeer.STATE_CLOSED:
		var close_code: int = _sig_ws.get_close_code()
		var close_reason: String = _sig_ws.get_close_reason()
		_sig_ws = null
		_sig_was_open = false
		_sig_connect_timer = 0.0
		_log_debug("ERROR", "Signaling WebSocket closed (code=%d reason='%s' url=%s)" % [close_code, close_reason, signaling_url])
		if _rtc_mp == null:
			is_multiplayer_active = false
			var closed_msg: String = "Signaling connection closed (code %d). Verify signaling server & Cloudflare Tunnel." % close_code
			connection_status_changed.emit(closed_msg, false)
			signaling_failed.emit(closed_msg)
			if close_code == 1006 and DisplayServer.get_name() != "headless":
				_run_signaling_health_probe(signaling_url, close_code)


func _tick_ice_flush_timers(delta: float) -> void:
	if _ice_flush_timers.is_empty():
		return
	var ready_ids: Array[int] = []
	for pid_var: Variant in _ice_flush_timers.keys():
		var pid: int = int(pid_var)
		var remaining: float = float(_ice_flush_timers[pid]) - delta
		if remaining <= 0.0:
			ready_ids.append(pid)
		else:
			_ice_flush_timers[pid] = remaining
	for pid: int in ready_ids:
		_ice_flush_timers.erase(pid)
		_flush_pending_ice(pid)


func _flush_pending_ice(peer_id: int) -> void:
	if not _rtc_peers.has(peer_id) or not _pending_ice.has(peer_id):
		return
	var conn: WebRTCPeerConnection = _rtc_peers[peer_id] as WebRTCPeerConnection
	if conn == null:
		return
	var queued: Array = _pending_ice[peer_id]
	for cand: Variant in queued:
		if cand is Dictionary:
			var cd: Dictionary = cand as Dictionary
			conn.add_ice_candidate(String(cd["media"]), int(cd["index"]), String(cd["name"]))
	_pending_ice.erase(peer_id)


func _send_signaling(msg: Dictionary) -> void:
	if _sig_ws == null or _sig_ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	_sig_ws.send_text(JSON.stringify(msg))


func _handle_signaling_message(msg: Dictionary) -> void:
	var msg_type: String = String(msg.get("type", ""))
	match msg_type:
		"hosted":
			room_code = String(msg.get("room", _pending_room))
			room_id = String(msg.get("roomId", ""))
			var ice_val: Variant = msg.get("iceServers", null)
			if ice_val is Array:
				_ice_servers = ice_val as Array
			if _pending_role == "join_or_host" and SaveManager.active_world_seed == 0:
				SaveManager.start_new_world("Midgard", room_code)
			_rtc_mp = WebRTCMultiplayerPeer.new()
			var host_err: Error = _rtc_mp.create_server()
			if host_err != OK:
				_log_debug("ERROR", "WebRTC host init failed (err %d)" % host_err)
				connection_status_changed.emit("WebRTC host init failed (err %d)" % host_err, false)
				return
			multiplayer.multiplayer_peer = _rtc_mp
			local_peer_id = 1
			connected_peers = {1: _make_peer_entry(1, local_player_name, _local_zone, false)}
			peer_list_changed.emit(connected_peers)
			room_hosted.emit(room_code, signaling_url)
			_log_debug("ROOM OPENED", "roomId=%s roomCode=%s (Host Peer #1)" % [room_id, room_code])
			connection_status_changed.emit("Hosting P2P Room '%s' (%s)" % [room_code, room_id], true)
			_append_system_chat("Room '%s' opened (ID: %s). Share invite via [O]!" % [room_code, room_id])
			signaling_room_ready.emit(true, room_code, room_id)

		"joined":
			room_code = String(msg.get("room", _pending_room))
			room_id = String(msg.get("roomId", ""))
			var my_id: int = int(msg.get("id", 2))
			var ice_join: Variant = msg.get("iceServers", null)
			if ice_join is Array:
				_ice_servers = ice_join as Array
			_rtc_mp = WebRTCMultiplayerPeer.new()
			var client_err: Error = _rtc_mp.create_client(my_id)
			if client_err != OK:
				_log_debug("ERROR", "WebRTC client init failed (err %d)" % client_err)
				connection_status_changed.emit("WebRTC client init failed (err %d)" % client_err, false)
				signaling_failed.emit("WebRTC client init failed (err %d)" % client_err)
				return
			multiplayer.multiplayer_peer = _rtc_mp
			local_peer_id = my_id
			connected_peers = {my_id: _make_peer_entry(my_id, local_player_name, _local_zone, false)}
			_create_rtc_peer(1, false)
			peer_list_changed.emit(connected_peers)
			_log_debug("PLAYER JOINING", "Joined signaling roomId=%s roomCode=%s as Peer #%d — awaiting WebRTC offer" % [room_id, room_code, my_id])
			connection_status_changed.emit("Joining P2P Room '%s' (Peer #%d)..." % [room_code, my_id], false)
			_append_system_chat("Joining room '%s' (ID: %s) as Peer #%d..." % [room_code, room_id, my_id])
			signaling_room_ready.emit(false, room_code, room_id)

		"peer_joined":
			var peer_id: int = int(msg.get("id", 0))
			var peer_name: String = String(msg.get("name", "Viking_%d" % peer_id))
			if peer_id > 1 and _rtc_mp != null:
				_log_debug("PLAYER JOINING", "Peer #%d (%s) joining room '%s' — creating WebRTC offer" % [peer_id, peer_name, room_code])
				_append_system_chat("%s (Peer #%d) is joining..." % [peer_name, peer_id])
				_create_rtc_peer(peer_id, true)

		"offer", "answer":
			var from_id: int = int(msg.get("from", 1))
			var sdp: String = String(msg.get("sdp", ""))
			_log_debug("SIGNAL", "Received %s from Peer #%d" % [msg_type.to_upper(), from_id])
			if not _rtc_peers.has(from_id):
				_create_rtc_peer(from_id, false)
			var conn: WebRTCPeerConnection = _rtc_peers.get(from_id, null)
			if conn != null:
				conn.set_remote_description(msg_type, sdp)
				_remote_desc_set[from_id] = true
				# Delay ICE flush slightly so browser async setRemoteDescription() Promise resolves first.
				_ice_flush_timers[from_id] = 0.15

		"candidate":
			var from_id: int = int(msg.get("from", 1))
			var media: String = String(msg.get("media", ""))
			var idx: int = int(msg.get("index", 0))
			var cname: String = String(msg.get("name", ""))
			if _rtc_peers.has(from_id) and bool(_remote_desc_set.get(from_id, false)):
				var conn: WebRTCPeerConnection = _rtc_peers[from_id] as WebRTCPeerConnection
				conn.add_ice_candidate(media, idx, cname)
			else:
				if not _pending_ice.has(from_id):
					_pending_ice[from_id] = []
				var arr: Array = _pending_ice[from_id]
				arr.append({"media": media, "index": idx, "name": cname})

		"peer_left":
			var left_id: int = int(msg.get("id", 0))
			_cleanup_rtc_peer(left_id)
			if connected_peers.has(left_id):
				_on_peer_disconnected(left_id)

		"host_disconnected":
			_append_system_chat("Host disconnected from room '%s'." % room_code)
			_on_server_disconnected()

		"error":
			var emsg: String = String(msg.get("message", "Signaling error"))
			_log_debug("ERROR", emsg)
			connection_status_changed.emit("Error: %s" % emsg, false)
			EventBus.notification_posted.emit("Multiplayer: %s" % emsg, Color(0.95, 0.40, 0.30))
			if _rtc_mp == null:
				if _sig_ws != null:
					_sig_ws.close()
					_sig_ws = null
				_sig_was_open = false
				is_multiplayer_active = false
				signaling_failed.emit(emsg)


func _create_rtc_peer(peer_id: int, send_offer: bool) -> void:
	_cleanup_rtc_peer(peer_id)
	var conn: WebRTCPeerConnection = WebRTCPeerConnection.new()
	var err: Error = conn.initialize({"iceServers": _ice_servers})
	if err != OK:
		var hint: String = "WebRTC unavailable on Desktop without webrtc-native GDExtension (works natively in Web browser!)."
		connection_status_changed.emit(hint, false)
		EventBus.notification_posted.emit(hint, Color(0.95, 0.55, 0.25))
		return

	_rtc_peers[peer_id] = conn
	_remote_desc_set[peer_id] = false
	conn.session_description_created.connect(_on_rtc_sdp_created.bind(peer_id))
	conn.ice_candidate_created.connect(_on_rtc_ice_created.bind(peer_id))

	# CRITICAL: add_peer() MUST run before create_offer() so Godot attaches negotiated DataChannels before SDP generation.
	var add_err: Error = _rtc_mp.add_peer(conn, peer_id)
	if add_err != OK:
		_cleanup_rtc_peer(peer_id)
		connection_status_changed.emit("WebRTC add_peer failed (err %d)" % add_err, false)
		return

	if send_offer:
		conn.create_offer()


func _cleanup_rtc_peer(peer_id: int) -> void:
	if _rtc_peers.has(peer_id):
		var conn: WebRTCPeerConnection = _rtc_peers[peer_id] as WebRTCPeerConnection
		if conn != null:
			conn.close()
		_rtc_peers.erase(peer_id)
	_remote_desc_set.erase(peer_id)
	_pending_ice.erase(peer_id)
	_ice_flush_timers.erase(peer_id)


func _on_rtc_sdp_created(sdp_type: String, sdp: String, peer_id: int) -> void:
	var conn: WebRTCPeerConnection = _rtc_peers.get(peer_id, null)
	if conn == null:
		return
	conn.set_local_description(sdp_type, sdp)
	_send_signaling({"type": sdp_type, "to": peer_id, "sdp": sdp})
	if sdp_type == "answer":
		_flush_pending_ice(peer_id)


func _on_rtc_ice_created(media: String, index: int, cname: String, peer_id: int) -> void:
	_send_signaling({"type": "candidate", "to": peer_id, "media": media, "index": index, "name": cname})


func _make_peer_entry(peer_id: int, p_name: String, zone: Vector2i, pvp: bool) -> Dictionary:
	return {
		"id": peer_id,
		"name": p_name,
		"zone": zone,
		"pvp": pvp,
		"is_host": peer_id == 1,
	}


func _sanitize_chat_text(raw_text: String) -> String:
	return raw_text.replace("\n", " ").replace("\r", " ").strip_edges().left(MAX_CHAT_LEN)


func _log_debug(tag: String, msg: String) -> void:
	var line: String = "[%s] [%s] %s" % [_time_str(), tag, msg]
	print("[NET] " + line)
	debug_logs.append(line)
	while debug_logs.size() > MAX_DEBUG_LOGS:
		debug_logs.remove_at(0)
	debug_log_added.emit(line)


func _time_str() -> String:
	var t: Dictionary = Time.get_time_dict_from_system()
	return "%02d:%02d" % [int(t.get("hour", 0)), int(t.get("minute", 0))]


func _check_state_rate_limit(peer_id: int) -> bool:
	var count: int = int(_state_rate_counts.get(peer_id, 0)) + 1
	_state_rate_counts[peer_id] = count
	return count <= MAX_STATE_RPC_PER_SECOND


func _check_action_rate_limit(peer_id: int) -> bool:
	var count: int = int(_action_rate_counts.get(peer_id, 0)) + 1
	_action_rate_counts[peer_id] = count
	return count <= MAX_ACTION_RPC_PER_SECOND


func _on_peer_connected(peer_id: int) -> void:
	if multiplayer.multiplayer_peer != null and multiplayer.is_server():
		if connected_peers.size() >= MAX_PLAYERS:
			multiplayer.multiplayer_peer.disconnect_peer(peer_id)
			return
		connected_peers[peer_id] = _make_peer_entry(peer_id, "Viking_%d" % peer_id, Vector2i.ZERO, false)
		_log_debug("P2P JOINED", "Peer #%d DataChannel connected to room '%s' (roomId=%s)" % [peer_id, room_code, room_id])
		if _sig_ws != null:
			_send_signaling({"type": "p2p_connected", "remotePeerId": peer_id})
		peer_list_changed.emit(connected_peers)


func _on_peer_disconnected(peer_id: int) -> void:
	var left_name: String = String(connected_peers.get(peer_id, {}).get("name", "Viking_%d" % peer_id))
	connected_peers.erase(peer_id)
	sleeping_peers.erase(peer_id)
	_last_peer_states.erase(peer_id)
	_cleanup_rtc_peer(peer_id)
	_log_debug("PLAYER LEFT", "Peer #%d (%s) left room '%s'" % [peer_id, left_name, room_code])
	peer_list_changed.emit(connected_peers)
	if is_world_authority() and is_multiplayer_active:
		_broadcast_sleep_votes()
		_check_unanimous_sleep()
		if multiplayer.multiplayer_peer != null and multiplayer.is_server():
			_rpc_sync_peer_roster.rpc(connected_peers)
			_broadcast_chat(0, "Valheim", "%s departed." % left_name, true)


func _on_connected_to_server() -> void:
	local_peer_id = multiplayer.get_unique_id()
	_force_immediate_sync = true
	_log_debug("P2P JOINED", "Connected to Host Peer #1 in room '%s' (roomId=%s)" % [room_code, room_id])
	if _sig_ws != null:
		_send_signaling({"type": "p2p_connected", "remotePeerId": 1})
	connection_status_changed.emit("Connected to Room '%s'" % room_code, true)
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
