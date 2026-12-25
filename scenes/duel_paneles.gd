extends RefCounted
## Paneles del duelo: cuadro de texto y menús, registro, mano, recorrer la mesa, Premios, pausa y resultados
## (Sacado de scenes/duel.gd: `d` es la pantalla de duelo; lo que sigue viviendo ahí se escribe d.algo.)

var d       # la pantalla de duelo (duel.gd)


func _init(duel) -> void:
	d = duel


## Flechita ▼ roja al final del último renglón del mensaje (como en R/S): avisa que con Z
## se sigue. Reemplaza al cartel "Z: speed up". No sale en los menús ni en el registro del
## rival (que tiene su propia flechita en la esquina).
var _tb_no_arrow := false

func _draw_textbox() -> void:
	d._tb_end = Vector2(-1, -1)
	d._tb_arrow = false
	_tb_no_arrow = false
	d._tb_track = true
	_draw_textbox_body()
	d._tb_track = false
	if _tb_no_arrow or d._tb_end.x < 0 or d.game.phase == "over":
		return
	var bob := 1.0 if int(Clock.ms() / 300.0) % 2 == 0 else 0.0
	d._text(Vector2(minf(d._tb_end.x + 3.0, d.W - 15.0), d._tb_end.y + bob), "▼", Color("#e03828"))
	d._tb_arrow = true


func _draw_textbox_body() -> void:
	var box = Rect2(Vector2(0, d.BOX_Y), Vector2(d.W, d.H - d.BOX_Y))
	var x := 9.0
	var y = d.BOX_Y + 6.0      # 2 px de aire entre el borde de arriba y el texto
	var tw = box.size.x - 18
	# Menú principal de tu turno: "¿Qué hará...?" y las opciones en dos columnas
	if d.game.phase == "main" and d.game.actor() == d.human and d.menu_level == "root" and not d.menu_items.is_empty() \
			and d.prize_view.is_empty() and d.trainer_anim.is_empty() and d.power_anim.is_empty() and d.anim.is_empty() and not d.anim_cartas._deck_showing() and not d.board_view \
			and not d.anim_cartas._prize_showing() and d.energy_anim.is_empty() and d.evo_anim.is_empty() and d.coin_anim.is_empty() \
			and d.ko_anim.is_empty() and d.check_anim.is_empty() and d.move_anim.is_empty():
		_tb_no_arrow = true
		_draw_command_menu()
		return
	d._frame(box)
	d.raton.add(box, func(): d.raton.press(KEY_Z))      # en los mensajes, tocar el cuadro = Z
	if d.game.phase == "over" and not d.anim_cartas._prize_showing():
		var msg = "YOU WON!" if d.game.winner == d.human else ("Draw" if d.game.winner == 2 else "You lost...")
		d._text(Vector2(x, y), msg, d.C_TEXT)
		d._text_scroll(Vector2(x, y + d.LINE), d.game.win_reason, d.C_TEXT, tw, "over")
		d._text(Vector2(x, y + d.LINE * 2), "Z: back to title", d.C_DIM)
		return
	if d.board_view:
		_tb_no_arrow = true
		d.fichas._draw_board_details(box, x, y)
		return
	if not d.prize_view.is_empty():
		_tb_no_arrow = true
		_draw_prize_view_text(x, y)
		return
	if not d.coin_anim.is_empty() and str(d.coin_anim.get("label", "")) != "":
		d._text_scroll(Vector2(x, y), d.coin_anim["label"], d.C_TEXT, tw, "coinlbl")
		return
	if not d.power_anim.is_empty():
		var whose = "Your" if d.power_anim["p"] == d.human else "The opponent's"
		d._text_scroll(Vector2(x, y), "%s %s uses %s!" % [whose, d.power_anim["mon"], d.power_anim["name"]], d.C_TEXT, tw, "power")
		d._text(Vector2(x, y + d.LINE), "Attack" if d.power_anim.get("tag", "") == "ATTACK" else "Poké-Power", d.C_DIM)
		return
	if not d.trainer_anim.is_empty():
		var who = "You play" if d.trainer_anim["p"] == d.human else "The opponent plays"
		d._text_scroll(Vector2(x, y), "%s %s." % [who, CardDB.card_name(d.trainer_anim["id"])], d.C_TEXT, tw, "trainer")
		d._text(Vector2(x, y + d.LINE), _card_kind(d.trainer_anim["id"]), d.C_DIM)
		return
	if d.anim_cartas._deck_showing():
		d.anim_cartas._draw_deck_text(x, y, tw)
		return
	if not d.bench_fx.is_empty() and d.anim.is_empty() and d.coin_anim.is_empty() and d.evo_anim.is_empty():
		# Daño a la Banca: a quién y cuánto
		var parts: Array = []
		for e in d.bench_fx:
			parts.append("%s%s -%d" % ["" if e["p"] == d.human else "Foe ", e["mon"].display_name(), int(e["dmg"])])
		d._text_scroll(Vector2(x, y), "Damage to the Bench!", d.C_TEXT, tw, "bfx")
		d._text_scroll(Vector2(x, y + d.LINE), ", ".join(parts), d.C_DIM, tw, "bfx2")
		return
	if not d.check_anim.is_empty() and d.anim.is_empty() and d.coin_anim.is_empty() and d.evo_anim.is_empty():
		var ck: Dictionary = d.check_anim[0]
		if ck["kind"] == "note":
			var who0 := "" if ck["p"] == d.human else "Foe's "
			d._text_scroll(Vector2(x, y), who0 + str(ck["l1"]), d.C_TEXT, tw, "chk")
			d._text_scroll(Vector2(x, y + d.LINE), str(ck["l2"]), d.C_DIM, tw, "chk2")
			return
		if ck["kind"] == "body":
			var src: PokemonInPlay = ck["mon"]
			var tg: PokemonInPlay = ck["target"]
			if ck["bkind"] == "stadium" and src == null:
				d._text_scroll(Vector2(x, y), "%s!" % ck["src"], d.C_TEXT, tw, "chk")
				d._text_scroll(Vector2(x, y + d.LINE), str(ck.get("text", "")), d.C_DIM, tw, "chk2")
				return
			if ck["bkind"] == "generic":
				var who2 := ("" if ck["p"] == d.human else "Foe ") + src.display_name()
				d._text_scroll(Vector2(x, y), "%s on the Bench: %s!" % [who2, ck["src"]], d.C_TEXT, tw, "chk")
				d._text_scroll(Vector2(x, y + d.LINE), str(ck["text"]), d.C_DIM, tw, "chk2")
				return
			var who := ("" if ck["p"] == d.human else "Foe ") + src.display_name()
			var where := "" if src == tg or d.game.players[ck["p"]].active == src else " on the Bench"
			var head := "%s%s: %s!" % [who, where, ck["src"]] if ck["bkind"] in ["body", "tool"] else "%s!" % ck["src"]
			d._text_scroll(Vector2(x, y), head, d.C_TEXT, tw, "chk")
			d._text_scroll(Vector2(x, y + d.LINE), "%s Weakness doesn't apply to %s." % [ck["wtype"], tg.display_name()], d.C_DIM, tw, "chk2")
			return
		if ck["kind"] == "stadium":
			var why := {"Desert Ruins": "The desert sands wear down Pokémon-ex with 100 HP or more!",
					"Cursed Stone": "The Cursed Stone hurts Pokémon with Poké-Powers!",
					"Team Magma Hideout": "Team Magma Hideout hurts the Basic Pokémon just played!"}
			var hurt: Array = []
			for e in ck["hits"]:
				hurt.append("%s%s -%d" % ["" if e["p"] == d.human else "Foe ", e["mon"].display_name(), int(e["dmg"])])
			d._text_scroll(Vector2(x, y), "%s: %s" % [ck["src"], why.get(ck["src"], "the Stadium does damage!")], d.C_TEXT, tw, "chk")
			d._text_scroll(Vector2(x, y + d.LINE), ", ".join(hurt), d.C_DIM, tw, "chk2")
			return
		var whose = "" if ck["p"] == d.human else "Foe "
		d._text_scroll(Vector2(x, y), "%s%s is hurt by %s!" % [whose, ck["mon"].display_name(), "poison" if ck["kind"] == "poison" else "its burn"], d.C_TEXT, tw, "chk")
		d._text(Vector2(x, y + d.LINE), "%d damage (%s)" % [ck["dmg"], "Poisoned" if ck["kind"] == "poison" else "Burned"], d.C_DIM)
		return
	if not d.ko_anim.is_empty() and d.anim.is_empty() and d.coin_anim.is_empty() and d.evo_anim.is_empty():
		d._text_scroll(Vector2(x, y), "%s was" % d.ko_anim[0]["name"], d.C_TEXT, tw, "ko")
		d._text(Vector2(x, y + d.LINE), "Knocked Out in one hit!" if d.ko_anim[0].get("ohko", false) else "Knocked Out!", d.C_TEXT)
		return
	if d.anim_cartas._prize_showing() and d.prize_anim[0].get("choose", false):
		_tb_no_arrow = true
		var pc: Dictionary = d.prize_anim[0]
		var head = "Choose a Prize card" + (" (%d/%d)" % [pc["n"], pc["of"]] if pc["of"] > 1 else "") + "."
		d._text(Vector2(x, y), head, d.C_TEXT)
		var pile = _prize_pile(pc["p"])
		var ci = clampi(d.prize_cursor, 0, pile.size() - 1)
		var ups: int = pile.filter(func(q): return q[1]).size()
		if not pile.is_empty() and pile[ci][1]:
			d._text(Vector2(x, y + d.LINE), "Face up: " + CardDB.card_name(pile[ci][0]), d.C_TEXT)
		else:
			d._text(Vector2(x, y + d.LINE), "%d face down%s" % [pile.size() - ups, (" · %d face up" % ups) if ups > 0 else ""], d.C_DIM)
		var hint := "◀▶▲▼ · Z: take" + (" · C: info" if not pile.is_empty() and pile[ci][1] else "")
		d._text(Vector2(box.end.x - 9 - d._text_w(hint), y + d.LINE * 2), hint, d.C_DIM)
		return
	if d.anim_cartas._prize_showing():
		var pz: Dictionary = d.prize_anim[0]
		var mine: bool = pz["p"] == d.human
		var head = "You took a Prize card!" if mine else "The opponent took a Prize card."
		if pz["of"] > 1:
			head += " (%d/%d)" % [pz["n"], pz["of"]]
		d._text_fit(Vector2(x, y), head, d.C_TEXT, tw)
		if mine and pz["t"] > 0.35:
			d._text_scroll(Vector2(x, y + d.LINE), CardDB.card_name(pz["id"]) + " goes to your hand.", d.C_TEXT, tw, "prize")
		var left: int = pz["left"]
		var rest = ("%d left." if mine else "%d left.") % left if left > 0 else ("No Prize cards left!" if mine else "No Prize cards left!")
		d._text(Vector2(x, y + d.LINE * 2), rest, d.C_DIM)
		return
	if not d.move_anim.is_empty() and d.anim.is_empty() and d.ko_anim.is_empty() and d.check_anim.is_empty() and d.coin_anim.is_empty() \
			and d.trainer_anim.is_empty() and d.evo_anim.is_empty():
		var lines: Array = d.move_anim[0]["text"]
		for i in lines.size():
			d._text_scroll(Vector2(x, y + d.LINE * i), lines[i], d.C_TEXT, tw, "mv%d" % i)
		return
	if not d.energy_anim.is_empty() and d.anim.is_empty():
		var ea: Dictionary = d.energy_anim[0]
		d._text_scroll(Vector2(x, y), "%s was attached to" % CardDB.card_name(ea["id"]), d.C_TEXT, tw, "en0")
		d._text_scroll(Vector2(x, y + d.LINE), "%s!" % ea["mon"].display_name(), d.C_TEXT, tw, "en1")
		if ea.get("src", "") == "discard":
			d._text(Vector2(x, y + d.LINE * 2), "(from the discard pile)", d.C_DIM)
		return
	if not d.evo_anim.is_empty():
		var e: Dictionary = d.evo_anim["list"][d.evo_anim["i"]]
		if d.evo_anim.has("note_t"):
			# Poder que no se activó por evolucionar en la Banca
			d._text_scroll(Vector2(x, y), "%s doesn't activate on the Bench." % e["note"], d.C_TEXT, tw, "evo2")
			d._text_scroll(Vector2(x, y + d.LINE), "Only when evolving the Active Pokémon.", d.C_DIM, tw, "evo3")
			return
		d._text_scroll(Vector2(x, y), "%s is evolving!" % e["from"], d.C_TEXT, tw, "evo0")
		if d.evo_anim["t"] >= d.EVO_FLASH:
			d._text_scroll(Vector2(x, y + d.LINE), "It evolved into %s!" % e["to"], d.C_TEXT, tw, "evo1")
		return
	if not d.mull_seq.is_empty() and d.deck_anim.is_empty():
		_draw_mull_text(x, y, box)
		return
	if not d.anim.is_empty():
		d._text_scroll(Vector2(x, y), d.anim["label"], d.C_TEXT, tw, "atk")
		if d.anim["applied"] and d.anim["dmg"] > 0:
			d._text(Vector2(x, y + d.LINE), "%d damage!" % d.anim["dmg"], d.C_TEXT)
		return
	if (d.game.actor() != d.human and d.intro != "call") or d.menu_items.is_empty():
		_tb_no_arrow = true
		var n = d.game.log_lines.size()
		var start = maxi(0, n - d.VISIBLE_LINES)
		for i in range(start, n):
			d._text_fit(Vector2(x, y + (i - start) * d.LINE), _lg_people(d.game.log_lines[i].strip_edges(), "The opponent"), d.C_TEXT, tw - 10)
		if d.game.actor() != d.human and d.game.phase != "over":
			var bob := 1.0 if int(Clock.ms() / 300.0) % 2 == 0 else 0.0
			d._text(Vector2(box.end.x - 15, box.end.y - 15 + bob), "▼", Color("#e03828"))
		return
	_tb_no_arrow = true
	_draw_list_menu()


## Lo que pasa en cada mulligan, en palabras.
func _draw_mull_text(x: float, y: float, box: Rect2) -> void:
	_tb_no_arrow = true
	var ms: Dictionary = d.mull_seq
	var mine: bool = ms["pages"][ms["i"]]["p"] == d.human
	var lines: Array = []
	var col: Color = d.C_TEXT
	match str(ms["st"]):
		"ban":
			lines = ["You have no Basic Pokémon", "in your hand!"] if mine else ["The opponent has no Basic Pokémon", "in their hand!"]
			col = Color("#c03028")
		"in", "hold":
			lines = ["Show your hand, shuffle it back into", "your deck and draw 7 new cards."] if mine \
					else ["The opponent shows their hand, shuffles", "it back and draws 7 new cards."]
		_:
			lines = ["Shuffling your deck..."] if mine else ["The opponent shuffles their deck..."]
	for i in lines.size():
		d._text(Vector2(x, y + i * d.LINE), lines[i], col)
	if ms["st"] == "hold":
		var hint := "◀▶ · C: info · Z: OK"
		d._text(Vector2(box.end.x - 9 - d._text_w(hint), box.end.y - 16), hint, d.C_DIM)


## Menú principal estilo GBA: a la izquierda la pregunta, a la derecha las opciones en dos columnas.
func _draw_command_menu() -> void:
	var left = Rect2(0, d.BOX_Y, 112, d.H - d.BOX_Y)
	var right = Rect2(110, d.BOX_Y, d.W - 110, d.H - d.BOX_Y)
	d._frame(left)
	d._frame(right)
	var y = d.BOX_Y + 6.0
	var act = d.game.players[d.human].active
	d._text(Vector2(9, y), "What will", d.C_TEXT)
	d._text_scroll(Vector2(9, y + d.LINE), (act.display_name() if act != null else "") + " do?", d.C_TEXT, 94, "cmd_name")
	d._text(Vector2(9, y + d.LINE * 2), "B table · M hand", d.C_DIM)
	d.raton.add(Rect2(0, d.BOX_Y, 112, d.H - d.BOX_Y), func(): pass)
	var bw: float = d._text_w("B table ")
	d.raton.add(Rect2(7, y + d.LINE * 2 - 1, bw, 12), func(): d.raton.press(KEY_B))
	d.raton.add(Rect2(7 + bw, y + d.LINE * 2 - 1, d._text_w("· M hand") + 2, 12), func(): d.raton.press(KEY_M))
	var n = d.menu_items.size()
	var rows = ceili(n / 2.0)
	var lh = d.LINE if rows <= 3 else 10
	for i in n:
		var ox = 124 + (i % 2) * 58
		var oy = y + (i / 2) * lh
		d._stripe(Rect2(ox - 9, oy - 1, 57, lh), (i / 2 + i % 2))
		d.raton.row(Rect2(ox - 9, oy - 1, 57, lh), func(): d.cursor = i)
		var label: String = d.menu_items[i]["label"]
		if label == "End turn":
			label = "End turn"
		d._text(Vector2(ox, oy), label, d.C_TEXT)
		if label == "Poké-Power" and d.stadium_ready:
			# Hay un Estadio para usar (aunque también haya Poké-Powers): el cartelito "S"
			var chip := Rect2(ox + d._text_w(label) - 4, oy - 3, 7, 7)     # arriba a la derecha, como un exponente
			d.draw_rect(chip.grow(1), d.C_INK)
			d.draw_rect(chip, d.TAB_COLORS["power"][0])
			d.draw_rect(Rect2(chip.position.x, chip.position.y, chip.size.x, 1), d.TAB_COLORS["power"][1])
			d.imagenes._draw_tiny(chip.position + Vector2(2, 1), "S", Color.WHITE)
		if i == d.cursor:
			d._text(Vector2(ox - 8, oy), "▶", d.C_TEXT)
		if d._tutorial_on() and d.tutorial.highlight_item(d.menu_items[i]):
			d.tutorial.draw_highlight(Rect2(ox - 9, oy - 1, 52, lh))     # lo que pide Lanette


## Listas (ataques, cartas, elecciones): opciones a la izquierda y detalles a la derecha.
var _atk_bodies := {}      # ataque -> Pokémon cuyo Poké-Body cambia su resultado (se borra en cada menú)


