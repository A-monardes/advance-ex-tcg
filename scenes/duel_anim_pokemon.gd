extends RefCounted
## Animaciones de los Pokémon: evolución, barra de vida, Fuera de Combate, brillo de los ex, espera, cartel de turno y daño a la Banca
## (Sacado de scenes/duel.gd: `d` es la pantalla de duelo; lo que sigue viviendo ahí se escribe d.algo.)

var d       # la pantalla de duelo (duel.gd)

const SpecialFX := preload("res://scenes/special_fx.gd")


func _init(duel) -> void:
	d = duel


# ===========================================================================
# Animación de evolución
# ===========================================================================
# El Pokémon parpadea en blanco cada vez más rápido, con rayos de luz girando;
# un destello final y chispas. Después de cada acción se miran las evoluciones
# nuevas en game.evolve_log (cartas en mano, Rare Candy, Poké-Powers, etc.).

func _check_evolutions() -> void:
	if d.game.evolve_log.size() <= d.evo_seen:
		return
	var list = d.game.evolve_log.slice(d.evo_seen)
	d.evo_seen = d.game.evolve_log.size()
	if d.animations_on:
		d.evo_anim = {"list": list, "i": 0, "t": 0.0}


const EVO_NOTE_TIME := 2.6   # segundos del aviso después de evolucionar


func _update_evo(delta: float) -> void:
	if d.evo_anim.has("note_t"):
		# Aviso después de la evolución (p.ej. un poder que solo se activa en el Activo)
		d.evo_anim["note_t"] += delta
		if d.evo_anim["note_t"] < EVO_NOTE_TIME:
			return
		d.evo_anim.erase("note_t")
		d.evo_anim["t"] = 1.0
	else:
		d.evo_anim["t"] += delta / d.EVO_TIME
	if d.evo_anim["t"] >= 1.0:
		var cur: Dictionary = d.evo_anim["list"][d.evo_anim["i"]]
		if cur.has("note") and cur["p"] == d.human and not d.evo_anim.get("noted", false):
			d.evo_anim["noted"] = true
			d.evo_anim["note_t"] = 0.0
			d.evo_anim["t"] = 1.0
			return
		d.evo_anim["noted"] = false
		d.evo_anim["t"] = 0.0
		d.evo_anim["i"] += 1
		if d.evo_anim["i"] >= d.evo_anim["list"].size():
			d.evo_anim = {}
			if d.anim.is_empty():
				d.ai_timer = d.AI_DELAY
				d._rebuild_menu()


## Rectángulo en pantalla de un Pokémon en juego (Activo: su carta grande; Banca: la cartita).
func _slot_rect(player: int, slot: int) -> Rect2:
	if d._dbl() and PlayerState.is_active_slot(slot):
		return d.mesa._dbl_card_rect(player, 1 if slot == PlayerState.ACTIVE2 else 0)
	if slot == -1:
		return d._card_rect(player)
	return d._bench_rect(player, slot)


## Evolución con ui/evo_fx.png (cuadros de 80x80: 0-2 anillo de puntos azules, 3-7 estallido
## de rayos, 8 aro dorado): los puntos giran y se cierran sobre la carta mientras se pone
## blanca, destello, y al aparecer la evolución estallan los rayos con el aro. En la Banca la
## carta primero crece al tamaño del Activo y al final vuelve a su lugar.
const EVO_GROW := 0.22      # segundos que tarda la carta de Banca en agrandarse
const EVO_SHRINK := 0.2

func _draw_evo() -> void:
	if d.evo_anim.is_empty() or d.evo_anim.has("note_t"):
		return
	var fx: Texture2D = d._ui_tex("evo_fx")
	var e0: Dictionary = d.evo_anim["list"][d.evo_anim["i"]]
	if fx == null or not e0.has("from_id"):
		_draw_evo_old()
		return
	var e := e0
	var pl: PlayerState = d.game.players[e["p"]]
	var mon: PokemonInPlay = e["mon"]
	var s := pl.slot_of(mon)
	if s == -2 or (s == -1 and pl.active != mon):
		return
	var sec: float = d.evo_anim["t"] * d.EVO_TIME
	var flash: float = d.EVO_FLASH * d.EVO_TIME
	var on_bench: bool = s != -1 and not (d._dbl() and PlayerState.is_active_slot(s))
	var r: Rect2 = d._art_rect(e["p"]) if s == -1 else _slot_rect(e["p"], s)
	if on_bench:
		# Al tamaño del Activo, alineada con su lugar en la Banca y sin salirse de la mesa
		var small := _slot_rect(e["p"], s)
		var big_side: float = d._art_rect(e["p"]).size.x
		var big := Rect2(Vector2(small.position.x, small.get_center().y - big_side / 2.0), Vector2(big_side, big_side))
		big.position.x = clampf(big.position.x, 2.0, d.W - big_side - 4.0)
		big.position.y = clampf(big.position.y, 2.0, d.BOX_Y - big_side - 4.0)
		var g := 1.0
		if sec < EVO_GROW:
			g = 1.0 - pow(1.0 - sec / EVO_GROW, 3.0)
		elif sec > d.EVO_TIME - EVO_SHRINK:
			g = pow(1.0 - (sec - (d.EVO_TIME - EVO_SHRINK)) / EVO_SHRINK, 3.0)
		r = Rect2(small.position.lerp(big.position, g), small.size.lerp(big.size, g)).abs()
		r.position = r.position.floor()
		r.size = r.size.floor()
	var c: Vector2 = r.get_center().floor()
	d.draw_rect(Rect2(0, 0, d.W, d.BOX_Y), Color(0, 0, 0, 0.25 * sin(minf(d.evo_anim["t"], 1.0) * PI)))
	# La carta: la forma anterior hasta el destello, después la nueva; se pone blanca y vuelve
	var white := 0.0
	var burst_t := 0.0
	if sec < flash:
		white = 0.9 * sec / flash
	elif sec < flash + 0.13:
		white = 1.0
	else:
		burst_t = clampf((sec - flash - 0.13) / 0.55, 0.0, 1.0)
		white = maxf(0.0, 1.0 - burst_t * 1.5)
	var art_id: String = e["from_id"] if sec < flash else e["to_id"]
	var side := int(r.size.x)
	if on_bench:
		d.draw_rect(Rect2(r.position + Vector2(2, 2), r.size + Vector2(1, 1)), Color("#202838"))
	d.draw_rect(r.grow(1), d.C_INK)
	var tex: Texture2D = d.mesa._art_texture(art_id, side, side) if side >= 8 else null
	if tex != null:
		d.draw_texture_rect(tex, Rect2(r.position, Vector2(side, side)), false)
	if white > 0.0:
		d.draw_rect(Rect2(r.position, Vector2(side, side)), Color(1, 1, 1, white))
	# Efectos, a escala de la carta (en el Activo de singles miden como en la maqueta)
	var sc: float = r.size.x / 46.0
	if on_bench and (sec < EVO_GROW or sec > d.EVO_TIME - EVO_SHRINK):
		return
	if sec < flash:
		_evo_cell(fx, [2, 1, 0][int(sec / 0.1) % 3], c, sc, 1.0)
	elif sec >= flash + 0.13 and burst_t < 1.0:
		_evo_cell(fx, 8, c, sc * (0.8 + burst_t * 0.8), 1.0 - burst_t * burst_t)
		var k := burst_t * 16.0
		_evo_cell(fx, 3 if k < 4.0 else mini(7, 4 + int((k - 4.0) / 3.0)), c, sc, 1.0)


func _evo_cell(fx: Texture2D, i: int, c: Vector2, sc: float, alpha: float) -> void:
	var sz := 80.0 * sc
	d.draw_texture_rect_region(fx, Rect2((c - Vector2(sz, sz) / 2.0).floor(), Vector2(sz, sz)), Rect2(i * 80, 0, 80, 80), Color(1, 1, 1, alpha))


func _draw_evo_old() -> void:
	var e: Dictionary = d.evo_anim["list"][d.evo_anim["i"]]
	var pl: PlayerState = d.game.players[e["p"]]
	var mon: PokemonInPlay = e["mon"]
	var s := pl.slot_of(mon)
	if s == -2 or (s == -1 and pl.active != mon):
		return
	var t: float = d.evo_anim["t"]
	var r = _slot_rect(e["p"], s)
	if s == -1:
		r = d._art_rect(e["p"])
	var c = r.get_center()
	d.draw_rect(Rect2(0, 0, d.W, d.BOX_Y), Color(0, 0, 0, 0.25 * sin(minf(t, 1.0) * PI)))
	if t < d.EVO_FLASH:
		var k = t / d.EVO_FLASH
		# Parpadeo cada vez más rápido entre la forma anterior y una silueta blanca
		var box = _slot_rect(e["p"], s)
		if sin(k * k * 70.0) > 0.0:
			d.draw_rect(r.grow(1), Color(1, 1, 1, 0.95))
			if s != -1:
				d.draw_rect(box, Color(1, 1, 1, 0.95))
		# Rayos de luz girando
		for i in 8:
			var ang = TAU * i / 8.0 + k * 4.0
			var len = 10.0 + k * 22.0
			d.draw_line(c + Vector2(cos(ang), sin(ang)) * 6.0, c + Vector2(cos(ang), sin(ang)) * len, Color(1, 1, 0.8, 0.4 + 0.6 * k), 1.0)
	else:
		var k = (t - d.EVO_FLASH) / (1.0 - d.EVO_FLASH)
		# Destello y anillo que se expande
		if k < 0.25:
			d.draw_rect(Rect2(0, 0, d.W, d.BOX_Y), Color(1, 1, 1, 0.7 * (1.0 - k / 0.25)))
		d.draw_arc(c, 6.0 + k * 30.0, 0, TAU, 24, Color(1, 1, 0.8, 1.0 - k), 2.0)
		# Chispas
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(e["to"])
		for i in 10:
			var ang := rng.randf() * TAU
			var p = c + Vector2(cos(ang), sin(ang)) * (8.0 + k * rng.randf_range(10, 24))
			d.anim_ataques._draw_burst(p, 2.5 * (1.0 - k) + 0.5, Color("#fff4a0"), 4)
# ===========================================================================
# Barra de vida animada
# ===========================================================================

func _shown_hp(m: PokemonInPlay) -> float:
	return d.hp_shown.get(m, float(clampi(m.hp_left(), 0, m.max_hp())))


