extends SceneTree
## Auditoría de comportamiento de los ataques: arma una mesa controlada, usa el ataque con todas
## las monedas en cara y después con todas en cruz, y compara lo que pasó con lo que dice el
## texto de la carta. Solo mira los textos de forma conocida (los patrones de abajo, leídos del
## texto original y no del motor), así lo que dice "MAL" es una diferencia real.
##
## Uso: godot --headless -s res://tests/audit_behavior.gd -- [desde] [hasta]
## Salida: una línea por ataque probado: OK / MAL / ERROR, con lo esperado y lo obtenido.

var BASIC := {}
var DUMMIES: Array = []
var EX_DUMMIES: Array = []          # Básicos sin habilidades, para defender y llenar Bancas
const CONDS := {"Asleep": "asleep", "Burned": "burned", "Confused": "confused", "Paralyzed": "paralyzed", "Poisoned": "poisoned"}


func _init() -> void:
	CardDB.load_db()
	for id in CardDB.all_ids():
		if CardDB.is_basic_energy(id) and not BASIC.has(CardDB.basic_energy_type(id)):
			BASIC[CardDB.basic_energy_type(id)] = id
	for id in CardDB.all_ids():
		var c := CardDB.get_card(id)
		if CardDB.is_ex(id) and CardDB.is_basic_pokemon(id) and c.get("abilities", []).is_empty() and int(c.get("hp", 0)) >= 100:
			EX_DUMMIES.append(id)
		if CardDB.is_basic_pokemon(id) and c.get("abilities", []).is_empty() and int(c.get("hp", 0)) >= 100 \
				and not CardDB.is_ex(id) and not id.begins_with("dp"):
			# primero los que tienen un ataque de daño simple (para jugar el turno del rival)
			if not c.get("attacks", []).is_empty() and str(c["attacks"][0].get("text", "")) == "" \
					and _re("^\\d+$").search(str(c["attacks"][0].get("damage", ""))) != null:
				DUMMIES.push_front(id)
			else:
				DUMMIES.append(id)
	DUMMIES.append_array(EX_DUMMIES)      # (de último: si no hay otro sin Debilidad ni Resistencia)
	var args := OS.get_cmdline_user_args()
	var from := int(args[0]) if args.size() > 0 else 0
	var upto := int(args[1]) if args.size() > 1 else 999999
	var k := -1
	for id in CardDB.all_ids():
		if not CardDB.is_pokemon(id):
			continue
		for ai in CardDB.get_card(id).get("attacks", []).size():
			k += 1
			if k < from or k >= upto:
				continue
			_check(id, ai)
	quit()


# ---------------------------------------------------------------------------
# Lo que dice el texto
# ---------------------------------------------------------------------------

func _norm(id: String, t: String) -> String:
	var cn := CardDB.card_name(id)
	for v in [cn, cn.replace(" ★", " Star"), cn.replace(" δ", ""), cn.replace(" LV.X", "")]:
		t = t.replace(v, "NAME")
	t = t.replace("this Pokémon", "NAME")
	t = RegEx.create_from_string("\\s*\\([^)]*\\)").sub(t, "", true)
	return RegEx.create_from_string("\\s+").sub(t, " ", true).strip_edges()


func _re(p: String) -> RegEx:
	return RegEx.create_from_string(p)


