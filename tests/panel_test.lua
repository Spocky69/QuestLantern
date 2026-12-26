-- Tests du volet des quêtes de donjon (DungeonPanel.lua) : bouton dans la
-- barre de titre de la carte, volet à sa droite, onglets Donjons et Raids,
-- une ligne par suite de quêtes.

dofile(TESTS_ROOT .. "/fixtures.lua")
dofile(TESTS_ROOT .. "/ui.lua")

local function Npc(id, fields)
    World.db.npcs[id] = fields
end

local function Quest(id, fields)
    World.db.quests[id] = fields
end

-- Forever : Les Mortemines, avec une suite de trois quêtes (la première
-- faite) et une quête seule bloquée au niveau 30 ; Zul'Gurub (raid) ; le
-- Tram et le Bassin d'Arathi, repérés dans QuestieDB seule.
local function World1()
    World.noDungeonMaps = true
    World.player.level = 20
    World.entrances[World.WESTFALL] = {
        { name = "Les Mortemines", journalInstanceID = 63, atlasName = "Dungeon", position = { x = 0.42, y = 0.72 } },
        { name = "Zul'Gurub", journalInstanceID = 76, atlasName = "Raid", position = { x = 0.1, y = 0.1 } },
    }
    Npc(10, { name = "Gryan", spawns = { [World.AREA_WESTFALL] = { { 50, 50 } } } })
    Npc(11, { name = "Prisonnier", spawns = { [World.AREA_DEADMINES] = { { -1, -1 } } } })
    Npc(20, { name = "Zanza", spawns = { [World.AREA_ZULGURUB] = { { -1, -1 } } } })
    Npc(30, { name = "Sentinelle", spawns = { [World.AREA_ARATHI_BASIN] = { { -1, -1 } } } })
    local D = World.AREA_DEADMINES
    Quest(200, { name = "Le Défias rouge", questLevel = 17, zoneOrSort = D, startedBy = { { 10 } }, nextQuestInChain = 201 })
    Quest(201, { name = "Évasion", questLevel = 18, zoneOrSort = D, startedBy = { { 11 } }, preQuestSingle = { 200 } })
    Quest(202, { name = "La fin des Défias", questLevel = 20, zoneOrSort = D, startedBy = { { 10 } }, preQuestSingle = { 201 } })
    Quest(210, { name = "Le chef", questLevel = 30, requiredLevel = 30, zoneOrSort = D, startedBy = { { 10 } } })
    Quest(300, { name = "Le cœur de Hakkar", questLevel = 60, zoneOrSort = World.AREA_ZULGURUB, startedBy = { { 20 } } })
    Quest(400, { name = "Le Bassin", questLevel = 20, zoneOrSort = World.AREA_ARATHI_BASIN, startedBy = { { 30 } } })
    World.player.completed[200] = true
end

local function Start(setup)
    local ns, map = UI.start(true)
    World1()
    if setup then
        setup()
    end
    UI.runTimers()
    UI.runOnUpdate()
    UI.runTimers()
    return ns, map
end

local function Click(button)
    button.scripts.OnClick(button)
end

local function Header(Panel, name)
    for _, header in ipairs(Panel.headerRows) do
        if header.shown and header.headerText and header.headerText:find(name, 1, true) then
            return header
        end
    end
end

