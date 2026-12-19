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

// roomCode -> { nextId: number, peers: Map<number, WebSocket> }
const rooms = new Map();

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

function allocatePeerId(room) {
  for (let id = 2; id <= 1000; id++) {
    if (!room.peers.has(id)) return id;
  }
  return room.nextId++;
}

function pruneDeadPeers(room) {
  for (const [id, peerWs] of room.peers.entries()) {
    if (peerWs.readyState !== WebSocket.OPEN) {
      room.peers.delete(id);
    }
  }
}

const server = http.createServer((req, res) => {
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
    res.writeHead(200);
    res.end(
      JSON.stringify({
        status: "ok",
        service: "valheim-webrtc-signaling",
        activeRooms: rooms.size,
      })
    );
    return;
  }

  res.writeHead(404);
  res.end(JSON.stringify({ error: "Not found" }));
});

const wss = new WebSocketServer({ server, maxPayload: MAX_PAYLOAD_BYTES });

wss.on("connection", (ws) => {
  let myRoom = null;
  let myId = null;

  const leaveCurrentRoom = () => {
    if (!myRoom || !rooms.has(myRoom)) {
      myRoom = null;
      myId = null;
      return;
    }
    const room = rooms.get(myRoom);
    const prevId = myId;
    const prevRoom = myRoom;
    myRoom = null;
    myId = null;

    if (room.peers.get(prevId) !== ws) return;
    room.peers.delete(prevId);

    if (prevId === 1) {
      // Host departed — notify remaining peers and close room
      for (const peerWs of room.peers.values()) {
        send(peerWs, { type: "host_disconnected", room: prevRoom });
        try {
          peerWs.close();
        } catch {
          // ignore close error
        }
      }
      rooms.delete(prevRoom);
      console.log(`[room] Closed '${prevRoom}' (host left)`);
    } else {
      const hostWs = room.peers.get(1);
      if (hostWs) {
        send(hostWs, { type: "peer_left", id: prevId });
      }
      if (room.peers.size === 0) {
        rooms.delete(prevRoom);
      }
      console.log(`[room] Peer #${prevId} left '${prevRoom}' (${room.peers.size}/${MAX_PLAYERS})`);
    }
  };

  const hostRoom = (roomCode) => {
    leaveCurrentRoom();
    const existing = rooms.get(roomCode);
    if (existing) {
      pruneDeadPeers(existing);
      if (existing.peers.has(1)) {
        send(ws, { type: "error", message: `Room '${roomCode}' already has an active host.` });
        return;
      }
      rooms.delete(roomCode);
    }

    myRoom = roomCode;
    myId = 1;
    rooms.set(roomCode, { nextId: 2, peers: new Map([[1, ws]]) });
    send(ws, {
      type: "hosted",
      room: roomCode,
      id: 1,
      iceServers: DEFAULT_ICE_SERVERS,
    });
    console.log(`[room] Hosted '${roomCode}' (1/${MAX_PLAYERS})`);
  };

  const joinRoom = (roomCode) => {
    leaveCurrentRoom();
    const room = rooms.get(roomCode);
    if (!room) {
      send(ws, { type: "error", message: `Room '${roomCode}' not found.` });
      return;
    }
    pruneDeadPeers(room);
    const hostWs = room.peers.get(1);
    if (!hostWs) {
      rooms.delete(roomCode);
      send(ws, { type: "error", message: `Host for room '${roomCode}' is no longer online.` });
      return;
    }
    if (room.peers.size >= MAX_PLAYERS) {
      send(ws, { type: "error", message: `Room '${roomCode}' is full (${MAX_PLAYERS}/${MAX_PLAYERS}).` });
      return;
    }

    myRoom = roomCode;
    myId = allocatePeerId(room);
    room.peers.set(myId, ws);
    send(ws, {
      type: "joined",
      room: roomCode,
      id: myId,
      host_id: 1,
      iceServers: DEFAULT_ICE_SERVERS,
    });
    send(hostWs, { type: "peer_joined", id: myId });
    console.log(`[room] Peer #${myId} joined '${roomCode}' (${room.peers.size}/${MAX_PLAYERS})`);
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
        hostRoom(code);
        return;
      }

      case "join": {
        const code = normalizeRoomCode(msg.room);
        joinRoom(code);
        return;
      }

      case "join_or_host": {
        const code = normalizeRoomCode(msg.room);
        const existing = rooms.get(code);
        if (existing) {
          pruneDeadPeers(existing);
        }
        if (!existing || !existing.peers.has(1)) {
          hostRoom(code);
        } else {
          joinRoom(code);
        }
        return;
      }

      case "offer":
      case "answer":
      case "candidate": {
        if (!myRoom || !rooms.has(myRoom)) return;
        const room = rooms.get(myRoom);
        const targetId = Number(msg.to);
        const targetWs = room.peers.get(targetId);
        if (targetWs) {
          send(targetWs, { ...msg, from: myId });
        }
        return;
      }

      default:
        return;
    }
  });

  ws.on("close", leaveCurrentRoom);
  ws.on("error", () => {
    // 'close' event handles cleanup
  });
});

server.listen(PORT, "0.0.0.0", () => {
  console.log(`Valheim WebRTC Signaling Server listening on http://0.0.0.0:${PORT}`);
  console.log(`Health check: http://localhost:${PORT}/health`);
});