## Devuelve lo esperado: {"cara": {...}, "cruz": {...}} con claves def_dmg, self_dmg, cond,
## energy_lost, draw, bench_each; o {} si el texto no es de un patrón conocido.
func _expect(id: String, atk: Dictionary) -> Dictionary:
	var dt := str(atk.get("damage", ""))
	var t := _norm(id, str(atk.get("text", "")))
	var base := 0
	var dm := _re("^(\\d+)([+×x\\-]?)$").search(dt)
	if dt != "":
		if dm == null:
			return {}
		base = int(dm.get_string(1))
	var kind := dm.get_string(2) if dm != null else ""
	# contadores que la mesa le pone al atacante cuando hace falta daño propio (30, o menos si no le entra)
	var own := mini(3, (int(CardDB.get_card(id).get("hp", 40)) - 10) / 10)
	var e := {"def_dmg": base, "self_dmg": 0, "cond": "", "energy_lost": 0, "draw": 0, "bench_each": 0}
	if t == "":
		if kind != "":
			return {}
		return {"cara": e, "cruz": e.duplicate(), "pat": "plain"}
	var m: RegExMatch
	m = _re("^The Defending Pokémon is now (Asleep|Burned|Confused|Paralyzed|Poisoned)\\.$").search(t)
	if m != null and kind == "":
		e["cond"] = CONDS[m.get_string(1)]
		return {"cara": e, "cruz": e.duplicate(), "pat": "cond"}
	m = _re("^Flip a coin\\. If heads, the Defending Pokémon is now (Asleep|Burned|Confused|Paralyzed|Poisoned)\\.$").search(t)
	if m != null and kind == "":
		var h := e.duplicate()
		h["cond"] = CONDS[m.get_string(1)]
		return {"cara": h, "cruz": e, "pat": "cond_moneda"}
	m = _re("^Flip a coin\\. If tails, this attack does nothing\\.$").search(t)
	if m != null and kind == "":
		var tl := e.duplicate()
		tl["def_dmg"] = 0
		return {"cara": e, "cruz": tl, "pat": "nada_cruz"}
	m = _re("^Flip (\\d+) coins\\. This attack does (\\d+)(?: damage)? times the number of heads\\.$").search(t)
	if m != null and kind in ["×", "x", ""] and int(m.get_string(2)) == base:
		var h2 := e.duplicate()
		h2["def_dmg"] = base * int(m.get_string(1))
		var t2 := e.duplicate()
		t2["def_dmg"] = 0
		return {"cara": h2, "cruz": t2, "pat": "por_caras"}
	m = _re("^Flip a coin\\. If heads, this attack does (\\d+) damage plus (\\d+) more damage\\.$").search(t)
	if m == null:
		m = _re("^Flip a coin\\. If heads, this attack does ()(\\d+) more damage\\.$").search(t)
	if m != null and kind in ["+", ""]:
		var h3 := e.duplicate()
		h3["def_dmg"] = base + int(m.get_string(2))
		return {"cara": h3, "cruz": e, "pat": "mas_cara"}
	m = _re("^NAME does (\\d+) damage to itself\\.$").search(t)
	if m != null and kind == "":
		e["self_dmg"] = int(m.get_string(1))
		return {"cara": e, "cruz": e.duplicate(), "pat": "auto_dano"}
	m = _re("^Flip a coin\\. If tails, NAME does (\\d+) damage to itself\\.$").search(t)
	if m != null and kind == "":
		var t4 := e.duplicate()
		t4["self_dmg"] = int(m.get_string(1))
		return {"cara": e, "cruz": t4, "pat": "auto_dano_cruz"}
	m = _re("^Discard (a|an|\\d+) (?:basic )?(?:(Fire|Water|Grass|Lightning|Psychic|Fighting|Darkness|Metal) )?Energy(?: card)?s? attached to NAME\\.$").search(t)
	if m != null and kind == "":
		var n := 1 if m.get_string(1) in ["a", "an"] else int(m.get_string(1))
		e["energy_lost"] = n
		return {"cara": e, "cruz": e.duplicate(), "pat": "descarta_energia", "prep": {"extra_energy": m.get_string(2)}}
	m = _re("^Draw (a card|\\d+ cards)\\.$").search(t)
	if m != null and kind == "":
		e["draw"] = 1 if m.get_string(1) == "a card" else int(m.get_string(1).split(" ")[0])
		return {"cara": e, "cruz": e.duplicate(), "pat": "roba"}
	m = _re("^(?:This attack )?[Dd]oes (\\d+) damage to each of your opponent's Benched Pokémon\\.$").search(t)
	if m != null and kind == "":
		e["bench_each"] = int(m.get_string(1))
		return {"cara": e, "cruz": e.duplicate(), "pat": "banca_rival"}
	m = _re("^Flip a coin\\. If heads, the Defending Pokémon is now (Asleep|Confused|Paralyzed|Poisoned|Burned)\\. If tails, the Defending Pokémon is now (Asleep|Confused|Paralyzed|Poisoned|Burned)\\.$").search(t)
	if m != null and kind == "":
		var h5 := e.duplicate()
		h5["cond"] = CONDS[m.get_string(1)]
		var t5 := e.duplicate()
		t5["cond"] = CONDS[m.get_string(2)]
		return {"cara": h5, "cruz": t5, "pat": "cond_cara_cruz"}
	m = _re("^Flip a coin\\. If heads, the Defending Pokémon is now Paralyzed\\. If tails, NAME does (\\d+) damage to itself\\.$").search(t)
	if m != null and kind == "":
		var h6 := e.duplicate()
		h6["cond"] = "paralyzed"
		var t6 := e.duplicate()
		t6["self_dmg"] = int(m.get_string(1))
		return {"cara": h6, "cruz": t6, "pat": "para_o_auto"}
	m = _re("^Remove (\\d+|all) damage counters? from NAME\\.$").search(t)
	if m == null:
		m = _re("^Heal (\\d+) damage from NAME\\.$").search(t)
	if m != null and kind == "":
		var v := m.get_string(1)
		e["heal"] = 999 if v == "all" else (int(v) * (10 if t.begins_with("Remove") else 1))
		return {"cara": e, "cruz": e.duplicate(), "pat": "cura_propia"}
	# Elegís 1 Pokémon del rival: en total recibe N (las Bancas no tienen Debilidad/Resistencia)
	m = _re("^Choose 1 of your opponent's (Benched )?Pokémon\\. This attack does (\\d+) damage to that Pokémon\\.(?: This attack's damage isn't affected by Weakness(?:, Resistance, Poké-Powers, Poké-Bodies, or any other effects on that Pokémon| or Resistance)\\.)?$").search(t)
	if m != null and kind == "":
		e["opp_total"] = base + int(m.get_string(2))
		e["def_dmg"] = -1     # (no importa a cuál)
		return {"cara": e, "cruz": e.duplicate(), "pat": "elige_rival"}
	m = _re("^Does (\\d+) damage to 1 of your opponent's Benched Pokémon\\.$").search(t)
	if m != null and kind == "":
		e["opp_total"] = base + int(m.get_string(1))
		e["def_dmg"] = -1
		return {"cara": e, "cruz": e.duplicate(), "pat": "banca_uno"}
	m = _re("^Does (\\d+) damage to each of your opponent's Pokémon\\.$").search(t)
	if m != null and kind == "":
		e["def_dmg"] = int(m.get_string(1))
		e["bench_each"] = int(m.get_string(1))
		return {"cara": e, "cruz": e.duplicate(), "pat": "todos_rival"}
	m = _re("^(?:Does (\\d+) damage to each Defending Pokémon\\.)$").search(t)
	if m != null and kind == "":
		e["def_dmg"] = int(m.get_string(1))
		return {"cara": e, "cruz": e.duplicate(), "pat": "cada_defensor"}
	if _re("^This attack's damage (isn't|is not) affected by (Resistance|Weakness, Resistance, Poké-Powers, Poké-Bodies, or any other effects on the Defending Pokémon|Weakness or Resistance)\\.$").search(t) != null and kind == "":
		return {"cara": e, "cruz": e.duplicate(), "pat": "ignora_wr"}
	# Daño propio de 30 (la mesa le pone 3 contadores)
	m = _re("^Does (\\d+) damage plus (\\d+) more damage for each damage counter on NAME\\.$").search(t)
	if m != null and kind in ["+", ""]:
		e["def_dmg"] = base + int(m.get_string(2)) * own
		return {"cara": e, "cruz": e.duplicate(), "pat": "por_contador_propio", "prep": {"self_dmg": 30}}
	m = _re("^(?:This attack does|Does) (\\d+) damage times the number of damage counters on NAME\\.$").search(t)
	if m != null and kind in ["×", "x", ""]:
		e["def_dmg"] = base * own
		return {"cara": e, "cruz": e.duplicate(), "pat": "x_contador_propio", "prep": {"self_dmg": 30}}
	m = _re("^If the Defending Pokémon is (?:a )?(Pokémon-ex|an Evolved Pokémon|a Basic Pokémon), this attack does (\\d+) damage plus (\\d+) more damage\\.$").search(t)
	if m != null and kind in ["+", ""]:
		if m.get_string(1) == "a Basic Pokémon":
			e["def_dmg"] = base + int(m.get_string(3))
		return {"cara": e, "cruz": e.duplicate(), "pat": "si_defensor"}
	m = _re("^Flip a coin until you get tails\\. This attack does (\\d+) damage times the number of heads\\.$").search(t)
	if m != null and kind in ["×", "x", ""]:
		var h7 := e.duplicate()
		h7["def_dmg"] = base * 3
		var t7 := e.duplicate()
		t7["def_dmg"] = 0
		return {"cara": h7, "cruz": t7, "pat": "hasta_cruz", "prep": {"coins_cara": [true, true, true, false]}}
	m = _re("^Flip (\\d+) coins\\. This attack does (\\d+) damage plus (\\d+) more damage for each heads\\.$").search(t)
	if m != null and kind in ["+", ""]:
		var h8 := e.duplicate()
		h8["def_dmg"] = base + int(m.get_string(3)) * int(m.get_string(1))
		return {"cara": h8, "cruz": e, "pat": "mas_por_cara"}
	m = _re("^Flip a coin\\. If tails, discard (?:a|an) (?:(Fire|Water|Grass|Lightning|Psychic|Fighting|Darkness|Metal) )?Energy(?: card)? attached to NAME\\.$").search(t)
	if m != null and kind == "":
		var t9 := e.duplicate()
		t9["energy_lost"] = 1
		return {"cara": e, "cruz": t9, "pat": "descarta_cruz", "prep": {"extra_energy": m.get_string(1)}}
	m = _re("^Each Defending Pokémon is now (Asleep|Burned|Confused|Paralyzed|Poisoned)\\.$").search(t)
	if m != null and kind == "":
		e["cond"] = CONDS[m.get_string(1)]
		return {"cara": e, "cruz": e.duplicate(), "pat": "cond_cada"}
	m = _re("^Flip a coin\\. If heads, each Defending Pokémon is now (Asleep|Burned|Confused|Paralyzed|Poisoned)\\.$").search(t)
	if m != null and kind == "":
		var h10 := e.duplicate()
		h10["cond"] = CONDS[m.get_string(1)]
		return {"cara": h10, "cruz": e, "pat": "cond_cada_moneda"}
	m = _re("^Flip a coin\\. If heads, discard (?:an|1) Energy(?: card)? attached to the Defending Pokémon\\.$").search(t)
	if m != null and kind == "":
		var h11 := e.duplicate()
		h11["def_energy_lost"] = 1
		return {"cara": h11, "cruz": e, "pat": "descarta_defensor_cara", "prep": {"def_energy": 1}}
	m = _re("^Discard (?:an|1) Energy(?: card)? attached to the Defending Pokémon\\.$").search(t)
	if m != null and kind == "":
		e["def_energy_lost"] = 1
		return {"cara": e, "cruz": e.duplicate(), "pat": "descarta_defensor", "prep": {"def_energy": 1}}
	m = _re("^The Defending Pokémon is now Poisoned\\. Put (\\d+) damage counters instead of 1 on the Defending Pokémon between turns\\.$").search(t)
	if m != null and kind == "":
		e["cond"] = "poisoned"
		e["poison"] = int(m.get_string(1))
		return {"cara": e, "cruz": e.duplicate(), "pat": "veneno_n"}
	m = _re("^Search your discard pile for (?:a|an) (?:basic )?(?:(Fire|Water|Grass|Lightning|Psychic|Fighting|Darkness|Metal) )?Energy card and attach it to NAME\\.$").search(t)
	if m != null and kind == "":
		e["energy_lost"] = -1
		return {"cara": e, "cruz": e.duplicate(), "pat": "energia_del_descarte"}
	m = _re("^Search your deck for a Basic Pokémon and put it onto your Bench\\. Shuffle your deck afterward\\.$").search(t)
	if m != null and kind == "":
		e["my_bench_add"] = 1
		return {"cara": e, "cruz": e.duplicate(), "pat": "llama_familia"}
	m = _re("^Your opponent switches the Defending Pokémon with 1 of his or her Benched Pokémon(?:, if any)?\\.$").search(t)
	if m != null and kind == "":
		e["switched"] = true
		return {"cara": e, "cruz": e.duplicate(), "pat": "rival_cambia"}
	m = _re("^(?:This attack does|Does) (\\d+) damage plus (\\d+) more damage for each damage counter on the Defending Pokémon\\.$").search(t)
	if m != null and kind in ["+", ""]:
		e["def_dmg"] = base + int(m.get_string(2)) * 2
		return {"cara": e, "cruz": e.duplicate(), "pat": "por_contador_defensor", "prep": {"def_pre": 20}}
	m = _re("^(?:This attack does|Does) (\\d+) damage plus (\\d+) more damage for each Energy(?: card)? attached to (NAME|the Defending Pokémon)\\.$").search(t)
	if m != null and kind in ["+", ""]:
		var nE := _energy_count(atk) if m.get_string(3) == "NAME" else 2
		e["def_dmg"] = base + int(m.get_string(2)) * nE
		return {"cara": e, "cruz": e.duplicate(), "pat": "por_energia", "prep": {"def_energy": 2}}
	m = _re("^(?:This attack does|Does) (\\d+) damage times the amount of Energy attached to (NAME|the Defending Pokémon)\\.$").search(t)
	if m != null and kind in ["×", "x", ""]:
		var nE2 := _energy_count(atk) if m.get_string(2) == "NAME" else 2
		e["def_dmg"] = base * nE2
		return {"cara": e, "cruz": e.duplicate(), "pat": "x_energia", "prep": {"def_energy": 2}}
	m = _re("^If the Defending Pokémon (?:is affected by a Special Condition|already has any damage counters on it|has any damage counters on it|is (?:Asleep|Burned|Confused|Paralyzed|Poisoned)), this attack does (\\d+) damage plus (\\d+) more damage\\.$").search(t)
	if m != null and kind in ["+", ""]:
		return {"cara": e, "cruz": e.duplicate(), "pat": "si_defensor_sin"}
	m = _re("^(?:Flip a coin\\. If heads, )?[Tt]he Defending Pokémon is now (Asleep|Burned|Confused|Paralyzed|Poisoned) and (Asleep|Burned|Confused|Paralyzed|Poisoned)\\.$").search(t)
	if m != null and kind == "":
		var both := [CONDS[m.get_string(1)], CONDS[m.get_string(2)]]
		both.sort()
		var h12 := e.duplicate()
		h12["cond"] = " ".join(both)
		return {"cara": h12, "cruz": h12.duplicate() if not t.begins_with("Flip") else e, "pat": "dos_cond"}
	m = _re("^(Flip a coin\\. If tails, )?[Pp]ut (\\d+|a) damage counters? on NAME\\.$").search(t)
	if m != null and kind == "":
		var nn := 1 if m.get_string(2) == "a" else int(m.get_string(2))
		var t13 := e.duplicate()
		t13["self_dmg"] = 10 * nn
		return {"cara": e if m.get_string(1) != "" else t13, "cruz": t13, "pat": "contadores_propios"}
	m = _re("^Does (\\d+) damage to each Benched Pokémon\\.$").search(t)
	if m != null and kind == "":
		e["bench_each"] = int(m.get_string(1))
		e["my_bench_each"] = int(m.get_string(1))
		return {"cara": e, "cruz": e.duplicate(), "pat": "todas_las_bancas"}
	m = _re("^Does (\\d+) damage minus (\\d+) damage for each damage counter on NAME\\.$").search(t)
	if m != null and kind in ["-", ""]:
		e["def_dmg"] = maxi(0, base - int(m.get_string(2)) * own)
		return {"cara": e, "cruz": e.duplicate(), "pat": "menos_por_contador", "prep": {"self_dmg": 30}}
	m = _re("^Does (\\d+) damage to (\\d+) of your opponent's Benched Pokémon\\.$").search(t)
	if m != null and kind == "":
		e["opp_total"] = base + int(m.get_string(1)) * mini(2, int(m.get_string(2)))
		e["def_dmg"] = -1
		return {"cara": e, "cruz": e.duplicate(), "pat": "banca_varios"}
	m = _re("^Flip a coin\\. If heads, this attack does (\\d+) damage plus (\\d+) more damage\\. If tails, this attack does (\\d+) damage and the Defending Pokémon is now (Asleep|Burned|Confused|Paralyzed|Poisoned)\\.$").search(t)
	if m != null and kind in ["+", ""]:
		var h14 := e.duplicate()
		h14["def_dmg"] = base + int(m.get_string(2))
		var t14 := e.duplicate()
		t14["cond"] = CONDS[m.get_string(4)]
		return {"cara": h14, "cruz": t14, "pat": "cara_mas_cruz_cond"}
	return {}


