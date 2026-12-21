extends RefCounted
## Pantalla "Online duel" del menú principal: elegir mazo, crear una partida (te da un
## código de 4 letras para pasarle al otro) o unirte con el código que te pasaron.
## La conexión es engine/net_link.gd; la partida la arranca duel.start_net_duel.

const PROTO := 3          # si cambia la forma de los mensajes, se sube y no se mezclan versiones
const CFG := "user://online.cfg"
## Casillas (como el duelo libre): 0 tu mazo · 1 sala · 3 formato · 4 batalla · 5 botón
const MOVES := {      # casilla -> [arriba, abajo, izquierda, derecha]
	0: [0, 1, 0, 3], 1: [0, 1, 1, 3], 3: [3, 3, 0, 4], 4: [4, 5, 3, 4], 5: [4, 5, 3, 5],
}
const MOVE_KEYS := [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]

var d                     # la escena del duelo (scenes/duel.gd)
var cell := 5
var join := false         # la sala: crear una partida (false) o unirse con un código (true)
var screen := "menu"      # menu · code (escribiendo el código) · server (escribiendo la dirección) · link
var typed := ""
var msg := ""
var server_url := NetLink.DEFAULT_URL
var link: NetLink = null
var _hello_sent := false
var _t := 0.0


func _init(duel) -> void:
	d = duel
	var cfg := ConfigFile.new()
	if cfg.load(CFG) == OK:
		server_url = str(cfg.get_value("online", "server", server_url))


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("online", "server", server_url)
	cfg.save(CFG)


func open() -> void:
	screen = "menu"
	cell = 5
	msg = ""
	d.free_popup = ""
	_cancel()


func _cancel() -> void:
	if link != null:
		link.close()
	link = null
	_hello_sent = false


static func version() -> String:
	return "%d-%d" % [PROTO, CardDB.all_ids().size()]


func _my_deck() -> Array[String]:
	return Decks.get_deck(d.deck_names()[d.my_deck])


# ===========================================================================
# Teclas
# ===========================================================================

