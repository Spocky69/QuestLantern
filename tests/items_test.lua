-- Tests des quêtes d'un objet dans son infobulle (Items.lua, ItemTooltip.lua),
-- avec l'addon entier et une fausse QuestieDB.

dofile(TESTS_ROOT .. "/fixtures.lua")
dofile(TESTS_ROOT .. "/ui.lua")

local VENOM, SATCHEL, PEARL, CLOTH, PAGE, DOLL, POTION = 6248, 6245, 4611, 2592, 2725, 12885, 929
local USELESS = "Ne sert plus à aucune quête"

local function Quest(id, fields)
    fields.startedBy = fields.startedBy or { { 1 } }
    World.db.quests[id] = fields
end

-- L'addon connecté, la base remplie par fill() puis lue. Le personnage est un
-- humain guerrier de niveau 10.
local function Start(fill)
    local ns = UI.start(true)
    World.db.npcs[1] = { name = "Kreldig", spawns = { [World.AREA_ELWYNN] = { { 50, 50 } } }, friendlyToFaction = "A" }
    World.db.items[VENOM] = { name = "Venin scorpashi", class = 12 }
    World.db.items[SATCHEL] = { name = "Sacoche de Karnitol", class = 12 }
    World.db.items[PEARL] = { name = "Perle bleue", class = 7 }
    World.db.items[CLOTH] = { name = "Etoffe de laine", class = 7 }
    World.db.items[PAGE] = { name = "Les vertes collines - Page 1", class = 15 }
    World.db.items[DOLL] = { name = "Poupée de Pamela", class = 0, subClass = 8 }
    World.db.items[POTION] = { name = "Potion de soins", class = 0, subClass = 3 }
    fill()
    UI.runTimers()
    UI.runOnUpdate()
    return ns
end

local function InLog(...)
    World.player.log = { ... }
    UI.fire("QUEST_LOG_UPDATE")
end

local function Done(...)
    for _, questID in ipairs({ ... }) do
        World.player.completed[questID] = true
    end
    UI.fire("QUEST_TURNED_IN")
end

local function Tip(itemID, ...)
    return table.concat(UI.itemTooltip(itemID, ...), " | ")
end

local function Reagents()
    Quest(100, { name = "Des réactifs", questLevel = 9, objectives = { {}, {}, { { VENOM } } } })
end

-- ---------------------------------------------------------------------------

test("quête du journal : son nom et le compte de l'objet, qui suit le journal", function()
    Start(Reagents)
    World.questObjectives[100] = {
        { type = "monster", text = "Venin scorpashi : pas un objet", numFulfilled = 9, numRequired = 9 },
        { type = "item", text = "Venin scorpashi : 5/7", numFulfilled = 5, numRequired = 7 },
    }
    InLog(100)
    expectEqual(Tip(VENOM), "[Quest-In-Progress-Icon-yellow] [9] Des réactifs  |cffffffff5/7|r")
    expectEqual(GameTooltip.rgb[1][1], 9, "couleur de difficulté")
    World.questObjectives[100][2].numFulfilled = 6
    expectEqual(Tip(VENOM), "[Quest-In-Progress-Icon-yellow] [9] Des réactifs  |cffffffff5/7|r", "gardée")
    UI.fire("QUEST_LOG_UPDATE")
    expectEqual(Tip(VENOM), "[Quest-In-Progress-Icon-yellow] [9] Des réactifs  |cffffffff6/7|r", "relue")
end)

test("quête à rendre : le « ? » du jeu", function()
    Start(Reagents)
    World.complete[100] = true
    InLog(100)
    expectEqual(Tip(VENOM), "[UI-QuestIcon-TurnIn-Normal] [9] Des réactifs")
end)

test("quête abandonnée ou pas prise : l'objet peut encore servir", function()
    Start(Reagents)
    expectEqual(Tip(VENOM), "[QuestNormal] [9] Des réactifs |cff808080(pas encore prise)|r")
end)

test("quête de trop haut niveau : le niveau requis", function()
    Start(function()
        Quest(100, { name = "Plus tard", questLevel = 40, requiredLevel = 35, objectives = { {}, {}, { { VENOM } } } })
    end)
    expectEqual(Tip(VENOM), "[QuestNormal] [40] Plus tard |cff808080(niveau 35 requis)|r")
end)

