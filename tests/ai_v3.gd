extends SceneTree
## IA nueva (v3) contra la anterior, mismo nivel, mismos mazos de los dos lados.
## Uso: godot --headless --script res://tests/ai_v3.gd -- <partidas> <nivel> [semilla]
func _initialize(): _run.call_deferred()

var deckouts := [0, 0]      # [v3, otra]: partidas perdidas por quedarse sin mazo

func play(da: String, db: String, v3_side: int, lvl: int, sd: int) -> int:
	var g := Game.new(Decks.get_deck(da), Decks.get_deck(db), sd)
	var ais := [SimpleAI.new(sd, lvl), SimpleAI.new(sd + 7, lvl)]
	ais[0].v3 = v3_side == 0
	ais[1].v3 = v3_side == 1
	ais[v3_side].v3_only = OS.get_environment("V3ONLY")
	if OS.get_environment("PLANV2") != "":
		# IA nueva con el plan de su mazo contra la anterior (v2, sin plan)
		var dn2 := da if v3_side == 0 else db
		ais[v3_side].set_plan(Decks.plan_of(dn2), Decks.get_deck(dn2))
	elif OS.get_environment("PLAN") != "":
		# Plan contra sin plan: los dos con la IA v3, solo uno conoce el plan de su mazo
		ais[0].v3 = true
		ais[1].v3 = true
		var dn := da if v3_side == 0 else db
		ais[v3_side].set_plan(Decks.plan_of(dn), Decks.get_deck(dn))
	g.start()
	var steps := 0
	var lt := 0
	var stt := 0
	while g.phase != "over" and steps < 4000 and g.turn_number < 150:
		if g.turn_number != lt:
			lt = g.turn_number
			stt = 0
		stt += 1
		var a: Dictionary = ais[g.actor()].choose(g)
		if stt > 80 and g.phase == "main":
			a = {"t": "end"}
		g.apply(a)
		steps += 1
	if g.phase == "over" and "can't draw" in g.win_reason:
		deckouts[0 if g.winner != v3_side else 1] += 1
	return g.winner if g.phase == "over" else 2

func _run():
	CardDB.load_db()
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 20
	var lvl := int(args[1]) if args.size() > 1 else 3
	var seed0 := int(args[2]) if args.size() > 2 else 1
	var decks: Array = Decks.preset_names().filter(func(x): return not Decks.is_campaign(x))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed0
	var pairs := [0, 0, 0]
	var w3 := 0
	var w2 := 0
	var dr := 0
	var t0 := Time.get_ticks_msec()
	for i in n:
		var da: String = decks[rng.randi() % decks.size()]
		var db: String = decks[rng.randi() % decks.size()]
		var pw := 0
		for side in 2:
			var r := play(da, db, side, lvl, seed0 * 1000 + i * 2)
			if OS.get_environment("V3DBG") != "":
				print(da, " vs ", db, " v3 en ", side, " gana ", r)
			if r == 2:
				dr += 1
			elif r == side:
				w3 += 1
				pw += 1
			else:
				w2 += 1
		pairs[2 - pw] += 1
	print("pares v3 2-0 / 1-1 / 0-2: ", pairs, "   sin mazo (v3 / otra): ", deckouts)
	print("v3 %d - v2 %d - empates %d  (%.0f%%)  %.1fs" % [w3, w2, dr, 100.0 * w3 / maxf(1, w3 + w2), (Time.get_ticks_msec() - t0) / 1000.0])
	quit()
