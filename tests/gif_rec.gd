extends SceneTree
## Graba cuadros para los GIFs de itch, con el marco de PC (320x224) y el reloj de las
## animaciones avanzando de a un cuadro (30 por segundo). Correr con --fixed-fps 30.
## Uso: godot --path . --fixed-fps 30 -s tests/gif_rec.gd -- <escena> <carpeta> [args...]
var scene: Node2D
var g: Game
var me: PlayerState
var op: PlayerState
var out := ""
var n := 0
var celu := OS.get_environment("CELU") == "1"     # como en el celular: sin marco

func _initialize() -> void:
	Clock.frozen = 100000
	_run.call_deferred()

func E(t: String) -> String:
	for id in CardDB.all_ids():
		if CardDB.is_basic_energy(id) and CardDB.basic_energy_type(id) == t:
			return id
	return ""

func P(id: String, energies: Array = [], dmg := 0) -> PokemonInPlay:
	var p := PokemonInPlay.new(id)
	p.turn_played = 0
	for t in energies:
		p.energy.append(E(t))
	p.damage = dmg
	return p

func tick() -> void:
	Clock.frozen += 33
	await process_frame

func grab() -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if celu:
		img.resize(240, 192, Image.INTERPOLATE_NEAREST)
	else:
		img.resize(320, 224, Image.INTERPOLATE_NEAREST)
	img.save_png(out.path_join("f%04d.png" % n))
	n += 1

func rec(frames: int) -> void:
	for i in frames:
		await tick()
		await grab()

## Graba hasta que la mesa quede quieta `tail` cuadros (o `cap` cuadros).
func rec_until_idle(tail := 20, cap := 900) -> void:
	var still := 0
	var k := 0
	while k < cap and still < tail:
		await tick()
		await grab()
		k += 1
		still = still + 1 if scene._board_idle() else 0

