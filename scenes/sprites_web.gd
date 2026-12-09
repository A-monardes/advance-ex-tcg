class_name SpritesWeb
extends Node
## Versión web: los sprites de las cartas (sprites/) no van dentro del paquete del juego,
## que si no pasaría el límite de tamaño de GitHub. Quedan como archivos sueltos en la
## página (carpeta sprites/) y se bajan cuando hacen falta: los de los dos mazos al empezar
## un duelo, y cualquier otro la primera vez que se dibuja. Se guardan en user://sprites
## (el navegador los recuerda para la próxima). data/sprites_web.json lista los archivos.
## Si la página trae bundles.json (versión de itch.io), los sprites vienen agrupados en
## paquetes spritesz/<paquete>.zip: pedir uno baja y desarma su paquete entero.

signal listo(archivo: String)

const MANIFEST := "res://data/sprites_web.json"
const USER_DIR := "user://sprites"
const PARALLEL := 6

var _files := {}           # nombre sin extensión -> archivo ("ex1-3" -> "ex1-3.png")
var _queue: Array[String] = []
var _busy := {}            # HTTPRequest -> archivo
var _failed := {}          # archivo -> true (no se reintenta en esta sesión)
var _pool: Array[HTTPRequest] = []
var _base := ""
var _bundle_of := {}       # archivo -> paquete (vacío: archivos sueltos)
var _waiting: Array[String] = []
var _probe: HTTPRequest = null


func _ready() -> void:
	var j = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST)) if ImgLoad.exists(MANIFEST) else null
	if j is Array:
		for f in j:
			_files[str(f).get_basename()] = str(f)
	if OS.has_feature("web"):
		_base = str(JavaScriptBridge.eval("new URL('sprites/', window.location.href).href"))
		_probe = HTTPRequest.new()
		_probe.accept_gzip = false
		add_child(_probe)
		_probe.request_completed.connect(_probe_done)
		_probe.request(_base.trim_suffix("sprites/") + "bundles.json")
	for i in PARALLEL:
		var h := HTTPRequest.new()
		h.timeout = 30.0
		h.accept_gzip = false
		add_child(h)
		h.request_completed.connect(_done.bind(h))
		_pool.append(h)


func enabled() -> bool:
	return _base != "" and not _files.is_empty()


## El archivo suelto para este nombre (id de carta, nombre o especie), o "" si no hay.
func file_for(name: String) -> String:
	return str(_files.get(name, "")) if enabled() else ""


## ¿Ya está bajado (o no hace falta bajarlo)?
func ready(file: String) -> bool:
	return ImgLoad.exists("%s/%s" % [USER_DIR, file])


func _probe_done(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		var j = JSON.parse_string(body.get_string_from_utf8())
		if j is Dictionary and j.get("sprites", {}) is Dictionary:
			for b in j["sprites"]:
				for f in j["sprites"][b]:
					_bundle_of[str(f)] = str(b)
			if not _bundle_of.is_empty():
				_base = _base.trim_suffix("sprites/") + "spritesz/"
	_probe.queue_free()
	_probe = null
	var w := _waiting.duplicate()
	_waiting.clear()
	for f in w:
		want(f)


## Pide un archivo (si todavía no está bajado ni pedido). Con paquetes, se pide su paquete.
func want(file: String) -> void:
	if file == "" or ready(file) or _failed.has(file):
		return
	if _probe != null:
		if not file in _waiting:
			_waiting.append(file)
		return
	var req := file
	if not _bundle_of.is_empty():
		if not _bundle_of.has(file):
			_failed[file] = true
			return
		req = str(_bundle_of[file]) + ".zip"
	if req in _queue or req in _busy.values():
		return
	_queue.append(req)
	_next()


func _next() -> void:
	for h in _pool:
		if _queue.is_empty():
			return
		if _busy.has(h):
			continue
		var file: String = _queue.pop_front()
		_busy[h] = file
		if h.request(_base + file.uri_encode()) != OK:
			_busy.erase(h)
			_failed[file] = true


func _done(result: int, code: int, _h: PackedStringArray, body: PackedByteArray, h: HTTPRequest) -> void:
	var file: String = _busy.get(h, "")
	_busy.erase(h)
	if file == "":
		return
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		DirAccess.make_dir_recursive_absolute(USER_DIR)
		if not _bundle_of.is_empty():
			for got in PmdWeb.unpack(body, USER_DIR):
				listo.emit(got)
		else:
			var f := FileAccess.open("%s/%s" % [USER_DIR, file], FileAccess.WRITE)
			if f != null:
				f.store_buffer(body)
				f.close()
				listo.emit(file)
	else:
		print("sprites: no se pudo bajar %s (resultado %d, código %d)" % [file, result, code])
		_failed[file] = true
		for f2 in _bundle_of:       # con paquetes: todos los de ese paquete (no se reintentan)
			if str(_bundle_of[f2]) + ".zip" == file:
				_failed[f2] = true
	_next()
