# Quest Lantern : publier sur CurseForge

## Créer le projet

- **Name** : Quest Lantern
- **Summary** : `summary.txt`
- **Description** : tout `description.md`, éditeur réglé sur Markdown
- **Logo** : `logo.png`
- **Catégories** : Quests & Leveling (principale), Map & Minimap
- **Licence** : All Rights Reserved (choix du 22/12)
- **Images** : `screenshots/`, la légende dans la langue du jeu de la capture

## Envoyer le fichier

- **Fichier** : `Publication/QuestLantern-<version>.zip`, fait par `python -I Outils/paquet.py`
- **Version du jeu** : saveur Forever, 1.60.1
- **Type** : Release
- **Changelog** : la section de la version dans `CHANGELOG.md`, en Markdown
- **Relations** : QuestieDB, « Optional Dependency »

## Après la création

Ajouter le numéro du projet dans `Source/QuestLantern.toc` : `## X-Curse-Project-ID: <numéro>`.

## Images à faire en jeu

Sans autre addon visible sur la carte, si possible :

1. carte du monde ou d'un continent, avec les quêtes en cours ;
2. carte d'une zone avec des « ! » jaunes et gris, et l'infobulle de l'un d'eux ;
3. volet des donjons, une ou deux suites dépliées ;
4. menu du bouton rond ouvert.
