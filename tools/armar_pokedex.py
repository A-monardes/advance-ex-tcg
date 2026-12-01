"""Arma data/pokedex.json: una entrada por especie que tiene cartas en el juego.

Datos de PokeAPI (CSV de github.com/PokeAPI/pokeapi, data/v2/csv): número, nombre,
categoría, altura, peso y de quién evoluciona. El tipo es el de las cartas (el más común
entre las que no son δ). Uso: python tools/armar_pokedex.py <carpeta con los CSV>
"""
import csv, json, sys, os, re
from collections import Counter

CSV = sys.argv[1] if len(sys.argv) > 1 else "/tmp/pokeapi"
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def leer(n):
    with open(os.path.join(CSV, n), encoding="utf-8") as f:
        return list(csv.DictReader(f))

especies = {int(r["id"]): r for r in leer("pokemon_species.csv") if int(r["id"]) <= 493}
nombres, categorias = {}, {}
for r in leer("pokemon_species_names.csv"):
    if r["local_language_id"] == "9" and int(r["pokemon_species_id"]) in especies:
        nombres[int(r["pokemon_species_id"])] = r["name"]
        categorias[int(r["pokemon_species_id"])] = r["genus"].replace(" Pokémon", "")
medidas = {}
for r in leer("pokemon.csv"):
    if r["is_default"] == "1" and int(r["species_id"]) in especies:
        medidas[int(r["species_id"])] = (int(r["height"]), int(r["weight"]))

# Igual que BattleScene.species(): el nombre de la carta -> la clave de la especie
def clave(nombre):
    n = nombre
    for pre in ["Team Aqua's ", "Team Magma's ", "Rocket's ", "Holon's "]:
        if n.startswith(pre):
            n = n[len(pre):]
    n = n.replace("δ", "").replace("  ", " ").strip()
    n = n.removesuffix(" ★")
    if n.startswith("Dark "):
        n = n[5:]
    n = n.removesuffix(" ex").removesuffix(" LV.X")
    if n.startswith("Unown ["):
        n = "Unown"
    n = n.lower().replace("♀", "_f").replace("♂", "_m")
    for ch in [".", "'", "’", ":"]:
        n = n.replace(ch, "")
    n = re.sub("_+", "_", n.replace(" ", "_").replace("-", "_"))
    return FORMAS.get(n, n)

# Formas que son la misma especie
FORMAS = {"rain_castform": "castform", "snow_cloud_castform": "castform", "sunny_castform": "castform",
          "pichu_bros": "pichu"}

por_clave = {r["identifier"].replace("-", "_"): i for i, r in especies.items()}
cartas = json.load(open(os.path.join(RAIZ, "data/cards_adv.json"), encoding="utf-8"))
tipos = {}
for c in cartas:
    if c.get("supertype") != "Pokémon":
        continue
    i = por_clave.get(clave(c["name"]))
    if i is None:
        continue
    t = tipos.setdefault(i, Counter())
    delta = "δ" in c["name"]
    for ty in c.get("types", []):
        t[ty] += 1 if delta else 100     # las δ solo cuentan si no hay otra
pmd_dir = os.path.join(RAIZ, "mundo/propios/pmd")
pmd = {re.sub("_+", "_", n): n for n in os.listdir(pmd_dir)} if os.path.isdir(pmd_dir) else {}
out = {}
for i in sorted(tipos):
    sp = especies[i]
    prev = int(sp["evolves_from_species_id"]) if sp["evolves_from_species_id"] else 0
    ht, wt = medidas[i]
    out["%03d" % i] = {
        "name": nombres[i], "key": sp["identifier"].replace("-", "_"), "cat": categorias[i],
        "ht": ht, "wt": wt, "type": tipos[i].most_common(1)[0][0],
        "from": "%03d" % prev if prev in tipos else "",
        "pmd": pmd.get(sp["identifier"].replace("-", "_"), ""),
    }
with open(os.path.join(RAIZ, "data/pokedex.json"), "w", encoding="utf-8") as f:
    json.dump(out, f, ensure_ascii=False, indent=1)
print(len(out), "especies")
