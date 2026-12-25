extends RefCounted
## Torneo contra la IA (DUEL > TOURNAMENT): uno por temporada, con los rivales de
## data/torneos.json. Cuadro de 8 (vos y 7 rivales), eliminación directa en 3 rondas, cada una
## al mejor de 3: cuartos con la IA Difícil, semifinal y final con la Experta. Si perdés una
## ronda quedás afuera y se empieza de nuevo. Ganarlo desbloquea el ícono de la temporada
## (mundo/propios/iconos/<premio>.png), que se usa con marco dorado.
##
## Pantallas (title_view "torneo"):
##   entry     elegir temporada y mazo, y empezar
##   bracket   el cuadro; abajo, jugar la próxima partida o retirarse
##   vs        presentación del partido (dura un momento y arranca el duelo)
##   out       eliminado (sobre el cuadro)
##   champion  campeón
## La partida en curso se guarda en user://torneo.cfg: se puede salir y volver.

const CFG := "user://torneo.cfg"
const DATA := "res://data/torneos.json"
const ROUND_NAMES := ["QUARTERFINAL", "SEMIFINAL", "FINAL"]
const ROUND_LEVEL := [4, 5, 5]          # Difícil, Experta, Experta
const LEVEL_NAMES := {4: "Hard", 5: "Expert"}
const C_SEL_TXT := Color("#c83020")     # la opción que ya estaba elegida, en las listas
const GOLD := Color("#f8d000")
const GOLD_DK := Color("#a06800")
const HOT := Color("#e83030")

var d                    # la pantalla de duelo (duel.gd)
var data := {}           # temporadas de data/torneos.json
var run := {}            # el torneo en curso (vacío si no hay)
var prizes: Array = []   # íconos ganados
var screen := "entry"
var row := 0             # entry: 0 temporada · 1 mazo · 2 empezar; bracket: 0 jugar · 1 retirarse
var season := 0          # índice en RuleSet.SEASONS
var deck_i := 0
var confirm_retire := false
var t0 := 0              # cuándo empezó la pantalla (para las animaciones)
var _confetti: Array = []


func _init(duel) -> void:
	d = duel
	var f := FileAccess.open(DATA, FileAccess.READ)
	if f != null:
		var j = JSON.parse_string(f.get_as_text())
		if j is Dictionary:
			data = j.get("temporadas", {})
	_load()


# ─── datos ────────────────────────────────────────────────────────────────

func season_id(i: int = season) -> String:
	return str(RuleSet.SEASONS[i]["id"])


func season_data(i: int = season) -> Dictionary:
	return data.get(season_id(i), {})


func rivals(sid: String = "") -> Array:
	return data.get(sid if sid != "" else season_id(), {}).get("rivales", [])


## Ash: rival sorpresa. Con ASH_CHANCE de probabilidad reemplaza a tu rival de cuartos, con su
## mazo de esa temporada (lleva sus cartas exclusivas de Japón) y la IA en Experto desde el vamos.
const ASH := 7               # su número en el cuadro (los rivales de la temporada van de 0 a 6)
const ASH_CHANCE := 0.2
const ASH_LEVEL := 5


## Los datos de un rival del cuadro (incluido Ash).
func rival(who: int, sid: String = "") -> Dictionary:
	var s_: String = sid if sid != "" else str(run.get("season", season_id()))
	if who == ASH:
		return data.get(s_, {}).get("ash", {})
	return data.get(s_, {}).get("rivales", [])[who]


func prize_of(sid: String) -> String:
	return str(data.get(sid, {}).get("premio", ""))


## Los mazos que podés llevar a esa temporada (prearmados y tuyos, legales en el formato).
## Se calcula una vez por temporada (validar cientos de mazos en cada cuadro trababa el menú);
## open() vacía el caché por si el jugador editó sus mazos.
var _decks_cache := {}
var popup := ""          # ventana abierta en la inscripción: "" | "deck" | "season"

func my_decks(i: int = season) -> Array:
	if _decks_cache.has(i):
		return _decks_cache[i]
	var r := RuleSet.from_season(i)
	var out: Array = []
	for n in Decks.user_names() + Decks.preset_names():
		if not n in out and Game.validate_deck(Decks.get_deck(n), r).is_empty():
			out.append(n)
	_decks_cache[i] = out
	return out


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CFG) != OK:
		return
	run = cfg.get_value("torneo", "run", {})
	prizes = cfg.get_value("torneo", "premios", [])
	season = clampi(int(cfg.get_value("torneo", "temporada", 0)), 0, RuleSet.SEASONS.size() - 1)
	if not run.is_empty() and not data.has(str(run.get("season", ""))):
		run = {}


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("torneo", "run", run)
	cfg.set_value("torneo", "premios", prizes)
	cfg.set_value("torneo", "temporada", season)
	cfg.save(CFG)


## ¿Ganó el torneo de esa temporada (tiene el ícono)?
func has_prize(id: String) -> bool:
	return id in prizes


# ─── el cuadro ────────────────────────────────────────────────────────────

## Arma el cuadro: vos arriba; el rival más fuerte, en la otra mitad (si llega, es la final).
func _start(deck: String) -> void:
	var rv := rivals()
	var order: Array = range(rv.size())
	order.shuffle()
	var best := 0
	for i in rv.size():
		if int(rv[i].get("fuerza", 3)) > int(rv[best].get("fuerza", 3)):
			best = i
	order.erase(best)
	var slots: Array = [-1]
	for i in 3:
		slots.append(order.pop_back())
	var bottom: Array = order.duplicate()
	bottom.append(best)
	bottom.shuffle()
	slots.append_array(bottom)
	# vos en un lugar al azar de la mitad de arriba
	var me := randi() % 4
	slots[0] = slots[me]
	slots[me] = -1
	# Sorpresa: Ash toma el lugar de tu rival de cuartos
	if not season_data().get("ash", {}).is_empty() and randf() < ASH_CHANCE:
		slots[me ^ 1] = ASH
	run = {"season": season_id(), "deck": deck, "slots": slots, "round": 0, "score": [0, 0],
		"winners": [[], [], []], "scores": {}, "status": "playing"}
	_save()