## La ficha tiembla un momento cuando empiezan a bajar los PS (como en las batallas de GBA).
const HP_SHAKE_TIME := 0.3
var hp_drop_t := {}           # Pokémon -> cuándo empezaron a bajar sus PS (segundos)

func _hp_shake(m: PokemonInPlay) -> Vector2:
	if not hp_drop_t.has(m) or not d.animations_on:
		return Vector2.ZERO
	var k: float = (Clock.ms() / 1000.0 - float(hp_drop_t[m])) / HP_SHAKE_TIME
	if k >= 1.0:
		return Vector2.ZERO
	var amp = roundf(2.0 * (1.0 - k))
	return Vector2(amp if int(k * 12.0) % 2 == 0 else -amp, 0)


func _update_hp(delta: float) -> void:
	_collect_checkup()
	var alive := {}
	for pl in d.game.players:
		for m in pl.all_in_play():
			alive[m] = true
			var target := float(clampi(m.hp_left(), 0, m.max_hp()))
			if d.hp_hold.has(m):
				target = maxf(target, minf(float(d.hp_hold[m]), float(m.max_hp())))
			var cur: float = d.hp_shown.get(m, target)
			if cur > target and not hp_drop_t.has(m):
				hp_drop_t[m] = Clock.ms() / 1000.0
			elif cur <= target:
				hp_drop_t.erase(m)
			if cur != target:
				var step := maxf(45.0, absf(target - cur) * 2.5) * delta   # rápido al principio, frena al final
				cur = target if absf(target - cur) <= step else cur + signf(target - cur) * step
			d.hp_shown[m] = cur
	if d.hp_shown.size() > alive.size():
		for m in d.hp_shown.keys():
			if not alive.has(m):
				d.hp_shown.erase(m)
	for m in d.hp_hold.keys():
		if not alive.has(m):
			d.hp_hold.erase(m)


## Daño de veneno y quemadura del chequeo entre turnos: se ve aparte, después del ataque
## (la barra de PS se queda donde la dejó el golpe hasta que le toca).
func _collect_checkup() -> void:
	if not d._bodies_pending.is_empty() and d.anim.is_empty() and d.coin_anim.is_empty():
		# Poké-Bodies de la Banca que cambiaron el ataque: un aviso por cada uno (salvo que ya
		# tenga el de la Debilidad)
		for h in d._bodies_pending:
			if h is String:
				# El Estadio cambió el golpe: brilla su cartel y se explica con su texto
				if d.game.stadium != "" and not d.check_anim.any(func(c): return c["kind"] == "body" and c["bkind"] == "stadium"):
					d.check_anim.append({"kind": "body", "bkind": "stadium", "p": d.game.stadium_owner, "mon": null, "target": null,
							"wtype": "", "dmg": 0, "src": d.game.stadium_name(), "text": _stadium_effect_text(d.game.stadium), "t": 0.0})
				continue
			var pl: PlayerState = d.game.owner_of(h)
			if not pl.bench.has(h) or d.check_anim.any(func(c): return c["kind"] == "body" and c["mon"] == h) \
					or d.game.checkup_log.slice(d.checkup_seen).any(func(c): return c["kind"] == "body" and c["mon"] == h):
				continue
			var names: Array = h.abilities().filter(func(ab): return ab.get("kind", "") == "Poké-Body")
			d.check_anim.append({"kind": "body", "bkind": "generic", "p": pl.index, "mon": h, "target": null, "wtype": "", "dmg": 0,
					"src": " / ".join(names.map(func(ab): return ab["name"])), "text": str(names[0].get("text", "")) if not names.is_empty() else "", "t": 0.0})
		d._bodies_pending = []
	if d.game.notes.size() > d.notes_seen and d.anim.is_empty() and d.coin_anim.is_empty():
		# Avisos (un ataque que no hizo nada y por qué): se leen en el cuadro de texto
		for n in d.game.notes.slice(d.notes_seen):
			if d.animations_on:
				d.check_anim.append({"kind": "note", "p": n["p"], "mon": n["mon"], "l1": n["l1"], "l2": n["l2"], "dmg": 0, "t": 0.0})
		d.notes_seen = d.game.notes.size()
	if d.game.checkup_log.size() <= d.checkup_seen:
		return
	var batch: Array = d.game.checkup_log.slice(d.checkup_seen)
	d.checkup_seen = d.game.checkup_log.size()
	if not d.animations_on:
		return
	for e in batch:
		var m: PokemonInPlay = e["mon"]
		if not d.hp_hold.has(m):
			var total := 0
			for e2 in batch:
				if e2["mon"] == m:
					total += int(e2["dmg"])
			d.hp_hold[m] = clampi(m.hp_left(), 0, m.max_hp()) + total
		# El daño del Estadio se ve de una vez para todos los Pokémon a los que les toca
		if e["kind"] == "stadium" and not d.check_anim.is_empty():
			var last: Dictionary = d.check_anim[-1]
			if last["kind"] == "stadium" and last["src"] == e["src"] and float(last["t"]) == 0.0:
				last["hits"].append(e)
				continue
		var dd_: Dictionary = e.duplicate()
		dd_["t"] = 0.0
		if e["kind"] == "stadium":
			dd_["hits"] = [e]
		d.check_anim.append(dd_)


const CHECK_TIME := 1.1
const STADIUM_CHECK_TIME := 1.8
const BODY_CHECK_TIME := 2.0      # aviso de un Poké-Body (o carta) que cambió el golpe
const C_BODY := Color("#9058e0")
const NOTE_TIME := 2.6           # aviso de un ataque que no hizo nada

## Cómo se ve el daño de cada Estadio: color, efecto sobre cada Pokémon, partículas que
## cruzan la mesa (o "" si no hay) y sonido.
const STADIUM_FX := {
	"Desert Ruins": {"col": "#e0b060", "txt": "#fff0c8", "hit": "gx_arena", "storm": "clima_arena", "snd": "hit_Fighting"},
	"Cursed Stone": {"col": "#9050c8", "txt": "#f0d8ff", "hit": "gx_maldicion", "storm": "", "snd": "hit_Psychic"},
	"Team Magma Hideout": {"col": "#e86030", "txt": "#ffe0c0", "hit": "gx_ascuas", "storm": "", "snd": "hit_Fire"},
}


func _update_check(delta: float) -> void:
	var c: Dictionary = d.check_anim[0]
	var stadium: bool = c["kind"] == "stadium"
	if c["kind"] in ["body", "note"]:
		if float(c["t"]) == 0.0:
			d.snd.play("shine" if c["kind"] == "body" else "error")
		c["t"] = float(c["t"]) + delta / (BODY_CHECK_TIME if c["kind"] == "body" else NOTE_TIME)
		if float(c["t"]) >= 1.0:
			d.check_anim.pop_front()
			if d.check_anim.is_empty():
				d.ai_timer = d.AI_DELAY
				d._rebuild_menu()
		return
	if float(c["t"]) == 0.0:
		for e in (c["hits"] if stadium else [c]):
			var m: PokemonInPlay = e["mon"]
			if d.hp_hold.has(m):
				d.hp_hold[m] = int(d.hp_hold[m]) - int(e["dmg"])
				if int(d.hp_hold[m]) <= m.hp_left():
					d.hp_hold.erase(m)
		if stadium:
			d.snd.play(STADIUM_FX.get(c["src"], {}).get("snd", "hit_Colorless"))
		else:
			d.snd.play("hit_Psychic" if c["kind"] == "poison" else "hit_Fire")
	c["t"] = float(c["t"]) + delta / (STADIUM_CHECK_TIME if stadium else CHECK_TIME)
	if float(c["t"]) >= 1.0:
		d.check_anim.pop_front()
		if d.check_anim.is_empty():
			d.ai_timer = d.AI_DELAY
			d._rebuild_menu()


## Rectángulo del Pokémon en la mesa (Activo o Banca).
func _check_rect(pl: PlayerState, m: PokemonInPlay) -> Rect2:
	if d._dbl():
		if pl.active == m or pl.active2 == m:
			return d.mesa._dbl_card_rect(pl.index, 1 if pl.active2 == m else 0)
	elif pl.active == m:
		return d._card_rect(pl.index)
	var i := pl.bench.find(m)
	return d._bench_rect(pl.index, maxi(0, i))


## El Activo titila del color del estado y sube el número ("-10" violeta o naranja).
func _draw_check() -> void:
	if d.check_anim.is_empty() or not d.anim.is_empty() or not d.coin_anim.is_empty() or not d.evo_anim.is_empty():
		return
	var c: Dictionary = d.check_anim[0]
	if c["kind"] == "stadium":
		_draw_stadium_check(c)
		return
	if c["kind"] == "body":
		_draw_body_check(c)
		return
	if c["kind"] == "note":
		_draw_note_check(c)
		return
	var m: PokemonInPlay = c["mon"]
	var pl: PlayerState = d.game.players[c["p"]]
	var r := _check_rect(pl, m)
	var t: float = c["t"]
	var col := Color("#b058e0") if c["kind"] == "poison" else Color("#f87830")
	if t < 0.45 and int(t * 18.0) % 2 == 0:
		d.draw_rect(r, Color(col, 0.45))
	var tc := Color("#fcd0ff") if c["kind"] == "poison" else Color("#ffe8a8")
	_draw_check_number(r, t, int(c["dmg"]), col, tc)


## Aviso de "no hizo nada": el atacante titila en gris y arriba aparece "No effect".
func _draw_note_check(c: Dictionary) -> void:
	var m: PokemonInPlay = c["mon"]
	var pl: PlayerState = d.game.players[c["p"]]
	if m == null or not pl.all_in_play().has(m):
		return
	var r := _check_rect(pl, m)
	var t: float = c["t"]
	if t < 0.35 and int(t * 16.0) % 2 == 0:
		d.draw_rect(r, Color(0.55, 0.55, 0.6, 0.5))
	var txt := "No effect"
	var w: float = d._text_w(txt)
	var a := clampf((1.0 - t) * 5.0, 0.0, 1.0)
	var p := (r.get_center() + Vector2(-w / 2.0, -6.0 - minf(t, 0.3) * 20.0)).round()
	d.draw_rect(Rect2(p + Vector2(-3, -1), Vector2(w + 6, 12)), Color(0.15, 0.15, 0.2, 0.8 * a))
	d._text(p, txt, Color(0.92, 0.92, 0.96, a))


