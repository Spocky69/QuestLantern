-- Tests d'Available.lua : une quête peut-elle être prise maintenant ?

local Available = Game.load({ "Locale.lua", "Available.lua" }).Available

-- Une quête de la base, champ par champ.
local function Quest(fields)
    return function(field)
        return fields[field]
    end
end

local function Player(extra)
    local player = {
        level = 20, raceMask = 1, classMask = 1, faction = "Alliance", greenRange = 5,
        completed = {}, active = {}, skills = {}, reputation = {}, spells = {},
    }
    for key, value in pairs(extra or {}) do
        player[key] = value
    end
    player.Reputation = function(factionID)
        return player.reputation[factionID] or 0
    end
    player.KnowsSpell = function(spellID)
        return player.spells[spellID] == true
    end
    return player
end

local function Can(fields, player, questID)
    return Available.IsAvailable(questID or 100, Quest(fields), player or Player())
end

-- ---------------------------------------------------------------------------
-- Ce qui ne change pas pour un personnage

test("personnage : race et classe", function()
    local human, orc = Player({ raceMask = 1 }), Player({ raceMask = 2 })
    local allianceOnly = Quest({ requiredRaces = 1 + 4 + 8 + 64 })
    expectEqual(Available.FitsCharacter(allianceOnly, human), true, "humain")
    expectEqual(Available.FitsCharacter(allianceOnly, orc), false, "orc")
    expectEqual(Available.FitsCharacter(Quest({ requiredRaces = 0 }), orc), true, "0 : tout le monde")
    local mage = Player({ classMask = 128 })
    expectEqual(Available.FitsCharacter(Quest({ requiredClasses = 1 }), mage), false, "quête de guerrier")
    expectEqual(Available.FitsCharacter(Quest({ requiredClasses = 1 + 128 }), mage), true)
end)

test("personnage : les races Skyborne de Forever dépassent 32 bits", function()
    local skyborne = Player({ raceMask = 2 ^ 32 })
    local withSkyborne = Quest({ requiredRaces = 2 ^ 32 + 1 })
    expectEqual(Available.FitsCharacter(withSkyborne, skyborne), true, "Skyborne")
    expectEqual(Available.FitsCharacter(withSkyborne, Player({ raceMask = 1 })), true, "humain")
    expectEqual(Available.FitsCharacter(withSkyborne, Player({ raceMask = 2 })), false, "orc")
    expectEqual(Available.FitsCharacter(Quest({ requiredRaces = 1 }), skyborne), false)
end)

test("personnage : ni événements saisonniers, ni journalières", function()
    expectEqual(Available.FitsCharacter(Quest({ zoneOrSort = -366 }), Player()), false, "Fête lunaire")
    expectEqual(Available.FitsCharacter(Quest({ zoneOrSort = -364 }), Player()), false, "Foire de Sombrelune")
    expectEqual(Available.FitsCharacter(Quest({ zoneOrSort = -81 }), Player()), true, "quête de guerrier")
    expectEqual(Available.FitsCharacter(Quest({ zoneOrSort = 12 }), Player()), true, "zone")
    expectEqual(Available.FitsCharacter(Quest({ questFlags = 4096 + 8 }), Player()), false, "journalière")
    expectEqual(Available.FitsCharacter(Quest({ questFlags = 8 }), Player()), true, "partageable seulement")
end)

