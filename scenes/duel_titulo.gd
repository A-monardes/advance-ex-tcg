extends RefCounted
## Pantalla de título, menú principal y armado del duelo libre
## (Sacado de scenes/duel.gd: `d` es la pantalla de duelo; lo que sigue viviendo ahí se escribe d.algo.)

var d       # la pantalla de duelo (duel.gd)


func _init(duel) -> void:
	d = duel


func _title_input(k: int, accept: bool) -> void:
	var n: int = d.deck_names().size()
	d.my_deck = clampi(d.my_deck, 0, n - 1)
	d.opp_deck = clampi(d.opp_deck, 0, n - 1)
	d.title_msg = ""
	if d.title_view == "options":
		# Opciones: Animación, Efectos, Música y Mesa (las mismas de la pausa)
		if win_busy():
			return
		match k:
			KEY_UP, KEY_DOWN:
				d.opt_cursor = (d.opt_cursor + (1 if k == KEY_DOWN else OPT_ROWS - 1)) % OPT_ROWS
				d.snd.play("move")
			KEY_LEFT, KEY_RIGHT:
				if d.opt_cursor < 6:
					d.paneles._pause_change(d.opt_cursor + 1, 1 if k == KEY_RIGHT else -1)
					d.snd.play("ok")
			KEY_X, KEY_ESCAPE, KEY_BACKSPACE:
				win_close(func(): d.title_view = "")
				d.snd.play("back")
				return
		if accept:
			if d.opt_cursor == 6:         # Card art: bajar el arte de todas las cartas
				d.arte.download_all()
			elif d.opt_cursor == 7:       # Report a bug
				d.snd.play("ok")
				report_msg = ""
				d._go(func(): d.title_view = "report", "blinds")
				return
			elif d.opt_cursor == 8:       # Credits
				d.snd.play("ok")
				credits_scroll = 0
				d._go(func(): d.title_view = "credits", "blinds")
				return
			else:
				d.paneles._pause_change(d.opt_cursor + 1, 1)
			d.snd.play("ok")
		return
	if d.title_view in ["report", "credits"]:
		if k in [KEY_X, KEY_ESCAPE, KEY_BACKSPACE]:
			d.snd.play("back")
			d._go(func():
				d.title_view = "options"
				_win_t0 = -9.0
				_win_closing = false, "blinds")
		elif d.title_view == "report" and accept:
			d.snd.play("ok")
			send_report()
		elif d.title_view == "credits" and k in [KEY_UP, KEY_DOWN]:
			credits_scroll = clampi(credits_scroll + (1 if k == KEY_DOWN else -1), 0, maxi(0, _credit_lines().size() - CREDITS_ROWS))
		return
	if d.title_view == "duel":
		_duel_setup_input(k, accept, n)
		return
	if d.title_view == "tutorial":
		_tutorial_input(k, accept)
		return
	if d.title_view == "online":
		return       # la maneja online.input (necesita el evento entero para escribir)
	if d.title_view == "duel_menu":
		_duel_menu_input(k, accept)
		return
	if d.title_view == "ladder":
		d.ladder.input(k, accept)
		return
	if k in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		var to := _mm_move(d.title_row, k)
		if to != d.title_row:
			d.title_row = to
			d.snd.play("move")
	if not accept:
		return
	match d.TITLE_ITEMS[d.title_row]:
		"Campaign":
			if not d.CAMPAIGN_ON:
				d.snd.play("error")
				return
			d.snd.play("ok")
			d._go(func():
				d.mode = "campaign"
				d.campaign.open())
		"Tutorial":
			if d.tutorial.lessons.is_empty():
				d.snd.play("error")
				return
			d.snd.play("ok")
			d._go(func(): d.title_view = "tutorial", "blinds")
		"Options":
			d.snd.play("ok")
			d.opt_cursor = 0
			d.title_view = "options"
			win_open()
		"Edit decks":
			d.snd.play("ok")
			d._go(func():
				d.mode = "editor"
				d.editor.open())
		"Pokédex & Glossary":
			d.snd.play("ok")
			d._go(func(): d.pokedex.open_list(), "dex")
		"Duel":
			d.snd.play("ok")
			d._go(func(): d.title_view = "duel_menu", "blinds")
		"Account":
			d.snd.play("ok")
			d._go(func():
				d.title_view = "account"
				d.cuenta.open(), "blinds")


## Submenú DUEL: ladder, duelo online con código y, en la tercera columna partida en dos, el
## torneo contra la máquina (arriba) y el duelo libre (abajo). duel_row: 0 ladder · 1 online ·
## 2 duelo libre · 3 torneo.
const DUEL_MENU := [
	["LADDER", "Ranked/Random", "ladder"],
	["ONLINE", "Duel a friend", "online"],
	["FREE DUEL", "Play vs CPU", "duel"],
	["TOURNAMENT", "vs CPU", "torneo"],
]
const DUEL_MENU_COLS := [Color("#7848b8"), Color("#3870d8"), Color("#38b048"), Color("#d89000")]
const DM_HALF := 54.0           # alto de cada mitad de la tercera columna


func _duel_menu_input(k: int, accept: bool) -> void:
	match k:
		KEY_LEFT, KEY_RIGHT:
			var col := mini(d.duel_row, 2)
			col = (col + (1 if k == KEY_RIGHT else 2)) % 3
			d.duel_row = (_dm_sub if col == 2 else col)
			d.snd.play("move")
		KEY_UP, KEY_DOWN:
			if d.duel_row >= 2:       # la columna partida: torneo arriba, duelo libre abajo
				d.duel_row = 3 if k == KEY_UP else 2
				_dm_sub = d.duel_row
				d.snd.play("move")
		KEY_X, KEY_ESCAPE, KEY_BACKSPACE:
			d._go(func(): d.title_view = "", "blinds")
			d.snd.play("back")
	if not accept:
		return
	if d.duel_row in DM_SOON:
		d.snd.play("error")
		return
	d.snd.play("ok")
	d.free_popup = ""
	match DUEL_MENU[d.duel_row][2]:
		"duel":
			d.free_cell = 5                   # el cursor arranca en "Start duel!"
			d._go(func(): d.title_view = "duel", "blinds")
		"online":
			d._go(func():
				d.title_view = "online"
				d.online.open(), "blinds")
		"ladder":
			d._go(func():
				d.title_view = "ladder"
				d.ladder.open(), "blinds")
		"torneo":
			d._go(func():
				d.title_view = "torneo"
				d.torneo.open(), "blinds")


## Tres columnas con una imagen cada una (mundo/propios/menu_duelo/ladder|online|libre.png,
## 72x112, del usuario) y una placa abajo con el nombre. La elegida va a color, más alta y con
## las esquinas rojas; las otras, apagadas. Sin imagen, la columna va con su color y un dibujito.
const DM_W := 72.0
const DM_H := 112.0
const DM_X := [8.0, 84.0, 160.0]
const DM_FILES := ["ladder", "online", "libre", "torneo"]     # torneo: 72x32 (va arriba de la placa)
const DM_SOON := [0]        # columnas que todavía no se pueden usar (el ladder)
var _dm_sub := 2            # en la columna partida, la última elegida (2 libre · 3 torneo)
var _dm_tex := {}       # i -> [a color, apagada] (o [] si no hay imagen)


func _dm_art(i: int) -> Array:
	if not _dm_tex.has(i):
		_dm_tex[i] = []
		var img := ImgLoad.load("res://mundo/propios/menu_duelo/%s.png" % DM_FILES[i])
		if img != null:
			img.convert(Image.FORMAT_RGBA8)
			var dim: Image = img.duplicate()
			for y in dim.get_height():
				for x in dim.get_width():
					var c := dim.get_pixel(x, y)
					var g := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
					dim.set_pixel(x, y, Color(lerpf(g, c.r, 0.35), lerpf(g, c.g, 0.35), lerpf(g, c.b, 0.35)) * 0.55)
			var tex := [ImageTexture.create_from_image(img), ImageTexture.create_from_image(dim)]
			if i in DM_SOON:     # todavía no está: en blanco y negro (elegida, un poco más clara)
				var gray: Image = img.duplicate()
				var gdim: Image = img.duplicate()
				for y in gray.get_height():
					for x in gray.get_width():
						var c := gray.get_pixel(x, y)
						var g := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
						gray.set_pixel(x, y, Color(g, g, g) * 0.9)
						gdim.set_pixel(x, y, Color(g, g, g) * 0.5)
				tex = [ImageTexture.create_from_image(gray), ImageTexture.create_from_image(gdim)]
			_dm_tex[i] = tex
	return _dm_tex[i]


func _draw_duel_menu() -> void:
	_pb_bg([Color("#283878"), Color("#304088")])
	_pb_title(8, "DUEL")
	for i in 2:
		var sel: bool = i == d.duel_row
		var r := Rect2(DM_X[i], 22.0 if sel else 26.0, DM_W, DM_H)
		d.raton.row(Rect2(DM_X[i], 22.0, DM_W, DM_H + 4), func(): d.duel_row = i)
		_dm_cell(i, r, sel, Rect2())
	# La tercera columna partida: el torneo arriba y el duelo libre abajo, mitad de alto cada uno
	for i in [3, 2]:
		var sel: bool = i == d.duel_row
		var r := Rect2(DM_X[2], 26.0 if i == 3 else 26.0 + DM_HALF + 4, DM_W, DM_HALF)
		if sel:
			r.position.y -= 2
		d.raton.row(Rect2(DM_X[2], r.position.y, DM_W, DM_HALF + 2), func():
			d.duel_row = i
			_dm_sub = i)
		# el duelo libre usa su imagen de siempre (72x112) recortada; el torneo, la suya de 72x32
		_dm_cell(i, r, sel, Rect2(0, 20, DM_W, DM_HALF - 22) if i == 2 else Rect2(0, 0, DM_W, DM_HALF - 22))


## Una opción del menú DUEL: imagen (o color con dibujito), placa con el nombre y, elegida,
## a color con las esquinas rojas. `src`: la parte de la imagen que se ve (vacío: toda).
func _dm_cell(i: int, r: Rect2, sel: bool, src: Rect2) -> void:
	var col: Color = DUEL_MENU_COLS[i] if not i in DM_SOON else Color("#707078")
	d.draw_rect(r.grow(2), PB_INK)
	d.draw_rect(r.grow(1), col if sel else Color("#3c3c50"))
	var tex := _dm_art(i)
	if tex.is_empty():
		_pb_bg([col.lightened(0.15), col] if sel else [col.darkened(0.45), col.darkened(0.55)], r)
		if i == 3:
			d.torneo.trophy(Vector2(r.get_center().x, r.position.y + 15), 1.0, sel)
		else:
			_duel_menu_icon(r.get_center() - Vector2(0, 12 if r.size.y > 80 else 10), i, sel)
	elif src.size == Vector2.ZERO:
		d.draw_texture(tex[0 if sel else 1], r.position)
	else:
		var tsz: Vector2 = tex[0].get_size()
		var sp := src.position if tsz.y > src.size.y else Vector2.ZERO     # imagen ya del alto de la celda: entera
		var s := Rect2(sp, Vector2(minf(src.size.x, tsz.x), minf(src.size.y, tsz.y - sp.y)))
		d.draw_texture_rect_region(tex[0 if sel else 1], Rect2(r.position, s.size), s)
	# Placa con el nombre y una línea corta
	var py := r.end.y - 22
	d.draw_rect(Rect2(r.position.x, py, DM_W, 22), Color("#f8f8f8") if sel else Color("#b0b0b8"))
	d.draw_rect(Rect2(r.position.x, py, DM_W, 2), col if sel else Color("#60606e"))
	var t: String = DUEL_MENU[i][0]
	var sub: String = DUEL_MENU[i][1]
	d._text(Vector2(roundf(r.get_center().x - d._text_w(t) / 2.0), py + 1), t, PB_INK if sel else Color("#585860"))
	d._text_fit(Vector2(roundf(r.get_center().x - minf(d._text_w(sub), DM_W - 4) / 2.0), py + 11), sub,
			Color("#707080") if sel else Color("#787880"), DM_W - 4)
	if sel:
		_pb_corners(r.grow(1))
	if i in DM_SOON:       # cartel de "COMING SOON" cruzado
		var cy := r.position.y + 44
		d.draw_rect(Rect2(r.position.x, cy, DM_W, 13), Color("#202020"))
		d.draw_rect(Rect2(r.position.x, cy + 1, DM_W, 11), Color("#f8d800") if sel else Color("#a89020"))
		var cs := "COMING SOON"
		d.imagenes._draw_tiny(Vector2(roundf(r.get_center().x - cs.length() * 2.0), cy + 4), cs, Color("#202020"))