## Energías que la mesa le pone al atacante: el costo del ataque más una de sobra.
func _energy_count(atk: Dictionary) -> int:
	return atk.get("cost", []).size() + 1


# ---------------------------------------------------------------------------
# La mesa
# ---------------------------------------------------------------------------

func _dummy_for(att_types: Array) -> String:
	for d in DUMMIES:
		var c := CardDB.get_card(d)
		var bad := false
		for t in att_types:
			if t in c.get("weaknesses", []) or t in c.get("resistances", []):
				bad = true
		if not bad:
			return d
	return ""


func _setup(id: String, atk: Dictionary, prep: Dictionary = {}) -> Game:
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
	if g.phase != "main":
		return null
	var me := g.current_player()
	var opp := g.opponent_player()
	g.turn_number = maxi(g.turn_number, 5)
	me.turns_taken = maxi(me.turns_taken, 3)
	var p := PokemonInPlay.new(id, 0)
	var types: Array = CardDB.types(id)
	var main_t: String = types[0] if not types.is_empty() and BASIC.has(types[0]) else "Water"
	for c in atk.get("cost", []):
		p.energy.append(BASIC.get(c if c != "Colorless" else main_t, BASIC["Water"]))
	p.energy.append(BASIC[main_t])          # una de sobra (para "Discard an Energy")
	if str(prep.get("extra_energy", "")) != "":
		p.energy.append(BASIC[prep["extra_energy"]])
	p.damage = int(prep.get("self_dmg", 30 if p.max_hp() > 40 else 0))  # algo de daño (para curas)
	if p.damage >= p.max_hp():
		p.damage = p.max_hp() - 10
	me.active = p
	var dd := _dummy_for(types)
	if dd == "":
		return null
	opp.active = PokemonInPlay.new(dd, 0)
	opp.active.damage = int(prep.get("def_pre", 0))
	for i in int(prep.get("def_energy", 0)):
		var cst: Array = opp.active.attacks()[0].get("cost", [])
		var ct: String = cst[i] if i < cst.size() and BASIC.has(cst[i]) else "Water"
		opp.active.energy.append(BASIC[ct])
	# Energías básicas en tu descarte (para "Search your discard pile for ... Energy")
	for t in BASIC:
		me.discard.append(BASIC[t])
	me.bench.clear()
	opp.bench.clear()
	for i in 2:
		me.bench.append(PokemonInPlay.new(dd, 0))
		opp.bench.append(PokemonInPlay.new(dd, 0))
	g.stadium = ""
	return g