## Quién está en cada lugar del cuadro en esa ronda (ronda 0: los 8; 1: 4; 2: 2).
func _field(r: int) -> Array:
	if r == 0:
		return run["slots"]
	return run["winners"][r - 1]


func _my_pos(r: int) -> int:
	return _field(r).find(-1)


## El rival del partido que viene (índice en rivales), o -2 si no hay.
func opponent() -> int:
	if run.is_empty() or run["status"] != "playing":
		return -2
	var r: int = run["round"]
	var f := _field(r)
	var p := _my_pos(r)
	if p < 0:
		return -2
	return int(f[p ^ 1])


func _strength(who: int) -> float:
	if who < 0:
		return 3.0
	return float(rival(who).get("fuerza", 3))


## Termina una ronda: el partido tuyo ya se sabe; los otros se resuelven (gana más seguido el
## más fuerte) con un resultado de 2-0 o 2-1.
func _close_round(r: int, i_won: bool) -> void:
	var f := _field(r)
	var w: Array = []
	for m in f.size() / 2:
		var a: int = f[2 * m]
		var b: int = f[2 * m + 1]
		var win: int
		var lose_games := 1 if randf() < 0.5 else 0
		if a == -1 or b == -1:
			var other: int = b if a == -1 else a
			win = -1 if i_won else other
			lose_games = int(run["score"][1] if i_won else run["score"][0])
		else:
			var p := clampf(0.5 + 0.1 * (_strength(a) - _strength(b)), 0.2, 0.8)
			win = a if randf() < p else b
		w.append(win)
		run["scores"]["%d:%d" % [r, m]] = "2-%d" % lose_games
	run["winners"][r] = w


## Después de cada partida del torneo (duel.gd lo llama al cerrar los resultados).
func after_game(won: bool, draw: bool) -> void:
	if run.is_empty():
		screen = "entry"
		return
	if not draw:
		run["score"][0 if won else 1] += 1
	var sc: Array = run["score"]
	screen = "bracket"
	row = 0
	if sc[0] >= 2 or sc[1] >= 2:
		var i_won: bool = sc[0] >= 2
		var r: int = run["round"]
		_close_round(r, i_won)
		if not i_won:
			run["status"] = "out"
			screen = "out"
			d.snd.music("lose")
		elif r == 2:
			run["status"] = "champion"
			var pz := prize_of(run["season"])
			if pz != "" and not pz in prizes:
				prizes.append(pz)
				run["new_prize"] = true
			screen = "champion"
			d.snd.music("win")
			_make_confetti()
		else:
			run["round"] = r + 1
			run["score"] = [0, 0]
	t0 = Clock.ms()
	_save()


# ─── entrar y jugar ───────────────────────────────────────────────────────

func open() -> void:
	_decks_cache.clear()
	popup = ""
	confirm_retire = false
	t0 = Clock.ms()
	if not run.is_empty() and run["status"] == "playing":
		screen = "bracket"
		season = _season_index(run["season"])
	else:
		screen = "entry"
		run = {}
	row = 0
	var mine := my_decks()
	deck_i = clampi(deck_i, 0, maxi(0, mine.size() - 1))


func _season_index(sid: String) -> int:
	for i in RuleSet.SEASONS.size():
		if season_id(i) == sid:
			return i
	return 0


func _play() -> void:
	var o := opponent()
	if o < 0:
		return
	screen = "vs"
	t0 = Clock.ms()
	d.snd.play("ok")


## Arranca el duelo del partido que viene (al terminar la presentación).
func _launch() -> void:
	var o := opponent()
	var rv: Dictionary = rival(o)
	var r: int = run["round"]
	d.torneo_on = true
	d.rules_override = RuleSet.from_season(_season_index(run["season"]))
	d._pending_names = {"me": str(run["deck"]), "rival": str(rv["nombre"])}
	d._pending_icons = {"me": d.cuenta.avatar, "rival": str(rv.get("icono", ""))}
	var game_n: int = run["score"][0] + run["score"][1] + 1
	d._go(func():
		d._begin_duel(Decks.get_deck(str(run["deck"])), Decks.get_deck(str(rv["mazo"])), ASH_LEVEL if o == ASH else ROUND_LEVEL[r],
				"Tournament %s · %s, game %d: %s (%s)." % [run["season"], ROUND_NAMES[r].capitalize(), game_n, rv["nombre"], rv["mazo"]])
		d._start_entry(str(rv["nombre"]), str(rv["mazo"])), "battle" if d.animations_on else "bands")


# ─── teclas ───────────────────────────────────────────────────────────────

func input(k: int, accept: bool, back: bool) -> void:
	match screen:
		"entry":
			_entry_input(k, accept, back)
		"bracket":
			_bracket_input(k, accept, back)
		"vs":
			if accept or back:
				_launch()
		"out", "champion":
			if (accept or back) and Clock.ms() - t0 > 700:
				d.snd.play("ok")
				run = {}
				_save()
				screen = "entry"
				row = 2
				d.snd.music("title")


func _back_to_menu() -> void:
	d.snd.play("back")
	d._go(func(): d.title_view = "duel_menu", "blinds")


