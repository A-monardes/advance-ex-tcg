extends SceneTree
## Prueba en serie de los efectos de las cartas de los mazos: cada Pokémon va de Activo (con
## Energía para todos sus ataques), se usa cada Poké-Power y cada ataque, y las elecciones se
## responden al azar. Controla: que no se pierdan ni aparezcan cartas (60 por jugador), que
## ninguna opción del menú tenga un nombre roto ("?"), que no se trabe (sin acciones) y que
## la partida siga. Los errores de script los muestra Godot en la salida.
## Uso: godot --headless --path . -s tests/deck_effects.gd -- [vueltas]

const BASIC := {"Grass": "ex1-104", "Fighting": "ex1-105", "Lightning": "ex1-106", "Water": "ex1-107",
		"Fire": "ex1-108", "Psychic": "ex1-109", "Darkness": "ex1-93", "Metal": "ex1-94"}
var problems := 0
var bad_label := RegEx.create_from_string("(→ |^|\\(|: )\\?(\\)|$| |,)|null|<null>|Nil")
var seen_err := {}

func _init() -> void:
	CardDB.load_db()
	var args := OS.get_cmdline_user_args()
	var rounds := int(args[0]) if args.size() > 0 else 1
	var from := int(args[1]) if args.size() > 1 else 0
	var upto := int(args[2]) if args.size() > 2 else 999999
	var pool := {}
	var decks: Array = Decks.names()
	for n in decks:
		for c in Decks.get_deck(n):
			if CardDB.is_pokemon(c):
				pool[c] = true
	var ids: Array = pool.keys()
	ids.sort()
	print("Pokémon distintos en los mazos: ", ids.size())
	var rng := RandomNumberGenerator.new()
	var n_power := 0
	var n_attack := 0
	for r in rounds:
		for ci in range(from, mini(upto, ids.size())):
			var id: String = ids[ci]
			rng.seed = hash(id) + r * 7919
			for dbl in [false, true]:
				if dbl and r > 0:
					continue
				var acts := _scenario(id, rng, decks, dbl).legal_actions()
				var kinds: Array = []
				for a in acts:
					if a["t"] == "power" and a["s"] == -1:
						kinds.append(a)
					elif a["t"] == "attack":
						kinds.append(a)
				for k in kinds.size():
					# cada acción en una partida nueva (mismo armado)
					rng.seed = hash(id) + r * 7919
					var g := _scenario(id, rng, decks, dbl)
					var mine := g.legal_actions()
					var a = null
					for x in mine:
						if x == kinds[k]:
							a = x
					if a == null:
						continue
					if a["t"] == "power":
						n_power += 1
					else:
						n_attack += 1
					_play(g, a, id, rng)
	print("\nusos: %d Poké-Powers, %d ataques · problemas: %d" % [n_power, n_attack, problems])
	quit()


func _scenario(id: String, rng: RandomNumberGenerator, decks: Array, dbl: bool) -> Game:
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


func _count(g: Game) -> Array:
	var out := []
	for pl in g.players:
		var tot := pl.deck.size() + pl.hand.size() + pl.discard.size() + pl.prizes.size()
		for x in pl.all_in_play():
			tot += x.all_cards().size()
		if g.stadium != "" and g.stadium_owner == pl.index:
			tot += 1
		tot += pl.flags.get("set_aside", [[]])[0].size()
		out.append(tot)
	return out


func _report(kind: String, id: String, a: Dictionary, g: Game, extra: String) -> void:
	var key := "%s|%s|%s" % [kind, id, a.get("n", a.get("a", ""))]
	if seen_err.has(key):
		return
	seen_err[key] = true
	problems += 1
	print("PROBLEMA %s · %s %s · %s · %s" % [kind, id, CardDB.card_name(id), g.describe(a) if g.phase != "over" else str(a), extra])
	for ln in g.log_lines.slice(-5):
		print("     ", ln)


func _play(g: Game, a: Dictionary, id: String, rng: RandomNumberGenerator) -> void:
	var before := _count(g)
	var label := g.describe(a)
	if bad_label.search(label) != null:
		_report("NOMBRE", id, a, g, label)
	g.apply(a)
	var guard := 0
	while g.phase == "choice" and guard < 80:
		guard += 1
		var acts := g.legal_actions()
		if acts.is_empty():
			_report("SIN_ACCIONES", id, a, g, str(g._choices).left(200))
			return
		for x in acts:
			var lb := g.describe(x)
			if bad_label.search(lb) != null:
				_report("NOMBRE_ELECCION", id, a, g, lb)
				break
		g.apply(acts[rng.randi() % acts.size()])
	if guard >= 80:
		_report("NO_TERMINA", id, a, g, str(g._choices).left(200))
		return
	if g.phase == "main" and g.legal_actions().is_empty():
		_report("SIN_ACCIONES_MAIN", id, a, g, "")
	var after := _count(g)
	if g.sudden_death == 0 and after != before and g.phase not in ["over", "choice"]:
		_report("CARTAS", id, a, g, "%s → %s" % [before, after])
	# El turno sigue: se juega el resto con acciones al azar unos pasos (efectos que duran)
	var steps := 0
	while g.phase != "over" and steps < 40:
		var acts := g.legal_actions()
		if acts.is_empty():
			_report("SIN_ACCIONES_DESPUES", id, a, g, g.phase)
			return
		for x in acts:
			var lb := g.describe(x)
			if bad_label.search(lb) != null:
				_report("NOMBRE_DESPUES", id, x, g, lb + " " + str(x) + " hand=" + str(g.players[g.actor()].hand))
				break
		g.apply(acts[rng.randi() % acts.size()])
		steps += 1
	var end := _count(g)
	if g.sudden_death == 0 and g.phase not in ["over", "choice"] and end != before:
		_report("CARTAS_DESPUES", id, a, g, "%s → %s" % [before, end])
