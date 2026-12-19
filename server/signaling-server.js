import crypto from "node:crypto";
import http from "node:http";
import { WebSocketServer, WebSocket } from "ws";

const PORT = Number(process.env.PORT || 8080);
const MAX_PLAYERS = 10;
const MAX_PAYLOAD_BYTES = 32 * 1024;
const DEFAULT_ROOM_CODE = "MIDGARD";

const DEFAULT_ICE_SERVERS = [
  {
    urls: [
      "stun:stun.l.google.com:19302",
      "stun:stun1.l.google.com:19302",
      "stun:stun.cloudflare.com:3478",
    ],
  },
];

// roomCode -> { roomId: string, roomCode: string, createdAt: string, nextId: number, peers: Map<number, { ws: WebSocket, name: string, connId: number }> }
const rooms = new Map();
let nextConnId = 1;

function log(tag, message) {
  console.log(`[${new Date().toISOString()}] [${tag}] ${message}`);
}

function send(ws, payload) {
  if (ws && ws.readyState === WebSocket.OPEN) {
    ws.send(JSON.stringify(payload));
  }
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
  return `RM-${crypto.randomBytes(3).toString("hex").toUpperCase()}`;
}

function allocatePeerId(room) {
  for (let id = 2; id <= 1000; id++) {
    if (!room.peers.has(id)) return id;
  }
  return room.nextId++;
}

function findRoom(codeOrId) {
  const key = normalizeRoomCode(codeOrId);
  if (rooms.has(key)) return rooms.get(key);
  for (const room of rooms.values()) {
    if (room.roomId.toUpperCase() === key) return room;
  }
  return null;
}

function pruneDeadPeers(room) {
  for (const [id, peer] of room.peers.entries()) {
    if (!peer || peer.ws.readyState !== WebSocket.OPEN) {
      room.peers.delete(id);
    }
  }
}

const server = http.createServer((req, res) => {
  const clientIp =
    req.headers["cf-connecting-ip"] ||
    req.headers["x-forwarded-for"] ||
    req.socket?.remoteAddress ||
    "unknown";
  log("HTTP", `${req.method} ${req.url} ip=${clientIp}`);

  res.setHeader("Access-Control-Allow-Origin", "*");
  res.setHeader("Access-Control-Allow-Methods", "GET, OPTIONS");
  res.setHeader("Content-Type", "application/json; charset=utf-8");

  if (req.method === "OPTIONS") {
    res.writeHead(204);
    res.end();
    return;
  }

  const urlPath = (req.url || "/").split("?")[0];
  if (urlPath === "/" || urlPath === "/health") {
    const roomList = Array.from(rooms.values()).map((r) => ({
      roomId: r.roomId,
      roomCode: r.roomCode,
      players: r.peers.size,
      maxPlayers: MAX_PLAYERS,
      createdAt: r.createdAt,
    }));
    res.writeHead(200);
    res.end(
      JSON.stringify({
        status: "ok",
        service: "valheim-webrtc-signaling",
        activeRooms: rooms.size,
        rooms: roomList,
      })
    );
    return;
  }

  res.writeHead(404);
  res.end(JSON.stringify({ error: "Not found" }));
});

const wss = new WebSocketServer({ server, maxPayload: MAX_PAYLOAD_BYTES });

server.on("upgrade", (req) => {
  const clientIp =
    req.headers["cf-connecting-ip"] ||
    req.headers["x-forwarded-for"] ||
    req.socket?.remoteAddress ||
    "unknown";
  log("WS UPGRADE", `url=${req.url} ip=${clientIp}`);
});

