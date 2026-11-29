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
## Poses de Lanette (archivo lanette_<pose>.png; "" es la base). Un paso puede pedir una con
## "pose" (texto, o una lista con una por cada parte separada por "|"); si no, se alternan solas.
const POSES_AUTO := ["", "sonrisa"]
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
	d.doubles_mode = false
	d._begin_duel(mine, theirs, 1, "Tutorial: %s" % lesson.get("name", ""))
	_next()


## La partida armada: mazo en orden, moneda inicial y monedas de los ataques.
func prepare(g: Game) -> void:
	g.fixed_order = true
	g.forced_first = 0
	g.forced_coins = lesson.get("coins", []).duplicate()
	g.prize_pick = [true, false]


func rules() -> RuleSet:
	var r := RuleSet.ex_2005()
	r.name = "Tutorial"
	r.prizes = int(lesson.get("prizes", 6))
	r.coin_winner_chooses = false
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
## "|" fuerza una página nueva.
func _paginate(text: String) -> Array:
	var out: Array = []
	page_part = []
	var parts := text.split("|")
	for n in parts.size():
		var lines: Array = d._wrap(parts[n].strip_edges(), TEXT_W)
		for k in range(0, lines.size(), 2):
			out.append(lines.slice(k, k + 2))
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
		if did or (s.has("done") and _cond(str(s["done"]))):
			_next()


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


func allows(a: Dictionary) -> bool:
	if not active:
		return true
	if a.get("t", "") == "choose":
		return true        # elecciones que piden las cartas: se dejan
	var pats = _patterns()
	if pats == null:
		return true
	for p in pats:
		if _match(p, a):
			return true
	return false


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
	if d.paused or not d.info_lines.is_empty() or d.anim.get("scene", false):
		return false
	var s := step()
	if s.has("do"):
		return true
	return d._board_idle() or s.has("end")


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
	d._frame(box)
	d._text(Vector2(TEXT_X, box.position.y + 4), "Lanette", NAME_COL)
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
	# Lanette, de cuerpo entero, a la derecha (sale un poco del cuadro)
	var tex := _pose_tex(_pose(k))
	if tex != null:
		var top := box.position.y + 4.0 if box == BOX_TOP else box.end.y - tex.get_height() - 2.0
		d.draw_texture(tex, Vector2(box.end.x - tex.get_width() - 2, top))


## La pose de la página k del paso actual.
func _pose(k: int) -> String:
	var s := step()
	var part: int = page_part[k] if k < page_part.size() else 0
	if s.has("pose"):
		var p = s["pose"]
		if p is Array:
			return str(p[mini(part, p.size() - 1)]) if not p.is_empty() else ""
		return str(p)
	return POSES_AUTO[(i + part) % POSES_AUTO.size()]


func _pose_tex(pose: String) -> Texture2D:
	if _texs.has(pose):
		return _texs[pose]
	var path := SPRITE_DIR + ("lanette.png" if pose == "" else "lanette_%s.png" % pose)
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path)
	elif FileAccess.file_exists(path):
		tex = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(path)))
	if tex == null and pose != "":
		tex = _pose_tex("")
	_texs[pose] = tex
	return tex
