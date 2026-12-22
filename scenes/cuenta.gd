extends RefCounted
## Cuenta del jugador en Supabase (ver server/SUPABASE.md): crear cuenta e iniciar sesión con
## nombre y contraseña, y guardar en la nube los mazos propios, la campaña y las opciones.
## También lleva las victorias y derrotas de los duelos online.
## Sin cuenta, el juego guarda todo solo en el equipo, como siempre.
##
## El correo no se le pide al jugador: se arma con el nombre sobre la casilla del juego
## (advanceextcg+nombre@gmail.com; Gmail junta todo lo que va con "+" en la misma casilla) y no
## se le manda nada ("Confirm email" está apagado en el proyecto). Hace falta un dominio que
## reciba correo de verdad: Supabase rechaza los que no tienen registros MX.

const URL := "https://fvvebkpwsikwipxeaihh.supabase.co"
const KEY := "sb_publishable_cZZBUNN0ONPr58VwW2hNsg_0RCgGZKZ"     # pública por diseño
const MAIL_USER := "advanceextcg"
const MAIL_DOMAIN := "gmail.com"
const CFG := "user://cuenta.cfg"
const MIN_PASS := 6
## Lo que se guarda en la nube: tipo -> archivo del equipo
const FILES := {"decks": "user://mis_mazos.json", "campaign": "user://campana.json", "options": "user://ajustes.cfg"}
const KIND_NAMES := {"decks": "decks", "campaign": "campaign", "options": "options"}
const AUTO_SYNC_S := 20.0
## Íconos para elegir (mundo/propios/iconos/<id>.png, cuadrados, del usuario). En la cuenta se
## guarda solo el id; si falta la imagen, ese ícono no aparece en la grilla.
const ICONS := [
	["charizard", "Charizard"], ["armaldo", "Armaldo"], ["rayquaza", "Rayquaza"], ["torchic", "Torchic"],
	["mew", "Mew"], ["celebi", "Celebi"], ["latias", "Latias"], ["latios", "Latios"],
	["bulbasaur", "Bulbasaur"], ["absol", "Absol"], ["jirachi", "Jirachi"], ["deoxys", "Deoxys"],
	["gardevoir", "Gardevoir"], ["marshtomp", "Marshtomp"], ["treecko", "Treecko"],
]
const ICON_DIR := "res://mundo/propios/iconos/"
const ICON_COLS := 5
const ICON_CELL := 30.0      # cada cuánto se fija si cambió algo para subirlo

var d                     # la escena del duelo (scenes/duel.gd)

# --- Sesión ---
var username := ""
var user_id := ""
var refresh_token := ""
var access_token := ""
var token_until := 0.0    # segundos (Time.get_unix_time_from_system) en que vence el access_token
var online := false       # hay sesión válida
var synced_hash := {}     # tipo -> md5 del archivo la última vez que coincidió con la nube
var last_sync := 0.0      # cuándo fue la última sincronización buena
var wins := 0
var losses := 0
var avatar := ""          # id del ícono elegido ("" = ninguno: una Poké Ball)
var _icon_tex := {}       # "id:tamaño" -> Texture2D (o null si no hay imagen)
var icon_cur := 0         # en la grilla de íconos
var last_net_error := 0  # el último HTTPRequest.RESULT_* que falló (para el aviso)
var busy := ""            # qué se está haciendo ("" = nada): "Signing in", "Syncing"...
var _auto_t := 0.0

# --- Pantalla ---
## screen: guest · signin · create · account · password
var screen := "guest"
var row := 0
var editing := -1         # campo que se está escribiendo (-1 = ninguno)
var fields := ["", "", ""]     # nombre, contraseña, repetir (en "password": nueva, repetir)
var msg := ""
var msg_ok := false       # el aviso en verde (salió bien) o en rojo
var _t := 0.0


func _init(duel) -> void:
	d = duel
	var cfg := ConfigFile.new()
	if cfg.load(CFG) == OK:
		username = str(cfg.get_value("cuenta", "nombre", ""))
		user_id = str(cfg.get_value("cuenta", "id", ""))
		refresh_token = str(cfg.get_value("cuenta", "refresh", ""))
		synced_hash = cfg.get_value("cuenta", "sincronizado", {})
		last_sync = float(cfg.get_value("cuenta", "ultima", 0.0))
		wins = int(cfg.get_value("cuenta", "victorias", 0))
		losses = int(cfg.get_value("cuenta", "derrotas", 0))
		avatar = str(cfg.get_value("cuenta", "icono", ""))


func _save_cfg() -> void:
	var cfg := ConfigFile.new()
	if refresh_token != "":
		cfg.set_value("cuenta", "nombre", username)
		cfg.set_value("cuenta", "id", user_id)
		cfg.set_value("cuenta", "refresh", refresh_token)
		cfg.set_value("cuenta", "sincronizado", synced_hash)
		cfg.set_value("cuenta", "ultima", last_sync)
		cfg.set_value("cuenta", "victorias", wins)
		cfg.set_value("cuenta", "derrotas", losses)
		cfg.set_value("cuenta", "icono", avatar)
	cfg.save(CFG)