## Inscripción: igual que el Duelo Libre. Las flechas pasan de casilla en casilla
## (0 tu mazo · 1 la temporada · 2 empezar) y Z abre la lista para elegir.
func _entry_input(k: int, accept: bool, back: bool) -> void:
	var mine := my_decks()
	if popup != "":
		_popup_input(k, accept, back, mine)
		return
	if back:
		_back_to_menu()
		return
	match k:
		KEY_LEFT:
			if row > 0:
				row -= 1
				d.snd.play("move")
		KEY_RIGHT:
			if row < 2:
				row += 1
				d.snd.play("move")
	if not accept:
		return
	match row:
		0:
			if mine.is_empty():
				d.snd.play("error")
				return
			popup = "deck"
			d.popup_cursor = clampi(deck_i, 0, mine.size() - 1)
			d.popup_scroll = clampi(d.popup_cursor - 2, 0, maxi(0, mine.size() - d.titulo.FD_LIST_ROWS))
			d.snd.play("ok")
		1:
			popup = "season"
			d.popup_cursor = season
			d.snd.play("ok")
		2:
			if rivals().size() < 7 or mine.is_empty():
				d.snd.play("error")
				return
			_start(str(mine[clampi(deck_i, 0, mine.size() - 1)]))
			screen = "bracket"
			row = 0
			t0 = Clock.ms()
			d.snd.play("ok")


func _popup_input(k: int, accept: bool, back: bool, mine: Array) -> void:
	if back:
		popup = ""
		d.snd.play("back")
		return
	var n: int = mine.size() if popup == "deck" else RuleSet.SEASONS.size()
	if k == KEY_UP or k == KEY_DOWN:
		d.popup_cursor = (d.popup_cursor + (1 if k == KEY_DOWN else -1) + n) % n
		if popup == "deck":
			d.popup_scroll = clampi(d.popup_scroll, d.popup_cursor - d.titulo.FD_LIST_ROWS + 1, d.popup_cursor)
		d.snd.play("move")
	if not accept:
		return
	if popup == "deck":
		deck_i = d.popup_cursor
	elif d.popup_cursor != season:
		season = d.popup_cursor
		deck_i = 0
		_save()
	popup = ""
	d.snd.play("ok")


func _bracket_input(k: int, accept: bool, back: bool) -> void:
	if back:
		if confirm_retire:
			confirm_retire = false
			d.snd.play("back")
			return
		_back_to_menu()          # el torneo queda guardado
		return
	if k in [KEY_LEFT, KEY_RIGHT]:
		row = 1 - row
		confirm_retire = false
		d.snd.play("move")
	if not accept:
		return
	if row == 0:
		_play()
	elif not confirm_retire:
		confirm_retire = true
		d.snd.play("ok")
	else:
		run = {}
		_save()
		confirm_retire = false
		screen = "entry"
		row = 2
		d.snd.play("back")


# ─── dibujo ───────────────────────────────────────────────────────────────

func draw() -> void:
	var t = d.titulo
	match screen:
		"entry":
			_draw_entry(t)
		"bracket", "out":
			_draw_bracket(t)
			if screen == "out":
				_draw_out(t)
		"vs":
			_draw_vs(t)
			if Clock.ms() - t0 > 2600:
				_launch()
		"champion":
			_draw_champion(t)


func _bar(s: String) -> void:
	d.draw_rect(Rect2(0, d.H - 15, d.W, 15), Color("#202028"))
	d._text(Vector2(6, d.H - 13), s, Color("#f8f8f8"))


## Rayos que giran desde un punto (fondo de las pantallas grandes).
func _rays(c: Vector2, cols: Array, n: int = 16, speed: float = 0.25) -> void:
	var a0 := Clock.ms() / 1000.0 * speed
	for i in n:
		var a := a0 + TAU * i / n
		var b := a + TAU / n / 2.0
		var pts := PackedVector2Array([c, c + Vector2(cos(a), sin(a)) * 400.0, c + Vector2(cos(b), sin(b)) * 400.0])
		d.draw_colored_polygon(pts, cols[i % cols.size()])


## El ícono de un jugador; un premio del torneo sin imagen se dibuja como trofeo.
func icon(r: Rect2, id: String) -> void:
	if id.begins_with("torneo_"):
		if d.cuenta.icon_tex(id, int(r.size.x)) == null:
			d.draw_rect(r.grow(1), Color("#202020"))
			d.draw_rect(r, Color("#283878"))
			trophy(r.get_center(), r.size.x / 22.0, true)
			return
	d.cuenta.draw_icon(r, id)


## Trofeo dibujado (escala 1 = 22 px de ancho).
func trophy(c: Vector2, s: float, lit: bool) -> void:
	var g := GOLD if lit else Color("#a89040")
	var dk := GOLD_DK if lit else Color("#605030")
	var ink := Color("#202020")
	var R := func(x: float, y: float, w: float, h: float, col: Color):
		d.draw_rect(Rect2(c.x + x * s, c.y + y * s, w * s, h * s), col)
	R.call(-8, -9, 16, 3, ink)
	R.call(-7, -8, 14, 9, ink)
	R.call(-6, -8, 12, 8, g)
	R.call(2, -7, 2, 6, dk)
	R.call(-11, -7, 4, 1, ink)
	R.call(7, -7, 4, 1, ink)
	R.call(-11, -7, 1, 4, ink)
	R.call(10, -7, 1, 4, ink)
	R.call(-2, 0, 4, 4, ink)
	R.call(-5, 4, 10, 3, ink)
	R.call(-4, 5, 8, 1, g)
	if lit:   # brillito que pasa
		var ph := fmod(Clock.ms() / 900.0, 2.0)
		if ph < 1.0:
			R.call(-6 + ph * 10, -8, 2, 8, Color(1, 1, 1, 0.7))


