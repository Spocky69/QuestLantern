# Quest Lantern 1.2.1 : publier sur CurseForge

Fait par `python -I Outils/guide.py`, ne pas modifier à la main. [PUBLIER.html](PUBLIER.html) a le même contenu, avec un bouton « Copier » par champ.

## 1. Créer le projet

### Ouvrir CurseForge

Connecte-toi, puis crée un projet World of Warcraft de type Addon.

https://authors.curseforge.com/

### Name

Nom du projet.

````text
Quest Lantern
````

### Summary

Résumé, une phrase en anglais.

````text
Your quests on every map, the quests you can pick up, and dungeon quests, with the game's own icons. Nothing more.
````

### Description

Éditeur réglé sur Markdown. Anglais puis français.

````text
## English

**The quests of the game's own map, at every zoom level, and nothing more.** Quest Lantern is a discreet quest addon for World of Warcraft Forever. It uses the game's own icons and stays on the world map and in item tooltips: no tracker, no minimap icons, no automation, no chat messages.

### Your current quests, everywhere
- The game shows your quests on the zone map. Quest Lantern also shows them on the continent and world maps.
- Icons that would overlap are merged into one, with the number of quests.

### The quests you can pick up
- On the zone map, a "!" where a quest is waiting for your character: your race, class, level, professions, reputation and finished quests are taken into account.
- Yellow: useful. Gray: low level. Red: level too high for now. Blue: repeatable. A small swirl marks a dungeon quest.
- Click a "!" to set the game's map pin on it.
- The tooltip says when the quest giver is on the move, such as a caravan or a messenger: the "!" only marks one point of their route.
- Optional: show them on the continent and world maps too. There, a click opens the zone map.

### Dungeon and raid quests
- A panel next to the map lists the dungeons and raids with their suggested levels and their quest chains.
- Each line shows the step you are on, or the one to pick up, and tells you what is missing when you cannot take it yet.
- Click a quest to see where it starts. Tick it to keep it on your maps.

### What a quest item is for
- The tooltip of a quest item tells which quest it is for: your progress if the quest is in your log, or whether you have yet to pick it up.
- When all its known quests are done, the tooltip says that no quest needs it anymore.
- Everyday items that a quest happens to ask for (cloth, pearls, potions...) keep their normal tooltip.

### Options
The round lantern button on the map, or `/ql`, opens the menu. Ticked means shown: current quests, available quests, available quests on all maps, low-level quests, high-level quests, cloth donations, PvP quests, quests in undiscovered areas, quests in item tooltips. The same options are in Esc > Options > AddOns.

### QuestieDB
Quest Lantern needs the **QuestieDB** addon, which holds the quest data: the game does not load Quest Lantern without it. The CurseForge app installs it for you. You do not need Questie itself.

### Good to know
- The game does not say which wing of a dungeon a quest belongs to. Quest Lantern works it out from the level of the quest's targets, so a quest may sit in the wrong wing.
- Seasonal event quests and daily quests are not shown on the maps.
- Some quest items have no known quest in QuestieDB: their tooltip stays as it is.
- Languages: English and French.

---

## Français

**Les quêtes de la carte du jeu, à tous les niveaux de zoom, et rien de plus.** Quest Lantern est un addon de quêtes discret pour World of Warcraft Forever. Il utilise les icônes du jeu et reste sur la carte du monde et dans l'infobulle des objets : pas de suivi à l'écran, rien sur la mini-carte, pas d'automatisation, pas de messages.

### Vos quêtes en cours, partout
- Le jeu montre vos quêtes sur la carte de la zone. Quest Lantern les montre aussi sur les cartes des continents et du monde.
- Les icônes qui se chevaucheraient n'en font qu'une, avec le nombre de quêtes.