func input(event: InputEventKey) -> void:
	var k: int = event.keycode
	var accept: bool = k in [KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and not event.echo
	var back: bool = k in [KEY_X, KEY_ESCAPE, KEY_BACKSPACE] and not event.echo
	var n: int = d.deck_names().size()
	if d.free_popup != "":
		# Las ventanas de elegir mazo y tipo de batalla son las del duelo libre
		d.titulo._free_popup_input(k, accept, n)
		if d.free_popup == "":
			d._save_settings()
		return
	match screen:
		"code", "server":
			_typing(event, k)
			return
		"link":
			if back or accept:
				_cancel()
				screen = "menu"
				d.snd.play("back")
			return
	if event.echo and not k in MOVE_KEYS:
		return
	msg = ""
	if k in MOVE_KEYS:
		if cell == 1 and k in [KEY_LEFT, KEY_RIGHT]:
			join = not join          # en la sala, ◀▶ cambian entre crear y unirse
			d.snd.play("move")
			return
		var to: int = MOVES[cell][MOVE_KEYS.find(k)]
		if to != cell:
			cell = to
			d.snd.play("move")
		return
	if k == KEY_S:
		# La dirección del servidor no se muestra: se cambia con S (para probar con un relay propio)
		screen = "server"
		typed = server_url
		d.snd.play("ok")
		return
	if back:
		_cancel()
		d._go(func(): d.title_view = "duel_menu", "blinds")
		d.snd.play("back")
		return
	if not accept:
		return
	match cell:
		0:
			d.free_popup = "deck_me"
			d.popup_cursor = d.my_deck
			d.popup_scroll = clampi(d.popup_cursor - d.titulo.FD_LIST_ROWS / 2, 0, maxi(0, n - d.titulo.FD_LIST_ROWS))
			d.snd.play("ok")
		1:
			if join:
				screen = "code"
				d.snd.play("ok")
			else:
				_go()
		3:
			d.snd.play("ok")
			d.fmt_menu.open("online")      # todos los formatos: Mundiales y Custom
		4:
			d.free_popup = "battle"
			d.popup_cursor = 1 if d.doubles_mode else 0
			d.snd.play("ok")
		5:
			_go()


## El botón: crea la partida, o se une con el código (si falta, lo pide).
func _go() -> void:
	if join:
		if typed.length() != 4:
			screen = "code"
			d.snd.play("ok")
			return
		link = NetLink.new()
		link.join(server_url, typed)
	else:
		var errs := Game.validate_deck(_my_deck(), d.format_rules())
		if not errs.is_empty():
			msg = "Your deck can't be used in this format: " + errs[0]
			d.snd.play("error")
			return
		link = NetLink.new()
		link.host(server_url)
	screen = "link"
	_hello_sent = false
	d.snd.play("ok")


func _typing(event: InputEventKey, k: int) -> void:
	var max_len := 4 if screen == "code" else 120
	if k == KEY_ESCAPE or (k == KEY_BACKSPACE and typed == "" and screen == "code"):
		if screen == "server":
			typed = ""
		screen = "menu"
		d.snd.play("back")
		return
	if k in [KEY_ENTER, KEY_KP_ENTER]:
		if screen == "server":
			server_url = typed.strip_edges()
			_save()
			screen = "menu"
			d.snd.play("ok")
		elif typed.length() == 4:
			link = NetLink.new()
			link.join(server_url, typed)
			screen = "link"
			_hello_sent = false
			d.snd.play("ok")
		else:
			d.snd.play("error")
		return
	if k == KEY_BACKSPACE:
		typed = typed.left(maxi(0, typed.length() - 1))
		return
	if k == KEY_V and event.ctrl_pressed:
		typed = (typed + DisplayServer.clipboard_get().strip_edges()).left(max_len)
		if screen == "code":
			typed = typed.to_upper()
		return
	var ch := char(event.unicode) if event.unicode > 31 else ""
	if ch == "" or typed.length() >= max_len:
		return
	if screen == "code":
		ch = ch.to_upper()
		if not ch in "ABCDEFGHJKLMNPQRSTUVWXYZ":
			return
	typed += ch


# ===========================================================================
# Conexión y apretón de manos
# ===========================================================================

func update(delta: float) -> void:
	_t += delta
	if link == null or screen != "link":
		return
	link.poll()
	if link.status in ["error", "closed"]:
		msg = link.error if link.error != "" else "Lost the connection."
		_cancel()
		screen = "menu"
		d.snd.play("error")
		return
	if link.status != "ready":
		return
	if link.you == 1 and not _hello_sent:
		link.send({"k": "hello", "deck": _my_deck(), "ver": version(), "name": d.cuenta.username, "icon": d.cuenta.avatar})
		_hello_sent = true
	for j in link.inbox.size():
		var m: Dictionary = link.inbox[j]
		match str(m.get("k", "")):
			"hello":
				if link.you == 0:
					link.inbox.remove_at(j)
					_host_answer(m)
					return
			"go":
				if link.you == 1:
					link.inbox.remove_at(j)
					if str(m.get("ver", "")) != version():
						msg = "The other player has a different version of the game."
						link.status = "error"
						link.error = msg
						return
					var l := link
					link = null
					var who: Dictionary = {"names": m.get("names", ["", ""]), "icons": m.get("icons", ["", ""])}
					d._go(func(): d.start_net_duel(l, m["decks"], int(m["seed"]), int(m["season"]), bool(m["doubles"]), int(m.get("upto", -1)), who, bool(m.get("jp", false))))
					return
			"bad":
				link.inbox.remove_at(j)
				link.status = "error"
				link.error = str(m.get("why", "The other player refused the game."))
				return


## Quien creó la sala recibe el mazo del otro, lo revisa y arranca (manda la semilla).
func _host_answer(m: Dictionary) -> void:
	var rules: RuleSet = d.format_rules()
	var theirs: Array[String] = []
	theirs.assign(m.get("deck", []))
	var why := ""
	if str(m.get("ver", "")) != version():
		why = "The two players have different versions of the game."
	else:
		var errs := Game.validate_deck(theirs, rules)
		if not errs.is_empty():
			why = "The guest's deck can't be used in %s: %s" % [rules.name, errs[0]]
	if why != "":
		link.send({"k": "bad", "why": why})
		link.status = "error"
		link.error = why
		return
	var seed_value := randi() % 2000000000 + 1
	var decks := [_my_deck(), theirs]
	# Nombre e ícono de cada uno (de sus cuentas; vacíos si no iniciaron sesión), para el marco
	var who := {"names": [d.cuenta.username, str(m.get("name", ""))], "icons": [d.cuenta.avatar, str(m.get("icon", ""))]}
	link.send({"k": "go", "decks": decks, "seed": seed_value, "season": d.season_idx, "upto": d.format_upto,
			"jp": d.jp_exclusive, "doubles": d.doubles_mode, "ver": version(), "names": who["names"], "icons": who["icons"]})
	var l := link
	link = null
	d._go(func(): d.start_net_duel(l, decks, seed_value, d.season_idx, d.doubles_mode, d.format_upto, who, d.jp_exclusive))


# ===========================================================================
# Dibujo
# ===========================================================================

func keys_text() -> String:
	if d.free_popup in ["deck_me", "deck_opp"]:
		return "▲▼ choose · Z select · C cards · X back"
	if d.free_popup == "deck_cards":
		return "▲▼ move · Z card info · X back"
	if d.free_popup == "battle":
		return "◀▶ choose · Z select · X back"
	match screen:
		"code": return "Type the rival's code · Enter join · Ctrl+V paste · Esc back"
		"server": return "Type the server address · Enter save · Ctrl+V paste · Esc back"
		"link": return "Z / X cancel"
	match cell:
		1: return "◀▶ create / join · Z " + ("type code" if join else "create") + " · X back"
		3: return "Z: all formats (Official / Custom)"
		5: return "▲▼◀▶ move · Z " + ("join" if join else "create") + " · X back"
	return "▲▼◀▶ move · Z open · X back"


func draw() -> void:
	# La misma grilla del duelo libre (ver duel_titulo.gd), en azul
	var t = d.titulo
	var names: Array = d.deck_names()
	var r: RuleSet = d.format_rules()
	d.my_deck = clampi(d.my_deck, 0, names.size() - 1)
	t._pb_bg(t.PB_BLUE)
	t._pb_title(8, "ONLINE DUEL")
	var free: bool = d.free_popup == "" and screen == "menu"
	t._fd_deck_cell(Rect2(4, t.FD_TOP, t.FD_X1 - 4, 42), "YOUR DECK", names[d.my_deck], r, free and cell == 0, 0)
	_draw_room(Rect2(4, t.FD_TOP + 44, t.FD_X1 - 4, t.FD_BOT - t.FD_TOP - 44), (free or screen == "code") and cell == 1)
	t._fd_format_cell(r, free and cell == 3)
	t._fd_battle_cell(free and cell == 4)
	var label := "CANCEL" if screen == "link" else ("JOIN" if join else "CREATE")
	t._fd_start_button(t._fd_button_rect(), (free and cell == 5) or screen == "link", label, d.free_popup != "")
	if free:
		for c in [0, 3, 4, 5]:
			d.raton.row(t.FD_CELLS[c], func(): cell = c)
		# La sala: ◀ y ▶ cambian entre crear y unirse; el resto, elegirla (y escribir el código)
		var room := Rect2(4, t.FD_TOP + 44, t.FD_X1 - 4, t.FD_BOT - t.FD_TOP - 44)
		d.raton.add(room, func():
			cell = 1
			var p: Vector2 = d.raton._pos
			if p.y < room.position.y + 24 and (p.x < room.position.x + 20 or p.x > room.end.x - 20):
				d.raton.press(KEY_LEFT)
			else:
				d.raton.press(KEY_Z), func(): cell = 1)
	elif screen == "link":
		d.raton.add(t._fd_button_rect(), func(): d.raton.press(KEY_Z))      # CANCEL
	match d.free_popup:
		"deck_me":
			t._fd_deck_window(names, r)
		"deck_cards":
			t._fd_deck_window(names, r)
			t._draw_deck_cards()
		"battle":
			t._fd_battle_window()
	if screen == "server":
		var win := Rect2(10, 56, d.W - 20, 34)
		t._fd_window(win, "SERVER")
		d._text_fit(Vector2(win.position.x + 6, win.position.y + 16), typed + ("_" if int(_t * 2.5) % 2 == 0 else " "), Color("#c03028"), win.size.x - 12)


## La casilla de la sala: crear o unirse (◀▶), el código y, ya conectado, cómo va.
func _draw_room(box: Rect2, sel: bool) -> void:
	var t = d.titulo
	var inn: Rect2 = t._fd_box_sel(box, "ROOM", sel)
	d.draw_rect(inn, Color(t.C_FD_OPP, 0.55))
	var cx := inn.get_center().x
	var y := inn.position.y + 1
	var dots := ".".repeat(1 + int(_t * 2.5) % 3)
	if screen == "link":
		match link.status if link != null else "":
			"waiting":
				d._text(Vector2(inn.position.x + 2, y), "Your code:", d.C_DIM)
				_code_boxes(Vector2(cx, y + 13), link.room, -1)
				d._text_fit(Vector2(inn.position.x + 2, y + 36), "Waiting for rival" + dots, d.C_TEXT, inn.size.x - 4)
			"ready":
				d._text(Vector2(inn.position.x + 2, y), "Connected!", d.C_TEXT)
				d._text_fit(Vector2(inn.position.x + 2, y + 12), "Starting" + dots, d.C_DIM, inn.size.x - 4)
			_:
				d._text_fit(Vector2(inn.position.x + 2, y), "Connecting" + dots, d.C_TEXT, inn.size.x - 4)
		return
	var mode := "Join game" if join else "Create game"
	d._text(Vector2(cx - d._text_w(mode) / 2.0, y), mode, d.C_TEXT)
	if sel and screen == "menu":
		d._text(Vector2(inn.position.x + 2, y), "◀", d.C_DIM)
		d._text(Vector2(inn.end.x - 2 - d._text_w("▶"), y), "▶", d.C_DIM)
	if join:
		_code_boxes(Vector2(cx, y + 15), typed, typed.length() if screen == "code" else -1)
		var hint := "Type the code" if screen == "code" else "Your rival's code"
		d._text_fit(Vector2(cx - minf(d._text_w(hint), inn.size.x - 4) / 2.0, y + 38), hint, d.C_DIM, inn.size.x - 4)
	else:
		var lines: Array = d._wrap("You get a code to give your rival.", inn.size.x - 6)
		for i in lines.size():
			d._text(Vector2(inn.position.x + 3, y + 16 + i * 11), str(lines[i]), d.C_DIM)


## Cuatro casillas con las letras del código (centradas en c.x); `cur` >= 0: la que se escribe.
func _code_boxes(c: Vector2, code: String, cur: int) -> void:
	var bw := 14.0
	var gap := 3.0
	var x0 := roundf(c.x - (bw * 4 + gap * 3) / 2.0)
	for i in 4:
		var r := Rect2(x0 + i * (bw + gap), c.y, bw, 16)
		d.draw_rect(r.grow(1), d.C_INK)
		d.draw_rect(r, Color("#f8f8f8"))
		if i < code.length():
			var ch := code[i]
			d._text(Vector2(r.get_center().x - d._text_w(ch) / 2.0, r.position.y + 2), ch, Color("#c03028"))
		elif i == cur and int(_t * 2.5) % 2 == 0:
			d.draw_rect(Rect2(r.position.x + 3, r.end.y - 4, r.size.x - 6, 2), Color("#c03028"))