func _snap(g: Game, me: PlayerState, opp: PlayerState, att: PokemonInPlay, dfn: PokemonInPlay) -> Dictionary:
	var cond := ""
	for c in ["asleep", "burned", "confused", "paralyzed", "poisoned"]:
		if dfn.has_condition(c):
			cond += c + " "
	var tot := 0
	for x in [dfn] + opp.bench:
		tot += x.damage
	return {"opp_total": tot, "def_energy": dfn.energy.size(), "poison": dfn.poison, "my_bench_n": me.bench.size(),
			"switched": opp.active != dfn,
			"def_dmg": dfn.damage, "self_dmg": att.damage, "cond": cond.strip_edges(), "energy": att.energy.size(),
			"def_ko": dfn.damage >= dfn.max_hp(),
			"hand": me.hand.size(), "bench": _dmg_map(opp.bench),
			"my_bench": _dmg_map(me.bench), "att_cond": att.conditions_text()}


func _dmg_map(arr: Array) -> Dictionary:
	var out := {}
	for x in arr:
		out[x] = x.damage
	return out


func _run(id: String, ai_i: int, heads: bool, prep: Dictionary = {}) -> Dictionary:
	var atk: Dictionary = CardDB.get_card(id)["attacks"][ai_i]
	var g := _setup(id, atk, prep)
	if g == null:
		return {"err": "sin mesa"}
	var me := g.current_player()
	var opp := g.opponent_player()
	var att := me.active
	var dfn := opp.active
	var acts := g.legal_actions().filter(func(a): return a["t"] == "attack" and int(a["a"]) == ai_i)
	if acts.is_empty():
		return {"err": "no se puede usar"}
	var before := _snap(g, me, opp, att, dfn)
	g.forced_coins = []
	if heads and prep.has("coins_cara"):
		g.forced_coins = prep["coins_cara"].duplicate()
	else:
		for i in 40:
			g.forced_coins.append(heads)
	var a: Dictionary = acts[0]
	g.with_ctx(a.get("ctx", null), func(): g._resolve_attack(int(a["a"]), int(a["tg"]), a.get("opt", false)))
	g._prune_choices()
	var guard := 0
	if not g._choices.is_empty():
		g._after_choices = ""
		g.phase = "choice"
	while g.phase == "choice" and guard < 40:
		guard += 1
		if g.pending_choice_kind() == "prize":
			break          # (un KO del Defensor: el Premio no es parte del efecto)
		var ch := g.legal_actions()
		if ch.is_empty():
			break
		g.apply(ch[0])
	var after := _snap(g, me, opp, att, dfn)
	return {"b": before, "a": after}


