extends Node2D
## Marco alrededor de la pantalla, como el del Super Game Boy o el de las GBA en otras
## consolas: la pantalla del juego (240x160) va en el medio de una de 320x224.
##
## En un duelo el marco lleva la información que antes estaba sobre la mesa:
##   arriba   el panel del rival (marco rojo) y abajo el tuyo (marco azul), estilo cartel de
##            Pokémon Pinball: nombre, premios (Poké Balls que giran de vez en cuando), mano,
##            mazo, descarte y tres bolitas con las acciones de una vez por turno (unir
##            Energía, retirarse, jugar un Supporter), que se apagan al usarlas;
##   izquierda el Estadio en juego: un paisaje animado y su nombre de costado;
##   derecha  el turno y los controles.
## Fuera del duelo el borde es negro. Los marcos PNG opcionales (mundo/propios/
## marcos_pantalla/) siguen funcionando si algún día se vuelven a usar.

const FW := 320
const FH := 224
const OFF := Vector2(40, 32)        # dónde va la pantalla del juego adentro del marco
const DIRS := ["res://mundo/propios/marcos_pantalla", "user://mundo/propios/marcos_pantalla"]
const FADE := 0.6                   # segundos del fundido

var d                               # la escena del duelo
var cur := ""                       # marco que se ve (o se está yendo)
var alpha := 0.0
var _tex := {}


var _last_ms := -1


func _process(_delta: float) -> void:
	if not visible:
		return
	# El tiempo, del reloj del juego (así las animaciones del marco van a velocidad real)
	var now := Clock.ms()
	var delta := 0.0 if _last_ms < 0 else clampf((now - _last_ms) / 1000.0, 0.0, 0.25)
	_last_ms = now
	var want := _wanted()
	if want != cur:
		alpha = maxf(0.0, alpha - delta / FADE)       # primero se va el que estaba
		if alpha <= 0.0:
			cur = want
	elif cur != "":
		alpha = minf(1.0, alpha + delta / FADE)
	_tick(delta)
	queue_redraw()


## El marco que corresponde ahora (los marcos por rivalidad se sacaron: borde liso).
func _wanted() -> String:
	return ""


func _frame_tex(name: String) -> Texture2D:
	if name == "":
		return null
	if not _tex.has(name):
		var tex: Texture2D = null
		for dir in DIRS:
			var p: String = "%s/%s.png" % [dir, name]
			if tex == null and ImgLoad.exists(p):
				var img := ImgLoad.load(p)
				if img != null and not img.is_empty():
					tex = ImageTexture.create_from_image(img)
		_tex[name] = tex
	return _tex[name]


## ¿Hay un duelo en pantalla para mostrar su información en el marco?
func info_on() -> bool:
	return visible and d != null and d.mode == "duel" and d.game != null


func _draw() -> void:
	if info_on():
		_draw_duel_border()
	else:
		var c := Color.BLACK
		draw_rect(Rect2(0, 0, FW, OFF.y), c)
		draw_rect(Rect2(0, OFF.y + 160, FW, FH - OFF.y - 160), c)
		draw_rect(Rect2(0, OFF.y, OFF.x, 160), c)
		draw_rect(Rect2(OFF.x + 240, OFF.y, FW - OFF.x - 240, 160), c)
	var tex := _frame_tex(cur)
	if tex != null and alpha > 0.0:
		draw_texture(tex, Vector2.ZERO, Color(1, 1, 1, alpha))


# ===========================================================================
# El marco del duelo
# ===========================================================================
const C_BG := Color8(10, 18, 52)
const C_STRIPE := Color8(8, 14, 40)
const C_INK := Color8(40, 40, 56)
const C_PAPER := Color8(248, 248, 248)
const C_FAINT := Color8(224, 224, 248)
const C_GOLD := Color8(248, 216, 56)
const C_LIGHT := Color8(184, 200, 248)
const C_DIM := Color8(120, 140, 200)
# Rival: marco rojo; vos: marco azul (los rótulos van del color del marco)
const SIDE := {
	"rival": {"frame": Color8(216, 40, 56), "light": Color8(248, 136, 144), "label": Color8(248, 0, 96)},
	"me": {"frame": Color8(48, 112, 240), "light": Color8(120, 176, 248), "label": Color8(48, 112, 240)},
}
# Las acciones de una vez por turno: unir Energía, retirarse, jugar un Supporter
const ACTS := [[Color8(248, 208, 48), Color8(96, 84, 40)], [Color8(72, 152, 248), Color8(40, 60, 96)],
		[Color8(240, 104, 64), Color8(96, 52, 44)]]
