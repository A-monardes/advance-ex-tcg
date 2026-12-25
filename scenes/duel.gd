extends Node2D
## Pantalla de duelo estilo GBA (240x160). Solo dibuja y lee el teclado:
## todas las reglas viven en engine/. El jugador humano es el Jugador 1.
##
## Controles: Flechas = mover · Z / Enter = aceptar · X / Esc = volver
##            Tab = registro · C = ver carta · ←/→ en el título = cambiar opción

## Poké-Powers cuya elección ("b"/"tg") es un Pokémon del rival.
const OPP_POWERS := Abilities.OPP_TARGET
const W := 240
const H := 160
const FONT_SIZE := 10   # letra pixel propia (fonts/gba.fnt): celdas de 10 px
const TEXT_BASE := 8    # línea de base del texto, desde el borde de arriba del renglón
const TEXT_H := 10      # alto que ocupa un renglón de texto en los recuadros
const LINE := 13        # renglones del cuadro de texto (como en los juegos de GBA)
const LINE_S := 11      # renglones de las listas (registro, mano, fichas)
const BOX_Y := 112
const VISIBLE_LINES := 3
const AI_DELAY := 1.3      # pausa entre jugadas de la IA (Z la adelanta)
## Todo va un poco más lento que antes (que se pueda seguir lo que hace el rival), y Z / A
## adelanta lo que se está viendo: el "turbo" dura hasta que termina esa jugada (si el rival
## está pensando, la próxima jugada sale ya y rápida).
const BASE_SPEED := 0.75
const TURBO_SPEED := 3.5
const INFO_IMG := 40       # imagen en la ficha de carta
const BANNER_W := 76       # arte completo (apaisado) arriba a la derecha de la ficha
const BANNER_H := 50
const SET_TOTAL := {"ex1": 109, "ex2": 100, "ex3": 97, "ex4": 95, "ex5": 101, "ex6": 112, "ex7": 109,
	"ex8": 107, "ex9": 106, "ex10": 115, "ex11": 113, "ex12": 92, "ex13": 110, "ex14": 100, "ex15": 101,
	"ex16": 108, "dp1": 130, "pop1": 17, "pop2": 17, "pop3": 17, "pop4": 17, "pop5": 17, "tk1": 10,
	"ecard1": 165, "ecard2": 147, "ecard3": 144}      # cartas numeradas de cada expansión (las promos no tienen)
const INFO_GAP := 5        # espacio entre ataques (y habilidades) en la ficha
const MENU_IMG := 40       # imagen junto al menú (igual que en la ficha)
const MENU_LINES := 3      # opciones visibles (la 4ª línea son las teclas)
const PORTRAIT := 30
const HD_SCALE := 4        # en modo "Nítido" las imágenes tienen 4 veces más píxeles (30x30 -> 120x120)
const SETTINGS_PATH := "user://ajustes.cfg"
const SPRITE_DIRS := ["res://sprites", "user://sprites"]
const C_POWER := Color("#8c1c1c")    # Poké-Power: rojo oscuro
const C_BODY := Color("#1c6a2c")     # Poké-Body: verde oscuro
const C_ENERGY_RULE := Color("#28488c")   # Pokémon Holon's: su uso como Energía
const ANIM_TIME := 1.0
const ANIM_IMPACT := 0.55
const ENERGY_TIME := 0.7    # segundos por Energía unida
const MARQUEE_HOLD := 0.9   # pausa al principio y al final del texto que se desplaza
const MARQUEE_STEP := 0.11  # segundos por letra
const SHUFFLE_TIME := 0.9
const DRAW_FLY := 0.45     # segundos que tarda cada carta robada en llegar a la mano
# Robo de 1 o 2 cartas tuyas: cada una sale del mazo al centro, se ve en primer plano y va a la mano
const CU_IN := 0.32
const CU_HOLD := 0.85
const CU_OUT := 0.32
const CU_MAX := 2          # con más cartas (la mano inicial, Professor Birch...) se ve el robo de siempre
const PRIZE_TIME := 2.4
const KO_TIME := 1.6
const TRAINER_TIME := 1.4  # carta de Entrenador mostrada en la mesa       # animación de fuera de combate
const BANNER_TIME := 1.2   # cartel de "¡Tu turno!"
const ANIM_SPEEDS := [1.0, 1.7, 2.6]
const ANIM_SPEED_NAMES := ["Normal", "Fast", "Very fast"]    # segundos por Premio (Z lo acelera)
const EVO_TIME := 2.0      # segundos por evolución
const EVO_FLASH := 0.575   # momento del destello final (fracción)
const COIN_TIME := 1.5     # segundos por moneda
const COIN_FAST := 0.25    # con Z

# Paleta estilo GBA: colores vivos, de 15 bits.
const C_BG := Color("#283858")
const C_FIELD := Color("#6c9cf0")
const C_LINE := Color("#405080")
const C_PANEL := Color("#f8f8f8")
const C_PANEL_DARK := Color("#d0d0c8")
const C_TEXT := Color("#484850")
const C_LIGHT := Color("#f8f8f8")
const C_DIM := Color("#8890a0")
const C_KEYS := Color("#8890a0")
const C_ACCENT := Color("#f8d030")
const C_SOURCE := Color("#58b0f0")   # Pokémon de donde sale algo (Energía que se mueve, retirada)
const C_HP_OK := Color("#58d080")
const C_HP_LOW := Color("#e04030")
const C_INK := Color("#202838")         # contornos
const C_SHADOW_L := Color("#d0d0c8")    # sombra de la letra oscura
const C_SHADOW_D := Color("#283048")    # sombra de la letra clara
const C_FRAME_OUT := Color("#283858")
const C_FRAME_MID := Color("#6890d0")
const C_FRAME_HI := Color("#a8c8f8")
const C_YELLOW := Color("#f8d830")      # borde de las cartas EX
const C_YELLOW_D := Color("#c09810")
const C_YELLOW_L := Color("#f8f0a0")
const TYPE_DARK := {"Fire": Color("#b83010"), "Water": Color("#1850b0"), "Grass": Color("#207820"),
		"Lightning": Color("#b08800"), "Psychic": Color("#703090"), "Fighting": Color("#804818"),
		"Darkness": Color("#282838"), "Metal": Color("#606878"), "Colorless": Color("#988f80")}
const TYPE_LIGHT := {"Fire": Color("#f8b088"), "Water": Color("#98c8f8"), "Grass": Color("#a8e888"),
		"Lightning": Color("#f8f090"), "Psychic": Color("#e0a8f0"), "Fighting": Color("#f0b888"),
		"Darkness": Color("#9898b0"), "Metal": Color("#e0e8f0"), "Colorless": Color("#f8f8f0")}
const TABLE_DIRS := ["res://fondos", "user://fondos"]   # fondos de mesa (PNG); se pueden agregar
const TABLE_NAMES := {"bosque": "Forest", "sabana": "Savanna", "desierto": "Desert", "ciudad": "City",
		"risco": "Cliff", "volcan": "Volcano", "nieve": "Snow", "cueva": "Cave", "playa": "Beach",
		"fondo marino": "Seafloor", "rio": "River", "cielo": "Sky", "lunares": "Polka Dots",
		"maquina": "Machine", "baldosas": "Tiles", "estrellas": "Stars", "liso": "Plain"}
# Fondos para distinguir: turnos del registro (alternados) y fichas de cada jugador.
const C_BAND := [Color("#f8f8f8"), Color("#e0e8f8")]
const C_MINE_BG := Color("#d8e4f8")
const C_OPP_BG := Color("#f8dcd4")
const C_STADIUM_BG := Color("#f0ecc0")
const TYPE_COLORS := {
	"Fire": Color("#f86838"), "Water": Color("#4890f8"), "Grass": Color("#50c048"),
	"Lightning": Color("#f8d020"), "Psychic": Color("#b060d0"), "Fighting": Color("#c87838"),
	"Darkness": Color("#585870"), "Metal": Color("#a0a8b8"), "Colorless": Color("#e0d8c8"),
	"*": Color("#f070c0"),
}
const CATEGORY := {
	"bench": "Pokémon", "evolve": "Pokémon", "send_out": "Pokémon", "energy": "Energy", "trainer": "Trainer",
	"power": "Poké-Power", "retreat": "Retreat", "attack": "Attack", "end": "End turn",
}
const CATEGORY_ORDER := ["Attack", "Poké-Power", "Pokémon", "Energy", "Trainer", "Retreat", "End turn"]
const TYPE_ES := {"Fire": "Fire", "Water": "Water", "Grass": "Grass", "Lightning": "Lightning", "Psychic": "Psychic",
		"Fighting": "Fighting", "Darkness": "Darkness", "Metal": "Metal", "Colorless": "Colorless"}

var font: Font
var hd := false              # siempre a píxel exacto (240x160 agrandado, como una GBA)
var table_style := 0         # diseño de la mesa: índice en table_styles (0 = Clásica)
var table_styles: Array = []  # [[nombre, ruta]]; la primera es la Clásica (rojo y azul)
const FONT_PATH := "res://fonts/gba.fnt"      # letra pixel propia (tools/gba_font.py)
var font_bold: Font
var mode := "title"          # title | duel | editor
const DeckEditorScript := preload("res://scenes/deck_editor.gd")
const CampaignScript := preload("res://scenes/campaign.gd")
var campaign                 # pantallas de la campaña (scenes/campaign.gd)
var campaign_rival := ""     # rival de la campaña del duelo en curso ("" = duelo libre)
var reverse_ids := {}        # cartas tuyas que tenés en reverse holo (campaña): se ven con brillo en el marco
const SoundScript := preload("res://scenes/sound.gd")
const SpecialFX := preload("res://scenes/special_fx.gd")
const DuelMesaScript := preload("res://scenes/duel_mesa.gd")
var mesa = DuelMesaScript.new(self)     # La mesa: fondo y Estadio, cartas del Activo y de la Banca, recuadros de PS, Poké-Bodies, contadores y la mesa de dobles
const DuelTituloScript := preload("res://scenes/duel_titulo.gd")
var titulo = DuelTituloScript.new(self)     # Pantalla de título, menú principal y armado del duelo libre
const DuelPanelesScript := preload("res://scenes/duel_paneles.gd")
var paneles = DuelPanelesScript.new(self)     # Paneles del duelo: cuadro de texto y menús, registro, mano, recorrer la mesa, Premios, pausa y resultados
const DuelFichasScript := preload("res://scenes/duel_fichas.gd")
var pokedex = preload("res://scenes/pokedex.gd").new(self)     # Pokédex (menú principal y V en la ficha de un Pokémon)
var fichas = DuelFichasScript.new(self)     # Fichas de cartas (C): ficha completa, vista partida de los Activos, arte en grande y galería
const DuelImagenesScript := preload("res://scenes/duel_imagenes.gd")
var imagenes = DuelImagenesScript.new(self)     # Imágenes de cartas: arte, recortes, holo y reverse holo, dorso, emblemas e íconos de Energía
const DuelAnimAtaquesScript := preload("res://scenes/duel_anim_ataques.gd")
var anim_ataques = DuelAnimAtaquesScript.new(self)     # Animaciones de ataque y de Pokémon que cambian de lugar, íconos de estado de Mystery Dungeon
const DuelAnimPokemonScript := preload("res://scenes/duel_anim_pokemon.gd")
var anim_pokemon = DuelAnimPokemonScript.new(self)     # Animaciones de los Pokémon: evolución, barra de vida, Fuera de Combate, brillo de los ex, espera, cartel de turno y daño a la Banca
const DuelAnimCartasScript := preload("res://scenes/duel_anim_cartas.gd")
var anim_cartas = DuelAnimCartasScript.new(self)     # Animaciones de cartas: unir Energía, tomar Premios, barajar y robar, Entrenadores y Poké-Powers
const DuelMonedasScript := preload("res://scenes/duel_monedas.gd")
var monedas = DuelMonedasScript.new(self)     # Animación de monedas (cara o cruz)
var snd                      # sonido (scenes/sound.gd)
var arte: ArteHD             # arte de las cartas en alta (ficha y galería)
var pmd_web: PmdWeb          # versión web: baja los sprites de PMD que hacen falta
var sprites_web: SpritesWeb  # versión web: baja los sprites de las cartas que hacen falta
var gallery_id := ""         # carta en la vista de galería ("" = cerrada)
var sq_edit := false         # en la galería (solo desde el editor): ajustando el cuadrado chico
var _hd_tex := {}            # clave -> Texture2D del arte grande (banner y galería)
var sfx_level := 2           # volumen de efectos: 0 apagado … 3 alto
var music_level := 2         # volumen de la música
var over_sound_done := false
var editor                   # editor de mazos (scenes/deck_editor.gd)
var title_msg := ""
var title_row := 0           # fila elegida en el menú principal (ver _draw_title)
const TITLE_ITEMS := ["Campaign", "Duel", "Tutorial", "Edit decks", "Pokédex & Glossary", "Options", "Account"]
const TITLE_ROWS := 7
var duel_row := 2          # opción elegida en el submenú DUEL (0 ladder · 1 online · 2 duelo libre)
var free_cell := 5           # casilla elegida en el duelo libre (title_view "duel"; ver FREE_MOVES)
var free_popup := ""         # ventana abierta en el duelo libre: deck_me, deck_opp, diff, battle
var popup_cursor := 0
var popup_scroll := 0
## La campaña está en desarrollo: en el juego publicado aparece como "coming soon" y no se
## puede entrar. Desde el editor de Godot sí, para seguir trabajándola.
var CAMPAIGN_ON := OS.has_feature("editor")
var title_view := ""          # "" menú principal | "options" | "duel" (armado del duelo libre)
var opt_cursor := 0
var my_deck := 0
var opp_deck := 1
var season_idx := 0            # temporada elegida (RuleSet.SEASONS): sets legales y reglas de ese año
var format_upto := -1          # momento de la temporada (RuleSet.from_point): -1 = Mundial
var jp_exclusive := false      # formatos personalizados: con las cartas exclusivas de Japón
var fmt_menu                   # pantalla para elegir el formato (scenes/format_menu.gd)
var torneo                     # torneo contra la IA (scenes/torneo.gd)
var torneo_on := false         # el duelo en curso es una partida del torneo
var rules_override: RuleSet = null   # reglas fijas para el duelo que arranca (torneo)
var doubles_mode := false      # duelo libre en batalla doble (2 contra 2)

var game: Game
var ai: SimpleAI
var human := 0
# --- Partida en línea (engine/net_link.gd + scenes/online.gd) ---
# Los dos juegos calculan la misma partida: misma semilla, mismos mazos, y cada uno le pasa
# al otro el número de cada acción que elige (su lugar en game.legal_actions()).
var net: NetLink = null          # null = partida local contra la IA
var net_in := 0                  # acciones del rival ya aplicadas
var net_out := 0                 # acciones tuyas ya mandadas
var net_lost := ""               # se cortó la conexión o se perdió la sincronía: mensaje
var online                       # pantalla de "Online duel" (scenes/online.gd)
var ladder                       # pantalla del ladder (scenes/ladder.gd; por ahora solo la interfaz)
var cuenta                       # cuenta del jugador en Supabase (scenes/cuenta.gd)
var raton                        # mouse y toques en la pantalla (scenes/raton.gd)
var ai_timer := 0.0

var menu_level := "root"     # root | list
var menu_items: Array = []   # [{label, action?, category?}]
var cursor := 0
var scroll := 0
var category := ""
var menu_turn := -1          # turno al que pertenece el menú (al cambiar, vuelve al principal)
var show_log := false
var log_scroll := 0
var info_lines: Array = []   # si no está vacío, se muestra la ficha de una carta
var info_offset := 0
var info_more := false       # la ficha sigue más abajo (se calcula al dibujarla)
var info_nav: Array = []     # fichas vecinas para ◀▶: Callables que devuelven las líneas
var info_nav_i := 0
var info_nav_sync := Callable()   # mueve el cursor de donde se abrió (mano, mesa, editor)
var info_attach: Array = []       # [jugador, lugar] si la ficha es de un Pokémon en juego
var info_stack: Array = []        # fichas de las que se vino (Z en un Pokémon -> sus cartas unidas)
var board_view := false      # recorrer la mesa (tecla B)
## Panel de Premios (tecla R): {"open", "t" 0..1 deslizamiento, "col" 0..3, "row" 0..2}.
## Columnas 0-1: Premios del rival (panel izquierdo); 2-3: los tuyos (derecho).
var prize_view := {}
## Premios en las Poké Balls de la barra: cuántas se ven de más (+) o de menos (-) mientras
## se reparten o se toman, y la mano que todavía no sumó la carta que vuela hacia ella.
var prize_adj := [0, 0]
var hand_pending := [0, 0]
var hand_bump := [-9.0, -9.0]      # cuándo llegó una carta a la mano (el número salta)
var discard_bump := [-9.0, -9.0]
var prize_deal_t := -99.0          # reparto de los Premios al terminar la preparación (<0: esperando)
const DEAL_S := 1.15
var board_sel := [0, -1]     # [jugador, casilla]: -1 = Activo, 0..4 = Banca
var pile_view := ""          # "" | "hand" (tecla M) | "discard" (tecla D)
var pile_side := 0           # descarte: 0 = el tuyo, 1 = el del rival
var hand_cursor := 0
# Pantallas de la preparación: "mull" (las manos de los mulligans, la tuya y la del rival)
# y "hand" (tu mano, para poner el Activo y la Banca). X la cierra y M la vuelve a abrir.
var setup_screen := ""
## Ataque con decisiones (efecto optativo, cuántas Energías, a quién apuntar, qué tipo): después
## de elegir el ataque se pregunta paso a paso. {"stage": "opt"|"tg", "kind": "yesno"|"count"|"list"|
## "target", "cands": índices de menu_items que siguen en juego, "choices": [{"label", "i"}], "sel"}
var atk_prompt: Dictionary = {}
var peek_cards: Array = []     # la mano del rival que se está mirando (setup_screen "peek")
var peek_what := "hand"        # "hand", "deck" (arriba del mazo rival), "own" (arriba del tuyo) o "shown" (te las muestra el rival)
var peek_label := ""          # carta que hizo mostrar las cartas (con "shown")
# Buscar en tu mazo (setup_screen "search"): {"kind": "ask" | "menu", "map": {carta: opción o
# jugada}, "skip": opción de no elegir (-1), "prompt"}. _search_skip: la elección que cerraste con X.
var search := {}
var _search_skip = null
var setup_cursor := 0
var mull_page := 0
var _mull_shown := false
## Los mulligans, de a uno y en orden: el cartel MULLIGAN!, la mano boca arriba sobre la mesa
## (se mira con ◀▶ y C), vuelve al mazo, se baraja y se roba la mano siguiente.
## {"pages", "i", "st": "ban"/"in"/"hold"/"out"/"draw", "t", "cur"}
var mull_seq := {}
const MULL_BAN := 1.0
const MULL_OUT := 0.45
var _setup_closed := false
var anim := {}               # animación de ataque en curso
var animations_on := true
var energy_anim: Array = []  # Energías que se están uniendo: [{"p", "mon", "id", "from", "t"}]
## Cartas que van a la pila de descarte (Energías descartadas, cartas de la mano o del mazo...):
## saltan desde donde estaban y caen en arco en el descarte. [{"p", "items": [{"id", "from", "energy"}], "t", "dur", "mark"}]
var toss_anim: Array = []
var marquee_t0 := {}         # texto que se desplaza: clave -> momento en que empezó
var prize_anim: Array = []   # Premios por mostrar: entradas de game.prize_log + "t"
var prize_seen := 0
var prize_cursor := 0
var trainer_anim := {}        # Entrenador que se acaba de jugar: {"id", "p", "dest", "t", "toss"}
var tr_flown := []            # [jugador, carta, turno] del Entrenador que ya voló al descarte
var power_anim := {}          # Poké-Power: el Pokémon sale con su sprite de PMD y actúa (ver _start_power_anim)
var _last_power := {}         # el último Poder mostrado (si se repite en el turno, va la versión corta)
var supporter_table := [{}, {}]   # Supporter jugado este turno por cada jugador: {"id", "turn"}
var ko_anim: Array = []       # [{"p", "slot", "id", "name", "t"}]
var check_anim: Array = []    # daño de veneno/quemadura entre turnos, después del ataque: [{"p", "mon", "kind", "dmg", "t"}]
var bench_fx: Array = []      # daño a la Banca: un estallido sobre cada carta: [{"p", "mon", "dmg", "t", "col", "rock"}]
var checkup_seen := 0
var notes_seen := 0       # avisos del motor ya puestos en pantalla (game.notes)
var hp_hold := {}             # Pokémon -> PS que se siguen mostrando hasta que se vea su daño de veneno/quemadura
## Pokémon -> condiciones que se siguen mostrando hasta que se vean las monedas del chequeo
## entre turnos: el ataque que duerme se ve dormir, y recién después la moneda lo despierta.
var cond_hold := {}
var ko_seen := 0
var banner := {}              # cartel de cambio de turno: {"p", "turn", "t"}
var rival_intro := {}         # presentación del rival al empezar un duelo de la campaña: {"t", "rival", "me"}
var entry := {}               # entrada al duelo (libre u online): {"t", "stage" in/wait/fly, "fly", "who", "deck"}
const ENTRY_SLIDE := 0.75     # lo que tardan las dos mitades de la mesa en entrar
const ENTRY_FLY := 0.55       # lo que tardan los íconos en volar a su barra
const RIVAL_INTRO_TIME := 1.9
var rival_sprite := ""        # el personaje del mapa del rival (para la pantalla del final)
var ex_shine := {}            # Pokémon ex recién llegados a la mesa: PokemonInPlay -> {"t", "snd"}
var ex_seen := {}             # PokemonInPlay -> carta de arriba ya anunciada (para no repetir el brillo)
const EX_SHINE_TIME := 0.9
var results_t := 0.0          # tiempo en la pantalla del final (para los saltos de los personajes)
var duel_t0_s := 0.0          # cuándo empezó la partida (para el tiempo en la pantalla del final)
var duel_end_s := -1.0
var turn_seen := 0
var sudden_seen := 0          # Muertes Súbitas ya anunciadas
var intro := ""               # moneda inicial: "call" (elegir cara o cruz), "coin" (girando) o ""
var paused := false           # menú de pausa (P / Start, o X en el menú principal)
var pause_cursor := 0
var pause_view := ""          # "" | "controls" | "quit"
var quit_yes := false
const PAUSE_ITEMS := ["Resume", "Animations", "Battles", "Sound FX", "Music", "Table", "Text box", "Controls", "Concede", "Report a bug"]
const GAME_VERSION := "playtest 0.1"
## Adónde se mandan los reportes de errores (Options y pausa: "Report a bug"): un Google Form
## con el reporte ya cargado en la pregunta "Report" (vínculo prellenado). Vacío: solo se copian.
const REPORT_URL := "https://docs.google.com/forms/d/e/1FAIpQLSc8ZNAPEhem8Hf2euXfwqxc_TbMZMsqv9HRL-yduDnpYU-kzA/viewform?usp=pp_url"
const REPORT_ENTRY := "entry.2099618090"      # la pregunta "Report" del formulario
var anim_speed := 0           # índice en ANIM_SPEEDS
var turbo := false            # Z / A durante el turno rival o una animación: esa jugada, más rápida
var _turbo_busy := false       # el turbo ya vio la jugada en curso (se apaga cuando termina)
var _turbo_wait := 0.0         # cuánto lleva el turbo esperando que empiece una jugada
var _turbo_sig = null          # la animación que se está adelantando (al terminar, se apaga el turbo)
var battle_mode := 1          # al atacar: 0 en la mesa, 1 mini pelea (Mystery Dungeon)
const BATTLE_MODES := ["Off", "Mini"]
var ai_level := 3             # dificultad del rival: 1 Principiante … 5 Experto
var hp_shown := {}           # Pokémon -> PS que se muestran (bajan de a poco hasta los reales)
var deck_anim: Array = []    # barajadas y robos por mostrar: entradas de game.deck_log + "t", "dur"
var deck_seen := 0
var evo_anim := {}           # evolución en curso: {"list", "i", "t"}
var evo_seen := 0
var coin_anim := {}          # monedas por mostrar: {"results", "i", "t", "per"}
var coins_seen := 0
var _coin_sets: Array = []   # monedas de mundo/propios/monedas/: [cara, cruz] (tools/armar_monedas.py)
var _coins_loaded := false
var coin_pick := -1          # la moneda de esta partida (al azar; -1 = la moneda dibujada de siempre)
var vs_anim := {}            # cara a cara de rivales: {"t", "a", "b", "title", "ca", "cb"}
var vs_seen := {}            # cara a cara ya mostrados en esta partida
var move_anim: Array = []    # Pokémon que cambian de lugar: [{"items": [...], "t", "dur", "text"}]
const MOVE_TIME := 0.5       # bajar a la Banca desde la mano
const SWAP_TIME := 0.65      # retirarse / pasar al puesto Activo
var _sprites := {}           # id de carta -> Texture2D (o null si no hay imagen)


var tutorial                    # el tutorial (scenes/tutorial.gd): lecciones guiadas por Lanette
var tutorial_row := 0          # lección elegida en la lista
var title_attract := false      # la escena animada con "PRESS START" (solo al abrir el juego)
var title_scene := TitleScene.new()
var _attract_t := 0.0


