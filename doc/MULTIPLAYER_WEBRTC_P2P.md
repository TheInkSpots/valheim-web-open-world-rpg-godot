# Multiplayer Networking: WebRTC P2P (Signaling-Server-Only) Guide

Yes — **Valheim: Web Edition** can use **WebRTC P2P** (`WebRTCMultiplayerPeer`) so that players connect directly to each other browser-to-browser while you **only host a tiny, stateless Signaling Server**.

Because Godot 4's high-level multiplayer API abstracts the transport behind `multiplayer.multiplayer_peer`, switching or adding WebRTC alongside `WebSocketMultiplayerPeer` in [`common/autoloads/network_manager.gd`](../common/autoloads/network_manager.gd) keeps **100% of the existing gameplay sync code intact**:
- `@rpc` methods (`_rpc_submit_player_state`, `_rpc_receive_player_state`, `_rpc_request_world_delta`, `_rpc_apply_world_delta`, `_rpc_register_profile`, `_rpc_sync_world_seed`)
- 64m × 64m ZDO zone interest culling (`is_in_interest_grid`)
- 20 Hz unreliable-ordered position sync (`SYNC_INTERVAL = 0.05`)
- Per-peer RPC rate limiting (`MAX_RPC_PER_SECOND = 25`) and 10-player cap (`MAX_PLAYERS = 10`)

---

## 1. Architecture: Star Topology Over WebRTC (Host-as-Authority)

For a survival game with world state, building deltas, and enemy/zone authority (like `network_manager.gd`), use **WebRTC Client-Server (Star) topology** rather than full mesh:

```mermaid
sequenceDiagram
    participant Host as Host Browser (Peer ID 1)
    participant Sig as Your Signaling Server (WSS)
    participant Client as Joining Browser (Peer ID 2..10)

    Host->>Sig: {"type": "host", "room": "ODIN-742"}
    Client->>Sig: {"type": "join", "room": "ODIN-742"}
    Sig-->>Host: {"type": "peer_joined", "id": 2}
    Sig-->>Client: {"type": "joined", "id": 2, "host_id": 1}

    Host->>Sig: {"type": "offer", "to": 2, "sdp": "..."}
    Sig-->>Client: {"type": "offer", "from": 1, "sdp": "..."}
    Client->>Sig: {"type": "answer", "to": 1, "sdp": "..."}
    Sig-->>Host: {"type": "answer", "from": 2, "sdp": "..."}

    Host<<->>Sig: ICE Candidates
    Client<<->>Sig: ICE Candidates

    Note over Host,Client: Direct WebRTC DataChannel Established (UDP/SCTP)
    Host<<->>Client: Godot RPCs (20Hz movement, world deltas, seed sync)
    Note over Sig: Signaling server is idle — zero gameplay traffic!
```

### Why Star Topology Fits `network_manager.gd`
- **Host browser = Peer ID `1`** (`WebRTCMultiplayerPeer.create_server()`). Every `multiplayer.is_server()` and `rpc_id(1, ...)` check in `network_manager.gd` works with **zero changes**.
- **Joining browsers = Peer IDs `2..N`** (`WebRTCMultiplayerPeer.create_client(my_peer_id)`). Each client only opens **1** WebRTC connection (to the Host), not `N-1` mesh connections.
- **Signaling server cost is near zero:** It only forwards tiny JSON handshake messages (`offer`, `answer`, `candidate`) when a player joins. All 20 Hz movement and world delta packets travel P2P over WebRTC DataChannels (UDP-like `unreliable_ordered` without TCP Head-of-Line blocking).

---

## 2. Signaling Protocol (JSON over `wss://`)

| Direction | Message `type` | Fields | Purpose |
| :--- | :--- | :--- | :--- |
| Host → Server | `host` | `room` (optional) | Creates a room and assigns Host `id = 1`. |
| Server → Host | `hosted` | `room`, `id: 1` | Confirms room code (e.g. `ODIN-742`). |
| Client → Server | `join` | `room` | Requests to join an existing room (max 10 peers). |
| Server → Client | `joined` | `room`, `id` | Assigns unique Peer ID (`2..2147483647`). |
| Server → Host | `peer_joined` | `id` | Notifies Host to create a `WebRTCPeerConnection` and send an SDP `offer`. |
| Peer ↔ Server ↔ Peer | `offer` / `answer` | `to`, `from`, `sdp` | Relays WebRTC session description. |
| Peer ↔ Server ↔ Peer | `candidate` | `to`, `from`, `media`, `index`, `name` | Relays ICE network candidates for NAT punch-through. |

---

## 3. Signaling Server (Node.js + Cloudflare Tunnel)

The ready-to-run signaling server lives in [`server/signaling-server.js`](../server/signaling-server.js) with [`server/package.json`](../server/package.json).

### Run Locally & Expose via Cloudflare Tunnel