## El dibujito de cada opción: una Poké Ball (ladder), dos que se enfrentan (online) y una
## pantallita de consola (contra la máquina).
func _duel_menu_icon(c: Vector2, i: int, sel: bool) -> void:
	var lit := Color.WHITE if sel else Color("#d0d0d0")
	match i:
		0:
			_mini_ball(c, 9.0, Color("#e83030") if sel else Color("#a04040"), lit)
		1:
			_mini_ball(c + Vector2(-5, -4), 6.0, Color("#e83030") if sel else Color("#a04040"), lit)
			_mini_ball(c + Vector2(5, 4), 6.0, Color("#3870d8") if sel else Color("#405890"), lit)
		2:
			var sr := Rect2(c - Vector2(10, 8), Vector2(20, 14))
			d.draw_rect(sr.grow(1), PB_INK)
			d.draw_rect(sr, Color("#a8c068") if sel else Color("#889868"))
			d.draw_rect(Rect2(sr.position.x + 3, sr.position.y + 4, 4, 4), PB_INK)
			d.draw_rect(Rect2(sr.end.x - 7, sr.position.y + 4, 4, 4), PB_INK)
			d.draw_rect(Rect2(c.x - 6, sr.end.y + 2, 12, 3), PB_INK)


func _mini_ball(c: Vector2, rad: float, top: Color, bottom: Color) -> void:
	d.draw_circle(c, rad + 1, PB_INK)
	d.draw_circle(c, rad, bottom)
	var pts := PackedVector2Array()
	for a in 13:
		pts.append(c + Vector2(cos(PI + a * PI / 12.0), sin(PI + a * PI / 12.0)) * rad)
	d.draw_colored_polygon(pts, top)
	d.draw_rect(Rect2(c.x - rad, c.y - 1, rad * 2, 2), PB_INK)
	d.draw_circle(c, maxf(2.0, rad * 0.35), PB_INK)
	d.draw_circle(c, maxf(1.0, rad * 0.35 - 1), Color.WHITE)


## Armado del duelo libre: una grilla de casillas (mazo propio, rival, dificultad, formato,
## tipo de batalla y empezar). Z abre la ventana de cada una; X cierra la ventana o vuelve.
##   casillas: 0 tu mazo · 1 rival · 2 dificultad · 3 formato · 4 batalla · 5 empezar
const FREE_KEYS := [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]
const FD_LIST_ROWS := 6     # renglones de la lista de mazos (abajo va la descripción entera)

func _duel_setup_input(k: int, accept: bool, n: int) -> void:
	if d.free_popup != "":
		_free_popup_input(k, accept, n)
		return
	if k in FREE_KEYS:
		var to: int = d.FREE_MOVES[d.free_cell][FREE_KEYS.find(k)]
		if to != d.free_cell:
			d.free_cell = to
			d.snd.play("move")
		return
	if k in [KEY_X, KEY_ESCAPE, KEY_BACKSPACE]:
		d._go(func(): d.title_view = "duel_menu", "blinds")
		d.snd.play("back")
		return
	if not accept:
		return
	match d.free_cell:
		0, 1:
			d.free_popup = "deck_me" if d.free_cell == 0 else "deck_opp"
			d.popup_cursor = d.my_deck if d.free_cell == 0 else d.opp_deck
			d.popup_scroll = clampi(d.popup_cursor - FD_LIST_ROWS / 2, 0, maxi(0, n - FD_LIST_ROWS))
			d.snd.play("ok")
		2:
			d.free_popup = "diff"
			d.popup_cursor = d.ai_level - 1
			d.snd.play("ok")
		3:
			d.snd.play("ok")
			d.fmt_menu.open("duel")
		4:
			d.free_popup = "battle"
			d.popup_cursor = 1 if d.doubles_mode else 0
			d.snd.play("ok")
		5:
			_free_start()


func _free_popup_input(k: int, accept: bool, n: int) -> void:
	if k in [KEY_X, KEY_ESCAPE, KEY_BACKSPACE]:
		# Desde la lista de cartas se vuelve a la de mazos; desde las otras, a la pantalla
		d.free_popup = _dv.get("from", "") if d.free_popup == "deck_cards" else ""
		d.snd.play("back")
		return
	match d.free_popup:
		"deck_cards":
			_deck_cards_input(k, accept)
		"deck_me", "deck_opp":
			if k == KEY_C:
				_open_deck_cards(d.deck_names()[d.popup_cursor])
				return
			if k == KEY_UP or k == KEY_DOWN:
				d.popup_cursor = (d.popup_cursor + (1 if k == KEY_DOWN else -1) + n) % n
				d.popup_scroll = clampi(d.popup_scroll, d.popup_cursor - FD_LIST_ROWS + 1, d.popup_cursor)
				d.snd.play("move")
			if accept:
				if d.free_popup == "deck_me":
					d.my_deck = d.popup_cursor
				else:
					d.opp_deck = d.popup_cursor
				d.free_popup = ""
				d.snd.play("ok")
		"diff":
			if k == KEY_UP or k == KEY_DOWN:
				d.popup_cursor = (d.popup_cursor + (1 if k == KEY_DOWN else -1) + 5) % 5
				d.snd.play("move")
			if accept:
				d.ai_level = d.popup_cursor + 1
				d._save_settings()
				d.free_popup = ""
				d.snd.play("ok")
		"battle":
			if k == KEY_LEFT or k == KEY_RIGHT:
				d.popup_cursor = 1 - d.popup_cursor
				d.snd.play("move")
			if accept:
				d.doubles_mode = d.popup_cursor == 1
				d.free_popup = ""
				d.snd.play("ok")


func _free_start() -> void:
	var names: Array = d.deck_names()
	var fmt_rules = d.format_rules()
	for pair in [[d.my_deck, "Your deck"], [d.opp_deck, "The opponent's deck"]]:
		var errs = Game.validate_deck(Decks.get_deck(names[pair[0]]), fmt_rules)
		if not errs.is_empty():
			d.title_msg = "%s is not valid: %s" % [pair[1], errs[0]]
			d.snd.play("error")
			return
	d.snd.play("ok")
	d.campaign_rival = ""
	d._go(func():
		d._start_duel()
		d._start_entry("CPU", str(names[d.opp_deck])), "battle" if d.animations_on else "bands")


## La carta que representa al mazo: su Pokémon más fuerte (ex y Fase 2 primero).
func _deck_cover(deck_name: String) -> String:
	var best := ""
	var best_v := -1.0
	for id in Decks.get_deck(deck_name):
		if not CardDB.is_pokemon(id):
			continue
		var v := (10.0 if CardDB.is_ex(id) else 0.0) + CardDB.stage(id) * 3.0 + CardDB.hp(id) / 100.0
		if v > best_v:
			best_v = v
			best = id
	return best


const C_FD_SEL := Color("#c03028")
const C_FD_ME := Color("#d0dcf4")       # tu mazo / dobles
const C_FD_OPP := Color("#f4d4cc")      # el rival / simples
const C_FD_LINE := Color("#b8c0d0")


func _draw_duel_setup() -> void:
	var names: Array = d.deck_names()
	var r = d.format_rules()
	d.my_deck = clampi(d.my_deck, 0, names.size() - 1)
	d.opp_deck = clampi(d.opp_deck, 0, names.size() - 1)
	# Estilo de la elección de mesa de Pokémon Pinball: rayas verdes, barra de título y cajas
	_pb_bg(PB_GREEN)
	_pb_title(8, "FREE DUEL")
	var open: bool = d.free_popup == ""
	# Izquierda: los dos mazos (nombre, si es legal en el formato y su carta) y la dificultad
	for i in 2:
		_fd_deck_cell(Rect2(4, FD_TOP + i * 44, FD_X1 - 4, 42), "YOUR DECK" if i == 0 else "OPPONENT",
				names[d.my_deck if i == 0 else d.opp_deck], r, open and d.free_cell == i, i)
	var din := _fd_box_sel(Rect2(4, FD_TOP + 88, FD_X1 - 4, FD_BOT - FD_TOP - 88), "DIFFICULTY", open and d.free_cell == 2)
	var lv = "%d · %s" % [d.ai_level, SimpleAI.LEVEL_NAMES[d.ai_level - 1]]
	d._text(Vector2(din.get_center().x - d._text_w(lv) / 2.0, din.position.y + 3), lv, d.C_TEXT)
	_fd_format_cell(r, open and d.free_cell == 3)
	_fd_battle_cell(open and d.free_cell == 4)
	_fd_start_button(_fd_button_rect(), open and d.free_cell == 5, "START", not open)
	if open:
		for c in FD_CELLS:
			d.raton.row(FD_CELLS[c], func(): d.free_cell = c)
	match d.free_popup:
		"deck_me", "deck_opp":
			_fd_deck_window(names, r)
		"deck_cards":
			_fd_deck_window(names, r)
			_draw_deck_cards()
		"diff":
			_fd_diff_window()
		"battle":
			_fd_battle_window()


## La grilla de las pantallas de duelo (libre, online y ladder): columna de la izquierda hasta
## FD_X1, el formato hasta FD_X2 y a la derecha la batalla y el botón grande.
const FD_X1 := 108.0
const FD_X2 := 172.0
const FD_TOP := 20.0
const FD_BOT := 142.0


## Dónde está cada casilla de la grilla (para el mouse): 0-2 la columna de la izquierda
## (dos de 42 y la de abajo), 3 el formato, 4 la batalla y 5 el botón.
const FD_CELLS := {
	0: Rect2(4, 20, 104, 42), 1: Rect2(4, 64, 104, 42), 2: Rect2(4, 108, 104, 34),
	3: Rect2(112, 20, 60, 122), 4: Rect2(176, 20, 56, 72), 5: Rect2(176, 98, 56, 44),
}


func _fd_button_rect() -> Rect2:
	return Rect2(FD_X2 + 4, FD_TOP + 78, d.W - FD_X2 - 8, FD_BOT - FD_TOP - 78)


## Casilla de un mazo: nombre, si es legal en el formato y su carta (key: para la imagen).
func _fd_deck_cell(box: Rect2, header: String, nm: String, r: RuleSet, sel: bool, tint: int) -> void:
	var inn := _fd_box_sel(box, header, sel)
	d.draw_rect(inn, Color(C_FD_ME if tint == 0 else C_FD_OPP, 0.55))     # tu mazo en azul, el rival en rojo
	d._text_fit(Vector2(inn.position.x + 2, inn.position.y + 1), ("★ " if Decks.is_user(nm) else "") + nm, d.C_TEXT, 62)
	var legal = d._deck_legal(nm, r)
	d.imagenes._draw_tiny(Vector2(inn.position.x + 2, inn.end.y - 7), "LEGAL TO USE" if legal else "NOT LEGAL HERE",
			Color("#388850") if legal else d.C_HP_LOW)
	var cover := _deck_cover(nm)
	var ir := Rect2(inn.end.x - 27, inn.position.y + 1, 26, 26)
	d.draw_rect(ir.grow(1), d.C_INK)
	if cover != "":
		d.imagenes._draw_card_image_lazy("fd_%d" % tint, ir, cover)