func _ready() -> void:
	randomize()
	title_scene.pick()          # sin escenas propias (como en la web) queda solo el fondo y el logo
	title_attract = true        # siempre: ahí va el aviso de proyecto de fans
	if not CAMPAIGN_ON:
		title_row = TITLE_ITEMS.find("Duel")
	font = _load_pixel_font()
	tutorial = load("res://scenes/tutorial.gd").new(self)
	_load_settings()
	_setup_touch.call_deferred()
	CardDB.load_db()
	editor = DeckEditorScript.new(self)
	online = load("res://scenes/online.gd").new(self)
	ladder = load("res://scenes/ladder.gd").new(self)
	cuenta = load("res://scenes/cuenta.gd").new(self)
	raton = load("res://scenes/raton.gd").new(self)
	cuenta.start()
	fmt_menu = load("res://scenes/format_menu.gd").new(self)
	torneo = load("res://scenes/torneo.gd").new(self)
	campaign = CampaignScript.new(self)
	snd = SoundScript.new()
	add_child(snd)
	snd.set_levels(sfx_level, music_level)
	if OS.has_feature("web"):
		# En el navegador la ventana es la página: escala libre (no solo enteros), centrada
		get_window().content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
		get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	pmd_web = PmdWeb.new()
	add_child(pmd_web)
	if pmd_web.enabled():
		# Web: los Pokémon de la escena del título se bajan al abrir (si no, no se veían)
		pmd_web.listo.connect(func(sp: String): title_scene.forget(sp))
		for sp in title_scene.species():
			pmd_web.want(sp)
	sprites_web = SpritesWeb.new()
	add_child(sprites_web)
	sprites_web.listo.connect(imagenes._on_sprite_listo)
	arte = ArteHD.new()
	add_child(arte)
	arte.listo.connect(imagenes._on_arte_listo)
	RenderingServer.set_default_clear_color(C_BG)
	_setup_border.call_deferred()


# ===========================================================================
# Marco alrededor de la pantalla (scenes/marco_pantalla.gd)
# ===========================================================================
# Solo cuando el duelo es la escena principal (en las pruebas la pantalla queda de 240x160).

# Límite de tiempo (duelos online): partida de 30 minutos y 3 por turno. -1 = sin reloj.
var match_clock := -1.0        # segundos que le quedan a la partida
var turn_clock := -1.0         # segundos que le quedan al turno en curso
const MATCH_TIME := 30.0 * 60.0
const TURN_TIME := 3.0 * 60.0
var turn_time := TURN_TIME     # (las pruebas lo achican)
var _clock_turn := -1          # turno al que corresponde turn_clock
var _time_sent := false        # ya se avisó que se terminó el tiempo de la partida
var _time_seen := -1           # para mostrar el cartel "TIME!" una vez
var border_on := true          # el marco: la pantalla va en el medio de 320x224 (siempre, salvo en el celular)
var _border: Node2D = null
var border_names := {}
var border_icons := {}           # ícono de cada jugador en el marco ("me"/"rival" -> id; "cpu" = la máquina)
var _last_menu_level := ""     # para saber cuándo se abrió una categoría (el menú sube)
var _menu_slide_t0 := 0
const MENU_SLIDE_S := 0.22         # {"me", "rival"}: lo que dice el marco debajo de YOU / RIVAL
var _pending_names := {}
var _pending_icons := {}


## Con el marco puesto, los premios, las cartas de cada pila y el Estadio van en el marco y
## no sobre la mesa (en la batalla doble la mesa los sigue mostrando).
## Los contadores de cada jugador (premios, mano, mazo, descarte y acciones) van fuera de la
## mesa: en el marco de la computadora o en las franjas del celular.
func counters_elsewhere() -> bool:
	return border_info() or _strips_on


func border_info() -> bool:
	return _border != null and _border.info_on() and not doubles_preview


func _setup_border() -> void:
	if get_tree() == null or get_tree().current_scene != self:
		return
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_border = load("res://scenes/marco_pantalla.gd").new()
	_border.d = self
	layer.add_child(_border)
	_apply_border()


## Celular: las franjas de arriba y abajo en el duelo (el juego se hace más alto) y, fuera del
## duelo, la pantalla de siempre. La página acomoda el lienzo a la proporción nueva.
func _apply_strips() -> void:
	if _strips == null:
		var layer := CanvasLayer.new()
		layer.layer = 50
		add_child(layer)
		_strips = load("res://scenes/franjas.gd").new()
		_strips.d = self
		layer.add_child(_strips)
	_strips.visible = _strips_on
	var sh := STRIP_H
	position = Vector2(0, sh) if _strips_on else Vector2.ZERO
	var size := Vector2i(W, H + 2 * sh) if _strips_on else Vector2i(W, H)
	get_window().content_scale_size = size
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.exSetRatio && window.exSetRatio(%f)" % (float(size.x) / size.y), true)


func _apply_border() -> void:
	if touch_ui:
		# Celular: sin marco, con las franjas (que ya acomodan la pantalla: no pisarlas acá)
		if _border != null:
			_border.visible = false
		_apply_strips()
		return
	if _border == null:
		return
	var on := border_on and not touch_ui      # en el celular, sin marco: el juego se ve más grande
	_border.visible = on
	position = _border.OFF if on else Vector2.ZERO
	var size := Vector2i(_border.FW, _border.FH) if on else Vector2i(W, H)
	get_window().content_scale_size = size
	_fit_window(size)


## En la computadora, la ventana más grande que entra en la pantalla (en múltiplos enteros).
func _fit_window(size: Vector2i) -> void:
	if OS.has_feature("web") or DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return
	var scr := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(scr)
	var k := maxi(1, mini(mini((usable.size.x - 32) / size.x, (usable.size.y - 64) / size.y), 4))
	var win := get_window()
	win.size = size * k
	win.position = usable.position + (usable.size - win.size) / 2


## F11: pantalla completa (en la web la maneja el navegador).
func _toggle_fullscreen() -> void:
	if OS.has_feature("web"):
		return
	var full := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	if full:
		_fit_window(get_window().content_scale_size)


# ===========================================================================
# Flujo
# ===========================================================================

func _start_duel() -> void:
	var names := deck_names()
	campaign_rival = ""
	torneo_on = false
	reverse_ids = {}
	_pending_names = {"me": names[my_deck], "rival": names[opp_deck]}
	_pending_icons = {"me": cuenta.avatar, "rival": "cpu"}
	_begin_duel(Decks.get_deck(names[my_deck]), Decks.get_deck(names[opp_deck]), ai_level,
			"Your deck: %s. Opponent: %s." % [names[my_deck], names[opp_deck]])


## La entrada al duelo, estilo Rubí/Zafiro: entran las dos mitades de la mesa con la placa de
## cada jugador, "X wants to duel!", y con Z las placas vuelan a su lugar en las barras.
func _start_entry(who: String, deck: String) -> void:
	entry = {}
	if animations_on:
		entry = {"t": 0.0, "stage": "in", "fly": 0.0, "who": who, "deck": deck}


func entry_msg() -> String:
	if entry.is_empty():
		return ""
	return "%s wants to duel!" % entry["who"] + ("\nDeck: %s" % entry["deck"] if str(entry["deck"]) != "" else "")


## Duelo de la campaña contra un rival de la Liga.
func start_campaign_duel(mine: Array[String], theirs: Array[String], level: int, rival_id: String) -> void:
	campaign_rival = rival_id
	reverse_ids = {}
	for id in campaign.st.reverse:
		if campaign.st.reverse[id] > 0:
			reverse_ids[id] = true
	var rv: Dictionary = campaign.st.rival(rival_id)
	_pending_names = {"me": campaign.st.player_name, "rival": str(rv.get("nombre", rival_id))}
	_pending_icons = {"me": cuenta.avatar, "rival": ""}       # el rival de la Liga: una Poké Ball
	_begin_duel(mine, theirs, level, "Campaign: duel against %s." % rv.get("nombre", rival_id))
	var rsprite := ""
	for n in campaign.world.npcs:
		if str(n["def"].get("rival", "")) == rival_id:
			rsprite = str(n["sprite"])
	rival_intro = {"t": 0.0, "rival": str(rv.get("nombre", rival_id)), "deck": str(rv.get("mazo", "")),
			"me": campaign.st.player_name if campaign.st.player_name != "" else "You", "sprite": rsprite}
	rival_sprite = rsprite


## Partida en línea: los dos juegos la arman igual (mazo del que creó la sala primero).
## Las reglas del formato elegido (temporada y momento).
func format_rules() -> RuleSet:
	return RuleSet.from_point(season_idx, format_upto, jp_exclusive)


func start_net_duel(link: NetLink, decks: Array, seed_value: int, season: int, doubles: bool, upto: int = -1,
		who: Dictionary = {}, jp: bool = false) -> void:
	net = link
	net_in = 0
	net_out = 0
	net_lost = ""
	campaign_rival = ""
	reverse_ids = {}
	season_idx = season
	format_upto = upto
	jp_exclusive = jp
	doubles_mode = doubles
	var a: Array[String] = []
	var b: Array[String] = []
	a.assign(decks[0])
	b.assign(decks[1])
	# Nombres e íconos de las cuentas ([quien creó la sala, quien se unió])
	var nms: Array = who.get("names", ["", ""])
	var ics: Array = who.get("icons", ["", ""])
	var me := link.you
	if nms.size() == 2 and ics.size() == 2:
		_pending_names = {"me": str(nms[me]), "rival": str(nms[1 - me])}
		_pending_icons = {"me": str(ics[me]), "rival": str(ics[1 - me])}
	_begin_duel(a, b, ai_level, "Online duel · room %s." % link.room, seed_value)
	human = link.you
	_start_entry(str(border_names.get("rival", "")) if str(border_names.get("rival", "")) != "" else "Your opponent", "")
	match_clock = MATCH_TIME          # online: 30 minutos de partida y 3 por turno
	turn_clock = TURN_TIME
	_online_flag(true)


func _begin_duel(mine: Array[String], theirs: Array[String], level: int, intro_line: String, seed_value: int = 0) -> void:
	match_clock = -1.0                  # (sin reloj salvo online: start_net_duel lo pone)
	turn_clock = -1.0
	_clock_turn = -1
	_time_sent = false
	_time_seen = -1
	border_names = _pending_names       # los nombres que muestra el marco (mazo o rival)
	_pending_names = {}
	# Los íconos del marco: si nadie los puso (tutorial), el tuyo y la máquina
	border_icons = _pending_icons if not _pending_icons.is_empty() else {"me": cuenta.avatar if cuenta != null else "", "rival": "cpu"}
	_pending_icons = {}
	if seed_value == 0:
		_net_close()
		human = 0
	var rules := format_rules() if campaign_rival == "" else RuleSet.from_season(season_idx)
	if rules_override != null:          # torneo: el formato de su temporada, sin dobles
		rules = rules_override
		rules_override = null
	elif doubles_mode and campaign_rival == "":
		rules = RuleSet.make_doubles(rules)
	var in_tutorial: bool = tutorial != null and tutorial.active
	if in_tutorial:
		rules = tutorial.rules()
	game = Game.new(mine, theirs, seed_value, rules)
	if in_tutorial:
		tutorial.prepare(game)        # mazos en orden, monedas fijas
	# Elegís qué Premio tomar (reglas reales). En línea eligen los dos, cada uno en su compu.
	if not in_tutorial:
		game.prize_pick = [true, true] if net != null else [human == 0, human == 1]
	pmd_web.want_cards(mine + theirs)          # web: baja los sprites de PMD de los dos mazos
	imagenes.want_sprites(mine + theirs)       # y los de las cartas
	snd.jingle(["comenzar_partida"])      # la música del duelo arranca cuando termina
	game.log_msg(intro_line)
	game.log_msg("Rules: " + rules.name)
	ai = SimpleAI.new(0, level)
	ai.set_plan(Decks.plan_for_cards(theirs if human == 0 else mine), theirs if human == 0 else mine)
	game.ask_first = true
	game.start()
	mode = "duel"
	prize_view = {}
	show_log = false
	info_lines = []
	info_stack.clear()
	menu_level = "root"
	coins_seen = game.coin_log.size()
	coin_anim = {}
	monedas._load_coins()
	coin_pick = randi() % _coin_sets.size() if not _coin_sets.is_empty() else -1    # una moneda al azar
	vs_anim = {}
	vs_seen = {}
	move_anim = []
	anim = {}
	evo_anim = {}
	ball_open = {}
	evo_seen = game.evolve_log.size()
	prize_seen = game.prize_log.size()
	prize_anim = []
	hp_shown = {}
	ko_anim = []
	ko_seen = game.ko_log.size()
	check_anim = []
	checkup_seen = game.checkup_log.size()
	notes_seen = game.notes.size()
	hp_hold = {}
	cond_hold = {}
	ex_shine = {}
	ex_seen = {}
	rival_sprite = ""
	results_t = 0.0
	duel_t0_s = Clock.ms() / 1000.0
	duel_end_s = -1.0
	trainer_anim = {}
	power_anim = {}
	_last_power = {}
	_body_pops = []
	_body_pop = {}
	supporter_table = [{}, {}]
	banner = {}
	mesa._box_mon = [null, null]
	prize_deal_t = -99.0
	prize_adj = [0, 0]
	hand_pending = [0, 0]
	ready_t = -1.0
	reveal_t = -99.0
	_prev_phase = ""
	turn_seen = 0
	sudden_seen = 0
	setup_screen = ""
	setup_cursor = 0
	mull_page = 0
	_mull_shown = false
	mull_seq = {}
	_setup_closed = false
	over_sound_done = false
	deck_seen = game.deck_log.size()
	deck_anim = []
	energy_anim = []
	toss_anim = []
	intro = "call"          # primero, la moneda inicial: cara o cruz
	entry = {}
	_rebuild_menu()


## Al empezar: cada uno baraja y roba su mano (los mulligans no se repiten en pantalla).
func _queue_opening_anims() -> void:
	deck_seen = game.deck_log.size()
	if not animations_on:
		return
	for i in 2:
		deck_anim.append({"k": "shuffle", "p": i, "t": 0.0, "dur": SHUFFLE_TIME})
	for i in 2:
		# con mulligans, primero se roba la primera mano (la que se va a mostrar)
		var mh: Array = game.players[i].mull_hands
		var ids: Array = mh[0] if not mh.is_empty() else game.players[i].hand.slice(0, game.rules.hand_size)
		deck_anim.append({"k": "draw", "p": i, "ids": ids, "t": 0.0, "dur": anim_cartas._draw_duration(ids.size())})


## Elegiste cara o cruz: gira la moneda y se ve quién la ganó.
func _opening_call(heads: bool) -> void:
	var won := game.coin_winner == human
	intro = "coin"
	menu_items.clear()
	var after := func():
		intro = ""
		if game.phase == "setup":      # reglas 2003: el ganador empieza
			_queue_opening_anims()
		ai_timer = AI_DELAY
		_rebuild_menu()
	if animations_on:
		coin_anim = {"results": [heads if won else not heads], "reasons": ["start"], "i": 0, "t": 0.0, "per": COIN_TIME,
				"then": after, "won": won, "label": "You chose %s." % ("heads" if heads else "tails")}
	else:
		after.call()


func _process(delta_real: float) -> void:
	var delta: float = delta_real * ANIM_SPEEDS[anim_speed] * BASE_SPEED   # velocidad de las animaciones
	if mode == "duel":
		_close_views_for_rival()
		if game != null:
			if _prev_phase == "setup" and game.phase != "setup" and animations_on:
				# Los dos terminaron la preparación: READY! y después se dan vuelta las cartas
				ready_t = 0.0
				reveal_t = -READY_S
				prize_deal_t = -READY_S - REVEAL_S
			_prev_phase = game.phase
		mesa._update_box(delta)
		_update_mull(delta)
		# READY! y la vuelta de las cartas avanzan con el tiempo del juego
		if ready_t >= 0.0:
			ready_t += delta_real
			if ready_t >= READY_S or not animations_on:
				ready_t = -1.0
		if prize_deal_t > -90.0:
			prize_deal_t += delta_real
			if prize_deal_t >= DEAL_S or not animations_on:
				prize_deal_t = -99.0
		anim_cartas._update_prize_balls()
		if reveal_t > -90.0:
			reveal_t += delta_real
			if reveal_t >= REVEAL_S or not animations_on:
				reveal_t = -99.0
	if not ball_open.is_empty() and Clock.ms() - float(ball_open["t0"]) >= BALL_OPEN_S * 1000.0:
		var act: Dictionary = ball_open["act"]
		var vars: Array = ball_open.get("variants", [])
		var bitem: Dictionary = ball_open.get("item", {})
		ball_open = {}
		if mode == "duel" and game != null and game.actor() == human:
			if bitem.has("deck_group"):
				_open_deck_group(bitem)
			else:
				_run_list_action(act, vars)
	if turbo:
		# Adelanta solo la animación que se estaba viendo (una moneda, un ataque, una carta...):
		# cuando empieza la siguiente, vuelve a la velocidad normal. Si no empieza ninguna, se apaga.
		var idle := _board_idle()
		var sig = _anim_sig()
		if not idle:
			_turbo_busy = true
		else:
			_turbo_wait += delta_real
		if _turbo_sig == null and sig != null:
			_turbo_sig = sig
		if game == null or mode != "duel" or game.phase == "over" or intro == "coin" or (idle and (_turbo_busy or _turbo_wait > 1.0)) \
				or (idle and game.actor() == human) or (_turbo_sig != null and not is_same(sig, _turbo_sig)):
			turbo = false
		else:
			delta *= TURBO_SPEED
	if touch_ui:
		_touch_update()
	_update_trans(delta_real)
	if net != null:
		_net_poll()
		_update_clocks(delta_real)
	if mode == "title" and title_view == "online":
		online.update(delta_real)
	if cuenta != null:
		cuenta.update(delta_real)
		_check_online_flag()
	# Celular: las franjas solo durante el duelo
	var want_strips := touch_ui and mode == "duel" and game != null
	if want_strips != _strips_on:
		_strips_on = want_strips
		_apply_border()
	if mode == "title" and title_attract:
		_attract_t += delta_real
	if mode == "campaign":
		campaign.update(delta_real)
	if not prize_view.is_empty():
		prize_view["t"] = clampf(prize_view["t"] + (1.0 if prize_view["open"] else -1.0) * delta_real / PV_TIME, 0.0, 1.0)
		if not prize_view["open"] and prize_view["t"] <= 0.0:
			prize_view = {}
	if mode == "duel" and paused:
		_update_music()
		queue_redraw()
		return
	var was_info := bool(_slides.get("info", {}).get("open", false))
	anim_cartas._slide_step("info", not info_lines.is_empty(), delta_real)
	anim_cartas._slide_step("hand", pile_view != "", delta_real)
	anim_cartas._slide_step("log", show_log, delta_real)
	if was_info and info_lines.is_empty() and not _last_info.is_empty():
		_info_ghost = _last_info          # se cerró la ficha: sale deslizándose hacia abajo
		_info_ghost_t = 0.0
		if _info_zoom_src.has_area() and animations_on and mode == "duel":
			_info_zoom = {"rect": _info_zoom_src, "t0": Clock.ms(), "closing": true}     # ...o vuelve a la carta
	_last_info = info_lines
	if _info_ghost_t >= 0.0:
		_info_ghost_t += minf(delta_real, 1.0 / 30.0) / (ZOOM_S if _info_zoom_src.has_area() else SLIDE_TIME)
		if _info_ghost_t >= 1.0 or not info_lines.is_empty():
			_info_ghost_t = -1.0
			_info_ghost = []
			if info_lines.is_empty():
				_info_zoom_src = Rect2()
	if mode == "duel" and not entry.is_empty():
		var dt := minf(delta_real, 1.0 / 30.0)
		entry["t"] += dt
		if entry["stage"] == "in" and entry["t"] >= ENTRY_SLIDE + 0.5 + entry_msg().length() / 30.0:
			entry["stage"] = "wait"
		elif entry["stage"] == "fly":
			entry["fly"] += dt
			if entry["fly"] >= ENTRY_FLY + 0.3:
				entry = {}
	if mode == "duel" and not rival_intro.is_empty():
		rival_intro["t"] += minf(delta_real, 1.0 / 30.0)
		if rival_intro["t"] >= RIVAL_INTRO_TIME:
			rival_intro = {}
	if mode == "duel" and game != null:
		anim_pokemon._update_hp(delta)
		if game.phase == "main" and game.current == human and game.turn_number != menu_turn and menu_level != "root":
			menu_level = "root"            # turno nuevo: el menú principal desde el primer cuadro
			category = ""
			menu_items.clear()
	if mode == "duel" and game.ko_log.size() > ko_seen:
		for e in game.ko_log.slice(ko_seen):
			if animations_on:
				var d: Dictionary = e.duplicate()
				d["t"] = 0.0
				ko_anim.append(d)
		ko_seen = game.ko_log.size()
	if mode == "duel" and game != null:
		if not anim_pokemon._waiting_human():
			idle_since = Clock.ms() / 1000.0
		anim_pokemon._update_ex_shine(delta)
		if paneles._results_showing():
			results_t += delta_real
	if mode == "duel" and game.sudden_death > sudden_seen:
		# Muerte Súbita: partida nueva con los mismos mazos y 1 Premio
		sudden_seen = game.sudden_death
		turn_seen = 0
		vs_seen = {}
		supporter_table = [{}, {}]
		trainer_anim = {}
		power_anim = {}
		menu_level = "root"
		board_view = false
		pile_view = ""
		banner = {"p": -1, "turn": 0, "t": 0.0, "sudden": true}
		_rebuild_menu()
	if mode == "duel" and game.turn_number > turn_seen and game.phase in ["main", "choice"] and not banner.get("sudden", false):
		turn_seen = game.turn_number
		if animations_on:
			banner = {"p": game.current, "turn": game.turn_number, "t": 0.0}
	if mode == "duel" and game.prize_log.size() > prize_seen:
		for j in range(prize_seen, game.prize_log.size()):
			var e: Dictionary = game.prize_log[j]
			# Vos elegís cuál de tus Premios tomar (el motor espera esa elección)
			var pick: bool = e.get("pick", false) and e["p"] == human
			if animations_on or pick:
				var d: Dictionary = e.duplicate()
				d["t"] = 0.0
				d["log"] = j
				d["choose"] = pick
				d["quick"] = not animations_on      # sin animaciones: solo el selector
				prize_anim.append(d)
		prize_seen = game.prize_log.size()
	if mode == "duel" and game.deck_log.size() > deck_seen:
		for e in game.deck_log.slice(deck_seen):
			if animations_on:
				var d: Dictionary = e.duplicate()
				d["t"] = 0.0
				d["dur"] = SHUFFLE_TIME if d["k"] == "shuffle" else anim_cartas._draw_duration(d["ids"].size())
				if d["k"] == "draw" and d["p"] == human and d["ids"].size() <= CU_MAX and game.phase != "setup":
					d["closeup"] = true
					d["dur"] = d["ids"].size() * (CU_IN + CU_HOLD + CU_OUT)
				deck_anim.append(d)
		deck_seen = game.deck_log.size()
	_update_music()
	if mode == "duel":
		_anim_sounds()
		if _tutorial_on():
			tutorial.update(delta)
	mesa._update_body_pop(delta)
	if not cond_hold.is_empty() and anim.is_empty() and coin_anim.is_empty():
		cond_hold.clear()        # las monedas del chequeo ya se vieron: el estado de verdad
	if not power_anim.is_empty():
		anim_cartas._update_power(delta)
	elif not trainer_anim.is_empty():
		anim_cartas._update_trainer(delta)
	elif not coin_anim.is_empty():
		monedas._update_coins(delta)
	elif not evo_anim.is_empty():
		anim_pokemon._update_evo(delta)
	elif not anim.is_empty():
		anim_ataques._update_anim(delta)
	elif not bench_fx.is_empty():
		anim_pokemon._update_bench_fx(delta)
	elif not check_anim.is_empty():
		anim_pokemon._update_check(delta)
	elif not ko_anim.is_empty():
		anim_pokemon._update_ko(delta)
	elif not move_anim.is_empty():
		var mv: Dictionary = move_anim[0]
		var sec0: float = mv["t"] * float(mv["dur"])
		mv["t"] += delta / float(mv["dur"])
		# al abrirse la Poké Ball (sonidos/pokeball_sale, si está)
		var op_s := anim_ataques.ball_open_sec(mv)
		if op_s >= 0.0 and sec0 < op_s and mv["t"] * float(mv["dur"]) >= op_s:
			snd.fx(["pokeball_sale"])
		if move_anim[0]["t"] >= 1.0:
			move_anim.pop_front()
			if move_anim.is_empty():
				ai_timer = AI_DELAY
				_rebuild_menu()
	elif not energy_anim.is_empty():
		anim_cartas._update_energy(delta)
	elif not toss_anim.is_empty():
		anim_cartas._update_toss(delta)
	elif not prize_anim.is_empty():
		anim_cartas._update_prize(delta)
	elif not banner.is_empty():
		if not _intro_busy():         # el cartel del turno espera a READY! y a que se den vuelta las cartas
			banner["t"] += delta / (BANNER_TIME * (2.5 if banner.get("sudden", false) else 1.0))
		if banner["t"] >= 1.0:
			banner = {}
			_rebuild_menu()
	elif not deck_anim.is_empty():
		anim_cartas._update_deck(delta)
	elif not vs_anim.is_empty():
		vs_anim["t"] += delta / SpecialFX.VS_TIME
		if vs_anim["t"] >= 1.0:
			vs_anim = {}
			_rebuild_menu()
	elif mode == "duel" and _check_setup_screen():
		pass
	elif mode == "duel" and game.pending_choice_kind() == "prize" and game.actor() == human:
		anim_cartas._ensure_prize_picker()
	elif mode == "duel" and game.phase != "over" and game.actor() != human and not board_view and intro == "" and not paused and setup_screen == "" \
			and not (_tutorial_on() and tutorial.talking()) \
			and not (net == null and _view_open()):       # contra la IA: el rival espera mientras mirás la mano, el descarte...
		if net != null:
			_net_remote_step()
		else:
			ai_timer -= delta
			if ai_timer <= 0.0:
				ai_timer = AI_DELAY
				var planned = tutorial.rival_action(game) if _tutorial_on() else null
				_do(planned if planned != null else ai.choose(game))
	queue_redraw()


