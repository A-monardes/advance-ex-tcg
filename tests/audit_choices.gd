extends SceneTree
## Auditoría de elecciones: para cada ataque, Poké-Power y Entrenador de los mazos cuyo texto
## deja elegir algo ("choose", "you may", "as many as you like", "up to", "any"...), mira si el
## juego realmente le deja elegir al jugador (más de una variante en el menú o una pregunta
## durante el efecto). Lo que el texto deja elegir y el juego no, queda en la lista.
## Uso: godot --headless --path . -s tests/audit_choices.gd -- [desde] [hasta] > salida.tsv

var BASIC := {"Grass": "ex1-104", "Fighting": "ex1-105", "Lightning": "ex1-106", "Water": "ex1-107",
		"Fire": "ex1-108", "Psychic": "ex1-109", "Darkness": "ex1-93", "Metal": "ex1-94"}
var words := RegEx.create_from_string("(?i)\\b(choose|chooses|you may|as many|any number|up to|of your choice|in any way you like|1 of your|1 of the|either)\\b")

func _init() -> void:
	CardDB.load_db()
	_fix_basic()
	var args := OS.get_cmdline_user_args()
	var from := int(args[0]) if args.size() > 0 else 0
	var upto := int(args[1]) if args.size() > 1 else 999999
	# opcional: solo estos nombres (separados por coma), sin mirar las palabras del texto
	var only: Array = args[2].split(",") if args.size() > 2 else []
	var decks: Array = Decks.names()
	var pool := {}
	var trainers := {}
	for n in decks:
		for c in Decks.get_deck(n):
			if CardDB.is_pokemon(c):
				pool[c] = true
			elif CardDB.is_trainer(c):
				trainers[c] = true
	var ids: Array = pool.keys()
	ids.sort()
	var tids: Array = trainers.keys()
	tids.sort()
	var seen := {}
	var rng := RandomNumberGenerator.new()
	for ci in range(from, mini(upto, ids.size() + tids.size())):
		var is_tr := ci >= ids.size()
		var id: String = tids[ci - ids.size()] if is_tr else ids[ci]
		var items: Array = []     # [tipo, nombre, texto, índice]
		if is_tr:
			items.append(["trainer", CardDB.card_name(id), str(CardDB.get_card(id).get("text", "")), -1])
		else:
			var card: Dictionary = CardDB.get_card(id)
			for i in card.get("attacks", []).size():
				var at: Dictionary = card["attacks"][i]
				items.append(["attack", str(at["name"]), str(at.get("text", "")), i])
			for ab in card.get("abilities", []):
				if ab.get("kind", "") == "Poké-Power":
					items.append(["power", str(ab["name"]), str(ab.get("text", "")), -1])
		for it in items:
			if only.is_empty() and words.search(it[2]) == null:
				continue
			if not only.is_empty() and not (it[1] in only):
				continue
			var key := "%s|%s|%s" % [it[0], it[1], it[2]]
			if seen.has(key):
				continue
			seen[key] = true
			var best_var := 0
			var best_q := 0
			var applied := false
			for sd in 4:
				rng.seed = hash(id) + sd * 7919
				var g := _scenario(id if not is_tr else "", rng, decks, false, id if is_tr else "")
				var me := g.current_player()
				var acts: Array = []
				for a in g.legal_actions():
					if it[0] == "attack" and a["t"] == "attack" and int(a["a"]) == it[3]:
						acts.append(a)
					elif it[0] == "power" and a["t"] == "power" and a.get("n", "") == it[1] and a.get("s", 0) == -1:
						acts.append(a)
					elif it[0] == "trainer" and a["t"] == "trainer" and me.hand[a["h"]] == id:
						acts.append(a)
				if acts.is_empty():
					continue
				applied = true
				best_var = maxi(best_var, acts.size())
				g.apply(acts[rng.randi() % acts.size()])
				var q := 0
				var guard := 0
				while g.phase == "choice" and guard < 30:
					guard += 1
					var ch := g.legal_actions()
					if g.actor() == me.index and ch.size() >= 2:
						q += 1
					if ch.is_empty():
						break
					g.apply(ch[rng.randi() % ch.size()])
				best_q = maxi(best_q, q)
			var verdict := "OK"
			if not applied:
				verdict = "NO_SE_PUDO_USAR"
			elif best_var <= 1 and best_q == 0:
				verdict = "SIN_ELECCION"
			print("%s\t%s\t%s\t%s\tvariantes=%d preguntas=%d\t%s" % [verdict, id, it[0], it[1], best_var, best_q, it[2].replace("\n", " ")])
	quit()


func _fix_basic() -> void:
	for id in CardDB.all_ids():
		if CardDB.is_basic_energy(id):
			var t := CardDB.basic_energy_type(id)
			if BASIC.get(t, "") == "" or not CardDB.is_basic_energy(BASIC[t]):
				BASIC[t] = id
	var seen := {}
	for id in CardDB.all_ids():
		if CardDB.is_basic_energy(id) and not seen.has(CardDB.basic_energy_type(id)):
			seen[CardDB.basic_energy_type(id)] = id
	for t in seen:
		BASIC[t] = seen[t]