## Inscripción con la grilla del Duelo Libre: tu mazo y de qué se trata a la izquierda,
## la temporada (con el logo de su Mundial) al medio, el premio y el botón a la derecha.
func _draw_entry(t) -> void:
	t._pb_bg([Color("#283878"), Color("#304088")])
	t._pb_title(8, "TOURNAMENT")
	var open_: bool = popup == ""
	var mine := my_decks()
	var r := RuleSet.from_season(season)
	var sid := season_id()
	# Tu mazo
	var dbox := Rect2(4, 20, 104, 42)
	if mine.is_empty():
		var inn: Rect2 = t._fd_box_sel(dbox, "YOUR DECK", open_ and row == 0)
		d._text_fit(Vector2(inn.position.x + 2, inn.position.y + 1), "No legal deck", HOT, inn.size.x - 4)
	else:
		t._fd_deck_cell(dbox, "YOUR DECK", str(mine[clampi(deck_i, 0, mine.size() - 1)]), r, open_ and row == 0, 0)
	# De qué se trata
	var e: Rect2 = t._pb_box(Rect2(4, 64, 104, 78), "ABOUT")
	var about := ["8 players face the", "season's top decks.", "Best of 3, single", "elimination.", "Win it all!"]
	for i in about.size():
		d._text(Vector2(e.position.x + 3, e.position.y + 1 + i * 10), about[i], d.C_TEXT)
	# La temporada, en vertical como el formato del Duelo Libre
	var sin_: Rect2 = t._fd_box_sel(Rect2(112, 20, 60, 122), "SEASON", open_ and row == 1)
	var cx := sin_.get_center().x
	var wn := str(RuleSet.SEASONS[season]["worlds"]).to_upper()
	d.imagenes._draw_tiny(Vector2(roundf(cx - wn.length() * 2.0), sin_.position.y + 2), wn, d.C_TEXT)
	var logo: Texture2D = d.fmt_menu._logo(str(int(sid.left(4)) + 1))
	var lb := Rect2(sin_.position.x + 1, sin_.position.y + 10, sin_.size.x - 2, sin_.size.y - 22)
	if logo != null:
		var sc := minf(lb.size.x / logo.get_width(), lb.size.y / logo.get_height())
		var sz := Vector2(logo.get_width(), logo.get_height()) * sc
		d.draw_texture_rect(logo, Rect2(lb.position + (lb.size - sz) / 2.0, sz), false)
	d.imagenes._draw_tiny(Vector2(roundf(cx - sid.length() * 2.0), sin_.end.y - 8), sid, d.C_DIM)
	# El premio
	var c: Rect2 = t._pb_box(Rect2(176, 20, 56, 74), "PRIZE")
	var pz := prize_of(sid)
	var isz := 44.0
	var ir := Rect2(floorf(c.get_center().x - isz / 2), c.position.y + 2, isz, isz)
	icon(ir, pz)
	var got := has_prize(pz)
	var lbl := "WON!" if got else "TO UNLOCK"
	d.imagenes._draw_tiny(Vector2(roundf(c.get_center().x - (lbl.length() * 4 - 1) / 2.0), ir.end.y + 3), lbl,
			Color("#388850") if got else d.C_DIM)
	# Empezar
	t._fd_start_button(Rect2(176, 98, 56, 44), open_ and row == 2, "START", not open_)
	if open_:
		d.raton.row(dbox, func(): row = 0)
		d.raton.row(Rect2(112, 20, 60, 122), func(): row = 1)
		d.raton.row(Rect2(176, 98, 56, 44), func(): row = 2)
	# Ventanas para elegir
	if popup == "deck":
		t._fd_deck_window(mine, r, "YOUR DECK")
	elif popup == "season":
		_season_window(t)
	var hint := "◀▶ move · Z select · X back" if open_ else "▲▼ choose · Z select · X back"
	_bar(hint)


## Lista de temporadas: a la izquierda los nombres, a la derecha el logo del Mundial elegido.
func _season_window(t) -> void:
	var win := Rect2(20, 28, d.W - 40, 96)
	t._fd_window(win, "SEASON")
	d.raton.modal()
	var lw := 110.0
	for i in RuleSet.SEASONS.size():
		var y = win.position.y + 17 + i * 13
		d.raton.row(Rect2(win.position.x + 4, y - 2, lw, 13), func(): d.popup_cursor = i)
		if i == d.popup_cursor:
			d.draw_rect(Rect2(win.position.x + 4, y - 2, lw, 13), Color("#f8f0a0"))
			t._pb_corners(Rect2(win.position.x + 4, y - 2, lw, 13))
		var won := has_prize(prize_of(season_id(i)))
		d._text(Vector2(win.position.x + 12, y), season_id(i), C_SEL_TXT if i == season else d.C_TEXT)
		if won:
			d.imagenes._draw_tiny(Vector2(win.position.x + 70, y + 2), "WON!", Color("#388850"))
	var side := Rect2(win.position.x + lw + 8, win.position.y + 15, win.end.x - 6 - (win.position.x + lw + 8), win.size.y - 20)
	var logo: Texture2D = d.fmt_menu._logo(str(int(season_id(d.popup_cursor).left(4)) + 1))
	if logo != null:
		var sc := minf(side.size.x / logo.get_width(), (side.size.y - 10) / logo.get_height())
		var sz := Vector2(logo.get_width(), logo.get_height()) * sc
		d.draw_texture_rect(logo, Rect2(side.position + Vector2((side.size.x - sz.x) / 2.0, 0), sz), false)
	var wn := str(RuleSet.SEASONS[d.popup_cursor]["worlds"]).to_upper()
	d.imagenes._draw_tiny(Vector2(roundf(side.get_center().x - wn.length() * 2.0), side.end.y - 6), wn, d.C_DIM)


