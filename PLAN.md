# Quest Lantern : plan

Rédigé le 21/12/2026. **Nom définitif : « Quest Lantern »**, choisi le 22/12/2026 après la comparaison des noms ci-dessous.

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
| **Quest Lantern** | **Libre** : aucun addon, adresses `quest-lantern` et `questlantern` libres (revérifié le 22/12). **Retenu.** |
| SimpleQuest | Pris pour Forever (Solsis00 : acceptation et rendu automatiques, l'inverse de l'addon) ; une centaine d'addons « Simple Quest… », dont plusieurs pour Forever |
| Quiet Quests | Pris (« Quiet Quests (Polestar) ») |
| Quest Glance, Questmarks, Quest Sight | Trop proches de GlanceQuest, Questmark, QuestForesight Forever |
| Plain Quests, Quest Ink | Libres le 22/12, non retenus |

La simplicité passe par la phrase de présentation plutôt que par le nom, par exemple : « les quêtes de la carte du jeu, partout, rien de plus ». Wago n'a pas pu être vérifié (sa recherche ne répondait pas).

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

- **Ne jamais copier ses données dans l'addon.** Son LICENSE dit qu'en cas de doute, les données sont « tous droits réservés ». L'addon la déclare comme dépendance obligatoire (`## Dependencies: QuestieDB`, et `required-dependencies` dans `.pkgmeta`) : l'app CurseForge l'installe avec l'addon.
- **Obligatoire depuis la 1.1.2** (demande du 24/12 : sans elle, l'addon n'a pas de sens ; facultative avant). Sans QuestieDB, le jeu ne charge pas l'addon, quêtes en cours comprises. Reste le cas d'une QuestieDB dont la version ne convient plus (`Data.problem`) : les points 2 et 3 sont grisés dans le menu, et une infobulle dit de mettre les deux addons à jour.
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

Fait au lot 2 (`Available.lua`, `Data.lua`, `Offers.lua`).

- **Ce que le jeu montre déjà** : la carte Forever a un `QuestOfferDataProvider`. Il ne montre que les débuts des suites de quêtes que le client connaît (`C_QuestLine.GetAvailableQuestLines`). L'addon complète ces « ! » sans les doubler.
- Sur la carte de zone (villes comprises). Sur les continents et le monde, c'est une option (`everywhere`, « Quêtes disponibles sur toutes les cartes », décochée par défaut, demande du 23/12). Le jeu n'y montre aucun « ! » (`MapUtil.ShouldMapTypeShowQuests`) : l'addon y montre donc aussi ceux qu'il lui laisse sur la zone. Mesuré sur la vraie base, personnage de niveau 34 : 18 repères en Kalimdor, 22 dans les Royaumes de l'Est, 35 sur le monde ; avec le haut niveau, 60, 48 et 88.
  - l'infobulle s'arrête à dix quêtes et dit combien il en reste (« et 12 de plus ») ; sur la carte de zone, elle les montre toutes ;
  - le zoom ne fait que regrouper les icônes (`Regroup`), sans relire la base.
- **Quêtes haut niveau** (`high`, décochée par défaut, demande du 23/12) : celles auxquelles il ne manque que le niveau requis. Une quête qui demande aussi une autre quête, un métier ou une réputation reste cachée. « ! » rouge, comme dans le volet des donjons ; l'infobulle dit « (niveau 40 requis) ». Vaut aussi pour les quêtes de donjon choisies.
- **Icônes du jeu** (`QuestOfferDataProvider`) : « ! » `QuestNormal` dans un repère de 22 × 22, et « ! » bleu `UI-QuestPoiRecurring-QuestBang` pour une quête répétable. Une quête grise garde la même icône à 50 % d'opacité, comme le fait le jeu. Les grises sont cachées par défaut.
- **Lecture de la base** : 5 s après la connexion, l'addon lit QuestieDB en tâche de fond, 200 quêtes par image. Il range les donneurs (PNJ et objets) par zone de la base. Il écarte d'emblée :
  - les quêtes d'une autre race ou classe ;
  - les PNJ de l'autre faction ;
  - les quêtes d'événements saisonniers (catégories du jeu : Fête lunaire, Sanssaint, Foire de Sombrelune…), parce que l'addon ne sait pas si l'événement a lieu ;
  - les journalières, hebdomadaires et mensuelles ;
  - les quêtes dont la base ignore la condition (`LacksCondition`, voir les limites connues).
- **Règles à l'affichage**, reprises de la liste de Questie (`QuestieDB.IsDoable`) et réécrites :
  - pas faite (sauf si répétable) et pas dans le journal ;
  - niveau requis atteint, niveau maximum pas dépassé ;
  - prérequis faits (un seul de la liste « single », tous ceux du groupe) ;
  - quête parente en cours ;
  - ni la suite de la chaîne, ni une quête exclusive, faite ou prise ;
  - quête d'introduction inutile si son but est fait ou pris ;
  - quête bloquée tant qu'une autre est dans le journal ;
  - fenêtres « jusqu'à » et « à partir de » ;
  - métier et rang, réputation minimum et maximum, sort connu ou non.