func _draw_check_number(r: Rect2, t: float, dmg: int, col: Color, tc: Color) -> void:
	var txt = "-%d" % dmg
	var sc := 1.5 + (sin(clampf(t * 5.0, 0.0, 1.0) * PI) * 0.5 if t < 0.2 else 0.0)
	var w: float = d._text_w(txt) * sc
	var p = r.get_center() + Vector2(-w / 2.0, -4.0 - minf(t, 0.6) * 14.0)
	tc.a = clampf((1.0 - t) * 4.0, 0.0, 1.0)
	d.draw_rect(Rect2(p.round() + Vector2(-3, 0), Vector2(w + 6, 12.0 * sc)), Color(col.darkened(0.6), 0.8 * tc.a))
	d.draw_set_transform(d._base_off + p.round(), 0, Vector2(sc, sc))
	d._text(Vector2.ZERO, txt, tc)
	d._reset_xf()


## Daño del Estadio: la mesa se tiñe de su color (la arena de Desert Ruins la cruza en
## ráfagas), el cartel del Estadio salta y cada Pokémon dañado recibe su efecto y su número.
func _draw_stadium_check(c: Dictionary) -> void:
	var t: float = c["t"]
	var fxd: Dictionary = STADIUM_FX.get(c["src"], {"col": "#c0c0c0", "txt": "#ffffff", "hit": "", "storm": ""})
	var col := Color(fxd["col"])
	var env := clampf(t / 0.15, 0.0, 1.0) * clampf((1.0 - t) / 0.25, 0.0, 1.0)
	var table := Rect2(0, 0, d.W, d.BOX_Y)
	d.draw_rect(table, Color(col, 0.15 * env))
	var storm: String = fxd["storm"]
	if storm != "":
		# Pantalla de clima de Mystery Dungeon: dos capas de arena que cruzan la mesa a
		# distinta velocidad (la clara, más rápida, por arriba)
		for layer in [[storm, 90.0, 0.9], [storm + "_luz", 170.0, 0.8]]:
			var tex = SpecialFX.fx(layer[0])
			if tex == null:
				continue
			var tw: float = tex.get_width()
			var th: float = minf(tex.get_height(), float(d.BOX_Y))
			var off := fposmod(t * STADIUM_CHECK_TIME * float(layer[1]), tw)
			var x := -off
			while x < d.W:
				d.draw_texture_rect_region(tex, Rect2(x, 0, tw, d.BOX_Y), Rect2(0, 0, tw, th), Color(1, 1, 1, float(layer[2]) * env))
				x += tw
	# El cartel del Estadio salta y brilla
	if not d._stadium_layout.is_empty():
		var tr: Rect2 = d._stadium_layout["rect"]
		var pulse := 0.5 + 0.5 * sin(t * TAU * 3.0)
		d.draw_rect(tr.grow(2), Color(col.lightened(0.4), 0.8 * env * pulse), false, 2.0)
	var tc := Color(fxd["txt"])
	var hit: String = fxd["hit"]
	for e in c["hits"]:
		var pl: PlayerState = d.game.players[e["p"]]
		var m: PokemonInPlay = e["mon"]
		if not pl.all_in_play().has(m):
			continue
		var r := _check_rect(pl, m)
		var kt := clampf((t - 0.2) / 0.8, 0.0, 1.0)
		if kt <= 0.0:
			continue
		if kt < 0.4 and int(kt * 18.0) % 2 == 0:
			d.draw_rect(r, Color(col, 0.5))
		if hit != "" and SpecialFX.has_fx(hit) and kt < 0.7:
			var sc := clampf(r.size.y / 32.0, 0.6, 1.4)
			SpecialFX.fx_draw(d, hit, SpecialFX.fx_frame(hit, kt / 0.7), r.get_center(), sc, 1.0)
		_draw_check_number(r, kt, int(e["dmg"]), col, tc)


# ===========================================================================
# Fuera de combate
# ===========================================================================
# El Pokémon parpadea en blanco, se hunde y se desvanece en polvo.

# --- Animaciones de KO: abajo del cartel, una al azar en cada KO ---------------------------
# "win": quedó KO un Pokémon del rival (lo hizo el jugador); "lose": uno del jugador.
# Cada una es una función _ko_<nombre>(s, piso, fade) que dura KO_ANIM_TIME segundos;
# sus sprites van en mundo/propios/ko/. Para sumar otra: la función y su nombre acá.
const KO_ANIMS := {"win": ["tyrogue", "clefairy", "dusclops"], "lose": ["voltorb", "ditto", "clefairy_huye"]}
const KO_ANIM_TIME := 2.0
const KO_FEST_TIME := 2.6     # el KO entero cuando hay animación (el cartel aparece al 20%)

## Qué animación le toca a este KO ("" si ninguna: faltan los sprites). Se elige una vez.
func _ko_fest(e: Dictionary) -> String:
	if not e.has("fest"):
		var pool: Array = KO_ANIMS["win" if int(e["p"]) != d.human else "lose"]
		var ok: Array = pool.filter(func(n): return ImgLoad.exists("res://mundo/propios/ko/%s.png" % KO_FIRST[n]))
		e["fest"] = ok[randi() % ok.size()] if not ok.is_empty() else ""
	return e["fest"]


## Un sprite de cada animación, para saber si están los archivos
const KO_FIRST := {"tyrogue": "tyrogue_quieto1", "voltorb": "voltorb_mareo1", "ditto": "ditto_quieto1",
		"clefairy": "clefairy_planta", "clefairy_huye": "clefairy_corre1",
		"dusclops": "dusclops1"}


func _ko_dur(e: Dictionary) -> float:
	return KO_FEST_TIME if _ko_fest(e) != "" else d.KO_TIME


func _update_ko(delta: float) -> void:
	d.ko_anim[0]["t"] += delta / _ko_dur(d.ko_anim[0])
	if d.ko_anim[0]["t"] >= 1.0:
		d.ko_anim.pop_front()
		if d.ko_anim.is_empty():
			d.ai_timer = d.AI_DELAY
			d._rebuild_menu()


func _draw_ko() -> void:
	if d.ko_anim.is_empty() or not d.check_anim.is_empty() or not d.anim.is_empty() or not d.coin_anim.is_empty() or not d.evo_anim.is_empty():
		return
	var k: Dictionary = d.ko_anim[0]
	var t: float = minf(1.0, float(k["t"]) * _ko_dur(k) / d.KO_TIME)    # se hunde siempre igual de rápido
	var active: bool = PlayerState.is_active_slot(k["slot"])
	var mine: bool = k["p"] == d.human
	var panel: Rect2
	var portrait := Rect2()
	if active and d._dbl():
		var di = 1 if k["slot"] == PlayerState.ACTIVE2 else 0
		panel = d.mesa._dbl_info_rect(k["p"], di)
		portrait = d.mesa._dbl_card_rect(k["p"], di)
	elif active:
		panel = d._info_rect(k["p"])
		portrait = d._card_rect(k["p"])
	else:
		panel = d._bench_rect(k["p"], k["slot"])
	var tc: Color = d.TYPE_COLORS.get(CardDB.types(k["id"])[0] if not CardDB.types(k["id"]).is_empty() else "Colorless", d.C_PANEL_DARK)
	# El arte de la carta: el retrato del Activo o la carta chica de la Banca
	var art_r := portrait if portrait.size.x > 0 else (panel if not active else Rect2())
	if t < 0.3:
		# Parpadeo en blanco
		var on := int(t * 20) % 2 == 0
		if active:
			d.draw_rect(panel, d.C_PANEL if not on else Color.WHITE)
			d.draw_rect(panel, d.C_TEXT, false)
			d._text_fit(panel.position + Vector2(7, 1), k["name"], d.C_TEXT, panel.size.x - 10)
		if art_r.size.x > 0:
			if on:
				d.draw_rect(art_r, Color.WHITE)
			else:
				d.imagenes._draw_card_image(art_r, k["id"])
		return
	# El panel se hunde y se desvanece
	var u := clampf((t - 0.3) / 0.32, 0.0, 1.0)
	var a := 1.0 - u
	if active:
		var h: float = panel.size.y * (1.0 - u)
		var rr = Rect2(panel.position + Vector2(0, panel.size.y - h), Vector2(panel.size.x, h))
		d.draw_rect(rr, Color(d.C_PANEL, a))
		d.draw_rect(rr, Color(d.C_TEXT, a), false)
		for i in 10:
			var px := panel.position.x + fmod(i * 37.0, panel.size.x)
			d.draw_rect(Rect2(px, panel.end.y - u * (8.0 + (i % 4) * 5.0), 1.5, 1.5), Color(1, 1, 1, a))
	if art_r.size.x > 0:
		# Como en los juegos de GBA: el Pokémon cae y se pierde por el borde de abajo de su lugar
		d.draw_rect(art_r, Color(0.02, 0.02, 0.06))
		var fall := u * u * art_r.size.y
		var sz: int = d.imagenes._tex_size(int(art_r.size.x))
		var tex: Texture2D = d.imagenes._card_texture(k["id"], sz)
		if fall < art_r.size.y - 1 and tex != null:
			var vis := art_r.size.y - fall
			var src := Rect2(0, 0, tex.get_width(), tex.get_height() * vis / art_r.size.y)
			d.draw_texture_rect_region(tex, Rect2(art_r.position + Vector2(0, fall), Vector2(art_r.size.x, vis)), src)
		d.draw_rect(art_r, d.C_TEXT, false)
	if CardDB.is_ex(k["id"]):
		_draw_ex_ko_banner(u, panel.get_center() if portrait.size.x <= 0 else portrait.get_center())


func _ko_title_showing() -> bool:
	return not d.ko_anim.is_empty() and d.check_anim.is_empty() and d.anim.is_empty() and d.coin_anim.is_empty() \
			and d.evo_anim.is_empty() and float(d.ko_anim[0]["t"]) >= 0.2


## El cartel "KNOCKED OUT!" va encima de todo lo de la mesa (también de la pestaña del Estadio).
func _draw_ko_overlay() -> void:
	if d.ko_anim.is_empty() or not d.check_anim.is_empty() or not d.anim.is_empty() or not d.coin_anim.is_empty() or not d.evo_anim.is_empty():
		return
	var e: Dictionary = d.ko_anim[0]
	_draw_ko_title(e["t"], CardDB.is_ex(e["id"]), e.get("ohko", false), _ko_fest(e), _ko_dur(e))