func _name_of(who: int) -> String:
	if who == -1:
		return "You"
	return str(rival(who)["nombre"])


func _icon_of(who: int) -> String:
	if who == -1:
		return d.cuenta.avatar
	return str(rival(who).get("icono", ""))


## Cuadro estilo Domo de Batalla (Esmeralda): 4 a cada lado, la final en el centro.
const DOME_BG := Color("#d0f0d0")
const DOME_LINE := Color("#b8e0b8")
const DOME_BOX := Color("#78d888")
const DOME_BOX_HI := Color("#a8f0b0")
const DOME_EDGE := Color("#388048")
const DOME_PANEL := Color("#f0fff0")
const DOME_PATH := Color("#a0b0b0")
const DOME_WIN := Color("#f08830")


func _dome_ball(c: Vector2, lit: bool) -> void:
	var o := Color("#788888") if not lit else Color("#a04810")
	d.draw_rect(Rect2(c.x - 2, c.y - 4, 5, 9), o)
	d.draw_rect(Rect2(c.x - 4, c.y - 2, 9, 5), o)
	d.draw_rect(Rect2(c.x - 3, c.y - 3, 7, 7), o)
	d.draw_rect(Rect2(c.x - 2, c.y - 3, 5, 7), Color("#f8f8f8"))
	d.draw_rect(Rect2(c.x - 3, c.y - 2, 7, 5), Color("#f8f8f8"))
	if lit:
		d.draw_rect(Rect2(c.x - 2, c.y - 3, 5, 3), Color("#f86838"))
		d.draw_rect(Rect2(c.x - 3, c.y - 2, 7, 2), Color("#f86838"))
	d.draw_rect(Rect2(c.x - 3, c.y, 7, 1), o)
	d.draw_rect(Rect2(c.x - 1, c.y - 1, 3, 3), o)
	d.draw_rect(Rect2(c.x, c.y, 1, 1), Color("#f8f8f8"))


func _dome_banner(txt: String) -> void:
	var w: float = d._text_w(txt) + 24
	var x0: float = floorf((d.W - w) / 2.0)
	var dk := Color("#306848")
	# alas
	for sgn in [-1, 1]:
		var cx: float = x0 if sgn == -1 else x0 + w
		d.draw_colored_polygon(PackedVector2Array([Vector2(cx, 3), Vector2(cx + sgn * 22, 9), Vector2(cx, 16)]), dk)
		d.draw_colored_polygon(PackedVector2Array([Vector2(cx, 5), Vector2(cx + sgn * 17, 9), Vector2(cx, 14)]), Color("#88c898"))
	d.draw_rect(Rect2(x0, 1, w, 16), dk)
	d.draw_rect(Rect2(x0 + 1, 2, w - 2, 14), Color("#a0e0b0"))
	d.draw_rect(Rect2(x0 + 3, 4, w - 6, 10), Color("#e8f8e8"))
	d.draw_rect(Rect2(x0 + 3, 4, w - 6, 10).grow(0), Color(0, 0, 0, 0))
	d._text(Vector2(x0 + 12 + 1, 4), txt, Color("#88b898"))
	d._text(Vector2(x0 + 12, 3), txt, dk)


func _lost_early(who: int) -> bool:
	for rr in 3:
		if who in _field(rr) and run["winners"][rr].size() > 0 and not who in run["winners"][rr]:
			return true
	return false