func signed_in() -> bool:
	return refresh_token != ""


## Al abrir el juego: si había sesión, la renueva y sincroniza.
func start() -> void:
	if signed_in():
		_resume.call_deferred()


func _resume() -> void:
	busy = "Connecting"
	if await _refresh():
		await sync()
	busy = ""


# ===========================================================================
# Pedidos a Supabase
# ===========================================================================

## Un pedido HTTP: devuelve {"code": int, "body": Variant (JSON o texto)}. code 0 = sin conexión.
func _req(method: int, path: String, body = null, auth := false, extra: Array = []) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 20.0
	# En la web el navegador ya descomprime la respuesta, pero Godot ve "Content-Encoding: gzip"
	# y la intenta descomprimir de nuevo: falla con las respuestas grandes (los mazos).
	http.accept_gzip = false
	d.add_child(http)
	var headers := ["apikey: " + KEY, "Content-Type: application/json"] + extra
	if auth:
		headers.append("Authorization: Bearer " + access_token)
	var data := "" if body == null else JSON.stringify(body)
	var err := http.request(URL + path, PackedStringArray(headers), method, data)
	if err != OK:
		http.queue_free()
		return {"code": 0, "body": null}
	var res: Array = await http.request_completed
	http.queue_free()
	var text: String = (res[3] as PackedByteArray).get_string_from_utf8()
	var parsed = JSON.parse_string(text) if text != "" else null
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS:
		last_net_error = int(res[0])
		return {"code": 0, "body": null}
	return {"code": int(res[1]), "body": parsed if parsed != null else text}


## Un pedido con sesión: si el token venció, lo renueva primero.
func _auth_req(method: int, path: String, body = null, extra: Array = []) -> Dictionary:
	if Time.get_unix_time_from_system() > token_until - 60:
		if not await _refresh():
			return {"code": 401, "body": null}
	return await _req(method, path, body, true, extra)


func _no_net() -> String:
	return "Can't reach the server. Check your connection. (%d)" % last_net_error


func _email(name: String) -> String:
	return MAIL_USER + "+" + name.strip_edges().to_lower() + "@" + MAIL_DOMAIN


func _take_session(body) -> void:
	access_token = str(body.get("access_token", ""))
	refresh_token = str(body.get("refresh_token", refresh_token))
	token_until = Time.get_unix_time_from_system() + float(body.get("expires_in", 3600))
	var u = body.get("user", {})
	if u is Dictionary:
		user_id = str(u.get("id", user_id))
		var meta = u.get("user_metadata", {})
		if meta is Dictionary and meta.has("username"):
			username = str(meta["username"])
	online = true
	_save_cfg()