const ACT_FADE := 0.35              # segundos que tarda una bolita en apagarse o prenderse
const CONTROLS := [["Z", "OK"], ["X", "BACK"], ["C", "INFO"], ["B", "TABLE"], ["M", "HAND"],
		["D", "DISCARD"], ["Tab", "LOG"]]

var _xoff := Vector2.ZERO           # desplazamiento de la columna del Estadio (mientras entra)
var _info_t := 0.0                  # segundos desde que empezó el duelo en pantalla (entrada)
var _tint := 0.0                    # 0 = tu turno (azul), 1 = turno del rival (bordó)
var _sweep_t := -1.0                # brillo que recorre tu panel al empezar tu turno
const ENTER_S := 0.5                # lo que tarda el marco en entrar
const TINT_S := 0.4                 # fundido del color del turno
const SWEEP_S := 0.45
const C_BG_RIVAL := Color8(44, 14, 28)
const C_STRIPE_RIVAL := Color8(34, 10, 22)
var _act_lv := {}                   # "jugador:acción" -> brillo que se ve (0 apagada, 1 prendida)
var _balls := {}                    # ángulo -> textura de la Poké Ball de premio
var _band_dy := 0.0                  # corrimiento de la banda que se está dibujando (al entrar)
var _wobble := {}                   # la Poké Ball que gira ahora: {"p", "i", "t"}
var _next_wobble := 6.0


func _tick(delta: float) -> void:
	if not info_on():
		_wobble = {}
		_info_t = 0.0
		_st_tick(delta, "")
		return
	var g = d.game
	_info_t += delta
	if not d.entry.is_empty() and d.entry["stage"] != "fly":
		_info_t = 0.0                    # la entrada al duelo: las barras esperan a la Z
	var want_tint := 1.0 if g.current != d.human else 0.0
	if want_tint == 0.0 and _tint > 0.5 and _sweep_t < 0.0:
		_sweep_t = 0.0                  # empieza tu turno: un brillo recorre tu panel
	_tint = move_toward(_tint, want_tint, delta / TINT_S)
	if _sweep_t >= 0.0:
		_sweep_t += delta
		if _sweep_t > SWEEP_S:
			_sweep_t = -1.0
	for p in g.players:
		var used := [p.energy_attached, p.retreated, p.supporter_played]
		for k in 3:
			var key := "%d:%d" % [p.index, k]
			var want := 0.0 if used[k] else 1.0
			var lv: float = _act_lv.get(key, want)
			_act_lv[key] = move_toward(lv, want, delta / ACT_FADE)
	# De vez en cuando, una Poké Ball de premio al azar gira un poco
	if _wobble.is_empty():
		_next_wobble -= delta
		if _next_wobble <= 0.0:
			_next_wobble = randf_range(8.0, 15.0)
			var p = g.players[randi() % 2]
			if p.prizes.size() > 0:
				_wobble = {"p": p.index, "i": randi() % p.prizes.size(), "t": 0.0}
	else:
		_wobble["t"] += delta
		if _wobble["t"] >= WOBBLE.size() * 0.06:
			_wobble = {}
	_st_tick(delta, g.stadium)


