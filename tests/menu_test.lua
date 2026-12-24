-- Tests du bouton de la carte, de son menu, de la page d'options et de la
-- commande /ql (Menu.lua, Settings.lua).

dofile(TESTS_ROOT .. "/fixtures.lua")
dofile(TESTS_ROOT .. "/ui.lua")
local quest = World.quest

local function Tooltip(element)
    GameTooltip:SetOwner(nil)
    element.tooltip(GameTooltip, element)
    return GameTooltip.lines
end

local function Menu()
    SlashCmdList.QUESTLANTERN("")
    return UI.menu.elements
end

-- Une QuestieDB avec Les Mortemines (une quête prise dans la Marche de l'Ouest).
local function WithDeadmines()
    local ns, map = UI.start(true)
    World.db.npcs[10] = { name = "Gryan", spawns = { [World.AREA_WESTFALL] = { { 50, 50 } } } }
    World.db.quests[200] = { name = "Le Défias rouge", questLevel = 17, zoneOrSort = World.AREA_DEADMINES, startedBy = { { 10 } } }
    UI.runTimers()
    UI.runOnUpdate()
    UI.runTimers()
    return ns, map
end

-- ---------------------------------------------------------------------------
-- Bouton et menu

test("bouton : un clic ouvre le menu", function()
    UI.start(false)
    QuestLanternMapButton.scripts.OnClick(QuestLanternMapButton)
    expectEqual(UI.menu.owner, QuestLanternMapButton, "menu du bouton")
    QuestLanternMapButton.scripts.OnEnter(QuestLanternMapButton)
    expectEqual(GameTooltip.lines[1], "Quest Lantern")
end)

test("menu, QuestieDB inutilisable : ce qui en dépend est grisé, avec la raison", function()
    UI.start(false)
    local entries = Menu()
    expectEqual(UI.menu.owner, UIParent, "/ql : menu sous la souris")
    local kinds = {}
    for i, entry in ipairs(entries) do
        kinds[i] = entry.kind .. ":" .. tostring(entry.text)
    end
    expectEqual(table.concat(kinds, " | "), table.concat({
        "title:Quest Lantern",
        "checkbox:Quêtes en cours",
        "checkbox:Quêtes disponibles (QuestieDB incompatible)",
        "checkbox:Quêtes disponibles sur toutes les cartes",
        "checkbox:Quêtes bas niveau",
        "checkbox:Quêtes haut niveau",
        "checkbox:Quêtes de dons d'étoffe",
        "checkbox:Quêtes JcJ",
        "checkbox:Quêtes en zones non découvertes",
        "button:Quêtes de donjon…",
        "divider:nil",
        "checkbox:Quêtes dans l'infobulle des objets",
        "divider:nil",
        "button:Options…",
    }, " | "))
    expectEqual(entries[2].isSelected(), true, "quêtes en cours cochées")
    expectEqual(entries[3].enabled, false)
    expectEqual(entries[3].isSelected(), false, "pas cochée sans QuestieDB")
    expectEqual(Tooltip(entries[3])[2], "Mets à jour QuestieDB et Quest Lantern : leurs versions ne vont pas ensemble.")
    for i = 4, 10 do
        expectEqual(entries[i].enabled, false, entries[i].text)
    end
end)

test("menu avec QuestieDB : tout est actif ; coché = montré, bas niveau décochées par défaut", function()
    WithDeadmines()
    local entries = Menu()
    expectEqual(UI.entry(entries, "Quêtes disponibles").text, "Quêtes disponibles")
    expectEqual(UI.entry(entries, "Quêtes disponibles").isSelected(), true)
    expectEqual(UI.entry(entries, "Quêtes bas niveau").isSelected(), false)
    expectEqual(UI.entry(entries, "Quêtes haut niveau").isSelected(), false)
    expectEqual(UI.entry(entries, "Quêtes disponibles sur toutes").isSelected(), false)
    expectEqual(UI.entry(entries, "Quêtes en zones").enabled, true)
    expectEqual(UI.entry(entries, "Quêtes en zones").isSelected(), true)
    expectEqual(UI.entry(entries, "Quêtes de dons").isSelected(), true)
    expectEqual(UI.entry(entries, "Quêtes JcJ").isSelected(), true)
    UI.entry(entries, "Quêtes JcJ").setSelected()
    expectEqual(QuestLanternDB.hidePvP, true, "décoché = caché")
    expectEqual(UI.entry(Menu(), "Quêtes JcJ").isSelected(), false)
    UI.entry(entries, "Quêtes en zones").setSelected()
    expectEqual(QuestLanternDB.exploredOnly, true)
    expectEqual(UI.settings.notified[#UI.settings.notified], "QuestLantern_exploredOnly", "page d'options prévenue")
end)

test("menu : « Quêtes en cours » retire et remet les repères", function()
    local _, map = UI.start(false)
    World.questsOn[World.ELWYNN] = { quest(100, 0.5, 0.5) }
    map.providers[1]:RefreshAllData()
    expectEqual(#UI.pins(map), 1)
    Menu()[2].setSelected()
    expectEqual(QuestLanternDB.enabled, false)
    expectEqual(#UI.pins(map), 0, "repères retirés")
    Menu()[2].setSelected()
    expectEqual(#UI.pins(map), 1, "repères revenus")
end)

test("menu : « toutes les cartes » et « haut niveau » se cochent", function()
    WithDeadmines()
    UI.entry(Menu(), "Quêtes disponibles sur toutes").setSelected()
    UI.entry(Menu(), "Quêtes haut niveau").setSelected()
    expectEqual(QuestLanternDB.everywhere, true)
    expectEqual(QuestLanternDB.high, true)
    expectEqual(UI.entry(Menu(), "Quêtes disponibles sur toutes").isSelected(), true)
    expectEqual(UI.entry(Menu(), "Quêtes haut niveau").isSelected(), true)
end)

test("menu : sans les quêtes disponibles, « non découvertes » et « toutes les cartes » sont grisées", function()
    WithDeadmines()
    UI.entry(Menu(), "Quêtes disponibles").setSelected()
    expectEqual(QuestLanternDB.available, false)
    expectEqual(UI.entry(Menu(), "Quêtes en zones").enabled, false)
    expectEqual(UI.entry(Menu(), "Quêtes disponibles sur toutes").enabled, false)
    expectEqual(UI.entry(Menu(), "Quêtes bas niveau").enabled, true, "elles valent aussi pour les donjons")
end)

-- ---------------------------------------------------------------------------
-- Donjons

test("menu : « Quêtes de donjon… » ouvre la carte sur l'onglet Donjons", function()
    WithDeadmines()
    WorldMapFrame.shown = false
    UI.entry(Menu(), "Quêtes de donjon").setSelected()
    expectEqual(WorldMapFrame.shown, true, "carte ouverte")
    expectEqual(QuestLanternDungeonPanel.shown, true, "onglet Donjons")
end)

-- ---------------------------------------------------------------------------
-- Page d'options du jeu

test("options : les mêmes cases dans Options > AddOns", function()
    UI.start(false)
    expectEqual(UI.settings.registered.name, "Quest Lantern")
    local names = {}
    for i, setting in ipairs(UI.settings.order) do
        names[i] = setting.variable
    end
    expectEqual(table.concat(names, ","),
        "QuestLantern_enabled,QuestLantern_available,QuestLantern_everywhere,QuestLantern_trivial,QuestLantern_high,QuestLantern_hideCloth,QuestLantern_hidePvP,QuestLantern_exploredOnly,QuestLantern_itemQuests")
    local enabled = UI.settings.byVariable.QuestLantern_enabled
    expectEqual(enabled:GetValue(), true)
    enabled:SetValue(false)
    expectEqual(QuestLanternDB.enabled, false, "la page écrit le réglage")
    expectEqual(enabled:GetValue(), false)
    local pvp = UI.settings.byVariable.QuestLantern_hidePvP
    expectEqual(pvp:GetValue(), true, "JcJ montrées")
    pvp:SetValue(false)
    expectEqual(QuestLanternDB.hidePvP, true, "décoché = caché")
    UI.entry(Menu(), "Options").setSelected()
    expectEqual(UI.settings.opened, 42, "« Options… » ouvre la page")
end)

-- ---------------------------------------------------------------------------

test("/ql info : l'état de l'addon", function()
    UI.start(false)
    SlashCmdList.QUESTLANTERN(" info ")
    local printed = UI.printed()
    expectEqual(printed[2], "QuestieDB : inutilisable (absent)")
    expectEqual(UI.menu, nil, "pas de menu")
end)

test("/ql info : donjons trouvés, et par quelle source", function()
    WithDeadmines()
    SlashCmdList.QUESTLANTERN("info")
    local printed = UI.printed()
    expectEqual(printed[4], "Donjons 1, raids 0. Trouvés par la recherche de groupe 0, les entrées 0, les cartes 3, les instances 0, les champs de bataille 0, les quêtes de raid 0.")
end)

test("client anglais : menu et volet en anglais", function()
    local GameLocale = GetLocale
    function GetLocale()
        return "enUS"
    end
    local ok, problem = pcall(function()
        WithDeadmines()
        local entries = Menu()
        expectEqual(UI.entry(entries, "Quests in undiscovered areas").enabled, true)
        UI.entry(entries, "Dungeon quests").setSelected()
        expectEqual(QuestLanternDungeonPanel.shown, true)
        expectEqual(QuestLanternDungeonPanel.ShowLowLabel.text, "Low-level dungeons")
    end)
    GetLocale = GameLocale
    if not ok then
        error(problem, 0)
    end
end)
