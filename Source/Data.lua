-- Data.lua : les quêtes disponibles, lues dans QuestieDB.
--
-- QuestieDB est la base de Questie publiée à part (CurseForge), qui marche
-- sans Questie. L'addon s'en sert comme dépendance obligatoire et n'en copie
-- rien : sans elle, le jeu ne charge pas l'addon.
--
-- Après la connexion, l'addon lit la base peu à peu (quelques centaines de
-- quêtes par image) et range :
--   index[zone de la base] = { { quête, 1 = PNJ ou 2 = objet, donneur }, ... }
--   les quêtes de chaque donjon (Data.Dungeons).
-- Les quêtes qui ne serviront jamais au personnage (autre race, autre classe,
-- événements, journalières, condition inconnue de la base) et les PNJ de
-- l'autre faction n'y entrent pas.
--
-- Les zones de la base (AreaID) ne sont pas les cartes du jeu (UiMapID) : on
-- les relie par leur nom, que le jeu donne dans la langue du client pour les
-- deux (C_Map.GetAreaInfo et C_Map.GetMapInfo). Les donjons viennent de
-- plusieurs sources réunies par nom (FindDungeons) ; une quête est d'un
-- donjon quand sa zone (zoneOrSort) porte le nom du donjon. Les coordonnées
-- de la base sont utilisées telles quelles, comme le fait Questie.
local _, ns = ...

local Available, Points = ns.Available, ns.Points

local Data = {}
ns.Data = Data

local ipairs, pairs, pcall, sort, abs, min, max = ipairs, pairs, pcall, table.sort, math.abs, math.min, math.max

local ROAMS_FROM = 5 -- un donneur se déplace si son trajet couvre plus de 5 % de la carte
local CONTRACT = 6 -- version de l'API de QuestieDB pour laquelle l'addon est écrit
local BATCH = 120 -- quêtes lues par image pendant la construction de l'index (une dizaine de ms)
local NPC, OBJECT = 1, 2
local WORLD_MAP = 947 -- Azeroth, si le jeu ne donne pas sa carte du monde
local DUNGEON_ATLAS = "Dungeon" -- tourbillon bleu des entrées de donjon, si l'entrée ne le dit pas
local RAID_ATLAS = "Raid"
local RAID_FLAG = 64 -- Enum.questFlags.RAID de QuestieDB
local RAID_SHARE = 0.4 -- sans entrée connue : raid si 40 % de ses quêtes sont de raid
local RAID_AREA_SHARE = 0.2 -- source 6 : une zone (pas une carte de zone) à 20 % de quêtes de raid
local MAX_PREREQUISITES = 10 -- quêtes à faire avant, en remontant, au plus
-- Étoffes qu'on donne aux intendants des capitales : lin, laine, soie,
-- tisse-mage, étoffe runique (objets du jeu).
local CLOTH = { [2589] = true, [2592] = true, [4306] = true, [4338] = true, [14047] = true }

-- ---------------------------------------------------------------------------
-- QuestieDB

-- La bibliothèque. Le toc impose QuestieDB, mais sa version peut ne plus
-- convenir : nil alors, et Data.problem dit pourquoi.
function Data.Lib()
    if Data.lib == nil then
        Data.lib = false
        if type(GetLibQuestieDB) ~= "function" then
            Data.problem = "absent"
        else
            local ok, lib, message = pcall(GetLibQuestieDB, CONTRACT, "QuestLantern")
            if ok and lib then
                Data.lib = lib
            else
                Data.problem = tostring(ok and message or lib)
            end
        end
    end
    return Data.lib or nil
end

-- Lecture des champs d'une quête : quest("requiredLevel"), etc.
local function Reader(lib, questID)
    local Quest = lib.Quest
    return function(field)
        return Quest[field](questID)
    end
end

function Data.QuestName(questID)
    local lib = Data.Lib()
    return (lib and lib.Quest.name(questID)) or C_QuestLog.GetTitleForQuestID(questID) or ("#" .. questID)
end

function Data.StarterName(kind, starterID)
    local lib = Data.Lib()
    local entity = lib and (kind == NPC and lib.Npc or lib.Object)
    return entity and entity.name(starterID)
end

local roams = {}

