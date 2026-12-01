class_name SpritesWeb
extends Node
## Versión web: los sprites de las cartas (sprites/) no van dentro del paquete del juego,
## que si no pasaría el límite de tamaño de GitHub. Quedan como archivos sueltos en la
## página (carpeta sprites/) y se bajan cuando hacen falta: los de los dos mazos al empezar
## un duelo, y cualquier otro la primera vez que se dibuja. Se guardan en user://sprites
## (el navegador los recuerda para la próxima). data/sprites_web.json lista los archivos.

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


func _ready() -> void:
	var j = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST)) if ImgLoad.exists(MANIFEST) else null
	if j is Array:
		for f in j:
			_files[str(f).get_basename()] = str(f)
	if OS.has_feature("web"):
		_base = str(JavaScriptBridge.eval("new URL('sprites/', window.location.href).href"))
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


## Pide un archivo (si todavía no está bajado ni pedido).
func want(file: String) -> void:
	if file == "" or ready(file) or _failed.has(file) or file in _queue or file in _busy.values():
		return
	_queue.append(file)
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
		var f := FileAccess.open("%s/%s" % [USER_DIR, file], FileAccess.WRITE)
		if f != null:
			f.store_buffer(body)
			f.close()
			listo.emit(file)
	else:
		print("sprites: no se pudo bajar %s (resultado %d, código %d)" % [file, result, code])
		_failed[file] = true
	_next()
