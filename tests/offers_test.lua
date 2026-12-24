-- Tests des quêtes disponibles sur la carte de zone (Offers.lua), avec
-- l'addon entier, une fausse carte du monde (ui.lua) et une fausse QuestieDB.

dofile(TESTS_ROOT .. "/fixtures.lua")
dofile(TESTS_ROOT .. "/ui.lua")
local ELWYNN, AREA_ELWYNN = World.ELWYNN, World.AREA_ELWYNN

local function Npc(id, fields)
    World.db.npcs[id] = fields
end

local function Quest(id, fields)
    World.db.quests[id] = fields
end

-- L'addon connecté avec QuestieDB, la carte d'Elwynn ouverte ; quests()
-- remplit la base avant que l'addon la lise.
local function Start(quests)
    local ns, map = UI.start(true)
    quests()
    map.mapID = World.ELWYNN
    UI.runTimers() -- lecture de la base programmée à la connexion
    UI.runOnUpdate()
    UI.runTimers()
    return ns, map
end

local function Offers(map)
    map.providers[2]:RefreshAllData()
    return UI.pins(map, OFFER_PIN)
end

local function Wolves()
    Npc(1, { name = "Maréchal Dughan", spawns = { [AREA_ELWYNN] = { { 42, 66 } } } })
    Quest(100, { name = "Les loups", questLevel = 8, startedBy = { { 1 } } })
end

-- ---------------------------------------------------------------------------

