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

    local function Option(key, name, tooltip)
        Checkbox(category, key, name, tooltip, function()
            return ns.db[key] == true
        end, function(value)
            ns.SetOption(key, value)
        end, ns.DEFAULTS[key])
    end
    Option("enabled", T("Quêtes en cours", "Current quests"),
        T("Sur les cartes des continents et du monde.", "On the continent and world maps."))
    Option("available", T("Quêtes disponibles", "Available quests"),
        T("Les quêtes que tu peux prendre, sur la carte de la zone. Demande l'addon QuestieDB.",
            "Quests you can pick up, on the zone map. Needs the QuestieDB addon."))
    Option("exploredOnly", T("Seulement là où la carte est dévoilée", "Only where the map is revealed"),
        T("Pas de « ! » sous le brouillard de la carte. Les villes sont toujours montrées.",
            "No “!” under the map fog. Cities are always shown."))
    Option("trivial", T("Quêtes grises", "Low-level quests"),
        T("Aussi les quêtes trop basses pour rapporter de l'expérience.", "Also quests too low to give experience."))
    Option("hideCloth", T("Masquer les dons d'étoffe", "Hide cloth donations"),
        T("Les quêtes des intendants qui demandent de l'étoffe (laine, soie, tisse-mage…) contre de la réputation.",
            "Quartermaster quests asking for cloth (wool, silk, mageweave…) for reputation."))
    Option("hidePvP", T("Masquer les quêtes JcJ", "Hide PvP quests"),
        T("Les quêtes des champs de bataille et des arènes, sur la carte et dans l'onglet Donjons.",
            "Battleground and arena quests, on the map and in the Dungeons tab."))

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