# ---------------------------------------------------------------------------
# Efectos en el turno siguiente: se juega el turno del rival (y el tuyo)
# ---------------------------------------------------------------------------

func _next_kind(id: String, atk: Dictionary) -> Dictionary:
	var t := _norm(id, str(atk.get("text", "")))
	var m: RegExMatch
	var coin := t.begins_with("Flip a coin. If heads, ")
	var t2 := t.trim_prefix("Flip a coin. If heads, ")
	if _re("^[Tt]he Defending Pokémon can't retreat (during|until the end of) your opponent's next turn\\.$").search(t2) != null:
		return {"k": "no_retreat", "coin": coin}
	if _re("^[Tt]he Defending Pokémon can't attack during your opponent's next turn\\.$").search(t2) != null:
		return {"k": "no_attack", "coin": coin}
	if _re("^(?:prevent all effects of an attack, including damage, done to NAME during your opponent's next turn|during your opponent's next turn, prevent all effects of attacks, including damage, done to NAME)\\.$").search(t2) != null:
		return {"k": "reduce", "n": 999, "coin": coin}
	m = _re("^During your opponent's next turn, any damage done to NAME by attacks is reduced by (\\d+)\\.$").search(t2)
	if m != null:
		return {"k": "reduce", "n": int(m.get_string(1)), "coin": coin}
	m = _re("^During your opponent's next turn, any damage done by attacks from the Defending Pokémon is reduced by (\\d+)\\.$").search(t2)
	if m != null:
		return {"k": "reduce", "n": int(m.get_string(1)), "coin": coin}
	if _re("^NAME can't attack during your next turn\\.$").search(t) != null:
		return {"k": "self_no_attack", "coin": false}
	if _re("^If the Defending Pokémon tries to attack during your opponent's next turn, your opponent flips a coin\\. If tails, that attack does nothing\\.$").search(t) != null:
		return {"k": "smokescreen", "coin": false}
	m = _re("^At the end of your opponent's next turn, the Defending Pokémon is now (Asleep|Burned|Confused|Paralyzed|Poisoned)\\.$").search(t)
	if m != null:
		return {"k": "later_cond", "cond": CONDS[m.get_string(1)], "coin": false}
	return {}


