-- Settings.lua : la page Quest Lantern d'Options > AddOns, avec les mêmes
-- réglages que le menu du bouton de carte (Menu.lua).
--
-- Chaque case est un réglage « proxy » du jeu : il lit et écrit les réglages
-- de l'addon par nos propres fonctions, et le menu prévient la page quand il
-- change une case (ns.NotifySetting). Les quêtes de donjon se choisissent
-- dans le volet des donjons de la carte (DungeonPanel.lua).
local _, ns = ...

local Data, T = ns.Data, ns.T

local PREFIX = "QuestLantern_"

local function Checkbox(category, variable, name, tooltip, get, set, default)
    local setting = Settings.RegisterProxySetting(category, PREFIX .. variable, Settings.VarType.Boolean, name, default, get, set)
    Settings.CreateCheckbox(category, setting, tooltip)
    return setting
end

function ns.RegisterSettings()
    if ns.settings or not (Settings and Settings.RegisterVerticalLayoutCategory) then
        return
    end
    local category, layout = Settings.RegisterVerticalLayoutCategory("Quest Lantern")
    ns.settings = { category = category, layout = layout }

    -- inverted : réglage qui cache (exploredOnly, hideCloth, hidePvP). Sa case
    -- dit l'inverse, pour que coché veuille toujours dire montré.
    local function Option(key, name, tooltip, inverted)
        inverted = inverted == true
        Checkbox(category, key, name, tooltip, function()
            return (ns.db[key] == true) ~= inverted
        end, function(value)
            ns.SetOption(key, value ~= inverted)
        end, ns.DEFAULTS[key] ~= inverted)
    end
    Option("enabled", T("Quêtes en cours", "Current quests"),
        T("Sur les cartes des continents et du monde.", "On the continent and world maps."))
    Option("available", T("Quêtes disponibles", "Available quests"),
        T("Les quêtes que tu peux prendre, sur la carte de la zone.",
            "Quests you can pick up, on the zone map."))
    Option("everywhere", T("Quêtes disponibles sur toutes les cartes", "Available quests on all maps"),
        T("Aussi sur les cartes des continents et du monde.", "On the continent and world maps too."))
    Option("trivial", T("Quêtes bas niveau", "Low-level quests"),
        T("Les quêtes grises, trop basses pour rapporter de l'expérience.",
        "Gray quests, too low to give experience."))
    Option("high", T("Quêtes haut niveau", "High-level quests"),
        T("Les quêtes que tu pourras prendre quand tu auras le niveau requis, avec un « ! » rouge.",
            "Quests you can pick up once you reach the required level, with a red \"!\"."))
    Option("hideCloth", T("Quêtes de dons d'étoffe", "Cloth donation quests"),
        T("Les quêtes qui demandent de l'étoffe (laine, soie, tisse-mage…) contre de la réputation.",
            "Quests asking for cloth (wool, silk, mageweave…) for reputation."), true)
    Option("hidePvP", T("Quêtes JcJ", "PvP quests"),
        T("Les quêtes des champs de bataille et des arènes.", "Battleground and arena quests."), true)
    Option("exploredOnly", T("Quêtes en zones non découvertes", "Quests in undiscovered areas"),
        T("Les quêtes disponibles là où la carte est encore cachée. Les villes sont toujours montrées.",
        "Available quests where the map is still hidden. Cities are always shown."), true)
    Option("itemQuests", T("Quêtes dans l'infobulle des objets", "Quests in item tooltips"),
        T("À quelle quête sert un objet de quête, où tu en es, et s'il ne sert plus à aucune.",
            "Which quest a quest item is for, your progress, and whether no quest needs it anymore."))

    Settings.RegisterAddOnCategory(category)
end

function ns.OpenSettings()
    if ns.settings then
        Settings.OpenToCategory(ns.settings.category:GetID())
    end
end

-- Le menu a changé un réglage : la page l'affiche.
function ns.NotifySetting(variable)
    if ns.settings and Settings.NotifyUpdate then
        Settings.NotifyUpdate(PREFIX .. variable)
    end
end