test("personnage : ni quêtes dont la base ignore la condition", function()
    local function Fits(fields, questID)
        return Available.FitsCharacter(Quest(fields), Player(), questID)
    end
    -- Wiley l'aubergiste, à Cabestan : récompenses à débloquer sur le compte.
    expectEqual(Fits({ requiredLevel = 1, questLevel = 60 }, 96339), false, "carabine de Forgefer")
    expectEqual(Fits({ requiredLevel = 1, questLevel = 60, requiredClasses = 7 }, 96383), false, "la classe ne suffit pas")
    expectEqual(Fits({ requiredLevel = 1, questLevel = 20, preQuestSingle = {}, parentQuest = 0, requiredSkill = { 0, 0 } }), false, "champs vides")
    -- Les autres restent.
    expectEqual(Fits({ requiredLevel = 1, questLevel = 19 }), true, "petit niveau")
    expectEqual(Fits({ requiredLevel = 50, questLevel = 60 }), true, "vrai niveau requis")
    expectEqual(Fits({ requiredLevel = 1, questLevel = -1 }), true, "niveau du personnage")
    expectEqual(Fits({ requiredLevel = 1, questLevel = 23 }, 78261), true, "La Corne de Xelthos")
    expectEqual(Fits({ requiredLevel = 1, questLevel = 60 }, 98372), true, "Une triste fin")
    expectEqual(Fits({ requiredLevel = 1, questLevel = 60 }, 99267), false, "Un triste sort, cachée aussi par Questie")
end)

test("personnage : une condition connue suffit à garder la quête", function()
    for field, value in pairs({
        preQuestSingle = { 95816 }, preQuestGroup = { 1, 2 }, parentQuest = 7, availableStartingWith = 10,
        requiredSkill = { 171, 150 }, requiredMinRep = { 2586, 9000 }, requiredMaxRep = { 72, 3000 }, requiredSpell = -33,
    }) do
        local fields = { requiredLevel = 1, questLevel = 60, [field] = value }
        expectEqual(Available.FitsCharacter(Quest(fields), Player(), 95817), true, field)
    end
end)

-- ---------------------------------------------------------------------------
-- Ce qui change en jouant

test("faite ou dans le journal : non ; répétable faite : oui", function()
    expectEqual(Can({}, Player({ active = { [100] = true } })), false, "dans le journal")
    expectEqual(Can({}, Player({ completed = { [100] = true } })), false, "faite")
    expectEqual(Can({ specialFlags = 1 }, Player({ completed = { [100] = true } })), true, "répétable")
    expectEqual(Can({}), true, "rien à redire")
end)

test("niveau requis et niveau maximum", function()
    expectEqual(Can({ requiredLevel = 21 }), false, "trop bas")
    expectEqual(Can({ requiredLevel = 20 }), true)
    expectEqual(Can({ requiredMaxLevel = 19 }), false, "trop haut")
    expectEqual(Can({ requiredMaxLevel = 0 }), true, "0 : pas de maximum")
end)

test("haut niveau : sans regarder le niveau requis, les autres conditions restent", function()
    local low = Player({ level = 20 })
    local function CanLater(fields)
        return Available.IsAvailable(100, Quest(fields), low, true)
    end
    expectEqual(CanLater({ requiredLevel = 40 }), true, "il ne manque que le niveau")
    expectEqual(CanLater({ requiredLevel = 40, preQuestSingle = { 1 } }), false, "il manque aussi une quête")
    expectEqual(CanLater({ requiredMaxLevel = 19 }), false, "trop haut pour elle")
    expectEqual(Available.IsTooHigh(Quest({ requiredLevel = 21 }), low), true)
    expectEqual(Available.IsTooHigh(Quest({ requiredLevel = 20 }), low), false)
    expectEqual(Available.IsTooHigh(Quest({}), low), false, "sans niveau requis")
end)

test("prérequis : une seule suffit, ou toutes celles du groupe", function()
    local done = Player({ completed = { [1] = true } })
    expectEqual(Can({ preQuestSingle = { 1, 2 } }, done), true, "l'une des deux")
    expectEqual(Can({ preQuestSingle = { 2, 3 } }, done), false, "aucune")
    expectEqual(Can({ preQuestGroup = { 1, 2 } }, done), false, "il manque la 2")
    expectEqual(Can({ preQuestGroup = { 1 } }, done), true)
end)

test("quêtes exclusives et suite de la chaîne", function()
    expectEqual(Can({ exclusiveTo = { 5 } }, Player({ completed = { [5] = true } })), false, "exclusive faite")
    expectEqual(Can({ exclusiveTo = { 5 } }, Player({ active = { [5] = true } })), false, "exclusive prise")
    expectEqual(Can({ nextQuestInChain = 6 }, Player({ completed = { [6] = true } })), false, "suite faite")
    expectEqual(Can({ nextQuestInChain = 0 }), true, "0 : pas de suite")
end)