func _draw_duel_border() -> void:
	# Al empezar el duelo el fondo aparece desde negro y los paneles y columnas entran
	# deslizándose desde los bordes; el fondo toma el color de quien juega (azul / bordó)
	var e := 1.0 - pow(1.0 - clampf(_info_t / ENTER_S, 0.0, 1.0), 3.0)
	var bg := C_BG.lerp(C_BG_RIVAL, _tint)
	var stripe := C_STRIPE.lerp(C_STRIPE_RIVAL, _tint)
	var fade := clampf(_info_t / (ENTER_S * 0.6), 0.0, 1.0)
	bg = Color.BLACK.lerp(bg, fade)
	stripe = Color.BLACK.lerp(stripe, fade)
	# El fondo alrededor de la pantalla del juego (la del medio no se tapa)
	draw_rect(Rect2(0, 0, FW, OFF.y), bg)
	draw_rect(Rect2(0, OFF.y + 160, FW, FH - OFF.y - 160), bg)
	draw_rect(Rect2(0, OFF.y, OFF.x, 160), bg)
	draw_rect(Rect2(OFF.x + 240, OFF.y, FW - OFF.x - 240, 160), bg)
	# Rayado de las columnas
	for y in range(int(OFF.y), int(OFF.y) + 160, 4):
		draw_rect(Rect2(0, y, OFF.x - 1, 1), stripe)
		draw_rect(Rect2(OFF.x + 241, y, FW - OFF.x - 241, 1), stripe)
	var g = d.game
	var me = g.players[d.human]
	var opp = g.players[1 - d.human]
	_band_dy = roundf(-30.0 * (1.0 - e))
	draw_set_transform(Vector2(0, _band_dy))
	_draw_band(1, opp, "rival")
	_band_dy = roundf(30.0 * (1.0 - e))
	draw_set_transform(Vector2(0, _band_dy))
	_draw_band(FH - 29, me, "me")
	_band_dy = 0.0
	draw_set_transform(Vector2.ZERO)
	d.anim_cartas._draw_prize_deal(self, OFF)      # el reparto de los Premios va sobre la barra
	d.anim_cartas._draw_toss_flight(self, OFF)     # y las cartas que caen en el descarte
	d.anim_cartas._draw_trainer_exit(self, OFF)    # y el Entrenador jugado, al final de su vuelo
	d.anim_pokemon._draw_entry(self, OFF)          # y los íconos que vuelan a su barra
	if _sweep_t >= 0.0:
		var sx := -40.0 + (FW + 80.0) * (_sweep_t / SWEEP_S)
		var top := FH - 26.0
		draw_colored_polygon(PackedVector2Array([Vector2(sx, top), Vector2(sx + 14, top),
				Vector2(sx + 4, top + 22), Vector2(sx - 10, top + 22)]), Color(1, 1, 1, 0.35))
	_xoff = Vector2(roundf(-40.0 * (1.0 - e)), 0)
	draw_set_transform(_xoff)
	_draw_stadium_column()
	_xoff = Vector2.ZERO
	draw_set_transform(Vector2(roundf(40.0 * (1.0 - e)), 0))
	_draw_controls_column()
	draw_set_transform(Vector2.ZERO)
	if d.tutorial != null and d.tutorial.active:          # lo que señala Lanette en el marco
		d.tutorial.draw_points_on(self, d.tutorial.overlay_points())