func _draw_list_menu() -> void:
	if _choice_cards():
		_draw_choice_strip()
		return
	if d.category == "Attack" and d.game.current_player().active != null:
		_draw_attack_menu()
		return
	var img_id := _menu_card_id()
	# Un Entrenador de la mano: a la derecha, su efecto (la lista se angosta para dejarle lugar)
	var tr_text: bool = img_id != "" and d.game.phase == "main" and CardDB.is_trainer(img_id)
	var split := 96 if tr_text else (136 if img_id != "" else 150)
	var left = Rect2(0, d.BOX_Y, split + 2, d.H - d.BOX_Y)
	var right = Rect2(split, d.BOX_Y, d.W - split, d.H - d.BOX_Y)
	d._frame(left)
	d._frame(right)
	var y = d.BOX_Y + 4.0
	d.raton.add(Rect2(0, d.BOX_Y, d.W, d.H - d.BOX_Y), func(): pass)       # el resto del cuadro no hace nada
	for i in range(d.scroll, mini(d.scroll + d.MENU_LINES, d.menu_items.size())):
		var ly = y + (i - d.scroll) * d.LINE
		d._stripe(Rect2(4, ly - 1, left.size.x - 8, d.LINE), i)
		d.raton.row(Rect2(4, ly - 1, left.size.x - 8, d.LINE), func(): d.cursor = i)
		var lx := 17.0
		var ia: Dictionary = d.menu_items[i].get("action", {})
		if ia.get("t", "") == "power" and ia.get("s", 0) == Trainers.STADIUM_SLOT:
			# El efecto del Estadio: con un cartelito rojo adelante (no es de un Pokémon)
			var chip := Rect2(17, ly + 1, 9, 8)
			d.draw_rect(chip.grow(1), d.C_INK)
			d.draw_rect(chip, d.TAB_COLORS["power"][0])
			d.draw_rect(Rect2(chip.position.x, chip.position.y, chip.size.x, 1), d.TAB_COLORS["power"][1])
			d.imagenes._draw_tiny(chip.position + Vector2(3, 2), "S", Color.WHITE)
			lx = 29.0
		if ia.get("t", "") == "energy" and d.game != null:
			# Unir Energía: el ícono de su tipo antes del nombre
			var hand: Array = d.game.current_player().hand
			var hi: int = int(ia.get("h", -1))
			if hi >= 0 and hi < hand.size():
				d.imagenes._draw_energy_icon(Vector2(lx + 4.5, ly + 5.5), 9, _energy_icon_type(hand[hi]))
				lx += 12.0
		var ball := _menu_ball(d.menu_items[i])
		var btex: Texture2D = d._ui_tex("pokeballs") if ball >= 0 else null
		if btex != null:
			# Poké Ball según la Fase (Poké, Super, Ultra) o la clase de Entrenador
			_draw_menu_ball(btex, ball, i, ly)
			lx = 30.0
		if i == d.cursor:
			d._text(Vector2(8, ly), "▶", d.C_TEXT)
			d._text_scroll(Vector2(lx, ly), d.menu_items[i]["label"], d.C_TEXT, left.size.x - 15 - lx, "menu")
		else:
			d._text_fit(Vector2(lx, ly), d.menu_items[i]["label"], d.C_TEXT, left.size.x - 15 - lx)
		if d._tutorial_on() and d.tutorial.highlight_item(d.menu_items[i]):
			d.tutorial.draw_highlight(Rect2(5, ly - 1, left.size.x - 10, d.LINE - 1))
	if d.scroll > 0:
		d._text(Vector2(left.end.x - 11, y - 2), "▲", d.C_DIM)
	if d.scroll + d.MENU_LINES < d.menu_items.size():
		d._text(Vector2(left.end.x - 11, y + d.LINE * 2 + 2), "▼", d.C_DIM)
	# Detalle de la opción elegida
	var rx = right.position.x + 8
	var rw = right.size.x - 14
	var title := _menu_title()
	var act: Dictionary = d.menu_items[d.cursor].get("action", {}) if d.cursor < d.menu_items.size() else {}
	if act.get("t", "") == "attack" and d.game.current_player().active != null:
		var box := [[]]
		d.game.with_ctx(act.get("ctx", null), func(): box[0] = d.game.current_player().active.attacks())
		var atks: Array = box[0]
		if act["a"] < atks.size():
			var atk: Dictionary = atks[act["a"]]
			# Si algo en juego le saca la Debilidad al rival, se avisa antes de atacar
			var blk := {}
			if str(atk.get("damage_text", "")) != "":
				blk = Abilities.weakness_blocker(d.game, d.game.current_player().active, d.game.other(d.game.current_player()).active)
			# Y si algún otro Poké-Body cambia lo que haría este ataque (reduce el daño, lo evita...)
			var others: Array = []
			if blk.is_empty():
				var key := str(act)
				if not _atk_bodies.has(key):
					_atk_bodies[key] = d.game.bodies_for_action(act)
				for h in _atk_bodies[key]:
					if h is String:
						if not others.has(d.game.stadium_name()):
							others.append(d.game.stadium_name())
						continue
					for ab in h.abilities():
						if ab.get("kind", "") == "Poké-Body" and not others.has(ab["name"]):
							others.append(ab["name"])
			if not blk.is_empty():
				d._text_scroll(Vector2(rx, y), "%s · no Weakness: %s" % [title, blk["name"]], d.C_DIM, rw, "mtitle")
			elif not others.is_empty():
				d._text_scroll(Vector2(rx, y), "%s · changed by %s" % [title, " / ".join(others)], d.C_DIM, rw, "mtitle")
			else:
				d._text_scroll(Vector2(rx, y), title, d.C_DIM, rw, "mtitle")
			var cx = rx
			for t in atk.get("cost", []):
				d.imagenes._draw_energy_icon(Vector2(cx + 4.5, y + d.LINE + 5), 9, t)
				cx += 10
			if atk.get("cost", []).is_empty():
				d._text(Vector2(rx, y + d.LINE), "No cost", d.C_TEXT)
			var dmg: String = atk.get("damage_text", "")
			d._text(Vector2(rx, y + d.LINE * 2), "Damage", d.C_TEXT)
			var dx: float = rx + d._text_w("Damage") + 4
			d._text(Vector2(dx, y + d.LINE * 2), dmg if dmg != "" else "—", Color("#c03028"))
			if not blk.is_empty() or not others.is_empty():
				var only_stadium: bool = blk.is_empty() and _atk_bodies.get(str(act), []).all(func(h): return h is String)
				var lt := "NO X2" if not blk.is_empty() else ("STADIUM" if only_stadium else "BODY")
				var tag := Rect2(dx + d._text_w(dmg if dmg != "" else "—") + 4, y + d.LINE * 2 + 1, lt.length() * 4 + 3, 9)
				d.draw_rect(tag, d.anim_pokemon.C_BODY)
				d.imagenes._draw_tiny(Vector2(tag.position.x + 2, tag.position.y + 2), lt, Color.WHITE)
			return
	if tr_text:
		_draw_trainer_effect(img_id, rx, y, rw)
		_draw_trainer_art(img_id)
		return
	if img_id != "":
		# Imagen a la derecha (40x40, como en la ficha) y, al lado, la pregunta o el tipo de carta
		d.imagenes._draw_card_image(Rect2(right.end.x - 4 - d.MENU_IMG, d.BOX_Y + 4, d.MENU_IMG, d.MENU_IMG), img_id)
		var tw = right.size.x - 14 - d.MENU_IMG - 2
		var info = title if d.game.phase != "main" else _card_kind(img_id)
		var lines = d._wrap(info, tw)
		for i in mini(3, lines.size()):
			if i == 2 and lines.size() > 3:
				d._text_scroll(Vector2(rx, y + i * d.LINE), " ".join(lines.slice(2)), d.C_TEXT, tw, "mtitle")
			else:
				d._text_fit(Vector2(rx, y + i * d.LINE), lines[i], d.C_TEXT, tw)
		return
	# Mover Energía o contadores de daño de un Pokémon a otro: los dos íconos y lo que pasa
	var mv := _move_info(str(d.menu_items[d.cursor].get("label", "")) if d.cursor < d.menu_items.size() else "")
	if not mv.is_empty():
		d._text_fit(Vector2(rx, y), title, d.C_TEXT, rw)
		_draw_move_icons(mv, Vector2(rx, y + d.LINE + 4))
		return
	# Solo la pregunta (elecciones): en varios renglones
	var lines = d._wrap(title, rw)
	for i in mini(3, lines.size()):
		d._text(Vector2(rx, y + i * d.LINE), lines[i], d.C_TEXT if i < 2 or lines.size() <= 3 else d.C_DIM)


## El arte del Entrenador elegido en la lista, en un cuadro sobre la Banca (a la derecha):
## entra subiendo un poco cada vez que cambia.
var _tr_art_id := ""
var _tr_art_t0 := 0.0


func _draw_trainer_art(id: String) -> void:
	var now := Clock.ms() / 1000.0
	if id != _tr_art_id:
		_tr_art_id = id
		_tr_art_t0 = now
	var k := 1.0 - pow(1.0 - clampf((now - _tr_art_t0) / 0.14, 0.0, 1.0), 3.0)
	var sz := Vector2(56, 44)
	var tex: Texture2D = d.mesa._art_texture(id, int(sz.x), int(sz.y))
	if tex == null:
		return
	var r := Rect2(Vector2(d.W - 64, d.BOX_Y - 52 + roundf((1.0 - k) * 8.0)), sz)
	var a := minf(1.0, 0.3 + k)
	d.draw_rect(Rect2(r.position + Vector2(3, 4), r.size + Vector2(4, 4)), Color(0, 0, 0, 0.3 * k))
	d.draw_rect(r.grow(2), Color(d.C_INK, a))
	d.draw_rect(r.grow(1), Color(Color("#f8f8f8"), a))
	d.draw_texture_rect(tex, r, false, Color(1, 1, 1, a))


## "X: A → B" / "A → B" de las elecciones que mueven algo entre Pokémon. Devuelve
## {"from": Pokémon o null, "to": Pokémon, "energy": tipo o "", "dmg": bool}, o {} si no aplica.
const ENERGY_TYPES := ["Grass", "Fire", "Water", "Lightning", "Psychic", "Fighting", "Darkness", "Metal", "Colorless"]


func _mon_named(nm: String):
	var foe := nm.begins_with("Foe ")
	if foe:
		nm = nm.substr(4)
	var g = d.game
	var me = g.players[d.human]
	var sides := [g.players[1 - d.human]] if foe else [me, g.players[1 - d.human]]
	for p in sides:
		for m in p.all_in_play():
			if m != null and m.display_name() == nm:
				return [m, p != me]
	return null


func _move_info(label: String) -> Dictionary:
	if not " → " in label or d.game == null:
		return {}
	var parts := label.split(" → ")
	if parts.size() != 2:
		return {}
	var left := parts[0]
	var pre := ""
	if ": " in left:
		pre = left.substr(0, left.find(": "))
		left = left.substr(left.find(": ") + 2)
	var to = _mon_named(parts[1].strip_edges())
	if to == null:
		return {}
	var from = _mon_named(left.strip_edges())
	var energy := ""
	for t in ENERGY_TYPES:
		if pre.begins_with(t) or (from == null and left.begins_with(t)):
			energy = t
	if from == null and energy == "":
		return {}
	var dmg := energy == "" and ("damage" in _menu_title().to_lower() or pre != "")
	return {"from": from, "to": to, "energy": energy, "dmg": dmg}


func _draw_move_icons(mv: Dictionary, at: Vector2) -> void:
	var x := at.x
	if mv["from"] != null:
		_mini_mon(Rect2(x, at.y, 22, 22), mv["from"][0], mv["from"][1])
	var ax := x + 27
	for i in range(0, 17, 2):            # flecha punteada
		d.draw_rect(Rect2(ax + i, at.y + 17, 1, 1), d.C_TEXT)
	d.draw_colored_polygon(PackedVector2Array([Vector2(ax + 17, at.y + 14), Vector2(ax + 17, at.y + 20), Vector2(ax + 20, at.y + 17)]), d.C_TEXT)
	var c := Vector2(ax + 9, at.y + 7)
	if mv["energy"] != "":
		d.imagenes._draw_energy_icon(c, 11, mv["energy"])
	elif mv["dmg"]:                      # un contador de daño: ficha dorada con "10"
		d.draw_circle(c, 6.5, d.C_INK)
		d.draw_circle(c, 5.5, Color("#c89018"))
		d.draw_circle(c - Vector2(0.5, 0.5), 5.0, Color("#f8d040"))
		d.imagenes._draw_tiny(c - Vector2(4, 2), "10", d.C_INK)
	_mini_mon(Rect2(ax + 24, at.y, 22, 22), mv["to"][0], mv["to"][1])


## El ícono chico de la Pokédex sobre azul oscuro (tuyo) o rojo oscuro (del rival).
func _mini_mon(r: Rect2, m, foe: bool) -> void:
	d.draw_rect(r.grow(1), d.C_INK)
	var bg := Color8(120, 32, 40) if foe else Color8(32, 48, 112)
	d.draw_rect(r, bg)
	d.draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(r.size.x - 2, 1)), bg.lightened(0.2))
	var n: String = d.pokedex.species_of(m.display_name())
	var tex: Texture2D = d.pokedex._bmi(n) if n != "" else null
	if tex != null:
		d.draw_texture(tex, (r.get_center() - Vector2(8, 8)).floor())
	else:
		var art: Texture2D = d.mesa._art_texture(m.top(), 18, 18)
		if art != null:
			d.draw_texture_rect(art, Rect2(r.position + Vector2(2, 2), Vector2(18, 18)), false)


## El efecto de un Entrenador en el menú: arriba una etiqueta con su clase y debajo lo que
## hace (sin las reglas de su tipo), de a dos renglones que van subiendo solos.
const TR_HOLD := 2.5          # segundos quieto al principio y al final
const TR_SPEED := 7.0         # píxeles por segundo que sube el texto (como en los ataques)
const TR_EDGE := 6.0          # píxeles en los que aparece el renglón que entra por abajo


## Cuánto subió el efecto del Entrenador: quieto, sube hasta ver el último renglón, quieto
## otra vez y sigue subiendo hasta que el principio vuelve a quedar arriba.
func _tr_scroll_offset(n: int, t: float) -> float:
	var a := float((n - 2) * d.LINE)
	var b := float(3 * d.LINE)
	var cycle := TR_HOLD * 2 + (a + b) / TR_SPEED
	t = fmod(t, cycle)
	if t < TR_HOLD:
		return 0.0
	t -= TR_HOLD
	if t < a / TR_SPEED:
		return t * TR_SPEED
	t -= a / TR_SPEED
	if t < TR_HOLD:
		return a
	return a + (t - TR_HOLD) * TR_SPEED


func _draw_trainer_effect(id: String, x: float, y: float, w: float) -> void:
	var c: Dictionary = CardDB.get_card(id)
	var kind := "ITEM"
	var col := Color("#3058b8")
	if CardDB.is_supporter(id):
		kind = "SUPPORTER"
		col = d.TAB_COLORS["power"][0]
	elif CardDB.is_stadium(id):
		kind = "STADIUM"
		col = d.TAB_COLORS["body"][0]
	elif CardDB.is_pokemon_tool(id):
		kind = "POKEMON TOOL"
		col = Color("#7048a8")
	elif CardDB.is_tm(id):
		kind = "TECHNICAL MACHINE"
		col = Color("#a87018")
	elif "Rocket's Secret Machine" in c.get("subtypes", []):
		kind = "ROCKET MACHINE"
		col = Color("#404048")
	var tag := Rect2(x - 2, y + 1, kind.length() * 4 + 3, 9)
	d.draw_rect(tag, col)
	d.imagenes._draw_tiny(tag.position + Vector2(2, 2), kind, Color.WHITE)
	var parts: Array = CardDB.split_rules(str(c.get("text", "")))
	var txt: String = parts[0] if parts[0] != "" else parts[1]
	if txt == "" and not c.get("attacks", []).is_empty():
		txt = "Gives the attack " + " / ".join(c["attacks"].map(func(a): return a["name"])) + "."
	var lines: Array = d._wrap(d._type_marks(txt), w)
	if lines.size() <= 2:
		for i in lines.size():
			d._text(Vector2(x, y + d.LINE * (i + 1)), lines[i], d.C_TEXT)
		return
	# Más de dos renglones: suben despacio, de a un píxel, como el texto de los ataques. Pausa
	# al principio y al final; después siguen subiendo hasta que el principio vuelve a entrar
	# por abajo (el texto va repetido después de un renglón vacío, así no salta).
	var now := Clock.ms() / 1000.0
	var key := "tr_effect"
	if not d.marquee_t0.has(key) or d.marquee_t0[key][1] != id:
		d.marquee_t0[key] = [now, id]
	var off := _tr_scroll_offset(lines.size(), now - float(d.marquee_t0[key][0]))
	var top: float = y + d.LINE
	var bottom: float = y + d.LINE * 2
	var seq: Array = lines + [""] + lines
	for i in seq.size():
		var ly: float = floorf(top + d.LINE * i - off)
		if ly < y + 1 or ly > bottom + TR_EDGE:
			continue
		var tcol: Color = d.C_TEXT
		if ly > bottom:
			tcol.a = 1.0 - (ly - bottom) / TR_EDGE      # el que entra por abajo aparece de a poco
		d._text(Vector2(x, ly), seq[i], tcol)
	# Lo que sube por encima de los dos renglones se tapa con el fondo del cuadro (y la etiqueta
	# se vuelve a dibujar encima), así el texto se va justo por el borde.
	d.draw_rect(Rect2(x - 3, y + 1, w + 4, top - y - 1), d.C_PANEL)
	d.draw_rect(tag, col)
	d.imagenes._draw_tiny(tag.position + Vector2(2, 2), kind, Color.WHITE)


# ===========================================================================
# Elegir el ataque: a la izquierda el marco amarillo con todos los ataques del Pokémon y, a la
# derecha, el ataque elegido como una tarjeta del color de su tipo (costo, nombre, daño y texto).
# ===========================================================================
const ATK_LIST_W := 78.0
const ATK_SCROLL_SPEED := 7.0   # px por segundo que sube un texto largo
const ATK_SCROLL_HOLD := 2.2    # segundos quieto al principio y al final del texto