```bash
cd server
npm install
npm start
```

In a second terminal, expose port `8080` over HTTPS/WSS using Cloudflare Tunnel:

```bash
cd server
pnpm run tunnel
# equivalent to: cloudflared tunnel --config cloudflared-quick.yml --url http://localhost:8080
```

> **Troubleshooting HTTP 404 / `Signaling connection closed (code 1006)`:**
> If you already have a named-tunnel config at `~/.cloudflared/config.yml` whose `ingress:` block ends in `- service: http_status:404`, running plain `cloudflared tunnel --url http://localhost:8080` still loads that file and returns HTTP 404 for `*.trycloudflare.com` (producing WebSocket `code 1006` with zero requests logged by `signaling-server.js`). Always use `pnpm run tunnel` (which passes `--config server/cloudflared-quick.yml`) or route a dedicated hostname in your named tunnel config.

Cloudflare prints a public URL like `https://kent-she-naturally-cardiac.trycloudflare.com`.
- Opening it in a browser returns `{"status":"ok","service":"valheim-webrtc-signaling","activeRooms":0}`.
- Share the GitHub Pages link with `?ws=` so friends join automatically:
  ```text
  https://theinkspots.github.io/valheim-web-open-world-rpg-godot/?ws=wss://kent-she-naturally-cardiac.trycloudflare.com
  ```
- Optional URL query params: `&room=ODIN-742&name=Freya`.
- You can also paste `https://...trycloudflare.com` or `wss://...trycloudflare.com` directly into the **WebRTC P2P Signaling Tunnel URL** field on the Main Menu (trailing slashes and `https://` -> `wss://` are normalized automatically).

### In-Game Multiplayer Controls
- **3D Remote Vikings:** Joining players spawn in a ring around the Sacrificial Stones with distinct cloak colors, floating nameplates (`[HOST]` / `⚔ PvP`), and walk/arm animations.
- **`[O]`:** Open/close the **Online Vikings Board & Chatroom** (shows live Peer Roster, Zone coordinates, PvP status, and a one-click **Copy Invite Link** button).
- **`[Enter]`:** Jump straight into the **Chatroom** input (bottom-right mini chat feed fades in during gameplay).

### Original Minimal Server Reference

You can host this lightweight server on any free/cheap tier (Fly.io, Render, Railway, Cloudflare Durable Objects, or a $4 VPS behind Caddy/Nginx TLS for `wss://`):

```js
// signaling-server.js (npm install ws)
import { WebSocketServer } from "ws";

const PORT = process.env.PORT || 8080;
const MAX_PLAYERS = 10;
const wss = new WebSocketServer({ port: PORT });

// roomCode -> { nextId: number, peers: Map<number, WebSocket> }
const rooms = new Map();

function send(ws, obj) {
  if (ws && ws.readyState === 1) ws.send(JSON.stringify(obj));
}

wss.on("connection", (ws) => {
  let myRoom = null;
  let myId = null;

  ws.on("message", (raw) => {
    let msg;
    try { msg = JSON.parse(raw.toString()); } catch { return; }

    if (msg.type === "host") {
      const code = (msg.room || `ODIN-${Math.floor(100 + Math.random() * 900)}`).toUpperCase();
      if (rooms.has(code)) return send(ws, { type: "error", message: "Room exists" });
      myRoom = code;
      myId = 1;
      rooms.set(code, { nextId: 2, peers: new Map([[1, ws]]) });
      send(ws, { type: "hosted", room: code, id: 1 });
      return;
    }

    if (msg.type === "join") {
      const code = String(msg.room || "").toUpperCase();
      const room = rooms.get(code);
      if (!room) return send(ws, { type: "error", message: "Room not found" });
      if (room.peers.size >= MAX_PLAYERS) return send(ws, { type: "error", message: "Room full" });
      myRoom = code;
      myId = room.nextId++;
      room.peers.set(myId, ws);
      send(ws, { type: "joined", room: code, id: myId });
      send(room.peers.get(1), { type: "peer_joined", id: myId });
      return;
    }

    // Relay offer / answer / ICE candidate
    if (myRoom && ["offer", "answer", "candidate"].includes(msg.type)) {
      const room = rooms.get(myRoom);
      const target = room?.peers.get(msg.to);
      if (target) send(target, { ...msg, from: myId });
    }
  });

  ws.on("close", () => {
    if (!myRoom || !rooms.has(myRoom)) return;
    const room = rooms.get(myRoom);
    room.peers.delete(myId);
    if (myId === 1 || room.peers.size === 0) {
      for (const peerWs of room.peers.values()) peerWs.close();
      rooms.delete(myRoom);
    }
  });
});

console.log(`Valheim WebRTC Signaling Server listening on :${PORT}`);
```

---

## 4. Integrating WebRTC into `common/autoloads/network_manager.gd`