test("connexion : la base est lue en tâche de fond, puis les « ! » paraissent", function()
    local ns, map = Start(Wolves)
    local pins = UI.pins(map, OFFER_PIN)
    expectEqual(#pins, 1, "un « ! »")
    expectEqual(ns.Data.index ~= nil, true, "index prêt")
    expectNear(pins[1].x, 0.42, "x")
    expectNear(pins[1].y, 0.66, "y")
    expectEqual(pins[1].Icon.atlas, "QuestNormal", "« ! » du jeu")
    expectEqual(pins[1].Icon.alpha, 1)
    expectEqual(pins[1].Count.shown, false)
    expectEqual(pins[1].frameLevel, "PIN_FRAME_LEVEL_QUEST_OFFER")
end)

test("carte ouverte avant la fin de la lecture : les « ! » arrivent ensuite", function()
    local _, map = UI.start(true)
    Wolves()
    map.mapID = ELWYNN
    expectEqual(#Offers(map), 0, "base pas encore lue")
    UI.runOnUpdate()
    UI.runTimers()
    expectEqual(#UI.pins(map, OFFER_PIN), 1)
end)

test("même donneur : un seul « ! » avec le nombre ; l'infobulle par donneur", function()
    local _, map = Start(function()
        Wolves()
        Quest(101, { name = "Le colis", questLevel = 9, startedBy = { { 1 } } })
    end)
    local pins = Offers(map)
    expectEqual(#pins, 1)
    expectEqual(pins[1].Count.text, "2")
    pins[1]:OnMouseEnter()
    local lines = GameTooltip.lines
    expectEqual(lines[1], "Maréchal Dughan", "le donneur")
    expectEqual(GameTooltip.colors[1], 1, "en blanc")
    expectEqual(lines[2], "[QuestNormal] [8] Les loups")
    expectEqual(GameTooltip.colors[2], 8, "couleur de difficulté du niveau 8")
    expectEqual(lines[3], "[QuestNormal] [9] Le colis")
    expectEqual(lines[4], "Clic : point de destination")
end)

test("donneur qui voyage : l'infobulle le dit ; pas pour quelques pas", function()
    local _, map = Start(function()
        Npc(1, { name = "Cork", spawns = { [AREA_ELWYNN] = { { 20, 20 } } },
            waypoints = { [AREA_ELWYNN] = { { { 20, 20 }, { 21, 40 }, { 22, 60 } } } } })
        Npc(2, { name = "Garde", spawns = { [AREA_ELWYNN] = { { 80, 80 } } },
            waypoints = { [AREA_ELWYNN] = { { { 80, 80 }, { 83, 82 } } } } })
        Quest(100, { name = "Gardes du corps", questLevel = 8, startedBy = { { 1 } } })
        Quest(101, { name = "La ronde", questLevel = 9, startedBy = { { 2 } } })
    end)
    local pins = Offers(map)
    expectEqual(#pins, 2)
    local titles = {}
    for i, pin in ipairs(pins) do
        pin:OnMouseEnter()
        titles[i] = GameTooltip.lines[1]
    end
    table.sort(titles)
    expectEqual(titles[1], "Cork |cff808080(se déplace)|r")
    expectEqual(titles[2], "Garde")
end)

test("quête répétable : le « ! » bleu du jeu", function()
    local _, map = Start(function()
        Npc(1, { spawns = { [AREA_ELWYNN] = { { 50, 50 } } } })
        Quest(100, { specialFlags = 1, startedBy = { { 1 } } })
    end)
    expectEqual(Offers(map)[1].Icon.atlas, "UI-QuestPoiRecurring-QuestBang")
end)

test("quêtes grises : avec l'option, le « ! » en gris", function()
    local ns, map = Start(function()
        Npc(1, { spawns = { [AREA_ELWYNN] = { { 50, 50 } } } })
        Quest(100, { questLevel = 2, startedBy = { { 1 } } })
    end)
    expectEqual(#Offers(map), 0, "cachées par défaut")
    ns.SetOption("trivial", true)
    local pins = UI.pins(map, OFFER_PIN)
    expectEqual(#pins, 1)
    expectEqual(pins[1].Icon.desaturated, true)
    expectEqual(pins[1].Icon.alpha, 0.8)
end)

test("clic : point de destination du jeu sur le donneur, puis retiré", function()
    local _, map = Start(Wolves)
    local pin = Offers(map)[1]
    pin:OnMouseClickAction("RightButton")
    expectEqual(World.userWaypoint, nil, "clic droit : laissé à la carte")
    pin:OnMouseClickAction("LeftButton")
    expectEqual(World.userWaypoint.uiMapID, ELWYNN)
    expectNear(World.userWaypoint.position.x, 0.42, "x")
    expectEqual(World.trackingUserWaypoint, true, "suivi par la flèche du jeu")
    pin:OnMouseClickAction("LeftButton")
    expectEqual(World.userWaypoint, nil, "second clic")
end)

test("quête acceptée : son « ! » disparaît", function()
    local _, map = Start(Wolves)
    expectEqual(#Offers(map), 1)
    World.player.log = { 100 }
    UI.fire("QUEST_ACCEPTED", 100)
    UI.runTimers()
    expectEqual(#UI.pins(map, OFFER_PIN), 0)
end)

test("seulement sur la carte de zone, et selon l'option", function()
    local ns, map = Start(Wolves)
    map:SetMapID(World.EK)
    expectEqual(#UI.pins(map, OFFER_PIN), 0, "continent")
    map:SetMapID(ELWYNN)
    expectEqual(#UI.pins(map, OFFER_PIN), 1, "retour sur la zone")
    ns.SetOption("available", false)
    expectEqual(#UI.pins(map, OFFER_PIN), 0, "option coupée")
end)

test("toutes les cartes : les « ! » aussi sur le continent ; un clic ouvre la carte de la zone", function()
    local ns, map = Start(Wolves)
    map:SetMapID(World.EK)
    ns.SetOption("everywhere", true)
    local pins = UI.pins(map, OFFER_PIN)
    expectEqual(#pins, 1, "continent")
    expectNear(pins[1].x, 0.4 + 0.42 * 0.1, "Elwynn sur le continent")
    pins[1]:OnMouseEnter()
    expectEqual(GameTooltip.lines[#GameTooltip.lines], "Clic : carte de la zone")
    pins[1]:OnMouseClickAction("LeftButton")
    expectEqual(map.mapID, ELWYNN, "carte de la zone")
    expectEqual(World.userWaypoint, nil, "pas de point de destination")
    map:SetMapID(World.WORLD)
    expectEqual(#UI.pins(map, OFFER_PIN), 1, "monde")
    ns.SetOption("available", false)
    expectEqual(#UI.pins(map, OFFER_PIN), 0, "sans les quêtes disponibles, rien")
end)

test("beaucoup de quêtes au même endroit : sur le continent, l'infobulle s'arrête à dix", function()
    local ns, map = Start(function()
        Npc(1, { name = "Maréchal Dughan", spawns = { [AREA_ELWYNN] = { { 42, 66 } } } })
        for questID = 100, 112 do
            Quest(questID, { name = "Quête " .. questID, questLevel = 8, startedBy = { { 1 } } })
        end
    end)
    local pin = Offers(map)[1]
    expectEqual(pin.Count.text, "13")
    pin:OnMouseEnter()
    expectEqual(#GameTooltip.lines, 15, "carte de zone : le donneur, les treize quêtes, le clic")
    ns.SetOption("everywhere", true)
    map:SetMapID(World.EK)
    UI.pins(map, OFFER_PIN)[1]:OnMouseEnter()
    local lines = GameTooltip.lines
    expectEqual(#lines, 14, "le donneur, dix quêtes, une ligne vide, le reste, le clic")
    expectEqual(lines[11], "[QuestNormal] [8] Quête 109")
    expectEqual(lines[13], "et 3 de plus")
end)

test("haut niveau : « ! » rouge, l'infobulle dit le niveau requis", function()
    local ns, map = Start(function()
        Npc(1, { name = "Maréchal Dughan", spawns = { [AREA_ELWYNN] = { { 42, 66 } } } })
        Quest(100, { name = "Les ogres", questLevel = 14, requiredLevel = 12, startedBy = { { 1 } } })
    end)
    expectEqual(#Offers(map), 0, "cachées par défaut")
    ns.SetOption("high", true)
    local pin = UI.pins(map, OFFER_PIN)[1]
    expectNear(pin.Icon.vertexColor[2], 70 / 255, "rouge")
    expectEqual(pin.Icon.desaturated, false)
    pin:OnMouseEnter()
    expectEqual(GameTooltip.lines[2], "[QuestNormal] [14] Les ogres (niveau 12 requis)")
    World.player.level = 12
    UI.fire("PLAYER_LEVEL_UP", 12)
    UI.runTimers()
    pin = UI.pins(map, OFFER_PIN)[1]
    expectEqual(pin.Icon.vertexColor[2], 1, "niveau atteint : jaune")
    pin:OnMouseEnter()
    expectEqual(GameTooltip.lines[2], "[QuestNormal] [14] Les ogres")
end)

test("zoom : les icônes sont regroupées sans chercher les quêtes à nouveau", function()
    local ns, map = Start(function()
        Npc(1, { spawns = { [AREA_ELWYNN] = { { 50, 50 } } } })
        Npc(2, { spawns = { [AREA_ELWYNN] = { { 51, 50 } } } })
        Quest(100, { questLevel = 8, startedBy = { { 1 } } })
        Quest(101, { questLevel = 8, startedBy = { { 2 } } })
    end)
    expectEqual(#Offers(map), 1, "réunies")
    local searches, Search = 0, ns.Data.OffersOnMap
    ns.Data.OffersOnMap = function(...)
        searches = searches + 1
        return Search(...)
    end
    map.scale = 10
    map.providers[2]:OnCanvasScaleChanged()
    UI.runTimers()
    expectEqual(#UI.pins(map, OFFER_PIN), 2, "séparées par le zoom")
    expectEqual(searches, 0, "rien recalculé")
    -- Une quête prise pendant le zoom : là, il faut chercher.
    World.player.log = { 100 }
    map.providers[2]:OnCanvasScaleChanged()
    UI.fire("QUEST_ACCEPTED", 100)
    UI.runTimers()
    expectEqual(#UI.pins(map, OFFER_PIN), 1)
    expectEqual(searches, 1)
end)

test("donjon coché : son donneur sur le continent, l'infobulle nomme le donjon", function()
    local ns, map = Start(function()
        Npc(10, { name = "Gryan", spawns = { [World.AREA_WESTFALL] = { { 50, 50 } } } })
        Quest(200, { name = "Le Défias rouge", questLevel = 17, zoneOrSort = World.AREA_DEADMINES, startedBy = { { 10 } } })
    end)
    map:SetMapID(World.EK)
    expectEqual(#UI.pins(map, OFFER_PIN), 0, "rien de coché : pas de « ! » sur le continent")
    ns.SetQuestSelected(200, true)
    local pins = UI.pins(map, OFFER_PIN)
    expectEqual(#pins, 1)
    expectNear(pins[1].x, 0.40, "Marche de l'Ouest sur le continent")
    pins[1]:OnMouseEnter()
    expectEqual(GameTooltip.lines[1], "Gryan")
    expectEqual(GameTooltip.lines[2], "[QuestNormal] [17] Le Défias rouge")
    expectEqual(GameTooltip.lines[3], "      [Dungeon] Les Mortemines")
end)

test("donneur dans le donjon : à l'entrée, l'infobulle le dit", function()
    local ns, map = Start(function()
        World.noDungeonMaps = true
        World.entrances[World.WESTFALL] = { { name = "Les Mortemines", journalInstanceID = 63, position = { x = 0.42, y = 0.72 } } }
        Npc(11, { name = "Prisonnier", spawns = { [World.AREA_DEADMINES] = { { -1, -1 } } } })
        Quest(201, { name = "Évasion", questLevel = 20, zoneOrSort = World.AREA_DEADMINES, startedBy = { { 11 } } })
    end)
    map:SetMapID(World.WESTFALL)
    ns.SetQuestSelected(201, true)
    local pins = UI.pins(map, OFFER_PIN)
    expectEqual(#pins, 1)
    expectNear(pins[1].x, 0.42, "à l'entrée")
    pins[1]:OnMouseEnter()
    expectEqual(GameTooltip.lines[3], "      [Dungeon] Les Mortemines (dans le donjon)")
end)

-- ---------------------------------------------------------------------------
-- Icône des quêtes de donjon

local function DeadminesEntrance(atlas)
    World.noDungeonMaps = true
    World.entrances[World.WESTFALL] = {
        { name = "Les Mortemines", journalInstanceID = 63, atlasName = atlas, position = { x = 0.42, y = 0.72 } },
    }
    Npc(10, { name = "Gryan", spawns = { [World.AREA_WESTFALL] = { { 50, 50 } } } })
    Quest(200, { name = "Le Défias rouge", questLevel = 17, zoneOrSort = World.AREA_DEADMINES, startedBy = { { 10 } } })
end

test("quête de donjon : le « ! » avec le petit tourbillon de l'entrée, même sans cocher le donjon", function()
    local _, map = Start(function()
        DeadminesEntrance("Dungeon")
    end)
    map:SetMapID(World.WESTFALL)
    local pins = UI.pins(map, OFFER_PIN)
    expectEqual(#pins, 1)
    expectEqual(pins[1].Swirl.shown, true, "tourbillon")
    expectEqual(pins[1].Swirl.atlas, "Dungeon")
    expectEqual(pins[1].Icon.shown, true, "le « ! » ordinaire, à la même taille")
    expectEqual(pins[1].Icon.atlas, "QuestNormal")
    pins[1]:OnMouseEnter()
    expectEqual(GameTooltip.lines[3], "      [Dungeon] Les Mortemines")
end)

test("quête de raid : l'icône que la carte donne à l'entrée du raid", function()
    local _, map = Start(function()
        DeadminesEntrance("Raid")
    end)
    map:SetMapID(World.WESTFALL)
    expectEqual(UI.pins(map, OFFER_PIN)[1].Swirl.atlas, "Raid")
end)

test("même donneur, quête de zone et quête de donjon : le tourbillon, avec le nombre", function()
    local _, map = Start(function()
        DeadminesEntrance(nil)
        Quest(203, { name = "Les gnolls", questLevel = 15, startedBy = { { 10 } } })
    end)
    map:SetMapID(World.WESTFALL)
    local pins = UI.pins(map, OFFER_PIN)
    expectEqual(#pins, 1)
    expectEqual(pins[1].Swirl.atlas, "Dungeon", "icône par défaut")
    expectEqual(pins[1].Count.text, "2")
end)

test("quête ordinaire : le « ! » du jeu, sans tourbillon", function()
    local _, map = Start(Wolves)
    local pin = Offers(map)[1]
    expectEqual(pin.Icon.shown, true)
    expectEqual(pin.Swirl.shown, false)
end)

test("donneur à plusieurs positions voisines : un seul « ! » ; loin, un autre", function()
    local _, map = Start(function()
        Npc(1, { name = "Alonso", spawns = { [AREA_ELWYNN] = { { 42, 69.2 }, { 43.4, 70.4 }, { 43.4, 70.6 }, { 80, 20 } } } })
        Quest(100, { name = "Les loups", questLevel = 8, startedBy = { { 1 } } })
        Quest(101, { name = "Les ours", questLevel = 8, startedBy = { { 1 } } })
    end)
    local pins = UI.pins(map, OFFER_PIN)
    expectEqual(#pins, 2)
    expectEqual(#pins[1].offers, 2, "les deux quêtes ensemble")
end)

test("quêtes d'une autre saison : absentes dans toutes les langues ; leurs voisines : présentes", function()
    local _, map = Start(function()
        Npc(1, { name = "Alonso", spawns = { [AREA_ELWYNN] = { { 42, 69.2 } } } })
        for _, questID in ipairs({ 78132, 78134, 81747, 81874, 82662 }) do
            Quest(questID, { name = "Season " .. questID, questLevel = 8, startedBy = { { 1 } } })
        end
        for _, questID in ipairs({ 78088, 78135, 79953, 81790, 81951, 84180 }) do
            Quest(questID, { name = "Forever " .. questID, questLevel = 8, startedBy = { { 1 } } })
        end
    end)
    local pins = UI.pins(map, OFFER_PIN)
    expectEqual(#pins, 1)
    expectEqual(#pins[1].offers, 6)
end)