func _draw_attack_menu() -> void:
	var box := Rect2(0, d.BOX_Y, d.W, d.H - d.BOX_Y)
	if d.atk_prompt.get("kind", "") == "target":
		_draw_target_prompt(box)
		return
	d.draw_rect(box, d.C_INK)
	d.draw_rect(box.grow(-1), d.C_YELLOW_D)
	d.draw_rect(box.grow(-2), d.C_YELLOW)
	var yy := box.position.y + 4
	while yy < box.end.y - 4:
		d.draw_rect(Rect2(4, yy, 6, 1), Color.WHITE)
		d.draw_rect(Rect2(4, yy + 1, 6, 1), Color("#f8a838"))
		yy += 5
	var me: PlayerState = d.game.current_player()
	var act: Dictionary = d.menu_items[d.cursor].get("action", {}) if d.cursor < d.menu_items.size() else {}
	# Con el Activo que ataca (en dobles puede ser el segundo)
	var info := [[], "", ""]      # ataques, carta, aviso de qué cambia el daño
	d.game.with_ctx(act.get("ctx", null), func():
		info[0] = me.active.attacks()
		info[1] = me.active.top())
	var all_atks: Array = info[0]
	# Renglones de la lista: todos los ataques del Pokémon que ataca, con los que no se pueden
	# usar apagados (en dobles, el Activo elegido con ◀▶: su nombre va arriba)
	var dbl: bool = d.game.is_doubles()
	var who: bool = d.attack_attacker(act)
	var rows: Array = []      # [texto, índice en menu_items o -1]
	for k in all_atks.size():
		var mi := -1
		for i in d.menu_items.size():
			var a2: Dictionary = d.menu_items[i].get("action", {})
			if a2.get("t", "") == "attack" and int(a2.get("a", -1)) == k and d.attack_attacker(a2) == who:
				mi = i
				break
		rows.append([str(all_atks[k].get("name", "")), mi])
	var head := 0         # renglones de arriba ocupados por el nombre del atacante
	if dbl and d.atk_prompt.is_empty():
		head = 1
		var other: bool = d.menu_items.any(func(it): return it.get("action", {}).get("t", "") == "attack" \
				and d.attack_attacker(it["action"]) != who)
		var nm: String = CardDB.card_name(str(info[1]))
		var hy := box.position.y + 5
		if other:
			d.raton.add(Rect2(10, hy - 1, 12, 12), func(): d.raton.press(KEY_LEFT))
			d.raton.add(Rect2(ATK_LIST_W - 14, hy - 1, 12, 12), func(): d.raton.press(KEY_RIGHT))
			d._text(Vector2(13, hy), "◀", Color("#a07820"))
			d._text(Vector2(ATK_LIST_W - 12, hy), "▶", Color("#a07820"))
		d._text_fit(Vector2(22, hy), nm, Color("#806010"), ATK_LIST_W - 36)
	var vis := 3 - head
	var sel_row := 0
	for r in rows.size():
		if rows[r][1] == d.cursor:
			sel_row = r
	var first := clampi(sel_row - (vis - 1), 0, maxi(0, rows.size() - vis))
	if not d.atk_prompt.is_empty():
		rows = []       # la pregunta del ataque ocupa la lista
		var card_box := [""]
		d.game.with_ctx(act.get("ctx", null), func(): card_box[0] = d.game.current_player().active.top())
		var atk_q: Dictionary = all_atks[int(act.get("a", 0))] if int(act.get("a", 0)) < all_atks.size() else {}
		_draw_attack_question(box, card_box[0], atk_q)
	for r in range(first, mini(first + vis, rows.size())):
		var y := box.position.y + 5 + (r - first + head) * 13
		var usable: bool = rows[r][1] >= 0
		if usable:
			var mi: int = rows[r][1]
			d.raton.row(Rect2(10, y - 1, ATK_LIST_W - 12, 13), func(): d.cursor = mi)
		if r == sel_row:
			d._text(Vector2(13, y), "▶", d.C_TEXT)
			d._text_scroll(Vector2(22, y), rows[r][0], d.C_TEXT, ATK_LIST_W - 24, "menu")
		else:
			d._text_fit(Vector2(22, y), rows[r][0], Color("#806010") if usable else Color("#c8a040"), ATK_LIST_W - 24)
		if usable and d._tutorial_on() and d.tutorial.highlight_item(d.menu_items[rows[r][1]]):
			d.tutorial.draw_highlight(Rect2(11, y - 1, ATK_LIST_W - 12, d.LINE - 1))
	if first > 0:
		d._text(Vector2(ATK_LIST_W - 10, box.position.y + 1 + head * 13), "▲", d.C_TEXT)
	if first + vis < rows.size():
		d._text(Vector2(ATK_LIST_W - 10, box.end.y - 12), "▼", d.C_TEXT)
	# La tarjeta del ataque elegido
	if not act.has("a") or int(act["a"]) >= all_atks.size():
		return
	var atk: Dictionary = all_atks[int(act["a"])]
	var types: Array = CardDB.types(str(info[1]))
	var tc: Color = d.TYPE_COLORS.get(types[0] if not types.is_empty() else "Colorless", d.C_PANEL)
	var r := Rect2(ATK_LIST_W, box.position.y + 2, box.end.x - ATK_LIST_W - 2, box.size.y - 4)
	d.draw_rect(r, d.C_INK)
	d.draw_rect(r.grow(-1), tc.darkened(0.3))
	var inner := r.grow(-2)
	_atk_card_bg(inner, tc, 0, int(inner.size.y))
	# El texto: ventana de 2 renglones; si es más largo, sube despacio (y vuelve a empezar)
	var ty0 := inner.position.y + 2
	var lines: Array = d._wrap(str(atk.get("text", "")), inner.size.x - 7)
	var top := ty0 + 13
	var off := _atk_scroll_offset(lines.size())
	var seq: Array = lines
	if lines.size() > 2:
		seq = lines + [""] + lines
	for i in seq.size():
		var ly: float = top + i * 12 - off
		if ly > top - 12 and ly < top + 24:
			d._text(Vector2(inner.position.x + 3, floor(ly)), seq[i], d.C_TEXT)
	if lines.size() > 2:
		# Lo que se sale de la ventana se tapa: arriba con el fondo de la tarjeta (debajo
		# del nombre) y abajo con el marco, para que el texto entre justo por el borde.
		_atk_card_bg(inner, tc, 0, int(top - inner.position.y) - 1)
		var below := Rect2(r.position.x, inner.end.y, r.size.x, d.H - inner.end.y + 16)
		d.draw_rect(below, d.C_INK)
		d.draw_rect(Rect2(r.position.x + 1, inner.end.y, r.size.x - 2, r.end.y - 1 - inner.end.y), tc.darkened(0.3))
		d.draw_rect(Rect2(r.position.x, r.end.y, r.size.x, box.end.y - 2 - r.end.y), d.C_YELLOW)
		d.draw_rect(Rect2(r.position.x, box.end.y - 2, r.size.x, 1), d.C_YELLOW_D)
	var x := inner.position.x + 3
	var ty := inner.position.y + 2
	for t in atk.get("cost", []):
		d.imagenes._draw_energy_icon(Vector2(x + 5, ty + 5), 10, t)
		x += 11
	# El daño, en la placa roja; antes, qué lo cambia (sin Debilidad, un Poké-Body, el Estadio)
	var dmg: String = str(atk.get("damage_text", ""))
	# Ataques con decisiones: en la lista, "30+" y "UP TO 90" (lo máximo que puede hacer);
	# mientras se responde la pregunta, el daño de la opción marcada
	var var_tag := ""
	var dm := [dmg, var_tag]
	d.game.with_ctx(act.get("ctx", null), func():     # en dobles, con el Activo que ataca
		var variants: Array = d.attack_variants_of(act)
		if not d.atk_prompt.is_empty():
			var v := _variant_info(act, atk)
			if v[1] != "":
				dm[0] = v[1]
		elif variants.size() > 1:
			var dmgs: Array = []
			for i in variants:
				var v2 := _variant_info(d.menu_items[i]["action"], atk)
				if str(v2[1]).is_valid_int():
					dmgs.append(int(v2[1]))
			if dmgs.size() > 1 and dmgs.max() > dmgs.min():
				dm[0] = "%d+" % dmgs.min()
				dm[1] = "UP TO %d" % dmgs.max())
	dmg = dm[0]
	var_tag = dm[1]
	var plate_x := inner.end.x
	if dmg != "":
		var dw: float = d._text_w(dmg)
		plate_x = inner.end.x - dw - 9
		d.draw_rect(Rect2(plate_x, ty - 1, dw + 8, 12), d.C_INK)
		d.draw_rect(Rect2(plate_x + 1, ty, dw + 6, 10), Color("#c03028"))
		d._text(Vector2(plate_x + 4, ty), dmg, d.C_LIGHT)
	var tag_box := [""]
	d.game.with_ctx(act.get("ctx", null), func(): tag_box[0] = _attack_tag(act, atk))
	var tag: String = tag_box[0]
	if var_tag != "":
		tag = var_tag
	if tag != "":
		var arrows := 0
		var tr := Rect2(plate_x - tag.length() * 4 - 6 - arrows, ty + 1, tag.length() * 4 + 3, 9)
		d.draw_rect(tr, d.anim_pokemon.C_BODY if var_tag == "" else Color("#2850c8"))
		d.imagenes._draw_tiny(Vector2(tr.position.x + 2, tr.position.y + 2), tag, Color.WHITE)
		if arrows > 0:
			var cy := tr.position.y + 4.5
			d.draw_colored_polygon(PackedVector2Array([Vector2(tr.position.x - 1, cy - 3), Vector2(tr.position.x - 1, cy + 3), Vector2(tr.position.x - 4, cy)]), d.C_TEXT)
			d.draw_colored_polygon(PackedVector2Array([Vector2(tr.end.x + 1, cy - 3), Vector2(tr.end.x + 1, cy + 3), Vector2(tr.end.x + 4, cy)]), d.C_TEXT)
			tr.position.x -= 4
		plate_x = tr.position.x
	d._text_fit(Vector2(x + 2, ty), str(atk.get("name", "")), d.C_TEXT, plate_x - x - 5)


## El fondo de la tarjeta del ataque (degradé del color del tipo), filas y0..y1 del interior.
func _atk_card_bg(inner: Rect2, tc: Color, y0: int, y1: int) -> void:
	for y in range(maxi(0, y0), mini(int(inner.size.y), y1)):
		var f := absf((y + 0.5) / inner.size.y - 0.6) * 2.0
		var col: Color = Color.WHITE.lerp(tc.lightened(0.2), clampf(0.2 + f * 0.9, 0.0, 1.0))
		if y % 2 == 1:
			col = col.darkened(0.035)
		d.draw_rect(Rect2(inner.position.x, inner.position.y + y, inner.size.x, 1), col)


## Cuánto subió el texto largo del ataque: quieto al principio, sube hasta que se ve el
## último renglón, quieto otra vez y sigue subiendo hasta que el principio vuelve a entrar
## por abajo (el texto está repetido después de un renglón vacío, así no salta).
func _atk_scroll_offset(n: int) -> float:
	if n <= 2:
		return 0.0
	var line := 12.0
	var a := (n - 2) * line                 # hasta ver el último renglón
	var b := 3 * line                        # de ahí hasta volver al principio
	var cycle := ATK_SCROLL_HOLD * 2 + (a + b) / ATK_SCROLL_SPEED
	var t := fmod(Clock.ms() / 1000.0, cycle)
	if t < ATK_SCROLL_HOLD:
		return 0.0
	t -= ATK_SCROLL_HOLD
	if t < a / ATK_SCROLL_SPEED:
		return t * ATK_SCROLL_SPEED
	t -= a / ATK_SCROLL_SPEED
	if t < ATK_SCROLL_HOLD:
		return a
	t -= ATK_SCROLL_HOLD
	return a + t * ATK_SCROLL_SPEED


## Qué cambia el daño de este ataque: "NO X2" (algo le saca la Debilidad al rival), "BODY" (un
## Poké-Body lo reduce o lo evita) o "STADIUM". Vacío si nada.
## [etiqueta "DISCARD 2" (con flechitas al dibujarla), daño que hace con esa cantidad ("" si depende de monedas)]
func _variant_info(act: Dictionary, atk: Dictionary) -> Array:
	if not act.get("opt") is int:
		var dmg_b := ""
		if act.get("opt") is bool:
			# "Si lo hacés, +N de daño" (Electron Crush...): con la opción suma, sin ella no
			var parsed: Dictionary = AttackEffects.parse(d.game.current_player().active.top(), atk)
			for op in parsed["ops"]:
				if op.get("k", "") == "bonus" and op.get("c", "") == "did" and str(atk.get("damage", "")).is_valid_int():
					dmg_b = str(int(atk["damage"]) + (int(op["n"]) if act["opt"] else 0))
		return ["", dmg_b]
	var n: int = int(act.get("opt", 0))
	var v: Dictionary = AttackEffects.parse(d.game.current_player().active.top(), atk)["variable"]
	var mode := str(v.get("mode", ""))
	var word := "DISCARD %d" % n
	match mode:
		"return": word = "RETURN %d" % n
		"self_counters": word = "%d COUNTERS" % n
	var dmg := ""
	if v.has("base") and not mode in ["discard_flips", "discard_all_flips", "hand_discard_draw"]:
		dmg = str(int(v["base"]) + int(v.get("per", 0)) * n)
	return [word, dmg]


## La pregunta de un ataque con decisiones, en el lugar de la lista: "Discard?" Sí/No,
## "How many Energy?" ◀ 2 ▶ /3, o la lista de tipos / cartas para elegir.
func _draw_attack_question(box: Rect2, card: String, atk: Dictionary) -> void:
	var p: Dictionary = d.atk_prompt
	var choices: Array = p.get("choices", [])
	var sel: int = p.get("sel", 0)
	var y0 := box.position.y + 5
	var w := ATK_LIST_W - 24
	var q := _attack_question(card, atk)
	match p.get("kind", ""):
		"picks":
			# Crush and Burn: marcá las Energías a descartar; la última fila ataca
			var marked: Array = p.get("marked", [])
			var per := 0
			var base := 0
			var v: Dictionary = AttackEffects.parse(card, atk)["variable"]
			base = int(v.get("base", 0))
			per = int(v.get("per", 0))
			var word := AttackEffects.variable_word(str(v.get("mode", "")))
			var flips_mode: bool = str(v.get("mode", "")) in ["discard_flips", "discard_all_flips"]
			d._text_fit(Vector2(14, y0), "%s (%d):" % [word.left(1).to_upper() + word.substr(1), marked.size()], Color("#806010"), w + 8)
			var first := clampi(sel - 1, 0, maxi(0, choices.size() - 2))
			for j in range(first, mini(first + 2, choices.size())):
				var yy := y0 + 13 * (j - first + 1)
				d.raton.row(Rect2(10, yy - 1, ATK_LIST_W - 12, 13), func(): d.atk_prompt["sel"] = j)
				if j == sel:
					d._text(Vector2(13, yy), "▶", d.C_TEXT)
				var ch: Dictionary = choices[j]
				if ch.get("go", false):
					var lab := "Attack"
					if marked.size() > 0 and not flips_mode and per > 0:
						lab = "Attack: %d damage" % (base + per * marked.size())
					elif marked.size() == 0:
						lab = "Attack without discarding" if word.begins_with("discard") else "Attack without returning any"
					d._text_fit(Vector2(22, yy), lab, Color("#c03028"), w)
				else:
					var on: bool = ch["pick"] in marked
					d.draw_rect(Rect2(22, yy + 2, 7, 7), d.C_TEXT, false, 1.0)
					if on:
						d.draw_rect(Rect2(24, yy + 4, 3, 3), Color("#c03028"))
					if j == sel:
						d._text_scroll(Vector2(32, yy), ch["label"], d.C_TEXT, w - 10, "menu")
					else:
						d._text_fit(Vector2(32, yy), ch["label"], d.C_TEXT, w - 10)
			if first > 0:
				d._text(Vector2(ATK_LIST_W - 10, box.position.y + 1), "▲", d.C_TEXT)
			if first + 2 < choices.size():
				d._text(Vector2(ATK_LIST_W - 10, box.end.y - 12), "▼", d.C_TEXT)
		"yesno":
			d._text_fit(Vector2(14, y0), q[0], Color("#806010"), w + 8)
			for j in 2:
				var yy := y0 + 13 * (j + 1)
				d.raton.row(Rect2(10, yy - 1, ATK_LIST_W - 12, 13), func(): d.atk_prompt["sel"] = j)
				if j == sel:
					d._text(Vector2(13, yy), "▶", d.C_TEXT)
				d._text(Vector2(22, yy), choices[j]["label"], d.C_TEXT)
		"count":
			d._text_fit(Vector2(14, y0), q[0], Color("#806010"), w + 8)
			d._text_fit(Vector2(14, y0 + 13), q[1], Color("#806010"), w + 8)
			var yy := y0 + 26
			var num: String = choices[sel]["label"]
			var nx := 30.0
			# ◀ y ▶ cambian el número; el número (o el resto) lo confirma
			d.raton.add(Rect2(10, yy - 2, ATK_LIST_W - 12, 14), func(): d.raton.press(KEY_Z))
			d.raton.add(Rect2(nx - 10, yy - 2, 10, 14), func(): d.raton.press(KEY_LEFT))
			d.raton.add(Rect2(nx + d._text_w(num) + 1, yy - 2, 10, 14), func(): d.raton.press(KEY_RIGHT))
			var cy := yy + 6.0
			if sel > 0:
				d.draw_colored_polygon(PackedVector2Array([Vector2(nx - 3, cy - 4), Vector2(nx - 3, cy + 4), Vector2(nx - 7, cy)]), d.C_TEXT)
			d._text(Vector2(nx, yy), num, d.C_TEXT)
			var ex: float = nx + d._text_w(num) + 3
			if sel < choices.size() - 1:
				d.draw_colored_polygon(PackedVector2Array([Vector2(ex, cy - 4), Vector2(ex, cy + 4), Vector2(ex + 4, cy)]), d.C_TEXT)
			d.imagenes._draw_tiny(Vector2(ex + 8, yy + 4), "/" + str(choices[-1]["label"]), Color("#806010"))
		_:
			d._text_fit(Vector2(14, y0), q[0], Color("#806010"), w + 8)
			var first := clampi(sel - 1, 0, maxi(0, choices.size() - 2))
			for j in range(first, mini(first + 2, choices.size())):
				var yy := y0 + 13 * (j - first + 1)
				d.raton.row(Rect2(10, yy - 1, ATK_LIST_W - 12, 13), func(): d.atk_prompt["sel"] = j)
				if j == sel:
					d._text(Vector2(13, yy), "▶", d.C_TEXT)
					d._text_scroll(Vector2(22, yy), choices[j]["label"], d.C_TEXT, w, "menu")
				else:
					d._text_fit(Vector2(22, yy), choices[j]["label"], d.C_TEXT, w)
			if first > 0:
				d._text(Vector2(ATK_LIST_W - 10, box.position.y + 1), "▲", d.C_TEXT)
			if first + 2 < choices.size():
				d._text(Vector2(ATK_LIST_W - 10, box.end.y - 12), "▼", d.C_TEXT)


## Las palabras de la pregunta: del texto del ataque ("You may discard..." → "Discard?").
func _attack_question(card: String, atk: Dictionary) -> Array:
	var kind: String = d.atk_prompt.get("kind", "")
	if kind == "count":
		var v: Dictionary = AttackEffects.parse(card, atk)["variable"]
		match str(v.get("mode", "")):
			"return": return ["How many", "to return?"]
			"self_counters": return ["How many", "counters?"]
		return ["How many", "Energy?"]
	if kind == "yesno":
		var rx := RegEx.new()
		rx.compile("(?i)you may (\\w+)")
		var m := rx.search(str(atk.get("text", "")))
		if m != null and not m.get_string(1).to_lower() in ["have", "use", "choose", "do"]:
			return [m.get_string(1).capitalize() + "?", ""]
		return ["Use effect?", ""]
	var opts: Array = d.atk_prompt.get("choices", []).map(func(c): return c.get("opt"))
	if opts.all(func(o): return o is String and (o in Energy.BASIC_TYPES or o == "")):
		return ["Which type?", ""]
	if opts.all(func(o): return o is String and not CardDB.get_card(o).is_empty()):
		return ["Which card?", ""]
	return ["Which one?", ""]


## "Elegí a quién": el recuadro de abajo con la consigna; el objetivo marcado titila en la mesa
## (la flecha del ataque lo sigue).
func _draw_target_prompt(box: Rect2) -> void:
	d.draw_rect(box, d.C_INK)
	d.draw_rect(box.grow(-1), d.C_FRAME_MID)
	d.draw_rect(box.grow(-2), d.C_PANEL)
	var any_active: bool = d.atk_prompt.get("choices", []).any(func(c): return PlayerState.is_active_slot(int(c["tg"])))
	var y := box.position.y + 5
	d._text(Vector2(8, y), "Choose 1 of your opponent's", d.C_TEXT)
	d._text(Vector2(8, y + 13), "Pokémon." if any_active else "Benched Pokémon.", d.C_TEXT)
	d._text(Vector2(8, y + 28), "◀▶ choose · Z ok · X back", d.C_DIM)
	d.raton.add(box, func(): d.raton.press(KEY_Z))


func _attack_tag(act: Dictionary, atk: Dictionary) -> String:
	if str(atk.get("damage_text", "")) == "":
		return ""
	var me: PlayerState = d.game.current_player()
	if not Abilities.weakness_blocker(d.game, me.active, d.game.other(me).active).is_empty():
		return "NO X2"
	var key := str(act)
	if not _atk_bodies.has(key):
		_atk_bodies[key] = d.game.bodies_for_action(act)
	if _atk_bodies[key].is_empty():
		return ""
	return "STADIUM" if _atk_bodies[key].all(func(h): return h is String) else "BODY"


## Una pregunta en la que se eligen cartas (qué Energía descartar, qué carta tomar...):
## va en la tira de cartitas, como la mano y las búsquedas. Las demás siguen en lista.
func _choice_cards() -> bool:
	if d.mode != "duel" or d.game == null or d.game.phase != "choice" or d.game.pending_choice_kind() != "ask" \
			or d.game.actor() != d.human or d.menu_items.is_empty():
		return false
	var opts: Array = d.game.choice_options()
	for it in d.menu_items:
		var a: Dictionary = it.get("action", {})
		if a.get("t", "") != "choose" or not a.has("i") or int(a["i"]) >= opts.size():
			return false
		var cid := str(opts[int(a["i"])].get("id", ""))
		if cid == "" or CardDB.get_card(cid).is_empty():
			return false
	return true


