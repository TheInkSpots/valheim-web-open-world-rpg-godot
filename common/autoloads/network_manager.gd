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
const INTEREST_RADIUS_ZONES: int = 2 # 5x5 chunks = 320m, matching WorldStreamer.view_radius_chunks
const BOT_NEAR_DISTANCE: float = 25.0
const CHEST_INTERACT_MAX_DIST: float = 8.5
const LOOT_CLAIM_MAX_DIST: float = 8.5
const BUILD_INTERACT_MAX_DIST: float = 16.0
const MAX_COMPRESSED_UNPACK_BYTES: int = 2097152
const SYNC_INTERVAL: float = 0.05 # 20 Hz
const ROSTER_SYNC_INTERVAL: float = 2.0
const CLOCK_SYNC_INTERVAL: float = 5.0
const SIGNALING_KEEPALIVE_SEC: float = 25.0
const SIGNALING_CONNECT_TIMEOUT_SEC: float = 10.0
const P2P_JOIN_TIMEOUT_SEC: float = 15.0
const WEBRTC_DISCONNECT_GRACE_SEC: float = 4.0
const MAX_STATE_RPC_PER_SECOND: int = 35
const MAX_ACTION_RPC_PER_SECOND: int = 45
const MAX_CHAT_HISTORY: int = 100
const MAX_CHAT_LEN: int = 180
const MAX_DEBUG_LOGS: int = 40
const DEFAULT_ROOM_CODE: String = "MIDGARD"
const DEFAULT_SIGNALING_URL: String = "wss://valheim.298787.xyz"
const DEFAULT_ICE_SERVERS: Array = [
	{"urls": ["stun:stun.l.google.com:19302", "stun:stun1.l.google.com:19302", "stun:stun.cloudflare.com:3478"]},
]

enum PlayerStateFlag {
	NONE = 0,
	CROUCHING = 1 << 0,
	BLOCKING = 1 << 1,
	SWIMMING = 1 << 2,
	BOW_DRAWN = 1 << 3,
	MOUNTED = 1 << 4,
	SLEEPING = 1 << 5,
	DEAD = 1 << 6,
	GROUNDED = 1 << 7,
	SPRINTING = 1 << 8,
	ON_SHIP = 1 << 9,
}

const PERSISTENT_POSTURE_MASK: int = (
	PlayerStateFlag.CROUCHING
	| PlayerStateFlag.BLOCKING
	| PlayerStateFlag.SWIMMING
	| PlayerStateFlag.BOW_DRAWN
	| PlayerStateFlag.MOUNTED
	| PlayerStateFlag.SLEEPING
	| PlayerStateFlag.DEAD
	| PlayerStateFlag.ON_SHIP
)

enum PlayerActionId {
	ATTACK_1 = 1,
	ATTACK_2 = 2,
	ATTACK_3 = 3,
	ATTACK_HEAVY = 4,
	BOW_SHOOT = 5,
	CAST_MAGIC = 6,
	DODGE_ROLL = 7,
	PARRY_SUCCESS = 8,
	HIT_FRONT = 9,
	HIT_BACK = 10,
	HIT_STAGGER = 11,
	XP_GAIN = 12,
	LEVEL_UP = 13,
}

enum VisualBuffFlag {
	NONE = 0,
	BURNING = 1 << 0,
	POISONED = 1 << 1,
	FROSTED = 1 << 2,
	BUBBLE_SHIELD = 1 << 3,
	FORSAKEN_ACTIVE = 1 << 4,
}

const _ALLOWED_CLIENT_DELTAS: Array[StringName] = [
	&"place_building",
	&"remove_building",
	&"toggle_door",
	&"set_fire_lit",
	&"rename_campfire",
	&"update_processor",
	&"update_beehive",
	&"upgrade_station",
	&"update_cooking_station",
	&"remove_harvestable",
	&"damage_harvestable",
	&"spawn_loot",
	&"spawn_ship",
	&"discover_altar",
	&"hang_trophy",
	&"forsaken_power_cast",
]

signal peer_list_changed(peers: Dictionary)
signal connection_status_changed(status_text: String, is_connected: bool)
signal remote_player_state_received(peer_id: int, state: Dictionary)
signal remote_player_action_received(peer_id: int, action_id: int)
signal remote_player_public_status_received(peer_id: int, status: Dictionary)
signal remote_projectile_spawned(proj_id: int, shooter_peer_id: int, origin: Vector3, velocity: Vector3, gravity_scale: float, color: Color, aoe_radius: float)
signal remote_projectile_hit(proj_id: int, hit_pos: Vector3)
signal remote_world_delta_received(delta_type: StringName, payload: Dictionary)
signal zone_delta_bundle_received(bundle: Dictionary)
signal chest_open_requested(sender_id: int, chest_uid: String)
signal chest_close_requested(sender_id: int, chest_uid: String)
signal chest_transfer_requested(sender_id: int, chest_uid: String, expected_rev: int, action: String, payload: Dictionary)
signal chest_snapshot_received(chest_uid: String, revision: int, items: Array, ok: bool, message: String, ack_action: String, ack_payload: Dictionary)
signal chat_message_received(entry: Dictionary)
signal chat_history_synced()
signal sleep_votes_updated(sleeping_count: int, total_players: int, sleeping_peer_ids: Array)
signal sleep_transition_started(next_day: int, morning_time: float)
signal room_hosted(room_code: String, signaling_url: String)
signal debug_log_added(line: String)
signal signaling_room_ready(is_host: bool, room_code: String, room_id: String)
signal signaling_failed(reason: String)
signal world_meta_synced()
signal join_failed(reason: String)
signal host_connection_lost(reason: String)
signal tunnel_test_completed(ok: bool, message: String)
signal enemy_snapshot_received(enemies: Array, is_full_sync: bool)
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
var local_char_id: String = ""
var connected_peers: Dictionary = {} # peer_id (int) -> {"id": int, "name": String, "zone": Vector2i, "pvp": bool, "is_host": bool}
var chat_history: Array[Dictionary] = []
var sleeping_peers: Dictionary = {} # peer_id (int) -> bool
var debug_logs: PackedStringArray = PackedStringArray()
var pending_menu_notice: String = ""

var _state_rate_counts: Dictionary = {} # peer_id -> int
var _action_rate_counts: Dictionary = {} # peer_id -> int
var _rate_limit_timer: float = 0.0
var _sync_accumulator: float = 0.0
var _roster_sync_timer: float = 0.0
var _clock_sync_timer: float = 0.0
var _force_immediate_sync: bool = false
var _local_zone: Vector2i = Vector2i.ZERO
var _last_peer_states: Dictionary = {} # peer_id (int) -> Dictionary
var _peer_public_status: Dictionary = {} # peer_id (int) -> Dictionary
var _hydrated_peers: Dictionary = {} # peer_id (int) -> bool
var _hydration_wait_timers: Dictionary = {} # peer_id (int) -> float
var _zone_revisions: Dictionary = {} # "cx,cz" -> int
var _peer_zone_revisions: Dictionary = {} # peer_id (int) -> Dictionary["cx,cz" -> int]
var _peer_visible_peers: Dictionary = {} # peer_id (int) -> Dictionary[other_peer_id -> true]
var _chest_watchers: Dictionary = {} # chest_uid (String) -> Dictionary[peer_id -> true]
var _last_sent_public_status: Dictionary = {}
var _last_sent_state_flags: int = -1
var _pending_terrain_ready: bool = false
var _local_proj_seq: int = 0
var _joining_host: bool = false
var _join_elapsed: float = 0.0
var _world_meta_synced: bool = false
var _host_disconnected_timer: float = 0.0
var _pending_join_fail_reason: String = ""

# WebRTC P2P signaling state
var _sig_ws: WebSocketPeer = null
var _sig_was_open: bool = false
var _sig_keepalive_timer: float = 0.0
var _sig_connect_timer: float = 0.0
var _rtc_mp: WebRTCMultiplayerPeer = null
var _rtc_peers: Dictionary = {} # peer_id (int) -> WebRTCPeerConnection
var _rtc_last_states: Dictionary = {} # peer_id (int) -> int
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
	_tick_join_handshake(delta)

	if is_multiplayer_active and multiplayer.multiplayer_peer != null and multiplayer.is_server():
		if not _hydration_wait_timers.is_empty():
			var due_peers: Array[int] = []
			for pid_var: Variant in _hydration_wait_timers.keys():
				var pid: int = int(pid_var)
				var rem: float = float(_hydration_wait_timers[pid]) - delta
				if rem <= 0.0:
					due_peers.append(pid)
				else:
					_hydration_wait_timers[pid] = rem
			for pid: int in due_peers:
				_hydration_wait_timers.erase(pid)
				if connected_peers.has(pid) and not is_peer_hydrated(pid):
					_complete_peer_hydration(pid, get_peer_zone(pid))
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
	if not is_multiplayer_active:
		return true
	if _joining_host:
		return false
	if local_peer_id > 1:
		return false
	if multiplayer.multiplayer_peer == null:
		return true
	return multiplayer.is_server()