func _refresh() -> bool:
	if refresh_token == "":
		return false
	var r := await _req(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=refresh_token", {"refresh_token": refresh_token})
	if r["code"] == 200 and r["body"] is Dictionary:
		_take_session(r["body"])
		return true
	online = false
	if r["code"] in [400, 401, 403]:       # la sesión ya no vale (p. ej. cambió la contraseña en otro equipo)
		refresh_token = ""
		_save_cfg()
	return false


## Por qué no se puede usar el nombre ("" = se puede). Lo revisa también el servidor al crear.
func _name_problem(name: String) -> String:
	if name.length() < 3 or name.length() > 12:
		return "Names have 3 to 12 characters."
	for ch in name:
		if not (ch in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"):
			return "Use only letters, numbers or _."
	var r := await _req(HTTPClient.METHOD_POST, "/rest/v1/rpc/check_username", {"name": name})
	if r["code"] == 0:
		return _no_net()
	match str(r["body"]) if r["body"] != null else "":
		"banned": return "That name isn't allowed. Please choose another one."
		"taken": return "That name is taken. Please choose another one."
		"length": return "Names have 3 to 12 characters."
		"chars": return "Use only letters, numbers or _."
	return ""


func create_account(name: String, password: String) -> String:
	var why := await _name_problem(name)
	if why != "":
		return why
	var body := {"email": _email(name), "password": password, "data": {"username": name}}
	var tok := await _captcha()
	if tok in ["cancel", "error"]:
		return "Sign-up cancelled." if tok == "cancel" else "The check didn't work. Please try again."
	if tok != "":
		body["gotrue_meta_security"] = {"captcha_token": tok}
	var r := await _req(HTTPClient.METHOD_POST, "/auth/v1/signup", body)
	if r["code"] == 200 and r["body"] is Dictionary and r["body"].has("access_token"):
		username = name
		synced_hash = {}
		_take_session(r["body"])
		return ""
	if r["code"] == 200:      # se creó pero sin sesión: el proyecto pide confirmar el correo
		return "The account was created but needs confirming (turn off \"Confirm email\" in Supabase)."
	return _auth_error(r)


## En la web, si la página tiene CAPTCHA (web/shell.html, Turnstile): lo muestra encima del
## juego y espera la ficha. Devuelve la ficha, "" si no hay CAPTCHA, o "cancel" / "error".
func _captcha() -> String:
	if not OS.has_feature("web"):
		return ""
	if not bool(JavaScriptBridge.eval("!!(window.exCaptchaOn && window.exCaptchaOn())", true)):
		return ""
	busy = "Checking"
	JavaScriptBridge.eval("window.exCaptchaStart()", true)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 180000:
		await d.get_tree().process_frame
		var tok := str(JavaScriptBridge.eval("window.exCaptchaToken || ''", true))
		if tok != "":
			busy = "Creating"
			return tok
	JavaScriptBridge.eval("document.getElementById('captcha').style.display = 'none'", true)
	return "error"


func sign_in(name: String, password: String) -> String:
	var r := await _req(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=password",
			{"email": _email(name), "password": password})
	if r["code"] == 200 and r["body"] is Dictionary:
		if _email(username) != _email(name):
			synced_hash = {}        # otra cuenta: lo que había sincronizado no cuenta
		username = name
		_take_session(r["body"])
		return ""
	return _auth_error(r)


func change_password(password: String) -> String:
	var r := await _auth_req(HTTPClient.METHOD_PUT, "/auth/v1/user", {"password": password})
	if r["code"] == 200:
		return ""
	return _auth_error(r)


func sign_out() -> void:
	if access_token != "":
		_req(HTTPClient.METHOD_POST, "/auth/v1/logout", null, true)      # no hace falta esperarlo
	username = ""
	user_id = ""
	refresh_token = ""
	access_token = ""
	online = false
	synced_hash = {}
	wins = 0
	losses = 0
	avatar = ""
	_save_cfg()


func _auth_error(r: Dictionary) -> String:
	if r["code"] == 0:
		return _no_net()
	var b = r["body"]
	var code := ""
	var text := ""
	if b is Dictionary:
		code = str(b.get("error_code", b.get("code", b.get("error", ""))))
		text = str(b.get("msg", b.get("message", b.get("error_description", ""))))
	var low := text.to_lower()
	if code == "email_not_confirmed" or "not confirmed" in low:
		return "This account isn't confirmed yet. Ask the game admin to confirm it."
	if code in ["invalid_credentials", "invalid_grant"] or "invalid login" in low:
		return "Wrong name or password."
	if code in ["user_already_exists", "email_exists"] or "already registered" in low:
		return "That name is taken. Please choose another one."
	if code == "weak_password" or "password should" in low:
		return "The password needs at least %d characters." % MIN_PASS
	if "captcha" in low:
		return "The check didn't work. Please try again."
	if "database error" in low:
		return "That name isn't allowed. Please choose another one."
	if code == "over_request_rate_limit" or r["code"] == 429:
		return "Too many tries. Wait a minute and try again."
	if text != "":       # algo que no conocemos: el mensaje del servidor, tal cual
		return "Server error (%d): %s" % [r["code"], text]
	return "Something went wrong (%d)." % r["code"]


# ===========================================================================
# Sincronización
# ===========================================================================
# Por cada tipo (mazos, campaña, opciones) se compara el archivo del equipo con lo último que
# se sincronizó (su md5) y con la nube:
#   - cambió solo el equipo  -> se sube
#   - cambió solo la nube    -> se baja
#   - cambiaron los dos      -> gana la nube, y lo del equipo queda en <archivo>.bak
# La primera vez en un equipo (sin nada sincronizado): si la nube tiene algo, se baja; si no,
# se sube lo del equipo.

func _local_text(kind: String) -> String:
	var path: String = FILES[kind]
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


func _hash(text: String) -> String:
	return text.md5_text() if text != "" else ""


## Sube y baja lo que haga falta. Devuelve "" si salió bien o el motivo.
func sync() -> String:
	if not signed_in():
		return "Not signed in."
	var r := await _auth_req(HTTPClient.METHOD_GET, "/rest/v1/saves?select=kind,data,updated_at")
	if r["code"] != 200 or not (r["body"] is Array):
		online = r["code"] != 0 and online
		return _no_net() if r["code"] == 0 else "Couldn't sync (%d)." % r["code"]
	var cloud := {}
	for it in r["body"]:
		if it is Dictionary and it.get("data") is Dictionary:
			cloud[str(it["kind"])] = str(it["data"].get("text", ""))
	var changed_local := []
	for kind in FILES:
		var local := _local_text(kind)
		var lh := _hash(local)
		var ch := _hash(cloud.get(kind, ""))
		var base: String = str(synced_hash.get(kind, ""))
		if lh == ch:
			synced_hash[kind] = lh
			continue
		var cloud_changed := cloud.has(kind) and ch != base
		var local_changed := lh != base and lh != ""
		if cloud.has(kind) and (cloud_changed or base == ""):
			if local_changed and lh != "":
				var bak := FileAccess.open(FILES[kind] + ".bak", FileAccess.WRITE)
				if bak != null:
					bak.store_string(local)
			var f := FileAccess.open(FILES[kind], FileAccess.WRITE)
			if f != null:
				f.store_string(cloud[kind])
				f.close()
				changed_local.append(kind)
				synced_hash[kind] = ch
		elif local_changed:
			var up := await _auth_req(HTTPClient.METHOD_POST, "/rest/v1/saves?on_conflict=user_id,kind",
					{"user_id": user_id, "kind": kind, "data": {"text": local}},
					["Prefer: resolution=merge-duplicates,return=minimal"])
			if up["code"] in [200, 201, 204]:
				synced_hash[kind] = lh
			else:
				return "Couldn't upload your %s (%d)." % [KIND_NAMES[kind], up["code"]]
	await _load_stats()
	await _load_profile()
	last_sync = Time.get_unix_time_from_system()
	_save_cfg()
	_apply(changed_local)
	return ""


## Lo que se bajó de la nube entra en el juego sin reiniciar.
func _apply(kinds: Array) -> void:
	if "decks" in kinds:
		Decks._user_loaded = false
		Decks._user = {}
	if "options" in kinds:
		d._load_settings()
		d._apply_border()
	# La campaña se lee de nuevo al entrar (campaign.open)


## Cada tanto, si cambió algo en el equipo, lo sube solo.
func update(delta: float) -> void:
	_t += delta
	if not online or busy != "":
		return
	_auto_t += delta
	if _auto_t < AUTO_SYNC_S:
		return
	_auto_t = 0.0
	for kind in FILES:
		if _hash(_local_text(kind)) != str(synced_hash.get(kind, "")):
			_auto_sync()
			return


func _auto_sync() -> void:
	busy = "Syncing"
	await sync()
	busy = ""


func _load_profile() -> void:
	var r := await _auth_req(HTTPClient.METHOD_GET, "/rest/v1/profiles?select=avatar&id=eq." + user_id)
	if r["code"] == 200 and r["body"] is Array and not r["body"].is_empty():
		var a = r["body"][0].get("avatar")
		if a != null:
			avatar = str(a)


## Cambia el ícono: queda en el equipo enseguida y se guarda en la cuenta.
func set_avatar(id: String) -> String:
	avatar = id
	_save_cfg()
	var r := await _auth_req(HTTPClient.METHOD_PATCH, "/rest/v1/profiles?id=eq." + user_id,
			{"avatar": id}, ["Prefer: return=minimal"])
	if r["code"] in [200, 204]:
		return ""
	return _no_net() if r["code"] == 0 else "Couldn't save the icon (%d)." % r["code"]


func _load_stats() -> void:
	var r := await _auth_req(HTTPClient.METHOD_GET, "/rest/v1/stats?select=wins,losses&user_id=eq." + user_id)
	if r["code"] == 200 and r["body"] is Array and not r["body"].is_empty():
		wins = int(r["body"][0].get("wins", wins))
		losses = int(r["body"][0].get("losses", losses))


## Al terminar un duelo online: suma la victoria o la derrota.
func record(won: bool) -> void:
	if not signed_in():
		return
	await _load_stats()
	if won:
		wins += 1
	else:
		losses += 1
	_save_cfg()
	await _auth_req(HTTPClient.METHOD_PATCH, "/rest/v1/stats?user_id=eq." + user_id,
			{"wins": wins, "losses": losses}, ["Prefer: return=minimal"])


# ===========================================================================
# Pantalla (menú principal → Account)
# ===========================================================================

func open() -> void:
	screen = "account" if signed_in() else "guest"
	row = 0
	editing = -1
	msg = ""


func _rows() -> Array:
	match screen:
		"guest": return ["Sign in", "Create account"]
		"signin": return ["Name", "Password", "Sign in"]
		"create": return ["Name", "Password", "Repeat", "Create"]
		"password": return ["New password", "Repeat", "Save"]
		"account": return ["Change icon", "Sync now", "Change password", "Sign out"]
		"icon": return []
	return []


func _is_field(i: int) -> bool:
	return screen in ["signin", "create", "password"] and i < _rows().size() - 1


func _field_len(i: int) -> int:
	return 12 if screen in ["signin", "create"] and i == 0 else 64


func input(event: InputEventKey) -> void:
	var k: int = event.keycode
	var accept: bool = k in [KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and not event.echo
	var back: bool = k in [KEY_X, KEY_ESCAPE, KEY_BACKSPACE] and not event.echo
	if busy != "" and screen != "account":
		return
	if editing >= 0:
		_typing(event, k)
		return
	if screen == "icon":
		_icon_input(k, accept, back)
		return
	var rows := _rows()
	if _buttons() and k in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		var n := rows.size()
		if n == 2 or k in [KEY_LEFT, KEY_RIGHT]:
			row = (row + (1 if k in [KEY_DOWN, KEY_RIGHT] else n - 1)) % n
		else:
			row = (row + 2) % n
		d.snd.play("move")
		return
	match k:
		KEY_UP, KEY_DOWN:
			row = (row + (1 if k == KEY_DOWN else rows.size() - 1)) % rows.size()
			d.snd.play("move")
			return
	if back:
		d.snd.play("back")
		if screen in ["signin", "create"]:
			screen = "guest"
			row = 0
			msg = ""
		elif screen == "password":
			screen = "account"
			row = 2
			msg = ""
		else:
			d._go(func(): d.title_view = "", "blinds")
		return
	if not accept:
		return
	if _is_field(row):
		editing = row
		d.snd.play("ok")
		return
	_do(rows[row])


func _typing(event: InputEventKey, k: int) -> void:
	var i := editing
	if k in [KEY_ENTER, KEY_KP_ENTER] or k in [KEY_UP, KEY_DOWN]:
		editing = -1
		if k != KEY_UP:
			row = mini(row + 1, _rows().size() - 1)      # pasa al campo siguiente (o al botón)
			if k != KEY_DOWN and _is_field(row):
				editing = row
		else:
			row = maxi(0, row - 1)
		d.snd.play("move")
		return
	if k == KEY_ESCAPE:
		editing = -1
		d.snd.play("back")
		return
	if k == KEY_BACKSPACE:
		fields[i] = str(fields[i]).left(maxi(0, str(fields[i]).length() - 1))
		return
	if k == KEY_V and event.ctrl_pressed:
		fields[i] = (str(fields[i]) + DisplayServer.clipboard_get().strip_edges()).left(_field_len(i))
		return
	var ch := char(event.unicode) if event.unicode > 31 else ""
	if ch == "" or str(fields[i]).length() >= _field_len(i):
		return
	if screen in ["signin", "create"] and i == 0 and not (ch in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"):
		return
	fields[i] = str(fields[i]) + ch


func _set_msg(text: String, ok := false) -> void:
	msg = text
	msg_ok = ok
	d.snd.play("ok" if ok else "error")


func _do(action: String) -> void:
	msg = ""
	match action:
		"Sign in":
			if screen == "guest":
				_goto("signin")
				return
			if fields[0] == "" or fields[1] == "":
				_set_msg("Type your name and password.")
				return
			busy = "Signing in"
			var why := await sign_in(fields[0], fields[1])
			if why == "":
				busy = "Syncing"
				var s := await sync()
				busy = ""
				_goto("account")
				if s == "":
					_set_msg("Welcome back, %s!" % username, true)
				else:
					_set_msg(s)
			else:
				busy = ""
				_set_msg(why)
		"Create account":
			_goto("create")
		"Create":
			if fields[1].length() < MIN_PASS:
				_set_msg("The password needs at least %d characters." % MIN_PASS)
				return
			if fields[1] != fields[2]:
				_set_msg("The passwords don't match.")
				return
			busy = "Creating"
			var why := await create_account(fields[0], fields[1])
			if why == "":
				busy = "Syncing"
				var s := await sync()       # la primera vez sube lo que hay en el equipo
				busy = ""
				_goto("account")
				if s == "":
					_set_msg("Account created! Your decks are saved.", true)
				else:
					_set_msg("Account created, but: " + s)
			else:
				busy = ""
				_set_msg(why)
		"Sync now":
			if busy != "":
				return
			busy = "Syncing"
			if not online:
				await _refresh()
			var s := await sync()
			busy = ""
			if s == "":
				_set_msg("Everything is up to date.", true)
			else:
				_set_msg(s)
		"Change password":
			_goto("password")
		"Change icon":
			_goto("icon")
			var ids := _icon_ids()
			icon_cur = maxi(0, ids.find(avatar))
			d.snd.play("ok")
		"Save":
			if fields[0].length() < MIN_PASS:
				_set_msg("The password needs at least %d characters." % MIN_PASS)
				return
			if fields[0] != fields[1]:
				_set_msg("The passwords don't match.")
				return
			busy = "Saving"
			var why := await change_password(fields[0])
			busy = ""
			if why == "":
				_goto("account")
				_set_msg("Password changed.", true)
			else:
				_set_msg(why)
		"Sign out":
			sign_out()
			_goto("guest")
			_set_msg("Signed out. Your things stay on this device.", true)


## Los íconos que tienen imagen, más los que ganaste en los torneos (scenes/torneo.gd).
func _icon_ids() -> Array:
	var out := []
	for it in ICONS:
		if icon_tex(it[0], 30) != null:
			out.append(it[0])
	for p in d.torneo.prizes:
		if icon_tex(p, 30) != null:
			out.append(p)
	return out


func _icon_name(id: String) -> String:
	for it in ICONS:
		if it[0] == id:
			return it[1]
	if id.begins_with("torneo_"):
		var y := int(id.trim_prefix("torneo_"))
		return "%d-%02d Champion" % [y, (y + 1) % 100]
	return id


func _icon_input(k: int, accept: bool, back: bool) -> void:
	var ids := _icon_ids()
	var n := ids.size()
	if back:
		_goto("account")
		d.snd.play("back")
		return
	if n == 0:
		return
	var mv := {KEY_LEFT: -1, KEY_RIGHT: 1, KEY_UP: -ICON_COLS, KEY_DOWN: ICON_COLS}
	if mv.has(k):
		var to: int = icon_cur + mv[k]
		if to >= 0 and to < n:
			icon_cur = to
			d.snd.play("move")
		return
	if not accept:
		return
	var id: String = ids[icon_cur]
	_goto("account")
	busy = "Saving"
	var why := await set_avatar(id)
	busy = ""
	if why == "":
		_set_msg("Your icon is now %s." % _icon_name(id), true)
	else:
		_set_msg(why)


## La imagen de un ícono, achicada al tamaño pedido (se arma una vez y se guarda).
func icon_tex(id: String, size: int) -> Texture2D:
	var key := "%s:%d" % [id, size]
	if not _icon_tex.has(key):
		_icon_tex[key] = null
		if id != "":
			var img := ImgLoad.load(ICON_DIR + id + ".png")
			if img != null:
				img.convert(Image.FORMAT_RGBA8)
				img.resize(size, size, Image.INTERPOLATE_LANCZOS)
				_icon_tex[key] = ImageTexture.create_from_image(img)
	return _icon_tex[key]


## El ícono del jugador en un cuadro (con borde); sin ícono, una Poké Ball.
func draw_icon(r: Rect2, id: String = avatar, border: Color = Color("#202020")) -> void:
	d.draw_rect(r.grow(1), border)
	var tex := icon_tex(id, int(r.size.x))
	if tex != null:
		d.draw_texture(tex, r.position)
	else:
		d.draw_rect(r, Color("#c8d8f0"))
		d.titulo._mini_ball(r.get_center(), r.size.x * 0.3, Color("#e83030"), Color.WHITE)


func _goto(s: String) -> void:
	screen = s
	row = 0
	editing = -1
	fields = [username if s == "signin" else "", "", ""]
	if s == "signin" and username != "":
		row = 1


func keys_text() -> String:
	if screen == "icon":
		var ids := _icon_ids()
		var nm := _icon_name(ids[icon_cur]) + " · " if icon_cur < ids.size() else ""
		return nm + "▲▼◀▶ choose · Z use · X back"
	if editing >= 0:
		return "Type · Enter next · Esc stop"
	return "▲▼ select · Z accept · X back"


func text_state() -> Array:
	if editing < 0:
		return []
	return [str(_rows()[editing]), fields[editing], _field_len(editing), false]


## Con el papel Glitter Mail: en la portada y en tu cuenta, la información va en un recuadro
## y lo que se puede apretar, en botones.
func _buttons() -> bool:
	return screen in ["guest", "account"] and d.titulo.mail_tex("glitter") != null


func _button(r: Rect2, label: String, sel: bool, i: int) -> void:
	d.draw_rect(Rect2(r.position + Vector2(0, 1), r.size), Color8(160, 128, 40))
	d.draw_rect(r, Color("#202020"))
	var inner := r.grow(-1)
	d.draw_rect(inner, Color8(255, 236, 120) if sel else Color("#f8f8f8"))
	d.draw_rect(Rect2(inner.position + Vector2(1, 1), Vector2(inner.size.x - 2, 1)), Color.WHITE)
	d._text(Vector2(roundf(r.get_center().x - d._text_w(label) / 2.0), r.position.y + 3), label,
			Color("#e03028") if sel else d.C_TEXT)
	if sel:
		d.titulo._pb_corners(r.grow(1))
	if busy == "" or screen == "account":
		d.raton.row(r, func():
			row = i
			editing = -1)


func _info_box(r: Rect2) -> void:
	d.draw_rect(r, Color(1, 1, 1, 0.66))
	d.draw_rect(r, Color8(200, 168, 64), false, 1.0)


func _draw_glitter(paper: Texture2D, title: String) -> void:
	d.draw_texture(paper, Vector2.ZERO)
	d.titulo.mail_title(Vector2(10, 8), title)
	var rows := _rows()
	if screen == "guest":
		var ib := Rect2(10, 30, 220, 50)
		_info_box(ib)
		_pair(16, 62, 32, "Status", "Guest", d.C_TEXT)
		var info: Array = d.titulo.wrap_lines("Your decks and campaign are saved only on this device. Sign in so they follow you anywhere.", 206)
		for i in mini(3, info.size()):
			d._text(Vector2(16, 44 + i * 10), str(info[i]), d.C_TEXT)
		for i in rows.size():
			_button(Rect2(18 + i * 108, 88, 96, 17), str(rows[i]).to_upper(), i == row, i)
	else:
		var ib := Rect2(10, 30, 220, 44)
		_info_box(ib)
		draw_icon(Rect2(16, 36, 32, 32))
		var xn := 56.0
		d._text(Vector2(xn, 32), username, d.C_TEXT)
		var cloud := "Offline"
		var cc: Color = d.C_HP_LOW
		if busy != "":
			cloud = busy + ".".repeat(1 + int(_t * 2.5) % 3)
			cc = d.C_DIM
		elif online and last_sync > 0:
			cloud = "Synced " + _ago(last_sync)
			cc = Color("#388850")
		d._text_fit(Vector2(xn, 42), cloud, cc, 170)
		d._text_fit(Vector2(xn, 52), "%d wins · %d losses" % [wins, losses], d.C_DIM, 170)
		d._text_fit(Vector2(xn, 62), "Saved: " + _saved_text(), d.C_DIM, 170)
		for i in rows.size():
			_button(Rect2(14 + (i % 2) * 110, 79 + (i / 2) * 20, 102, 17), str(rows[i]).to_upper(), i == row, i)
	if busy != "" and screen != "account":
		_box(Rect2(12, 30, 216, 100), busy + ".".repeat(1 + int(_t * 2.5) % 3), d.C_TEXT, Color("#e8eef8"))
	elif msg != "":
		_box(Rect2(12, 30, 216, 100), msg, Color("#388850") if msg_ok else Color("#c02818"), Color("#e8f4e8") if msg_ok else Color("#f8e0dc"))


func draw() -> void:
	var t = d.titulo
	var titles := {"guest": "ACCOUNT", "account": "ACCOUNT", "signin": "SIGN IN", "create": "CREATE ACCOUNT",
			"password": "PASSWORD", "icon": "ICON"}
	var paper: Texture2D = t.mail_tex("glitter")
	if _buttons():
		_draw_glitter(paper, titles[screen])
		return
	var panel := Rect2(6, 22, d.W - 12, 120)
	var head := "NEW PLAYER" if screen == "create" else ("CHOOSE" if screen == "icon" else "PLAYER")
	var inn: Rect2
	if paper != null:          # las demás pantallas: el mismo papel y un recuadro claro
		d.draw_texture(paper, Vector2.ZERO)
		t.mail_title(Vector2(10, 8), titles[screen])
		inn = Rect2(12, 32, d.W - 24, 110)
		_info_box(inn.grow(2))
	else:
		t._pb_bg(t.PB_BLUE)
		t._pb_title(8, titles[screen])
		inn = t._pb_box(panel, head, true)
	var x0 := inn.position.x + 6
	var xv := inn.position.x + 64
	var y := inn.position.y + 2
	var rows := _rows()
	match screen:
		"guest":
			_pair(x0, xv, y, "Status", "Guest", d.C_TEXT)
			var info: Array = d._wrap("Decks and campaign are saved only on this device.", inn.end.x - xv - 4)
			for i in info.size():
				d._text(Vector2(xv, y + 12 + i * 11), str(info[i]), d.C_TEXT)
			_menu_rows(inn, y + 40, rows)
			var tip: Array = d._wrap("With an account your decks, campaign and options follow you.", inn.size.x - 12)
			for i in tip.size():
				d._text(Vector2(x0, inn.end.y - 24 + i * 11), str(tip[i]), d.C_DIM)
		"icon":
			_draw_icon_grid(inn)
		"account":
			draw_icon(Rect2(x0, y + 1, 32, 32))
			var xn := x0 + 40
			d._text(Vector2(xn, y), username, d.C_TEXT)
			var cloud := "Offline"
			var cc: Color = d.C_HP_LOW
			if busy != "":
				cloud = busy + ".".repeat(1 + int(_t * 2.5) % 3)
				cc = d.C_DIM
			elif online and last_sync > 0:
				cloud = "Synced " + _ago(last_sync)
				cc = Color("#388850")
			d._text_fit(Vector2(xn, y + 11), cloud, cc, inn.end.x - xn - 4)
			d._text_fit(Vector2(xn, y + 22), "%d wins · %d losses" % [wins, losses], d.C_DIM, inn.end.x - xn - 4)
			_pair(x0, xv, y + 37, "Saved", _saved_text(), d.C_TEXT)
			_menu_rows(inn, y + 51, rows)
		_:
			for i in rows.size():
				var ry := y + i * 14 + (6 if i == rows.size() - 1 else 0)
				var sel := i == row
				if busy == "":
					# Un campo: clic y a escribir; el botón de abajo: clic y listo
					d.raton.add(Rect2(inn.position.x + 2, ry - 2, inn.size.x - 4, 13), func():
						if editing >= 0 and editing != i:
							editing = -1
						row = i
						if editing != i:
							d.raton.press(KEY_Z))
				if _is_field(i):
					var label: String = rows[i]
					d._text(Vector2(x0, ry), label, Color("#c03028") if sel else d.C_DIM)
					var v: String = fields[i]
					if label != "Name":
						v = "*".repeat(v.length())
					if editing == i:
						v += "_" if int(_t * 2.5) % 2 == 0 else " "
					d._text_fit(Vector2(xv + 10, ry), v, d.C_TEXT, inn.end.x - xv - 16)
					d.draw_rect(Rect2(xv + 8, ry + 10, inn.end.x - xv - 14, 1), d.C_DIM if editing != i else Color("#c03028"))
				else:
					d._text(Vector2(x0, ry), rows[i], Color("#c03028") if sel else d.C_TEXT)
				if sel:
					t._pb_corners(Rect2(inn.position.x + 2, ry - 1, inn.size.x - 4, 11))
			if screen == "create" and msg == "" and busy == "":
				d._text_fit(Vector2(xv + 10, y + 3 * 14 - 4), "3-12 letters, numbers or _", d.C_DIM, inn.end.x - xv - 14)
	if busy != "" and screen != "account":
		_box(inn, busy + ".".repeat(1 + int(_t * 2.5) % 3), d.C_TEXT, Color("#e8eef8"))
	elif msg != "":
		_box(inn, msg, Color("#388850") if msg_ok else Color("#c02818"), Color("#e8f4e8") if msg_ok else Color("#f8e0dc"))


func _draw_icon_grid(inn: Rect2) -> void:
	var ids := _icon_ids()
	if ids.is_empty():
		d._text(Vector2(inn.position.x + 6, inn.position.y + 4), "No icons yet.", d.C_DIM)
		return
	var gw := ICON_COLS * 40.0 - 10
	var x0 := roundf(inn.get_center().x - gw / 2.0)
	for i in ids.size():
		var r := Rect2(x0 + (i % ICON_COLS) * 40, inn.position.y + 3 + (i / ICON_COLS) * 34, ICON_CELL, ICON_CELL)
		var on := i == icon_cur
		d.raton.row(r.grow(3), func(): icon_cur = i)
		draw_icon(r, ids[i], Color("#f8d800") if on else Color("#202020"))
		if on:
			d.draw_rect(r.grow(2), Color("#f8d800"), false, 1.0)
			d.titulo._pb_corners(r.grow(4))
		if ids[i] == avatar:      # el que se usa ahora
			var m := Rect2(r.end.x - 7, r.position.y + 1, 6, 6)
			d.draw_rect(m.grow(1), Color("#202020"))
			d.draw_rect(m, Color("#40b060"))


func _pair(x0: float, xv: float, y: float, label: String, value: String, col: Color) -> void:
	d._text(Vector2(x0, y), label, d.C_DIM)
	d._text_fit(Vector2(xv, y), value, col, 230 - xv)


func _menu_rows(inn: Rect2, y: float, rows: Array) -> void:
	for i in rows.size():
		var ry := y + i * 12
		var sel := i == row
		if busy == "" or screen == "account":
			d.raton.row(Rect2(inn.position.x + 2, ry - 1, inn.size.x - 4, 12), func():
				row = i
				editing = -1)
		if sel:
			d.titulo._pb_corners(Rect2(inn.position.x + 2, ry - 1, inn.size.x - 4, 11))
		d._text(Vector2(inn.position.x + 6, ry), rows[i], Color("#c03028") if sel else d.C_TEXT)


## Aviso abajo de la caja (rojo si es un error, verde si salió bien).
func _box(inn: Rect2, text: String, col: Color, bg: Color) -> void:
	var lines: Array = d._wrap(text, inn.size.x - 16)
	var h := 4 + lines.size() * 11
	var r := Rect2(inn.position.x + 2, inn.end.y - h - 2, inn.size.x - 4, h)
	d.draw_rect(r.grow(1), col)
	d.draw_rect(r, bg)
	for i in lines.size():
		d._text(Vector2(r.position.x + 6, r.position.y + 2 + i * 11), str(lines[i]), col)


func _saved_text() -> String:
	var parts := []
	var n := Decks.user_names().size()
	if n > 0:
		parts.append("%d deck%s" % [n, "" if n == 1 else "s"])
	if FileAccess.file_exists(FILES["campaign"]):
		parts.append("campaign")
	parts.append("options")
	return " · ".join(parts)


func _ago(ts: float) -> String:
	var s := int(Time.get_unix_time_from_system() - ts)
	if s < 60:
		return "just now"
	if s < 3600:
		return "%d min ago" % (s / 60)
	if s < 86400:
		return "%d h ago" % (s / 3600)
	return "%d days ago" % (s / 86400)


## En el título, arriba a la derecha: el nombre con un punto verde (conectado) o gris.
func draw_chip() -> void:
	if not signed_in():
		return
	var w: float = d._text_w(username) + 28
	var r := Rect2(d.W - w - 4, 3, w, 14)
	d.draw_rect(r.grow(1), d.titulo.PB_INK)
	d.draw_rect(r, Color("#f8f8f8"))
	draw_icon(Rect2(r.position, Vector2(14, 14)))
	d._text(Vector2(r.position.x + 18, r.position.y + 2), username, d.C_TEXT)
	d.draw_circle(Vector2(r.end.x - 5, r.get_center().y), 2.5, Color("#40c060") if online else Color("#a0a0a8"))