func _draw_choice_strip() -> void:
	var opts: Array = d.game.choice_options()
	var head: String = d.game.pending_prompt()
	var kr: Rect2 = Rect2(d.W - 4 - (d._text_w(head) + 12), d.BOX_Y - 11, d._text_w(head) + 12, 12)
	d.draw_rect(kr, d.C_INK)
	d.draw_rect(kr.grow(-1), d.C_MINE_BG.darkened(0.1))
	d._text(Vector2(kr.position.x + 6, kr.position.y + 1), head, d.C_TEXT)
	_draw_choice_target(head)
	var box: Rect2 = Rect2(0, d.BOX_Y, d.W, d.H - d.BOX_Y)
	d._frame(box)
	var on := int(Clock.ms() / 300.0) % 2 == 0
	var n: int = d.menu_items.size()
	var top := clampi(d.cursor - HS_TILES + 1, 0, maxi(0, n - HS_TILES))
	for i in range(top, mini(top + HS_TILES, n)):
		var cid := str(opts[int(d.menu_items[i]["action"]["i"])]["id"])
		var cell: Rect2 = Rect2(7 + (i - top) * 28, d.BOX_Y + 5, 26, 26)
		d.raton.row(cell.grow(1), func(): d.cursor = i)
		d.draw_rect(cell, d.C_INK)
		d.draw_rect(cell.grow(-1), Color("#f8f8e8"))
		d.imagenes._draw_card_image(Rect2(cell.position + Vector2(2, 2), Vector2(22, 22)), cid)
		if i == d.cursor:
			d._outline(cell.grow(1), Color("#f85838") if on else Color("#f8d030"))
			d._outline(cell.grow(2), Color(0, 0, 0, 0.4))
	if top > 0:
		d._text(Vector2(1, d.BOX_Y + 12), "◀", d.C_DIM)
	if top + HS_TILES < n:
		d._text(Vector2(d.W - 7, d.BOX_Y + 12), "▶", d.C_DIM)
	var y: float = d.BOX_Y + 34
	var hint := "Z: choose · C: info"
	var hw: float = d._text_w(hint)
	d._text_scroll(Vector2(9, y), str(d.menu_items[d.cursor].get("label", "")), d.C_TEXT, d.W - 30 - hw, "choice_sel")
	d._text(Vector2(d.W - 9 - hw, y), hint, d.C_DIM)
	d.raton.add(Rect2(d.W - 13 - hw, y - 2, hw + 8, 12), func(): d.raton.press(KEY_Z))


## El Pokémon al que se refiere la pregunta ("discard from Mudkip"): se resalta en la mesa
## con el marco amarillo que titila y la flechita, como en la vista de la mesa.
func _draw_choice_target(prompt: String) -> void:
	var best: Array = []
	var best_len := 0
	for pi in 2:
		var pl: PlayerState = d.game.players[pi]
		for sl in pl.slots():
			var m := pl.slot(sl)
			if m == null:
				continue
			var nm := m.display_name()
			if nm.length() > best_len and prompt.contains(nm):
				best = [pi, sl]
				best_len = nm.length()
	if best.is_empty():
		return
	var r: Rect2 = d.anim_pokemon._slot_rect(best[0], best[1])
	if best[1] == -1 and not d._dbl():
		r = d._art_rect(best[0])
	var on := int(Clock.ms() / 300.0) % 2 == 0
	d._outline(r.grow(1), Color("#f8d030") if on else Color("#f85838"))
	d._outline(r.grow(2), Color("#f8d030"))
	var ax := r.get_center().x
	var ay := r.position.y - 6.0 + (1.0 if on else 0.0)
	d.draw_colored_polygon(PackedVector2Array([Vector2(ax - 3, ay), Vector2(ax + 4, ay), Vector2(ax + 0.5, ay + 4)]), Color("#f8d030"))


func _menu_card_id() -> String:
	if d.menu_items.is_empty() or d.cursor >= d.menu_items.size():
		return ""
	var a: Dictionary = d.menu_items[d.cursor].get("action", {})
	var gh: int = int(d.menu_items[d.cursor].get("card_h", -1))      # búsqueda agrupada: la carta que se juega
	if a.is_empty() and gh >= 0:
		var hand0 = d.game.players[d.game.actor()].hand
		return hand0[gh] if gh < hand0.size() else ""
	if a.get("t", "") in ["trainer", "energy", "bench", "evolve"]:
		var hand = d.game.players[d.game.actor()].hand
		if a["h"] < hand.size():
			return hand[a["h"]]
	if a.get("t", "") == "choose" and a.has("i"):
		var opts = d.game.choice_options()
		if a["i"] < opts.size() and str(opts[a["i"]].get("id", "")) != "" and not CardDB.get_card(opts[a["i"]]["id"]).is_empty():
			return opts[a["i"]]["id"]
	return ""
# ===========================================================================
# Registro con turnos en franjas de colores
# ===========================================================================

## Franja (0 o 1) de cada línea del registro, según el número de turno.
func _log_bands() -> Array:
	var bands: Array = []
	bands.resize(d.game.log_lines.size())
	var current := -1
	var rx := RegEx.new()
	rx.compile("^— Turn (\\d+)")
	for i in d.game.log_lines.size():
		var m = rx.search(d.game.log_lines[i])
		if m != null:
			current = int(m.get_string(1)) % 2
		bands[i] = current
	# Líneas antes del primer "Turno" del registro (preparación): la franja opuesta.
	var first := -1
	for b in bands:
		if b != -1:
			first = b
			break
	for i in bands.size():
		if bands[i] == -1:
			bands[i] = 1 - first if first != -1 else 0
		else:
			break
	return bands


func _draw_log_lines(x: float, y: float, width: float, start: int, end: int, line_h: float) -> void:
	var bands := _log_bands()
	for i in range(start, end):
		var ly = y + (i - start) * line_h
		var bc: Color = d.C_BAND[bands[i]]
		if d.show_log and d._ui_tex("fondo") != null and line_h == d.LINE_S:    # sobre la caja crema
			bc = d.C_PAGE_BOX if bands[i] == 0 else Color("#f0e0b0")
		d.draw_rect(Rect2(x - 3, ly - 1, width + 6, line_h), bc)
		d._text_fit(Vector2(x, ly), d.game.log_lines[i].strip_edges(), d.C_TEXT, width)



# ===========================================================================
# Registro (Tab): entra desde la derecha y ocupa el 70% de la pantalla. Cada turno abre
# con una franja "TURN 4 · YOU" (azul) o "TURN 3 · RIVAL" (roja); cada renglón lleva una
# rayita del color de quien juega ese turno; los resultados (los renglones con sangría) van
# en gris, el daño en rojo, las Condiciones Especiales en violeta y los K.O. resaltados.
# ===========================================================================

const LG_W := 168.0
const LG_ROWS := 12
const LG_BLUE := Color("#3868c8")
const LG_RED := Color("#c83830")
const LG_COND := Color("#9848b8")
var _lg_state := ""
var _lg_t0 := 0.0
var _lg_cache_key := ""
var _lg_cache: Array = []
const LG_VERBS := {"attaches": "attach", "draws": "draw", "plays": "play", "puts": "put", "ends": "end",
		"takes": "take", "chooses": "choose", "retreats": "retreat", "shuffles": "shuffle", "discards": "discard",
		"wins": "win", "goes": "go", "searches": "search", "flips": "flip", "evolves": "evolve", "uses": "use",
		"has": "have", "is": "are", "returns": "return", "moves": "move", "looks": "look", "reveals": "reveal",
		"keeps": "keep", "mulligans": "mulligan", "shows": "show", "places": "place", "switches": "switch",
		"attaches,": "attach,", "gets": "get", "can't": "can't", "doesn't": "don't", "loses": "lose", "sends": "send"}


func log_panel_active() -> bool:
	var now := Clock.ms() / 1000.0
	if d.show_log:
		if _lg_state != "open":
			_lg_state = "open"
			_lg_t0 = now
	elif _lg_state == "open":
		_lg_state = "closing"
		_lg_t0 = now
	elif _lg_state == "closing" and now - _lg_t0 >= HS_SLIDE:
		_lg_state = ""
	return _lg_state != ""


## "Player 1" / "Player 2" → "You" / "Rival" (y el verbo sin la s cuando sos vos).
func _lg_people(line: String, rival := "Rival") -> String:
	for pi in 2:
		var me_: bool = pi == d.human
		var who := "Player %d" % (pi + 1)
		line = line.replace(who + "'s", "Your" if me_ else rival + "'s")
		if me_ and line.contains(who + " "):
			var at := line.find(who + " ")
			var rest := line.substr(at + who.length() + 1)
			var sp := rest.find(" ")
			var verb := rest if sp < 0 else rest.left(sp)
			if LG_VERBS.has(verb):
				rest = LG_VERBS[verb] + ("" if sp < 0 else rest.substr(sp))
			line = line.left(at) + "You " + rest
		line = line.replace(who, "You" if me_ else rival)
	return line


## Renglones ya partidos: {"kind": "turn"/"main"/"sub"/"ko", "side": 0 tuyo / 1 rival,
## "segs": [[texto, color]], "x": sangría}. Se recalcula solo cuando cambia el registro.
func _log_rows() -> Array:
	var key := "%d|%d|%s" % [d.game.log_lines.size(), d.human, d.game.log_lines[-1] if not d.game.log_lines.is_empty() else ""]
	if key == _lg_cache_key:
		return _lg_cache
	_lg_cache_key = key
	var rows: Array = []
	var side := 0
	var rt := RegEx.new()
	rt.compile("^— Turn (\\d+): Player (\\d+) —")
	var rw := RegEx.new()
	rw.compile("(\\d+ damage|Asleep|Confused|Paralyzed|Poisoned|Burned)")
	var width := LG_W - 10.0
	for raw in d.game.log_lines:
		var m := rt.search(str(raw))
		if m != null:
			side = 0 if int(m.get_string(2)) - 1 == d.human else 1
			rows.append({"kind": "turn", "side": side, "segs": [["TURN %s · %s" % [m.get_string(1), "YOU" if side == 0 else "RIVAL"], Color.WHITE]], "x": 0.0})
			continue
		var sub: bool = str(raw).begins_with("  ")
		var line := _lg_people(str(raw).strip_edges())
		var kind := "sub" if sub else ("ko" if line.contains("Knocked Out!") else "main")
		var base: Color = d.C_DIM if sub else (Color("#b01810") if kind == "ko" else d.C_TEXT)
		var x0 := 12.0 if sub else 5.0
		# partir en renglones por palabras; los que siguen, con un poco más de sangría
		var words := line.split(" ")
		var cur := ""
		var x := x0
		for w in words:
			var t := (cur + " " + w).strip_edges() if cur != "" else w
			if d._text_w(t) > width - x and cur != "":
				rows.append({"kind": kind, "side": side, "segs": _lg_segs(cur, base, rw), "x": x})
				cur = w
				x = x0 + 6.0
			else:
				cur = t
		rows.append({"kind": kind, "side": side, "segs": _lg_segs(cur, base, rw), "x": x})
	_lg_cache = rows
	return rows


func _lg_segs(t: String, base: Color, rw: RegEx) -> Array:
	var out: Array = []
	var at := 0
	for m in rw.search_all(t):
		if m.get_start() > at:
			out.append([t.substr(at, m.get_start() - at), base])
		var w := m.get_string()
		if w.ends_with("damage"):
			var n := w.get_slice(" ", 0)
			out.append([n, Color("#c82018")])
			out.append([w.substr(n.length()), base])
		else:
			out.append([w, LG_COND])
		at = m.get_end()
	if at < t.length():
		out.append([t.substr(at), base])
	return out


func _draw_log_panel() -> void:
	var t := clampf((Clock.ms() / 1000.0 - _lg_t0) / HS_SLIDE, 0.0, 1.0) if d.animations_on else 1.0
	var e := 1.0 - pow(1.0 - t, 3.0)
	var k := e if _lg_state == "open" else 1.0 - e
	var w := LG_W + 4.0
	var r: Rect2 = Rect2(roundf(d.W - w * k), 0, w, d.H)
	d.draw_rect(Rect2(r.position - Vector2(2, 0), Vector2(2, d.H)), Color(0, 0, 0, 0.3))
	_vw_bg(r)
	_vw_bezel(r, "right")
	# Placa del título, como "Battle" en la ficha
	var pr: Rect2 = Rect2(r.position.x + 6, 4, d._text_w("Log") * 2 + 14, 20)
	d.draw_rect(pr, Color("#040a28"))
	d._outline(pr, VW_Y1)
	d.pokedex._outline(pr.position + Vector2(6, 1), "Log", Color.WHITE, 2.0)
	var rows := _log_rows()
	var ix := r.position.x + 5.0
	var iw := w - 16.0
	var bottom: float = d.H - 18.0
	# desde el final hacia arriba, lo que entra
	var end := rows.size() - clampi(d.log_scroll, 0, maxi(0, rows.size() - 1))
	var start := end
	var used := 0.0
	while start > 0:
		var hh: float = 15.0 if rows[start - 1]["kind"] == "turn" else 11.0
		if used + hh > bottom - 28.0:
			break
		used += hh
		start -= 1
	if start > 0:
		d.pokedex._outline(Vector2(r.end.x - 18, 8), "▲", VW_DM)
	var y := 28.0
	for i in range(start, end):
		var row: Dictionary = rows[i]
		var col: Color = VW_BLUE if row["side"] == 0 else VW_RED
		if row["kind"] == "turn":
			var tt: String = row["segs"][0][0]
			_vw_head(Rect2(ix, y, iw, 13), col, tt.replace("RIVAL", "FOE"))
			y += 15
			continue
		d.draw_rect(Rect2(ix, y + 1, 2, 10), col.lightened(0.3 if row["kind"] != "sub" else 0.0))
		if row["kind"] == "ko":
			d.draw_rect(Rect2(ix + 2, y + 1, iw - 2, 10), Color("#60142a"))
		var x: float = ix + row["x"]
		for sg in row["segs"]:
			var c: Color = sg[1]
			if c == d.C_TEXT:
				c = VW_TX
			elif c == d.C_DIM:
				c = VW_DM
			elif c == Color("#b01810"):
				c = Color("#ff968c")
			elif c == Color("#c82018"):
				c = Color("#ff6050")
			elif c == LG_COND:
				c = Color("#c896f8")
			d.pokedex._outline(Vector2(x, y), sg[0], c)
			x += d._text_w(sg[0])
		y += 11
	_vw_strip(r, "▲▼ scroll · Tab close")


func _draw_full_log() -> void:
	var styled = d._ui_tex("fondo") != null
	d._page(Rect2(Vector2.ZERO, Vector2(d.W, d.H)), Rect2(4, 14, d.W - 8, d.H - 30))
	var n = d.game.log_lines.size()
	var end = n - d.log_scroll
	var start = maxi(0, end - d.LOG_LINES_FULL)
	if styled:
		d._tab(Vector2(6, 3), 70, "LOG")
	else:
		d._text(Vector2(10, 5), "LOG", d.C_DIM)
	_draw_log_lines(10, 17, d.W - 20, start, end, d.LINE_S)
	d._page_hint(Vector2(d.W - 122, d.H - 14), "▲▼ scroll · Tab close")
# ===========================================================================
# Visor de la mano (tecla M)
# ===========================================================================

const HAND_ROWS := 10

## Filas del visor: [id, cantidad]. La mano va carta por carta; el descarte se agrupa
## (Fire Energy ×3) y muestra primero lo último que se descartó.
func _pile_rows() -> Array:
	var rows: Array = []
	if d.pile_view == "hand":
		for id in d.game.players[d.human].hand:
			rows.append([id, 1])
		return rows
	var pile: Array[String] = d.game.players[d.human if d.pile_side == 0 else 1 - d.human].discard
	var index := {}
	for i in range(pile.size() - 1, -1, -1):
		var id: String = pile[i]
		if index.has(id):
			rows[index[id]][1] += 1
		else:
			index[id] = rows.size()
			rows.append([id, 1])
	return rows


func _hand_input(k: int, accept: bool, back: bool) -> void:
	if d.pile_view == "hand":
		_hand_strip_input(k, accept, back)
		return
	var rows := _pile_rows()
	if k == KEY_UP:
		d.hand_cursor = maxi(0, d.hand_cursor - 1)
	elif k == KEY_DOWN:
		d.hand_cursor = mini(rows.size() - 1, d.hand_cursor + 1)
	elif k in [KEY_LEFT, KEY_RIGHT] and d.pile_view == "discard":
		d.pile_side = 1 - d.pile_side
		d.hand_cursor = 0
	elif k == KEY_M and d.pile_view != "hand":
		d.pile_view = "hand"
		d.hand_cursor = 0
	elif k == KEY_D and d.pile_view != "discard":
		d.pile_view = "discard"
		d.pile_side = 0
		d.hand_cursor = 0
	elif (accept or k == KEY_C) and not rows.is_empty():
		var entries: Array = []
		for r in rows:
			var rid: String = r[0]
			entries.append(func(): return d.fichas._card_lines(rid, null))
		d.fichas._open_info(entries, d.hand_cursor, func(j: int): d.hand_cursor = j)
	elif back or k == KEY_M or k == KEY_D:
		d.pile_view = ""


func _draw_hand() -> void:
	var rows := _pile_rows()
	var styled = d._ui_tex("fondo") != null
	var mine = d.pile_view == "hand" or d.pile_side == 0
	var bg = d.C_MINE_BG if mine else d.C_OPP_BG
	var total := 0
	for row in rows:
		total += row[1]
	var head = "YOUR HAND (%d)" % total if d.pile_view == "hand" \
			else (("YOUR DISCARD (%d)" if mine else "OPPONENT'S DISCARD (%d)") % total)
	var right = "Opponent: %d cards" % d.game.players[1 - d.human].hand.size() if d.pile_view == "hand" else "◀▶ switch"
	if styled:
		d._page(Rect2(Vector2.ZERO, Vector2(d.W, d.H)), Rect2(4, 15, d.W - 8, d.H - 19))
		d._tab(Vector2(6, 3), d._text_w(head) + 26, head)
		d._text(Vector2(d.W - 8 - d._text_w(right), 3), right, Color.WHITE)
		bg = Color("#f8d8a8") if mine else Color("#f8c8c0")     # fila elegida, sobre la caja crema
	else:
		d._frame(Rect2(Vector2.ZERO, Vector2(d.W, d.H)))
		d.draw_rect(Rect2(5, 5, d.W - 10, d.TEXT_H + 3), bg.darkened(0.12))
		d._text(Vector2(10, 6), head, d.C_TEXT)
		d._text(Vector2(d.W - 8 - d._text_w(right) - 2, 6), right, d.C_TEXT)
	if rows.is_empty():
		d._text(Vector2(14, 26), "No cards." if d.pile_view == "discard" else "You have no cards in your hand.", d.C_TEXT)
	d.hand_cursor = clampi(d.hand_cursor, 0, maxi(0, rows.size() - 1))
	var top = clampi(d.hand_cursor - HAND_ROWS + 1, 0, maxi(0, rows.size() - HAND_ROWS))
	d.raton.modal()
	if d.pile_view == "discard":
		d.raton.add(Rect2(d.W - 70, 0, 70, 14), func(): d.raton.press(KEY_RIGHT))     # ◀▶ cambia de descarte
	for i in range(top, mini(top + HAND_ROWS, rows.size())):
		var id: String = rows[i][0]
		var y = 22 + (i - top) * d.LINE_S
		d.raton.row(Rect2(6, y - 1, 154, d.LINE_S), func(): d.hand_cursor = i)
		d._stripe(Rect2(6, y - 1, 154, d.LINE_S), i)
		if i == d.hand_cursor:
			d.draw_rect(Rect2(6, y - 1, 154, d.LINE_S), bg)
			d._text(Vector2(10, y), "▶", d.C_TEXT)
		var chip = _card_chip_color(id)
		d.draw_rect(Rect2(19, y + 1, 7, 7), d.C_INK)
		d.draw_rect(Rect2(20, y + 2, 5, 5), chip)
		var label = CardDB.card_name(id) + (" ×%d" % rows[i][1] if rows[i][1] > 1 else "")
		if i == d.hand_cursor:
			d._text_scroll(Vector2(30, y), label, d.C_TEXT, 126, "hand_sel")
		else:
			d._text_fit(Vector2(30, y), label, d.C_TEXT, 126)
	# Imagen de la carta seleccionada, a la derecha
	if not rows.is_empty():
		var sel: String = rows[d.hand_cursor][0]
		var ir = Rect2(180, 22, d.INFO_IMG, d.INFO_IMG)
		d.draw_rect(Rect2(ir.position + Vector2(2, 2), ir.size), Color(0, 0, 0, 0.25))
		d.imagenes._draw_card_image(ir, sel)
		d._text_fit(Vector2(164, 66), _card_kind(sel), d.C_TEXT, 70)
		var sub := ""
		if CardDB.is_pokemon(sel):
			sub = "HP %d · %s" % [CardDB.hp(sel), "/".join(CardDB.types(sel).map(func(t): return d.TYPE_ES.get(t, t)))]
		elif CardDB.is_basic_energy(sel):
			sub = CardDB.basic_energy_type(sel)
		d._text_fit(Vector2(164, 77), sub, d.C_TEXT, 70)
		d._text_fit(Vector2(164, 88), sel, d.C_DIM, 70)
		# En tu turno: por qué esta carta no se puede jugar ahora (LV.X en la Banca, Partidario repetido...)
		if d.pile_view == "hand" and d.mode == "duel" and d.game.actor() == d.human:
			var why = d.game.why_unplayable(d.game.players[d.human], sel)
			if why != "":
				var wl = d._wrap(why, 72)
				for k in mini(wl.size(), 4):
					d._text(Vector2(164, 100 + k * 10), str(wl[k]), Color("#c03028"))
	if rows.size() > HAND_ROWS:
		d._text(Vector2(152, 22), "▲" if top > 0 else "", d.C_DIM)
		d._text(Vector2(152, 22 + (HAND_ROWS - 1) * d.LINE_S), "▼" if top + HAND_ROWS < rows.size() else "", d.C_DIM)
	var keys = "Z/C view card · M hand · D discard · X close"
	d._text_fit(Vector2(10, d.H - 15), keys, d.C_DIM, d.W - 20)
	d.raton.add(Rect2(0, d.H - 17, d.W, 17), func(): d.raton.press(KEY_X))      # la ayuda de abajo: cerrar