## Columna del medio: el formato (con el logo del Mundial o el rango de sets del Custom).
func _fd_format_cell(r: RuleSet, sel: bool, note: String = "") -> void:
	var fin := _fd_box_sel(Rect2(FD_X1 + 4, FD_TOP, FD_X2 - FD_X1 - 4, FD_BOT - FD_TOP), "FORMAT", sel)
	var fcx := fin.get_center().x
	var fname: String = str(RuleSet.SEASONS[d.season_idx]["worlds"]).to_upper() if d.format_upto < 0 \
			else "CUSTOM " + str(RuleSet.SEASONS[d.season_idx]["id"])
	d.imagenes._draw_tiny(Vector2(roundf(fcx - fname.length() * 2.0), fin.position.y + 2), fname, d.C_TEXT)
	var year = str(RuleSet.SEASONS[d.season_idx]["worlds"]).right(4)
	var logo: Texture2D = d.fmt_menu._logo(year)
	var lb = Rect2(fin.position.x + 1, fin.position.y + 10, fin.size.x - 2, fin.size.y - 22 - (8 if note != "" else 0))
	# Abajo, chiquito: con cuántos sets se juega (los POP aparte; las promos no cuentan)
	var ls: Array = r.legal_sets.filter(func(c): return not str(c).begins_with("np") and c != "jpx")
	var n_pop := ls.filter(func(c): return str(c).begins_with("pop")).size()
	var cnt = "%d SETS" % (ls.size() - n_pop) + (" + %d POP" % n_pop if n_pop > 0 else "") + (" + JP" if r.jp_exclusive else "")
	d.imagenes._draw_tiny(Vector2(roundf(fcx - cnt.length() * 2.0), fin.end.y - 8), cnt, d.C_DIM)
	if note != "":     # p. ej. cuándo cierra la temporada del ladder
		d.imagenes._draw_tiny(Vector2(roundf(fcx - note.length() * 2.0), fin.end.y - 16), note, C_FD_SEL)
	if d.format_upto >= 0:
		# Custom: del set más viejo (arriba) al último que entra (abajo), con una flecha
		var rng := _fd_set_range()
		var hb = (lb.size.y - 10) / 2.0
		_fd_set_logo(Rect2(lb.position, Vector2(lb.size.x, hb)), rng[0])
		var ay = lb.position.y + hb + 1
		var ax = lb.get_center().x
		d.draw_colored_polygon(PackedVector2Array([Vector2(ax - 4, ay + 1), Vector2(ax + 4, ay + 1), Vector2(ax, ay + 7)]), C_FD_SEL)
		_fd_set_logo(Rect2(lb.position + Vector2(0, hb + 10), Vector2(lb.size.x, hb)), rng[1])
	elif logo != null:
		var sc = minf(lb.size.x / logo.get_width(), lb.size.y / logo.get_height())
		var sz = Vector2(logo.get_width(), logo.get_height()) * sc
		d.draw_texture_rect(logo, Rect2(lb.position + (lb.size - sz) / 2.0, sz), false)
	else:
		d._text(Vector2(fcx - d._text_w(year) / 2.0, lb.get_center().y - 5), year, d.C_TEXT)


## Arriba a la derecha: tipo de batalla, con su dibujo.
func _fd_battle_cell(sel: bool) -> void:
	var bin := _fd_box_sel(Rect2(FD_X2 + 4, FD_TOP, d.W - FD_X2 - 8, 72), "BATTLE", sel)
	d.draw_rect(bin, Color(C_FD_ME if d.doubles_mode else C_FD_OPP, 0.55))     # simples rojo, dobles azul
	var bt = "Doubles" if d.doubles_mode else "Singles"
	d._text(Vector2(bin.get_center().x - d._text_w(bt) / 2.0, bin.position.y + 1), bt, d.C_TEXT)
	_fd_battle_icon(Vector2(bin.get_center().x, bin.position.y + 34), 14.0, d.doubles_mode)


## Botón de empezar: rojo en degradé como el OK de la elección de Pokémon iniciales
## (ui/boton_ok.png), con "START" chiquito y "DUEL!" con las letras doradas del título
## (ui/boton_duelo.png, de tools/logo_juego.py). Apagado si no está elegido.
var _duel_btn: Texture2D


func _fd_start_button(r: Rect2, sel: bool, label: String = "START", lit: bool = false) -> void:
	if _duel_btn == null:
		var img := ImgLoad.load("res://ui/boton_duelo.png")
		if img != null:
			_duel_btn = ImageTexture.create_from_image(img)
	var dim := 1.0 if sel or lit else 0.78
	var dc := Color(dim, dim, dim)
	d.draw_rect(r.grow(1), PB_INK)
	var h := int(r.size.y)
	for y in h:
		var k := y / float(h - 1)
		d.draw_rect(Rect2(r.position.x, r.position.y + y, r.size.x, 1), Color8(int(240 - 90 * k), int(88 - 56 * k), int(64 - 32 * k)) * dc)
	d.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), Color8(255, 168, 136) * dc)
	d.draw_rect(Rect2(r.position.x, r.end.y - 2, r.size.x, 2), Color8(96, 16, 24))
	var tx := roundf(r.get_center().x - (label.length() * 4 - 1) / 2.0)
	for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		d.imagenes._draw_tiny(Vector2(tx, r.position.y + 7) + o, label, Color8(96, 16, 24))
	d.imagenes._draw_tiny(Vector2(tx, r.position.y + 7), label, Color("#f8f8f8") * dc)
	if _duel_btn != null:
		var p := (r.get_center() - _duel_btn.get_size() / 2.0 + Vector2(0, 5)).round()
		d.draw_texture(_duel_btn, p, dc)
	else:
		d._text(Vector2(r.get_center().x - d._text_w("Start duel!") / 2.0, r.position.y + 20), "Start duel!", Color.WHITE)
	if sel:
		_pb_corners(r)


## Caja del duelo libre: la de Pinball, con las esquinas rojas si es la elegida.
func _fd_box_sel(r: Rect2, header: String, sel: bool) -> Rect2:
	var inner := _pb_box(r, header, sel)
	if sel:
		_pb_corners(r)
	return inner


## Formato Custom: [el set más viejo, el último que entra] (sin POP ni promos).
func _fd_set_range() -> Array:
	var dd_: Dictionary = RuleSet.SEASONS[d.season_idx]
	var steps: Array = dd_.get("steps", [])
	var st: Array = dd_["start"].filter(func(c): return not str(c).begins_with("pop") and not str(c).begins_with("np"))
	var n = d.format_upto if d.format_upto >= 0 and d.format_upto <= steps.size() else steps.size()
	var newest: String = str(st[-1])
	for j in n:          # el último set que entra (un POP solo si tiene su símbolo; las promos no)
		var c := str(steps[j][0])
		if c.begins_with("np") or (c.begins_with("pop") and _fd_set_symbol(c, 20) == null):
			continue
		newest = c
	return [str(st[0]), newest]


## El símbolo de un set achicado a `size` de alto (null si no está).
var _set_syms := {}

func _fd_set_symbol(code: String, size: int) -> Texture2D:
	var key = "%s|%d" % [code, size]
	if not _set_syms.has(key):
		var tex: Texture2D = null
		var p := "res://mundo/propios/sets/simbolos/%s.png" % code
		if ImgLoad.exists(p):
			var img := ImgLoad.load(p)
			if img != null:
				img.convert(Image.FORMAT_RGBA8)
				var sc := float(size) / maxi(img.get_width(), img.get_height())
				img.resize(maxi(1, roundi(img.get_width() * sc)), maxi(1, roundi(img.get_height() * sc)), Image.INTERPOLATE_LANCZOS)
				tex = ImageTexture.create_from_image(img)
		_set_syms[key] = tex
	return _set_syms[key]


## El logo de un set (mundo/propios/sets/<código>.png, propio del jugador) o su nombre.
var _set_logos := {}

func _fd_set_logo(r: Rect2, code: String) -> void:
	# Con el símbolo del set (mundo/propios/sets/simbolos/<código>.png): el ícono y el nombre al lado
	var sym = _fd_set_symbol(code, int(clampf(r.size.y - 8.0, 10.0, 20.0)))
	if sym != null:
		# El símbolo y, debajo, el nombre en letra chica
		var hh = sym.get_height() + 7
		var sp = Vector2(r.get_center().x - sym.get_width() / 2.0, r.get_center().y - hh / 2.0).round()
		d.draw_texture(sym, sp)
		var nm := RuleSet.set_title(code).replace("EX ", "").replace(" Base Set", "").to_upper()
		if nm.length() * 4 - 1 > r.size.x + 4:
			nm = nm.left(int((r.size.x + 5) / 4) - 1) + "."
		d.imagenes._draw_tiny(Vector2(r.get_center().x - nm.length() * 2.0, sp.y + sym.get_height() + 2), nm, d.C_TEXT)
		return
	if not _set_logos.has(code):
		var tex: Texture2D = null
		for ext in ["png", "webp", "jpg"]:
			var p := "res://mundo/propios/sets/%s.%s" % [code, ext]
			if tex == null and ImgLoad.exists(p):
				var img := ImgLoad.load(p)
				if img != null:
					var sc = minf(r.size.x / img.get_width(), r.size.y / img.get_height())
					if sc < 1.0:
						img.resize(maxi(1, roundi(img.get_width() * sc)), maxi(1, roundi(img.get_height() * sc)), Image.INTERPOLATE_LANCZOS)
					tex = ImageTexture.create_from_image(img)
		_set_logos[code] = tex
	var t: Texture2D = _set_logos[code]
	if t != null:
		var sc2 = minf(1.0, minf(r.size.x / t.get_width(), r.size.y / t.get_height()))
		var sz = Vector2(t.get_width(), t.get_height()) * sc2
		d.draw_texture_rect(t, Rect2((r.position + (r.size - sz) / 2.0).round(), sz), false)
		return
	# Sin logo: el nombre del set, en uno o dos renglones
	var lines = d._wrap(RuleSet.set_title(code).replace("EX ", ""), r.size.x)
	var y0 = r.get_center().y - mini(lines.size(), 2) * 5.0
	for k in mini(lines.size(), 2):
		d._text(Vector2(r.get_center().x - d._text_w(str(lines[k])) / 2.0, y0 + k * 10), str(lines[k]), d.C_TEXT)


## Imagen de la batalla (mundo/propios/ui/batalla_singles.png o batalla_dobles.png, propias del
## jugador), recortada al centro y achicada al rectángulo pedido. null si no está.
var _fd_pics := {}

func _fd_pic(doubles: bool, w: int, h: int) -> Texture2D:
	var key = "%s|%dx%d" % [doubles, w, h]
	if not _fd_pics.has(key):
		var tex: Texture2D = null
		var p := "res://mundo/propios/ui/%s.png" % ("batalla_dobles" if doubles else "batalla_singles")
		if ImgLoad.exists(p):
			var img := ImgLoad.load(p)
			if img != null:
				img.convert(Image.FORMAT_RGBA8)
				var sc := maxf(float(w) / img.get_width(), float(h) / img.get_height())
				var cw = int(w / sc)
				var ch = int(h / sc)
				img = img.get_region(Rect2i((img.get_width() - cw) / 2, (img.get_height() - ch) / 2, cw, ch))
				img.resize(w, h, Image.INTERPOLATE_LANCZOS)
				tex = ImageTexture.create_from_image(img)
		_fd_pics[key] = tex
	return _fd_pics[key]


