class_name CardDB
extends RefCounted
## Base de datos de cartas (solo lectura). Se carga una vez desde data/cards_adv.json.

const DEFAULT_PATH := "res://data/cards_adv.json"
## Cartas exclusivas de Japón (set "jpx"): solo legales en formatos personalizados con la
## opción marcada. "date" es cuándo salió en Japón (solo informativo); "play_mark", si tiene
## la marca PLAY (la busca Pokémon Card Fan).
const JPX_PATH := "res://data/cards_jpx.json"
## Lugar del nombre del dueño en las cartas PLAY ("____'s Jirachi"): al dibujarse se cambia
## por el nombre del jugador (duel.gd, owner_name()).
const BLANK_OWNER := "____"

## Nombre japonés de cada set de la era ADV.
const SET_NAMES_JP := {
	"ex1": "ADV Expansion Pack", "ex2": "Miracle of the Desert", "ex3": "Rulers of the Heavens",
	"ex4": "Magma VS Aqua", "ex5": "Undone Seal",
}

static var _cards: Dictionary = {}


static func load_db(path: String = DEFAULT_PATH) -> void:
	if not _cards.is_empty():
		return
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "Could not open " + path)
	var arr: Array = JSON.parse_string(f.get_as_text())
	for c in arr:
		_cards[c["id"]] = c
	if path == DEFAULT_PATH and FileAccess.file_exists(JPX_PATH):
		var fj := FileAccess.open(JPX_PATH, FileAccess.READ)
		var jx = JSON.parse_string(fj.get_as_text())
		if jx is Array:
			for c in jx:
				_cards[c["id"]] = c


static func count() -> int:
	return _cards.size()


static func all_ids() -> Array:
	return _cards.keys()


static func get_card(id: String) -> Dictionary:
	return _cards.get(id, {})


static func card_name(id: String) -> String:
	return get_card(id).get("name", "?")


static func subtypes(id: String) -> Array:
	return get_card(id).get("subtypes", [])


static func is_pokemon(id: String) -> bool:
	return get_card(id).get("supertype", "") == "Pokémon"


static func is_trainer(id: String) -> bool:
	return get_card(id).get("supertype", "") == "Trainer"


static func is_energy(id: String) -> bool:
	return get_card(id).get("supertype", "") == "Energy"


static func is_basic_energy(id: String) -> bool:
	return is_energy(id) and "Basic" in subtypes(id)


## Los Pokémon Bebé de la era e-Card (Pichu, Magby...) "cuentan como Pokémon Básico".
static func is_basic_pokemon(id: String) -> bool:
	return is_pokemon(id) and ("Basic" in subtypes(id) or "Baby" in subtypes(id))


static func is_baby(id: String) -> bool:
	return is_pokemon(id) and "Baby" in subtypes(id)


## En qué Básicos evoluciona cada Bebé ("Evolves into Pikachu": se pone Pikachu encima).
const BABY_INTO := {"Pichu": ["Pikachu"], "Magby": ["Magmar"], "Elekid": ["Electabuzz"], "Smoochum": ["Jynx"],
		"Tyrogue": ["Hitmonlee", "Hitmonchan", "Hitmontop"], "Cleffa": ["Clefairy"], "Igglybuff": ["Jigglypuff"]}


## ¿El Básico "basic_id" se puede poner encima del Bebé "baby_id"?
static func evolves_onto_baby(basic_id: String, baby_id: String) -> bool:
	return is_baby(baby_id) and "Basic" in subtypes(basic_id) \
			and evo_name(card_name(basic_id)) in BABY_INTO.get(evo_name(card_name(baby_id)), [])


## Fósiles: Entrenadores que se juegan como Pokémon Básicos.
static func is_fossil(id: String) -> bool:
	return is_trainer(id) and get_card(id).has("hp")


## Lo que se puede bajar a la Banca desde la mano.
static func is_playable_basic(id: String) -> bool:
	return is_basic_pokemon(id) or is_fossil(id)


static func is_evolution(id: String) -> bool:
	return is_pokemon(id) and ("Stage 1" in subtypes(id) or "Stage 2" in subtypes(id))


## Las frases de reglas que se repiten en todas las cartas de un tipo (Supporter, Estadio,
## Herramienta, MT): se separan del efecto propio de la carta. Devuelve [efecto, reglas].
const RULE_SENTENCES := [
	"(?i)^You can play only (one|1) Supporter card each turn\\.$",
	"(?i)^When you play this card, put it next to your Active Pokémon\\.$",
	"(?i)^When your turn ends, discard this card\\.$",
	"(?i)^This card stays in play when you play it\\.$",
	"(?i)^Discard this card if another Stadium card comes into play\\.$",
	"(?i)^If another card with the same name is in play, you can't play this card\\.$",
	"(?i)^Attach this card to 1 of your (Evolved )?Pokémon( \\([^)]*\\))? in play\\.$",
	"(?i)^That Pokémon may use this card's attack instead of its own\\.$",
	"(?i)^At the end of your turn, discard [^.]*Technical Machine[^.]*\\.$",
	"(?i)^Attach [^.]* to 1 of your Pokémon that doesn't (already )?have a Pokémon Tool attached to it\\.$",
]
static var _rule_rx: Array = []