# ===========================================================================
# La mano (M): una tira de cartitas abajo, sobre la mesa, y a la derecha una pestaña con la
# carta marcada (su imagen, qué es, sus ataques o por qué no se puede jugar ahora). Las dos
# entran deslizándose y salen igual; al cambiar de carta la pestaña nueva entra encima.
# ===========================================================================

const HS_PANEL_W := 108.0       # 45% de la pantalla
const HS_SLIDE := 0.22
const HS_TILES := 8
var _hs_state := ""              # "" | "open" | "closing"
var _hs_t0 := 0.0
var _hs_prev := -1               # carta que estaba marcada (para la pestaña que entra encima)
var _hs_prev_id := ""
var _hs_change_t := -1000.0
var _hs_last_id := ""


## Llamar en cada cuadro: actualiza si la tira se está abriendo o cerrando.
func hand_strip_active() -> bool:
	var now := Clock.ms() / 1000.0
	if d.pile_view == "hand":
		if _hs_state != "open":
			_hs_state = "open"
			_hs_t0 = now
			_hs_change_t = -1000.0
	elif _hs_state == "open":
		_hs_state = "closing"
		_hs_t0 = now
	elif _hs_state == "closing" and now - _hs_t0 >= HS_SLIDE:
		_hs_state = ""
	return _hs_state != ""


func _hs_k() -> float:
	if not d.animations_on:
		return 1.0 if _hs_state == "open" else 0.0
	var t := clampf((Clock.ms() / 1000.0 - _hs_t0) / HS_SLIDE, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - t, 3.0)
	return e if _hs_state == "open" else 1.0 - e


func _hand_strip_input(k: int, accept: bool, back: bool) -> void:
	var hand: Array = d.game.players[d.human].hand
	if k in [KEY_LEFT, KEY_UP]:
		d.hand_cursor = maxi(0, d.hand_cursor - 1)
	elif k in [KEY_RIGHT, KEY_DOWN]:
		d.hand_cursor = mini(hand.size() - 1, d.hand_cursor + 1)
	elif k == KEY_D:
		d.pile_view = "discard"
		d.pile_side = 0
		d.hand_cursor = 0
	elif accept and not hand.is_empty() and _hs_play(hand[d.hand_cursor]):
		return
	elif (accept or k == KEY_C) and not hand.is_empty():
		var entries: Array = []
		for hid in hand:
			var rid: String = hid
			entries.append(func(): return d.fichas._card_lines(rid, null))
		d.fichas._open_info(entries, d.hand_cursor, func(j: int): d.hand_cursor = j)
	elif back or k == KEY_M:
		d.pile_view = ""


## Z sobre una carta que se puede jugar: cierra la mano y abre la lista del menú con esa
## carta marcada (ahí se elige a qué Pokémon va, como siempre).
func _hs_play(id: String) -> bool:
	if d.mode != "duel" or d.game.actor() != d.human or d.game.phase != "main" or not d.prize_anim.is_empty():
		return false
	var me: PlayerState = d.game.players[d.human]
	var cat := ""
	for a in d.game.legal_actions():
		if a.has("h") and int(a["h"]) < me.hand.size() and me.hand[int(a["h"])] == id and d.CATEGORY.has(a["t"]):
			cat = d.CATEGORY[a["t"]]
			break
	if cat == "":
		return false
	d.pile_view = ""
	d.menu_level = "list"
	d.category = cat
	d._rebuild_menu()
	for i in d.menu_items.size():
		var acts: Array = [d.menu_items[i].get("action", {})]
		if d.menu_items[i].has("deck_group"):
			acts = d.menu_items[i]["deck_group"].values()       # Entrenadores que buscan en el mazo
		if acts.any(func(act): return act.has("h") and int(act["h"]) < me.hand.size() and me.hand[int(act["h"])] == id):
			d.cursor = i
			d.scroll = maxi(0, i - d.MENU_LINES + 1)
			break
	return true


func _draw_hand_strip() -> void:
	var me: PlayerState = d.game.players[d.human]
	var hand: Array = me.hand
	var k := _hs_k()
	d.hand_cursor = clampi(d.hand_cursor, 0, maxi(0, hand.size() - 1))
	var sel: String = hand[d.hand_cursor] if not hand.is_empty() else ""
	# La pestaña de la derecha: entra desde el borde; al cambiar de carta la nueva entra encima
	var now := Clock.ms() / 1000.0
	if sel != _hs_last_id:
		if _hs_last_id != "" and _hs_state == "open" and k >= 1.0:
			_hs_prev_id = _hs_last_id
			_hs_change_t = now
		_hs_last_id = sel
	var px: float = d.W - (HS_PANEL_W + 4.0) * k      # 4 px antes del borde (ahí tapa el marco)
	if sel != "":
		var ck := clampf((now - _hs_change_t) / HS_SLIDE, 0.0, 1.0) if d.animations_on else 1.0
		if ck < 1.0 and _hs_prev_id != "" and me.hand.has(_hs_prev_id):
			_draw_hand_panel(_hs_prev_id, px)
			_draw_hand_panel(sel, px + HS_PANEL_W * pow(1.0 - ck, 3.0))
		else:
			_draw_hand_panel(sel, px)
	# La tira, desde abajo
	var dy: float = roundf((d.H - d.BOX_Y + 14) * (1.0 - k))
	d._base_off = Vector2(0, dy)
	d._reset_xf()
	_draw_hand_tiles(hand, sel)
	d._base_off = Vector2.ZERO
	d.draw_set_transform(Vector2.ZERO)


func _draw_hand_tiles(hand: Array, sel: String) -> void:
	var me: PlayerState = d.game.players[d.human]
	var head := "Your hand (%d)" % hand.size()
	var kr: Rect2 = Rect2(4, d.BOX_Y - 11, d._text_w(head) + 12, 12)
	d.raton.modal()
	d.draw_rect(kr, d.C_INK)
	d.draw_rect(kr.grow(-1), d.C_MINE_BG.darkened(0.1))
	d._text(Vector2(kr.position.x + 6, kr.position.y + 1), head, d.C_TEXT)
	var box: Rect2 = Rect2(0, d.BOX_Y, d.W, d.H - d.BOX_Y)
	d._frame(box)
	var on := int(Clock.ms() / 300.0) % 2 == 0
	var mine_turn: bool = d.mode == "duel" and d.game.actor() == d.human and d.game.phase == "main"
	var top := clampi(d.hand_cursor - HS_TILES + 1, 0, maxi(0, hand.size() - HS_TILES))
	for i in range(top, mini(top + HS_TILES, hand.size())):
		var id: String = hand[i]
		var cell: Rect2 = Rect2(7 + (i - top) * 28, d.BOX_Y + 5, 26, 26)
		d.raton.row(cell.grow(1), func(): d.hand_cursor = i)
		d.draw_rect(cell, d.C_INK)
		d.draw_rect(cell.grow(-1), Color("#f8f8e8"))
		d.imagenes._draw_card_image(Rect2(cell.position + Vector2(2, 2), Vector2(22, 22)), id)
		if mine_turn and d.game.why_unplayable(me, id) != "":
			d.draw_rect(cell.grow(-1), Color(0.1, 0.1, 0.15, 0.45))      # no se puede jugar ahora
		if i == d.hand_cursor:
			d._outline(cell.grow(1), Color("#f85838") if on else Color("#f8d030"))
			d._outline(cell.grow(2), Color(0, 0, 0, 0.4))
	if top > 0:
		d._text(Vector2(1, d.BOX_Y + 12), "◀", d.C_DIM)
		d.raton.add(Rect2(0, d.BOX_Y + 5, 7, 26), func(): d.raton.press(KEY_LEFT))
	if top + HS_TILES < hand.size():
		d._text(Vector2(d.W - 7, d.BOX_Y + 12), "▶", d.C_DIM)
		d.raton.add(Rect2(d.W - 8, d.BOX_Y + 5, 8, 26), func(): d.raton.press(KEY_RIGHT))
	var y: float = d.BOX_Y + 34
	if hand.is_empty():
		d._text(Vector2(9, y), "You have no cards in your hand.", d.C_TEXT)
		return
	var why: String = d.game.why_unplayable(me, sel) if mine_turn else ""
	var hint := "C: info"
	if mine_turn:
		hint = "Z: play" if why == "" else "C: info"
	var hw: float = d._text_w(hint)
	if why != "":
		d._text_scroll(Vector2(9, y), why, Color("#c03028"), d.W - 30 - hw, "hand_sel")     # por qué no se puede jugar
	else:
		d._text_scroll(Vector2(9, y), CardDB.card_name(sel) + " · " + _card_kind(sel), d.C_TEXT, d.W - 30 - hw, "hand_sel")
	d._text(Vector2(d.W - 9 - hw, y), hint, d.C_DIM)
	d.raton.add(Rect2(d.W - 13 - hw, y - 2, hw + 8, 12), func(): d.raton.press(KEY_Z))


const HS_CLASS_COL := {"Supporter": Color("#d03828"), "Stadium": Color("#3c9848"), "Pokémon Tool": Color("#7048a8"),
		"TM": Color("#a87018"), "Item": Color("#3058b8"), "Fossil": Color("#3058b8")}

# --- Piezas del "Viewer" de la ficha para las pestañas: el pasillo azul que respira, el
# borde dorado (con la columna de peldaños del lado de afuera), cabeceras como "YOUR
# ACTIVE", la franja amarilla de abajo con las teclas y el texto con contorno.
const VW_Y0 := Color("#806000")
const VW_Y1 := Color("#f8d838")
const VW_Y2 := Color("#c09010")
const VW_CY := Color("#40e8f8")
const VW_TX := Color("#edf0ff")
const VW_DM := Color("#8ca4d4")
const VW_BLUE := Color("#2850b0")
const VW_RED := Color("#a4262e")

func _vw_bg(r: Rect2) -> void:
	var vy := r.position.y + r.size.y * 0.52
	var y := r.position.y
	while y < r.end.y:
		var f := clampf(absf(y - vy) / (r.size.y * 0.52), 0.0, 1.0)
		d.draw_rect(Rect2(r.position.x, y, r.size.x, minf(2.0, r.end.y - y)), Color("#050c34").lerp(Color("#0c2470"), f))
		y += 2.0
	var back := Rect2(r.position + r.size * Vector2(0.36, 0.4), r.size * Vector2(0.28, 0.25))
	d.draw_rect(back, Color("#040a28"))
	var i := 0.5 + 0.5 * sin(Clock.ms() / 1000.0 * TAU / 3.2) if d.animations_on else 0.5
	var line := Color("#1c48c8").lerp(Color("#68c8ff"), 0.25 + 0.45 * i)
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var bc := [back.position, Vector2(back.end.x, back.position.y), back.end, Vector2(back.position.x, back.end.y)]
	for k in 4:
		d.draw_line(bc[k], corners[k], line, 1.0)
	for f in [0.25, 0.55, 0.85]:
		var tl: Vector2 = back.position.lerp(r.position, f)
		var br: Vector2 = back.end.lerp(r.end, f)
		d._outline(Rect2(tl, br - tl), Color(line, 0.55 + 0.3 * f))
	d._outline(back, line)


func _vw_bezel(r: Rect2, outer: String) -> void:
	d._outline(r, VW_Y0)
	d._outline(r.grow(-1), VW_Y1)
	d._outline(r.grow(-2), VW_Y2)
	if outer == "":
		return
	var x0 := r.position.x if outer == "left" else r.end.x - 7.0
	d.draw_rect(Rect2(x0, r.position.y, 7, r.size.y), VW_Y1)
	d.draw_rect(Rect2(x0 + (6.0 if outer == "left" else 0.0), r.position.y, 1, r.size.y), VW_Y0)
	var y := r.position.y + 14.0
	while y < r.end.y - 18.0:
		d.draw_rect(Rect2(x0 + 1, y, 5, 1), VW_Y2)
		y += 6.0


func _vw_strip(r: Rect2, hint: String) -> void:
	d.draw_rect(Rect2(r.position.x + 3, r.end.y - 14, r.size.x - 6, 11), VW_Y1)
	d.draw_rect(Rect2(r.position.x + 3, r.end.y - 15, r.size.x - 6, 1), VW_Y0)
	if hint != "":
		d.pokedex._outline(Vector2(r.end.x - 9 - d._text_w(hint), r.end.y - 15), hint, Color.WHITE)


func _vw_head(r: Rect2, col: Color, t: String, right: String = "", right_col: Color = Color.WHITE) -> void:
	d.draw_rect(r, col)
	d._outline(r, Color("#96aadc"))
	var rw: float = d._text_w(right) + 4.0 if right != "" else 0.0
	d._text_fit(r.position + Vector2(4, 2), t.to_upper(), VW_TX, r.size.x - 8 - rw)
	if right != "":
		d.pokedex._outline(Vector2(r.end.x - 3 - d._text_w(right), r.position.y + 2), right, right_col)


func _vw_text(pos: Vector2, t: String, col: Color, width: float) -> void:
	var s := t
	while s.length() > 3 and d._text_w(s) > width:
		s = s.left(-3) + ".."
	d.pokedex._outline(pos, s, col)


## Pestaña de una carta (mano y vista de la mesa) con el estilo del visor.
func _draw_hand_panel(id: String, x0: float, mon: PokemonInPlay = null) -> void:
	if x0 >= d.W or x0 <= -HS_PANEL_W:
		return
	var w := HS_PANEL_W
	var h: float = float(d.BOX_Y)
	var r: Rect2 = Rect2(Vector2(roundf(x0), 0), Vector2(w, h))
	var o := r.position
	var outer := "right" if x0 + w / 2.0 > d.W / 2.0 else "left"
	var ix := o.x + (10.0 if outer == "left" else 5.0)       # adentro del borde
	var iw: float = w - 16.0
	var pk := CardDB.is_pokemon(id)
	var en := CardDB.is_energy(id)
	var col: Color = d.anim_cartas.CARD_TYPE.get(CardDB.types(id)[0] if pk and not CardDB.types(id).is_empty() else "Colorless", Color("#e0d8c8"))
	if en:
		col = d.anim_cartas.CARD_TYPE.get(CardDB.basic_energy_type(id), Color("#e070b8")) if CardDB.is_basic_energy(id) else Color("#e070b8")
	elif not pk:
		col = HS_CLASS_COL.get(_card_kind(id), Color("#787880"))
	d.draw_rect(Rect2(o - Vector2(2, 0), Vector2(2, h)), Color(0, 0, 0, 0.3))
	_vw_bg(r)
	_vw_bezel(r, outer)
	# Cabecera: nombre y PS
	var hs := ("HP%d" % CardDB.hp(id)) if pk else ""
	if mon != null:
		hs = "%d/%d" % [maxi(0, mon.hp_left()), mon.max_hp()]
	_vw_head(Rect2(ix, 5, iw, 13), col.darkened(0.25), CardDB.card_name(id), hs, Color("#ffe860"))
	var y := 21.0
	if mon != null:
		var ratio := clampf(float(mon.hp_left()) / maxf(1.0, mon.max_hp()), 0.0, 1.0)
		var hc: Array = d.HP_COLORS[0 if ratio > 0.5 else (1 if ratio > 0.2 else 2)]
		var br := Rect2(ix, y, iw, 4)
		d.draw_rect(br, d.C_INK)
		d.draw_rect(br.grow(-1), Color("#506858"))
		d.draw_rect(Rect2(br.position + Vector2(1, 1), Vector2(roundf((br.size.x - 2) * ratio), 2)), hc[0])
		y += 6.0
	# Imagen cuadrada a la izquierda; a su lado el número de carta y qué es
	var side := 40.0 if mon != null else 44.0
	var ar: Rect2 = Rect2(ix + 1, y + 1, side, side)
	d._outline(ar.grow(1), VW_CY)
	if en and d.mesa._art_texture(id, int(side), int(side)) == null:     # Energía sin ilustración: el ícono
		d.draw_rect(ar, col.darkened(0.4))
		d.imagenes._draw_energy_icon(ar.get_center(), 26, CardDB.basic_energy_type(id) if CardDB.is_basic_energy(id) else "*")
	else:
		var tex: Texture2D = d.mesa._art_texture(id, int(side), int(side))
		if tex != null:
			d.draw_texture_rect(tex, ar, false)
		else:
			d.imagenes._draw_card_image(ar, id)
	var cx := ar.end.x + 5.0
	var cwid: float = ix + iw - cx
	d.imagenes._draw_tiny(Vector2(cx, ar.position.y + 1), id.to_upper(), VW_DM)
	var ky := ar.position.y + 8.0
	if pk:
		_vw_text(Vector2(cx, ky), _card_kind(id), VW_TX, cwid)
		if CardDB.evolves_from(id) != "":
			_vw_text(Vector2(cx, ky + 10), CardDB.evolves_from(id), VW_DM, cwid)
	elif en:
		_vw_text(Vector2(cx, ky), _card_kind(id), VW_DM, cwid)
	y = ar.end.y + 4
	if not pk and not en:
		# Entrenador: la clase (Supporter, Item, Stadium, Tool...) debajo de la imagen
		_vw_text(Vector2(ix + 1, y), _card_kind(id), col.lightened(0.35), iw)
		y += 11
	var bottom := h - (4.0 if mon != null else 16.0)      # en la mesa las teclas van abajo
	if mon != null:
		d.imagenes._draw_tiny(Vector2(ix, y + 3), "ENERGY", VW_DM)
		var ex := ix + 31.0
		for e in mon.energy:
			if ex > ix + iw - 4:
				break
			d.imagenes._draw_energy_icon(Vector2(ex, y + 5), 7, _energy_icon_type(e))
			ex += 9
		y += 10
	if pk:
		for ab in CardDB.get_card(id).get("abilities", []):
			if y + 10 > bottom:
				break
			var power := str(ab.get("kind", "")).contains("Power")
			var tag := "POWER" if power else "BODY"
			var tw := tag.length() * 4 + 3
			d.draw_rect(Rect2(ix, y + 2, tw, 7), Color("#d03828") if power else Color("#3c9848"))
			d.imagenes._draw_tiny(Vector2(ix + 2, y + 3), tag, Color.WHITE)
			_vw_text(Vector2(ix + tw + 3, y), str(ab.get("name", "")), VW_TX, iw - tw - 3)
			y += 10
		for at in CardDB.get_card(id).get("attacks", []):
			if y + 10 > bottom:
				break
			var x: float = ix + 2
			for e in at.get("cost", []):
				d.imagenes._draw_energy_icon(Vector2(x + 4, y + 6), 7, str(e))
				x += 9
			_vw_text(Vector2(x + 1, y), str(at.get("name", "")), VW_TX, ix + iw - x - 1)
			y += 10
	if mon == null:
		_vw_strip(r, "C: info")


