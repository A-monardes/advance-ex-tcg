extends Node2D
## Celular: dos franjas finitas con la información de cada jugador (arriba el rival, abajo vos),
## en lugar del marco de la computadora. La mesa queda igual y el juego crece STRIP_H píxeles
## arriba y abajo (ver duel._apply_border y la proporción de la página en web/shell.html).

const STRIP_H := 16
const C_INK := Color8(40, 40, 56)
const SIDE := {
	"rival": {"edge": Color8(224, 56, 72), "bg": Color8(252, 234, 236)},
	"me": {"edge": Color8(72, 120, 232), "bg": Color8(232, 240, 252)},
}
## Las tres acciones de una vez por turno: [prendida, apagada] (unir Energía, retirarse, Supporter)
const ACTS := [[Color8(248, 208, 48), Color8(96, 84, 40)], [Color8(72, 152, 248), Color8(40, 60, 96)],
		[Color8(240, 104, 64), Color8(96, 52, 44)]]

var d                     # la escena del duelo (scenes/duel.gd)


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if d == null or d.game == null:
		return
	var me: PlayerState = d.game.players[d.human]
	var opp: PlayerState = d.game.players[1 - d.human]
	_strip(0, opp, "rival")
	_strip(STRIP_H + d.H, me, "me")
	if d.tutorial != null and d.tutorial.active:          # lo que señala Lanette en las franjas
		d.tutorial.draw_points_on(self, d.tutorial.overlay_points())


func _strip(y0: float, p: PlayerState, side: String) -> void:
	var st: Dictionary = SIDE[side]
	var w: float = d.W
	var bg: Color = st["bg"]
	draw_rect(Rect2(0, y0, w, STRIP_H), bg)
	for yy in range(0, STRIP_H, 2):
		draw_rect(Rect2(0, y0 + yy, w, 1), bg.darkened(0.03))
	# El borde del lado de la mesa, del color del jugador
	var ey := y0 + STRIP_H - 2 if side == "rival" else y0
	draw_rect(Rect2(0, ey, w, 2), st["edge"])
	var y := y0 + (1.0 if side == "rival" else 3.0)
	# Ícono y nombre
	var ir := Rect2(3, y, 12, 12)
	_icon(ir, str(d.border_icons.get(side, "")))
	var nm: String = d.border_names.get(side, "")
	var clocks: bool = d.match_clock >= 0.0 and d.game != null and d.game.phase != "over"
	var room := 52.0 if clocks else 82.0
	while nm.length() > 1 and d._text_w(nm) > room:
		nm = nm.left(-1)
	_text(Vector2(19, y), nm, C_INK)
	if clocks:
		# Online: en la franja del que juega, el reloj del turno; en la otra, el de la partida
		if p.index == d.game.current and d.turn_clock >= 0.0:
			var tt := _mmss(d.turn_clock)
			var low: bool = d.turn_clock <= 30.0
			var on: bool = not low or int(Clock.ms() / 250) % 2 == 0
			var bg2 := Color8(200, 56, 48) if low else Color8(48, 88, 184)
			draw_rect(Rect2(74, y, d._text_w(tt) + 6, 10), bg2 if on else bg2.darkened(0.35))
			_text(Vector2(77, y), tt, Color.WHITE)
		else:
			var mt := _mmss(d.match_clock)
			_text(Vector2(74, y), mt, Color8(200, 56, 48) if d.match_clock <= 120.0 else Color8(96, 96, 112))
	# Premios: una fila de 6 (los tomados, vacíos)
	for i in 6:
		var c := Vector2(108 + i * 8, y + 6)
		if i < p.prizes.size():
			_ball(c)
		else:
			draw_arc(c, 3.0, 0, TAU, 12, Color8(176, 176, 196), 1.0)
	# Mano, mazo y descarte
	var vals := [[Color8(248, 248, 248), p.hand.size()], [Color8(56, 88, 192), p.deck.size()],
			[Color8(144, 144, 152), p.discard.size()]]
	var x := 160.0
	for v in vals:
		draw_rect(Rect2(x, y + 3, 5, 7), C_INK)
		draw_rect(Rect2(x + 1, y + 4, 3, 5), v[0])
		_tiny(Vector2(x + 7, y + 4), str(v[1]), C_INK)
		x += 20
	# Las tres acciones de una vez por turno
	var used := [p.energy_attached, p.retreated, p.supporter_played]
	for k in 3:
		var c := Vector2(221 + k * 7, y + 6)
		draw_circle(c, 3.2, C_INK)
		draw_circle(c, 2.3, ACTS[k][1] if used[k] else ACTS[k][0])


func _text(pos: Vector2, s: String, col: Color) -> void:
	draw_string(d.font, (pos + Vector2(0, d.TEXT_BASE)).floor(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, d.FONT_SIZE, col)


func _tiny(pos: Vector2, s: String, c: Color) -> void:
	var x := pos.x
	for ch in s:
		var g: Array = d.imagenes.TINY.get(ch, [])
		for row in g.size():
			for col in 3:
				if g[row][col] == "1":
					draw_rect(Rect2(x + col, pos.y + row, 1, 1), c)
		x += 4


func _ball(c: Vector2) -> void:
	var r := 3.0
	draw_circle(c, r + 0.8, C_INK)
	draw_circle(c, r, Color.WHITE)
	var pts := PackedVector2Array()
	for a in 9:
		pts.append(c + Vector2(cos(PI + a * PI / 8.0), sin(PI + a * PI / 8.0)) * r)
	draw_colored_polygon(pts, Color8(232, 48, 48))
	draw_rect(Rect2(c.x - r, c.y - 0.5, r * 2, 1), C_INK)


func _icon(r: Rect2, id: String) -> void:
	draw_rect(r.grow(1), C_INK)
	if id == "cpu":
		draw_rect(r, Color8(88, 96, 120))
		draw_rect(Rect2(r.position + Vector2(1, 2), Vector2(10, 7)), C_INK)
		draw_rect(Rect2(r.position + Vector2(2, 3), Vector2(8, 5)), Color8(168, 192, 104))
		draw_rect(Rect2(r.position + Vector2(3, 4), Vector2(2, 2)), C_INK)
		draw_rect(Rect2(r.position + Vector2(7, 4), Vector2(2, 2)), C_INK)
		draw_rect(Rect2(r.position + Vector2(3, 10), Vector2(6, 1)), C_INK)
		return
	var tex: Texture2D = d.cuenta.icon_tex(id, int(r.size.x)) if d.cuenta != null else null
	if tex != null:
		draw_texture(tex, r.position)
		return
	draw_rect(r, Color8(200, 216, 240))
	_ball(r.get_center() + Vector2(0.5, 0.5))


func _mmss(sec: float) -> String:
	var t := maxi(0, int(ceil(sec)))
	return "%d:%02d" % [t / 60, t % 60]
