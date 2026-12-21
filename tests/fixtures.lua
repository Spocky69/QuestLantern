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
    [947] = { mapType = 1, parentMapID = 946 },
    [1414] = { mapType = 2, parentMapID = 947 },
    [1415] = { mapType = 2, parentMapID = 947 },
    [1429] = { mapType = 3, parentMapID = 1415 },
    [1436] = { mapType = 3, parentMapID = 1415 },
    [1453] = { mapType = 3, parentMapID = 1415 },
    [1411] = { mapType = 3, parentMapID = 1414 },
}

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
    World.titles, World.objectives = {}, {}
    World.superTracked, World.cvarPOI = 0, true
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
    return map and { mapID = mapID, mapType = map.mapType, parentMapID = map.parentMapID }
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
            or (allDescendants and MAPS[map.parentMapID] and MAPS[map.parentMapID].parentMapID == mapID)
        if under and map.mapType == mapType then
            children[#children + 1] = { mapID = id, mapType = map.mapType, parentMapID = map.parentMapID }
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
