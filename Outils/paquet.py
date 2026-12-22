"""Fabrique le zip de Quest Lantern pour CurseForge.

    python -I Outils/paquet.py

Écrit Publication/QuestLantern-<version>.zip : un seul dossier QuestLantern à
la racine, avec le toc, les fichiers qu'il charge et l'icône. Refuse un toc mal
encodé, un fichier manquant ou oublié, et une version absente du CHANGELOG.
"""
import os
import re
import sys
import zipfile

sys.stdout.reconfigure(encoding="utf-8")
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE = os.path.join(ROOT, "Source")
NAME = "QuestLantern"
NOT_LOADED = {NAME + ".toc", "Icon.tga"}  # dans le zip, sans être chargés par le toc
LEFT_OUT = {"install.cmd"}


def read(path):
    with open(path, "rb") as f:
        return f.read()


def main():
    errors = []
    raw = read(os.path.join(SOURCE, NAME + ".toc"))
    if raw.startswith(b"\xef\xbb\xbf"):
        errors.append("toc avec un BOM")
    toc = raw.decode("utf-8")
    if "Ã" in toc:
        errors.append("toc encodé deux fois")
    fields = dict(re.findall(r"^## ([^:\r\n]+): *(.*?)\r?$", toc, re.M))
    loaded = [line.strip() for line in toc.splitlines() if line.strip() and not line.startswith("#")]
    version = fields.get("Version", "")
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        errors.append("version illisible : %r" % version)
    changelog = read(os.path.join(ROOT, "CHANGELOG.md")).decode("utf-8")
    if not re.search(r"^## %s\b" % re.escape(version), changelog, re.M):
        errors.append("version %s absente de CHANGELOG.md" % version)

    present = set(os.listdir(SOURCE)) - LEFT_OUT
    wanted = set(loaded) | NOT_LOADED
    errors += ["fichier manquant : " + name for name in sorted(wanted - present)]
    errors += ["fichier hors du toc : " + name for name in sorted(present - wanted)]
    if errors:
        print("Paquet refusé :\n  " + "\n  ".join(errors))
        return 1

    out_dir = os.path.join(ROOT, "Publication")
    os.makedirs(out_dir, exist_ok=True)
    out = os.path.join(out_dir, "%s-%s.zip" % (NAME, version))
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        for name in sorted(wanted):
            z.write(os.path.join(SOURCE, name), NAME + "/" + name)
    print("Écrit", out)
    print("Interface %s, %d fichiers, %d Ko" % (fields.get("Interface"), len(wanted), os.path.getsize(out) // 1024))
    return 0


sys.exit(main())