func _is_peer_connected() -> bool:
	return (
		is_multiplayer_active
		and multiplayer.multiplayer_peer != null
		and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED
	)


func is_joining_host() -> bool:
	return _joining_host


func is_p2p_peer_connected() -> bool:
	return _is_peer_connected()


func is_world_meta_synced() -> bool:
	return _world_meta_synced


func get_join_timeout_ratio() -> float:
	if P2P_JOIN_TIMEOUT_SEC <= 0.0:
		return 1.0
	return clampf(_join_elapsed / P2P_JOIN_TIMEOUT_SEC, 0.0, 1.0)


func get_join_time_remaining() -> float:
	return maxf(0.0, P2P_JOIN_TIMEOUT_SEC - _join_elapsed)


func consume_pending_menu_notice() -> String:
	var msg: String = pending_menu_notice
	pending_menu_notice = ""
	return msg


func _tr_net(key: String, fallback: String) -> String:
	return LocaleManager.tr_key_or(key, fallback)


func _tick_join_handshake(delta: float) -> void:
	if not _joining_host:
		return
	if not _pending_join_fail_reason.is_empty():
		var pending_reason: String = _pending_join_fail_reason
		_pending_join_fail_reason = ""
		_fail_join(pending_reason)
		return
	_join_elapsed += delta
	if _join_elapsed >= P2P_JOIN_TIMEOUT_SEC:
		if not _is_peer_connected():
			if transport_mode == TransportMode.WEBRTC_P2P:
				_fail_join(_tr_net("NET_ERR_P2P_TIMEOUT", "P2P connection timed out (NAT/firewall blocked direct connection to Host). Try having the other player host."))
			else:
				_fail_join(_tr_net("NET_ERR_WS_TIMEOUT", "Connection to server timed out. Returning to main menu."))
		else:
			_fail_join(_tr_net("NET_ERR_WORLD_SYNC_TIMEOUT", "Connected to Host, but world data sync timed out. Returning to main menu."))


func _fail_join(reason: String) -> void:
	if not _joining_host and not is_multiplayer_active:
		return
	_log_debug("ERROR", "Join failed: %s" % reason)
	disconnect_session()
	pending_menu_notice = reason
	connection_status_changed.emit(reason, false)
	join_failed.emit(reason)


func _handle_host_lost(reason: String) -> void:
	if not is_multiplayer_active or is_world_authority():
		return
	_log_debug("ERROR", "Host connection lost: %s" % reason)
	disconnect_session()
	pending_menu_notice = reason
	connection_status_changed.emit(reason, false)
	host_connection_lost.emit(reason)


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
	pending_menu_notice = ""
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
	pending_menu_notice = ""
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
	pending_menu_notice = ""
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
	pending_menu_notice = ""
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
	local_peer_id = 0
	_joining_host = true
	_join_elapsed = 0.0
	_world_meta_synced = false
	_host_disconnected_timer = 0.0
	_pending_join_fail_reason = ""
	connection_status_changed.emit("Connecting to %s..." % target_url, false)
	return OK


func disconnect_session() -> void:
	_joining_host = false
	_join_elapsed = 0.0
	_world_meta_synced = false
	_host_disconnected_timer = 0.0
	_pending_join_fail_reason = ""
	is_multiplayer_active = false
	transport_mode = TransportMode.SINGLE_PLAYER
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
	_rtc_last_states.clear()
	_remote_desc_set.clear()
	_pending_ice.clear()
	_ice_flush_timers.clear()
	_rtc_mp = null

	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null

	room_id = ""
	local_peer_id = 1
	_force_immediate_sync = false
	_roster_sync_timer = 0.0
	_last_peer_states.clear()
	_peer_public_status.clear()
	_hydrated_peers.clear()
	_hydration_wait_timers.clear()
	_zone_revisions.clear()
	_peer_zone_revisions.clear()
	_peer_visible_peers.clear()
	_chest_watchers.clear()
	_last_sent_public_status.clear()
	_last_sent_state_flags = -1
	_pending_terrain_ready = false
	_local_proj_seq = 0
	connected_peers.clear()
	chat_history.clear()
	sleeping_peers.clear()


static func pack_compressed_payload(data: Variant) -> PackedByteArray:
	var raw: PackedByteArray = var_to_bytes(data)
	var compressed: PackedByteArray = raw.compress(FileAccess.COMPRESSION_DEFLATE)
	var spb: StreamPeerBuffer = StreamPeerBuffer.new()
	spb.put_u32(raw.size())
	var out: PackedByteArray = spb.data_array
	out.append_array(compressed)
	return out


static func unpack_compressed_payload(blob: PackedByteArray) -> Variant:
	if blob.size() < 4:
		return null
	var spb: StreamPeerBuffer = StreamPeerBuffer.new()
	spb.data_array = blob.slice(0, 4)
	var raw_size: int = spb.get_u32()
	if raw_size <= 0 or raw_size > MAX_COMPRESSED_UNPACK_BYTES:
		return null
	var raw: PackedByteArray = blob.slice(4).decompress(raw_size, FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != raw_size:
		return null
	return bytes_to_var(raw)


static func pack_chest_items_bytes(items: Array) -> PackedByteArray:
	var spb: StreamPeerBuffer = StreamPeerBuffer.new()
	var valid_entries: Array[Dictionary] = []
	for entry_var: Variant in items:
		if entry_var is Dictionary and valid_entries.size() < 255:
			valid_entries.append(entry_var as Dictionary)
	spb.put_u8(valid_entries.size())
	for d: Dictionary in valid_entries:
		var id_bytes: PackedByteArray = String(d.get("id", "")).to_utf8_buffer()
		spb.put_u16(id_bytes.size())
		if not id_bytes.is_empty():
			spb.put_data(id_bytes)
		spb.put_u16(clampi(int(d.get("amount", 1)), 0, 65535))
	return spb.data_array


static func unpack_chest_items_bytes(blob: PackedByteArray) -> Array:
	var out: Array = []
	if blob.is_empty():
		return out
	var spb: StreamPeerBuffer = StreamPeerBuffer.new()
	spb.data_array = blob
	var count: int = spb.get_u8()
	for _i: int in range(count):
		if spb.get_available_bytes() < 4:
			break
		var id_len: int = spb.get_u16()
		if spb.get_available_bytes() < id_len + 2:
			break
		var id_str: String = ""
		if id_len > 0:
			var res: Array = spb.get_data(id_len)
			if int(res[0]) != OK:
				break
			id_str = (res[1] as PackedByteArray).get_string_from_utf8()
		var amt: int = spb.get_u16()
		if not id_str.is_empty() and amt > 0:
			out.append({"id": id_str, "amount": amt})
	return out


func get_peer_zone(peer_id: int) -> Vector2i:
	var info: Variant = connected_peers.get(peer_id, null)
	if info is Dictionary:
		var z: Variant = (info as Dictionary).get("zone", Vector2i.ZERO)
		if z is Vector2i:
			return z as Vector2i
	return Vector2i.ZERO


func get_peer_last_position(peer_id: int) -> Variant:
	var st: Variant = _last_peer_states.get(peer_id, null)
	if st is Dictionary:
		var sd: Dictionary = st as Dictionary
		return Vector3(float(sd.get("x", 0.0)), float(sd.get("y", 0.0)), float(sd.get("z", 0.0)))
	return null


func is_peer_hydrated(peer_id: int) -> bool:
	return peer_id == 1 or bool(_hydrated_peers.get(peer_id, false))


func has_pending_terrain_ready() -> bool:
	return _pending_terrain_ready


func mark_zone_dirty(zone: Vector2i) -> int:
	var key: String = "%d,%d" % [zone.x, zone.y]
	var rev: int = int(_zone_revisions.get(key, 0)) + 1
	_zone_revisions[key] = rev
	return rev


func _zones_in_interest_grid(center: Vector2i) -> Array[Vector2i]:
	var zones: Array[Vector2i] = []
	for dz: int in range(-INTEREST_RADIUS_ZONES, INTEREST_RADIUS_ZONES + 1):
		for dx: int in range(-INTEREST_RADIUS_ZONES, INTEREST_RADIUS_ZONES + 1):
			zones.append(Vector2i(center.x + dx, center.y + dz))
	return zones


static func build_zone_delta_bundle(zones: Array[Vector2i]) -> Dictionary:
	var zone_set: Dictionary = {}
	for z: Vector2i in zones:
		zone_set["%d,%d" % [z.x, z.y]] = true
	var buildings: Array = []
	var saved_buildings: Array = SaveManager.world_deltas.get("placed_buildings", [])
	for b_var: Variant in saved_buildings:
		if not (b_var is Dictionary):
			continue
		var bd: Dictionary = b_var as Dictionary
		var p: Variant = bd.get("pos", null)
		if p is Array and (p as Array).size() == 3:
			var pa: Array = p as Array
			var bz: String = "%d,%d" % [floori(float(pa[0]) / ZONE_SIZE), floori(float(pa[2]) / ZONE_SIZE)]
			if zone_set.has(bz):
				var clean_b: Dictionary = bd.duplicate(true)
				# Chests hydrate strictly on open via revision-locked RPCs, never inside zone bundles.
				clean_b.erase("chest_items")
				buildings.append(clean_b)
	var removed: Dictionary = {}
	var all_removed: Dictionary = SaveManager.world_deltas.get("removed_harvestables", {})
	for ckey_var: Variant in all_removed.keys():
		var ckey: String = String(ckey_var)
		if zone_set.has(ckey):
			removed[ckey] = (all_removed[ckey] as Array).duplicate()
	var regrow_out: Dictionary = {}
	var now_s: float = WorldClock.get_total_world_seconds()
	var all_regrow: Dictionary = SaveManager.world_deltas.get("harvestable_regrow_at", {}) as Dictionary
	for ckey_var: Variant in all_regrow.keys():
		var ckey: String = String(ckey_var)
		if not zone_set.has(ckey):
			continue
		var cmap: Variant = all_regrow[ckey_var]
		if cmap is Dictionary:
			var kept: Dictionary = {}
			for uid_var: Variant in (cmap as Dictionary).keys():
				var regrow_at: float = float((cmap as Dictionary)[uid_var])
				if regrow_at > now_s:
					kept[String(uid_var)] = regrow_at
			if not kept.is_empty():
				regrow_out[ckey] = kept
	return {"buildings": buildings, "removed_harvestables": removed, "harvestable_regrow_at": regrow_out}


func world_pos_to_zone(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / ZONE_SIZE), floori(pos.z / ZONE_SIZE))