wss.on("connection", (ws, req) => {
  const connId = nextConnId++;
  const clientIp =
    req.headers["cf-connecting-ip"] ||
    req.headers["x-forwarded-for"] ||
    req.socket?.remoteAddress ||
    "unknown";

  let myRoom = null;
  let myId = null;
  let myName = `Conn_${connId}`;
  ws.isAlive = true;

  ws.on("pong", () => {
    ws.isAlive = true;
  });

  log("WS CONNECT", `conn=#${connId} ip=${clientIp}`);

  const leaveCurrentRoom = () => {
    if (!myRoom || !rooms.has(myRoom)) {
      myRoom = null;
      myId = null;
      return;
    }
    const room = rooms.get(myRoom);
    const prevId = myId;
    const prevRoom = myRoom;
    const prevName = myName;
    myRoom = null;
    myId = null;

    const currentPeer = room.peers.get(prevId);
    if (!currentPeer || currentPeer.ws !== ws) return;
    room.peers.delete(prevId);

    if (prevId === 1) {
      for (const peer of room.peers.values()) {
        send(peer.ws, { type: "host_disconnected", room: prevRoom, roomId: room.roomId });
        try {
          peer.ws.close();
        } catch {
          // ignore close error
        }
      }
      rooms.delete(prevRoom);
      log(
        "ROOM CLOSED",
        `roomId=${room.roomId} roomCode='${prevRoom}' reason='host disconnected' hostName='${prevName}' conn=#${connId}`
      );
    } else {
      const hostPeer = room.peers.get(1);
      if (hostPeer) {
        send(hostPeer.ws, { type: "peer_left", id: prevId, name: prevName });
      }
      log(
        "PLAYER LEFT",
        `roomId=${room.roomId} roomCode='${prevRoom}' peerId=${prevId} playerName='${prevName}' conn=#${connId} players=${room.peers.size}/${MAX_PLAYERS}`
      );
      if (room.peers.size === 0) {
        rooms.delete(prevRoom);
        log("ROOM CLOSED", `roomId=${room.roomId} roomCode='${prevRoom}' reason='empty'`);
      }
    }
  };

  const hostRoom = (roomCode, playerName) => {
    leaveCurrentRoom();
    const existing = rooms.get(roomCode);
    if (existing) {
      pruneDeadPeers(existing);
      if (existing.peers.has(1)) {
        const reason = `Room '${roomCode}' already has an active host (roomId=${existing.roomId}).`;
        log("HOST FAILED", `roomCode='${roomCode}' hostName='${playerName}' conn=#${connId} reason='${reason}'`);
        send(ws, { type: "error", message: reason });
        return;
      }
      rooms.delete(roomCode);
    }

    const roomId = generateRoomId();
    const hostName = sanitizePlayerName(playerName, "Host");
    const createdAt = new Date().toISOString();
    myRoom = roomCode;
    myId = 1;
    myName = hostName;

    rooms.set(roomCode, {
      roomId,
      roomCode,
      createdAt,
      nextId: 2,
      peers: new Map([[1, { ws, name: hostName, connId }]]),
    });

    send(ws, {
      type: "hosted",
      room: roomCode,
      roomId,
      id: 1,
      iceServers: DEFAULT_ICE_SERVERS,
    });
    log(
      "ROOM OPENED",
      `roomId=${roomId} roomCode='${roomCode}' hostPeerId=1 hostName='${hostName}' conn=#${connId} players=1/${MAX_PLAYERS}`
    );
  };

  const joinRoom = (codeOrId, playerName) => {
    leaveCurrentRoom();
    const joinName = sanitizePlayerName(playerName, `Viking_c${connId}`);
    log("PLAYER JOINING", `target='${codeOrId}' playerName='${joinName}' conn=#${connId}`);

    const room = findRoom(codeOrId);
    if (!room) {
      const reason = `Room '${codeOrId}' not found.`;
      log("JOIN FAILED", `target='${codeOrId}' playerName='${joinName}' conn=#${connId} reason='${reason}'`);
      send(ws, { type: "error", message: reason });
      return;
    }
    const roomCode = room.roomCode;
    pruneDeadPeers(room);
    const hostPeer = room.peers.get(1);
    if (!hostPeer) {
      rooms.delete(roomCode);
      const reason = `Host for room '${roomCode}' is no longer online.`;
      log("JOIN FAILED", `roomId=${room.roomId} roomCode='${roomCode}' playerName='${joinName}' conn=#${connId} reason='${reason}'`);
      send(ws, { type: "error", message: reason });
      return;
    }
    if (room.peers.size >= MAX_PLAYERS) {
      const reason = `Room '${roomCode}' is full (${MAX_PLAYERS}/${MAX_PLAYERS}).`;
      log("JOIN FAILED", `roomId=${room.roomId} roomCode='${roomCode}' playerName='${joinName}' conn=#${connId} reason='${reason}'`);
      send(ws, { type: "error", message: reason });
      return;
    }

    myRoom = roomCode;
    myId = allocatePeerId(room);
    myName = joinName;
    room.peers.set(myId, { ws, name: joinName, connId });

    send(ws, {
      type: "joined",
      room: roomCode,
      roomId: room.roomId,
      id: myId,
      host_id: 1,
      iceServers: DEFAULT_ICE_SERVERS,
    });
    send(hostPeer.ws, { type: "peer_joined", id: myId, name: joinName });
    log(
      "PLAYER JOINED",
      `roomId=${room.roomId} roomCode='${roomCode}' peerId=${myId} playerName='${joinName}' conn=#${connId} players=${room.peers.size}/${MAX_PLAYERS}`
    );
  };

  ws.on("message", (raw) => {
    let msg;
    try {
      msg = JSON.parse(raw.toString());
    } catch {
      return;
    }
    if (!msg || typeof msg !== "object") return;

    switch (msg.type) {
      case "ping":
        send(ws, { type: "pong" });
        return;

      case "host": {
        const code = normalizeRoomCode(msg.room);
        hostRoom(code, msg.name);
        return;
      }

      case "join": {
        const code = normalizeRoomCode(msg.room);
        joinRoom(code, msg.name);
        return;
      }

      case "join_or_host": {
        const code = normalizeRoomCode(msg.room);
        const existing = findRoom(code);
        if (existing) {
          pruneDeadPeers(existing);
        }
        if (!existing || !existing.peers.has(1)) {
          hostRoom(code, msg.name);
        } else {
          joinRoom(existing.roomCode, msg.name);
        }
        return;
      }

      case "p2p_connected": {
        if (!myRoom || !rooms.has(myRoom)) return;
        const room = rooms.get(myRoom);
        const remotePeerId = Number(msg.remotePeerId || 1);
        log(
          "P2P CONNECTED",
          `roomId=${room.roomId} roomCode='${myRoom}' peerId=${myId} playerName='${myName}' remotePeerId=${remotePeerId}`
        );
        return;
      }

      case "offer":
      case "answer": {
        if (!myRoom || !rooms.has(myRoom)) return;
        const room = rooms.get(myRoom);
        const targetId = Number(msg.to);
        const targetPeer = room.peers.get(targetId);
        if (targetPeer) {
          log(
            "SIGNAL",
            `roomId=${room.roomId} roomCode='${myRoom}' ${String(msg.type).toUpperCase()} Peer#${myId} -> Peer#${targetId} (sdp=${String(msg.sdp || "").length}B)`
          );
          send(targetPeer.ws, { ...msg, from: myId });
        }
        return;
      }

      case "candidate": {
        if (!myRoom || !rooms.has(myRoom)) return;
        const room = rooms.get(myRoom);
        const targetId = Number(msg.to);
        const targetPeer = room.peers.get(targetId);
        if (targetPeer) {
          log(
            "SIGNAL",
            `roomId=${room.roomId} roomCode='${myRoom}' ICE Peer#${myId} -> Peer#${targetId}`
          );
          send(targetPeer.ws, { ...msg, from: myId });
        }
        return;
      }

      default:
        return;
    }
  });

  ws.on("close", leaveCurrentRoom);
  ws.on("error", (err) => {
    log("WS ERROR", `conn=#${connId} peerId=${myId} err=${err.message}`);
  });
});

// 30s server-side ping/pong keepalive so Cloudflare Tunnel never drops idle WebSockets
const heartbeatInterval = setInterval(() => {
  for (const ws of wss.clients) {
    if (ws.isAlive === false) {
      ws.terminate();
      continue;
    }
    ws.isAlive = false;
    ws.ping();
  }
}, 30000);
heartbeatInterval.unref();

wss.on("close", () => {
  clearInterval(heartbeatInterval);
});

server.listen(PORT, () => {
  const addr = server.address();
  log("SERVER START", `Valheim WebRTC Signaling Server listening on ${JSON.stringify(addr)} (dual-stack IPv4+IPv6)`);
  log("SERVER START", `Health check: http://localhost:${PORT}/health`);
  log("SERVER START", "Quick Tunnel (bypasses ~/.cloudflared/config.yml): pnpm run tunnel");
});
