extends RefCounted
## Pokédex al estilo del "Viewer" del e-Reader: una entrada por especie con cartas en el juego.
## Cuatro pantallas sobre un pasillo azul que respira:
##   list  · la lista de especies (Z abre una)
##   info  · Pokémon Info: nombre, número, categoría, altura, peso, sprite y una descripción
##   evo   · Evolution Info (◀ desde Info): la especie en la caja grande, la etapa anterior y
##           las siguientes (las flechas eligen una, Z va a ella)
##   cards · las cartas impresas con su nombre (▶ desde Info; Z abre la ficha de la carta)
## Tab pasa a la pantalla de la derecha (Mayús+Tab, a la de la izquierda); X vuelve a la lista
## (desde la evolución, a Pokémon Info).
## Se abre desde el menú principal (lista) o con V desde la ficha de una carta en el editor de
## mazos (su especie); en los duelos no.
## Datos: data/pokedex.json (tools/armar_pokedex.py) y data/pokedex_textos.json.
## Imágenes (del usuario, en mundo/propios/pokedex/): marco_info/evo/cards.png, los sprites
## del e-Reader asp/NNN.png (40x40) y bmi/NNN.png (16x16). Sin sprite: el de PMD.

var d       # la pantalla de duelo (duel.gd)

const DIR := "res://mundo/propios/pokedex/"
const DATA := "res://data/pokedex.json"
const TEXTS := "res://data/pokedex_textos.json"

var is_open := false
var view := "list"
var from_card := false        # se abrió desde la ficha de una carta: X en Info cierra
var nums: Array = []          # "001", "002"... (las especies del juego, en orden)
var dex := {}                 # número -> {name, key, cat, ht, wt, type, from, pmd}
var texts := {}               # número -> descripción
var idx := 0                  # especie que se ve (índice en nums)
var list_top := 0
var evo_sel := 0              # pariente elegido en Evolution Info
var card_cur := 0
var card_top := 0
var _by_key := {}             # clave de especie -> número
var _next := {}               # número -> [números que evolucionan de él]
var _cards := {}              # número -> [ids de cartas]
var _tex := {}                # ruta -> Texture2D (o null)
var _opened_at := 0.0

const LIST_ROWS := 5
const GLOSS := "res://data/glosario.json"
const GLOSS_ROWS := 7
var gloss: Array = []          # [{term, text}] (data/glosario.json)
var gloss_i := 0
var gloss_top := 0


func _init(duel) -> void:
	d = duel


func _load() -> void:
	if not dex.is_empty():
		return
	var j = JSON.parse_string(FileAccess.get_file_as_string(DATA)) if FileAccess.file_exists(DATA) else null
	if not j is Dictionary:
		return
	dex = j
	var t = JSON.parse_string(FileAccess.get_file_as_string(TEXTS)) if FileAccess.file_exists(TEXTS) else null
	texts = t if t is Dictionary else {}
	nums = dex.keys()
	nums.sort()
	var g = JSON.parse_string(FileAccess.get_file_as_string(GLOSS)) if FileAccess.file_exists(GLOSS) else null
	gloss = g if g is Array else []
	for n in nums:
		_by_key[str(dex[n]["key"])] = n
		var f: String = dex[n]["from"]
		if f != "":
			if not _next.has(f):
				_next[f] = []
			_next[f].append(n)
	for id in CardDB.all_ids():
		if not CardDB.is_pokemon(id):
			continue
		var n := species_of(CardDB.card_name(id))
		if n != "":
			if not _cards.has(n):
				_cards[n] = []
			_cards[n].append(id)


## El número de la especie de una carta ("" si no está en la Pokédex). Igual que
## BattleScene.species(), pero las formas (Castform, Pichu Bros.) son la misma especie.
func species_of(card_name: String) -> String:
	_load()
	var n := card_name
	if n.contains("'s "):     # el dueño: Team Aqua's, Rocket's, Holon's, Brock's, Alto Mare's, ____'s...
		n = n.substr(n.rfind("'s ") + 3)
	n = n.trim_prefix("Sky-Splitting ")     # Japón: Sky-Splitting Deoxys
	n = n.replace("δ", "").replace("  ", " ").strip_edges().trim_suffix(" ★")
	if n.begins_with("Dark "):
		n = n.substr(5)
	n = n.trim_suffix(" ex").trim_suffix(" LV.X")
	if n.begins_with("Unown ["):
		n = "Unown"
	n = n.to_lower().replace("♀", "_f").replace("♂", "_m")
	for ch in [".", "'", "’", ":"]:
		n = n.replace(ch, "")
	n = n.replace(" ", "_").replace("-", "_")
	while n.contains("__"):
		n = n.replace("__", "_")
	n = {"rain_castform": "castform", "snow_cloud_castform": "castform", "sunny_castform": "castform",
			"pichu_bros": "pichu"}.get(n, n)
	return _by_key.get(n, "")


func has_card(id: String) -> bool:
	return id != "" and CardDB.is_pokemon(id) and species_of(CardDB.card_name(id)) != ""


func open_list() -> void:
	_load()
	if nums.is_empty():
		return
	is_open = true
	from_card = false
	view = "list"
	_opened_at = Clock.ms() / 1000.0
	_want(nums[idx])


