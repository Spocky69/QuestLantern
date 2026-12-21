# Quest Lantern : plan

Rédigé le 21/12/2026. « Quest Lantern » est un nom provisoire, à confirmer avant la publication. Le changer touche le dossier, le `.toc`, `install.cmd` et le nom des réglages enregistrés (`QuestLanternDB`).

## 1. But

Trois choses sur la carte du monde, et rien de plus :

1. **Quêtes en cours à tous les zooms** : sur la carte d'un continent et sur celle du monde entièrement dézoomée, les mêmes icônes que sur la carte de zone.
2. **Quêtes disponibles dans la zone** : les « ! » des quêtes que le personnage peut prendre, sur la carte de la zone.
3. **Débuts des quêtes d'un donjon** : où prendre les quêtes d'un donjon choisi, même quand le donneur est dans une autre zone.

Ce qui distingue l'addon de Questie, qui fait déjà tout cela sur Forever : il est **discret**. Il n'ajoute que les icônes du jeu, sans traqueur, sans repères sur la minicarte, sans automatisme, sans messages dans le chat et sans icônes inconnues. Tout se règle depuis un seul bouton sur la carte.

## 2. Nom

Vérifié sur CurseForge le 21/12/2026 :

| Nom | État |
|---|---|
| Forever Quest | **Pris** : ForeverQuest (AnacondaGaming, 40 k téléchargements, aide aux quêtes avec repères sur la carte). Le dossier d'addon `ForeverQuest` entrerait en conflit avec le sien. |
| Forever Quest Tracker, Forever Quest Items, Forever Quest Routes, Forever Quest Details | Pris |
| QuestKeeper | Pris (Retail) |
| Quest Beacon | Pris |
| **Quest Lantern** | **Libre** : aucun addon, adresse `quest-lantern` libre |

## 3. Ce que le jeu fournit

Vérifié dans le code des addons Forever déjà installés (interface 16001), qui appellent ces fonctions sur Forever :

| Besoin | API | Utilisée par |
|---|---|---|
| Quêtes en cours d'une zone, avec leur position | `C_QuestLog.GetQuestsOnMap(uiMapID)` → `questID, x, y, isQuestStart, inProgress…` | Naowh (Journeys), EllesmereUI, QuestieTrace |
| Zones d'un continent | `C_Map.GetMapChildrenInfo(continent, Enum.UIMapType.Zone, true)` | Naowh, Questie |
| Placer une zone sur le continent ou le monde | `C_Map.GetMapRectOnMap(zone, carte)` | Questie, EllesmereUI, WhatsTraining… |
| Repères sur la carte | `WorldMapFrame:AddDataProvider`, `MapCanvasDataProviderMixin`, `MapCanvasPinMixin` | Naowh, Questie, WhatsTraining |
| Quêtes terminées | `C_QuestLog.GetAllCompletedQuestIDs()` | Questie, Naowh |
| Quêtes grises | `GetQuestGreenRange()` | Questie, Naowh |

**Aucune API ne liste les quêtes disponibles.** Pour les points 2 et 3, il faut une base de quêtes.

Le code d'interface de Blizzard pour Forever est public : branche `forever` de [Gethe/wow-ui-source](https://github.com/Gethe/wow-ui-source/tree/forever). Il a réglé deux questions :

- **Ce que la carte montre déjà** : `MapUtil.ShouldMapTypeShowQuests` exclut le monde, le continent et le cosmos. Sur un continent, `QuestDataProvider` ne montre que la quête suivie (sa position, ou la flèche vers elle). L'addon montre donc les quêtes sur le continent et le monde, sans redoubler la quête suivie sur le continent.
- **Les icônes du jeu** (`POIButton.lua`) :
  - fond : `UI-QuestPoi-QuestNumber`, en `-SuperTracked` pour la quête suivie ;
  - quête en cours : `Quest-In-Progress-Icon-yellow`, en `-Brown` pour la quête suivie ;
  - quête à rendre : `UI-QuestIcon-TurnIn-Normal` ;
  - survol : `UI-QuestPoi-InnerGlow` ;
  - taille du bouton : 20 × 20.

Encore à vérifier en jeu : `/dump C_EncounterJournal and C_EncounterJournal.GetDungeonEntrancesForMap(1436)` (entrées de donjon fournies par le jeu ?), pour le lot 3.

## 4. Données : QuestieDB