# --- Texto ------------------------------------------------------------------
func _t(pos: Vector2, s: String, c: Color, shadow := Color(0, 0, 0, 0)) -> void:
	var p := (pos + Vector2(0, d.TEXT_BASE)).floor()
	if shadow.a > 0:
		for o: Vector2 in [Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
			draw_string(d.font, p + o, s, HORIZONTAL_ALIGNMENT_LEFT, -1, d.FONT_SIZE, shadow)
	draw_string(d.font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, d.FONT_SIZE, c)


func _tw(s: String) -> float:
	return d._text_w(s)


## Letra chica: la de 3x5 de las etiquetas del juego (mayúsculas, 4 píxeles por letra).
func _tiny_w(s: String) -> float:
	return s.length() * 4 - 1


func _tiny_t(pos: Vector2, s: String, c: Color) -> void:
	var x := pos.x
	for ch in s.to_upper():
		var g: Array = d.imagenes.TINY.get(ch, [])
		for row in g.size():
			for col in 3:
				if g[row][col] == "1":
					draw_rect(Rect2(x + col, pos.y + row, 1, 1), c)
		x += 4


# --- Paneles de los jugadores -----------------------------------------------
## Un panel estilo cartel de Pinball: marco de color con borde claro por dentro, papel blanco
## y medias Poké Balls tenues en las puntas. Se arma una vez como imagen.
var _panels := {}


func _panel_tex(side: String, size: Vector2i) -> Texture2D:
	if _panels.has(side):
		return _panels[side]
	var st: Dictionary = SIDE[side]
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var w := size.x
	var h := size.y
	img.fill_rect(Rect2i(2, 0, w - 4, h), st["frame"])
	img.fill_rect(Rect2i(0, 2, w, h - 4), st["frame"])
	img.fill_rect(Rect2i(1, 1, w - 2, h - 2), st["frame"])
	img.fill_rect(Rect2i(2, 2, w - 4, h - 4), st["light"])
	img.fill_rect(Rect2i(3, 3, w - 6, h - 6), C_PAPER)
	# Medias Poké Balls en las puntas, cortadas contra el borde
	var cy := h / 2.0
	for cx in [0.0, float(w)]:
		for y in range(3, h - 3):
			for x in range(3, w - 3):
				var dx: float = x + 0.5 - float(cx)
				var dy := y + 0.5 - cy
				var dd := sqrt(dx * dx + dy * dy)
				if dd > 15.0:
					continue
				var col := C_FAINT
				if absf(dy) <= 1.0 or (dd > 5.0 and dd < 9.0):
					col = C_PAPER
				img.set_pixel(x, y, col)
	_panels[side] = ImageTexture.create_from_image(img)
	return _panels[side]


## Íconos chiquitos al lado de HAND, DECK y DISCARD: la mano (tres cartas en abanico), el
## mazo (dorsos apilados) y el descarte (una carta gris tirada, de costado).
func _counter_icon(k: int, o: Vector2, col: Color) -> void:
	var ink := Color8(40, 40, 56)
	match k:
		0:
			for i in 3:
				var r := Rect2(o + Vector2(i * 2, 1 - (1 if i == 1 else 0)), Vector2(4, 7))
				draw_rect(r, ink)
				draw_rect(r.grow(-1), Color.WHITE if i == 2 else Color8(232, 232, 240))
		1:
			for i in 2:
				var r := Rect2(o + Vector2(1 - i, i), Vector2(6, 8))
				draw_rect(r, ink)
				draw_rect(r.grow(-1), Color8(56, 96, 200))
			draw_rect(Rect2(o + Vector2(2, 3), Vector2(2, 2)), Color8(248, 208, 48))
		2:
			draw_set_transform(Vector2(0, _band_dy) + o + Vector2(3, 5), -0.35, Vector2.ONE)
			draw_rect(Rect2(-3, -4, 6, 8), ink)
			draw_rect(Rect2(-2, -3, 4, 6), Color8(176, 176, 188))
			draw_set_transform(Vector2(0, _band_dy))
			draw_rect(Rect2(o + Vector2(-1, 8), Vector2(8, 1)), col.darkened(0.2))


func _draw_band(y0: float, p, side: String) -> void:
	var st: Dictionary = SIDE[side]
	draw_texture(_panel_tex(side, Vector2i(FW - 2, 28)), Vector2(1, y0))
	var y := y0 + 3
	# Ícono del jugador (el de su cuenta; la máquina, su ícono de CPU)
	var ir := Rect2(6, y0 + 3, 22, 22)
	if not d.entry.is_empty() and float(d.entry.get("fly", 0.0)) < d.ENTRY_FLY:
		draw_rect(ir.grow(1), C_INK)          # el ícono todavía viene volando
	else:
		_draw_player_icon(ir, str(d.border_icons.get(side, "")))
	var tx := ir.end.x + 4
	var who := "RIVAL" if side == "rival" else "YOU"
	_t(Vector2(tx, y), who, st["label"])
	# Reloj del turno (online): solo en la franja del que juega; rojo y titilando al final
	if d.turn_clock >= 0.0 and d.game != null and p.index == d.game.current and d.game.phase != "over":
		_clock_pill(Vector2(tx + _tw(who) + 5, y), d.turn_clock)
	var nm: String = d.border_names.get(side, "")
	if nm != "":
		while nm.length() > 1 and _tw(nm) > 118 - tx:
			nm = nm.left(-1)
		_t(Vector2(tx, y + 11), nm, C_INK)
	# Premios: 3 x 2, con el título en letra chica arriba
	var px := 126.0
	_tiny_t(Vector2(px + 1, y0 + 2), "PRIZES", st["label"])
	var shown: int = clampi(p.prizes.size() + int(d.prize_adj[p.index]), 0, 6)
	for i in 6:
		var pos := Vector2(px + (i % 3) * 10, y0 + 9 + (i / 3) * 9)
		var pop: float = d.anim_cartas.prize_pop(p.index, i)
		if pop > 0.0 and i < shown:
			# la carta que llega llena su Poké Ball: rebota un poco más grande y destella
			var sc := 1.0 + 0.6 * sin(pop * PI)
			var btx := _ball_tex(0)
			var sz := Vector2(btx.get_width(), btx.get_height()) * sc
			draw_texture_rect(btx, Rect2((pos + Vector2(4, 4) - sz / 2.0).round(), sz.round()), false)
			if pop < 0.5:
				draw_arc(pos + Vector2(4, 4), 6.0, 0, TAU, 16, Color.WHITE, 1.0)
			continue
		if i < shown:
			var ang := 0
			var dx := 0
			if not _wobble.is_empty() and _wobble["p"] == p.index and _wobble["i"] == i:
				ang = WOBBLE[mini(int(_wobble["t"] / 0.06), WOBBLE.size() - 1)]
				dx = roundi(ang / 20.0)
			draw_texture(_ball_tex(ang), pos + Vector2(dx, 0))
		else:
			draw_arc(pos + Vector2(4, 4), 3.5, 0, TAU, 16, Color8(184, 184, 200), 1.0)
	# Mano, mazo y descarte
	var vals := [["HAND", p.hand.size() - int(d.hand_pending[p.index])], ["DECK", p.deck.size()],
			["DISCARD", p.discard.size() - d.anim_cartas.discard_pending(p.index)]]
	for k in 3:
		var x := 166.0 + k * 40
		_counter_icon(k, Vector2(x, y + 2), st["label"])
		x += 9.0
		_t(Vector2(x, y), vals[k][0], st["label"])
		var by := 0.0
		var bump: float = -9.0
		if k == 0:
			bump = d.hand_bump[p.index]
		elif k == 2:
			bump = d.discard_bump[p.index]
		var bt: float = Clock.ms() / 1000.0 - bump
		if bt >= 0.0 and bt < 0.25:
			by = -roundf(sin(bt / 0.25 * PI) * 3.0)      # llegó una carta: el número salta
		_t(Vector2(x, y + 11 + by), str(vals[k][1]), C_INK)
	# Las tres acciones de una vez por turno, una abajo de la otra
	for k in 3:
		var lv: float = _act_lv.get("%d:%d" % [p.index, k], 1.0)
		var on: Color = ACTS[k][0]
		var off: Color = ACTS[k][1]
		var c := off.lerp(on, lv)
		var cpos := Vector2(306, y0 + 6 + k * 8)
		draw_circle(cpos + Vector2(1, 1), 3.5, Color.BLACK)
		draw_circle(cpos, 3.5, Color8(24, 24, 32))
		draw_circle(cpos, 2.7, c)
		if lv > 0.5:
			draw_rect(Rect2(cpos + Vector2(-1, -2), Vector2(1, 1)), c.lerp(Color.WHITE, (lv - 0.5) * 2.0))


func _draw_player_icon(r: Rect2, id: String) -> void:
	draw_rect(r.grow(1), C_INK)
	if id == "cpu":
		# la máquina: una pantallita de consola
		draw_rect(r, Color8(88, 96, 120))
		var sr := Rect2(r.position + Vector2(3, 4), Vector2(16, 11))
		draw_rect(sr.grow(1), C_INK)
		draw_rect(sr, Color8(168, 192, 104))
		draw_rect(Rect2(sr.position + Vector2(3, 3), Vector2(3, 3)), C_INK)
		draw_rect(Rect2(sr.position + Vector2(10, 3), Vector2(3, 3)), C_INK)
		draw_rect(Rect2(r.position + Vector2(6, 17), Vector2(10, 2)), C_INK)
		return
	var tex: Texture2D = d.cuenta.icon_tex(id, int(r.size.x)) if d.cuenta != null else null
	if tex != null:
		draw_texture(tex, r.position)
		return
	# Sin ícono: una Poké Ball
	draw_rect(r, Color8(200, 216, 240))
	var c := r.get_center()
	var rad := r.size.x * 0.34
	draw_circle(c, rad + 1, C_INK)
	draw_circle(c, rad, Color.WHITE)
	var pts := PackedVector2Array()
	for a in 13:
		pts.append(c + Vector2(cos(PI + a * PI / 12.0), sin(PI + a * PI / 12.0)) * rad)
	draw_colored_polygon(pts, Color8(232, 48, 48))
	draw_rect(Rect2(c.x - rad, c.y - 1, rad * 2, 2), C_INK)
	draw_circle(c, 2.5, C_INK)
	draw_circle(c, 1.5, Color.WHITE)


# --- Poké Balls de premio (dibujadas en píxeles, con su giro) ---------------
const WOBBLE := [-20, -40, -20, 0, 20, 40, 20, 0, -20, 0]


func _ball_tex(ang: int) -> Texture2D:
	if not _balls.has(ang):
		_balls[ang] = ImageTexture.create_from_image(_ball_img(ang))
	return _balls[ang]


## Una Poké Ball de 8x8 girada `ang` grados: cada píxel toma el color que más ocupa
## (muestreando 8x8 puntos), así la franja y el botón se leen a ese tamaño.
func _ball_img(ang: int) -> Image:
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	var a := deg_to_rad(ang)
	var ink := Color8(40, 40, 56)
	var red := Color8(232, 48, 48)
	for y in 8:
		for x in 8:
			var cnt := {}
			for j in 8:
				for i in 8:
					var px := x + (i + 0.5) / 8.0 - 4.0
					var py := y + (j + 0.5) / 8.0 - 4.0
					var c := _ball_sample(px, py, a, 4.0, ink, red)
					cnt[c] = cnt.get(c, 0) + 1
			var best: Color = Color(0, 0, 0, 0)
			var bn := -1
			for c in cnt:
				if cnt[c] > bn:
					bn = cnt[c]
					best = c
			if best.a == 0 and bn < 39:
				var bn2 := -1
				for c in cnt:
					if c.a > 0 and cnt[c] > bn2:
						bn2 = cnt[c]
						best = c
			img.set_pixel(x, y, best)
	return img


func _ball_sample(px: float, py: float, a: float, R: float, ink: Color, red: Color) -> Color:
	var r := sqrt(px * px + py * py)
	if r > R:
		return Color(0, 0, 0, 0)
	if r > R - 0.8:
		return ink
	var u := px * cos(a) + py * sin(a)
	var v := -px * sin(a) + py * cos(a)
	var rb := sqrt(u * u + v * v)
	if rb < 0.75:
		return C_PAPER
	if rb < 1.25 or absf(v) < 0.45:
		return ink
	return red if v < 0 else C_PAPER


# --- Columna derecha: turno y controles -------------------------------------
func _draw_controls_column() -> void:
	var cx := 300.0
	_t(Vector2(cx - _tw("TURN") / 2.0, 34), "TURN", C_GOLD)
	var n := str(maxi(1, int(d.game.turn_number)))
	_t(Vector2(cx - _tw(n) / 2.0, 45), n, Color.WHITE)
	var y0 := 62.0
	if d.match_clock >= 0.0:
		# Tiempo que le queda a la partida (online), debajo del número de turno
		var mt := _mmss(d.match_clock)
		var low: bool = d.match_clock <= 120.0
		_tiny_t(Vector2(roundf(cx - _tiny_w("TIME") / 2.0), 57), "TIME", C_GOLD)
		_t(Vector2(cx - _tw(mt) / 2.0, 63), mt, Color8(248, 112, 88) if low else Color.WHITE)
		y0 = 78.0
	for i in CONTROLS.size():
		var y := y0 + i * (18.0 if y0 < 70.0 else 16.0)
		var k: String = CONTROLS[i][0]
		var w := _tiny_w(k) + 5
		var x := roundf(cx - (w + 1) / 2.0)
		draw_rect(Rect2(x + 1, y + 1, w + 1, 9), Color.BLACK)
		draw_rect(Rect2(x, y, w + 1, 9), C_LIGHT)
		draw_rect(Rect2(x + 1, y + 1, w - 1, 7), Color8(48, 88, 184))
		_tiny_t(Vector2(x + 3, y + 2), k, Color.WHITE)
		var lab: String = CONTROLS[i][1]
		_tiny_t(Vector2(roundf(cx - _tiny_w(lab) / 2.0), y + 11), lab, C_LIGHT)


# --- Columna izquierda: el Estadio ------------------------------------------
# Un paisaje de 36x32 (con su borde) por Estadio, animado: mundo/propios/estadios_sprites/
# NN.png (los cuadros distintos, uno al lado del otro) y estadios.json (qué cuadro va en cada
# momento y qué paisaje le toca a cada Estadio). Si no están, va el dibujo de la carta.
const ST_DIRS := ["res://mundo/propios/estadios_sprites", "user://mundo/propios/estadios_sprites"]
const ST_POS := Vector2(2, 36)
const ST_SIZE := Vector2(36, 32)
const ST_STEP := 0.06               # segundos por cuadro al aparecer / irse la carta
const NAME_STEP := 0.033            # segundos por cada 13 píxeles del nombre que se revela

var _st_meta = null                 # estadios.json
var _st_tex := {}                   # número de paisaje -> textura con sus cuadros
var _st_shown := ""                 # el Estadio que se ve
var _st_phase := ""                 # "in" (aparece), "out" (se va) o "" (quieto)
var _st_t := 0.0
var _st_clock := 0.0


func _st_tick(delta: float, want: String) -> void:
	_st_clock += delta
	_st_t += delta
	if _st_phase == "out":
		if _st_t >= ST_STEP * 4:
			_st_shown = want
			_st_phase = "in" if want != "" else ""
			_st_t = 0.0
	elif want != _st_shown:
		if _st_shown != "":
			_st_phase = "out"
		else:
			_st_shown = want
			_st_phase = "in"
		_st_t = 0.0
	elif _st_phase == "in" and _st_t >= ST_STEP * 4 + NAME_STEP * 10:
		_st_phase = ""


func _st_load_meta() -> void:
	if _st_meta != null:
		return
	_st_meta = {}
	for dir in ST_DIRS:
		var p: String = dir + "/estadios.json"
		if FileAccess.file_exists(p):
			var j = JSON.parse_string(FileAccess.get_file_as_string(p))
			if j is Dictionary:
				_st_meta = j
				return


func _st_sprite_tex(n: int) -> Texture2D:
	if not _st_tex.has(n):
		var tex: Texture2D = null
		for dir in ST_DIRS:
			var p: String = "%s/%02d.png" % [dir, n]
			if tex == null and ImgLoad.exists(p):
				var img := ImgLoad.load(p)
				if img != null and not img.is_empty():
					tex = ImageTexture.create_from_image(img)
		_st_tex[n] = tex
	return _st_tex[n]


## El cuadro del paisaje del Estadio que toca ahora: [textura, región] o [] si no hay.
func _st_frame(card_id: String) -> Array:
	_st_load_meta()
	var name := CardDB.card_name(card_id)
	var n := int(_st_meta.get("stadiums", {}).get(name, 0))
	if n <= 0:
		return []
	var tex := _st_sprite_tex(n)
	if tex == null:
		return []
	var info: Dictionary = _st_meta.get("sprites", {}).get(str(n), {})
	var seq: Array = info.get("seq", [0])
	var ms := float(_st_meta.get("ms", 150)) / 1000.0
	var fi := int(seq[int(_st_clock / ms) % seq.size()]) if d.animations_on else int(seq[0])
	return [tex, Rect2(fi * ST_SIZE.x, 0, ST_SIZE.x, ST_SIZE.y)]


## Dibuja el paisaje (o, sin paisaje, la imagen de la carta) en el rectángulo r.
func _st_draw_face(r: Rect2, card_id: String) -> void:
	var fr := _st_frame(card_id)
	if not fr.is_empty():
		draw_texture_rect_region(fr[0], r, fr[1])
	else:
		# Sin paisaje: una carta gris con una franja naranja (como las cartas de Estadio)
		draw_rect(r, Color8(8, 8, 8))
		draw_rect(r.grow(-1), Color8(200, 200, 208))
		draw_rect(Rect2(r.position + Vector2(3, r.size.y * 0.7), Vector2(r.size.x - 6, 2)), Color8(232, 120, 48))


func _draw_stadium_column() -> void:
	if _st_shown == "":
		return
	var id := _st_shown
	var base := ST_POS + Vector2(0, ST_SIZE.y)      # abajo a la izquierda
	var k := 4                                       # cuadro de la aparición (4 = quieto)
	if _st_phase == "in":
		k = mini(int(_st_t / ST_STEP), 4)
	elif _st_phase == "out":
		k = 3 - mini(int(_st_t / ST_STEP), 3)
	var shadow := Color8(80, 80, 88)
	match k:
		0:      # una raya en el piso
			draw_rect(Rect2(base.x + 3, base.y - 2, ST_SIZE.x - 4, 1), shadow)
			draw_rect(Rect2(base.x + 1, base.y - 1, ST_SIZE.x - 3, 1), shadow)
		1:      # acostada, vista desde arriba
			_st_para(base, Vector2(ST_SIZE.x, 0), Vector2(4, -8), id, true)
		2:      # levantándose
			_st_para(base, Vector2(ST_SIZE.x, 0), Vector2(2, -(ST_SIZE.y - 2)), id, false)
		_:
			draw_rect(Rect2(ST_POS + Vector2(1, 1), ST_SIZE), Color.BLACK)
			_st_draw_face(Rect2(ST_POS, ST_SIZE), id)
			if k == 3:      # el destello del borde al quedar derecha
				draw_rect(Rect2(ST_POS, Vector2(ST_SIZE.x, 1)), Color.WHITE)
				draw_rect(Rect2(ST_POS, Vector2(1, ST_SIZE.y)), Color.WHITE)
			if d.stadium_ready and fmod(_st_clock, 1.0) < 0.6:
				# En tu turno, si el Estadio tiene un efecto que podés usar, titila su borde
				draw_rect(Rect2(ST_POS - Vector2(1, 1), ST_SIZE + Vector2(2, 2)), C_GOLD, false, 1.0)
	if k < 4 or _st_phase == "out":
		return
	# El nombre de costado, de abajo hacia arriba, y la franja del dueño
	var name := CardDB.card_name(id)
	var nw := _tw(name)
	var bottom := 188.0
	var room := bottom - (ST_POS.y + ST_SIZE.y + 6)
	var reveal := room
	if _st_phase == "in":
		reveal = clampf((_st_t - ST_STEP * 4) / NAME_STEP * 13.0, 0.0, room)
	var owner: int = int(d.game.get("stadium_owner")) if d.game.get("stadium_owner") != null else -1
	var oc: Color = SIDE["me"]["frame"] if owner == d.human else SIDE["rival"]["frame"]
	var shown_w := minf(minf(nw, room), reveal)
	if owner >= 0:
		draw_rect(Rect2(7, bottom - shown_w, 2, shown_w), oc)
	draw_set_transform(Vector2(13, bottom) + _xoff, -PI / 2.0)
	if nw <= room:
		_t_clip(Vector2.ZERO, name, Color.WHITE, reveal)
	else:
		# No entra: desfila
		var over := nw - room
		var cyc := 1.8 + over * 0.05
		var t := fmod(_st_clock, cyc * 2.0)
		var off := clampf((t - 0.9) / (cyc - 1.8) * over, 0.0, over) if t < cyc else clampf(over - (t - cyc - 0.9) / (cyc - 1.8) * over, 0.0, over)
		_t_clip(Vector2(-off, 0), name, Color.WHITE, reveal, off, room)
	draw_set_transform(_xoff)


## Texto que solo se ve entre x0 y x0+w (y hasta `reveal` píxeles): letra por letra.
func _t_clip(pos: Vector2, s: String, c: Color, reveal: float, x0 := 0.0, w := 9999.0) -> void:
	var x := pos.x
	for ch in s:
		var cw := _tw(ch)
		if x >= x0 - 0.5 and x + cw <= x0 + w + 0.5 and x + cw - x0 <= reveal + 0.5:
			_t(Vector2(x, pos.y), ch, c, Color8(16, 24, 56))
		x += cw


## La carta deformada en un paralelogramo: o = abajo a la izquierda, u = ancho, v = alto.
func _st_para(o: Vector2, u: Vector2, v: Vector2, id: String, lighten: bool) -> void:
	var pts := PackedVector2Array([o + Vector2(1, 1), o + u + Vector2(1, 1), o + u + v + Vector2(1, 1), o + v + Vector2(1, 1)])
	draw_colored_polygon(pts, Color8(80, 80, 88))
	draw_set_transform_matrix(Transform2D(u / ST_SIZE.x, -v / ST_SIZE.y, o + v + _xoff))
	_st_draw_face(Rect2(Vector2.ZERO, ST_SIZE), id)
	if lighten:
		draw_rect(Rect2(Vector2.ZERO, ST_SIZE), Color(1, 1, 1, 0.4))
	draw_set_transform(_xoff)


## "2:41"
func _mmss(sec: float) -> String:
	var t := maxi(0, int(ceil(sec)))
	return "%d:%02d" % [t / 60, t % 60]


## Píldora con el tiempo del turno: azul; en los últimos 30 segundos, roja y titilando.
func _clock_pill(pos: Vector2, sec: float) -> void:
	var txt := _mmss(sec)
	var w := _tw(txt) + 6
	var low := sec <= 30.0
	var on := not low or int(Clock.ms() / 250) % 2 == 0
	var bg := Color8(200, 56, 48) if low else Color8(48, 88, 184)
	draw_rect(Rect2(pos.x + 1, pos.y + 1, w, 10), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(pos.x, pos.y, w, 10), bg if on else bg.darkened(0.35))
	_t(Vector2(pos.x + 3, pos.y), txt, Color.WHITE)