func open_card(id: String) -> void:
	var n := species_of(CardDB.card_name(id))
	if n == "":
		return
	is_open = true
	from_card = true
	_show(nums.find(n))
	_opened_at = Clock.ms() / 1000.0


## Al menú principal con la transición; desde la ficha de una carta se cierra en el acto.
func close() -> void:
	if from_card:
		_close_now()
	else:
		d._go(_close_now, "dex")


func _close_now() -> void:
	is_open = false
	d.gallery_id = ""


func _show(i: int) -> void:
	idx = clampi(i, 0, nums.size() - 1)
	view = "info"
	evo_sel = 0
	card_cur = 0
	card_top = 0
	_want(nums[idx])
	for r in _relatives(nums[idx]):
		_want(r)


## Web: el sprite de PMD se baja si hace falta (solo para las especies sin sprite del e-Reader).
func _want(n: String) -> void:
	if d.pmd_web != null and d.pmd_web.enabled() and _asp(n) == null:
		d.pmd_web.want(str(dex[n]["pmd"]))


# ===========================================================================
# Teclas
# ===========================================================================

func input(k: int, accept: bool, back: bool, echo: bool) -> void:
	if card_info:
		card_info_keys(k, accept, back, echo)
		return
	if d.gallery_id != "":
		if (accept or back or k == KEY_C) and not echo:
			d.gallery_id = ""
			d.snd.play("back")
		return
	if k == KEY_TAB and not echo and view in PAGES:
		# Tab: la pantalla de la derecha (evolución → Info → cartas → evolución); Mayús+Tab, la de la izquierda
		var i := PAGES.find(view) + (-1 if Input.is_key_pressed(KEY_SHIFT) else 1)
		view = PAGES[posmod(i, PAGES.size())]
		evo_sel = 0
		d.snd.play("move")
		return
	if k == KEY_TAB and not echo and view in ["list", "glossary"] and not gloss.is_empty():
		view = "glossary" if view == "list" else "list"     # Tab: la lista de Pokémon <-> el glosario
		d.snd.play("move")
		return
	match view:
		"glossary": _gloss_keys(k, back, echo)
		"list": _list_keys(k, accept, back, echo)
		"info": _info_keys(k, accept, back, echo)
		"evo": _evo_keys(k, accept, back, echo)
		"cards": _cards_keys(k, accept, back, echo)


func _list_keys(k: int, accept: bool, back: bool, echo: bool) -> void:
	var n := nums.size()
	match k:
		KEY_UP: _move_list(-1)
		KEY_DOWN: _move_list(1)
		KEY_LEFT: _move_list(-10)
		KEY_RIGHT: _move_list(10)
	if accept and not echo:
		_show(idx)
		d.snd.play("ok")
	elif back and not echo:
		close()
		d.snd.play("back")
	list_top = clampi(list_top, maxi(0, idx - LIST_ROWS + 1), mini(idx, maxi(0, n - LIST_ROWS)))


func _gloss_keys(k: int, back: bool, echo: bool) -> void:
	var n := gloss.size()
	var to := gloss_i
	match k:
		KEY_UP: to = posmod(gloss_i - 1, n)
		KEY_DOWN: to = posmod(gloss_i + 1, n)
		KEY_LEFT: to = clampi(gloss_i - GLOSS_ROWS, 0, n - 1)
		KEY_RIGHT: to = clampi(gloss_i + GLOSS_ROWS, 0, n - 1)
	if to != gloss_i:
		gloss_i = to
		d.snd.play("move")
	gloss_top = clampi(gloss_top, maxi(0, gloss_i - GLOSS_ROWS + 1), mini(gloss_i, maxi(0, n - GLOSS_ROWS)))
	if back and not echo:
		close()
		d.snd.play("back")


func _move_list(step: int) -> void:
	var n := nums.size()
	var to := idx + step
	if absi(step) == 1:
		to = posmod(to, n)
	else:
		to = clampi(to, 0, n - 1)
	if to != idx:
		idx = to
		_want(nums[idx])
		d.snd.play("move")


func _info_keys(k: int, accept: bool, back: bool, echo: bool) -> void:
	match k:
		KEY_UP, KEY_DOWN:
			_show(posmod(idx + (1 if k == KEY_DOWN else -1), nums.size()))
			d.snd.play("move")
			return
		KEY_LEFT:              # ◀ la evolución (aunque sea un Básico sin evoluciones)
			if not echo:
				view = "evo"
				evo_sel = 0
				d.snd.play("move")
			return
		KEY_RIGHT:             # ▶ las cartas
			if not echo and not _cards.get(nums[idx], []).is_empty():
				view = "cards"
				d.snd.play("move")
			return
	if back and not echo:
		_back()


const PAGES := ["evo", "info", "cards"]      # de izquierda a derecha

## En Evolution Info las flechas eligen entre los parientes (se sale con Tab o X).
func _evo_keys(k: int, accept: bool, back: bool, echo: bool) -> void:
	var rel := _relatives(nums[idx])
	if k in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT] and rel.size() > 1:
		evo_sel = _evo_step(rel, k)
		d.snd.play("move")
	if accept and not echo and not rel.is_empty():      # Z: la especie elegida
		_show(nums.find(rel[evo_sel]))
		view = "evo"
		d.snd.play("ok")
	elif back and not echo:          # X: vuelve a Pokémon Info
		view = "info"
		d.snd.play("back")


