// Relay de partidas en línea de Advance EX TCG.
//
// No sabe nada del juego: une a dos jugadores con un código de sala de 4 letras y les pasa
// los mensajes de uno al otro. La partida la calculan los dos juegos a la vez (el motor es
// determinista: misma semilla y mismas acciones = misma partida).
//
// Mensajes (JSON por WebSocket):
//   cliente -> {"op":"create"}               servidor -> {"op":"created","room":"ABCD"}
//   cliente -> {"op":"join","room":"ABCD"}   servidor -> a los dos {"op":"start","you":0|1}
//   cliente -> {"op":"msg","data":{...}}     servidor -> al otro {"op":"msg","data":{...}}
//   servidor -> {"op":"left"} si el otro se fue · {"op":"error","why":"..."}
//
// Reconexión: si un jugador pierde la conexión en plena partida (sin mandar "leave"), su
// lugar queda reservado AWAY_SEC segundos (90): el otro recibe {"op":"away"} y lo que manda
// se guarda. Si vuelve con {"op":"rejoin","room","you","token"} (el token llegó en "start"),
// recibe {"op":"rejoined","got":N} (cuántos mensajes suyos llegaron, para que reenvíe el
// resto) y lo guardado; el otro recibe {"op":"back"}. Si no vuelve, el otro recibe
// {"op":"left","why":"timeout"} (y gana la partida).
//
// Límites contra el abuso (bots que abren salas sin parar, prueban códigos o mandan basura);
// se pueden cambiar con variables de entorno del mismo nombre:
//   MAX_CONN_PER_IP      conexiones abiertas a la vez desde una IP
//   MAX_WAITING_PER_IP   salas esperando rival creadas desde una IP
//   CREATES_PER_MIN      salas nuevas por minuto y por IP
//   JOINS_PER_MIN        intentos de unirse por minuto y por IP (adivinar códigos)
//   MSGS_PER_10S         mensajes cada 10 s por conexión (si se pasa, se la cierra)
//   MAX_ROOMS            salas en total en el servidor
//   WAIT_MIN             minutos que una sala espera rival antes de cerrarse
//   IDLE_MIN             minutos sin mensajes en una partida antes de cerrarla
//   TRUST_PROXY=1        tomar la IP de X-Forwarded-For (detrás de Render, Fly, etc.)
//
// Uso: npm install && npm start   (puerto: variable PORT, 8080 si no está)
const http = require("http");
const { WebSocketServer } = require("ws");

const PORT = parseInt(process.env.PORT || "8080", 10);
const LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ";      // sin I ni O (se confunden con 1 y 0)
const rooms = new Map();                           // código -> [host, guest]
const env = (k, d) => parseInt(process.env[k] || String(d), 10);
const LIM = {
  connPerIp: env("MAX_CONN_PER_IP", 6),
  waitingPerIp: env("MAX_WAITING_PER_IP", 2),
  createsPerMin: env("CREATES_PER_MIN", 10),
  joinsPerMin: env("JOINS_PER_MIN", 20),
  msgsPer10s: env("MSGS_PER_10S", 120),
  maxRooms: env("MAX_ROOMS", 500),
  waitMs: env("WAIT_MIN", 15) * 60000,
  idleMs: env("IDLE_MIN", 30) * 60000,
  awayMs: env("AWAY_SEC", 90) * 1000,
};
const crypto = require("crypto");
const TRUST_PROXY = process.env.TRUST_PROXY === "1";
const conns = new Map();                           // IP -> conexiones abiertas
const hits = new Map();                            // "create:IP" / "join:IP" -> [tiempos]
const roomInfo = new Map();                        // código -> {ip, made, last, tokens, got, away}
//   tokens: [t0, t1] para volver a entrar · got: [n0, n1] mensajes recibidos de cada uno
//   away: {slot, since, buf: [data...]} si uno de los dos perdió la conexión

// La IP del cliente. Detrás de un proxy (Render), el último valor de X-Forwarded-For es el que
// agregó el proxy (los anteriores los puede inventar el cliente).
function ipOf(req) {
  const xff = req.headers["x-forwarded-for"];
  if (TRUST_PROXY && xff) {
    const parts = String(xff).split(",").map((x) => x.trim()).filter(Boolean);
    if (parts.length) return parts[parts.length - 1];
  }
  return req.socket.remoteAddress || "?";
}