func is_in_interest_grid(zone_a: Vector2i, zone_b: Vector2i) -> bool:
	return absi(zone_a.x - zone_b.x) <= INTEREST_RADIUS_ZONES and absi(zone_a.y - zone_b.y) <= INTEREST_RADIUS_ZONES


func broadcast_local_player_state(
	delta: float,
	pos: Vector3,
	yaw: float,
	vel: Vector3,
	state_flags: int,
	ship_uid: String = "",
	local_pos: Vector3 = Vector3.ZERO,
	local_yaw: float = 0.0
) -> void:
	if not is_multiplayer_active or multiplayer.multiplayer_peer == null:
		return
	if not multiplayer.is_server() and not _is_peer_connected():
		return
	if state_flags != _last_sent_state_flags:
		_force_immediate_sync = true
		_last_sent_state_flags = state_flags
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
		"vx": snappedf(vel.x, 0.05),
		"vy": snappedf(vel.y, 0.05),
		"vz": snappedf(vel.z, 0.05),
		"yaw": snappedf(yaw, 0.02),
		"fl": state_flags,
		"zx": _local_zone.x,
		"zy": _local_zone.y,
	}
	if (state_flags & PlayerStateFlag.ON_SHIP) != 0 and not ship_uid.is_empty():
		packed_state["ship"] = ship_uid
		packed_state["lx"] = snappedf(local_pos.x, 0.02)
		packed_state["ly"] = snappedf(local_pos.y, 0.02)
		packed_state["lz"] = snappedf(local_pos.z, 0.02)
		packed_state["lyaw"] = snappedf(local_yaw, 0.02)

	if multiplayer.is_server():
		if not connected_peers.has(1):
			connected_peers[1] = _make_peer_entry(1, local_player_name, _local_zone, false)
		else:
			connected_peers[1]["name"] = local_player_name
			connected_peers[1]["zone"] = _local_zone
		_relay_player_state(1, packed_state)
	else:
		_rpc_submit_player_state.rpc_id(1, packed_state)


func broadcast_public_player_status(
	hp: int,
	max_hp: int,
	equip_ids: PackedStringArray,
	weapon_stance: int,
	pvp_enabled: bool,
	visual_buffs: int,
	persistent_flags: int
) -> void:
	if not is_multiplayer_active or multiplayer.multiplayer_peer == null:
		return
	if not multiplayer.is_server() and not _is_peer_connected():
		return
	var eq_arr: Array = [
		equip_ids[0] if equip_ids.size() > 0 else "",
		equip_ids[1] if equip_ids.size() > 1 else "",
		equip_ids[2] if equip_ids.size() > 2 else "",
	]
	var status: Dictionary = {
		"hp": maxi(0, hp),
		"mhp": maxi(1, max_hp),
		"eq": eq_arr,
		"st": weapon_stance,
		"pvp": pvp_enabled,
		"bf": visual_buffs,
		"pfl": persistent_flags & PERSISTENT_POSTURE_MASK,
	}
	if status == _last_sent_public_status:
		return
	_last_sent_public_status = status.duplicate(true)
	if multiplayer.is_server():
		_apply_and_relay_public_status(1, status)
	else:
		_rpc_submit_public_status.rpc_id(1, status)


func broadcast_player_action(action_id: int) -> void:
	if not is_multiplayer_active or multiplayer.multiplayer_peer == null or action_id < 1 or action_id > 32:
		return
	if multiplayer.is_server():
		_relay_player_action(1, action_id)
	elif _is_peer_connected():
		_rpc_submit_player_action.rpc_id(1, action_id)


func allocate_local_projectile_id() -> int:
	_local_proj_seq = (_local_proj_seq + 1) & 0xFFFFF
	return (maxi(1, local_peer_id) << 20) | _local_proj_seq


func broadcast_projectile_spawn(proj_id: int, origin: Vector3, vel: Vector3, gravity_scale: float, col: Color, aoe_radius: float) -> void:
	if not is_multiplayer_active or multiplayer.multiplayer_peer == null:
		return
	if not multiplayer.is_server() and not _is_peer_connected():
		return
	var payload: Dictionary = {
		"id": proj_id,
		"o": [snappedf(origin.x, 0.02), snappedf(origin.y, 0.02), snappedf(origin.z, 0.02)],
		"v": [snappedf(vel.x, 0.05), snappedf(vel.y, 0.05), snappedf(vel.z, 0.05)],
		"g": snappedf(gravity_scale, 0.01),
		"c": [snappedf(col.r, 0.02), snappedf(col.g, 0.02), snappedf(col.b, 0.02)],
		"aoe": snappedf(aoe_radius, 0.05),
	}
	if multiplayer.is_server():
		_relay_projectile_spawn(1, payload)
	else:
		_rpc_submit_projectile_spawn.rpc_id(1, payload)


func broadcast_projectile_hit(proj_id: int, hit_pos: Vector3) -> void:
	if not is_multiplayer_active or multiplayer.multiplayer_peer == null:
		return
	if not multiplayer.is_server() and not _is_peer_connected():
		return
	var pos_arr: Array = [snappedf(hit_pos.x, 0.05), snappedf(hit_pos.y, 0.05), snappedf(hit_pos.z, 0.05)]
	if multiplayer.is_server():
		_relay_projectile_hit(1, proj_id, pos_arr)
	else:
		_rpc_submit_projectile_hit.rpc_id(1, proj_id, pos_arr)


func request_open_chest(chest_uid: String) -> void:
	if _is_peer_connected() and not multiplayer.is_server() and not chest_uid.is_empty():
		_rpc_request_open_chest.rpc_id(1, chest_uid)