## El pariente en la dirección de la flecha (según dónde está dibujado); si no hay
## ninguno para ese lado, el siguiente o el anterior de la lista.
func _evo_step(rel: Array, k: int) -> int:
	var pos := _evo_spots(nums[idx])
	var dir: Vector2 = {KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN, KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT}[k]
	var from: Vector2 = pos.get(rel[evo_sel], Vector2.ZERO)
	var best := -1
	var best_d := INF
	for i in rel.size():
		if i == evo_sel or not pos.has(rel[i]):
			continue
		var v: Vector2 = pos[rel[i]] - from
		if v.dot(dir) <= 2.0:
			continue
		var dist := v.length() + absf(v.cross(dir)) * 2.0
		if dist < best_d:
			best_d = dist
			best = i
	if best >= 0:
		return best
	return posmod(evo_sel + (1 if k in [KEY_DOWN, KEY_RIGHT] else -1), rel.size())


func _cards_keys(k: int, accept: bool, back: bool, echo: bool) -> void:
	var ids: Array = _cards.get(nums[idx], [])
	match k:
		KEY_UP: card_cur = posmod(card_cur - 1, ids.size())
		KEY_DOWN: card_cur = posmod(card_cur + 1, ids.size())
		KEY_LEFT:              # ◀ vuelve a Pokémon Info
			if not echo:
				view = "info"
				d.snd.play("move")
			return
	if k in [KEY_UP, KEY_DOWN] and ids.size() > 1:
		d.snd.play("move")
	card_top = clampi(card_top, maxi(0, card_cur - LIST_ROWS + 1), mini(card_cur, maxi(0, ids.size() - LIST_ROWS)))
	if accept and not echo and not ids.is_empty():
		_open_card_info(ids)
		d.snd.play("ok")
	elif back and not echo:
		_back()


## X: a la lista (o se cierra, si se abrió desde la ficha de una carta).
func _back() -> void:
	if from_card:
		close()
	else:
		view = "list"
	d.snd.play("back")


## Z en una carta: su ficha encima de la Pokédex (◀▶ recorre las de la especie). Lo que
## estaba abierto antes (la ficha desde la que se abrió la Pokédex) se guarda y vuelve al cerrar.
var card_info := false
var _saved_info := {}

func _open_card_info(ids: Array) -> void:
	_saved_info = {"lines": d.info_lines, "nav": d.info_nav, "i": d.info_nav_i, "sync": d.info_nav_sync,
			"offset": d.info_offset, "attach": d.info_attach, "stack": d.info_stack.duplicate()}
	d.info_stack.clear()
	var entries: Array = []
	for cid in ids:
		var c2: String = cid
		entries.append(func(): return d.fichas._card_lines(c2, null))
	d.fichas._open_info(entries, card_cur, func(j: int):
		card_cur = j
		card_top = clampi(card_top, maxi(0, card_cur - LIST_ROWS + 1), mini(card_cur, maxi(0, ids.size() - LIST_ROWS))))
	card_info = true


## Teclas con la ficha de una carta abierta desde la Pokédex; al cerrarla, vuelve lo de antes.
func card_info_keys(k: int, accept: bool, back: bool, echo: bool) -> void:
	d.fichas._info_keys(k, accept, back, echo)
	if d.info_lines.is_empty():
		card_info = false
		d.info_lines = _saved_info.get("lines", [])
		d.info_nav = _saved_info.get("nav", [])
		d.info_nav_i = _saved_info.get("i", 0)
		d.info_nav_sync = _saved_info.get("sync", Callable())
		d.info_offset = _saved_info.get("offset", 0)
		d.info_attach = _saved_info.get("attach", [])
		d.info_stack.assign(_saved_info.get("stack", []))
		_saved_info = {}


## La etapa anterior (si está) y después las siguientes.
func _relatives(n: String) -> Array:
	var out: Array = []
	var f: String = dex[n]["from"]
	if f != "":
		out.append(f)
	out.append_array(_next.get(n, []))
	return out


# ===========================================================================
# Dibujo
# ===========================================================================

func draw() -> void:
	if not is_open:
		return
	d.raton.modal()
	_bg()
	match view:
		"glossary": _draw_gloss()
		"list": _draw_list()
		"info": _draw_info()
		"evo": _draw_evo()
		"cards": _draw_cards()
	if view in ["info", "evo"]:
		# Mouse: la mitad izquierda va a la evolución, la derecha a las cartas (como ◀ ▶)
		d.raton.add(Rect2(0, 20, d.W / 2.0, d.H - 20), func(): d.raton.press(KEY_LEFT))
		d.raton.add(Rect2(d.W / 2.0, 20, d.W / 2.0, d.H - 20), func(): d.raton.press(KEY_RIGHT))
	if card_info and not d.info_lines.is_empty():
		d.fichas._draw_info()
		d._mouse_info()