## ¿Hay una vista abierta (mesa, mano, descarte, registro o ficha)?
func _view_open() -> bool:
	return board_view or pile_view != "" or show_log or not info_lines.is_empty()


## En línea no se puede frenar al otro jugador: si ataca o deja un Pokémon Fuera de
## Combate, las vistas se cierran solas para que veas la animación.
func _close_views_for_rival() -> void:
	if net == null or not _view_open() or game == null or game.actor() == human:
		return
	if anim.is_empty() and ko_anim.is_empty():
		return
	board_view = false
	pile_view = ""
	show_log = false
	if not info_lines.is_empty():
		info_lines = []
		info_stack.clear()


## ¿Estamos en una lección del tutorial?
func _tutorial_on() -> bool:
	return tutorial != null and tutorial.active and mode == "duel"


## Durante el turno del rival (o una animación larga), abajo a la derecha de la caja de texto:
## "Z: speed up ▶▶" (con la botonera, "A: ..."). Con el turbo prendido no hace falta.
func _draw_speed_hint() -> void:
	if _tb_arrow or (not mull_seq.is_empty() and mull_seq["st"] == "hold"):
		return
	if turbo or game == null or game.phase == "over" or intro in ["call", "coin"] or board_view or not prize_view.is_empty() \
			or (_tutorial_on() and tutorial.talking()):
		return
	if game.actor() == human and (_board_idle() or game.phase == "choice"):
		return          # tu turno, con la mesa quieta (o eligiendo): te toca a vos
	if anim.get("scene", false) or not vs_anim.is_empty():
		return          # escena del ataque o cartel de VS: ocupan la parte de abajo
	var s := "Z: speed up"
	var w := _text_w(s) + 13
	var x := W - 8 - w
	var y := H - 12
	_text(Vector2(x, y), s, C_DIM)
	for i in 2:
		var tx := x + w - 11 + i * 5
		draw_colored_polygon(PackedVector2Array([Vector2(tx, y + 2), Vector2(tx, y + 8), Vector2(tx + 4, y + 5)]), C_DIM)


## "▶▶" arriba a la derecha mientras está adelantado (titila suave).
func _draw_turbo_mark() -> void:
	var a := 0.65 + 0.35 * sin(Clock.ms() / 120.0)
	for i in 2:
		var x := W - 15.0 + i * 6
		draw_colored_polygon(PackedVector2Array([Vector2(x, 3), Vector2(x, 11), Vector2(x + 5, 7)]), Color(1, 1, 1, a))
		draw_polyline(PackedVector2Array([Vector2(x, 3), Vector2(x, 11), Vector2(x + 5, 7), Vector2(x, 3)]), Color(0, 0, 0, a * 0.8), 1.0)


## La mesa está quieta: no hay animaciones, monedas, carteles ni pantallas encima.
func _board_idle() -> bool:
	return anim.is_empty() and energy_anim.is_empty() and toss_anim.is_empty() and ko_anim.is_empty() and check_anim.is_empty() \
			and coin_anim.is_empty() and evo_anim.is_empty() and deck_anim.is_empty() and banner.is_empty() \
			and vs_anim.is_empty() and trainer_anim.is_empty() and power_anim.is_empty() and move_anim.is_empty() \
			and rival_intro.is_empty() and intro != "coin" and (prize_anim.is_empty() or anim_cartas._prize_showing() and prize_anim[0].get("choose", false)) \
			and _trans.is_empty()


## Mandás tu acción: su número en la lista de acciones posibles (las dos partidas tienen la
## misma lista) y una huella del estado, para notar si las partidas se separaron.
func _net_send_action(action: Dictionary) -> void:
	var picks = null
	if action.get("opt") is Array:
		# las Energías elegidas van aparte: en la lista está la variante "descartar N"
		picks = action["opt"]
		action = action.duplicate(true)
		action["opt"] = picks.size()
	var i := game.legal_actions().find(action)
	if i < 0:
		net_lost = "Desync: your move isn't in the list (bug). The game can't go on."
		_online_flag(false)
		return
	var msg := {"k": "act", "n": net_out, "i": i, "h": _net_hash()}
	if picks != null:
		msg["picks"] = picks
	net.send(msg)
	net_out += 1


## Relojes del duelo online: 30 minutos de partida y 3 por turno (en tiempo real).
## - Se termina el turno: el que tiene que jugar (en su computadora) termina el turno solo, o
##   elige la primera opción si se le está pidiendo algo.
## - Se termina la partida: lo avisa quien está jugando su turno (como una jugada más, así las
##   dos partidas lo aplican en el mismo punto); el motor juega 3 turnos más y decide.
func _update_clocks(dt: float) -> void:
	if mode != "duel" or game == null or match_clock < 0.0 or game.phase == "over" or net_lost != "":
		return
	if game.time_called_turn >= 0 and _time_seen != game.time_called_turn:
		_time_seen = game.time_called_turn
		match_clock = 0.0
		banner = {"p": -1, "turn": game.turn_number, "t": 0.0, "time": true}
	if game.turn_number <= 0:
		return                       # la preparación no cuenta
	if game.turn_number != _clock_turn:
		_clock_turn = game.turn_number
		turn_clock = turn_time
	if net.reconnecting or net.opp_away:
		return                       # alguien perdió la conexión: los relojes esperan
	match_clock = maxf(0.0, match_clock - dt)
	turn_clock = maxf(0.0, turn_clock - dt)
	if game.actor() != human or not _board_idle() or setup_screen != "":
		return
	if match_clock <= 0.0 and not _time_sent and game.time_called_turn < 0 and game.current == human:
		_time_sent = true
		game.call_time()
		net.send({"k": "act", "n": net_out, "time": true, "h": _net_hash()})
		net_out += 1
		return
	if turn_clock <= 0.0:
		var acts := game.legal_actions()
		if acts.is_empty():
			return
		var pick: Dictionary = acts[0]
		for a in acts:
			if a["t"] == "end":
				pick = a
		menu_level = "root"
		info_lines = []
		board_view = false
		pile_view = ""
		paused = false
		log_msg_local("Time's up for this turn.")
		_do(pick)


## Duelo online en curso (user://duelo_online.cfg): si la página se recarga o se cierra en
## plena partida, la próxima vez que entres con tu cuenta se anota la derrota (el rival ganó
## al no volver vos en 90 segundos).
const ONLINE_FLAG := "user://duelo_online.cfg"

func _online_flag(on: bool) -> void:
	if on:
		var f := FileAccess.open(ONLINE_FLAG, FileAccess.WRITE)
		if f != null:
			f.store_string(str(Time.get_unix_time_from_system()))
	elif FileAccess.file_exists(ONLINE_FLAG):
		DirAccess.remove_absolute(ONLINE_FLAG)


func _check_online_flag() -> void:
	if net == null and FileAccess.file_exists(ONLINE_FLAG) and cuenta != null and cuenta.signed_in():
		_online_flag(false)
		cuenta.record(false)


func log_msg_local(t: String) -> void:
	if game != null:
		game.log_lines.append("  " + t)


## Toca jugar al rival: si ya llegó su acción, se aplica como si la hubiera hecho la IA.
func _net_remote_step() -> void:
	if net_lost != "":
		return
	for j in net.inbox.size():
		var m: Dictionary = net.inbox[j]
		if str(m.get("k", "")) != "act":
			continue
		net.inbox.remove_at(j)
		if int(m.get("n", -1)) != net_in or int(m.get("h", 0)) != _net_hash():
			net_lost = "Desync: the two games no longer match. The game can't go on."
			_online_flag(false)
			return
		if m.get("time", false):
			net_in += 1
			game.call_time()            # el rival avisó que se terminó el tiempo
			_time_sent = true
			return
		var acts := game.legal_actions()
		var i := int(m.get("i", -1))
		if i < 0 or i >= acts.size():
			net_lost = "Desync: the opponent's move doesn't exist here."
			_online_flag(false)
			return
		net_in += 1
		var ra: Dictionary = acts[i]
		if m.get("picks") is Array:
			ra = ra.duplicate(true)
			ra["opt"] = m["picks"].map(func(x): return int(x))
		_do(ra)
		return


## Huella del estado: lo que tiene que dar igual en las dos computadoras.
func _net_hash() -> int:
	var parts: Array = [game.turn_number, game.phase, game.current, game.actor(), game.stadium]
	for p in game.players:
		parts.append([p.hand.size(), p.deck.size(), p.prizes.size(), p.discard.size(),
				p.all_in_play().map(func(x): return [x.top(), x.damage, x.energy.size()])])
	return hash(var_to_str(parts)) & 0x3fffffff


func _net_poll() -> void:
	net.poll()
	if mode != "duel":
		return
	for j in range(net.inbox.size() - 1, -1, -1):
		if str(net.inbox[j].get("k", "")) == "concede" and game.phase != "over":
			net.inbox.remove_at(j)
			game.concede(1 - human)
	if net.opp_left and game.phase != "over":
		game.abandon(1 - human)        # el rival se fue o no volvió en 90 segundos: ganaste
		return
	if net.status in ["closed", "error"] and net_lost == "" and game.phase != "over":
		net_lost = net.error if net.error != "" else "Connection lost."
		if cuenta != null:
			cuenta.record(false)       # no pudiste volver: el rival se queda con la partida
		_online_flag(false)


func _net_close() -> void:
	_online_flag(false)
	if net != null:
		net.close()
	net = null
	net_lost = ""


## Aplica una acción. Si la jugada tira monedas, primero se ven las monedas y recién
## después pasa lo que tenga que pasar: el resultado se calcula antes en una copia de la
## partida (el motor es determinista, así que las monedas de la copia son las reales).
func _do(action: Dictionary) -> void:
	if _tutorial_on() and game.actor() == human and net == null:
		if not tutorial.allows(action):
			snd.play("error")         # en el tutorial solo se hace lo que pide Lanette
			return
		tutorial.on_action(action)
	if net != null and game.actor() == human:
		_net_send_action(action)
	if not animations_on:
		_apply_now(action)
		return
	var coins := _preview_coins(action)
	if action["t"] == "attack":
		# Los de la Banca que cambian el golpe se avisan después (los Activos ya tienen su salto)
		_bodies_pending = game.bodies_for_action(action).filter(func(h): return h is String or not game.players.any(
				func(pl): return pl.active == h or pl.active2 == h))
	match action["t"]:
		"attack":
			# Confundido y salió cruz: no ataca, se golpea a sí mismo (animación propia)
			if _self_hit(action):
				if not coins.is_empty():
					_show_coins(coins, func(): anim_ataques._start_selfhit_anim(action, coins[0].size()),
							_attack_label(action).trim_suffix("!") + "... but it's confused!")
				else:
					anim_ataques._start_selfhit_anim(action, 0)
				return
			# Ataques que no le hacen daño a nadie (buscar, robar, unir Energía...): como un
			# Poké-Power, el Pokémon sale de su carta y da dos saltos
			var style := anim_ataques._attack_style(action)
			if style == "effect" and anim_ataques._start_effect_attack(action, coins):
				return
			if style == "bench" and battle_mode == 1:
				# Solo le pega a la Banca: se aplica ya (y se elige a quién) y después el atacante
				# se gira y dispara a la carta elegida (ver _check_bench_hits)
				_bench_shot = anim_pokemon._bench_shot_info(action)
				if not coins.is_empty():
					_show_coins(coins, func(): _apply_now(action, coins[0].size()), _attack_label(action))
				else:
					_apply_now(action)
				return
			if not coins.is_empty():
				_show_coins(coins, func(): anim_ataques._start_attack_anim(action, coins[0].size()), _attack_label(action))
			else:
				anim_ataques._start_attack_anim(action, 0)
		"power":
			var then := func():
				if not coins.is_empty():
					_show_coins(coins, func(): _apply_now(action, coins[0].size()), "")
				else:
					_apply_now(action)
			if not anim_cartas._start_power_anim(action, then):
				then.call()
		"trainer":
			var label := "%s %s." % ["You play" if game.actor() == human else "The opponent plays",
					CardDB.card_name(game.players[game.actor()].hand[action["h"]])]
			if _trainer_shown:
				# Ya se vio la carta (se jugó antes de elegir la opción): directo al efecto
				_trainer_shown = false
				tr_skip_id = CardDB.card_name(game.players[game.actor()].hand[action["h"]])
				if not coins.is_empty():
					_show_coins(coins, func(): _apply_now(action, coins[0].size()), label)
				else:
					_apply_now(action)
				return
			anim_cartas._start_trainer_anim(action)
			# La carta se muestra en la mesa, después las monedas y al final el efecto.
			trainer_anim["then"] = func():
				if not coins.is_empty():
					_show_coins(coins, func(): _apply_now(action, coins[0].size()), label)
				else:
					_apply_now(action)
		_:
			if not coins.is_empty():
				_show_coins(coins, func(): _apply_now(action, coins[0].size()), "")
			else:
				_apply_now(action)


## Aplica la acción en el motor y prepara las animaciones de lo que cambió.
func _apply_now(action: Dictionary, coins_shown: int = 0) -> void:
	var before := _snapshot()
	var start := game.coin_log.size()
	game.body_events.clear()
	game.checkup_mark = -1
	game.apply(action)
	mesa._collect_body_events()
	if coins_shown > 0:
		coins_seen = start + coins_shown     # esas monedas ya se mostraron
	if action["t"] == "first" and game.phase == "setup":
		_queue_opening_anims()
	_after_apply(before)
	ai_timer = AI_DELAY
	_rebuild_menu()


## Monedas que va a tirar la acción: [resultados, motivos], o [] si no tira ninguna.
## De un ataque, Entrenador o Poké-Power se adelantan solo sus monedas; las del cambio de
## turno que viene después (Dormido, Quemado) se ven en su momento, después del ataque.
func _preview_coins(action: Dictionary) -> Array:
	if game.phase != "main" or not action["t"] in ["attack", "trainer", "power", "end"]:
		return []
	var sim := game.clone()
	sim.apply(action)
	var n := sim.coin_log.size()
	if action["t"] != "end":
		n = 0
		while n < sim.coin_log.size() and sim.coin_reasons[n] == "":
			n += 1
	if n == 0:
		return []
	return [sim.coin_log.slice(0, n), sim.coin_reasons.slice(0, n)]


## ¿Este ataque termina con el atacante Confundido golpeándose a sí mismo? (se prueba en una
## copia de la partida, como las monedas)
func _self_hit(action: Dictionary) -> bool:
	if game.phase != "main" or action["t"] != "attack":
		return false
	var sim := game.clone()
	var n0 := sim.log_lines.size()
	sim.apply(action)
	return sim.log_lines.slice(n0).any(func(l): return str(l).contains("hurts itself"))


func _show_coins(coins: Array, then: Callable, label: String) -> void:
	var results: Array = coins[0]
	coin_anim = {"results": results, "reasons": coins[1], "i": 0, "t": 0.0, "then": then, "label": label,
			"per": COIN_TIME if results.size() <= 3 else COIN_TIME * 0.6}


func _attack_label(action: Dictionary) -> String:
	var box := [""]
	game.with_ctx(action.get("ctx", null), func():
		var att := game.current_player()
		box[0] = "%s used %s!" % [att.active.display_name(), att.active.attacks()[action["a"]]["name"]])
	return box[0]


## La animación que se ve ahora (en el mismo orden en que se reproducen), para que el turbo
## adelante solo esa. null: no hay ninguna.
func _anim_sig():
	for a in [power_anim, trainer_anim, coin_anim, evo_anim, anim]:
		if not a.is_empty():
			return a
	for q in [bench_fx, check_anim, ko_anim, move_anim, energy_anim, toss_anim, prize_anim]:
		if not q.is_empty():
			return q[0]
	if not banner.is_empty():
		return banner
	if not deck_anim.is_empty():
		return deck_anim[0]
	if not vs_anim.is_empty():
		return vs_anim
	return null


## Estado antes de una acción, para saber qué animar después.
func _snapshot() -> Dictionary:
	var mons := {}
	for pl in game.players:
		for m in pl.all_in_play():
			mons[m] = {"p": pl.index, "cards": m.cards.duplicate(), "energy": m.energy.duplicate(), "tool": m.tool, "tm": m.tm}
	return {"energy": anim_cartas._energy_snapshot(), "places": anim_ataques._places(), "phase": game.phase, "bench": anim_pokemon._bench_damage(),
			"piles": [[game.players[0].discard.duplicate(), game.players[0].hand.duplicate()],
					[game.players[1].discard.duplicate(), game.players[1].hand.duplicate()]],
			"decks": [game.players[0].deck.duplicate(), game.players[1].deck.duplicate()], "dlog": game.deck_log.size(), "mons": mons}


func _after_apply(before: Dictionary) -> void:
	monedas._check_coins()
	anim_pokemon._check_evolutions()
	anim_cartas._check_energy(before["energy"])
	_check_recovered(before["piles"])
	anim_cartas._check_tossed(before)
	anim_cartas._check_searched(before)
	anim_ataques._check_moves(before)
	anim_pokemon._check_bench_hits(before)


## Cartas que pasaron de la pila de descarte a la mano: vuelan del descarte a la mano.
func _check_recovered(piles: Array) -> void:
	if not animations_on:
		return
	for pi in 2:
		var lost: Array = piles[pi][0].duplicate()
		for c in game.players[pi].discard:
			lost.erase(c)
		var gained: Array = game.players[pi].hand.duplicate()
		for c in piles[pi][1]:
			gained.erase(c)
		var ids: Array = []
		for c in gained:
			if c in lost:
				lost.erase(c)
				ids.append(c)
		if not ids.is_empty():
			var ra := {"k": "recover", "p": pi, "ids": ids, "t": 0.0, "dur": anim_cartas._draw_duration(ids.size()) + 0.3}
			if pi == human and ids.size() <= CU_MAX:
				ra["closeup"] = true        # la carta se muestra grande en el centro y entra a la mano
				ra["dur"] = ids.size() * (CU_IN + CU_HOLD + CU_OUT)
			deck_anim.append(ra)


func _rebuild_menu() -> void:
	paneles._atk_bodies.clear()
	atk_prompt = {}
	stadium_ready = mode == "duel" and game != null and game.phase == "main" and game.actor() == human \
			and game.legal_actions().any(func(x): return x["t"] == "power" and x.get("s", 0) == Trainers.STADIUM_SLOT)
	bodies_now = game.bodies_in_effect() if mode == "duel" and game != null and game.phase == "main" \
			and game.actor() == human and animations_on else {}
	menu_items.clear()
	cursor = 0
	scroll = 0
	if intro == "call":
		menu_level = "list"
		menu_items.append({"label": "Heads", "call": true})
		menu_items.append({"label": "Tails", "call": false})
		return
	if intro != "" or game.phase == "over" or game.actor() != human:
		return
	if game.pending_choice_kind() == "prize":
		return            # se elige en el selector de Premios
	var actions := game.legal_actions()
	if _tutorial_on() and not tutorial.shows_menu():
		actions = actions.filter(tutorial.allows)      # solo lo que pide Lanette
	if game.phase != "main":
		menu_level = "list"
		for a in actions:
			menu_items.append({"label": game.describe(a), "action": a})
		return
	if game.turn_number != menu_turn:
		# Turno nuevo: siempre se arranca desde el menú principal de la mesa
		menu_turn = game.turn_number
		menu_level = "root"
		category = ""
	if menu_level == "tr_pick":
		var legal := game.legal_actions()
		for a in tr_pick:
			if legal.has(a):
				menu_items.append({"label": _tr_variant_label(a), "action": a, "tr_after": true})
		if not menu_items.is_empty():
			return
		menu_level = "root"
		tr_pick = []
	if menu_level == "confirm_end":
		# (antes la pregunta misma era la opción "sí", y no se entendía cómo terminar el turno)
		menu_items.append({"label": "Yes, end turn without attacking", "confirm": true})
		menu_items.append({"label": "No, go back", "confirm": false})
		cursor = 1
		return
	if menu_level == "list":
		var groups := {}           # búsquedas en el mazo: una sola opción que abre el mazo
		for a in actions:
			if CATEGORY.get(a["t"], "") != category:
				continue
			var gk := _deck_pick_key(a)
			if gk != "":
				if not groups.has(gk):
					var a2: Dictionary = a.duplicate(true)
					if a["t"] == "trainer":
						a2["p"].erase("pick")
					a2["p"].erase("pick")
					var gpile := gk.get_slice("|", 0)
					groups[gk] = {"label": game.describe(a2) + (" · search deck" if gpile == "deck" else " · discard pile"),
							"deck_group": {}, "pile": gpile, "card_h": int(a["h"]) if a.has("h") else -1}
					menu_items.append(groups[gk])
				groups[gk]["deck_group"][a["p"]["pick"]] = a
				continue
			var hid: String = game.players[human].hand[int(a["h"])] if a["t"] == "trainer" else ""
			if a["t"] == "trainer" and not CardDB.is_pokemon_tool(hid) and not CardDB.is_tm(hid):
				# Un renglón por carta: las opciones se eligen después de jugarla (las
				# Herramientas y MT no: primero se elige a qué Pokémon se unen)
				var tk := "tr|%d" % int(a["h"])
				if groups.has(tk):
					groups[tk]["tr_variants"].append(a)
					groups[tk]["label"] = CardDB.card_name(hid) + _pile_suffix(hid)
					continue
				groups[tk] = {"label": _label(a) + _pile_suffix(hid), "action": a, "tr_variants": [a]}
				menu_items.append(groups[tk])
				continue
			menu_items.append({"label": _label(a), "action": a})
		if not menu_items.is_empty():
			return
		menu_level = "root"
	var cats := {}
	for a in actions:
		cats[CATEGORY.get(a["t"], "?")] = true
	for c in CATEGORY_ORDER:
		if cats.has(c):
			menu_items.append({"label": c, "category": c})


## Lista de ataques: ▲▼ cambia de ataque (un renglón por ataque, aunque tenga varias opciones:
## las decisiones se preguntan después de elegirlo, ver _start_attack_prompt). En dobles, ◀▶
## cambia de Pokémon atacante (tus dos Activos) y ▲▼ recorre solo los ataques de ese.
func _attack_nav(k: int) -> void:
	var cur: Dictionary = menu_items[cursor]["action"]
	var who := attack_attacker(cur)
	if k in [KEY_LEFT, KEY_RIGHT]:
		if not game.is_doubles():
			return
		for i in menu_items.size():
			var a: Dictionary = menu_items[i].get("action", {})
			if a.get("t", "") == "attack" and attack_attacker(a) != who:
				cursor = i
				marquee_t0.clear()
				snd.play("move")
				return
		return
	var firsts: Array = []
	var seen := {}
	for i in menu_items.size():
		var a: Dictionary = menu_items[i].get("action", {})
		if a.get("t", "") != "attack" or attack_attacker(a) != who:
			continue
		var key := int(a.get("a", -1))
		if not seen.has(key):
			seen[key] = true
			firsts.append(i)
	if firsts.size() < 2:
		return
	var at := 0
	for j in firsts.size():
		if int(menu_items[firsts[j]]["action"].get("a", -1)) == int(cur.get("a", -1)):
			at = j
	at = posmod(at + (1 if k == KEY_DOWN else -1), firsts.size())
	cursor = firsts[at]
	marquee_t0.clear()


## En dobles, qué Activo propio ataca: false el primero, true el segundo (según "ctx").
func attack_attacker(act: Dictionary) -> bool:
	var c = act.get("ctx", null)
	if c == null or not (c is Array) or game == null:
		return false
	return bool(c[game.actor()]) if game.actor() >= 0 else false


## El Pokémon del rival que recibe el ataque, como lugar real en la mesa (-1 Activo,
## ACTIVE2 el segundo Activo, 0.. la Banca): en dobles sale de "ctx" y de "tg".
func attack_target_slot(act: Dictionary) -> int:
	var tg := int(act.get("tg", -2))
	var c = act.get("ctx", null)
	var swapped := false
	if c is Array and game != null and game.actor() >= 0:
		swapped = bool(c[1 - game.actor()])
	if tg == -2 or tg == -1:
		return PlayerState.ACTIVE2 if swapped else -1
	if tg == PlayerState.ACTIVE2 and swapped:
		return -1
	return tg


## Las opciones del menú que son el mismo ataque (todas sus variantes, en el orden del menú).
func attack_variants_of(act: Dictionary) -> Array:
	var out: Array = []
	var who := attack_attacker(act)
	for i in menu_items.size():
		var other: Dictionary = menu_items[i].get("action", {})
		if other.get("t", "") == "attack" and int(other.get("a", -1)) == int(act.get("a", -2)) \
				and attack_attacker(other) == who:
			out.append(i)
	return out


## Elegiste un ataque que tiene decisiones: primero la opción ("opt": sí/no, cuántas, qué tipo...)
## y después, si queda más de un objetivo posible, a quién apuntar.
func _start_attack_prompt(cands: Array) -> void:
	atk_prompt = {"cands": cands}
	if not _prompt_opt_stage():
		_prompt_tg_stage()


