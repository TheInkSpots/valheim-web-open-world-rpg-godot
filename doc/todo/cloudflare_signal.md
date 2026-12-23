Host it on **Cloudflare Workers + SQLite Durable Objects** (free tier — **no Mac, no `node`, no `cloudflared` tunnel needed**, permanent `wss://` URL).

> **Important:** A plain stateless Worker cannot hold WebSocket rooms across peers. You need a **Durable Object** with the **WebSocket Hibernation API** (`this.ctx.acceptWebSocket`) so all players share one room state and idle connections don't burn free-tier compute.

---

### Step 1: Create a tiny Worker folder (e.g. `server-cf/`)

```bash
mkdir server-cf && cd server-cf
pnpm init
pnpm add -D wrangler
npx wrangler login
```

*(Keep `server/signaling-server.js` intact if you still want local dev.)*

---

### Step 2: Add `wrangler.toml`

Use **`new_sqlite_classes`** (required for Durable Objects on the Workers Free plan):

```toml
name = "valheim-signaling"
main = "src/worker.js"
compatibility_date = "2026-01-01"

[durable_objects]
bindings = [
  { name = "SIGNALING", class_name = "SignalingHub" }
]

[[migrations]]
tag = "v1"
new_sqlite_classes = ["SignalingHub"]
```

---

### Step 3: Port `server/signaling-server.js` → `src/worker.js`

The same protocol (`host`, `join`, `join_or_host`, `offer`, `answer`, `candidate`, `p2p_connected`, `ping`/`pong`) and `/health` JSON (`"service": "valheim-webrtc-signaling"` — required by [network_manager.gd](file:///Users/momo1971/valheim-web-open-world-rpg-godot/common/autoloads/network_manager.gd#L310)):

- Replace `node:http` + `ws` with `export default { fetch(req, env) }` forwarding to a single Durable Object: `env.SIGNALING.get(env.SIGNALING.idFromName("global"))`.
- Inside `SignalingHub extends DurableObject`:
  - Upgrade WebSocket with `new WebSocketPair()` + `this.ctx.acceptWebSocket(server)`.
  - Store `{ roomCode, roomId, peerId, name, isHost, createdAt }` on each socket via **`server.serializeAttachment(...)`** (so room state survives hibernation without losing peers!).
  - Rebuild room lookups from `this.ctx.getWebSockets()` + `ws.deserializeAttachment()` inside `webSocketMessage()` / `webSocketClose()` / `fetch("/health")`.
  - Use `crypto.getRandomValues` instead of `node:crypto` for `RM-XXXXXX` IDs.
  - Keep `Access-Control-Allow-Origin: *` on `/health` and `OPTIONS`.
  - Return the same `DEFAULT_ICE_SERVERS` (optionally adding TURN later via Worker secrets `env.TURN_USERNAME` / `env.TURN_CREDENTIAL`).

---

### Step 4: Deploy

```bash
npx wrangler deploy
```

Wrangler prints your permanent URL, e.g.:
```text
https://valheim-signaling.<your-subdomain>.workers.dev
```
ttps://valheim-signaling.andymo00101.workers.dev
Test it:
```bash
curl -i https://valheim-signaling.andymo00101.workers.dev/health

curl -i https://valheim298787.xyz/health
```
Expect `200 OK` with `"service":"valheim-webrtc-signaling"`.

Use this directly in the game:
```text
wss://valheim-signaling.<your-subdomain>.workers.dev
```

---

### Step 5 (Optional): Attach `valheim.298787.xyz` as a Custom Domain

1. In **Cloudflare Dashboard → DNS → `298787.xyz`**, delete the old `valheim` CNAME / tunnel route from `n8n` (so there's no conflict).
2. In **Workers & Pages → `valheim-signaling` → Settings → Domains & Routes → Add → Custom Domain**, enter `valheim.298787.xyz`.
3. Use **`wss://valheim.298787.xyz`** permanently — works 24/7 even when your Mac is off.

---

### Free-Tier Limits & Notes
- **100,000 requests/day** and **13,000 GB-seconds/day** (with Hibernation API, a small co-op game uses a tiny fraction of this).
- **WebRTC `ping`/`pong`:** Note `network_manager.gd` sends app-level `{"type":"ping"}` every 25s — Cloudflare's `ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair('{"type":"ping"}', '{"type":"pong"}'))` answers pings without even waking the Durable Object.
- **TURN:** This replaces your *signaling* server only; P2P gameplay still goes directly browser-to-browser (you can add Cloudflare Realtime TURN later if strict NATs cause `state=4`).

If you want, say the word and I'll scaffold the complete `server-cf/` (`wrangler.toml` + `src/worker.js` with full parity to `server/signaling-server.js` and auto-response ping) ready for `npx wrangler deploy`.