func _img(path: String) -> Texture2D:
	if not _tex.has(path):
		var tex: Texture2D = null
		if ImgLoad.exists(path):
			var im := ImgLoad.load(path)
			if im != null and not im.is_empty():
				tex = ImageTexture.create_from_image(im)
		_tex[path] = tex
	return _tex[path]


func _asp(n: String) -> Texture2D:
	return _img(DIR + "asp/%s.png" % n)


func _bmi(n: String) -> Texture2D:
	return _img(DIR + "bmi/%s.png" % n)


func _frame(name: String) -> void:
	var tex := _img(DIR + "marco_%s.png" % name)
	if tex != null:
		d.draw_texture(tex, Vector2.ZERO)
	else:          # sin el marco del usuario: un borde dorado simple
		for i in 3:
			d.draw_rect(Rect2(i, i, d.W - i * 2, d.H - i * 2), [Color("#806000"), Color("#f8d838"), Color("#c09010")][i], false, 1.0)


# --- Fondo: un pasillo en perspectiva cuyas líneas brillan y respiran; la onda sale del
# fondo del pasillo hacia afuera.
const VP := Vector2(120, 84)
const BACK := Rect2(86, 64, 68, 40)
const BREATH := 3.2          # segundos de cada respiración
var _lines_cache: Array = []

func _lines() -> Array:
	if not _lines_cache.is_empty():
		return _lines_cache
	var out: Array = []        # [a, b, profundidad 0 (fondo) .. 1 (cerca)]
	var corners := [Vector2(0, 0), Vector2(240, 0), Vector2(240, 160), Vector2(0, 160)]
	var bc := [BACK.position, Vector2(BACK.end.x, BACK.position.y), BACK.end, Vector2(BACK.position.x, BACK.end.y)]
	for i in 4:
		out.append([bc[i], corners[i], 0.5])
	for f in [0.16, 0.36, 0.6, 0.88]:       # marcos del pasillo a distintas profundidades
		var tl: Vector2 = bc[0].lerp(corners[0], f)
		var br: Vector2 = bc[2].lerp(corners[2], f)
		out.append([tl, Vector2(br.x, tl.y), f])
		out.append([Vector2(tl.x, br.y), br, f])
		out.append([tl, Vector2(tl.x, br.y), f])
		out.append([Vector2(br.x, tl.y), br, f])
	for k in [-2, -1, 1, 2]:                 # líneas del piso y el techo
		var xb: float = BACK.get_center().x + k * BACK.size.x / 6.0
		for y in [BACK.end.y, BACK.position.y]:
			var a := Vector2(xb, y)
			out.append([a, a + (a - VP).normalized() * 120, 0.5])
	for k in [-1, 1]:                        # y de las paredes
		var yb: float = BACK.get_center().y + k * BACK.size.y / 4.0
		for x in [BACK.position.x, BACK.end.x]:
			var a := Vector2(x, yb)
			out.append([a, a + (a - VP).normalized() * 160, 0.5])
	for k in [1, 2]:                         # cuadrícula del fondo
		var x: float = BACK.position.x + BACK.size.x * k / 3.0
		out.append([Vector2(x, BACK.position.y), Vector2(x, BACK.end.y), 0.0])
	out.append([Vector2(BACK.position.x, BACK.get_center().y), Vector2(BACK.end.x, BACK.get_center().y), 0.0])
	for e in 4:
		out.append([bc[e], bc[(e + 1) % 4], 0.0])
	# Cada línea, recortada a la pantalla (si no, al deslizarse la ficha se verían por fuera)
	var clipped: Array = []
	for l in out:
		var seg := _clip(l[0], l[1], Rect2(0, 0, 240, 160))
		if not seg.is_empty():
			clipped.append([seg[0], seg[1], l[2]])
	_lines_cache = clipped
	return clipped


## El tramo de a-b que cae dentro de r ([] si no toca r). Liang-Barsky.
func _clip(a: Vector2, b: Vector2, r: Rect2) -> Array:
	var t0 := 0.0
	var t1 := 1.0
	var dd := b - a
	for e in [[-dd.x, a.x - r.position.x], [dd.x, r.end.x - a.x], [-dd.y, a.y - r.position.y], [dd.y, r.end.y - a.y]]:
		var pp: float = e[0]
		var q: float = e[1]
		if absf(pp) < 0.0001:
			if q < 0:
				return []
			continue
		var t := q / pp
		if pp < 0:
			t0 = maxf(t0, t)
		else:
			t1 = minf(t1, t)
		if t0 > t1:
			return []
	return [a + dd * t0, a + dd * t1]


func _bg() -> void:
	var t := Clock.ms() / 1000.0
	for y in d.H:
		var f := absf(y - VP.y) / 84.0
		d.draw_rect(Rect2(0, y, d.W, 1), Color("#050c34").lerp(Color("#0c2470"), clampf(f, 0.0, 1.0)))
	d.draw_rect(BACK, Color("#040a28"))
	var base := Color("#1c48c8")
	var glow := Color("#68c8ff")
	for l in _lines():
		var depth: float = l[2]
		var i := 0.5 + 0.5 * sin(t * TAU / BREATH - depth * 3.0)
		d.draw_line(l[0], l[1], Color(glow, 0.07 + 0.10 * i), 5.0)
		d.draw_line(l[0], l[1], Color(glow, 0.10 + 0.18 * i), 3.0)
		d.draw_line(l[0], l[1], base.lerp(glow, i), 1.0)
	var all_i := 0.5 + 0.5 * sin(t * TAU / BREATH - 1.5)
	d.draw_rect(Rect2(0, 0, d.W, d.H), Color(0.4, 0.7, 1.0, 0.03 + 0.05 * all_i))


