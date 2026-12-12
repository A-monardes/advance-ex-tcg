extends RefCounted
## Tutorial: duelos cortos armados de antemano en los que Lanette explica cada cosa.
## Las lecciones están en data/tutorial.json. Cada una trae los dos mazos (en el orden en que
## se roban), las monedas que van a salir y una lista de pasos:
##   {"say": "texto"}                         Lanette habla (Z avanza; el texto se corta solo)
##   {"do": patrón o [patrones], "say": "..."} hay que hacer esa jugada (solo esa se puede)
##   {"wait": "condición"}                    se espera sin decir nada (el turno del rival...)
##   {"end": true}                            lección terminada
## "when" (en cualquier paso): cuándo empieza ("idle" si no se dice). Condiciones: idle,
## call, setup, my_turn, prize, over. "done" en un paso "do": la condición que lo da por hecho
## (para lo que no pasa por _do, como cantar la moneda o elegir el Premio).
## El rival sigue su "plan" (patrones en orden) y, si ninguno sirve, juega la IA.

const DATA_PATH := "res://data/tutorial.json"
const SPRITE_DIR := "res://ui/tutorial/"
## Poses de quien enseña (<anfitrión>_<n>.png; "" es la base). Un paso puede pedir una con
## "pose" (texto, o una lista con una por cada parte separada por "|"); si no, se alternan solas.
const MAX_POSES := 9          # <anfitrión>.png es la pose base; <anfitrión>_2.png ... _9.png, las demás
var _poses := {}               # anfitrión -> poses que tiene ("", "2", "3", ...)
## Poses que no entran en la alternancia automática: solo aparecen si un paso las pide
## (la cara de preocupación de Lanette no va en cualquier diálogo). En una lista de
## "pose", "*" deja esa parte con la alternancia automática.
const MANUAL_POSES := {"lanette": ["3"]}
const TYPE_SPEED := 50.0          # letras por segundo
const BOX_TOP := Rect2(0, 0, 240, 48)
const BOX_BOTTOM := Rect2(0, 112, 240, 48)
const TEXT_X := 8
const TEXT_W := 186.0
const NAME_COL := Color("#c05818")
const HL_A := Color("#f8d030")
const HL_B := Color("#e06020")

var d                              # la pantalla de duelo
var lessons: Array = []
var active := false
var lesson := {}
var lesson_i := -1
var steps: Array = []
var i := -1
var started := false               # el paso actual ya empezó (se cumplió su "when")
var pages: Array = []              # páginas del texto (de a 2 renglones)
var page := 0
var typed := 0.0
var did := false                   # la jugada pedida ya se hizo
var plan: Array = []               # jugadas que le quedan al rival
var t := 0.0
var _texs: Dictionary = {}        # pose -> textura
var page_part: Array = []          # página -> parte del texto ("|")
var done: Dictionary = {}          # lecciones terminadas (id -> true)


func _init(duel) -> void:
	d = duel
	var raw = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) if FileAccess.file_exists(DATA_PATH) else null
	if raw is Dictionary:
		lessons = raw.get("lessons", [])


# ---------------------------------------------------------------------------
# Empezar y terminar
# ---------------------------------------------------------------------------

func start(idx: int) -> void:
	lesson_i = idx
	lesson = lessons[idx]
	steps = lesson.get("steps", [])
	i = -1
	plan = lesson.get("rival", {}).get("plan", []).duplicate(true)
	active = true
	var mine := _deck(lesson["me"]["deck"])
	var theirs := _deck(lesson["rival"]["deck"])
	d.campaign_rival = ""
	d._begin_duel(mine, theirs, 1, "Tutorial: %s" % lesson.get("name", ""))
	if lesson.has("board"):
		_build_board(lesson["board"])
	_next()


