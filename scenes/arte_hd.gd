## Arte de las cartas en alta resolución, para la ficha y la vista de galería.
##
## Busca, en este orden:
##   1. res://mundo/propios/arte/<id>.png|.jpg|.webp    imagen propia, solo el arte (ya recortada)
##   2. res://mundo/propios/cartas/<id>.png|.jpg|.webp  la carta entera propia (se recorta sola)
##   3. si es una holo con gemela sin holo (data/arte_igual.json), el arte de la gemela
##   4. user://arte/<id>.png                            lo que ya se bajó antes
## Si no está, la baja una sola vez: primero de la base de cartas oficial (pokemon.com, que
## muestra el arte sin el brillo holográfico) y, si ahí no está, de images.pokemontcg.io.
## Recorta el recuadro del arte y lo guarda. Jugando desde el editor de Godot lo guarda en
## el proyecto (mundo/propios/arte/), así viaja dentro de cada exportación; en el juego
## exportado, en user://arte/. Sin conexión, sigue el recorte cuadrado de siempre.
## download_all() baja el de todas las cartas (Options > Card art).
class_name ArteHD
extends Node

signal listo(id: String)

const DIR := "user://arte3"      # arte3: el recorte e-card cambió (ahora conserva el marco amarillo)
const OWN_DIR := "res://mundo/propios/arte"
## Arte de las cartas exclusivas de Japón (no hay de dónde bajarlo). Carpeta aparte porque la
## exportación web deja afuera mundo/propios/arte/ (se baja) pero estas tienen que ir adentro.
const OWN_DIR_JP := "res://mundo/propios/arte_jp"
const OWN_CARDS := "res://mundo/propios/cartas"
const SOURCES := [
	"https://assets.pokemon.com/assets/cms2/img/cards/web/{SET}/{SET}_EN_{N}.png",
	"https://images.pokemontcg.io/{set}/{N}_hires.png",
]

var _http: HTTPRequest
var _queue: Array[String] = []
var _busy := ""
var _try := 0              # qué fuente de SOURCES se está probando
var batch_total := 0       # "bajar todo": cuántas había que bajar
var batch_done := 0        # y cuántas ya se intentaron
var batch_failed := 0
var _failed := {}          # id -> true si no se pudo bajar en esta sesión
var _cache := {}           # id -> Image
var _crop := {}            # supertipo -> [x0, y0, x1, y1] en proporciones de la carta
var _web_batch := false    # en el navegador, "bajar todo" lo hace JavaScript (sigue con la pestaña de fondo)

