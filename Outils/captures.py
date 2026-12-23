"""Les images de la page CurseForge, avec leur phrase d'accroche.

Même présentation que Forever Auction (titre doré, une ligne d'explication,
fond brun) : c'est son script qui compose, wow_companion_flutter/tool/
curseforge_shot.py. Les captures brutes sont dans curseforge/captures (hors de
git : des noms de joueurs s'y lisent), les phrases dans guide.py (IMAGES).

Usage : python -I Outils/captures.py, puis python -I Outils/guide.py
"""

import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "Outils"))
from guide import IMAGES  # noqa: E402

SHOT = ROOT.parent / "wow_companion_flutter" / "tool" / "curseforge_shot.py"

# Les zones gardées de chaque capture (gauche, haut, droite, bas[, rayon]) :
# les fenêtres et l'infobulle, sans le décor autour.
KEEP = {
    "01-monde.png": ["0,5,1238,644"],
    "02-continent.png": ["2,0,1241,637"],
    "03-quetes-a-prendre.png": ["0,0,1236,638"],
    "04-donjons.png": ["9,10,1251,649", "1254,9,1731,649", "1264,650,1345,689,3", "1353,650,1435,682,3", "1699,77,2072,230,4"],
    "05-menu.png": ["6,8,1246,646", "1124,246,1418,343,4"],
}


def main():
    for name, title, text in IMAGES:
        command = [sys.executable, "-I", str(SHOT), str(ROOT / "curseforge" / "captures" / name),
                   str(ROOT / "curseforge" / "screenshots" / name), "--title", title, "--text", text]
        for keep in KEEP[name]:
            command += ["--keep", keep]
        subprocess.run(command, check=True)


if __name__ == "__main__":
    main()