local function Rows(Panel)
    local rows = {}
    for _, row in ipairs(Panel.chainRows) do
        if row.shown then
            rows[#rows + 1] = row
        end
    end
    return rows
end

local function Point(frame)
    return frame.points and frame.points[#frame.points]
end

local function Open(ns)
    Click(QuestLanternDungeonButton)
    local Panel = ns.DungeonPanel
    local header = Header(Panel, "Les Mortemines")
    if header then
        header.clickHandler(header, "LeftButton")
    end
    return Panel
end

-- ---------------------------------------------------------------------------
-- Bouton et place du volet

test("bouton : dans la barre de titre, à gauche de l'icône de Forever Auction", function()
    local ns = Start()
    UI.loaded.ForeverAuction = true
    ns.DungeonPanel.PlaceButton()
    local point = Point(QuestLanternDungeonButton)
    expectEqual(point[1], "RIGHT")
    expectEqual(point[2], WorldMapFrame.BorderFrame.MaximizeMinimizeFrame, "à gauche du bouton agrandir")
    expectEqual(point[4], -24, "et de l'oreille de Forever Auction (20 + 2)")
    expectEqual(QuestLanternDungeonButton.Icon.atlas, "Dungeon", "le tourbillon")
end)

test("bouton : sans Forever Auction, juste à gauche du bouton agrandir", function()
    local ns = Start()
    ns.DungeonPanel.PlaceButton()
    expectEqual(Point(QuestLanternDungeonButton)[4], -2)
end)

test("clic : le volet s'ouvre à droite de la carte, et reste ouvert avec elle", function()
    local ns, map = Start()
    expectEqual(QuestLanternDungeonPanel.shown, false, "fermé d'office")
    Click(QuestLanternDungeonButton)
    expectEqual(QuestLanternDungeonPanel.shown, true)
    local point = Point(QuestLanternDungeonPanel)
    expectEqual(point[1], "TOPLEFT")
    expectEqual(point[2], map)
    expectEqual(point[3], "TOPRIGHT")
    expectEqual(QuestLanternDB.panelShown, true)
    map:SetShown(false)
    expectEqual(QuestLanternDungeonPanel.shown, false, "fermé avec la carte")
    map:SetShown(true)
    expectEqual(QuestLanternDungeonPanel.shown, true, "rouvert avec elle")
    Click(QuestLanternDungeonButton)
    expectEqual(QuestLanternDB.panelShown, false)
end)

test("volet de Forever Auction ouvert à droite de la carte : le nôtre à sa droite", function()
    local _, map = Start()
    map.left, map.right = 100, 1000 -- place pour les deux volets à droite
    ForeverAuctionDock_worldmap = FakeRegion()
    ForeverAuctionDock_worldmap.left, ForeverAuctionDock_worldmap.right = map.right + 2, map.right + 402
    Click(QuestLanternDungeonButton)
    expectEqual(Point(QuestLanternDungeonPanel)[2], ForeverAuctionDock_worldmap)
end)

test("pas de place à droite : à gauche de la carte", function()
    local _, map = Start()
    map.left, map.right = 700, 1800
    Click(QuestLanternDungeonButton)
    local point = Point(QuestLanternDungeonPanel)
    expectEqual(point[1], "TOPRIGHT")
    expectEqual(point[3], "TOPLEFT")
end)

test("déplacé par sa barre de titre : place gardée ; Maj+clic le remet contre la carte", function()
    local _, map = Start()
    Click(QuestLanternDungeonButton)
    QuestLanternDungeonPanel.left, QuestLanternDungeonPanel.top = map.right + 50, map.top - 30
    QuestLanternDungeonPanel.scripts.OnDragStop(QuestLanternDungeonPanel)
    expectEqual(QuestLanternDB.panelOffset[1], 50)
    expectEqual(QuestLanternDB.panelOffset[2], -30)
    expectEqual(Point(QuestLanternDungeonPanel)[4], 50, "posé à sa place")
    UI.shift = true
    Click(QuestLanternDungeonButton)
    expectEqual(QuestLanternDB.panelOffset, nil, "remis contre la carte")
    expectEqual(Point(QuestLanternDungeonPanel)[4], 2)
end)

-- ---------------------------------------------------------------------------
-- Liste

test("onglets du jeu : Donjons, puis Raids", function()
    local ns = Start()
    local Panel = Open(ns)
    expectEqual(QuestLanternDungeonPanel.Tabs[1].text, "Donjons")
    expectEqual(QuestLanternDungeonPanel.Tabs[2].text, "Raids")
    expectEqual(QuestLanternDungeonPanel.selectedTab, 1)
    expectEqual(Header(Panel, "Les Mortemines") ~= nil, true)
    expectEqual(Header(Panel, "Zul'Gurub"), nil, "pas de raid dans l'onglet Donjons")
    Click(QuestLanternDungeonPanel.Tabs[2])
    expectEqual(QuestLanternDungeonPanel.selectedTab, 2)
    expectEqual(Header(Panel, "Zul'Gurub") ~= nil, true)
    expectEqual(Header(Panel, "Les Mortemines"), nil)
end)

test("seulement les lieux confirmés par le jeu : ni champ de bataille ni autre", function()
    local ns = Start()
    local Panel = Open(ns)
    local names = {}
    for _, header in ipairs(Panel.headerRows) do
        if header.shown then
            names[#names + 1] = header.headerText
        end
    end
    expectEqual(table.concat(names, ", "), "Les Mortemines")
end)

test("une ligne par suite : le nom de l'étape en cours, l'étape sur le total", function()
    local ns = Start()
    local Panel = Open(ns)
    local rows = Rows(Panel)
    expectEqual(#rows, 2, "la suite de trois, et la quête seule")
    expectEqual(rows[1].Text.text, "[18] Évasion [Dungeon] |cff9d9d9d(2/3)|r", "première faite : le nom de l'étape 2, « 2/3 » en gris ; tourbillon : quête de donjon")
    expectEqual(rows[1].Status.atlas, "QuestNormal", "l'étape 2 est à prendre")
    expectEqual(rows[2].Text.text, "[30] Le chef [Dungeon]", "quête seule : pas de compteur")
    expectEqual(rows[2].Status.atlas, "QuestNormal", "bloquée par le niveau : le « ! », on sait où la prendre")
    expectEqual(rows[2].Status.desaturated, false, "pas en gris : le gris veut dire bas niveau")
    expectEqual(rows[2].Status.vertexColor[1], 1, "en rouge")
    expectEqual(rows[2].Status.vertexColor[2] < 0.5, true, "en rouge")
    expectEqual(rows[1].Status.vertexColor[2], 1, "à prendre : pas de teinte")
    expectEqual(rows[1].Status.desaturated, false, "à prendre : le « ! » jaune")
    local header = Header(Panel, "Les Mortemines")
    expectEqual(header.Progress.text, "0/2", "suites finies / suites")
end)

test("infobulle d'une suite : les étapes jusqu'à la fin, le donneur de l'étape en cours", function()
    local ns = Start()
    local Panel = Open(ns)
    local rows = Rows(Panel)
    Panel.ChainTooltip(rows[1])
    local lines = GameTooltip.lines
    expectEqual(lines[1], "[18] Évasion [Dungeon]", "l'étape en cours")
    expectEqual(lines[2], "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t 1. [17] Le Défias rouge [Dungeon]")
    expectEqual(lines[3], "[QuestNormal] 2. [18] Évasion [Dungeon]")
    expectEqual(lines[4], "[QuestSharing-QuestLog-Padlock] 3. [20] La fin des Défias [Dungeon]")
    expectEqual(lines[6], "Prisonnier — dans l'instance", "donneur de l'étape 2")
    expectEqual(lines[7], "À prendre")
    Panel.ChainTooltip(rows[2])
    expectEqual(GameTooltip.lines[3], "Niveau 30 requis")
end)

test("case d'une suite : ses étapes à venir montrées sur la carte quand elles se prennent", function()
    local ns, map = Start()
    local Panel = Open(ns)
    map:SetMapID(World.EK)
    local row = Rows(Panel)[1]
    Click(row.Check)
    expectEqual(QuestLanternCharDB.quests[200], nil, "faite : pas choisie")
    expectEqual(QuestLanternCharDB.quests[201], true)
    expectEqual(QuestLanternCharDB.quests[202], true, "à venir : choisie")
    expectEqual(#UI.pins(map, OFFER_PIN), 1, "l'étape 2, à l'entrée des Mortemines")
    expectEqual(Rows(Panel)[1].Check.checked, true)
    expectEqual(Header(Panel, "Les Mortemines").Check.partial, true, "une suite sur deux : coche grise")
    Click(Rows(Panel)[1].Check)
    expectEqual(QuestLanternCharDB.quests[201], nil)
    expectEqual(#UI.pins(map, OFFER_PIN), 0)
end)

test("case d'un donjon : toutes ses suites, puis aucune", function()
    local ns = Start()
    local Panel = Open(ns)
    local header = Header(Panel, "Les Mortemines")
    Click(header.Check)
    expectEqual(QuestLanternCharDB.quests[201], true)
    expectEqual(QuestLanternCharDB.quests[210], true, "bloquée : montrée quand elle sera là")
    header = Header(Panel, "Les Mortemines")
    expectEqual(header.Check.checked, true)
    expectEqual(header.Check.partial, false, "toutes")
    Click(header.Check)
    expectEqual(next(QuestLanternCharDB.quests), nil, "aucune")
end)

test("volet vide : il dit ce que chaque source a trouvé", function()
    local ns = Start(function()
        World.entrances = {} -- ni entrée de donjon, ni recherche de groupe
    end)
    Click(QuestLanternDungeonButton)
    local text = QuestLanternDungeonPanel.Empty.text
    expectEqual(text:find("Aucun donjon à quêtes trouvé.", 1, true) ~= nil, true, text)
    expectEqual(text:find("Trouvés par la recherche de groupe 0, les entrées 0, les cartes 0, les instances", 1, true) ~= nil, true, text)
end)

test("recherche de groupe : les donjons de Forever confirmés sans entrée sur la carte", function()
    local ns = Start(function()
        World.entrances = {}
        World.activities = { [2] = { { 1, "Les Mortemines", 17, 26 } }, [114] = { { 10, "Zul'Gurub", 58, 60 } } }
    end)
    local Panel = ns.DungeonPanel
    Click(QuestLanternDungeonButton)
    expectEqual(Header(Panel, "Les Mortemines").Levels.text, "17-26")
    Click(QuestLanternDungeonPanel.Tabs[2])
    expectEqual(Header(Panel, "Zul'Gurub").Levels.text, "58-60")
end)

-- ---------------------------------------------------------------------------
-- Aspect

test("en-tête : le nom seul, les niveaux et les suites finies en colonnes, couleur de difficulté", function()
    local ns = Start()
    local Panel = Open(ns)
    local header = Header(Panel, "Les Mortemines")
    expectEqual(header.headerText, "Les Mortemines")
    expectEqual(header.Levels.text, "17-20")
    expectEqual(header.Progress.text, "0/2")
    expectEqual(header.color[1], 18, "couleur du niveau du milieu (17-20 → 18), comme une quête")
end)

test("suite finie : pas de case", function()
    local ns = Start(function()
        World.player.completed[201], World.player.completed[202] = true, true
    end)
    local Panel = Open(ns)
    local rows = Rows(Panel)
    expectEqual(rows[1].Text.text, "[20] La fin des Défias [Dungeon] |cff9d9d9d(3/3)|r", "finie : la dernière étape")
    expectEqual(rows[1].Status.texture, "Interface\\RaidFrame\\ReadyCheck-Ready")
    expectEqual(rows[1].Check.shown, false, "finie : pas de case")
    expectEqual(rows[2].Check.shown, true, "la quête seule, pas finie")
    expectEqual(Header(Panel, "Les Mortemines").Progress.text, "1/2")
end)

test("« Donjon bas niveau » : décochée, les donjons gris sont cachés ; cochée, montrés", function()
    local ns = Start(function()
        World.player.level = 30 -- Les Mortemines (17-20) sont grises
    end)
    local Panel = Open(ns)
    expectEqual(Header(Panel, "Les Mortemines"), nil, "caché")
    expectEqual(QuestLanternDungeonPanel.ShowLow.checked, false)
    local empty = QuestLanternDungeonPanel.Empty
    expectEqual(empty.shown, true)
    expectEqual(empty.text, "Aucun donjon de ton niveau ici. Coche « Donjon bas niveau » pour voir les autres.")
    Click(QuestLanternDungeonPanel.ShowLow)
    expectEqual(QuestLanternDB.showLowDungeons, true)
    expectEqual(QuestLanternDungeonPanel.ShowLow.checked, true)
    expectEqual(Header(Panel, "Les Mortemines") ~= nil, true, "montré")
end)

-- ---------------------------------------------------------------------------
-- Clic sur une quête : sa région, qui brille

test("clic sur une suite : la carte de la région du donneur, sa position brille puis s'éteint", function()
    local ns, map = Start(function()
        World.player.completed[200] = nil -- étape 1, donnée par Gryan dans la Marche de l'Ouest
    end)
    local Panel = Open(ns)
    map:SetMapID(World.EK)
    local row = Rows(Panel)[1]
    row.scripts.OnClick(row)
    expectEqual(map.mapID, World.WESTFALL, "la région du donneur")
    local pings = UI.pins(map, PING_PIN)
    expectEqual(#pings, 1, "sa position brille")
    expectNear(pings[1].x, 0.5, "x")
    expectNear(pings[1].y, 0.5, "y")
    UI.runTimers()
    expectEqual(#UI.pins(map, PING_PIN), 0, "puis s'éteint")
end)

test("clic sur une suite en combat : brille si sa carte est déjà là, sinon le message du jeu", function()
    local ns, map = Start(function()
        World.player.completed[200] = nil
    end)
    local Panel = Open(ns)
    map:SetMapID(World.EK)
    UI.combat = true
    local row = Rows(Panel)[1]
    row.scripts.OnClick(row)
    expectEqual(map.mapID, World.EK, "la carte ne bouge pas")
    expectEqual(#UI.pins(map, PING_PIN), 0)
    expectEqual(UI.error, ERR_NOT_IN_COMBAT)
    map:SetMapID(World.WESTFALL)
    UI.error = nil
    row.scripts.OnClick(row)
    expectEqual(#UI.pins(map, PING_PIN), 1, "déjà sur la bonne carte")
    expectEqual(UI.error, nil)
    expectEqual(#UI.blocked, 0, "rien de refusé")
end)

test("clic sur une suite dont le donneur est dans l'instance, sans entrée connue : un message", function()
    local ns, map = Start() -- étape 2 : le Prisonnier, dans l'instance ; entrée connue
    local Panel = Open(ns)
    World.entrances = {}
    Rows(Panel)[1].scripts.OnClick(Rows(Panel)[1])
    expectEqual(map.mapID, World.WESTFALL, "avec l'entrée connue : la carte de l'entrée")
    ns.Data.dungeonOf[201].entrances = {}
    map:SetMapID(World.EK)
    Rows(Panel)[1].scripts.OnClick(Rows(Panel)[1])
    expectEqual(UI.error, "Lieu du donneur inconnu (dans l'instance ?)")
    expectEqual(map.mapID, World.EK, "la carte ne bouge pas")
end)

test("infobulle d'une suite : « Clic : voir sur la carte »", function()
    local ns = Start()
    local Panel = Open(ns)
    Panel.ChainTooltip(Rows(Panel)[1])
    local found = false
    for _, line in ipairs(GameTooltip.lines) do
        found = found or line == "Clic : voir sur la carte"
    end
    expectEqual(found, true)
end)

test("« Donjon bas niveau » décochée : tout donjon gris est caché, même si le haut de sa fourchette ne l'est pas", function()
    local ns = Start(function()
        -- Niveau 25, quêtes grises à plus de 5 niveaux : Les Mortemines (17-20,
        -- milieu 18) sont grises, même si 20 ne l'est pas.
        World.player.level = 25
    end)
    local Panel = Open(ns)
    expectEqual(Header(Panel, "Les Mortemines"), nil, "grise : cachée")
    Click(QuestLanternDungeonPanel.ShowLow)
    expectEqual(Header(Panel, "Les Mortemines") ~= nil, true, "cochée : montrée")
end)

test("quête du journal : « … » ou « ? » sur la pastille ronde du journal", function()
    local ns = Start(function()
        World.player.log = { 201 } -- étape 2 dans le journal
    end)
    local Panel = Open(ns)
    local rows = Rows(Panel)
    expectEqual(rows[1].Status.atlas, "Quest-In-Progress-Icon-yellow", "en cours")
    expectEqual(rows[1].Disc.shown, true, "sur la pastille")
    expectEqual(rows[1].Disc.atlas, "UI-QuestPoi-QuestNumber")
    expectEqual(rows[2].Disc.shown, false, "les autres états : sans pastille")
    World.complete[201] = true
    ns.DungeonPanel.Refresh()
    expectEqual(Rows(Panel)[1].Status.atlas, "UI-QuestIcon-TurnIn-Normal", "à rendre")
    expectEqual(Rows(Panel)[1].Disc.shown, true)
end)

test("petit tourbillon après le nom : seulement pour les quêtes qui se font dans le donjon", function()
    local ns = Start(function()
        -- « Le chef » demande d'abord une quête de la Marche de l'Ouest.
        Quest(150, { name = "Les gnolls", questLevel = 15, zoneOrSort = World.AREA_WESTFALL, startedBy = { { 10 } } })
        World.db.quests[210].preQuestSingle = { 150 }
    end)
    local Panel = Open(ns)
    local rows = Rows(Panel)
    expectEqual(rows[2].Text.text, "[15] Les gnolls |cff9d9d9d(1/2)|r", "début hors du donjon : pas de tourbillon")
    Panel.ChainTooltip(rows[2])
    expectEqual(GameTooltip.lines[2], "[QuestNormal] 1. [15] Les gnolls")
    expectEqual(GameTooltip.lines[3], "[QuestNormal] 2. [30] Le chef [Dungeon]")
end)

-- « Les gnolls » (hors du donjon) est demandée par « Le chef » et par
-- « Les mineurs » : deux suites qui partagent leur début.
local function SharedStart()
    Quest(150, { name = "Les gnolls", questLevel = 15, zoneOrSort = World.AREA_WESTFALL, startedBy = { { 10 } } })
    World.db.quests[210].preQuestSingle = { 150 }
    Quest(211, { name = "Les mineurs", questLevel = 19, zoneOrSort = World.AREA_DEADMINES, startedBy = { { 10 } }, preQuestSingle = { 150 } })
end

test("début commun pas fait : une seule ligne, à l'étape en cours, sans hiérarchie", function()
    local ns = Start(SharedStart)
    local Panel = Open(ns)
    local rows = Rows(Panel)
    expectEqual(#rows, 2, "la suite de trois, et une ligne pour les deux suites qui commencent par « Les gnolls »")
    expectEqual(rows[2].Text.text, "[15] Les gnolls |cff9d9d9d(1/2)|r")
    expectEqual(Point(rows[2].Disc)[2], 22, "pas de retrait")
    expectEqual(Header(Panel, "Les Mortemines").Progress.text, "0/3", "trois suites de bout en bout")
    Panel.ChainTooltip(rows[2])
    local lines = GameTooltip.lines
    expectEqual(lines[1], "[15] Les gnolls")
    expectEqual(lines[2], "[QuestNormal] 1. [15] Les gnolls")
    expectEqual(lines[3], "Puis :")
    expectEqual(lines[4], "[QuestSharing-QuestLog-Padlock] [19] Les mineurs [Dungeon]")
    expectEqual(lines[5], "[QuestNormal] [30] Le chef [Dungeon]")
end)

test("quête partagée validée : les deux suivantes apparaissent, chacune sur sa ligne", function()
    local ns = Start(function()
        SharedStart()
        World.player.completed[150] = true
    end)
    local Panel = Open(ns)
    local rows = Rows(Panel)
    expectEqual(#rows, 3)
    expectEqual(rows[2].Text.text, "[19] Les mineurs [Dungeon] |cff9d9d9d(2/2)|r", "par niveau")
    expectEqual(rows[2].Status.atlas, "QuestNormal", "à prendre")
    expectEqual(rows[3].Text.text, "[30] Le chef [Dungeon] |cff9d9d9d(2/2)|r")
    expectEqual(Point(rows[3].Disc)[2], 22, "pas de retrait")
    Panel.ChainTooltip(rows[2])
    expectEqual(GameTooltip.lines[2], "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t 1. [15] Les gnolls")
    expectEqual(GameTooltip.lines[3], "[QuestNormal] 2. [19] Les mineurs [Dungeon]")
end)

test("case de la ligne commune : les deux suites ; validée, chacune garde la sienne", function()
    local ns = Start(SharedStart)
    local Panel = Open(ns)
    Click(Rows(Panel)[2].Check)
    expectEqual(QuestLanternCharDB.quests[150], true)
    expectEqual(QuestLanternCharDB.quests[210], true)
    expectEqual(QuestLanternCharDB.quests[211], true)
    World.player.completed[150] = true
    Panel.Refresh()
    local rows = Rows(Panel)
    expectEqual(rows[2].Check.checked, true, "Les mineurs")
    expectEqual(rows[3].Check.checked, true, "Le chef")
    Click(rows[2].Check)
    expectEqual(QuestLanternCharDB.quests[211], nil)
    expectEqual(QuestLanternCharDB.quests[210], true, "l'autre suite reste choisie")
    expectEqual(Rows(Panel)[3].Check.checked, true, "« Les gnolls », faite, ne la décoche pas")
    expectEqual(Header(Panel, "Les Mortemines").Check.partial, true)
end)

test("lignes : des suites à la même étape en font une ; séparées dès que leur étape diffère", function()
    local ns = Start()
    local Panel = ns.DungeonPanel
    -- 140 > 141, puis 142 > 201, 142 > 202, et 203 directement après 141.
    local group = { prefix = { 140, 141 }, branches = { { 142, 201 }, { 142, 202 }, { 203 } } }
    local done = {}
    local function Status(questID)
        return done[questID] and "done" or "available"
    end
    local function Currents()
        local list = {}
        for i, line in ipairs(Panel.GroupLines(group, Status)) do
            list[i] = line.current .. "x" .. #line.paths .. ":" .. line.step .. "/" .. line.total
        end
        return table.concat(list, " ")
    end
    expectEqual(Currents(), "140x3:1/4", "une ligne, jusqu'au bout de la plus longue")
    done[140], done[141] = true, true
    expectEqual(Currents(), "142x2:3/4 203x1:3/3", "203 se sépare ; 201 et 202 attendent encore 142")
    done[142] = true
    expectEqual(Currents(), "201x1:4/4 202x1:4/4 203x1:3/3")
end)

test("donjon sans quête : « 0 », ni « + » ni clic ; les autres gardent les leurs", function()
    local ns = Start(function()
        World.entrances = {}
        World.activities = { [2] = { { 1, "Les Mortemines - Mine", 15, 18 }, { 2, "Les Mortemines - Navire", 40, 45 } } }
        World.db.quests[210] = nil
        World.player.level = 20
    end)
    local Panel = ns.DungeonPanel
    Click(QuestLanternDungeonButton)
    local empty = Header(Panel, "Navire")
    expectEqual(#empty.dungeon.chains, 0)
    expectEqual(empty.Progress.text, "0")
    expectEqual(empty.CollapseButton.shown, false, "pas de « + »")
    expectEqual(empty.Check.shown, false, "pas de case")
    empty.clickHandler(empty, "LeftButton")
    expectEqual(Panel.expanded[empty.dungeon.key], nil, "le clic ne déplie rien")
    expectEqual(#Rows(Panel), 0)
    local full = Header(Panel, "Mine")
    expectEqual(full.CollapseButton.shown, true)
    full.clickHandler(full, "LeftButton")
    expectEqual(#Rows(Panel) > 0, true)
end)

test("noms alignés : accrochés à la pastille, pas à l'icône d'état dont la taille change", function()
    local ns = Start(function()
        World.player.log = { 201 }
    end)
    for _, row in ipairs(Rows(Open(ns))) do
        expectEqual(row.Text.points[1][2] == row.Disc, true)
        expectEqual(Point(row.Disc)[2], 22)
    end
end)

test("quête bas niveau à prendre : « ! » gris, comme sur la carte", function()
    local ns = Start()
    World.player.level = 28 -- « Évasion » (18) est grise
    QuestLanternDB.showLowDungeons = true
    local row = Rows(Open(ns))[1]
    expectEqual(row.Status.atlas, "QuestNormal")
    expectEqual(row.Status.desaturated, true)
    expectEqual(row.Status.vertexColor[2], 1, "sans teinte rouge")
end)
