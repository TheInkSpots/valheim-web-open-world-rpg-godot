import { DurableObject } from "cloudflare:workers";

const MAX_PLAYERS = 10;
const MAX_PAYLOAD_BYTES = 32 * 1024;
const DEFAULT_ROOM_CODE = "MIDGARD";

const STUN_SERVERS = [
  "stun:stun.l.google.com:19302",
  "stun:stun1.l.google.com:19302",
  "stun:stun.cloudflare.com:3478",
];

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, OPTIONS",
  "Content-Type": "application/json; charset=utf-8",
};

function getIceServers(env) {
  const servers = [{ urls: STUN_SERVERS }];
  if (env?.TURN_URL && env?.TURN_USERNAME && env?.TURN_CREDENTIAL) {
    servers.push({
      urls: env.TURN_URL.split(",").map((u) => u.trim()).filter(Boolean),
      username: env.TURN_USERNAME,
      credential: env.TURN_CREDENTIAL,
    });
  }
  return servers;
}

function normalizeRoomCode(raw) {
  const cleaned = String(raw || DEFAULT_ROOM_CODE)
    .trim()
    .toUpperCase()
    .replace(/[^A-Z0-9_-]/g, "")
    .slice(0, 24);
  return cleaned || DEFAULT_ROOM_CODE;
}

function sanitizePlayerName(raw, fallback) {
  const cleaned = String(raw || "")
    .replace(/[\r\n]+/g, " ")
    .trim()
    .slice(0, 24);
  return cleaned || fallback;
}

function generateRoomId() {
  const bytes = new Uint8Array(3);
  crypto.getRandomValues(bytes);
  const hex = Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("").toUpperCase();
  return `RM-${hex}`;
}

function sendJson(ws, payload) {
  try {
    ws.send(JSON.stringify(payload));
  } catch {
    // socket already closing/closed
  }
}