## El dibujito de la batalla: cartas propias abajo a la izquierda, las del rival arriba a la derecha.
func _fd_battle_icon(c: Vector2, rad: float, doubles: bool) -> void:
	# Con imagen propia: un rectángulo de 3:2 con borde y el fondo del color del tipo de batalla
	var pw := int(rad * 3.4)
	var ph := int(rad * 2.2)
	var img := _fd_pic(doubles, pw, ph)
	if img != null:
		var pr := Rect2((c - Vector2(pw, ph) / 2.0).round(), Vector2(pw, ph))
		d.draw_rect(pr.grow(2), Color("#5878c8") if doubles else Color("#c85848"))     # dobles azul, simples rojo
		d.draw_rect(pr.grow(1), d.C_INK)
		d.draw_texture(img, pr.position)
		return
	d.draw_circle(c, rad + 1, d.C_INK)
	d.draw_circle(c, rad, Color("#a8c0f0") if doubles else Color("#f0b0a0"))
	var cw := rad * 0.42
	var ch := rad * 0.56
	var n := 2 if doubles else 1
	for side in 2:
		var col := Color("#c85848") if side == 0 else Color("#4878c8")
		var base := c + (Vector2(rad * 0.35, -rad * 0.38) if side == 0 else Vector2(-rad * 0.35, rad * 0.38))
		for k in n:
			var off = (k - (n - 1) / 2.0) * (cw + 2.0)
			var r = Rect2(base + Vector2(off - cw / 2.0, -ch / 2.0), Vector2(cw, ch)).abs()
			d.draw_rect(r.grow(1), d.C_INK)
			d.draw_rect(r, col)


func _fd_window(r: Rect2, title: String) -> void:
	d.draw_rect(Rect2(0, 0, d.W, d.H), Color(0, 0, 0, 0.35))
	d.draw_rect(r.grow(1), PB_INK)
	_pb_box(r, title, true)


func _fd_deck_window(names: Array, r: RuleSet, title: String = "") -> void:
	var win = Rect2(10, 14, d.W - 20, 128)
	_fd_window(win, title if title != "" else ("YOUR DECK" if d.free_popup == "deck_me" else "OPPONENT'S DECK"))
	var lw := 150.0
	d.raton.modal()
	for i in range(d.popup_scroll, mini(d.popup_scroll + FD_LIST_ROWS, names.size())):
		var y = win.position.y + 17 + (i - d.popup_scroll) * 11
		var nm: String = names[i]
		d.raton.row(Rect2(win.position.x + 4, y - 1, lw, 11), func(): d.popup_cursor = i)
		if i == d.popup_cursor:
			d.draw_rect(Rect2(win.position.x + 4, y - 1, lw, 11), Color("#f8f0a0"))
			_pb_corners(Rect2(win.position.x + 4, y - 1, lw, 11))
		var legal = d._deck_legal(nm, r)
		d._text_fit(Vector2(win.position.x + 15, y), ("★ " if Decks.is_user(nm) else "") + nm,
				d.C_TEXT if legal else d.C_DIM, lw - 14)
	if names.size() > FD_LIST_ROWS:
		if d.popup_scroll > 0:
			d._text(Vector2(win.position.x + lw - 4, win.position.y + 16), "▲", d.C_DIM)
		if d.popup_scroll + FD_LIST_ROWS < names.size():
			d._text(Vector2(win.position.x + lw - 4, win.position.y + 16 + (FD_LIST_ROWS - 1) * 11), "▼", d.C_DIM)
	# A la derecha: la carta del mazo elegido y si se puede usar en el formato
	var sel: String = names[d.popup_cursor]
	# (la imagen ocupa todo el alto de la lista; abajo, si se puede usar en el formato)
	var side := Rect2(win.position.x + lw + 6, win.position.y + 15, win.end.x - 5 - (win.position.x + lw + 6), 0)
	var isz := 56.0
	var ir := Rect2(roundf(side.get_center().x - isz / 2.0), side.position.y, isz, isz)
	var cover = _deck_cover(sel)
	if cover != "":
		d.draw_rect(ir.grow(1), d.C_INK)
		d.imagenes._draw_card_image_lazy("deck_sel", ir, cover)
	var legal_sel = d._deck_legal(sel, r)
	var lt: String = "LEGAL" if legal_sel else "NOT LEGAL"
	d.imagenes._draw_tiny(Vector2(roundf(ir.get_center().x - (lt.length() * 4 - 1) / 2.0), ir.end.y + 4), lt,
			Color("#388850") if legal_sel else d.C_HP_LOW)
	# Abajo, a todo lo ancho: la descripción del mazo
	var dy = win.position.y + 17 + FD_LIST_ROWS * 11 + 3
	d.draw_rect(Rect2(win.position.x + 4, dy - 2, win.size.x - 8, 1), C_FD_LINE)
	var dl = d._wrap(Decks.description(sel), win.size.x - 16)
	for k in mini(dl.size(), int((win.end.y - dy - 4) / 10)):
		d._text(Vector2(win.position.x + 8, dy + k * 10), str(dl[k]), d.C_DIM)


func _fd_diff_window() -> void:
	var win := Rect2(60, 44, 120, 76)
	_fd_window(win, "DIFFICULTY")
	d.raton.modal()
	for i in 5:
		var y = win.position.y + 17 + i * 11
		d.raton.row(Rect2(win.position.x + 4, y - 1, win.size.x - 8, 11), func(): d.popup_cursor = i)
		if i == d.popup_cursor:
			d.draw_rect(Rect2(win.position.x + 4, y - 1, win.size.x - 8, 11), Color("#f8f0a0"))
			_pb_corners(Rect2(win.position.x + 4, y - 1, win.size.x - 8, 11))
		d._text(Vector2(win.position.x + 17, y), "%d · %s" % [i + 1, SimpleAI.LEVEL_NAMES[i]],
				C_FD_SEL if i == d.ai_level - 1 else d.C_TEXT)


func _fd_battle_window() -> void:
	var win := Rect2(28, 20, 184, 112)
	d.draw_rect(Rect2(0, 0, d.W, d.H), Color(0, 0, 0, 0.35))
	d.draw_rect(win.grow(1), PB_INK)
	_pb_box(win)            # caja a rayitas blancas, como la elección de mesa de Pokémon Pinball
	var half = win.size.x / 2.0
	d.raton.modal()
	for i in 2:
		var hx = win.position.x + i * half
		var sel = i == d.popup_cursor
		var card := Rect2(hx + 7, win.position.y + 8, half - 14, win.size.y - 16)
		d.raton.row(card, func(): d.popup_cursor = i)
		var ri := _pinball_card(card, sel)
		d.draw_rect(ri, C_FD_ME if i == 1 else C_FD_OPP)
		_fd_battle_icon(Vector2(ri.get_center().x, ri.position.y + 42), 19.0, i == 1)
		var sub = "2 vs 2" if i == 1 else "1 vs 1"
		d._text(Vector2(ri.get_center().x - d._text_w(sub) / 2.0, ri.end.y - 15), sub, C_FD_SEL if sel else d.C_DIM)
		if not sel:
			d.draw_rect(ri, Color(1, 1, 1, 0.4))
		_pinball_tab(card, "DOUBLES" if i == 1 else "SINGLES", sel)
	d._text(Vector2(win.position.x - 9, win.get_center().y - 5), "◀", d.C_LIGHT)
	d._text(Vector2(win.end.x + 3, win.get_center().y - 5), "▶", d.C_LIGHT)


## Recuadro naranja con una pestaña arriba, como los de RUBY y SAPPHIRE de Pokémon Pinball.
## Devuelve el rectángulo de adentro (para el dibujo); la pestaña va después, con
## _pinball_tab. El que no está elegido va apagado.
const C_PB_L := Color("#f8c888")
const C_PB_M := Color("#d89030")
const C_PB_D := Color("#805010")


func _pinball_card(r: Rect2, sel: bool) -> Rect2:
	var l := C_PB_L if sel else C_PB_L.darkened(0.25)
	var m := C_PB_M if sel else C_PB_M.darkened(0.25)
	var dk := C_PB_D if sel else C_PB_D.darkened(0.15)
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	d.draw_rect(r, m)
	d.draw_rect(Rect2(x, y, w, 1), l)                  # luz arriba y a la izquierda
	d.draw_rect(Rect2(x, y, 1, h), l)
	d.draw_rect(Rect2(x + w - 1, y + 1, 1, h - 1), dk)  # sombra a la derecha y abajo
	d.draw_rect(Rect2(x + 1, y + h - 1, w - 1, 1), dk)
	var ri := Rect2(x + 3, y + 5, w - 6, h - 8)
	d.draw_rect(Rect2(ri.position.x - 1, ri.position.y - 1, ri.size.x + 1, 1), dk)   # hundido
	d.draw_rect(Rect2(ri.position.x - 1, ri.position.y - 1, 1, ri.size.y + 1), dk)
	d.draw_rect(Rect2(ri.end.x, ri.position.y - 1, 1, ri.size.y + 2), l)
	d.draw_rect(Rect2(ri.position.x - 1, ri.end.y, ri.size.x + 2, 1), l)
	d.draw_rect(ri, Color("#f8f8f8"))
	return ri


## La pestaña del recuadro (va después del dibujo de adentro, que queda tapado arriba).
func _pinball_tab(r: Rect2, label: String, sel: bool) -> void:
	var m := C_PB_M if sel else C_PB_M.darkened(0.25)
	var dk := C_PB_D if sel else C_PB_D.darkened(0.15)
	var x := r.position.x
	var w := r.size.x
	var ri := Rect2(x + 3, r.position.y + 5, w - 6, r.size.y - 8)
	# Pestaña: trapecio que baja desde el borde de arriba, con el nombre en blanco
	var tw := label.length() * 4 + 9
	var x0 := roundf(x + (w - tw) / 2.0) - 8
	var x1 := x0 + tw + 16
	for k in 8:
		var ty := ri.position.y - 1 + k
		d.draw_rect(Rect2(x0 + k, ty, x1 - x0 - 2 * k, 1), m)
		d.draw_rect(Rect2(x0 + k, ty, 1, 1), dk)
		d.draw_rect(Rect2(x1 - k - 1, ty, 1, 1), dk)
	d.draw_rect(Rect2(x0 + 8, ri.position.y + 7, x1 - x0 - 16, 1), dk)
	var tx := roundf(x + (w - (label.length() * 4 - 1)) / 2.0)
	var ty0 := ri.position.y
	for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		d.imagenes._draw_tiny(Vector2(tx, ty0) + o, label, dk)
	d.imagenes._draw_tiny(Vector2(tx, ty0), label, Color("#f8f8f8") if sel else Color("#e8e0d8"))


## Pantalla de título animada: la escena al azar de data/titulos.json, el logo y "PRESS START".
func _draw_attract() -> void:
	d.raton.add(Rect2(0, 0, d.W, d.H), func(): d.raton.press(KEY_Z))
	d.draw_rect(Rect2(0, 0, d.W, d.H), d.C_BG)
	d.title_scene.draw(d, d._attract_t)
	_draw_logo(4, d._attract_t)
	if int(d._attract_t * 2.0) % 2 == 0:
		for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1)]:
			d._text(Vector2(floor((d.W - d._text_w("PRESS START")) / 2.0), 47) + o, "PRESS START", Color(0.08, 0.1, 0.18))
		d._text_center(47, "PRESS START", d.C_LIGHT)
	# Aviso de proyecto de fans (va siempre, también en la versión web)
	for i in DISCLAIMER.size():
		var line: String = DISCLAIMER[i]
		var y = d.H - 21 + i * 9
		for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
			d._text(Vector2(floor((d.W - d._text_w(line)) / 2.0), y) + o, line, Color(0.08, 0.1, 0.18))
		d._text_center(y, line, Color(0.85, 0.87, 0.92))


