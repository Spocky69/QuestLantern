-- Available.lua : une quête de la base peut-elle être prise maintenant par
-- ce personnage ?
--
-- Les règles suivent la liste des vérifications de Questie
-- (QuestieDB.IsDoable), réécrite ici : quête faite ou dans le journal,
-- race, classe, niveau, prérequis, quêtes exclusives, suite de la chaîne,
-- quêtes d'introduction (breadcrumbs), métier, réputation, sort.
-- En plus, l'addon écarte ce qu'il ne peut pas savoir sans le PNJ sous les
-- yeux : les quêtes d'événements saisonniers, les quêtes journalières et
-- celles dont la base ne connaît pas la condition (LacksCondition).
--
-- Pas d'interface ni d'API du jeu ici : quest(field) lit un champ de la base,
-- player décrit le personnage (Data.lua le remplit dans le jeu, les tests à
-- la main).
local _, ns = ...

local Available = {}
ns.Available = Available

local ipairs = ipairs

-- Bits de QuestieDB (Enum.questFlags, Enum.specialFlags).
local DAILY, WEEKLY, MONTHLY = 4096, 32768, 65536
local REPEATABLE = 1

-- Catégories de quêtes des événements (QuestSort du jeu, en négatif dans
-- zoneOrSort) : Voile d'hiver, Fête des moissons, Semaine des enfants,
-- De l'amour dans l'air, Bienfaits du pèlerin, Jardinage, Fête des Brasseurs,
-- Solstice d'été, Fête lunaire, Foire de Sombrelune, Jour des morts,
-- Saisonnier, Sanssaint, Invasion, Guerre d'Ahn'Qiraj.
local EVENT_SORTS = {
    [-404] = true, [-402] = true, [-378] = true, [-376] = true, [-375] = true, [-374] = true,
    [-370] = true, [-369] = true, [-366] = true, [-364] = true, [-41] = true, [-22] = true,
    [-21] = true, [-368] = true, [-365] = true,
}

local function HasBit(value, flag)
    return value ~= nil and value % (flag * 2) >= flag
end

-- Masque de race ou de classe : 0 ou rien veut dire « tout le monde ».
-- mine est le bit du personnage, une puissance de deux. Pas de bit.band :
-- les races Skyborne de Forever (2^32, 2^33) dépassent ses 32 bits.
local function MaskAllows(required, mine)
    if not required or required == 0 or not mine then
        return true
    end
    return math.floor(required / mine) % 2 == 1
end

local function AnyIn(list, set)
    for _, id in ipairs(list or {}) do
        if set[id] then
            return true
        end
    end
    return false
end

local function Known(id)
    return id and id ~= 0
end

function Available.IsRepeatable(quest)
    return HasBit(quest("specialFlags"), REPEATABLE)
end

