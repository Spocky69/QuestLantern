-- Items.lua : à quelles quêtes sert un objet, où en est le personnage, et
-- l'objet sert-il encore à l'une d'elles ? (demande du 24/12)
--
-- Les liens viennent de Data.lua (Data.items), l'état de chaque quête du
-- lecteur du volet des donjons (Data.StatusReader). Pas d'interface ici :
-- ItemTooltip.lua écrit les lignes.
--
-- L'addon ne dit « ne sert plus » que s'il en est sûr : une quête dont il ne
-- connaît pas la condition (événement, journalière, quête cachée par une
-- option) l'en empêche.
--
-- Seulement les objets de quête (demande du 26/12) : une étoffe, une perle ou
-- une potion qu'une quête réclame sert d'abord à autre chose, son infobulle ne
-- change pas.
local _, ns = ...

local Data, Available = ns.Data, ns.Available

local Items = {}
ns.Items = Items

local ipairs, pcall, sort = ipairs, pcall, table.sort

local QUEST_CLASS = 12 -- Enum.ItemClass.Questitem
-- « Divers » et « Consommable, autre » : le jeu y range des objets qui ne
-- servent qu'à une quête (pages des Vertes collines, poupée de Pamela), mais
-- aussi quelques cuirs, montures et passe-partout. Leurs quêtes sont montrées,
-- sans jamais dire « ne sert plus ».
local MISC_CLASS = 15 -- Enum.ItemClass.Miscellaneous
local CONSUMABLE_CLASS, CONSUMABLE_OTHER = 0, 8 -- Enum.ItemClass.Consumable
-- Un objet divers qui sert à plus de quêtes que ça ne montre que celles du
-- journal ; un objet de quête montre les premières.
local MANY = 3

-- Raisons d'Available.Check qui ferment une quête pour de bon.
local CLOSED = { chain = true, exclusive = true, ["until"] = true, maxLevel = true }

-- Où en est le personnage, du plus utile au moins utile.
local ACTIVE, TODO, DONE, GONE = 1, 2, 3, 4
Items.ACTIVE, Items.TODO, Items.DONE, Items.GONE = ACTIVE, TODO, DONE, GONE

local Status, player -- lus une fois, jusqu'à Items.Forget

-- Le journal, le niveau ou une option a changé.
function Items.Forget()
    Status, player = nil, nil
end

-- L'état d'une quête : { questID, rank, status, reason, value }, ou nil si elle
-- n'est pas pour ce personnage ; puis true si elle pourrait servir encore sans
-- que l'addon le sache.
local function Look(questID, options)
    local status, reason, value = Status(questID)
    local entry = { questID = questID, status = status, reason = reason, value = value }
    if status == "active" or status == "complete" then
        entry.rank = ACTIVE
        return entry
    end
    local Quest = Data.Lib().Quest
    local function quest(field)
        return Quest[field](questID)
    end
    if status == "done" then
        entry.rank = DONE
        return entry, Available.IsPeriodic(quest) -- faite, mais elle reviendra
    end

    -- Pas dans le journal, pas faite : le personnage peut-il la prendre ?
    if not Available.FitsRaceAndClass(quest, player) then
        return nil, false
    end
    local given = Data.HasGiverFor(questID, player.faction)
    if given == false then
        return nil, false -- l'autre faction
    end
    if given == nil or not Available.FitsCharacter(quest, player, questID) or Data.IsHidden(questID, options) then
        return nil, true
    end
    if status == "locked" and not reason then
        return nil, true -- la base ne sait pas la lire
    end
    -- « breadcrumb » avec une valeur : la quête vers laquelle elle mène est
    -- faite ou prise. Sans valeur, c'est son introduction qui est en cours.
    if CLOSED[reason] or (reason == "breadcrumb" and value) then
        entry.rank = GONE
    else
        entry.rank = TODO
    end
    return entry
end

-- true : un objet de quête ; false : un objet divers, qui n'en est peut-être
-- pas un ; nil : un objet ordinaire, dont on ne dit rien.
local function Kind(itemID)
    if Data.questItems[itemID] then
        return true
    end
    local Item = Data.Lib().Item
    local ok, class = pcall(Item.class, itemID)
    if not ok then
        return nil
    elseif class == QUEST_CLASS then
        return true
    elseif class == MISC_CLASS then
        return false
    elseif class == CONSUMABLE_CLASS then
        local read, subClass = pcall(Item.subClass, itemID)
        if read and subClass == CONSUMABLE_OTHER then
            return false
        end
    end
    return nil
end

-- Les quêtes à montrer pour un objet, { questID, rank, status, reason, value },
-- d'abord celles du journal ; combien d'autres sont à prendre ; et true si
-- l'objet ne sert plus à aucune quête. nil : rien à en dire.
function Items.Look(itemID, options)
    local linked = Data.items and Data.items[itemID]
    if not linked then
        return nil
    end
    local isQuestItem = Kind(itemID)
    if isQuestItem == nil then
        return nil
    end
    if not Status then
        Status, player = Data.StatusReader()
    end
    if not player then
        return nil
    end

    -- Une quête en plusieurs exemplaires (même nom) : le plus utile.
    local placeOf, entries, unsure = {}, {}, false
    for _, questID in ipairs(linked) do
        local ok, entry, maybe = pcall(Look, questID, options)
        unsure = unsure or not ok or maybe
        if ok and entry then
            local name = Data.QuestName(questID)
            local place = placeOf[name] or #entries + 1
            placeOf[name] = place
            if not entries[place] or entry.rank < entries[place].rank then
                entries[place] = entry
            end
        end
    end

    local count = { 0, 0, 0, 0 }
    for _, entry in ipairs(entries) do
        entry.level = Data.QuestLevel(entry.questID)
        count[entry.rank] = count[entry.rank] + 1
    end
    sort(entries, function(a, b)
        if a.rank ~= b.rank then
            return a.rank < b.rank
        elseif a.level ~= b.level then
            return a.level < b.level
        end
        return a.questID < b.questID
    end)

    local shown, more = {}, 0
    local todo = 0
    for _, entry in ipairs(entries) do
        local show
        if entry.rank == ACTIVE then
            show = true
        elseif entry.rank == TODO then
            if isQuestItem then
                todo = todo + 1
                show = todo <= MANY
                more = more + (show and 0 or 1)
            else
                -- Objet divers : pas les quêtes grises.
                show = #linked <= MANY and (options.trivial or entry.status ~= "trivial")
            end
        else
            -- Faite ou fermée : seulement si c'est tout ce qu'il y a à dire.
            show = isQuestItem and count[ACTIVE] + count[TODO] == 0 and #shown < MANY
        end
        if show then
            shown[#shown + 1] = entry
        end
    end
    if #shown == 0 then
        return nil
    end
    local useless = isQuestItem and not unsure and count[ACTIVE] + count[TODO] == 0
    return shown, more, useless
end

-- Combien d'exemplaires la quête en a compté : fait, demandé. nil si l'objet
-- n'est pas l'un de ses objectifs.
function Items.Progress(questID, itemID)
    local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID) or Data.Lib().Item.name(itemID)
    if not name or name == "" then
        return nil
    end
    for _, objective in ipairs(C_QuestLog.GetQuestObjectives(questID) or {}) do
        if objective.type == "item" and (objective.numRequired or 0) > 0
            and objective.text and objective.text:find(name, 1, true) then
            return objective.numFulfilled or 0, objective.numRequired
        end
    end
end