func _draw_bracket(t) -> void:
	var cur: int = run["round"]
	var slots: Array = run["slots"]
	var playing: bool = run["status"] == "playing"
	var blink: bool = int(Clock.ms() / 300) % 2 == 0
	# fondo a rayas
	d.draw_rect(Rect2(0, 0, d.W, d.H), DOME_BG)
	for y in range(0, d.H, 4):
		d.draw_rect(Rect2(0, y, d.W, 1), DOME_LINE)
	# panel central con el trofeo de marca de agua
	var pan := Rect2(70, 20, 100, 123)
	d.draw_rect(pan.grow(1), Color("#a0d0a8"))
	d.draw_rect(pan, DOME_PANEL)
	# Marca de agua: el emblema de la Battle Frontier (si no está, el panel queda liso)
	var bf: Texture2D = d.pokedex._img("res://mundo/propios/torneo/battle_frontier_logo.png")
	if bf != null:
		var bs := 72.0
		d.draw_texture_rect(bf, Rect2(120 - bs / 2, 82 - bs / 2, bs, bs), false, Color(1, 1, 1, 0.22))
	_dome_banner("%s TOURNAMENT" % run["season"])
	# casilleros
	var opp: int = opponent() if playing else -99
	var ys: Array = []
	for i in 8:
		var left: bool = i < 4
		var k: int = i % 4
		var box := Rect2(0 if left else 172, 21 + k * 30, 68, 27)
		ys.append(box.get_center().y)
		var who: int = slots[i]
		var out := _lost_early(who)
		var fill := DOME_BOX
		if who == -1:
			fill = Color("#f8b060")
		elif out:
			fill = Color("#a8c0a8")
		if who == opp and blink:
			fill = Color("#f89878")
		d.draw_rect(box, DOME_EDGE)
		d.draw_rect(box.grow(-1), fill)
		d.draw_rect(Rect2(box.position.x + 1, box.position.y + 1, box.size.x - 2, 2), Color(1, 1, 1, 0.35))
		icon(Rect2(box.position.x + 4, box.position.y + 5, 17, 17), _icon_of(who))
		var tc: Color = Color("#607060") if out else Color("#203020")
		d._text_fit(Vector2(box.position.x + 24, box.position.y + 3), _name_of(who), tc, 42)
		var deck: String = run["deck"] if who == -1 else str(rival(who)["mazo"])
		d._text_fit(Vector2(box.position.x + 24, box.position.y + 14), deck, Color("#486850") if not out else Color("#809080"), 42)
	# líneas: el esqueleto completo; cada tramo se pinta naranja si ese jugador ganó el cruce
	var seg := func(x1: float, y1: float, x2: float, y2: float, col: Color):
		d.draw_rect(Rect2(minf(x1, x2), minf(y1, y2), absf(x2 - x1) + 2, absf(y2 - y1) + 2), col)
	var xs := [[74.0, 88.0, 103.0, 119.0], [164.0, 150.0, 135.0, 119.0]]   # entrada, cuartos, semi, final
	var lv_y: Array = [ys]
	for L in 2:
		var prev: Array = lv_y[L]
		var nx: Array = []
		for m in prev.size() / 2:
			nx.append(floorf((prev[2 * m] + prev[2 * m + 1]) / 2.0))
		lv_y.append(nx)
	var balls: Array = []
	for L in 3:
		var n: int = lv_y[L].size()
		for p in n:
			var who: int = slots[p] if L == 0 else (run["winners"][L - 1][p] if p < run["winners"][L - 1].size() else -99)
			var side: int = 0 if p < n / 2 else 1
			var y1: float = lv_y[L][p]
			var y2: float = lv_y[L + 1][p / 2] if L < 2 else y1
			var won: bool = who != -99 and who in run["winners"][L]
			var col := DOME_WIN if won else DOME_PATH
			if playing and L == cur and who != -99 and (who == -1 or who == opp):
				col = Color("#e83820") if blink else DOME_PATH
			var xa: float = xs[side][L]
			var xb: float = xs[side][L + 1]
			if L == 0:
				seg.call(68.0 if side == 0 else 170.0, y1, xa, y1, col)
			seg.call(xa, y1, xb, y1, col)
			seg.call(xb, y1, xb, y2, col)
			balls.append([Vector2(xa, y1), won])
	for bl in balls:
		_dome_ball(bl[0] + Vector2(1, 1), bl[1])
	# la final: bolita central y trofeo encima
	var champ: bool = run["status"] == "champion"
	var fy: float = lv_y[2][0]
	_dome_ball(Vector2(120, fy + 1), champ)
	icon(Rect2(110, fy - 34, 20, 20), prize_of(run["season"]))      # el premio sobre la final
	d._text(Vector2(120 - d._text_w("FINAL") / 2, fy + 6), "FINAL", Color("#407050"))
	# marcador de tu serie
	if playing:
		var sc: Array = run["score"]
		var st := "%d - %d" % [sc[0], sc[1]]
		d.draw_rect(Rect2(98, 126, 44, 13), DOME_EDGE)
		d.draw_rect(Rect2(99, 127, 42, 11), Color("#f8f8f8"))
		d._text(Vector2(120 - d._text_w(st) / 2, 127), st, Color("#e83820"))
	# abajo: jugar / retirarse
	if run["status"] == "playing":
		var o := opponent()
		var info := "%s vs %s" % [ROUND_NAMES[cur].capitalize(), _name_of(o)]
		d.draw_rect(Rect2(0, d.H - 15, d.W, 15), Color("#202028"))
		d._text_fit(Vector2(6, d.H - 13), info, Color("#f8f8f8"), 136)
		var labels := ["PLAY", "SURE?" if confirm_retire else "RETIRE"]
		for i in 2:
			var br := Rect2(146 + i * 47, d.H - 14, 44, 13)
			var on := row == i
			d.draw_rect(br, (HOT if i == 0 else Color("#707078")) if on else Color("#383848"))
			d._text(Vector2(br.get_center().x - d._text_w(labels[i]) / 2, br.position.y + 1), labels[i], Color("#f8f8f8"))
			d.raton.row(br, func(): row = i)
	# cartel de la ronda al entrar (baja y se va)
	var el := (Clock.ms() - t0) / 1000.0
	if run["status"] == "playing" and el < 1.6 and run["score"][0] + run["score"][1] == 0:
		var y := 60.0
		var x: float = d.W * (1.0 - clampf(el / 0.25, 0, 1)) if el < 1.2 else -d.W * clampf((el - 1.2) / 0.3, 0, 1)
		d.draw_rect(Rect2(x, y - 4, d.W, 26), Color("#202020"))
		d.draw_rect(Rect2(x, y - 2, d.W, 22), HOT)
		_big_center(x, y + 1, ROUND_NAMES[cur], Color("#f8f8f8"))


func _big_center(xoff: float, y: float, s: String, col: Color) -> void:
	var w: float = d._text_w(s) * 2
	var x := floorf(xoff + (d.W - w) / 2.0)
	for o in [Vector2(1, 1), Vector2(2, 2)]:
		d._text_big(Vector2(x, y) + o, s, Color("#202020"))
	d._text_big(Vector2(x, y), s, col)


func _draw_out(t) -> void:
	var el := (Clock.ms() - t0) / 1000.0
	d.draw_rect(Rect2(0, 0, d.W, d.H), Color(0, 0, 0, minf(0.55, el)))
	var sc := maxf(1.0, 3.0 - el * 6.0)       # el sello cae
	var c := Vector2(d.W / 2.0, 70)
	var tw: float = d._text_w("ELIMINATED")
	var w: float = tw * 2 + 16
	d._set_xf(Transform2D(-0.12, Vector2(sc, sc), 0, c))
	d.draw_rect(Rect2(-w / 2 - 2, -16, w + 4, 32), HOT)
	d.draw_rect(Rect2(-w / 2, -14, w, 28), Color("#f8f0e8"))
	d._set_xf(Transform2D(-0.12, Vector2(sc * 2, sc * 2), 0, c + Vector2(-tw * sc, -10 * sc).rotated(-0.12)))
	d._text(Vector2.ZERO, "ELIMINATED", HOT)
	d._reset_xf()
	if el > 0.7:
		d._text_center(104, "Better luck next time!", Color("#f8f8f8"))
	_bar("Z start over")