func _check_next(id: String, ai_i: int, atk: Dictionary) -> bool:
	var nk := _next_kind(id, atk)
	if nk.is_empty():
		return false
	var bad: Array = []
	for heads in [true, false]:
		var g := _setup(id, atk, {"def_energy": 4})
		if g == null:
			return false
		var me := g.current_player()
		var opp := g.opponent_player()
		var att := me.active
		var dfn := opp.active
		var acts := g.legal_actions().filter(func(a): return a["t"] == "attack" and int(a["a"]) == ai_i)
		if acts.is_empty():
			print("ERROR\t%s\t%s\t%s\tno se puede usar" % [id, CardDB.card_name(id), atk["name"]])
			return true
		g.forced_coins = [heads]
		g.apply(acts[0])          # el ataque y el fin del turno, como en una partida
		var guard := 0
		while g.phase == "choice" and guard < 20:
			guard += 1
			var ch := g.legal_actions()
			if ch.is_empty():
				break
			g.apply(ch[0])
		if g.current != opp.index or opp.active != dfn:
			print("ERROR\t%s\t%s\t%s\tno llegó el turno del rival" % [id, CardDB.card_name(id), atk["name"]])
			return true
		# Turno del rival (sin condiciones que molesten: el Defensor quedó como estaba)
		var active_on: bool = heads or not bool(nk["coin"])
		var oacts := g.legal_actions()
		var can_retreat: bool = oacts.any(func(a): return a["t"] == "retreat")
		var can_attack: bool = oacts.any(func(a): return a["t"] == "attack")
		match nk["k"]:
			"no_retreat":
				if can_retreat == active_on:
					bad.append("%s: retirada %s" % ["cara" if heads else "cruz", "permitida" if can_retreat else "bloqueada"])
			"no_attack":
				if can_attack == active_on:
					bad.append("%s: ataque del rival %s" % ["cara" if heads else "cruz", "permitido" if can_attack else "bloqueado"])
			"reduce", "smokescreen":
				var oa := oacts.filter(func(a): return a["t"] == "attack" and int(a["a"]) == 0)
				if oa.is_empty():
					bad.append("el rival no pudo atacar")
				else:
					var before: int = att.damage
					g.forced_coins = [false]       # (Smokescreen: cruz, el ataque no hace nada)
					g.with_ctx(oa[0].get("ctx", null), func(): g._resolve_attack(0, int(oa[0]["tg"]), oa[0].get("opt", false)))
					var printed := int(str(dfn.attacks()[0].get("damage", "0")))
					# Debilidad y Resistencia del atacante frente al ataque del rival
					for ty in dfn.types():
						if ty in att.data().get("weaknesses", []):
							printed *= 2
						if ty in att.data().get("resistances", []):
							printed = maxi(0, printed - 30)
					var want := printed
					if nk["k"] == "reduce" and active_on:
						want = maxi(0, printed - int(nk["n"]))
					if nk["k"] == "smokescreen":
						want = 0
					if att.damage - before != want and not (att.damage >= att.max_hp()):
						bad.append("%s: daño recibido %d (esperado %d)" % ["cara" if heads else "cruz", att.damage - before, want])
			"self_no_attack", "later_cond":
				g.forced_coins = [false, false, false, false]     # (que no se despierte en el chequeo)
				g.apply({"t": "end"})
				guard = 0
				while g.phase == "choice" and guard < 20:
					guard += 1
					var ch2 := g.legal_actions()
					if ch2.is_empty():
						break
					g.apply(ch2[0])
				if nk["k"] == "later_cond":
					if not dfn.has_condition(nk["cond"]):
						bad.append("el Defensor no quedó %s" % nk["cond"])
				else:
					var mine: bool = g.legal_actions().any(func(a): return a["t"] == "attack")
					if mine:
						bad.append("pudo atacar en el turno siguiente")
	print("%s\t%s\t%s\t%s\t%s\t%s\t%s" % ["OK" if bad.is_empty() else "MAL", id, CardDB.card_name(id), atk["name"], "turno_sig_" + nk["k"],
			"; ".join(bad), str(atk.get("damage", "")) + " " + str(atk.get("text", "")).replace("\n", " ")])
	return true