## Lección sin duelo: la mesa ya armada a mitad de partida. Se juega sola la preparación
## (con el plan de cada lado, terminando cada turno) hasta el turno pedido y después se
## acomoda lo que diga "board": Energías, daño, Estados, Herramientas, marcas, Estadio...
func _build_board(b: Dictionary) -> void:
	var g: Game = d.game
	var plans := [lesson["me"].get("plan", []).duplicate(true), plan]
	var ai := SimpleAI.new(1, 1)
	var guard := 0
	while guard < 400 and g.phase != "over" and not (g.phase == "main" and g.actor() == d.human and g.turn_number >= int(b.get("turn", 3))):
		guard += 1
		var who := g.actor()
		var a = null
		var pl: Array = plans[who]
		while a == null and not pl.is_empty():
			for la in g.legal_actions():
				if _match(pl[0], la):
					a = la
					break
			if a == null:
				break
			pl.pop_front()
		if a == null:
			a = {"t": "end"} if g.phase == "main" else ai.choose(g)
		g.apply(a)
	for e: Dictionary in b.get("mons", []):
		var p: PlayerState = g.players[int(e["p"])]
		var slot := int(e.get("slot", -1))
		var m: PokemonInPlay = p.active if slot < 0 else p.bench[slot]
		if e.has("energy"):
			m.energy.assign(e["energy"])
		m.damage = int(e.get("damage", m.damage))
		m.poison = int(e.get("poison", m.poison))
		m.burned = bool(e.get("burned", m.burned))
		m.rotation = str(e.get("rotation", m.rotation))
		m.tool = str(e.get("tool", m.tool))
		for f in e.get("flags", {}):
			m.flags[f] = e["flags"][f]
	if b.has("stadium"):
		g.stadium = str(b["stadium"])
		g.stadium_owner = 0
	for k in 2:
		var key := "discard%d" % k
		if b.has(key):
			g.players[k].discard.assign(b[key])
	# que no se repitan las animaciones de lo que pasó solo
	d.coin_anim = {}
	d.coins_seen = g.coin_log.size()
	d.evo_seen = g.evolve_log.size()
	d.prize_seen = g.prize_log.size()
	d.ko_seen = g.ko_log.size()
	d.checkup_seen = g.checkup_log.size()
	d.notes_seen = g.notes.size()
	d.deck_seen = g.deck_log.size()
	for k in ["anim", "energy_anim", "prize_anim", "deck_anim", "trainer_anim", "ko_anim", "evo_anim", "banner", "vs_anim", "move_anim", "check_anim"]:
		var v = d.get(k)
		if v is Array or v is Dictionary:
			v.clear()
	d.turn_seen = g.turn_number
	d.intro = ""
	g.peek_hand = {}
	g.peek_extra.clear()
	d.setup_screen = ""
	d._setup_closed = true
	d.menu_level = "root"
	d._rebuild_menu()


## La partida armada: mazo en orden, moneda inicial y monedas de los ataques.
func prepare(g: Game) -> void:
	g.fixed_order = true
	g.forced_first = int(lesson.get("first", 0))      # quién empieza (0: vos)
	g.forced_coins = lesson.get("coins", []).duplicate()
	g.prize_pick = [true, false]


func rules() -> RuleSet:
	var r := RuleSet.ex_2005()
	r.name = "Tutorial"
	r.prizes = int(lesson.get("prizes", 6))
	r.coin_winner_chooses = false
	if lesson.get("doubles", false):
		r = RuleSet.make_doubles(r)        # batalla doble (no toca la opción del duelo libre)
	return r


## Los mazos del JSON van en el orden en que se roban; el motor roba del final.
func _deck(ids: Array) -> Array[String]:
	var out: Array[String] = []
	for k in range(ids.size() - 1, -1, -1):
		out.append(str(ids[k]))
	return out


func finish() -> void:
	done[str(lesson.get("id", ""))] = true
	d._save_settings()
	quit()


func quit() -> void:
	active = false
	lesson = {}
	d._go(func():
		d.mode = "title"
		d.title_view = "tutorial"
		d._update_music())


# ---------------------------------------------------------------------------
# Pasos
# ---------------------------------------------------------------------------

func step() -> Dictionary:
	return steps[i] if i >= 0 and i < steps.size() else {}


func _next() -> void:
	i += 1
	started = false
	did = false
	pages = []
	page = 0
	typed = 0.0
	if i >= steps.size():
		finish()
		return
	d._rebuild_menu()


func _start_step() -> void:
	started = true
	var s := step()
	if s.has("say"):
		pages = _paginate(str(s["say"]))
	elif s.has("end"):
		finish()
		return
	d._rebuild_menu()