## "KNOCKED OUT!" con las letras del título: entra de golpe (grande y se achica) en el
## medio de la mesa; si era un ex, abajo aparece "2 PRIZES!".
func _draw_ko_title(t: float, ex: bool, ohko := false, fest := "", dur: float = 1.6) -> void:
	var t0 := 0.2
	if t < t0:
		return
	var k := (t - t0) / (1.0 - t0)
	var fade = clampf((1.0 - k) / 0.12, 0.0, 1.0)
	var cy = d.BOX_Y / 2.0 - (6.0 if ex else 0.0)
	var band_h := 44.0 if ex else 28.0
	var edge := Color("#f8d030") if ohko else Color("#f85838")
	var top: float = cy - 14
	if fest != "":
		# Con animación: la franja se agranda hacia abajo y la animación va en ella
		top = 10.0 if ex else 18.0
		cy = top + 14
		band_h = 94.0 if ex else 88.0
	if ohko:
		# KO de un golpe: destello blanco, rayos que salen del medio y la franja dorada
		d.draw_rect(Rect2(0, 0, d.W, d.BOX_Y), Color(1, 1, 1, clampf(1.0 - k / 0.12, 0.0, 1.0) * 0.85))
		_draw_ohko_rays(Vector2(d.W / 2.0, top + band_h / 2.0), k, fade)
	var band_a := 0.88 if fest != "" else (0.65 if ohko else 0.55)     # con el festejo, casi opaca: la mesa distrae
	d.draw_rect(Rect2(0, top, d.W, band_h), Color(0.08, 0.02, 0.02, band_a * fade) if not ohko else Color(0.16, 0.06, 0.0, band_a * fade))
	d.draw_rect(Rect2(0, top, d.W, 1), Color(edge, 0.9 * fade))
	d.draw_rect(Rect2(0, top + band_h - 1, d.W, 1), Color(edge, 0.9 * fade))
	if fest != "":
		call("_ko_" + fest, (t - t0) * dur, Vector2(d.W / 2.0, top + band_h - 4), fade)
	_draw_pop_art("ko_ohko" if ohko else "ko", Vector2(d.W / 2.0, cy), k / 0.1, fade)
	if ex:
		_draw_pop_art("ko_premios", Vector2(d.W / 2.0, cy + 18), (k - 0.25) / 0.1, fade)


## KO del rival: Tyrogue le pega a la bolsa de arena y al final levanta el puño (2 s). s: segundos desde
## que aparece el cartel; ground: el piso (centro de la escena). Sprites en mundo/propios/ko/.
## [cuadro, desde (s), alto del salto]; los golpes: [cuándo (s), fuerza (rad), dónde pega (y)]
const TY_STEPS := [["quieto1", 0.0], ["quieto2", 0.15], ["quieto3", 0.3], ["paso", 0.42],
		["patada", 0.52], ["quieto3", 0.72], ["paso", 0.86], ["giro", 0.94], ["festejo", 1.16]]
const TY_FEST := 1.16       # desde acá levanta el puño hasta el final
const TY_HITS := [[0.55, 0.22, -24.0], [0.98, 0.38, -30.0]]
const TY_SCALE := 0.75      # Tyrogue y la bolsa, más chicos que el sprite original
## Dónde está la cabeza en cada cuadro (x desde la izquierda): con eso no "salta" entre cuadros
const TY_HEAD := {"quieto1": 9.5, "quieto2": 13.5, "quieto3": 14.5, "paso": 10.5,
		"patada": 14.0, "giro": 22.0, "festejo": 12.5}
const TY_LIFT := {"giro": 8.0}
## Los golpes que avanzan hacia la bolsa (px)
const TY_FWD := {"giro": 8.0}

func _ko_tyrogue(s: float, ground: Vector2, fade: float) -> void:
	var px = d.pokedex
	var bag: Texture2D = px._img("res://mundo/propios/ko/bolsa.png")
	var frame := "quieto1"
	for st in TY_STEPS:
		if s >= st[1]:
			frame = st[0]
	var ty: Texture2D = px._img("res://mundo/propios/ko/tyrogue_%s.png" % frame)
	if ty == null or bag == null:
		return
	var col := Color(1, 1, 1, fade)
	var sc := Vector2(TY_SCALE, TY_SCALE)
	# La bolsa: se inclina hacia atrás con cada golpe y vuelve bamboleándose (eje en la base)
	var ang := 0.0
	for h in TY_HITS:
		var dt: float = s - h[0]
		if dt >= 0.0:
			ang += h[1] * exp(-4.5 * dt) * sin(dt * 15.0)
	d._set_xf(Transform2D(ang, sc, 0.0, (ground + Vector2(26, 0) * TY_SCALE).round()))
	d.draw_texture(bag, Vector2(-bag.get_width() / 2.0, -bag.get_height()).floor(), col)
	# Tyrogue: parado a la izquierda de la bolsa, mirando hacia ella (todo en px del sprite)
	d._set_xf(Transform2D(0.0, sc, 0.0, ground.round()))
	var head_x: float = -22.0 + float(TY_FWD.get(frame, 0.0))
	var lift: float = TY_LIFT.get(frame, 0.0)
	if frame == "festejo":
		lift = 5.0 * maxf(0.0, sin((s - TY_FEST) * PI / 0.25)) if s < TY_FEST + 0.25 else 0.0     # saltito
	var pos := Vector2(head_x - float(TY_HEAD.get(frame, ty.get_width() / 2.0)), -ty.get_height() - lift)
	d.draw_texture(ty, pos.floor(), col)
	# Destello donde pega
	for h in TY_HITS:
		var dt: float = s - h[0]
		if dt >= 0.0 and dt < 0.1:
			var c := Vector2(26.0 - bag.get_width() / 2.0 + 2, h[2])
			var r := 3.0 + dt * 60.0
			var a := (1.0 - dt / 0.1) * fade
			for i in 8:
				var v := Vector2.from_angle(TAU * i / 8.0)
				d.draw_line(c + v * r * 0.4, c + v * r, Color(1, 1, 0.8, a), 1.5)
	d._reset_xf()


## KO propio: Voltorb entra rodando, choca en el medio (nube de polvo), salta y queda dado
## vuelta, mareado, con los pajaritos dando vueltas.
const VO_STOP := 0.7     # cuando choca
const VO_FLIP := 0.95    # cuando cae dado vuelta

func _ko_voltorb(s: float, ground: Vector2, fade: float) -> void:
	var px = d.pokedex
	var col := Color(1, 1, 1, fade)
	var tex: Texture2D
	var pos: Vector2
	if s < VO_STOP:
		# Rodando de izquierda a derecha, frenando un poco al final
		var q := s / VO_STOP
		var x := lerpf(-20.0, ground.x, 1.0 - (1.0 - q) * (1.0 - q))
		var f := int(x / 6.0) % 8     # un cuadro cada 6 px: rueda sin patinar
		tex = px._img("res://mundo/propios/ko/voltorb_rueda%d.png" % (posmod(f, 8) + 1))
		if tex == null:
			return
		pos = Vector2(x - tex.get_width() / 2.0, ground.y - tex.get_height())
	elif s < VO_FLIP:
		# El choque lo hace saltar (sigue rodando en el aire)
		var q := (s - VO_STOP) / (VO_FLIP - VO_STOP)
		tex = px._img("res://mundo/propios/ko/voltorb_rueda%d.png" % (int(q * 6.0) % 8 + 1))
		if tex == null:
			return
		pos = Vector2(ground.x - tex.get_width() / 2.0, ground.y - tex.get_height() - sin(q * PI) * 16.0)
	else:
		# Mareado: los tres cuadros en bucle (con los pajaritos)
		var f := int((s - VO_FLIP) / 0.14) % 3
		tex = px._img("res://mundo/propios/ko/voltorb_mareo%d.png" % (f + 1))
		if tex == null:
			return
		pos = Vector2(ground.x - tex.get_width() / 2.0, ground.y - tex.get_height())
	# Nube de polvo del choque (detrás de Voltorb): dos nubecitas que se abren y se achican
	var ds := s - VO_STOP
	if ds >= 0.0 and ds < 0.3:
		var puff: Texture2D = px._img("res://mundo/propios/ko/humo%d.png" % (3 if ds < 0.15 else 4))
		if puff != null:
			for side in [-1.0, 1.0]:
				var c := Vector2(ground.x + side * (12.0 + ds * 40.0), ground.y - puff.get_height() / 2.0)
				d.draw_texture(puff, (c - Vector2(puff.get_width(), puff.get_height()) / 2.0).floor(), Color(1, 1, 1, fade * (1.0 - ds / 0.3 * 0.5)))
	d.draw_texture(tex, pos.floor(), col)


## KO propio: Ditto rebota tranquilo, recibe el golpe (se aplasta y tiembla), pone cara
## triste y se derrite.
const DI_HIT := 0.5       # el golpe
const DI_SAD := 0.75      # cara triste
const DI_MELT := 1.35     # se derrite

func _ko_ditto(s: float, ground: Vector2, fade: float) -> void:
	var px = d.pokedex
	var frame := "ditto_derretido"
	var dx := 0.0
	if s < DI_HIT:
		frame = "ditto_quieto%d" % (int(s / 0.12) % 2 + 1)      # rebota en el lugar
	elif s < DI_SAD:
		frame = "ditto_aprieta"
		dx = roundf(sin((s - DI_HIT) * 70.0) * 2.0 * (1.0 - (s - DI_HIT) / (DI_SAD - DI_HIT)))   # tiembla
	elif s < DI_MELT:
		frame = "ditto_triste"
	var tex: Texture2D = px._img("res://mundo/propios/ko/%s.png" % frame)
	if tex == null:
		return
	d.draw_texture(tex, Vector2(ground.x - tex.get_width() / 2.0 + dx, ground.y - tex.get_height()).floor(), Color(1, 1, 1, fade))
	# Destello del golpe
	var dt := s - DI_HIT
	if dt >= 0.0 and dt < 0.12:
		var c := Vector2(ground.x, ground.y - 12)
		var r := 6.0 + dt * 130.0
		var a := (1.0 - dt / 0.12) * fade
		for i in 10:
			var v := Vector2.from_angle(TAU * i / 10.0 + 0.3)
			d.draw_line(c + v * r * 0.5, c + v * r, Color(1, 1, 0.8, a), 1.5)