func request_close_chest(chest_uid: String) -> void:
	if _is_peer_connected() and not multiplayer.is_server() and not chest_uid.is_empty():
		_rpc_request_close_chest.rpc_id(1, chest_uid)


func request_chest_transfer(chest_uid: String, expected_rev: int, action: String, payload: Dictionary) -> void:
	if _is_peer_connected() and not multiplayer.is_server() and not chest_uid.is_empty():
		_rpc_request_chest_transfer.rpc_id(1, chest_uid, expected_rev, action, payload)


func send_chest_snapshot_to_peer(
	peer_id: int,
	chest_uid: String,
	revision: int,
	items: Array,
	ok: bool,
	message: String,
	ack_action: String = "",
	ack_payload: Dictionary = {}
) -> void:
	if peer_id == 1:
		chest_snapshot_received.emit(chest_uid, revision, items, ok, message, ack_action, ack_payload)
		return
	if is_multiplayer_active and multiplayer.multiplayer_peer != null and multiplayer.is_server() and peer_id > 1:
		_rpc_chest_snapshot.rpc_id(peer_id, chest_uid, revision, pack_chest_items_bytes(items), ok, message, ack_action, ack_payload)


func notify_chest_watchers(chest_uid: String, revision: int, items: Array, exclude_peer_id: int = 0) -> void:
	if not is_multiplayer_active or multiplayer.multiplayer_peer == null or not multiplayer.is_server():
		return
	var watchers: Variant = _chest_watchers.get(chest_uid, null)
	if not (watchers is Dictionary):
		return
	for pid_var: Variant in (watchers as Dictionary).keys():
		var pid: int = int(pid_var)
		if pid > 1 and pid != exclude_peer_id and is_peer_hydrated(pid):
			send_chest_snapshot_to_peer(pid, chest_uid, revision, items, true, "", "", {})


func notify_terrain_ready(player_pos: Vector3) -> void:
	if not _pending_terrain_ready:
		return
	if multiplayer.is_server() or not _is_peer_connected():
		return
	_pending_terrain_ready = false
	var z: Vector2i = world_pos_to_zone(player_pos)
	_rpc_client_terrain_ready.rpc_id(1, z.x, z.y)


func broadcast_world_delta(delta_type: StringName, payload: Dictionary) -> void:
	if not is_multiplayer_active or multiplayer.multiplayer_peer == null:
		return
	if multiplayer.is_server():
		_relay_world_delta(1, delta_type, payload)
	elif _is_peer_connected():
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
		"rng": d.is_ranged,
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
	d.is_ranged = bool(dict.get("rng", false))
	d.is_chop = bool(dict.get("chop", false))
	d.is_pickaxe = bool(dict.get("pick", false))
	d.tool_tier = int(dict.get("tier", 0))
	d.is_crit = bool(dict.get("crit", false))
	d.source_name = StringName(String(dict.get("src", "")))
	return d


func broadcast_enemy_snapshot(enemies: Array) -> void:
	if is_multiplayer_active and multiplayer.multiplayer_peer != null and multiplayer.is_server() and connected_peers.size() > 1:
		for pid_var: Variant in connected_peers.keys():
			var pid: int = int(pid_var)
			if pid > 1 and is_peer_hydrated(pid):
				_rpc_sync_enemies.rpc_id(pid, enemies, true)


func send_enemy_snapshot_to_peer_unreliable(peer_id: int, enemies: Array, is_full_sync: bool) -> void:
	if is_multiplayer_active and multiplayer.multiplayer_peer != null and multiplayer.is_server() and peer_id > 1 and is_peer_hydrated(peer_id):
		_rpc_sync_enemies.rpc_id(peer_id, enemies, is_full_sync)


func send_enemy_snapshot_to_peer(peer_id: int, enemies: Array) -> void:
	if is_multiplayer_active and multiplayer.multiplayer_peer != null and multiplayer.is_server() and peer_id > 1:
		_rpc_sync_enemies_reliable.rpc_id(peer_id, enemies)


func broadcast_enemy_event(event_type: StringName, payload: Dictionary, world_pos: Vector3 = Vector3.INF) -> void:
	if not is_multiplayer_active or multiplayer.multiplayer_peer == null or not multiplayer.is_server() or connected_peers.size() <= 1:
		return
	var filter_zone: bool = world_pos.is_finite()
	var ev_zone: Vector2i = world_pos_to_zone(world_pos) if filter_zone else Vector2i.ZERO
	var ev_str: String = String(event_type)
	for pid_var: Variant in connected_peers.keys():
		var pid: int = int(pid_var)
		if pid <= 1 or not is_peer_hydrated(pid):
			continue
		if not filter_zone or is_in_interest_grid(ev_zone, get_peer_zone(pid)):
			_rpc_enemy_event.rpc_id(pid, ev_str, payload)


func request_enemy_damage(net_id: int, dmg: DamageData) -> void:
	if _is_peer_connected() and not multiplayer.is_server():
		_rpc_request_enemy_damage.rpc_id(1, net_id, pack_damage_data(dmg))


func request_enemy_parry(net_id: int, stagger_duration: float) -> void:
	if _is_peer_connected() and not multiplayer.is_server():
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
	elif _is_peer_connected():
		_rpc_request_pvp_damage.rpc_id(1, target_peer_id, packed)


func request_summon_boss(boss_id: StringName, spawn_pos: Vector3) -> void:
	if _is_peer_connected() and not multiplayer.is_server():
		_rpc_request_summon_boss.rpc_id(1, String(boss_id), [spawn_pos.x, spawn_pos.y, spawn_pos.z])


func request_pickup_loot(loot_uid: String) -> void:
	if _is_peer_connected() and not multiplayer.is_server():
		_rpc_request_pickup_loot.rpc_id(1, loot_uid)


func grant_loot_to_peer(peer_id: int, item_id: StringName, amount: int) -> void:
	if not is_multiplayer_active or multiplayer.multiplayer_peer == null or not multiplayer.is_server():
		return
	if peer_id == 1:
		loot_grant_received.emit(item_id, amount)
	elif peer_id > 1:
		_rpc_grant_loot.rpc_id(peer_id, String(item_id), amount)


func grant_xp_to_peer(peer_id: int, amount: int, reason: String = "") -> void:
	if amount <= 0:
		return
	if not is_multiplayer_active or multiplayer.multiplayer_peer == null:
		if peer_id <= 1:
			EventBus.player_xp_earned.emit(amount, reason)
		return
	if not multiplayer.is_server():
		return
	if peer_id == 1:
		EventBus.player_xp_earned.emit(amount, reason)
	elif peer_id > 1:
		_rpc_grant_xp.rpc_id(peer_id, amount, reason)


func broadcast_ship_snapshot(ships: Array) -> void:
	if is_multiplayer_active and multiplayer.multiplayer_peer != null and multiplayer.is_server() and connected_peers.size() > 1:
		_rpc_sync_ships.rpc(ships)


func send_ship_snapshot_to_peer(peer_id: int, ships: Array) -> void:
	if is_multiplayer_active and multiplayer.multiplayer_peer != null and multiplayer.is_server() and peer_id > 1:
		_rpc_sync_ships_reliable.rpc_id(peer_id, ships)


func request_ship_control(ship_uid: String, control: Dictionary, reliable: bool = false) -> void:
	if _is_peer_connected() and not multiplayer.is_server():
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
	elif _is_peer_connected():
		_rpc_submit_chat_message.rpc_id(1, clean)
	else:
		_append_system_chat("Still connecting to Host P2P — message not sent yet.")


