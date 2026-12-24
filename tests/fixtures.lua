-- Un petit monde pour les tests : Azeroth (monde), deux continents, quelques
-- zones, et les fausses API de carte et de quêtes qui le décrivent.
-- Le faux GetMapRectOnMap ne connaît que les rectangles sur la carte parente :
-- le placement sur le monde doit les composer.
--
-- Chaque test remet le monde à zéro avec World.reset(), puis remplit
-- World.questsOn[zone], World.complete[quête], etc.

World = {
    WORLD = 947,
    KALIMDOR = 1414,
    EK = 1415,
    ELWYNN = 1429,
    WESTFALL = 1436,
    STORMWIND = 1453,
    DUROTAR = 1411,
}

Enum = { UIMapType = { Cosmic = 0, World = 1, Continent = 2, Zone = 3, Dungeon = 4 } }

local MAPS = {
    [947] = { mapType = 1, parentMapID = 946, name = "Azeroth" },
    [1414] = { mapType = 2, parentMapID = 947, name = "Kalimdor" },
    [1415] = { mapType = 2, parentMapID = 947, name = "Royaumes de l'Est" },
    [1429] = { mapType = 3, parentMapID = 1415, name = "Forêt d'Elwynn" },
    [1436] = { mapType = 3, parentMapID = 1415, name = "Marche de l'Ouest" },
    [1453] = { mapType = 3, parentMapID = 1415, name = "Hurlevent" },
    [1411] = { mapType = 3, parentMapID = 1414, name = "Durotar" },
    -- Donjons : une carte par étage, sous leur zone.
    [291] = { mapType = 4, parentMapID = 1436, name = "Les Mortemines" },
    [292] = { mapType = 4, parentMapID = 1436, name = "Les Mortemines" },
    [225] = { mapType = 4, parentMapID = 1453, name = "La Prison" },
    [279] = { mapType = 4, parentMapID = 1414, name = "Cavernes des Lamentations" },
}
World.DEADMINES, World.STOCKADE, World.WAILING = 291, 225, 279
World.DEADMINES_KEY = "map:291" -- clé du donjon trouvé par ses cartes

-- Zones de la base (AreaID), avec le nom que le jeu leur donne : pas toujours
-- celui de la carte.
World.AREA_ELWYNN, World.AREA_WESTFALL, World.AREA_STORMWIND, World.AREA_DUROTAR = 12, 40, 1519, 14
local AREAS = {
    [12] = "Forêt d'Elwynn", [40] = "Marche de l'Ouest (Westfall)", [1519] = "Hurlevent", [14] = "Durotar",
    [1581] = "Les Mortemines", [717] = "La Prison", [718] = "Cavernes des Lamentations",
    [796] = "Monastère écarlate", [5000] = "Ferme des Saldean",
    [3358] = "Bassin d'Arathi", [1977] = "Zul'Gurub", [2177] = "Arène des Gurubashi", [3428] = "Ahn'Qiraj",
    [2717] = "Cœur du Magma", [25] = "Mont Rochenoire", [1583] = "Pic Rochenoire", [2017] = "Stratholme",
}
World.AREA_DEADMINES, World.AREA_STOCKADE, World.AREA_WAILING = 1581, 717, 718
World.AREA_MONASTERY, World.AREA_FARM = 796, 5000 -- un donjon, un lieu-dit (pas un donjon)
World.AREA_ARATHI_BASIN, World.AREA_ZULGURUB, World.AREA_GURUBASHI = 3358, 1977, 2177

-- Rectangle sur la carte parente : gauche, droite, haut, bas.
local RECTS = {
    [1414] = { 0.0, 0.5, 0.1, 0.9 },
    [1415] = { 0.55, 0.95, 0.1, 0.9 },
    [1429] = { 0.4, 0.5, 0.7, 0.8 },
    [1436] = { 0.35, 0.45, 0.78, 0.88 },
    [1453] = { 0.42, 0.46, 0.68, 0.72 },
    [1411] = { 0.6, 0.7, 0.4, 0.5 },
}