## Se corta el texto en renglones que entren y se arma de a 2 renglones por página.
## "|" fuerza una página nueva. Cada oración empieza en un renglón nuevo, y una oración de más
## de un renglón no queda partida entre dos páginas (si empezaría en el segundo renglón, pasa
## a la página siguiente).
var _sentence_rx := RegEx.create_from_string("([.!?])\\s+(?=[A-Z\"'(])")

func _paginate(text: String) -> Array:
	var out: Array = []
	page_part = []
	var parts := text.split("|")
	for n in parts.size():
		var page: Array = []
		for sentence in _sentence_rx.sub(parts[n].strip_edges(), "$1\n", true).split("\n"):
			var lines: Array = d._wrap(sentence.strip_edges(), TEXT_W)
			if page.size() == 1 and lines.size() > 1:
				out.append(page)
				page_part.append(n)
				page = []
			for line in lines:
				page.append(line)
				if page.size() == 2:
					out.append(page)
					page_part.append(n)
					page = []
		if not page.is_empty():
			out.append(page)
			page_part.append(n)
	return out


func update(delta: float) -> void:
	if not active or d.mode != "duel":
		return
	t += delta
	var s := step()
	if s.is_empty():
		return
	if not started:
		if _cond(str(s.get("when", "my_turn" if s.has("do") else "idle"))):
			_start_step()
		return
	if pages.size() > 0 and page < pages.size():
		typed += delta * TYPE_SPEED
	if s.has("wait"):
		if _cond(str(s["wait"])):
			_next()
		return
	if s.has("do"):
		# La jugada pide elegir algo (la carta que busca un Entrenador, por ejemplo): el paso
		# termina cuando ya se eligió
		# (el Premio que hay que tomar después de un ataque no cuenta: lo pide su propio paso)
		var choosing: bool = _choosing() and not (d.game.pending_choice_kind() == "prize" and prize_locked())
		if (did and d._board_idle() and not choosing) or (s.has("done") and _cond(str(s["done"]))):
			_next()


## ¿Todavía no se puede elegir el Premio? Si más adelante la lección tiene el paso "tomá tu
## Premio", la elección espera a ese paso: si no, una Z apurada durante las animaciones lo
## tomaba antes de que Lanette lo explicara y la lección quedaba esperando un Premio que ya
## no iba a aparecer.
func prize_locked() -> bool:
	if not active:
		return false
	var s := step()
	if started and s.get("do", {}) is Dictionary and str(s.get("do", {}).get("t", "")) == "prize":
		return false
	for j in range(maxi(i, 0), steps.size()):
		var d2 = steps[j].get("do", {})
		if d2 is Dictionary and str(d2.get("t", "")) == "prize":
			return true
	return false


## ¿Lanette todavía tiene algo que decir cuando termina la partida (un paso "when": "over")?
## Mientras tanto, Z en la pantalla de resultados no sale del duelo: si no, alguien apurado
## salía antes del cierre de la lección y la lección no quedaba completada.
func waits_for_over() -> bool:
	if not active:
		return false
	for j in range(maxi(i, 0), steps.size()):
		if str(steps[j].get("when", "")) == "over":
			return true
	return false


## ¿Lanette está hablando y espera Z?
func talking() -> bool:
	var s := step()
	return active and started and s.has("say") and not s.has("do") and not pages.is_empty() and _visible()


func input(accept: bool) -> void:
	if not accept:
		return
	if not _page_done():
		typed = 999.0
		return
	if page < pages.size() - 1:
		page += 1
		typed = 0.0
		d.snd.play("ok")
		return
	d.snd.play("ok")
	if step().has("end"):
		finish()
		return
	_next()


func _page_done() -> bool:
	if pages.is_empty():
		return true
	return typed >= _page_text(page).length()


func _page_text(k: int) -> String:
	return "\n".join(pages[k]) if k < pages.size() else ""


# ---------------------------------------------------------------------------
# Condiciones
# ---------------------------------------------------------------------------

func _choosing() -> bool:
	var g: Game = d.game
	return g != null and g.phase == "choice" and g.actor() == d.human


