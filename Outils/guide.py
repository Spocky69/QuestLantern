"""Le guide de publication CurseForge, complet : tous les textes à coller, le
logo et le zip.

    python -I Outils/guide.py

Écrit curseforge/PUBLIER.html (un bouton Copier par champ) et
curseforge/PUBLIER.md (le même contenu, à lire), depuis summary.txt,
description.md, logo.png, screenshots/, CHANGELOG.md et la version du toc. À relancer après
chaque changement de ces fichiers, et après Outils/paquet.py.
"""
import base64
import html
import json
import pathlib
import re
import sys

sys.stdout.reconfigure(encoding="utf-8")
ROOT = pathlib.Path(__file__).resolve().parent.parent
CF = ROOT / "curseforge"


def read(path):
    return path.read_text(encoding="utf-8").replace("\r\n", "\n").strip()


VERSION = re.search(r"^## Version: *(\S+)", read(ROOT / "Source" / "QuestLantern.toc"), re.M).group(1)
ZIP = ROOT / "Publication" / f"QuestLantern-{VERSION}.zip"


def changelog():
    sections = re.split(r"(?m)^(?=## )", read(ROOT / "CHANGELOG.md"))
    return next(s for s in sections if s.startswith("## " + VERSION)).strip()


# Captures de curseforge/screenshots : fichier, titre, légende (jeu en
# français : légendes en français).
IMAGES = [
    ("01-monde.png", "Vos quêtes en cours, jusqu'à la carte du monde",
     "Le jeu ne les montre que sur la carte de la zone. Quest Lantern les montre aussi sur le monde et les continents, avec les icônes du jeu."),
    ("02-continent.png", "Un continent d'un coup d'œil",
     "Les quêtes proches n'ont qu'une icône, avec leur nombre."),
    ("03-quetes-a-prendre.png", "Les quêtes à prendre",
     "Au survol : le donneur, le niveau de chaque quête, et son donjon s'il y en a un."),
    ("04-donjons.png", "Les quêtes de donjon et de raid",
     "Les suites de chaque donjon, avec l'étape où vous en êtes. Un clic montre où elle commence."),
    ("05-menu.png", "Choisissez ce que montre la carte",
     "Coché veut dire affiché. Le menu s'ouvre avec le bouton rond de la carte ou /ql."),
]

REPO = "https://github.com/Spocky69/QuestLantern"

# Étapes : (titre, [champ]). Un champ : (nom, consigne, texte à copier ou None, spécial).
STEPS = [
    ("1. Créer le projet", [
        ("Ouvrir CurseForge", "Connecte-toi, puis crée un projet World of Warcraft de type Addon.", None, "site"),
        ("Name", "Nom du projet.", "Quest Lantern", None),
        ("Summary", "Résumé, une phrase en anglais.", read(CF / "summary.txt"), None),
        ("Description", "Éditeur réglé sur Markdown. Anglais puis français.", read(CF / "description.md"), None),
        ("Logo", "Image du projet, 400 x 400.", str(CF / "logo.png"), "logo"),
        ("Catégories", "Principale : Quests & Leveling. En plus : Map & Minimap.", None, None),
        ("Licence", "À choisir dans la liste.", "All Rights Reserved", None),
        ("Source", "Adresse du code, dans les liens du projet.", REPO, "link"),
        ("Issues", "Adresse pour signaler un problème, dans les liens du projet.", REPO + "/issues", "link"),
    ]),
    ("2. Envoyer le fichier", [
        ("Fichier", "Colle ce chemin dans la fenêtre de choix de fichier.", str(ZIP), "zip"),
        ("Display name", "Nom affiché du fichier.", f"Quest Lantern {VERSION}", None),
        ("Release type", "Release.", None, None),
        ("Version du jeu", "World of Warcraft Forever, 1.60.1.", None, None),
        ("Changelog", "Réglé sur Markdown.", changelog(), None),
        ("Relations", "Cherche QuestieDB et choisis « Optional Dependency ».", "QuestieDB", None),
    ]),
    ("3. Ajouter les images", [
        field for number, (name, title, text) in enumerate(IMAGES, 1) for field in (
            (f"Image {number}", "Colle ce chemin dans la fenêtre de choix de fichier.", str(CF / "screenshots" / name), "image"),
            (f"Image {number} : titre", "Champ « Title » de l'image.", title, None),
            (f"Image {number} : légende", "Champ « Description » de l'image.", text, None))
    ]),
    ("4. Après la création", [
        ("Numéro du projet", "Affiché sur la page du projet (Project ID). Donne-le à Claude : il l'ajoute à l'addon.", None, None),
    ]),
    ("5. Envoi automatique des versions suivantes (à régler une fois)", [
        ("Jeton CurseForge", "Crée un jeton d'API sur cette page. Ne l'envoie à personne, Claude compris.",
         "https://authors.curseforge.com/#/settings/api-tokens", "link"),
        ("Secret GitHub", "Sur cette page : le nom ci-dessous, et le jeton dans « Secret ».",
         REPO + "/settings/secrets/actions/new", "link"),
        ("Nom du secret", "Dans le champ « Name ».", "CF_API_KEY", None),
        ("Automatic Packaging", "Dans les réglages du projet CurseForge : le laisser coupé, sinon chaque version part en double.", None, None),
        ("Ensuite", "Pour chaque version : nouveau numéro dans le toc et CHANGELOG.md, commit, puis un tag du même numéro. "
         "GitHub teste, fait le zip et l'envoie. Les notes et QuestieDB sont remplis tout seuls.", None, None),
    ]),
]
SITE = "https://authors.curseforge.com/"