# ===========================================================================
# Descarte (D): tu pila entra desde la izquierda (azul) y la del rival desde la derecha
# (roja); las repetidas van juntas con "×N". ◀▶ cambia de pila, ▲▼ recorre, C la ficha.
# ===========================================================================

const DS_W := 114.0
const DS_ROWS := 6
var _ds_state := ""
var _ds_t0 := 0.0


func discard_lists_active() -> bool:
	var now := Clock.ms() / 1000.0
	if d.pile_view == "discard":
		if _ds_state != "open":
			_ds_state = "open"
			_ds_t0 = now
	elif _ds_state == "open":
		_ds_state = "closing"
		_ds_t0 = now
	elif _ds_state == "closing" and now - _ds_t0 >= HS_SLIDE:
		_ds_state = ""
	return _ds_state != ""


func _ds_rows(side: int) -> Array:
	var pile: Array[String] = d.game.players[d.human if side == 0 else 1 - d.human].discard
	var rows: Array = []
	var index := {}
	for i in range(pile.size() - 1, -1, -1):        # lo último descartado arriba
		var id: String = pile[i]
		if index.has(id):
			rows[index[id]][1] += 1
		else:
			index[id] = rows.size()
			rows.append([id, 1])
	return rows


func _draw_discard_lists() -> void:
	var t := clampf((Clock.ms() / 1000.0 - _ds_t0) / HS_SLIDE, 0.0, 1.0) if d.animations_on else 1.0
	var e := 1.0 - pow(1.0 - t, 3.0)
	var k := e if _ds_state == "open" else 1.0 - e
	d.raton.modal()
	d.draw_rect(Rect2(0, 0, d.W, d.H), Color(0, 0, 0, 0.35 * k))
	# Las dos mitades del visor entran desde los costados y se juntan en el medio
	var half: float = d.W / 2.0
	_draw_discard_list(0, roundf(-half + half * k), VW_BLUE, "Your discard")
	_draw_discard_list(1, roundf(d.W - half * k), VW_RED, "Foe discard")


func _draw_discard_list(side: int, x0: float, col: Color, title: String) -> void:
	var rows := _ds_rows(side)
	var active: bool = d.pile_side == side
	var w: float = d.W / 2.0
	var r := Rect2(x0, 0, w, d.H)
	_vw_bg(r)
	_vw_bezel(r, "left" if side == 0 else "right")
	var ix: float = x0 + (10.0 if side == 0 else 4.0)
	var iw: float = w - 14.0
	var total := 0
	for rr in rows:
		total += rr[1]
	_vw_head(Rect2(ix, 6, iw, 13), col, title, str(total))
	var box: Rect2 = Rect2(ix, 22, iw, d.H - 22 - 19)
	d.draw_rect(box, Color("#020924"))
	d._outline(box, VW_CY)
	if rows.is_empty():
		d.pokedex._outline(box.position + Vector2(5, 4), "Empty.", VW_DM)
	var cur: int = clampi(d.hand_cursor, 0, maxi(0, rows.size() - 1)) if active else -1
	var top := clampi(cur - DS_ROWS + 1, 0, maxi(0, rows.size() - DS_ROWS)) if active else 0
	for j in range(top, mini(top + DS_ROWS, rows.size())):
		var y: float = box.position.y + 3 + (j - top) * 18
		var rr := Rect2(box.position.x + 2, y - 1, box.size.x - 4, 17)
		var jj := j
		d.raton.row(rr, func():
			d.pile_side = side
			d.hand_cursor = jj)
		if j == cur:
			d.draw_rect(rr, Color("#183c8c"))
			d._outline(rr, Color("#fff739"))
		var id: String = rows[j][0]
		d._outline(Rect2(rr.position.x + 1, y, 16, 16), VW_CY)
		d.imagenes._draw_card_image(Rect2(rr.position.x + 2, y + 1, 14, 14), id)
		var n: int = rows[j][1]
		var ns := "×%d" % n
		var nw: float = d._text_w(ns) + 4 if n > 1 else 0.0
		_vw_text(Vector2(rr.position.x + 20, y + 3), CardDB.card_name(id), VW_TX, rr.size.x - 22 - nw)
		if n > 1:
			d.pokedex._outline(Vector2(rr.end.x - 2 - d._text_w(ns), y + 3), ns, VW_DM)
	if top > 0:
		d.pokedex._outline(Vector2(box.end.x - 9, box.position.y - 1), "▲", VW_DM)
	if top + DS_ROWS < rows.size():
		d.pokedex._outline(Vector2(box.end.x - 9, box.end.y - 10), "▼", VW_DM)
	_vw_strip(r, "▲▼ ◀▶ · C: info" if side == 1 else "")


func _card_chip_color(id: String) -> Color:
	if CardDB.is_pokemon(id):
		var t = CardDB.types(id)
		return d.TYPE_COLORS.get(t[0] if not t.is_empty() else "Colorless", d.C_LIGHT)
	if CardDB.is_basic_energy(id):
		return d.TYPE_COLORS.get(CardDB.basic_energy_type(id), d.C_LIGHT)
	if CardDB.is_energy(id):
		return d.TYPE_COLORS["*"]
	return d.C_PANEL_DARK


func _card_kind(id: String) -> String:
	if CardDB.is_pokemon(id):
		var st: String = ["Basic", "Stage 1", "Stage 2"][CardDB.stage(id)]
		return st + (" ex" if CardDB.is_ex(id) else "")
	if CardDB.is_energy(id):
		return ("" if CardDB.is_basic_energy(id) else "Special ") + "Energy"
	if CardDB.is_supporter(id):
		return "Supporter"
	if CardDB.is_stadium(id):
		return "Stadium"
	if CardDB.is_pokemon_tool(id):
		return "Pokémon Tool"
	if CardDB.is_tm(id):
		return "TM"
	if CardDB.is_fossil(id):
		return "Fossil"
	return "Item"


func _menu_title() -> String:
	if d.intro == "call":
		return "Opening coin flip: heads or tails?"
	match d.game.phase:
		"first":
			return "You won the coin flip! Who goes first?"
		"setup":
			if d.game.players[d.human].mull_bonus > 0:
				var om: int = d.game.players[1 - d.human].mulligans
				return "The opponent took %d mulligan%s. Draw extra cards?" % [om, "" if om == 1 else "s"]
			return "Choose your Active Pokémon" if d.game.players[d.human].active == null else "Setup"
		"choice":
			return d.game.pending_prompt()
	return d.category if d.menu_level == "list" else "Turn %d" % d.game.turn_number


# ===========================================================================
# Marca sobre el Pokémon al que apunta la opción del menú
# ===========================================================================
# Así, si hay dos Pokémon con el mismo nombre (Activo y Banca), se ve a cuál
# va la Energía, la evolución, la Poción, etc.

## Pokémon afectados por la opción seleccionada del menú: [[jugador, casilla, rol], ...]
## rol "target" = el que recibe el efecto; "source" = de dónde sale (Energía que se mueve,
## Pokémon que se retira). Así se puede dibujar una flecha de uno a otro.
func _menu_targets() -> Array:
	if d.game == null or d.game.actor() != d.human or d.menu_items.is_empty() or d.cursor >= d.menu_items.size():
		return []
	var item: Dictionary = d.menu_items[d.cursor]
	var vs: Array = item.get("tr_variants", [])
	if vs.size() > 1:
		# La carta se elige después de jugarla: se marcan todos los objetivos posibles, no solo el primero
		var out: Array = []
		for v in vs:
			for tg in _targets_of(v):
				if not out.has(tg):
					out.append(tg)
		return out
	return _targets_of(item.get("action", {}))


func _targets_of(a: Dictionary) -> Array:
	if a.is_empty():
		return []
	var me = d.game.actor()
	var opp = 1 - me
	# Dobles: con "ctx", "el" Activo de cada uno es el segundo
	var c = a.get("ctx", [false, false])
	var my_act = PlayerState.ACTIVE2 if c[me] else -1
	var op_act = PlayerState.ACTIVE2 if c[opp] else -1
	match a["t"]:
		"energy", "evolve":
			return [[me, a["tg"], "target"]]
		"send_out":
			return [[me, a["b"], "source"], [me, PlayerState.ACTIVE2, "target"]]
		"retreat":
			return [[me, my_act, "source"], [me, a["b"], "target"]]
		"choose":
			if a.has("b"):
				return [[me, a["b"], "target"]]
			var opts = d.game.choice_options()
			if a["i"] >= opts.size():
				return []
			var opt: Dictionary = opts[a["i"]]
			var side: int = opp if opt.get("opp", false) else me
			if opt.has("retreat_to"):
				return [[me, -1, "source"], [me, opt["retreat_to"], "target"]]
			if opt.has("s"):
				return [[side, opt["s"], "target"]]
			if opt.has("b"):
				return [[side, opt["b"], "target"]]
		"attack":
			var out: Array = [[me, my_act, "source"]]
			var tg: int = a["tg"]
			if tg == -2 or tg == -1:
				tg = op_act
			elif tg == PlayerState.ACTIVE2 and c[opp]:
				tg = -1                    # "el otro Activo" visto desde el contexto
			out.append([opp, tg, "target"])
			return out
		"trainer", "power":
			var p: Dictionary = a["p"]
			var power: bool = a["t"] == "power"
			var name = CardDB.card_name(d.game.players[me].hand[a["h"]]) if not power else str(a["n"])
			if p.has("fp"):        # Shady Move / Chaos Move: el contador sale de uno y va a otro (de cualquier lado)
				return [[p["fp"], p["fs"], "source"], [p["tp"], p["ts"], "target"]]
			var from_slot: bool = p.has("from") and typeof(p["from"]) == TYPE_INT
			if from_slot and p.has("to"):
				return [[me, p["from"], "source"], [me, p["to"], "target"]]
			if from_slot:
				# Call for Power: hacia el que usa el poder; Metal Juncture: hacia el Activo
				return [[me, p["from"], "source"], [me, a["s"] if name == "Call for Power" else -1, "target"]]
			# Poderes que apuntan al rival; el resto (p. ej. Delta Transport) a lo propio.
			var vs_opp: bool = name == "Energy Removal 2" or (power and name in d.OPP_POWERS)
			if p.has("tg"):
				return [[opp if vs_opp else me, p["tg"], "target"]]
			if p.has("mb"):
				return [[me, p["mb"], "target"]]
			if p.has("b"):
				if name in Trainers.OPP_BENCH:
					return [[opp, op_act, "source"], [opp, p["b"], "target"]]   # Pokémon Reversal: la Banca del rival
				if power:
					return [[opp if vs_opp else me, p["b"], "target"]]          # Dragon Wind
				return [[me, -1, "source"], [me, p["b"], "target"]]   # Switch
			if power:
				return [[me, a["s"], "target"]]
	return []


## Mouse en la mesa: tocar un Pokémon. Si se está eligiendo a quién (el objetivo de un ataque
## o de una carta), lo elige; si no, abre su ficha.
func _mouse_board() -> void:
	if d.game == null or d.paused or d.pile_view != "" or not d.info_lines.is_empty() or d.show_log:
		return
	var prompt_tg: bool = d.atk_prompt.get("stage", "") == "tg"
	# Qué opción del menú apunta a cada Pokémon ("jugador:lugar" -> opción)
	var aims := {}
	if not prompt_tg and d.menu_level == "list" and d.game.actor() == d.human:
		var keep: int = d.cursor
		for i in d.menu_items.size():
			d.cursor = i
			for tg in _menu_targets():
				var key := "%d:%d" % [tg[0], tg[1]]
				if tg[2] == "target" and not aims.has(key):
					aims[key] = i
		d.cursor = keep
	for pl in [1 - d.human, d.human]:
		for slot in d.game.players[pl].slots():
			var r: Rect2 = d.anim_pokemon._slot_rect(pl, slot)
			if r.size == Vector2.ZERO:
				continue
			var plc: int = pl
			var slc: int = slot
			var rects := [r]
			if slot == -1 and not d._dbl():
				rects.append(Rect2(d._info_rect(pl).position, d.INFO_SIZE))     # el recuadro con los PS también
			for rr in rects.slice(1):
				_board_hit(rr, plc, slc, prompt_tg, aims)
			_board_hit(r, plc, slc, prompt_tg, aims)


func _board_hit(r: Rect2, plc: int, slc: int, prompt_tg: bool, aims: Dictionary) -> void:
	if prompt_tg:
		var ch: Array = d.atk_prompt.get("choices", [])
		for j in ch.size():
			if plc != d.human and int(ch[j]["tg"]) == slc:
				var jj := j
				d.raton.row(r, func(): d.atk_prompt["sel"] = jj)
		return
	var key := "%d:%d" % [plc, slc]
	if aims.has(key):
		var it: int = aims[key]
		d.raton.row(r, func(): d.cursor = it)
	elif d.menu_level == "root" or d.game.actor() != d.human:
		d.raton.add(r, func(): _board_open(plc, slc))


## Abre la ficha de un Pokémon de la mesa (como B + Z sobre él).
func _board_open(pl: int, slot: int) -> void:
	var all := _board_slots()
	var cur := 0
	for j in all.size():
		if all[j][0] == pl and all[j][1] == slot:
			cur = j
	var entries: Array = []
	for sl in all:
		var p2: int = sl[0]
		var s2: int = sl[1]
		entries.append(func(): return _board_info(p2, s2))
	d.board_sel = [pl, slot]
	d.fichas._open_info(entries, cur, func(j: int): d.board_sel = all[j])
	d.snd.play("ok")


func _draw_target_highlight() -> void:
	if not d.anim.is_empty() or not d.evo_anim.is_empty() or not d.coin_anim.is_empty() or not d.energy_anim.is_empty() \
			or not d.move_anim.is_empty():
		return
	var list: Array = [[d.board_sel[0], d.board_sel[1], "target"]] if d.board_view else _menu_targets()
	var valid: Array = []
	for tg in list:
		if d.game.players[tg[0]].slot(tg[1]) != null:
			valid.append(tg)
	if valid.is_empty():
		return
	var now := Clock.ms() / 1000.0
	var pulse := 0.5 + 0.5 * sin(now * 7.0)
	var src_rect := Rect2()
	var dst_rect := Rect2()
	for tg in valid:
		var r = d.anim_pokemon._slot_rect(tg[0], tg[1])
		var c: Color = d.C_ACCENT if tg[2] == "target" else d.C_SOURCE
		if tg[2] == "target":
			dst_rect = r
		else:
			src_rect = r
		# Brillo: relleno que late y halo de varias capas
		d.draw_rect(r, Color(c, 0.2 + 0.3 * pulse))
		for g in 3:
			d.draw_rect(r.grow(1 + g), Color(c, (0.9 - g * 0.3) * (0.6 + 0.4 * pulse)), false, 1.0)
		d.draw_rect(r.grow(1), Color(1, 1, 1, 0.5 * pulse), false, 1.0)
		if tg[2] == "target" and valid.size() == 1:
			# Flechita encima (o debajo, para la Banca de arriba)
			var top = r.position.y > 20
			var x = r.get_center().x
			var bounce := 1.5 * sin(now * 7.0)
			var y = (r.position.y - 3 - bounce) if top else (r.end.y + 3 + bounce)
			var dd_ = -1.0 if top else 1.0
			var tri = PackedVector2Array([Vector2(x - 4, y + dd_ * 5), Vector2(x + 4, y + dd_ * 5), Vector2(x, y)])
			d.draw_colored_polygon(tri, d.C_ACCENT)
			d.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), d.C_TEXT, 1.0)
	# Flecha animada de origen a destino (con varios destinos posibles, solo se iluminan)
	var n_dst := valid.filter(func(t): return t[2] == "target").size()
	if src_rect.size != Vector2.ZERO and dst_rect.size != Vector2.ZERO and n_dst == 1:
		# Del centro del origen al borde del destino (así no tapa el nombre)
		var a := src_rect.get_center()
		var b = d.anim_cartas._edge_point(dst_rect, a) + (a - dst_rect.get_center()).normalized()
		var dist = a.distance_to(b)
		if dist > 4.0:
			var dir = (b - a) / dist
			var bulge = Vector2(dir.y, -dir.x) * minf(14.0, dist * 0.3)
			var pts := PackedVector2Array()
			for i in 17:
				var k = i / 16.0
				pts.append(a.lerp(b, k) + bulge * sin(k * PI))
			d.draw_polyline(pts, Color(d.C_TEXT, 0.7), 3.0)
			d.draw_polyline(pts, Color(1, 1, 1, 0.9), 1.0)
			# Puntos que viajan por la curva
			for j in 3:
				var k = fmod(now * 0.9 + j / 3.0, 1.0)
				var p = a.lerp(b, k) + bulge * sin(k * PI)
				d.draw_circle(p, 1.5, d.C_SOURCE.lerp(d.C_ACCENT, k))
			var end := pts[15]
			var tip := pts[16]
			var tdir = (tip - end).normalized()
			var n = Vector2(-tdir.y, tdir.x)
			var head = PackedVector2Array([tip, tip - tdir * 5 + n * 3.0, tip - tdir * 5 - n * 3.0])
			d.draw_colored_polygon(head, d.C_ACCENT)
			d.draw_polyline(PackedVector2Array([head[0], head[1], head[2], head[0]]), d.C_TEXT, 1.0)
# ===========================================================================
# Recorrer la mesa (tecla B): ver en detalle cualquier Pokémon en juego
# ===========================================================================
# ←/→ se mueve entre el Activo y la Banca; ↑/↓ cambia entre tu lado y el del rival.
# Abajo se ve un resumen; Z o C abre la ficha completa. Mientras está abierto, el rival espera.

func _board_input(k: int, accept: bool, back: bool, echo: bool) -> void:
	var player: int = d.board_sel[0]
	var slots: Array = d.game.players[player].slots()
	var i = slots.find(d.board_sel[1])
	match k:
		KEY_LEFT, KEY_RIGHT:
			# Recorrido continuo: tus Pokémon y después los del rival (y vuelta).
			var all: Array = []
			for pl in [d.human, 1 - d.human]:
				for sl in d.game.players[pl].slots():
					all.append([pl, sl])
			if not all.is_empty():
				var cur := 0
				for j in all.size():
					if all[j][0] == player and all[j][1] == d.board_sel[1]:
						cur = j
				d.board_sel = all[(cur + (1 if k == KEY_RIGHT else -1) + all.size()) % all.size()]
		KEY_UP, KEY_DOWN:
			var other: int = 1 - d.human if k == KEY_UP else d.human
			var os: Array = d.game.players[other].slots()
			if not os.is_empty():
				var want: int = d.board_sel[1]
				d.board_sel = [other, want if want in os else os[os.size() - 1]]
	if accept or (k == KEY_C and not echo):
		var all := _board_slots()
		var cur := 0
		for j in all.size():
			if all[j][0] == d.board_sel[0] and all[j][1] == d.board_sel[1]:
				cur = j
		if not all.is_empty():
			var entries: Array = []
			for sl in all:
				var pl: int = sl[0]
				var slot: int = sl[1]
				entries.append(func(): return _board_info(pl, slot))
			d.fichas._open_info(entries, cur, func(j: int): d.board_sel = all[j])
	elif back or (k == KEY_B and not echo):
		d.board_view = false