@rpc("any_peer", "unreliable_ordered")
func _rpc_submit_player_state(state: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not _check_state_rate_limit(sender_id):
		return
	if sender_id > 1 and not is_peer_hydrated(sender_id) and connected_peers.has(sender_id) and _hydration_wait_timers.has(sender_id) and float(_hydration_wait_timers[sender_id]) <= 2.5:
		_complete_peer_hydration(sender_id, Vector2i(int(state.get("zx", 0)), int(state.get("zy", 0))))
	_relay_player_state(sender_id, state)


func _relay_player_state(sender_id: int, state: Dictionary) -> void:
	var sender_zone: Vector2i = Vector2i(int(state.get("zx", 0)), int(state.get("zy", 0)))
	var prev_zone: Vector2i = get_peer_zone(sender_id)
	var zone_changed: bool = prev_zone != sender_zone
	_last_peer_states[sender_id] = state
	if connected_peers.has(sender_id):
		connected_peers[sender_id]["zone"] = sender_zone
		if state.has("pvp"):
			connected_peers[sender_id]["pvp"] = bool(state.get("pvp", false))

	if sender_id > 1 and is_peer_hydrated(sender_id) and zone_changed:
		_stream_missing_zone_deltas_to_peer(sender_id, sender_zone)

	if not _peer_visible_peers.has(sender_id):
		_peer_visible_peers[sender_id] = {}
	var sender_vis: Dictionary = _peer_visible_peers[sender_id] as Dictionary

	for peer_id_var: Variant in connected_peers.keys():
		var peer_id: int = int(peer_id_var)
		if peer_id == sender_id:
			continue
		if peer_id > 1 and not is_peer_hydrated(peer_id):
			continue
		if not _peer_visible_peers.has(peer_id):
			_peer_visible_peers[peer_id] = {}
		var target_vis: Dictionary = _peer_visible_peers[peer_id] as Dictionary
		var target_zone: Vector2i = get_peer_zone(peer_id)
		if is_in_interest_grid(sender_zone, target_zone):
			var newly_visible_to_target: bool = not target_vis.has(sender_id)
			var newly_visible_to_sender: bool = not sender_vis.has(peer_id)
			target_vis[sender_id] = true
			if peer_id == 1:
				remote_player_state_received.emit(sender_id, state)
				if newly_visible_to_target and _peer_public_status.has(sender_id):
					remote_player_public_status_received.emit(sender_id, _peer_public_status[sender_id] as Dictionary)
			else:
				_rpc_receive_player_state.rpc_id(peer_id, sender_id, state)
				if newly_visible_to_target and _peer_public_status.has(sender_id):
					_rpc_receive_public_status.rpc_id(peer_id, sender_id, _peer_public_status[sender_id] as Dictionary)
			if sender_id == 1:
				sender_vis[peer_id] = true
			elif is_peer_hydrated(sender_id) and newly_visible_to_sender:
				sender_vis[peer_id] = true
				if _last_peer_states.has(peer_id):
					_rpc_receive_player_state.rpc_id(sender_id, peer_id, _last_peer_states[peer_id] as Dictionary)
				if _peer_public_status.has(peer_id):
					_rpc_receive_public_status.rpc_id(sender_id, peer_id, _peer_public_status[peer_id] as Dictionary)
		else:
			target_vis.erase(sender_id)
			sender_vis.erase(peer_id)


@rpc("authority", "unreliable_ordered")
func _rpc_receive_player_state(peer_id: int, state: Dictionary) -> void:
	_last_peer_states[peer_id] = state
	remote_player_state_received.emit(peer_id, state)


@rpc("any_peer", "reliable")
func _rpc_submit_public_status(status: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not _check_action_rate_limit(sender_id):
		return
	_apply_and_relay_public_status(sender_id, status)


func _apply_and_relay_public_status(sender_id: int, status: Dictionary) -> void:
	var eq_raw: Variant = status.get("eq", [])
	var eq_clean: Array = ["", "", ""]
	if eq_raw is Array:
		var ea: Array = eq_raw as Array
		for i: int in range(mini(3, ea.size())):
			eq_clean[i] = String(ea[i]).left(40)
	var clean: Dictionary = {
		"hp": clampi(int(status.get("hp", 0)), 0, 10000),
		"mhp": clampi(int(status.get("mhp", 1)), 1, 10000),
		"eq": eq_clean,
		"st": clampi(int(status.get("st", 0)), 0, 16),
		"pvp": bool(status.get("pvp", false)),
		"bf": int(status.get("bf", 0)) & 0x3F,
		"pfl": int(status.get("pfl", 0)) & PERSISTENT_POSTURE_MASK,
	}
	_peer_public_status[sender_id] = clean
	if connected_peers.has(sender_id):
		connected_peers[sender_id]["pvp"] = bool(clean["pvp"])
	var sender_zone: Vector2i = get_peer_zone(sender_id)
	for pid_var: Variant in connected_peers.keys():
		var pid: int = int(pid_var)
		if pid == sender_id or (pid > 1 and not is_peer_hydrated(pid)):
			continue
		if is_in_interest_grid(sender_zone, get_peer_zone(pid)):
			if pid == 1:
				remote_player_public_status_received.emit(sender_id, clean)
			else:
				_rpc_receive_public_status.rpc_id(pid, sender_id, clean)


@rpc("authority", "call_remote", "reliable")
func _rpc_receive_public_status(peer_id: int, status: Dictionary) -> void:
	_peer_public_status[peer_id] = status
	remote_player_public_status_received.emit(peer_id, status)


@rpc("any_peer", "unreliable")
func _rpc_submit_player_action(action_id: int) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not _check_action_rate_limit(sender_id) or action_id < 1 or action_id > 32:
		return
	_relay_player_action(sender_id, action_id)


func _relay_player_action(sender_id: int, action_id: int) -> void:
	var sender_zone: Vector2i = get_peer_zone(sender_id)
	for pid_var: Variant in connected_peers.keys():
		var pid: int = int(pid_var)
		if pid == sender_id or (pid > 1 and not is_peer_hydrated(pid)):
			continue
		if is_in_interest_grid(sender_zone, get_peer_zone(pid)):
			if pid == 1:
				remote_player_action_received.emit(sender_id, action_id)
			else:
				_rpc_play_player_action.rpc_id(pid, sender_id, action_id)


@rpc("authority", "call_remote", "unreliable")
func _rpc_play_player_action(peer_id: int, action_id: int) -> void:
	remote_player_action_received.emit(peer_id, action_id)


@rpc("any_peer", "reliable")
func _rpc_submit_projectile_spawn(payload: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not _check_action_rate_limit(sender_id):
		return
	_relay_projectile_spawn(sender_id, payload)


func _relay_projectile_spawn(sender_id: int, payload: Dictionary) -> void:
	var o_raw: Variant = payload.get("o", [])
	var v_raw: Variant = payload.get("v", [])
	var c_raw: Variant = payload.get("c", [1.0, 0.8, 0.4])
	if not (o_raw is Array) or (o_raw as Array).size() != 3 or not (v_raw is Array) or (v_raw as Array).size() != 3:
		return
	var oa: Array = o_raw as Array
	var va: Array = v_raw as Array
	var origin: Vector3 = Vector3(float(oa[0]), float(oa[1]), float(oa[2]))
	var vel: Vector3 = Vector3(float(va[0]), float(va[1]), float(va[2]))
	if vel.length() > 130.0:
		return
	var sender_pos: Variant = get_peer_last_position(sender_id)
	if sender_id > 1 and sender_pos is Vector3 and origin.distance_to(sender_pos as Vector3) > 12.0:
		return
	var proj_id: int = int(payload.get("id", 0))
	var grav: float = clampf(float(payload.get("g", 0.35)), 0.0, 3.0)
	var aoe: float = clampf(float(payload.get("aoe", 0.0)), 0.0, 8.0)
	var ca: Array = c_raw as Array if (c_raw is Array and (c_raw as Array).size() == 3) else [1.0, 0.8, 0.4]
	var col: Color = Color(float(ca[0]), float(ca[1]), float(ca[2]))
	var pzone: Vector2i = world_pos_to_zone(origin)
	var clean: Dictionary = {
		"id": proj_id,
		"o": [origin.x, origin.y, origin.z],
		"v": [vel.x, vel.y, vel.z],
		"g": grav,
		"c": [col.r, col.g, col.b],
		"aoe": aoe,
	}
	for pid_var: Variant in connected_peers.keys():
		var pid: int = int(pid_var)
		if pid == sender_id or (pid > 1 and not is_peer_hydrated(pid)):
			continue
		if is_in_interest_grid(pzone, get_peer_zone(pid)):
			if pid == 1:
				remote_projectile_spawned.emit(proj_id, sender_id, origin, vel, grav, col, aoe)
			else:
				_rpc_spawn_remote_projectile.rpc_id(pid, sender_id, clean)


@rpc("authority", "call_remote", "reliable")
func _rpc_spawn_remote_projectile(shooter_peer_id: int, payload: Dictionary) -> void:
	var oa: Array = payload.get("o", []) as Array
	var va: Array = payload.get("v", []) as Array
	var ca: Array = payload.get("c", [1.0, 0.8, 0.4]) as Array
	if oa.size() != 3 or va.size() != 3:
		return
	var col: Color = Color(float(ca[0]), float(ca[1]), float(ca[2])) if ca.size() == 3 else Color(1.0, 0.8, 0.4)
	remote_projectile_spawned.emit(
		int(payload.get("id", 0)),
		shooter_peer_id,
		Vector3(float(oa[0]), float(oa[1]), float(oa[2])),
		Vector3(float(va[0]), float(va[1]), float(va[2])),
		float(payload.get("g", 0.35)),
		col,
		float(payload.get("aoe", 0.0))
	)


@rpc("any_peer", "unreliable")
func _rpc_submit_projectile_hit(proj_id: int, pos_arr: Array) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not _check_action_rate_limit(sender_id) or pos_arr.size() != 3:
		return
	_relay_projectile_hit(sender_id, proj_id, pos_arr)


func _relay_projectile_hit(sender_id: int, proj_id: int, pos_arr: Array) -> void:
	var hit_pos: Vector3 = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
	var hzone: Vector2i = world_pos_to_zone(hit_pos)
	for pid_var: Variant in connected_peers.keys():
		var pid: int = int(pid_var)
		if pid == sender_id or (pid > 1 and not is_peer_hydrated(pid)):
			continue
		if is_in_interest_grid(hzone, get_peer_zone(pid)):
			if pid == 1:
				remote_projectile_hit.emit(proj_id, hit_pos)
			else:
				_rpc_remote_projectile_hit.rpc_id(pid, proj_id, pos_arr)


@rpc("authority", "call_remote", "unreliable")
func _rpc_remote_projectile_hit(proj_id: int, pos_arr: Array) -> void:
	if pos_arr.size() == 3:
		remote_projectile_hit.emit(proj_id, Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2])))