# --- Textos
## Texto con contorno oscuro de 1 px de pantalla (sobre el fondo animado); sc 2 = doble.
func _outline(pos: Vector2, s: String, color: Color, sc := 1.0) -> void:
	s = d._px(s)      # "Tab: Glossary" -> "Select: Glossary" con la botonera
	d._set_xf(Transform2D(0, Vector2(sc, sc), 0, Vector2.ZERO))
	var p := (pos / sc + Vector2(0, d.TEXT_BASE))
	var o := 1.0 / sc
	var dark := Color("#040a28")
	for v: Vector2 in [Vector2(-o, 0), Vector2(o, 0), Vector2(0, -o), Vector2(0, o), Vector2(-o, -o), Vector2(o, -o), Vector2(-o, o), Vector2(o, o)]:
		d.draw_string(d.font, p + v, s, HORIZONTAL_ALIGNMENT_LEFT, -1, d.FONT_SIZE, dark)
	d.draw_string(d.font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, d.FONT_SIZE, color)
	d._reset_xf()


func _key(c: Vector2, k: String) -> void:
	d.draw_circle(c, 5.5, Color("#1858c8"))
	d.draw_circle(c, 4.5, Color("#b8e0ff"))
	d.draw_string(d.font, (c + Vector2(-d._text_w(k) / 2.0 + 0.5, d.TEXT_BASE - 6)).floor(), k,
			HORIZONTAL_ALIGNMENT_LEFT, -1, d.FONT_SIZE, Color("#1848b8"))


## Arriba a la derecha: adónde lleva la tecla (Evolution Info. Ⓩ, Pokémon Info. Ⓧ).
func _label(s: String, k: String) -> void:
	_outline(Vector2(220 - d._text_w(s), 6), s, Color("#a8d0ff"))
	_key(Vector2(228, 12), k)


func _strip(s: String, x: float = -1) -> void:
	s = d._px(s)      # "◀ Tab" -> "◀ Select" con la botonera
	var px: float = x if x >= 0 else floorf(120 - d._text_w(s) / 2.0)
	d.draw_string(d.font, Vector2(px, 148 + d.TEXT_BASE), s, HORIZONTAL_ALIGNMENT_LEFT, -1, d.FONT_SIZE, Color("#302000"))


# --- Sprites
## El sprite grande de la especie centrado en c (escala entera); sin el del e-Reader, el de
## PMD quieto mirando a la pantalla (con su animación de espera).
func _sprite(c: Vector2, n: String, scale := 1) -> void:
	var tex := _asp(n)
	if tex != null:
		var sz := tex.get_size() * scale
		d.draw_texture_rect(tex, Rect2((c - sz / 2.0).floor(), sz), false)
	else:
		_pmd(c, n, 40.0 * scale)


## El ícono chico (16x16); sin él, el sprite grande o el de PMD achicados.
func _icon(c: Vector2, n: String) -> void:
	var tex := _bmi(n)
	if tex != null:
		d.draw_texture(tex, (c - Vector2(8, 8)).floor())
	elif _asp(n) != null:
		d.draw_texture_rect(_asp(n), Rect2((c - Vector2(10, 10)).floor(), Vector2(20, 20)), false)
	else:
		_pmd(c, n, 22.0)


func _pmd(c: Vector2, n: String, box: float) -> void:
	var sp: String = dex[n]["pmd"]
	if sp == "" or not MiniBattle.has_file(sp, "AnimData.xml"):
		return
	var an := MiniBattle._anim(sp, "Idle")
	if an.is_empty() or not an.has(0):
		return
	var frame := MiniBattle._idle_frame(sp, Clock.ms() / 1000.0 - _opened_at)
	var w := float(an["w"])
	var h := float(an["h"])
	var src := Rect2(frame * w, int(an[0]["r"]) * h, w, h)
	# El cuadro entero de PMD es más grande que el Pokémon: se centra el Pokémon (su caja
	# del primer cuadro) y se achica solo si no entra.
	var bb: Rect2 = MiniBattle._bbox(an["tex"].get_image(), Rect2i(0, int(an[0]["r"]) * int(h), int(w), int(h))) \
			if not an.has("_bb0") else an["_bb0"]
	an["_bb0"] = bb
	var s := minf(1.0, box / maxf(bb.size.x, bb.size.y))
	var off := (c - bb.get_center() * s).floor()
	d.draw_texture_rect_region(an["tex"], Rect2(off, Vector2(w, h) * s), src)