func _cond(c: String) -> bool:
	var g: Game = d.game
	match c:
		"idle": return d._board_idle()
		"call": return d.intro == "call"
		"setup": return g.phase == "setup" and g.actor() == d.human and d.setup_screen == "hand" and d._board_idle()
		"my_turn": return g.phase == "main" and g.actor() == d.human and d._board_idle()
		"prize": return d.anim_cartas._prize_showing() and d.prize_anim[0].get("choose", false)
		"no_prize": return g.pending_choice_kind() != "prize"
		"not_call": return d.intro != "call"
		"over": return g.phase == "over" and d._board_idle()
		# el rival ya reemplazó a su Activo (no queda ninguna elección pendiente)
		"replaced": return g.phase != "choice" and d._board_idle()
		# mulligan del rival: su mano a la vista, y después robar las cartas extra
		"mull_shown": return d.setup_screen == "mull"
		"mull_draw": return g.phase == "setup" and g.actor() == d.human and g.players[d.human].mull_bonus > 0 \
				and d.setup_screen == "" and d._board_idle()
		# pasos de "mirá": se cumplen al abrir esa pantalla
		"info": return not d.info_lines.is_empty()
		"board": return d.board_view
		"hand": return d.pile_view == "hand"
		"discard": return d.pile_view == "discard"
		"log": return d.show_log
	return false


# ---------------------------------------------------------------------------
# Jugadas permitidas
# ---------------------------------------------------------------------------

## Las jugadas que pide el paso actual (null: cualquiera).
func _patterns():
	var s := step()
	if not active:
		return null
	if not started or not s.has("do"):
		return []           # mientras habla o espera, no se juega
	var p = s["do"]
	return p if p is Array else [p]


## En la lección de la mesa el menú se ve entero (para mostrarlo), aunque no se pueda usar.
func shows_menu() -> bool:
	return active and lesson.has("board")


func allows(a: Dictionary) -> bool:
	if not active:
		return true
	if a.get("t", "") == "choose":
		return _allows_choice(a)     # elecciones que piden las cartas: se dejan (salvo "take")
	var pats = _patterns()
	if pats == null:
		return true
	for p in pats:
		if _match(p, a):
			return true
	return false


## Un paso con "take": "Ralts" (Lanette's Net Search) solo deja elegir esa carta mientras
## no esté en la mano; si no, alguien apurado elegía otra (o "Done") y el paso siguiente
## ("bajá a Ralts") quedaba imposible.
func _allows_choice(a: Dictionary) -> bool:
	var s := step()
	if not started or not s.has("take"):
		return true
	var g: Game = d.game
	var want := str(s["take"])
	var me: PlayerState = g.players[d.human]
	if me.hand.any(func(c): return CardDB.card_name(c) == want):
		return true
	var pc := g.pending_choice()
	var opts: Array = pc.get("options", [])
	var i := int(a.get("i", -1))
	if i < 0 or i >= opts.size():
		return true
	var id := str(opts[i].get("id", opts[i].get("pick", "")))
	return CardDB.card_name(id) == want


## Se hizo una jugada: si era la que se pedía, el paso queda hecho.
func on_action(a: Dictionary) -> void:
	if not active or not started or not step().has("do"):
		return
	for p in _patterns():
		if _match(p, a):
			did = true
			return


func _match(p, a: Dictionary) -> bool:
	if not p is Dictionary:
		return false
	var g: Game = d.game
	for k in p:
		match k:
			"card":
				if not a.has("h"):
					return false
				var me: PlayerState = g.players[g.actor()] if g.phase != "setup" else g.players[g._setup_player]
				var h := int(a["h"])
				if h < 0 or h >= me.hand.size() or CardDB.card_name(me.hand[h]) != str(p[k]):
					return false
			"t":
				if str(a.get("t", "")) != str(p[k]):
					return false
			"pick":
				# la carta que elige el poder (Temperamental Weather: Sunny Castform)
				var pk := str(a.get("p", {}).get("pick", "")) if a.get("p", {}) is Dictionary else ""
				if CardDB.card_name(pk) != str(p[k]):
					return false
			"who", "at":
				# dobles: cuál de mis Activos (0 el primero, 1 el segundo) y a cuál del rival
				var ctx = a.get("ctx", [false, false])
				var pi: int = g.actor() if k == "who" else 1 - g.actor()
				if int(bool(ctx[pi])) != int(p[k]):
					return false
			_:
				if not a.has(k) or str(a[k]) != str(p[k]):
					return false
	return true