test("quête parente, quête qui bloque, fenêtres de disponibilité", function()
    expectEqual(Can({ parentQuest = 7 }), false, "parente pas prise")
    expectEqual(Can({ parentQuest = 7 }, Player({ active = { [7] = true } })), true)
    expectEqual(Can({ disabledByQuest = 8 }, Player({ active = { [8] = true } })), false, "bloquée")
    expectEqual(Can({ availableUntilCompleted = 9 }, Player({ completed = { [9] = true } })), false, "plus offerte")
    expectEqual(Can({ availableStartingWith = 10 }), false, "pas encore offerte")
    expectEqual(Can({ availableStartingWith = 10 }, Player({ active = { [10] = true } })), true)
end)

test("quêtes d'introduction", function()
    expectEqual(Can({ breadcrumbForQuestId = 11 }, Player({ completed = { [11] = true } })), false, "but déjà fait")
    expectEqual(Can({ breadcrumbForQuestId = 11 }, Player({ active = { [11] = true } })), false, "but déjà pris")
    expectEqual(Can({ breadcrumbForQuestId = 11 }), true)
    expectEqual(Can({ breadcrumbs = { 12 } }, Player({ active = { [12] = true } })), false, "introduction en cours")
end)

test("métier, réputation et sort", function()
    expectEqual(Can({ requiredSkill = { 171, 150 } }), false, "pas alchimiste")
    expectEqual(Can({ requiredSkill = { 171, 150 } }, Player({ skills = { [171] = 120 } })), false, "rang trop bas")
    expectEqual(Can({ requiredSkill = { 171, 150 } }, Player({ skills = { [171] = 150 } })), true)
    expectEqual(Can({ requiredMinRep = { 72, 3000 } }), false, "réputation trop basse")
    expectEqual(Can({ requiredMinRep = { 72, 3000 } }, Player({ reputation = { [72] = 3000 } })), true)
    expectEqual(Can({ requiredMaxRep = { 72, 3000 } }, Player({ reputation = { [72] = 3000 } })), false, "trop haute")
    expectEqual(Can({ requiredSpell = 33 }), false, "sort à connaître")
    expectEqual(Can({ requiredSpell = 33 }, Player({ spells = { [33] = true } })), true)
    expectEqual(Can({ requiredSpell = -33 }, Player({ spells = { [33] = true } })), false, "sort à ne pas connaître")
end)

test("quête grise : comme dans le journal du jeu", function()
    local player = Player({ level = 20 })
    expectEqual(Available.IsTrivial(Quest({ questLevel = 14 }), player), true, "6 niveaux en dessous")
    expectEqual(Available.IsTrivial(Quest({ questLevel = 15 }), player), false, "5 niveaux en dessous")
    expectEqual(Available.IsTrivial(Quest({ questLevel = -1 }), player), false, "niveau du personnage")
end)

test("raison d'une quête pas encore disponible", function()
    local function Why(fields, player)
        local ok, reason, value = Available.Check(100, Quest(fields), player or Player())
        return ok, reason, value
    end
    expectEqual(Why({}), true)
    local _, reason, value = Why({ requiredLevel = 25 })
    expectEqual(reason, "level")
    expectEqual(value, 25)
    _, reason, value = Why({ preQuestGroup = { 7, 8 } }, Player({ completed = { [7] = true } }))
    expectEqual(reason, "prequest")
    expectEqual(value, 8, "la quête qui manque")
    _, reason = Why({}, Player({ completed = { [100] = true } }))
    expectEqual(reason, "completed")
    _, reason = Why({}, Player({ active = { [100] = true } }))
    expectEqual(reason, "active")
    _, reason, value = Why({ requiredSkill = { 171, 150 } })
    expectEqual(reason, "skill")
    expectEqual(value[2], 150)
end)