function World.reset()
    World.questsOn, World.complete, World.logIndex, World.noData, World.waypoints = {}, {}, {}, {}, {}
    World.titles, World.objectives, World.questObjectives = {}, {}, {}
    World.superTracked, World.cvarPOI = 0, true
    -- Le personnage : humain guerrier de l'Alliance, niveau 10.
    World.player = { level = 10, raceID = 1, classID = 1, faction = "Alliance", completed = {}, log = {}, skills = {} }
    World.questLines = {}
    World.explored, World.shownPlaces = {}, {}
    World.entrances = {}
    World.noDungeonMaps = false
    World.battlegrounds = {}
    World.activities = {}
end
World.reset()

function World.quest(questID, x, y, extra)
    local info = { questID = questID, x = x, y = y }
    for key, value in pairs(extra or {}) do
        info[key] = value
    end
    return info
end

C_Map = {}

function C_Map.GetMapInfo(mapID)
    local map = MAPS[mapID]
    return map and { mapID = mapID, mapType = map.mapType, parentMapID = map.parentMapID, name = map.name }
end

function C_Map.GetAreaInfo(areaID)
    return AREAS[areaID]
end

function C_Map.GetFallbackWorldMapID()
    return 947
end

-- Comme sur Forever : aucune carte n'est marquée comme ville.
function C_Map.IsCityMap()
    return false
end

-- Brouillard : World.explored[carte] = fonction (x, y) → dévoilé ?
C_MapExplorationInfo = {}

function C_MapExplorationInfo.GetExploredAreaIDsAtPosition(mapID, position)
    local explored = World.explored[mapID]
    if explored and explored(position.x, position.y) then
        return { 1 }
    end
end

function CreateVector2D(x, y)
    return { x = x, y = y }
end

-- Images des lieux découverts : World.shownPlaces[carte] = { { x, y }, ... }
function C_MapExplorationInfo.GetExploredMapTextures(mapID)
    local images = {}
    for i, corner in ipairs(World.shownPlaces[mapID] or {}) do
        images[i] = { offsetX = corner[1], offsetY = corner[2] }
    end
    return images
end

-- Entrées de donjon que la carte du jeu affiche : World.entrances[carte de zone]
C_EncounterJournal = {}

function C_EncounterJournal.GetDungeonEntrancesForMap(mapID)
    return World.entrances[mapID] or {}
end