func _prompt_opt_stage() -> bool:
	var cands: Array = atk_prompt["cands"]
	var by_opt := {}
	var order: Array = []
	for i in cands:
		var o = menu_items[i]["action"].get("opt", false)
		var key := var_to_str(o)
		if not by_opt.has(key):
			by_opt[key] = i
			order.append(o)
	if order.size() < 2:
		return false
	var kind := "list"
	if order.all(func(o): return o is int):
		kind = "count"
		order.sort()
		if _prompt_picks_stage():
			return true
	elif order.all(func(o): return o is bool):
		kind = "yesno"
		order = [true, false]
	var choices: Array = []
	for o in order:
		var lab := ""
		if kind == "yesno":
			lab = "Yes" if o else "No"
		elif kind == "count":
			lab = str(o)
		else:
			lab = _opt_label(o, menu_items[by_opt[var_to_str(o)]]["action"])
		choices.append({"label": lab, "i": by_opt[var_to_str(o)], "opt": o})
	atk_prompt["stage"] = "opt"
	atk_prompt["kind"] = kind
	atk_prompt["choices"] = choices
	atk_prompt["sel"] = 0
	cursor = choices[0]["i"]
	return true


## Crush and Burn y parecidos ("descartá las Energías que quieras de tus Pokémon"): en vez de
## un número, la lista de Energías de tus Pokémon para marcar cuáles descartar.
func _prompt_picks_stage() -> bool:
	var act: Dictionary = menu_items[atk_prompt["cands"][0]]["action"]
	var me := game.players[human]
	var att: PokemonInPlay = me.active2 if attack_attacker(act) and me.active2 != null else me.active
	if att == null:
		return false
	var v: Dictionary = AttackEffects.parse(att.top(), att.attacks()[int(act["a"])])["variable"]
	if str(v.get("k", "")) != "any_energy" or str(v.get("mode", "")) == "self_counters":
		return false
	var cards: Array = AttackEffects.any_energy_cards(me, att, AttackEffects.unlimited(v))
	# Solo vale la pena marcar una por una si no son todas iguales (mismo nombre y mismo Pokémon)
	var kinds := {}
	for c in cards:
		kinds[CardDB.card_name(c[1]) + "@" + str(c[0].get_instance_id() if c[0] != null else 0)] = true
	if kinds.size() < 2:
		return false
	var choices: Array = []
	for j in cards.size():
		var h: PokemonInPlay = cards[j][0]
		var nm := CardDB.card_name(cards[j][1])
		choices.append({"label": ("%s · %s" % [nm.trim_suffix(" Energy"), h.display_name()]) if h != null else nm,
				"pick": j, "e": cards[j][1]})
	choices.append({"label": "", "go": true})
	atk_prompt["stage"] = "picks"
	atk_prompt["kind"] = "picks"
	atk_prompt["choices"] = choices
	atk_prompt["marked"] = []
	atk_prompt["max"] = int(v.get("max", 999))
	atk_prompt["sel"] = 0
	return true


func _prompt_tg_stage() -> bool:
	var cands: Array = atk_prompt["cands"]
	var by_tg := {}
	for i in cands:
		var tg := attack_target_slot(menu_items[i]["action"])    # en dobles, también cuál Activo
		if not by_tg.has(tg):
			by_tg[tg] = i
	if by_tg.size() < 2:
		return false
	# Del Activo a la Banca, de izquierda a derecha
	var tgs: Array = by_tg.keys()
	tgs.sort_custom(func(x, y): return _tg_order(x) < _tg_order(y))
	var choices: Array = []
	for tg in tgs:
		choices.append({"label": "", "i": by_tg[tg], "tg": tg})
	atk_prompt["stage"] = "tg"
	atk_prompt["kind"] = "target"
	atk_prompt["choices"] = choices
	atk_prompt["sel"] = 0
	cursor = choices[0]["i"]
	return true


func _tg_order(tg: int) -> int:
	if tg == -1:
		return -3
	if tg == PlayerState.ACTIVE2:
		return -2
	return tg


## Cómo se llama una opción de la lista: el tipo de Energía, la carta de la mano, el ataque copiado.
func _opt_label(o, act: Dictionary) -> String:
	if o is String:
		if o == "":
			return "None"
		if not CardDB.get_card(o).is_empty():
			return CardDB.card_name(o)
		return o
	if o is Dictionary and o.has("cp_card"):
		var atks: Array = CardDB.get_card(str(o["cp_card"])).get("attacks", [])
		var j := int(o.get("cp_a", 0))
		return str(atks[j].get("name", "")) if j < atks.size() else "?"
	return game.describe(act)


## Teclas mientras se responde la pregunta del ataque.
func _attack_prompt_input(k: int, accept: bool, back: bool) -> void:
	var choices: Array = atk_prompt["choices"]
	var n := choices.size()
	if k in [KEY_UP, KEY_LEFT] or k in [KEY_DOWN, KEY_RIGHT]:
		var step := -1 if k in [KEY_UP, KEY_LEFT] else 1
		if atk_prompt["kind"] == "count" and k in [KEY_UP, KEY_DOWN]:
			step = -step       # ▲ sube la cantidad
		var sel: int = atk_prompt["sel"]
		if atk_prompt["kind"] == "count":
			sel = clampi(sel + step, 0, n - 1)
		else:
			sel = posmod(sel + step, n)
		atk_prompt["sel"] = sel
		if choices[sel].has("i"):
			cursor = choices[sel]["i"]
		marquee_t0.clear()
	elif back:
		# X: vuelve a la lista de ataques, sin atacar
		var first: int = atk_prompt["cands"][0]
		atk_prompt = {}
		cursor = first
	elif accept and atk_prompt["stage"] == "picks":
		var chp: Dictionary = choices[atk_prompt["sel"]]
		var marked: Array = atk_prompt["marked"]
		if not chp.get("go", false):
			if chp["pick"] in marked:
				marked.erase(chp["pick"])
			elif marked.size() < int(atk_prompt.get("max", 999)):
				marked.append(chp["pick"])
			else:
				snd.play("error")
				return
			snd.play("move")
			return
		# Atacar descartando las marcadas: la variante con esa cantidad (y después, a quién)
		var nk := marked.size()
		atk_prompt["cands"] = atk_prompt["cands"].filter(func(i): return var_to_str(menu_items[i]["action"].get("opt", false)) == var_to_str(nk))
		if atk_prompt["cands"].is_empty():
			return
		var picks: Array = marked.duplicate()
		picks.sort()
		atk_prompt["picks"] = picks
		cursor = atk_prompt["cands"][0]
		if _prompt_tg_stage():
			atk_prompt["picks"] = picks
			return
		var act0: Dictionary = menu_items[atk_prompt["cands"][0]]["action"].duplicate(true)
		if nk > 0:
			act0["opt"] = picks
		atk_prompt = {}
		ai_timer = AI_DELAY
		menu_level = "root"
		category = ""
		_do(act0)
	elif accept:
		var ch: Dictionary = choices[atk_prompt["sel"]]
		if atk_prompt["stage"] == "opt":
			var o = ch["opt"]
			atk_prompt["cands"] = atk_prompt["cands"].filter(func(i): return var_to_str(menu_items[i]["action"].get("opt", false)) == var_to_str(o))
			if _prompt_tg_stage():
				return
		var act: Dictionary = menu_items[ch["i"]]["action"]
		if atk_prompt.has("picks") and not atk_prompt["picks"].is_empty():
			act = act.duplicate(true)
			act["opt"] = atk_prompt["picks"]       # las Energías elegidas (Crush and Burn)
		atk_prompt = {}
		ai_timer = AI_DELAY
		menu_level = "root"
		category = ""
		_do(act)


## Jugadas que buscan una carta de tu mazo y la eligen en el menú (Energy Search, Poké Ball...):
## la clave para juntarlas en una sola opción, o "" si no es una de esas.
func _deck_pick_key(a: Dictionary) -> String:
	if not a.has("p") or not a["p"] is Dictionary or not a["p"].has("pick") or not a["t"] in ["trainer", "power"]:
		return ""
	var me := game.players[human]
	var pick := str(a["p"]["pick"])
	var txt := ""
	if a["t"] == "trainer":
		txt = str(CardDB.get_card(me.hand[a["h"]]).get("text", ""))
	else:
		var holder := me.slot(int(a.get("s", -1))) if int(a.get("s", -1)) != Trainers.STADIUM_SLOT else null
		for ab in (holder.abilities() if holder != null else []):
			if ab.get("name", "") == a["n"]:
				txt = str(ab.get("text", ""))
	var pile := ""
	if (me.deck.has(pick) or pick == "") and txt.to_lower().contains("search your deck"):
		pile = "deck"            # pick "": jugarla sin tomar nada (es el "Take nothing" del mazo)
	elif me.discard.has(pick) and txt.to_lower().contains("discard pile"):
		pile = "discard"
	if pile == "":
		return ""
	var a2: Dictionary = a.duplicate(true)
	a2["p"].erase("pick")
	return pile + "|" + str(a2)


## Para el menú de Entrenadores: todas las cartas que buscan en el mazo dicen "search deck"
## (y las que toman del descarte, "discard pile"), no solo las que eligen la carta en el menú.
func _pile_suffix(id: String) -> String:
	var tx := str(CardDB.get_card(id).get("text", "")).to_lower()
	if "search your deck" in tx:
		return " · search deck"
	if "from your discard pile" in tx:
		return " · discard pile"
	return ""


func _label(a: Dictionary) -> String:
	if a["t"] == "attack":
		var box := [""]
		game.with_ctx(a.get("ctx", null), func():
			var atk: Dictionary = game.current_player().active.attacks()[a["a"]]
			box[0] = atk.get("damage_text", ""))
		var dmg: String = box[0]
		return game.describe(a) + ("  " + dmg if dmg != "" else "")
	return game.describe(a)


# ===========================================================================
# Input
# ===========================================================================

func _unhandled_input(event: InputEvent) -> void:
	if event.is_pressed():
		idle_since = Clock.ms() / 1000.0     # tocaste algo: el Activo deja de esperar
	if event is InputEventJoypadButton and event.pressed:
		_joypad(event)
		return
	if event is InputEventMouse:
		if _trans.is_empty() and raton != null:
			raton.handle(event)
		return
	if not (event is InputEventKey and event.pressed):
		return
	if not _trans.is_empty():
		return
	var k: int = event.keycode
	if k == KEY_F11 and not event.echo:
		_toggle_fullscreen()
		return
	var accept := k in [KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
	var back := k in [KEY_X, KEY_ESCAPE, KEY_BACKSPACE]
	if pokedex.is_open:
		pokedex.input(k, accept, back, event.echo)
		return
	if mode == "duel" and not entry.is_empty():
		if accept and not event.echo and entry["stage"] != "fly" and entry["t"] > ENTRY_SLIDE:
			if entry["stage"] == "in":
				entry["t"] = 99.0          # Z: el texto entero
				entry["stage"] = "wait"
			else:
				entry["stage"] = "fly"
				entry["fly"] = 0.0
				snd.play("ok")
		return
	if mode == "duel" and not rival_intro.is_empty():
		if (accept or back) and not event.echo and rival_intro["t"] > 0.3:
			rival_intro["t"] = maxf(rival_intro["t"], RIVAL_INTRO_TIME - 0.25)    # Z la apura
		return
	if mode == "title":
		if title_attract:
			if (accept or k == KEY_ESCAPE) and not event.echo:
				snd.play("accept")
				_go(func(): title_attract = false, "iris")
			return
		if not info_lines.is_empty() and title_view in ["online", "ladder"]:     # ficha desde la lista de un mazo
			fichas._info_keys(k, accept, back, event.echo)
			return
		if title_view == "online":
			online.input(event)
			return
		if title_view == "account":
			cuenta.input(event)
			return
		if title_view == "format":
			fmt_menu.input(k, accept and not event.echo, k in [KEY_X, KEY_ESCAPE, KEY_BACKSPACE] and not event.echo)
			return
		if title_view == "torneo":
			torneo.input(k, accept and not event.echo, k in [KEY_X, KEY_ESCAPE, KEY_BACKSPACE] and not event.echo)
			return
		if not info_lines.is_empty():      # la ficha de una carta (desde la lista de un mazo)
			fichas._info_keys(k, accept, back, event.echo)
			return
		titulo._title_input(k, accept and not event.echo)
		return
	if mode == "campaign":
		if not info_lines.is_empty():      # la ficha de una carta (p. ej. desde un sobre)
			fichas._info_keys(k, accept, back, event.echo)
			return
		campaign.input(event)
		return
	if mode == "editor":
		if not info_lines.is_empty():
			fichas._info_keys(k, accept, back, event.echo)
			return
		_editor_sound(k, event.echo)
		editor.input(event)
		return
	if net_lost != "":
		if accept and not event.echo:
			_net_close()
			_go(func(): mode = "title")
		return
	if paused:
		paneles._pause_input(k, accept and not event.echo, back and not event.echo)
		return
	if k == KEY_P and not event.echo and game.phase != "over" and intro == "":
		paneles._open_pause()
		return
	if _tutorial_on() and tutorial.talking():
		tutorial.input(accept and not event.echo)     # Lanette habla: Z sigue
		return
	if accept and not event.echo and game != null and game.phase != "over" and intro not in ["call", "coin"] \
			and (game.actor() != human or not _board_idle()):
		# Z: adelantar la jugada (la moneda que decide quién empieza no se adelanta) que se está viendo; si el rival está pensando, que juegue ya
		turbo = true
		_turbo_busy = not _board_idle()
		_turbo_wait = 0.0
		_turbo_sig = _anim_sig()
		if not _turbo_busy:
			ai_timer = minf(ai_timer, 0.05)
	if not power_anim.is_empty():
		if accept and not event.echo:
			power_anim["t"] = maxf(power_anim["t"], power_anim["dur"] - 0.2)    # Z adelanta
		return
	if not trainer_anim.is_empty():
		if accept and not event.echo:
			trainer_anim["t"] = maxf(trainer_anim["t"], 0.72)    # Z adelanta
		return
	if not coin_anim.is_empty():
		if accept and not event.echo:
			coin_anim["per"] = minf(coin_anim["per"], COIN_FAST)   # Z acelera las monedas
		return
	if not evo_anim.is_empty():
		if accept and not event.echo and evo_anim.has("note_t"):
			evo_anim["note_t"] = anim_pokemon.EVO_NOTE_TIME     # Z cierra el aviso
		return
	if not vs_anim.is_empty():
		if accept and not event.echo:
			vs_anim["t"] = maxf(vs_anim["t"], 0.86)     # Z lo saltea
		return
	if anim_cartas._deck_showing():
		if accept and not event.echo:
			deck_anim[0]["t"] = deck_anim[0]["dur"]     # Z la saltea
		return
	if anim_cartas._prize_showing() and prize_anim[0].get("choose", false):
		var n := paneles._prize_pile_size(prize_anim[0]["p"])
		if k in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
			snd.play("move")
		match k:
			KEY_LEFT: prize_cursor = maxi(0, prize_cursor - 1)
			KEY_RIGHT: prize_cursor = mini(n - 1, prize_cursor + 1)
			KEY_UP: prize_cursor = prize_cursor - 3 if prize_cursor >= 3 else prize_cursor
			KEY_DOWN: prize_cursor = prize_cursor + 3 if prize_cursor + 3 < n else prize_cursor
		if k == KEY_C and not event.echo:
			var pile: Array = paneles._prize_pile(prize_anim[0]["p"])
			var ci := clampi(prize_cursor, 0, pile.size() - 1)
			if not pile.is_empty() and pile[ci][1]:
				snd.play("ok")
				var cid: String = pile[ci][0]
				fichas._open_info([func(): return fichas._card_lines(cid, null)], 0)
			return
		if accept and not event.echo and not (_tutorial_on() and tutorial.prize_locked()):
			paneles._pick_prize(prize_cursor)
		return
	if not prize_anim.is_empty() and anim.is_empty() and energy_anim.is_empty():
		if accept and not event.echo:
			prize_anim[0]["t"] = maxf(prize_anim[0]["t"], 0.82)   # Z adelanta
		return
	if accept and not event.echo and anim_cartas._deck_showing() and deck_anim[0].get("closeup", false):
		# Z: la carta que se está mirando se va ya a la mano
		var per := CU_IN + CU_HOLD + CU_OUT
		var t0: float = deck_anim[0]["t"]
		var i := int(t0 / per)
		deck_anim[0]["t"] = maxf(t0, i * per + CU_IN + CU_HOLD)
		return
	if anim.get("scene", false) and accept and not event.echo:
		if anim.get("mini", false):
			MiniBattle.skip(anim)
		else:
			BattleScene.skip(anim)     # Z saltea la escena de batalla
		return
	if not anim.is_empty() or not energy_anim.is_empty() or not ko_anim.is_empty() or not check_anim.is_empty() or not move_anim.is_empty():
		return
	if anim_pokemon._banner_showing():
		if accept and not event.echo:
			banner["t"] = maxf(banner["t"], 0.85)
		return
	if not info_lines.is_empty():
		fichas._info_keys(k, accept, back, event.echo)
		return
	if game.phase == "over":
		if _tutorial_on() and tutorial.waits_for_over():
			return              # primero habla Lanette (su paso cierra la lección)
		if accept and not event.echo and paneles._results_showing():
			snd.play("ok")
			if campaign_rival != "":
				var won: bool = game.winner == human
				_go(func():
					mode = "campaign"
					campaign.after_duel(won))
			elif torneo_on:
				var won_t: bool = game.winner == human
				var draw_t: bool = game.winner == 2
				torneo_on = false
				_go(func():
					mode = "title"
					title_view = "torneo"
					snd.music("title")
					torneo.after_game(won_t, draw_t))
			else:
				_net_close()
				_go(func(): mode = "title")
		return
	# La mano y la mesa van antes que las ventanas de cartas: se pueden mirar en medio de una
	# elección (PokéNav, buscar en el mazo...) y al cerrarlas vuelve la ventana
	if pile_view != "":
		_nav_sound(k, false, back and not event.echo)
		paneles._hand_input(k, accept and not event.echo, back)
		return
	if board_view:
		_nav_sound(k, false, back and not event.echo)
		paneles._board_input(k, accept and not event.echo, back, event.echo)
		return
	if setup_screen != "":
		if not event.echo and k == KEY_B:
			snd.play("ok")
			board_view = true
			board_sel = [human, -1]
			return
		if not event.echo and (k == KEY_D or (k == KEY_M and setup_screen != "hand")):
			snd.play("ok")
			pile_view = "hand" if k == KEY_M else "discard"
			pile_side = 0
			hand_cursor = 0
			return
		_setup_input(k, accept and not event.echo, back and not event.echo, event.echo)
		return
	if not prize_view.is_empty() and prize_view["open"]:
		paneles._prize_view_input(k, accept and not event.echo, (back or k == KEY_R) and not event.echo)
		return
	if k == KEY_R and not event.echo and paneles._prizes_revealed():
		paneles._open_prize_view()
		return
	if k in [KEY_B, KEY_M, KEY_D, KEY_C] and not event.echo:
		snd.play("ok")
	if k == KEY_TAB and not event.echo:
		snd.play("ok" if not show_log else "back")
	if k == KEY_B and not event.echo:
		board_view = true
		board_sel = [human, -1]
		show_log = false
		return
	if k == KEY_M and not event.echo and _setup_hand_ok():
		setup_screen = "hand"         # en la preparación, M vuelve a la pantalla de la mano
		_setup_closed = false
		return
	if (k == KEY_M or k == KEY_D) and not event.echo:
		pile_view = "hand" if k == KEY_M else "discard"
		pile_side = 0
		hand_cursor = 0
		show_log = false
		return
	if k == KEY_TAB and not event.echo:
		show_log = not show_log
		log_scroll = 0
		return
	if k == KEY_C and not event.echo:
		fichas._open_cursor_info()
		return
	if show_log:
		if k == KEY_UP:
			log_scroll = mini(log_scroll + 1, maxi(0, paneles._log_rows().size() - paneles.LG_ROWS))
		elif k == KEY_DOWN:
			log_scroll = maxi(0, log_scroll - 1)
		elif back:
			show_log = false
		return
	if game.actor() != human and intro != "call":
		if accept and not event.echo:
			ai_timer = minf(ai_timer, 0.05)     # Z: que la IA siga sin esperar
		return
	if menu_items.is_empty() or not ball_open.is_empty():
		return
	cursor = clampi(cursor, 0, menu_items.size() - 1)     # el menú pudo achicarse (un clic viejo)
	_nav_sound(k, accept and not event.echo, back and not event.echo and menu_level in ["list", "confirm_end"])
	if back and not event.echo and menu_level == "root" and game.phase == "main":
		paneles._open_pause()        # X en el menú principal: pausa
		return
	if menu_level == "root" and game.phase == "main" and k in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		# Opciones en dos columnas: ◀▶ cambia de columna, ▲▼ de fila
		var n := menu_items.size()
		match k:
			KEY_UP: cursor = cursor - 2 if cursor >= 2 else cursor
			KEY_DOWN: cursor = cursor + 2 if cursor + 2 < n else cursor
			KEY_LEFT: cursor = cursor - 1 if cursor % 2 == 1 else cursor
			KEY_RIGHT: cursor = cursor + 1 if cursor % 2 == 0 and cursor + 1 < n else cursor
		marquee_t0.clear()
		return
	if not atk_prompt.is_empty():
		_attack_prompt_input(k, accept and not event.echo, back and not event.echo)
		return
	if menu_level == "list" and category == "Attack" \
			and k in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT] and menu_items[cursor].has("action"):
		_attack_nav(k)
		return
	if accept and not event.echo and menu_level == "list" and category == "Attack" \
			and menu_items[cursor].get("action", {}).get("t", "") == "attack" \
			and attack_variants_of(menu_items[cursor]["action"]).size() > 1:
		_start_attack_prompt(attack_variants_of(menu_items[cursor]["action"]))
		return
	if menu_level == "list" and paneles._choice_cards() and k in [KEY_LEFT, KEY_RIGHT]:
		k = KEY_UP if k == KEY_LEFT else KEY_DOWN       # elección de cartas en la tira: ◀▶
	if k == KEY_UP:
		cursor = (cursor - 1 + menu_items.size()) % menu_items.size()
		marquee_t0.clear()
	elif k == KEY_DOWN:
		cursor = (cursor + 1) % menu_items.size()
		marquee_t0.clear()
	elif back and menu_level == "tr_pick":
		snd.play("error")            # la carta ya se jugó: hay que elegir
	elif back and menu_level in ["list", "confirm_end"] and game.phase == "main":
		menu_level = "root"
		_rebuild_menu()
	elif accept and not event.echo:
		var item: Dictionary = menu_items[cursor]
		if item.has("call"):
			_opening_call(item["call"])
			return
		if item.has("category"):
			if item["category"] == "End turn":
				if game.legal_actions().any(func(a): return a["t"] == "attack"):
					menu_level = "confirm_end"      # todavía podés atacar: preguntar antes
					_rebuild_menu()
				else:
					menu_level = "root"
					_do({"t": "end"})
					return
			else:
				category = item["category"]
				menu_level = "list"
		elif item.has("deck_group"):
			# Buscar en el mazo (si es un Entrenador, primero se abre su Poké Ball)
			if animations_on and ball_open.is_empty() and paneles._menu_ball(item) >= 0 and _ui_tex("pokeballs") != null:
				ball_open = {"i": cursor, "t0": Clock.ms(), "act": {}, "item": item}
				return
			_open_deck_group(item)
			return
		elif item.has("tr_after"):
			snd.play("ok")
			tr_pick = []
			menu_level = "root"
			category = ""
			_trainer_shown = true
			_do(item["action"])
			return
		elif item.has("confirm"):
			menu_level = "root"
			if item["confirm"]:
				_do({"t": "end"})
				return
		else:
			# Pokémon y Entrenadores de la mano: primero se abre su Poké Ball
			if animations_on and ball_open.is_empty() and paneles._menu_ball(item) >= 0 and _ui_tex("pokeballs") != null:
				ball_open = {"i": cursor, "t0": Clock.ms(), "act": item["action"], "variants": item.get("tr_variants", [])}
				return
			_run_list_action(item["action"], item.get("tr_variants", []))
			return
		_rebuild_menu()
	if cursor < scroll:
		scroll = cursor
	elif cursor >= scroll + MENU_LINES:
		scroll = cursor - MENU_LINES + 1


## La acción elegida en la lista (después de que se abra la Poké Ball, si tiene).
func _run_list_action(action: Dictionary, variants: Array = []) -> void:
	ai_timer = AI_DELAY
	if action.get("t", "") in ["attack", "end", "trainer"]:
		# Atacar o terminar: el próximo turno arranca en el menú principal.
		# Un Trainer también vuelve al menú principal (no se queda en la lista).
		menu_level = "root"
		category = ""
	if variants.size() > 1:
		# Entrenador con opciones: se juega y después se elige
		_play_trainer_first(action, func():
			tr_pick = variants.duplicate()
			menu_level = "tr_pick"
			_rebuild_menu())
		return
	_do(action)


## Buscar en el mazo (o en el descarte): se elige mirando la pila entera. Si es un
## Entrenador, primero se juega (se ve la carta) y después se mira el mazo.
func _open_deck_group(item: Dictionary) -> void:
	var dmap: Dictionary = item["deck_group"].duplicate()
	var open_search := func(locked: bool):
		search = {"kind": "menu", "map": dmap, "skip": -1, "pile": item.get("pile", "deck"),
				"prompt": str(item["label"]).trim_suffix(" · search deck").trim_suffix(" · discard pile"),
				"locked": locked}
		if dmap.has(""):       # se puede jugar sin tomar nada: es la última fila
			search["skip_act"] = dmap[""]
			dmap.erase("")
		setup_screen = "search"
		setup_cursor = 0
	snd.play("ok")
	var first: Dictionary = dmap.values()[0] if not dmap.is_empty() else {}
	if first.get("t", "") == "trainer":
		_play_trainer_first(first, func(): open_search.call(true))
	else:
		# Un Poké-Power o un ataque que busca en el mazo (Form Change de Deoxys...): una vez que
		# se mira el mazo ya se usó, no se puede volver atrás
		open_search.call(true)
		search["shown"] = false