## En el navegador la pestaña de fondo frena el juego (y con él las descargas de Godot).
## Esto baja en JavaScript, que sigue aunque no se mire la pestaña: guarda cada carta en la
## Cache Storage del navegador (si se cierra la página, lo bajado no se pierde) y el juego,
## cuando corre, las va tomando de a poco para recortarlas y guardarlas como siempre.
const WEB_JS := """
window.exArt = window.exArt || (function () {
	const st = {list: [], next: 0, running: 0, ready: [], mem: [], memBusy: 0, fails: [], total: 0, settled: 0};
	const MAX = 4, KEEP = 6;
	let cache = null;
	async function open() { if (!cache && window.caches) { try { cache = await caches.open('ex-tcg-arte'); } catch (e) {} } return cache; }
	async function one(id, url) {
		try {
			const c = await open();
			let r = c ? await c.match(url) : null;
			if (!r) {
				r = await fetch(url);
				if (!r.ok) throw new Error('http ' + r.status);
				if (c) { await c.put(url, r.clone()); }
			}
			if (c) { st.ready.push([id, url]); } else { st.ready.push([id, url, await r.blob()]); }
		} catch (e) { st.fails.push(id); }
		st.settled++;
		pump();
	}
	function pump() {
		while (st.running < MAX && st.next < st.list.length) {
			const [id, url] = st.list[st.next++];
			st.running++;
			one(id, url).finally(() => { st.running--; pump(); });
		}
		while (st.memBusy + st.mem.length < KEEP && st.ready.length) {
			const [id, url, blob0] = st.ready.shift();
			st.memBusy++;
			(async () => {
				try {
					const blob = blob0 || await (await (await open()).match(url)).blob();
					const b64 = await new Promise((ok, ko) => { const fr = new FileReader(); fr.onload = () => ok(String(fr.result).split(',')[1]); fr.onerror = ko; fr.readAsDataURL(blob); });
					st.mem.push([id, b64]);
					if (cache) { cache.delete(url); }
				} catch (e) { st.fails.push(id); }
				st.memBusy--;
				pump();
			})();
		}
	}
	return {
		start(json) { const l = JSON.parse(json); st.list = st.list.concat(l); st.total += l.length; pump(); return st.total; },
		// Una carta lista: "id|base64", "!id" si falló, "" si todavía no hay nada.
		take() { if (st.fails.length) return '!' + st.fails.shift(); const m = st.mem.shift(); pump(); return m ? m[0] + '|' + m[1] : ''; },
		pending() { return st.list.length - st.settled + st.ready.length + st.mem.length + st.memBusy; },
	};
})();
"""


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_http = HTTPRequest.new()
	_http.timeout = 20.0
	add_child(_http)
	_http.request_completed.connect(_done)
	var raw := FileAccess.get_file_as_string("res://data/arte_recorte.json")
	var d: Variant = JSON.parse_string(raw) if raw != "" else null
	if d is Dictionary:
		_crop = d


## La imagen del arte si ya está a mano (propia o bajada); si no, null.
func image(id: String) -> Image:
	if _cache.has(id):
		return _cache[id]
	var img := _own(id)
	var twin := source_id(id)
	if img == null and twin != id:
		img = image(twin)            # holo con gemela sin holo: usa el arte de la normal
	if img == null and ImgLoad.exists(_path(id)):
		img = Image.load_from_file(_path(id))
	if img != null:
		img.convert(Image.FORMAT_RGBA8)
		_cache[id] = img
	return img


## El arte propio de esta carta (recortado o la carta entera), sin mirar la gemela.
func _own(id: String) -> Image:
	for d in [OWN_DIR, OWN_DIR_JP]:
		for ext in ["png", "jpg", "webp"]:
			var own := "%s/%s.%s" % [d, id, ext]
			if ImgLoad.exists(own):
				return ImgLoad.load(own)
	for ext in ["png", "jpg", "webp"]:
		var whole := "%s/%s.%s" % [OWN_CARDS, id, ext]
		if ImgLoad.exists(whole):
			var card := ImgLoad.load(whole)
			return crop(card, id) if card != null else null
	return null


func _has_own(id: String) -> bool:
	for base in [OWN_DIR, OWN_DIR_JP, OWN_CARDS]:
		for ext in ["png", "jpg", "webp"]:
			if ImgLoad.exists("%s/%s.%s" % [base, id, ext]):
				return true
	return false


## ¿El arte de esta holo sale de su gemela sin holo? (entonces no hace falta sacarle el brillo)
func from_twin(id: String) -> bool:
	return source_id(id) != id and not _has_own(id)


## ¿Se usa tal cual, sin filtro de brillo holo? Sí si es arte propio o sale de la gemela;
## no si es el escaneo bajado de la carta holo.
func is_clean(id: String) -> bool:
	return _has_own(id) or from_twin(id)


## Pide el arte: si no está, lo pone en la cola de descarga (una vez por sesión).
func want(id: String) -> void:
	if from_twin(id):
		id = source_id(id)         # se baja (una vez) la normal; la holo la usa
	if id == "" or image(id) != null or _failed.has(id) or id == _busy or id in _queue:
		return
	_queue.append(id)
	_next()


## "loading", "failed" o "" (listo o nunca pedido).
func state(id: String) -> String:
	if from_twin(id):
		id = source_id(id)
	if id == _busy or id in _queue:
		return "loading"
	if _failed.has(id):
		return "failed"
	return ""