## Ficha VS estilo Domo de Batalla: barra roja con pokébola, dos mitades con plataformas y el VS al medio.
const VS_DARK := Color("#b03020")
const VS_RED := Color("#d84038")
const VS_ORANGE := Color("#f86838")
const VS_FRAME := Color("#f88848")
const VS_CREAM := Color("#f8f0c8")
const VS_SAND := Color("#e0d4b0")
const VS_GOLDBAR := Color("#f8a840")


func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	d.draw_colored_polygon(pts, col)


func _platform(c: Vector2) -> void:
	_ellipse(c, 32, 7, Color("#c8bc98"))
	_ellipse(c, 30, 6, VS_SAND)
	_ellipse(c, 18, 3.5, Color("#eee6cc"))
	d.draw_rect(Rect2(c.x - 8, c.y - 1, 16, 2), Color("#c8bc98"))


func _draw_vs(t) -> void:
	var el := (Clock.ms() - t0) / 1000.0
	var o := opponent()
	var rv: Dictionary = rival(o)
	var cur: int = run["round"]
	var k := 1.0 - pow(1.0 - clampf(el / 0.4, 0, 1), 3)          # entrada con freno
	var shake := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (2.0 if el > 0.45 and el < 0.65 else 0.0)
	# marco
	d.draw_rect(Rect2(0, 0, d.W, d.H), VS_DARK)
	d.draw_rect(Rect2(1, 1, d.W - 2, d.H - 2), VS_FRAME)
	d.draw_rect(Rect2(3, 3, d.W - 6, d.H - 6), Color("#f8c878"))
	# barra de arriba con la pokébola (baja)
	var ty := -30.0 * (1.0 - k)
	d.draw_rect(Rect2(5, 5 + ty, d.W - 10, 25), VS_DARK)
	d.draw_rect(Rect2(6, 6 + ty, d.W - 12, 23), VS_RED)
	d.draw_rect(Rect2(32, 8 + ty, d.W - 40, 19), VS_DARK)
	d.draw_rect(Rect2(33, 9 + ty, d.W - 42, 17), VS_RED)
	d.draw_rect(Rect2(33, 9 + ty, d.W - 42, 2), Color(1, 1, 1, 0.18))
	var pc := Vector2(19, 17.5 + ty)
	d.draw_circle(pc, 10, VS_DARK)
	d.draw_circle(pc, 9, Color("#f8e8d8"))
	d.draw_circle(pc, 7, VS_ORANGE)
	d.draw_rect(Rect2(pc.x - 7, pc.y - 0.5, 14, 2), Color("#f8e8d8"))
	d.draw_circle(pc, 3, Color("#f8e8d8"))
	d.draw_circle(pc, 1.6, VS_ORANGE)
	var game_n: int = run["score"][0] + run["score"][1] + 1
	d._text(Vector2(40, 12 + ty), "%s · GAME %d" % [ROUND_NAMES[cur], game_n], Color("#f8f8f8"))
	# escenario
	var st := Rect2(5, 33, d.W - 10, 89)
	d.draw_rect(st, VS_ORANGE)
	d.draw_rect(st.grow(-1), VS_CREAM)
	# las dos mitades entran desde los costados
	for side in 2:
		var sg: float = -1.0 if side == 0 else 1.0
		var off := sg * 120.0 * (1.0 - k)
		var who: int = -1 if side == 0 else o
		var nm: String = _name_of(who)
		var dk: String = str(run["deck"]) if side == 0 else str(rv["mazo"])
		# escalones de luz cerca del centro
		for i in 3:
			var yy := 62.0 + i * 22
			var sx := 82.0 if side == 0 else 124.0
			for j in 3:
				d.draw_rect(Rect2(sx + off + j * 2, yy + j * 2, 34 - j * 4, 1), Color("#e8dcb8"))
		# cartel rojo inclinado con el nombre
		var poly: PackedVector2Array
		if side == 0:
			poly = PackedVector2Array([Vector2(6, 34), Vector2(90, 34), Vector2(82, 52), Vector2(6, 52)])
		else:
			poly = PackedVector2Array([Vector2(150, 34), Vector2(234, 34), Vector2(234, 52), Vector2(158, 52)])
		for i in poly.size():
			poly[i].x += off
		d.draw_colored_polygon(poly, VS_ORANGE)
		var nx: float = (10.0 if side == 0 else 230.0 - minf(d._text_w(nm), 72.0)) + off
		d._text_fit(Vector2(nx + 1, 39), nm, VS_DARK, 72)
		d._text_fit(Vector2(nx, 38), nm, Color("#f8f8f8"), 72)
		var dx: float = (10.0 if side == 0 else 230.0 - minf(d._text_w(dk), 100.0)) + off
		d._text_fit(Vector2(dx, 54), dk, Color("#906848"), 100)
		# plataforma y el ícono parado encima
		var pcx: float = (46.0 if side == 0 else 194.0) + off
		_platform(Vector2(pcx, 112))
		icon(Rect2(pcx - 18, 70, 36, 36), _icon_of(who))
	# divisor del medio
	d.draw_rect(Rect2(118, 34, 4, 87), VS_FRAME)
	d.draw_rect(Rect2(119, 34, 1, 87), Color("#f8c878"))
	# VS: aparece grande y se asienta con temblor
	if el > 0.4:
		var sc := 1.0 + maxf(0.0, 0.25 - (el - 0.4)) * 4.0
		var vc := Vector2(120, 80) + shake
		d._set_xf(Transform2D(0, Vector2(sc, sc), 0, vc))
		d.draw_rect(Rect2(-15, -14, 30, 28), VS_DARK)
		d.draw_rect(Rect2(-14, -13, 28, 26), VS_ORANGE)
		d.draw_rect(Rect2(-14, -13, 28, 3), Color("#f89868"))
		d._reset_xf()
		d._set_xf(Transform2D(0, Vector2(sc * 2, sc * 2), 0, vc - Vector2(d._text_w("VS") * sc, 6 * sc)))
		d._text(Vector2(0.5, 0.5), "VS", VS_DARK)
		d._text(Vector2.ZERO, "VS", Color("#f8e040"))
		d._reset_xf()
	# barra de abajo: torneo y marcador de la serie
	var bb := Rect2(5, 125, d.W - 10, 30)
	d.draw_rect(bb, VS_ORANGE)
	d.draw_rect(bb.grow(-1), VS_GOLDBAR)
	var sc2: Array = run["score"]
	d._text(Vector2(11, 128), "%s TOURNAMENT" % run["season"], VS_DARK)
	d._text(Vector2(11, 139), "Series  You %d - %d %s" % [sc2[0], sc2[1], _name_of(o)], Color("#783018"))
	d._text(Vector2(bb.end.x - 6 - d._text_w("Z skip"), 139), "Z skip", Color("#783018"))
	d.draw_rect(Rect2(10, 150, d.W - 20, 2), VS_DARK)
	for x in [10, 15, 20, d.W - 25, d.W - 20, d.W - 15]:
		d.draw_rect(Rect2(x, 150, 3, 2), VS_GOLDBAR)