def as_markdown():
    out = [f"# Quest Lantern {VERSION} : publier sur CurseForge", "",
           "Fait par `python -I Outils/guide.py`, ne pas modifier à la main. "
           "[PUBLIER.html](PUBLIER.html) a le même contenu, avec un bouton « Copier » par champ.", ""]
    for title, fields in STEPS:
        out += [f"## {title}", ""]
        for name, hint, text, special in fields:
            out += [f"### {name}", "", hint, ""]
            if special == "site":
                out += [SITE, ""]
            if special == "link":
                out += [f"[Ouvrir]({text})", ""]
            if special == "image":
                name = pathlib.Path(text).name
                out += [f"![{name}](screenshots/{name})", ""]
            if special == "logo":
                out += ["![Logo](logo.png)", "", "[Ouvrir logo.png](logo.png)", ""]
            if special == "zip":
                out += [f"[Ouvrir le zip](../Publication/{ZIP.name})", ""]
            if text:
                out += ["````text", text, "````", ""]
    return "\n".join(out)


STYLE = """
  body { margin: 0 auto; max-width: 900px; padding: 24px; background: #120c08; color: #e8e1d6; font: 15px/1.45 "Segoe UI", sans-serif; }
  h1 { color: #ffd100; font-size: 22px; margin: 0 0 4px; }
  h2 { color: #ffd100; font-size: 18px; margin: 28px 0 10px; }
  .lead, .hint { color: #b8ac9c; margin: 0; }
  section { background: #1e1610; border: 1px solid #3b2d20; border-radius: 6px; margin: 0 0 10px; padding: 12px 14px; }
  header { display: flex; align-items: center; justify-content: space-between; gap: 16px; }
  h3 { font-size: 15px; margin: 0; }
  .hint { font-size: 13px; }
  a { color: #ffd100; }
  button { background: #3a2a18; color: #ffd100; border: 1px solid #ffd100; border-radius: 4px; padding: 6px 16px;
           font: 600 14px "Segoe UI", sans-serif; cursor: pointer; min-width: 100px; flex: none; }
  button:hover { background: #4d381f; }
  button.done { color: #40ff40; border-color: #40ff40; }
  pre { white-space: pre-wrap; overflow-wrap: anywhere; margin: 10px 0 0; max-height: 240px; overflow: auto; background: #0d0906;
        padding: 8px 10px; border-radius: 4px; color: #cfc6b8; font: 13px/1.4 Consolas, monospace; }
  img { display: block; width: 160px; height: 160px; margin: 10px 0 6px; }
  img.shot { width: 100%; height: auto; }
"""

SCRIPT = """
async function copyText(text) {
  try {
    await navigator.clipboard.writeText(text);
    return true;
  } catch (error) {
    const area = document.createElement("textarea");
    area.value = text;
    document.body.appendChild(area);
    area.select();
    const ok = document.execCommand("copy");
    area.remove();
    return ok;
  }
}
for (const button of document.querySelectorAll("button[data-key]")) {
  button.addEventListener("click", async () => {
    const ok = await copyText(TEXTS[button.dataset.key]);
    button.textContent = ok ? "Copié !" : "Échec";
    button.classList.toggle("done", ok);
    setTimeout(() => { button.textContent = "Copier"; button.classList.remove("done"); }, 1500);
  });
}
"""


def as_html():
    texts, body = [], []
    logo = "data:image/png;base64," + base64.b64encode((CF / "logo.png").read_bytes()).decode()
    for title, fields in STEPS:
        body.append(f"<h2>{html.escape(title)}</h2>")
        for name, hint, text, special in fields:
            button = ""
            if text:
                button = f'<button data-key="{len(texts)}">Copier</button>'
                texts.append(text)
            more = ""
            if special == "site":
                more = f'<p><a href="{SITE}" target="_blank" rel="noopener">{SITE}</a></p>'
            if special == "link":
                more = f'<p><a href="{text}" target="_blank" rel="noopener">Ouvrir</a></p>'
            if special == "image":
                name = pathlib.Path(text).name
                more = f'<a href="screenshots/{name}"><img class="shot" src="screenshots/{name}" alt="{name}"></a>'
            if special == "logo":
                more = f'<img src="{logo}" alt="Logo de Quest Lantern"><a href="{logo}" download="QuestLantern-logo.png">Télécharger le logo</a>'
            if special == "zip":
                more = f'<p><a href="../Publication/{ZIP.name}">{ZIP.name}</a></p>'
            pre = f"<pre>{html.escape(text)}</pre>" if text else ""
            body.append(f'<section><header><div><h3>{html.escape(name)}</h3><p class="hint">{html.escape(hint)}</p></div>{button}</header>{more}{pre}</section>')
    data = json.dumps(texts, ensure_ascii=False).replace("</", "<\\/")
    return f"""<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width">
<title>Quest Lantern : publier sur CurseForge</title>
<style>{STYLE}</style>
</head>
<body>
<h1>Quest Lantern {VERSION} : publier sur CurseForge</h1>
<p class="lead">Suis les étapes dans l'ordre. Chaque bouton copie le texte à coller dans le champ du même nom.</p>
{chr(10).join(body)}
<script>const TEXTS = {data};{SCRIPT}</script>
</body>
</html>
"""


if not ZIP.exists():
    sys.exit(f"Zip absent : {ZIP}. Lancer d'abord Outils/paquet.py.")
for name, text in (("PUBLIER.md", as_markdown()), ("PUBLIER.html", as_html())):
    (CF / name).write_text(text, encoding="utf-8", newline="\n")
    print("Écrit", CF / name)