func _path(id: String) -> String:
	if OS.has_feature("editor"):
		return "%s/%s.png" % [OWN_DIR, id]
	return "%s/%s.png" % [DIR, id]


## ¿Ya está el arte de esta carta (propio o bajado)? Sin cargar la imagen.
func has_art(id: String) -> bool:
	if _cache.has(id) or _has_own(id):
		return true
	if source_id(id) != id and has_art(source_id(id)):
		return true
	return ImgLoad.exists("%s/%s.png" % [DIR, id])


## Pone en cola el arte de todas las cartas que todavía no lo tienen.
func download_all() -> void:
	if batch_total > 0 and batch_done < batch_total:
		return
	batch_total = 0
	batch_done = 0
	batch_failed = 0
	if OS.has_feature("web") and _web_start():
		return
	for id in CardDB.all_ids():
		if source_id(id) != id:
			continue                   # la baja su gemela sin holo
		if not has_art(id) and not id in _queue and id != _busy:
			_failed.erase(id)
			_queue.append(id)
			batch_total += 1
	_next()


## "" si no se pidió bajar todo; si no, el progreso para mostrar en Options.
func batch_text() -> String:
	if batch_total == 0:
		return ""
	if batch_done < batch_total:
		return "%d/%d" % [batch_done, batch_total]
	return "Done" if batch_failed == 0 else "%d missing" % batch_failed


## Navegador: le pasa a JavaScript la lista de cartas sin arte para que las baje él.
func _web_start() -> bool:
	if JavaScriptBridge.eval(WEB_JS + "; typeof window.exArt", true) != "object":
		return false
	var list: Array = []
	for id in CardDB.all_ids():
		if source_id(id) != id:
			continue
		if not has_art(id) and id != _busy:
			_queue.erase(id)
			_failed.erase(id)
			var url := _url(id, 1)
			if url != "":
				list.append([id, url])
	batch_total = list.size()
	if list.is_empty():
		return true
	JavaScriptBridge.eval("window.exArt.start(%s)" % JSON.stringify(JSON.stringify(list)), true)
	_web_batch = true
	return true


## Toma de JavaScript las cartas que ya bajó (unas pocas por cuadro, para no trabar el juego).
func _process(_delta: float) -> void:
	if not _web_batch:
		return
	for k in 2:
		var s: String = str(JavaScriptBridge.eval("window.exArt.take()", true))
		if s == "":
			break
		if s.begins_with("!"):
			var fid := s.substr(1)
			print("arte: %s falló (navegador)" % fid)
			_failed[fid] = true
			batch_failed += 1
		else:
			var cut := s.find("|")
			var id := s.left(cut)
			var card := Image.new()
			if card.load_png_from_buffer(Marshalls.base64_to_raw(s.substr(cut + 1))) == OK:
				_store(id, card)
			else:
				_failed[id] = true
				batch_failed += 1
		batch_done += 1
	if batch_done >= batch_total:
		_web_batch = false


func _store(id: String, card: Image) -> void:
	var art := crop(card, id)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_path(id).get_base_dir()))
	art.save_png(ProjectSettings.globalize_path(_path(id)))
	_cache[id] = art
	listo.emit(id)
	source_id(id)
	for holo in _twins:
		if _twins[holo] == id:
			_cache.erase(holo)
			listo.emit(holo)


func _url(id: String, source: int) -> String:
	var parts := source_id(id).split("-")
	if parts.size() < 2:
		return ""
	return _fill(SOURCES[source], parts)


## Las promos DP van como "DP01" en las dos fuentes (en el juego son dpp-1).
static func _fill(src: String, parts: Array) -> String:
	var n: String = parts[1]
	if parts[0] == "dpp":
		n = "DP%02d" % int(n)
	return src.replace("{SET}", str(parts[0]).to_upper()).replace("{set}", parts[0]).replace("{N}", n)