To add P2P WebRTC alongside the existing WebSocket methods in [`common/autoloads/network_manager.gd`](../common/autoloads/network_manager.gd):

1. **Add signaling state & ICE config:**
   ```gdscript
   const DEFAULT_SIGNALING_URL: String = "wss://signal.yourdomain.com"
   const ICE_SERVERS: Array[Dictionary] = [
   	{"urls": ["stun:stun.l.google.com:19302", "stun:stun1.l.google.com:19302"]},
   	# Optional TURN fallback for strict symmetric NATs:
   	# {"urls": ["turn:turn.yourdomain.com:3478"], "username": "user", "credential": "pass"},
   ]

   var _sig_ws: WebSocketPeer = null
   var _rtc_mp: WebRTCMultiplayerPeer = null
   var _pending_role: String = "" # "host" or "join"
   var _pending_room: String = ""
   ```

2. **Add public entry points:**
   ```gdscript
   func host_webrtc_room(signaling_url: String = DEFAULT_SIGNALING_URL, room_label: String = "") -> Error:
   	disconnect_session()
   	_pending_role = "host"
   	_pending_room = room_label if not room_label.is_empty() else _generate_room_code()
   	return _connect_signaling(signaling_url)

   func join_webrtc_room(room_label: String, signaling_url: String = DEFAULT_SIGNALING_URL) -> Error:
   	disconnect_session()
   	_pending_role = "join"
   	_pending_room = room_label.strip_edges().to_upper()
   	return _connect_signaling(signaling_url)
   ```

3. **Poll `_sig_ws` in `_process(delta)` and wire `WebRTCPeerConnection`:**
   - On `hosted`: call `_rtc_mp = WebRTCMultiplayerPeer.new()`, `_rtc_mp.create_server()`, assign `multiplayer.multiplayer_peer = _rtc_mp`.
   - On `peer_joined` (Host): create `WebRTCPeerConnection`, initialize with `{"iceServers": ICE_SERVERS}`, add it via `_rtc_mp.add_peer(conn, peer_id)`, connect `session_description_created` and `ice_candidate_created` signals to forward JSON over `_sig_ws`, then call `conn.create_offer()`.
   - On `joined` (Client): call `_rtc_mp = WebRTCMultiplayerPeer.new()`, `_rtc_mp.create_client(my_id)`, assign `multiplayer.multiplayer_peer = _rtc_mp`, create `WebRTCPeerConnection` for peer `1`, and wait for Host's `offer`.
   - On `offer` / `answer`: call `conn.set_remote_description(type, sdp)`.
   - On `candidate`: call `conn.add_ice_candidate(media, index, name)`.
   - On `disconnect_session()`: close `_sig_ws` and clear `_rtc_mp` in addition to closing `multiplayer.multiplayer_peer`.

Once the `WebRTCMultiplayerPeer` is assigned to `multiplayer.multiplayer_peer`, Godot automatically triggers the exact same signals already connected in `network_manager.gd`:
- `multiplayer.peer_connected` → `_on_peer_connected`
- `multiplayer.connected_to_server` → `_on_connected_to_server` → `_rpc_register_profile` → `_rpc_sync_world_seed`
- `broadcast_local_player_state` & `broadcast_world_delta` → work identically!

---

## 5. Platform Requirements, NAT & Trade-offs

| Topic | Details |
| :--- | :--- |
| **Web (HTML5 / Browser)** | **Works out of the box.** Godot's Web export uses the browser's built-in WebRTC API—no plugins required. The game page and signaling server **must use HTTPS / `wss://`** in production. |
| **Desktop (macOS / Windows / Linux)** | Godot desktop builds do **not** bundle libdatachannel by default. To allow desktop builds to join WebRTC rooms, install the official [`godotengine/webrtc-native`](https://github.com/godotengine/webrtc-native) GDExtension into `addons/`. |
| **NAT Traversal (STUN vs TURN)** | Public STUN servers succeed for ~80–85% of home networks. Players behind symmetric NATs or strict corporate/mobile firewalls need a **TURN server** (e.g., self-hosted `coturn` or metered Cloudflare Calls TURN) added to `ICE_SERVERS`. |
| **Host Disconnect / Persistence** | In P2P Star topology, the **Host browser owns the world save** (`SaveManager`). If the Host closes their tab, the session ends for all clients (unless you implement host migration or periodically upload `.vweb` saves). |
| **IP Privacy** | Pure P2P WebRTC exposes peers' IP addresses to each other (unless forced through TURN). Fine for co-op with friends via room codes (`ODIN-742`). |
| **Latency & Bandwidth** | WebRTC DataChannels support true **unreliable/unordered** UDP-like delivery, making 20 Hz movement (`@rpc(..., "unreliable_ordered")`) smoother than TCP WebSockets under packet loss. |