const DISCLAIMER := ["Free fan game. Not affiliated with Nintendo,", "Game Freak, Creatures or The Pokémon Company."]


## El logo del juego (ui/logo.png, hecho con tools/logo_juego.py). t >= 0: cada tanto lo
## cruza un brillo (ui/logo_brillo.png, una tira de cuadros del mismo tamaño).
var _logo_tex: Texture2D
var _logo_shine: Texture2D

func _draw_logo(y: float, t: float = -1.0) -> void:
	if _logo_tex == null:
		var img := ImgLoad.load("res://ui/logo.png")
		var sh := ImgLoad.load("res://ui/logo_brillo.png")
		_logo_tex = ImageTexture.create_from_image(img) if img != null else null
		_logo_shine = ImageTexture.create_from_image(sh) if sh != null else null
	if _logo_tex == null:
		d._text_center(y + 8, "ADVANCE", d.C_LIGHT, true)
		return
	var w := _logo_tex.get_width()
	var h := _logo_tex.get_height()
	var pos = Vector2(floor((d.W - w) / 2.0), y)
	d.draw_texture(_logo_tex, pos)
	if t >= 0.0 and _logo_shine != null:
		var n := _logo_shine.get_width() / w
		var f := int(fmod(t, 4.0) / 0.035)     # pasa en ~0.7 s, cada 4 s
		if f < n:
			d.draw_texture_rect_region(_logo_shine, Rect2(pos, Vector2(w, h)), Rect2(f * w, 0, w, h))
	if PLAYTEST:
		_draw_playtest_tag(pos + Vector2(w - 18, h - 9))


## Versión de prueba: una etiqueta roja inclinada sobre la esquina del logo.
const PLAYTEST := true

func _draw_playtest_tag(at: Vector2) -> void:
	var label := "PLAYTEST"
	var tw: float = d._text_w(label)
	var r := Rect2(-tw / 2.0 - 4, -6, tw + 8, 12)
	d.draw_set_transform(at.round(), -0.14)
	d.draw_rect(r.grow(1), Color("#202020"))
	d.draw_rect(r, Color("#d82828"))
	d.draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(r.size.x - 2, 1)), Color("#f06050"))
	d._text(Vector2(roundf(-tw / 2.0), -6), label, Color.WHITE)
	d.draw_set_transform(Vector2.ZERO)

## La ayuda de la barra de abajo: se dibuja y cada tecla nombrada se puede tocar.
func _bar(text: String, key: String = "") -> void:
	if key == "":
		d._text(Vector2(6, 149), text, d.C_LIGHT)
	else:
		d._text_scroll(Vector2(6, 149), text, d.C_LIGHT, 228, key)
	d.raton.hint(Vector2(6, 149), text, 228)


func _draw_title() -> void:
	if d.title_attract:
		_draw_attract()
		return
	if d._table_tex == null:
		d._table_tex = ImageTexture.create_from_image(d.mesa._table_image())
	d.draw_rect(Rect2(0, 0, d.W, d.H), d.C_BG)
	d.draw_texture_rect(d._table_tex, Rect2(0, 0, d.W, d.H), false, Color(1, 1, 1, 0.35))
	if d.title_view != "":
		_draw_logo(1)
	if d.title_view == "format":
		d.fmt_menu.draw()
		return
	if d.title_view == "torneo":
		d.torneo.draw()
		if d.title_msg != "":
			d.draw_rect(Rect2(0, 146, d.W, 14), PB_INK)
			d._text_scroll(Vector2(6, 149), d.title_msg, Color("#f8a090"), 228, "title_msg")
		return
	if d.title_view == "duel":
		_draw_duel_setup()
	elif d.title_view == "tutorial":
		_draw_tutorial_list()
	elif d.title_view == "online":
		d.online.draw()
	elif d.title_view == "ladder":
		d.ladder.draw()
	elif d.title_view == "duel_menu":
		_draw_duel_menu()
	elif d.title_view == "account":
		d.cuenta.draw()
	elif d.title_view == "":
		_draw_main_menu()
	if d.title_view == "options":
		_draw_main_menu()
		d.draw_rect(Rect2(0, 146, d.W, 14), PB_INK)
		d._text(Vector2(6, 149), MM_DESC[d.title_row], d.C_LIGHT)
		_draw_options_window()
	if d.title_view == "report":
		_draw_report()
	elif d.title_view == "credits":
		_draw_credits()
	if d.title_view in ["duel", "online", "format", "ladder", "duel_menu", "report", "credits"] \
			or (d.title_view == "tutorial" and mail_tex("retro") == null) or (d.title_view == "account" and not d.cuenta._buttons()):
		d.draw_rect(Rect2(0, 146, d.W, 14), PB_INK)          # la ayuda va sobre una franja negra
		d.raton.add(Rect2(0, 146, d.W, 14), func(): d.raton.press(KEY_ESCAPE))     # tocarla: volver
	if d.title_msg != "":
		d._text_scroll(Vector2(6, 149), d.title_msg, Color("#f8a090"), 228, "title_msg")
	elif d.title_view == "tutorial":
		if mail_tex("retro") == null:
			_bar("▲▼ choose · Z start · X back")
			d._text(Vector2(d.W - 6 - d._text_w("Sprites by kyledove"), 149), "Sprites by kyledove", Color("#8890a0"))
	elif d.title_view == "duel":
		var hint := "▲▼◀▶ move · Z open · X back"
		if d.free_popup != "":
			hint = "◀▶ choose · Z select · X back" if d.free_popup == "battle" else "▲▼ choose · Z select · X back"
			if d.free_popup in ["deck_me", "deck_opp"]:
				hint = "▲▼ choose · Z select · C cards · X back"
			elif d.free_popup == "deck_cards":
				hint = "▲▼ move · Z card info · X back"
		elif d.free_cell == 3:
			hint = "Z: all formats (Official / Custom)"
		elif d.free_cell == 5:
			hint = "▲▼◀▶ move · Z start duel · X back"
		_bar(hint)
	elif d.title_view == "online":
		if d.online.msg != "":
			d._text_scroll(Vector2(6, 149), d.online.msg, Color("#f8a090"), 228, "online_msg")
		else:
			_bar(d.online.keys_text(), "online_keys")
	elif d.title_view == "ladder":
		if d.ladder.msg != "":
			d._text_scroll(Vector2(6, 149), d.ladder.msg, Color("#f8a090"), 228, "ladder_msg")
		else:
			_bar(d.ladder.keys_text(), "ladder_keys")
	elif d.title_view == "duel_menu":
		_bar("Ladder: coming soon! · ◀▶ select · X back" if d.duel_row in DM_SOON
				else ("▲▼◀▶ select · Z accept · X back" if d.duel_row >= 2 else "◀▶ select · Z accept · X back"))
	elif d.title_view == "account":
		if not d.cuenta._buttons():
			_bar(d.cuenta.keys_text())
	elif d.title_view == "report":
		_bar("Z: open the report page · X back")
	elif d.title_view == "credits":
		_bar("▲▼ scroll · X back")
	elif d.title_view == "":
		d.draw_rect(Rect2(0, 146, d.W, 14), PB_INK)
		d._text(Vector2(6, 149), MM_DESC[d.title_row], d.C_LIGHT)


# ===========================================================================
# Menú principal: un mosaico como el del duelo libre
# ===========================================================================
# Arriba el logo y tu cuenta; dos recuadros grandes con ilustración (Campaign y Duel) y cinco
# chicos con su ícono. Solo el elegido tiene color: los demás se ven apagados.

const MM_BIG := [Rect2(4, 34, 114, 58), Rect2(122, 34, 114, 58)]
const MM_SMALL_Y := 96.0
const MM_SMALL := Vector2(44, 46)
const MM_LABELS := ["CAMPAIGN", "DUEL", "Tutorial", "Decks", "Pokédex", "Options", "Account"]
const MM_ICONS := ["", "", "icono_tutorial", "icono_decks", "icono_pokedex", "icono_options", ""]
const MM_ART := ["campana", "duelo"]
const MM_DESC := ["Coming soon!", "Free duel, online and ladder", "Learn to play step by step",
		"Build and edit your decks", "Every card and every rule", "Sound, speed and controls",
		"Sign in and sync your data"]
var _mm_tex := {}        # nombre -> [a color, apagada] (o [] si no está la imagen)
var _mm_logo: Texture2D


func _mm_rect(i: int) -> Rect2:
	if i < 2:
		return MM_BIG[i]
	return Rect2(4 + (i - 2) * 47, MM_SMALL_Y, MM_SMALL.x, MM_SMALL.y)


## Flechas en el mosaico: ◀▶ dentro de la fila; ▲▼ a la casilla de la otra fila más cercana.
func _mm_move(i: int, k: int) -> int:
	match k:
		KEY_LEFT, KEY_RIGHT:
			var step := 1 if k == KEY_RIGHT else -1
			if i < 2:
				return (i + step + 2) % 2
			return 2 + (i - 2 + step + 5) % 5
		_:
			var cx := _mm_rect(i).get_center().x
			var best := i
			var bd := INF
			for j in d.TITLE_ROWS:
				if (j < 2) == (i < 2):
					continue
				var dd := absf(_mm_rect(j).get_center().x - cx)
				if dd < bd:
					bd = dd
					best = j
			return best


## La imagen (de mundo/propios/menu) a color y apagada: casi gris y aclarada.
func _mm_img(name: String) -> Array:
	if not _mm_tex.has(name):
		_mm_tex[name] = []
		var img := ImgLoad.load("res://mundo/propios/menu/%s.png" % name)
		if img != null:
			img.convert(Image.FORMAT_RGBA8)
			var dim: Image = img.duplicate()
			for y in dim.get_height():
				for x in dim.get_width():
					var c := dim.get_pixel(x, y)
					var g := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
					var m := Color(lerpf(c.r, g, 0.8), lerpf(c.g, g, 0.8), lerpf(c.b, g, 0.8)).lerp(Color("#ececec"), 0.35)
					dim.set_pixel(x, y, Color(m.r, m.g, m.b, c.a))
			_mm_tex[name] = [ImageTexture.create_from_image(img), ImageTexture.create_from_image(dim)]
	return _mm_tex[name]


## Caja a rayitas (sin esquinas redondeadas), con un tinte opcional.
func _mm_box(r: Rect2, tint: Array = []) -> void:
	d.draw_rect(r, Color("#d0d0c8"))
	var cols: Array = tint if not tint.is_empty() else [Color("#f8f8f8"), Color("#e8e8ec")]
	for y in int(r.size.y) - 2:
		d.draw_rect(Rect2(r.position.x + 1, r.position.y + 1 + y, r.size.x - 2, 1), cols[y % 2])


## La pestaña amarilla de arriba a la izquierda, con la punta en diagonal.
func _mm_tag(at: Vector2, label: String) -> void:
	var hw: float = d._text_w(label) + 10
	for y in 10:
		d.draw_rect(Rect2(at.x, at.y + y, hw + 8 - y, 1), PB_YELLOW[0])
	d.draw_rect(Rect2(at.x, at.y + 10, hw, 1), Color("#806000"))
	d._text(Vector2(at.x + 3, at.y - 1), label, Color("#806000"))