# --- Pantallas
func _draw_info() -> void:
	var n: String = nums[idx]
	var e: Dictionary = dex[n]
	d.draw_rect(Rect2(14, 17, 152, 66), Color(0.0, 0.02, 0.1, 0.5))
	var tex: Texture2D = d.imagenes._energy_texture(str(e["type"]), 84)
	if tex != null:
		d.draw_texture_rect(tex, Rect2(78, 46, 84, 84), false, Color(1, 1, 1, 0.55))
	_frame("info")
	d._text_big(Vector2(30, 18), str(e["name"]), Color.WHITE)
	d._text(Vector2(32, 43), "No. %s" % n, Color.WHITE)
	d._text_fit(Vector2(32, 55), "%s Pokémon" % e["cat"], Color.WHITE, 128)
	d._text(Vector2(32, 67), "HT %s  WT %s" % [_height(int(e["ht"])), _weight(int(e["wt"]))], Color.WHITE)
	_sprite(Vector2(204, 46), n)
	var lines: Array = d._wrap(str(texts.get(n, "")), 188)
	for i in mini(2, lines.size()):
		d._text(Vector2(26, 95 + i * 11), lines[i], Color.WHITE)
	var nc: int = _cards.get(n, []).size()
	d._text(Vector2(26, 120), "%d card%s" % [nc, "" if nc == 1 else "s"], Color("#a8c8f8"))
	_strip("evolution", 29)
	_strip("cards", 208 - d._text_w("cards"))


func _height(dm: int) -> String:
	var inches := roundi(dm * 3.937)
	return "%d'%02d\"" % [inches / 12, inches % 12]


func _weight(hg: int) -> String:
	return "%.1f lb" % (hg * 0.22046)


const BOX := Vector2(46, 46)
const C_PRE := Color("#58f040")
const C_BOX := Color("#40e8f8")
const C_NEXT := Color("#f84820")

## Dónde va la caja grande (x de su centro): a la izquierda si solo tiene evoluciones, a la
## derecha si solo tiene la etapa anterior, al medio si tiene las dos (o ninguna).
func _evo_bx(n: String) -> float:
	var f: String = dex[n]["from"]
	var nexts: Array = _next.get(n, [])
	if f == "" and nexts.size() in [1, 2]:
		return 94.0
	if nexts.is_empty() and f != "":
		return 146.0
	return 120.0


## Dónde se dibuja cada pariente: número -> centro.
func _evo_spots(n: String) -> Dictionary:
	var bx := _evo_bx(n)
	var out := {}
	if str(dex[n]["from"]) != "":
		out[str(dex[n]["from"])] = Vector2(bx - 66, 84)
	var nexts: Array = _next.get(n, [])
	var spots: Array = []
	match nexts.size():
		0: pass
		1: spots = [Vector2(bx + 70, 72)]
		2: spots = [Vector2(bx + 72, 58), Vector2(bx + 72, 100)]
		_: spots = [Vector2(bx - 58, 50), Vector2(bx + 52, 50), Vector2(bx + 76, 82), Vector2(bx - 58, 114),
				Vector2(bx + 76, 114), Vector2(bx - 76, 82), Vector2(bx, 128), Vector2(bx + 30, 128)]
	for i in mini(nexts.size(), spots.size()):
		out[nexts[i]] = spots[i]
	return out


func _draw_evo() -> void:
	var n: String = nums[idx]
	_frame("evo")
	_outline(Vector2(30, 18), str(dex[n]["name"]), Color.WHITE, 2.0)
	_label("Pokémon Info.", "X")
	var f: String = dex[n]["from"]
	var nexts: Array = _next.get(n, [])
	var bx := _evo_bx(n)
	var bc := Vector2(bx, 78)
	var r := Rect2(bc - BOX / 2.0, BOX)
	d.draw_rect(r.grow(1), Color("#0a2a60"))
	d.draw_rect(r, Color.BLACK)
	d.draw_rect(r, C_BOX, false, 1.0)
	d.draw_rect(r.grow(-2), Color("#1880c0"), false, 1.0)
	_sprite(bc, n)
	var nm := str(dex[n]["name"])
	d._text(Vector2(bx - d._text_w(nm) / 2.0, r.end.y + 2), nm, Color.WHITE)
	var sel_n: String = _relatives(n)[evo_sel] if not _relatives(n).is_empty() else ""
	var where := _evo_spots(n)
	if f != "":
		var pc: Vector2 = where[f]
		var a := pc + Vector2(14, 0)
		var b := Vector2(r.position.x - 1, 82)
		var mx := (a.x + b.x) / 2.0
		_wire([a, Vector2(mx, a.y), Vector2(mx, b.y), b], C_PRE, C_BOX, false)
		_small(pc, f, f == sel_n)
	for i in nexts.size():
		if not where.has(nexts[i]):
			continue
		var t2: Vector2 = where[nexts[i]]
		var sg := signf(t2.x - bx) if t2.x != bx else 1.0
		var end := Vector2(t2.x - sg * 14, t2.y)
		var pts: Array
		if absf(t2.y - bc.y) < 8:
			pts = [Vector2(bx + sg * (BOX.x / 2 + 1), t2.y), end]
		elif nexts.size() <= 2:
			var a := Vector2(bx + sg * (BOX.x / 2 + 1), bc.y + signf(t2.y - bc.y) * 6)
			var k := a.x + sg * 10
			pts = [a, Vector2(k, a.y), Vector2(k, t2.y), end]
		else:
			var up := signf(t2.y - bc.y)
			var a := Vector2(bx + sg * 12, bc.y + up * (BOX.y / 2 + 1))
			if absf(t2.x - bx) > 70 or up > 0:
				a = Vector2(bx + sg * (BOX.x / 2 + 1), bc.y + up * 12)
				var k := a.x + sg * 8
				pts = [a, Vector2(k, a.y), Vector2(k, t2.y), end]
			else:
				pts = [a, Vector2(a.x, t2.y), end]
		_wire(pts, C_BOX, C_NEXT, true)
		_small(t2, nexts[i], nexts[i] == sel_n)


