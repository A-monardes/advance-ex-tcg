extends SceneTree
## Capturas del submenú DUEL, el duelo online (crear, unirse, sala) y el ladder.
var out := "/tmp/mb/menus"
var scene: Node2D
func _initialize() -> void:
	_run.call_deferred()
func shot(name: String, frames: int = 6) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
func _run() -> void:
	Engine.time_scale = 1
	DirAccess.make_dir_recursive_absolute(out)
	scene = load("res://scenes/duel.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.title_attract = false
	await shot("0_titulo", 20)
	scene.title_view = "duel_menu"
	for r in 3:
		scene.duel_row = r
		await shot("1_submenu_%d" % r)
	scene.title_view = "online"
	scene.online.open()
	await shot("2_online_crear")
	scene.online.cell = 1
	scene.online.join = true
	scene.online.screen = "code"
	scene.online.typed = "K7Q"
	await shot("3_online_unirse")
	scene.online.screen = "menu"
	scene.online.cell = 5
	scene.online.join = false
	var fake := GDScript.new()        # un enlace que no se conecta a nada
	fake.source_code = "extends NetLink\nfunc poll() -> void:\n\tpass\n"
	fake.reload()
	scene.online.link = fake.new()
	scene.online.link.status = "waiting"
	scene.online.link.room = "K7QZ"
	scene.online.screen = "link"
	await shot("4_online_sala")
	scene.online.link = null
	scene.online.screen = "menu"
	scene.title_view = "ladder"
	scene.ladder.open()
	await shot("5_ladder")
	scene.ladder.mode = 1
	scene.ladder.cell = 1
	await shot("6_ladder_random")
	quit()