## Todos los lugares con Pokémon: los tuyos y después los del rival (el orden de ◀▶).
func _board_slots() -> Array:
	var all: Array = []
	for pl in [d.human, 1 - d.human]:
		for sl in d.game.players[pl].slots():
			all.append([pl, sl])
	return all


func _stadium_info() -> Array:
	if d.game.stadium == "":
		return ["(There's no Stadium in play anymore.)"]
	var lines: Array = [{"section": "STADIUM", "bg": d.C_STADIUM_BG}]
	lines.append_array(d.fichas._card_lines(d.game.stadium, null))
	return lines


func _board_info(pl: int, slot: int) -> Array:
	var mon: PokemonInPlay = d.game.players[pl].slot(slot)
	if mon == null:
		return ["(There's no Pokémon here anymore.)"]
	var mine: bool = pl == d.human
	if d.mesa._face_down(mon):
		return [{"section": "FOE " + d.fichas._place_name(slot).to_upper(), "bg": d.C_OPP_BG},
				"Face-down Pokémon. It will be revealed when both players finish the setup."]
	d.info_attach = [pl, slot]
	var lines: Array = [{"section": ("YOUR " if mine else "FOE ") + d.fichas._place_name(slot).to_upper(),
			"bg": d.C_MINE_BG if mine else d.C_OPP_BG}]
	var card = d.fichas._card_lines(mon.top(), mon)
	var bi := -1
	for i in card.size():
		if card[i] is Dictionary and card[i].has("body"):
			bi = i
			break
	if bi >= 0:
		var extra: Array = []
		for r in d.anim_ataques._effect_reasons(d.game.players[pl], mon, slot):
			if str(r[0]).begins_with("est_poder"):     # el Poké-Power va sin ícono, solo el texto
				extra.append({"row": [["text", r[1], d.REASON_COL.get(r[0], d.C_TEXT)]]})
			else:
				extra.append({"row": [["fx", r[0]], ["text", r[1], d.REASON_COL.get(r[0], d.C_TEXT)]]})
		# después del renglón de las Energías unidas ("Energy: ...")
		var at := bi + 1
		for i in range(bi + 1, card.size()):
			if card[i] is String and str(card[i]).begins_with("Energy: "):
				at = i + 1
				break
		for j in extra.size():
			card.insert(at + j, extra[j])
	lines.append_array(card)
	return lines
# ===========================================================================
# Elegir el Premio
# ===========================================================================
# Como en el juego real, los Premios están boca abajo y vos elegís cuál tomar.
# El motor ya apartó una carta al hacer el KO; si elegís otra posición, se
# intercambian (la que estaba en esa posición va a tu mano y la otra vuelve a los
# Premios), así que te llevás exactamente la carta del lugar que elegiste.

const PRIZE_CARD := Vector2(32, 44)


## Cartas boca abajo entre las que se elige: los Premios que quedan más los que se
## están tomando ahora y todavía no se eligieron.
func _prize_pile_size(player: int) -> int:
	var n: int = d.game.players[player].prizes.size()
	for e in d.prize_anim:
		if e["p"] == player and e.get("choose", false):
			n += 1
	return n


func _prize_slot_pos(i: int) -> Vector2:
	# 3 x 2, como las Poké Balls de la barra
	return Vector2(78 + (i % 3) * 42, 32 + (i / 3) * 52)


func _pick_prize(k: int) -> void:
	var pz: Dictionary = d.prize_anim[0]
	var pl: PlayerState = d.game.players[pz["p"]]
	# La elección la hace el motor (así también viaja en el duelo en línea)
	if k > pl.prizes.size() and pz.has("log"):
		# Elegiste otra de las que ya se apartaron (ambas están en tu mano): solo cambia
		# cuál se muestra primero
		var pend = d.prize_anim.filter(func(e): return e["p"] == pz["p"] and e.get("choose", false) and e.has("log"))
		var j = k - pl.prizes.size()
		if j < pend.size():
			var a1: Dictionary = d.game.prize_log[pz["log"]]
			var a2: Dictionary = d.game.prize_log[pend[j]["log"]]
			for key in ["id", "up"]:
				var tmp = a1.get(key)
				a1[key] = a2.get(key)
				a2[key] = tmp
	if d.game.pending_choice_kind() == "prize" and d.game.actor() == pz["p"]:
		d._do({"t": "choose", "k": mini(k, pl.prizes.size())})
		if pz.has("log"):
			pz["id"] = d.game.prize_log[pz["log"]]["id"]
	if pz.get("quick", false):
		d.prize_anim.pop_front()
		d.prize_cursor = 0
		d._rebuild_menu()
		return
	# Las demás vuelven a sus Poké Balls; la elegida sigue como al tomar un Premio
	var pile0 := _prize_pile(pz["p"])
	var back := []
	for j in pile0.size():
		if j != k:
			back.append([_prize_slot_pos(j), pile0[j][0], pile0[j][1], d.anim_cartas.prize_ball_pos(pz["p"], j)])
	pz["back"] = back
	pz["from"] = _prize_slot_pos(k)
	pz["choose"] = false
	pz["t"] = 0.3 / d.PRIZE_TIME
	d.prize_cursor = 0


## Las cartas entre las que se elige, en orden de casilla: [id, boca_arriba].
## Primero los Premios que quedan y después las que el motor ya apartó y faltan elegir.
func _prize_pile(player: int) -> Array:
	var pl: PlayerState = d.game.players[player]
	var all_up: bool = pl.flags.get("prizes_face_up", false)
	var faceup: Array = pl.flags.get("faceup_prizes", [])
	var out: Array = []
	for id in pl.prizes:
		out.append([id, all_up or faceup.has(id)])
	for e in d.prize_anim:
		if e["p"] == player and e.get("choose", false):
			var cur: Dictionary = d.game.prize_log[e["log"]] if e.has("log") else e
			out.append([cur["id"], all_up or cur.get("up", false)])
	return out


## Elegir un Premio: las cartas salen de las Poké Balls de la barra y quedan en la mesa en
## 3 x 2 (como las bolitas); la elegida sube, con borde amarillo y una flechita que se mueve.
func _draw_prize_choice(pz: Dictionary) -> void:
	var ct: float = pz.get("ct", 0.0)
	d.draw_rect(Rect2(0, 0, d.W, d.BOX_Y), Color(0, 0, 0, 0.55 * minf(ct / 0.2, 1.0)))
	var n = _prize_pile_size(pz["p"])
	var pile = _prize_pile(pz["p"])
	d.prize_cursor = clampi(d.prize_cursor, 0, n - 1)
	var now := Clock.ms() / 1000.0
	for i in n:
		var c = _prize_slot_pos(i)
		var u := 1.0 - pow(1.0 - clampf((ct - i * 0.07) / 0.5, 0.0, 1.0), 3.0)
		if u <= 0.0:
			continue
		var ball: Vector2 = d.anim_cartas.prize_ball_pos(pz["p"], i)
		var pos: Vector2 = ball.lerp(c, u)
		var size := Vector2(8, 11).lerp(PRIZE_CARD, u)
		var sel = i == d.prize_cursor and u >= 1.0
		var lift = -3.0 - sin(now * 6.0) if sel else 0.0
		var r = Rect2((pos - size / 2 + Vector2(0, lift)).round(), size.round())
		if u >= 1.0:
			d.raton.row(Rect2(c - PRIZE_CARD / 2 - Vector2(1, 4), PRIZE_CARD + Vector2(2, 5)), func(): d.prize_cursor = i)
		d.draw_rect(Rect2(r.position + Vector2(1, 2), r.size), Color(0, 0, 0, 0.4))
		if i < pile.size() and pile[i][1]:
			d.anim_cartas._draw_card_face(r, pile[i][0])      # boca arriba: se ve qué es
		else:
			d.anim_cartas._draw_card_back(r)
		if sel:
			d._outline(r.grow(1), d.C_ACCENT)
			d._outline(r.grow(2), d.C_INK)
			var ay: float = r.position.y - 9 + roundf(sin(now * 8.0) * 1.5)
			var ax: float = r.get_center().x
			d.draw_colored_polygon(PackedVector2Array([Vector2(ax - 4, ay), Vector2(ax + 4, ay), Vector2(ax, ay + 5)]), d.C_ACCENT)
			d.draw_polyline(PackedVector2Array([Vector2(ax - 4, ay), Vector2(ax + 4, ay), Vector2(ax, ay + 5), Vector2(ax - 4, ay)]), d.C_INK)
# ===========================================================================
# Menú de pausa
# ===========================================================================

func _open_pause() -> void:
	d.titulo.report_msg = ""
	d.paused = true
	d.pause_cursor = 0
	d.pause_view = ""
	d.titulo.win_open()
	d.snd.play("ok")


func _pause_value(i: int) -> String:
	match i:
		1: return d.ANIM_SPEED_NAMES[d.anim_speed]
		2: return d.BATTLE_MODES[d.battle_mode]
		3: return d.SoundScript.LEVEL_NAMES[d.sfx_level]
		4: return d.SoundScript.LEVEL_NAMES[d.music_level]
		5: return d.table_styles[d.table_style][0]
		6: return d.text_frame_name()
	return ""


func _pause_change(i: int, dd_: int) -> void:
	match i:
		1: d.anim_speed = (d.anim_speed + dd_ + d.ANIM_SPEEDS.size()) % d.ANIM_SPEEDS.size()
		2: d.battle_mode = (d.battle_mode + dd_ + d.BATTLE_MODES.size()) % d.BATTLE_MODES.size()
		3, 4:
			if i == 3:
				d.sfx_level = (d.sfx_level + dd_ + 4) % 4
			else:
				d.music_level = (d.music_level + dd_ + 4) % 4
			d.snd.set_levels(d.sfx_level, d.music_level)
		5:
			d.table_style = (d.table_style + dd_ + d.table_styles.size()) % d.table_styles.size()
			d._table_tex = null
		6:
			var nf: int = d.text_frames().size() + 1
			d.text_frame = (d.text_frame + dd_ + nf) % nf
		_:
			return
	d._save_settings()


func _pause_input(k: int, accept: bool, back: bool) -> void:
	if d.pause_view == "controls":
		if accept or back or k == KEY_P:
			d.pause_view = ""
			d.snd.play("back")
		return
	if d.pause_view == "quit":
		if k in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
			d.quit_yes = not d.quit_yes
			d.snd.play("move")
		elif accept:
			if d.quit_yes and d._tutorial_on():
				d.paused = false
				d.tutorial.quit()          # en el tutorial: volver a la lista de lecciones
				d.snd.play("back")
				return
			if d.quit_yes:
				d.paused = false
				if d.net != null:
					d.net.send({"k": "concede"})
				d.game.concede(d.human)
				d.snd.play("back")
			else:
				d.pause_view = ""
				d.snd.play("back")
		elif back:
			d.pause_view = ""
			d.snd.play("back")
		return
	if d.titulo.win_busy():
		return
	match k:
		KEY_UP:
			d.pause_cursor = (d.pause_cursor - 1 + d.PAUSE_ITEMS.size()) % d.PAUSE_ITEMS.size()
			d.snd.play("move")
		KEY_DOWN:
			d.pause_cursor = (d.pause_cursor + 1) % d.PAUSE_ITEMS.size()
			d.snd.play("move")
		KEY_LEFT, KEY_RIGHT:
			_pause_change(d.pause_cursor, 1 if k == KEY_RIGHT else -1)
			d.snd.play("move")
	if accept:
		match d.pause_cursor:
			0:
				d.titulo.win_close(func(): d.paused = false)
				d.snd.play("back")
			7:
				d.pause_view = "controls"
				d.snd.play("ok")
			8:
				d.pause_view = "quit"
				d.quit_yes = false
				d.snd.play("ok")
			9:
				d.titulo.send_report()      # copia el registro de esta partida y abre la página
				d.snd.play("ok")
			_:
				_pause_change(d.pause_cursor, 1)
				d.snd.play("ok")
	elif back or k == KEY_P:
		d.titulo.win_close(func(): d.paused = false)
		d.snd.play("back")


const CONTROLS := [
	["Z", "A", "Accept"], ["X", "B", "Back"], ["Arrows", "D-Pad", "Move"],
	["P", "Start", "Pause"], ["C", "X", "View card"], ["B", "Y", "View table"],
	["M", "L", "Your hand"], ["D", "R", "Discard piles"], ["Tab", "Select", "Log"],
]


const PAUSE_WIN := Rect2(28, 4, 184, 152)


func _draw_pause() -> void:
	if d.pause_view == "controls":
		d.draw_rect(Rect2(0, 0, d.W, d.H), Color(0, 0, 0, 0.5))
		d._page(Rect2(0, 0, d.W, d.H), Rect2(4, 3, d.W - 8, d.H - 19))
		d.raton.modal()
		d.raton.add(Rect2(0, 0, d.W, d.H), func(): d.raton.press(KEY_Z))
		d._text(Vector2(10, 5), "CONTROLS", d.C_DIM)
		d._text(Vector2(100, 5), "Keyboard", d.C_DIM)
		d._text(Vector2(165, 5), "Control", d.C_DIM)
		for i in CONTROLS.size():
			var y = 18 + i * 12
			var row: Array = CONTROLS[i]
			d._text(Vector2(10, y), row[2], d.C_TEXT)
			d._text(Vector2(100, y), row[0], Color("#c03028"))
			d._text(Vector2(165, y), row[1], d.C_FRAME_MID.darkened(0.3))
		d._page_hint(Vector2(10, d.H - 14), "X in the menu also pauses")
		d._page_hint(Vector2(d.W - 10 - d._text_w("Z: back"), d.H - 14), "Z: back")
		return
	d.raton.modal()
	var r: Rect2 = d.titulo.mech_window(PAUSE_WIN, d.titulo.win_k())
	if r.size == Vector2.ZERO:
		return
	d.titulo.win_title(r, "PAUSE")
	for i in d.PAUSE_ITEMS.size():
		var y = r.position.y + 29 + i * 11
		var sel = i == d.pause_cursor
		var rr := Rect2(r.position.x + 16, y - 1, r.size.x - 32, 11)
		if _pause_value(i) != "":
			d.raton.add(rr, func():
				d.pause_cursor = i
				d.raton.press(KEY_LEFT if d.raton._pos.x < r.get_center().x + 10 else KEY_RIGHT), func(): d.pause_cursor = i)
		elif d.pause_view == "":
			d.raton.row(rr, func(): d.pause_cursor = i)
		var plabel: String = d.PAUSE_ITEMS[i] if not (i == 8 and d._tutorial_on()) else "Quit lesson"
		if i == 9 and d.titulo.report_msg != "" and sel:
			plabel = "Report page opened"
		d.titulo.win_row(r, y, plabel, _pause_value(i), sel, Color("#c03028") if i == 8 else d.C_TEXT)
	if d.pause_view == "quit":
		var q := Rect2(30, 124, 180, 36)
		d._frame(q)
		d.raton.modal()
		d.raton.add(Rect2(q.position.x + 18, q.position.y + 15, 50, 13), func():
			d.quit_yes = false
			d.raton.press(KEY_Z))
		d.raton.add(Rect2(q.position.x + 88, q.position.y + 15, 50, 13), func():
			d.quit_yes = true
			d.raton.press(KEY_Z))
		d._text(Vector2(q.position.x + 9, q.position.y + 4), "Leave this lesson?" if d._tutorial_on() else "Concede? You lose this game.", d.C_TEXT)
		d._text(Vector2(q.position.x + 30, q.position.y + 17), "No", d.C_TEXT)
		d._text(Vector2(q.position.x + 100, q.position.y + 17), "Yes", d.C_TEXT)
		d._text(Vector2(q.position.x + (92 if d.quit_yes else 22), q.position.y + 17), "▶", d.C_TEXT)
# ===========================================================================
# Pantalla de resultados
# ===========================================================================

func _results_showing() -> bool:
	return d.mode == "duel" and d.game != null and d.game.phase == "over" and d.anim.is_empty() and d.ko_anim.is_empty() and d.check_anim.is_empty() \
			and d.prize_anim.is_empty() and d.coin_anim.is_empty() and d.evo_anim.is_empty() and d.energy_anim.is_empty() \
			and d.trainer_anim.is_empty() and d.move_anim.is_empty() and d.power_anim.is_empty()


## El final: la mesa queda detrás, oscurecida. El cartel cae al centro con un rebote, después
## se achica y sube, y desde abajo entra la tabla: YOU contra OPPONENT, la carta que más daño
## hizo de cada lado, barras enfrentadas (Premios, KO, daño) con las cifras contando, y abajo
## el motivo, los turnos y el tiempo.
const RS_IN := 1.2           # cuándo empieza a subir el cartel y a entrar la tabla
const RS_PANEL := Rect2(2, 26, 236, 128)
const RS_BLUE := Color("#3868c8")
const RS_RED := Color("#c83830")
const RS_GOLD := Color("#f8d030")
const RS_PAPER := Color("#f8f8f0")


func _draw_results() -> void:
	var t: float = d.results_t
	d.raton.add(Rect2(0, 0, d.W, d.H), func(): d.raton.press(KEY_Z))
	var won = d.game.winner == d.human
	var draw_game: bool = d.game.winner == 2
	if d.duel_end_s < 0.0:
		d.duel_end_s = Clock.ms() / 1000.0
	d.draw_rect(Rect2(0, 0, d.W, d.H), Color(0.04, 0.07, 0.2, 0.68 * minf(t / 0.4, 1.0)))
	if won:
		_draw_confetti()
	# El cartel: cae, rebota y después sube achicándose
	var art = "ganaste" if won else ("empate" if draw_game else "perdiste")
	var tex: Texture2D = d.anim_pokemon._banner_art(art)
	var yb := 60.0
	var sc := 2.0
	if t < 0.5:
		var k := t / 0.5
		var c := 1.7
		var e := 1.0 + (c + 1.0) * pow(k - 1.0, 3.0) + c * pow(k - 1.0, 2.0)
		yb = -20.0 + 80.0 * e
	elif t >= RS_IN:
		var k := 1.0 - pow(1.0 - clampf((t - RS_IN) / 0.35, 0.0, 1.0), 3.0)
		yb = lerpf(60.0, 12.0, k)
		sc = lerpf(2.0, 1.2, k)
	if won and t > 1.6:
		var ph = fmod(t - 1.6, 1.4)
		if ph < 0.25:
			sc *= 1.0 + 0.1 * sin(ph / 0.25 * PI)
	if tex != null:
		var sz := Vector2(tex.get_width(), tex.get_height()) * sc
		d.draw_texture_rect(tex, Rect2((Vector2(d.W / 2.0, yb) - sz / 2.0).round(), sz.round()), false)
	else:
		var title = "YOU WON!" if won else ("DRAW" if draw_game else "YOU LOST")
		d._text_center(yb - 6, title, Color("#c03028") if won else d.C_FRAME_MID.darkened(0.3), true)
	if t >= RS_IN:
		_draw_result_trainers(won)
		_draw_results_panel(t - RS_IN, won)


## El motivo del final, contado desde tu lado (el motor lo escribe desde el del ganador).
func _result_reason(won: bool) -> String:
	var r: String = d.game.win_reason
	match r:
		"Took all of their Prize cards.":
			return "You took all your Prize cards!" if won else "The opponent took all their Prize cards."
		"The opponent has no Pokémon left in play.":
			return r if won else "You have no Pokémon left in play."
		"Time is over: took more Prize cards.":
			return "Time is over: you took more Prize cards." if won else "Time is over: the opponent took more Prize cards."
		"The opponent left the game.":
			return r if won else "You left the game."
	return _lg_people(r, "The opponent")


