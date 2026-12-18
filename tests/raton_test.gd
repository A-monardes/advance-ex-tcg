extends SceneTree
## Prueba del mouse: recorre los menús haciendo clic (sin teclado) hasta empezar un duelo,
## y en el duelo elige acciones del menú con clics.
var scene
var fails := 0
func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1
func frames(n := 3) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw
func click(p: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = p + scene.position
	scene.raton.handle(mv)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = true
	ev.position = p + scene.position
	scene.raton.handle(ev)
	await frames(4)
	while not scene._trans.is_empty():
		await process_frame
	await frames(2)
func center_of(r: Rect2) -> Vector2:
	return r.get_center()
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	Engine.time_scale = 1
	scene = load("res://scenes/duel.tscn").instantiate()
	root.add_child(scene)
	await frames(5)
	check(scene.mode == "title" and scene.title_attract, "empieza en la pantalla de inicio")
	await click(Vector2(120, 80))
	check(not scene.title_attract, "clic: sale de la pantalla de inicio")
	# Menú principal: el renglón "Duel" (panel en y=48; renglones cada 12 desde y≈63)
	var duel_row: int = scene.TITLE_ITEMS.find("Duel")
	await click(scene.titulo._mm_rect(duel_row).get_center())
	check(scene.title_view == "duel_menu", "clic en Duel abre el submenú")
	await click(Vector2(scene.titulo.DM_X[0] + 30, 60))
	check(scene.title_view == "duel_menu", "el Ladder (coming soon) no se abre")
	await click(Vector2(scene.titulo.DM_X[2] + 30, 60))
	check(scene.title_view == "duel", "clic en Free duel abre el duelo libre")
	await click(center_of(scene.titulo.FD_CELLS[4]))
	check(scene.free_popup == "battle", "clic en Battle abre la ventana")
	await click(Vector2(28 + 46, 70))
	check(scene.free_popup == "" and not scene.doubles_mode, "clic en Singles la elige")
	await click(Vector2(5, 150))
	check(scene.title_view == "duel_menu", "clic en la barra de abajo vuelve")
	await click(Vector2(scene.titulo.DM_X[1] + 30, 60))
	check(scene.title_view == "online", "clic en Online abre el duelo online")
	await click(Vector2(10, 150), MOUSE_BUTTON_RIGHT)
	check(scene.title_view == "duel_menu", "clic derecho vuelve")
	await click(Vector2(scene.titulo.DM_X[2] + 30, 60))
	await click(center_of(scene.titulo.FD_CELLS[5]))
	for i in 240:
		await process_frame
		if scene.mode == "duel":
			break
	check(scene.mode == "duel", "clic en START empieza el duelo")
	# Saltear la preparación con la máquina y quedar en el menú de tu turno
	var g: Game = scene.game
	var ai := SimpleAI.new(2, 3)
	var guard := 0
	while not (g.phase == "main" and g.current == scene.human) and guard < 400:
		guard += 1
		g.apply(ai.choose(g))
	for v in ["deck_anim", "prize_anim", "energy_anim"]:
		scene.set(v, [])
	scene.banner = {}; scene.coin_anim = {}; scene.rival_intro = {}; scene.entry = {}; scene.setup_screen = ""
	scene.turn_seen = 999; scene.deck_seen = g.deck_log.size(); scene.prize_seen = g.prize_log.size()
	scene.coins_seen = g.coin_log.size(); g.peek_hand = {}; g.peek_extra = []
	scene.intro = ""
	scene.ai_timer = 9999.0
	scene.menu_level = "root"
	scene._rebuild_menu()
	await frames(4)
	var en: int = -1
	for i in scene.menu_items.size():
		if scene.menu_items[i]["label"] == "Energy":
			en = i
	if en >= 0:
		await click(Vector2(124 + (en % 2) * 58 + 10, scene.BOX_Y + 4 + (en / 2) * scene.LINE + 3))
		check(scene.menu_level == "list" and scene.category == "Energy", "clic en Energy abre la lista")
		await click(Vector2(10, 150), MOUSE_BUTTON_RIGHT)
		check(scene.menu_level == "root", "clic derecho cierra la lista")
	# Tocar tu Activo abre su ficha
	await click(scene._card_rect(scene.human).get_center())
	check(not scene.info_lines.is_empty(), "clic en tu Activo abre su ficha")
	await click(Vector2(120, 80), MOUSE_BUTTON_RIGHT)
	check(scene.info_lines.is_empty(), "clic derecho cierra la ficha")
	print("fallas: %d" % fails)
	quit()