[QuestieDB](https://www.curseforge.com/wow/addons/questiedb) est la base de Questie publiée à part (GPLv3, version Forever, 35 M de téléchargements). Elle **marche sans Questie** et n'affiche rien d'elle-même. Elle est faite pour d'autres addons : `GetLibQuestieDB(contrat, nomAddon)` rend la bibliothèque, avec un numéro de contrat pour suivre ses versions.

Ce qu'elle donne : donneurs de quêtes (`startedBy`), positions des PNJ (`Npc.spawns`), niveaux, races et classes, prérequis (`preQuestGroup`, `preQuestSingle`, `exclusiveTo`), métier requis, zone ou donjon de la quête (`zoneOrSort`), et une conversion des coordonnées Classic vers Forever (`EraToForever`).

Règles :

- **Ne jamais copier ses données dans l'addon.** Son LICENSE dit qu'en cas de doute, les données sont « tous droits réservés ». L'addon la déclare comme dépendance (`## OptionalDeps: QuestieDB`), et la page CurseForge la lie comme dépendance requise : l'app CurseForge l'installe toute seule.
- Le point 1 ne dépend pas d'elle. Sans QuestieDB, les points 2 et 3 sont grisés dans le menu, et une infobulle dit pourquoi.
- À vérifier : les quelque 1 000 nouvelles quêtes de Forever y sont-elles ? Si non, elles n'apparaissent pas comme disponibles (elles apparaissent bien une fois prises, par le point 1).

## 5. Conception

### 5.1 Quêtes en cours à tous les zooms (sans base de données)

- **Relevé** : pour chaque zone des continents, `C_QuestLog.GetQuestsOnMap(zone)`, gardé en cache. Le cache est refait sur `QUEST_LOG_UPDATE` et `QUEST_POI_UPDATE`, regroupés, jamais à chaque image.
- **Placement** : position dans la zone → position sur la carte affichée par `C_Map.GetMapRectOnMap`.
- **Affichage** : un fournisseur de repères à nous, avec nos propres repères, seulement sur les cartes où le jeu n'en montre pas (monde, et continent si le test le demande).
- **Aspect** : les icônes de la carte zoomée (en cours « … », à rendre « ? »), à la même taille. Ce sont nos propres cadres avec les mêmes atlas. On ne réutilise pas `POIButtonTemplate` : d'après EllesmereUI, ses scripts lancés par un addon contaminent les autres repères de Blizzard (taint, erreurs « secret value »).
- **Superposition** : des icônes qui se chevaucheraient à l'écran (moins de 80 % de leur taille d'écart) deviennent une seule icône avec un petit nombre. Cela arrive surtout au niveau du monde. L'infobulle liste les quêtes, chacune avec son icône. En zoomant, les icônes se séparent.
- **Infobulle** : titre et objectifs, comme celle du jeu.
- **Clic** : ouvre la carte de la zone de la quête, où le jeu montre ses propres repères.

### 5.2 Quêtes disponibles dans la zone (QuestieDB)

- Sur la carte de zone seulement : au niveau du monde, il y en aurait trop.
- Icône « ! » jaune du jeu. Les quêtes grises sont cachées par défaut ; une option les montre en « ! » gris.
- Une quête est montrée si :
  - elle n'est ni terminée ni dans le journal ;
  - la faction, la race et la classe conviennent ;
  - le niveau requis est atteint ;
  - les prérequis sont faits et aucune quête exclusive n'est faite ;
  - le métier requis est connu.
- Position : les apparitions de son PNJ ou de son objet de départ dans cette zone. Les quêtes lancées par un objet n'ont pas de position et ne sont pas montrées.
- Infobulle : nom, niveau, donneur.

### 5.3 Débuts des quêtes d'un donjon (QuestieDB)

- Les quêtes d'un donjon sont celles dont `zoneOrSort` est la zone du donjon.
- Sur la carte de zone, un petit badge à côté de l'entrée du donjon donne le nombre de quêtes disponibles.
- Un clic sur le badge, ou le choix du donjon dans le menu du bouton, passe en **mode donjon**. La carte montre alors, à tous les zooms, les donneurs des quêtes disponibles de ce donjon, et met en avant celles déjà prises. Un nouveau clic, ou Échap, en sort.
- Entrées des donjons : l'API du jeu si elle existe sur Forever, sinon une petite table d'une quarantaine d'entrées dans l'addon, écrite à la main.

### 5.4 Interface

- **Un bouton** au bord de la carte, dans le style du jeu, avec un menu :
  - Quêtes en cours
  - Quêtes disponibles
  - Quêtes grises
  - Donjon… (sous-menu des donjons par niveau, avec le nombre de quêtes)
- Rien sur la minicarte, pas de traqueur, pas de message dans le chat.
- Commande `/ql` : au lot 1, elle allume ou éteint l'affichage ; avec le bouton (lot 2), elle ouvrira le menu.
- Réglages enregistrés pour le compte.
- Textes en français et en anglais, comme Track Keeper (`T(fr, en)`).

## 6. Pièges connus

- **Contamination (taint)** : ne jamais toucher aux repères de Blizzard (ni les cacher, ni les modifier, ni s'accrocher à leurs scripts), ni ajouter d'entrées à ses menus. Nos repères ont leur propre réserve de cadres.
- **Performance** : une cinquantaine d'appels à `GetQuestsOnMap` seulement quand le journal change. Le filtre des quêtes disponibles ne tourne qu'au changement de zone affichée, de niveau ou de journal.
- **Coordonnées** : QuestieDB stocke certaines zones en coordonnées Classic. Il faut passer par `EraToForever` pour les zones changées dans Forever.

## 7. Organisation du projet

Comme Track Keeper :

- `Source/` : le `.toc` (interface 16001), le Lua et `Icon.tga` ;
- `Outils/` : icône et images CurseForge ;
- `Publication/` : zip et captures ;
- un dépôt git à part ;
- `install.cmd`, qui fait une jonction dans le dossier AddOns du jeu.

Tests hors du jeu avec lupa, comme Forever Auction : `python -I Outils\lua_test.py`. La logique (placement, superposition, filtre des quêtes disponibles) est dans des fichiers sans interface (`Points.lua`), testés avec un faux `C_Map` (`tests\fixtures.lua`). `tests\pins_test.lua` charge l'addon entier avec une fausse carte du monde. Icône : `python -I Outils\icone.py`.

## 8. Lots

| Lot | Contenu | Vérification |
|---|---|---|
| 0 | Squelette : dossier, `.toc`, textes FR/EN, `install.cmd`, git, tests, icône | **Fait le 21/12** ; installé, pas encore vu en jeu |
| 1 | Quêtes en cours sur le continent et le monde (5.1) | **Écrit le 21/12** (22 tests hors du jeu) ; capture en jeu attendue, carte dézoomée |
| 2 | Quêtes disponibles dans la zone (5.2), QuestieDB facultative | Capture d'une zone de ton niveau |
| 3 | Débuts des quêtes d'un donjon (5.3) | Capture en mode donjon |
| 4 | Publication CurseForge : nom, page, images, dépendance QuestieDB | Page relue avant envoi |