### Les quêtes à prendre
- Sur la carte de la zone, un « ! » là où une quête attend votre personnage : race, classe, niveau, métiers, réputation et quêtes déjà faites sont pris en compte.
- Jaune : utile. Gris : bas niveau. Rouge : niveau trop haut pour l'instant. Bleu : répétable. Un petit tourbillon marque une quête de donjon.
- Un clic sur un « ! » y pose le repère du jeu.
- L'infobulle dit quand le donneur se déplace, comme une caravane ou un messager : le « ! » n'est alors qu'un point de son trajet.
- En option : les montrer aussi sur les cartes des continents et du monde. Un clic y ouvre la carte de la zone.

### Les quêtes de donjon et de raid
- Un volet à côté de la carte liste les donjons et les raids, avec leurs niveaux conseillés et leurs suites de quêtes.
- Chaque ligne montre l'étape où vous en êtes, ou celle à prendre, et dit ce qui manque quand elle n'est pas encore possible.
- Un clic sur une quête montre où elle commence. Une coche la garde sur vos cartes.

### À quoi sert un objet de quête
- L'infobulle d'un objet de quête dit à quelle quête il sert : votre avancement si la quête est dans votre journal, ou si elle reste à prendre.
- Quand toutes ses quêtes connues sont faites, l'infobulle dit qu'il ne sert plus à aucune quête.
- Les objets courants qu'une quête réclame aussi (étoffes, perles, potions…) gardent leur infobulle normale.

### Options
Le bouton rond à la lanterne sur la carte, ou `/ql`, ouvre le menu. Coché veut dire affiché : quêtes en cours, disponibles, disponibles sur toutes les cartes, bas niveau, haut niveau, dons d'étoffe, JcJ, en zones non découvertes, quêtes dans l'infobulle des objets. Les mêmes options sont dans Échap > Options > AddOns.

### QuestieDB
Quest Lantern demande l'addon **QuestieDB**, qui contient les données des quêtes : sans lui, le jeu ne charge pas Quest Lantern. L'application CurseForge l'installe pour vous. Questie lui-même n'est pas nécessaire.

### Bon à savoir
- Le jeu ne dit pas à quelle aile d'un donjon appartient une quête. Quest Lantern le déduit du niveau des cibles : une quête peut donc être rangée dans la mauvaise aile.
- Les quêtes des événements saisonniers et les quêtes journalières ne sont pas montrées sur les cartes.
- Certains objets de quête n'ont aucune quête connue dans QuestieDB : leur infobulle ne change pas.
- Langues : anglais et français.
````

### Logo

Image du projet, 400 x 400.

![Logo](logo.png)

[Ouvrir logo.png](logo.png)

````text
E:\Wow\QuestLantern\curseforge\logo.png
````

### Catégories

Principale : Quests & Leveling. En plus : Map & Minimap.

### Licence

À choisir dans la liste.

````text
All Rights Reserved
````

### Source

Adresse du code, dans les liens du projet.