test("quête faite : une coche, et l'objet ne sert plus", function()
    Start(Reagents)
    Done(100)
    expectEqual(Tip(VENOM), "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t [9] Des réactifs | " .. USELESS)
end)

test("deux quêtes, une faite : l'autre seule, et l'objet sert encore", function()
    Start(function()
        Reagents()
        Quest(101, { name = "Encore du venin", questLevel = 11, requiredSourceItems = { VENOM } })
    end)
    Done(100)
    expectEqual(Tip(VENOM), "[QuestNormal] [11] Encore du venin |cff808080(pas encore prise)|r")
    Done(101)
    expectEqual(#UI.itemTooltip(VENOM), 3, "les deux faites")
    expectEqual(GameTooltip.lines[3], USELESS)
end)

test("quête en deux exemplaires du même nom : la plus utile seulement", function()
    Start(function()
        Quest(100, { name = "L'épave", questLevel = 9, objectives = { {}, {}, { { SATCHEL } } } })
        Quest(101, { name = "L'épave", questLevel = 9, sourceItemId = SATCHEL })
    end)
    Done(100)
    InLog(101)
    expectEqual(Tip(SATCHEL), "[Quest-In-Progress-Icon-yellow] [9] L'épave")
end)

test("quête fermée par une autre : elle ne se prend plus", function()
    Start(function()
        Quest(100, { name = "Les Gelkis", questLevel = 9, exclusiveTo = { 101 }, objectives = { {}, {}, { { VENOM } } } })
        Quest(101, { name = "Les Magram", questLevel = 9 })
    end)
    Done(101)
    expectEqual(Tip(VENOM), "[QuestSharing-QuestLog-Padlock] [9] Les Gelkis |cff808080(ne se prend plus)|r | " .. USELESS)
end)

test("quête d'une autre classe ou de l'autre faction : rien", function()
    Start(function()
        World.db.npcs[2] = { name = "Grunt", spawns = {}, friendlyToFaction = "H" }
        Quest(100, { name = "Mage", questLevel = 9, requiredClasses = 128, objectives = { {}, {}, { { VENOM } } } })
        Quest(101, { name = "Horde", questLevel = 9, startedBy = { { 2 } }, objectives = { {}, {}, { { VENOM } } } })
    end)
    expectEqual(Tip(VENOM), "")
end)

test("quête qui revient ou cachée par une option : jamais « ne sert plus »", function()
    local ns = Start(function()
        Reagents()
        Quest(101, { name = "Chaque jour", questLevel = 9, questFlags = 4096, objectives = { {}, {}, { { VENOM } } } })
    end)
    Done(100)
    expectEqual(Tip(VENOM):find(USELESS, 1, true), nil, "journalière pas faite")
    Done(101)
    expectEqual(Tip(VENOM):find(USELESS, 1, true), nil, "journalière faite aujourd'hui")
    InLog(101)
    expectEqual(Tip(VENOM), "[Quest-In-Progress-Icon-yellow] [9] Chaque jour", "dans le journal : montrée")
    expectEqual(ns.Data.index ~= nil, true)
end)

test("objet ordinaire (perle, étoffe) : rien, même pour une quête du journal", function()
    Start(function()
        Quest(100, { name = "Pêche aux perles", questLevel = 9, objectives = { {}, {}, { { PEARL } } } })
        Quest(101, { name = "Un don de laine", questLevel = 9, objectives = { {}, {}, { { CLOTH } } } })
    end)
    expectEqual(Tip(PEARL), "", "à prendre")
    InLog(100, 101)
    expectEqual(Tip(PEARL), "", "dans le journal")
    expectEqual(Tip(CLOTH), "", "étoffe")
end)

test("objet ordinaire donné par une quête : un objet de quête", function()
    Start(function()
        Quest(100, { name = "Une perle à porter", questLevel = 9, sourceItemId = PEARL })
    end)
    InLog(100)
    expectEqual(Tip(PEARL), "[Quest-In-Progress-Icon-yellow] [9] Une perle à porter")
end)

test("objet divers : quêtes à venir, mais ni faites, ni grises, ni « ne sert plus »", function()
    local ns = Start(function()
        Quest(100, { name = "Les vertes collines", questLevel = 9, objectives = { {}, {}, { { PAGE } } } })
        Quest(101, { name = "Vieille page", questLevel = 1, objectives = { {}, {}, { { PAGE } } } })
    end)
    expectEqual(Tip(PAGE), "[QuestNormal] [9] Les vertes collines |cff808080(pas encore prise)|r")
    ns.SetOption("trivial", true)
    expectEqual(#UI.itemTooltip(PAGE), 2, "avec les quêtes bas niveau")
    Done(100, 101)
    expectEqual(Tip(PAGE), "")
end)

test("consommable : une poupée oui, une potion non", function()
    Start(function()
        Quest(100, { name = "La poupée", questLevel = 9, objectives = { {}, {}, { { DOLL } } } })
        Quest(101, { name = "Des potions", questLevel = 9, objectives = { {}, {}, { { POTION } } } })
    end)
    InLog(100, 101)
    expectEqual(Tip(DOLL), "[Quest-In-Progress-Icon-yellow] [9] La poupée")
    expectEqual(Tip(POTION), "")
end)

test("objet divers à plus de trois quêtes : seulement celles du journal", function()
    Start(function()
        for i = 1, 5 do
            Quest(100 + i, { name = "Page " .. i, questLevel = 9, objectives = { {}, {}, { { PAGE } } } })
        end
    end)
    expectEqual(Tip(PAGE), "")
    InLog(103)
    expectEqual(Tip(PAGE), "[Quest-In-Progress-Icon-yellow] [9] Page 3")
end)

test("objet de quête à cinq quêtes : trois, puis « et 2 de plus »", function()
    Start(function()
        for i = 1, 5 do
            Quest(100 + i, { name = "Totem " .. i, questLevel = 8 + i, objectives = { {}, {}, { { VENOM } } } })
        end
    end)
    local lines = UI.itemTooltip(VENOM)
    expectEqual(#lines, 4)
    expectEqual(lines[1], "[QuestNormal] [9] Totem 1 |cff808080(pas encore prise)|r")
    expectEqual(lines[4], "et 2 de plus")
end)

test("objet qui commence une quête", function()
    Start(function()
        Quest(100, { name = "Une lettre", questLevel = 9, startedBy = { [3] = { SATCHEL } } })
    end)
    expectEqual(Tip(SATCHEL), "[QuestNormal] [9] Une lettre |cff808080(pas encore prise)|r")
end)

test("quête illisible dans la base : les autres restent, sans conclure", function()
    Start(function()
        Reagents()
        Quest(101, { name = "Cassée", questLevel = 9, objectives = { {}, {}, { { VENOM } } } })
    end)
    Done(100)
    World.db.quests[101].broken = true
    UI.fire("QUEST_LOG_UPDATE")
    expectEqual(Tip(VENOM), "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t [9] Des réactifs")
end)

test("le jeu montre déjà la quête du journal : pas en double", function()
    Start(Reagents)
    InLog(100)
    expectEqual(Tip(VENOM, { { type = 0 }, { type = 17 } }), "")
    expectEqual(Tip(VENOM, { { type = 0 } }), "[Quest-In-Progress-Icon-yellow] [9] Des réactifs")
end)

test("case décochée, objet sans quête, autre infobulle, base pas lue : rien", function()
    local ns = Start(Reagents)
    expectEqual(Tip(999), "")
    expectEqual(#UI.itemTooltip(VENOM, nil, { AddLine = error, Show = error }), 0, "comparaison d'objets")
    ns.SetOption("itemQuests", false)
    expectEqual(Tip(VENOM), "")
    UI.start(true)
    expectEqual(Tip(VENOM), "", "base pas encore lue")
end)

test("valeur cachée par le jeu dans une instance : on n'y touche pas", function()
    Start(Reagents)
    function issecretvalue()
        return true
    end
    expectEqual(Tip(VENOM), "")
    issecretvalue = nil
end)
