-- Tests de Data.lua : QuestieDB, index des donneurs par zone, quêtes
-- disponibles d'une carte de zone.

dofile(TESTS_ROOT .. "/fixtures.lua")
local ELWYNN, WESTFALL, DUROTAR = World.ELWYNN, World.WESTFALL, World.DUROTAR
local AREA_ELWYNN, AREA_WESTFALL = World.AREA_ELWYNN, World.AREA_WESTFALL

local function Start(withQuestieDB)
    World.reset()
    World.removeQuestieDB()
    if withQuestieDB ~= false then
        World.installQuestieDB()
    end
    local ns = Game.load({ "Locale.lua", "Points.lua", "Available.lua", "Places.lua", "Data.lua" })
    return ns.Data, ns
end

local function Index(Data)
    expectEqual(Data.StartIndex(), true, "index commencé")
    expectEqual(Data.BuildStep(1000), true, "index fini")
end

local function Npc(id, fields)
    World.db.npcs[id] = fields
end

local function Quest(id, fields)
    World.db.quests[id] = fields
end

local function Ids(offers)
    local ids = {}
    for i, offer in ipairs(offers) do
        ids[i] = offer.questID
    end
    return table.concat(ids, ",")
end

-- ---------------------------------------------------------------------------

test("sans QuestieDB : pas de bibliothèque, pas de quêtes disponibles", function()
    local Data = Start(false)
    expectEqual(Data.Lib(), nil)
    expectEqual(Data.problem, "absent")
    expectEqual(Data.StartIndex(), false)
    expectEqual(#Data.OffersOnMap(ELWYNN), 0)
end)

test("QuestieDB : demandée avec la version de contrat et le nom de l'addon", function()
    local Data = Start()
    expectEqual(Data.Lib(), World.lib)
    expectEqual(World.libRequest[1], 6, "contrat")
    expectEqual(World.libRequest[2], "QuestLantern")
end)

test("carte de zone : un « ! » par apparition du donneur, coordonnées en 0-1", function()
    local Data = Start()
    Npc(1, { name = "Maréchal Dughan", spawns = { [AREA_ELWYNN] = { { 42.1, 65.9 } } } })
    Npc(2, { name = "Guillaume", spawns = { [AREA_ELWYNN] = { { 10, 20 }, { 12, 22 } } } })
    Quest(100, { name = "Les loups", questLevel = 8, startedBy = { { 1 } } })
    Quest(101, { name = "Le colis", questLevel = 9, startedBy = { { 2 } } })
    Index(Data)
    local offers = Data.OffersOnMap(ELWYNN)
    expectEqual(Ids(offers), "100,101,101", "deux apparitions pour Guillaume")
    expectNear(offers[1].x, 0.421, "x")
    expectNear(offers[1].y, 0.659, "y")
    expectEqual(offers[1].kind, 1, "donneur : PNJ")
    expectEqual(offers[1].starterID, 1)
    expectEqual(Data.StarterName(1, 1), "Maréchal Dughan")
    expectEqual(Data.QuestName(100), "Les loups")
    expectEqual(#Data.OffersOnMap(WESTFALL), 0, "rien dans une autre zone")
end)

test("zones de la base et cartes du jeu : reliées par leur nom", function()
    local Data = Start()
    Npc(1, { spawns = { [AREA_ELWYNN] = { { 50, 50 } }, [AREA_WESTFALL] = { { 30, 30 } } } })
    Quest(100, { startedBy = { { 1 } } })
    Index(Data)
    expectEqual(#Data.AreasForMap(ELWYNN), 1)
    expectEqual(Data.AreasForMap(ELWYNN)[1], AREA_ELWYNN)
    expectEqual(Data.AreasForMap(WESTFALL)[1], AREA_WESTFALL)
    expectEqual(#Data.AreasForMap(DUROTAR), 0, "personne à Durotar")
end)

test("index : ni autre race, ni PNJ de l'autre faction, ni événements", function()
    local Data = Start()
    Npc(1, { spawns = { [AREA_ELWYNN] = { { 50, 50 } } } })
    Npc(2, { friendlyToFaction = "H", spawns = { [AREA_ELWYNN] = { { 60, 60 } } } })
    Npc(3, { friendlyToFaction = "A", spawns = { [AREA_ELWYNN] = { { 70, 70 } } } })
    Quest(100, { startedBy = { { 1 } }, requiredRaces = 2 }) -- orc
    Quest(101, { startedBy = { { 2 } } }) -- PNJ de la Horde
    Quest(102, { startedBy = { { 3 } } }) -- PNJ de l'Alliance
    Quest(103, { startedBy = { { 1 } }, zoneOrSort = -366 }) -- Fête lunaire
    Index(Data)
    expectEqual(Ids(Data.OffersOnMap(ELWYNN)), "102")
end)

test("objets donneurs de quête, et quêtes lancées par un objet du sac ignorées", function()
    local Data = Start()
    World.db.objects[50] = { name = "Avis de recherche", spawns = { [AREA_ELWYNN] = { { 40, 40 } } } }
    Quest(100, { startedBy = { nil, { 50 } } })
    Quest(101, { startedBy = { nil, nil, { 9999 } } })
    Index(Data)
    local offers = Data.OffersOnMap(ELWYNN)
    expectEqual(Ids(offers), "100")
    expectEqual(offers[1].kind, 2, "objet")
    expectEqual(Data.StarterName(2, 50), "Avis de recherche")
end)

test("condition inconnue de la base : pas de « ! », sauf La Corne de Xelthos", function()
    local Data = Start()
    Npc(1, { spawns = { [AREA_ELWYNN] = { { 50, 50 } } } })
    Quest(100, { startedBy = { { 1 } } })
    Quest(96339, { startedBy = { { 1 } }, requiredLevel = 1, questLevel = 60 })
    Quest(78261, { startedBy = { { 1 } }, requiredLevel = 1, questLevel = 23 })
    Index(Data)
    expectEqual(Ids(Data.OffersOnMap(ELWYNN)), "100,78261")
end)

test("disponibilité vérifiée à l'affichage : faite, dans le journal, niveau", function()
    local Data = Start()
    Npc(1, { spawns = { [AREA_ELWYNN] = { { 50, 50 } } } })
    Quest(100, { startedBy = { { 1 } } })
    Quest(101, { startedBy = { { 1 } } })
    Quest(102, { startedBy = { { 1 } }, requiredLevel = 12 })
    Quest(103, { startedBy = { { 1 } } })
    Index(Data)
    World.player.completed[100] = true
    World.player.log = { 101 }
    expectEqual(Ids(Data.OffersOnMap(ELWYNN)), "103")
    World.player.level = 12
    expectEqual(Ids(Data.OffersOnMap(ELWYNN)), "102,103", "niveau 12 atteint")
end)

test("quêtes grises : cachées, sauf demande ; après les autres", function()
    local Data = Start()
    Npc(1, { spawns = { [AREA_ELWYNN] = { { 50, 50 } } } })
    Quest(100, { startedBy = { { 1 } }, questLevel = 2 })
    Quest(101, { startedBy = { { 1 } }, questLevel = 9 })
    Index(Data)
    expectEqual(Ids(Data.OffersOnMap(ELWYNN)), "101", "niveau 2 pour un niveau 10 : grise")
    local offers = Data.OffersOnMap(ELWYNN, { trivial = true })
    expectEqual(Ids(offers), "101,100", "la grise en dernier")
    expectEqual(offers[2].trivial, true)
end)

test("pas de doublon avec les « ! » que le jeu montre déjà", function()
    local Data = Start()
    Npc(1, { spawns = { [AREA_ELWYNN] = { { 50, 50 } } } })
    Quest(100, { startedBy = { { 1 } } })
    Quest(101, { startedBy = { { 1 } } })
    Index(Data)
    World.questLines[ELWYNN] = { { questID = 100 } }
    expectEqual(Ids(Data.OffersOnMap(ELWYNN)), "101")
end)

test("seulement sur les cartes de zone, et coordonnées hors carte écartées", function()
    local Data = Start()
    Npc(1, { spawns = { [AREA_ELWYNN] = { { 50, 50 }, { -1, -1 }, { 120, 30 } } } })
    Quest(100, { startedBy = { { 1 } } })
    Index(Data)
    expectEqual(#Data.OffersOnMap(ELWYNN), 1, "une seule apparition valable")
    expectEqual(#Data.OffersOnMap(World.EK), 0, "continent")
    expectEqual(#Data.OffersOnMap(World.WORLD), 0, "monde")
end)

test("une quête illisible dans la base est sautée sans arrêter l'index", function()
    local Data = Start()
    Npc(1, { spawns = { [AREA_ELWYNN] = { { 50, 50 } } } })
    Quest(100, { broken = true })
    Quest(101, { startedBy = { { 1 } } })
    Index(Data)
    expectEqual(Ids(Data.OffersOnMap(ELWYNN)), "101")
end)

test("index en plusieurs fois", function()
    local Data = Start()
    Npc(1, { spawns = { [AREA_ELWYNN] = { { 50, 50 } } } })
    for id = 100, 104 do
        Quest(id, { startedBy = { { 1 } } })
    end
    expectEqual(Data.StartIndex(), true)
    expectEqual(Data.BuildStep(2), false, "2 sur 5")
    expectEqual(Data.BuildStep(2), false, "4 sur 5")
    expectEqual(#Data.OffersOnMap(ELWYNN), 0, "pas encore prêt")
    expectEqual(Data.BuildStep(2), true, "fini")
    expectEqual(#Data.OffersOnMap(ELWYNN), 5)
    expectEqual(Data.StartIndex(), false, "pas deux fois")
end)

-- ---------------------------------------------------------------------------
-- Brouillard de la carte

test("seulement là où la carte est dévoilée ; les villes toujours", function()
    local Data = Start()
    Npc(1, { spawns = { [AREA_ELWYNN] = { { 30, 50 }, { 70, 50 } } } })
    Npc(2, { spawns = { [World.AREA_STORMWIND] = { { 50, 50 } } } })
    Quest(100, { startedBy = { { 1 } } })
    Quest(101, { startedBy = { { 2 } } })
    Index(Data)
    World.explored[ELWYNN] = function(x)
        return x < 0.5 -- l'ouest d'Elwynn est dévoilé
    end
    local offers = Data.OffersOnMap(ELWYNN, { exploredOnly = true })
    expectEqual(#offers, 1, "une seule apparition dévoilée")
    expectNear(offers[1].x, 0.3, "à l'ouest")
    expectEqual(#Data.OffersOnMap(ELWYNN), 2, "sans l'option : les deux")
    expectEqual(#Data.OffersOnMap(World.STORMWIND, { exploredOnly = true }), 1, "ville jamais sous le brouillard")
    expectEqual(#Data.OffersOnMap(World.EK, { exploredOnly = true, everywhere = true }), 2, "ni sur le continent")
end)

test("toutes les cartes : zone, continent et monde, avec la carte de zone de chaque donneur", function()
    local Data = Start()
    Npc(1, { spawns = { [AREA_ELWYNN] = { { 50, 50 }, { 120, 30 } } } })
    Npc(2, { spawns = { [World.AREA_DUROTAR] = { { 50, 50 } } } })
    Npc(3, { spawns = { [World.AREA_FARM] = { { 50, 50 } } } }) -- lieu-dit sans carte
    Quest(100, { startedBy = { { 1 } }, questLevel = 8 })
    Quest(101, { startedBy = { { 2 } }, questLevel = 9 })
    Quest(102, { startedBy = { { 3 } }, questLevel = 9 })
    World.questLines[ELWYNN] = { { questID = 100 } }
    Index(Data)
    local all = { everywhere = true }
    expectEqual(Ids(Data.OffersOnMap(World.EK, all)), "100", "Elwynn seule ; le jeu ne la montre que sur la zone")
    local offer = Data.OffersOnMap(World.EK, all)[1]
    expectNear(offer.x, 0.45, "x continent")
    expectNear(offer.y, 0.75, "y continent")
    expectEqual(offer.zoneID, ELWYNN, "sa zone")
    expectEqual(Ids(Data.OffersOnMap(World.KALIMDOR, all)), "101")
    expectEqual(Ids(Data.OffersOnMap(World.WORLD, all)), "100,101", "le monde a les deux")
    expectNear(Data.OffersOnMap(World.WORLD, all)[1].x, 0.55 + 0.45 * 0.4, "x monde")
    expectEqual(Ids(Data.OffersOnMap(DUROTAR, all)), "101", "la carte de zone ne change pas")
end)

test("toutes les cartes : le brouillard se lit sur la carte de zone du donneur", function()
    local Data = Start()
    Npc(1, { spawns = { [AREA_ELWYNN] = { { 30, 50 }, { 70, 50 } } } })
    Quest(100, { startedBy = { { 1 } } })
    Index(Data)
    World.explored[ELWYNN] = function(x)
        return x < 0.5
    end
    local offers = Data.OffersOnMap(World.EK, { everywhere = true, exploredOnly = true })
    expectEqual(#offers, 1)
    expectNear(offers[1].x, 0.43, "à l'ouest d'Elwynn")
end)

-- Un point de la carte en %, depuis des points de Places.lua (1002 x 668).
local function At(x, y)
    return { x / 1002 * 100, y / 668 * 100 }
end

test("entre deux lieux : montrée si le plus proche est découvert", function()
    local Data, ns = Start()
    ns.Places[ELWYNN] = { { 100, 300, 100, 300, 80, 90 }, { 500, 700, 100, 300, 480, 90 } }
    Npc(1, { spawns = { [AREA_ELWYNN] = { At(310, 200) } } }) -- hors des deux, au bord du premier
    Quest(100, { startedBy = { { 1 } } })
    Index(Data)
    local options = { exploredOnly = true }
    expectEqual(#Data.OffersOnMap(ELWYNN, options), 0, "aucun lieu découvert")
    World.shownPlaces[ELWYNN] = { { 480, 90 } }
    expectEqual(#Data.OffersOnMap(ELWYNN, options), 0, "l'autre lieu ne compte pas")
    World.shownPlaces[ELWYNN] = { { 480, 90 }, { 80, 90 } }
    expectEqual(#Data.OffersOnMap(ELWYNN, options), 1, "le plus proche est découvert")
    expectEqual(#Data.OffersOnMap(World.EK, { exploredOnly = true, everywhere = true }), 1, "sur le continent aussi")
end)

test("dans un lieu pas découvert : cachée, même contre un lieu découvert", function()
    local Data, ns = Start()
    -- Le troisième, au rectangle deviné, déborde sur le deuxième.
    ns.Places[ELWYNN] = { { 100, 300, 100, 300, 80, 90 }, { 301, 700, 100, 300, 290, 90 }, { 200, 400, 100, 300, 100, 0 } }
    Npc(1, { spawns = { [AREA_ELWYNN] = { At(302, 200) } } })
    Quest(100, { startedBy = { { 1 } } })
    Index(Data)
    World.shownPlaces[ELWYNN] = { { 80, 90 }, { 100, 0 } }
    expectEqual(#Data.OffersOnMap(ELWYNN, { exploredOnly = true }), 0)
end)

test("lieu sans image : le jeu répond pour son milieu", function()
    local Data, ns = Start()
    ns.Places[ELWYNN] = { { 100, 300, 100, 300 }, { 500, 700, 100, 300, 480, 90 } }
    Npc(1, { spawns = { [AREA_ELWYNN] = { At(310, 200) } } })
    Quest(100, { startedBy = { { 1 } } })
    Index(Data)
    World.shownPlaces[ELWYNN] = { { 480, 90 } }
    expectEqual(#Data.OffersOnMap(ELWYNN, { exploredOnly = true }), 0, "pas découvert")
    World.explored[ELWYNN] = function(x)
        return x * 1002 < 300
    end
    expectEqual(#Data.OffersOnMap(ELWYNN, { exploredOnly = true }), 1, "découvert")
end)

test("carte absente de Places.lua : seulement ce que dit le jeu", function()
    local Data, ns = Start()
    ns.Places[ELWYNN] = nil
    Npc(1, { spawns = { [AREA_ELWYNN] = { { 30, 50 }, { 70, 50 } } } })
    Quest(100, { startedBy = { { 1 } } })
    Index(Data)
    World.explored[ELWYNN] = function(x)
        return x < 0.5
    end
    expectEqual(#Data.OffersOnMap(ELWYNN, { exploredOnly = true }), 1)
end)

test("Places.lua : des rectangles bien formés, un coin par image", function()
    local _, ns = Start()
    local maps = 0
    for mapID, places in pairs(ns.Places) do
        maps = maps + 1
        local corners = {}
        for _, place in ipairs(places) do
            expectEqual(#place == 4 or #place == 6, true, "4 ou 6 nombres, carte " .. mapID)
            expectEqual(place[1] < place[2] and place[3] < place[4], true, "rectangle, carte " .. mapID)
            if place[5] then
                local corner = place[5] .. ":" .. place[6]
                expectEqual(corners[corner], nil, "coin en double, carte " .. mapID)
                corners[corner] = true
            end
        end
    end
    expectEqual(maps, 44)
    expectEqual(ns.Places[World.STORMWIND], nil, "une ville n'a pas de brouillard")
end)

test("Désolace : Rigger Gizelton, juste hors du Convent de Mannoroc", function()
    local Data, ns = Start()
    ns.Places[ELWYNN] = ns.Places[1443] -- la vraie table, sur une carte du faux monde
    Npc(1, { spawns = { [AREA_ELWYNN] = { { 45.4, 75.29 } } } })
    Npc(2, { spawns = { [AREA_ELWYNN] = { { 62.3, 39.0 } } } }) -- Bibbly, à la Hutte de Kormek
    Quest(5943, { startedBy = { { 1 } } })
    Quest(5501, { startedBy = { { 2 } } })
    Index(Data)
    World.shownPlaces[ELWYNN] = { { 399, 380 } } -- Convent de Mannoroc
    expectEqual(Ids(Data.OffersOnMap(ELWYNN, { exploredOnly = true })), "5943")
    World.shownPlaces[ELWYNN] = { { 555, 181 } } -- Hutte de Kormek
    expectEqual(Ids(Data.OffersOnMap(ELWYNN, { exploredOnly = true })), "5501")
end)

test("haut niveau : cachées, sauf demande ; après celles à prendre, avant les grises", function()
    local Data = Start()
    Npc(1, { spawns = { [AREA_ELWYNN] = { { 50, 50 } } } })
    Quest(100, { startedBy = { { 1 } }, questLevel = 2 })
    Quest(101, { startedBy = { { 1 } }, questLevel = 9 })
    Quest(102, { startedBy = { { 1 } }, questLevel = 14, requiredLevel = 12 })
    Quest(103, { startedBy = { { 1 } }, questLevel = 14, requiredLevel = 12, preQuestSingle = { 999 } })
    Index(Data)
    expectEqual(Ids(Data.OffersOnMap(ELWYNN)), "101")
    local offers = Data.OffersOnMap(ELWYNN, { high = true, trivial = true })
    expectEqual(Ids(offers), "101,102,100", "pas la 103 : il manque aussi une quête")
    expectEqual(offers[2].high, 12, "le niveau requis")
    expectEqual(offers[1].high, nil)
    World.player.level = 12
    expectEqual(Data.OffersOnMap(ELWYNN, { high = true })[2].high, nil, "niveau atteint : à prendre")
end)

-- ---------------------------------------------------------------------------
-- Donjons

local function Deadmines()
    Npc(10, { name = "Gryan Poing-de-Pierre", spawns = { [AREA_WESTFALL] = { { 50, 50 } } } })
    Npc(11, { name = "Prisonnier", spawns = { [World.AREA_DEADMINES] = { { 40, 40 } } } })
    Quest(200, { name = "Le Défias rouge", questLevel = 17, zoneOrSort = World.AREA_DEADMINES, startedBy = { { 10 } } })
    Quest(201, { name = "Évasion", questLevel = 20, zoneOrSort = World.AREA_DEADMINES, startedBy = { { 11 } } })
end

test("donjons : les cartes de donjon du jeu, étages réunis, avec les niveaux de leurs quêtes", function()
    local Data = Start()
    Deadmines()
    Quest(202, { questLevel = 24, zoneOrSort = World.AREA_STOCKADE, startedBy = { { 10 } } })
    Index(Data)
    local dungeons = Data.Dungeons()
    expectEqual(#dungeons, 2, "Mortemines et Prison ; pas les Lamentations, sans quête")
    expectEqual(dungeons[1].name, "Les Mortemines")
    expectEqual(dungeons[1].key, "map:291", "plus petite carte des deux étages")
    expectEqual(#dungeons[1].quests, 2)
    expectEqual(dungeons[1].minLevel, 17)
    expectEqual(dungeons[1].maxLevel, 20)
    expectEqual(dungeons[2].name, "La Prison", "par niveau")
    expectEqual(Data.CountAvailable(dungeons[1]), 2)
    World.player.completed[200] = true
    expectEqual(Data.CountAvailable(dungeons[1]), 1, "une faite")
    World.db.quests[201].requiredLevel = 15
    expectEqual(Data.CountAvailable(dungeons[1], { high = true }), 0, "haut niveau : montrée, mais pas à prendre")
end)

test("donjon coché : ses donneurs sur la zone, le continent et le monde", function()
    local Data = Start()
    Deadmines()
    Index(Data)
    local checked = { [200] = true, [201] = true } -- quêtes choisies dans l'onglet
    local zone = Data.DungeonOffers(WESTFALL, checked)
    expectEqual(#zone, 1, "le donneur dans le donjon n'a pas de place sur les cartes")
    expectNear(zone[1].x, 0.5, "x zone")
    expectEqual(zone[1].dungeon, "Les Mortemines")
    local continent = Data.DungeonOffers(World.EK, checked)
    expectNear(continent[1].x, 0.35 + 0.5 * 0.1, "x continent")
    expectNear(continent[1].y, 0.78 + 0.5 * 0.1, "y continent")
    local world = Data.DungeonOffers(World.WORLD, checked)
    expectNear(world[1].x, 0.55 + 0.40 * 0.4, "x monde")
    expectNear(world[1].y, 0.1 + 0.83 * 0.8, "y monde")
    expectEqual(#Data.DungeonOffers(ELWYNN, checked), 0, "pas dans une autre zone")
    expectEqual(#Data.DungeonOffers(World.EK, {}), 0, "rien de coché")
    expectEqual(continent[1].zoneID, WESTFALL, "la zone du donneur")
    World.db.quests[200].requiredLevel = 15
    expectEqual(#Data.DungeonOffers(World.EK, checked), 0, "pas encore le niveau")
    expectEqual(Data.DungeonOffers(World.EK, checked, { high = true })[1].high, 15, "haut niveau, avec l'option")
end)

test("quêtes de zone et de donjon réunies sans doublon", function()
    local Data = Start()
    Deadmines()
    Quest(203, { questLevel = 15, startedBy = { { 10 } } })
    Index(Data)
    local offers = Data.MergeOffers(Data.OffersOnMap(WESTFALL), Data.DungeonOffers(WESTFALL, { [200] = true }))
    expectEqual(Ids(offers), "203,200", "une seule fois la quête 200")
    expectEqual(offers[2].dungeon, "Les Mortemines", "marquée du donjon")
    expectEqual(offers[1].dungeon, nil)
end)

-- ---------------------------------------------------------------------------
-- Donjons sur Forever : sans cartes d'étage

local function Forever()
    local Data = Start()
    World.noDungeonMaps = true
    return Data
end

test("Forever : les donjons viennent des entrées que la carte affiche", function()
    local Data = Forever()
    World.entrances[WESTFALL] = { { name = "Les Mortemines", journalInstanceID = 63, position = { x = 0.42, y = 0.72 } } }
    Deadmines()
    Index(Data)
    local dungeon = Data.Dungeons()[1]
    expectEqual(dungeon.key, "ej:63")
    expectEqual(#dungeon.entrances, 1)
    expectEqual(dungeon.entrances[1].mapID, WESTFALL)
    expectEqual(Data.dungeonStats.entrances, 1)
    expectEqual(Data.dungeonStats.maps, 0)
end)

test("Forever : une zone d'instance vue dans QuestieDB seule n'est pas listée", function()
    local Data = Forever()
    Npc(11, { spawns = { [World.AREA_DEADMINES] = { { -1, -1 } } } })
    Quest(201, { questLevel = 20, zoneOrSort = World.AREA_DEADMINES, startedBy = { { 11 } } })
    Index(Data)
    expectEqual(Data.dungeonStats.areas, 1, "repérée")
    expectEqual(#Data.Dungeons(), 0, "pas confirmée par le jeu (Tram, cité, champ de bataille ?)")
end)

test("Forever : une cible à (-1, -1) repère l'instance ; l'entrée de la carte la confirme", function()
    local Data = Forever()
    World.entrances[World.STORMWIND] = { { name = "La Prison", journalInstanceID = 70, atlasName = "Dungeon", position = { x = 0.5, y = 0.7 } } }
    Npc(20, { spawns = { [World.AREA_STORMWIND] = { { 50, 50 } } } })
    Npc(30, { spawns = { [World.AREA_STOCKADE] = { { -1, -1 } } } })
    Npc(31, { spawns = { [World.AREA_FARM] = { { 30, 30 } } } })
    Quest(300, { questLevel = 25, zoneOrSort = World.AREA_STOCKADE, startedBy = { { 20 } }, objectives = { { { 30, nil, 5 } } } })
    Quest(301, { questLevel = 10, zoneOrSort = World.AREA_FARM, startedBy = { { 20 } }, objectives = { { { 31, nil, 5 } } } })
    Index(Data)
    local dungeons = Data.Dungeons()
    expectEqual(#dungeons, 1, "la Prison seulement, pas le lieu-dit")
    expectEqual(dungeons[1].name, "La Prison")
    expectEqual(dungeons[1].key, "ej:70")
end)

test("noms : majuscules accentuées, et ailes rattachées à leur donjon", function()
    local Data = Forever()
    expectEqual(Data.Normalize(" Monastère  Écarlate "), Data.Normalize("monastère écarlate"))
    World.entrances[ELWYNN] = {
        { name = "Monastère Écarlate", journalInstanceID = 18, position = { x = 0.8, y = 0.3 } },
        { name = "Monastère Écarlate : Bibliothèque", journalInstanceID = 19, position = { x = 0.82, y = 0.31 } },
    }
    Npc(40, { spawns = { [AREA_ELWYNN] = { { 50, 50 } } } })
    Quest(400, { questLevel = 33, zoneOrSort = World.AREA_MONASTERY, startedBy = { { 40 } } })
    Index(Data)
    local dungeons = Data.Dungeons()
    expectEqual(#dungeons, 1, "l'aile sans quête n'est pas un donjon à part")
    expectEqual(dungeons[1].key, "ej:18")
    expectEqual(#dungeons[1].quests, 1, "la quête du « Monastère écarlate »")
    expectEqual(#dungeons[1].entrances, 2, "l'entrée de l'aile rattachée")
end)

test("donneur dans le donjon : montré à l'entrée, sur la zone et le continent", function()
    local Data = Forever()
    World.entrances[WESTFALL] = { { name = "Les Mortemines", journalInstanceID = 63, position = { x = 0.42, y = 0.72 } } }
    Npc(11, { name = "Prisonnier", spawns = { [World.AREA_DEADMINES] = { { -1, -1 }, { -1, -1 } } } })
    Quest(201, { questLevel = 20, zoneOrSort = World.AREA_DEADMINES, startedBy = { { 11 } } })
    Index(Data)
    local checked = { [201] = true }
    local zone = Data.DungeonOffers(WESTFALL, checked)
    expectEqual(#zone, 1, "une fois, même avec deux apparitions dans l'instance")
    expectNear(zone[1].x, 0.42, "x zone")
    expectNear(zone[1].y, 0.72, "y zone")
    expectEqual(zone[1].inside, true)
    local continent = Data.DungeonOffers(World.EK, checked)
    expectNear(continent[1].x, 0.35 + 0.42 * 0.1, "x continent")
    expectNear(continent[1].y, 0.78 + 0.72 * 0.1, "y continent")
    expectEqual(#Data.DungeonOffers(ELWYNN, checked), 0, "autre zone")
end)

test("Forever : entrées données seulement sur le continent, montrées sur le continent et le monde", function()
    local Data = Forever()
    World.entrances[World.EK] = { { name = "Les Mortemines", journalInstanceID = 63, position = { x = 0.39, y = 0.85 } } }
    Npc(11, { spawns = { [World.AREA_DEADMINES] = { { -1, -1 } } } })
    Quest(201, { questLevel = 20, zoneOrSort = World.AREA_DEADMINES, startedBy = { { 11 } } })
    Index(Data)
    expectEqual(Data.Dungeons()[1].key, "ej:63")
    local checked = { [201] = true }
    local continent = Data.DungeonOffers(World.EK, checked)
    expectNear(continent[1].x, 0.39, "x continent")
    local world = Data.DungeonOffers(World.WORLD, checked)
    expectNear(world[1].x, 0.55 + 0.39 * 0.4, "x monde")
end)

-- ---------------------------------------------------------------------------
-- Noms souples, champs de bataille, raids, suites de quêtes, niveaux

test("noms : « Bassin d'Arathi » et « Bassin Arathi » sont le même lieu", function()
    local Data = Start()
    expectEqual(Data.LooseKey("Bassin d'Arathi"), Data.LooseKey("Bassin Arathi"))
    expectEqual(Data.LooseKey("Profondeurs de Brassenoire"), "profondeurs brassenoire")
    expectEqual(Data.LooseKey("L\226\128\153Arène des Gurubashi"), "arène gurubashi")
    expectEqual(Data.LooseKey("Monastère Écarlate : Bibliothèque"), "monastère écarlate bibliothèque")
end)

test("champ de bataille (API classique du jeu) : quêtes JcJ, pas listé", function()
    local Data = Forever()
    World.battlegrounds = {}
    function GetBattlegroundInfo(index)
        return ({ "Bassin d'Arathi" })[index]
    end
    Npc(30, { spawns = { [AREA_ELWYNN] = { { 30, 30 } } } })
    Quest(400, { questLevel = 20, zoneOrSort = World.AREA_ARATHI_BASIN, startedBy = { { 30 } } })
    Index(Data)
    GetBattlegroundInfo = nil
    expectEqual(Data.pvp[400], true, "quête JcJ")
    expectEqual(#Data.Dungeons(), 0, "pas dans la liste des donjons")
    expectEqual(Data.dungeonStats.battlegrounds, 1)
end)

test("raids à part : icône Raid de l'entrée", function()
    local Data = Forever()
    World.entrances[WESTFALL] = {
        { name = "Les Mortemines", journalInstanceID = 63, atlasName = "Dungeon", position = { x = 0.42, y = 0.72 } },
        { name = "Zul'Gurub", journalInstanceID = 76, atlasName = "Raid", position = { x = 0.1, y = 0.1 } },
    }
    Npc(10, { spawns = { [AREA_WESTFALL] = { { 50, 50 } } } })
    Quest(200, { questLevel = 17, zoneOrSort = World.AREA_DEADMINES, startedBy = { { 10 } } })
    Quest(300, { questLevel = 60, zoneOrSort = World.AREA_ZULGURUB, startedBy = { { 10 } } })
    Index(Data)
    expectEqual(#Data.Dungeons("dungeon"), 1)
    expectEqual(Data.Dungeons("dungeon")[1].name, "Les Mortemines")
    expectEqual(#Data.Dungeons("raid"), 1)
    expectEqual(Data.Dungeons("raid")[1].name, "Zul'Gurub")
end)

-- Un groupe de suites en texte : « début commun: branche / branche ».
local function GroupText(group)
    local branches = {}
    for i, branch in ipairs(group.branches) do
        branches[i] = table.concat(branch, ",")
    end
    local text = table.concat(branches, " / ")
    if #group.prefix > 0 then
        text = table.concat(group.prefix, ",") .. ": " .. text
    end
    return text
end

test("suites de quêtes : une suite par début, dans l'ordre des étapes", function()
    local Data = Forever()
    World.entrances[WESTFALL] = { { name = "Les Mortemines", journalInstanceID = 63, atlasName = "Dungeon", position = { x = 0.42, y = 0.72 } } }
    Npc(10, { spawns = { [AREA_WESTFALL] = { { 50, 50 } } } })
    local D = World.AREA_DEADMINES
    -- 201 → 202 (nextQuestInChain) → 203 (prérequis 202) ; 210 seule.
    Quest(201, { questLevel = 17, zoneOrSort = D, startedBy = { { 10 } }, nextQuestInChain = 202 })
    Quest(202, { questLevel = 18, zoneOrSort = D, startedBy = { { 10 } }, preQuestSingle = { 201 } })
    Quest(203, { questLevel = 20, zoneOrSort = D, startedBy = { { 10 } }, preQuestGroup = { 202 } })
    Quest(210, { questLevel = 19, zoneOrSort = D, startedBy = { { 10 } } })
    Index(Data)
    local chains = Data.Dungeons()[1].chains
    expectEqual(#chains, 2)
    expectEqual(GroupText(chains[1]), "201,202,203")
    expectEqual(GroupText(chains[2]), "210")
end)

test("niveaux d'un donjon : sans les valeurs aberrantes", function()
    local Data = Forever()
    World.entrances[WESTFALL] = { { name = "Les Mortemines", journalInstanceID = 63, atlasName = "Dungeon", position = { x = 0.42, y = 0.72 } } }
    Npc(10, { spawns = { [AREA_WESTFALL] = { { 50, 50 } } } })
    for id, level in pairs({ [201] = 1, [202] = 17, [203] = 18, [204] = 20, [205] = 60 }) do
        Quest(id, { questLevel = level, zoneOrSort = World.AREA_DEADMINES, startedBy = { { 10 } } })
    end
    Index(Data)
    local dungeon = Data.Dungeons()[1]
    expectEqual(dungeon.minLevel, 17)
    expectEqual(dungeon.maxLevel, 20)
end)

-- ---------------------------------------------------------------------------
-- Recherche de groupe : la source des donjons et raids sur Forever

local function GroupFinder()
    local Data = Forever()
    World.activities = {
        [2] = { { 1, "Les Mortemines", 17, 26 }, { 2, "Monastère Écarlate - Bibliothèque", 33, 39 },
            { 3, "Monastère Écarlate - Armurerie", 36, 42 } },
        [114] = { { 10, "Zul'Gurub", 58, 60 }, { 11, "Temple d'Ahn'Qiraj", 60, 60 } },
        [118] = { { 20, "Bassin d'Arathi", 20, 60 } },
    }
    Npc(10, { spawns = { [WESTFALL] = { { 50, 50 } }, [AREA_WESTFALL] = { { 50, 50 } } } })
    return Data
end

test("recherche de groupe : donjons et raids confirmés, avec ses niveaux", function()
    local Data = GroupFinder()
    Quest(200, { questLevel = 1, zoneOrSort = World.AREA_DEADMINES, startedBy = { { 10 } } })
    Quest(300, { questLevel = 60, zoneOrSort = World.AREA_ZULGURUB, startedBy = { { 10 } } })
    Quest(400, { questLevel = 20, zoneOrSort = World.AREA_ARATHI_BASIN, startedBy = { { 10 } } })
    Index(Data)
    local dungeons = Data.Dungeons("dungeon")
    expectEqual(#dungeons, 1)
    expectEqual(dungeons[1].name, "Les Mortemines")
    expectEqual(dungeons[1].key, "lfg:1")
    expectEqual(dungeons[1].minLevel, 17, "niveaux conseillés du jeu, pas ceux des quêtes")
    expectEqual(dungeons[1].maxLevel, 26)
    expectEqual(Data.Dungeons("raid")[1].name, "Zul'Gurub")
    expectEqual(Data.pvp[400], true, "JcJ (catégorie 118)")
    expectEqual(Data.dungeonStats.groupfinder, 5)
end)

test("recherche de groupe : une aile seule confirme son donjon (Temple d'Ahn'Qiraj)", function()
    local Data = GroupFinder()
    Quest(600, { questLevel = 60, zoneOrSort = 3428, startedBy = { { 10 } } }) -- Ahn'Qiraj
    Index(Data)
    local raid = Data.Dungeons("raid")[1]
    expectEqual(raid and raid.name, "Ahn'Qiraj", "confirmé par « Temple d'Ahn'Qiraj »")
    expectEqual(raid.minLevel, 60)
end)

test("raids par leurs quêtes de raid : Cœur du Magma oui, Mont Rochenoire non", function()
    local Data = Forever()
    World.activities = { [2] = { { 1, "Les Mortemines", 17, 26 } } } -- pas de raid proposé à ce niveau
    Npc(10, { spawns = { [AREA_WESTFALL] = { { 50, 50 } } } })
    local RAID = 64
    -- Cœur du Magma : 2 quêtes de raid sur 7 (QuestieDB de Forever).
    for id = 700, 706 do
        Quest(id, { questLevel = 60, zoneOrSort = 2717, startedBy = { { 10 } }, questFlags = id <= 701 and RAID or 0 })
    end
    -- Mont Rochenoire : 2 sur 15, une zone de quêtes, pas un raid.
    for id = 800, 814 do
        Quest(id, { questLevel = 55, zoneOrSort = 25, startedBy = { { 10 } }, questFlags = id <= 801 and RAID or 0 })
    end
    Index(Data)
    local raids = Data.Dungeons("raid")
    expectEqual(#raids, 1)
    expectEqual(raids[1].name, "Cœur du Magma")
    expectEqual(raids[1].key, "area:2717")
    expectEqual(#raids[1].quests, 7)
    expectEqual(raids[1].minLevel, 60)
    expectEqual(Data.dungeonStats.raids, 1)
end)

test("raids : une zone d'instance dès une quête de raid ; jamais un champ de bataille ni un donjon", function()
    local Data = Forever()
    World.activities = {
        [2] = { { 1, "Pic Rochenoire inférieur", 55, 60 } },
        [118] = { { 20, "Bassin Arathi", 20, 60 } },
    }
    Npc(10, { spawns = { [AREA_WESTFALL] = { { 50, 50 } } } })
    Npc(11, { spawns = { [3428] = { { -1, -1 } }, [World.AREA_ARATHI_BASIN] = { { -1, -1 } } } })
    -- Ahn'Qiraj : zone d'instance (donneur dedans), 1 quête de raid sur 10.
    for id = 900, 909 do
        Quest(id, { questLevel = 60, zoneOrSort = 3428, startedBy = { { 11 } }, questFlags = id == 900 and 64 or 0 })
    end
    -- Bassin d'Arathi : beaucoup de quêtes de raid, mais un champ de bataille.
    Quest(950, { questLevel = 60, zoneOrSort = World.AREA_ARATHI_BASIN, startedBy = { { 11 } }, questFlags = 64 })
    Index(Data)
    local raids = Data.Dungeons("raid")
    expectEqual(#raids, 1)
    expectEqual(raids[1].name, "Ahn'Qiraj")
    expectEqual(Data.pvp[950], true, "quête JcJ, pas de raid")
end)

test("Pic Rochenoire : l'aile inférieure en donjon, ses quêtes de raid dans l'aile supérieure (raid)", function()
    local Data = Forever()
    World.activities = {
        [2] = { { 1, "Pic Rochenoire inférieur", 55, 60 } },
        [114] = { { 2, "Pic Rochenoire supérieur", 58, 60 } },
    }
    Npc(10, { spawns = { [AREA_WESTFALL] = { { 50, 50 } } } })
    -- 4 quêtes de raid sur 10 dans la zone « Pic Rochenoire ».
    for id = 1000, 1009 do
        Quest(id, { questLevel = 58, zoneOrSort = 1583, startedBy = { { 10 } }, questFlags = id <= 1003 and 64 or 0 })
    end
    Index(Data)
    local lower, upper = Data.Dungeons("dungeon")[1], Data.Dungeons("raid")[1]
    expectEqual(lower and lower.name, "Pic Rochenoire inférieur")
    expectEqual(#lower.quests, 6)
    expectEqual(upper and upper.name, "Pic Rochenoire supérieur")
    expectEqual(#upper.quests, 4, "les quêtes de raid")
    expectEqual(upper.minLevel, 58)
end)

-- ---------------------------------------------------------------------------
-- Quêtes à faire avant, hors du donjon

test("suite remontée jusqu'à ses prérequis hors du donjon ; un prérequis partagé : un début commun, deux branches", function()
    local Data = Forever()
    World.entrances[WESTFALL] = { { name = "Les Mortemines", journalInstanceID = 63, atlasName = "Dungeon", position = { x = 0.42, y = 0.72 } } }
    Npc(10, { spawns = { [AREA_WESTFALL] = { { 50, 50 } } } })
    local D, W = World.AREA_DEADMINES, World.AREA_WESTFALL
    -- Marche de l'Ouest : 149 → 150 (prérequis), 151 (autre race), 160 annonce 203.
    Quest(149, { questLevel = 14, zoneOrSort = W, startedBy = { { 10 } } })
    Quest(150, { questLevel = 15, zoneOrSort = W, startedBy = { { 10 } }, preQuestSingle = { 149 } })
    Quest(151, { questLevel = 15, zoneOrSort = W, startedBy = { { 10 } }, requiredRaces = 2 })
    Quest(160, { questLevel = 16, zoneOrSort = W, startedBy = { { 10 } }, nextQuestInChain = 203 })
    -- Les Mortemines : 201 et 202 demandent 150 (ou 151, pour les orcs) ; 203 suit 160.
    Quest(201, { questLevel = 17, zoneOrSort = D, startedBy = { { 10 } }, preQuestSingle = { 151, 150 } })
    Quest(202, { questLevel = 18, zoneOrSort = D, startedBy = { { 10 } }, preQuestSingle = { 150 } })
    Quest(203, { questLevel = 19, zoneOrSort = D, startedBy = { { 10 } } })
    Index(Data)
    local chains = Data.Dungeons()[1].chains
    expectEqual(GroupText(chains[1]), "149,150: 201 / 202",
        "le prérequis qui convient (pas 151), le sien ; 202, qui demande aussi 150 : une autre branche après lui")
    expectEqual(GroupText(chains[2]), "160,203", "la quête qui l'annonce")
    expectEqual(#chains, 2)
    expectEqual(#Data.Steps(Data.Dungeons()[1]), 6)
end)

test("suite cochée : son prérequis hors du donjon montré sur la carte, avec le tourbillon", function()
    local Data = Forever()
    World.entrances[WESTFALL] = { { name = "Les Mortemines", journalInstanceID = 63, atlasName = "Dungeon", position = { x = 0.42, y = 0.72 } } }
    Npc(10, { spawns = { [AREA_WESTFALL] = { { 50, 50 } } } })
    Quest(150, { questLevel = 15, zoneOrSort = World.AREA_WESTFALL, startedBy = { { 10 } } })
    Quest(201, { questLevel = 17, zoneOrSort = World.AREA_DEADMINES, startedBy = { { 10 } }, preQuestSingle = { 150 } })
    Index(Data)
    local offers = Data.DungeonOffers(WESTFALL, { [150] = true, [201] = true })
    expectEqual(Ids(offers), "150", "201 attend 150")
    expectEqual(offers[1].dungeon, "Les Mortemines")
end)

test("prérequis partagé plus loin dans la remontée : le début commun s'arrête à lui", function()
    local Data = Forever()
    World.entrances[WESTFALL] = { { name = "Les Mortemines", journalInstanceID = 63, atlasName = "Dungeon", position = { x = 0.42, y = 0.72 } } }
    Npc(10, { spawns = { [AREA_WESTFALL] = { { 50, 50 } } } })
    local D, W = World.AREA_DEADMINES, World.AREA_WESTFALL
    -- 150 (Austrivage) ; 201 demande 150 ; 170 demande 150 ; 202 demande 170.
    Quest(150, { questLevel = 15, zoneOrSort = W, startedBy = { { 10 } } })
    Quest(170, { questLevel = 16, zoneOrSort = W, startedBy = { { 10 } }, preQuestSingle = { 150 } })
    Quest(201, { questLevel = 17, zoneOrSort = D, startedBy = { { 10 } }, preQuestSingle = { 150 } })
    Quest(202, { questLevel = 18, zoneOrSort = D, startedBy = { { 10 } }, preQuestSingle = { 170 } })
    Index(Data)
    local chains = Data.Dungeons()[1].chains
    expectEqual(#chains, 1, "un seul groupe")
    expectEqual(GroupText(chains[1]), "150: 201 / 170,202", "170 suit 150 : il est dans la branche de 202")
end)

test("Monastère Écarlate : quatre ailes, quatre donjons ; chaque quête à l'aile de ses cibles", function()
    local Data = Forever()
    World.activities = { [2] = {
        { 1, "Monastère Écarlate - Cimetière", 30, 38 }, { 2, "Monastère Écarlate - Bibliothèque", 33, 40 },
        { 3, "Monastère Écarlate - Armurerie", 36, 42 }, { 4, "Monastère Écarlate - Cathédrale", 38, 46 },
    } }
    Npc(10, { spawns = { [AREA_WESTFALL] = { { 50, 50 } } } })
    Npc(20, { maxLevel = 33 }) -- Nancy Vishas
    Npc(21, { maxLevel = 34 }) -- Loksey
    Npc(22, { maxLevel = 42 }) -- Whitemane
    World.db.items[900] = { npcDrops = { 20 } } -- anneau de Vorrel
    World.db.items[901] = { npcDrops = { 22, 21 } } -- cœur zélé
    local M = World.AREA_MONASTERY
    Quest(500, { questLevel = 33, zoneOrSort = M, startedBy = { { 10 } }, objectives = { nil, nil, { { 900 } } } })
    Quest(501, { questLevel = 40, zoneOrSort = M, startedBy = { { 10 } }, objectives = { { { 21 }, { 22 } } } })
    Quest(502, { questLevel = 33, zoneOrSort = M, startedBy = { { 10 } }, objectives = { nil, nil, { { 901 } } } })
    Quest(503, { questLevel = 36, zoneOrSort = M, startedBy = { { 10 } } })
    Index(Data)
    local wings = {}
    for _, dungeon in ipairs(Data.Dungeons("dungeon")) do
        local ids = {}
        for i, questID in ipairs(dungeon.quests) do
            ids[i] = questID
        end
        table.sort(ids)
        wings[#wings + 1] = dungeon.name .. "=" .. table.concat(ids, ",")
    end
    expectEqual(table.concat(wings, " | "), table.concat({
        "Monastère Écarlate - Cimetière=500,502",
        "Monastère Écarlate - Bibliothèque=503",
        "Monastère Écarlate - Armurerie=",
        "Monastère Écarlate - Cathédrale=501",
    }, " | "), "Vorrel (PNJ 33) et le cœur (premier PNJ 34) au Cimetière, Whitemane (42) à la Cathédrale, sans cible : niveau 36")
end)

test("ailes aux mêmes niveaux : on ne peut pas les départager, elles restent ensemble", function()
    local Data = Forever()
    World.activities = { [2] = { { 1, "Stratholme - Vivante", 58, 60 }, { 2, "Stratholme - Morte", 58, 60 } } }
    Npc(10, { spawns = { [AREA_WESTFALL] = { { 50, 50 } } } })
    Quest(600, { questLevel = 60, zoneOrSort = 2017, startedBy = { { 10 } } })
    Index(Data)
    expectEqual(#Data.Dungeons("dungeon"), 1)
    expectEqual(Data.Dungeons("dungeon")[1].name, "Stratholme")
end)

test("cité Submergée : une suite hors du donjon, puis deux quêtes du donjon en branches", function()
    local Data = Forever()
    World.entrances[WESTFALL] = { { name = "Les Mortemines", journalInstanceID = 63, atlasName = "Dungeon", position = { x = 0.42, y = 0.72 } } }
    Npc(10, { spawns = { [AREA_WESTFALL] = { { 50, 50 } } } })
    local D, W = World.AREA_DEADMINES, World.AREA_WESTFALL
    -- 140 > 141 > 142 (Austrivage) ; 201 et 202, dans le donjon, demandent 142.
    Quest(140, { questLevel = 14, zoneOrSort = W, startedBy = { { 10 } }, nextQuestInChain = 141 })
    Quest(141, { questLevel = 15, zoneOrSort = W, startedBy = { { 10 } }, preQuestSingle = { 140 }, nextQuestInChain = 142 })
    Quest(142, { questLevel = 16, zoneOrSort = W, startedBy = { { 10 } }, preQuestSingle = { 141 } })
    Quest(201, { questLevel = 17, zoneOrSort = D, startedBy = { { 10 } }, preQuestSingle = { 142 } })
    Quest(202, { questLevel = 17, zoneOrSort = D, startedBy = { { 10 } }, preQuestSingle = { 142 } })
    -- 203 demande 141 : la branche part plus tôt, le début commun s'arrête à 141.
    Quest(203, { questLevel = 18, zoneOrSort = D, startedBy = { { 10 } }, preQuestSingle = { 141 } })
    Index(Data)
    local chains = Data.Dungeons()[1].chains
    expectEqual(#chains, 1)
    expectEqual(GroupText(chains[1]), "140,141: 142,201 / 142,202 / 203")
    expectEqual(table.concat(Data.GroupSteps(chains[1]), ","), "140,141,142,201,202,203", "chaque étape une fois")
end)

test("zone dont le nom n'est pas celui de sa carte : ses quêtes y sont (Sombrivage)", function()
    expectEqual(C_Map.GetMapInfo(World.WESTFALL).name == C_Map.GetAreaInfo(World.AREA_WESTFALL), false, "noms différents")
    local Data = Start()
    Npc(1, { spawns = { [World.AREA_WESTFALL] = { { 30, 50 } } } })
    Quest(100, { startedBy = { { 1 } } })
    Index(Data)
    expectEqual(#Data.OffersOnMap(World.WESTFALL), 1)
end)

test("quête en plusieurs exemplaires (Le Décapeur 5200 !) : une seule suite, l'état de la copie faite", function()
    local Data = Start()
    Deadmines()
    -- Deux machines, deux étapes : 210 ou 211, puis 212 ou 213.
    local function Machine(questID, giver, name, other, previous)
        Npc(giver, { name = "Machine " .. giver, spawns = { [AREA_WESTFALL] = { { giver, 50 } } } })
        Quest(questID, { name = name, questLevel = 18, zoneOrSort = World.AREA_DEADMINES, startedBy = { { giver } },
            exclusiveTo = { other }, preQuestSingle = previous })
    end
    Machine(210, 20, "Le Décapeur", 211)
    Machine(211, 21, "Le Décapeur", 210)
    Machine(212, 20, "Le Décapeur encore", 213, { 210, 211 })
    Machine(213, 21, "Le Décapeur encore", 212, { 210, 211 })
    -- Exclusives, mais de noms différents : deux vraies quêtes.
    Machine(214, 20, "Un choix", 215)
    Machine(215, 21, "L'autre choix", 214)
    Index(Data)
    local dungeon = Data.Dungeons()[1]
    expectEqual(#dungeon.chains, 5, "les Mortemines (2), la machine (1), le choix (2)")
    expectEqual(table.concat(Data.Steps(dungeon), ","), "200,210,212,214,215,201")
    local checked = { [210] = true, [212] = true }
    expectEqual(#Data.DungeonOffers(WESTFALL, checked), 1, "une machine sur la carte")
    World.player.completed[211] = true -- faite à l'autre machine
    local Status = Data.StatusReader()
    expectEqual(Status(210), "done")
    expectEqual(Status(212), "available")
    World.player.log = { 213 }
    expectEqual(Data.StatusReader()(212), "active", "la copie prise")
end)