## Se ve la carta de Entrenador jugándose (como siempre) y después `then` (elegir la opción).
## La acción se aplica recién con la opción elegida (_trainer_shown: sin volver a animarla).
func _play_trainer_first(action: Dictionary, then: Callable) -> void:
	menu_level = "root"
	category = ""
	if not animations_on:
		then.call()
		return
	anim_cartas._start_trainer_anim(action)
	trainer_anim["then"] = then


## Texto de una opción del Entrenador ya jugado (sin repetir el nombre de la carta).
func _tr_variant_label(a: Dictionary) -> String:
	var t: String = game.describe(a)
	var nm := CardDB.card_name(game.players[human].hand[int(a["h"])])
	for sep in [": ", " → ", " - ", " · ", " "]:
		if t.begins_with(nm + sep):
			var rest := t.substr(nm.length() + sep.length()).strip_edges()
			if rest != "":
				return rest
	return t


var ball_open := {}          # Poké Ball del menú que se está abriendo: {"i", "t0", "act", "item"}
## Entrenadores con opciones (Professor Rowan, Energy Search...): un solo renglón en la lista;
## al elegirlo la carta se juega (se ve) y recién después se elige la opción.
var tr_pick: Array = []        # las variantes que se están eligiendo (menu_level "tr_pick")
var _trainer_shown := false    # la carta ya se mostró: la acción se aplica sin volver a animarla
var tr_skip_id := ""           # esa carta ya voló al descarte al jugarla (no se repite)
const BALL_OPEN_S := 0.4


const FREE_MOVES := {      # casilla -> [arriba, abajo, izquierda, derecha]
	0: [0, 1, 0, 3], 1: [0, 2, 1, 3], 2: [1, 2, 2, 3],
	3: [3, 3, 0, 4], 4: [4, 5, 3, 4], 5: [4, 5, 3, 5],
}


# ===========================================================================
# Dibujo
# ===========================================================================

func _draw() -> void:
	raton.begin()
	_draw_screen()
	if mode == "duel" and anim.get("scene", false) and not anim.get("waiting", false):
		if anim.get("mini", false):
			# Golpes que sacuden la pantalla (Earthquake, Stomp): la mini pelea tiembla
			var q := MiniBattle.quake(anim)
			_base_off = q
			draw_set_transform(q)
			MiniBattle.draw(self, anim)
			_base_off = Vector2.ZERO
			draw_set_transform(Vector2.ZERO)
		else:
			BattleScene.draw(self, anim)
	if mode == "duel" and net != null:
		_draw_net_overlay()
	if mode == "duel" and _tutorial_on():
		tutorial.draw()
	pokedex.draw()
	if gallery_id != "":
		fichas._draw_gallery()
		raton.modal()
		raton.add(Rect2(0, 0, W, H), func(): raton.press(KEY_X))
	if turbo and mode == "duel":
		_draw_turbo_mark()
	_draw_trans()          # arriba de todo (también de la Pokédex)
	raton.draw_debug()


## En línea: "Esperando al rival…" mientras elige, o el aviso si se cortó la conexión.
func _draw_net_overlay() -> void:
	if net_lost != "":
		var r := Rect2(20, 48, W - 40, 50)
		draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.45))
		_frame(r)
		_text_fit(Vector2(r.position.x + 9, r.position.y + 7), "ONLINE DUEL", C_DIM, r.size.x - 18)
		_text_scroll(Vector2(r.position.x + 9, r.position.y + 20), net_lost, C_TEXT, r.size.x - 18, "netlost")
		_text(Vector2(r.position.x + 9, r.position.y + 33), "Z: back to the title", Color("#c03028"))
		return
	if game.phase != "over" and (net.reconnecting or net.opp_away):
		# Se cortó una conexión: cuánto falta para que se dé por perdida
		var left := net.reconnect_left if net.reconnecting else net.RECONNECT_SEC - (Time.get_ticks_msec() - net.opp_away_t) / 1000.0
		var t := maxi(0, int(ceil(left)))
		var msg := ("Connection lost. Reconnecting... %d:%02d" if net.reconnecting \
				else "The opponent disconnected. Waiting... %d:%02d") % [t / 60, t % 60]
		var w2 := _text_w(msg) + 10
		var r2 := Rect2((W - w2) / 2.0, 1, w2, 12)
		draw_rect(r2, Color(0.45, 0.08, 0.06, 0.85))
		_text(r2.position + Vector2(5, 1), msg, Color.WHITE)
		return
	if game.phase != "over" and game.actor() != human and anim.is_empty() and coin_anim.is_empty():
		var dots := ".".repeat(1 + int(Clock.ms() / 400) % 3)
		var txt := "Waiting for the opponent" + dots
		var w := _text_w("Waiting for the opponent...") + 10
		var r := Rect2((W - w) / 2.0, 1, w, 12)
		draw_rect(r, Color(0.06, 0.08, 0.18, 0.8))
		_text(r.position + Vector2(5, 0), txt, Color("#f8f8f8"))


func _draw_screen() -> void:
	if mode == "title":
		titulo._draw_title()
		if not info_lines.is_empty():
			anim_cartas._draw_slid(anim_cartas._slide_off("info") * H, _draw_info_paged)
			_mouse_info()
		return
	if mode == "editor":
		editor.draw()
		if not info_lines.is_empty():
			anim_cartas._draw_slid(anim_cartas._slide_off("info") * H, _draw_info_paged)
			_mouse_info()
		return
	if mode == "campaign":
		campaign.draw()
		if not info_lines.is_empty():
			anim_cartas._draw_slid(anim_cartas._slide_off("info") * H, _draw_info_paged)
			_mouse_info()
		return
	var me := game.players[human]
	var opp := game.players[1 - human]
	var quake := anim_ataques._table_shake()
	if quake != Vector2.ZERO:
		_base_off = quake
		_reset_xf()
	mesa._draw_table()
	if game.stadium != "" and table_style == 0:     # con un fondo temático no se superpone
		if mesa._stage_name() == "":       # sin fondo de Ranger: el tenue de siempre
			mesa._draw_stadium_background(game.stadium)
	var dbl := _dbl() or doubles_preview
	if dbl:
		mesa._draw_doubles_board(opp, me)
	else:
		for pl: PlayerState in [opp, me]:
			mesa._draw_bench_cards(pl)
			if not counters_elsewhere():
				mesa._draw_counters(pl)
	anim_cartas._draw_supporters_on_table()
	mesa._layout_stadium_tab()
	if game.stadium != "" and not dbl and not _stadium_layout.get("reserve", false) and not border_info():
		mesa._draw_stadium_card(game.stadium)
	for pl: PlayerState in ([] if dbl else [opp, me]):
		var off := anim_ataques._anim_offset(pl.index) + anim_pokemon._idle_bob(pl)
		if pl.active != null and anim_ataques._is_moving(pl.active):
			_outline(_card_rect(pl.index), C_LINE if pl == me else Color("#c87060"))
		elif pl.active != null:
			var ir := Rect2(_info_rect(pl.index).position + anim_pokemon._hp_shake(pl.active), INFO_SIZE)
			ir.position.x += mesa._box_slide(pl, ir, _card_rect(pl.index))
			# Pestaña del Poké-Body: la tuya asoma arriba del cuadro (va detrás de él) y
			# la del rival cuelga abajo (va delante, sobre el borde)
			if not _dbl() and pl.index == human:
				mesa._draw_body_tab(ir, pl.active, false)
			mesa._draw_info_box(ir, pl.active)
			mesa._hp_fill = 1.0
			if not _dbl() and pl.index != human:
				mesa._draw_body_tab(ir, pl.active, true)
			mesa._draw_big_card(Rect2(_card_rect(pl.index).position + off, CARD_SIZE), pl.active)
			anim_ataques._draw_status_fx(pl)
			anim_ataques._draw_hit_flash(pl)
		else:
			_outline(_card_rect(pl.index), C_LINE if pl == me else Color("#c87060"))
	anim_ataques._draw_moves()
	anim_ataques._draw_anim()
	mesa._draw_stadium_entry()
	anim_pokemon._draw_body_marks()
	anim_pokemon._draw_check()
	anim_pokemon._draw_bench_fx()
	anim_pokemon._draw_ko()
	anim_pokemon._draw_evo()
	anim_pokemon._draw_ex_shine()
	paneles._draw_target_highlight()
	paneles._mouse_board()
	if quake != Vector2.ZERO:
		_base_off = Vector2.ZERO
		draw_set_transform(Vector2.ZERO)
	if menu_level == "confirm_end" and game.actor() == human:
		draw_rect(Rect2(0, 0, W, BOX_Y), Color(0, 0, 0, 0.45))     # la mesa se oscurece mientras pregunta
	if paneles._results_showing():
		paneles._draw_results()
		return
	mesa._draw_stadium_tab()
	anim_pokemon._draw_ko_overlay()
	paneles._draw_prize_hint()
	paneles._draw_prize_view()
	# Al abrir una categoría, el recuadro de opciones sube desde abajo
	if menu_level == "list" and _last_menu_level != "list":
		_menu_slide_t0 = Clock.ms()
	_last_menu_level = menu_level
	var slide := 0.0
	if menu_level == "list" and animations_on and Clock.frozen < 0:
		var st := clampf((Clock.ms() - _menu_slide_t0) / 1000.0 / MENU_SLIDE_S, 0.0, 1.0)
		slide = roundf((H - BOX_Y) * pow(1.0 - st, 3.0))
	if slide > 0.0:
		draw_rect(Rect2(0, BOX_Y, W, H - BOX_Y), C_INK)
		_base_off = Vector2(0, slide)
		_reset_xf()
	paneles._draw_textbox()
	if slide > 0.0:
		_base_off = Vector2.ZERO
		_reset_xf()
	_draw_speed_hint()
	anim_cartas._draw_energy_anim()
	anim_cartas._draw_toss()
	anim_cartas._draw_trainer_anim()
	anim_cartas._draw_power_anim()
	anim_cartas._draw_prize()
	anim_cartas._draw_prize_deal(self, Vector2.ZERO)     # sin el marco: sobre la mesa
	if not _intro_busy():
		anim_pokemon._draw_banner()
	anim_cartas._draw_deck_anim()
	monedas._draw_coins()
	if not vs_anim.is_empty():
		SpecialFX.draw_vs(self, vs_anim)
	anim_pokemon._draw_rival_intro()
	anim_pokemon._draw_entry(self, Vector2.ZERO)
	_draw_ready()
	if paneles.log_panel_active():
		paneles._draw_log_panel()        # el registro: entra desde la derecha
		if show_log:
			raton.modal()
			raton.add(Rect2(0, 0, W, H), func(): raton.press(KEY_X))
	if paneles.hand_strip_active():
		paneles._draw_hand_strip()       # la mano: tira abajo + pestaña a la derecha
	elif paneles.discard_lists_active():
		paneles._draw_discard_lists()    # el descarte: las dos pilas desde los costados
	elif pile_view != "":
		anim_cartas._draw_slid(anim_cartas._slide_off("hand") * H, paneles._draw_hand)
	if not mull_seq.is_empty() and not board_view and pile_view == "":
		anim_cartas._draw_mull_seq()
	elif setup_screen != "" and move_anim.is_empty() and deck_anim.is_empty() and not board_view and pile_view == "":
		_draw_setup_screen()
	if not info_lines.is_empty():
		if not (not _info_zoom.is_empty() and not _info_zoom["closing"] and _draw_info_zoom()):
			anim_cartas._draw_slid(0.0 if _info_zoom_src.has_area() else anim_cartas._slide_off("info") * H, _draw_info_paged)
		_mouse_info()
	elif _info_ghost_t >= 0.0:
		var keep := info_lines
		info_lines = _info_ghost
		if not (not _info_zoom.is_empty() and _info_zoom["closing"] and _draw_info_zoom()):
			if _info_zoom_src.has_area():
				_info_ghost_t = 1.0         # (ya volvió a la carta)
			else:
				anim_cartas._draw_slid(pow(_info_ghost_t, 2) * H, fichas._draw_info)
		info_lines = keep
	if paused:
		paneles._draw_pause()


## La ficha de una carta abierta: tapa lo de abajo; la mitad izquierda va a la anterior, la
## derecha a la siguiente (si hay varias) y la rueda la recorre; clic derecho la cierra.
func _mouse_info() -> void:
	raton.modal()
	raton.add(Rect2(0, 0, W / 2.0, H), func(): raton.press(KEY_LEFT))
	raton.add(Rect2(W / 2.0, 0, W / 2.0, H), func(): raton.press(KEY_RIGHT))


var _tsize := FONT_SIZE      # tamaño de letra actual (algunos lugares usan uno más chico)


## Íconos de tipo dentro del texto: "¤" + una letra (ver TYPE_MARK). _type_marks() los pone
## delante de cada nombre de tipo ("Fire Energy" -> ícono + "Fire Energy").
const ICON_MARK := "¤"
const ICON_W := 11          # lo que ocupa un ícono dentro del texto (10 px + 1 de aire)
const TYPE_MARK := {"G": "Grass", "R": "Fire", "W": "Water", "L": "Lightning", "P": "Psychic",
		"F": "Fighting", "D": "Darkness", "M": "Metal", "C": "Colorless"}
var _type_rx: RegEx = null


func _type_marks(s: String) -> String:
	if _type_rx == null:
		_type_rx = RegEx.new()
		_type_rx.compile("\\b(Grass|Fire|Water|Lightning|Psychic|Fighting|Darkness|Metal|Colorless)\\b")
	var out := ""
	var at := 0
	for m in _type_rx.search_all(s):
		var t := m.get_string(1)
		var code := ""
		for k in TYPE_MARK:
			if TYPE_MARK[k] == t:
				code = k
		out += s.substr(at, m.get_start() - at) + ICON_MARK + code + t
		at = m.get_end()
	return out + s.substr(at)


func _text(pos: Vector2, s: String, color: Color = C_TEXT, width: float = -1) -> void:
	if s == "▶" and color == C_TEXT and animations_on:
		pos.x += float(int(Clock.ms() / 260.0) % 2)      # el cursor late 1 px, como en R/S
	if s.contains(ICON_MARK):
		var x := pos.x
		var parts := s.split(ICON_MARK)
		for i in parts.size():
			var part: String = parts[i]
			if i > 0 and part.length() > 0:
				imagenes._draw_energy_icon(Vector2(x + 5, pos.y + 4.5), 10, TYPE_MARK.get(part.substr(0, 1), "Colorless"))
				x += ICON_W
				part = part.substr(1)
			if part != "":
				_text(Vector2(x, pos.y), part, color)
				x += _text_w(part)
		return
	var p := (pos + Vector2(0, TEXT_BASE)).floor()
	s = _px(s)
	if _tb_track and color == C_TEXT and pos.y >= _tb_end.y:
		_tb_end = Vector2(pos.x + _text_w(s), pos.y)
	if text_light:
		color = _on_dark(color)
	# Sombra de los juegos de GBA: a la derecha, abajo y en diagonal.
	var sh := C_SHADOW_D if color.get_luminance() > 0.72 else C_SHADOW_L
	sh.a = color.a
	for o: Vector2 in [Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		draw_string(font, p + o, s, HORIZONTAL_ALIGNMENT_LEFT, width, FONT_SIZE, sh)
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, width, FONT_SIZE, color)


## Texto sobre fondo oscuro (la ficha estilo e-Reader): los colores oscuros pensados para el
## papel crema se aclaran, conservando su tono (el rojo del Poké-Power sigue rojo).
var text_light := false
var _tb_track := false             # dibujando el cuadro de mensajes: se anota dónde termina el último renglón
var _tb_end := Vector2(-1, -1)
var _tb_arrow := false             # este cuadro mostró la flechita ▼ (no hace falta "Z: speed up")

func _on_dark(c: Color) -> Color:
	if c.get_luminance() >= 0.6:
		return c
	if c.s < 0.2:
		return Color(0.93, 0.94, 1.0, c.a) if c.get_luminance() < 0.4 else Color(0.66, 0.74, 0.86, c.a)
	return Color.from_hsv(c.h, minf(c.s, 0.65), 0.98, c.a)


## Transformación extra para lo que se dibuja (la ficha que "se da vuelta": se aplasta en X).
## Los textos que cambian de escala la respetan con _set_xf / _reset_xf.
var _xf := Transform2D.IDENTITY

func _set_xf(t: Transform2D) -> void:
	draw_set_transform_matrix(_xf * Transform2D(0, _base_off) * t)


## Fichas con ◀▶: la que se va sale hacia un costado y la nueva entra del otro (PAGE_SLIDE_S).
const PAGE_SLIDE_S := 0.3
var _page_slide := {}           # {"t0": ms, "dir": 1/-1, "lines", "offset", "attach"}


func start_page_slide(dir: int) -> void:
	if not animations_on:
		_page_slide = {}
		return
	_page_slide = {"t0": Clock.ms(), "dir": dir, "lines": info_lines, "offset": info_offset, "attach": info_attach}


func _draw_info_paged() -> void:
	if _page_slide.is_empty():
		fichas._draw_info()
		return
	var k := clampf((Clock.ms() - int(_page_slide["t0"])) / 1000.0 / PAGE_SLIDE_S, 0.0, 1.0)
	if k >= 1.0:
		_page_slide = {}
		fichas._draw_info()
		return
	var e := 1.0 - pow(1.0 - k, 3.0)           # frena al final
	var dir: int = _page_slide["dir"]
	var base := _base_off
	var dx := roundf(W * e)
	# La que se va
	var keep := [info_lines, info_offset, info_attach, info_more]
	info_lines = _page_slide["lines"]
	info_offset = _page_slide["offset"]
	info_attach = _page_slide["attach"]
	_base_off = base + Vector2(-dx * dir, 0)
	_reset_xf()
	fichas._draw_info()
	info_lines = keep[0]
	info_offset = keep[1]
	info_attach = keep[2]
	info_more = keep[3]
	# La que llega
	_base_off = base + Vector2((W - dx) * dir, 0)
	_reset_xf()
	fichas._draw_info()
	_base_off = base
	_reset_xf()
	queue_redraw()


## C desde la mesa: el visor crece desde la carta del Activo y al cerrarse vuelve a ella.
const ZOOM_S := 0.3
var _info_zoom := {}            # {"rect": Rect2, "t0": ms, "closing": bool}
var _info_zoom_src := Rect2()   # de dónde salió la ficha abierta (para volver al cerrarla)


func start_info_zoom(r: Rect2) -> void:
	_info_zoom_src = r
	_info_zoom = {"rect": r, "t0": Clock.ms(), "closing": false} if animations_on else {}


## Dibuja la ficha (la abierta o la que se está cerrando) achicada dentro del rectángulo del
## momento. Devuelve false si el zoom ya terminó.
func _draw_info_zoom() -> bool:
	if _info_zoom.is_empty():
		return false
	var k := clampf((Clock.ms() - int(_info_zoom["t0"])) / 1000.0 / ZOOM_S, 0.0, 1.0)
	if k >= 1.0:
		_info_zoom = {}
		return false
	var e := 1.0 - pow(1.0 - k, 3.0)
	if _info_zoom["closing"]:
		e = 1.0 - e
	var src: Rect2 = _info_zoom["rect"]
	var r := Rect2(src.position.lerp(Vector2.ZERO, e), src.size.lerp(Vector2(W, H), e))
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.5 * e))
	_xf = Transform2D(0, Vector2(maxf(r.size.x / W, 0.01), maxf(r.size.y / H, 0.01)), 0, r.position)
	_reset_xf()
	fichas._draw_info()
	_xf = Transform2D.IDENTITY
	_reset_xf()
	queue_redraw()
	return true


func _reset_xf() -> void:
	draw_set_transform_matrix(_xf * Transform2D(0, _base_off))


## Texto al doble de tamaño (títulos y carteles).
func _text_big(pos: Vector2, s: String, color: Color) -> void:
	_set_xf(Transform2D(0, Vector2(2, 2), 0, pos.floor()))
	_text(Vector2.ZERO, s, color)
	_reset_xf()


func _text_center(y: float, s: String, color: Color, big: bool = false) -> void:
	var w := _text_w(s) * (2 if big else 1)
	if big:
		_text_big(Vector2(floor((W - w) / 2.0), y), s, color)
	else:
		_text(Vector2(floor((W - w) / 2.0), y), s, color)


## Parte el texto en renglones que entren en el ancho.
func _wrap(s: String, width: float) -> Array:
	var out: Array = []
	for para in s.split("\n"):
		var line := ""
		for word in para.split(" "):
			var cand := word if line == "" else line + " " + word
			if _text_w(cand) <= width or line == "":
				line = cand
			else:
				out.append(line)
				line = word
		out.append(line)
	return out


## Dibuja un texto con renglones partidos; devuelve el alto usado.
func _text_wrap(pos: Vector2, s: String, width: float, color: Color = C_TEXT) -> float:
	var lines := _wrap(s, width)
	for i in lines.size():
		_text(pos + Vector2(0, i * LINE_S), lines[i], color)
	return lines.size() * LINE_S


## Cada texto pasa por acá antes de dibujarse (y de medirse). Con la botonera del celular o un
## joystick, las teclas de las ayudas se cambian por los botones: "Z accept · X back" ->
## "A accept · B back", "B table · M hand" -> "Y table · L hand", "Press C" -> "Press X".
func _px(s: String) -> String:
	if s.contains(CardDB.BLANK_OWNER):
		s = s.replace(CardDB.BLANK_OWNER, owner_name())
	if not pad_labels or s == "":
		return s
	if _pad_cache.has(s):
		return _pad_cache[s]
	var out := ""
	var at := 0
	for m in _pad_re().search_all(s):
		out += s.substr(at, m.get_start(2) - at) + PAD_NAMES[m.get_string(2)]
		at = m.get_end(2)
	out += s.substr(at)
	if _pad_cache.size() > 3000:
		_pad_cache.clear()
	_pad_cache[s] = out
	return out


## Tecla -> botón (el mismo esquema que JOY_KEYS)
const PAD_NAMES := {"Z": "A", "X": "B", "C": "X", "B": "Y", "M": "L", "D": "R", "P": "Start", "Tab": "Select",
	"R": "···", "Y": "···"}      # renombrar y borrar los filtros: en el botón "···" del editor
## Solo una tecla al principio de una ayuda (o después de "·", "/", "Press", "with"...) y seguida
## de lo que hace: así no se tocan los textos de las cartas ("does X damage").
const PAD_WORDS := "back|close|OK|ok|info|cards?|choose|select|start|open|take|table|hand|discard|view|attached|art|dex|accept|edit|delete|copy|create|type|done|cancel|save|scroll|official|custom|to|in|again|rename|clear|on"
var _pad_regex: RegEx = null
var _pad_cache := {}

func _pad_re() -> RegEx:
	if _pad_regex == null:
		_pad_regex = RegEx.create_from_string("(^|· |◀ |▶ |/|\\(|[Pp]ress |with )(Z|X|C|B|M|D|P|R|Y|Tab)(?=/|:| ·| (?:%s)\\b|\\.|,|$)" % PAD_WORDS)
	return _pad_regex


# ===========================================================================
# Botonera del celular (web/shell.html) y joystick: las ayudas con los nombres de los botones
# ===========================================================================

var pad_labels := false       # las ayudas nombran botones (botonera o joystick) en vez de teclas
var touch_ui := false         # en un celular, con la botonera en pantalla
var _strips: Node2D = null    # las franjas del celular (scenes/franjas.gd)
var _strips_on := false
const STRIP_H := 16           # alto de cada franja (igual que en scenes/franjas.gd)
var _js_pad_cb = null         # la función que llama la botonera (hay que guardarla)

func _set_pad_labels(on: bool) -> void:
	if on != pad_labels:
		pad_labels = on
		_pad_cache.clear()
		queue_redraw()


## Teclado de verdad -> teclas; joystick -> botones. (Lo que manda la botonera no pasa por acá.)
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.keycode in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]:
		_set_pad_labels(false)
	elif event is InputEventJoypadButton and event.pressed:
		_set_pad_labels(true)


## En la web: la botonera llama a window.exPress("a", repetición). En un celular, además, sin
## marco y con la pantalla llenando el ancho.
func _setup_touch() -> void:
	if not OS.has_feature("web"):
		return
	var win = JavaScriptBridge.get_interface("window")
	if win == null:
		return
	_js_pad_cb = JavaScriptBridge.create_callback(_on_js_pad)
	win.exPress = _js_pad_cb
	_js_key_cb = JavaScriptBridge.create_callback(_on_js_key)
	win.exKey = _js_key_cb
	_js_type_cb = JavaScriptBridge.create_callback(_on_js_type)
	win.exType = _js_type_cb
	if bool(JavaScriptBridge.eval("window.exTouchUI === true", true)):
		touch_ui = true
		_set_pad_labels(true)
		get_window().content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
		_apply_border()