## La jugada del rival: la próxima de su plan, si se puede; si no, la IA.
func rival_action(g: Game):
	while not plan.is_empty():
		var p = plan[0]
		for a in g.legal_actions():
			if _match(p, a):
				plan.pop_front()
				return a
		if p is Dictionary and p.get("skip_if_missing", true):
			# Todavía no le toca (por ejemplo, esperando a que sea su turno)
			break
	return null


# ---------------------------------------------------------------------------
# Resaltado
# ---------------------------------------------------------------------------

## ¿Va resaltada esta opción del menú?
func highlight_item(item: Dictionary) -> bool:
	if not active or not started or not step().has("do"):
		return false
	if item.has("call"):
		return true
	if item.has("category"):
		for a in d.game.legal_actions():
			if d.CATEGORY.get(a["t"], "") == item["category"] and allows(a):
				return true
		return false
	if item.has("action"):
		return allows(item["action"])
	return false


## ¿Va resaltada esta carta de la pantalla de la mano (preparación)?
func highlight_row(row: Dictionary) -> bool:
	if not active or not started or not step().has("do"):
		return false
	for a in d.game.legal_actions():
		if not allows(a):
			continue
		if row.get("done", false) and a["t"] == "setup_done":
			return true
		if row.has("id") and a.has("h") and a["t"] != "setup_done":
			var me: PlayerState = d.game.players[d.human]
			if int(a["h"]) < me.hand.size() and me.hand[int(a["h"])] == row["id"]:
				return true
	return false


func draw_highlight(r: Rect2) -> void:
	var on := int(t * 3.0) % 2 == 0
	d.draw_rect(r.grow(1), HL_A if on else HL_B, false, 1.0)
	d.draw_rect(r.grow(2), HL_B if on else HL_A, false, 1.0)


# ---------------------------------------------------------------------------
# Dibujo: el cuadro de Lanette arriba de la mesa
# ---------------------------------------------------------------------------

func _visible() -> bool:
	if d.paused or not d.info_lines.is_empty() or d.anim.get("scene", false) \
			or (not _setup_window() and (d.board_view or d.pile_view != "" or d.show_log)):
		return false
	var s := step()
	if s.has("do"):
		return true
	return d._board_idle() or s.has("end")


## En la preparación las ventanas de la mano y la mesa conviven con el cuadro de texto.
func _setup_window() -> bool:
	return d.game != null and d.game.phase == "setup"


## Dónde va el cuadro: abajo (en lugar del cuadro de texto) cuando solo habla, así se ve
## toda la mesa; arriba cuando hay que usar el menú o la pantalla de la mano. Un paso
## puede elegir con "box": "top" o "bottom".
func _box() -> Rect2:
	var s := step()
	if s.has("box"):
		return BOX_TOP if str(s["box"]) == "top" else BOX_BOTTOM
	if s.has("do") or d.setup_screen != "" or (d.anim_cartas._prize_showing() and d.prize_anim[0].get("choose", false)):
		return BOX_TOP
	return BOX_BOTTOM


func draw() -> void:
	if not active or not started or pages.is_empty() or not _visible():
		return
	var s := step()
	var box := _box()
	_draw_points()
	d._frame(box)
	d._text(Vector2(TEXT_X, box.position.y + 4), str(lesson.get("host", "lanette")).capitalize(), NAME_COL)
	var k := mini(page, pages.size() - 1)
	var shown := _page_text(k)
	if not s.has("do"):
		shown = shown.substr(0, int(typed))
	var y: float = box.position.y + 4 + d.LINE
	for line in shown.split("\n"):
		d._text(Vector2(TEXT_X, y), line, d.C_TEXT)
		y += 11
	if not s.has("do") and _page_done() and int(t * 2.5) % 2 == 0:
		d._text(Vector2(TEXT_X + TEXT_W - 4, box.end.y - 14), "▼", d.C_DIM)
	# Quien enseña, de cuerpo entero, a la derecha (sale un poco del cuadro). Si taparía la
	# zona que se está señalando, no se dibuja.
	var tex := _pose_tex(_pose(k))
	if tex != null:
		var top := box.position.y + 4.0 if box == BOX_TOP else box.end.y - tex.get_height() - 2.0
		var at := Vector2(box.end.x - tex.get_width() - 2, top)
		var body := Rect2(at, tex.get_size())
		if not (_points() + _overlay_in_table()).any(func(r: Rect2): return r.grow(2).intersects(body)):
			d.draw_texture(tex, at)