func key(k: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = true
	scene._unhandled_input(ev)

## Elige en el menú como lo haría una persona: la categoría, después la carta de la lista.
func menu_pick(cat: String, pred: Callable) -> void:
	scene.menu_level = "root"
	scene.category = ""
	scene._rebuild_menu()
	for i in scene.menu_items.size():
		if scene.menu_items[i].get("category", "") == cat:
			scene.cursor = i
			scene.snd.play("move")
	await rec(14)
	key(KEY_Z)
	await rec(14)
	var target := -1
	for i in scene.menu_items.size():
		var a: Dictionary = scene.menu_items[i].get("action", {})
		if not a.is_empty() and pred.call(a):
			target = i
			break
	print("menu ", cat, " -> ", target, " de ", scene.menu_items.size())
	while scene.cursor < target:
		key(KEY_DOWN)
		await rec(8)
	await rec(10)
	key(KEY_Z)

func settle() -> void:
	for rep in 4:
		scene.turbo = true
		var i := 0
		while not scene._board_idle() and i < 3000:
			i += 1
			await tick()
		scene.turbo = false
		for k in 30:
			await tick()
		scene.deck_anim = []; scene.banner = {}; scene.coin_anim = {}; scene.prize_anim = []; scene.energy_anim = []
		scene.turn_seen = 999
		scene.deck_seen = g.deck_log.size()
		scene.prize_seen = g.prize_log.size()
		scene.coins_seen = g.coin_log.size()
		scene.vs_seen = {"x": 1}
		scene.peek_cards = []
		scene.peek_label = ""
		if scene.setup_screen == "peek":
			scene.setup_screen = ""
		scene.info_lines = []
		scene.paused = false
		scene.show_log = false

func board(my_active: PokemonInPlay, foe_active: PokemonInPlay, my_bench: Array = [], foe_bench: Array = []) -> void:
	scene = load("res://scenes/duel.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await tick()
	if scene._border == null:
		scene._setup_border()
	if celu:
		scene.touch_ui = true
		scene._apply_border()
	scene._trans = {}
	scene._start_duel()
	scene.intro = ""
	scene.battle_mode = 1
	g = scene.game
	var ai := SimpleAI.new(2, 3)
	var guard := 0
	while g.phase != "main" and guard < 300:
		guard += 1
		g.apply(ai.choose(g))
	guard = 0
	while g.current != scene.human and guard < 300:
		guard += 1
		g.apply(ai.choose(g))
	me = g.players[scene.human]
	op = g.players[1 - scene.human]
	me.active = my_active
	op.active = foe_active
	me.bench.clear()
	for b in my_bench:
		me.bench.append(b)
	op.bench.clear()
	for b in foe_bench:
		op.bench.append(b)
	g.turn_number = maxi(g.turn_number, 5)
	me.turns_taken = maxi(me.turns_taken, 3)
	me.energy_attached = false
	me.supporter_played = false
	me.retreated = false
	me.stadium_played = false
	scene.menu_level = "root"
	scene._rebuild_menu()
	await settle()

func attack(idx := -1) -> void:
	var name := ""
	for a in g.legal_actions():
		if a["t"] == "attack" and (idx < 0 or int(a["a"]) == idx):
			name = str(me.active.attacks()[int(a["a"])]["name"])
			break
	await menu_pick("Attack", func(a): return a["t"] == "attack" and str(me.active.attacks()[int(a["a"])]["name"]) == name)
	# si el ataque pregunta algo (qué tipo, cuántas), la primera opción
	for i in 4:
		await rec(16)
		if scene.atk_prompt.is_empty():
			break
		key(KEY_Z)

func _run() -> void:
	CardDB.load_db()
	var args := OS.get_cmdline_user_args()
	var which: String = args[0]
	out = args[1]
	DirAccess.make_dir_recursive_absolute(out)
	match which:
		"ataque":
			# atacante energías defensor [daño] [índice de ataque] [moneda cara/cruz]
			await board(P(args[2], args[3].split(",")), P(args[4], [], int(args[5]) if args.size() > 5 else 0),
					[P("ex1-27"), P("ex1-73")], [P("ex1-59")])
			if args.size() > 7:
				g.forced_coins = [args[7] == "cara"]
			await rec(10)
			await attack(int(args[6]) if args.size() > 6 else -1)
			await rec_until_idle(25)
		"quieto":
			# la mesa quieta un rato (insignia ex, barra de PS en rojo, cursor)
			await board(P(args[2], ["Fire"], int(args[4]) if args.size() > 4 else 0), P(args[3]), [P("ex1-73")], [])
			scene._rebuild_menu()
			await rec(int(args[5]) if args.size() > 5 else 400)
		"banca":
			# bajar un Básico de la mano a la Banca (con su Poké Ball)
			await board(P(args[2], ["Fire"]), P(args[3]), [P("ex1-73")], [])
			me.hand.push_front(args[4])
			scene._rebuild_menu()
			await rec(10)
			var bid: String = args[4]
			await menu_pick("Pokémon", func(a): return a["t"] == "bench" and me.hand[int(a["h"])] == bid)
			await rec_until_idle(25)
		"retirada":
			await board(P(args[2], ["Fire", "Fire"]), P(args[3]), [P("ex1-73")], [])
			scene._rebuild_menu()
			await rec(10)
			await menu_pick("Retreat", func(a): return a["t"] == "retreat")
			await rec_until_idle(25)
		"confuso":
			await board(P(args[2], ["Fire"]), P(args[3]), [P("ex1-73")], [])
			me.active.rotation = "confused"
			scene._rebuild_menu()
			await rec(150)
		"buscar":
			# Energy Search desde el menú: Poké Ball, se juega la carta y después se mira el mazo
			await board(P(args[2], ["Fire"]), P(args[3]), [], [])
			me.hand.push_front("ex1-90")
			scene.menu_level = "list"
			scene.category = "Trainer"
			scene._rebuild_menu()
			for i in scene.menu_items.size():
				if scene.menu_items[i].has("deck_group"):
					scene.cursor = i
			await rec(15)
			key(KEY_Z)
			var gb := 0
			while gb < 80 and scene.setup_screen != "search":
				gb += 1
				await rec(5)
			print("BUSCAR ", scene.setup_screen, " ", scene.search.get("locked", false))
			await rec(20)
			key(KEY_X)
			await rec(10)
			key(KEY_Z)
			await rec_until_idle(20, 400)
			print("MANO ", me.hand.size(), " FASE ", g.phase)
		"jugar_primero":
			# Switch con dos Pokémon en la Banca: un solo renglón, se juega y después se elige
			await board(P(args[2], ["Fire"]), P(args[3]), [P("ex1-73"), P("ex1-59")], [])
			me.hand.push_front("ex1-92")
			scene._rebuild_menu()
			await rec(10)
			await menu_pick("Trainer", func(a): return a.get("t", "") == "trainer" and me.hand[a.get("h", 0)] == "ex1-92")
			var gg := 0
			while gg < 60 and scene.menu_level != "tr_pick":
				gg += 1
				await rec(5)
			print("TRPICK ", scene.menu_level, " ", scene.menu_items.map(func(i): return i.get("label", "")))
			await rec(25)
			key(KEY_DOWN)
			await rec(15)
			key(KEY_X)
			await rec(10)
			key(KEY_Z)
			await rec_until_idle(20, 400)
		"descartes":
			# Energy Removal 2 jugado desde el menú (la Energía del rival va al descarte) y
			# después Energy Search (del mazo a la mano)
			await board(P(args[2], ["Fire"]), P(args[3], ["Water", "Grass", "Water"]), [P("ex1-73")], [])
			me.hand.push_front("ex1-80")
			me.hand.push_front("ex1-90")
			scene._rebuild_menu()
			await rec(10)
			g.forced_coins = [true]
			await menu_pick("Trainer", func(a): return a.get("t", "") == "trainer" and me.hand[a.get("h", 0)] == "ex1-80")
			var guard := 0
			while guard < 200 and (g.phase == "choice" or not scene._board_idle() or scene.menu_level == "tr_pick" or guard < 3):
				guard += 1
				await rec(10)
				if scene.menu_level == "tr_pick" and scene._board_idle():
					await rec(20)
					key(KEY_DOWN)
					await rec(15)
					key(KEY_Z)
				if g.phase == "choice" and g.actor() == scene.human and scene._board_idle():
					key(KEY_Z)
			await rec(30)
			for a in g.legal_actions():
				if a.get("t", "") == "trainer" and me.hand[a.get("h", 0)] == "ex1-90" and str(a.get("p", {}).get("pick", "")) != "":
					scene._do(a)
					break
			guard = 0
			while guard < 200 and (g.phase == "choice" or not scene._board_idle()):
				guard += 1
				await rec(10)
				if g.phase == "choice" and g.actor() == scene.human and scene._board_idle():
					key(KEY_Z)
			await rec(40)
		"er2":
			# menú de Energy Removal 2 contra un rival con dos tipos de Energía
			await board(P(args[2], ["Fire"]), P(args[3], ["Water", "Grass", "Water"]), [P("ex1-73")], [P("ex1-59", ["Water", "Fire"])])
			me.hand.push_front("ex1-80")
			scene.menu_level = "list"
			scene.category = "Trainer"
			scene._rebuild_menu()
			for it in scene.menu_items:
				print("ITEM ", it.get("label", ""), " ", it.get("action", {}))
			g.forced_coins = [true]
			var act: Dictionary = scene.menu_items[0]["action"]
			g.apply(act)
			print("PHASE ", g.phase, " OPTS ", g.choice_options().map(func(o): return o["label"]) if g.phase == "choice" else [])
			if g.phase == "choice":
				g.apply({"t": "choose", "i": 1})
			print("AFTER ", op.active.energy, " discard ", op.discard)
			await rec(2)
		"entrenador":
			# jugar un Entrenador de la mano (Professor Birch: roba y se ven las cartas)
			await board(P(args[2], ["Fire"]), P(args[3]), [P("ex1-73")], [])
			var tid: String = args[4]
			me.hand.push_front(tid)
			for c in ["ex1-59", "ex1-108", "ex3-97", "ex1-7"]:
				me.deck.push_front(c)
			scene._rebuild_menu()
			await rec(10)
			await menu_pick("Trainer", func(a): return a["t"] == "trainer" and me.hand[int(a["h"])] == tid)
			await rec_until_idle(25)
		"mano":
			# M: la mano en la tira de abajo con la pestaña de la derecha
			await board(P(args[2], ["Fire"]), P(args[3]), [P("ex1-73")], [])
			for c in ["ex1-88", "ex1-59", "ex1-108", "ex1-7", "ex1-89"]:
				me.hand.push_front(c)
			scene._rebuild_menu()
			await rec(10)
			key(KEY_M)
			await rec(30)
			for i in 4:
				key(KEY_RIGHT)
				await rec(26)
			key(KEY_X)
			await rec(20)
			key(KEY_M)
			await rec(16)
			for i in 6:
				key(KEY_RIGHT)
			await rec(20)
			key(KEY_Z)
			await rec(40)
		"descarte":
			await board(P(args[2], ["Fire"]), P(args[3]), [P("ex1-73")], [])
			for c in ["ex1-108", "ex1-108", "ex1-108", "ex1-89", "ex1-89", "ex1-73", "ex1-88", "ex1-7", "ex1-59", "ex1-90"]:
				me.discard.append(c)
			for c in ["ex1-108", "ex1-59", "ex1-90", "ex1-89"]:
				op.discard.append(c)
			scene._rebuild_menu()
			await rec(10)
			key(KEY_D)
			await rec(24)
			for i in 9:
				key(KEY_DOWN)
				await rec(8)
			key(KEY_RIGHT)
			await rec(16)
			for i in 2:
				key(KEY_DOWN)
				await rec(12)
			key(KEY_X)
			await rec(24)
		"log":
			# el registro (TAB) con líneas como las que escribe el motor
			await board(P(args[2], ["Fire"]), P(args[3]), [P("ex1-73")], [])
			var you := "Player %d" % (scene.human + 1)
			var riv := "Player %d" % (2 - scene.human)
			for l in ["— Turn 3: %s —" % riv, "%s attaches Water Energy to Mudkip." % riv, "Mudkip uses Bubble.", "  Flip: heads.", "  Combusken is now Paralyzed.", "  Combusken takes 10 damage.",
					"— Turn 4: %s —" % you, "%s draws a card." % you, "%s plays Professor Birch." % you, "  %s draws 3 cards." % you, "%s attaches Fire Energy to Combusken." % you, "Combusken uses Flare.", "  Mudkip takes 20 damage.", "Mudkip is Knocked Out!", "  %s takes a Prize card." % you]:
				g.log_msg(l)
			scene._rebuild_menu()
			await rec(6)
			key(KEY_TAB)
			await rec(40)
			for i in 4:
				key(KEY_UP)
				await rec(8)
			key(KEY_TAB)
			await rec(20)
		"vistas":
			# cómo se ven hoy: la mesa con B y una pregunta de elección
			await board(P(args[2], ["Fire", "Fire"]), P(args[3], ["Water", "Grass"]), [P("ex1-73")], [P("ex1-59", ["Water"])])
			scene._rebuild_menu()
			await rec(6)
			key(KEY_B)
			await rec(20)
			key(KEY_RIGHT)
			await rec(20)
			key(KEY_B)
			await rec(10)
			me.hand.push_front("ex1-80")
			g.forced_coins = [true]
			scene._rebuild_menu()
			await menu_pick("Trainer", func(a): return a["t"] == "trainer" and me.hand[int(a["h"])] == "ex1-80" and int(a.get("p", a).get("tg", -9)) == -1)
			await rec(200)
			key(KEY_RIGHT)
			await rec(30)
		"ficha":
			await board(P(args[2], ["Fire"]), P(args[3]), [P("ex1-73")], [])
			scene._rebuild_menu()
			await rec(6)
			key(KEY_C)
			await rec(30)
			key(KEY_DOWN)
			await rec(20)
		"inicio":
			# el principio de una partida tal como lo ve el jugador: moneda, preparación...
			scene = load("res://scenes/duel.tscn").instantiate()
			root.add_child(scene)
			current_scene = scene
			await tick()
			if scene._border == null:
				scene._setup_border()
			scene._trans = {}
			scene._start_duel()
			if args.size() > 2 and args[2] == "mull":
				# mulligans seguros: tú 2, el rival 1 (mazo en orden, las manos sin Básicos arriba)
				var g = scene.game
				g.fixed_order = true
				var cut := -1
				for li in g.log_lines.size():
					if str(g.log_lines[li]).begins_with("Opening coin flip: Player"):
						cut = li
				if cut >= 0:
					g.log_lines.resize(cut)
				for pi in 2:
					var pl = g.players[pi]
					pl.deck.append_array(pl.hand)
					pl.hand.clear()
					pl.mulligans = 0
					pl.mull_hands.clear()
				for pi in 2:
					var dk: Array = scene.game.players[pi].deck
					var nb: Array = dk.filter(func(c): return not CardDB.is_basic_pokemon(c))
					var bs: Array = dk.filter(func(c): return CardDB.is_basic_pokemon(c))
					var n: int = 14 if pi == scene.human else 7
					var top: Array = nb.slice(0, n)
					var rest: Array = nb.slice(n)
					rest.append_array(bs)
					rest.shuffle()
					top.reverse()
					rest.append_array(top)
					scene.game.players[pi].deck.assign(rest)
				g._deal(g.first_player)
			# hasta la preparación
			var guard := 0
			while scene.setup_screen != "hand" and guard < 90:
				guard += 1
				await rec(15)
				if scene.setup_screen == "mull":
					if not scene.mull_seq.is_empty() and scene.mull_seq["st"] == "hold":
						await rec(25)
						key(KEY_RIGHT)
						await rec(8)
						key(KEY_RIGHT)
						await rec(20)
						key(KEY_Z)

				else:
					key(KEY_Z)
			await rec(30)
			# mirar una carta que no es Básica, después elegir un Básico de Activo y otro de Banca
			for step in 2:
				var rows: Array = scene._setup_rows()
				var target := -1
				var other := -1
				for i in rows.size():
					if rows[i].has("id") and CardDB.is_basic_pokemon(str(rows[i]["id"])):
						if target < 0:
							target = i
					elif rows[i].has("id") and other < 0:
						other = i
				if target < 0:
					break
				if step == 0 and other >= 0:
					while scene.setup_cursor != other:
						key(KEY_RIGHT if scene.setup_cursor < other else KEY_LEFT)
						await rec(6)
					await rec(30)
				while scene.setup_cursor != target:
					key(KEY_RIGHT if scene.setup_cursor < target else KEY_LEFT)
					await rec(6)
				await rec(20)
				key(KEY_Z)
				await rec(90)
			key(KEY_X)
			# hasta que termina la preparación del rival, READY! y la vuelta de las cartas
			var g2 := 0
			while scene.game.phase == "setup" and g2 < 40:
				g2 += 1
				await rec(15)
				if scene.game.phase == "setup" and scene.anim.is_empty() and scene.move_anim.is_empty():
					key(KEY_Z)
			await rec(110)
		"final":
			# la pantalla del final (ganaste / perdiste según args[2])
			await board(P("ex1-20", ["Psychic"]), P("ex1-73"))
			await settle()
			g.stats[scene.human]["kos"] = 6
			g.stats[scene.human]["dmg"] = 420
			g.stats[1 - scene.human]["kos"] = 2
			g.stats[1 - scene.human]["dmg"] = 180
			g.winner = scene.human if (args.size() < 3 or args[2] != "lose") else 1 - scene.human
			g.win_reason = "Took all of their Prize cards."
			g.stats[scene.human]["by"] = {1: {"id": "ex1-20", "dmg": 240}}
			g.stats[1 - scene.human]["by"] = {2: {"id": "ex1-73", "dmg": 120}}
			g.phase = "over"
			for i in 6:
				g.prize_log.append({"p": g.winner, "id": "ex1-20"})
			g.prize_log.append({"p": 1 - g.winner, "id": "ex1-20"})
			scene.prize_seen = g.prize_log.size()
			scene.duel_t0_s -= 754.0
			await rec(150)
			key(KEY_Z)
			await rec(10)
		"pausa":
			# Opción "Text box" de la pausa: se pasa por varios marcos
			await board(P(args[2], ["Fire"]), P(args[3]), [P("ex1-73")], [])
			scene._rebuild_menu()
			await rec(10)
			scene.paneles._open_pause()
			await rec(10)
			for i in 6:
				key(KEY_DOWN)
				await rec(6)
			for i in 8:
				key(KEY_RIGHT)
				await rec(24)
			key(KEY_ESCAPE)
			await rec(30)
		"evolucion":
			await board(P(args[2], ["Fire", "Fire"]), P("ex1-59"), [P("ex1-73")], [])
			me.hand.push_front(args[3])
			scene._rebuild_menu()
			await rec(10)
			var evo: String = args[3]
			var tg := int(args[4]) if args.size() > 4 else -1      # -1 el Activo, 0.. la Banca
			await menu_pick("Pokémon", func(a): return a["t"] == "evolve" and me.hand[int(a["h"])] == evo and int(a["tg"]) == tg)
			await rec_until_idle(25)
		"confusion":
			await board(P(args[2], args[3].split(",")), P(args[4]), [P("ex1-73")], [P("ex1-59")])
			me.active.rotation = "confused"
			g.forced_coins = [false]
			scene._rebuild_menu()
			await settle()
			await rec(10)
			await attack(int(args[5]) if args.size() > 5 else -1)
			await rec_until_idle(25)
		"ver_premios":
			# R: los Premios de los dos (con alguno boca arriba)
			await board(P(args[2], ["Grass"]), P(args[3]), [], [])
			me.flags["faceup_prizes"] = [me.prizes[4]]
			op.flags["faceup_prizes"] = [op.prizes[2]]
			op.prizes.pop_back()
			await rec(20)
			key(KEY_R)
			await rec(30)
			for kk in [KEY_RIGHT, KEY_RIGHT, KEY_RIGHT, KEY_UP, KEY_LEFT, KEY_LEFT]:
				key(kk)
				await rec(10)
			await rec(15)
			key(KEY_R)
			await rec(30)
		"premio":
			# arranca ya en la elección del premio (el KO se ve en otro GIF)
			await board(P(args[2], args[3].split(",")), P(args[4], [], int(args[5])), [P("ex1-73")], [P("ex1-59")])
			# premios con arte (para que la carta que sale se vea)
			for i in me.prizes.size():
				me.prizes[i] = ["ex2-96", "ex1-3", "ex4-89", "ex3-97", "ex4-97", "ex6-105"][i % 6]
			me.flags["faceup_prizes"] = ["ex4-89"]
			var acts := g.legal_actions().filter(func(a): return a["t"] == "attack")
			scene._do(acts[acts.size() - 1])
			var k := 0
			while not (g.phase == "choice" and g.pending_choice_kind() == "prize") and k < 3000:
				await tick()
				k += 1
			scene.turbo = true
			k = 0
			while not scene._board_idle() and k < 600:
				await tick()
				k += 1
			scene.turbo = false
			await rec(30)
			key(KEY_RIGHT)
			await rec(12)
			key(KEY_DOWN)
			await rec(12)
			key(KEY_Z)
			await rec_until_idle(30, 600)
		"estadios":
			# juega varios Estadios seguidos desde la mano
			await board(P("ex1-3", ["Fire", "Fire"]), P("ex2-96", ["Psychic"]), [P("ex1-27"), P("ex1-73")], [P("ex2-34")])
			var names: Array = args[2].split(",")
			for nm in names:
				var sid := CardDB.find(nm)
				me.hand.push_front(sid)
				me.stadium_played = false
				scene._rebuild_menu()
				await rec(8)
				await menu_pick("Trainer", func(a): return a["t"] == "trainer" and me.hand[int(a["h"])] == sid)
				await rec_until_idle(20, 400)
				await rec(25 if nm != names[-1] else 70)
	print("cuadros ", n)
	quit()
