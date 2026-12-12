extends SceneTree
## Tutorial "a lo bruto": solo teclas al azar (con más Z y flechas), como alguien que aprieta
## de todo. Avisa si una lección no avanza durante mucho tiempo. Uso:
##   godot --headless --script tests/tut_fuzz.gd -- <semilla> [lección]

const KEYS := [KEY_Z, KEY_Z, KEY_Z, KEY_Z, KEY_Z, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN,
		KEY_X, KEY_X, KEY_C, KEY_B, KEY_M, KEY_D, KEY_TAB, KEY_ENTER, KEY_A]
var scene
var rng := RandomNumberGenerator.new()
var hist: Array = []

func _initialize() -> void:
	_run.call_deferred()

func _key(k: int) -> void:
	hist.append(OS.get_keycode_string(k))
	if hist.size() > 40:
		hist.pop_front()
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = true
	scene._unhandled_input(e)
	var e2 := InputEventKey.new()
	e2.keycode = k
	e2.physical_keycode = k
	e2.pressed = false
	scene._unhandled_input(e2)

func _sig() -> String:
	var g: Game = scene.game
	var tut = scene.tutorial
	return "%d|%d|%d|%d|%s" % [tut.i, tut.page, g.turn_number if g else -1, g.log_lines.size() if g else -1, g.phase if g else ""]

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var seed_v := int(args[0]) if args.size() > 0 else 1
	rng.seed = seed_v
	scene = load("res://scenes/duel.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.set_process(false)
	scene.title_attract = false
	var tut = scene.tutorial
	var lessons: Array = range(tut.lessons.size()) if args.size() < 2 else [int(args[1])]
	var fails := 0
	for li in lessons:
		tut.done.erase(str(tut.lessons[li].get("id", "")))
		tut.start(li)
		var ok := false
		var last := ""
		var still := 0
		var presses := 0
		for frame in 400000:
			scene._process(1.0 / 30.0)
			if not tut.active or scene.mode != "duel":
				ok = tut.done.has(tut.lessons[li].get("id", ""))
				break
			if frame % 3 == 0 and scene.paused:
				_key(KEY_X)                # la pausa se cierra (salir del tutorial no es un error)
			elif frame % 3 == 0:
				var k: int = KEYS[rng.randi_range(0, KEYS.size() - 1)]
				_key(k)
				presses += 1
			var sg := _sig()
			if sg == last:
				still += 1
			else:
				still = 0
				last = sg
			if still > 60000:
				break
		var g: Game = scene.game
		var st := "ok" if ok else ("SALIÓ (modo %s)" % scene.mode if scene.mode != "duel" else "TRABADA")
		print("semilla %d lección %d (%s): %s · paso %d, turno %d, fase %s, teclas %d" % [seed_v, li + 1, tut.lessons[li].get("id", ""), st, tut.i, g.turn_number if g else -1, g.phase if g else "-", presses])
		if not ok:
			fails += 1
			print("   paso: ", str(tut.step()).left(200))
			print("   talking ", tut.talking(), " started ", tut.started, " idle ", scene._board_idle(), " screen '", scene.setup_screen, "' intro '", scene.intro, "' menu ", scene.menu_level, " cat ", scene.category, " items ", scene.menu_items.map(func(x): return x.get("label", "")))
			print("   info ", scene.info_lines.size(), " board ", scene.board_view, " pile '", scene.pile_view, "' log ", scene.show_log, " paused ", scene.paused, " prompt ", str(scene.atk_prompt).left(120))
			if g:
				print("   actor ", g.actor(), " choices ", str(g._choices).left(300))
				print("   legales: ", g.legal_actions().map(func(a): return g.describe(a)).slice(0, 12))
				print("   permitidas: ", g.legal_actions().filter(func(a): return tut.allows(a)).map(func(a): return g.describe(a)))
				print("   registro: ", g.log_lines.slice(-6))
			print("   últimas teclas: ", hist)
			tut.active = false
		scene.mode = "title"
		scene._trans = {}
	print("FIN semilla %d: %d con problemas" % [seed_v, fails])
	quit()