- **Masques de race** : les races Skyborne de Forever ont les bits 2³² et 2³³, trop grands pour `bit.band` (32 bits). Le test se fait par division.
- **Zones** : la base range les apparitions par zone (AreaID), pas par carte. L'addon relie la zone à la carte par leur nom dans la langue du client (`C_Map.GetAreaInfo` et `C_Map.GetMapInfo`), sans les tables de Questie. Les coordonnées sont prises telles quelles, comme le fait Questie (il n'applique pas `EraToForever`).
- **Quêtes en zones non découvertes** (case cochée par défaut ; réglage `exploredOnly`) ; décochée : pas de « ! » sous le brouillard de la carte (`C_MapExplorationInfo.GetExploredAreaIDsAtPosition`). Les six capitales, sans brouillard, sont toujours montrées, par leurs numéros (`CITIES`) : Forever ne les marque pas comme villes et `C_Map.IsCityMap` y répond non (vu en jeu le 23/12 : aucun « ! » à Hurlevent, case décochée).
  - **Entre deux lieux** (vu en jeu le 24/12 : Rigger Gizelton, au bord du Convent de Mannoroc pourtant découvert) : le jeu ne répond « exploré » que dans le rectangle d'un lieu découvert. Ces rectangles laissent des trous, et 17 lieux ont un rectangle vide, dont tout Reflet-de-Lune et tout Shen'dralas : 397 donneurs sur 1 741, hors capitales, restaient cachés même tout découvert. Un tel point suit maintenant le lieu le plus proche, découvert si le jeu dessine son image (`C_MapExplorationInfo.GetExploredMapTextures`, reconnue par son coin). Dans le rectangle d'un lieu pas découvert, rien ne change : caché.
  - Les lieux sont dans `Source/Places.lua`, écrit par `python -I Outils\lieux.py` d'après les tables du jeu : à relancer quand Forever change ses cartes. Le rectangle d'un lieu qui n'en a pas est deviné : le milieu de son image.
- **Infobulle** : le nom du donneur en blanc, puis ses quêtes « [niveau] nom » avec la couleur de difficulté.
  - **« (se déplace) »** après le nom d'un donneur qui voyage (demande du 24/12 : Cork Gizelton, introuvable à l'endroit marqué, marche avec sa caravane). `Data.Roams` : son trajet dans QuestieDB (`Npc.waypoints`) couvre plus de 5 % de la carte. 32 donneurs : caravane de Gizelton, messagers, crieurs, Rexxar…
- **Clic** : sur la carte de zone, pose le point de destination du jeu sur le donneur, suivi par la flèche du jeu. Un second clic au même endroit l'enlève. Depuis la 1.2.2, le jeu ne reçoit le point qu'à la fermeture de la carte ; d'ici là, un repère à nous le montre (`Waypoint.lua`, voir les pièges connus). Sur un continent ou le monde, le clic ouvre la carte de la zone, comme pour les quêtes en cours (23/12 ; vaut aussi pour les quêtes de donjon, qui y posaient avant un point de destination).
- **Limites connues** :
  - **quêtes de la Saison de la découverte** (vu en jeu le 22/12 : Alonso, en Orneval) : QuestieDB en garde, absentes de Forever. L'addon les écarte par leurs numéros (`OTHER_SEASON`, relevés sur QuestieDB 1.1.16 : des numéros de 78000 à 83999 dont le nom n'est pas traduit, moins deux livres de la bibliothèque de Hurlevent, 79953 et 81951). D'abord fait en comparant les noms dans le jeu, ce qui ne marchait pas en anglais ;
  - **nom de zone et nom de carte** (vu en jeu le 22/12 : aucune quête en Sombrivage) : le jeu nomme la carte « Sombrivage » et la zone « Sombrivage (Darkshore) ». Dix zones françaises et trois allemandes diffèrent ainsi. La zone et sa carte sont reliées par leurs numéros (`MAP_OF_AREA`, 50 cartes, tables du jeu 1.60.2) ; le nom ne sert plus que pour une zone ajoutée depuis ;
  - **donneur à plusieurs positions voisines** : une même quête à moins de 5 % de la carte n'a qu'un « ! » ;
  - **quêtes grises** : le « ! » est en gris (demande du 22/12), et plus seulement transparent ;
  - **quêtes en plusieurs exemplaires** (vu le 22/12 : « Le Décapeur 5200 ! » trois fois dans Gnomeregan, un par machine) : même nom, même niveau, et chacune exclut l'autre. Le volet n'en garde qu'une (`MergeTwins`), avec l'état de la copie la plus avancée ;
  - la liste des quêtes cachées de Questie (quêtes retirées, JcJ disparues…) est dans Questie, pas dans QuestieDB ; l'addon n'écarte que les catégories d'événements et les quêtes sans condition connue ;
  - **condition inconnue de la base** (vu en jeu le 22/12 : deux « Récompense d'héritage » chez Wiley, à Cabestan) : QuestieDB les dit prenables dès le niveau 1, sans rien d'autre à remplir. L'addon écarte donc les quêtes de niveau 20 ou plus, de niveau requis 1, sans prérequis, métier, réputation ni sort : surtout les livres de la bibliothèque de Hurlevent, les caisses scellées, le concours de pêche et les chevalières de mérite. Deux vraies quêtes sont gardées par exception (`REALLY_OPEN`) : « La Corne de Xelthos » (78261) et « Une triste fin » (98372, corps d'un garde des Veilleurs au Bois de la Pénombre, absente de la carte en jeu le 23/12 ; faite au niveau 34 alors que la base la dit de niveau 60). Sa jumelle « Un triste sort » (99267, même PNJ) reste cachée, comme dans Questie. Les quatre quêtes de Silithus que la règle cache (9415, 9416, 9419, 9422) sont d'une phase pas encore ouverte : Questie les cache aussi ;
  - une compétence rangée sous un en-tête replié de la fenêtre des compétences n'est pas vue ;
  - une faction jamais rencontrée compte pour 0 point de réputation.