[Ouvrir](https://github.com/Spocky69/QuestLantern)

````text
https://github.com/Spocky69/QuestLantern
````

### Issues

Adresse pour signaler un problème, dans les liens du projet.

[Ouvrir](https://github.com/Spocky69/QuestLantern/issues)

````text
https://github.com/Spocky69/QuestLantern/issues
````

## 2. Envoyer le fichier

### Fichier

Colle ce chemin dans la fenêtre de choix de fichier.

[Ouvrir le zip](../Publication/QuestLantern-1.2.1.zip)

````text
E:\Wow\QuestLantern\Publication\QuestLantern-1.2.1.zip
````

### Display name

Nom affiché du fichier.

````text
Quest Lantern 1.2.1
````

### Release type

Release.

### Version du jeu

World of Warcraft Forever, 1.60.1.

### Changelog

Réglé sur Markdown.

````text
## 1.2.1

- Item tooltips now show quests for quest items only. Everyday items that a quest happens to ask for (cloth, pearls, potions, gear...) keep their normal tooltip.
````

### Relations

Cherche QuestieDB et choisis « Required Dependency ».

````text
QuestieDB
````

## 3. Ajouter les images

### Image 1

Colle ce chemin dans la fenêtre de choix de fichier.

![01-monde.png](screenshots/01-monde.png)

````text
E:\Wow\QuestLantern\curseforge\screenshots\01-monde.png
````

### Image 1 : titre

Champ « Title » de l'image.

````text
Vos quêtes en cours, jusqu'à la carte du monde
````

### Image 1 : légende

Champ « Description » de l'image.

````text
Le jeu ne les montre que sur la carte de la zone. Quest Lantern les montre aussi sur le monde et les continents, avec les icônes du jeu.
````

### Image 2

Colle ce chemin dans la fenêtre de choix de fichier.

![02-continent.png](screenshots/02-continent.png)

````text
E:\Wow\QuestLantern\curseforge\screenshots\02-continent.png
````

### Image 2 : titre

Champ « Title » de l'image.

````text
Un continent d'un coup d'œil
````

### Image 2 : légende

Champ « Description » de l'image.

````text
Les quêtes proches n'ont qu'une icône, avec leur nombre.
````

### Image 3

Colle ce chemin dans la fenêtre de choix de fichier.

![03-quetes-a-prendre.png](screenshots/03-quetes-a-prendre.png)

````text
E:\Wow\QuestLantern\curseforge\screenshots\03-quetes-a-prendre.png
````

### Image 3 : titre

Champ « Title » de l'image.

````text
Les quêtes à prendre
````

### Image 3 : légende

Champ « Description » de l'image.

````text
Au survol : le donneur, le niveau de chaque quête, et son donjon s'il y en a un.
````

### Image 4

Colle ce chemin dans la fenêtre de choix de fichier.

![04-donjons.png](screenshots/04-donjons.png)

````text
E:\Wow\QuestLantern\curseforge\screenshots\04-donjons.png
````

### Image 4 : titre

Champ « Title » de l'image.

````text
Les quêtes de donjon et de raid
````

### Image 4 : légende

Champ « Description » de l'image.

````text
Les suites de chaque donjon, avec l'étape où vous en êtes. Un clic montre sur la carte où la prendre.
````

### Image 5

Colle ce chemin dans la fenêtre de choix de fichier.

![05-menu.png](screenshots/05-menu.png)

````text
E:\Wow\QuestLantern\curseforge\screenshots\05-menu.png
````

### Image 5 : titre

Champ « Title » de l'image.

````text
Choisissez ce que montre la carte
````

### Image 5 : légende

Champ « Description » de l'image.

````text
Coché veut dire affiché. Le menu s'ouvre avec le bouton rond de la carte ou /ql.
````

## 4. Après la création

### Numéro du projet

Déjà dans l'addon (X-Curse-Project-ID du toc).

````text
1895557
````

## 5. Envoi automatique des versions suivantes (à régler une fois)

### Jeton CurseForge

Crée un jeton d'API sur cette page. Ne l'envoie à personne, Claude compris.

[Ouvrir](https://authors.curseforge.com/#/settings/api-tokens)

````text
https://authors.curseforge.com/#/settings/api-tokens
````

### Secret GitHub

Sur cette page : le nom ci-dessous, et le jeton dans « Secret ».

[Ouvrir](https://github.com/Spocky69/QuestLantern/settings/secrets/actions/new)

````text
https://github.com/Spocky69/QuestLantern/settings/secrets/actions/new
````

### Nom du secret

Dans le champ « Name ».

````text
CF_API_KEY
````

### Automatic Packaging

Dans les réglages du projet CurseForge : le laisser coupé, sinon chaque version part en double.

### Ensuite

Pour chaque version : nouveau numéro dans le toc et CHANGELOG.md, commit, puis un tag du même numéro. GitHub teste, fait le zip et l'envoie. Les notes et QuestieDB sont remplis tout seuls.