## Un pariente: el ícono y el nombre; el elegido, con un recuadro que titila.
func _small(c: Vector2, n: String, sel: bool) -> void:
	if sel and int(Clock.ms() / 300) % 2 == 0:
		d.draw_rect(Rect2(c - Vector2(11, 11), Vector2(22, 22)), Color("#f8e070"), false, 1.0)
	_icon(c, n)
	var nm := str(dex[n]["name"])
	d._text(Vector2(floor(c.x - d._text_w(nm) / 2.0), c.y + 10), nm, Color("#f8e070") if sel else Color.WHITE)


## Cable doble en ángulo recto, con degradé a lo largo del recorrido (y el enchufe al final).
func _wire(pts: Array, c0: Color, c1: Color, plug: bool) -> void:
	var total := 0.0
	for i in pts.size() - 1:
		total += (pts[i + 1] - pts[i]).length()
	var run := 0.0
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n := int((b - a).length())
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x)
		for k in n + 1:
			var c := c0.lerp(c1, (run + k) / maxf(1.0, total))
			var q := a + dir * k
			d.draw_rect(Rect2(q.floor(), Vector2.ONE), c)
			d.draw_rect(Rect2((q + side * 2).floor(), Vector2.ONE), c.darkened(0.25))
		run += n
	if plug:
		var e: Vector2 = pts[-1]
		var d2: Vector2 = (pts[-1] - pts[-2]).normalized()
		var sd := Vector2(-d2.y, d2.x)
		for k in range(-2, 5):
			d.draw_rect(Rect2((e + sd * k).floor(), Vector2.ONE), c1)
		d.draw_rect(Rect2((e + sd * -2 - d2).floor(), Vector2.ONE), c1)
		d.draw_rect(Rect2((e + sd * 4 - d2).floor(), Vector2.ONE), c1)


func _draw_cards() -> void:
	var n: String = nums[idx]
	var ids: Array = _cards.get(n, [])
	_frame("cards")
	_outline(Vector2(30, 18), str(dex[n]["name"]), Color.WHITE, 2.0)
	for r in mini(LIST_ROWS, ids.size() - card_top):
		var i := card_top + r
		var y := 40 + r * 19
		d.draw_rect(Rect2(14, y, 150, 17), Color(0, 0, 0, 0.75))
		d.raton.row(Rect2(14, y, 150, 18), func(): card_cur = i)
		if i == card_cur:
			d.draw_rect(Rect2(14, y, 150, 17), C_BOX, false, 1.0)
		var tex: Texture2D = d.imagenes._card_texture(ids[i], 16)
		if tex != null:
			d.draw_texture_rect(tex, Rect2(16, y + 1, 15, 15), false)
		# El tipo de la carta y su nombre (la expansión va arriba a la derecha, la de la elegida)
		var ts: Array = CardDB.types(ids[i])
		if ts.is_empty():
			ts = ["Colorless"]
		for j in ts.size():                   # todos sus tipos (los δ pueden tener dos)
			d.imagenes._draw_energy_icon(Vector2(40 + j * 11, y + 8.5), 10, ts[j])
		var nx := 48.0 + (ts.size() - 1) * 11
		d._text_fit(Vector2(nx, y + 3), CardDB.card_name(ids[i]), Color.WHITE if i == card_cur else Color("#c8d8f8"), 161 - nx)
	if card_top > 0:
		_outline(Vector2(156, 31), "▲", Color.WHITE)
	if card_top + LIST_ROWS < ids.size():
		_outline(Vector2(156, 134), "▼", Color.WHITE)
	if ids.is_empty():
		return
	var id: String = ids[card_cur]
	d.draw_rect(Rect2(170, 40, 58, 93), Color(0, 0, 0, 0.75))
	var big: Texture2D = d.imagenes._card_texture(id, 48)
	if big != null:
		d.draw_texture_rect(big, Rect2(175, 44, 48, 48), false)
	# Arriba a la derecha, como en la ficha: la expansión y el número; abajo de la imagen, el código
	d.fichas._draw_set_lines(id, 30.0 + d._text_w(str(dex[n]["name"])) * 2.0 + 6.0)
	d._text(Vector2(174, 96), id.to_upper(), Color.WHITE)
	_strip("◀ Tab", 8)
	_strip("cards")
	d._text(Vector2(174, 110), "Z: card", Color("#f8e070"))
	var cnt := "%d/%d" % [card_cur + 1, ids.size()]
	_strip(cnt, 232 - d._text_w(cnt))