function C_Map.GetMapChildrenInfo(mapID, mapType, allDescendants)
    local children = {}
    local ids = {}
    for id in pairs(MAPS) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local map = MAPS[id]
        local under = map.parentMapID == mapID
        local parent = MAPS[map.parentMapID]
        while allDescendants and not under and parent do
            under = parent.parentMapID == mapID
            parent = MAPS[parent.parentMapID]
        end
        -- Forever n'a pas de carte d'étage pour la plupart de ses donjons.
        if World.noDungeonMaps and map.mapType == 4 then
            under = false
        end
        if under and map.mapType == mapType then
            children[#children + 1] = { mapID = id, mapType = map.mapType, parentMapID = map.parentMapID, name = map.name }
        end
    end
    return children
end

function C_Map.GetMapRectOnMap(mapID, ancestorID)
    local rect = RECTS[mapID]
    if rect and MAPS[mapID].parentMapID == ancestorID then
        return rect[1], rect[2], rect[3], rect[4]
    end
end

C_QuestLog = {}

function C_QuestLog.GetQuestsOnMap(mapID)
    return World.questsOn[mapID]
end

function C_QuestLog.IsComplete(questID)
    return World.complete[questID] == true
end

function C_QuestLog.GetLogIndexForQuestID(questID)
    return World.logIndex[questID]
end

function C_QuestLog.GetTitleForQuestID(questID)
    return World.titles[questID]
end

function C_QuestLog.GetNextWaypointForMap(questID, mapID)
    local point = World.waypoints[questID .. ":" .. mapID]
    if point then
        return point[1], point[2]
    end
end

-- Objectifs d'une quête du journal, par numéro dans le journal :
-- World.objectives[index] = { { texte, fini }, ... }
function GetNumQuestLeaderBoards(index)
    return #(World.objectives[index] or {})
end

function GetQuestLogLeaderBoard(i, index)
    local objective = World.objectives[index][i]
    return objective[1], "monster", objective[2]
end

-- Les mêmes, par quête : World.questObjectives[quête] = { { type, text,
-- numFulfilled, numRequired }, ... }
function C_QuestLog.GetQuestObjectives(questID)
    return World.questObjectives[questID]
end

C_SuperTrack = {}

function C_SuperTrack.GetSuperTrackedQuestID()
    return World.superTracked
end

function HaveQuestData(questID)
    return not World.noData[questID]
end

function GetCVarBool(name)
    if name == "questPOI" then
        return World.cvarPOI
    end
end

-- ---------------------------------------------------------------------------
-- Le personnage

function UnitLevel()
    return World.player.level
end

function UnitRace()
    return "Humain", "Human", World.player.raceID
end

function UnitClass()
    return "Guerrier", "WARRIOR", World.player.classID
end

function UnitFactionGroup()
    return World.player.faction
end

function GetQuestGreenRange()
    return 5
end

function C_QuestLog.GetAllCompletedQuestIDs()
    local ids = {}
    for questID in pairs(World.player.completed) do
        ids[#ids + 1] = questID
    end
    return ids
end

-- Journal : World.player.log = { questID, ... }
function C_QuestLog.GetNumQuestLogEntries()
    return #World.player.log
end

function C_QuestLog.GetInfo(index)
    return { questID = World.player.log[index], isHeader = false }
end

C_SkillInfo = {}

function C_SkillInfo.GetNumSkillLines()
    return #World.player.skills
end

function C_SkillInfo.GetSkillLineInfo(index)
    local skill = World.player.skills[index]
    return { skillID = skill[1], rank = skill[2], isHeader = false }
end

-- Débuts de suites de quêtes que le jeu montre lui-même : World.questLines[carte]
C_QuestLine = {}

function C_QuestLine.GetAvailableQuestLines(mapID)
    return World.questLines[mapID] or {}
end

-- ---------------------------------------------------------------------------
-- Fausse QuestieDB : World.db.quests[id] = { champ = valeur }, de même pour
-- npcs et objects. GetLibQuestieDB n'existe qu'après World.installQuestieDB().

local function Entity(kind)
    return setmetatable({
        Exists = function(id)
            return World.db[kind][id] ~= nil
        end,
        GetAllIds = function()
            local ids = {}
            for id in pairs(World.db[kind]) do
                ids[#ids + 1] = id
            end
            table.sort(ids)
            return ids
        end,
    }, {
        __index = function(_, field)
            return function(id)
                local row = World.db[kind][id]
                if row and row.broken then
                    error("donnée illisible")
                end
                return row and row[field]
            end
        end,
    })
end

World.lib = {
    Quest = Entity("quests"),
    Npc = Entity("npcs"),
    Object = Entity("objects"),
    Item = Entity("items"),
    Enum = { raceMaskById = { [1] = 1, [2] = 2, [95] = 4294967296 } },
}

function World.installQuestieDB()
    World.db = { quests = {}, npcs = {}, objects = {}, items = {} }
    function GetLibQuestieDB(contract, addonName)
        World.libRequest = { contract, addonName }
        return World.lib
    end
end

function World.removeQuestieDB()
    GetLibQuestieDB = nil
end

-- Champs de bataille du jeu : World.battlegrounds = { { name = ... }, ... }
C_PvP = {}

function C_PvP.GetBattlegroundInfo(index)
    return World.battlegrounds[index]
end

-- Recherche de groupe du jeu : World.activities[catégorie] = { { id, nom,
-- niveau conseillé min, max }, ... } (2 Donjons, 114 Raids, 118 JcJ).
C_LFGList = {}

function C_LFGList.GetAvailableActivities(categoryID)
    local ids = {}
    for _, activity in ipairs(World.activities[categoryID] or {}) do
        ids[#ids + 1] = activity[1]
    end
    return ids
end

function C_LFGList.GetActivityInfoTable(activityID)
    for categoryID, list in pairs(World.activities) do
        for _, activity in ipairs(list) do
            if activity[1] == activityID then
                return { fullName = activity[2], categoryID = categoryID, minLevelSuggestion = activity[3] or 0, maxLevelSuggestion = activity[4] or 0 }
            end
        end
    end
end