func _draw_results_panel(t: float, won: bool) -> void:
	var u := 1.0 - pow(1.0 - clampf(t / 0.45, 0.0, 1.0), 3.0)
	var o := Vector2(RS_PANEL.position.x, lerpf(d.H, RS_PANEL.position.y, u)).round()
	var W := RS_PANEL.size.x
	var Hh := RS_PANEL.size.y
	var R := func(x: float, y: float, w: float, h: float) -> Rect2: return Rect2(o + Vector2(x, y), Vector2(w, h))
	d.draw_rect(R.call(0, 0, W, Hh), d.C_INK)
	d.draw_rect(R.call(1, 1, W - 2, Hh - 2), RS_GOLD)
	d.draw_rect(R.call(3, 3, W - 6, Hh - 6), RS_PAPER)
	# Cabecera: YOU (azul) · VS · OPPONENT (rojo)
	d.draw_rect(R.call(3, 3, W / 2.0 - 3, 12), RS_BLUE)
	d.draw_rect(R.call(W / 2.0, 3, W / 2.0 - 3, 12), RS_RED)
	d._text(o + Vector2(8, 3), "YOU", Color.WHITE)
	d._text(o + Vector2(W - 8 - d._text_w("OPPONENT"), 3), "OPPONENT", Color.WHITE)
	d._text(o + Vector2(W / 2.0 - d._text_w("VS") / 2.0, 3), "VS", RS_GOLD)
	var k := clampf((t - 0.4) / 0.8, 0.0, 1.0)     # las cifras cuentan desde cero
	# La carta que más daño hizo de cada lado
	for side in 2:
		var pl = d.human if side == 0 else 1 - d.human
		var cx := 6.0 if side == 0 else W - 50.0
		var cr: Rect2 = R.call(cx, 20, 44, 60)
		var mvp = d.game.mvp(pl)
		if side == 0 and won:
			var gl := 0.25 + 0.1 * sin(d.results_t * 4.0)
			d.draw_circle(cr.get_center(), 34.0, Color(1, 0.88, 0.38, gl * 0.6))
			d.draw_circle(cr.get_center(), 28.0, Color(1, 0.88, 0.38, gl))
		if mvp.is_empty():
			d.anim_cartas._draw_card_back(cr)
			d._text(Vector2(cr.get_center().x - d._text_w("-") / 2.0, cr.end.y + 4), "-", d.C_DIM)
			continue
		d.anim_cartas._draw_card_face(cr, mvp["id"])
		var rb := Rect2(cr.position.x - 2, cr.end.y - 6, 48, 10)
		d.draw_rect(rb, d.C_INK)
		d.draw_rect(rb.grow(-1), RS_GOLD)
		d.imagenes._draw_tiny(Vector2(rb.get_center().x - 5, rb.position.y + 3), "TOP", d.C_INK)
		var dt := "%d dmg" % roundi(float(mvp["dmg"]) * k)
		d._text(Vector2(cr.get_center().x - d._text_w(dt) / 2.0, cr.end.y + 4), dt, Color("#c03028"))
	# Barras enfrentadas: lo tuyo hacia la izquierda, lo del rival hacia la derecha
	var me_i = d.human
	var op_i = 1 - d.human
	var rows := [["Prizes", d.game.prize_log.filter(func(e): return e["p"] == me_i).size(), d.game.prize_log.filter(func(e): return e["p"] == op_i).size()],
			["Knock Outs", d.game.stats[me_i]["kos"], d.game.stats[op_i]["kos"]],
			["Damage", d.game.stats[me_i]["dmg"], d.game.stats[op_i]["dmg"]]]
	var cxm := W / 2.0
	var L := 36.0
	for j in rows.size():
		var y := 20.0 + j * 24.0
		var lab: String = rows[j][0]
		var a := int(rows[j][1])
		var b := int(rows[j][2])
		d._text(o + Vector2(cxm - d._text_w(lab) / 2.0, y), lab, d.C_DIM)
		var mx := float(maxi(maxi(a, b), 1))
		var va := roundi(a * k)
		var vb := roundi(b * k)
		d.draw_rect(R.call(cxm - 2 - L, y + 12, L, 4), Color("#dcdce4"))
		d.draw_rect(R.call(cxm - 2 - L * va / mx, y + 12, L * va / mx, 4), RS_BLUE)
		d.draw_rect(R.call(cxm + 2, y + 12, L, 4), Color("#dcdce4"))
		d.draw_rect(R.call(cxm + 2, y + 12, L * vb / mx, 4), RS_RED)
		var sa := str(va)
		d._text(o + Vector2(cxm - 6 - L - d._text_w(sa), y + 8), sa, RS_BLUE if a >= b else d.C_INK)
		d._text(o + Vector2(cxm + 6 + L, y + 8), str(vb), RS_RED if b > a else d.C_INK)
	# Franja de abajo: el motivo, los turnos y el tiempo, y cómo seguir
	d.draw_rect(R.call(3, Hh - 24, W - 6, 21), Color("#f8e078"))
	d._text_fit(o + Vector2(8, Hh - 25), _result_reason(won), d.C_INK, W - 16)
	var secs := int(maxf(0.0, d.duel_end_s - d.duel_t0_s))
	var info := "%d turns · %d:%02d" % [d.game.turn_number, secs / 60, secs % 60]
	d._text(o + Vector2(8, Hh - 15), info, Color("#786830"))
	var cont = "Z: continue" if d.campaign_rival != "" else "Z: back to title"
	d._text(o + Vector2(W - 8 - d._text_w(cont), Hh - 15), cont, d.C_INK)


## Confeti que cae detrás de todo cuando ganás.
func _draw_confetti() -> void:
	var cols := [Color("#f85838"), Color("#f8d030"), Color("#58a8f8"), Color("#68d058"), Color("#f878c8"), Color.WHITE]
	for i in 72:
		var spd = 22.0 + float(i % 5) * 7.0
		var y = fmod(d.results_t * spd + float(i * 37 % 170), d.H + 12.0) - 8.0
		var x = fmod(float(i * 53) + sin(d.results_t * 2.2 + i) * 6.0, d.W)
		var flip = int(d.results_t * 6.0 + i) % 2 == 0      # gira: a veces se ve de canto
		var sz = Vector2(3, 2) if flip else Vector2(2, 3)
		d.draw_rect(Rect2(Vector2(roundf(x), roundf(y)), sz), cols[i % cols.size()])


## Vos y el rival a los costados del título (los personajes del mapa): el que ganó salta
## de alegría; el que perdió se queda con la cabeza gacha, más oscuro y con una gotita.
## En un empate los dos se quedan quietos.
func _draw_result_trainers(won: bool) -> void:
	if d.campaign == null:
		return
	var draw_game = d.game.winner == 2
	for side in [1]:          # solo el rival: tu personaje no se muestra
		var id = d.rival_sprite
		if id == "":
			continue
		var tex: Texture2D = d.campaign.world._sprite(id)
		if tex == null or tex.get_height() < 128:
			continue
		var winner = not draw_game and (won == (side == 0))
		var feet = Vector2(10 if side == 0 else d.W - 26, 25)      # a los costados del cartel
		var col := 0
		var tint := Color.WHITE
		if winner:
			# Saltitos: sube y baja (parábola) con una pausa entre salto y salto
			var ph = fmod(d.results_t, 0.7)
			if ph < 0.4:
				var k = ph / 0.4
				feet.y -= roundf(4.0 * k * (1.0 - k) * 4.0)
				col = 1 + int(d.results_t / 0.7) % 2      # piernas abiertas en el aire
		elif not draw_game:
			tint = Color(0.62, 0.62, 0.78)
			feet.y += 1
		d.draw_rect(Rect2(feet.x + 4, 25, 8, 2), Color(0, 0, 0, 0.25))     # sombra
		var dst = Rect2(feet + Vector2(0, -29), Vector2(16, 32))
		if not winner and not draw_game:
			# Cabeza gacha: la mitad de arriba se dibuja un píxel más abajo (encima del cuerpo)
			d.draw_texture_rect_region(tex, Rect2(dst.position + Vector2(0, 14), Vector2(16, 18)), Rect2(0, 14, 16, 18), tint)
			d.draw_texture_rect_region(tex, Rect2(dst.position + Vector2(0, 2), Vector2(16, 14)), Rect2(0, 0, 16, 14), tint)
			# Gotita de sudor
			var dp = dst.position + Vector2(13 if side == 0 else 1, 9 + fmod(d.results_t * 3.0, 3.0))
			d.draw_rect(Rect2(dp, Vector2(2, 3)), Color("#88c8f8"))
			d.draw_rect(Rect2(dp + Vector2(0.5, -1), Vector2(1, 1)), Color("#88c8f8"))
		else:
			d.draw_texture_rect_region(tex, dst, Rect2(col * 16, 0, 16, 32), tint)
# ===========================================================================
# Panel de Premios boca arriba (tecla R)
# ===========================================================================
# Cuando un efecto deja Premios boca arriba (Island Hermit, Here Comes Team Rocket!...),
# aparece una "R" junto a los Premios y con R se deslizan dos paneles: a la izquierda los
# Premios que le quedan al rival y a la derecha los tuyos. Los boca abajo se ven de dorso.

const PV_W := 70.0
const PV_H := 107.0
const PV_SLOT := Vector2(27, 26)


func _prize_is_up(pl: PlayerState, id: String) -> bool:
	return pl.flags.get("prizes_face_up", false) or pl.flags.get("faceup_prizes", []).has(id)


func _player_has_up_prizes(pl: PlayerState) -> bool:
	return pl.prizes.any(func(id): return _prize_is_up(pl, id))


func _prizes_revealed() -> bool:
	return d.mode == "duel" and d.game != null and d.game.phase != "over" \
			and d.game.players.any(func(pl): return _player_has_up_prizes(pl))


func _open_prize_view() -> void:
	d.snd.play("ok")
	# El cursor arranca en tu primer Premio boca arriba (o en el del rival)
	var start := [1, 0]
	var found := false
	for row in [1, 0]:
		var pl: PlayerState = d.game.players[d.human if row == 1 else 1 - d.human]
		for i in pl.prizes.size():
			if _prize_is_up(pl, pl.prizes[i]):
				start = [row, i]
				found = true
				break
		if found:
			break
	d.prize_view = {"open": true, "t": 0.0, "row": start[0], "col": start[1]}
	d.show_log = false


## Jugador y número de Premio que marca el cursor (fila 0: el rival; fila 1: vos).
func _prize_view_sel() -> Array:
	var row: int = int(d.prize_view["row"])
	var pl: PlayerState = d.game.players[d.human if row == 1 else 1 - d.human]
	return [pl, clampi(int(d.prize_view["col"]), 0, maxi(0, pl.prizes.size() - 1))]


func _prize_view_input(k: int, accept: bool, close: bool) -> void:
	if close:
		d.snd.play("back")
		d.prize_view["open"] = false
		return
	if k in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		d.snd.play("move")
	match k:
		KEY_LEFT: d.prize_view["col"] = maxi(0, int(_prize_view_sel()[1]) - 1)
		KEY_RIGHT: d.prize_view["col"] = int(_prize_view_sel()[1]) + 1
		KEY_UP: d.prize_view["row"] = 0
		KEY_DOWN: d.prize_view["row"] = 1
	d.prize_view["col"] = _prize_view_sel()[1]
	if accept or k == KEY_C:
		var sel := _prize_view_sel()
		var pl: PlayerState = sel[0]
		var i: int = sel[1]
		if i < pl.prizes.size() and _prize_is_up(pl, pl.prizes[i]):
			d.snd.play("ok")
			var id: String = pl.prizes[i]
			d.fichas._open_info([func(): return d.fichas._card_lines(id, null)], 0)


## La "R" junto a los Premios de quien tenga alguno boca arriba (titila).
func _draw_prize_hint() -> void:
	if not _prizes_revealed() or not d.prize_view.is_empty() or d.mode != "duel":
		return
	if int(Clock.ms() / 400) % 3 == 2:
		return
	for pl in d.game.players:
		if not _player_has_up_prizes(pl):
			continue
		var o = d._counters_pos(pl.index)
		var at = Vector2(o.x + 47, o.y + 2) if o.x < d.W / 2.0 else Vector2(o.x - 10, o.y + 4)
		var r = Rect2(at, Vector2(9, 9))
		d.draw_rect(r, Color("#483810"))
		d.draw_rect(r.grow(-1), d.C_ACCENT)
		_draw_tiny_letter_r(at + Vector2(3, 2))


func _draw_tiny_letter_r(p: Vector2) -> void:
	var g := ["110", "101", "110", "101", "101"]
	for row in 5:
		for col in 3:
			if g[row][col] == "1":
				d.draw_rect(Rect2(p.x + col, p.y + row, 1, 1), Color("#483810"))


## R: los Premios de los dos salen de sus Poké Balls y quedan en dos filas (arriba los del
## rival, abajo los tuyos); los boca arriba se ven con su carta. R otra vez: vuelven.
const PV_CARD := Vector2(30, 41)


func _pv_pos(row: int, n: int, i: int) -> Vector2:
	return Vector2(d.W / 2.0 - (n - 1) * 17.0 + i * 34.0, 33.0 if row == 0 else 89.0)


func _draw_prize_view() -> void:
	if d.prize_view.is_empty():
		return
	d.raton.modal()
	d.raton.add(Rect2(0, 0, d.W, d.H), func(): d.raton.press(KEY_X))      # tocar: cerrar
	var t: float = d.prize_view["t"]
	d.draw_rect(Rect2(0, 0, d.W, d.BOX_Y), Color(0, 0, 0, 0.55 * minf(t * 2.0, 1.0)))
	var now := Clock.ms() / 1000.0
	var sel := _prize_view_sel()
	for row in 2:
		var pl: PlayerState = d.game.players[d.human if row == 1 else 1 - d.human]
		var n := pl.prizes.size()
		for i in n:
			var u := 1.0 - pow(1.0 - clampf((t * 1.4 - i * 0.07) / 0.5, 0.0, 1.0), 3.0)
			if u <= 0.0:
				continue
			var c := _pv_pos(row, n, i)
			var pos: Vector2 = d.anim_cartas.prize_ball_pos(pl.index, i).lerp(c, u)
			var size := Vector2(8, 11).lerp(PV_CARD, u)
			var is_sel: bool = d.prize_view["open"] and u >= 1.0 and sel[0] == pl and sel[1] == i
			var lift := (-3.0 - sin(now * 6.0)) if is_sel else 0.0
			var r := Rect2((pos - size / 2.0 + Vector2(0, lift)).round(), size.round())
			if u >= 1.0:
				var rr := row
				var ii := i
				d.raton.row(Rect2(c - PV_CARD / 2.0, PV_CARD), func(): d.prize_view["row"] = rr; d.prize_view["col"] = ii)
			if _prize_is_up(pl, pl.prizes[i]):
				d.anim_cartas._draw_card_face(r, pl.prizes[i])
			else:
				d.anim_cartas._draw_card_back(r)
			if is_sel:
				d._outline(r.grow(1), d.C_ACCENT)
				d._outline(r.grow(2), d.C_INK)
		if t >= 0.6:
			var lbl := "Opponent's Prizes" if row == 0 else "Your Prizes"
			_pv_pill(Vector2(4, 0 if row == 0 else 56), lbl, Color("#606070") if row == 0 else Color("#3868c8"))


func _pv_pill(pos: Vector2, s: String, bg: Color) -> void:
	var w: float = d._text_w(s) + 10.0
	d.draw_rect(Rect2(pos, Vector2(w, 12)), d.C_INK)
	d.draw_rect(Rect2(pos + Vector2(1, 1), Vector2(w - 2, 10)), bg)
	d._text(pos + Vector2(5, 0), s, Color.WHITE)


func _draw_prize_view_text(x: float, y: float) -> void:
	var sel := _prize_view_sel()
	var pl: PlayerState = sel[0]
	var i: int = sel[1]
	var opp: PlayerState = d.game.players[1 - d.human]
	var me: PlayerState = d.game.players[d.human]
	var up: bool = i < pl.prizes.size() and _prize_is_up(pl, pl.prizes[i])
	if pl.prizes.is_empty():
		d._text(Vector2(x, y), "No Prize cards left.", d.C_DIM)
	elif up:
		var id: String = pl.prizes[i]
		var line := CardDB.card_name(id)
		if CardDB.is_pokemon(id):
			line += " · " + _card_kind(id)
		d._text(Vector2(x, y), line, d.C_TEXT)
		d._text(Vector2(x, y + d.LINE), "Face up (revealed by an effect).", d.C_DIM)
	else:
		d._text(Vector2(x, y), "Face down.", d.C_TEXT)
		d._text(Vector2(x, y + d.LINE), "Opponent: %d left · You: %d left" % [opp.prizes.size(), me.prizes.size()], d.C_DIM)
	var hint := "◀▶▲▼" + (" · C: info" if up else "") + " · R: close"
	d._text(Vector2(d.W - 9 - d._text_w(hint), y + d.LINE * 2), hint, d.C_DIM)


## El ícono que lleva una Energía en el menú: su tipo; las que dan varios tipos (Double
## Rainbow, React, Holon...), el arcoíris; las que solo dan incolora, la incolora.
## Ícono de Poké Ball de una fila de la lista (ui/pokeballs.png, de Rubí/Zafiro: columnas
## de 16x16, cerrada / entreabierta / abierta; abajo las chispitas de 8x8). -1: sin Ball.
## Pokémon: Poké Ball (Básico), Super Ball (Fase 1), Ultra Ball (Fase 2). Entrenadores, con
## el color de su rótulo: Partidario Timer Ball, Estadio Safari Ball, Herramienta Lujo
## Ball, MT Repeat Ball y los demás Objetos Dive Ball.
func _menu_ball(item: Dictionary) -> int:
	var a: Dictionary = item.get("action", {})
	if a.is_empty() and item.has("deck_group") and not item["deck_group"].is_empty():
		a = item["deck_group"].values()[0]       # Entrenador que busca en el mazo (Energy Search...)
	if not (str(a.get("t", "")) in ["bench", "evolve", "trainer"]) or d.game == null:
		return -1
	var hand: Array = d.game.current_player().hand
	var hi := int(a.get("h", -1))
	if hi < 0 or hi >= hand.size():
		return -1
	var id: String = hand[hi]
	if CardDB.is_pokemon(id):
		return clampi(CardDB.stage(id), 0, 2)
	if CardDB.is_supporter(id):
		return 9
	if CardDB.is_stadium(id):
		return 4
	if CardDB.is_pokemon_tool(id):
		return 10
	if CardDB.is_tm(id):
		return 8
	return 6


const BALL_SPARKS := [0, 6, 2, 0, 6, 2]

func _draw_menu_ball(tex: Texture2D, ball: int, i: int, ly: float) -> void:
	var st := 0
	var k := -1.0
	if not d.ball_open.is_empty() and int(d.ball_open["i"]) == i:
		k = (Clock.ms() - float(d.ball_open["t0"])) / 1000.0
		st = 1 if k < 0.08 else 2
	d.draw_texture_rect_region(tex, Rect2(14, ly - 4, 16, 16), Rect2(ball * 16, st * 16, 16, 16))
	if k >= 0.08:
		# Chispitas que salen de la Ball al abrirse
		var t := clampf((k - 0.08) / (d.BALL_OPEN_S - 0.08), 0.0, 1.0)
		var c := Vector2(20, ly + 2)
		for j in 6:
			if t > 0.7 and j % 2 == 1:
				continue
			var ang := -PI / 2.0 + (j - 2.5) * 0.55
			var p := (c + Vector2(cos(ang), sin(ang)) * (3.0 + 14.0 * t) - Vector2(4, 4)).floor()
			d.draw_texture_rect_region(tex, Rect2(p, Vector2(8, 8)), Rect2(BALL_SPARKS[j] * 8, 48, 8, 8))


func _energy_icon_type(card_id: String) -> String:
	if CardDB.is_basic_energy(card_id):
		return CardDB.basic_energy_type(card_id)
	var u: Array = Energy.units_of_card(card_id)[0] if not Energy.units_of_card(card_id).is_empty() else []
	if Energy.ANY in u:
		return "*"
	var kinds := {}
	for t in u:
		kinds[t] = true
	kinds.erase("Colorless")
	if kinds.size() == 1:
		return kinds.keys()[0]
	return "*" if kinds.size() > 1 else "Colorless"
