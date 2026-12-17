extends "res://tests/audit_behavior.gd"
## Auditoría de Poké-Bodies defensivos: el Pokémon con el Poké-Body defiende, un Pokémon con un
## ataque de daño simple le pega, y se compara con lo que dice el texto (reducción de daño,
## prevención, contadores al atacante, veneno de vuelta, inmunidad a condiciones) y el costo de
## retirada. Uso: godot --headless -s res://tests/audit_bodies.gd


func _init() -> void:
	CardDB.load_db()
	for id in CardDB.all_ids():
		if CardDB.is_basic_energy(id) and not BASIC.has(CardDB.basic_energy_type(id)):
			BASIC[CardDB.basic_energy_type(id)] = id
	for id in CardDB.all_ids():
		var c := CardDB.get_card(id)
		if CardDB.is_basic_pokemon(id) and c.get("abilities", []).is_empty() and not c.get("attacks", []).is_empty() \
				and str(c["attacks"][0].get("text", "")) == "" and _re("^\\d+$").search(str(c["attacks"][0].get("damage", ""))) != null \
				and int(str(c["attacks"][0].get("damage", "0"))) >= 30:
			DUMMIES.append(id)
	for id in CardDB.all_ids():
		if not CardDB.is_pokemon(id):
			continue
		for ab in CardDB.get_card(id).get("abilities", []):
			_check_body(id, ab)
	quit()


func _body_kind(id: String, ab: Dictionary) -> Dictionary:
	var t := _norm(id, str(ab.get("text", "")))
	var raw := str(ab.get("text", ""))
	var m: RegExMatch
	m = _re("^(?:Any|All) damage (?:done )?(?:to NAME )?by attacks (?:to NAME )?is reduced by (\\d+)\\.$").search(t)
	if m == null:
		m = _re("^(?:Any|All) damage done to NAME by attacks is reduced by (\\d+)\\.$").search(t)
	if m != null:
		return {"k": "reduce", "n": int(m.get_string(1)), "after": raw.contains("after applying")}
	m = _re("^Any damage done to NAME by attacks from your opponent's Basic Pokémon is reduced by (\\d+)\\.$").search(t)
	if m != null:
		return {"k": "reduce", "n": int(m.get_string(1)), "after": true, "basic_only": true}
	if _re("^Prevent all effects of attacks, including damage, done to NAME by your opponent's Pokémon-ex\\.$").search(t) != null:
		return {"k": "safeguard"}
	if _re("^NAME can't be affected by any Special Conditions\\.$").search(t) != null:
		return {"k": "immune", "conds": ["asleep", "burned", "confused", "paralyzed", "poisoned"]}
	m = _re("^NAME can't be (Asleep|Burned|Confused|Paralyzed|Poisoned)\\.$").search(t)
	if m != null:
		return {"k": "immune", "conds": [CONDS[m.get_string(1)]]}
	m = _re("^If NAME is your Active Pokémon and is damaged by an opponent's attack, put (\\d+) damage counters? on the Attacking Pokémon\\.$").search(t)
	if m != null:
		return {"k": "counters_back", "n": int(m.get_string(1))}
	if _re("^If NAME is your Active Pokémon and is damaged by an opponent's attack, the Attacking Pokémon is now Poisoned\\.$").search(t) != null:
		return {"k": "poison_back"}
	m = _re("^(?:If|As long as) NAME has (no|any) (basic )?Energy(?: cards)? attached to it, (?:NAME's Retreat Cost|the Retreat Cost for NAME) is 0\\.$").search(t)
	if m != null:
		return {"k": "retreat0", "with_energy": m.get_string(1) == "any"}
	return {}


func _check_body(id: String, ab: Dictionary) -> void:
	var bk := _body_kind(id, ab)
	if bk.is_empty():
		return
	var bad: Array = []
	var types: Array = CardDB.types(id)
	var deck: Array[String] = []
	for i in 60:
		deck.append(BASIC["Water"] if i % 3 else DUMMIES[0])
	var g := Game.new(deck.duplicate(), deck.duplicate(), 1, RuleSet.ex_2005())
	g.start()
	var ai := SimpleAI.new(1)
	var guard := 0
	while g.phase in ["setup", "first"] and guard < 300:
		guard += 1
		g.apply(ai.choose(g))
	var me := g.current_player()
	var opp := g.opponent_player()
	g.turn_number = maxi(g.turn_number, 5)
	# El que pega: un Pokémon de daño simple, sin Debilidad ni Resistencia en juego
	var att_id := ""
	var bc := CardDB.get_card(id)
	for d in DUMMIES:
		var dt: Array = CardDB.types(d)
		if dt.any(func(x): return x in bc.get("weaknesses", []) or x in bc.get("resistances", [])):
			continue
		if bk["k"] == "safeguard":
			continue
		att_id = d
		break
	if bk["k"] == "safeguard":
		for d in CardDB.all_ids():
			if CardDB.is_ex(d) and CardDB.is_basic_pokemon(d) and CardDB.get_card(d).get("abilities", []).is_empty():
				att_id = d
				break
	if att_id == "":
		print("ERROR\t%s\t%s\t%s\tsin atacante" % [id, CardDB.card_name(id), ab["name"]])
		return
	var attp := PokemonInPlay.new(att_id, 0)
	for c in attp.attacks()[0].get("cost", []):
		attp.energy.append(BASIC.get(c if c != "Colorless" else "Water", BASIC["Water"]))
	me.active = attp
	me.bench.clear()
	var dfn := PokemonInPlay.new(id, 0)
	var main_t: String = types[0] if not types.is_empty() and BASIC.has(types[0]) else "Water"
	if bk["k"] != "retreat0" or bk["with_energy"]:
		dfn.energy.append(BASIC[main_t])
	opp.active = dfn
	opp.bench.clear()
	opp.bench.append(PokemonInPlay.new(DUMMIES[0], 0))
	g.stadium = ""
	var printed := int(str(attp.attacks()[0]["damage"]))
	match bk["k"]:
		"retreat0":
			var rc := Abilities.retreat_cost(g, opp, dfn)
			if rc != 0:
				bad.append("costo de retirada %d (esperado 0)" % rc)
		_:
			var before_def := dfn.damage
			var before_att := attp.damage
			g._resolve_attack(0, -2, false)
			var got := dfn.damage - before_def
			var want := printed
			match bk["k"]:
				"reduce":
					want = maxi(0, printed - int(bk["n"]))
				"safeguard":
					want = 0
			if got != want:
				bad.append("daño recibido %d (esperado %d)" % [got, want])
			if bk["k"] == "counters_back" and attp.damage - before_att != 10 * int(bk["n"]):
				bad.append("contadores al atacante %d (esperado %d)" % [(attp.damage - before_att) / 10, bk["n"]])
			if bk["k"] == "poison_back" and not attp.has_condition("poisoned"):
				bad.append("el atacante no quedó envenenado")
			if bk["k"] == "immune":
				for c in bk["conds"]:
					if Abilities.can_have_condition(g, dfn, c):
						bad.append("puede quedar %s" % c)
	print("%s\t%s\t%s\t%s\t%s\t%s\t%s" % ["OK" if bad.is_empty() else "MAL", id, CardDB.card_name(id), ab["name"], bk["k"], "; ".join(bad), str(ab.get("text", "")).replace("\n", " ")])