func _next() -> void:
	if _busy != "" or _queue.is_empty():
		return
	_busy = _queue.pop_front()
	_try = 0
	_request()


## Holo → su gemela sin holo (data/arte_igual.json): en Expedition las holo son 1-32 y las
## normales 33-70; en Aquapolis y Skyridge las holo son las "H". La holo usa el arte de la
## normal (el propio o el bajado), salvo que tenga un arte propio con su número.
var _twins = null

func source_id(id: String) -> String:
	if _twins == null:
		_twins = {}
		var raw := FileAccess.get_file_as_string("res://data/arte_igual.json")
		var d: Variant = JSON.parse_string(raw) if raw != "" else null
		if d is Dictionary:
			for k in d:
				if k != "_ayuda" and d[k] is String:
					_twins[k] = d[k]
	return _twins.get(id, id)


func _request() -> void:
	var parts := source_id(_busy).split("-")
	if OS.has_feature("web") and _try == 0:
		_try = 1             # en el navegador, la página oficial no deja leer sus imágenes (CORS)
	while _try < SOURCES.size():
		if parts.size() >= 2:
			var url: String = _fill(SOURCES[_try], parts)
			var err := _http.request(url)
			if err == OK:
				return
			print("arte: no se pudo pedir %s (error %d)" % [url, err])
		_try += 1
	_failed[_busy] = true
	_busy = ""
	if batch_total > 0 and not _web_batch:
		batch_done += 1
		batch_failed += 1
	_next()


func _done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var id := _busy
	var card := Image.new()
	if result == HTTPRequest.RESULT_SUCCESS and code == 200 and card.load_png_from_buffer(body) == OK:
		_busy = ""
		if batch_total > 0 and not _web_batch:
			batch_done += 1
		_store(id, card)
		_next()
		return
	print("arte: %s falló (resultado %d, código %d)" % [id, result, code])
	_try += 1                # no estaba en esa fuente: probar la siguiente
	_request()


## Recorta el recuadro del arte de la carta escaneada entera. Las cartas de cada expansión
## están escaneadas a tamaños distintos (400x550, 600x835, 734x1024) y con bordes un poco
## distintos, así que se busca el marco plateado del arte cerca de donde debería estar
## (data/arte_recorte.json); el borde que no se encuentre usa esa medida.
func crop(card: Image, id: String) -> Image:
	card.convert(Image.FORMAT_RGBA8)
	var kind := "Energy"
	if CardDB.is_pokemon(id):
		kind = "Pokémon"
	elif CardDB.get_card(id).get("supertype", "") == "Trainer":
		kind = "Trainer"
	var ecard := id.begins_with("ecard") and kind != "Energy"
	var r: Array = _crop.get(("ecard " + kind) if ecard else kind, _crop.get(kind, [0.0, 0.0, 1.0, 1.0]))
	var w := card.get_width()
	var h := card.get_height()
	var g := [float(r[0]) * w, float(r[1]) * h, float(r[2]) * w, float(r[3]) * h]
	var rect := Rect2i(int(g[0]), int(g[1]), int(g[2] - g[0]), int(g[3] - g[1]))
	if kind != "Energy" and not ecard:       # e-card: sin marco plateado, va la medida tal cual
		rect = _detect(card, g)
	return card.get_region(rect)      # e-card: el amarillo de la curva izquierda queda en la imagen