// ¿Se pasó del límite por minuto? (y lo anota)
function tooMany(kind, ip, perMin) {
  const k = kind + ":" + ip;
  const now = Date.now();
  const list = (hits.get(k) || []).filter((t) => now - t < 60000);
  if (list.length >= perMin) {
    hits.set(k, list);
    return true;
  }
  list.push(now);
  hits.set(k, list);
  return false;
}

function waitingRoomsOf(ip) {
  let n = 0;
  for (const [code, info] of roomInfo) {
    const pair = rooms.get(code);
    if (info.ip === ip && pair && !pair[1] && !info.away && !info.tokens) n++;
  }
  return n;
}

const server = http.createServer((req, res) => {
  // Para el chequeo de salud de los servicios gratuitos (Render, etc.)
  res.writeHead(200, { "Content-Type": "text/plain", "Access-Control-Allow-Origin": "*" });
  res.end("Advance EX TCG relay: " + rooms.size + " room(s)\n");
});
const wss = new WebSocketServer({ server, maxPayload: 64 * 1024 });

function send(ws, obj) {
  if (ws && ws.readyState === 1) ws.send(JSON.stringify(obj));
}

function newCode() {
  for (let tries = 0; tries < 1000; tries++) {
    let c = "";
    for (let i = 0; i < 4; i++) c += LETTERS[Math.floor(Math.random() * LETTERS.length)];
    if (!rooms.has(c)) return c;
  }
  return null;
}

// Se cortó la conexión de un jugador en plena partida: se le guarda el lugar un rato
function drop(ws) {
  const code = ws.room;
  const pair = code && rooms.get(code);
  const info = code && roomInfo.get(code);
  if (!pair || !info || !pair[0] || !pair[1] || !info.tokens) return leave(ws);
  const slot = pair[0] === ws ? 0 : 1;
  if (info.away) return leave(ws);                 // se fueron los dos: se cierra
  pair[slot] = null;
  info.away = { slot, since: Date.now(), buf: [] };
  send(pair[1 - slot], { op: "away" });
}

function leave(ws) {
  const code = ws.room;
  if (!code || !rooms.has(code)) return;
  const pair = rooms.get(code);
  rooms.delete(code);
  roomInfo.delete(code);
  for (const other of pair) {
    if (other && other !== ws) {
      other.room = null;
      send(other, { op: "left" });
    }
  }
}