## Dibuja un sprite de mundo/propios/ko/ con los pies en p (centrado en x).
func _ko_sprite(name: String, p: Vector2, fade: float) -> Texture2D:
	var tex: Texture2D = d.pokedex._img("res://mundo/propios/ko/%s.png" % name)
	if tex != null:
		d.draw_texture(tex, Vector2(p.x - tex.get_width() / 2.0, p.y - tex.get_height()).floor(), Color(1, 1, 1, fade))
	return tex


## KO del rival: Clefairy llega con su flor, la suelta (se va volando) y festeja.
const CL_STOP := 0.6      # llega al medio
const CL_DROP := 0.85     # suelta la flor
const CL_DANCE := 1.1     # festeja

func _ko_clefairy(s: float, ground: Vector2, fade: float) -> void:
	if s < CL_STOP:
		# Entra desde la izquierda dando saltitos
		var q := s / CL_STOP
		var x := lerpf(-20.0, ground.x, 1.0 - (1.0 - q) * (1.0 - q))
		_ko_sprite("clefairy_planta", Vector2(x, ground.y - absf(sin(s * 18.0)) * 3.0), fade)
	elif s < CL_DROP:
		_ko_sprite("clefairy_planta", ground, fade)
	else:
		# La flor sube y se aleja balanceándose; Clefairy se queda mirando y después baila
		var u := s - CL_DROP
		# (se desvanece antes de salir de la franja)
		var fp := ground + Vector2(4.0 + sin(u * 6.0) * 4.0 + u * 30.0, -u * 30.0)
		_ko_sprite("planta", fp, fade * clampf(1.0 - (u - 0.3) / 0.4, 0.0, 1.0))
		if s < CL_DANCE:
			_ko_sprite("clefairy_suelta", ground, fade)
		else:
			var f := int((s - CL_DANCE) / 0.15) % 4
			var frame: String = ["clefairy_baila1", "clefairy_frente", "clefairy_baila2", "clefairy_frente"][f]
			_ko_sprite(frame, ground - Vector2(0, absf(sin((s - CL_DANCE) * PI / 0.3)) * 4.0), fade)


## KO propio: Clefairy se asusta, se da vuelta y sale corriendo llorando.
func _ko_clefairy_huye(s: float, ground: Vector2, fade: float) -> void:
	if s < 0.35:
		_ko_sprite("clefairy_frente", ground, fade)
	elif s < 0.6:
		var u := (s - 0.35) / 0.25
		_ko_sprite("clefairy_sorpresa", ground - Vector2(0, sin(u * PI) * 6.0), fade)    # da un respingo
	elif s < 0.85:
		_ko_sprite("clefairy_susto", ground + Vector2(roundf(sin(s * 80.0) * 1.5), 0), fade)    # tiembla
	elif s < 1.05:
		_ko_sprite("clefairy_espalda%d" % (int((s - 0.85) / 0.1) % 2 + 1), ground, fade)
	else:
		# Sale corriendo hacia la izquierda, cada vez más rápido
		var u := s - 1.05
		var x := ground.x - u * 60.0 - u * u * 110.0
		_ko_sprite("clefairy_corre%d" % (int(u / 0.07) % 9 + 1), Vector2(x, ground.y), fade)


## KO del rival: Dusclops abre los brazos, junta las manos y entre ellas se forma un
## remolino violeta que se queda girando.
const DC_STEPS := [["dusclops1", 0.0], ["dusclops2", 0.25], ["dusclops3", 0.4], ["dusclops4", 0.55],
		["dusclops5", 0.8], ["dusclops3", 0.95]]
const DC_SWIRL := 1.0     # aparece el remolino
const DC_HANDS := -26.0   # altura de las manos (desde los pies)

func _ko_dusclops(s: float, ground: Vector2, fade: float) -> void:
	var frame := "dusclops1"
	for st in DC_STEPS:
		if s >= st[1]:
			frame = st[0]
	if s >= DC_SWIRL:
		frame = "dusclops%d" % (3 if int((s - DC_SWIRL) / 0.25) % 2 == 0 else 2)    # sostiene el remolino
	_ko_sprite(frame, ground, fade)
	if s < DC_SWIRL:
		return
	# El remolino en las manos: crece (chico, mediano, grande) y después gira en cuartos de
	# vuelta (así no se deforman los píxeles)
	var u := s - DC_SWIRL
	var sw := "remolino2" if u < 0.1 else ("remolino1" if u < 0.2 else "remolino3")
	var st: Texture2D = d.pokedex._img("res://mundo/propios/ko/%s.png" % sw)
	if st == null:
		return
	var quarter := int(u / 0.09) % 4 if u >= 0.2 else 0
	d._set_xf(Transform2D(-quarter * PI / 2.0, (ground + Vector2(0, DC_HANDS)).round()))
	d.draw_texture(st, (-Vector2(st.get_width(), st.get_height()) / 2.0).floor(), Color(1, 1, 1, fade))
	d._reset_xf()


## Rayos dorados que salen del centro de la mesa (KO de un golpe).
func _draw_ohko_rays(c: Vector2, k: float, fade: float) -> void:
	var n := 14
	for i in n:
		var ang := TAU * i / n + k * 0.6
		var r0 := 18.0 + k * 40.0
		var r1 := r0 + 30.0 + (i % 3) * 14.0
		var a := Vector2(cos(ang), sin(ang) * 0.55)
		d.draw_line(c + a * r0, c + a * r1, Color(1.0, 0.85, 0.3, 0.55 * fade * clampf(k * 6.0, 0.0, 1.0)), 2.0)


## Dibuja un cartel de ui/ centrado en c: con p de 0 a 1 entra de golpe (de grande a su
## tamaño); p < 0 todavía no se ve.
func _draw_pop_art(id: String, c: Vector2, p: float, alpha: float = 1.0) -> void:
	if p < 0.0:
		return
	var tex := _banner_art(id)
	if tex == null:
		return
	var q = clampf(p, 0.0, 1.0)
	var sc = 1.0 + 1.2 * (1.0 - q) * (1.0 - q)
	var sz := Vector2(tex.get_width(), tex.get_height())
	d.draw_set_transform(d._base_off + Vector2(roundf(c.x), roundf(c.y)), 0, Vector2(sc, sc))
	d.draw_texture(tex, (-sz / 2.0).round(), Color(1, 1, 1, alpha * clampf(q * 3.0, 0.0, 1.0)))
	d._reset_xf()


## Cae un Pokémon ex: tus destellos dorados salen del lugar y un cartel "2 PRIZES!" en el
## medio de la mesa (entra grande y se acomoda, como el de la debilidad).
func _draw_ex_ko_banner(u: float, from: Vector2) -> void:
	for i in 6:
		var ang := TAU * i / 6.0 + u * 1.5
		var sp = from + Vector2(cos(ang), sin(ang)) * (6.0 + u * 30.0)
		if d.SpecialFX.has_fx("estrellas"):
			d.SpecialFX.fx_draw(d, "estrellas", 1, sp, 0.45 + 0.2 * sin(u * PI), 1.0 - u, 0.0, false, Color("#f8d860"))
		else:
			d.anim_ataques._draw_burst(sp, 3.0, Color("#f8d860", 1.0 - u), 4)
	# El texto "2 PRIZES!" va en _draw_ko_title, con las letras del título
# ===========================================================================
# Pokémon ex: brillo al llegar a la mesa
# ===========================================================================
# Cuando un Pokémon ex aparece en la mesa (lo bajás, evoluciona a ex o sube a la Banca),
# una franja de luz cruza la carta, el borde destella en dorado y saltan tus destellos.

## Nada se está animando en la mesa (para el brillo de los ex y el balanceo del Activo).
func _board_idle() -> bool:
	return d.anim.is_empty() and d.coin_anim.is_empty() and d.evo_anim.is_empty() and d.ko_anim.is_empty() and d.check_anim.is_empty() \
			and d.move_anim.is_empty() and d.energy_anim.is_empty() and d.prize_anim.is_empty() and d.trainer_anim.is_empty() \
			and d.power_anim.is_empty() and d.banner.is_empty() and d.rival_intro.is_empty() and d.deck_anim.is_empty() and d.vs_anim.is_empty() and d.intro == ""


func _update_ex_shine(delta: float) -> void:
	if d.game.phase in ["setup", "first"]:
		return                      # en la preparación las cartas todavía están boca abajo
	var live := {}
	for pl: PlayerState in d.game.players:
		for m: PokemonInPlay in pl.all_in_play():
			live[m] = true
			var top := m.top()
			if CardDB.is_ex(top) and str(d.ex_seen.get(m, "")) != top:
				if d.animations_on and d.anim_ataques._is_moving(m):
					continue                # todavía está llegando: brilla cuando se acomode
				d.ex_seen[m] = top
				if d.animations_on:
					d.ex_shine[m] = {"t": 0.0, "snd": false}
	for m in d.ex_seen.keys():
		if not live.has(m):
			d.ex_seen.erase(m)
			d.ex_shine.erase(m)
	if d.ex_shine.is_empty() or not _board_idle():
		return
	var first = d.ex_shine.keys()[0]          # de a uno
	var e: Dictionary = d.ex_shine[first]
	if not e["snd"]:
		e["snd"] = true
		d.snd.play("shine")
	e["t"] += delta / d.EX_SHINE_TIME
	if e["t"] >= 1.0:
		d.ex_shine.erase(first)


## Dónde está dibujado un Pokémon en la mesa (la carta grande del Activo o la de la Banca).
func _mon_rect(m: PokemonInPlay) -> Rect2:
	for pl: PlayerState in d.game.players:
		if d._dbl() and pl.is_active(m):
			return d.mesa._dbl_card_rect(pl.index, 0 if pl.active == m else 1)
		if pl.active == m:
			return d.mesa._portrait_rect(d._card_rect(pl.index).position + _idle_bob(pl))
		var i := pl.bench.find(m)
		if i >= 0:
			return d._bench_rect(pl.index, i)
	return Rect2()