-- Quête dont la base ignore la vraie condition : de niveau 20 ou plus, elle la
-- dit prenable dès le niveau 1, sans rien d'autre à remplir. En jeu, il faut
-- autre chose, que l'addon ne peut pas voir : une récompense débloquée sur le
-- compte, un livre ou une caisse à rapporter, un concours en cours... Vu chez
-- Wiley l'aubergiste, à Cabestan (« Récompense d'héritage »). La classe et la
-- race ne comptent pas comme une condition : l'une de ces récompenses en a.
local UNKNOWN_FROM = 20
local CONDITIONS = {
    "preQuestSingle", "preQuestGroup", "parentQuest", "availableStartingWith",
    "requiredSkill", "requiredMinRep", "requiredMaxRep", "requiredSpell",
}
-- Vraies quêtes ouvertes à tous malgré tout : La Corne de Xelthos (voleur),
-- et Une triste fin (corps d'un garde des Veilleurs, au Bois de la Pénombre),
-- dite de niveau 60 mais faite en jeu au niveau 34.
local REALLY_OPEN = { [78261] = true, [98372] = true }

function Available.LacksCondition(quest, questID)
    local minLevel, level = quest("requiredLevel"), quest("questLevel")
    if not minLevel or minLevel > 1 or not level or level < UNKNOWN_FROM or REALLY_OPEN[questID] then
        return false
    end
    for _, field in ipairs(CONDITIONS) do
        local value = quest(field)
        if type(value) == "table" then
            value = value[1]
        end
        if Known(value) then
            return false
        end
    end
    return true
end

-- La race et la classe du personnage conviennent-elles à la quête ?
function Available.FitsRaceAndClass(quest, player)
    return MaskAllows(quest("requiredRaces"), player.raceMask) and MaskAllows(quest("requiredClasses"), player.classMask)
end

-- Quête qui revient : d'un événement, ou de chaque jour, semaine ou mois.
function Available.IsPeriodic(quest)
    local sort = quest("zoneOrSort")
    if sort and EVENT_SORTS[sort] then
        return true
    end
    local flags = quest("questFlags")
    return HasBit(flags, DAILY) or HasBit(flags, WEEKLY) or HasBit(flags, MONTHLY)
end

-- Ce qui ne change pas pour un personnage : on l'écarte dès l'index
-- (Data.lua), pour ne garder que les quêtes qui peuvent un jour lui servir.
function Available.FitsCharacter(quest, player, questID)
    if Available.IsPeriodic(quest) or Available.LacksCondition(quest, questID) then
        return false
    end
    return Available.FitsRaceAndClass(quest, player)
end

-- La quête peut-elle être prise maintenant ? (ce qui change en jouant)
-- player : level, completed[id], active[id], skills[id] = rang,
-- Reputation(factionID), KnowsSpell(spellID).
-- Rend true, ou false avec la raison et ce qui manque :
--   "active", "completed", "level" (niveau requis), "maxLevel",
--   "prequest" (une quête à faire avant), "parent", "chain", "exclusive",
--   "breadcrumb", "disabled", "until", "starting", "skill" ({ métier, rang }),
--   "reputation" ({ faction, valeur }), "spell".
-- anyLevel : sans regarder le niveau requis (quêtes haut niveau).
function Available.Check(questID, quest, player, anyLevel)
    local completed, active = player.completed, player.active
    if active[questID] then
        return false, "active"
    end
    if completed[questID] and not Available.IsRepeatable(quest) then
        return false, "completed"
    end

    local minLevel, maxLevel = quest("requiredLevel"), quest("requiredMaxLevel")
    if minLevel and minLevel > player.level and not anyLevel then
        return false, "level", minLevel
    end
    if maxLevel and maxLevel > 0 and player.level > maxLevel then
        return false, "maxLevel", maxLevel
    end

    -- Prérequis : une seule de la liste « single » suffit ; sinon toutes
    -- celles du groupe.
    local single = quest("preQuestSingle")
    if single and #single > 0 then
        if not AnyIn(single, completed) then
            return false, "prequest", single[1]
        end
    else
        for _, id in ipairs(quest("preQuestGroup") or {}) do
            if not completed[id] then
                return false, "prequest", id
            end
        end
    end

    local parent = quest("parentQuest")
    if Known(parent) and not active[parent] then
        return false, "parent", parent
    end
    local nextQuest = quest("nextQuestInChain")
    if Known(nextQuest) and (completed[nextQuest] or active[nextQuest]) then
        return false, "chain", nextQuest
    end
    local exclusive = quest("exclusiveTo")
    if AnyIn(exclusive, completed) or AnyIn(exclusive, active) then
        return false, "exclusive"
    end

    -- Quête d'introduction : inutile si la quête vers laquelle elle mène est
    -- faite ou prise ; et une quête ne s'offre pas pendant que l'une de ses
    -- introductions est dans le journal.
    local target = quest("breadcrumbForQuestId")
    if Known(target) and (completed[target] or active[target]) then
        return false, "breadcrumb", target
    end
    if AnyIn(quest("breadcrumbs"), active) then
        return false, "breadcrumb"
    end

    local disabledBy = quest("disabledByQuest")
    if Known(disabledBy) and active[disabledBy] then
        return false, "disabled", disabledBy
    end
    local untilDone = quest("availableUntilCompleted")
    if Known(untilDone) and completed[untilDone] then
        return false, "until", untilDone
    end
    local startingWith = quest("availableStartingWith")
    if Known(startingWith) and not (completed[startingWith] or active[startingWith]) then
        return false, "starting", startingWith
    end

    local skill = quest("requiredSkill")
    if skill and skill[1] and skill[1] ~= 0 then
        local rank = player.skills[skill[1]]
        if not rank or rank < (skill[2] or 0) then
            return false, "skill", skill
        end
    end

    local minRep, maxRep = quest("requiredMinRep"), quest("requiredMaxRep")
    if minRep and minRep[1] and player.Reputation(minRep[1]) < minRep[2] then
        return false, "reputation", minRep
    end
    if maxRep and maxRep[1] and player.Reputation(maxRep[1]) >= maxRep[2] then
        return false, "reputation", maxRep
    end

    local spell = quest("requiredSpell")
    if Known(spell) then
        local knows = player.KnowsSpell(math.abs(spell))
        if (spell > 0 and not knows) or (spell < 0 and knows) then
            return false, "spell", spell
        end
    end
    return true
end

function Available.IsAvailable(questID, quest, player, anyLevel)
    return (Available.Check(questID, quest, player, anyLevel)) == true
end

-- Quête haut niveau : le personnage n'a pas encore le niveau requis.
function Available.IsTooHigh(quest, player)
    return (quest("requiredLevel") or 0) > player.level
end

-- Quête grise : trop basse pour rapporter de l'expérience, comme dans le
-- journal du jeu. Un niveau 0 ou négatif suit celui du personnage.
function Available.IsTrivial(quest, player)
    local level = quest("questLevel")
    return level ~= nil and level > 0 and player.level - level > player.greenRange
end