static func split_rules(text: String) -> Array:
	if _rule_rx.is_empty():
		for pat in RULE_SENTENCES:
			var rx := RegEx.new()
			rx.compile(pat)
			_rule_rx.append(rx)
	var sent := RegEx.new()
	sent.compile("[^.!]*[.!]+(\\s|$)|[^.!]+$")
	var eff: Array = []
	var rules: Array = []
	for m in sent.search_all(text):
		var t := m.get_string().strip_edges()
		if t == "":
			continue
		if _rule_rx.any(func(rx): return rx.search(t) != null):
			rules.append(t)
		else:
			eff.append(t)
	return [" ".join(eff), " ".join(rules)]


static func is_supporter(id: String) -> bool:
	return is_trainer(id) and "Supporter" in subtypes(id)


static func is_stadium(id: String) -> bool:
	return is_trainer(id) and "Stadium" in subtypes(id)


static func is_pokemon_tool(id: String) -> bool:
	return is_trainer(id) and "Pokémon Tool" in subtypes(id)


static func is_tm(id: String) -> bool:
	return is_trainer(id) and "Technical Machine" in subtypes(id)


static func is_ex(id: String) -> bool:
	# (las promos de Nintendo traen "EX" en mayúscula: también son Pokémon-ex de la era)
	var st := subtypes(id)
	return "ex" in st or "EX" in st


## Pokémon δ (Delta Species): "que tiene δ en su carta".
## Holon Veil (Ampharos δ) hace que las cartas de Pokémon de su dueño cuenten como δ
## (lo actualiza Abilities.refresh).
static var veil_delta := {}


static func is_delta(id: String) -> bool:
	return card_name(id).contains("δ") or veil_delta.has(id)


## Texto de la carta (recuadro de reglas) de los Pokémon Holon's que van como Energía.
static func holon_energy_text(id: String) -> String:
	if card_name(id) in ["Holon's Magnemite", "Holon's Voltorb"]:
		return "You may attach this as an Energy card from your hand to 1 of your Pokémon. While attached, this card is a Special Energy card and provides Colorless Energy."
	return "You may attach this as an Energy card from your hand to 1 of your Pokémon that already has an Energy card attached to it. When you attach this card, return an Energy card attached to that Pokémon to your hand. While attached, this card is a Special Energy card and provides every type of Energy but 2 Energy at a time. (Has no effect other than providing Energy.)"


## Pokémon Holon's que se pueden unir como Energía desde la mano.
static func is_holon_energy(id: String) -> bool:
	return is_pokemon(id) and card_name(id).begins_with("Holon's ")


static func is_star(id: String) -> bool:
	return "Star" in subtypes(id)


## "Pokémon con dueño": Team Aqua's, Team Magma's, Rocket's...
static func has_owner(id: String) -> bool:
	return card_name(id).contains("'s ")


## Pokémon LV.X (Diamond & Pearl): se pone sobre el Pokémon Activo del mismo nombre
## ("subir de nivel", cuenta como evolucionar). No es una carta de Evolución.
static func is_level_up(id: String) -> bool:
	return is_pokemon(id) and "Level-Up" in subtypes(id)


static func stage(id: String) -> int:
	var s := subtypes(id)
	if "Level-Up" in s:       # la Fase de su nivel anterior (Empoleon LV.X es Fase 2)
		var prev := find(evolves_from(id))
		return stage(prev) if prev != "" and prev != id else 0
	if "Stage 2" in s:
		return 2
	if "Stage 1" in s:
		return 1
	return 0


static func evolves_from(id: String) -> String:
	return get_card(id).get("evolves_from", "")


## Nombre de archivo para una carta: Windows no admite "?" (Unown ? es ex10-question).
static func file_id(id: String) -> String:
	return id.replace("?", "question")


## La δ no forma parte del nombre para evolucionar: Charmeleon δ va sobre cualquier
## Charmander (con δ o sin), y Fearow sobre Spearow δ.
static func evo_name(n: String) -> String:
	return n.replace(" δ", "").replace("δ", "").strip_edges()


## Nombre para el límite de 4 copias: Charmander δ cuenta como Charmander y un Pokémon LV.X
## tiene el mismo nombre que el Pokémon del que sube de nivel (Empoleon LV.X = Empoleon).
static func deck_name(n: String) -> String:
	return evo_name(n).trim_suffix(" LV.X")


## ¿La carta evo evoluciona de un Pokémon que se llama base_name?
static func evolves_onto(evo: String, base_name: String) -> bool:
	var f := evolves_from(evo)
	if base_name == "Buried Fossil":          # "evoluciona" con lo que evoluciona de Mysterious Fossil
		base_name = "Mysterious Fossil"
	if f == "":
		return false
	if evo_name(f) == evo_name(base_name):
		return true
	# "Evolves from Scyther or Scyther ex": las cartas que dicen "evoluciona de X ex" también
	# evolucionan de X (Scizor ex, Blissey ex de Unseen Forces)
	return f.ends_with(" ex") and evo_name(f.trim_suffix(" ex")) == evo_name(base_name)


static func types(id: String) -> Array:
	return get_card(id).get("types", [])


static func hp(id: String) -> int:
	return int(get_card(id).get("hp", 0))


## Tipo que da una Energía básica: "Fire Energy" -> "Fire"
static func basic_energy_type(id: String) -> String:
	return card_name(id).replace(" Energy", "")


## Busca el id de una carta por nombre (primera coincidencia, opcionalmente en un set).
static func find(card_name_: String, set_prefix: String = "") -> String:
	for id in _cards:
		if _cards[id]["name"] == card_name_ and (set_prefix == "" or id.begins_with(set_prefix + "-")):
			return id
	return ""


static func set_of(id: String) -> String:
	return id.split("-")[0]
