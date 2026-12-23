-- Points.lua : où placer les quêtes en cours sur la carte d'un continent ou
-- du monde.
--
-- Le jeu ne montre les quêtes que sur les cartes de zone : sur un continent,
-- il ne montre que la quête suivie, et sur le monde, aucune
-- (MapUtil.ShouldMapTypeShowQuests et QuestDataProvider de Blizzard).
-- Ce fichier relève les quêtes de chaque zone avec C_QuestLog.GetQuestsOnMap,
-- les place sur la carte affichée avec C_Map.GetMapRectOnMap, et regroupe
-- celles dont les icônes se chevaucheraient.
--
-- Pas d'interface ici : MapPins.lua affiche ce que ce fichier calcule. Les
-- tests (tests\points_test.lua) le font tourner hors du jeu avec un faux C_Map
-- et un faux C_QuestLog ; il lit donc les API du jeu à chaque appel.
local _, ns = ...

local Points = {}
ns.Points = Points

local ipairs, abs, max, sort, format, concat = ipairs, math.abs, math.max, table.sort, string.format, table.concat

-- ---------------------------------------------------------------------------
-- Cartes

-- Cartes où l'addon montre les quêtes : continent et monde. Pas le cosmos,
-- dont la carte n'a pas les zones dessinées.
function Points.IsHandledMap(mapID)
    local info = mapID and C_Map.GetMapInfo(mapID)
    if not info then
        return false
    end
    return info.mapType == Enum.UIMapType.Continent or info.mapType == Enum.UIMapType.World
end

local zonesOf = {}