wss.on("connection", (ws, req) => {
  const ip = ipOf(req);
  if ((conns.get(ip) || 0) >= LIM.connPerIp) {
    send(ws, { op: "error", why: "too many connections" });
    return ws.close();
  }
  conns.set(ip, (conns.get(ip) || 0) + 1);
  ws.ip = ip;
  ws.alive = true;
  ws.msgs = [];
  ws.on("pong", () => { ws.alive = true; });
  ws.on("message", (raw) => {
    // Demasiados mensajes seguidos: se cierra la conexión
    const now = Date.now();
    ws.msgs = ws.msgs.filter((t) => now - t < 10000);
    ws.msgs.push(now);
    if (ws.msgs.length > LIM.msgsPer10s) {
      send(ws, { op: "error", why: "too many messages" });
      return ws.close();
    }
    let m;
    try { m = JSON.parse(raw); } catch (e) { return send(ws, { op: "error", why: "bad json" }); }
    if (m.op === "create") {
      leave(ws);
      if (tooMany("create", ip, LIM.createsPerMin)) return send(ws, { op: "error", why: "too many rooms, wait a minute" });
      if (waitingRoomsOf(ip) >= LIM.waitingPerIp) return send(ws, { op: "error", why: "too many open rooms" });
      if (rooms.size >= LIM.maxRooms) return send(ws, { op: "error", why: "server full" });
      const code = newCode();
      if (!code) return send(ws, { op: "error", why: "server full" });
      rooms.set(code, [ws, null]);
      roomInfo.set(code, { ip, made: now, last: now });
      ws.room = code;
      send(ws, { op: "created", room: code });
    } else if (m.op === "join") {
      if (tooMany("join", ip, LIM.joinsPerMin)) return send(ws, { op: "error", why: "too many tries, wait a minute" });
      const code = String(m.room || "").toUpperCase().trim();
      const pair = rooms.get(code);
      if (!pair) return send(ws, { op: "error", why: "no such room" });
      const infoJ = roomInfo.get(code);
      if (pair[1] || (infoJ && infoJ.tokens)) return send(ws, { op: "error", why: "room full" });
      leave(ws);
      pair[1] = ws;
      ws.room = code;
      const info0 = roomInfo.get(code);
      info0.tokens = [crypto.randomBytes(12).toString("hex"), crypto.randomBytes(12).toString("hex")];
      info0.got = [0, 0];
      send(pair[0], { op: "start", you: 0, room: code, token: info0.tokens[0] });
      send(pair[1], { op: "start", you: 1, room: code, token: info0.tokens[1] });
    } else if (m.op === "msg") {
      const pair = rooms.get(ws.room);
      if (!pair) return send(ws, { op: "error", why: "not in a room" });
      const info = roomInfo.get(ws.room);
      if (info) info.last = now;
      const slot = pair[0] === ws ? 0 : 1;
      if (info && info.got) info.got[slot]++;
      if (info && info.away && info.away.slot === 1 - slot) {
        info.away.buf.push(m.data);                // el otro no está: se le guarda
      } else {
        send(pair[1 - slot], { op: "msg", data: m.data });
      }
    } else if (m.op === "rejoin") {
      if (tooMany("join", ip, LIM.joinsPerMin)) return send(ws, { op: "error", why: "too many tries, wait a minute" });
      const code = String(m.room || "").toUpperCase().trim();
      const pair = rooms.get(code);
      const info = roomInfo.get(code);
      const slot = parseInt(m.you, 10);
      if (!pair || !info || !info.away || info.away.slot !== slot || !info.tokens || info.tokens[slot] !== String(m.token || "")) {
        return send(ws, { op: "error", why: "can't rejoin" });
      }
      leave(ws);
      pair[slot] = ws;
      ws.room = code;
      const buf = info.away.buf;
      info.away = null;
      info.last = now;
      send(ws, { op: "rejoined", you: slot, room: code, got: info.got[slot] });
      for (const data of buf) send(ws, { op: "msg", data });
      send(pair[1 - slot], { op: "back" });
    } else if (m.op === "leave") {
      ws.left = true;
      leave(ws);
    }
  });
  ws.on("close", () => {
    if (!ws.left) drop(ws); else leave(ws);
    const n = (conns.get(ip) || 1) - 1;
    if (n <= 0) conns.delete(ip); else conns.set(ip, n);
  });
});

// Limpieza: salas que esperan rival demasiado tiempo, partidas quietas y contadores viejos
setInterval(() => {
  const now = Date.now();
  for (const [code, info] of roomInfo) {
    const pair = rooms.get(code);
    if (!pair) { roomInfo.delete(code); continue; }
    if (info.away && now - info.away.since > LIM.awayMs) {
      // No volvió a tiempo: el otro gana
      const other = pair[1 - info.away.slot];
      if (other) { send(other, { op: "left", why: "timeout" }); other.room = null; }
      rooms.delete(code);
      roomInfo.delete(code);
      continue;
    }
    const waiting = !pair[1] && !info.away;
    if ((waiting && now - info.made > LIM.waitMs) || (!waiting && now - info.last > LIM.idleMs)) {
      for (const ws of pair) {
        if (ws) {
          send(ws, { op: "error", why: waiting ? "room expired" : "game closed for inactivity" });
          ws.room = null;
        }
      }
      rooms.delete(code);
      roomInfo.delete(code);
    }
  }
  for (const [k, list] of hits) {
    if (!list.some((t) => now - t < 60000)) hits.delete(k);
  }
}, 5000);

// Latido: cierra conexiones muertas (y mantiene vivas las que pasan por proxies)
setInterval(() => {
  for (const ws of wss.clients) {
    if (!ws.alive) { ws.terminate(); continue; }
    ws.alive = false;
    ws.ping();
  }
}, 25000);

server.listen(PORT, () => console.log("relay listening on " + PORT));
