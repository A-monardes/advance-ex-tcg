extends SceneTree
## Juega cada lección del tutorial de punta a punta como lo haría una persona (Z para los
## diálogos, la jugada que pide Lanette) y avisa si alguna se traba.

func _initialize() -> void:
	_run.call_deferred()


func _key(scene, k: int) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	scene._unhandled_input(e)


func _run() -> void:
	var scene = load("res://scenes/duel.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.set_process(false)
	scene.title_attract = false
	var tut = scene.tutorial
	var fails := 0
	for li in tut.lessons.size():
		tut.start(li)
		var ok := false
		for frame in 30000:
			scene._process(1.0 / 30.0)
			if not tut.active:
				ok = true
				break
			var s: Dictionary = tut.step()
			if scene.setup_screen == "mull" and not tut.talking() and frame % 6 == 0:
				_key(scene, KEY_X)          # cerrar la mano del mulligan del rival
			if not tut.started:
				continue
			var g: Game = scene.game
			if g != null and g.phase == "choice" and g.actor() == scene.human and g.pending_choice_kind() != "prize" \
					and scene._board_idle() and not tut.talking():
				var acts: Array = g.legal_actions()
				if not acts.is_empty():
					scene._do(acts[0])       # elecciones de las cartas: la primera opción
				continue
			if not tut.step().has("do") and frame % 6 == 3:
				if not scene.info_lines.is_empty() or scene.board_view or scene.pile_view != "":
					_key(scene, KEY_X)
				elif scene.show_log:
					_key(scene, KEY_TAB)
			if tut.talking():
				if frame % 4 == 0:
					_key(scene, KEY_Z)
				continue
			if not s.has("do"):
				continue
			var p = s["do"]
			if p is Dictionary and p.get("t", "") == "call":
				if scene.intro == "call":
					scene._opening_call(true)
			elif p is Dictionary and p.get("t", "") == "look":
				# pasos de "mirá": se aprieta la tecla que abre esa pantalla
				if frame % 6 == 0:
					var keys := {"info": KEY_C, "board": KEY_B, "hand": KEY_M, "discard": KEY_D, "log": KEY_TAB}
					if not scene.info_lines.is_empty() or scene.board_view or scene.pile_view != "":
						_key(scene, KEY_X)        # primero se cierra la pantalla anterior
					else:
						_key(scene, keys[str(s.get("done", "info"))])
			elif p is Dictionary and p.get("t", "") == "prize":
				if scene.anim_cartas._prize_showing() and scene.prize_anim[0].get("choose", false):
					scene.paneles._pick_prize(0)
			elif scene.game.actor() == scene.human and scene._board_idle():
				for a in scene.game.legal_actions():
					if tut.allows(a):
						if a["t"] in ["setup_active", "setup_bench", "setup_done"] and scene.setup_screen != "hand":
							break
						scene._do(a)
						break
		var g2: Game = scene.game
		if OS.get_environment("TUT_LOG") != "":
			print("\n".join(g2.log_lines))
		print("lección %d (%s): %s · turno %d, fase %s, PS: %s" % [li + 1, tut.lessons[li].get("id", ""), "ok" if ok else "TRABADA en el paso %d %s" % [tut.i, str(tut.step()).left(90)],
				g2.turn_number, g2.phase, str([g2.players[0].active.display_name() + " " + str(g2.players[0].active.damage) if g2.players[0].active else "-", g2.players[1].active.display_name() + " " + str(g2.players[1].active.damage) if g2.players[1].active else "-"])])
		if not ok:
			print("   screen ", scene.setup_screen, " bonus ", g2.players[0].mull_bonus, " idle ", scene._board_idle(), " intro ", scene.intro, " started ", tut.started, " actor ", g2.actor(), " choices ", str(g2._choices).left(300), " hand ", g2.players[0].hand)
			fails += 1
			tut.active = false
		scene.mode = "title"
		scene._trans = {}
	print("tutorial: %d lecciones, %d trabadas" % [tut.lessons.size(), fails])
	quit()
