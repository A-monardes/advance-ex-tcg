extends SceneTree
## Prueba de la sincronización de la cuenta con un servidor falso en memoria (sin red).
var scene: Node2D
var fails := 0
func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	scene = load("res://scenes/duel.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var fake := GDScript.new()
	fake.source_code = """extends "res://scenes/cuenta.gd"
var server := {}      # kind -> text
var stats := {"wins": 0, "losses": 0}
var calls := []
var avatar_srv = null
func _req(method: int, path: String, body = null, auth := false, extra: Array = []) -> Dictionary:
	calls.append(path)
	await d.get_tree().process_frame
	if path.begins_with("/auth/v1/token") or path.begins_with("/auth/v1/signup"):
		if body.get("password", "") == "mala":
			return {"code": 400, "body": {"error_code": "invalid_credentials", "msg": "Invalid login credentials"}}
		return {"code": 200, "body": {"access_token": "a", "refresh_token": "r", "expires_in": 3600, "user": {"id": "u1", "user_metadata": {"username": "Ash_92"}}}}
	if path.begins_with("/rest/v1/rpc/check_username"):
		return {"code": 200, "body": "banned" if body["name"].to_lower().begins_with("puto") else null}
	if path.begins_with("/rest/v1/saves") and method == HTTPClient.METHOD_GET:
		var out := []
		for k in server:
			out.append({"kind": k, "data": {"text": server[k]}})
		return {"code": 200, "body": out}
	if path.begins_with("/rest/v1/saves"):
		server[body["kind"]] = body["data"]["text"]
		return {"code": 201, "body": null}
	if path.begins_with("/rest/v1/profiles") and method == HTTPClient.METHOD_GET:
		return {"code": 200, "body": [{"avatar": avatar_srv}]}
	if path.begins_with("/rest/v1/profiles"):
		avatar_srv = body["avatar"]
		return {"code": 204, "body": null}
	if path.begins_with("/rest/v1/stats") and method == HTTPClient.METHOD_GET:
		return {"code": 200, "body": [stats]}
	if path.begins_with("/rest/v1/stats"):
		stats = {"wins": body["wins"], "losses": body["losses"]}
		return {"code": 204, "body": null}
	return {"code": 404, "body": null}
"""
	fake.reload()
	var c = fake.new(scene)
	scene.cuenta = c
	# Archivos del equipo de prueba (se guardan y se restauran)
	var saved := {}
	for k in c.FILES:
		saved[k] = FileAccess.get_file_as_string(c.FILES[k]) if FileAccess.file_exists(c.FILES[k]) else null
	_write(c.FILES["decks"], '{"Mio": {"description": "", "cards": []}}')
	_write(c.FILES["campaign"], '{"starter": "x"}')
	check(await c.create_account("Puto123", "secreto") != "", "nombre prohibido rechazado")
	check(await c.sign_in("Ash_92", "mala") == "Wrong name or password.", "contraseña mala")
	check(await c.create_account("Ash_92", "secreto") == "", "cuenta creada")
	check(await c.sync() == "", "primera sincronización")
	check(c.server.get("decks", "") == '{"Mio": {"description": "", "cards": []}}', "sube los mazos")
	check(c.server.has("campaign") and c.server.has("options"), "sube campaña y opciones")
	# Cambia solo la nube (otro equipo): se baja
	c.server["decks"] = '{"Otro": {"description": "", "cards": []}}'
	check(await c.sync() == "", "segunda sincronización")
	check(FileAccess.get_file_as_string(c.FILES["decks"]) == c.server["decks"], "baja lo nuevo de la nube")
	check("Otro" in Decks.user_names(), "los mazos bajados aparecen en el juego")
	# Cambia solo el equipo: se sube
	_write(c.FILES["campaign"], '{"starter": "y"}')
	await c.sync()
	check(c.server["campaign"] == '{"starter": "y"}', "sube lo cambiado en el equipo")
	# Cambian los dos: gana la nube y lo del equipo queda en .bak
	_write(c.FILES["campaign"], '{"starter": "local"}')
	c.server["campaign"] = '{"starter": "nube"}'
	await c.sync()
	check(FileAccess.get_file_as_string(c.FILES["campaign"]) == '{"starter": "nube"}', "conflicto: gana la nube")
	check(FileAccess.get_file_as_string(c.FILES["campaign"] + ".bak") == '{"starter": "local"}', "conflicto: copia .bak")
	await c.record(true)
	await c.record(false)
	await c.record(true)
	check(c.stats["wins"] == 2 and c.stats["losses"] == 1, "victorias y derrotas")
	check(await c.set_avatar("mew") == "" and c.avatar_srv == "mew", "guarda el ícono en la cuenta")
	c.avatar = ""
	await c.sync()
	check(c.avatar == "mew", "el ícono vuelve desde la cuenta")
	c.sign_out()
	check(not c.signed_in(), "cerrar sesión")
	for k in saved:
		if saved[k] == null:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(c.FILES[k]))
		else:
			_write(c.FILES[k], saved[k])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(c.FILES["campaign"] + ".bak"))
	print("fallas: %d" % fails)
	quit()
func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