func _draw_ex_shine() -> void:
	if d.ex_shine.is_empty() or not _board_idle():
		return
	var m = d.ex_shine.keys()[0]
	var r := _mon_rect(m)
	if r.size.x <= 0:
		return
	var t: float = d.ex_shine[m]["t"]
	var gold := Color("#f8d030")
	# El borde destella en dorado
	var ga := sin(clampf(t / 0.5, 0.0, 1.0) * PI)
	d.draw_rect(r.grow(1), Color(gold, ga), false, 1.0)
	d.draw_rect(r.grow(2), Color(gold, ga * 0.4), false, 1.0)
	# La franja de luz cruza en diagonal (recortada a la carta)
	if t < 0.6:
		var k := t / 0.6
		var slant = r.size.y * 0.45
		var x = r.position.x - 8.0 + (r.size.x + slant + 16.0) * k
		var card = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		for band: Array in [[0.0, 6.0, 0.7], [-9.0, 2.0, 0.45]]:
			var bx: float = x + float(band[0])
			var bw: float = band[1]
			var poly = PackedVector2Array([Vector2(bx - slant, r.end.y), Vector2(bx - slant + bw, r.end.y),
					Vector2(bx + bw, r.position.y), Vector2(bx, r.position.y)])
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(poly, card):
				d.draw_colored_polygon(piece, Color(1, 1, 1, float(band[2])))
	# Destellos en las esquinas, uno detrás del otro
	var corners = [r.position + Vector2(r.size.x - 2, 3), r.position + Vector2(3, r.size.y * 0.55), r.end - Vector2(4, 3)]
	for i in corners.size():
		var st := 0.3 + i * 0.15
		if t < st or t > st + 0.45:
			continue
		var q := (t - st) / 0.45
		var sc = sin(q * PI)
		if d.SpecialFX.has_fx("estrellas"):
			d.SpecialFX.fx_draw(d, "estrellas", 1, corners[i], 0.35 + 0.4 * sc, sc, q * 1.2)
		else:
			d.anim_ataques._draw_burst(corners[i], 1.5 + 3.0 * sc, Color(1, 1, 1, sc), 4)
# ===========================================================================
# El Activo espera
# ===========================================================================
# Si es tu turno y tardás en jugar (IDLE_AFTER segundos sin tocar nada, con la mesa
# quieta), tu Activo empieza a subir y bajar un píxel, como los Pokémon de las batallas de
# GBA mientras esperan una orden. Apenas tocás una tecla, se queda quieto. Dormido o
# Paralizado no se mueve.

const BOB_PERIOD := 1.0
const IDLE_AFTER := 4.0


## Es tu turno y el juego está esperando que elijas algo.
func _waiting_human() -> bool:
	return d.game != null and d.game.phase in ["main", "choice"] and d.game.actor() == d.human and _board_idle() \
			and not d.paused and d.rival_intro.is_empty()


func _idle_bob(pl: PlayerState) -> Vector2:
	if d.game == null or pl.index != d.human or pl.active == null or not d.animations_on or not _waiting_human():
		return Vector2.ZERO
	var now := Clock.ms() / 1000.0
	var waited = now - d.idle_since - IDLE_AFTER
	if waited < 0.0:
		return Vector2.ZERO
	var conds = d.mesa._condition_list(pl.active)
	if conds.has("asleep") or conds.has("paralyzed"):
		return Vector2.ZERO
	return Vector2(0, -1) if fmod(waited, BOB_PERIOD) < BOB_PERIOD * 0.5 else Vector2.ZERO
# ===========================================================================
# Cartel de cambio de turno
# ===========================================================================

func _banner_showing() -> bool:
	return not d.banner.is_empty() and d.anim.is_empty() and d.coin_anim.is_empty() and d.evo_anim.is_empty() \
			and d.ko_anim.is_empty() and d.check_anim.is_empty() and d.energy_anim.is_empty() and d.prize_anim.is_empty() and d.move_anim.is_empty()


## Presentación del rival: franja roja con su nombre desde la derecha, azul con el tuyo desde
## la izquierda y un VS en el medio; al final se van para los costados.
## La entrada al duelo (ver duel.gd _start_entry). Con el marco, el vuelo de las placas a la
## barra lo dibuja el marco (ci), encima de las barras.
const ENTRY_PLATE := Vector2(40, 52)


func _entry_plate_pos(side: String, off: float) -> Vector2:
	return Vector2(186 - off, 2) if side == "rival" else Vector2(16 + off, 58)


func _draw_entry(ci: CanvasItem, off: Vector2) -> void:
	var e: Dictionary = d.entry
	if e.is_empty():
		return
	var border: bool = d._border != null and d._border.visible and d._border.info_on()
	if e["stage"] != "fly":
		if ci != d:
			return
		var k := 1.0 - pow(1.0 - clampf(e["t"] / d.ENTRY_SLIDE, 0.0, 1.0), 3.0)
		var sh := roundf(240.0 * (1.0 - k))
		d.draw_rect(Rect2(0, 0, d.W, d.H), Color("#101830"))
		if d._table_tex == null:
			d._table_tex = ImageTexture.create_from_image(d.mesa._table_image())
		d.draw_texture_rect_region(d._table_tex, Rect2(-sh, 0, 240, 56), Rect2(0, 0, 240, 56))
		d.draw_texture_rect_region(d._table_tex, Rect2(sh, 56, 240, 56), Rect2(0, 56, 240, 56))
		for side in ["rival", "me"]:
			var p := _entry_plate_pos(side, sh)
			d.draw_rect(Rect2(p + Vector2(3, ENTRY_PLATE.y + 1), Vector2(ENTRY_PLATE.x - 6, 3)), Color(0, 0, 0, 0.3))
			_entry_plate(d, Rect2(p, ENTRY_PLATE), side)
		# El cuadro de texto: "X wants to duel!" letra por letra
		var box := Rect2(0, d.BOX_Y, d.W, d.H - d.BOX_Y)
		d._frame(box)
		var msg: String = d.entry_msg()
		var n := int(clampf((e["t"] - d.ENTRY_SLIDE - 0.2) * 30.0, 0.0, msg.length()))
		var lines := msg.substr(0, n).split("\n")
		for i in lines.size():
			d._text(Vector2(9, d.BOX_Y + 6 + i * d.LINE), lines[i], d.C_TEXT)
		if e["stage"] == "wait":
			var bob := 1.0 if int(Clock.ms() / 300.0) % 2 == 0 else 0.0
			d._text(Vector2(9 + d._text_w(lines[-1]) + 3, d.BOX_Y + 6 + (lines.size() - 1) * d.LINE + bob), "▼", Color("#e03828"))
		return
	# Vuelo: de su lugar en la mesa al cuadradito de la barra (con el marco) o se achican ahí
	if (ci == d) == border:
		return
	var u: float = clampf(e["fly"] / d.ENTRY_FLY, 0.0, 1.0)
	var q := u * u * (3.0 - 2.0 * u)
	for side in ["rival", "me"]:
		var from := _entry_plate_pos(side, 0.0) + off + Vector2(4, 4)
		var to: Vector2
		if border:
			to = Vector2(6, 4) if side == "rival" else Vector2(6, d._border.FH - 26)
		else:
			to = from + Vector2(6, 6)
		if u < 1.0:
			var sz := lerpf(32.0, 22.0, q)
			var pos := from.lerp(to, q) + Vector2(0, -sin(q * PI) * 14.0)
			_entry_icon(ci, Rect2(pos.round(), Vector2(sz, sz).round()), side, 1.0 if border else 1.0 - q)
		elif border:
			var pk: float = (e["fly"] - d.ENTRY_FLY) / 0.3
			if pk < 1.0:
				ci.draw_arc(to + Vector2(11, 11), 8.0 + pk * 10.0, 0, TAU, 16, Color(1, 1, 0.85, 1.0 - pk), 1.0)


func _entry_plate(ci: CanvasItem, r: Rect2, side: String) -> void:
	ci.draw_rect(r, d.C_INK)
	ci.draw_rect(r.grow(-1), Color("#f8f8f8"))
	_entry_icon(ci, Rect2(r.position + Vector2(4, 4), Vector2(32, 32)), side, 1.0)
	var bar := Rect2(r.position.x + 1, r.end.y - 13, r.size.x - 2, 12)
	ci.draw_rect(Rect2(bar.position.x, bar.position.y - 1, bar.size.x, 1), d.C_INK)
	ci.draw_rect(bar, Color("#c83830") if side == "rival" else Color("#3868c8"))
	var label := "YOU"
	if side == "rival":
		label = str(d.entry.get("who", "RIVAL")).to_upper()
	d._text_fit(Vector2(roundf(bar.get_center().x - minf(d._text_w(label), bar.size.x - 2) / 2.0), bar.position.y - 1), label, Color.WHITE, bar.size.x - 2)


## El ícono de cada uno: el de su cuenta, la pantallita de la máquina o una Poké Ball.
func _entry_icon(ci: CanvasItem, r: Rect2, side: String, a: float) -> void:
	var id := str(d.border_icons.get(side, ""))
	var mod := Color(1, 1, 1, a)
	ci.draw_rect(r.grow(1), Color(d.C_INK, a))
	if id == "cpu":
		var s := r.size.x / 22.0
		ci.draw_rect(r, Color(Color8(88, 96, 120), a))
		var sr := Rect2(r.position + Vector2(3, 4) * s, Vector2(16, 11) * s)
		ci.draw_rect(sr.grow(1), Color(d.C_INK, a))
		ci.draw_rect(sr, Color(Color8(168, 192, 104), a))
		ci.draw_rect(Rect2(sr.position + Vector2(3, 3) * s, Vector2(3, 3) * s), Color(d.C_INK, a))
		ci.draw_rect(Rect2(sr.position + Vector2(10, 3) * s, Vector2(3, 3) * s), Color(d.C_INK, a))
		ci.draw_rect(Rect2(r.position + Vector2(6, 17) * s, Vector2(10, 2) * s), Color(d.C_INK, a))
		return
	var tex: Texture2D = d.cuenta.icon_tex(id, int(r.size.x)) if d.cuenta != null and id != "" else null
	if tex != null:
		ci.draw_texture_rect(tex, r, false, mod)
		return
	ci.draw_rect(r, Color(Color8(200, 216, 240), a))
	var c := r.get_center()
	var rad := r.size.x * 0.34
	ci.draw_circle(c, rad + 1, Color(d.C_INK, a))
	ci.draw_circle(c, rad, Color(1, 1, 1, a))
	var pts := PackedVector2Array()
	for i in 13:
		pts.append(c + Vector2(cos(PI + i * PI / 12.0), sin(PI + i * PI / 12.0)) * rad)
	ci.draw_colored_polygon(pts, Color(Color8(232, 48, 48), a))
	ci.draw_rect(Rect2(c.x - rad, c.y - 1, rad * 2, 2), Color(d.C_INK, a))
	ci.draw_circle(c, maxf(2.0, rad * 0.35), Color(d.C_INK, a))
	ci.draw_circle(c, maxf(1.0, rad * 0.35 - 1), Color(1, 1, 1, a))


