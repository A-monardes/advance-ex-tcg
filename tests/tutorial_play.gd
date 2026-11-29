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
			if not tut.started:
				continue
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
		print("lección %d (%s): %s" % [li + 1, tut.lessons[li].get("id", ""), "ok" if ok else "TRABADA en el paso %d" % tut.i])
		if not ok:
			fails += 1
			tut.active = false
		scene.mode = "title"
		scene._trans = {}
	print("tutorial: %d lecciones, %d trabadas" % [tut.lessons.size(), fails])
	quit()