### 5.3 Débuts des quêtes des donjons (QuestieDB)

Fait le 21/12 (`Data.lua`, `Offers.lua`, `DungeonPanel.lua`). Le choix se fait **par suite de quêtes** dans le volet des donjons à droite de la carte (5.4). Le sous-menu « une case par donjon » de la version 0.3.0 a été retiré (« pas terrible ») ; l'onglet sur le bord du journal de la 0.4.0 aussi (« pas bon du tout »).

- **Les donjons** : Forever n'a pas de carte d'étage pour la plupart de ses donjons (commentaire de QuestieDB : « NOT native Forever floor maps »). La première version, fondée sur ces cartes, n'en trouvait aucun : le sous-menu restait vide (test en jeu du 21/12). Ils viennent maintenant de quatre sources, réunies par nom :
  1. les entrées de donjon que la carte du jeu affiche (`C_EncounterJournal.GetDungeonEntrancesForMap`, sur les cartes de zone, sinon sur celles des continents), avec leur position ;
  2. les cartes de type donjon, s'il y en a ;
  3. les zones où un donneur de quête est dans une instance : QuestieDB note (-1, -1) pour une apparition dans une instance ;
  4. les zones de quêtes dont un PNJ ou un objet à trouver est en (-1, -1) dans cette zone (la Prison, dont les quêtes se prennent à Hurlevent) ;
  5. les champs de bataille du jeu (`C_PvP.GetBattlegroundInfo`), par leur nom.
- **Vérifié sur les vraies données** : `Outils\questiedb.py` charge la QuestieDB installée hors du jeu (Lua 5.1, ses métadonnées lues dans le `.toc`, Base64, zlib et CBOR refaits en Python). Les sources 3 et 4 y trouvent 26 lieux :
  - les donjons classiques et les raids (Zul'Gurub, Aile noire, Ahn'Qiraj, Naxxramas) ;
  - les donjons de Forever (Cité de Dalaran, Prison d'Alcaz, Excavations des Paluns…) ;
  - le Bassin d'Arathi, rangé à part grâce à la source 5 ;
  - une erreur connue : le Tram des profondeurs.
  Les autres donjons classiques viennent des entrées de la carte (source 1), en jeu.
- **La recherche de groupe du jeu est la source principale** (`C_LFGList.GetAvailableActivities` et `GetActivityInfoTable`, comme `Blizzard_GroupFinder_VanillaStyle`). Ses catégories : 2 Donjons, 114 Raids, 118 JcJ. Chaque activité donne son nom et ses niveaux conseillés, qui deviennent les niveaux affichés.
  - **Pourquoi** : au deuxième essai en jeu, la liste était vide (« Aucun donjon à quêtes trouvé »). Forever n'a pas de guide des donjons, donc les entrées de donjon de la carte (`C_EncounterJournal`) ne donnent rien.
  - **Les ailes** (« Monastère Écarlate - Bibliothèque », « Temple d'Ahn'Qiraj ») confirment le donjon dont le nom est dans le leur, en mots entiers. Une zone de quêtes dont le nom est dans celui d'une activité devient un donjon.
- **Raids par leurs quêtes** : au troisième essai en jeu, l'onglet Raids était vide. La recherche de groupe a donné 37 activités, mais aucun raid : elle ne propose sans doute les raids qu'aux personnages du niveau requis.
  - **La règle** : une zone de quêtes qui n'est ni une carte de zone, ni un champ de bataille, ni un lieu de la recherche de groupe est un raid quand au moins 20 % de ses quêtes portent le drapeau RAID du jeu. Une zone d'instance (sources 3 et 4) l'est dès une quête de raid.
  - **Sur QuestieDB de Forever** : Naxxramas 91/91, Onyxia 1/1, Aile noire 2/2, Ruines d'Ahn'Qiraj 1/1, Zul'Gurub 42/85, Cœur du Magma 2/7, Ahn'Qiraj 5/79 (instance). Le Mont Rochenoire (2/15, une zone) n'est pas un raid ; les champs de bataille (Alterac 70/86) restent à part.
  - **Le Pic Rochenoire** (16/38) reste un donjon : une aile de donjon dans la recherche de groupe l'emporte sur ses quêtes de raid.
- **Donjons à plusieurs ailes** (demande du 21/12 : « Monastère écarlate il y a 4 donjons pas 1 ») : quand la recherche de groupe donne plusieurs ailes (Monastère Écarlate : Cimetière, Bibliothèque, Armurerie, Cathédrale ; Pic Rochenoire inférieur et supérieur ; Hache-Tripes…), le donjon est montré aile par aile, avec leurs noms et niveaux.
  - **QuestieDB ne dit pas l'aile d'une quête** : toutes les quêtes et tous les boss du Monastère sont dans la zone 796. Ses sous-zones (10008 Bibliothèque…) ne servent qu'aux étages de Questie.
  - **Répartition** (`WingOf`), d'après les cibles de chaque quête :
    - PNJ à tuer : le plus haut niveau (la quête finit là : « Au nom de la Lumière » va à la Cathédrale) ;
    - objet : le premier PNJ qui le laisse tomber (« La vengeance de Vorrel » va au Cimetière) ;
    - sans cible connue : le niveau de la quête ;
    - une quête de raid va à l'aile raid s'il y en a une (Pic Rochenoire supérieur).
    L'aile retenue est celle dont les niveaux conseillés contiennent ce niveau et dont le milieu en est le plus proche. Elle peut se tromper pour les quêtes sans cible (les livres de la Bibliothèque).
  - Des ailes aux mêmes niveaux (Stratholme ?) ne se départagent pas : elles restent un seul donjon. Une aile sans quête est montrée quand même, avec « 0 » de la couleur des autres chiffres, sans « + », sans case et sans clic (demande du 22/12).
- **Seuls les lieux confirmés par le jeu sont listés** (demande du 21/12 : « que les donjons, pas les raids, pas les arènes JcJ ou autres ») : par la recherche de groupe, une entrée de donjon sur la carte, ou une carte de donjon. Les zones d'instance vues dans QuestieDB seule (Bassin Arathi, Tram des profondeurs, Cité de Dalaran au premier essai en jeu) servent seulement à repérer les quêtes JcJ.
- **Noms souples** (`LooseKey`) : sans apostrophes, ponctuation ni petits mots (de, du, des, la, le, les, l', d'). « Bassin d'Arathi » = « Bassin Arathi », ce qui manquait au premier essai pour reconnaître le champ de bataille.
- **Champs de bataille** : `C_PvP.GetBattlegroundInfo`, sinon l'API classique `GetBattlegroundInfo`.
- **Sections** (`category`), avec les noms du jeu :
  - **Champs de bataille** : source 5 ;
  - **Arènes** : le nom contient « arène » ou « arena » ; QuestieDB de Forever n'a aucune quête d'arène, la section reste donc vide pour l'instant ;
  - **Raids** : icône `Raid` de l'entrée, sinon au moins 40 % de quêtes avec le drapeau « raid » (Zul'Gurub 49 %, Naxxramas 100 %) ;
  - **Donjons** : le reste.