-- Zones dessinées sous une carte, à toute profondeur (villes comprises).
local function ZonesOf(mapID)
    local zones = zonesOf[mapID]
    if not zones then
        zones = {}
        local seen = {}
        for _, child in ipairs(C_Map.GetMapChildrenInfo(mapID, Enum.UIMapType.Zone, true) or {}) do
            if not seen[child.mapID] then
                seen[child.mapID] = true
                zones[#zones + 1] = child.mapID
            end
        end
        zonesOf[mapID] = zones
    end
    return zones
end
Points.ZonesOf = ZonesOf

local rects = {}

-- Rectangle d'une carte sur une carte ancêtre : gauche, droite, haut, bas, en
-- coordonnées de l'ancêtre (0 à 1). Si le jeu ne le donne pas directement, on
-- le compose en remontant les parents (zone dans le continent, continent dans
-- le monde). false quand la carte n'est pas dessinée sur l'ancêtre.
local function RectOn(mapID, ancestorID, depth)
    local key = mapID .. ":" .. ancestorID
    local rect = rects[key]
    if rect ~= nil then
        return rect
    end
    rect = false
    local left, right, top, bottom = C_Map.GetMapRectOnMap(mapID, ancestorID)
    if left and right and top and bottom and right > left and bottom > top then
        rect = { left, right, top, bottom }
    elseif (depth or 0) < 4 then
        local info = C_Map.GetMapInfo(mapID)
        local parentID = info and info.parentMapID
        if parentID and parentID ~= 0 and parentID ~= ancestorID then
            local inner, outer = RectOn(mapID, parentID, (depth or 0) + 1), RectOn(parentID, ancestorID, (depth or 0) + 1)
            if inner and outer then
                local width, height = outer[2] - outer[1], outer[4] - outer[3]
                rect = {
                    outer[1] + inner[1] * width, outer[1] + inner[2] * width,
                    outer[3] + inner[3] * height, outer[3] + inner[4] * height,
                }
            end
        end
    end
    rects[key] = rect
    return rect
end
Points.RectOn = RectOn

-- ---------------------------------------------------------------------------
-- Quêtes

-- Les mêmes quêtes que le jeu sur une carte de zone (QuestDataProvider) :
-- ni quêtes mondiales, ni objectifs bonus, ni quêtes dont le client n'a pas
-- encore les données.
local function ShowsLikeTheGame(questID)
    if QuestUtils_IsQuestWorldQuest and QuestUtils_IsQuestWorldQuest(questID) then
        return false
    end
    if QuestUtils_IsQuestBonusObjective and QuestUtils_IsQuestBonusObjective(questID) then
        return false
    end
    if HaveQuestData and not HaveQuestData(questID) then
        return false
    end
    return true
end

local function SuperTrackedQuest()
    local questID = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID()
    if questID and questID ~= 0 then
        return questID
    end
end

-- Sur un continent, le jeu montre lui-même la quête suivie : sa position sur
-- le continent, ou la flèche de direction vers elle. On ne la double pas.
local function ShownByTheGame(mapID, superTracked)
    if not superTracked then
        return false
    end
    if C_QuestLog.GetNextWaypointForMap and C_QuestLog.GetNextWaypointForMap(superTracked, mapID) then
        return true
    end
    for _, info in ipairs(C_QuestLog.GetQuestsOnMap(mapID) or {}) do
        if info.questID == superTracked then
            return true
        end
    end
    return false
end

-- Distance au bord de la zone : plus c'est grand, plus le point est dedans.
local function Inside(x, y)
    return 0.5 - max(abs(x - 0.5), abs(y - 0.5))
end

-- Les quêtes en cours à montrer sur une carte de continent ou du monde, une
-- fois chacune : { questID, zoneID, x, y, complete, superTracked }, x et y sur
-- la carte demandée. La quête suivie vient d'abord, puis l'ordre du journal.
--
-- Une quête peut sortir de plusieurs zones (cartes qui se chevauchent, ville
-- dans sa zone) : on garde la zone où elle est le plus à l'intérieur, comme
-- Naowh Forever (Journeys).
function Points.Collect(mapID)
    local result = {}
    if not Points.IsHandledMap(mapID) then
        return result
    end
    -- L'option du jeu « quêtes sur la carte » vaut aussi pour l'addon.
    if GetCVarBool and not GetCVarBool("questPOI") then
        return result
    end

    local superTracked = SuperTrackedQuest()
    local skip
    if C_Map.GetMapInfo(mapID).mapType == Enum.UIMapType.Continent and ShownByTheGame(mapID, superTracked) then
        skip = superTracked
    end

    local best = {}
    for _, zoneID in ipairs(ZonesOf(mapID)) do
        local rect = RectOn(zoneID, mapID)
        if rect then
            for _, info in ipairs(C_QuestLog.GetQuestsOnMap(zoneID) or {}) do
                local questID = info.questID
                if questID and questID ~= skip and not info.isMapIndicatorQuest and info.x and info.y then
                    local inside = Inside(info.x, info.y)
                    local old = best[questID]
                    if (not old or inside > old.inside) and (old or ShowsLikeTheGame(questID)) then
                        best[questID] = {
                            questID = questID,
                            zoneID = zoneID,
                            inside = inside,
                            x = rect[1] + info.x * (rect[2] - rect[1]),
                            y = rect[3] + info.y * (rect[4] - rect[3]),
                        }
                    end
                end
            end
        end
    end

    for questID, point in pairs(best) do
        point.inside = nil
        point.complete = C_QuestLog.IsComplete(questID) and true or false
        point.superTracked = questID == superTracked
        point.order = C_QuestLog.GetLogIndexForQuestID(questID) or math.huge
        result[#result + 1] = point
    end
    sort(result, function(a, b)
        if a.superTracked ~= b.superTracked then
            return a.superTracked
        end
        if a.order ~= b.order then
            return a.order < b.order
        end
        return a.questID < b.questID
    end)
    return result
end

-- ---------------------------------------------------------------------------
-- Regroupement

-- Regroupe les points dont les icônes se chevaucheraient à l'écran.
-- width, height : taille de la carte à l'écran ; size : écart en dessous
-- duquel deux icônes se chevauchent, dans la même unité. Le premier point d'un
-- groupe (la quête suivie, sinon la première du journal) donne sa place et
-- son icône au groupe.
function Points.Cluster(points, width, height, size)
    local groups = {}
    for _, point in ipairs(points) do
        local home
        for _, group in ipairs(groups) do
            if abs(group.x - point.x) * width < size and abs(group.y - point.y) * height < size then
                home = group
                break
            end
        end
        if home then
            home.quests[#home.quests + 1] = point
        else
            groups[#groups + 1] = { x = point.x, y = point.y, quests = { point } }
        end
    end
    return groups
end

-- Empreinte de ce qui est affiché : la carte n'est redessinée que si elle
-- change (le zoom, par exemple, ne change souvent rien).
function Points.Signature(mapID, groups)
    local parts = { mapID }
    for _, group in ipairs(groups) do
        local quests = {}
        for i, point in ipairs(group.quests) do
            quests[i] = point.questID .. (point.complete and "c" or "") .. (point.superTracked and "s" or "")
                .. (point.trivial and "t" or "") .. (point.high and "h" or "")
        end
        parts[#parts + 1] = format("%.4f,%.4f:%s", group.x, group.y, concat(quests, "+"))
    end
    return concat(parts, "|")
end
