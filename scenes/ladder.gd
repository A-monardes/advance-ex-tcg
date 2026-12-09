extends RefCounted
## Pantalla del ladder (submenú DUEL): por ahora solo la interfaz. Dos modos: Ranked (con tu
## mazo) y Random (a cada uno le toca un mazo prearmado al azar al encontrar rival). Cada modo
## y formato lleva su propio puntaje; la búsqueda de rival y los puntos llegan con las cuentas.

## Casillas (como el duelo libre): 0 tu mazo · 1 modo · 2 rango · 3 formato · 4 batalla · 5 botón
const MOVES := {      # casilla -> [arriba, abajo, izquierda, derecha]
	0: [0, 1, 0, 3], 1: [0, 2, 1, 3], 2: [1, 2, 2, 3], 3: [3, 3, 0, 4], 4: [4, 5, 3, 4], 5: [4, 5, 3, 5],
}
const MOVE_KEYS := [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]
const MODES := ["Ranked", "Random"]
const MODE_TEXT := ["Your own deck", "Random decks"]

var d                     # la escena del duelo (scenes/duel.gd)
var cell := 5
var mode := 0             # 0 Ranked · 1 Random
var msg := ""


func _init(duel) -> void:
	d = duel


func open() -> void:
	cell = 5
	msg = ""
	d.free_popup = ""


func input(k: int, accept: bool) -> void:
	var n: int = d.deck_names().size()
	if d.free_popup != "":
		d.titulo._free_popup_input(k, accept, n)
		return
	msg = ""
	if k in MOVE_KEYS:
		if cell == 1 and k in [KEY_LEFT, KEY_RIGHT]:
			mode = 1 - mode          # en el modo, ◀▶ cambian entre Ranked y Random
			d.snd.play("move")
			return
		var to: int = MOVES[cell][MOVE_KEYS.find(k)]
		if to != cell:
			cell = to
			d.snd.play("move")
		return
	if k in [KEY_X, KEY_ESCAPE, KEY_BACKSPACE]:
		d._go(func(): d.title_view = "duel_menu", "blinds")
		d.snd.play("back")
		return
	if not accept:
		return
	match cell:
		0:
			if mode == 1:
				d.snd.play("error")      # en Random el mazo lo da el juego
				return
			d.free_popup = "deck_me"
			d.popup_cursor = d.my_deck
			d.popup_scroll = clampi(d.popup_cursor - d.titulo.FD_LIST_ROWS / 2, 0, maxi(0, n - d.titulo.FD_LIST_ROWS))
			d.snd.play("ok")
		1:
			mode = 1 - mode
			d.snd.play("move")
		3:
			d.snd.play("ok")
			d.fmt_menu.open("ladder")
		4:
			d.free_popup = "battle"
			d.popup_cursor = 1 if d.doubles_mode else 0
			d.snd.play("ok")
		2, 5:
			msg = "The ladder isn't open yet. Coming soon!"
			d.snd.play("error")


func keys_text() -> String:
	if d.free_popup in ["deck_me", "deck_opp"]:
		return "▲▼ choose · Z select · C cards · X back"
	if d.free_popup == "deck_cards":
		return "▲▼ move · Z card info · X back"
	if d.free_popup == "battle":
		return "◀▶ choose · Z select · X back"
	match cell:
		1: return "◀▶ Ranked / Random · X back"
		5: return "▲▼◀▶ move · Z find a rival · X back"
	return "▲▼◀▶ move · Z open · X back"


func draw() -> void:
	var t = d.titulo
	var names: Array = d.deck_names()
	var r: RuleSet = d.format_rules()
	d.my_deck = clampi(d.my_deck, 0, names.size() - 1)
	t._pb_bg(t.PB_PURPLE)
	t._pb_title(8, "LADDER")
	var free: bool = d.free_popup == ""
	var deck_box := Rect2(4, t.FD_TOP, t.FD_X1 - 4, 42)
	if mode == 0:
		t._fd_deck_cell(deck_box, "YOUR DECK", names[d.my_deck], r, free and cell == 0, 0)
	else:
		_random_deck_cell(deck_box, free and cell == 0)
	# Modo: Ranked / Random
	var min_: Rect2 = t._fd_box_sel(Rect2(4, t.FD_TOP + 44, t.FD_X1 - 4, 42), "MODE", free and cell == 1)
	d.draw_rect(min_, Color(t.C_FD_OPP, 0.55))
	var cx: float = min_.get_center().x
	var mt: String = MODES[mode]
	d._text(Vector2(cx - d._text_w(mt) / 2.0, min_.position.y + 1), mt, d.C_TEXT)
	if free and cell == 1:
		d._text(Vector2(min_.position.x + 2, min_.position.y + 1), "◀", d.C_DIM)
		d._text(Vector2(min_.end.x - 2 - d._text_w("▶"), min_.position.y + 1), "▶", d.C_DIM)
	d._text_fit(Vector2(min_.position.x + 3, min_.position.y + 14), MODE_TEXT[mode], d.C_DIM, min_.size.x - 6)
	# Rango del modo y formato elegidos (cada uno lleva su puntaje; todavía de muestra)
	var rin: Rect2 = t._fd_box_sel(Rect2(4, t.FD_TOP + 88, t.FD_X1 - 4, t.FD_BOT - t.FD_TOP - 88), "RANK", free and cell == 2)
	t._mini_ball(Vector2(rin.position.x + 7, rin.position.y + 9), 5.0, Color("#e83030"), Color.WHITE)
	d._text(Vector2(rin.position.x + 16, rin.position.y + 1), "Poké Ball", d.C_TEXT)
	d.imagenes._draw_tiny(Vector2(rin.position.x + 16, rin.position.y + 13), "1000 PTS  0W 0L", d.C_DIM)
	t._fd_format_cell(r, free and cell == 3, "SEASON 1")
	t._fd_battle_cell(free and cell == 4)
	t._fd_start_button(t._fd_button_rect(), free and cell == 5, "FIND", not free)
	if free:
		for c in [0, 2, 3, 4, 5]:
			d.raton.row(t.FD_CELLS[c], func(): cell = c)
		d.raton.add(t.FD_CELLS[1], func():
			cell = 1
			d.raton.press(KEY_RIGHT), func(): cell = 1)      # el modo: cambia Ranked / Random
	match d.free_popup:
		"deck_me":
			t._fd_deck_window(names, r)
		"deck_cards":
			t._fd_deck_window(names, r)
			t._draw_deck_cards()
		"battle":
			t._fd_battle_window()


## En Random el mazo no se elige: un "?" y el aviso de que lo da el juego.
func _random_deck_cell(box: Rect2, sel: bool) -> void:
	var t = d.titulo
	var inn: Rect2 = t._fd_box_sel(box, "YOUR DECK", sel)
	d.draw_rect(inn, Color(t.C_FD_ME, 0.55))
	d._text(Vector2(inn.position.x + 2, inn.position.y + 1), "Random deck", d.C_TEXT)
	d.imagenes._draw_tiny(Vector2(inn.position.x + 2, inn.end.y - 7), "GIVEN ON MATCH", Color("#7848b8"))
	var ir := Rect2(inn.end.x - 27, inn.position.y + 1, 26, 26)
	d.draw_rect(ir.grow(1), d.C_INK)
	d.draw_rect(ir, Color("#483078"))
	var q := "?"
	d._text(Vector2(ir.get_center().x - d._text_w(q) / 2.0, ir.position.y + 8), q, Color("#f8e800"))
