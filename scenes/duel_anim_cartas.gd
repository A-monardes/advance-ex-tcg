extends RefCounted
## Animaciones de cartas: unir Energía, tomar Premios, barajar y robar, Entrenadores y Poké-Powers
## (Sacado de scenes/duel.gd: `d` es la pantalla de duelo; lo que sigue viviendo ahí se escribe d.algo.)

var d       # la pantalla de duelo (duel.gd)


func _init(duel) -> void:
	d = duel


# ===========================================================================
# Animación al unir una Energía
# ===========================================================================
# Se compara qué Energías tenía cada Pokémon antes y después de cada acción, así
# funciona igual con la Energía de la mano, Poké-Powers, Entrenadores o ataques.
# La Energía vuela desde la mano (o desde el Pokémon que la cedió) y al llegar
# hace un destello del color de su tipo.

func _energy_snapshot() -> Dictionary:
	var snap := {}
	for pl in d.game.players:
		for m in pl.all_in_play():
			snap[m] = m.energy.duplicate()
	# Descartes (para saber si una Energía sale de la pila de descarte)
	snap["_discard"] = [d.game.players[0].discard.duplicate(), d.game.players[1].discard.duplicate()]
	return snap


func _discard_spot(player: int) -> Vector2:
	if _border_on():        # con el marco: la palabra DISCARD de la barra de ese jugador
		var y0: float = 1.0 if player != d.human else d._border.FH - 29.0
		return Vector2(260, y0 + 18) - d._border.OFF
	return d._counters_pos(player) + Vector2(31, 17)


func _check_energy(before: Dictionary) -> void:
	if not d.animations_on:
		return
	var discards: Array = before.get("_discard", [[], []])
	# Energías que dejó cada Pokémon (para saber de dónde salen las que se mueven)
	var lost: Array = []
	for m in before:
		if not (m is PokemonInPlay):
			continue
		var now: Array = m.energy.duplicate()
		for e in before[m]:
			if e in now:
				now.erase(e)
			else:
				lost.append([m, e])
	# Cuántas de cada Energía salieron del descarte de cada jugador
	var from_discard := [{}, {}]
	for qi in 2:
		var cur: Array = d.game.players[qi].discard.duplicate()
		for e in discards[qi]:
			if e in cur:
				cur.erase(e)
			elif CardDB.is_energy(e):
				from_discard[qi][e] = from_discard[qi].get(e, 0) + 1
	for pi in d.game.players.size():
		var pl: PlayerState = d.game.players[pi]
		for m in pl.all_in_play():
			var old: Array = before.get(m, []).duplicate()
			for e in m.energy:
				if e in old:
					old.erase(e)
					continue
				var from = Vector2(d.W / 2.0, d.H - 14) if pi == d.human else Vector2(d.W - 30, 4)
				var src_kind := "hand"
				var moved := false
				for l in lost:
					if l[1] == e:
						var src: PokemonInPlay = l[0]
						for qi in d.game.players.size():
							if src in d.game.players[qi].all_in_play():
								from = d.anim_pokemon._slot_rect(qi, d.game.players[qi].slot_of(src)).get_center()
						lost.erase(l)
						moved = true
						src_kind = "mon"
						break
				if not moved and from_discard[pi].get(e, 0) > 0:
					from_discard[pi][e] -= 1
					from = _discard_spot(pi)
					src_kind = "discard"
				d.energy_anim.append({"p": pi, "mon": m, "id": e, "from": from, "src": src_kind, "t": 0.0})


func _pending_units(m: PokemonInPlay) -> int:
	var n := 0
	for ea in d.energy_anim:
		if ea["mon"] == m:
			n += Energy.units_of_card(ea["id"], m).size()
	return n


func _update_energy(delta: float) -> void:
	var ea: Dictionary = d.energy_anim[0]
	ea["t"] += delta / d.ENERGY_TIME
	if ea["t"] >= 1.0:
		d.energy_anim.pop_front()
		if d.energy_anim.is_empty():
			d.ai_timer = d.AI_DELAY
			d._rebuild_menu()


func _energy_color(id: String, t: float) -> Color:
	var name := CardDB.card_name(id)
	if "Rainbow" in name or "Multi" in name:
		return Color.from_hsv(fmod(t * 2.0, 1.0), 0.7, 1.0)
	return d.paneles._card_chip_color(id)


func _draw_energy_anim() -> void:
	if d.energy_anim.is_empty() or not d.anim.is_empty():
		return
	var ea: Dictionary = d.energy_anim[0]
	var pl: PlayerState = d.game.players[ea["p"]]
	var mon: PokemonInPlay = ea["mon"]
	var slot := -1 if pl.active == mon else pl.slot_of(mon)
	if not pl.all_in_play().has(mon):
		return
	var r = d.anim_pokemon._slot_rect(ea["p"], slot)
	var to = r.get_center()
	var t: float = ea["t"]
	var c := _energy_color(ea["id"], t)
	var units := Energy.units_of_card(ea["id"])
	var etype: String = "*" if units.is_empty() or units[0].size() != 1 else str(units[0][0])
	const FLY := 0.55
	if ea.get("src", "") == "discard":
		# Pilita de descarte de donde sale la Energía
		var fa := clampf(1.0 - (t - FLY) / 0.3, 0.0, 1.0) if t > FLY else 1.0
		var o: Vector2 = ea["from"]
		for i in 3:
			var pr = Rect2(o - Vector2(6, 8) + Vector2(i, -i), Vector2(12, 16))
			d.draw_rect(pr, Color(d.C_PANEL_DARK.darkened(0.15 * (2 - i)), fa))
			d.draw_rect(pr, Color(d.C_TEXT, fa), false)
	if t < FLY:
		# Vuelo en arco con estela
		var k := t / FLY
		k = k * k * (3.0 - 2.0 * k)
		for j in range(5, -1, -1):
			var kk = maxf(0.0, k - j * 0.05)
			var p: Vector2 = ea["from"].lerp(to, kk) + Vector2(0, -sin(kk * PI) * 26.0)
			var rad := 5.0 - j * 0.7
			if j == 0:                 # el ícono del tipo (tus círculos de Energía)
				d.imagenes._draw_energy_icon(p.round(), 12, etype)
			else:
				d.draw_circle(p, rad, Color(c, 0.5 - j * 0.07))
	else:
		# Llegada: brillo en el Pokémon, anillo y chispas
		var k := (t - FLY) / (1.0 - FLY)
		var a = 1.0 - k
		d.draw_rect(r, Color(c, 0.6 * a))
		d.draw_rect(r.grow(1), Color(c.lightened(0.4), a), false, 2.0)
		d.draw_arc(to, 5.0 + k * 20.0, 0, TAU, 24, Color(d.C_TEXT, a), 3.0)
		d.draw_arc(to, 5.0 + k * 20.0, 0, TAU, 24, Color(c.lightened(0.3), a), 1.5)
		# Tus destellos salen del lugar donde entró la Energía
		for i in 6:
			var ang = TAU * i / 6.0 + 0.3
			var p = to + Vector2(cos(ang), sin(ang)) * (6.0 + k * 18.0)
			if d.SpecialFX.has_fx("estrellas"):
				d.SpecialFX.fx_draw(d, "estrellas", 1, p, 0.3 + 0.25 * sin(k * PI), a, k * 2.0, false, c.lightened(0.5))
			else:
				var sz = 2.5 if i % 2 == 0 else 1.5
				d.draw_line(p - Vector2(sz, 0), p + Vector2(sz, 0), Color(1, 1, 1, a), 1.0)
				d.draw_line(p - Vector2(0, sz), p + Vector2(0, sz), Color(1, 1, 1, a), 1.0)
		# El ícono queda un instante en el centro, crece y se apaga
		if k < 0.6:
			var ik = k / 0.6
			var tex = d.imagenes._energy_texture(etype, 16)
			var dd_ = 12.0 + ik * 6.0
			if tex != null:
				d.draw_texture_rect(tex, Rect2(to - Vector2(dd_, dd_) / 2.0, Vector2(dd_, dd_)), false, Color(1, 1, 1, 1.0 - ik))
			else:
				d.draw_circle(to, dd_ / 2.0, Color(c, 1.0 - ik))
# ===========================================================================
# Animación al tomar un Premio
# ===========================================================================
# Una estrella grande aparece girando en el centro, con rayos y chispas, y delante
# la carta del Premio se da vuelta. Los Premios del rival se ven boca abajo.

## Por las dudas: si el motor espera que elijas un Premio y no hay selector, se abre uno.
func _ensure_prize_picker() -> void:
	if d.mode != "duel" or d.game.pending_choice_kind() != "prize" or d.game.actor() != d.human:
		return
	if d.prize_anim.any(func(e): return e.get("choose", false)):
		return
	var li: int = d.game.pending_choice().get("log", -1)
	if li < 0 or li >= d.game.prize_log.size():
		return
	var dd_: Dictionary = d.game.prize_log[li].duplicate()
	dd_["t"] = 0.0
	dd_["log"] = li
	dd_["choose"] = true
	dd_["quick"] = true
	d.prize_anim.push_front(dd_)


func _prize_showing() -> bool:
	return not d.prize_anim.is_empty() and d.anim.is_empty() and d.energy_anim.is_empty() \
			and d.coin_anim.is_empty() and d.evo_anim.is_empty() and d.ko_anim.is_empty() and d.check_anim.is_empty() and d.move_anim.is_empty()