@rpc("any_peer", "reliable")
func _rpc_request_open_chest(chest_uid: String) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not _check_action_rate_limit(sender_id) or chest_uid.is_empty() or chest_uid.length() > 96:
		return
	if not _chest_watchers.has(chest_uid):
		_chest_watchers[chest_uid] = {}
	(_chest_watchers[chest_uid] as Dictionary)[sender_id] = true
	chest_open_requested.emit(sender_id, chest_uid)


@rpc("any_peer", "reliable")
func _rpc_request_close_chest(chest_uid: String) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if _chest_watchers.has(chest_uid):
		(_chest_watchers[chest_uid] as Dictionary).erase(sender_id)
		if (_chest_watchers[chest_uid] as Dictionary).is_empty():
			_chest_watchers.erase(chest_uid)
	chest_close_requested.emit(sender_id, chest_uid)


@rpc("any_peer", "reliable")
func _rpc_request_chest_transfer(chest_uid: String, expected_rev: int, action: String, payload: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not _check_action_rate_limit(sender_id) or chest_uid.is_empty() or payload.size() > 16:
		return
	if action != "deposit" and action != "withdraw":
		return
	chest_transfer_requested.emit(sender_id, chest_uid, expected_rev, action, payload)


@rpc("authority", "call_remote", "reliable")
func _rpc_chest_snapshot(
	chest_uid: String,
	revision: int,
	items_bytes: PackedByteArray,
	ok: bool,
	message: String,
	ack_action: String,
	ack_payload: Dictionary
) -> void:
	var items: Array = unpack_chest_items_bytes(items_bytes)
	chest_snapshot_received.emit(chest_uid, revision, items, ok, message, ack_action, ack_payload)


@rpc("any_peer", "reliable")
func _rpc_request_world_delta(delta_type: String, payload: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not _check_action_rate_limit(sender_id):
		return
	var dt_name: StringName = StringName(delta_type)
	if delta_type.is_empty() or payload.size() > 32 or not _ALLOWED_CLIENT_DELTAS.has(dt_name):
		return
	var clean_payload: Dictionary = payload
	if dt_name == &"place_building":
		var pid_str: String = String(payload.get("piece_id", ""))
		var pos_v: Variant = payload.get("pos", null)
		if ItemDatabase.get_build_piece(StringName(pid_str)) == null or not (pos_v is Array) or (pos_v as Array).size() != 3:
			return
		var pa: Array = pos_v as Array
		var bpos: Vector3 = Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
		var sender_pos: Variant = get_peer_last_position(sender_id)
		if sender_pos is Vector3 and bpos.distance_to(sender_pos as Vector3) > BUILD_INTERACT_MAX_DIST:
			return
		clean_payload = payload.duplicate(true)
		clean_payload.erase("chest_items")
	# Apply locally on Host AND relay to hydrated peers inside the delta's zone (avoiding sender echo).
	remote_world_delta_received.emit(dt_name, clean_payload)
	_relay_world_delta(sender_id, dt_name, clean_payload)


func _zone_for_world_delta(delta_type: StringName, payload: Dictionary) -> Variant:
	if delta_type in [&"discover_altar", &"defeat_boss", &"hang_trophy", &"remove_building", &"toggle_door", &"set_fire_lit", &"update_processor", &"update_beehive", &"remove_loot"]:
		return null
	if delta_type in [&"remove_harvestable", &"damage_harvestable"]:
		var parts: PackedStringArray = String(payload.get("chunk", "")).split(",")
		if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
			return Vector2i(parts[0].to_int(), parts[1].to_int())
		return null
	var p: Variant = payload.get("pos", null)
	if p is Array and (p as Array).size() == 3:
		var pa: Array = p as Array
		return world_pos_to_zone(Vector3(float(pa[0]), float(pa[1]), float(pa[2])))
	return null


func _relay_world_delta(sender_id: int, delta_type: StringName, payload: Dictionary) -> void:
	var zone_v: Variant = _zone_for_world_delta(delta_type, payload)
	var is_zoned: bool = zone_v is Vector2i
	var z: Vector2i = zone_v as Vector2i if is_zoned else Vector2i.ZERO
	var rev: int = 0
	var zkey: String = ""
	if is_zoned and delta_type in [&"place_building", &"remove_harvestable"]:
		rev = mark_zone_dirty(z)
		zkey = "%d,%d" % [z.x, z.y]
	var dt_str: String = String(delta_type)
	for peer_id_var: Variant in connected_peers.keys():
		var pid: int = int(peer_id_var)
		if pid <= 1 or pid == sender_id or not is_peer_hydrated(pid):
			continue
		if not is_zoned or is_in_interest_grid(z, get_peer_zone(pid)):
			_rpc_apply_world_delta.rpc_id(pid, dt_str, payload)
			if not zkey.is_empty():
				if not _peer_zone_revisions.has(pid):
					_peer_zone_revisions[pid] = {}
				(_peer_zone_revisions[pid] as Dictionary)[zkey] = rev


@rpc("authority", "call_remote", "reliable")
func _rpc_apply_world_delta(delta_type: String, payload: Dictionary) -> void:
	remote_world_delta_received.emit(StringName(delta_type), payload)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_sync_world_clock(clock_data: Dictionary) -> void:
	WorldClock.deserialize(clock_data)
	world_clock_synced.emit(clock_data)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_sync_enemies(enemies: Array, is_full_sync: bool = true) -> void:
	enemy_snapshot_received.emit(enemies, is_full_sync)


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_enemies_reliable(enemies: Array) -> void:
	enemy_snapshot_received.emit(enemies, true)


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


@rpc("authority", "call_remote", "reliable")
func _rpc_grant_xp(amount: int, reason: String) -> void:
	if amount > 0:
		EventBus.player_xp_earned.emit(amount, reason.left(64))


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
func _rpc_register_profile(player_name: String, char_id: String = "") -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	var safe_name: String = player_name.strip_edges().left(20)
	if safe_name.is_empty():
		safe_name = "Viking_%d" % sender_id
	var safe_cid: String = char_id.strip_edges().left(48)
	connected_peers[sender_id] = _make_peer_entry(sender_id, safe_name, Vector2i.ZERO, false, safe_cid)
	_hydrated_peers[sender_id] = false
	_hydration_wait_timers[sender_id] = 3.0
	_peer_zone_revisions[sender_id] = {}
	peer_list_changed.emit(connected_peers)

	# Step 1 of 4-step hydration: send lean WorldMeta only (no full buildings/chests, no private Host state).
	if SaveManager.active_world_id.is_empty():
		SaveManager.active_world_id = SaveManager.generate_uuid()
	var world_meta: Dictionary = {
		"world_id": SaveManager.active_world_id,
		"save_epoch": SaveManager.active_save_epoch,
		"defeated_bosses": (SaveManager.world_deltas.get("defeated_bosses", []) as Array).duplicate(),
		"hung_trophies": (SaveManager.world_deltas.get("hung_trophies", []) as Array).duplicate(),
		"discovered_boss_altars": (SaveManager.world_deltas.get("discovered_boss_altars", {}) as Dictionary).duplicate(true),
	}
	_rpc_sync_world_meta.rpc_id(sender_id, SaveManager.active_world_seed, SaveManager.active_world_name, world_meta, WorldClock.serialize())


@rpc("authority", "reliable")
func _rpc_sync_world_meta(world_seed: int, world_name: String, world_meta: Dictionary, clock_data: Dictionary) -> void:
	SaveManager.active_world_seed = world_seed
	SaveManager.active_world_name = world_name
	var wid: String = String(world_meta.get("world_id", "")).strip_edges()
	if wid.is_empty():
		wid = "legacy_%s_%d" % [world_name.to_lower(), world_seed]
	SaveManager.active_world_id = wid
	SaveManager.active_save_epoch = maxi(0, int(world_meta.get("save_epoch", 0)))
	var bm: Dictionary = ProfileStore.get_world_bookmark(ProfileStore.active_character_id, wid)
	var restored_zones: Dictionary = (bm.get("discovered_zones", {}) as Dictionary).duplicate(true) if bm.get("discovered_zones", null) is Dictionary else {}
	var restored_death: Array = (bm.get("last_death_pos", []) as Array).duplicate() if bm.get("last_death_pos", null) is Array else []
	SaveManager.world_deltas = {
		"removed_harvestables": {},
		"harvestable_regrow_at": {},
		"placed_buildings": [],
		"hung_trophies": (world_meta.get("hung_trophies", []) as Array).duplicate(),
		"defeated_bosses": (world_meta.get("defeated_bosses", []) as Array).duplicate(),
		"discovered_zones": restored_zones,
		"discovered_boss_altars": (world_meta.get("discovered_boss_altars", {}) as Dictionary).duplicate(true),
		"gravestones": [],
		"ships": [],
		"dungeons": {},
		"poi_chests": {},
		"last_death_pos": restored_death,
	}
	# Drop stale solo-world coordinates so joining clients spawn near the Host's Sacrificial Stones
	# unless their portable character has a matching bookmark for this `world_id`.
	if bm.is_empty():
		SaveManager.player_state.erase("pos")
		SaveManager.player_state.erase("active_dungeon")
	if not clock_data.is_empty():
		WorldClock.deserialize(clock_data)
		world_clock_synced.emit(clock_data)
	_world_meta_synced = true
	_joining_host = false
	_join_elapsed = 0.0
	_host_disconnected_timer = 0.0
	_pending_terrain_ready = true
	world_meta_synced.emit()
	EventBus.game_started.emit(world_seed, world_name)


@rpc("any_peer", "reliable")
func _rpc_client_terrain_ready(zx: int, zy: int) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	_complete_peer_hydration(sender_id, Vector2i(zx, zy))


func _complete_peer_hydration(peer_id: int, spawn_zone: Vector2i) -> void:
	if not multiplayer.is_server() or peer_id <= 1 or is_peer_hydrated(peer_id):
		return
	if not connected_peers.has(peer_id):
		connected_peers[peer_id] = _make_peer_entry(peer_id, "Viking_%d" % peer_id, spawn_zone, false)
	connected_peers[peer_id]["zone"] = spawn_zone
	_hydration_wait_timers.erase(peer_id)
	var can_send_to_peer: bool = multiplayer.multiplayer_peer != null and multiplayer.get_peers().has(peer_id)
	# Step 3: stream compressed ZoneDelta bundle for spawn interest grid.
	if can_send_to_peer:
		_stream_missing_zone_deltas_to_peer(peer_id, spawn_zone)
	# Step 4: mark hydrated, sync roster, replay visible peers/status, entities, and chat history.
	_hydrated_peers[peer_id] = true
	if multiplayer.multiplayer_peer != null and not multiplayer.get_peers().is_empty():
		_rpc_sync_peer_roster.rpc(connected_peers)

	if not _peer_visible_peers.has(peer_id):
		_peer_visible_peers[peer_id] = {}
	var sender_vis: Dictionary = _peer_visible_peers[peer_id] as Dictionary
	if can_send_to_peer:
		for pid_var: Variant in _last_peer_states.keys():
			var pid: int = int(pid_var)
			if pid != peer_id and is_in_interest_grid(spawn_zone, get_peer_zone(pid)):
				sender_vis[pid] = true
				_rpc_receive_player_state.rpc_id(peer_id, pid, _last_peer_states[pid] as Dictionary)
				if _peer_public_status.has(pid):
					_rpc_receive_public_status.rpc_id(peer_id, pid, _peer_public_status[pid] as Dictionary)
	_force_immediate_sync = true

	if can_send_to_peer:
		full_world_state_requested.emit(peer_id)
		if not chat_history.is_empty():
			var start_idx: int = maxi(0, chat_history.size() - 30)
			var recent: Array = []
			for ci: int in range(start_idx, chat_history.size()):
				recent.append(chat_history[ci])
			_rpc_sync_chat_history.rpc_id(peer_id, recent)
	var safe_name: String = String(connected_peers[peer_id].get("name", "Viking_%d" % peer_id))
	_broadcast_chat(0, "Valheim", "%s arrived in Midgard!" % safe_name, true)


func replay_cached_remote_peers() -> void:
	var local_id: int = local_peer_id
	if is_multiplayer_active and multiplayer.multiplayer_peer != null:
		local_id = multiplayer.get_unique_id()
	for pid_var: Variant in connected_peers.keys():
		var pid: int = int(pid_var)
		if pid == local_id:
			continue
		if _last_peer_states.has(pid):
			remote_player_state_received.emit(pid, _last_peer_states[pid] as Dictionary)
		if _peer_public_status.has(pid):
			remote_player_public_status_received.emit(pid, _peer_public_status[pid] as Dictionary)


func _stream_missing_zone_deltas_to_peer(peer_id: int, center_zone: Vector2i) -> void:
	if not _peer_zone_revisions.has(peer_id):
		_peer_zone_revisions[peer_id] = {}
	var sent_map: Dictionary = _peer_zone_revisions[peer_id] as Dictionary
	var missing: Array[Vector2i] = []
	for z: Vector2i in _zones_in_interest_grid(center_zone):
		var zkey: String = "%d,%d" % [z.x, z.y]
		var cur_rev: int = int(_zone_revisions.get(zkey, 0))
		if not sent_map.has(zkey) or int(sent_map[zkey]) < cur_rev:
			missing.append(z)
			sent_map[zkey] = cur_rev
	if missing.is_empty():
		return
	var bundle: Dictionary = build_zone_delta_bundle(missing)
	if (bundle["buildings"] as Array).is_empty() and (bundle["removed_harvestables"] as Dictionary).is_empty():
		return
	_rpc_apply_zone_delta_bundle.rpc_id(peer_id, pack_compressed_payload(bundle))


@rpc("authority", "call_remote", "reliable")
func _rpc_apply_zone_delta_bundle(compressed: PackedByteArray) -> void:
	var decoded: Variant = unpack_compressed_payload(compressed)
	if decoded is Dictionary:
		zone_delta_bundle_received.emit(decoded as Dictionary)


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
	elif _is_peer_connected():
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
	if transport_mode == TransportMode.WEBRTC_P2P and not _rtc_peers.is_empty():
		var is_guest: bool = not is_world_authority()
		for pid_var: Variant in _rtc_peers.keys():
			var pid: int = int(pid_var)
			var conn: WebRTCPeerConnection = _rtc_peers.get(pid, null) as WebRTCPeerConnection
			if conn == null:
				continue
			var st: int = int(conn.get_connection_state())
			if st != int(_rtc_last_states.get(pid, -1)):
				_rtc_last_states[pid] = st
				if st == WebRTCPeerConnection.STATE_FAILED or st == WebRTCPeerConnection.STATE_DISCONNECTED or st == WebRTCPeerConnection.STATE_CLOSED:
					_log_debug("ERROR", "WebRTC P2P Peer #%d state=%d (NAT/firewall may require TURN)" % [pid, st])
					if st == WebRTCPeerConnection.STATE_FAILED:
						_append_system_chat("WebRTC P2P connection to Peer #%d failed (NAT/firewall blocked direct UDP)." % pid)
			if is_guest and pid == 1:
				if st == WebRTCPeerConnection.STATE_FAILED or st == WebRTCPeerConnection.STATE_CLOSED:
					if _joining_host:
						_fail_join(_tr_net("NET_ERR_NAT_BLOCKED", "Could not join Host (NAT/firewall blocked WebRTC P2P). Try having the other player host."))
					else:
						_handle_host_lost(_tr_net("NET_ERR_HOST_LOST_NAT", "Lost P2P connection to Host (network/NAT error). Returned to main menu."))
					return
				elif st == WebRTCPeerConnection.STATE_DISCONNECTED:
					_host_disconnected_timer += delta
					if _host_disconnected_timer >= WEBRTC_DISCONNECT_GRACE_SEC:
						if _joining_host:
							_fail_join(_tr_net("NET_ERR_NAT_BLOCKED", "Could not join Host (NAT/firewall blocked WebRTC P2P). Try having the other player host."))
						else:
							_handle_host_lost(_tr_net("NET_ERR_HOST_DISCONNECTED", "Disconnected from Host. Returned to main menu."))
						return
				else:
					_host_disconnected_timer = 0.0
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
		elif _joining_host and not _is_peer_connected():
			_fail_join(_tr_net("NET_ERR_SIGNALING_LOST", "Signaling connection lost before P2P handshake completed."))


func _tick_ice_flush_timers(delta: float) -> void:
	if _ice_flush_timers.is_empty():
		return
	var ready_ids: Array[int] = []
	for pid_var: Variant in _ice_flush_timers.keys():
		var pid: int = int(pid_var)
		var conn: WebRTCPeerConnection = _rtc_peers.get(pid, null) as WebRTCPeerConnection
		if conn == null:
			ready_ids.append(pid)
			continue
		var remaining: float = float(_ice_flush_timers[pid]) - delta
		if remaining <= 0.0 or (remaining <= 0.05 and conn.get_signaling_state() == WebRTCPeerConnection.SIGNALING_STATE_STABLE):
			ready_ids.append(pid)
		else:
			_ice_flush_timers[pid] = remaining
	for pid: int in ready_ids:
		_ice_flush_timers.erase(pid)
		if _rtc_peers.has(pid):
			_remote_desc_set[pid] = true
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
			transport_mode = TransportMode.WEBRTC_P2P
			is_multiplayer_active = true
			local_peer_id = my_id
			_joining_host = true
			_join_elapsed = 0.0
			_world_meta_synced = false
			_host_disconnected_timer = 0.0
			_pending_join_fail_reason = ""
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
				# Keep _remote_desc_set false until async browser setRemoteDescription() resolves.
				_remote_desc_set[from_id] = false
				conn.set_remote_description(msg_type, sdp)
				_ice_flush_timers[from_id] = 0.25 if msg_type == "offer" else 0.08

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
			var dc_msg: String = _tr_net("NET_ERR_HOST_DISCONNECTED", "Disconnected from Host. Returned to main menu.")
			if _joining_host:
				_fail_join(dc_msg)
			elif is_multiplayer_active and not is_world_authority():
				_handle_host_lost(dc_msg)
			else:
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
		if peer_id == 1 and _joining_host:
			_pending_join_fail_reason = hint
		return

	_rtc_peers[peer_id] = conn
	_remote_desc_set[peer_id] = false
	conn.session_description_created.connect(_on_rtc_sdp_created.bind(peer_id))
	conn.ice_candidate_created.connect(_on_rtc_ice_created.bind(peer_id))

	# CRITICAL: add_peer() MUST run before create_offer() so Godot attaches negotiated DataChannels before SDP generation.
	var add_err: Error = _rtc_mp.add_peer(conn, peer_id)
	if add_err != OK:
		_cleanup_rtc_peer(peer_id)
		var add_msg: String = "WebRTC add_peer failed (err %d)" % add_err
		connection_status_changed.emit(add_msg, false)
		if peer_id == 1 and _joining_host:
			_pending_join_fail_reason = add_msg
		return

	if send_offer:
		conn.create_offer()


func _cleanup_rtc_peer(peer_id: int) -> void:
	if _rtc_peers.has(peer_id):
		var conn: WebRTCPeerConnection = _rtc_peers[peer_id] as WebRTCPeerConnection
		if conn != null:
			conn.close()
		_rtc_peers.erase(peer_id)
	_rtc_last_states.erase(peer_id)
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
		_remote_desc_set[peer_id] = true
		_ice_flush_timers.erase(peer_id)
		_flush_pending_ice(peer_id)


func _on_rtc_ice_created(media: String, index: int, cname: String, peer_id: int) -> void:
	_send_signaling({"type": "candidate", "to": peer_id, "media": media, "index": index, "name": cname})


func _make_peer_entry(peer_id: int, p_name: String, zone: Vector2i, pvp: bool, char_id: String = "") -> Dictionary:
	var resolved_cid: String = char_id
	if resolved_cid.is_empty() and peer_id == local_peer_id:
		resolved_cid = _resolve_local_char_id()
	return {
		"id": peer_id,
		"name": p_name,
		"char_id": resolved_cid,
		"zone": zone,
		"pvp": pvp,
		"is_host": peer_id == 1,
	}


func _resolve_local_char_id() -> String:
	if not local_char_id.is_empty():
		return local_char_id
	return ProfileStore.active_character_id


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
		if not is_peer_hydrated(peer_id):
			_hydration_wait_timers[peer_id] = 5.0
		_log_debug("P2P JOINED", "Peer #%d DataChannel connected to room '%s' (roomId=%s)" % [peer_id, room_code, room_id])
		if _sig_ws != null:
			_send_signaling({"type": "p2p_connected", "remotePeerId": peer_id})
		peer_list_changed.emit(connected_peers)


func _on_peer_disconnected(peer_id: int) -> void:
	var left_name: String = String(connected_peers.get(peer_id, {}).get("name", "Viking_%d" % peer_id))
	connected_peers.erase(peer_id)
	sleeping_peers.erase(peer_id)
	_last_peer_states.erase(peer_id)
	_peer_public_status.erase(peer_id)
	_hydrated_peers.erase(peer_id)
	_hydration_wait_timers.erase(peer_id)
	_peer_zone_revisions.erase(peer_id)
	_peer_visible_peers.erase(peer_id)
	for other_var: Variant in _peer_visible_peers.keys():
		(_peer_visible_peers[other_var] as Dictionary).erase(peer_id)
	var empty_chests: Array[String] = []
	for cuid_var: Variant in _chest_watchers.keys():
		var cuid: String = String(cuid_var)
		var wmap: Dictionary = _chest_watchers[cuid] as Dictionary
		wmap.erase(peer_id)
		if wmap.is_empty():
			empty_chests.append(cuid)
	for cuid: String in empty_chests:
		_chest_watchers.erase(cuid)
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
	_last_sent_public_status.clear()
	_last_sent_state_flags = -1
	_force_immediate_sync = true
	_log_debug("P2P JOINED", "Connected to Host Peer #1 in room '%s' (roomId=%s)" % [room_code, room_id])
	if _sig_ws != null:
		_send_signaling({"type": "p2p_connected", "remotePeerId": 1})
	connection_status_changed.emit("Connected to Room '%s'" % room_code, true)
	_rpc_register_profile.rpc_id(1, local_player_name, _resolve_local_char_id())


func _on_connection_failed() -> void:
	if _joining_host:
		_fail_join(_tr_net("NET_ERR_CONNECTION_FAILED", "Connection to Host failed. Returning to main menu."))
		return
	connection_status_changed.emit("Connection Failed", false)
	is_multiplayer_active = false


func _on_server_disconnected() -> void:
	var dc_msg: String = _tr_net("NET_ERR_HOST_DISCONNECTED", "Disconnected from Host. Returned to main menu.")
	if _joining_host:
		_fail_join(dc_msg)
		return
	if is_multiplayer_active and not is_world_authority():
		_handle_host_lost(dc_msg)
		return
	connection_status_changed.emit("Server Disconnected", false)
	is_multiplayer_active = false


func _generate_room_code() -> String:
	var prefixes: PackedStringArray = PackedStringArray(["ODIN", "THOR", "FREYA", "VALK", "LOKI", "TYR"])
	return "%s-%03d" % [prefixes[randi() % prefixes.size()], randi_range(100, 999)]