func _draw_rival_intro() -> void:
	if d.rival_intro.is_empty():
		return
	var t: float = d.rival_intro["t"]
	var into := clampf(t / 0.35, 0.0, 1.0)
	var out = clampf((t - (d.RIVAL_INTRO_TIME - 0.3)) / 0.3, 0.0, 1.0)
	var ease_in := 1.0 - pow(1.0 - into, 3)
	d.draw_rect(Rect2(0, 0, d.W, d.H), Color(0, 0, 0, 0.55 * (1.0 - out)))
	var bh := 30.0
	var shift = (1.0 - ease_in) * d.W + out * d.W
	# Rival (arriba, desde la derecha)
	var top = Rect2(shift, 30, d.W, bh)
	d.draw_rect(top, Color("#b83828"))
	d.draw_rect(Rect2(top.position, Vector2(d.W, 2)), Color("#f08070"))
	d.draw_rect(Rect2(top.position + Vector2(0, bh - 2), Vector2(d.W, 2)), Color("#701810"))
	d._text_big(Vector2(top.position.x + d.W - 16 - d._text_w(d.rival_intro["rival"]) * 2, top.position.y + 3), d.rival_intro["rival"], Color.WHITE)
	if d.rival_intro["deck"] != "":
		var dk: String = d.rival_intro["deck"]
		d._text(Vector2(top.position.x + 46, top.position.y + 10), dk, Color("#f8d0c8"))
	_draw_trainer_sprite(str(d.rival_intro.get("sprite", "")), Vector2(top.position.x + 10, top.end.y - 2))
	# Vos (abajo, desde la izquierda)
	var bot = Rect2(-shift, 82, d.W, bh)
	d.draw_rect(bot, Color("#2858b0"))
	d.draw_rect(Rect2(bot.position, Vector2(d.W, 2)), Color("#80a8f0"))
	d.draw_rect(Rect2(bot.position + Vector2(0, bh - 2), Vector2(d.W, 2)), Color("#102860"))
	d._text_big(Vector2(bot.position.x + 16, bot.position.y + 3), d.rival_intro["me"], Color.WHITE)
	_draw_trainer_sprite("jugador", Vector2(bot.end.x - 42, bot.end.y - 2))
	# VS en el medio, con un golpecito de escala al aparecer
	if t > 0.3 and out < 1.0:
		var k := clampf((t - 0.3) / 0.15, 0.0, 1.0)
		var sc = 3.0 + (1.0 - k) * 2.0
		var vs_w = d._text_w("VS") * sc
		d.draw_set_transform(d._base_off + Vector2(d.W / 2.0 - vs_w / 2.0, 66 - 5 * sc), 0, Vector2(sc, sc))
		d._text(Vector2.ZERO, "VS", Color("#f8d030", 1.0 - out))
		d._reset_xf()


## El personaje del mapa (mundo/propios), al doble, mirando de frente; pies en `feet`.
func _draw_trainer_sprite(id: String, feet: Vector2) -> void:
	if id == "" or d.campaign == null:
		return
	var tex: Texture2D = d.campaign.world._sprite(id)
	if tex == null or tex.get_height() < 128:
		return
	var region := Rect2(0, 0, 16, 32)
	d.draw_texture_rect_region(tex, Rect2(feet + Vector2(0, -60), Vector2(32, 64)), region)


func _draw_banner() -> void:
	if not _banner_showing():
		return
	var t: float = d.banner["t"]
	var mine: bool = d.banner["p"] == d.human
	# Entra desde la izquierda, se queda y sale por la derecha
	var x := 0.0
	if t < 0.18:
		var k := t / 0.18
		x = -d.W * (1.0 - k * k * (3.0 - 2.0 * k))
	elif t > 0.82:
		var k := (t - 0.82) / 0.18
		x = d.W * k * k
	var band = Rect2(x, 39, d.W, 34)
	var col := Color("#3868c8") if mine else Color("#c04838")     # tu lado azul, el rival rojo
	var sudden: bool = d.banner.get("sudden", false)
	var time_up: bool = d.banner.get("time", false)
	if sudden:
		col = Color("#6a3c9c")
	elif time_up:
		col = Color("#d07018")
	d.draw_rect(Rect2(0, 0, d.W, d.BOX_Y), Color(0, 0, 0, 0.25 * (1.0 - absf(x) / d.W)))
	d.draw_rect(band, col)
	d.draw_rect(Rect2(band.position + Vector2(0, 2), Vector2(d.W, 1)), Color(1, 1, 1, 0.5))
	d.draw_rect(Rect2(band.position + Vector2(0, band.size.y - 3), Vector2(d.W, 1)), Color(0, 0, 0, 0.3))
	var txt := "YOUR TURN!" if mine else "OPPONENT'S TURN"
	var art := "turno_tuyo" if mine else "turno_rival"
	if sudden:
		txt = "SUDDEN DEATH!"
		art = "muerte_subita"
		mine = false
	if time_up:
		txt = "TIME!"
		art = "tiempo"
		mine = false
	# El texto grande con las letras del título (ui/turno_*.png, de tools/logo_juego.py)
	var tex := _banner_art(art)
	if tex != null:
		d.draw_texture(tex, Vector2(round(x + (d.W - tex.get_width()) / 2.0), 42))
	else:
		var tw = d._text_w(txt) * 2
		d._text_big(Vector2(x + (d.W - tw) / 2.0, 41), txt, d.C_TEXT if mine else d.C_LIGHT)
	var sub = "Turn %d" % d.banner["turn"] if not sudden else "It's a tie: a new game with 1 Prize card each"
	if time_up:
		sub = "3 more turns. Then, most Prizes taken wins"
	var sp = Vector2(x + (d.W - d._text_w(sub)) / 2.0, 61)
	d._text(sp + Vector2(1, 1), sub, Color(0, 0, 0, 0.35))
	d._text(sp, sub, d.C_LIGHT)


var _banner_tex := {}

func _banner_art(id: String) -> Texture2D:
	if not _banner_tex.has(id):
		var img := ImgLoad.load("res://ui/%s.png" % id)
		_banner_tex[id] = ImageTexture.create_from_image(img) if img != null else null
	return _banner_tex[id]
# ===========================================================================
# Daño a la Banca
# ===========================================================================
# Cuando un ataque (o un Poder) le hace daño a Pokémon de la Banca, después del golpe al
# Activo cada carta dañada recibe un estallido (piedras si el ataque es de tipo Lucha),
# sale el "-10" y le bajan los PS. No se repite el ataque: solo se ve el daño.

const BENCH_FX_TIME := 0.85


func _bench_shot_info(action: Dictionary) -> Dictionary:
	var att = d.game.current_player()
	var atk: Dictionary = att.active.attacks()[action["a"]]
	return {"att": att.index, "atk": atk, "type": d.anim_ataques._attack_type(att.active, atk),
			"label": "%s used %s!" % [att.active.display_name(), atk["name"]]}


## El disparo a la Banca (mini pelea): el atacante se gira hacia la carta y le dispara; el
## estallido y el "-10" de cada carta salen cuando llega el disparo.
func _start_bench_shot(slot: int) -> void:
	var att: PlayerState = d.game.players[int(d._bench_shot["att"])]
	var def = d.game.other(att)
	if att.active == null or def.active == null or not MiniBattle.can_use(att.active.top(), def.active.top()):
		return
	var atk: Dictionary = d._bench_shot["atk"]
	var to = d._bench_rect(def.index, slot).get_center()
	d.anim = {"t": 0.0, "action": {}, "applied": true, "dmg": 0, "type": d._bench_shot["type"],
		"att_card": att.active.top(), "atk_name": str(atk.get("name", "")), "atk_text": str(atk.get("text", "")),
		"atk_dmg_text": "", "att_mon_s": att.active, "att_dmg_s": att.active.damage,
		"from": d._art_rect(att.index).get_center(), "to": to, "att": att.index, "def": def.index,
		"hp_before": 0, "def_mon": def.active, "label": d._bench_shot["label"], "coins_shown": 0, "seed": randi(),
		"dur": d.ANIM_TIME, "impact": d.ANIM_IMPACT, "poison": false, "weak": false}
	MiniBattle.setup(d.anim, att, def, atk, d.human)
	MiniBattle.setup_bench(d.anim, att.index == d.human, to)
	for e in d.bench_fx:
		e["wait_shot"] = true          # esperan a que llegue el disparo
const BENCH_FX_STAGGER := 0.12


## Daño de cada Pokémon de Banca (de los dos jugadores), para ver qué cambió.
func _bench_damage() -> Array:
	var out := []
	for pl in d.game.players:
		var dd_ := {}
		for m in pl.bench:
			dd_[m] = m.damage
		out.append(dd_)
	return out


func _check_bench_hits(before: Dictionary) -> void:
	if not d.animations_on or not before.has("bench") or d.mode != "duel":
		d._bench_shot = {}
		return
	var typ := "Colorless"
	if not d.anim.is_empty():
		typ = str(d.anim.get("type", "Colorless"))
	elif not d._bench_shot.is_empty():
		typ = str(d._bench_shot["type"])
	var n = d.bench_fx.size()
	var first_hit := -1
	for pi in d.game.players.size():
		var old: Dictionary = before["bench"][pi]
		for m in d.game.players[pi].bench:
			if not old.has(m) or m.damage <= int(old[m]):
				continue
			var dmg: int = m.damage - int(old[m])
			d.hp_hold[m] = clampi(m.max_hp() - int(old[m]), 0, m.max_hp())     # los PS bajan con el estallido
			d.bench_fx.append({"p": pi, "mon": m, "dmg": dmg, "t": -BENCH_FX_STAGGER * n / BENCH_FX_TIME,
					"col": d.TYPE_COLORS.get(typ, Color.WHITE), "rock": typ == "Fighting", "hit": false, "snd": "hit_" + typ})
			n += 1
			if first_hit < 0 and not d._bench_shot.is_empty() and pi != int(d._bench_shot["att"]):
				first_hit = d.game.players[pi].bench.find(m)
	# El que quedó Fuera de Combate ya no está en la Banca: el disparo va a donde estaba
	if first_hit < 0 and not d._bench_shot.is_empty():
		var opi := 1 - int(d._bench_shot["att"])
		var old_list: Array = before["bench"][opi].keys()
		for i in old_list.size():
			if not d.game.players[opi].bench.has(old_list[i]):
				first_hit = i
				break
	# Ataque que solo le pegó a la Banca: ahora sí, el disparo hacia la carta
	if not d._bench_shot.is_empty() and d.game.pending_choice_kind() in ["", "prize"]:
		if first_hit >= 0:
			_start_bench_shot(first_hit)
		d._bench_shot = {}