func _make_confetti() -> void:
	_confetti.clear()
	var cols := [GOLD, HOT, Color("#3870d8"), Color("#58d068"), Color("#f8f8f8"), Color("#9868d8")]
	for i in 70:
		_confetti.append([randf() * 240.0, -randf() * 160.0, randf_range(20, 45), randf() * TAU, cols[i % cols.size()]])


const CH_SIDE := Color("#dcdc68")
const CH_MID := Color("#eeeea8")
const CH_EDGE := Color("#e4e488")
const CH_INK := Color("#485018")


## Baile: va del 1 al 3 y vuelve pasando siempre por el 2, dos veces, y cierra con el 4.
const BELL_LOOP := [1, 2, 3, 2, 1, 2, 3, 2, 1, 4, 4]

## Un Bellossom bailando con los pies en p; flip lo da vuelta (el de la derecha baila en espejo).
func _bellossom(p: Vector2, el: float, flip: bool) -> void:
	var f: int = BELL_LOOP[int(el / 0.18) % BELL_LOOP.size()]
	var tex: Texture2D = d.pokedex._img("res://mundo/propios/torneo/bellossom%d.png" % f)
	if tex == null:
		return
	var w: float = tex.get_width()
	var pos := Vector2(p.x - w / 2.0, p.y - tex.get_height()).floor()
	if flip:
		d._set_xf(Transform2D(0, Vector2(-1, 1), 0, Vector2(pos.x + w, pos.y)))
		d.draw_texture(tex, Vector2.ZERO)
		d._reset_xf()
	else:
		d.draw_texture(tex, pos)


func _draw_champion(t) -> void:
	var el := (Clock.ms() - t0) / 1000.0
	# fondo: costados verdes y franja clara al medio con bordes punteados
	d.draw_rect(Rect2(0, 0, d.W, d.H), CH_SIDE)
	d.draw_rect(Rect2(38, 0, 164, d.H), CH_MID)
	for y in range(0, d.H, 4):
		d.draw_rect(Rect2(38, y, 2, 2), CH_EDGE)
		d.draw_rect(Rect2(200, y + 2, 2, 2), CH_EDGE)
	# confeti
	for cf in _confetti:
		var cy: float = cf[1] + el * float(cf[2])
		var cyw := fmod(cy + 20.0, 200.0) - 20.0
		var cx: float = cf[0] + sin(el * 2.0 + float(cf[3])) * 6.0
		var flip := absf(sin(el * 5.0 + float(cf[3])))
		d.draw_rect(Rect2(cx, cyw, 3.0 * flip + 1, 2), cf[4])
	# el premio, quieto
	var ir := Rect2(d.W / 2.0 - 22, 20, 44, 44)
	icon(ir, prize_of(run["season"]))
	# dos Bellossom bailando a los costados
	_bellossom(Vector2(66, 66), el, false)
	_bellossom(Vector2(174, 66), el, true)
	# CHAMPION! quieto
	var word := "CHAMPION!"
	var wx := floorf((d.W - d._text_w(word) * 2) / 2.0)
	d._text_big(Vector2(wx, 76), word, CH_INK)
	var lines := ["You won the %s tournament!" % run["season"]]
	if run.get("new_prize", false):
		lines.append("New icon unlocked!")
	var fs := str(run["scores"].get("2:0", ""))
	lines.append("Final: You %s %s" % [fs, _name_of(_final_rival())])
	for i in lines.size():
		var y := 104 + i * 11
		d._text_center(y, lines[i], Color("#b03020") if i == 1 and run.get("new_prize", false) else CH_INK)
	_bar("Z continue")


func _final_rival() -> int:
	var f := _field(2)
	for who in f:
		if who != -1:
			return who
	return -2