## Para los textos que no son de un patrón conocido: lo que el texto NO menciona no tiene
## que pasar (daño distinto al impreso, condiciones, daño propio, Bancas, Energías, mano).
func _generic(id: String, atk: Dictionary) -> Dictionary:
	var t := _norm(id, str(atk.get("text", "")))
	var dt := str(atk.get("damage", ""))
	var e := {"def_dmg": -1, "self_dmg": 0, "cond": "", "energy_lost": 0, "draw": 0, "bench_each": 0, "loose": {}}
	var L: Dictionary = e["loose"]
	if _re("damage|counter|coin|[Ff]lip|instead|nothing|[Pp]revent|Weakness|Resistance|Bench|each|[Ss]witch|Knock|KO|attach|Attach|Energy").search(t) == null \
			and _re("^\\d+$").search(dt) != null:
		e["def_dmg"] = int(dt)
	elif dt == "" and _re("damage|counter|Knock").search(t) == null:
		e["def_dmg"] = 0
	if _re("Asleep|Burned|Confused|Paralyzed|Poisoned|Special Condition|Defending Pokémon|[Ss]witch|Knock").search(t) != null:
		L["cond"] = true
	if _re("itself|NAME|counter|[Ss]witch|your Pokémon|your Active|each Active|all Pokémon|each Pokémon|Bench").search(t) != null:
		L["self"] = true
	if _re("Bench|each Pokémon|all Pokémon|your Pokémon|opponent's Pokémon|[Ss]witch|in play|each of").search(t) != null:
		L["bench"] = true
	if _re("Energy|[Ss]witch|[Dd]iscard|[Rr]eturn|shuffle|Shuffle|Knock").search(t) != null:
		L["energy"] = true
	if _re("hand|[Dd]raw|Prize|Knock|card").search(t) != null:
		L["hand"] = true
	return {"cara": e, "cruz": e.duplicate(true), "pat": "generico"}