func _update_bench_fx(delta: float) -> void:
	for e in d.bench_fx:
		if e.get("wait_shot", false):
			continue
		e["t"] = float(e["t"]) + delta / BENCH_FX_TIME
		if not e["hit"] and float(e["t"]) >= 0.12:
			e["hit"] = true
			d.hp_hold.erase(e["mon"])
			d.snd.play(e["snd"])
	d.bench_fx = d.bench_fx.filter(func(e): return float(e["t"]) < 1.0 and d.game.players[e["p"]].bench.has(e["mon"]))
	for m in d.hp_hold.keys():
		if not d.bench_fx.any(func(e): return e["mon"] == m) and not d.check_anim.any(func(e): return e["mon"] == m) \
				and d.game.players.any(func(pl): return pl.bench.has(m)):
			d.hp_hold.erase(m)
	if d.bench_fx.is_empty():
		d.ai_timer = d.AI_DELAY
		d._rebuild_menu()


func _draw_bench_fx() -> void:
	if d.bench_fx.is_empty() or (not d.anim.is_empty() and not d.anim.get("m_bench", false)):
		return
	for e in d.bench_fx:
		var t: float = e["t"]
		if t < 0.0 or e.get("wait_shot", false):
			continue
		var pl: PlayerState = d.game.players[e["p"]]
		var i := pl.bench.find(e["mon"])
		if i < 0:
			continue
		var r = d._bench_rect(e["p"], i)
		var c = r.get_center()
		var col: Color = e["col"]
		# La carta titila con el golpe
		if t > 0.12 and t < 0.4 and int(t * 30.0) % 2 == 0:
			d.draw_rect(r, Color(1, 1, 1, 0.55))
		if e["rock"]:
			# Piedras que caen y se parten
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(e["mon"]) & 0xffff
			for k in 6:
				var dx := rng.randf_range(-8.0, 8.0)
				var fall := clampf(t / 0.12, 0.0, 1.0)
				var after := maxf(0.0, t - 0.12)
				var p = c + Vector2(dx + dx * after * 2.0, -20.0 + 20.0 * fall + after * after * 60.0 - (8.0 * after if k % 2 == 0 else 0.0))
				var a := clampf(1.0 - after * 2.2, 0.0, 1.0)
				var sz := 4.0 - minf(2.0, after * 6.0)
				d.draw_rect(Rect2(p.round() - Vector2(sz, sz) / 2.0, Vector2(sz, sz)), Color("#383028", a))
				d.draw_rect(Rect2(p.round() - Vector2(sz, sz) / 2.0 + Vector2(1, 1), Vector2(sz - 2, sz - 2)), Color("#a09080", a))
		if t > 0.1 and t < 0.45:
			var k2 := (t - 0.1) / 0.35
			d.anim_ataques._draw_burst(c, 5.0 + k2 * 10.0, Color(col.lightened(0.45), 1.0 - k2), 8)
		# "-10" que sube
		if t > 0.12:
			var txt = "-%d" % int(e["dmg"])
			var u := t - 0.12
			var w = d._text_w(txt)
			var p2 = Vector2(c.x - w / 2.0, r.position.y - 2.0 - minf(u, 0.4) * 14.0)
			if e["p"] != d.human:
				p2.y = r.end.y - 6.0 - minf(u, 0.4) * 10.0
			var al := clampf((1.0 - t) * 4.0, 0.0, 1.0)
			d.draw_rect(Rect2(p2.round() + Vector2(-2, 1), Vector2(w + 4, 10)), Color(0.35, 0.05, 0.05, 0.75 * al))
			d._text(p2.round(), txt, Color(1.0, 0.9, 0.85, al))


# ===========================================================================
# Poké-Bodies que cambian un golpe (Dark Hole, Dragon Veil...) y los que lo harían
# ===========================================================================

## Aviso después del golpe: el Pokémon que lo hizo brilla (aunque esté en la Banca), con el
## nombre del Poké-Body arriba, y sobre el que recibió el golpe un "×2" tachado.
func _draw_body_check(c: Dictionary) -> void:
	var t: float = c["t"]
	var env := clampf(t / 0.12, 0.0, 1.0) * clampf((1.0 - t) / 0.2, 0.0, 1.0)
	var src: PokemonInPlay = c["mon"]
	var pl: PlayerState = d.game.players[clampi(int(c["p"]), 0, 1)]
	if src == null:
		# Un Estadio: late su cartel
		if not d._stadium_layout.is_empty():
			var sr: Rect2 = d._stadium_layout["rect"]
			var pulse0 := 0.5 + 0.5 * sin(t * 18.0)
			d.draw_rect(sr.grow(-1), Color(C_BODY, (0.3 + 0.3 * pulse0) * env))
			for k in 2:
				d._outline(sr.grow(1 + k), Color(Color("#f8e8ff") if k == 0 else C_BODY, env))
	elif pl.active == src or pl.bench.has(src) or pl.active2 == src:
		var r := _check_rect(pl, src)
		var pulse := 0.5 + 0.5 * sin(t * 18.0)
		d.draw_rect(r, Color(C_BODY, (0.25 + 0.25 * pulse) * env))
		for k in 2:
			d._outline(r.grow(1 + k), Color(Color("#f8e8ff") if k == 0 else C_BODY, env))
		_draw_body_tag(r, str(c["src"]), env)
	var tg: PokemonInPlay = c.get("target", null)
	if tg != null:
		var tp: PlayerState = d.game.owner_of(tg)
		if tp.active == tg or tp.active2 == tg:
			var tr := _check_rect(tp, tg)
			var p := tr.get_center() + Vector2(-9, -6)
			var a := env
			d.draw_rect(Rect2(p + Vector2(-3, -2), Vector2(24, 14)), Color(0.1, 0.05, 0.15, 0.75 * a))
			d._text(p, "×2", Color(1, 1, 1, a))
			d.draw_line(p + Vector2(-2, 11), p + Vector2(19, -1), Color(Color("#f04040"), a), 2.0)


## Etiqueta con el nombre del Poké-Body arriba del Pokémon (corrida para que entre en la pantalla).
func _draw_body_tag(r: Rect2, name: String, a: float) -> void:
	var w: float = d._text_w(name) + 8
	var x := clampf(r.get_center().x - w / 2.0, 1.0, d.W - w - 1)
	var y := r.position.y - 13.0
	if y < 1.0:
		y = r.end.y + 1.0
	var bt: Texture2D = d.imagenes.badge("body")
	if bt != null:
		# La insignia Poké-BODY pegada a la izquierda del nombre
		x = clampf(r.get_center().x - (w + bt.get_width() - 4) / 2.0, 1.0, d.W - w - bt.get_width() + 3)
		y = r.position.y - 15.0
		if y < 1.0:
			y = r.end.y + 3.0
		var tg := Rect2(roundf(x) + bt.get_width() - 4, y, w, 12)
		d.draw_rect(tg.grow(1), Color(0.1, 0.05, 0.15, a))
		d.draw_rect(tg, Color(C_BODY, a))
		d._text(Vector2(tg.position.x + 4, tg.position.y), name, Color(1, 1, 1, a))
		d.draw_texture(bt, Vector2(roundf(x), y - 2), Color(1, 1, 1, a))
		return
	var tag := Rect2(roundf(x), y, w, 12)
	d.draw_rect(tag.grow(1), Color(0.1, 0.05, 0.15, a))
	d.draw_rect(tag, Color(C_BODY, a))
	d._text(Vector2(tag.position.x + 4, tag.position.y), name, Color(1, 1, 1, a))


## Marca en la mesa durante tu turno: el Pokémon de la Banca cuyo Poké-Body cambia algo de lo
## que podés hacer ahora (Game.bodies_in_effect) lleva un contorno y una pastillita violeta.
func _draw_body_marks() -> void:
	if d.mode != "duel" or d.game == null or not d.anim.is_empty() or not d.check_anim.is_empty():
		return
	if d.bodies_now.has("stadium") and not d._stadium_layout.is_empty():
		# El Estadio cambia algo de lo que podés hacer: su cartel late
		var sr: Rect2 = d._stadium_layout["rect"]
		var g2 := 0.55 + 0.45 * sin(Clock.ms() / 160.0)
		d._outline(sr.grow(1), Color(C_BODY, g2))
		d.draw_rect(sr.grow(-1), Color(1, 1, 1, 0.35 * g2))
	for src in d.bodies_now:
		if src is String:
			continue
		var me: PlayerState = d.game.owner_of(src)
		if not me.bench.has(src):
			continue
		var r := _check_rect(me, src)
		var glow := 0.55 + 0.45 * sin(Clock.ms() / 250.0)
		d._outline(r.grow(1), Color(C_BODY, glow))
		var tag := Rect2(r.end.x - 9, r.position.y - 3, 11, 9)
		d.draw_rect(tag.grow(1), Color("#201030"))
		d.draw_rect(tag, C_BODY)
		d.imagenes._draw_tiny(Vector2(tag.position.x + 2, tag.position.y + 2), "B", Color.WHITE)
		d.draw_rect(Rect2(tag.position.x + 7, tag.position.y + 2, 2, 5), Color.WHITE)     # B + "!" chiquito


## El efecto de un Estadio: su texto sin la parte de las reglas de siempre ("This card stays
## in play...", "Discard this card if...", "If another card with the same name...").
func _stadium_effect_text(id: String) -> String:
	var txt := str(CardDB.get_card(id).get("text", ""))
	var out: Array = []
	for sent in txt.split(". "):
		var ss := sent.strip_edges()
		if ss.begins_with("This card stays in play") or ss.begins_with("Discard this card") or ss.begins_with("If another card with the same name"):
			continue
		out.append(ss.trim_suffix("."))
	return ". ".join(out) + "."