## Las zonas de la mesa que señala el paso ("point": [[x, y, ancho, alto], ...]).
## Si el paso también trae "point_frame" (coordenadas del marco de 320x224) o "point_strip"
## (las franjas del celular) y esa pantalla está puesta, se señala ahí y no en la mesa: los
## premios, la mano, el mazo, el descarte y el Estadio viven en el marco.
func _points() -> Array:
	var out: Array = []
	if not _overlay_key().is_empty():
		return out
	for r in step().get("point", []):
		out.append(Rect2(r[0], r[1], r[2], r[3]))
	return out


## Qué lista del paso se usa fuera de la mesa ("" si ninguna).
func _overlay_key() -> String:
	var s := step()
	if s.has("point_frame") and d.border_info():
		return "point_frame"
	if s.has("point_strip") and d._strips_on:
		return "point_strip"
	return ""


## Las zonas señaladas en el marco o en las franjas, en las coordenadas de esa pantalla.
func overlay_points() -> Array:
	var out: Array = []
	if not active or not started or pages.is_empty() or not _visible():
		return out
	var key := _overlay_key()
	if key == "":
		return out
	for r in step().get(key, []):
		out.append(Rect2(r[0], r[1], r[2], r[3]))
	return out


## Las mismas zonas pasadas a coordenadas de la mesa (para que Lanette no las tape).
func _overlay_in_table() -> Array:
	var off: Vector2 = d.position
	return overlay_points().map(func(r: Rect2): return Rect2(r.position - off, r.size))


## Un marco que titila alrededor de cada zona señalada (antes del cuadro de texto).
func _draw_points() -> void:
	draw_points_on(d, _points())


## Lo dibuja el marco o las franjas, que van por encima de la mesa.
func draw_points_on(ci: CanvasItem, rects: Array) -> void:
	var on := int(t * 3.0) % 2 == 0
	for r: Rect2 in rects:
		ci.draw_rect(r.grow(2), HL_B if on else HL_A, false, 1.0)
		ci.draw_rect(r.grow(1), HL_A if on else HL_B, false, 1.0)


## La pose de la página k del paso actual.
func _pose(k: int) -> String:
	var s := step()
	var part: int = page_part[k] if k < page_part.size() else 0
	if s.has("pose"):
		var p = s["pose"]
		if p is Array:
			p = str(p[mini(part, p.size() - 1)]) if not p.is_empty() else ""
		if str(p) != "*":
			return str(p)
	var ps := _host_poses()
	return ps[(i + part) % ps.size()]


## Las poses que existen para quien enseña (se alternan solas entre diálogos).
func _host_poses() -> Array:
	var host := str(lesson.get("host", "lanette"))
	if not _poses.has(host):
		var ps := [""]
		for n in range(2, MAX_POSES + 1):
			var path := SPRITE_DIR + "%s_%d.png" % [host, n]
			if (ResourceLoader.exists(path) or FileAccess.file_exists(path)) \
					and not str(n) in MANUAL_POSES.get(host, []):
				ps.append(str(n))
		_poses[host] = ps
	return _poses[host]


func _pose_tex(pose: String) -> Texture2D:
	var key := str(lesson.get("host", "lanette")) + "|" + pose
	if _texs.has(key):
		return _texs[key]
	var host := str(lesson.get("host", "lanette"))
	var path := SPRITE_DIR + (host + ".png" if pose == "" else "%s_%s.png" % [host, pose])
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path)
	elif FileAccess.file_exists(path):
		tex = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(path)))
	if tex == null and pose != "":
		tex = _pose_tex("")
	_texs[key] = tex
	return tex