## e-card: el recuadro del arte tiene el lado izquierdo curvo, con el amarillo del marco
## metido en las esquinas. Ese amarillo (unido al borde izquierdo) se vuelve transparente,
## y la curva se empareja de la mitad hacia arriba y hacia abajo para que no queden
## puntitos de color sueltos en las esquinas.
func _mask_curve(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var lim := int(w * 0.2)
	var seen := PackedByteArray()
	seen.resize(lim * h)
	var stack: Array[Vector2i] = []
	for y in h:
		stack.append(Vector2i(0, y))
	for x in lim:
		stack.append(Vector2i(x, 0))
		stack.append(Vector2i(x, h - 1))
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if p.x < 0 or p.y < 0 or p.x >= lim or p.y >= h:
			continue
		var k := p.y * lim + p.x
		if seen[k] == 1:
			continue
		seen[k] = 1
		var c := img.get_pixel(p.x, p.y)
		if not (c.r > 0.843 and c.g > 0.588 and c.b < 0.353 and c.g < c.r * 1.02 and c.g > c.r * 0.62):
			continue
		img.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
		stack.append(Vector2i(p.x + 1, p.y))
		stack.append(Vector2i(p.x - 1, p.y))
		stack.append(Vector2i(p.x, p.y + 1))
		stack.append(Vector2i(p.x, p.y - 1))
	var pre := PackedInt32Array()
	pre.resize(h)
	for y in h:
		for x in lim:
			if img.get_pixel(x, y).a == 0.0:
				pre[y] = x + 1
	var mid := h / 2
	for y in range(mid - 1, -1, -1):
		pre[y] = maxi(pre[y], pre[y + 1])
	for y in range(mid + 1, h):
		pre[y] = maxi(pre[y], pre[y - 1])
	for y in h:
		for x in pre[y]:
			img.set_pixel(x, y, Color(0, 0, 0, 0))


const FRAME := 0.85        # fracción de píxeles plateados para considerar que una fila es el marco


func _silver(img: Image, x: int, y: int) -> bool:
	var c := img.get_pixel(x, y)
	var mx := maxf(c.r, maxf(c.g, c.b))
	var mn := minf(c.r, minf(c.g, c.b))
	return mx > 0.647 and mx - mn < 0.157


func _row_frac(img: Image, y: int, x0: int, x1: int) -> float:
	var n := 0
	var t := 0
	for x in range(x0, x1, 2):
		t += 1
		if _silver(img, x, y):
			n += 1
	return float(n) / maxi(1, t)


func _col_frac(img: Image, x: int, y0: int, y1: int) -> float:
	var n := 0
	var t := 0
	for y in range(y0, y1, 2):
		t += 1
		if _silver(img, x, y):
			n += 1
	return float(n) / maxi(1, t)


## g: el recuadro esperado [izq, arriba, der, abajo] en píxeles de esta imagen.
func _detect(img: Image, g: Array) -> Rect2i:
	var w := img.get_width()
	var h := img.get_height()
	var xa := int(g[0] + w * 0.05)
	var xb := int(g[2] - w * 0.05)
	var rowf := func(y: int) -> bool: return _row_frac(img, y, xa, xb) >= FRAME
	var top := _edge(rowf, g[1], h, 1)
	var bottom := _edge(rowf, g[3], h, -1)
	var ya := int(top + (bottom - top) * 0.1)
	var yb := int(bottom - (bottom - top) * 0.1)
	var colf := func(x: int) -> bool: return _col_frac(img, x, ya, yb) >= FRAME
	var left := _edge(colf, g[0], w, 1)
	var right := _edge(colf, g[2], w, -1)
	var inset := maxi(1, w / 200)     # un poquito adentro, para que no asome el marco
	return Rect2i(left + inset, top + inset, right - left - inset * 2, bottom - top - inset * 2)


## Busca la línea de marco más cercana a donde se espera el borde (hasta 3% de la carta) y
## la sigue hacia adentro hasta que empieza el arte. inward: +1 si el arte está hacia
## números más grandes (borde de arriba o izquierdo), -1 si no. Sin marco: lo esperado.
func _edge(is_frame: Callable, expected: float, size: int, inward: int) -> int:
	var reach := int(size * 0.03)
	var e := int(expected)
	for dist in reach + 1:
		for p in [e - dist, e + dist]:
			if p < 0 or p >= size or not is_frame.call(p):
				continue
			var q: int = p
			while q + inward >= 0 and q + inward < size and is_frame.call(q + inward):
				q += inward
			return q + inward
	return e