const OPT_WIN := Rect2(28, 1, 184, 158)
const OPT_HELP_H := 20.0
const OPT_LABELS := ["Card art", "Report a bug", "Credits"]
const OPT_HELP := ["Speed of the duel animations.", "How attacks are shown.", "Volume of the sound effects.",
		"Volume of the music.", "Look of the playmat.", "How the text box moves on.",
		"Download the art of every card.", "Tell us what went wrong.", "Who made this game."]


func _draw_options_window() -> void:
	var r := mech_window(OPT_WIN, win_k(), OPT_HELP_H)
	d.raton.modal()
	if r.size == Vector2.ZERO:
		return
	win_title(r, "OPTIONS")
	for i in OPT_ROWS:
		var y := r.position.y + 29 + i * 11
		var sel = i == d.opt_cursor
		var label: String = d.PAUSE_ITEMS[i + 1] if i < 6 else OPT_LABELS[i - 6]
		var v: String = d.paneles._pause_value(i + 1) if i < 6 \
				else ((d.arte.batch_text() if d.arte.batch_text() != "" else "Get all") if i == 6 else "")
		win_row(r, y, label, v, sel)
		var rr := Rect2(r.position.x + 16, y - 1, r.size.x - 32, 11)
		var vx: float = r.end.x - 28 - d._text_w(v)
		if i < 6:
			d.raton.add(rr, func():
				d.opt_cursor = i
				d.raton.press(KEY_LEFT if d.raton._pos.x < vx + 8 else KEY_RIGHT), func(): d.opt_cursor = i)
		else:
			d.raton.row(rr, func(): d.opt_cursor = i)
	win_help(r, OPT_HELP_H, OPT_HELP[d.opt_cursor])


func _draw_main_menu() -> void:
	_pb_bg(PB_GREEN)
	# El logo, achicado (lo achica una vez, con suavizado) y la etiqueta de prueba
	if _mm_logo == null:
		var img := ImgLoad.load("res://ui/logo.png")
		if img != null:
			img.resize(100, 28, Image.INTERPOLATE_LANCZOS)
			_mm_logo = ImageTexture.create_from_image(img)
	if _mm_logo != null:
		d.draw_texture(_mm_logo, Vector2(4, 2))
		if PLAYTEST:
			_draw_playtest_tag(Vector2(121, 17))
	else:
		d._text(Vector2(8, 8), "ADVANCE EX TCG", d.C_TEXT)
	# Tu cuenta: ícono, nombre y récord online
	var ar := Rect2(140, 4, 96, 24)
	_mm_box(ar)
	d.cuenta.draw_icon(Rect2(143, 7, 18, 18))
	var who: String = d.cuenta.username if d.cuenta.signed_in() else "Guest"
	d._text_fit(Vector2(165, 4), who, d.C_TEXT, 68)
	var rec: String = "%dW · %dL" % [d.cuenta.wins, d.cuenta.losses] if d.cuenta.signed_in() else "Not signed in"
	d._text_fit(Vector2(165, 14), rec, Color("#3868c8"), 68)
	for i in d.TITLE_ROWS:
		var r := _mm_rect(i)
		var sel: bool = i == d.title_row
		d.raton.row(r, func(): d.title_row = i)
		if i < 2:
			_mm_box(r, [Color("#ecf4fc"), Color("#e2e9f6")] if i == 0 else [Color("#fcece8"), Color("#f4e2de")])
			var ir := Rect2(r.position.x + 5, r.position.y + 13, 104, 40)
			var tex := _mm_img(MM_ART[i])
			d.draw_rect(ir.grow(1), PB_INK)
			if tex.is_empty():
				d.draw_rect(ir, Color("#c8d0e0") if i == 0 else Color("#e8c8c0"))
			else:
				d.draw_texture(tex[0 if sel else 1], ir.position)
			if i == 0 and not d.CAMPAIGN_ON:       # todavía no está: una franja roja
				var br := Rect2(ir.position.x, ir.end.y - 18, ir.size.x, 14)
				d.draw_rect(br, PB_INK)
				d.draw_rect(Rect2(br.position.x, br.position.y + 1, br.size.x, 12), Color("#d82828"))
				d.draw_rect(Rect2(br.position.x, br.position.y + 2, br.size.x, 1), Color("#f86050"))
				var cs := "COMING SOON"
				d._text(Vector2(roundf(br.get_center().x - d._text_w(cs) / 2.0), br.position.y), cs, Color.WHITE)
			_mm_tag(r.position, MM_LABELS[i])
		else:
			_mm_box(r)
			var tex := _mm_img(MM_ICONS[i]) if MM_ICONS[i] != "" else []
			var c := Vector2(r.get_center().x, r.position.y + 16)
			if i == 6:          # Account: tu ícono
				d.cuenta.draw_icon(Rect2(c - Vector2(9, 9), Vector2(18, 18)))
				if not sel:
					d.draw_rect(Rect2(c - Vector2(10, 10), Vector2(20, 20)), Color(0.93, 0.93, 0.93, 0.55))
			elif not tex.is_empty():
				var t: Texture2D = tex[0 if sel else 1]
				d.draw_texture(t, (c - t.get_size() / 2.0).round())
			var lb: String = MM_LABELS[i]
			d._text(Vector2(roundf(r.get_center().x - d._text_w(lb) / 2.0), r.position.y + 30), lb,
					d.C_TEXT if sel else Color("#787880"))
		if sel:
			_pb_corners(r)


# ===========================================================================
# Ventana chica estilo Mech Mail (Options y la pausa del duelo)
# ===========================================================================
# Fondo caqui de puntitos, borde metálico, tornillos arriba y, si tiene ayuda, una placa gris
# abajo con Magnemite asomando. Se abre desde el centro (y oscurece lo de atrás) y se cierra
# al revés.

const WIN_OPEN_S := 0.27
const WIN_CLOSE_S := 0.2
const WIN_KH := Color8(168, 160, 112)
const WIN_DOT := Color8(186, 178, 130)
const WIN_INK := Color8(88, 72, 40)
var _win_t0 := -9.0
var _win_closing := false
var _win_after := Callable()
var _mech_bolt: Texture2D
var _mech_tab: Texture2D
var _mech_loaded := false


func win_open() -> void:
	_win_t0 = Clock.ms() / 1000.0
	_win_closing = false


func win_close(after: Callable) -> void:
	if _win_closing:
		return
	_win_t0 = Clock.ms() / 1000.0
	_win_closing = true
	_win_after = after


func win_busy() -> bool:
	return _win_closing or win_k() < 1.0


## Cuánto está abierta la ventana (0..1). Al terminar de cerrarse hace lo que quedó pendiente.
func win_k() -> float:
	var t: float = Clock.ms() / 1000.0 - _win_t0
	if not _win_closing:
		return clampf(t / WIN_OPEN_S, 0.0, 1.0)
	var k := 1.0 - clampf(t / WIN_CLOSE_S, 0.0, 1.0)
	if k <= 0.0 and _win_after.is_valid():
		var f := _win_after
		_win_after = Callable()
		f.call_deferred()
	return k


func _mech_parts() -> void:
	if _mech_loaded:
		return
	_mech_loaded = true
	var img := ImgLoad.load("res://mundo/propios/menu/carta_mech.png")
	if img != null:
		_mech_bolt = ImageTexture.create_from_image(img.get_region(Rect2i(8, 10, 9, 16)))
		_mech_tab = ImageTexture.create_from_image(img.get_region(Rect2i(155, 96, 34, 24)))


## Dibuja la ventana (abriéndose según k) y oscurece lo de atrás. Devuelve el rectángulo si
## ya está entera (para dibujar el contenido) o Rect2() mientras se abre o se cierra.
func mech_window(full: Rect2, k: float, help_h: float = 0.0) -> Rect2:
	_mech_parts()
	d.draw_rect(Rect2(0, 0, d.W, d.H), Color(0, 0, 0.06, 0.55 * k))
	if k <= 0.0:
		return Rect2()
	var e := 1.0 - pow(1.0 - k, 3.0)
	var w := roundf(full.size.x * (0.55 + 0.45 * e))
	var h := maxf(4.0, roundf(full.size.y * e))
	var r := Rect2(roundf(full.get_center().x - w / 2.0), roundf(full.get_center().y - h / 2.0), w, h)
	d.draw_rect(r, Color8(76, 77, 78))
	d.draw_rect(r.grow(-1), Color8(224, 224, 184))
	if h < 24:
		return Rect2()
	d.draw_rect(r.grow(-2), Color8(194, 186, 138))
	d.draw_rect(r.grow(-4), Color8(150, 142, 96))
	d.draw_rect(r.grow(-5), WIN_KH)
	for y in range(int(r.position.y) + 7, int(r.end.y) - 7, 4):
		for x in range(int(r.position.x) + 7, int(r.end.x) - 7, 4):
			d.draw_rect(Rect2(x, y, 2, 2), WIN_DOT)
	for yy in [r.position.y + 2, r.end.y - 5]:          # tiras metálicas
		d.draw_rect(Rect2(r.position.x + 6, yy, r.size.x - 12, 3), Color8(220, 221, 207))
		d.draw_rect(Rect2(r.position.x + 6, yy + 2, r.size.x - 12, 1), Color8(168, 168, 171))
	if _mech_bolt != null:
		for bx in [10.0, 22.0, r.size.x - 31.0, r.size.x - 19.0]:
			d.draw_texture(_mech_bolt, r.position + Vector2(bx, 9))
	if k < 1.0:
		return Rect2()
	if help_h > 0.0:          # la placa de ayuda abajo, con la pestaña de Magnemite
		var py := r.end.y - 10 - help_h
		var pr := Rect2(r.position.x + 10, py, r.size.x - 21, help_h)
		d.draw_rect(pr, Color8(120, 120, 128))
		d.draw_rect(Rect2(pr.position, pr.size - Vector2(0, 1)), Color8(200, 200, 200))
		if _mech_tab != null:
			d.draw_texture(_mech_tab, Vector2(r.end.x - 50, py - 21))
	return r


## La plaquita negra del título, con aire adentro.
func win_title(r: Rect2, title: String) -> void:
	var w: float = d._text_w(title) + 14
	var b := Rect2(roundf(r.get_center().x - w / 2.0), r.position.y + 8, w, 17)
	d.draw_rect(b, PB_INK)
	d.draw_rect(Rect2(b.position + Vector2(1, 1), b.size - Vector2(2, 2)), Color("#f8f8f8"))
	d.draw_rect(Rect2(b.position + Vector2(2, 2), b.size - Vector2(4, 4)), PB_INK)
	d._text(b.position + Vector2(7, 3), title, Color("#f8f8f8"))


## Un renglón de la ventana: nombre a la izquierda y valor a la derecha (◀ ▶ si está elegido).
func win_row(r: Rect2, y: float, label: String, value: String, sel: bool, label_col: Color = d.C_TEXT) -> void:
	var L := r.position.x + 22
	var R := r.end.x - 22
	if sel:
		d.draw_rect(Rect2(L - 4, y, R - L + 8, 11), Color(1, 1, 1, 0.55))
		_pb_corners(Rect2(L - 5, y - 1, R - L + 10, 12))
	var red := Color("#e03028")
	d._text(Vector2(L, y), label, red if sel else label_col)
	if value == "":
		return
	if sel:
		var vx: float = R - 6 - d._text_w(value)
		d._text(Vector2(vx, y), value, red)
		d.draw_colored_polygon(PackedVector2Array([Vector2(vx - 6, y + 5), Vector2(vx - 3, y + 2), Vector2(vx - 3, y + 8)]), red)
		d.draw_colored_polygon(PackedVector2Array([Vector2(R - 2, y + 2), Vector2(R - 2, y + 8), Vector2(R + 1, y + 5)]), red)
	else:
		d._text(Vector2(R - d._text_w(value), y), value, WIN_INK)


