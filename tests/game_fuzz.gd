extends SceneTree
## Partidas "a lo bruto" contra la máquina, manejadas solo con teclas y clics al azar.
## Avisa si una partida no avanza durante mucho tiempo. Uso:
##   godot --headless --script tests/game_fuzz.gd -- <semilla> <partidas>

const KEYS := [KEY_Z, KEY_Z, KEY_Z, KEY_Z, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN,
		KEY_X, KEY_X, KEY_C, KEY_B, KEY_M, KEY_D, KEY_TAB, KEY_ENTER, KEY_P]
var scene
var rng := RandomNumberGenerator.new()
var hist: Array = []

func _initialize() -> void:
	_run.call_deferred()

func _key(k: int) -> void:
	hist.append(OS.get_keycode_string(k))
	if hist.size() > 40:
		hist.pop_front()
	for pr in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = pr
		scene._unhandled_input(e)

func _click() -> void:
	var p := Vector2(rng.randf_range(0, 240), rng.randf_range(0, 160))
	var right := rng.randf() < 0.15
	hist.append("clic%s(%d,%d)" % ["D" if right else "", p.x, p.y])
	if hist.size() > 40:
		hist.pop_front()
	var mv := InputEventMouseMotion.new()
	mv.position = p
	scene._unhandled_input(mv)
	for pr in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = p
		e.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
		e.pressed = pr
		scene._unhandled_input(e)

func _sig() -> String:
	var g: Game = scene.game
	return "%d|%d|%s|%d|%d" % [g.turn_number, g.log_lines.size(), g.phase, g._choices.size(), g.players[0].hand.size()]

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var seed_v := int(args[0]) if args.size() > 0 else 1
	var games := int(args[1]) if args.size() > 1 else 3
	rng.seed = seed_v
	scene = load("res://scenes/duel.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.set_process(false)
	scene.title_attract = false
	scene.anim_speed = 2
	var names: Array = scene.deck_names()
	var stuck := 0
	var done := 0
	for gi in games:
		scene.my_deck = rng.randi_range(0, names.size() - 1)
		scene.opp_deck = rng.randi_range(0, names.size() - 1)
		scene.doubles_mode = rng.randf() < 0.3
		scene.ai_level = rng.randi_range(1, 5)
		scene._trans = {}
		scene.tutorial.active = false
		scene._start_duel()
		var last := ""
		var still := 0
		var presses := 0
		var result := ""
		for frame in 300000:
			scene._process(1.0 / 30.0)
			if frame % 8 == 0:
				await process_frame          # que se dibuje (el mouse usa lo que se dibujó)
			if scene.mode != "duel":
				result = "terminó (%s)" % scene.game.phase
				break
			if scene.paused and rng.randf() < 0.5:
				_key(KEY_X)                    # no salir por la pausa
			elif frame % 3 == 0:
				if rng.randf() < 0.12:
					_click()
				else:
					_key(KEY_P if false else KEYS[rng.randi_range(0, KEYS.size() - 1)])
				presses += 1
			var sg := _sig()
			if sg == last:
				still += 1
			else:
				still = 0
				last = sg
			if still > 45000:
				result = "TRABADA"
				break
			if scene.game.phase == "over" and still > 3000:
				result = "terminó (over)"
				break
		var g: Game = scene.game
		if result == "":
			result = "sin terminar (límite)"
		print("semilla %d partida %d (%s vs %s%s): %s · turno %d, teclas %d" % [seed_v, gi + 1, names[scene.my_deck], names[scene.opp_deck], ", dobles" if scene.doubles_mode else "", result, g.turn_number, presses])
		if result == "TRABADA":
			stuck += 1
			print("   idle ", scene._board_idle(), " screen '", scene.setup_screen, "' intro '", scene.intro, "' menu ", scene.menu_level, " cat ", scene.category, " items ", scene.menu_items.map(func(x): return x.get("label", "")))
			print("   info ", scene.info_lines.size(), " board ", scene.board_view, " pile '", scene.pile_view, "' log ", scene.show_log, " paused ", scene.paused, " prompt ", str(scene.atk_prompt).left(160))
			print("   anims ", [scene.anim.size(), scene.energy_anim.size(), scene.ko_anim.size(), scene.check_anim.size(), scene.coin_anim.size(), scene.banner.size(), scene.trainer_anim.size(), scene.power_anim.size(), scene.move_anim.size(), scene.prize_anim.size(), scene.deck_anim.size(), scene.evo_anim.size(), scene.vs_anim.size()])
			print("   actor ", g.actor(), " fase ", g.phase, " choices ", str(g._choices).left(400))
			print("   legales: ", g.legal_actions().map(func(a): return g.describe(a)).slice(0, 14))
			print("   registro: ", g.log_lines.slice(-8))
			print("   últimas: ", hist)
		else:
			done += 1
		scene.mode = "title"
		scene.paused = false
		scene._trans = {}
	print("FIN semilla %d: %d partidas, %d trabadas" % [seed_v, games, stuck])
	quit()