func _update_prize(delta: float) -> void:
	if d.prize_anim[0].get("choose", false):
		d.prize_anim[0]["ct"] = float(d.prize_anim[0].get("ct", 0.0)) + delta
		if d.paneles._prize_pile_size(d.prize_anim[0]["p"]) <= 1 and not (d._tutorial_on() and d.tutorial.prize_locked()):
			d.paneles._pick_prize(0)        # queda uno solo: no hay nada que elegir
		return
	d.prize_anim[0]["t"] += delta / d.PRIZE_TIME
	if d.prize_anim[0]["t"] >= 1.0:
		d.prize_anim.pop_front()
		d.marquee_t0.erase("prize")
		if d.prize_anim.is_empty():
			d.ai_timer = d.AI_DELAY
			d._rebuild_menu()


func _draw_star(c: Vector2, r: float, rot: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var ang = rot + TAU * i / 10.0 - PI / 2.0
		pts.append(c + Vector2(cos(ang), sin(ang)) * (r if i % 2 == 0 else r * 0.45))
	d.draw_colored_polygon(pts, col)


func _draw_prize() -> void:
	if not _prize_showing():
		return
	var pz: Dictionary = d.prize_anim[0]
	if pz.get("choose", false):
		d.paneles._draw_prize_choice(pz)
		return
	var sec: float = pz["t"] * d.PRIZE_TIME
	var mine: bool = pz["p"] == d.human
	var center := Vector2(d.W / 2.0, 54)
	var dim := minf(sec / 0.2, 1.0) * (1.0 - clampf((sec - 2.0) / 0.3, 0.0, 1.0))
	d.draw_rect(Rect2(0, 0, d.W, d.BOX_Y), Color(0, 0, 0, 0.45 * dim))
	var ball := prize_ball_pos(pz["p"], int(pz.get("left", 0)))
	var src: Vector2 = pz.get("from", ball)
	# Las otras cartas de la pantalla de elegir vuelven a sus Poké Balls
	for b in pz.get("back", []):
		var bu := clampf((sec - 0.3) / 0.35, 0.0, 1.0)
		if bu < 1.0:
			var bp: Vector2 = (b[0] as Vector2).lerp(b[3], bu * bu)
			var bs := PRIZE_PICK.lerp(Vector2(8, 11), bu * bu)
			var br := Rect2(bp - bs / 2.0, bs)
			if b[2]:
				_draw_card_face(br, b[1])
			else:
				_draw_card_back(br)
	if sec < 0.3:
		return                    # la Poké Ball tiembla en la barra
	if sec < 0.4 and not pz.has("from"):
		d.draw_circle(ball, 3.0 + (sec - 0.3) * 60.0, Color(1, 1, 1, 1.0 - (sec - 0.3) * 10.0))
	var u := 1.0 - pow(1.0 - clampf((sec - 0.3) / 0.4, 0.0, 1.0), 3.0)
	var pos := src.lerp(center, u)
	var size := Vector2(10, 14).lerp(Vector2(CARD_W, CARD_H), u)
	if pz.has("from"):
		size = PRIZE_PICK.lerp(Vector2(CARD_W, CARD_H), u)
	var face := false
	var sx := 1.0
	if sec >= 1.9:
		# a la mano: se achica y vuela hasta el contador
		var u2 := clampf((sec - 1.9) / 0.3, 0.0, 1.0)
		u2 *= u2
		pos = center.lerp(hand_counter_pos(pz["p"]), u2)
		size = Vector2(CARD_W, CARD_H).lerp(Vector2(10, 14), u2)
		face = mine
		if u2 >= 1.0:
			return
	else:
		if u > 0.6:
			var gl := 0.22 + 0.06 * sin(sec * 6.0)
			d.draw_circle(center, 50.0, Color(1, 0.9, 0.45, gl * 0.5))
			d.draw_circle(center, 40.0, Color(1, 0.9, 0.45, gl))
			for s4 in 4:
				var a := sec * 2.0 + s4 * PI / 2.0
				var sp := center + Vector2(cos(a) * 44.0, sin(a) * 48.0)
				var L := 2.0 + 1.5 * sin(sec * 20.0 + s4)
				d.draw_line(sp - Vector2(L, 0), sp + Vector2(L, 0), Color.WHITE)
				d.draw_line(sp - Vector2(0, L), sp + Vector2(0, L), Color.WHITE)
		if mine:
			var fl := clampf((sec - 0.75) / 0.2, 0.0, 1.0)
			sx = absf(cos(fl * PI))
			face = fl >= 0.5 or pz.get("up", false)
			if pz.get("up", false):
				sx = 1.0
		pos.y += sin(sec * 5.0) * 1.0
	var w := size.x * sx
	if w < 1.0:
		return
	var card := Rect2((pos - Vector2(w, size.y) / 2.0).round(), Vector2(w, size.y).round())
	d.draw_rect(Rect2(card.position + Vector2(2, 2), card.size), Color(0, 0, 0, 0.35))
	if face:
		_draw_card_face(card, pz["id"])
	else:
		_draw_card_back(card)


# ===========================================================================
# Las Poké Balls de los Premios (en la barra, o en la mesa sin el marco)
# ===========================================================================

const PRIZE_PICK := Vector2(32, 44)      # cartas de la pantalla de elegir


func _border_on() -> bool:
	return d._border != null and d._border.visible


## Centro de la Poké Ball del Premio i del jugador, en coordenadas de la mesa (con el marco
## queda en la barra, afuera de la mesa: las cartas aparecen saliendo de debajo de la barra).
func prize_ball_pos(p: int, i: int) -> Vector2:
	i = clampi(i, 0, 5)
	if _border_on():
		var y0: float = 1.0 if p != d.human else d._border.FH - 29.0
		return Vector2(126 + (i % 3) * 10 + 4, y0 + 9 + (i / 3) * 9 + 4) - d._border.OFF
	return d._counters_pos(p) + Vector2((i % 3) * 9 + 4, (i / 3) * 10 + 4)


func hand_counter_pos(p: int) -> Vector2:
	if _border_on():
		var y0: float = 1.0 if p != d.human else d._border.FH - 29.0
		return Vector2(180, y0 + 18) - d._border.OFF
	return d._counters_pos(p) + Vector2(39, 10)


func deck_counter_pos(p: int) -> Vector2:
	if _border_on():
		var y0: float = 1.0 if p != d.human else d._border.FH - 29.0
		return Vector2(220, y0 + 18) - d._border.OFF
	return d._counters_pos(p) + Vector2(39, 3)


## Cuántas Poké Balls se ven y cuánto falta sumar a la mano, según lo que se está animando.
func _update_prize_balls() -> void:
	d.prize_adj = [0, 0]
	d.hand_pending = [0, 0]
	if d.game == null or not d.animations_on:
		return
	for pi in 2:
		var n: int = d.game.players[pi].prizes.size()
		if d.game.phase in ["setup", "first"] or (d.prize_deal_t > -90.0 and d.prize_deal_t < 0.0):
			d.prize_adj[pi] = -n                       # todavía no se repartieron
		elif d.prize_deal_t >= 0.0:
			d.prize_adj[pi] = _deal_landed(d.prize_deal_t) - n
	# Premio que se está tomando: su Poké Ball sigue llena mientras tiembla
	for e in d.prize_anim:
		d.hand_pending[e["p"]] += 1
	if not d.prize_anim.is_empty() and _prize_showing():
		var pz: Dictionary = d.prize_anim[0]
		var sec: float = pz["t"] * d.PRIZE_TIME
		if not pz.get("choose", false):
			var pl: PlayerState = d.game.players[pz["p"]]
			var want: int = int(pz.get("left", pl.prizes.size())) + (1 if sec < 0.3 and not pz.has("from") else 0)
			d.prize_adj[pz["p"]] = want - pl.prizes.size()
			if not pz.get("wob", false) and not pz.has("from") and d._border != null:
				pz["wob"] = true
				d._border._wobble = {"p": pz["p"], "i": int(pz.get("left", 0)), "t": 0.0}
			if sec >= 2.2 and not pz.get("landed", false):
				pz["landed"] = true
				d.hand_bump[pz["p"]] = Clock.ms() / 1000.0
			if pz.get("landed", false):
				d.hand_pending[pz["p"]] -= 1


func _deal_landed(t: float) -> int:
	var n := 0
	for i in 6:
		if t >= i * 0.12 + 0.35:
			n += 1
	return n


## Rebote de la Poké Ball i cuando le llega su carta (0..1; 0 = nada).
func prize_pop(p: int, i: int) -> float:
	if d.prize_deal_t < 0.0:
		return 0.0
	var k: float = (d.prize_deal_t - (i * 0.12 + 0.35)) / 0.18
	return k if k > 0.0 and k < 1.0 else 0.0


## Reparto de los Premios: seis cartas salen del mazo (contador DECK), una tras otra, girando
## en un arco corto hasta su Poké Ball. Con el marco se dibuja sobre la barra (ci = el marco).
func _draw_prize_deal(ci: CanvasItem, off: Vector2) -> void:
	if d.prize_deal_t < 0.0 or d.game == null:
		return
	if (ci == d) == _border_on():
		return
	for pi in 2:
		var src: Vector2 = deck_counter_pos(pi) + off
		for i in 6:
			var lt: float = d.prize_deal_t - i * 0.12
			if lt <= 0.0 or lt >= 0.35:
				continue
			var u: float = 1.0 - pow(1.0 - lt / 0.35, 3.0)
			var dst: Vector2 = prize_ball_pos(pi, i) + off
			var p: Vector2 = src.lerp(dst, u) + Vector2(0, -sin(u * PI) * (10.0 if pi == d.human else -10.0))
			ci.draw_set_transform(p.round(), u * TAU, Vector2.ONE)
			_draw_card_back_on(ci, Rect2(-5, -7, 10, 14))
			ci.draw_set_transform(Vector2.ZERO)


func _draw_card_back_on(ci: CanvasItem, r: Rect2) -> void:
	if not _back_loaded:
		_load_back()
	if not _back_levels.is_empty():
		var tex: Texture2D = _back_levels[0]
		for lv in _back_levels:
			if (lv as Texture2D).get_width() >= absf(r.size.x):
				tex = lv
		ci.draw_texture_rect(tex, r, false)
		return
	ci.draw_rect(r, Color("#2850a0"))


## Punto del borde de r en dirección a "toward" (para que las flechas no tapen las cartas).
func _edge_point(r: Rect2, toward: Vector2) -> Vector2:
	var c = r.get_center()
	var p = c
	for i in 40:
		var q = c.lerp(toward, i / 40.0)
		if not r.grow(1).has_point(q):
			return q
		p = q
	return p




## Avanza la animación de una ventana; devuelve cuánto le falta entrar (0 = del todo adentro).
func _slide_step(key: String, open: bool, delta: float) -> void:
	var sl: Dictionary = d._slides.get(key, {"t": 1.0, "open": false})
	if open and not sl["open"]:
		sl = {"t": 0.0, "open": true}
	elif not open:
		sl = {"t": 1.0, "open": false}
	else:
		sl["t"] = minf(1.0, sl["t"] + minf(delta, 1.0 / 30.0) / d.SLIDE_TIME)    # un cuadro lento no la saltea
	d._slides[key] = sl


func _slide_off(key: String) -> float:
	var sl: Dictionary = d._slides.get(key, {"t": 1.0})
	var k: float = sl["t"]
	return 1.0 - (1.0 - pow(1.0 - k, 3))     # 1 -> 0, frenando al final


## Dibuja una ventana corrida hacia abajo (dy píxeles).
func _draw_slid(dy: float, f: Callable) -> void:
	if dy <= 0.5:
		f.call()
		return
	d._base_off = Vector2(0, roundf(dy))
	d._reset_xf()
	f.call()
	d._base_off = Vector2.ZERO
	d.draw_set_transform(Vector2.ZERO)
var _back_levels: Array = []        # el dorso de mundo/propios/dorso_carta.png, en varios tamaños
var _back_loaded := false


## Carga el dorso (si está) y prepara copias cada vez más chicas, achicadas con buena
## calidad, para dibujarlo chiquito sin que se vea pixelado.
func _load_back() -> void:
	_back_loaded = true
	for dir_path in ["res://mundo/propios", "user://mundo/propios"]:
		var p = "%s/dorso_carta.png" % dir_path
		if not ImgLoad.exists(p):
			continue
		var img = ImgLoad.load(p)
		if img == null or img.is_empty():
			continue
		img.convert(Image.FORMAT_RGBA8)
		while true:
			_back_levels.append(ImageTexture.create_from_image(img))
			if img.get_width() <= 8:
				break
			img = img.duplicate()
			img.resize(maxi(1, img.get_width() / 2), maxi(1, img.get_height() / 2), Image.INTERPOLATE_LANCZOS)
		return


## Dorso de carta: la imagen de mundo/propios/dorso_carta.png (tools/armar_dorso.py) o, si no
## está, uno genérico azul con borde claro y una estrellita.
## Carta de frente como las de la era EX (64x88 a escala 1): borde amarillo, el interior del
## color del tipo en degradé, arriba la Fase y los PS con la letra chica, la ilustración
## grande (marco plateado en las ex), abajo el nombre (en dos renglones si es largo) y la
## zona del texto de ataque más clara. Entrenadores en gris con el rótulo de su clase;
## Energías con su símbolo grande. r puede venir angosta (la carta dándose vuelta).
const CARD_W := 64.0
const CARD_H := 88.0
const CARD_TYPE := {"Fire": Color("#e84828"), "Water": Color("#3890e0"), "Grass": Color("#60b030"),
		"Lightning": Color("#f0c818"), "Psychic": Color("#a058c0"), "Fighting": Color("#c06830"),
		"Darkness": Color("#404050"), "Metal": Color("#98a0b0"), "Colorless": Color("#e0d8c8")}
const CARD_CLASS := {"Supporter": ["SUPPORTER", Color("#d03828")], "Stadium": ["STADIUM", Color("#3c9848")],
		"Pokémon Tool": ["TOOL", Color("#7048a8")], "TM": ["TM", Color("#a87018")], "Fossil": ["FOSSIL", Color("#3058b8")],
		"Item": ["ITEM", Color("#3058b8")]}
const C_CARD_INK := Color("#282830")

func _draw_card_face(r: Rect2, id: String, a: float = 1.0) -> void:
	var kx := r.size.x / CARD_W
	var ky := r.size.y / CARD_H
	var o := r.position
	var P := func(x: float, y: float) -> Vector2: return o + Vector2(x * kx, y * ky)
	var R := func(x: float, y: float, w: float, h: float) -> Rect2: return Rect2(o + Vector2(x * kx, y * ky), Vector2(w * kx, h * ky))
	var pk := CardDB.is_pokemon(id)
	var en := CardDB.is_energy(id)
	var base := Color("#d0d8e0")
	if pk:
		var ts := CardDB.types(id)
		base = CARD_TYPE.get(ts[0] if not ts.is_empty() else "Colorless", CARD_TYPE["Colorless"])
	elif en:
		base = CARD_TYPE.get(CardDB.basic_energy_type(id), Color("#e070b8")) if CardDB.is_basic_energy(id) else Color("#e070b8")
	var top := base.lerp(Color.WHITE, 0.45 if en else 0.55) if (pk or en) else Color("#f0f4f8")
	# Borde amarillo con contorno
	d.draw_rect(r, Color("#785810", a))
	d.draw_rect(R.call(1, 1, CARD_W - 2, CARD_H - 2), Color("#f8d030", a))
	d.draw_rect(R.call(2, 1, CARD_W - 4, 1), Color("#fff096", a))
	# Interior en degradé
	var y := 3.0
	while y < CARD_H - 3:
		var k := clampf((y - 3.0) / (CARD_H - 6.0) * 1.4, 0.0, 1.0)
		d.draw_rect(R.call(3, y, CARD_W - 6, 2), Color(top.lerp(base, k), a))
		y += 2.0
	var show_text := kx > 0.95 and ky > 0.95 and a > 0.5
	var dark := pk and base == CARD_TYPE["Darkness"]
	var ink := Color("#f8f8f8") if dark else Color("#202028")
	# Energía sin ilustración: el ícono grande; con ilustración, como las demás cartas
	var en_art := en and d.mesa._art_texture(id, int(CARD_W - 10), 42) != null
	if en and not en_art:
		var et := CardDB.basic_energy_type(id) if CardDB.is_basic_energy(id) else "*"
		if kx > 0.3:
			d.imagenes._draw_energy_icon(P.call(CARD_W / 2.0, CARD_H / 2.0 - 6), int(36 * minf(kx, ky)), et)
		d.draw_rect(R.call(5, CARD_H - 20, CARD_W - 11, 14), Color(base.lerp(Color.WHITE, 0.75), a))
		if show_text:
			var nm := CardDB.card_name(id)
			d._text_fit(P.call(maxf(6.0, (CARD_W - d._text_w(nm)) / 2.0), CARD_H - 19), nm, d.C_TEXT, CARD_W - 12)
		return
	# Arriba: Fase y PS (o "TRAINER")
	if show_text:
		var tag := ""
		if pk:
			tag = "BABY" if CardDB.is_baby(id) else ["BASIC", "STAGE 1", "STAGE 2"][clampi(CardDB.stage(id), 0, 2)]
			var hs := "HP%d" % CardDB.hp(id)
			d.imagenes._draw_tiny(P.call(CARD_W - 6 - (hs.length() * 4 - 1), 5), hs, Color("#ffe860") if dark else Color("#b01810"))
		if pk:
			d.imagenes._draw_tiny(P.call(6, 5), tag, ink)
		else:
			# Entrenador: arriba el rótulo de su clase, con su color (Energía: "ENERGY" del color del tipo)
			var cl0: Array = ["ENERGY", base.darkened(0.35)] if en else CARD_CLASS.get(d.paneles._card_kind(id), CARD_CLASS["Item"])
			d.draw_rect(R.call(4, 3, (cl0[0] as String).length() * 4 + 3, 8), cl0[1])
			d.imagenes._draw_tiny(P.call(6, 5), cl0[0], Color.WHITE)
	# Ilustración
	var ex := pk and CardDB.is_ex(id)
	var ar: Rect2 = R.call(5, 12, CARD_W - 10, 42)
	var frame := Color("#b0b8c8") if ex else (Color("#f8e878") if pk else Color("#7888a8"))
	d.draw_rect(ar.grow(1), Color(C_CARD_INK, a))
	if ex:
		d.draw_rect(ar, Color(frame, a))
		ar = ar.grow(-1)
	if ar.size.x >= 2.0:
		var tex: Texture2D = d.mesa._art_texture(id, int(CARD_W - 10 - (2 if ex else 0)), 42 - (2 if ex else 0))
		if tex != null:
			d.draw_texture_rect(tex, ar, false, Color(1, 1, 1, a))
		else:
			d.imagenes._draw_card_image(ar, id)
	if ex and show_text:
		var eb: Rect2 = R.call(CARD_W - 17, 46, 11, 7)
		d.draw_rect(eb, C_CARD_INK)
		d._text(eb.position + Vector2(1, -3), "ex", d.C_LIGHT)
	# Nombre abajo (en dos renglones si no entra)
	var nm := CardDB.card_name(id)
	if ex and nm.ends_with(" ex"):
		nm = nm.left(-3)
	var lines: Array = [nm]
	if d._text_w(nm) > CARD_W - 10:
		var ws := nm.split(" ")
		var l1 := ""
		var i := 0
		while i < ws.size() and d._text_w((l1 + " " + ws[i]).strip_edges()) <= CARD_W - 10:
			l1 = (l1 + " " + ws[i]).strip_edges()
			i += 1
		if l1 == "":
			lines = [nm]
		else:
			lines = [l1, " ".join(ws.slice(i))]
	var ny := 57.0
	var nh := 10.0 * lines.size() + 2.0
	var soft := base.lerp(Color.WHITE, 0.85) if pk else Color("#f8f8f8")
	d.draw_rect(R.call(4, ny, CARD_W - 9, nh), Color(soft, a))
	if show_text:
		for li in lines.size():
			d._text_fit(P.call(6, ny + 2 + li * 10), lines[li], Color("#282830"), CARD_W - 11)
	# Texto del ataque (renglones) o rótulo de la clase de Entrenador
	var ty := ny + nh + 2.0
	d.draw_rect(R.call(4, ty, CARD_W - 9, CARD_H - 6 - ty), Color(base.lerp(Color.WHITE, 0.72) if pk else Color("#f8f8f8"), a))
	if not show_text:
		return
	if pk:
		d.draw_circle(P.call(8, ty + 4), 2.0, base.lerp(C_CARD_INK, 0.2))
		d.draw_rect(R.call(13, ty + 4, CARD_W - 21, 1), Color("#6e6e78"))
		for k in 2:
			if ty + 9 + k * 3 < CARD_H - 7:
				d.draw_rect(R.call(7, ty + 9 + k * 3, CARD_W - 21 - k * 6, 1), Color("#9696a0"))
	else:
		for k in 3:
			if ty + 3 + k * 3 < CARD_H - 7:
				d.draw_rect(R.call(7, ty + 3 + k * 3, CARD_W - 15 - (k % 2) * 8, 1), Color("#9696a0"))


func _draw_card_back(card: Rect2, a: float = 1.0) -> void:
	if not _back_loaded:
		_load_back()
	if not _back_levels.is_empty():
		var tex: Texture2D = _back_levels[0]
		for lv in _back_levels:          # la copia más chica que no quede menor que la carta
			if (lv as Texture2D).get_width() >= absf(card.size.x):
				tex = lv
		d.draw_texture_rect(tex, card, false, Color(1, 1, 1, a))
		return
	d.draw_rect(card, Color("#2850a0", a))
	if card.size.x > 6:
		d.draw_rect(card.grow(-2), Color("#4070c8", a), false)
	d.draw_rect(card, Color(d.C_TEXT, a), false)
	var r = minf(card.size.x, card.size.y) * 0.3
	if r >= 2.0:
		_draw_star(card.get_center(), r, 0.0, Color(d.C_ACCENT, a))
# ===========================================================================
# Barajar y robar
# ===========================================================================
# El motor anota en game.deck_log cada barajada y cada robo. Se muestra un mazo
# chiquito al costado del Activo: al barajar, las dos mitades se separan y se
# intercalan; al robar, las cartas vuelan del mazo a la mano (las tuyas se dan
# vuelta en el camino; las del rival llegan boca abajo).

const DECK_CARD := Vector2(14, 19)


func _deck_spot(player: int) -> Vector2:
	return d._counters_pos(player) + Vector2(31, 3)


func _hand_spot(player: int) -> Vector2:
	return Vector2(96, 116) if player == d.human else Vector2(150, -8)


func _draw_duration(n: int) -> float:
	return (n - 1) * _draw_stagger(n) + d.DRAW_FLY + 0.15


func _draw_stagger(n: int) -> float:
	return minf(0.14, 0.7 / maxf(1.0, n))


func _deck_showing() -> bool:
	return not d.deck_anim.is_empty() and d.anim.is_empty() and d.bench_fx.is_empty() and d.check_anim.is_empty() and d.energy_anim.is_empty() \
			and d.coin_anim.is_empty() and d.evo_anim.is_empty() and d.prize_anim.is_empty() and d.move_anim.is_empty()


func _update_deck(delta: float) -> void:
	d.deck_anim[0]["t"] += delta
	if d.deck_anim[0]["t"] >= d.deck_anim[0]["dur"]:
		d.deck_anim.pop_front()
		d.marquee_t0.erase("deck")
		if d.deck_anim.is_empty():
			d.ai_timer = d.AI_DELAY
			d._rebuild_menu()


func _draw_deck_text(x: float, y: float, w: float) -> void:
	var dd_: Dictionary = d.deck_anim[0]
	var mine: bool = dd_["p"] == d.human
	if dd_["k"] == "shuffle":
		d._text(Vector2(x, y), "Shuffling your deck..." if mine else "The opponent shuffles their deck...", d.C_TEXT)
		return
	var n: int = dd_["ids"].size()
	var what = "1 card" if n == 1 else "%d cards" % n
	var names: Array = []
	for id in dd_["ids"]:
		names.append(CardDB.card_name(id))
	if dd_["k"] == "search":
		if mine:
			d._text(Vector2(x, y), "You put " + ", ".join(names), d.C_TEXT) if n == 1 else d._text(Vector2(x, y), "You put %d cards" % n, d.C_TEXT)
			d._text(Vector2(x, y + d.LINE), "into your hand.", d.C_TEXT)
			if n > 1:
				d._text_scroll(Vector2(x, y + d.LINE * 2), ", ".join(names), d.C_DIM, w, "deck")
		else:
			d._text(Vector2(x, y), "The opponent puts " + what, d.C_TEXT)
			d._text(Vector2(x, y + d.LINE), "from their deck into their hand.", d.C_TEXT)
		return
	if dd_["k"] == "recover":
		d._text(Vector2(x, y), ("You get back " if mine else "The opponent gets back ") + what, d.C_TEXT)
		d._text(Vector2(x, y + d.LINE), "from the discard pile:", d.C_TEXT)
		d._text_scroll(Vector2(x, y + d.LINE * 2), ", ".join(names), d.C_DIM, w, "deck")
		return
	d._text(Vector2(x, y), ("You draw " if mine else "The opponent draws ") + what + ".", d.C_TEXT)
	if mine:
		d._text_scroll(Vector2(x, y + d.LINE), ", ".join(names), d.C_DIM, w, "deck")


func _draw_deck_anim() -> void:
	if not _deck_showing():
		return
	var dd_: Dictionary = d.deck_anim[0]
	var t: float = dd_["t"]
	var dur: float = dd_["dur"]
	var recover: bool = dd_["k"] == "recover"
	var spot = _discard_spot(dd_["p"]) if recover else _deck_spot(dd_["p"])
	var fade := clampf(minf(t, dur - t) / 0.1, 0.0, 1.0)
	if dd_["k"] == "shuffle":
		_draw_shuffle(spot, t / dur, fade)
		return
	if recover:
		# Pila de descarte (boca arriba) de donde salen las cartas
		for i in 3:
			var pr = Rect2(spot - DECK_CARD / 2 + Vector2(i, -i), DECK_CARD)
			d.draw_rect(pr, Color(d.C_INK, fade))
			d.draw_rect(pr.grow(-1), Color(Color("#a8a8b0").darkened(0.12 * (2 - i)), fade))
	else:
		# Mazo de donde salen las cartas
		for i in 3:
			_draw_card_back(Rect2(spot - DECK_CARD / 2 + Vector2(i, -i), DECK_CARD), fade)
	var ids: Array = dd_["ids"]
	if dd_.get("closeup", false):
		_draw_closeup(dd_, spot)
		return
	var stagger := _draw_stagger(ids.size())
	var to = _hand_spot(dd_["p"])
	for i in ids.size():
		var k = (t - i * stagger) / d.DRAW_FLY
		if k <= 0.0 or k >= 1.0:
			continue
		var e = k * k * (3.0 - 2.0 * k)
		var from = spot + Vector2(2, -2)
		var p = from.lerp(to + Vector2((i - ids.size() / 2.0) * 6.0, 0), e) + Vector2(0, -sin(e * PI) * 14.0)
		# Se da vuelta a mitad de camino (solo las tuyas)
		var sx = absf(cos(e * PI)) if dd_["p"] == d.human and not recover else 1.0
		var face: bool = recover or (dd_["p"] == d.human and e > 0.5)
		var size = DECK_CARD * (1.0 + 0.4 * sin(e * PI))
		var r = Rect2(p - Vector2(size.x * sx, size.y) / 2, Vector2(size.x * sx, size.y))
		if r.size.x < 1.0:
			continue
		d.draw_rect(Rect2(r.position + Vector2(1, 2), r.size), Color(0, 0, 0, 0.35))
		if face:
			d.draw_rect(r, d.C_PANEL)
			d.imagenes._draw_card_image(Rect2(r.position + Vector2(1, 1), Vector2(r.size.x - 2, r.size.x - 2)), ids[i])
			d.draw_rect(Rect2(r.position + Vector2(1, r.size.y - 4), Vector2(r.size.x - 2, 2)), d.paneles._card_chip_color(ids[i]))
			d.draw_rect(r, d.C_TEXT, false)
		else:
			_draw_card_back(r)


## Primer plano de la carta robada: sale del mazo dándose vuelta, se agranda en el centro
## (la mesa se oscurece un poco), se queda un momento y baja achicándose hasta la mano.
func _draw_closeup(dd_: Dictionary, spot: Vector2) -> void:
	var per = d.CU_IN + d.CU_HOLD + d.CU_OUT
	var t: float = dd_["t"]
	var i = mini(int(t / per), dd_["ids"].size() - 1)
	var u = t - i * per
	var id: String = dd_["ids"][i]
	var center = Vector2(d.W / 2.0, d.BOX_Y / 2.0 + 2.0)
	var big := 1.0
	var pos = center
	var sc := big
	var sx := 1.0
	var dim := 1.0
	if u < d.CU_IN:
		var e = u / d.CU_IN
		e = e * e * (3.0 - 2.0 * e)
		pos = spot.lerp(center, e) + Vector2(0, -sin(e * PI) * 10.0)
		sc = lerpf(0.3, big, e)
		sx = absf(cos(e * PI))            # se da vuelta en el camino
		dim = e
	elif u > d.CU_IN + d.CU_HOLD:
		var e = clampf((u - d.CU_IN - d.CU_HOLD) / d.CU_OUT, 0.0, 1.0)
		e = e * e
		pos = center.lerp(_hand_spot(d.human), e)
		sc = lerpf(big, 0.3, e)
		dim = 1.0 - e
	d.draw_rect(Rect2(0, 0, d.W, d.BOX_Y), Color(0, 0, 0, 0.35 * dim))
	var size = Vector2(CARD_W, CARD_H) * sc
	var r = Rect2((pos - Vector2(size.x * sx, size.y) / 2.0).floor(), Vector2(size.x * sx, size.y).floor())
	if r.size.x < 1.0:
		return
	var face = u >= d.CU_IN * 0.5 or dd_["k"] == "recover"
	if dd_["k"] == "recover":
		sx = 1.0
	if not face:
		_draw_card_back(r)
		return
	d.draw_rect(Rect2(r.position + Vector2(2, 3) * sc, r.size), Color(0, 0, 0, 0.35))
	_draw_card_face(r, id)
	# Brillo que cruza la carta cuando llega
	var g = (u - d.CU_IN) / 0.3
	if g > 0.0 and g < 1.0:
		var gx = r.position.x + r.size.x * g
		d.draw_rect(Rect2(gx - 3, r.position.y + 2, 4, r.size.y - 4), Color(1, 1, 1, 0.35 * (1.0 - g)))


## Barajada estilo riffle: dos mitades que se abren y se intercalan, dos veces.
func _draw_shuffle(spot: Vector2, u: float, fade: float) -> void:
	const N := 6
	var cycle = fmod(u * 2.0, 1.0) if u < 0.999 else 0.999
	var done = u >= 0.92
	for i in N:
		var left = i % 2 == 0
		var pos = spot
		if not done:
			if cycle < 0.35:
				# Se abren las dos mitades
				var k = cycle / 0.35
				pos += Vector2((-13.0 if left else 13.0) * k, -3.0 * sin(k * PI))
			else:
				# Las cartas caen alternadas hacia el centro
				var order = float(N - 1 - i) / N
				var k = clampf((cycle - 0.35) / 0.65 * 1.6 - order * 0.6, 0.0, 1.0)
				pos += Vector2((-13.0 if left else 13.0) * (1.0 - k), -4.0 * sin(k * PI))
		pos += Vector2(0, -i * 0.8)
		var tilt = 0.0 if done else (0.25 if left else -0.25) * sin(clampf(cycle / 0.35, 0.0, 1.0) * PI * 0.5) * (1.0 if cycle < 0.6 else 0.0)
		d.draw_set_transform(d._base_off + pos, tilt)
		_draw_card_back(Rect2(-DECK_CARD / 2, DECK_CARD), fade)
		d._reset_xf()
	if done:
		# Golpecito final: chispas
		var k = (u - 0.92) / 0.08
		for j in 4:
			var ang := TAU * j / 4.0 + 0.78
			var p = spot + Vector2(cos(ang), sin(ang)) * (12.0 + k * 6.0)
			d.draw_line(p - Vector2(2, 0), p + Vector2(2, 0), Color(1, 1, 1, 1.0 - k))
			d.draw_line(p - Vector2(0, 2), p + Vector2(0, 2), Color(1, 1, 1, 1.0 - k))
# ===========================================================================
# Entrenadores en la mesa
# ===========================================================================
# Al jugar un Entrenador, la carta sale de la mano, se agranda en el centro de la mesa
# y después va a su lugar: al descarte, al Pokémon (Herramientas y MT) o al lugar del
# Estadio. Los Supporters quedan chiquitos junto al Activo hasta que termina el turno.

# ===========================================================================
# Poké-Power: el Pokémon sale de su carta con su sprite de Mystery Dungeon, mira a la
# pantalla y hace algo según el Poder (salta, carga energía, dispara...).
# ===========================================================================

const POWER_TIME := 1.5          # la versión completa
const POWER_SHORT := 0.75        # el mismo Poder otra vez en el turno
const POWER_IN := 0.28           # lo que tarda en salir de la carta (y en volver)

## Qué hace el Poder, por su texto: energía, curación, daño, búsqueda u otro.
static func power_class(text: String) -> String:
	var t := text.to_lower()
	if t.contains("energy") and (t.contains("attach") or t.contains("move")):
		return "energy"
	if t.contains("remove") and t.contains("damage counter") or t.contains("heal"):
		return "heal"
	if (t.contains("put") or t.contains("place")) and t.contains("damage counter") or t.contains(" damage to"):
		return "damage"
	if t.contains("draw") or t.contains("search") or t.contains("look at"):
		return "search"
	return "other"


const POWER_ANIMS := {"energy": "Charge", "heal": "Charge", "damage": "Shoot", "search": "Hop", "other": "Hop"}

## Arranca la animación; devuelve false si no hay sprite para ese Pokémon (se aplica directo).
func _start_power_anim(action: Dictionary, then: Callable) -> bool:
	if action.get("n", "") == Abilities.DISCARD_FOSSIL:
		return false
	var pi = d.game.actor()
	var mon: PokemonInPlay = null
	var slot: int = action["s"]
	var ctx = action.get("ctx", null)
	if ctx != null and slot == -1 and d.game.players[pi].active2 != null and ctx[pi]:
		slot = PlayerState.ACTIVE2
	mon = d.game.players[pi].slot(slot)
	if mon == null:
		return false
	var id := mon.top()
	var sp := MiniBattle.folder(id)
	if sp == "" or not MiniBattle.available(id):
		return false
	var text := ""
	for ab in CardDB.get_card(id).get("abilities", []):
		if ab.get("name", "") == action["n"]:
			text = ab.get("text", "")
	var cls := power_class(text)
	var key = "%d|%d|%s" % [pi, d.game.turn_number, action["n"]]
	var short: bool = d._last_power.get("key", "") == key
	d._last_power = {"key": key}
	var src: Rect2
	if slot == -1:
		src = d.mesa._dbl_card_rect(pi, 0) if d._dbl() else d._card_rect(pi)
	elif slot == PlayerState.ACTIVE2:
		src = d.mesa._dbl_card_rect(pi, 1)
	else:
		src = d._bench_rect(pi, slot)
	_set_power_anim(pi, mon, sp, cls, action["n"], src, short, then)
	return true


## Arma la animación de "sale de la carta y da dos saltos" (Poké-Powers y ataques que no
## hacen daño). tag: el cartel de abajo ("POKé-POWER" rojo o "ATTACK" azul).
func _set_power_anim(pi: int, mon: PokemonInPlay, sp: String, cls: String, name: String, src: Rect2,
		short: bool, then: Callable, tag: String = "POKé-POWER", tag_col: Color = Color("#d83828")) -> void:
	var id := mon.top()
	var an := "Hop" if MiniBattle.has_anim(sp, "Hop") else "Idle"
	var dur := POWER_SHORT if short else POWER_TIME
	var types := CardDB.types(id)
	d.power_anim = {"p": pi, "id": id, "sp": sp, "anim": an, "cls": cls, "name": name, "mon": mon.display_name(),
			"src": src, "t": 0.0, "dur": dur, "short": short, "then": then, "tag": tag, "tagcol": tag_col,
			"col": d.TYPE_COLORS.get(types[0] if not types.is_empty() else "Colorless", Color.WHITE)}


func _update_power(delta: float) -> void:
	d.power_anim["t"] += delta
	if d.power_anim["t"] >= d.power_anim["dur"]:
		var then = d.power_anim.get("then")
		d.power_anim = {}
		if then is Callable:
			then.call()


func _draw_power_anim() -> void:
	if d.power_anim.is_empty():
		return
	var t: float = d.power_anim["t"]
	var dur: float = d.power_anim["dur"]
	var t_in = POWER_IN * (0.6 if d.power_anim["short"] else 1.0)
	var kin = clampf(t / t_in, 0.0, 1.0)
	var kout = clampf((t - (dur - t_in)) / t_in, 0.0, 1.0)
	var env = minf(kin, 1.0 - kout)          # 0 → 1 → 0
	var col: Color = d.power_anim["col"]
	var sp: String = d.power_anim["sp"]
	# La mesa se oscurece y detrás aparece un círculo de luz del color del tipo
	d.draw_rect(Rect2(0, 0, d.W, d.BOX_Y), Color(0, 0, 0, 0.42 * env))
	var stage = Vector2(d.W / 2.0, d.BOX_Y - 24.0)        # donde pisa el Pokémon
	var glow_c = stage + Vector2(0, -26)
	for i in 4:
		var r = (16.0 + i * 9.0 + sin(t * 6.0 + i) * 2.0) * env
		d.draw_circle(glow_c, r, Color(col, 0.16 * env))
	d.draw_circle(glow_c, 13.0 * env, Color(col.lightened(0.5), 0.22 * env))
	# Sale de la carta: sube en arco, se agranda; al final vuelve igual
	var src_g: Vector2 = d.power_anim["src"].get_center() + Vector2(0, 8)
	var k = kin if kout <= 0.0 else 1.0 - kout
	var e = 1.0 - (1.0 - k) * (1.0 - k)
	var g = src_g.lerp(stage, e) + Vector2(0, -sin(e * PI) * 22.0)
	var sc = 1.0 + e
	# Qué anima: mientras sale y vuelve, Idle; en el medio, la acción del Poder
	var act_t = t - t_in
	var name = "Idle" if kin < 1.0 or kout > 0.0 else str(d.power_anim["anim"])
	if name == "Hop":
		var hop := MiniBattle._anim(sp, "Hop")
		if not hop.is_empty() and act_t / MiniBattle.TICK >= float(hop["total"]) * 2.0:
			name = "Idle"                  # después de los dos saltos, quieto
	var an = MiniBattle._anim(sp, name)
	var loop = name != "Shoot"
	var frame := 0
	if not an.is_empty():
		frame = MiniBattle._frame_at(an, maxf(0.0, act_t if name != "Idle" else t) / MiniBattle.TICK, loop)
		if name == "Shoot" and frame >= int(an["n"]) - 1:
			name = "Idle"
			an = MiniBattle._anim(sp, "Idle")
			frame = MiniBattle._frame_at(an, act_t / MiniBattle.TICK, true) if not an.is_empty() else 0
	d.draw_set_transform(d._base_off + g.round(), 0, Vector2(sc, sc))
	var pts = MiniBattle._put(d, sp, name, 0, frame, Vector2.ZERO, clampf(env * 3.0, 0.0, 1.0))
	d._reset_xf()
	var center: Vector2 = g + pts["c"] * sc
	# Efectos de la acción
	if kin >= 1.0 and kout <= 0.0:
		_draw_power_fx(d.power_anim["cls"], act_t, center, col)
	# Cartel abajo de la mesa: "POKé-POWER" en rojo y al lado el nombre del Poder
	var la = clampf(env * 2.5, 0.0, 1.0)
	var tag: String = d.power_anim.get("tag", "POKé-POWER")
	var nm: String = d.power_anim["name"]
	var tw = d._text_w(tag) + 10
	var nw = d._text_w(nm) + 14
	var rise := (1.0 - clampf(t / 0.2, 0.0, 1.0)) * 14.0
	var x0 = roundf((d.W - tw - nw) / 2.0)
	var y0 = d.BOX_Y - 13.0 + rise
	var bt: Texture2D = d.imagenes.badge("power") if tag == "POKé-POWER" else null
	if bt != null:
		# La insignia Poké-POWER y al lado el nombre del Poder
		tw = bt.get_width() - 4
		x0 = roundf((d.W - tw - nw) / 2.0)
		d.draw_rect(Rect2(x0 + tw - 1, y0 - 1, nw + 2, 13), Color(d.C_INK, la))
		d.draw_rect(Rect2(x0 + tw, y0, nw, 11), Color(0.1, 0.1, 0.16, 0.9 * la))
		d._text(Vector2(x0 + tw + 7, y0 + 1), nm, Color("#f8e070", la))
		d.draw_texture(bt, Vector2(x0, y0 - 3), Color(1, 1, 1, la))
		return
	d.draw_rect(Rect2(x0 - 1, y0 - 1, tw + nw + 2, 13), Color(d.C_INK, la))
	d.draw_rect(Rect2(x0, y0, tw, 11), Color(d.power_anim.get("tagcol", Color("#d83828")), la))
	d._text(Vector2(x0 + 5, y0 + 1), tag, Color(1, 1, 1, la))
	d.draw_rect(Rect2(x0 + tw, y0, nw, 11), Color(0.1, 0.1, 0.16, 0.9 * la))
	d._text(Vector2(x0 + tw + 7, y0 + 1), nm, Color("#f8e070", la))


## Lo que pasa alrededor del Pokémon mientras usa el Poder.
func _draw_power_fx(cls: String, t: float, c: Vector2, col: Color) -> void:
	match cls:
		"energy":
			# Chispas del color del tipo que suben en espiral
			for i in 10:
				var ph = fmod(t * 1.4 + i * 0.1, 1.0)
				var ang = TAU * i / 10.0 + t * 3.0
				var p = c + Vector2(cos(ang) * (22.0 - ph * 10.0), 18.0 - ph * 46.0)
				d.draw_rect(Rect2(p.round(), Vector2(2, 2)), Color(col.lightened(0.4), 1.0 - ph))
		"heal":
			# Crucecitas verdes que suben
			for i in 7:
				var ph = fmod(t * 1.1 + i * 0.143, 1.0)
				var p = c + Vector2(-20 + i * 7, 14.0 - ph * 40.0)
				var a = 1.0 - ph
				d.draw_rect(Rect2(p.round() + Vector2(-1, -3), Vector2(3, 7)), Color("#58d868", a))
				d.draw_rect(Rect2(p.round() + Vector2(-3, -1), Vector2(7, 3)), Color("#58d868", a))
		"damage":
			# Un destello que sale hacia el rival
			var k := clampf((t - 0.25) / 0.35, 0.0, 1.0)
			if k > 0.0 and k < 1.0:
				d.anim_ataques._draw_burst(c + Vector2(0, -6), 6.0 + k * 14.0, Color(col.lightened(0.3), 1.0 - k), 8)
		_:
			# Estrellitas alrededor
			for i in 6:
				var ang = TAU * i / 6.0 + t * 2.0
				var p = c + Vector2(cos(ang), sin(ang) * 0.6) * (26.0 + sin(t * 8.0 + i) * 3.0)
				var on = int(t * 10.0 + i) % 3 != 0
				if on:
					d.draw_rect(Rect2(p.round() + Vector2(-1, 0), Vector2(3, 1)), Color(1, 1, 0.8))
					d.draw_rect(Rect2(p.round() + Vector2(0, -1), Vector2(1, 3)), Color(1, 1, 0.8))


func _start_trainer_anim(action: Dictionary) -> void:
	var p = d.game.actor()
	var pl: PlayerState = d.game.players[p]
	var id: String = pl.hand[action["h"]]
	var dest = _discard_spot(p)
	var prm: Dictionary = action.get("p", {})
	if CardDB.is_pokemon_tool(id) or CardDB.is_tm(id):
		if prm.has("tg"):
			dest = d.anim_pokemon._slot_rect(p, prm["tg"]).get_center()
	elif CardDB.is_stadium(id):
		dest = Vector2(96, 43)
	d.trainer_anim = {"id": id, "p": p, "dest": dest, "t": 0.0,
			"toss": not (CardDB.is_pokemon_tool(id) or CardDB.is_tm(id) or CardDB.is_stadium(id))}
	d.tr_flown = []


func _update_trainer(delta: float) -> void:
	d.trainer_anim["t"] += delta / d.TRAINER_TIME
	if d.trainer_anim["t"] >= 1.0:
		if CardDB.is_supporter(d.trainer_anim["id"]):
			d.supporter_table[d.trainer_anim["p"]] = {"id": d.trainer_anim["id"], "turn": d.game.turn_number}
		var then = d.trainer_anim.get("then")
		if d.trainer_anim.get("toss", false):
			# Esta carta ya voló al descarte: cuando el efecto la descarte de verdad no se repite
			d.tr_flown = [d.trainer_anim["p"], d.trainer_anim["id"], d.game.turn_number]
		d.trainer_anim = {}
		d.ai_timer = d.AI_DELAY
		if then is Callable:
			then.call()
		d._rebuild_menu()


func _draw_trainer_card(center: Vector2, sc: float, id: String, a: float) -> void:
	var size = Vector2(CARD_W, CARD_H) * sc
	var r = Rect2((center - size / 2.0).floor(), size.floor())
	if size.x < 3:
		return
	d.draw_rect(Rect2(r.position + Vector2(2, 3) * sc, r.size), Color(0, 0, 0, 0.35 * a))
	_draw_card_face(r, id, a)


func _draw_trainer_anim() -> void:
	if d.trainer_anim.is_empty():
		return
	var t: float = d.trainer_anim["t"]
	var mine: bool = d.trainer_anim["p"] == d.human
	var center = Vector2(d.W / 2.0, 54)
	var start = Vector2(d.W / 2.0, d.H + 20) if mine else Vector2(d.W / 2.0, -30)
	var pos = center
	var sc := 1.0
	if t < 0.2:
		var k := t / 0.2
		k = k * k * (3.0 - 2.0 * k)
		pos = start.lerp(center, k)
		sc = lerpf(0.4, 1.0, k)
	elif t > 0.72:
		if d.trainer_anim.get("toss", false):
			_draw_trainer_exit(d, Vector2.ZERO)
			return
		var k := (t - 0.72) / 0.28
		k = k * k
		pos = center.lerp(d.trainer_anim["dest"], k)
		sc = lerpf(1.0, 0.2, k)
	else:
		pos = center + Vector2(0, sin((t - 0.2) * 12.0) * 1.0)
		# Brillo detrás de la carta
		var glow := 1.0 - absf((t - 0.46) / 0.26)
		d.draw_circle(center, 44.0, Color(1, 1, 0.8, 0.10 + 0.10 * glow))
		d.draw_circle(center, 36.0, Color(1, 1, 0.8, 0.10 + 0.10 * glow))
	if t < 0.72:
		d.draw_rect(Rect2(0, 0, d.W, d.BOX_Y), Color(0, 0, 0, 0.3 * minf(1.0, t / 0.2)))
	_draw_trainer_card(pos, sc, d.trainer_anim["id"], 1.0)


## La salida de un Entrenador jugado: desde donde se mostró, girando en arco y achicándose,
## hasta la palabra DISCARD de su barra (un solo movimiento). El tramo final, ya chiquito y
## sobre la barra, lo dibuja el marco (ci) para que quede encima.
const TR_EXIT_SWAP := 0.8


func _trainer_exit_k() -> float:
	var k: float = clampf((d.trainer_anim["t"] - 0.72) / 0.28, 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


func _draw_trainer_exit(ci: CanvasItem, off: Vector2) -> void:
	if d.trainer_anim.is_empty() or not d.trainer_anim.get("toss", false) or d.trainer_anim["t"] <= 0.72:
		return
	var k := _trainer_exit_k()
	var marco: bool = ci != d
	if marco != (_border_on() and k > TR_EXIT_SWAP):
		return
	var center := Vector2(d.W / 2.0, 54) + off
	var to: Vector2 = _discard_spot(d.trainer_anim["p"]) + off
	var arc := 30.0 if to.y > center.y else 16.0
	var sc := lerpf(1.0, 0.14, k)
	var id: String = d.trainer_anim["id"]
	for j in range(3, 0, -1):          # estela
		var kj := maxf(0.0, k - j * 0.06)
		var pj := center.lerp(to, kj) + Vector2(0, -sin(kj * PI) * arc)
		var sj := Vector2(CARD_W, CARD_H) * lerpf(1.0, 0.14, kj)
		ci.draw_rect(Rect2((pj - sj / 2.0).round(), sj.round()), Color(1, 1, 1, 0.16 - j * 0.04))
	var pos := center.lerp(to, k) + Vector2(0, -sin(k * PI) * arc)
	var size := Vector2(CARD_W, CARD_H) * sc
	ci.draw_set_transform(pos.round(), k * PI * 1.1, Vector2.ONE)
	if marco:
		_mini_card_on(ci, Rect2(-size / 2.0, size), id)
	else:
		_draw_card_face(Rect2((-size / 2.0).floor(), size.floor()), id, 1.0)
	ci.draw_set_transform(Vector2.ZERO)
	if not marco:
		d._reset_xf()


func _draw_supporters_on_table() -> void:
	for p in 2:
		var st: Dictionary = d.supporter_table[p]
		if st.is_empty() or st["turn"] != d.game.turn_number:
			continue
		var pos = Vector2(132, 58) if p == d.human else Vector2(64, 33)
		var r = Rect2(pos, Vector2(16, 20))
		d.draw_rect(Rect2(r.position + Vector2(1, 1), r.size), Color("#202838"))
		d.draw_rect(r, d.C_INK)
		d.draw_rect(r.grow(-1), Color("#f8f8e8"))
		d.imagenes._draw_card_image(Rect2(pos + Vector2(2, 2), Vector2(12, 12)), st["id"])
		d.draw_rect(Rect2(pos.x + 2, pos.y + 15, 12, 2), d.C_POWER)


# ===========================================================================
# Mulligans: de a uno. Cartel MULLIGAN! (rojo el tuyo, plateado el del rival; solo en el
# primero de cada jugador), la mano boca arriba sobre su mitad de la mesa, y al seguir las
# cartas vuelven al mazo (después se baraja y se roba la mano siguiente).
# ===========================================================================

const MC_W := 30.0
const MC_H := 40.0
const MC_STEP := 32.0


func _mull_card_pos(mine: bool, n: int, i: int) -> Vector2:
	var w: float = d.W
	return Vector2(w / 2.0 - n * MC_STEP / 2.0 + i * MC_STEP + 1.0, 35.0 if mine else 9.0)


## Cartita del mulligan: el arte y abajo qué es (Stage 2, Supporter, Energy...).
func _draw_mull_card(r: Rect2, id: String, sel: bool) -> void:
	d.draw_rect(r, d.C_INK)
	d.draw_rect(r.grow(-1), Color("#f8d030") if not sel else Color("#fff8b0"))
	var inner := r.grow(-2)
	var kind := ""
	var kc := Color("#505060")
	if CardDB.is_energy(id) and d.mesa._art_texture(id, int(r.size.x) - 8, 24) == null:
		var et: String = d.paneles._energy_icon_type(id)
		var col: Color = d.TYPE_COLORS.get(et, Color("#e0d8c8"))
		d.draw_rect(inner, col.lerp(Color.WHITE, 0.25))
		d.imagenes._draw_energy_icon(r.position + Vector2(r.size.x / 2.0, 17), 14, et)
		kind = "ENERGY"
	else:
		var pk := CardDB.is_pokemon(id)
		var col: Color = d.TYPE_COLORS.get(d._main_type(id), Color("#c8c8d0")) if pk else Color("#c8c8d0")
		d.draw_rect(inner, col.lerp(Color.WHITE, 0.35))
		var art := Rect2(r.position + Vector2(3, 3), Vector2(r.size.x - 6, 26))
		d.draw_rect(art, d.C_INK)
		var tex: Texture2D = d.mesa._art_texture(id, int(art.size.x) - 2, int(art.size.y) - 2)
		if tex != null:
			d.draw_texture_rect(tex, art.grow(-1), false)
		var k: String = d.paneles._card_kind(id)
		if CardDB.is_energy(id):
			kind = "ENERGY"
		elif pk:
			kind = k.replace("Stage ", "STAGE").replace(" ex", "").to_upper()
			kc = Color("#c03028")
		else:
			kind = {"Supporter": "SUPP.", "Stadium": "STADM", "Pokémon Tool": "TOOL", "Fossil": "FOSSL"}.get(k, k.to_upper().left(6))
	d.imagenes._draw_tiny(Vector2(r.position.x + (r.size.x - kind.length() * 4 + 1) / 2.0, r.end.y - 8), kind, kc)


func _mull_pill(pos: Vector2, s: String, bg: Color, fg: Color = Color.WHITE) -> float:
	var w: float = d._text_w(s) + 10.0
	d.draw_rect(Rect2(pos, Vector2(w, 12)), d.C_INK)
	d.draw_rect(Rect2(pos + Vector2(1, 1), Vector2(w - 2, 10)), bg)
	d._text(pos + Vector2(5, 0), s, fg)
	return w


func _draw_mull_seq() -> void:
	var ms: Dictionary = d.mull_seq
	if ms.is_empty() or ms["st"] == "draw":
		return
	var pg: Dictionary = ms["pages"][ms["i"]]
	var mine: bool = pg["p"] == d.human
	var cards: Array = pg["cards"]
	var n := cards.size()
	var st: String = ms["st"]
	var t: float = ms["t"]
	if st == "ban":
		var tex: Texture2D = d.anim_pokemon._banner_art("mulligan" if mine else "mulligan_rival")
		if tex == null:
			return
		var tw := tex.get_width() * 2.0
		var th := tex.get_height() * 2.0
		var mid: float = (d.W - tw) / 2.0
		var x: float = mid
		if t < 0.15:
			var k := t / 0.15
			x = d.W + (mid - d.W) * (1.0 - pow(1.0 - k, 3.0))
		elif t > 0.75:
			var k := (t - 0.75) / 0.25
			x = mid - (mid + tw) * k * k
		d.draw_rect(Rect2(0, 0, d.W, d.BOX_Y), Color(0, 0, 0, 0.22))
		var y := (55.0 if mine else 30.0) - th / 2.0
		d.draw_texture_rect(tex, Rect2(Vector2(x, y).round(), Vector2(tw, th)), false)
		return
	# la mano: entra desde su lado (abajo la tuya, arriba la del rival) y al seguir va al mazo
	var deck: Vector2 = Vector2(d.W + 10, d.BOX_Y - 30) if mine else Vector2(d.W + 10, -10)
	for i in n:
		var dst := _mull_card_pos(mine, n, i)
		var src: Vector2 = Vector2(dst.x, d.H + 4) if mine else Vector2(dst.x, -MC_H - 4)
		var p := dst
		if st == "in":
			var k := clampf((t - i * 0.05) / 0.3, 0.0, 1.0)
			p = src.lerp(dst, 1.0 - pow(1.0 - k, 3.0))
		elif st == "out":
			var k := clampf((t - i * 0.04) / 0.25, 0.0, 1.0)
			p = dst.lerp(deck, k * k)
		var sel: bool = st == "hold" and i == int(ms["cur"])
		if sel:
			p.y -= 3.0
		_draw_mull_card(Rect2(p, Vector2(MC_W, MC_H)), str(cards[i]), sel)
		if sel:
			d._outline(Rect2(p - Vector2(1, 1), Vector2(MC_W + 2, MC_H + 2)), Color("#e03828"))
	if st == "hold":
		var lbl := "You: no Basic Pokémon" if mine else "Opponent: no Basic Pokémon"
		var ly := 21.0 if mine else 52.0
		_mull_pill(Vector2(4, ly), lbl, Color("#c03028") if mine else Color("#606070"))
		if int(pg["n"]) > 1:
			var c := "Mulligan %d of %d" % [int(pg["i"]) + 1, int(pg["n"])]
			_mull_pill(Vector2(d.W - d._text_w(c) - 14, ly), c, Color("#606070"))



# ===========================================================================
# Cartas que van a la pila de descarte: saltan desde donde estaban y caen en arco (girando,
# con estela) en el descarte. Las Energías primero se marcan en rojo con una X (y suena
# sonidos/descartar_energia). Las de un Pokémon Debilitado no: esas ya tienen la del KO.
# ===========================================================================

const TOSS_MARK := 0.3
const TOSS_FLY := 0.55
const TOSS_GAP := 0.08


func _multiset_minus(a: Array, b: Array) -> Array:
	var out := a.duplicate()
	for x in b:
		out.erase(x)
	return out


func _check_tossed(before: Dictionary) -> void:
	if not d.animations_on or not before.has("mons"):
		return
	for pi in 2:
		var pl: PlayerState = d.game.players[pi]
		var added: Array = _multiset_minus(pl.discard, before["piles"][pi][0])
		if added.is_empty():
			continue
		# La carta de Entrenador que se está jugando ya tiene su animación
		if not d.trainer_anim.is_empty() and d.trainer_anim["p"] == pi:
			added.erase(d.trainer_anim["id"])
		if not d.tr_flown.is_empty() and d.tr_flown[0] == pi and d.tr_flown[1] in added:
			added.erase(d.tr_flown[1])
			d.tr_flown = []
			d.discard_bump[pi] = Clock.ms() / 1000.0
		if d.tr_skip_id != "" and pi == d.human:
			for x in added:
				if CardDB.card_name(x) == d.tr_skip_id:
					added.erase(x)
					break
			d.tr_skip_id = ""
		var items := []
		var hand_lost: Array = _multiset_minus(before["piles"][pi][1], pl.hand)
		var deck_lost: Array = _multiset_minus(before["decks"][pi], pl.deck)
		var in_play := pl.all_in_play()
		# Lo que dejó cada Pokémon: los que siguen en juego tiran desde su lugar;
		# los que se fueron (Debilitados) no se animan acá
		var gone := []
		var from_mon := []     # [[mon, id, energía?]]
		for m in before["mons"]:
			var info: Dictionary = before["mons"][m]
			if info["p"] != pi:
				continue
			var had: Array = info["cards"] + info["energy"]
			if info["tool"] != "":
				had.append(info["tool"])
			if info["tm"] != "":
				had.append(info["tm"])
			if not m in in_play:
				gone.append_array(had)
				continue
			var now: Array = m.cards + m.energy
			if m.tool != "":
				now.append(m.tool)
			if m.tm != "":
				now.append(m.tm)
			for x in _multiset_minus(had, now):
				from_mon.append([m, x, x in _multiset_minus(info["energy"], m.energy)])
		for id in added:
			var src := Vector2.ZERO
			var en := false
			var found := false
			for fm in from_mon:
				if fm[1] == id:
					src = d.anim_pokemon._slot_rect(pi, -1 if fm[0] == pl.active else pl.slot_of(fm[0])).get_center()
					en = fm[2]
					from_mon.erase(fm)
					found = true
					break
			if not found and id in gone:
				gone.erase(id)
				continue           # de un Pokémon Debilitado
			if not found:
				if id in hand_lost:
					hand_lost.erase(id)
					src = Vector2(d.W / 2.0, d.H + 10) if pi == d.human else Vector2(d.W / 2.0, -20)
				elif id in deck_lost:
					deck_lost.erase(id)
					src = _deck_spot(pi)
				else:
					continue       # sin un lugar de dónde sale (p. ej. el Entrenador que ya se animó al jugarlo)
			items.append({"id": id, "from": src, "energy": en})
		if items.is_empty():
			continue
		var mark := TOSS_MARK if items.any(func(it): return it["energy"]) else 0.0
		d.toss_anim.append({"p": pi, "items": items, "t": 0.0, "mark": mark,
				"dur": mark + TOSS_FLY + TOSS_GAP * (items.size() - 1) + 0.15, "snd": false})


## Cartas que pasaron del mazo a la mano sin robarlas (buscar en el mazo): se muestran como
## al robar (las tuyas en primer plano) y con su propio texto.
func _check_searched(before: Dictionary) -> void:
	if not d.animations_on or not before.has("decks"):
		return
	for pi in 2:
		var pl: PlayerState = d.game.players[pi]
		var gained: Array = _multiset_minus(pl.hand, before["piles"][pi][1])
		var deck_lost: Array = _multiset_minus(before["decks"][pi], pl.deck)
		# lo robado (tiene su animación de robar)
		for j in range(int(before["dlog"]), d.game.deck_log.size()):
			var e: Dictionary = d.game.deck_log[j]
			if e["k"] == "draw" and e["p"] == pi:
				for x in e["ids"]:
					deck_lost.erase(x)
		var ids: Array = []
		for c in gained:
			if c in deck_lost:
				deck_lost.erase(c)
				ids.append(c)
		if ids.is_empty():
			continue
		var sa := {"k": "search", "p": pi, "ids": ids, "t": 0.0, "dur": _draw_duration(ids.size()) + 0.3}
		if pi == d.human and ids.size() <= d.CU_MAX:
			sa["closeup"] = true
			sa["dur"] = ids.size() * (d.CU_IN + d.CU_HOLD + d.CU_OUT)
		d.deck_anim.append(sa)


## Cartas que todavía van volando al descarte (el número de DISCARD las suma al llegar).
func discard_pending(p: int) -> int:
	var n := 0
	if not d.trainer_anim.is_empty() and d.trainer_anim.get("toss", false) and d.trainer_anim["p"] == p \
			and d.game.players[p].discard.has(d.trainer_anim["id"]):
		n += 1
	for gi in d.toss_anim.size():
		var g: Dictionary = d.toss_anim[gi]
		if g["p"] != p:
			continue
		for i in g["items"].size():
			if gi > 0 or g["t"] < g["mark"] + i * TOSS_GAP + TOSS_FLY:
				n += 1
	return n


func _update_toss(delta: float) -> void:
	var g: Dictionary = d.toss_anim[0]
	var before := discard_pending(g["p"])
	if not g["snd"]:
		g["snd"] = true
		if g["mark"] > 0.0:
			if not d.snd.fx(["descartar_energia"]):
				d.snd.play("back")
		else:
			d.snd.play("draw", 0.8)
	g["t"] += delta
	if discard_pending(g["p"]) < before:
		d.discard_bump[g["p"]] = Clock.ms() / 1000.0
	if g["t"] >= g["dur"]:
		d.toss_anim.pop_front()
		if d.toss_anim.is_empty():
			d.ai_timer = d.AI_DELAY
			d._rebuild_menu()


func _draw_toss() -> void:
	if d.toss_anim.is_empty() or not is_same(d._anim_sig(), d.toss_anim[0]):
		return
	var g: Dictionary = d.toss_anim[0]
	var t: float = g["t"]
	var mark: float = g["mark"]
	for i in g["items"].size():
		var it: Dictionary = g["items"][i]
		var from: Vector2 = it["from"]
		var id: String = it["id"]
		if t < mark:
			if it["energy"]:
				# sale de la carta del Pokémon, se agranda y titila en rojo con una X
				var k: float = t / mark
				var sz: Vector2 = DECK_CARD * lerpf(0.6, 1.3, minf(k * 2.0, 1.0))
				var sh: Vector2 = Vector2(sin(t * 70.0) * 1.2, 0).round()
				var r: Rect2 = Rect2((from - sz / 2.0 + sh).round(), sz.round())
				_draw_card_face(r, id)
				if int(t * 14.0) % 2 == 0:
					d._outline(r.grow(1), Color("#e83028"))
				if k > 0.4:
					d.draw_line(r.position, r.end, Color("#e83028"), 2.0)
					d.draw_line(Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), Color("#e83028"), 2.0)
			continue
	if not _border_on():
		_draw_toss_flight(d, Vector2.ZERO)


## El vuelo hasta el descarte. Con el marco lo dibuja el marco (ci), encima de la barra:
## así la carta cae justo en la palabra DISCARD.
func _draw_toss_flight(ci: CanvasItem, off: Vector2) -> void:
	if d.toss_anim.is_empty() or not is_same(d._anim_sig(), d.toss_anim[0]):
		return
	if (ci == d) == _border_on():
		return
	var g: Dictionary = d.toss_anim[0]
	var to: Vector2 = _discard_spot(g["p"]) + off
	var t: float = g["t"]
	var mark: float = g["mark"]
	for i in g["items"].size():
		var it: Dictionary = g["items"][i]
		var from: Vector2 = it["from"] + off
		var lt: float = t - mark - i * TOSS_GAP
		if lt < 0.0:
			continue
		if lt >= TOSS_FLY:
			var pk: float = (lt - TOSS_FLY) / 0.15
			if pk < 1.0:
				ci.draw_arc(to, 3.0 + pk * 8.0, 0, TAU, 12, Color(1, 1, 0.85, 1.0 - pk), 1.0)
			continue
		var u: float = lt / TOSS_FLY
		var big: float = 1.3 if it["energy"] else 1.0
		var arc := 40.0 if to.y > from.y - 20.0 else 20.0
		for j in range(3, 0, -1):
			var uu: float = maxf(0.0, u - j * 0.05)
			var pj: Vector2 = from.lerp(to, uu) + Vector2(0, -sin(uu * PI) * arc)
			var sj: Vector2 = DECK_CARD * lerpf(big, 0.6, uu) * 0.85
			ci.draw_rect(Rect2((pj - sj / 2.0).round(), sj.round()), Color(1, 1, 1, 0.18 - j * 0.04))
		var p: Vector2 = from.lerp(to, u) + Vector2(0, -sin(u * PI) * arc)
		var sz: Vector2 = DECK_CARD * lerpf(big, 0.6, u)
		ci.draw_set_transform(p.round(), u * PI * 3.0, Vector2.ONE)
		_mini_card_on(ci, Rect2(-sz / 2.0, sz), it["id"])
		ci.draw_set_transform(Vector2.ZERO)
	if ci == d:
		d._reset_xf()


## Cartita para los vuelos (en cualquier lienzo): borde amarillo, el color de su tipo y su arte.
func _mini_card_on(ci: CanvasItem, r: Rect2, id: String) -> void:
	ci.draw_rect(r, C_CARD_INK)
	ci.draw_rect(r.grow(-1), Color("#f8d030"))
	var col := Color("#d0d8e0")
	if CardDB.is_pokemon(id):
		var ts := CardDB.types(id)
		col = CARD_TYPE.get(ts[0] if not ts.is_empty() else "Colorless", CARD_TYPE["Colorless"])
	elif CardDB.is_basic_energy(id):
		col = CARD_TYPE.get(CardDB.basic_energy_type(id), col)
	ci.draw_rect(r.grow(-2), col.lerp(Color.WHITE, 0.3))
	var ar := Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4, r.size.y * 0.55))
	var tex: Texture2D = d.mesa._art_texture(id, maxi(2, int(ar.size.x)), maxi(2, int(ar.size.y)))
	if tex != null:
		ci.draw_texture_rect(tex, ar, false)
	elif CardDB.is_energy(id):
		ci.draw_circle(r.get_center(), r.size.x * 0.28, col.darkened(0.3))
		ci.draw_circle(r.get_center(), r.size.x * 0.12, Color.WHITE)