## El texto de la placa de ayuda, centrado (en dos renglones si no entra).
func win_help(r: Rect2, help_h: float, text: String) -> void:
	var py := r.end.y - 10 - help_h
	var maxw := r.size.x - 40
	var lines := [text]
	if d._text_w(text) > maxw:
		var words := text.split(" ")
		var best := 1
		var bd := INF
		for i in range(1, words.size()):       # el corte que deja los dos renglones más parejos
			var a := " ".join(words.slice(0, i))
			var b := " ".join(words.slice(i))
			var dd := absf(d._text_w(a) - d._text_w(b))
			if dd < bd:
				bd = dd
				best = i
		lines = [" ".join(words.slice(0, best)), " ".join(words.slice(best))]
	var y0 := py + (help_h - lines.size() * 10) / 2.0 - 1
	for i in lines.size():
		d._text(Vector2(roundf(r.get_center().x - d._text_w(lines[i]) / 2.0), roundf(y0 + i * 10)), lines[i], d.C_TEXT)


# ===========================================================================
# Estilo Pokémon Pinball (menús principales)
# ===========================================================================
# Fondo a rayas de color (naranja en Options, verde en el duelo libre), barra de título negra
# con una línea amarilla, cajas blancas a rayitas con la esquina redondeada y una pestaña
# amarilla arriba a la izquierda, y de cursor cuatro esquinas rojas que se abren y se cierran.

const PB_ORANGE := [Color("#f8a000"), Color("#f87000")]
const PB_GREEN := [Color("#58d068"), Color("#38b048")]
const PB_BLUE := [Color("#5890f0"), Color("#3870d8")]
const PB_RED := [Color("#f06858"), Color("#d84838")]
const PB_PURPLE := [Color("#9868d8"), Color("#7848b8")]
const PB_YELLOW := [Color("#f8e800"), Color("#f8d000")]
const PB_INK := Color("#202020")


func _pb_bg(cols: Array, r: Rect2 = Rect2()) -> void:
	if r.size == Vector2.ZERO:
		r = Rect2(0, 0, d.W, d.H)
	for y in int(r.size.y):
		d.draw_rect(Rect2(r.position.x, r.position.y + y, r.size.x, 1), cols[(y / 2) % 2])


## Barra negra de lado a lado con una línea amarilla y el título en el medio.
func _pb_title(y: float, title: String) -> void:
	d.draw_rect(Rect2(0, y, d.W, 5), PB_INK)
	d.draw_rect(Rect2(0, y + 2, d.W, 1), PB_YELLOW[0])
	var w: float = d._text_w(title)
	var bx := Rect2(floorf((d.W - w) / 2.0) - 6, y - 4, w + 12, 13)
	d.draw_rect(bx, PB_INK)
	d.draw_rect(bx.grow(-1), Color("#f8f8f8"))
	d.draw_rect(bx.grow(-2), PB_INK)
	d._text(Vector2(bx.position.x + 6, y - 3), title, Color("#f8f8f8"))


## Caja blanca a rayitas con las esquinas redondeadas; con `header`, una pestaña amarilla
## arriba a la izquierda (con el texto). Devuelve dónde empieza el contenido.
func _pb_box(r: Rect2, header: String = "", sel: bool = false) -> Rect2:
	var x := r.position.x
	var w := r.size.x
	for y in int(r.size.y):
		var cut := 0
		if y == 0 or y == int(r.size.y) - 1:
			cut = 2
		elif y == 1 or y == int(r.size.y) - 2:
			cut = 1
		d.draw_rect(Rect2(x + cut, r.position.y + y, w - 2 * cut, 1), Color("#f8f8f8") if y % 2 == 0 else Color("#e0e0e0"))
	var top := r.position.y
	if header != "":
		var hw: float = d._text_w(header) + 14
		for y in 10:
			var cut := 2 if y == 0 else (1 if y == 1 else 0)
			var slant := maxi(0, y - 1)       # la punta de la derecha baja en diagonal
			d.draw_rect(Rect2(x + cut, top + y, hw + 9 - slant - cut, 1), PB_YELLOW[(y / 2) % 2])
		d._text(Vector2(x + 5, top), header, PB_INK if sel else Color("#806000"))
		top += 11
	return Rect2(x + 3, top + 1, w - 6, r.end.y - top - 3)


## Cursor de selección: cuatro esquinas rojas en L con borde blanco que se abren y se cierran
## (tres cuadros: 0, 1 y 2 píxeles hacia afuera, y vuelta).
const PB_CORNER := Color("#ff2129")


func _pb_corners(r: Rect2) -> void:
	var step: int = [0, 1, 2, 1][int(Clock.ms() / 160) % 4]
	var a := r.grow(1 + step)
	var arm := clampf(roundf(minf(a.size.x, a.size.y) / 2.6), 3.0, 7.0)     # en renglones chicos, más cortas
	for cx in 2:
		for cy in 2:
			var x: float = a.position.x if cx == 0 else a.end.x - arm
			var y: float = a.position.y if cy == 0 else a.end.y - arm
			var vx: float = a.position.x if cx == 0 else a.end.x - 2     # brazo vertical
			var hy: float = a.position.y if cy == 0 else a.end.y - 2     # brazo horizontal
			d.draw_rect(Rect2(x - 1, hy - 1, arm + 2, 4), Color.WHITE)
			d.draw_rect(Rect2(vx - 1, y - 1, 4, arm + 2), Color.WHITE)
			d.draw_rect(Rect2(x, hy, arm, 2), PB_CORNER)
			d.draw_rect(Rect2(vx, y, 2, arm), PB_CORNER)


# ===========================================================================
# Lista de cartas de un mazo (desde la elección de mazo, con C)
# ===========================================================================
# Pokémon, Entrenadores y Energías con cuántas hay de cada una; a la derecha, el arte y los
# datos de la que está marcada.

var _dv := {}       # {"name", "from", "lines": [[cant, id] o ["", título]], "cur", "scroll"}
const DV_ROWS := 9


func _open_deck_cards(deck_name: String) -> void:
	var counts := {}
	var order: Array = []
	for id in Decks.get_deck(deck_name):
		if not counts.has(id):
			counts[id] = 0
			order.append(id)
		counts[id] += 1
	var lines: Array = []
	for grp in [["POKEMON", func(id): return CardDB.is_pokemon(id)], ["TRAINERS", func(id): return CardDB.is_trainer(id)],
			["ENERGY", func(id): return CardDB.is_energy(id)]]:
		var ids: Array = order.filter(grp[1])
		if ids.is_empty():
			continue
		var tot := 0
		for id in ids:
			tot += int(counts[id])
		lines.append(["", "%s  %d" % [grp[0], tot]])
		for id in ids:
			lines.append([int(counts[id]), id])
	_dv = {"name": deck_name, "from": d.free_popup, "lines": lines, "cur": 1, "scroll": 0}
	d.free_popup = "deck_cards"
	d.snd.play("ok")


func _deck_cards_input(k: int, accept: bool = false) -> void:
	var lines: Array = _dv["lines"]
	if accept:
		# Z: la ficha completa (la misma del duelo y el editor); con ◀▶ las demás cartas del mazo
		var entries: Array = []
		var idx: Array = []
		for i in lines.size():
			if str(lines[i][0]) != "":
				var cid: String = lines[i][1]
				entries.append(func(): return d.fichas._card_lines(cid, null))
				idx.append(i)
		d.fichas._open_info(entries, idx.find(_dv["cur"]), func(j: int):
			_dv["cur"] = idx[j]
			_dv["scroll"] = clampi(_dv["scroll"], idx[j] - DV_ROWS + 1, idx[j]))
		d.snd.play("ok")
		return
	if k != KEY_UP and k != KEY_DOWN:
		return
	var step := 1 if k == KEY_DOWN else -1
	var c: int = _dv["cur"]
	for _i in lines.size():
		c = (c + step + lines.size()) % lines.size()
		if str(lines[c][0]) != "":          # los títulos no se eligen
			break
	_dv["cur"] = c
	# que se vea también el título de su grupo si entra
	_dv["scroll"] = clampi(_dv["scroll"], c - DV_ROWS + 1, maxi(0, c - (1 if c > 0 and str(lines[c - 1][0]) == "" else 0)))
	d.snd.play("move")


func _draw_deck_cards() -> void:
	var win := Rect2(8, 16, d.W - 16, 128)
	d.draw_rect(Rect2(0, 0, d.W, d.H), Color(0, 0, 0, 0.35))
	d.draw_rect(win.grow(1), PB_INK)
	var inner := _pb_box(win, _dv["name"], true)
	var lines: Array = _dv["lines"]
	var lw := 136.0
	for row in DV_ROWS:
		var i: int = _dv["scroll"] + row
		if i >= lines.size():
			break
		var y := inner.position.y + 1 + row * 11
		var ln: Array = lines[i]
		if str(ln[0]) == "":
			d.imagenes._draw_tiny(Vector2(inner.position.x + 3, y + 3), str(ln[1]), Color("#806000"))
			d.draw_rect(Rect2(inner.position.x + 3 + str(ln[1]).length() * 4 + 2, y + 5, lw - str(ln[1]).length() * 4 - 8, 1), Color("#c0b080"))
			continue
		var r := Rect2(inner.position.x + 1, y - 1, lw, 11)
		if i == _dv["cur"]:
			d.draw_rect(r, Color("#f8f0a0"))
			_pb_corners(r)
		d._text(Vector2(inner.position.x + 4, y), "%d" % int(ln[0]), Color("#c03028"))
		d._text_fit(Vector2(inner.position.x + 16, y), CardDB.card_name(ln[1]), d.C_TEXT, lw - 18)
	if _dv["scroll"] > 0:
		d._text(Vector2(inner.position.x + lw - 6, inner.position.y - 1), "▲", d.C_DIM)
	if _dv["scroll"] + DV_ROWS < lines.size():
		d._text(Vector2(inner.position.x + lw - 6, inner.position.y + DV_ROWS * 11 - 9), "▼", d.C_DIM)
	# A la derecha: la carta marcada
	var id: String = lines[_dv["cur"]][1]
	var rx := inner.position.x + lw + 6
	var rw := inner.end.x - rx - 2
	var ir := Rect2(roundf(rx + (rw - 64) / 2.0), inner.position.y + 1, 64, 64)
	d.draw_rect(ir.grow(1), d.C_INK)
	d.imagenes._draw_card_image(ir, id)
	var nm := CardDB.card_name(id)
	d._text_fit(Vector2(rx, ir.end.y + 3), nm, d.C_TEXT, rw)
	var sub := ""
	if CardDB.is_pokemon(id):
		var types := CardDB.types(id)
		sub = "%s · %d HP" % [types[0] if not types.is_empty() else "", CardDB.hp(id)]
	elif CardDB.is_energy(id):
		sub = "Energy"
	else:
		sub = "Trainer"
	d.imagenes._draw_tiny(Vector2(rx, ir.end.y + 16), sub.to_upper(), d.C_DIM)
	d.imagenes._draw_tiny(Vector2(rx, ir.end.y + 24), str(id).to_upper(), d.C_DIM)



# ===========================================================================
# Tutorial: la lista de lecciones
# ===========================================================================

func _tutorial_input(k: int, accept: bool) -> void:
	var n: int = d.tutorial.lessons.size()
	match k:
		KEY_UP:
			d.tutorial_row = (d.tutorial_row + n - 1) % n
			d.snd.play("move")
		KEY_DOWN:
			d.tutorial_row = (d.tutorial_row + 1) % n
			d.snd.play("move")
		KEY_X, KEY_ESCAPE, KEY_BACKSPACE:
			d._go(func(): d.title_view = "", "blinds")
			d.snd.play("back")
			return
	if accept:
		d.snd.play("ok")
		var idx: int = d.tutorial_row
		d._go(func(): d.tutorial.start(idx), "battle")