export class SignalingHub extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    // Answer 25s app-level pings without waking the Durable Object.
    this.ctx.setWebSocketAutoResponse(
      new WebSocketRequestResponsePair('{"type":"ping"}', '{"type":"pong"}')
    );
  }

  _buildRooms(excludeWs = null) {
    // roomCode -> { roomId, roomCode, createdAt, peers: Map<peerId, { ws, meta }> }
    const rooms = new Map();
    for (const ws of this.ctx.getWebSockets()) {
      if (ws === excludeWs) continue;
      const meta = ws.deserializeAttachment();
      if (!meta?.roomCode || !meta?.peerId) continue;
      let room = rooms.get(meta.roomCode);
      if (!room) {
        room = {
          roomId: meta.roomId,
          roomCode: meta.roomCode,
          createdAt: meta.createdAt,
          peers: new Map(),
        };
        rooms.set(meta.roomCode, room);
      }
      room.peers.set(meta.peerId, { ws, meta });
    }
    return rooms;
  }

  _findRoom(rooms, codeOrId) {
    const key = normalizeRoomCode(codeOrId);
    if (rooms.has(key)) return rooms.get(key);
    for (const room of rooms.values()) {
      if (room.roomId.toUpperCase() === key) return room;
    }
    return null;
  }

  _allocatePeerId(room) {
    for (let id = 2; id <= 1000; id++) {
      if (!room.peers.has(id)) return id;
    }
    return 1001 + room.peers.size;
  }

  _leaveCurrentRoom(ws) {
    const meta = ws.deserializeAttachment();
    if (!meta?.roomCode || !meta?.peerId) return;

    const { roomCode, roomId, peerId, name } = meta;
    ws.serializeAttachment({});

    const rooms = this._buildRooms(ws);
    const room = rooms.get(roomCode);
    if (!room) return;

    if (peerId === 1) {
      for (const peer of room.peers.values()) {
        sendJson(peer.ws, { type: "host_disconnected", room: roomCode, roomId });
        try {
          peer.ws.close(1000, "host disconnected");
        } catch {
          // ignore close error
        }
      }
    } else {
      const hostPeer = room.peers.get(1);
      if (hostPeer) {
        sendJson(hostPeer.ws, { type: "peer_left", id: peerId, name });
      }
    }
  }

  _hostRoom(ws, roomCode, playerName) {
    this._leaveCurrentRoom(ws);
    const rooms = this._buildRooms(ws);
    const existing = rooms.get(roomCode);
    if (existing?.peers.has(1)) {
      sendJson(ws, {
        type: "error",
        message: `Room '${roomCode}' already has an active host (roomId=${existing.roomId}).`,
      });
      return;
    }

    const roomId = generateRoomId();
    const hostName = sanitizePlayerName(playerName, "Host");
    const createdAt = new Date().toISOString();
    ws.serializeAttachment({
      roomCode,
      roomId,
      peerId: 1,
      name: hostName,
      isHost: true,
      createdAt,
    });

    sendJson(ws, {
      type: "hosted",
      room: roomCode,
      roomId,
      id: 1,
      iceServers: getIceServers(this.env),
    });
  }

  _joinRoom(ws, codeOrId, playerName) {
    this._leaveCurrentRoom(ws);
    const rooms = this._buildRooms(ws);
    const room = this._findRoom(rooms, codeOrId);
    const joinName = sanitizePlayerName(playerName, "Viking");

    if (!room) {
      sendJson(ws, { type: "error", message: `Room '${codeOrId}' not found.` });
      return;
    }
    const hostPeer = room.peers.get(1);
    if (!hostPeer) {
      sendJson(ws, { type: "error", message: `Host for room '${room.roomCode}' is no longer online.` });
      return;
    }
    if (room.peers.size >= MAX_PLAYERS) {
      sendJson(ws, { type: "error", message: `Room '${room.roomCode}' is full (${MAX_PLAYERS}/${MAX_PLAYERS}).` });
      return;
    }

    const myId = this._allocatePeerId(room);
    ws.serializeAttachment({
      roomCode: room.roomCode,
      roomId: room.roomId,
      peerId: myId,
      name: joinName,
      isHost: false,
      createdAt: room.createdAt,
    });

    sendJson(ws, {
      type: "joined",
      room: room.roomCode,
      roomId: room.roomId,
      id: myId,
      host_id: 1,
      iceServers: getIceServers(this.env),
    });
    sendJson(hostPeer.ws, { type: "peer_joined", id: myId, name: joinName });
  }

  async fetch(request) {
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    const upgrade = request.headers.get("Upgrade");
    if (upgrade && upgrade.toLowerCase() === "websocket") {
      const pair = new WebSocketPair();
      const [client, server] = Object.values(pair);
      server.serializeAttachment({});
      this.ctx.acceptWebSocket(server);
      return new Response(null, { status: 101, webSocket: client });
    }

    const url = new URL(request.url);
    if (url.pathname === "/" || url.pathname === "/health") {
      const rooms = this._buildRooms();
      const roomList = Array.from(rooms.values()).map((r) => ({
        roomId: r.roomId,
        roomCode: r.roomCode,
        players: r.peers.size,
        maxPlayers: MAX_PLAYERS,
        createdAt: r.createdAt,
      }));
      return new Response(
        JSON.stringify({
          status: "ok",
          service: "valheim-webrtc-signaling",
          activeRooms: rooms.size,
          rooms: roomList,
        }),
        { status: 200, headers: CORS_HEADERS }
      );
    }

    return new Response(JSON.stringify({ error: "Not found" }), {
      status: 404,
      headers: CORS_HEADERS,
    });
  }

  async webSocketMessage(ws, raw) {
    const text = typeof raw === "string" ? raw : new TextDecoder().decode(raw);
    if (text.length > MAX_PAYLOAD_BYTES) return;

    let msg;
    try {
      msg = JSON.parse(text);
    } catch {
      return;
    }
    if (!msg || typeof msg !== "object") return;

    switch (msg.type) {
      case "ping":
        sendJson(ws, { type: "pong" });
        return;

      case "host":
        this._hostRoom(ws, normalizeRoomCode(msg.room), msg.name);
        return;

      case "join":
        this._joinRoom(ws, normalizeRoomCode(msg.room), msg.name);
        return;

      case "join_or_host": {
        const code = normalizeRoomCode(msg.room);
        const rooms = this._buildRooms(ws);
        const existing = this._findRoom(rooms, code);
        if (!existing || !existing.peers.has(1)) {
          this._hostRoom(ws, code, msg.name);
        } else {
          this._joinRoom(ws, existing.roomCode, msg.name);
        }
        return;
      }

      case "p2p_connected":
        return;

      case "offer":
      case "answer":
      case "candidate": {
        const meta = ws.deserializeAttachment();
        if (!meta?.roomCode || !meta?.peerId) return;
        const rooms = this._buildRooms();
        const room = rooms.get(meta.roomCode);
        if (!room) return;
        const targetPeer = room.peers.get(Number(msg.to));
        if (targetPeer) {
          sendJson(targetPeer.ws, { ...msg, from: meta.peerId });
        }
        return;
      }

      default:
        return;
    }
  }

  async webSocketClose(ws) {
    this._leaveCurrentRoom(ws);
  }

  async webSocketError(ws) {
    this._leaveCurrentRoom(ws);
  }
}

export default {
  async fetch(request, env) {
    const id = env.SIGNALING.idFromName("global");
    const stub = env.SIGNALING.get(id);
    return stub.fetch(request);
  },
};
