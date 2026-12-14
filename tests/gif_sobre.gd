extends SceneTree
## Cuadros para el GIF de abrir un sobre (campaña). Correr con --fixed-fps 30.
var scene: Node2D
var out := ""
var n := 0
func _initialize() -> void:
	_run.call_deferred()
func grab() -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("f%04d.png" % n))
	n += 1
func key(k: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = true
	scene._unhandled_input(ev)
func _run() -> void:
	out = OS.get_cmdline_user_args()[0]
	var set_id: String = OS.get_cmdline_user_args()[1]
	DirAccess.make_dir_recursive_absolute(out)
	scene = load("res://scenes/duel.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene._trans = {}
	var c = scene.campaign
	c.st.save_path = "user://campana_gif.json"
	if c.st.starter == "":
		c.st.start(0, "May")
	scene.mode = "campaign"
	c.reward = {"packs": 1, "set": set_id}
	c._start_packs()
	c.after_packs = "world"
	for i in 260:
		await process_frame
		await grab()
	# recorrer un poco el sobre con las flechas
	for j in 3:
		key(KEY_RIGHT)
		for i in 14:
			await process_frame
			await grab()
	print("cuadros ", n, " cartas ", c.packs[0]["cards"])
	quit()