-- Ce donneur voyage-t-il ? Un messager, un crieur, une caravane : son « ! »
-- n'est qu'un point de son trajet (demande du 24/12 : Cork Gizelton,
-- introuvable à l'endroit marqué).
function Data.Roams(kind, starterID)
    local lib = Data.Lib()
    if not lib or kind ~= NPC then
        return false
    end
    if roams[starterID] == nil then
        roams[starterID] = false
        local ok, waypoints = pcall(lib.Npc.waypoints, starterID)
        for _, paths in pairs(ok and waypoints or {}) do
            for _, path in ipairs(paths) do
                local left, right, top, bottom = 100, 0, 100, 0
                for _, point in ipairs(path) do
                    left, right = min(left, point[1]), max(right, point[1])
                    top, bottom = min(top, point[2]), max(bottom, point[2])
                end
                if right - left > ROAMS_FROM or bottom - top > ROAMS_FROM then
                    roams[starterID] = true
                end
            end
        end
    end
    return roams[starterID]
end

-- ---------------------------------------------------------------------------
-- Le personnage

local function Reputation(factionID)
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local data = C_Reputation.GetFactionDataByID(factionID)
        return data and data.currentStanding or 0
    elseif GetFactionInfoByID then
        return select(6, GetFactionInfoByID(factionID)) or 0
    end
    return 0
end

local function KnowsSpell(spellID)
    return (IsPlayerSpell and IsPlayerSpell(spellID)) or (IsSpellKnown and IsSpellKnown(spellID)) or false
end

-- Ce qu'il faut savoir du personnage pour Available.lua.
function Data.Player(lib)
    local _, _, raceID = UnitRace("player")
    local _, _, classID = UnitClass("player")
    local player = {
        level = UnitLevel("player"),
        faction = UnitFactionGroup("player"),
        raceMask = raceID and (lib.Enum.raceMaskById[raceID] or 2 ^ (raceID - 1)),
        classMask = classID and 2 ^ (classID - 1), -- classKeys de QuestieDB : WARRIOR = 1, PALADIN = 2...
        greenRange = GetQuestGreenRange and GetQuestGreenRange("player") or 5,
        completed = {},
        active = {},
        skills = {},
        Reputation = Reputation,
        KnowsSpell = KnowsSpell,
    }
    for _, questID in ipairs(C_QuestLog.GetAllCompletedQuestIDs() or {}) do
        player.completed[questID] = true
    end
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        if info and not info.isHeader and info.questID then
            player.active[info.questID] = true
        end
    end
    if C_SkillInfo and C_SkillInfo.GetNumSkillLines then
        for i = 1, C_SkillInfo.GetNumSkillLines() do
            local line = C_SkillInfo.GetSkillLineInfo(i)
            if line and not line.isHeader and line.skillID then
                player.skills[line.skillID] = line.rank
            end
        end
    end
    return player
end

-- ---------------------------------------------------------------------------
-- Noms des zones et donjons

local areaNames = {}

local function AreaName(areaID)
    local name = areaNames[areaID]
    if name == nil then
        name = C_Map.GetAreaInfo(areaID) or false
        areaNames[areaID] = name
    end
    return name
end

-- Majuscules accentuées (UTF-8, octets C3 80 à C3 9E) → minuscules : le jeu
-- n'écrit pas toujours un même nom avec les mêmes majuscules.
local LOWER_ACCENTS = {}
for upper = 0x80, 0x9E do
    if upper ~= 0x97 then -- ×
        LOWER_ACCENTS["\195" .. string.char(upper)] = "\195" .. string.char(upper + 0x20)
    end
end

local function LowerAscii(letter)
    return string.char(letter:byte() + 32)
end

-- Nom comparable : minuscules, espaces simples. Pas de string.lower, qui
-- suit la langue du système et peut abîmer les octets UTF-8.
local function Normalize(name)
    if not name then
        return nil
    end
    name = name:gsub("[A-Z]", LowerAscii):gsub("\195[\128-\158]", LOWER_ACCENTS):gsub("%s+", " ")
    return (name:gsub("^ ", ""):gsub(" $", ""))
end
Data.Normalize = Normalize

-- Zone de la base (AreaID) → sa carte (uiMapID), d'après les tables du jeu
-- (UiMapAssignment, 1.60.2). Pas par les noms : la carte « Sombrivage » est la
-- zone « Sombrivage (Darkshore) », et dix zones françaises diffèrent ainsi.
local MAP_OF_AREA = {
    [1] = 1426, [3] = 1418, [4] = 1419, [8] = 1435, [10] = 1431, [11] = 1437, [12] = 1429,
    [14] = 1411, [15] = 1445, [16] = 1447, [17] = 1413, [28] = 1422, [33] = 1434, [36] = 1416,
    [38] = 1432, [40] = 1436, [41] = 1430, [44] = 1433, [45] = 1417, [46] = 1428, [47] = 1425,
    [51] = 1427, [85] = 1420, [130] = 1421, [139] = 1423, [141] = 1438, [148] = 1439, [215] = 1412,
    [267] = 1424, [331] = 1440, [357] = 1444, [361] = 1448, [400] = 1441, [405] = 1443, [406] = 1442,
    [440] = 1446, [490] = 1449, [493] = 1450, [616] = 2482, [618] = 1452, [1377] = 1451, [1497] = 1458,
    [1519] = 1453, [1537] = 1455, [1637] = 1454, [1638] = 1456, [1657] = 1457, [16591] = 2548, [16593] = 2521,
    [16651] = 2652,
}

-- La zone est-elle celle de cette carte ? Par le nom pour une zone que la
-- table ne connaît pas encore.
local function IsAreaOfMap(areaID, uiMapID, mapName)
    local known = MAP_OF_AREA[areaID]
    if known then
        return known == uiMapID
    end
    local norm = Normalize(AreaName(areaID) or nil)
    return norm ~= nil and norm == Normalize(mapName)
end

-- Petits mots qui changent d'une source à l'autre : « Bassin d'Arathi » et
-- « Bassin Arathi » sont le même lieu.
local SMALL_WORDS = { "de", "du", "des", "d", "la", "le", "les", "l", "the", "of" }

-- Clé d'un lieu pour comparer des noms de sources différentes : Normalize,
-- sans apostrophes, ponctuation ni petits mots.
local function LooseKey(name)
    local norm = Normalize(name)
    if not norm then
        return nil
    end
    norm = " " .. norm:gsub("\226\128\153", " "):gsub("[%'%:%-%,%.%(%)]", " ") .. " "
    for _ = 1, 2 do
        for _, word in ipairs(SMALL_WORDS) do
            norm = norm:gsub(" " .. word .. " ", " ")
        end
    end
    return (norm:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end
Data.LooseKey = LooseKey

-- Les donjons, réunis par nom (LooseKey) depuis plusieurs sources. Forever
-- n'a ni guide des donjons ni carte d'étage pour la plupart d'entre eux.
--   0. la recherche de groupe du jeu (C_LFGList) : ses activités Donjons
--      (catégorie 2) et Raids (114), avec leurs niveaux conseillés ; JcJ (118)
--      pour repérer les quêtes JcJ ;
--   1. les entrées de donjon que la carte du jeu affiche
--      (C_EncounterJournal.GetDungeonEntrancesForMap), avec leur position ;
--   2. les cartes de type donjon (Enum.UIMapType.Dungeon) ;
--   3. les zones où un donneur de quête est « dans une instance » : QuestieDB
--      note (-1, -1) pour une apparition dans une instance ;
--   4. les zones de quêtes dont un PNJ ou un objet à trouver y est en (-1, -1) ;
--   5. les champs de bataille du jeu (C_PvP.GetBattlegroundInfo) ;
--   6. les raids par leurs quêtes : la recherche de groupe ne propose les
--      raids qu'aux personnages qui en ont le niveau. Une zone qui n'est ni
--      une carte de zone, ni un champ de bataille, ni un lieu de la recherche
--      de groupe est un raid quand 20 % de ses quêtes sont des quêtes de raid
--      (drapeau RAID du jeu), ou dès une si c'est une zone d'instance
--      (sources 3 et 4). Vérifié sur QuestieDB de Forever : Naxxramas 91/91,
--      Zul'Gurub 42/85, Cœur du Magma 2/7, Ahn'Qiraj 5/79 (instance).
-- key : la première source qui trouve le donjon, avec un numéro du jeu qui ne
-- dépend pas de la langue (« lfg:12 », « ej:63 », « map:291 », « area:1581 », « bg:1 »).
-- category (FinishDungeons) : "dungeon", "raid", "battleground" ou "arena".
-- confirmed : le jeu dit que c'est un donjon ou un raid (recherche de
-- groupe, entrée de donjon sur la carte, carte de donjon). Seuls ceux-là sont listés : les zones
-- d'instance trouvées dans QuestieDB seule (sources 3 et 4) peuvent être un
-- champ de bataille, le Tram des profondeurs ou une cité.
local function AddDungeon(build, name, key, source, confirmed)
    local norm = LooseKey(name)
    if not norm or norm == "" then
        return nil
    end
    local dungeon = build.dungeons[norm]
    if not dungeon then
        dungeon = { key = key, name = name, norm = norm, quests = {}, entrances = {} }
        build.dungeons[norm] = dungeon
        build.stats[source] = build.stats[source] + 1
    end
    dungeon.confirmed = dungeon.confirmed or confirmed or false
    if source == "areas" then
        dungeon.instance = true
    end
    return dungeon
end

-- Catégories de la recherche de groupe (Blizzard_GroupFinder_VanillaStyle).
local GROUP_FINDER = { [2] = "dungeon", [114] = "raid", [118] = "battleground" }

local function FindActivities(build)
    if not (C_LFGList and C_LFGList.GetAvailableActivities and C_LFGList.GetActivityInfoTable) then
        return
    end
    for categoryID, category in pairs(GROUP_FINDER) do
        local ok, activities = pcall(C_LFGList.GetAvailableActivities, categoryID)
        for _, activityID in ipairs(ok and activities or {}) do
            local found, info = pcall(C_LFGList.GetActivityInfoTable, activityID)
            if found and info and info.fullName then
                local pvp = category == "battleground"
                local dungeon = AddDungeon(build, info.fullName, "lfg:" .. activityID, pvp and "battlegrounds" or "groupfinder", not pvp)
                if dungeon and pvp then
                    dungeon.battleground = true
                elseif dungeon then
                    dungeon.groupFinder = dungeon.groupFinder or category
                    local low, high = info.minLevelSuggestion or 0, info.maxLevelSuggestion or 0
                    if low > 0 then
                        dungeon.lfgMin = math.min(dungeon.lfgMin or low, low)
                    end
                    if high > 0 then
                        dungeon.lfgMax = math.max(dungeon.lfgMax or high, high)
                    end
                end
            end
        end
    end
end

local function FindDungeons(build)
    FindActivities(build)
    local root = (C_Map.GetFallbackWorldMapID and C_Map.GetFallbackWorldMapID()) or WORLD_MAP
    local function AddEntrances(mapIDs)
        for _, mapID in ipairs(mapIDs) do
            for _, entrance in ipairs(C_EncounterJournal.GetDungeonEntrancesForMap(mapID) or {}) do
                local position = entrance.position
                local dungeon = AddDungeon(build, entrance.name, "ej:" .. tostring(entrance.journalInstanceID), "entrances", true)
                if dungeon and position then
                    dungeon.entrances[#dungeon.entrances + 1] = { mapID = mapID, x = position.x, y = position.y }
                end
                if dungeon and not dungeon.atlas and entrance.atlasName and entrance.atlasName ~= "" then
                    dungeon.atlas = entrance.atlasName -- tourbillon du donjon ou du raid
                end
            end
        end
    end
    if C_EncounterJournal and C_EncounterJournal.GetDungeonEntrancesForMap then
        AddEntrances(Points.ZonesOf(root))
        -- Rien sur les cartes de zone : peut-être sur celles des continents.
        if build.stats.entrances == 0 then
            local continents = {}
            for _, info in ipairs(C_Map.GetMapChildrenInfo(root, Enum.UIMapType.Continent, true) or {}) do
                continents[#continents + 1] = info.mapID
            end
            AddEntrances(continents)
        end
    end
    local maps = C_Map.GetMapChildrenInfo(root, Enum.UIMapType.Dungeon, true) or {}
    sort(maps, function(a, b)
        return a.mapID < b.mapID
    end)
    for _, info in ipairs(maps) do
        AddDungeon(build, info.name, "map:" .. info.mapID, "maps", true)
    end
    -- Champs de bataille : C_PvP du client moderne, sinon l'API classique
    -- (GetBattlegroundInfo rend d'abord le nom).
    for index = 1, 40 do
        local name, id
        if C_PvP and C_PvP.GetBattlegroundInfo then
            local ok, info = pcall(C_PvP.GetBattlegroundInfo, index)
            if ok and info then
                name, id = info.name, info.battleGroundID
            end
        end
        if not name and GetBattlegroundInfo then
            local ok, bgName = pcall(GetBattlegroundInfo, index)
            if ok and type(bgName) == "string" then
                name = bgName
            end
        end
        if not name then
            break
        end
        local battleground = AddDungeon(build, name, "bg:" .. tostring(id or index), "battlegrounds")
        if battleground then
            battleground.battleground = true
        end
    end
    -- Les noms des cartes de zone : une zone de quête qui en porte un n'est
    -- pas un donjon.
    build.zoneNames = {}
    for _, zoneID in ipairs(Points.ZonesOf(root)) do
        local zone = C_Map.GetMapInfo(zoneID)
        local norm = zone and LooseKey(zone.name)
        if norm then
            build.zoneNames[norm] = true
        end
    end
end

local function IsInstanceCoord(coord)
    return coord[1] == -1 and coord[2] == -1
end

-- ---------------------------------------------------------------------------
-- Index : zone de la base → donneurs de quêtes ; donjon → quêtes

-- Un PNJ de l'autre faction ne donnera pas de quête au personnage.
local function Friendly(lib, kind, starterID, faction)
    if kind ~= NPC then
        return true
    end
    local friendly = lib.Npc.friendlyToFaction(starterID)
    if not friendly or friendly == "AH" then
        return true
    end
    return (faction == "Alliance" and friendly == "A") or (faction == "Horde" and friendly == "H")
end

-- Quelqu'un ou quelque chose peut-il donner cette quête au personnage ? nil si
-- la base ne dit pas qui la donne.
function Data.HasGiverFor(questID, faction)
    local lib = Data.Lib()
    local startedBy = lib.Quest.startedBy(questID) or {}
    if #(startedBy[2] or {}) > 0 or #(startedBy[3] or {}) > 0 then
        return true -- un objet du décor, ou un objet du sac
    end
    local answer
    for _, starterID in ipairs(startedBy[1] or {}) do
        if Friendly(lib, NPC, starterID, faction) then
            return true
        end
        answer = false
    end
    return answer
end

local function AddStarters(build, questID, kind, starters)
    local lib, index = build.lib, build.index
    local entity = kind == NPC and lib.Npc or lib.Object
    for _, starterID in ipairs(starters or {}) do
        if Friendly(lib, kind, starterID, build.player.faction) then
            for areaID, coords in pairs(entity.spawns(starterID) or {}) do
                if #coords > 0 then
                    local list = index[areaID]
                    if not list then
                        list = {}
                        index[areaID] = list
                    end
                    list[#list + 1] = { questID, kind, starterID }
                    if IsInstanceCoord(coords[1]) then
                        build.instanceAreas[areaID] = true
                    end
                end
            end
        end
    end
end

-- Un don d'étoffe : la quête est rangée dans une zone (pas une quête de
-- classe ou de métier), ne demande que de l'étoffe (CLOTH), rien à tuer ni à
-- trouver, et rapporte de la réputation (« Un don de laine », « Encore de
-- l'étoffe runique »). Vérifié sur QuestieDB de Forever : 52 quêtes.
local function IsClothDonation(quest)
    local area = quest("zoneOrSort")
    if not area or area <= 0 then
        return false
    end
    local objectives = quest("objectives")
    local items = objectives and objectives[3]
    if not items or #items == 0 or (objectives[1] and #objectives[1] > 0) or (objectives[2] and #objectives[2] > 0) then
        return false
    end
    for _, item in ipairs(items) do
        if not CLOTH[item[1]] then
            return false
        end
    end
    local reputation = quest("reputationReward")
    return reputation ~= nil and #reputation > 0
end

-- Quêtes de la Saison de la découverte, restées dans QuestieDB mais absentes
-- de Forever (« Dragonslayer's Helm », en Orneval). Repérées une fois pour
-- toutes sur la base (QuestieDB 1.1.16) : dans leur plage de numéros, les
-- quêtes de Forever ont un nom traduit, pas elles. Par numéros plutôt que par
-- ce test, pour que ce soit pareil dans toutes les langues, anglais compris.
local OTHER_SEASON = {
    { 78132, 78134 }, { 78916, 78917 }, { 79090, 79090 }, { 79098, 79098 }, { 79482, 79495 }, { 79637, 79637 },
    { 79731, 79731 }, { 80241, 80241 }, { 80324, 80325 }, { 81570, 81570 }, { 81730, 81747 }, { 81786, 81789 },
    { 81817, 81874 }, { 82068, 82068 }, { 82656, 82662 },
}
local function IsOtherSeason(questID)
    for _, range in ipairs(OTHER_SEASON) do
        if questID <= range[2] then
            return questID >= range[1] -- plages dans l'ordre
        end
    end
    return false
end

local function LinkItem(build, itemID, questID, own)
    if type(itemID) ~= "number" or itemID <= 0 then
        return
    end
    local quests = build.items[itemID]
    if not quests then
        quests = {}
        build.items[itemID] = quests
    end
    if quests[#quests] ~= questID then -- une quête lit ses objets à la suite
        quests[#quests + 1] = questID
    end
    build.questItems[itemID] = build.questItems[itemID] or own
end

-- Les objets de la quête (Items.lua) : à rapporter, donnés par le donneur,
-- utiles en route, ou qui la commencent. Pour toutes les quêtes, même celles
-- que le personnage ne peut pas prendre : il peut en avoir une dans son
-- journal que l'addon écarte (journalière, événement). own : l'objet n'existe
-- que pour la quête.
local function IndexItems(build, questID)
    if IsOtherSeason(questID) then
        return
    end
    local Quest = build.lib.Quest
    for _, objective in ipairs((Quest.objectives(questID) or {})[3] or {}) do
        LinkItem(build, objective[1], questID, false)
    end
    LinkItem(build, Quest.sourceItemId(questID), questID, true)
    for _, itemID in ipairs(Quest.requiredSourceItems(questID) or {}) do
        LinkItem(build, itemID, questID, false)
    end
    for _, itemID in ipairs((Quest.startedBy(questID) or {})[3] or {}) do
        LinkItem(build, itemID, questID, true)
    end
end

local function IndexQuest(build, questID)
    local lib = build.lib
    if IsOtherSeason(questID) then
        return
    end
    local quest = Reader(lib, questID)
    if not Available.FitsCharacter(quest, build.player, questID) then
        return
    end
    if IsClothDonation(quest) then
        build.cloth[questID] = true
    end
    -- La quête qui annonce celle-ci : pour remonter une suite jusqu'à son début.
    local nextQuest = quest("nextQuestInChain")
    if nextQuest and nextQuest ~= 0 and not build.previousOf[nextQuest] then
        build.previousOf[nextQuest] = questID
    end
    local area = quest("zoneOrSort")
    if area and area > 0 then
        local list = build.questsByArea[area]
        if not list then
            list = {}
            build.questsByArea[area] = list
        end
        list[#list + 1] = questID
    end
    local startedBy = lib.Quest.startedBy(questID)
    if startedBy then
        AddStarters(build, questID, NPC, startedBy[1])
        AddStarters(build, questID, OBJECT, startedBy[2])
    end
end

-- Commence l'index ; false si QuestieDB ne convient pas ou s'il est déjà fait.
function Data.StartIndex()
    local lib = Data.Lib()
    if not lib or Data.index or Data.build then
        return false
    end
    local build = {
        lib = lib,
        player = Data.Player(lib),
        ids = lib.Quest.GetAllIds(),
        position = 1,
        index = {},
        dungeons = {},
        questsByArea = {},
        previousOf = {},
        instanceAreas = {},
        dungeonOf = {},
        twins = {}, -- quête → ses copies (MergeTwins)
        pvp = {},
        stats = { groupfinder = 0, entrances = 0, maps = 0, areas = 0, battlegrounds = 0, raids = 0 },
        cloth = {},
        items = {}, -- objet → { quête, ... }
        questItems = {}, -- objets donnés par une quête, ou qui en commencent une
    }
    FindDungeons(build)
    Data.build = build
    return true
end

-- Une cible de la quête (PNJ ou objet) est-elle dans une instance de cette
-- zone ?
local function TargetsInside(lib, questID, areaID)
    local objectives = lib.Quest.objectives(questID)
    if not objectives then
        return false
    end
    for kind, entity in pairs({ [1] = lib.Npc, [2] = lib.Object }) do
        for _, objective in ipairs(objectives[kind] or {}) do
            local coords = (entity.spawns(objective[1]) or {})[areaID]
            if coords and coords[1] and IsInstanceCoord(coords[1]) then
                return true
            end
        end
    end
    return false
end

-- La section d'un donjon dans l'onglet : champ de bataille (liste du jeu),
-- arène (le nom le dit), raid (icône de l'entrée, sinon ses quêtes de raid),
-- sinon donjon.
local function Category(lib, dungeon)
    if dungeon.battleground then
        return "battleground"
    end
    if dungeon.groupFinder then
        return dungeon.groupFinder
    end
    if dungeon.norm:find("ar\195\168ne") or dungeon.norm:find("arena") then
        return "arena"
    end
    if dungeon.atlas == RAID_ATLAS then
        return "raid"
    end
    local raid = 0
    for _, questID in ipairs(dungeon.quests) do
        local ok, flags = pcall(lib.Quest.questFlags, questID)
        if ok and flags and flags % (RAID_FLAG * 2) >= RAID_FLAG then
            raid = raid + 1
        end
    end
    return raid >= RAID_SHARE * #dungeon.quests and "raid" or "dungeon"
end

local LevelRange, Chains, DistinctWings, WingOf

local function Level(lib, questID)
    local ok, level = pcall(lib.Quest.questLevel, questID)
    return ok and type(level) == "number" and level or 0
end

-- Niveaux d'un donjon : ceux de ses quêtes, sans les valeurs aberrantes
-- (une quête de niveau 1 ou 60 donnait « [1-60] ») : plus de 10 niveaux
-- d'écart avec le niveau du milieu.
function LevelRange(lib, quests)
    local levels = {}
    for _, questID in ipairs(quests) do
        local level = Level(lib, questID)
        if level > 0 then
            levels[#levels + 1] = level
        end
    end
    if #levels == 0 then
        return 0, 0
    end
    sort(levels)
    local middle = levels[math.floor((#levels + 1) / 2)]
    local low, high
    for _, level in ipairs(levels) do
        if abs(level - middle) <= 10 then
            low, high = low or level, level
        end
    end
    return low, high
end

-- Une quête de la base qui peut servir au personnage (race, classe…).
local function Fits(lib, build, questID)
    local ok, exists = pcall(lib.Quest.Exists, questID)
    if not ok or not exists then
        return false
    end
    local fits, result = pcall(Available.FitsCharacter, Reader(lib, questID), build.player, questID)
    return fits and result
end

-- Les quêtes à faire avant une quête, hors du donjon (« Une connaissance
-- d'Austrivage »), de la première à la dernière : un prérequis « single »
-- (le premier qui convient au personnage), ceux du groupe, sinon la quête
-- qui annonce celle-ci (nextQuestInChain). used[prérequis] = numéro du
-- groupe du donjon qui l'a déjà : il n'est pas repris ; host rend ce numéro
-- et shared la quête partagée, pour faire de la quête une branche de ce
-- groupe.
local function Prerequisites(lib, build, questID, inSet, used, depth)
    if depth > MAX_PREREQUISITES then
        return {}, nil, nil
    end
    local picks = {}
    local okSingle, single = pcall(lib.Quest.preQuestSingle, questID)
    local okGroup, group = pcall(lib.Quest.preQuestGroup, questID)
    if okSingle and single and #single > 0 then
        for _, previousID in ipairs(single) do
            if Fits(lib, build, previousID) then
                picks[1] = previousID
                break
            end
        end
    elseif okGroup and group and #group > 0 then
        for _, previousID in ipairs(group) do
            if Fits(lib, build, previousID) then
                picks[#picks + 1] = previousID
            end
        end
        sort(picks, function(a, b)
            return Level(lib, a) < Level(lib, b)
        end)
    elseif build.previousOf[questID] then
        picks[1] = build.previousOf[questID]
    end
    local list, host, shared = {}, nil, nil
    for _, previousID in ipairs(picks) do
        if not inSet[previousID] then
            if type(used[previousID]) == "number" then
                if not host then
                    host, shared = used[previousID], previousID
                end
            elseif not used[previousID] then
                used[previousID] = true -- en cours de remontée
                local earlier, earlierHost, earlierShared = Prerequisites(lib, build, previousID, inSet, used, depth + 1)
                if earlierHost and not host then
                    host, shared = earlierHost, earlierShared
                end
                for _, earlierID in ipairs(earlier) do
                    list[#list + 1] = earlierID
                end
                list[#list + 1] = previousID
            end
        end
    end
    return list, host, shared
end

local function IndexOf(list, value)
    for index, item in ipairs(list) do
        if item == value then
            return index
        end
    end
end

local function Slice(list, first, last)
    local part = {}
    for index = first, last do
        part[#part + 1] = list[index]
    end
    return part
end

local function Concat(a, b)
    local result = Slice(a, 1, #a)
    for _, item in ipairs(b) do
        result[#result + 1] = item
    end
    return result
end

-- Ajoute une branche à un groupe, après la quête partagée : le début commun
-- s'arrête à elle (ce qui suivait passe en tête de chaque branche). Partagée
-- dans la seule branche du groupe : celle-ci est coupée là. Dans une branche
-- parmi d'autres : la nouvelle reprend le début de celle-là.
local function AttachBranch(group, branch, shared)
    local i = IndexOf(group.prefix, shared)
    if i then
        if i < #group.prefix then
            local tail = Slice(group.prefix, i + 1, #group.prefix)
            for k, other in ipairs(group.branches) do
                group.branches[k] = Concat(tail, other)
            end
            group.prefix = Slice(group.prefix, 1, i)
        end
        group.branches[#group.branches + 1] = branch
        return
    end
    for k, other in ipairs(group.branches) do
        local j = IndexOf(other, shared)
        if j then
            if #group.branches == 1 then
                group.prefix = Concat(group.prefix, Slice(other, 1, j))
                group.branches[k] = Slice(other, j + 1, #other)
            else
                branch = Concat(Slice(other, 1, j), branch)
            end
            group.branches[#group.branches + 1] = branch
            return
        end
    end
    group.branches[#group.branches + 1] = branch
end

-- Toutes les étapes d'un groupe : le début commun, puis chaque branche.
function Data.GroupSteps(group)
    local steps, seen = {}, {}
    for _, part in ipairs({ group.prefix, unpack(group.branches) }) do
        for _, questID in ipairs(part) do
            if not seen[questID] then
                seen[questID] = true
                steps[#steps + 1] = questID
            end
        end
    end
    return steps
end

-- La même quête en plusieurs exemplaires, dont on ne peut faire qu'un : « Le
-- Décapeur 5200 ! » de Gnomeregan en a un par machine. Même nom, même niveau,
-- et chacun exclut l'autre. Rend les quêtes sans ces copies ; twins[quête
-- gardée] = ses copies.
local function MergeTwins(lib, quests, twins)
    local function Same(a, b)
        return IndexOf(lib.Quest.exclusiveTo(a) or {}, b) and IndexOf(lib.Quest.exclusiveTo(b) or {}, a)
            and lib.Quest.name(a) == lib.Quest.name(b) and Level(lib, a) == Level(lib, b)
    end
    local ordered, kept = Slice(quests, 1, #quests), {}
    sort(ordered)
    for _, questID in ipairs(ordered) do
        local twinOf
        for _, other in ipairs(kept) do
            local ok, same = pcall(Same, other, questID)
            if ok and same then
                twinOf = other
                break
            end
        end
        if twinOf then
            twins[twinOf] = twins[twinOf] or {}
            twins[twinOf][#twins[twinOf] + 1] = questID
        else
            kept[#kept + 1] = questID
        end
    end
    return kept
end

-- Les suites de quêtes d'un donjon : { questID, ... } de la première étape à
-- la dernière. B suit A quand A le dit (nextQuestInChain) ou quand A est un
-- prérequis de B. Une quête seule est une suite d'une étape. Chaque suite
-- commence par les quêtes à faire avant, même hors du donjon (Prerequisites).
function Chains(lib, quests, build)
    local inSet = {}
    for _, questID in ipairs(quests) do
        inSet[questID] = true
    end
    local nextOf, hasPrevious = {}, {}
    local function Link(a, b)
        if a ~= b and inSet[a] and inSet[b] and not nextOf[a] and not hasPrevious[b] then
            nextOf[a], hasPrevious[b] = b, true
        end
    end
    for _, questID in ipairs(quests) do
        local ok, nextQuest = pcall(lib.Quest.nextQuestInChain, questID)
        if ok and nextQuest then
            Link(questID, nextQuest)
        end
    end
    for _, questID in ipairs(quests) do
        for _, field in ipairs({ "preQuestSingle", "preQuestGroup" }) do
            local ok, previous = pcall(lib.Quest[field], questID)
            for _, previousID in ipairs(ok and previous or {}) do
                Link(previousID, questID)
            end
        end
    end
    local ordered = {}
    for i, questID in ipairs(quests) do
        ordered[i] = questID
    end
    sort(ordered, function(a, b)
        local la, lb = Level(lib, a), Level(lib, b)
        if la ~= lb then
            return la < lb
        end
        return a < b
    end)
    local chains, seen = {}, {}
    local function Follow(start)
        local chain, questID = {}, start
        while questID and not seen[questID] do
            seen[questID] = true
            chain[#chain + 1] = questID
            questID = nextOf[questID]
        end
        chains[#chains + 1] = chain
    end
    for _, questID in ipairs(ordered) do
        if not hasPrevious[questID] and not seen[questID] then
            Follow(questID)
        end
    end
    for _, questID in ipairs(ordered) do
        if not seen[questID] then
            Follow(questID) -- boucle dans les données : on la coupe
        end
    end
    if not build then
        return chains
    end
    -- Chaque suite commence par ses prérequis hors du donjon. Des suites qui
    -- partagent un prérequis font un groupe : { prefix = le début commun,
    -- branches = la suite de chacune }. « Cap sur les eaux troubles » et « Les
    -- magies de la cité Submergée » sont deux branches après « Une
    -- connaissance d'Austrivage » (demande du 21/12 : des branches à part).
    -- Une suite seule : un groupe sans début commun, d'une seule branche.
    local used, groups = {}, {}
    for _, chain in ipairs(chains) do
        local before, host, shared = Prerequisites(lib, build, chain[1], inSet, used, 1)
        local branch = Concat(before, chain)
        if host then
            AttachBranch(groups[host], branch, shared)
        else
            groups[#groups + 1] = { prefix = {}, branches = { branch } }
            host = #groups
        end
        for _, questID in ipairs(before) do
            used[questID] = host
        end
    end
    return groups
end

-- Des ailes qu'on peut départager par leurs niveaux : milieux tous différents.
function DistinctWings(wings)
    local seen = {}
    for _, wing in ipairs(wings) do
        local center = wing.lfgMin + wing.lfgMax
        if seen[center] then
            return false
        end
        seen[center] = true
    end
    return true
end

-- Le niveau où se fait une quête de donjon : celui de ses cibles. PNJ à
-- tuer : le plus haut (la quête finit là : « Au nom de la Lumière »,
-- Whitemane) ; objet : le premier PNJ qui le laisse tomber (« La vengeance
-- de Vorrel ») ; sans cible connue, le niveau de la quête.
local function TargetLevel(lib, questID)
    local ok, objectives = pcall(lib.Quest.objectives, questID)
    local level
    if ok and objectives then
        for _, objective in ipairs(objectives[1] or {}) do
            local found, npcLevel = pcall(lib.Npc.maxLevel, objective[1])
            if found and npcLevel and npcLevel > 1 then
                level = math.max(level or 0, npcLevel)
            end
        end
        for _, objective in ipairs(objectives[3] or {}) do
            local found, droppers = pcall(lib.Item.npcDrops, objective[1])
            local lowest
            for _, npcID in ipairs(found and droppers or {}) do
                local known, npcLevel = pcall(lib.Npc.maxLevel, npcID)
                if known and npcLevel and npcLevel > 1 then
                    lowest = math.min(lowest or npcLevel, npcLevel)
                end
            end
            if lowest then
                level = math.max(level or 0, lowest)
            end
        end
    end
    return level or Level(lib, questID)
end

-- L'aile d'une quête : une quête de raid va à l'aile raid s'il y en a une ;
-- sinon l'aile dont les niveaux conseillés contiennent celui de ses cibles,
-- et dont le milieu en est le plus proche.
function WingOf(lib, questID, wings)
    local candidates = wings
    local ok, flags = pcall(lib.Quest.questFlags, questID)
    if ok and flags and flags % (RAID_FLAG * 2) >= RAID_FLAG then
        local raids = {}
        for _, wing in ipairs(wings) do
            if wing.groupFinder == "raid" then
                raids[#raids + 1] = wing
            end
        end
        if #raids > 0 then
            candidates = raids
        end
    end
    local level = TargetLevel(lib, questID)
    local best, bestScore
    for _, wing in ipairs(candidates) do
        local outside = math.max(wing.lfgMin - level, level - wing.lfgMax, 0)
        local score = outside * 100 + abs(level - (wing.lfgMin + wing.lfgMax) / 2)
        if not bestScore or score < bestScore then
            best, bestScore = wing, score
        end
    end
    return best
end

-- Fin de la lecture : donjons des sources 3 et 4, quêtes de chaque donjon,
-- ailes rattachées à leur donjon, liste par niveau. Ne sont listés que les
-- donjons et raids confirmés par le jeu ; les champs de bataille et arènes
-- servent seulement à repérer les quêtes JcJ.
local function FinishDungeons(build)
    local lib = build.lib
    for areaID in pairs(build.instanceAreas) do
        AddDungeon(build, AreaName(areaID) or nil, "area:" .. areaID, "areas")
    end
    for areaID, quests in pairs(build.questsByArea) do
        local norm = LooseKey(AreaName(areaID) or nil)
        if norm and not build.dungeons[norm] and not build.zoneNames[norm] then
            for _, questID in ipairs(quests) do
                local ok, inside = pcall(TargetsInside, lib, questID, areaID)
                if ok and inside then
                    AddDungeon(build, AreaName(areaID), "area:" .. areaID, "areas")
                    break
                end
            end
        end
    end

    -- Une zone de quêtes dont le nom est dans celui d'une activité de la
    -- recherche de groupe (« Monastère écarlate » dans « Monastère Écarlate -
    -- Bibliothèque ») est un donjon : l'aile le confirmera.
    for areaID in pairs(build.questsByArea) do
        local key = LooseKey(AreaName(areaID) or nil)
        if key and key ~= "" and not build.dungeons[key] and not build.zoneNames[key] then
            local pattern = " " .. key .. " "
            for norm, activity in pairs(build.dungeons) do
                if activity.groupFinder and (" " .. norm .. " "):find(pattern, 1, true) then
                    AddDungeon(build, AreaName(areaID), "area:" .. areaID, "areas")
                    break
                end
            end
        end
    end

    -- 6. Les raids, par leurs quêtes de raid.
    for areaID, quests in pairs(build.questsByArea) do
        local key = LooseKey(AreaName(areaID) or nil)
        local existing = key and build.dungeons[key]
        if key and key ~= "" and not build.zoneNames[key]
            and not (existing and (existing.battleground or existing.groupFinder)) then
            local raid = 0
            for _, questID in ipairs(quests) do
                local ok, flags = pcall(lib.Quest.questFlags, questID)
                if ok and flags and flags % (RAID_FLAG * 2) >= RAID_FLAG then
                    raid = raid + 1
                end
            end
            if raid > 0 and (raid >= RAID_AREA_SHARE * #quests or (existing and existing.instance)) then
                local dungeon = AddDungeon(build, AreaName(areaID), "area:" .. areaID, "raids", true)
                dungeon.groupFinder = "raid"
            end
        end
    end

    for areaID, quests in pairs(build.questsByArea) do
        local dungeon = build.dungeons[LooseKey(AreaName(areaID) or nil) or ""]
        if dungeon then
            for _, questID in ipairs(quests) do
                dungeon.quests[#dungeon.quests + 1] = questID
            end
        end
    end

    -- Une aile sans quête (« Monastère Écarlate - Bibliothèque », « Temple
    -- d'Ahn'Qiraj ») confirme le donjon dont le nom est dans le sien (mots
    -- entiers), et lui donne sa catégorie, ses niveaux et ses entrées. Un nom
    -- contenu dans plusieurs ailes de catégories différentes reste douteux :
    -- on prend celle qui commence par lui.
    for _, parent in pairs(build.dungeons) do
        if #parent.quests > 0 and not parent.battleground then
            local pattern = " " .. parent.norm .. " "
            local best, dungeonWing
            for norm, wing in pairs(build.dungeons) do
                if wing ~= parent and #wing.quests == 0 and not wing.battleground
                    and (" " .. norm .. " "):find(pattern, 1, true) then
                    dungeonWing = dungeonWing or wing.groupFinder == "dungeon"
                    if wing.groupFinder and wing.lfgMin and wing.lfgMax then
                        parent.wings = parent.wings or {}
                        parent.wings[#parent.wings + 1] = wing
                    end
                    local starts = norm:sub(1, #parent.norm) == parent.norm
                    if not best or (starts and not best.starts) then
                        best = { wing = wing, starts = starts }
                    end
                    for _, entrance in ipairs(wing.entrances) do
                        parent.entrances[#parent.entrances + 1] = entrance
                    end
                    parent.atlas = parent.atlas or wing.atlas
                    if wing.lfgMin then
                        parent.lfgMin = math.min(parent.lfgMin or wing.lfgMin, wing.lfgMin)
                    end
                    if wing.lfgMax then
                        parent.lfgMax = math.max(parent.lfgMax or wing.lfgMax, wing.lfgMax)
                    end
                end
            end
            if best then
                parent.confirmed = parent.confirmed or best.wing.confirmed
                -- Une aile de donjon suffit à faire un donjon (Pic Rochenoire
                -- inférieur), même si l'autre est un raid ou si ses quêtes de
                -- raid (Pic supérieur) l'ont d'abord fait raid.
                if dungeonWing then
                    parent.groupFinder = "dungeon"
                else
                    parent.groupFinder = parent.groupFinder or best.wing.groupFinder
                end
            end
        end
    end

    -- Un donjon à plusieurs ailes dans la recherche de groupe (Monastère
    -- Écarlate : Cimetière, Bibliothèque, Armurerie, Cathédrale) est montré
    -- aile par aile, comme dans le jeu (demande du 21/12 : « il y a 4 donjons
    -- pas 1 »). QuestieDB range toutes ses quêtes dans une seule zone : chaque
    -- quête va à l'aile de ses cibles (WingOf). Des ailes aux mêmes niveaux ne
    -- se départagent pas : elles restent ensemble.
    for _, parent in pairs(build.dungeons) do
        if parent.wings and #parent.wings >= 2 and #parent.quests > 0 and DistinctWings(parent.wings) then
            sort(parent.wings, function(a, b)
                return a.lfgMin + a.lfgMax < b.lfgMin + b.lfgMax
            end)
            for _, wing in ipairs(parent.wings) do
                wing.quests, wing.confirmed, wing.wingOf = {}, true, parent
            end
            for _, questID in ipairs(parent.quests) do
                local wing = WingOf(lib, questID, parent.wings)
                wing.quests[#wing.quests + 1] = questID
            end
            parent.split = true
        end
    end

    local list = {}
    for _, dungeon in pairs(build.dungeons) do
        if (#dungeon.quests > 0 or dungeon.wingOf) and not dungeon.split then
            dungeon.category = Category(lib, dungeon)
            local pvp = dungeon.category == "battleground" or dungeon.category == "arena"
            if pvp then
                for _, questID in ipairs(dungeon.quests) do
                    build.pvp[questID] = true
                end
            elseif dungeon.confirmed then
                dungeon.atlas = dungeon.atlas or (dungeon.category == "raid" and RAID_ATLAS) or DUNGEON_ATLAS
                for _, questID in ipairs(dungeon.quests) do
                    build.dungeonOf[questID] = dungeon
                end
                dungeon.minLevel, dungeon.maxLevel = LevelRange(lib, dungeon.quests)
                if dungeon.lfgMin and dungeon.lfgMax then
                    dungeon.minLevel, dungeon.maxLevel = dungeon.lfgMin, dungeon.lfgMax -- niveaux conseillés du jeu
                end
                dungeon.chains = Chains(lib, MergeTwins(lib, dungeon.quests, build.twins), build)
                list[#list + 1] = dungeon
            end
        end
    end
    sort(list, function(a, b)
        if a.minLevel ~= b.minLevel then
            return a.minLevel < b.minLevel
        end
        return a.name < b.name
    end)
    build.stats.withQuests = #list
    return list
end

-- Lit count quêtes de plus ; true quand l'index est fini. Une quête que la
-- base ne sait pas lire est sautée, sans arrêter le reste.
function Data.BuildStep(count)
    local build = Data.build
    if not build then
        return Data.index ~= nil
    end
    local ids, last = build.ids, math.min(#build.ids, build.position + count - 1)
    for i = build.position, last do
        pcall(IndexQuest, build, ids[i])
        pcall(IndexItems, build, ids[i])
    end
    build.position = last + 1
    if build.position > #ids then
        Data.dungeons, Data.dungeonStats = FinishDungeons(build), build.stats
        Data.dungeonOf, Data.cloth, Data.pvp, Data.twins = build.dungeonOf, build.cloth, build.pvp, build.twins
        Data.items, Data.questItems = build.items, build.questItems
        Data.index, Data.build = build.index, nil
        return true
    end
    return false
end

-- Construit l'index en tâche de fond, puis appelle Data.onReady et onDone.
function Data.BuildIndex(onDone)
    if Data.index then
        return onDone and onDone()
    end
    Data.waiting = Data.waiting or {}
    Data.waiting[#Data.waiting + 1] = onDone
    if not Data.StartIndex() then
        return
    end
    local driver = CreateFrame("Frame")
    driver:SetScript("OnUpdate", function(self)
        if Data.BuildStep(BATCH) then
            self:SetScript("OnUpdate", nil)
            if Data.onReady then
                Data.onReady()
            end
            local waiting = Data.waiting
            Data.waiting = nil
            for _, fn in ipairs(waiting) do
                fn()
            end
        end
    end)
end

-- Les donjons à quêtes : { key, name, category, minLevel, maxLevel, quests,
-- chains, entrances, atlas }, par niveau ; vide tant que l'index n'est pas
-- fini. category : "dungeon" ou "raid" pour ne garder que ceux-là.
function Data.Dungeons(category)
    if not category then
        return Data.dungeons or {}
    end
    local list = {}
    for _, dungeon in ipairs(Data.dungeons or {}) do
        if dungeon.category == category then
            list[#list + 1] = dungeon
        end
    end
    return list
end

-- ---------------------------------------------------------------------------
-- Verdicts : quêtes disponibles maintenant

-- D'abord les quêtes à prendre, puis celles de trop haut niveau, puis les
-- grises : la première d'un groupe donne sa couleur au « ! ».
local function Rank(offer)
    return offer.trivial and 3 or offer.high and 2 or 1
end

local function SortOffers(offers)
    sort(offers, function(a, b)
        local rankA, rankB = Rank(a), Rank(b)
        if rankA ~= rankB then
            return rankA < rankB
        end
        if a.level ~= b.level then
            return a.level < b.level
        end
        if a.questID ~= b.questID then
            return a.questID < b.questID
        end
        return a.x < b.x
    end)
    return offers
end

-- Quête écartée par les options : dons d'étoffe, quêtes JcJ (champs de
-- bataille, arènes).
function Data.IsHidden(questID, options)
    return (options.hideCloth and Data.cloth and Data.cloth[questID])
        or (options.hidePvP and Data.pvp and Data.pvp[questID]) or false
end

-- Une fonction questID → verdict ({ trivial, high, repeatable, level }) ou
-- false, qui garde ses réponses le temps d'un affichage. options : trivial,
-- high (aussi les quêtes auxquelles il ne manque que le niveau ; high vaut
-- alors le niveau requis), hideCloth, hidePvP ; skip[questID] : quêtes que le
-- jeu montre déjà.
local function Verdicts(lib, player, options, skip)
    local verdicts = {}
    return function(questID)
        local verdict = verdicts[questID]
        if verdict == nil then
            verdict = false
            local quest = Reader(lib, questID)
            local ok, available = pcall(Available.IsAvailable, questID, quest, player, options.high)
            if ok and available and not (skip and skip[questID]) and not Data.IsHidden(questID, options) then
                local high = Available.IsTooHigh(quest, player) and quest("requiredLevel") or nil
                local trivial = not high and Available.IsTrivial(quest, player)
                if options.trivial or not trivial then
                    verdict = { trivial = trivial, high = high, repeatable = Available.IsRepeatable(quest), level = quest("questLevel") or 0 }
                end
            end
            verdicts[questID] = verdict
        end
        return verdict
    end
end

-- Une quête d'un donjon, coché ou non, porte son nom et son icône
-- (offer.dungeon, offer.dungeonAtlas). zoneID : la carte de zone du donneur.
local function Offer(questID, verdict, kind, starterID, x, y, zoneID)
    local dungeon = Data.dungeonOf and Data.dungeonOf[questID]
    return {
        questID = questID, x = x, y = y, zoneID = zoneID,
        trivial = verdict.trivial, high = verdict.high, repeatable = verdict.repeatable, level = verdict.level,
        kind = kind, starterID = starterID,
        dungeon = dungeon and dungeon.name, dungeonAtlas = dungeon and dungeon.atlas,
    }
end

local function ValidCoord(coord)
    local x, y = coord[1], coord[2]
    return x and y and x >= 0 and x <= 100 and y >= 0 and y <= 100
end

-- ---------------------------------------------------------------------------
-- Cartes de zone

local areasOfMap = {}

-- Zones de la base que montre cette carte.
function Data.AreasForMap(uiMapID)
    if not Data.index then
        return {}
    end
    local areas = areasOfMap[uiMapID]
    if not areas then
        areas = {}
        local info = C_Map.GetMapInfo(uiMapID)
        if info and info.name then
            for areaID in pairs(Data.index) do
                if IsAreaOfMap(areaID, uiMapID, info.name) then
                    areas[#areas + 1] = areaID
                end
            end
        end
        sort(areas)
        areasOfMap[uiMapID] = areas
    end
    return areas
end

-- Cartes où l'addon montre toujours les quêtes disponibles : les cartes de
-- zone (villes comprises). Les continents et le monde sont une option.
function Data.IsOfferMap(uiMapID)
    local info = uiMapID and C_Map.GetMapInfo(uiMapID)
    return info ~= nil and info.mapType == Enum.UIMapType.Zone
end

-- Les « ! » que le jeu montre déjà sur cette carte (débuts de suites de
-- quêtes, QuestOfferDataProvider) : l'addon ne les double pas.
local function ShownByTheGame(uiMapID)
    local shown = {}
    if C_QuestLine and C_QuestLine.GetAvailableQuestLines then
        for _, info in ipairs(C_QuestLine.GetAvailableQuestLines(uiMapID) or {}) do
            if info.questID then
                shown[info.questID] = true
            end
        end
    end
    return shown
end

-- Hurlevent, Orgrimmar, Forgefer, les Pitons-du-Tonnerre, Darnassus et
-- Fossoyeuse. Par numéros : Forever ne les marque pas comme villes
-- (C_Map.IsCityMap y répond non, tables du jeu 1.60.2).
local CITIES = { [1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true }

-- Taille d'une carte de zone, en points : l'unité de ns.Places (Places.lua).
local MAP_WIDTH, MAP_HEIGHT = 1002, 668

-- Le jeu dit-il ce point exploré ? Seulement dans le rectangle d'un lieu
-- découvert : entre deux lieux, il ne dit rien.
local function InExploredArea(uiMapID, x, y)
    local areas = C_MapExplorationInfo.GetExploredAreaIDsAtPosition(uiMapID, CreateVector2D(x, y))
    return areas ~= nil and #areas > 0
end

-- Le lieu de la carte le plus proche de ce point, celui où il est s'il est
-- dans un rectangle. nil pour une carte que la table ne connaît pas.
local function NearestPlace(uiMapID, x, y)
    x, y = x * MAP_WIDTH, y * MAP_HEIGHT
    local nearest, best
    for _, place in ipairs(ns.Places[uiMapID] or {}) do
        local dx = max(place[1] - x, 0, x - place[2])
        local dy = max(place[3] - y, 0, y - place[4])
        local distance = dx * dx + dy * dy
        if not best or distance < best then
            nearest, best = place, distance
        end
    end
    return nearest
end

-- Le coin de l'image d'un lieu, qui le distingue des autres sur sa carte.
local function Corner(x, y)
    return x .. ":" .. y
end

-- Les lieux dévoilés d'une carte : ceux dont le jeu dessine l'image.
local function ShownPlaces(uiMapID)
    local shown = {}
    if C_MapExplorationInfo.GetExploredMapTextures then
        for _, image in ipairs(C_MapExplorationInfo.GetExploredMapTextures(uiMapID) or {}) do
            shown[Corner(image.offsetX, image.offsetY)] = true
        end
    end
    return shown
end

-- Rend la fonction (carte de zone, x, y) → ce point est-il dévoilé (plus sous
-- le brouillard) ? Entre deux lieux, comme le plus proche : le quart des
-- donneurs y sont (Rigger Gizelton, au bord du Convent de Mannoroc). Les villes
-- n'ont pas de brouillard, et le jeu n'y dit rien d'exploré : toujours.
local function Explorer()
    if not (C_MapExplorationInfo and C_MapExplorationInfo.GetExploredAreaIDsAtPosition) then
        return function()
            return true
        end
    end
    local shownOf = {} -- lue une fois par carte
    return function(uiMapID, x, y)
        if CITIES[uiMapID] or InExploredArea(uiMapID, x, y) then
            return true
        end
        local place = NearestPlace(uiMapID, x, y)
        if not place then
            return false
        end
        if not place[5] then -- sans image : on demande au jeu, au milieu du lieu
            return InExploredArea(uiMapID, (place[1] + place[2]) / 2 / MAP_WIDTH, (place[3] + place[4]) / 2 / MAP_HEIGHT)
        end
        local shown = shownOf[uiMapID]
        if not shown then
            shown = ShownPlaces(uiMapID)
            shownOf[uiMapID] = shown
        end
        return shown[Corner(place[5], place[6])] == true
    end
end

-- ---------------------------------------------------------------------------
-- Placer un donneur sur la carte affichée

-- Les deux façons de placer un point sur la carte affichée, nil si elle ne
-- s'y prête pas :
--   InArea(zone de la base, x %, y %) : un donneur dans une zone ;
--   InZone(carte de zone, x, y) : une entrée de donjon, en coordonnées de sa
--   carte de zone.
-- Elles rendent x, y et la carte de zone du point, ou rien s'il n'est pas sur
-- la carte affichée. Tel quel sur la carte de la zone, par le rectangle de la
-- zone sur un continent ou le monde.
local function Placer(uiMapID)
    local info = C_Map.GetMapInfo(uiMapID)
    if not info then
        return nil
    end
    if info.mapType == Enum.UIMapType.Zone then
        return function(areaID, x, y)
            if IsAreaOfMap(areaID, uiMapID, info.name) then
                return x / 100, y / 100, uiMapID
            end
        end, function(zoneID, x, y)
            if zoneID == uiMapID then
                return x, y, zoneID
            end
        end
    end
    if not Points.IsHandledMap(uiMapID) then
        return nil
    end
    local zoneByName = {}
    for _, zoneID in ipairs(Points.ZonesOf(uiMapID)) do
        local zone = C_Map.GetMapInfo(zoneID)
        local norm = zone and Normalize(zone.name)
        if norm and not zoneByName[norm] then
            zoneByName[norm] = zoneID
        end
    end
    local zoneOfArea = {}
    local function ZoneOfArea(areaID)
        local zoneID = zoneOfArea[areaID]
        if zoneID == nil then
            zoneID = MAP_OF_AREA[areaID] or zoneByName[Normalize(AreaName(areaID) or nil) or ""] or false
            zoneOfArea[areaID] = zoneID
        end
        return zoneID
    end
    local function InZone(zoneID, x, y)
        if zoneID == uiMapID then
            return x, y -- entrée relevée sur cette carte même (continent)
        end
        local rect = zoneID and Points.RectOn(zoneID, uiMapID)
        if rect then
            return rect[1] + x * (rect[2] - rect[1]), rect[3] + y * (rect[4] - rect[3]), zoneID
        end
    end
    return function(areaID, x, y)
        return InZone(ZoneOfArea(areaID), x / 100, y / 100)
    end, InZone
end

-- ---------------------------------------------------------------------------
-- Quêtes disponibles

-- Les quêtes disponibles sur une carte de zone, et avec options.everywhere
-- sur un continent ou le monde, une par emplacement de donneur : { questID,
-- x, y, zoneID, trivial, high, repeatable, level, kind, starterID }.
-- options.trivial : aussi les quêtes grises ; options.high : aussi celles de
-- trop haut niveau ; options.exploredOnly : seulement là où la carte de la
-- zone est dévoilée. Dans l'ordre de Rank, puis par niveau.
function Data.OffersOnMap(uiMapID, options)
    options = options or {}
    local result = {}
    local lib = Data.Lib()
    local isZone = Data.IsOfferMap(uiMapID)
    if not lib or not Data.index or not (isZone or (options.everywhere and Points.IsHandledMap(uiMapID))) then
        return result
    end
    local InArea = Placer(uiMapID)
    local IsExplored = Explorer()
    -- Le jeu ne montre ses « ! » que sur les cartes de zone : ailleurs, rien
    -- à ne pas doubler.
    local Verdict = Verdicts(lib, Data.Player(lib), options, isZone and ShownByTheGame(uiMapID) or nil)
    local function AddArea(areaID)
        for _, entry in ipairs(Data.index[areaID]) do
            local questID, kind, starterID = entry[1], entry[2], entry[3]
            local verdict = Verdict(questID)
            if verdict then
                local entity = kind == NPC and lib.Npc or lib.Object
                for _, coord in ipairs((entity.spawns(starterID) or {})[areaID] or {}) do
                    if ValidCoord(coord) then
                        local x, y, zoneID = InArea(areaID, coord[1], coord[2])
                        if not options.exploredOnly or IsExplored(zoneID, coord[1] / 100, coord[2] / 100) then
                            result[#result + 1] = Offer(questID, verdict, kind, starterID, x, y, zoneID)
                        end
                    end
                end
            end
        end
    end
    if isZone then
        for _, areaID in ipairs(Data.AreasForMap(uiMapID)) do
            AddArea(areaID)
        end
    else
        for areaID in pairs(Data.index) do
            if InArea(areaID, 0, 0) then -- zone dessinée sur cette carte
                AddArea(areaID)
            end
        end
    end
    return SortOffers(result)
end

-- ---------------------------------------------------------------------------
-- Quêtes des donjons cochés, sur toutes les cartes

-- Les débuts des quêtes de donjon choisies (selected[questID], onglet
-- Donjons) et disponibles, sur une carte de zone, de continent ou du monde.
-- Chaque point dit son donjon (offer.dungeon) ; un donneur dans le donjon est
-- montré à ses entrées (offer.inside).
function Data.DungeonOffers(uiMapID, selected, options)
    options = options or {}
    local result = {}
    local lib = Data.Lib()
    local InArea, InZone
    if lib and Data.index and uiMapID then
        InArea, InZone = Placer(uiMapID)
    end
    if not InArea then
        return result
    end
    local player = Data.Player(lib)
    local Verdict = Verdicts(lib, player, options)

    local function Add(questID, verdict, kind, starterID, dungeon, inside, x, y, zoneID)
        if x then
            local offer = Offer(questID, verdict, kind, starterID, x, y, zoneID)
            offer.dungeon, offer.inside = dungeon.name, inside
            result[#result + 1] = offer
        end
    end

    for _, dungeon in ipairs(Data.Dungeons()) do
        for _, questID in ipairs(Data.Steps(dungeon)) do
            if selected[questID] then
                local verdict = Verdict(questID)
                for _, twinID in ipairs(not verdict and Data.twins and Data.twins[questID] or {}) do
                    verdict = verdict or Verdict(twinID)
                    if verdict then
                        questID = twinID -- la copie qui se prend
                        break
                    end
                end
                local startedBy = verdict and lib.Quest.startedBy(questID)
                for kind, starters in pairs(startedBy and { [NPC] = startedBy[1], [OBJECT] = startedBy[2] } or {}) do
                    local entity = kind == NPC and lib.Npc or lib.Object
                    for _, starterID in ipairs(starters) do
                        if Friendly(lib, kind, starterID, player.faction) then
                            local atEntrance = false
                            for areaID, coords in pairs(entity.spawns(starterID) or {}) do
                                for _, coord in ipairs(coords) do
                                    if ValidCoord(coord) then
                                        Add(questID, verdict, kind, starterID, dungeon, false, InArea(areaID, coord[1], coord[2]))
                                    elseif IsInstanceCoord(coord) and not atEntrance then
                                        atEntrance = true
                                        for _, entrance in ipairs(dungeon.entrances) do
                                            Add(questID, verdict, kind, starterID, dungeon, true, InZone(entrance.mapID, entrance.x, entrance.y))
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return SortOffers(result)
end

-- Toutes les étapes des suites d'un donjon, prérequis hors du donjon compris.
function Data.Steps(dungeon)
    local steps = {}
    for _, group in ipairs(dungeon.chains or {}) do
        for _, questID in ipairs(Data.GroupSteps(group)) do
            steps[#steps + 1] = questID
        end
    end
    return steps
end

-- Nombre de quêtes qu'on peut prendre maintenant pour ce donjon.
function Data.CountAvailable(dungeon, options)
    local lib = Data.Lib()
    if not lib then
        return 0
    end
    local Verdict = Verdicts(lib, Data.Player(lib), options or {})
    local count = 0
    for _, questID in ipairs(dungeon.quests) do
        local verdict = Verdict(questID)
        if verdict and not verdict.high then
            count = count + 1
        end
    end
    return count
end

-- Une même quête à moins de 5 % de la carte : un seul « ! ». QuestieDB note
-- plusieurs positions voisines pour un donneur qui se déplace.
local REPEAT_DISTANCE = 0.05
function Data.WithoutRepeats(offers)
    local kept, result = {}, {}
    for _, offer in ipairs(offers) do
        local places, near = kept[offer.questID], false
        for _, place in ipairs(places or {}) do
            if abs(place.x - offer.x) < REPEAT_DISTANCE and abs(place.y - offer.y) < REPEAT_DISTANCE then
                near = true
                break
            end
        end
        if not near then
            if not places then
                places = {}
                kept[offer.questID] = places
            end
            places[#places + 1] = offer
            result[#result + 1] = offer
        end
    end
    return result
end

-- Ajoute les quêtes de donjon aux quêtes de la zone, sans doublon : une
-- quête déjà là au même endroit reçoit seulement le nom de son donjon.
function Data.MergeOffers(offers, dungeonOffers)
    for _, extra in ipairs(dungeonOffers) do
        local same
        for _, offer in ipairs(offers) do
            if offer.questID == extra.questID and abs(offer.x - extra.x) < 1e-4 and abs(offer.y - extra.y) < 1e-4 then
                same = offer
                break
            end
        end
        if same then
            same.dungeon = extra.dungeon
        else
            offers[#offers + 1] = extra
        end
    end
    return SortOffers(offers)
end

-- ---------------------------------------------------------------------------
-- Onglet Donjons : état de chaque quête, donneur

-- Une fonction questID → état, raison, valeur, pour la liste de l'onglet et
-- l'infobulle des objets ; puis le personnage lu pour l'occasion :
--   "done"      faite
--   "complete"  dans le journal, à rendre
--   "active"    dans le journal
--   "available" à prendre ; "trivial" à prendre, mais grise
--   "locked"    pas encore : raison et valeur d'Available.Check
local STATUS_RANK = { locked = 0, trivial = 1, available = 2, active = 3, complete = 4, done = 5 }

function Data.StatusReader()
    local lib = Data.Lib()
    if not lib then
        return function()
            return "locked"
        end
    end
    local player = Data.Player(lib)
    local function Status(questID)
        local quest = Reader(lib, questID)
        local ok, available, reason, value = pcall(Available.Check, questID, quest, player)
        if not ok then
            return "locked"
        end
        if available then
            return Available.IsTrivial(quest, player) and "trivial" or "available"
        end
        if reason == "completed" then
            return "done"
        end
        if reason == "active" then
            return C_QuestLog.IsComplete(questID) and "complete" or "active"
        end
        return "locked", reason, value
    end
    -- Une quête en plusieurs exemplaires (MergeTwins) a l'état du plus avancé.
    return function(questID)
        local status, reason, value = Status(questID)
        for _, twinID in ipairs(Data.twins and Data.twins[questID] or {}) do
            local other, otherReason, otherValue = Status(twinID)
            if STATUS_RANK[other] > STATUS_RANK[status] then
                status, reason, value = other, otherReason, otherValue
            end
        end
        return status, reason, value
    end, player
end

-- Le premier donneur de la quête et où il est : nom, lieu, dans une instance ?
function Data.Giver(questID)
    local lib = Data.Lib()
    local startedBy = lib and lib.Quest.startedBy(questID)
    if not startedBy then
        return nil
    end
    for kind, starters in pairs({ [NPC] = startedBy[1], [OBJECT] = startedBy[2] }) do
        local entity = kind == NPC and lib.Npc or lib.Object
        for _, starterID in ipairs(starters) do
            for areaID, coords in pairs(entity.spawns(starterID) or {}) do
                local inside = coords[1] and IsInstanceCoord(coords[1]) or false
                return entity.name(starterID), AreaName(areaID) or nil, inside
            end
            return entity.name(starterID)
        end
    end
end

function Data.QuestLevel(questID)
    local lib = Data.Lib()
    local ok, level = pcall(lib.Quest.questLevel, questID)
    return ok and level or 0
end

-- ---------------------------------------------------------------------------
-- Où est le donneur d'une quête (clic dans le volet des donjons)

local zoneByKey

-- La carte de zone qui porte le nom d'une zone de la base.
local function ZoneMapOf(areaID)
    if not zoneByKey then
        zoneByKey = {}
        local root = (C_Map.GetFallbackWorldMapID and C_Map.GetFallbackWorldMapID()) or WORLD_MAP
        for _, zoneID in ipairs(Points.ZonesOf(root)) do
            local zone = C_Map.GetMapInfo(zoneID)
            local key = zone and LooseKey(zone.name)
            if key and not zoneByKey[key] then
                zoneByKey[key] = zoneID
            end
        end
    end
    return MAP_OF_AREA[areaID] or zoneByKey[LooseKey(AreaName(areaID) or nil) or ""]
end

-- La carte de zone et la position (0 à 1) du premier donneur de la quête ;
-- dans une instance, l'entrée du donjon si on la connaît. nil sinon.
function Data.Locate(questID)
    local lib = Data.Lib()
    local startedBy = lib and lib.Quest.startedBy(questID)
    if not startedBy then
        return nil
    end
    for _, kind in ipairs({ NPC, OBJECT }) do
        local entity = kind == NPC and lib.Npc or lib.Object
        for _, starterID in ipairs(startedBy[kind] or {}) do
            for areaID, coords in pairs(entity.spawns(starterID) or {}) do
                for _, coord in ipairs(coords) do
                    if ValidCoord(coord) then
                        local zoneID = ZoneMapOf(areaID)
                        if zoneID then
                            return zoneID, coord[1] / 100, coord[2] / 100
                        end
                    elseif IsInstanceCoord(coord) then
                        local dungeon = Data.dungeonOf and Data.dungeonOf[questID]
                        local entrance = dungeon and dungeon.entrances[1]
                        if entrance then
                            return entrance.mapID, entrance.x, entrance.y
                        end
                    end
                end
            end
        end
    end
    return nil
end