## [[tipo, cantidad], ...] de las cartas de la especie (por el tipo principal de cada una),
## de la más común a la menos.
func _types_count(n: String) -> Array:
	var cnt := {}
	for id in _cards.get(n, []):
		var ts := CardDB.types(id)
		var t: String = ts[0] if not ts.is_empty() else "Colorless"
		cnt[t] = int(cnt.get(t, 0)) + 1
	var out: Array = []
	for t in cnt:
		out.append([t, cnt[t]])
	out.sort_custom(func(a, b): return a[1] > b[1])
	return out


func _set_name(id: String) -> String:
	return str(CardDB.get_card(id).get("set", ""))


func _draw_list() -> void:
	_frame("cards")
	_outline(Vector2(30, 18), "Pokédex", Color.WHITE, 2.0)
	if not gloss.is_empty():
		_outline(Vector2(228 - d._text_w("Tab: Glossary"), 6), "Tab: Glossary", Color("#a8d0ff"))
		d.raton.add(Rect2(226 - d._text_w("Tab: Glossary"), 4, d._text_w("Tab: Glossary") + 4, 13), func(): d.raton.press(KEY_TAB))
	for r in mini(LIST_ROWS, nums.size() - list_top):
		var i := list_top + r
		var n: String = nums[i]
		var y := 40 + r * 19
		d.draw_rect(Rect2(14, y, 150, 17), Color(0, 0, 0, 0.75))
		d.raton.row(Rect2(14, y, 150, 18), func():
			if idx != i:
				idx = i
				_want(nums[idx]))
		if i == idx:
			d.draw_rect(Rect2(14, y, 150, 17), C_BOX, false, 1.0)
		_icon(Vector2(24, y + 8), n)
		d._text(Vector2(35, y + 3), n, Color("#a8c8f8"))
		d._text_fit(Vector2(55, y + 3), str(dex[n]["name"]), Color.WHITE if i == idx else Color("#c8d8f8"), 106)
	if list_top > 0:
		_outline(Vector2(156, 31), "▲", Color.WHITE)
	if list_top + LIST_ROWS < nums.size():
		_outline(Vector2(156, 134), "▼", Color.WHITE)
	# A la derecha: el elegido grande, su tipo y cuántas cartas tiene
	var sel: String = nums[idx]
	d.draw_rect(Rect2(170, 40, 58, 93), Color(0, 0, 0, 0.75))
	_sprite(Vector2(199, 70), sel)
	# Cuántas cartas tiene de cada tipo (Charizard: 7 Fuego, 1 Oscuridad, 1 Rayo)
	var per := _types_count(sel)
	for i in mini(4, per.size()):
		var at := Vector2(174 + (i % 2) * 27, 96 + (i / 2) * 12)
		d.imagenes._draw_energy_icon(at + Vector2(4, 5), 10, per[i][0])
		d._text(at + Vector2(11, 0), str(per[i][1]), Color.WHITE)
	d._text(Vector2(174, 121), "Z: info", Color("#f8e070"))
	_strip("◀▶ ×10", 8)
	_strip("Pokédex")
	var cnt := "%d/%d" % [idx + 1, nums.size()]
	_strip(cnt, 232 - d._text_w(cnt))


## Glosario: los términos del juego a la izquierda y, a la derecha, qué significa el elegido.
func _draw_gloss() -> void:
	_frame("cards")
	_outline(Vector2(30, 18), "Glossary", Color.WHITE, 2.0)
	_outline(Vector2(228 - d._text_w("Tab: Pokédex"), 6), "Tab: Pokédex", Color("#a8d0ff"))
	d.raton.add(Rect2(226 - d._text_w("Tab: Pokédex"), 4, d._text_w("Tab: Pokédex") + 4, 13), func(): d.raton.press(KEY_TAB))
	for r in mini(GLOSS_ROWS, gloss.size() - gloss_top):
		var i := gloss_top + r
		var y := 38 + r * 13
		d.draw_rect(Rect2(14, y, 104, 12), Color(0, 0, 0, 0.75))
		d.raton.add(Rect2(14, y, 104, 13), func(): gloss_i = i, func(): gloss_i = i)
		if i == gloss_i:
			d.draw_rect(Rect2(14, y, 104, 12), C_BOX, false, 1.0)
		d._text_fit(Vector2(18, y + 1), str(gloss[i]["term"]), Color.WHITE if i == gloss_i else Color("#c8d8f8"), 98)
	if gloss_top > 0:
		_outline(Vector2(112, 31), "▲", Color.WHITE)
	if gloss_top + GLOSS_ROWS < gloss.size():
		_outline(Vector2(108, 130), "▼", Color.WHITE)
	var e: Dictionary = gloss[gloss_i]
	d.draw_rect(Rect2(122, 38, 106, 90), Color(0, 0, 0, 0.75))
	d.draw_rect(Rect2(122, 38, 106, 90), C_BOX, false, 1.0)
	d._text_fit(Vector2(126, 40), str(e["term"]), Color("#f8e070"), 98)
	var lines: Array = d._wrap(str(e["text"]), 98)
	for i in mini(7, lines.size()):
		d._text(Vector2(126, 52 + i * 10), lines[i], Color.WHITE)
	_strip("◀▶ ×7", 8)
	_strip("glossary")
	var cnt := "%d/%d" % [gloss_i + 1, gloss.size()]
	_strip(cnt, 232 - d._text_w(cnt))