const PAD_JOY := {"a": JOY_BUTTON_A, "b": JOY_BUTTON_B, "x": JOY_BUTTON_X, "y": JOY_BUTTON_Y,
	"l": JOY_BUTTON_LEFT_SHOULDER, "r": JOY_BUTTON_RIGHT_SHOULDER, "start": JOY_BUTTON_START,
	"select": JOY_BUTTON_BACK, "up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN,
	"left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT}

func _on_js_pad(args: Array) -> void:
	if args.is_empty() or not PAD_JOY.has(str(args[0])):
		return
	var echo := args.size() > 1 and bool(args[1])
	_pad_press.call_deferred(PAD_JOY[str(args[0])], echo)


## El botón "···" de la botonera (solo en el editor de mazos): teclas sin botón propio.
var _js_key_cb = null
var _editor_shown := false     # lo que sabe la página (para mostrar el botón "···")
const JS_KEYS := {"f": KEY_F, "v": KEY_V, "g": KEY_G, "r": KEY_R, "y": KEY_Y}

func _on_js_key(args: Array) -> void:
	if not args.is_empty() and JS_KEYS.has(str(args[0])):
		_key_from_js.call_deferred(JS_KEYS[str(args[0])])


func _key_from_js(k: int) -> void:
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = k
	_unhandled_input(ev)


## Le avisa a la página si estamos en el editor de mazos (ahí aparece el botón "···") y si hay
## que escribir algo (ahí aparece el cuadro que abre el teclado del celular).
var _text_shown := ""

func _touch_update() -> void:
	var ed := mode == "editor"
	if ed != _editor_shown:
		_editor_shown = ed
		JavaScriptBridge.eval("window.exEditor = %s;" % ("true" if ed else "false"), true)
	var st := _text_state()
	var key := "" if st.is_empty() else str(st[0])      # solo cuando empieza o termina
	if key != _text_shown:
		_text_shown = key
		JavaScriptBridge.eval("window.exText = %s;" % JSON.stringify(JSON.stringify(st) if not st.is_empty() else ""), true)


## Qué se está escribiendo: [qué es, el texto actual, largo máximo, solo mayúsculas] o [].
func _text_state() -> Array:
	if mode == "editor" and editor != null:
		if editor.screen == "rename":
			return ["Deck name", editor.typed, 28, false]
		if editor.searching:
			return ["Search: name, code (ex2, ecard1-33) or set", editor.search, 20, false]
	if mode == "title" and title_view == "online" and online != null:
		if online.screen == "code":
			return ["Room code (4 letters)", online.typed, 4, true]
		if online.screen == "server":
			return ["Server address", online.typed, 120, false]
	if mode == "title" and title_view == "account" and cuenta != null:
		return cuenta.text_state()
	return []


## Lo que se escribe con el teclado del celular: cada letra llega como una tecla (con su
## carácter), y "\b", "\n" y "\u001b" son Borrar, Enter y Escape.
var _js_type_cb = null

func _on_js_type(args: Array) -> void:
	if not args.is_empty():
		_type_from_js.call_deferred(str(args[0]))


func _type_from_js(t: String) -> void:
	for ch in t:
		var ev := InputEventKey.new()
		ev.pressed = true
		match ch:
			"\b":
				ev.keycode = KEY_BACKSPACE
			"\n":
				ev.keycode = KEY_ENTER
			"\u001b":
				ev.keycode = KEY_ESCAPE
			_:
				ev.unicode = ch.unicode_at(0)      # sin keycode: las letras no hacen sus atajos
		_unhandled_input(ev)


func _pad_press(button: int, echo: bool) -> void:
	_set_pad_labels(true)
	idle_since = Clock.ms() / 1000.0
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = true
	_joypad(ev, echo)


# ===========================================================================
# Mesa estilo GBA: cartas EX, recuadros de batalla y contadores con íconos
# ===========================================================================
# Arriba el rival (fondo rojo), abajo vos (fondo azul). Cada Activo es una carta
# grande con su recuadro de nombre y PS; la Banca son cartas chiquitas con los PS en
# números; los Premios se ven como dorsos y el mazo, la mano y el descarte con íconos.

const CARD_SIZE := Vector2(42, 52)
const MINI_SIZE := Vector2(20, 26)
const INFO_SIZE := Vector2(78, 40)
const HP_COLORS := [[Color("#70f8a8"), Color("#58d080")], [Color("#f8e038"), Color("#c8a808")], [Color("#f85838"), Color("#a84048")]]

var _table_tex: Texture2D = null
var _art := {}


## En dobles, cada jugador tiene dos Activos: dbl_focus dice cuál es "el" Activo para las
## animaciones (el que ataca, el que recibe el golpe).
var dbl_focus := [0, 0]

func _dbl() -> bool:
	return game != null and game.rules.doubles and mode == "duel"


func _card_rect(player: int) -> Rect2:
	if _dbl():
		return mesa._dbl_card_rect(player, dbl_focus[player])
	return Rect2(Vector2(4, 58) if player == human else Vector2(194, 1), CARD_SIZE)


func _art_rect(player: int) -> Rect2:
	if _dbl():
		return Rect2(_card_rect(player).position + Vector2(2, 2), Vector2(22, 22))
	return mesa._portrait_rect(_card_rect(player).position).grow(-1)


func _info_rect(player: int) -> Rect2:
	if _dbl():
		return mesa._dbl_info_rect(player, dbl_focus[player])
	return Rect2(Vector2(51, 70) if player == human else Vector2(111, 6), INFO_SIZE)


func _bench_rect(player: int, i: int) -> Rect2:
	if _dbl():
		return mesa._dbl_bench_rect(player, i)
	return Rect2(Vector2(131 + i * 22, 79) if player == human else Vector2(4 + i * 22, 2), MINI_SIZE)


func _counters_pos(player: int) -> Vector2:
	if _dbl():
		return Vector2(4, 87) if player == human else Vector2(W - 4 - 46, 1)
	return Vector2(190, 59) if player == human else Vector2(4, 36)


## Tipos del Pokémon que tienen color propio (uno o dos: los del Team Aqua/Magma son dobles).
func _mon_types(m: PokemonInPlay) -> Array:
	var out: Array = []
	for ty in m.types():
		if TYPE_DARK.has(ty) and not ty in out:
			out.append(ty)
	if out.is_empty():
		out.append("Colorless")
	return out.slice(0, 2)


## Relleno del color del tipo. Con doble tipo, partido en diagonal: el primer tipo arriba a
## la izquierda y el segundo abajo a la derecha, con una costura clara. light = la línea de
## brillo de arriba (como en el marco de las cartas).
func _fill_types(r: Rect2, m: PokemonInPlay, light: bool = false) -> void:
	var ts := _mon_types(m)
	var c1: Color = TYPE_COLORS[ts[0]]
	if ts.size() == 1:
		draw_rect(r, c1)
		if light:
			draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), TYPE_LIGHT[ts[0]])
		return
	# Dos tipos: degradé suave en diagonal, del primero (arriba a la izquierda) al segundo.
	var c2: Color = TYPE_COLORS[ts[1]]
	var span := maxf(1.0, r.size.x + r.size.y - 2.0)
	var step := 2 if r.size.x > 8 else int(r.size.x)
	for y in int(r.size.y):
		var yy := r.position.y + y
		var x := 0
		while x < int(r.size.x):
			var w := mini(step, int(r.size.x) - x)
			var k := clampf((x + w / 2.0 + y) / span, 0.0, 1.0)
			var c := c1.lerp(c2, k)
			if light and y == 0:
				c = TYPE_LIGHT[ts[0]].lerp(TYPE_LIGHT[ts[1]], k)
			draw_rect(Rect2(r.position.x + x, yy, w, 1), c)
			x += w


func _main_type(id: String) -> String:
	var t := CardDB.types(id)
	return t[0] if not t.is_empty() and TYPE_DARK.has(t[0]) else "Colorless"


## Contorno de 1 píxel (sin medio píxel de desfase).
func _outline(r: Rect2, c: Color) -> void:
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), c)
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), c)
	draw_rect(Rect2(r.position, Vector2(1, r.size.y)), c)
	draw_rect(Rect2(r.end.x - 1, r.position.y, 1, r.size.y), c)


# ===========================================================================
# Interfaz al estilo Rubí/Zafiro (piezas de mundo/propios/ui/, tools/armar_ui.py)
# ===========================================================================
# marco.png   el cuadro de texto (borde lila redondeado), estirado como 9-slice
# fondo.png   los dos colores del fondo a rayas de las pantallas enteras
# estado_*.png las pastillas PSN / PAR / SLP / BRN / CNF de la ficha del Pokémon
# Sin esas imágenes se dibuja el estilo de siempre. Los colores de la caja crema y de
# las pestañas verdes son los de la pantalla de movimientos de Rubí/Zafiro.

const UI_DIRS := ["res://mundo/propios/ui", "user://mundo/propios/ui"]
const C_PAGE_BOX := Color("#f8f0c8")       # interior de las cajas (crema)
const C_PAGE_LINE := Color("#e8a0f8")      # su borde (lila)
const C_PAGE_EDGE := Color("#889828")      # borde del fondo a rayas
const C_PAGE_DARK := Color("#283030")
const TAB_GREENS := [Color("#689000"), Color("#609818"), Color("#60a830"), Color("#58b848"), Color("#58c860"), Color("#58d878")]
const C_TAB_SHADOW := Color("#706860")
var _ui_cache := {}


func _ui_tex(name: String) -> Texture2D:
	if not _ui_cache.has(name):
		var tex: Texture2D = null
		for dir in UI_DIRS:
			var p: String = "%s/%s.png" % [dir, name]
			if tex == null and ImgLoad.exists(p):
				var img := ImgLoad.load(p)
				if img != null and not img.is_empty():
					tex = ImageTexture.create_from_image(img)
		_ui_cache[name] = tex
	return _ui_cache[name]


## Dibuja una textura estirada sin deformar las esquinas (c = píxeles de cada esquina).
func _nine(tex: Texture2D, r: Rect2, c: float) -> void:
	var sz := tex.get_size()
	var xs := [r.position.x, r.position.x + c, r.end.x - c, r.end.x]
	var ys := [r.position.y, r.position.y + c, r.end.y - c, r.end.y]
	var us := [0.0, c, sz.x - c, sz.x]
	var vs := [0.0, c, sz.y - c, sz.y]
	for j in 3:
		for i in 3:
			var dst := Rect2(xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j])
			if dst.size.x <= 0 or dst.size.y <= 0:
				continue
			draw_texture_rect_region(tex, dst, Rect2(us[i], vs[j], us[i + 1] - us[i], vs[j + 1] - vs[j]))


## Pantalla entera al estilo de los menús de Rubí/Zafiro: fondo a rayas verde oliva y una
## caja crema con borde lila donde va el contenido (devuelve el rectángulo de la caja).
func _page(r: Rect2, box: Rect2 = Rect2()) -> Rect2:
	var stripes := _ui_tex("fondo")
	if stripes == null:
		_frame(r)
		return r.grow(-4)
	var img := stripes.get_image()
	var c0: Color = img.get_pixel(0, 0)
	var c1: Color = img.get_pixel(0, 1)
	draw_rect(r, c1)
	var y := r.position.y
	while y < r.end.y:
		draw_rect(Rect2(r.position.x, y, r.size.x, 1), c0)
		y += 2
	_outline(r, C_PAGE_EDGE.darkened(0.25))
	_outline(r.grow(-1), C_PAGE_EDGE)
	if box.size.x <= 0:
		box = r.grow(-4)
	_cream_box(box)
	return box


## Fondo de las pantallas de menú (campaña, mazos, nombre): las rayas de Rubí/Zafiro o, sin
## ellas, el diseño de mesa apagado de siempre.
func _menu_bg() -> void:
	var stripes := _ui_tex("fondo")
	if stripes != null:
		var img := stripes.get_image()
		draw_rect(Rect2(0, 0, W, H), img.get_pixel(0, 1))
		for y in range(0, H, 2):
			draw_rect(Rect2(0, y, W, 1), img.get_pixel(0, 0))
		return
	draw_rect(Rect2(0, 0, W, H), C_BG)
	if _table_tex == null:
		_table_tex = ImageTexture.create_from_image(mesa._table_image())
	draw_texture_rect(_table_tex, Rect2(0, 0, W, H), false, Color(1, 1, 1, 0.35))


## Caja crema con borde lila y esquinas redondeadas (como las de la pantalla de movimientos).
func _cream_box(b: Rect2) -> void:
	draw_rect(Rect2(b.position + Vector2(1, 0), Vector2(b.size.x - 2, b.size.y)), C_PAGE_LINE)
	draw_rect(Rect2(b.position + Vector2(0, 1), Vector2(b.size.x, b.size.y - 2)), C_PAGE_LINE)
	draw_rect(Rect2(b.position + Vector2(1, 1), b.size - Vector2(2, 2)), C_PAGE_BOX)
	draw_rect(Rect2(b.position.x + 1, b.end.y - 1, b.size.x - 2, 1), C_PAGE_LINE.darkened(0.3))


## Pestaña verde con el título (como "MOVES" o "DESCRIPTION"): los bordes se degradan.
func _tab(pos: Vector2, w: float, title: String, h: float = TEXT_H + 1) -> void:
	var n := TAB_GREENS.size()
	for i in n:
		draw_rect(Rect2(pos.x + i * 2, pos.y, 2, h), TAB_GREENS[i])
		draw_rect(Rect2(pos.x + w - (i + 1) * 2, pos.y, 2, h), TAB_GREENS[i])
	draw_rect(Rect2(pos.x + n * 2, pos.y, w - n * 4, h), TAB_GREENS[n - 1])
	var tp := (pos + Vector2(n * 2 + 2, roundf((h - TEXT_H) / 2.0))).floor() + Vector2(0, TEXT_BASE)
	var t := _px(title)
	for o: Vector2 in [Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		draw_string(font, tp + o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, C_TAB_SHADOW)
	draw_string(font, tp, t, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.WHITE)


## Ayuda de abajo en las pantallas enteras: sobre las rayas va en blanco.
func _page_hint(pos: Vector2, t: String) -> void:
	_text(pos, t, Color.WHITE if _ui_tex("fondo") != null else C_DIM)


## Marco de texto de cada fondo de mesa (ui/marcos/, de Rubí/Zafiro/Esmeralda y RojoFuego/
## VerdeHoja). La clave es el nombre del archivo del fondo sin el número; la Clásica y los
## fondos que no están acá usan el marco de siempre (marco.png).
const FRAME_BY_TABLE := {"bosque": "rse_19", "sabana": "frlg_04", "desierto": "rse_14",
		"ciudad": "rse_16", "risco": "frlg_07", "volcan": "frlg_03", "nieve": "rse_11",
		"cueva": "rse_17", "playa": "frlg_06", "fondo marino": "frlg_05", "rio": "rse_06",
		"cielo": "rse_09", "lunares": "frlg_09", "maquina": "rse_04", "baldosas": "frlg_08",
		"estrellas": "rse_12", "liso": "frlg_02", "nostalgia": "rse_02", "pika": "rse_18",
		"johto": "rse_08", "kimono": "rse_07", "torchic": "rse_05", "dusclops": "rse_01",
		"zigzagoon": "rse_10", "whiscash": "frlg_01", "azumarill": "rse_13"}
var _frame_for := -1           # table_style para el que se eligió _frame_name
var _frame_name := "marco"


## Marcos del cuadro de texto que se pueden elegir en Opciones ("Auto" = el de la mesa).
## Son los de R/S y FR/LG que estén en mundo/propios/ui/marcos.
var text_frame := 0             # 0 = Auto; si no, índice + 1 en text_frames()
var _text_frames: Array = []

func text_frames() -> Array:
	if _text_frames.is_empty():
		for pre in ["rse", "frlg"]:
			for i in range(1, 21):
				var n := "marcos/%s_%02d" % [pre, i]
				if _ui_tex(n) != null:
					_text_frames.append(n)
		_text_frames.append("")      # marcador: ya se buscó
	return _text_frames.slice(0, _text_frames.size() - 1)


func text_frame_name() -> String:
	if text_frame <= 0 or text_frame > text_frames().size():
		return "Auto"
	var n: String = text_frames()[text_frame - 1]
	return ("R/S " if n.contains("rse_") else "FR/LG ") + str(int(n.right(2)))


func _table_frame() -> String:
	if text_frame > 0 and text_frame <= text_frames().size():
		return text_frames()[text_frame - 1]
	if _frame_for != table_style:
		_frame_for = table_style
		_frame_name = "marco"
		if table_style > 0 and table_style < table_styles.size():
			var base: String = String(table_styles[table_style][1]).get_file()
			base = base.trim_suffix(".import").trim_suffix(".remap").get_basename()
			var rx := RegEx.new()
			rx.compile("^\\d+_")
			base = rx.sub(base, "").replace("_", " ")
			if FRAME_BY_TABLE.has(base) and _ui_tex("marcos/" + FRAME_BY_TABLE[base]) != null:
				_frame_name = "marcos/" + FRAME_BY_TABLE[base]
	return _frame_name


var _inset_cache := {}


## Píxeles de borde de un marco: desde el costado izquierdo hasta el blanco del centro.
func _frame_inset(name: String, tex: Texture2D) -> float:
	if not _inset_cache.has(name):
		var img := tex.get_image()
		var y := img.get_height() / 2
		var x := img.get_width() / 2
		var c := img.get_pixel(x, y)
		while x > 0 and img.get_pixel(x - 1, y) == c:
			x -= 1
		_inset_cache[name] = float(x)
	return _inset_cache[name]


## Recuadro de texto: el del fondo de mesa elegido, el de Rubí/Zafiro (marco.png) o, sin
## ninguno, el marco azul de siempre.
func _frame(r: Rect2) -> void:
	var name := _table_frame()
	var tex := _ui_tex(name)
	if tex != null and name != "marco" and r.size.x >= 16 and r.size.y >= 16:
		# Los bordes gruesos se corren hacia afuera para que el blanco de adentro quede donde
		# estaba el del marco de siempre (5 px) y el texto no toque el borde.
		var sz := tex.get_size()
		_nine(tex, r.grow(maxf(0.0, _frame_inset(name, tex) - 5.0)), minf(8.0, floorf(sz.x / 2.0) - 2.0))
		return
	tex = _ui_tex("marco")
	if tex != null and r.size.x >= 15 and r.size.y >= 15:
		_nine(tex, r, 7)
		return
	draw_rect(r, C_FRAME_OUT)
	draw_rect(r.grow(-1), C_FRAME_MID)
	draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(r.size.x - 2, 1)), C_FRAME_HI)
	draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(1, r.size.y - 2)), C_FRAME_HI)
	draw_rect(r.grow(-3), C_FRAME_OUT)
	draw_rect(r.grow(-4), C_PANEL)


var _stage_cache := {}
const TAB_COLORS := {"body": [Color("#3c9848"), Color("#78d080")], "power": [Color("#d03828"), Color("#f88868")],
		"off": [Color("#8c8c94"), Color("#b0b0b8")]}
var _body_pops: Array = []     # en cola: [jugador, nombre]
var stadium_ready := false     # en tu turno: el Estadio tiene un efecto que podés usar ahora (cartel rojo)
var bodies_now := {}           # en tu turno: Pokémon cuyo Poké-Body cambia algo ahora (late su pestaña)
var _bodies_pending: Array = []   # Pokémon de la Banca cuyo Poké-Body cambió el ataque en curso ("stadium": el Estadio)
var _body_pop := {}            # el que se ve: {"p", "name", "t"}
var _stadium_layout := {}
var doubles_preview := false        # maqueta de la mesa doble (mientras se arma el modo)

## Fondo intercalado de las listas y menús: los renglones impares un poco más oscuros, así
## cada opción se distingue de la de al lado. i es el número de renglón (desde 0).
const C_STRIPE := Color(0.16, 0.22, 0.42, 0.09)

func _stripe(r: Rect2, i: int) -> void:
	if i % 2 == 1:
		draw_rect(r, C_STRIPE)


var _cosmos := {}             # clave de textura -> {"base", "spark": [..]}


const LOG_LINES_FULL := 11


# ===========================================================================
# Preparación: manos de los mulligans y tu mano para poner el Activo y la Banca
# ===========================================================================

## La pantalla de la mano de la preparación se puede usar ahora (te toca y ya robaste las
## cartas extra del mulligan del rival, si las había).
func _setup_hand_ok() -> bool:
	return mode == "duel" and intro == "" and game.phase == "setup" and game.actor() == human \
			and game.players[human].mull_bonus == 0


## Abre sola la pantalla que corresponda (se llama cuando no hay animaciones).
func _check_setup_screen() -> bool:
	# Psychic Vision y compañía: la mano del rival, en la misma ventana que los mulligans
	# (de a una: si ya hay una ventana abierta, la siguiente espera; las que mira el rival se descartan)
	while not game.peek_hand.is_empty() and setup_screen == "":
		var ph: Dictionary = game.peek_hand
		game.peek_hand = game.peek_extra.pop_front() if not game.peek_extra.is_empty() else {}
		if int(ph["p"]) == human:
			setup_screen = "peek"
			peek_cards = ph["cards"]
			peek_what = str(ph.get("what", "hand"))
			peek_label = str(ph.get("label", ""))
			setup_cursor = 0
			mull_page = 0
	# Elegir sin mirar una carta de la mano del rival (Surprise...): sus cartas boca abajo
	if setup_screen == "" and game.phase == "choice" and _blind_choice():
		setup_screen = "peek"
		peek_what = "blind"
		peek_cards = []
		setup_cursor = 0
		mull_page = 0
	if setup_screen == "peek":
		return true
	# Buscar en el mazo: se abre sola cuando lo que hay que elegir sale de tu mazo
	if setup_screen == "" and game.phase == "choice":
		var sc := _search_from_choice()
		if not sc.is_empty() and not is_same(game.pending_choice(), _search_skip):
			search = sc
			setup_screen = "search"
			setup_cursor = 0
			return true
	if setup_screen == "search":
		if search.get("kind", "") == "ask" and _search_from_choice().is_empty():
			setup_screen = ""
		else:
			return true
	if game.phase != "setup" or intro != "":
		if setup_screen != "":
			setup_screen = ""
		return false
	if not _mull_shown:
		_mull_shown = true
		if not _mull_pages().is_empty():
			setup_screen = "mull"
			mull_page = 0
			setup_cursor = 0
			mull_seq = {"pages": _mull_pages(), "i": 0, "st": "ban", "t": 0.0, "cur": 0}
			_rebuild_menu()
			return true
	if setup_screen == "mull":
		return true             # la IA espera a que termines de mirar
	if setup_screen == "" and not _setup_closed and _setup_hand_ok():
		setup_screen = "hand"
		setup_cursor = 0
		return true
	if setup_screen == "hand" and not _setup_hand_ok():
		setup_screen = ""
	return false


## Una página por mulligan: primero los tuyos, después los del rival.
func _mull_pages() -> Array:
	if setup_screen == "search":
		return [{"p": 1 - human if search.get("pile", "") == "opp_discard" else human, "i": 0, "n": 1, "cards": []}]
	if setup_screen == "peek":
		return [{"p": human if peek_what == "own" else 1 - human, "i": 0, "n": 1, "cards": peek_cards}]
	var pages: Array = []
	for pi in [human, 1 - human]:
		var hands: Array = game.players[pi].mull_hands
		for i in hands.size():
			pages.append({"p": pi, "i": i, "n": hands.size(), "cards": hands[i]})
	return pages


## Hay que elegir sin mirar una carta de la mano del rival (opciones con "blind").
func _blind_choice() -> bool:
	if game.phase != "choice":
		return false
	var pc := game.pending_choice()
	return pc.get("kind", "") == "ask" and int(pc.get("p", -1)) == human and not pc["options"].is_empty() \
			and pc["options"].all(func(o): return o.has("blind"))


## Si lo que hay que elegir ahora son cartas de la mano del rival (Carry Off, Push Aside...):
## {"map": {carta: opción}, "skip": opción de "Done"/no elegir o -1}. Si no, {}.
func _peek_choice() -> Dictionary:
	if peek_what in ["deck", "shown", "picked"] or game.phase != "choice":
		return {}
	var pc := game.pending_choice()
	if pc.get("kind", "") != "ask" or int(pc.get("p", -1)) != human:
		return {}
	if peek_what == "blind":
		if not _blind_choice():
			return {}
		var bm := {}
		for i in pc["options"].size():
			bm["#%d" % i] = i
		return {"map": bm, "skip": -1, "prompt": str(pc.get("prompt", ""))}
	# La mano del rival, o las de arriba de tu mazo que estás mirando (PokéNav, Wishing Star...)
	var hand: Array = game.players[1 - human].hand if peek_what == "hand" else peek_cards
	var mp := {}
	var skip := -1
	for i in pc["options"].size():
		var o: Dictionary = pc["options"][i]
		var id := str(o.get("id", "-"))
		if id == "":
			skip = i
		elif hand.has(id) and o.size() <= 3:      # solo {label, id, ai}: elegir esa carta y nada más
			if not mp.has(id):
				mp[id] = i
		else:
			return {}
	return {} if mp.is_empty() else {"map": mp, "skip": skip, "prompt": str(pc.get("prompt", ""))}


## Si hay que elegir cartas de tu mazo (Game.ask con "deck_search"): lo mismo que
## _peek_choice pero con tu mazo. {} si no.
func _search_from_choice() -> Dictionary:
	if game.phase != "choice":
		return {}
	var pc := game.pending_choice()
	if pc.get("kind", "") != "ask" or int(pc.get("p", -1)) != human or not pc.get("deck_search", false):
		return {}
	var pile := str(pc.get("pile", "deck"))
	var deck: Array = _pile_cards(pile)
	var mp := {}
	var skip := -1
	for i in pc["options"].size():
		var o: Dictionary = pc["options"][i]
		var id := str(o.get("id", "-"))
		if id == "":
			skip = i
		elif deck.has(id) and o.size() <= 3:
			if not mp.has(id):
				mp[id] = i
		else:
			return {}
	# Sin ninguna para elegir pero con "Take nothing": igual se abre el mazo (para mirarlo)
	if mp.is_empty() and (skip < 0 or deck.is_empty()):
		return {}
	return {"kind": "ask", "map": mp, "skip": skip, "prompt": str(pc.get("prompt", "")), "pile": pile}