var _mails := {}


## Papel de carta de R/S (mundo/propios/menu/carta_*.png) o null si no está.
func mail_tex(name: String) -> Texture2D:
	if not _mails.has(name):
		var img := ImgLoad.load("res://mundo/propios/menu/carta_%s.png" % name)
		_mails[name] = ImageTexture.create_from_image(img) if img != null else null
	return _mails[name]


## La plaquita negra del título de las pantallas con papel de carta.
func mail_title(at: Vector2, title: String) -> void:
	var w: float = d._text_w(title) + 14
	var b := Rect2(at, Vector2(w, 17))
	d.draw_rect(b, PB_INK)
	d.draw_rect(Rect2(b.position + Vector2(1, 1), b.size - Vector2(2, 2)), Color("#f8f8f8"))
	d.draw_rect(Rect2(b.position + Vector2(2, 2), b.size - Vector2(4, 4)), PB_INK)
	d._text(b.position + Vector2(7, 3), title, Color("#f8f8f8"))


## Corta un texto en renglones de hasta `width` px.
func wrap_lines(text: String, width: float) -> Array:
	var lines := [""]
	for w in text.split(" "):
		var t: String = (lines[-1] + " " + w).strip_edges()
		if d._text_w(t) > width and lines[-1] != "":
			lines.append(w)
		else:
			lines[-1] = t
	return lines


## Lecciones sobre el Retro Mail: la lista en la hoja cuadriculada y qué enseña la elegida en
## el recuadro punteado de abajo, al lado de los tres iniciales.
func _draw_tutorial_list() -> void:
	var paper := mail_tex("retro")
	if paper == null:
		_draw_tutorial_list_old()
		return
	d.draw_texture(paper, Vector2.ZERO)
	mail_title(Vector2(12, 8), "TUTORIAL")
	var ls: Array = d.tutorial.lessons
	const ROWS := 8
	var first := clampi(d.tutorial_row - ROWS + 1, 0, maxi(0, ls.size() - ROWS)) if d.tutorial_row >= ROWS else 0
	for r in mini(ROWS, ls.size()):
		var i := first + r
		var y := 28.0 + r * 10
		var sel: bool = i == d.tutorial_row
		var rr := Rect2(9, y - 1, 221, 11)
		d.raton.row(rr, func(): d.tutorial_row = i)
		if sel:
			d.draw_rect(rr, Color(1, 1, 1, 0.65))
			_pb_corners(rr)
		d._text(Vector2(13, y), "%d  %s" % [i + 1, str(ls[i].get("name", ""))], Color("#e03028") if sel else d.C_TEXT)
		if d.tutorial.done.has(str(ls[i].get("id", ""))):
			_draw_done_check(Vector2(216, y + 1))
	if first > 0:
		d._text(Vector2(206, 17), "▲", d.C_DIM)
	if first + ROWS < ls.size():
		d._text(Vector2(206, 104), "▼", d.C_DIM)
	# El recuadro punteado (más grande que el del papel, para que el texto entre con margen)
	var orange := Color8(240, 104, 40)
	d.draw_rect(Rect2(94, 111, 142, 47), orange)
	var dash := Color8(249, 233, 92)
	for x in range(97, 233, 3):
		d.draw_rect(Rect2(x, 113, 1, 1), dash)
		d.draw_rect(Rect2(x, 155, 1, 1), dash)
	for y in range(113, 156, 3):
		d.draw_rect(Rect2(97, y, 1, 1), dash)
		d.draw_rect(Rect2(232, y, 1, 1), dash)
	if d.tutorial_row < ls.size():
		var lines := wrap_lines(str(ls[d.tutorial_row].get("about", "")), 124)
		for k in mini(4, lines.size()):
			d._text(Vector2(103, 115 + k * 9), lines[k], Color("#f8f8f8"))
	d.imagenes._draw_tiny(Vector2(8, 152), "SPRITES BY KYLEDOVE", Color("#f8c8a0"))
	if d.title_msg != "":
		d.draw_rect(Rect2(0, 146, d.W, 14), PB_INK)


func _draw_tutorial_list_old() -> void:
	_pb_bg([Color("#58b0e8"), Color("#3890d0")])
	_pb_title(12, "TUTORIAL")
	var o := Rect2(14, 28, d.W - 28, 108)
	var oi := _pb_box(o, "LESSONS", true)
	var ls: Array = d.tutorial.lessons
	# Entran 4 renglones: si hay más lecciones, la lista se desplaza con el cursor
	const ROWS := 4
	var first := clampi(d.tutorial_row - ROWS + 1, 0, maxi(0, ls.size() - ROWS)) if d.tutorial_row >= ROWS else 0
	for r in mini(ROWS, ls.size()):
		var i := first + r
		var y := oi.position.y + 3 + r * 14
		var sel: bool = i == d.tutorial_row
		d.raton.row(Rect2(o.position.x + 5, y - 1, o.size.x - 10, 13), func(): d.tutorial_row = i)
		if sel:
			_pb_corners(Rect2(o.position.x + 5, y - 1, o.size.x - 10, 11))
		d._text(Vector2(o.position.x + 10, y), "%d  %s" % [i + 1, str(ls[i].get("name", ""))], Color("#c03028") if sel else d.C_TEXT)
		if d.tutorial.done.has(str(ls[i].get("id", ""))):
			_draw_done_check(Vector2(o.end.x - 17, y + 1))
	if first > 0:
		d._text(Vector2(o.end.x - 26, oi.position.y - 9), "▲", d.C_DIM)
	if first + ROWS < ls.size():
		d._text(Vector2(o.end.x - 26, oi.position.y + 3 + ROWS * 14 - 5), "▼", d.C_DIM)
	# Qué enseña la lección elegida (y quién la da)
	if d.tutorial_row < ls.size():
		var l: Dictionary = ls[d.tutorial_row]
		var about := "%s: %s" % [str(l.get("host", "lanette")).capitalize(), str(l.get("about", ""))]
		var yy := oi.position.y + 3 + ROWS * 14 + 2
		d._text_wrap(Vector2(o.position.x + 10, yy), about, o.size.x - 20, d.C_DIM)


## Tilde verde de lección terminada, dibujada (la fuente no tiene ✓).
func _draw_done_check(p: Vector2) -> void:
	var c := Color("#38a048")
	for o in [Vector2(0, 1), Vector2(1, 0)]:
		d.draw_line(p + Vector2(1, 4) + o, p + Vector2(3, 6) + o, d.C_INK, 2.0)
		d.draw_line(p + Vector2(3, 6) + o, p + Vector2(8, 1) + o, d.C_INK, 2.0)
	d.draw_line(p + Vector2(1, 4), p + Vector2(3, 6), c, 2.0)
	d.draw_line(p + Vector2(3, 6), p + Vector2(8, 1), c, 2.0)


# ===========================================================================
# Reportar un error y créditos (desde Options)
# ===========================================================================

const OPT_ROWS := 9               # Animations..Table, Text box, Card art, Report a bug, Credits
const CREDITS_ROWS := 9
var credits_scroll := 0
var report_msg := ""


func _draw_report() -> void:
	_pb_bg(PB_RED)
	_pb_title(12, "REPORT A BUG")
	var o := Rect2(10, 26, d.W - 20, 112)
	var oi := _pb_box(o, "HOW IT WORKS")
	var x := oi.position.x + 4
	var y := oi.position.y + 2
	var lines := ["Found a bug, or something that looks wrong?",
			"1. Press Z. The report page opens, with",
			"   the info of your last duel filled in.",
			"2. Tell what happened and send it.",
			"   Thank you!"]
	for ln in lines:
		d._text_fit(Vector2(x, y), ln, d.C_TEXT, oi.size.x - 8)
		y += 12
	y += 4
	d.draw_rect(Rect2(x - 2, y - 2, oi.size.x - 4, 1), Color("#c8c8c8"))
	d._text_fit(Vector2(x, y), _last_duel_line(), d.C_DIM, oi.size.x - 8)
	if report_msg != "":
		d._text_fit(Vector2(x, y + 12), report_msg, Color("#c03028"), oi.size.x - 8)
	d.raton.add(o, func(): d.raton.press(KEY_Z))


func _last_duel_line() -> String:
	var g: Game = d.game
	if g == null or g.log_lines.is_empty():
		return "No duel yet: it sends only the game info."
	var nm: Dictionary = d.border_names
	var who := "%s vs %s" % [nm.get("me", "You"), nm.get("rival", "Rival")] if not nm.is_empty() else "Last duel"
	return "%s · turn %d" % [who, g.turn_number]


## El texto del reporte: versión, plataforma y el registro de la última partida (las últimas
## `log_n` líneas).
func report_text(log_n := 60) -> String:
	var out: Array = []
	out.append("Advance EX TCG %s" % d.GAME_VERSION)
	out.append("Platform: %s%s" % [OS.get_name(), (" · " + str(JavaScriptBridge.eval("navigator.userAgent", true))) if OS.has_feature("web") else ""])
	var g: Game = d.game
	if g != null and not g.log_lines.is_empty():
		out.append("Duel: %s · rules: %s · phase %s" % [_last_duel_line(), g.rules.name, g.phase])
		out.append("--- Log (last %d lines) ---" % log_n)
		out.append_array(g.log_lines.slice(-log_n))
	return "\n".join(out)


## Abre el formulario con el reporte ya cargado (el vínculo tiene un largo máximo: van las
## últimas 25 líneas del registro) y además copia el reporte completo, por las dudas.
func send_report() -> void:
	DisplayServer.clipboard_set(report_text())
	if d.REPORT_URL == "":
		report_msg = "Copied! (the report page isn't set yet)"
		return
	var short := report_text(25)
	if short.length() > 1800:
		short = short.right(1800)
	var url: String = d.REPORT_URL + "&" + d.REPORT_ENTRY + "=" + short.uri_encode()
	report_msg = "The report page opened in your browser."
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.open(%s, '_blank')" % JSON.stringify(url), true)
	else:
		OS.shell_open(url)


func _credit_lines() -> Array:
	var raw = JSON.parse_string(FileAccess.get_file_as_string("res://data/creditos.json"))
	var out: Array = []
	if raw is Dictionary:
		for sec in raw.get("secciones", []):
			if str(sec.get("titulo", "")) != "":
				out.append({"t": str(sec["titulo"]), "head": true})
			for ln in sec.get("lineas", []):
				for w in d._wrap(str(ln), d.W - 40):
					out.append({"t": w, "head": false})
			out.append({"t": "", "head": false})
	return out


func _draw_credits() -> void:
	_pb_bg(PB_BLUE)
	_pb_title(12, "CREDITS")
	var o := Rect2(10, 26, d.W - 20, 116)
	var oi := _pb_box(o, "ADVANCE EX TCG")
	var lines := _credit_lines()
	credits_scroll = clampi(credits_scroll, 0, maxi(0, lines.size() - CREDITS_ROWS))
	for i in CREDITS_ROWS:
		var k := credits_scroll + i
		if k >= lines.size():
			break
		var ln: Dictionary = lines[k]
		d._text(Vector2(oi.position.x + 4, oi.position.y + 2 + i * 11), ln["t"], Color("#3058c0") if ln["head"] else d.C_TEXT)
	if credits_scroll > 0:
		d._text(Vector2(o.end.x - 12, o.position.y + 1), "▲", d.C_DIM)
	if credits_scroll + CREDITS_ROWS < lines.size():
		d._text(Vector2(o.end.x - 12, o.end.y - 12), "▼", d.C_DIM)