- **Noms** : comparés sans tenir compte des majuscules, accentuées comprises, ni des espaces. On n'utilise pas `string.lower`, qui suit la langue du système et peut abîmer l'UTF-8. Une aile sans quête (« Monastère Écarlate : Bibliothèque ») donne son entrée au donjon dont le nom commence le sien.
- **Clé d'un donjon** : un numéro du jeu, qui ne dépend pas de la langue (`ej:63`, `map:291`, `area:1581` ou `bg:1`, selon la première source qui l'a trouvé).
- **Ses quêtes** sont celles de QuestieDB dont la zone (`zoneOrSort`) porte le nom du donjon. Aucune liste n'est écrite à la main ni copiée de Questie. Les niveaux affichés « [17-26] » sont ceux de ses quêtes, sans celles à plus de 10 niveaux du niveau du milieu (le « [1-60] » du premier essai ; Rochenoire passe à 52-60), et la liste est triée par niveau.
- **Suites de quêtes** (demande du 21/12 : « que les débuts de quête avec un (1/3) ») : B suit A quand A le dit (`nextQuestInChain`) ou quand A est un prérequis de B (`preQuestSingle`, `preQuestGroup`), parmi les quêtes du donjon. Une ligne par suite : le nom de l'étape où on en est, ou qu'on doit prendre (demande du 21/12 : « toujours voir le nom de l'étape »), et « (étape en cours / étapes) ». Vérifié sur la vraie QuestieDB : 43 quêtes des Profondeurs de Rochenoire en 22 suites, par exemple « Maréchal Windsor > … > Évasion ! » (5 étapes).
- **Quêtes à faire avant, hors du donjon** (demande du 21/12 : « Une connaissance d'Austrivage si elle doit être faite pour le donjon ») : chaque suite remonte jusqu'à son vrai début.
  - **La remontée** suit un prérequis « single » (le premier qui convient au personnage), ceux du groupe (par niveau), sinon la quête qui annonce celle-ci (`nextQuestInChain`, relevé à la lecture). Au plus 10 étapes.
  - **Un prérequis partagé : une ligne par étape à prendre, sans hiérarchie** (demande du 21/12 : « une fois la quête validée les deux suivantes apparaissent » ; deux essais refusés avant : les suites mises bout à bout, puis un début commun avec des branches en retrait). Des suites qui partagent un prérequis, même lointain, sont gardées ensemble. Tant qu'elles en sont à la même quête, elles n'ont qu'une ligne, au nom de cette quête, et son compteur va jusqu'au bout de la plus longue. La quête partagée validée, les suivantes apparaissent chacune sur sa ligne, au même niveau que les autres. Exemple réel, la Cité Submergée : « [33] La seconde rébellion (1/6) » jusqu'à « Une connaissance d'Austrivage (5/6) », puis « Cap sur les eaux troubles (6/6) » et « Les magies de la cité Submergée (6/6) ».
    - La case de la ligne commune prend toutes ses suites. Une fois séparées, chaque ligne garde sa case ; une étape faite, partagée, ne compte plus dans l'état des cases.
    - L'infobulle de la ligne commune : ses étapes, puis « Puis : » et la quête qui suit dans chaque suite.
    - « finies / suites » du donjon compte chaque suite de bout en bout (Cité Submergée : 2).
  - **Sur QuestieDB de Forever** : « Cap sur les eaux troubles » (Cité Submergée) devient la suite Mauvaise médecine > Le mystère de Kurzen > Sorcellerie troll > Une connaissance d'Austrivage > Cap sur les eaux troubles (5 étapes, Strangleronce).
  - Une suite cochée montre aussi ses prérequis sur la carte (`Data.Steps`), avec le tourbillon du donjon.
- **Suite choisie** : toutes ses étapes à venir sont choisies ; quand l'une peut être prise, son donneur apparaît sur toutes les cartes (zone, continent, monde). L'infobulle nomme le donjon. Sur la carte de zone, ces quêtes s'ajoutent aux autres sans doublon.
- Les quêtes choisies sont gardées **par personnage** (`QuestLanternCharDB.quests`), puisque les personnages n'ont pas le même niveau.
- **Icône** (demandée le 21/12) : toute quête de donjon, cochée ou non, a le tourbillon de l'entrée de son donjon. C'est l'`atlasName` que la carte donne à l'entrée : `Dungeon` (bleu), ou `Raid` pour un raid ; `Dungeon` si l'entrée n'est pas connue. Le « ! » garde la taille de tous les autres et le tourbillon est petit, en haut à droite (demande du 22/12 ; d'abord l'inverse, un petit « ! » sur un grand tourbillon, qui passait pour un « ! » plus petit sans raison). Le tourbillon reste en couleur même pour une quête grise : c'est un début de quête, pas l'entrée. Un repère qui réunit une quête de donjon et d'autres quêtes prend le tourbillon.
- **Donneur dans le donjon** : montré à l'entrée du donjon (zone, continent, monde) ; l'infobulle précise « dans le donjon ». Sans entrée connue, il n'est pas montré.
- `/ql info`, et le volet quand il est vide, disent combien de donjons et de raids sont listés, et combien chaque source en a trouvé.

### 5.5 Dons d'étoffe et quêtes JcJ (options)

Fait le 21/12, à la demande.

- **Quêtes de dons d'étoffe** : une quête est un don si elle est rangée dans une zone (pas une quête de classe ou de métier), ne demande que de l'étoffe (lin, laine, soie, tisse-mage, étoffe runique : cinq objets du jeu), rien à tuer ni à trouver, et rapporte de la réputation. Sur QuestieDB de Forever : 52 quêtes (« Un don de laine », « Encore de l'étoffe runique »…). La classe d'objet ne suffit pas : l'étoffe y est une « marchandise » comme les autres.
- **Quêtes JcJ** : les quêtes des champs de bataille et des arènes (sections 5.3), sur la carte, et leurs sections dans l'onglet Donjons.
- Les deux cases sont cochées par défaut (quêtes montrées), dans le menu du bouton et dans la page d'options.

### 5.4 Interface

Fait le 21/12 (`Menu.lua`, `DungeonTab.lua`, `Settings.lua`).

- **Un bouton rond** dans le style du jeu, avec l'icône de l'addon. Il se range sous les boutons natifs du coin haut-droit de la carte : filtres, puis épingle, tous les 32 pixels (`AddOverlayFrames` de Blizzard). Son menu utilise le système de menus du jeu (`MenuUtil`) :
  - Quêtes en cours (continents et monde)
  - Quêtes disponibles ; si la version de QuestieDB ne convient pas, l'entrée est grisée et son infobulle dit de mettre les deux addons à jour
  - Quêtes disponibles sur toutes les cartes ; grisée si les quêtes disponibles sont coupées
  - Quêtes bas niveau (pour la zone comme pour les donjons)
  - Quêtes haut niveau (de même)
  - Quêtes de dons d'étoffe, Quêtes JcJ (5.5)
  - Quêtes en zones non découvertes ; grisée si les quêtes disponibles sont coupées
  - **Coché = montré**, partout (demande du 22/12 : « Masquer… » et « Seulement… » disaient l'inverse des autres). Les réglages enregistrés gardent leur nom et leur sens (`hideCloth`, `hidePvP`, `exploredOnly`), seule la case est inversée
  - Quêtes de donjon… : ouvre la carte et le volet des donjons
  - Quêtes dans l'infobulle des objets (5.6), entre deux traits : la seule case qui ne parle pas de la carte
  - Options… : ouvre la page de l'addon dans les options du jeu
- **Volet des donjons** (refait le 21/12 après le premier essai en jeu : pas d'icônes sur le bord droit, un volet qui s'ajoute à droite, un bouton dans la barre de titre) :
  - **Le bouton** : le tourbillon des donjons, dans la barre de titre de la carte. Il est à gauche de l'icône de Forever Auction, elle-même posée à gauche du bouton agrandir ; à gauche du bouton agrandir si Forever Auction n'est pas chargé. Il est replacé à chaque ouverture de la carte, comme le fait Forever Auction. Un clic ouvre ou ferme le volet ; Maj+clic le remet contre la carte.
  - **Le volet** : de la même famille que celui de Forever Auction (`BasicFrameTemplateWithInset`, à l'échelle de la carte). Il est accroché à droite de la carte, à droite du volet de Forever Auction s'il y est ouvert. Il va à gauche de la carte quand l'écran manque de place, et dedans quand la carte prend l'écran. On le déplace par sa barre de titre, et sa place est gardée par rapport à la carte. Il s'ouvre et se ferme avec la carte (`panelShown`).
  - **Deux onglets du jeu en bas** (`PanelTabButtonTemplate`) : Donjons et Raids (`panelTab`).
  - **Aspect du journal de quêtes de la carte** (demande du 21/12 « améliore la qualité de l'affichage », d'après `QuestMapFrame.xml`) :
    - le volet fait 400 de large, comme celui de Forever Auction ;
    - fond du journal (`QuestLog-main-background`) ;
    - petite case carrée à coche jaune (`questlog-icon-ticksquare`, `questlog-icon-checkmark-yellow`) au lieu des grosses cases ;
    - lueur jaune des lignes au survol (`questlog-quest-glow-yellow`) ;
    - un léger espace entre les en-têtes.
  - **Case « Donjon bas niveau »** en haut (`showLowDungeons`, décochée par défaut, demande du 21/12 ; d'abord appelée « Donjons trop bas », renommée à la demande) : décochée, les donjons gris pour le personnage sont cachés ; cochée, tout est montré. Si tout est caché, le volet le dit.
    - **Gris** se juge sur le même niveau que la couleur, celui du milieu de la fourchette, avec la règle du jeu pour une quête grise (`GetQuestGreenRange`). Avant, la case jugeait sur le haut de la fourchette : La Prison (24-32) était grise sans être cachée.
  - **Chaque donjon** est un en-tête du journal (`ListHeaderVisualTemplate`, « + » / « − »). Il a :
    - une case à trois états (aucune suite choisie, certaines avec une coche grise, toutes), sans case quand tout est fini ;
    - son nom sur une ligne, coupé « … » s'il est trop long (nom entier en infobulle), dans la **couleur de difficulté** du niveau au milieu de sa fourchette, comme une quête (demande du 21/12), blanc au survol ;
    - en colonnes : ses niveaux, en gris, et « suites finies / suites » (en vert quand tout est fini). Avant, les niveaux étaient collés au nom et les noms longs passaient sur deux lignes.
  - **Chaque suite** est une ligne comme celles du journal :
    - l'état de l'étape en cours à gauche : coche verte (finie), « ? » (à rendre) et « … » (en cours, dans le journal) sur la pastille ronde du journal (`UI-QuestPoi-QuestNumber`, icône à sa taille ; d'abord sans pastille, les « … » n'étaient que trois points illisibles), « ! » jaune à prendre, **gris** si elle est bas niveau (comme sur la carte), **rouge** quand le niveau manque (on sait où la prendre, elle viendra ; d'abord gris aussi, donc confondu avec bas niveau, corrigé le 22/12) ; cadenas pour une quête à faire avant ou une autre condition. Au début, le cadenas servait aussi pour le niveau, ce qui faisait croire à un début inconnu (« Apportez la Lumière », niveau 39) ;
    - « [niveau] nom de l'étape en cours » dans la couleur de difficulté, un petit tourbillon (l'icône du donjon ou du raid) si elle se fait dans le donjon (demande du 21/12 ; pas pour une quête à faire avant, hors du donjon), suivi de « (étape / étapes) » en gris. Le tourbillon marque aussi les étapes de donjon dans l'infobulle ;
    - à droite, la case : montrer ses étapes à venir sur la carte. Une suite finie n'a pas de case (demande du 21/12).
  - **Infobulle d'une suite** : toutes les étapes jusqu'à la fin, chacune avec son état ; puis le donneur de l'étape en cours et son lieu (« dans l'instance »), et son état ou la raison d'un blocage (« Niveau 30 requis », « D'abord : … »).
  - **Clic sur une suite** (demande du 21/12) : la carte s'ouvre sur la région du donneur de l'étape en cours (`Data.Locate` ; l'entrée du donjon pour un donneur dans l'instance, si on la connaît), et sa position brille 5 secondes (`Ping.lua` : la lueur des quêtes du jeu, `UI-QuestPoi-OuterGlow`, qui pulse ; un repère à nous, sans souris). Sans lieu connu, le jeu affiche « Lieu du donneur inconnu (dans l'instance ?) ».
- **Page Options > AddOns > Quest Lantern** : les mêmes cases que le menu, en réglages « proxy » du jeu (`Settings.RegisterProxySetting`). Le menu prévient la page quand il change une case (`Settings.NotifyUpdate`).
- Rien sur la minicarte, pas de traqueur, pas de message dans le chat.
- `/ql` ouvre le même menu sous la souris. `/ql info` donne l'état de l'addon pour un rapport : QuestieDB, avancement de la lecture, zones reliées, donjons par source et quêtes disponibles de la carte ouverte.
- Réglages du compte (`QuestLanternDB` : `enabled`, `available`, `everywhere`, `exploredOnly`, `trivial`, `high`, `hideCloth`, `hidePvP`, `itemQuests`, `panelShown`, `panelTab`, `panelOffset`, `showLowDungeons`) ; quêtes de donjon choisies par personnage (`QuestLanternCharDB.quests`).
- Textes en français et en anglais, comme Track Keeper (`T(fr, en)`).

### 5.6 Quêtes d'un objet de quête dans son infobulle

Demande du 24/12 : « voir dans l'infobulle à quelle quête fait référence un objet, si on a toujours la quête ou si l'objet est toujours utile ». Case `itemQuests`, cochée par défaut. `Items.lua` choisit les quêtes, `ItemTooltip.lua` écrit les lignes.

- **Liens** (`Data.items`, rempli avec l'index) : objets à rapporter (`objectives[3]`), donnés par la quête (`sourceItemId`), utiles en route (`requiredSourceItems`), qui la commencent (`startedBy[3]`). 4 082 objets. Le champ `relatedQuests` des objets est presque vide : inutilisable.
- **Lignes**, avec les états et les icônes du volet des donjons (`Data.StatusReader`) : dans le journal, le compte de l'objet (`C_QuestLog.GetQuestObjectives`) ; sinon « (pas encore prise) », « (niveau N requis) » ou « (ne se prend plus) » ; faite, une coche. Une quête en plusieurs exemplaires du même nom n'a qu'une ligne, la plus utile.
- **« Ne sert plus à aucune quête »** : seulement pour un objet de quête (classe 12, ou donné par une quête, ou qui en commence une), quand toutes ses quêtes sont faites ou fermées. Jamais si l'une d'elles revient (événement, journalière), est cachée par une option ou n'a pas de condition connue. L'addon ne dit jamais de jeter l'objet.
- **Seulement les objets de quête** (demande du 26/12) : une étoffe, une perle, une potion ou une arme qu'une quête réclame n'a plus aucune ligne, même si la quête est dans le journal.
- **Objet « Divers »** (classe 15 : pages des Vertes collines, poupées vaudou, livres) ou **« Consommable, autre »** (classe 0, sous-classe 8 : poupée de Pamela, plaque du maréchal Haggard) : gardé, car presque tous ne servent qu'à une quête (259 objets liés). Les quêtes du journal et celles à prendre, sauf les grises ; au-delà de trois quêtes liées, seulement celles du journal. Jamais « ne sert plus » : il y a aussi quelques cuirs, montures et passe-partout.
- **Rien en double** : si le jeu écrit déjà les quêtes du journal dans l'infobulle, l'addon ne les répète pas. Questie et Naowh peuvent, eux, ajouter les leurs.
- **Limite** : environ 700 objets de classe Quête n'ont aucun lien dans QuestieDB ; pas de ligne.

## 6. Pièges connus

- **Contamination (taint)** : ne jamais toucher aux repères de Blizzard (ni les cacher, ni les modifier, ni s'accrocher à leurs scripts), ni ajouter d'entrées à ses menus. Nos repères ont leur propre réserve de cadres. Vu en jeu les 25 et 26/12 (la sonde de Forever Auction note la fonction refusée, `ForeverAuctionDB.trace.blocked`) et corrigé dans la 1.2.2 :
  - `C_Map.SetUserWaypoint` carte ouverte : le jeu crée son repère dans l'appel de l'addon, et un Maj+clic dessus est refusé (`CopyToClipboard`, la fenêtre « Quest Lantern a été bloqué »). Le point attend la fermeture de la carte, et le bouton « épingle » de la carte est mis en sourdine pendant l'appel ;
  - `WorldMapFrame:SetMapID` et `ToggleWorldMap` : la carte reste contaminée jusqu'au /reload. Toujours `ns.OpenMap` (`C_Map.OpenWorldMap`), refusé par le jeu en combat ;
  - `SetPassThroughButtons`, que la carte appelle à chaque repère montré : interdite en combat. Une fois par repère, à la fin du combat s'il le faut (`ns.PinBase`) ;
  - Ctrl+clic sur un de nos repères : la carte poserait son point dans notre appel. `ns.PinBase` ne passe pas par les gestes de la carte.
- **Performance** : une cinquantaine d'appels à `GetQuestsOnMap` seulement quand le journal change. Le filtre des quêtes disponibles ne tourne qu'au changement de zone affichée, de niveau ou de journal.
- **Coordonnées** : QuestieDB stocke certaines zones en coordonnées Classic. Il faut passer par `EraToForever` pour les zones changées dans Forever.

## 7. Organisation du projet

Comme Track Keeper :

- `Source/` : le `.toc` (interface 16001), le Lua et `Icon.tga` ;
- `Outils/` : icône et images CurseForge, table des lieux (`lieux.py`) ;
- `Publication/` : zip et captures ;
- un dépôt git à part ;
- `install.cmd`, qui fait une jonction dans le dossier AddOns du jeu.

Tests hors du jeu avec lupa, comme Forever Auction : `python -I Outils\lua_test.py`. La logique (placement, superposition, filtre des quêtes disponibles) est dans des fichiers sans interface (`Points.lua`), testés avec un faux `C_Map` (`tests\fixtures.lua`). `tests\pins_test.lua` charge l'addon entier avec une fausse carte du monde. Icône : `python Outils\icone.py` ; une lanterne avec un « ! » à la place de la flamme (choix du 22/12), dans la charte de Forever Auction : fond brun sombre à halo chaud, cadre doré à huit pans, tons tranchés. Le bouton rond de la carte la montre sans son cadre.

## 8. Lots

| Lot | Contenu | Vérification |
|---|---|---|
| 0 | Squelette : dossier, `.toc`, textes FR/EN, `install.cmd`, git, tests, icône | **Fait le 21/12** ; **testé en jeu le 22/12** (commité le 21/12) |
| 1 | Quêtes en cours sur le continent et le monde (5.1) | **Écrit le 21/12** (22 tests hors du jeu) ; **testé en jeu le 22/12** (commité le 21/12) |
| 2 | Quêtes disponibles dans la zone (5.2), QuestieDB facultative, bouton et menu (5.4) | **Écrit le 21/12** (58 tests hors du jeu en tout) ; **testé en jeu le 22/12, commité** |
| 3 | Débuts des quêtes des donjons (5.3), case « dévoilée », page d'options (5.4) ; version 0.3.0 | **Écrit le 21/12** ; le premier test en jeu ne trouvait aucun donjon, détection refaite ; **testé en jeu le 22/12, commité** |
| 3 bis | Onglet Donjons sur le bord du journal, options étoffe et JcJ ; version 0.4.0 | Écrit le 21/12 ; essai en jeu : « pas bon du tout » ; remplacé par le volet (3 ter), commité avec lui |
| 3 ter | Volet des donjons à droite de la carte, bouton dans la barre de titre, onglets Donjons et Raids, une ligne par suite (1/3), seuls les lieux confirmés par le jeu (5.3, 5.4) ; version 0.5.0 | Écrit le 21/12 ; essai en jeu : volet vide, faute d'entrées de donjon sur Forever. Confirmation refaite par la recherche de groupe (99 tests hors du jeu) ; **testé en jeu le 22/12, commité** |
| 3 quater | Volet aux couleurs du journal : nom sur une ligne, niveaux et progrès en colonnes, couleur de difficulté, case « Donjon bas niveau », pas de case sur une suite finie ; version 0.5.0 | **Écrit le 21/12** (102 tests hors du jeu). Le volet rempli par la recherche de groupe a été vu en jeu ; **testé en jeu le 22/12, commité** |
| 3 quinquies | Raids reconnus par leurs quêtes de raid, la recherche de groupe ne les proposant pas à ce niveau ; version 0.5.0 | **Écrit le 21/12** (105 tests hors du jeu, règle tirée des vraies données) ; **testé en jeu le 22/12, commité** |
| 3 sexies | Suites remontées jusqu'à leurs prérequis hors du donjon ; clic sur une suite : la région du donneur, qui brille ; version 0.5.0 | **Écrit le 21/12** (110 tests hors du jeu, prérequis vérifiés sur la vraie QuestieDB) ; **testé en jeu le 22/12, commité** |
| 3 septies | Ailes séparées (Monastère Écarlate en 4), petit tourbillon après le nom des quêtes de donjon, « ! » gris pour un blocage de niveau, pastille du journal, suites qui partagent un prérequis : une ligne tant qu'elles en sont à la même quête, puis une chacune ; chaque ligne au nom de l'étape en cours ; version 0.5.0 | **Écrit le 21/12** (121 tests hors du jeu) ; **testé en jeu le 22/12, commité** |
| 4 | Publication CurseForge : version 1.0.0, page (`curseforge/`), notes (`CHANGELOG.md`), zip (`python -I Outils\paquet.py`), QuestieDB en dépendance facultative | **Préparé le 22/12**, guide complet dans `curseforge/PUBLIER.html` (`python -I Outils\guide.py`) ; versions suivantes envoyées par GitHub à chaque tag, comme Forever Auction (`.github/workflows/release.yml`, `.pkgmeta`, secret `CF_API_KEY`) ; licence All Rights Reserved ; images faites (`curseforge/screenshots`) ; projet 1895557, 1.0.0 envoyée le 22/12, validée le 23/12 |
| 5 | Version 1.0.1 : quêtes sans condition connue cachées, quêtes en plusieurs exemplaires réunies | **Publiée le 23/12** par le tag 1.0.1 ; quêtes de Cabestan à revoir en jeu |
| 6 | Version 1.1.0 : « Une triste fin » de nouveau montrée ; options « Quêtes disponibles sur toutes les cartes » et « Quêtes haut niveau » | **Écrit le 23/12** (141 tests hors du jeu, mesuré sur la vraie QuestieDB) ; validé par l'utilisateur et **publié le 23/12** par le tag 1.1.0 |
| 7 | Version 1.1.1 : quêtes des six capitales montrées même sans les zones non découvertes | **Publié le 23/12** par le tag 1.1.1 (141 tests hors du jeu) ; à revoir en jeu |
| 8 | Version 1.1.2 : QuestieDB obligatoire | **Publié le 24/12** par le tag 1.1.2 ; texte de la page CurseForge à recoller à la main |
| 9 | Version 1.1.2 aussi : sans les zones non découvertes, un donneur entre deux lieux suit le plus proche | **Publié le 24/12** avec le lot 8 (147 tests hors du jeu, mesuré sur les vrais donneurs), après l'essai en jeu de l'utilisateur |
| 10 | Version 1.2.0 : quêtes d'un objet dans son infobulle (5.6), donneurs qui se déplacent (5.2) | **Publié le 24/12** par le tag 1.2.0 (166 tests hors du jeu, essayé sur la vraie QuestieDB et en jeu) ; texte de la page CurseForge à recoller à la main |
| 11 | Version 1.2.1 : l'infobulle ne parle que des objets de quête (5.6) | **Publié le 26/12** par le tag 1.2.1 (169 tests hors du jeu, mesuré sur la vraie QuestieDB), validé par l'utilisateur ; texte de la page CurseForge à recoller à la main |
| 12 | Version 1.2.2 : plus de fenêtre « Quest Lantern a été bloqué » ni de refus en combat (6) | **Publié le 26/12** par le tag 1.2.2 (182 tests hors du jeu), sur accord de l'utilisateur ; aucun relevé de la sonde après son essai, à relire (`ForeverAuctionDB.trace.blocked`, refus après 19:16 le 26/12) |
