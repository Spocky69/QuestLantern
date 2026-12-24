"""Écrit Source/Places.lua : les lieux à découvrir de chaque carte de zone.

    python -I Outils\\lieux.py [version du jeu, comme 1.60.1.71619]

Sans version, la plus récente de Forever. Les tables du jeu viennent de
wago.tools (WorldMapOverlay, UiMapXMapArt, UiMap) ; les cartes sont celles de
MAP_OF_AREA, dans Source/Data.lua. À relancer quand Forever change ses cartes.

Un lieu a une image, dessinée sur la carte quand il est découvert, et un
rectangle, où le jeu répond « exploré » (GetExploredAreaIDsAtPosition). Les
rectangles ne couvrent pas toute la carte, et une quinzaine de lieux ont un
rectangle vide : on prend alors le milieu de leur image.
"""
import csv
import io
import json
import pathlib
import re
import sys
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
SITE = "https://wago.tools"
PRODUCT = "wowf"  # WoW Forever
SIZE = (1002, 668)  # taille d'une carte de zone, la même pour toutes

HEADER = """\
-- Places.lua : les lieux à découvrir de chaque carte de zone.
--
-- Fichier écrit par Outils\\lieux.py d'après les tables du jeu {build} : ne pas
-- le modifier à la main.
--
-- Places[carte] = {{ {{ gauche, droite, haut, bas, x, y }}, ... }}, en points sur
-- une carte de {width} x {height}. x et y : le coin de l'image du lieu, qui le
-- reconnaît dans C_MapExplorationInfo.GetExploredMapTextures ; absents pour un
-- lieu sans image. Les lieux au rectangle vide dans le jeu (celui-ci est alors
-- le milieu de leur image) viennent après les autres.
local _, ns = ...

ns.Places = {{
"""


def fetch(path):
    request = urllib.request.Request(SITE + path, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(request, timeout=90) as answer:
        return answer.read().decode("utf-8")


def table(name, build, extra=""):
    return list(csv.DictReader(io.StringIO(fetch(f"/db2/{name}/csv?build={build}{extra}"))))


def zone_maps():
    source = (ROOT / "Source" / "Data.lua").read_text(encoding="utf-8")
    block = re.search(r"local MAP_OF_AREA = \{(.*?)\n\}", source, re.S).group(1)
    return sorted({int(map_id) for map_id in re.findall(r"\[\d+\] = (\d+)", block)})


def place(row):
    """Le lieu, et s'il a fallu deviner son rectangle."""
    left, right, top, bottom = (int(row["HitRect" + side]) for side in ("Left", "Right", "Top", "Bottom"))
    # Kharanos a son haut et son bas inversés.
    left, right, top, bottom = min(left, right), max(left, right), min(top, bottom), max(top, bottom)
    x, y, width, height = (int(row[key]) for key in ("OffsetX", "OffsetY", "TextureWidth", "TextureHeight"))
    image = [x, y] if width and height else []
    guessed = left == right or top == bottom
    if guessed:
        if not image:
            return None, True
        left, right = x + width // 4, x + width * 3 // 4
        top, bottom = y + height // 4, y + height * 3 // 4
    return [left, right, top, bottom] + image, guessed


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    build = sys.argv[1] if len(sys.argv) > 1 else json.loads(fetch("/api/builds"))[PRODUCT][0]["version"]
    names = {int(row["ID"]): row["Name_lang"] for row in table("UiMap", build, "&locale=frFR")}
    art = {int(row["UiMapID"]): row["UiMapArtID"] for row in table("UiMapXMapArt", build) if row["PhaseID"] == "0"}
    overlays = {}
    for row in table("WorldMapOverlay", build):
        overlays.setdefault(row["UiMapArtID"], []).append(row)

    lines, total, guesses = [], 0, 0
    for map_id in zone_maps():
        found = [place(row) for row in overlays.get(art.get(map_id), [])]
        found = sorted((item for item in found if item[0]), key=lambda item: (item[1], item[0]))
        if not found:
            continue  # une capitale : pas de brouillard
        corners = [tuple(item[0][4:]) for item in found if len(item[0]) > 4]
        if len(corners) != len(set(corners)):
            sys.exit(f"Carte {map_id} : deux images au même coin, on ne saurait plus les distinguer.")
        lines.append(f"    [{map_id}] = {{ -- {names[map_id]}")
        lines += ["        { " + ", ".join(map(str, item[0])) + " }," for item in found]
        lines.append("    },")
        total += len(found)
        guesses += sum(item[1] for item in found)
    out = ROOT / "Source" / "Places.lua"
    text = HEADER.format(build=build, width=SIZE[0], height=SIZE[1]) + "\n".join(lines) + "\n}\n"
    out.write_text(text, encoding="utf-8", newline="\n")
    print(f"{out} : {total} lieux ({guesses} au rectangle deviné), tables {build}")


if __name__ == "__main__":
    main()