## Las cartas de una pila: tu mazo, tu pila de descarte o la del rival.
func _pile_cards(pile: String) -> Array:
	match pile:
		"discard": return game.players[human].discard
		"opp_discard": return game.players[1 - human].discard
	return game.players[human].deck


## Tu mazo para la búsqueda: primero las que se pueden elegir (en color), después el resto
## apagado (Pokémon, Entrenadores, Energías), y "OK" si se puede no elegir.
func _search_rows() -> Array:
	var deck: Array = _pile_cards(str(search.get("pile", "deck"))).duplicate()
	var key := func(id: String) -> String:
		var k := 0 if CardDB.is_pokemon(id) else (1 if CardDB.is_trainer(id) else 2)
		return "%d%s" % [k, CardDB.card_name(id)]
	deck.sort_custom(func(a, b): return key.call(a) < key.call(b))
	var mp: Dictionary = search.get("map", {})
	var rows: Array = []
	for id in deck:
		if mp.has(id):
			rows.append({"id": id})
	for id in deck:
		if not mp.has(id):
			rows.append({"id": id, "dim": true})
	if int(search.get("skip", -1)) >= 0 or search.has("skip_act"):
		rows.append({"done": true})
	return rows


## Lo que muestra la ventana de las cartas del rival: su mano (si hay que elegir, la de ahora,
## con las que no se pueden elegir apagadas, y "OK" si se puede no elegir) o lo que se miró.
func _peek_rows() -> Array:
	var pc := _peek_choice()
	var rows: Array = []
	if pc.is_empty():
		for id in peek_cards:
			rows.append({"id": id})
		return rows
	if peek_what == "blind":
		for i in pc["map"].size():
			rows.append({"id": "#%d" % i, "dim": false})
		return rows
	for id in (game.players[1 - human].hand if peek_what == "hand" else peek_cards):
		rows.append({"id": id, "dim": not pc["map"].has(id)})
	if pc["skip"] >= 0:
		rows.append({"done": true})
	return rows


## Filas de la pantalla de la mano: tus cartas y, cuando ya hay Activo, "Done".
func _setup_rows() -> Array:
	var rows: Array = []
	var me := game.players[human]
	for h in me.hand.size():
		var id: String = me.hand[h]
		rows.append({"id": id, "dim": not CardDB.is_basic_pokemon(id)})
	if me.active != null:
		rows.append({"done": true, "label": "Done"})
	return rows


## Lo que hace Z sobre un Básico: Activo si todavía no hay, si no a la Banca.
func _setup_action_for(id: String) -> Dictionary:
	var me := game.players[human]
	var best := {}
	for a in game.legal_actions():
		if not a.has("h") or me.hand[a["h"]] != id:
			continue
		var order := ["setup_active", "setup_active2", "setup_bench"]
		if best.is_empty() or order.find(a["t"]) < order.find(best["t"]):
			best = a
	return best


func _mull_first_of_player() -> bool:
	var i: int = mull_seq["i"]
	var pages: Array = mull_seq["pages"]
	return i == 0 or pages[i - 1]["p"] != pages[i]["p"]


func _mull_in_time() -> float:
	return 0.3 + 0.05 * (mull_seq["pages"][mull_seq["i"]]["cards"].size() - 1)


func _update_mull(delta: float) -> void:
	if mull_seq.is_empty() or not deck_anim.is_empty():
		return
	var st: String = mull_seq["st"]
	mull_seq["t"] += delta
	var t: float = mull_seq["t"]
	var go := func(n: String): mull_seq["st"] = n; mull_seq["t"] = 0.0
	if not animations_on and st in ["ban", "in", "out"]:
		t = 99.0
	match st:
		"ban":
			# el cartel sale solo en el primer mulligan de cada jugador
			if not _mull_first_of_player() or t >= MULL_BAN:
				go.call("in")
		"in":
			if t >= _mull_in_time():
				go.call("hold")
		"out":
			if t >= MULL_OUT:
				# se baraja y se roba la mano siguiente (otro mulligan o la que queda)
				var pages: Array = mull_seq["pages"]
				var i: int = mull_seq["i"]
				var p: int = pages[i]["p"]
				var nxt: Array
				if i + 1 < pages.size() and pages[i + 1]["p"] == p:
					nxt = pages[i + 1]["cards"]
				else:
					nxt = game.players[p].hand.slice(0, game.rules.hand_size)
				if animations_on:
					deck_anim.append({"k": "shuffle", "p": p, "t": 0.0, "dur": SHUFFLE_TIME})
					deck_anim.append({"k": "draw", "p": p, "ids": nxt, "t": 0.0, "dur": anim_cartas._draw_duration(nxt.size())})
				go.call("draw")
		"draw":
			mull_seq["i"] += 1
			mull_seq["cur"] = 0
			if mull_seq["i"] >= mull_seq["pages"].size():
				mull_seq = {}
				setup_screen = ""
				setup_cursor = 0
				_rebuild_menu()
			else:
				go.call("ban")


func _mull_input(k: int, accept: bool, back: bool, echo: bool) -> void:
	var st: String = mull_seq["st"]
	var cards: Array = mull_seq["pages"][mull_seq["i"]]["cards"]
	if st in ["ban", "in"]:
		if (accept or back) and not echo:        # Z adelanta
			mull_seq["st"] = "hold"
			mull_seq["t"] = 0.0
		return
	if st != "hold":
		return
	if k == KEY_LEFT or k == KEY_RIGHT:
		snd.play("move")
		mull_seq["cur"] = clampi(int(mull_seq["cur"]) + (1 if k == KEY_RIGHT else -1), 0, maxi(0, cards.size() - 1))
		return
	if echo:
		return
	if k == KEY_C and not cards.is_empty():
		snd.play("ok")
		var entries: Array = []
		for cid in cards:
			var rid: String = cid
			entries.append(func(): return fichas._card_lines(rid, null))
		fichas._open_info(entries, int(mull_seq["cur"]), func(j: int): mull_seq["cur"] = j)
		return
	if accept or back:
		snd.play("ok")
		mull_seq["st"] = "out"
		mull_seq["t"] = 0.0


func _setup_input(k: int, accept: bool, back: bool, echo: bool) -> void:
	if setup_screen == "mull" and not mull_seq.is_empty():
		_mull_input(k, accept, back, echo)
		return
	var mull := setup_screen in ["mull", "peek", "search"]
	var pages := _mull_pages()
	var rows: Array = []
	if setup_screen == "search":
		rows = _search_rows()
		if back and not echo and search.get("locked", false):
			snd.play("error")            # el Entrenador ya se jugó: hay que elegir
			return
		if back and not echo:
			snd.play("back")
			if search.get("kind", "") == "ask":
				_search_skip = game.pending_choice()      # queda la lista de siempre
			setup_screen = ""
			search = {}
			_rebuild_menu()
			return
		if accept and k != KEY_C and not rows.is_empty():
			var rs: Dictionary = rows[clampi(setup_cursor, 0, rows.size() - 1)]
			if rs.get("done", false) or not rs.get("dim", false):
				snd.play("ok")
				var kind: String = search.get("kind", "")
				var pick = (search.get("skip_act", search["skip"])) if rs.get("done", false) else search["map"][rs["id"]]
				var locked: bool = search.get("locked", false) and search.get("shown", true)
				setup_screen = ""
				search = {}
				setup_cursor = 0
				if kind == "ask":
					_do({"t": "choose", "i": pick})
				else:
					menu_level = "root"
					category = ""
					_trainer_shown = locked
					_do(pick)
				_rebuild_menu()
				return
	elif setup_screen == "peek":
		rows = _peek_rows()
	elif mull:
		for id in pages[mull_page]["cards"]:
			rows.append({"id": id})
	else:
		rows = _setup_rows()
	if setup_screen == "peek" and accept and k != KEY_C and not rows.is_empty():
		# Elegir una carta de la mano del rival (o "OK" para no elegir)
		var pc := _peek_choice()
		var row0: Dictionary = rows[clampi(setup_cursor, 0, rows.size() - 1)]
		if not pc.is_empty() and (row0.get("done", false) or not row0.get("dim", true)):
			snd.play("ok")
			if peek_what == "own" and not row0.get("done", false):
				peek_cards.erase(row0["id"])       # la que te llevaste ya no está arriba del mazo
			_do({"t": "choose", "i": pc["skip"] if row0.get("done", false) else pc["map"][row0["id"]]})
			setup_cursor = 0
			if _peek_choice().is_empty():
				setup_screen = ""          # listo (si sigue otra elección de la mano, queda abierta)
			_rebuild_menu()
			return
	if k == KEY_LEFT or k == KEY_RIGHT:
		snd.play("move")
		setup_cursor = clampi(setup_cursor + (1 if k == KEY_RIGHT else -1), 0, maxi(0, rows.size() - 1))
		return
	if mull and (k == KEY_UP or k == KEY_DOWN) and not echo:
		var np := clampi(mull_page + (1 if k == KEY_DOWN else -1), 0, pages.size() - 1)
		if np != mull_page:
			snd.play("move")
			mull_page = np
			setup_cursor = 0
		return
	if echo:
		return
	if back:
		if not mull:
			# X: listo con la Banca (si ya hay Activo)
			if game.legal_actions().any(func(x): return x["t"] == "setup_done"):
				snd.play("ok")
				setup_screen = ""
				_setup_ready()
				_do({"t": "setup_done"})
			return
		snd.play("back")
		setup_screen = ""
		setup_cursor = 0          # sigue la preparación
		_rebuild_menu()
		return
	if rows.is_empty():
		return
	var row: Dictionary = rows[clampi(setup_cursor, 0, rows.size() - 1)]
	var info := k == KEY_C
	if accept and not mull and not info:
		if row.get("done", false):
			snd.play("ok")
			setup_screen = ""
			_setup_ready()
			_do({"t": "setup_done"})
			return
		var a := _setup_action_for(row["id"])
		if not a.is_empty():
			snd.play("ok")
			_do(a)
			setup_cursor = clampi(setup_cursor, 0, maxi(0, _setup_rows().size() - 1))
			return
		if not CardDB.is_basic_pokemon(row["id"]):
			snd.play("back")          # solo Básicos (la carta se mira con C)
			return
		else:
			snd.play("back")          # la Banca ya está llena
			return
	if (info or accept) and row.has("id") and not str(row["id"]).begins_with("#"):
		snd.play("ok")
		var entries: Array = []
		for r in rows:
			if r.has("id"):
				var rid: String = r["id"]
				entries.append(func(): return fichas._card_lines(rid, null))
		fichas._open_info(entries, setup_cursor, func(j: int): setup_cursor = j)


## "READY!" (ui/listo.png, con las letras del título): entra rápido desde la derecha, frena
## en el medio y sale disparado hacia la izquierda con una estela.
const READY_S := 1.0
var ready_t := -1.0            # segundos desde que salió READY! (-1: no está)
var reveal_t := -99.0          # vuelta de las cartas del rival (<0: esperando a READY!; -99: nada)
const REVEAL_S := 0.5
var _prev_phase := ""

func _intro_busy() -> bool:
	return ready_t >= 0.0 or reveal_t > -90.0 or prize_deal_t > -90.0


func _setup_ready() -> void:
	pass          # READY! sale cuando los dos jugadores terminaron (ver _process)


func _draw_ready() -> void:
	if ready_t < 0.0:
		return
	var t := ready_t
	var tex: Texture2D = anim_pokemon._banner_art("listo")
	var sc := 2.0
	var tw: float = (tex.get_width() if tex != null else _text_w("READY!") * 2.0) * sc
	var th: float = (tex.get_height() if tex != null else 12.0) * sc
	var mid := (W - tw) / 2.0
	var y := BOX_Y / 2.0 - th / 2.0
	var x := mid
	var trail := 0.0
	if t < 0.15:
		var k := t / 0.15
		x = W + (mid - W) * (1.0 - pow(1.0 - k, 3.0)) - 6.0 * sin(k * PI)
		trail = 1.0
	elif t > 0.7:
		var k := (t - 0.7) / 0.3
		x = mid - (mid + tw) * k * k
		trail = -1.0
	draw_rect(Rect2(0, 0, W, BOX_Y), Color(0, 0, 0, 0.25 * (1.0 - absf(x - mid) / W)))
	for i in (3 if trail != 0.0 else 0):
		_ready_tex(tex, Vector2(x + trail * (i + 1) * 10.0, y), sc, 0.3 - i * 0.09)
	_ready_tex(tex, Vector2(x, y), sc, 1.0)


func _ready_tex(tex: Texture2D, p: Vector2, sc: float, a: float) -> void:
	if tex == null:
		_text_big(p, "READY!", Color(C_TEXT, a))
		return
	draw_texture_rect(tex, Rect2(p.round(), Vector2(tex.get_width(), tex.get_height()) * sc), false, Color(1, 1, 1, a))


var _ok_tex: Texture2D
const SETUP_TILES := 8      # cartas a la vista en la ventana de la preparación

## Ventana chica abajo (donde va el texto), como la de los sobres: tu mano en una fila de
## cartitas, y arriba la mesa a la vista con el lugar donde va a caer el Básico titilando.
func _draw_setup_screen() -> void:
	var mull := setup_screen in ["mull", "peek", "search"]
	var me := game.players[human]
	var rows: Array = []
	var tab := ""
	var mine := true
	if mull:
		var pages := _mull_pages()
		if pages.is_empty():
			return
		mull_page = clampi(mull_page, 0, pages.size() - 1)
		var pg: Dictionary = pages[mull_page]
		mine = pg["p"] == human
		if setup_screen == "search":
			rows = _search_rows()
		elif setup_screen == "peek":
			rows = _peek_rows()
		else:
			for id in pg["cards"]:
				rows.append({"id": id})
		tab = ("Your mulligan" if mine else "Opponent's mulligan") + (" %d/%d ▲▼" % [mull_page + 1, pages.size()] if pages.size() > 1 else "")
		if setup_screen == "search":
			var n_ok := rows.filter(func(r): return r.has("id") and not r.get("dim", false)).size()
			var pile_n: String = {"discard": "Discard pile", "opp_discard": "Opponent's discard pile"}.get(str(search.get("pile", "deck")), "")
			tab = "%s · %d of %d" % [search.get("prompt", "Search"), n_ok, _pile_cards(str(search.get("pile", "deck"))).size()]
			if pile_n != "" and not str(search.get("prompt", "")).to_lower().contains("discard"):
				# De qué pila salen, si entra en la pestaña (si no, solo el pedido)
				var full := pile_n + " · " + tab
				if _text_w(full) + 14 <= W - 8:
					tab = full
				elif _text_w(tab) + 14 > W - 8:
					tab = "%s · %d of %d" % [pile_n, n_ok, _pile_cards(str(search.get("pile", "deck"))).size()]
		if setup_screen == "peek":
			var pcx := _peek_choice()
			if not pcx.is_empty():
				tab = pcx["prompt"]
			elif peek_what == "deck":
				tab = "Opponent's deck · top %d" % peek_cards.size()
			elif peek_what == "shown":
				tab = "%s · opponent shows %d" % [peek_label, peek_cards.size()] if peek_label != "" else "The opponent shows %d" % peek_cards.size()
			elif peek_what == "own":
				tab = ("%s · top of your deck" % peek_label) if peek_label != "" and peek_cards.size() == 1 \
						else "Top %d of your deck" % peek_cards.size()
			elif peek_what == "picked":
				tab = "The card you chose"
			else:
				tab = "Opponent's hand · %d cards" % peek_cards.size()
	else:
		rows = _setup_rows()
		tab = "Bench %d/%d" % [me.bench.size(), game.rules.bench_size]
		if me.active != null:
			tab += " · X: done"
	setup_cursor = clampi(setup_cursor, 0, maxi(0, rows.size() - 1))
	var sel: Dictionary = rows[setup_cursor] if not rows.is_empty() else {}
	var on := int(Clock.ms() / 300.0) % 2 == 0
	# En la mesa: dónde va a caer el Básico marcado
	var hint := ""
	if not mull:
		if sel.get("done", false):
			hint = "Z: done"
		elif sel.has("id"):
			var a := _setup_action_for(sel["id"])
			if not a.is_empty():
				var dest := _card_rect(human) if a["t"] != "setup_bench" else _bench_rect(human, me.bench.size())
				_outline(dest.grow(1), Color("#f85838") if on else Color("#f8d030"))
				_outline(dest.grow(2), Color(0, 0, 0, 0.4))
				hint = "Z: Active" if a["t"] != "setup_bench" else "Z: Bench"
			elif CardDB.is_basic_pokemon(sel["id"]):
				hint = "Bench full"
			else:
				hint = "C: info"
	else:
		hint = "Z: info · X: OK" if setup_screen == "peek" else "X: OK"
		if setup_screen == "search":
			hint = "Z: OK" if sel.get("done", false) else ("C: info · X: back" if sel.get("dim", false) else "Z: choose · X: back")
			if search.get("locked", false):
				hint = hint.replace(" · X: back", "").replace("C: info", "C: info")     # la carta ya se jugó
		if setup_screen == "peek" and not _peek_choice().is_empty():
			hint = "Z: OK" if sel.get("done", false) else ("C: info" if sel.get("dim", false) else "Z: choose · C: info")
			if peek_what == "blind":
				hint = "Z: choose"
	# Pestaña con el título, sobre la ventana
	var tw := _text_w(tab) + 14
	var tr := Rect2(W - 4 - tw, BOX_Y - 11, tw, 12)
	draw_rect(tr, C_INK)
	draw_rect(tr.grow(-1), C_MINE_BG.darkened(0.1) if mine else C_OPP_BG.darkened(0.1))
	_text(Vector2(tr.position.x + 7, tr.position.y + 1), tab, C_TEXT)
	# En la preparación, a la izquierda el paso que toca (en amarillo)
	if setup_screen == "hand":
		var step := "Choose your Active Pokémon" if me.active == null else "Add Pokémon to your Bench"
		var sw := _text_w(step) + 12
		var sr := Rect2(4, BOX_Y - 11, sw, 12)
		draw_rect(sr, C_INK)
		draw_rect(sr.grow(-1), Color("#f8e078"))
		_text(Vector2(sr.position.x + 6, sr.position.y + 1), step, C_TEXT)
	# A la izquierda, si entra: con qué teclas se mira la mesa y la mano sin cerrar la ventana
	var keys_tab := "B table" if setup_screen == "hand" or mull and setup_screen == "mull" else "B table · M hand"
	var kw := _text_w(keys_tab) + 12
	raton.modal()
	if kw + 6 < tr.position.x and setup_screen != "hand":
		var kr := Rect2(4, BOX_Y - 11, kw, 12)
		var bw := _text_w("B table") + 9
		raton.add(Rect2(kr.position, Vector2(bw, 12)), func(): raton.press(KEY_B))
		if kw > bw + 4:
			raton.add(Rect2(kr.position.x + bw, kr.position.y, kw - bw, 12), func(): raton.press(KEY_M))
		draw_rect(kr, C_INK)
		draw_rect(kr.grow(-1), Color("#e8e8e0"))
		_text(Vector2(kr.position.x + 6, kr.position.y + 1), keys_tab, C_DIM)
	var box := Rect2(0, BOX_Y, W, H - BOX_Y)
	_frame(box)
	# Fila de cartitas
	var top := clampi(setup_cursor - SETUP_TILES + 1, 0, maxi(0, rows.size() - SETUP_TILES))
	for i in range(top, mini(top + SETUP_TILES, rows.size())):
		var r: Dictionary = rows[i]
		var cell := Rect2(7 + (i - top) * 28, BOX_Y + 5, 26, 26)
		raton.row(cell.grow(1), func(): setup_cursor = i)
		if r.get("done", false):
			draw_rect(cell, C_INK)
			if _ok_tex == null:
				var oi := ImgLoad.load("res://ui/boton_ok.png")
				if oi != null:
					_ok_tex = ImageTexture.create_from_image(oi)
			if _ok_tex != null:
				draw_texture(_ok_tex, cell.position + Vector2(1, 1))     # "OK" con las letras del título
			else:
				draw_rect(cell.grow(-1), Color("#f8d8a8"))
				_text(Vector2(cell.position.x + 6, cell.position.y + 8), "OK", C_TEXT)
		else:
			var id: String = r["id"]
			draw_rect(cell, C_INK)
			draw_rect(cell.grow(-1), Color("#f8f8e8"))
			if id.begins_with("#"):
				anim_cartas._draw_card_back(Rect2(cell.position + Vector2(2, 2), Vector2(22, 22)))     # boca abajo
			else:
				imagenes._draw_card_image(Rect2(cell.position + Vector2(2, 2), Vector2(22, 22)), id)
			if (not mull and not CardDB.is_basic_pokemon(id)) or r.get("dim", false):
				draw_rect(cell.grow(-1), Color(0.1, 0.1, 0.15, 0.5))     # no se puede poner (o elegir) ahora
		if i == setup_cursor:
			_outline(cell.grow(1), Color("#f85838") if on else Color("#f8d030"))
			_outline(cell.grow(2), Color(0, 0, 0, 0.4))
		elif setup_screen == "hand" and _tutorial_on() and tutorial.highlight_row(r):
			tutorial.draw_highlight(cell)       # la carta que pide Lanette
	if top > 0:
		_text(Vector2(1, BOX_Y + 12), "◀", C_DIM)
		raton.add(Rect2(0, BOX_Y + 5, 7, 26), func(): raton.press(KEY_LEFT))
	if top + SETUP_TILES < rows.size():
		_text(Vector2(W - 7, BOX_Y + 12), "▶", C_DIM)
		raton.add(Rect2(W - 8, BOX_Y + 5, 8, 26), func(): raton.press(KEY_RIGHT))
	# Debajo: la carta marcada y qué hace Z
	var y := BOX_Y + 34
	var hw := _text_w(hint)
	if sel.has("id") and str(sel["id"]).begins_with("#"):
		_text(Vector2(9, y), "Face-down card %d of %d" % [int(str(sel["id"]).substr(1)) + 1, rows.size()], C_TEXT)
	elif sel.has("id") and not mull and not CardDB.is_basic_pokemon(str(sel["id"])):
		_text(Vector2(9, y), "Only Basic Pokémon now.", Color("#c03028"))      # en la preparación
	elif sel.has("id"):
		var sid: String = sel["id"]
		var line := CardDB.card_name(sid) + " · " + paneles._card_kind(sid)
		if CardDB.is_pokemon(sid):
			line += " · HP %d" % CardDB.hp(sid)
		_text_scroll(Vector2(9, y), line, C_TEXT, W - 30 - hw, "setup_sel")
	elif sel.get("done", false):
		_text(Vector2(9, y), "Active: " + (me.active.display_name() if me.active != null else "—"), C_TEXT)
	_text(Vector2(W - 9 - hw, y), hint, C_DIM)
	if hint != "":
		# Tocar la ayuda hace lo que dice ("X: OK" cierra; si no, Z)
		var hk := KEY_X if hint.begins_with("X") or hint.ends_with("X: OK") and not hint.begins_with("Z: choose") else KEY_Z
		raton.add(Rect2(W - 12 - hw, y - 2, hw + 8, 13), func(): raton.press(hk))


const REASON_COL := {"est_aviso": Color("#b02818"), "est_escudo": Color("#2858a8"), "est_mas": Color("#1c7a2c"),
		"est_menos": Color("#806030"), "est_poder": Color("#7838a8"), "est_poder_negado": Color("#707080")}


# ===========================================================================
# Texto largo: recorte y desplazamiento
# ===========================================================================

