class_name PmdWeb
extends Node
## Versión web: los sprites de PMD no van dentro del paquete del juego (pesan demasiado),
## quedan como archivos sueltos en la página (carpeta pmd/). Al empezar un duelo se bajan
## los de los Pokémon de los dos mazos y se guardan en user://pmd (el navegador los
## recuerda para la próxima). data/pmd_web.json lista qué archivos tiene cada especie.
## Si la página trae bundles.json (versión de itch.io, que admite pocos archivos), cada especie
## viene en un solo paquete pmdz/<especie>.zip que se baja y se desarma en user://pmd.

signal listo(sp: String)

const MANIFEST := "res://data/pmd_web.json"

var _files := {}           # especie -> [archivos]
var _queue: Array = []     # [especie, archivo]
var _busy := {}            # HTTPRequest -> [especie, archivo]
var _pool: Array[HTTPRequest] = []
var _base := ""
var _zips := false         # los de cada especie vienen en un .zip (ver bundles.json)
var _waiting: Array = []   # especies pedidas antes de saber si hay paquetes
var _probe: HTTPRequest = null
const PARALLEL := 6


func _ready() -> void:
	var j = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST)) if ImgLoad.exists(MANIFEST) else null
	if j is Dictionary:
		_files = j
	if OS.has_feature("web"):
		_base = str(JavaScriptBridge.eval("new URL('pmd/', window.location.href).href"))
		# ¿Vienen en paquetes? (bundles.json al lado de la página)
		_probe = HTTPRequest.new()
		_probe.accept_gzip = false
		add_child(_probe)
		_probe.request_completed.connect(_probe_done)
		_probe.request(_base.trim_suffix("pmd/") + "bundles.json")
	for i in PARALLEL:
		var h := HTTPRequest.new()
		h.timeout = 30.0
		h.accept_gzip = false       # en el navegador ya llega descomprimido (AnimData.xml fallaba)
		add_child(h)
		h.request_completed.connect(_done.bind(h))
		_pool.append(h)


func enabled() -> bool:
	return _base != "" and not _files.is_empty()


## Pide las especies de estas cartas (las que todavía no están bajadas).
func want_cards(ids: Array) -> void:
	if not enabled():
		return
	var seen := {}
	for id in ids:
		if not CardDB.is_pokemon(id) and not CardDB.is_fossil(id):
			continue
		# Primero lo que no sale del nombre: la forma de la ilustración (Deoxys) y el sustituto
		# de los Fósiles; después la especie por el nombre
		var names: Array = []
		if MiniBattle.FORMA_CARTA.has(id):
			names.append(MiniBattle.FORMA_CARTA[id])
		if CardDB.is_fossil(id) or CardDB.card_name(id) == "Buried Fossil":
			names.append(MiniBattle.SUSTITUTO)
		for sp in BattleScene.species(CardDB.card_name(id)):
			names.append(sp.trim_suffix("#shiny") + ("_shiny" if sp.ends_with("#shiny") else ""))
		for n in names:
			if _files.has(n):
				if not seen.has(n):
					seen[n] = true
					want(n)
				break


func _probe_done(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		var j = JSON.parse_string(body.get_string_from_utf8())
		if j is Dictionary and j.get("pmd", false):
			_zips = true
			_base = _base.trim_suffix("pmd/") + "pmdz/"
	_probe.queue_free()
	_probe = null
	var w := _waiting.duplicate()
	_waiting.clear()
	for sp in w:
		want(sp)


func want(sp: String) -> void:
	if _probe != null:          # todavía no se sabe si vienen en paquetes
		if not sp in _waiting:
			_waiting.append(sp)
		return
	if _zips:
		var item := [sp, sp + ".zip"]
		var missing: bool = _files.get(sp, []).any(func(f): return not ImgLoad.exists("%s/%s/%s" % [MiniBattle.USER_DIR, sp, f]))
		if missing and not item in _queue and not item in _busy.values():
			_queue.append(item)
		_next()
		return
	for f in _files.get(sp, []):
		var item := [sp, str(f)]
		if not ImgLoad.exists("%s/%s/%s" % [MiniBattle.USER_DIR, sp, f]) and not item in _queue \
				and not item in _busy.values():
			_queue.append(item)
	_next()


func _next() -> void:
	for h in _pool:
		if _queue.is_empty():
			return
		if _busy.has(h):
			continue
		var item: Array = _queue.pop_front()
		_busy[h] = item
		var url: String = _base + (item[1] if _zips else "%s/%s" % [item[0], item[1]])
		if h.request(url) != OK:
			_busy.erase(h)


func _done(result: int, code: int, _h: PackedStringArray, body: PackedByteArray, h: HTTPRequest) -> void:
	var item: Array = _busy.get(h, [])
	_busy.erase(h)
	if item.is_empty():
		return
	var sp: String = item[0]
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		print("pmd: no se pudo bajar %s/%s (resultado %d, código %d)" % [sp, item[1], result, code])
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		DirAccess.make_dir_recursive_absolute("%s/%s" % [MiniBattle.USER_DIR, sp])
		if _zips:
			unpack(body, "%s/%s" % [MiniBattle.USER_DIR, sp])
		else:
			var f := FileAccess.open("%s/%s/%s" % [MiniBattle.USER_DIR, sp, item[1]], FileAccess.WRITE)
			if f != null:
				f.store_buffer(body)
				f.close()
	if not _queue.any(func(it): return it[0] == sp) and not _busy.values().any(func(it): return it[0] == sp):
		MiniBattle.forget(sp)
		listo.emit(sp)
	_next()


## Desarma un .zip (en memoria) en la carpeta dada; devuelve los archivos que sacó.
static func unpack(body: PackedByteArray, dir: String) -> Array:
	var tmp := dir.path_join("_paquete.zip")
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return []
	f.store_buffer(body)
	f.close()
	var out: Array = []
	var z := ZIPReader.new()
	if z.open(tmp) == OK:
		for name in z.get_files():
			if name.ends_with("/"):
				continue
			var w := FileAccess.open(dir.path_join(name.get_file()), FileAccess.WRITE)
			if w != null:
				w.store_buffer(z.read_file(name))
				w.close()
				out.append(name.get_file())
		z.close()
	DirAccess.remove_absolute(tmp)
	return out