func _scenario(id: String, rng: RandomNumberGenerator, decks: Array, dbl: bool, trainer := "") -> Game:
	var da: Array[String] = Decks.get_deck(decks[rng.randi() % decks.size()])
	var db: Array[String] = Decks.get_deck(decks[rng.randi() % decks.size()])
	var rules := RuleSet.ex_2005()
	if dbl:
		rules = RuleSet.make_doubles(rules)
	var g := Game.new(da, db, rng.randi(), rules)
	g.start()
	var ai := SimpleAI.new(1)
	var guard := 0
	while g.phase in ["setup", "first"] and guard < 200:
		guard += 1
		g.apply(ai.choose(g))
	var me := g.current_player()
	var opp := g.opponent_player()
	if id == "":
		id = me.active.top() if me.active != null else "ex1-10"
	if trainer != "":
		me.hand.append(trainer)
		if not me.deck.is_empty():
			me.deck.pop_front()
		# algo para que el Entrenador tenga con qué jugar: Energías y Pokémon en la mano
		for x in me.deck.slice(0, 6):
			me.hand.append(x)
		me.deck = me.deck.slice(6)
	# El Pokémon a probar, de Activo, con Energía para todos sus ataques (más 2 de sobra)
	var p := PokemonInPlay.new(id, 0)
	var need := {}
	for atk in CardDB.get_card(id).get("attacks", []):
		var cnt := {}
		for c in atk.get("cost", []):
			cnt[c] = int(cnt.get(c, 0)) + 1
		for c in cnt:
			need[c] = maxi(int(need.get(c, 0)), cnt[c])
	var types: Array = CardDB.types(id)
	for c in need:
		for i in need[c]:
			var t: String = c if c != "Colorless" else (types[0] if not types.is_empty() and BASIC.has(types[0]) else "Water")
			p.energy.append(BASIC.get(t, BASIC["Water"]))
	for i in 2:
		p.energy.append(BASIC.get(types[0], BASIC["Water"]) if not types.is_empty() else BASIC["Water"])
	# y una de otro tipo, para que descartar "una Energía" tenga entre qué elegir
	p.energy.append(BASIC["Darkness"] if not types.has("Darkness") else BASIC["Fire"])
	# para no romper la cuenta de cartas: lo que ponemos en juego sale del mazo (o se cambia por otra)
	_swap_in(me, p)
	_swap_out(me, me.active)
	me.active = p
	# Banca: 3 Pokémon de su mazo, con algo de Energía; el rival igual
	for pl in [me, opp]:
		var guard2 := 0
		while pl.bench.size() < 3 and guard2 < 40:
			guard2 += 1
			var c := ""
			for x in pl.deck:
				if CardDB.is_basic_pokemon(x) and rng.randf() < 0.3:
					c = x
					break
			if c == "":
				continue
			pl.deck.erase(c)
			var b := PokemonInPlay.new(c, 0)
			if not pl.deck.is_empty():
				for x in pl.deck:
					if CardDB.is_energy(x):
						pl.deck.erase(x)
						b.energy.append(x)
						break
			pl.bench.append(b)
		if dbl and pl.active2 == null and not pl.bench.is_empty():
			pl.active2 = pl.bench.pop_back()
	# Daño al azar (para curas, contadores, etc.)
	for pl in [me, opp]:
		for x in pl.all_in_play():
			if rng.randf() < 0.4:
				x.damage = 10 * rng.randi_range(1, 3)
			if x.damage >= x.max_hp():
				x.damage = x.max_hp() - 10
	# Para que las elecciones tengan de dónde elegir: Energías variadas en el descarte y en la
	# mano, una Herramienta en la mano, todos con algo de daño y Premios tomados de los dos lados
	var etypes := ["Fire", "Water", "Grass", "Lightning", "Psychic", "Fighting"]
	for t in etypes:
		me.discard.append(BASIC[t])
		me.discard.append(BASIC[t])
		me.hand.append(BASIC[t])
	for x in me.all_in_play():
		x.damage = maxi(x.damage, mini(20, x.max_hp() - 10))
	for pl in [me, opp]:
		for k in 2:
			if pl.prizes.size() > 1:
				pl.hand.append(pl.prizes.pop_back())
	g.phase = "main"
	g.turn_number = maxi(g.turn_number, 3)
	return g


## Pone la carta de verdad en juego sin romper la cuenta: saca del mazo una carta igual o
## cualquiera (que se "convierte" en esta) por cada carta del Pokémon nuevo.
func _swap_in(pl: PlayerState, p: PokemonInPlay) -> void:
	for c in p.all_cards():
		if pl.deck.has(c):
			pl.deck.erase(c)
		elif not pl.deck.is_empty():
			pl.deck.pop_front()
		elif not pl.hand.is_empty():
			pl.hand.pop_front()


func _swap_out(pl: PlayerState, old: PokemonInPlay) -> void:
	if old == null:
		return
	for c in old.all_cards():
		pl.deck.append(c)



