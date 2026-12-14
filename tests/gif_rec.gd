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
		"evolucion":
			await board(P(args[2], ["Fire", "Fire"]), P("ex1-59"), [P("ex1-73")], [])
			me.hand.push_front(args[3])
			scene._rebuild_menu()
			await rec(10)
			var evo: String = args[3]
			await menu_pick("Pokémon", func(a): return a["t"] == "evolve" and me.hand[int(a["h"])] == evo and int(a["tg"]) == -1)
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
		"premio":
			# arranca ya en la elección del premio (el KO se ve en otro GIF)
			await board(P(args[2], args[3].split(",")), P(args[4], [], int(args[5])), [P("ex1-73")], [P("ex1-59")])
			# premios con arte (para que la carta que sale se vea)
			for i in me.prizes.size():
				me.prizes[i] = ["ex2-96", "ex1-3", "ex4-89", "ex3-97", "ex4-97", "ex6-105"][i % 6]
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
