extends RefCounted
## Mouse (y toques en la pantalla): cada pantalla, mientras se dibuja, anota sus zonas
## tocables con add() (un renglón de menú, una casilla, una carta). Pasar el mouse por encima
## llama a "hover" (normalmente mueve el cursor ahí) y hacer clic llama a "click" (normalmente
## mueve el cursor y aprieta Z). Clic derecho = X (volver) y la rueda = ▲▼.
## Las zonas se anotan de nuevo en cada cuadro; las que se anotan después quedan encima
## (las ventanas que se abren sobre una pantalla llaman a modal() para tapar lo de abajo).

var d                     # la escena del duelo (scenes/duel.gd)
var _hits: Array = []     # [Rect2, click: Callable, hover: Callable]
var _pos := Vector2(-1, -1)
var _hover_key := ""      # la zona sobre la que está el mouse (para no repetir el hover)


func _init(duel) -> void:
	d = duel


var debug := false        # dibuja las zonas (para revisar que coincidan con lo dibujado)


## Al terminar de dibujar (si debug): los bordes de las zonas.
func draw_debug() -> void:
	if not debug:
		return
	for i in _hits.size():
		var r: Rect2 = _hits[i][0]
		if r.size.x > 900:
			continue
		var c := Color.from_hsv(fmod(i * 0.17, 1.0), 0.9, 1.0, 0.9)
		d.draw_rect(r, c, false, 1.0)


## Al empezar a dibujar un cuadro.
func begin() -> void:
	_hits = []


## Una zona tocable. click: qué hace el clic; hover: qué hace al pasar por encima (opcional).
func add(r: Rect2, click: Callable, hover: Callable = Callable()) -> void:
	_hits.append([r, click, hover])


## Una zona de menú: al pasar por encima, el cursor va ahí; al hacer clic, además aprieta Z.
func row(r: Rect2, set_cursor: Callable) -> void:
	add(r, func():
		set_cursor.call()
		press(KEY_Z), set_cursor)


## Una línea de ayuda ("Z accept · X back"): cada parte que empieza con una tecla se puede
## tocar y aprieta esa tecla. Solo si la línea entra entera (si se desplaza, no).
const HINT_KEYS := {"Z": KEY_Z, "X": KEY_X, "C": KEY_C, "R": KEY_R, "D": KEY_D, "F": KEY_F, "V": KEY_V,
		"G": KEY_G, "M": KEY_M, "B": KEY_B, "L": KEY_L, "S": KEY_S, "Tab": KEY_TAB, "Enter": KEY_ENTER,
		"Esc": KEY_ESCAPE, "Z/C": KEY_Z, "Z:": KEY_Z, "X:": KEY_X, "C:": KEY_C}

func hint(pos: Vector2, text: String, max_w: float = 1000.0) -> void:
	if d._text_w(text) > max_w:
		return
	var x := pos.x
	var sep: float = d._text_w(" · ")
	for seg in text.split(" · "):
		var w: float = d._text_w(seg)
		var first := seg.split(" ")[0]
		if HINT_KEYS.has(first):
			var k: int = HINT_KEYS[first]
			add(Rect2(x - 2, pos.y - 2, w + 4, 13), func(): press(k))
		x += w + sep


## Tapa todo lo de abajo (una ventana abierta encima): los clics afuera no hacen nada.
func modal() -> void:
	add(Rect2(-1000, -1000, 3000, 3000), func(): pass)


## Aprieta una tecla como si viniera del teclado.
func press(k: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := ev.duplicate()
	up.pressed = false
	Input.parse_input_event(up)


func _list() -> Array:
	return _hits


func _at(p: Vector2) -> Array:
	var l := _list()
	for i in range(l.size() - 1, -1, -1):
		if (l[i][0] as Rect2).has_point(p):
			return l[i]
	return []


## Lo llama duel._unhandled_input. Devuelve true si el evento era del mouse.
func handle(event: InputEvent) -> bool:
	if event is InputEventMouseMotion:
		_pos = _local(event.position)
		var h := _at(_pos)
		var key := str(h[0]) if not h.is_empty() else ""
		if key != _hover_key:
			_hover_key = key
			if not h.is_empty() and (h[2] as Callable).is_valid():
				(h[2] as Callable).call()
		return true
	if event is InputEventMouseButton:
		if not event.pressed:
			return true
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_pos = _local(event.position)
				var h := _at(_pos)
				if not h.is_empty():
					_hover_key = str(h[0])
					(h[1] as Callable).call()
			MOUSE_BUTTON_RIGHT:
				press(KEY_X)
			MOUSE_BUTTON_WHEEL_UP:
				press(KEY_UP)
			MOUSE_BUTTON_WHEEL_DOWN:
				press(KEY_DOWN)
		return true
	return false


## De la ventana a la pantalla del juego (el juego puede estar corrido por el marco o las franjas).
func _local(p: Vector2) -> Vector2:
	return p - d.position
