#!/usr/bin/env python3
"""Arma la versión para itch.io a partir de la versión web publicada (la carpeta de gh-pages).

itch.io admite como mucho 1.000 archivos (y 500 MB, 200 MB por archivo), y la versión web
tiene miles de sprites sueltos. Acá se empaquetan:
  - pmd/<especie>/*      -> pmdz/<especie>.zip (sin las animaciones que el juego no usa)
  - sprites/<set>-N.png  -> spritesz/<set>.zip (achicados a un lado máximo de --lado px)
y se escribe bundles.json, que el juego lee para saber que tiene que pedir paquetes
(scenes/pmd_web.gd y scenes/sprites_web.gd). Los originales no se tocan.

Uso: python3 tools/armar_itch.py <carpeta gh-pages> <salida> [--lado 160] [--zip juego.zip]
"""
import argparse, io, json, os, re, shutil, zipfile
from PIL import Image

# Animaciones que usa la mini pelea (scenes/mini_battle.gd y data/ataques_pmd.json)
USADAS_FIJAS = {"Idle", "Hurt", "Hop", "Sleep", "Shoot", "SpAttack", "Charge", "Sing", "Gas", "Emit",
                "Strike", "MultiStrike", "Slam", "Attack", "Swing", "Double"}
SUELTOS = ["index.html", "index.js", "index.wasm", "index.audio.worklet.js", "index.png", "index.icon.png",
           "index.apple-touch-icon.png"]


def usadas(repo):
    nombres = set(USADAS_FIJAS)
    def walk(x):
        if isinstance(x, dict):
            for k, v in x.items():
                if k in ("anims", "distancia", "golpe", "estado") and isinstance(v, list):
                    nombres.update(map(str, v))
                else:
                    walk(v)
        elif isinstance(x, list):
            for v in x:
                walk(v)
    walk(json.load(open(os.path.join(repo, "data/ataques_pmd.json"))))
    return nombres


def paquete_de(nombre):
    """El paquete de un sprite de carta: el set ('ex1-23.png' -> 'ex1'); las Energías juntas."""
    base = nombre[:-4]
    if "-" in base and re.match(r"^[a-z0-9]+-\w+$", base):
        return base.split("-")[0]
    return "otros"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("pages")
    ap.add_argument("salida")
    ap.add_argument("--lado", type=int, default=160)
    ap.add_argument("--zip", default="")
    ap.add_argument("--repo", default=os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    a = ap.parse_args()
    if os.path.exists(a.salida):
        shutil.rmtree(a.salida)
    os.makedirs(a.salida)
    # El juego: lo de siempre (el .pck que nombra index.html)
    html = open(os.path.join(a.pages, "index.html")).read()
    pck = re.search(r'"mainPack":"([^"]+)"', html).group(1)
    for f in SUELTOS + [pck]:
        p = os.path.join(a.pages, f)
        if os.path.exists(p):
            shutil.copy2(p, os.path.join(a.salida, f))
    # La pantalla de carga (carga/: logo, Torchic, letra) y otras carpetas chicas de la página
    for extra in ["carga"]:
        p = os.path.join(a.pages, extra)
        if os.path.isdir(p):
            shutil.copytree(p, os.path.join(a.salida, extra))
    # Sin el código de acceso de la página: en itch.io la puerta la pone la página del juego
    # (borrador, o "Restricted" con contraseña)
    gate = "unlocked().then((ok) => (ok ? bootGame() : askCode()));"
    if gate in html:
        html = html.replace(gate, "bootGame();")
        open(os.path.join(a.salida, "index.html"), "w").write(html)
    else:
        print("¡OJO! no encontré el código de acceso en index.html; quedó como está")
    # Mystery Dungeon: un .zip por especie
    need_fijas = usadas(a.repo)
    os.makedirs(os.path.join(a.salida, "pmdz"))
    n_pmd = 0
    for sp in sorted(os.listdir(os.path.join(a.pages, "pmd"))):
        d = os.path.join(a.pages, "pmd", sp)
        if not os.path.isdir(d):
            continue
        xml = open(os.path.join(d, "AnimData.xml")).read() if os.path.exists(os.path.join(d, "AnimData.xml")) else ""
        copias = dict(re.findall(r"<Name>(\w+)</Name>\s*<Index>\d+</Index>\s*<CopyOf>(\w+)</CopyOf>", xml))
        need = need_fijas | {copias[n] for n in need_fijas if n in copias}
        with zipfile.ZipFile(os.path.join(a.salida, "pmdz", sp + ".zip"), "w", zipfile.ZIP_STORED) as z:
            for f in sorted(os.listdir(d)):
                m = re.match(r"(\w+)-(Anim|Shadow|Offsets)\.png$", f)
                if m and m.group(1) not in need:
                    continue
                z.write(os.path.join(d, f), f)
        n_pmd += 1
    # Sprites de cartas: un .zip por set, achicados
    grupos = {}
    for f in sorted(os.listdir(os.path.join(a.pages, "sprites"))):
        if f.lower().endswith(".png"):
            grupos.setdefault(paquete_de(f), []).append(f)
    os.makedirs(os.path.join(a.salida, "spritesz"))
    for g, files in grupos.items():
        with zipfile.ZipFile(os.path.join(a.salida, "spritesz", g + ".zip"), "w", zipfile.ZIP_STORED) as z:
            for f in files:
                im = Image.open(os.path.join(a.pages, "sprites", f))
                if max(im.size) > a.lado:
                    s = a.lado / max(im.size)
                    im = im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)
                buf = io.BytesIO()
                im.save(buf, "PNG", optimize=True)
                z.writestr(f, buf.getvalue())
    json.dump({"pmd": True, "sprites": grupos}, open(os.path.join(a.salida, "bundles.json"), "w"))
    # Resumen
    n = sum(len(fs) for _, _, fs in os.walk(a.salida))
    tam = sum(os.path.getsize(os.path.join(r, f)) for r, _, fs in os.walk(a.salida) for f in fs)
    print("archivos: %d · %.0f MB · especies %d · paquetes de sprites %d" % (n, tam / 1e6, n_pmd, len(grupos)))
    if n > 1000 or tam > 500e6:
        print("¡OJO! pasa los límites de itch.io (1.000 archivos, 500 MB)")
    if a.zip:
        with zipfile.ZipFile(a.zip, "w", zipfile.ZIP_STORED) as z:
            for r, _, fs in os.walk(a.salida):
                for f in fs:
                    p = os.path.join(r, f)
                    z.write(p, os.path.relpath(p, a.salida))
        print("zip:", a.zip, "%.0f MB" % (os.path.getsize(a.zip) / 1e6))


if __name__ == "__main__":
    main()