func _text_w(s: String) -> float:
	if s.contains(ICON_MARK):
		var n := s.count(ICON_MARK)
		var plain := s
		for k in TYPE_MARK:
			plain = plain.replace(ICON_MARK + k, "")
		return font.get_string_size(_px(plain), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + n * ICON_W
	return font.get_string_size(_px(s), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x


## El nombre que va en las cartas "____'s Jirachi" (PLAY de Japón: el dueño escribía su
## nombre): el de la cuenta, o "Player" si se juega sin cuenta.
func owner_name() -> String:
	var n: String = str(cuenta.username) if cuenta != null else ""
	return n if n != "" else "Player"


## Recorta el texto para que entre en el ancho (con ".." al final si no entra).
func _text_fit(pos: Vector2, s: String, color: Color, width: float) -> void:
	if _text_w(s) <= width:
		_text(pos, s, color)
		return
	var t := s
	while t.length() > 1 and _text_w(t + "..") > width:
		t = t.left(-1)
	_text(pos, t.strip_edges() + "..", color)


## Si el texto no entra, se desplaza letra por letra (pausa al principio y al final).
## bold: en negrita (el nombre de un ataque en la ficha).
func _text_scroll(pos: Vector2, s: String, color: Color, width: float, key: String, bold := false) -> void:
	if _text_w(s) <= width:
		if bold:
			_text_bold(pos, s, color)
		else:
			_text(pos, s, color)
		return
	var max_off := 0
	while max_off < s.length() - 1 and _text_w(s.substr(max_off)) > width:
		max_off += 1
	var now := Clock.ms() / 1000.0
	if not marquee_t0.has(key) or marquee_t0[key][1] != s:
		if marquee_t0.size() > 40:
			marquee_t0.clear()
		marquee_t0[key] = [now, s]
	var cycle := MARQUEE_HOLD * 2 + max_off * MARQUEE_STEP
	var t := fmod(now - marquee_t0[key][0], cycle)
	var off := clampi(int((t - MARQUEE_HOLD) / MARQUEE_STEP), 0, max_off)
	var sub := s.substr(off)
	while sub.length() > 1 and _text_w(sub) > width:
		sub = sub.left(-1)
	if bold:
		_text_bold(pos, sub, color)
	else:
		_text(pos, sub, color)


var _base_off := Vector2.ZERO        # desplazamiento de todo lo que se dibuja (ventanas que entran, temblores)
const SLIDE_TIME := 0.13             # lo que tarda una ventana en entrar o salir
var _slides := {}                    # ventana -> {"t", "open"}: ficha, mano, registro
var _info_ghost: Array = []          # la ficha que se acaba de cerrar (sale deslizándose)
var _info_ghost_t := -1.0
var _last_info: Array = []


var _energy_tex := {}


var _stadium_bg := {}


# ===========================================================================
# Gráficos: Pixel (GBA) o Nítido
# ===========================================================================
# "Pixel" dibuja todo en 240x160 y lo agranda (como una GBA): las imágenes quedan de
# 30x30 píxeles. "Nítido" mantiene la misma pantalla pero dibuja a la resolución de la
# ventana, así las imágenes se ven con 4 veces más detalle (120x120 en el lugar del
# retrato) y el texto queda más suave.

func _apply_graphics() -> void:
	var win := get_window()
	if win != null:
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	_sprites.clear()
	_energy_tex.clear()
	_stadium_bg.clear()
	_stage_cache.clear()
	_table_tex = null


func _load_settings() -> void:
	mesa._find_table_styles()
	var cfg := ConfigFile.new()
	hd = false
	if cfg.load(SETTINGS_PATH) == OK:
		var want := str(cfg.get_value("graficos", "mesa", "Classic"))
		for i in table_styles.size():
			if table_styles[i][0] == want:
				table_style = i
		anim_speed = clampi(int(cfg.get_value("graficos", "animaciones", 0)), 0, ANIM_SPEEDS.size() - 1)
		var tf := str(cfg.get_value("graficos", "marco_texto", ""))
		text_frame = text_frames().find(tf) + 1 if tf != "" else 0
		if cfg.has_section_key("graficos", "batallas_modo"):
			battle_mode = clampi(int(cfg.get_value("graficos", "batallas_modo", 1)), 0, 1)   # la vieja "Full" pasa a Mini
		else:     # opción vieja (On/Off)
			battle_mode = 1 if bool(cfg.get_value("graficos", "batallas", true)) else 0
		border_on = true        # el marco ya no es opcional (los contadores viven ahí)
		ai_level = clampi(int(cfg.get_value("juego", "dificultad", 3)), 1, 5)
		if tutorial != null:
			for id in cfg.get_value("tutorial", "hechas", []):
				tutorial.done[str(id)] = true
		var sid := str(cfg.get_value("juego", "temporada", RuleSet.SEASONS[0]["id"]))
		for i in RuleSet.SEASONS.size():
			if RuleSet.SEASONS[i]["id"] == sid:
				season_idx = i
		jp_exclusive = bool(cfg.get_value("juego", "japonesas", false))
		format_upto = clampi(int(cfg.get_value("juego", "temporada_hasta", -1)), -1, RuleSet.SEASONS[season_idx].get("steps", []).size() - (0 if jp_exclusive else 1))
		sfx_level = clampi(int(cfg.get_value("sonido", "efectos", 2)), 0, 3)
		music_level = clampi(int(cfg.get_value("sonido", "musica", 2)), 0, 3)
	_apply_graphics()


## Los mazos para elegir en el formato actual: los predefinidos de esa temporada (los que no
## dicen formato, si sus cartas son legales; los de la campaña no) y todos los del jugador. Con muchos mazos
## predefinidos la lista completa no sirve, así que se filtra; se guarda por formato.
var _deck_names_cache := {}


func deck_names() -> Array:
	var r := format_rules()
	var key := "%s/%d/%d/%s" % [r.season, format_upto, Decks.user_names().size(), r.jp_exclusive]
	if not _deck_names_cache.has(key):
		var out: Array = []
		for nm in Decks.preset_names():
			if Decks.is_campaign(nm):
				continue
			var f := Decks.format_of(nm)
			if (f == "" or f == r.season) and _deck_legal(nm, r):
				out.append(nm)
		out.append_array(Decks.user_names())
		_deck_names_cache = {key: out}
	return _deck_names_cache[key]


## ¿Todas las cartas del mazo eran legales en la temporada?
func _deck_legal(deck_name: String, r: RuleSet) -> bool:
	return r.illegal_cards(Decks.get_deck(deck_name)).is_empty()


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("graficos", "mesa", table_styles[table_style][0])
	cfg.set_value("graficos", "animaciones", anim_speed)
	cfg.set_value("graficos", "marco_texto", text_frames()[text_frame - 1] if text_frame > 0 and text_frame <= text_frames().size() else "")
	cfg.set_value("graficos", "batallas_modo", battle_mode)
	cfg.set_value("graficos", "marco", border_on)
	cfg.set_value("juego", "dificultad", ai_level)
	cfg.set_value("juego", "temporada", RuleSet.SEASONS[season_idx]["id"])
	cfg.set_value("juego", "temporada_hasta", format_upto)
	cfg.set_value("juego", "japonesas", jp_exclusive)
	cfg.set_value("sonido", "efectos", sfx_level)
	cfg.set_value("sonido", "musica", music_level)
	cfg.set_value("tutorial", "hechas", tutorial.done.keys() if tutorial != null else [])
	cfg.save(SETTINGS_PATH)


# ===========================================================================
# Fuente
# ===========================================================================
# Roboto (SIL Open Font License, de Google Fonts), fuente variable: el texto común va
# en peso 500 (un poco más grueso que el normal, se lee mejor en tamaños chicos) y la
# negrita en 700. Los símbolos que no trae (flechas, triángulos, estrella) salen de la
# fuente común de Godot.

## Letra propia: si ponés fonts/propia.fnt (+ propia.png), se usa en lugar de la original;
## los caracteres que no tenga salen de la original. Se arma con tools/hoja_a_fuente.py.
const CUSTOM_FONT_PATHS := ["res://fonts/propia.fnt", "user://fonts/propia.fnt"]


func _load_pixel_font() -> Font:
	var f := FontFile.new()
	if f.load_bitmap_font(FONT_PATH) != OK:
		var r = load(FONT_PATH) if ResourceLoader.exists(FONT_PATH) else null
		if r is FontFile:
			f = r
		else:
			font_bold = ThemeDB.fallback_font
			return ThemeDB.fallback_font
	f.fixed_size = FONT_SIZE
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.fallbacks = [ThemeDB.fallback_font]
	for path in CUSTOM_FONT_PATHS:
		if ImgLoad.exists(path):
			var c := FontFile.new()
			if c.load_bitmap_font(path) == OK:
				c.fixed_size = FONT_SIZE
				c.antialiasing = TextServer.FONT_ANTIALIASING_NONE
				c.fallbacks = [f]
				font_bold = c
				return c
	font_bold = f
	return f


## "Negrita" estilo pixel: la letra dibujada dos veces, corrida 1 píxel.
func _text_bold(pos: Vector2, s: String, color: Color = C_TEXT) -> void:
	_text(pos + Vector2(1, 0), s, color)
	_text(pos, s, color)


## Negrita inclinada (el nombre de un Poké-Power o Poké-Body en la ficha).
const ITALIC_SKEW := 0.2

func _text_bold_italic(pos: Vector2, s: String, color: Color = C_TEXT) -> void:
	_set_xf(Transform2D(Vector2(1, 0), Vector2(-ITALIC_SKEW, 1), pos.floor() + Vector2(ITALIC_SKEW * 10.0, 0)))
	_text_bold(Vector2.ZERO, s, color)
	_reset_xf()


var idle_since := 0.0


# ===========================================================================
# Sonido (ver scenes/sound.gd: ahí está cómo poner tus propios archivos)
# ===========================================================================

## Flechas = "move", aceptar = "ok", volver = "back".
func _nav_sound(k: int, accept: bool, back: bool) -> void:
	if k in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		snd.play("move")
	elif accept:
		snd.play("ok")
	elif back:
		snd.play("back")


func _editor_sound(k: int, echo: bool) -> void:
	if not info_lines.is_empty():
		return
	if editor.screen == "rename":
		if k in [KEY_ENTER, KEY_KP_ENTER] and not echo:
			snd.play("ok")
		elif k == KEY_ESCAPE and not echo:
			snd.play("back")
		return
	if k in [KEY_UP, KEY_DOWN, KEY_TAB, KEY_PAGEUP, KEY_PAGEDOWN]:
		snd.play("move")
	elif editor.screen == "edit" and k in [KEY_RIGHT, KEY_Z, KEY_ENTER]:
		snd.play("ok")
	elif editor.screen == "edit" and k == KEY_LEFT:
		snd.play("back")
	elif k in [KEY_LEFT, KEY_RIGHT]:
		snd.play("move")
	elif k in [KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and not echo:
		snd.play("ok")
	elif k in [KEY_X, KEY_ESCAPE] and not echo:
		snd.play("back")


## Música según la pantalla: título/editor, duelo, y al terminar la de victoria o derrota.
func _update_music() -> void:
	if pokedex.is_open:     # Pokédex y glosario: su propia pista
		snd.music("pokedex")
		return
	if mode != "duel" or game == null:
		snd.music("decks" if mode == "editor" else ("start" if mode == "title" and title_attract else "title"))
		return
	if game.phase != "over":
		snd.music("tutorial" if tutorial.active else "battle")
		return
	# Fin de la partida: cuando terminan las animaciones pendientes (el último Premio, el KO)
	if over_sound_done or not (anim.is_empty() and ko_anim.is_empty() and check_anim.is_empty() and prize_anim.is_empty() and coin_anim.is_empty()):
		return
	over_sound_done = true
	var won: bool = game.winner == human
	if net != null and cuenta != null:
		cuenta.record(won)          # victorias y derrotas de los duelos online, en la cuenta
		_online_flag(false)
	snd.music("win" if won else "lose")
	if not snd.has_track("win" if won else "lose"):
		snd.play("win" if won else "lose")    # sin pista propia (musica/victoria, musica/derrota): el efecto


func _hit_sound() -> void:
	var extra := _attack_extra_sounds()
	if anim["dmg"] > 0 and anim.get("atk_dmg_text", "x") == "" and snd.fx(["contador_dano"]):
		_play_later(extra, 0.35)
		return            # ataque que solo pone contadores de daño (Haunt, Damage Curse...)
	if anim["dmg"] <= 0 and not extra.is_empty():
		_play_later(extra, 0.0)
		return            # ataque sin daño: suena solo su efecto (envenenar, dormir, curar...)
	_play_later(extra, 0.35)
	if anim["dmg"] > 0:
		if anim.get("weak", false) and snd.custom_weak:
			return            # el golpe a la Debilidad ya sonó con su propio sonido (super_efectivo)
		if anim.get("att_card", "") != "" and snd.hit(MiniBattle.sound_names(anim)):
			return
		snd.play("hit_" + str(anim["type"]))
	else:
		var special := MiniBattle.special_sound(anim)       # Wrap que solo paraliza, por ejemplo
		if special != "" and snd.hit([special]):
			return
		if snd.fx(["miss"]):
			return            # el ataque no hizo nada (la moneda salió cruz, por ejemplo)
		snd.play("trainer", 0.8)      # ataque sin daño: un "fiuu" suave


## Sonidos del efecto de un ataque, ya aplicado: el estado que le quedó al defensor
## (envenenar, paralizar, quemar, confundir, dormir: Hypnosis, Yawn o canto según el ataque)
## y la curación del atacante. Solo los que tienen archivo propio en sonidos/.
func _attack_extra_sounds() -> Array:
	var out: Array = []
	var mon: PokemonInPlay = anim.get("def_mon")
	if mon != null:
		var before: Array = anim.get("cond_before", [])
		var low := str(anim.get("atk_name", "")).to_lower()
		for c in mesa._condition_list(mon):
			if before.has(c):
				continue
			match c:
				"poisoned": out.append(["envenenar"])
				"paralyzed": out.append(["paralizar"])
				"burned": out.append(["quemar"])
				"confused": out.append(["confundir"])
				"asleep":
					if low.contains("yawn"):
						out.append(["Yawn", "Hypnosis"])
					elif low.contains("sing") or low.contains("song") or low.contains("chime") or low.contains("noise"):
						out.append(["canto", "Hypnosis"])
					else:
						out.append(["Hypnosis", "canto"])
	var am: PokemonInPlay = anim.get("att_mon_s")
	if am != null and am.damage < int(anim.get("att_dmg_s", 0)):
		out.append(["cura_en_batalla"])
	return out


## Toca los sonidos de efecto uno detrás de otro, empezando después de "delay" segundos.
func _play_later(names_list: Array, delay: float) -> void:
	var t := delay
	for names in names_list:
		if t <= 0.0:
			snd.fx(names)
		else:
			get_tree().create_timer(t).timeout.connect(func(): snd.fx(names))
		t += 0.35


## El sonido de un Poké-Power según lo que hace (unir o mover Energía, curar, buscar en el
## mazo, cambiar Pokémon u otro).
func _power_sound_names(id: String, power: String) -> Array:
	var txt := ""
	for ab in CardDB.get_card(id).get("abilities", []):
		if str(ab.get("name", "")) == power:
			txt = str(ab.get("text", "")).to_lower()
	if txt.contains("energy") and (txt.contains("attach") or txt.contains("move")):
		return ["power_unir_energia", "power_otros"]
	if txt.contains("remove") and txt.contains("damage counter") or txt.contains("heal"):
		return ["power_curar", "power_otros"]
	if txt.contains("switch"):
		return ["power_cambio_pokemon", "power_otros"]
	if txt.contains("search") or txt.contains("draw"):
		return ["power_buscar_mazo", "power_otros"]
	return ["power_otros"]


## El sonido de un Entrenador: Supporter, uno que cura (Potion...) o un objeto.
func _trainer_sound_names(id: String) -> Array:
	var subs: Array = CardDB.subtypes(id)
	if "Supporter" in subs:
		return ["usar_soporte"]
	var txt := str(CardDB.get_card(id).get("text", "")).to_lower()
	if txt.contains("remove") and txt.contains("damage counter"):
		return ["cura_con_objeto", "usar_objeto"]
	return ["usar_objeto"]


## Efectos que acompañan a cada animación, en el mismo orden en que se muestran.
func _anim_sounds() -> void:
	if not power_anim.is_empty():
		if not power_anim.has("snd"):
			power_anim["snd"] = true
			if not snd.fx(_power_sound_names(str(power_anim["id"]), str(power_anim["name"]))):
				snd.play("evolve" if not power_anim["short"] else "trainer")
	elif not trainer_anim.is_empty():
		if not trainer_anim.has("snd"):
			trainer_anim["snd"] = true
			if not snd.fx(_trainer_sound_names(str(trainer_anim["id"]))):
				snd.play("trainer")
	elif not coin_anim.is_empty():
		var i: int = coin_anim["i"]
		if coin_anim.get("snd_i", -1) != i:
			coin_anim["snd_i"] = i
			snd.play("coin")
		if coin_anim["t"] >= 0.62 and coin_anim.get("res_i", -1) != i:
			coin_anim["res_i"] = i
			snd.play("heads" if coin_anim["results"][i] else "tails")
	elif not evo_anim.is_empty():
		var j: int = evo_anim["i"]
		if evo_anim.get("snd_i", -1) != j:
			evo_anim["snd_i"] = j
			snd.play("evolve")
		if evo_anim["t"] >= EVO_FLASH and evo_anim.get("res_i", -1) != j:
			evo_anim["res_i"] = j
			snd.play("evolved")
	elif not anim.is_empty():
		pass                          # el golpe suena en _update_anim, en el impacto
	elif not ko_anim.is_empty():
		if not ko_anim[0].has("snd"):
			ko_anim[0]["snd"] = true
			snd.play("ko")
	elif not energy_anim.is_empty():
		if energy_anim[0]["t"] >= 0.5 and not energy_anim[0].has("snd"):
			energy_anim[0]["snd"] = true
			snd.play("energy")
	elif not prize_anim.is_empty():
		if not prize_anim[0].get("choose", false) and not prize_anim[0].has("snd"):
			prize_anim[0]["snd"] = true
			snd.play("prize")
	elif not banner.is_empty():
		if not banner.has("snd"):
			banner["snd"] = true
			if banner.get("sudden", false):
				snd.play("evolved")
			else:
				snd.play("turn", 1.0 if banner["p"] == human else 0.84)
	elif not deck_anim.is_empty():
		if not deck_anim[0].has("snd"):
			deck_anim[0]["snd"] = true
			snd.play("shuffle" if deck_anim[0]["k"] == "shuffle" else "draw")


# ===========================================================================
# Transiciones entre pantallas (cortina de franjas, como en GBA)
# ===========================================================================

var _trans := {}     # {"t", "then", "done"}
const TRANS_TIME := 0.45


## Cierra la cortina, cambia de pantalla (then) y la vuelve a abrir.
## Transiciones de pantalla. style:
##   "bands"   franjas que se cierran y se abren (la de siempre)
##   "door"    fundido a negro, como al cruzar una puerta (con su sonido)
##   "battle"  entrada a un duelo: destellos blancos y franjas que se cruzan desde los costados
const TRANS_STYLES := {"bands": [TRANS_TIME, 0.5], "door": [0.5, 0.5], "battle": [1.25, 0.72], "iris": [1.0, 0.5],
	"dex": [0.55, 0.5], "blinds": [0.42, 0.5]}


func _go(then: Callable, style: String = "bands") -> void:
	if not _trans.is_empty():
		return
	_trans = {"t": 0.0, "then": then, "done": false, "style": style}
	match style:
		"door": snd.play("door")
		"battle": snd.play("encounter")


func _update_trans(delta_real: float) -> void:
	if _trans.is_empty():
		return
	var cfg: Array = TRANS_STYLES.get(_trans.get("style", "bands"), TRANS_STYLES["bands"])
	_trans["t"] += minf(delta_real, 1.0 / 30.0) / float(cfg[0])     # un cuadro lento no la saltea
	if _trans["t"] >= float(cfg[1]) and not _trans["done"]:
		_trans["done"] = true
		_trans["then"].call()
	if _trans["t"] >= 1.0:
		_trans = {}


## Negro afuera de un círculo de radio r, con un borde de grises que se esfuma hacia adentro.
## Se dibuja por renglones para que quede en píxeles enteros.
const IRIS_RIM := [Color("#383838"), Color("#606060"), Color("#888888"), Color("#b0b0b0")]


func _draw_iris(c: Vector2, r: float) -> void:
	var rings: Array = [[INF, C_INK]]       # [radio exterior, color], de afuera hacia adentro
	var step := minf(3.0, r / 4.0)          # al cerrarse del todo no queda gris
	for i in IRIS_RIM.size():
		rings.append([r + (IRIS_RIM.size() - i) * step, IRIS_RIM[i]])
	for y in H:
		var dy := absf(y + 0.5 - c.y)
		for j in rings.size():
			var ro: float = rings[j][0]
			var ri: float = rings[j + 1][0] if j + 1 < rings.size() else r
			if ri <= 0.0:
				ri = 0.0
			var col: Color = rings[j][1]
			var hw_in := sqrt(maxf(ri * ri - dy * dy, 0.0)) if dy < ri else 0.0
			var hw_out := float(W) if is_inf(ro) else (sqrt(maxf(ro * ro - dy * dy, 0.0)) if dy < ro else 0.0)
			if hw_out <= hw_in:
				continue
			var a := roundf(c.x - hw_out)
			var b := roundf(c.x - hw_in)
			if b > a:
				draw_rect(Rect2(a, y, b - a, 1), col)
			a = roundf(c.x + hw_in)
			b = roundf(c.x + hw_out)
			if b > a:
				draw_rect(Rect2(a, y, b - a, 1), col)


func _draw_trans() -> void:
	if _trans.is_empty():
		return
	var t: float = _trans["t"]
	match _trans.get("style", "bands"):
		"iris":
			# Un círculo que se cierra sobre la pantalla y se vuelve a abrir (Pokémon Pinball)
			var k := t * 2.0 if t < 0.5 else (1.0 - t) * 2.0
			k = clampf(k * 1.15, 0.0, 1.0)
			_draw_iris(Vector2(W / 2.0, H / 2.0), (1.0 - k) * 160.0)
		"dex":
			_draw_trans_dex(t)
		"blinds":
			# Persianas: franjas de 8 px que entran alternadas desde los costados, tapan la
			# pantalla y se van hacia el lado contrario (entre pantallas del menú)
			var closing := t < 0.5
			var k := t * 2.0 if closing else (1.0 - t) * 2.0
			k = 1.0 - pow(1.0 - clampf(k, 0.0, 1.0), 3.0)
			var w := ceilf(W * k)
			var i := 0
			for y in range(0, int(H), 8):
				var from_left := (i % 2 == 0) == closing
				draw_rect(Rect2(0.0 if from_left else W - w, y, w, 8), Color("#181828"))
				i += 1
		"door":
			var a := t * 2.0 if t < 0.5 else (1.0 - t) * 2.0
			draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, clampf(a * 1.15, 0.0, 1.0)))
		"battle":
			var mid := float(TRANS_STYLES["battle"][1])
			if t < 0.3:
				# Tres destellos blancos
				var f := fmod(t / 0.1, 1.0)
				draw_rect(Rect2(0, 0, W, H), Color(1, 1, 1, 0.85 * (1.0 - f)))
			elif t < mid:
				# Franjas negras que entran alternadas desde la izquierda y la derecha
				var k := clampf((t - 0.3) / (mid - 0.3), 0.0, 1.0)
				var n := 12
				var band := H / float(n)
				for i in n:
					var w := ceilf(W * clampf(k * 1.25 - (i % 3) * 0.08, 0.0, 1.0))
					var x := 0.0 if i % 2 == 0 else W - w
					draw_rect(Rect2(x, i * band, w, ceilf(band)), C_INK)
			else:
				# Ya en el duelo: la pantalla negra se abre desde el centro
				var k := clampf((t - mid) / (1.0 - mid), 0.0, 1.0)
				var h := (H / 2.0) * (1.0 - k * k)
				draw_rect(Rect2(0, 0, W, h), C_INK)
				draw_rect(Rect2(0, H - h, W, h), C_INK)
		_:
			var k := t * 2.0 if t < 0.5 else (1.0 - t) * 2.0     # 0 -> 1 (cerrada) -> 0
			for i in 10:
				var band := H / 10.0
				var h := ceilf(band * clampf(k * 1.4 - i * 0.04, 0.0, 1.0))
				draw_rect(Rect2(0, i * band, W, h), C_INK)


## Entrar y salir de la Pokédex: dos paneles azules con borde dorado (como el marco del
## e-Reader) se cierran desde los costados, una línea celeste "lee" la pantalla de arriba
## abajo, y se vuelven a abrir.
func _draw_trans_dex(t: float) -> void:
	var k := t * 2.0 if t < 0.5 else (1.0 - t) * 2.0       # 0 -> 1 (cerrada) -> 0
	k = clampf(k * 1.2, 0.0, 1.0)
	k = 1.0 - (1.0 - k) * (1.0 - k)                         # frena al llegar
	var half := W / 2.0
	for side in [-1.0, 1.0]:
		var w := ceilf(half * k)
		var x := 0.0 if side < 0 else W - w
		draw_rect(Rect2(x, 0, w, H), Color("#0c1848"))
		for gy in range(8, H, 16):                            # renglones celestes, como la grilla
			draw_rect(Rect2(x, gy, w, 1), Color(0.3, 0.85, 1.0, 0.25))
		var ex := x + w - 4 if side < 0 else x               # el borde dorado del lado de adentro
		if w > 4:
			draw_rect(Rect2(ex, 0, 4, H), Color("#f8d838"))
			draw_rect(Rect2(ex + (3 if side < 0 else 0), 0, 1, H), Color("#5a3c00"))
			draw_rect(Rect2(ex + (0 if side < 0 else 3), 0, 1, H), Color("#fff8a0"))
	# Cerrada: la línea que lee la pantalla
	if k >= 0.99:
		var u := clampf((t - 0.38) / 0.24, 0.0, 1.0)
		var y := roundf(u * H)
		draw_rect(Rect2(0, y - 1, W, 3), Color(0.55, 0.95, 1.0, 0.9))
		draw_rect(Rect2(0, y - 4, W, 3), Color(0.3, 0.85, 1.0, 0.3))


# ===========================================================================
# Joystick: cruceta, A, B, Start... se traducen a las teclas
# ===========================================================================

const JOY_KEYS := {
	JOY_BUTTON_A: KEY_Z, JOY_BUTTON_B: KEY_X, JOY_BUTTON_X: KEY_C, JOY_BUTTON_Y: KEY_B,
	JOY_BUTTON_START: KEY_P, JOY_BUTTON_BACK: KEY_TAB,
	JOY_BUTTON_LEFT_SHOULDER: KEY_M, JOY_BUTTON_RIGHT_SHOULDER: KEY_D,
	JOY_BUTTON_RIGHT_STICK: KEY_R,
	JOY_BUTTON_DPAD_UP: KEY_UP, JOY_BUTTON_DPAD_DOWN: KEY_DOWN,
	JOY_BUTTON_DPAD_LEFT: KEY_LEFT, JOY_BUTTON_DPAD_RIGHT: KEY_RIGHT,
}


func _joypad(event: InputEventJoypadButton, echo := false) -> void:
	if not JOY_KEYS.has(event.button_index):
		return
	var k := InputEventKey.new()
	k.pressed = true
	k.echo = echo                 # la botonera repite la cruz si la dejás apretada
	k.keycode = JOY_KEYS[event.button_index]
	# En el título, Start también empieza (como en las consolas)
	if mode == "title" and event.button_index == JOY_BUTTON_START:
		k.keycode = KEY_Z
	_unhandled_input(k)


const PV_TIME := 0.18
var _bench_shot := {}          # ataque a la Banca que espera saber a quién le pegó (para el disparo)
