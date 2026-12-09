extends SceneTree
## Capturas de la pantalla de cuenta (sin conexión: los estados se arman a mano).
var out := "/tmp/mb/cuenta"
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
	var c = scene.cuenta
	scene.title_view = "account"
	c.open()
	await shot("1_invitado")
	c._goto("create")
	c.fields = ["Ash_92", "secreto", "secret"]
	c.row = 1
	c.editing = 1
	c.msg = "That name isn't allowed. Please choose another one."
	await shot("2_crear")
	c._goto("signin")
	c.fields = ["Ash_92", "secreto", ""]
	c.msg = ""
	await shot("3_entrar")
	c.username = "Ash_92"
	c.refresh_token = "x"
	c.online = true
	c.last_sync = Time.get_unix_time_from_system() - 130
	c.wins = 12
	c.losses = 7
	c.avatar = "torchic"
	c._goto("account")
	c.msg = ""
	await shot("4_cuenta")
	c._goto("icon")
	c.icon_cur = 12
	await shot("4b_iconos")
	c._goto("account")
	scene.title_view = ""
	scene.title_row = 6
	c.avatar = "torchic"
	await shot("5_titulo")
	c.refresh_token = ""
	c._save_cfg()
	quit()
