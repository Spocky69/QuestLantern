-- Tests des quêtes en cours sur la carte (MapPins.lua), avec l'addon entier
-- chargé et une fausse carte du monde (ui.lua) : repères, icônes du jeu,
-- regroupement au zoom, infobulle, clic, événements.

dofile(TESTS_ROOT .. "/fixtures.lua")
dofile(TESTS_ROOT .. "/ui.lua")
local quest = World.quest
local EK, ELWYNN, WESTFALL = World.EK, World.ELWYNN, World.WESTFALL

local Start = UI.start

local function Refresh(map)
    map.providers[1]:RefreshAllData()
    return UI.pins(map)
end

-- ---------------------------------------------------------------------------
-- Tests

test("chargement : réglages par défaut, branché une fois sur la carte", function()
    local ns, map = Start()
    expectEqual(QuestLanternDB.enabled, true, "quêtes en cours")
    expectEqual(QuestLanternDB.available, true, "quêtes disponibles")
    expectEqual(QuestLanternDB.trivial, false, "pas les grises")
    expectEqual(#map.providers, 4, "quêtes en cours, quêtes disponibles, lueur, point de destination")
    expectEqual(map.providers[1], ns.Provider)
    expectEqual(map.providers[2], ns.OfferProvider)
    UI.fire("ADDON_LOADED", "Blizzard_WorldMap")
    expectEqual(#map.providers, 4, "pas deux fois")
    expectEqual(ns.attached, true)
    expectEqual(QuestLanternMapButton ~= nil, true, "bouton sur la carte")
    expectEqual(UI.pendingTimers(), 0, "sans QuestieDB, pas de lecture de base programmée")
end)

test("continent : un repère par quête, avec les icônes du jeu", function()
    local _, map = Start()
    World.questsOn[ELWYNN] = { quest(100, 0.5, 0.5) }
    World.questsOn[WESTFALL] = { quest(101, 0.5, 0.5) }
    World.complete[101] = true
    World.logIndex[100], World.logIndex[101] = 1, 2
    local pins = Refresh(map)
    expectEqual(#pins, 2)
    expectEqual(pins[1].Normal.atlas, "UI-QuestPoi-QuestNumber", "fond")
    expectEqual(pins[1].Icon.atlas, "Quest-In-Progress-Icon-yellow", "en cours")
    expectEqual(pins[2].Icon.atlas, "UI-QuestIcon-TurnIn-Normal", "à rendre")
    expectEqual(pins[1].Count.shown, false, "pas de nombre pour une quête seule")
    expectEqual(pins[1].frameLevel, "PIN_FRAME_LEVEL_ACTIVE_QUEST")
    expectNear(pins[1].x, 0.45, "x sur le continent")
    expectEqual(pins[1].scaling[2], 1, "taille fixe à l'écran")
end)

test("quête suivie : fond et icône de la quête suivie du jeu", function()
    local _, map = Start()
    World.questsOn[ELWYNN] = { quest(100, 0.5, 0.5) }
    World.superTracked = 100
    local pins = Refresh(map)
    expectEqual(pins[1].Normal.atlas, "UI-QuestPoi-QuestNumber-SuperTracked")
    expectEqual(pins[1].Icon.atlas, "Quest-In-Progress-Icon-Brown")
    expectEqual(pins[1].frameLevel, "PIN_FRAME_LEVEL_SUPER_TRACKED_QUEST")
end)

test("icônes qui se chevauchent : une seule, avec le nombre, et l'infobulle les liste", function()
    local _, map = Start()
    World.questsOn[ELWYNN] = { quest(100, 0.5, 0.5), quest(101, 0.6, 0.5) } -- 10 px d'écart
    World.logIndex[100], World.logIndex[101] = 1, 2
    World.titles[100], World.titles[101] = "Les loups", "Le colis"
    World.objectives[1] = { { "Loup tué : 3/8", false }, { "Croc : 2/2", true } }
    World.complete[101] = true
    local pins = Refresh(map)
    expectEqual(#pins, 1)
    expectEqual(pins[1].Count.shown, true)
    expectEqual(pins[1].Count.text, "2")
    pins[1]:OnMouseEnter()
    expectEqual(pins[1].Highlight.shown, true, "survol")
    local lines = GameTooltip.lines
    expectEqual(lines[1], "[Quest-In-Progress-Icon-yellow] Les loups")
    expectEqual(lines[2], "- Loup tué : 3/8", "objectif restant seulement")
    expectEqual(lines[4], "[UI-QuestIcon-TurnIn-Normal] Le colis")
    expectEqual(#lines, 4, "pas d'objectifs pour une quête à rendre")
    pins[1]:OnMouseLeave()
    expectEqual(GameTooltip.shown, false)
end)

test("une seule quête : l'infobulle du jeu, sans icône devant le titre", function()
    local _, map = Start()
    World.questsOn[ELWYNN] = { quest(100, 0.5, 0.5) }
    World.logIndex[100] = 1
    World.titles[100] = "Les loups"
    World.objectives[1] = { { "Loup tué : 3/8", false } }
    Refresh(map)[1]:OnMouseEnter()
    expectEqual(GameTooltip.lines[1], "Les loups")
    expectEqual(GameTooltip.lines[2], "- Loup tué : 3/8")
end)

test("zoom : les icônes se séparent, et rien n'est redessiné sans changement", function()
    local _, map = Start()
    World.questsOn[ELWYNN] = { quest(100, 0.5, 0.5), quest(101, 0.6, 0.5) }
    expectEqual(#Refresh(map), 1, "dézoomé")
    local rebuilds = map.rebuilds
    Refresh(map)
    expectEqual(map.rebuilds, rebuilds, "même affichage, pas redessiné")
    map.scale = 4
    map.providers[1]:OnCanvasScaleChanged()
    map.providers[1]:OnCanvasScaleChanged()
    expectEqual(UI.pendingTimers(), 1, "un seul calcul pour plusieurs demandes")
    UI.runTimers()
    expectEqual(#UI.pins(map), 2, "zoomé")
end)

test("événements du journal : la carte ouverte se met à jour", function()
    local _, map = Start()
    Refresh(map)
    expectEqual(#UI.pins(map), 0)
    World.questsOn[ELWYNN] = { quest(100, 0.5, 0.5) }
    UI.fire("QUEST_LOG_UPDATE")
    UI.fire("QUEST_POI_UPDATE")
    UI.runTimers()
    expectEqual(#UI.pins(map), 1)
    UI.fire("CVAR_UPDATE", "autreOption")
    expectEqual(UI.pendingTimers(), 0, "autre option du jeu : rien")
    World.cvarPOI = false
    UI.fire("CVAR_UPDATE", "questPOI")
    UI.runTimers()
    expectEqual(#UI.pins(map), 0, "option « quêtes sur la carte » coupée")
end)

test("clic gauche : la carte de la zone de la quête", function()
    local _, map = Start()
    World.questsOn[WESTFALL] = { quest(100, 0.5, 0.5) }
    local pin = Refresh(map)[1]
    pin:OnMouseClickAction("RightButton")
    expectEqual(map.mapID, EK, "clic droit : laissé à la carte")
    pin:OnMouseClickAction("LeftButton")
    expectEqual(map.mapID, WESTFALL)
    expectEqual(#UI.pins(map), 0, "carte de zone : le jeu montre ses repères")
end)
