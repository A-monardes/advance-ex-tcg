class_name NetLink
extends RefCounted
## Conexión de una partida en línea con el relay (server/relay.js) por WebSocket.
## Anda igual en PC y en la web. El relay solo une a dos jugadores por un código de sala y
## les pasa los mensajes; la partida la calculan los dos juegos a la vez.
##
## Uso: host(url) o join(url, "ABCD"), y poll() en cada cuadro. Lo que manda el otro queda
## en inbox (diccionarios); send(dic) se lo manda.

const DEFAULT_URL := "wss://advance-ex-tcg.onrender.com"    # el relay del juego, en Render (server/relay.js)

var ws := WebSocketPeer.new()
var url := ""
var status := "idle"     # idle · connecting · waiting (sala creada, falta el otro) · ready · closed · error
var room := ""
var you := -1            # 0 = creó la sala, 1 = se unió
var error := ""
var inbox: Array = []
var _pending_op := {}    # lo que hay que mandar al abrir la conexión

# Reconexión (ver server/relay.js): si la conexión se corta en plena partida, se reintenta
# hasta RECONNECT_SEC segundos; lo que se manda mientras tanto queda guardado.
const RECONNECT_SEC := 90.0
const RETRY_SEC := 3.0
var token := ""               # para volver a entrar a la sala (llega en "start")
var reconnecting := false     # esta computadora perdió la conexión y está reintentando
var reconnect_left := 0.0     # segundos que quedan para volver
var opp_away := false         # el rival perdió la conexión (el servidor le guarda el lugar)
var opp_away_t := 0.0         # (Time.get_ticks_msec cuando se fue)
var opp_left := false         # el rival se fue de la partida (o no volvió a tiempo)
var _sent: Array = []         # todo lo que se mandó (para reenviar lo que no llegó)
var _retry_t := 0.0
var _last_ms := 0


func host(server_url: String) -> void:
	_open(server_url, {"op": "create"})


func join(server_url: String, code: String) -> void:
	_open(server_url, {"op": "join", "room": code.strip_edges().to_upper()})


func _open(server_url: String, first: Dictionary) -> void:
	url = server_url
	_pending_op = first
	inbox.clear()
	error = ""
	room = ""
	you = -1
	var err := ws.connect_to_url(url)
	if err != OK:
		status = "error"
		error = "Can't connect to the server (%s)." % url
		return
	status = "connecting"


func poll() -> void:
	if status in ["idle", "closed", "error"]:
		return
	ws.poll()
	var st := ws.get_ready_state()
	if reconnecting:
		var now := Time.get_ticks_msec()
		var dt := (now - _last_ms) / 1000.0
		_last_ms = now
		reconnect_left -= dt
		_retry_t -= dt
		if reconnect_left <= 0.0:
			reconnecting = false
			status = "closed"
			error = "Connection lost."
			ws.close()
			return
	if st == WebSocketPeer.STATE_OPEN and not _pending_op.is_empty():
		ws.send_text(JSON.stringify(_pending_op))
		_pending_op = {}
	while ws.get_available_packet_count() > 0:
		var m = JSON.parse_string(ws.get_packet().get_string_from_utf8())
		if not m is Dictionary:
			continue
		match str(m.get("op", "")):
			"created":
				room = str(m.get("room", ""))
				status = "waiting"
			"start":
				room = str(m.get("room", room))
				you = int(m.get("you", 0))
				token = str(m.get("token", ""))
				_sent.clear()
				status = "ready"
			"rejoined":
				# Volvimos: se reenvía lo que el servidor no llegó a recibir
				reconnecting = false
				status = "ready"
				error = ""
				var got := int(m.get("got", _sent.size()))
				for i in range(got, _sent.size()):
					ws.send_text(JSON.stringify({"op": "msg", "data": _sent[i]}))
			"away":
				opp_away = true
				opp_away_t = Time.get_ticks_msec()
			"back":
				opp_away = false
			"msg":
				if m.get("data") is Dictionary:
					inbox.append(m["data"])
			"left":
				status = "closed"
				opp_left = true
				opp_away = false
				error = "The opponent left the game." if str(m.get("why", "")) != "timeout" \
						else "The opponent didn't come back."
			"error":
				status = "error"
				match str(m.get("why", "")):
					"no such room": error = "There's no game with that code."
					"room full": error = "That game already has two players."
					"can't rejoin":
						reconnecting = false
						error = "Connection lost."
					_: error = "Server error: " + str(m.get("why", ""))
	if st == WebSocketPeer.STATE_CLOSED and status not in ["closed", "error"]:
		if (status == "ready" or reconnecting) and token != "" and room != "":
			_try_reconnect()
			return
		status = "error" if status == "connecting" else "closed"
		error = "Can't reach the server." if status == "error" else "Connection lost."


## Se cortó en plena partida: reintenta cada RETRY_SEC segundos hasta RECONNECT_SEC.
func _try_reconnect() -> void:
	if not reconnecting:
		reconnecting = true
		reconnect_left = RECONNECT_SEC
		_retry_t = 0.0
		_last_ms = Time.get_ticks_msec()
	if _retry_t <= 0.0:
		_retry_t = RETRY_SEC
		ws = WebSocketPeer.new()
		_pending_op = {"op": "rejoin", "room": room, "you": you, "token": token}
		ws.connect_to_url(url)


func send(data: Dictionary) -> void:
	_sent.append(data)
	if ws.get_ready_state() == WebSocketPeer.STATE_OPEN and not reconnecting:
		ws.send_text(JSON.stringify({"op": "msg", "data": data}))


func close() -> void:
	if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify({"op": "leave"}))
		ws.close()
	status = "idle"