func _check(id: String, ai_i: int) -> void:
	var atk: Dictionary = CardDB.get_card(id)["attacks"][ai_i]
	if _check_next(id, ai_i, atk):
		return
	var ex := _expect(id, atk)
	if ex.is_empty():
		ex = _generic(id, atk)
	# Con Poké-Body propio el daño puede cambiar a propósito: se avisa aparte
	var has_ab: bool = not CardDB.get_card(id).get("abilities", []).is_empty()
	var bad: Array = []
	for side in ["cara", "cruz"]:
		var r := _run(id, ai_i, side == "cara", ex.get("prep", {}))
		if r.has("err"):
			print("ERROR\t%s\t%s\t%s\t%s" % [id, CardDB.card_name(id), atk["name"], r["err"]])
			return
		var e: Dictionary = ex[side]
		var b: Dictionary = r["b"]
		var a: Dictionary = r["a"]
		var got_def: int = a["def_dmg"] - b["def_dmg"]
		if int(e["def_dmg"]) >= 0 and got_def != int(e["def_dmg"]):
			bad.append("%s: daño al Defensor %d (esperado %d)" % [side, got_def, e["def_dmg"]])
		var got_self: int = a["self_dmg"] - b["self_dmg"]
		var want_self: int = int(e["self_dmg"]) - mini(int(e.get("heal", 0)), int(b["self_dmg"]))
		var L: Dictionary = e.get("loose", {})
		if got_self != want_self and not L.has("self"):
			bad.append("%s: daño propio %+d (esperado %+d)" % [side, got_self, want_self])
		if a["cond"] != e["cond"] and not L.has("cond"):
			bad.append("%s: condición '%s' (esperado '%s')" % [side, a["cond"], e["cond"]])
		var lost: int = b["energy"] - a["energy"]
		if lost != int(e["energy_lost"]) and not L.has("energy"):
			bad.append("%s: Energías descartadas %d (esperado %d)" % [side, lost, e["energy_lost"]])
		var drew: int = a["hand"] - b["hand"]
		if a["def_ko"]:
			a["switched"] = e.get("switched", false)     # (KO: el rival manda otro y vos tomás un Premio)
			drew = int(e["draw"])
		if drew != int(e["draw"]) and not L.has("hand"):
			bad.append("%s: cartas robadas %d (esperado %d)" % [side, drew, e["draw"]])
		if not e.has("opp_total") and not L.has("bench"):     # (si elegís a quién, el total ya lo controla)
			for x in b["bench"]:
				if a["bench"].has(x) and a["bench"][x] - b["bench"][x] != int(e["bench_each"]):
					bad.append("%s: Banca rival %d (esperado %d)" % [side, a["bench"][x] - b["bench"][x], e["bench_each"]])
					break
		for x in b["my_bench"]:
			if a["my_bench"].has(x) and a["my_bench"][x] - b["my_bench"][x] != int(e.get("my_bench_each", 0)) and not L.has("bench"):
				bad.append("%s: daño a tu Banca" % side)
				break
		if e.has("opp_total") and a["opp_total"] - b["opp_total"] != int(e["opp_total"]):
			bad.append("%s: daño total al rival %d (esperado %d)" % [side, a["opp_total"] - b["opp_total"], e["opp_total"]])
		if b["def_energy"] - a["def_energy"] != int(e.get("def_energy_lost", 0)) and not L.has("energy"):
			bad.append("%s: Energías del Defensor descartadas %d (esperado %d)" % [side, b["def_energy"] - a["def_energy"], e.get("def_energy_lost", 0)])
		if e.has("poison") and a["poison"] != int(e["poison"]):
			bad.append("%s: contadores de veneno %d (esperado %d)" % [side, a["poison"], e["poison"]])
		if a["my_bench_n"] - b["my_bench_n"] != int(e.get("my_bench_add", 0)) and not L.has("bench"):
			bad.append("%s: tu Banca %+d (esperado %+d)" % [side, a["my_bench_n"] - b["my_bench_n"], e.get("my_bench_add", 0)])
		if bool(a["switched"]) != bool(e.get("switched", false)) and not L.has("cond"):
			bad.append("%s: cambio del Activo rival %s (esperado %s)" % [side, a["switched"], e.get("switched", false)])
		if a["att_cond"] != b["att_cond"] and not L.has("self"):
			bad.append("%s: condición propia '%s'" % [side, a["att_cond"]])
	var verdict := "OK" if bad.is_empty() else ("MAL_CON_BODY" if has_ab else "MAL")
	print("%s\t%s\t%s\t%s\t%s\t%s\t%s" % [verdict, id, CardDB.card_name(id), atk["name"], ex["pat"], "; ".join(bad),
			str(atk.get("damage", "")) + " " + str(atk.get("text", "")).replace("\n", " ")])
