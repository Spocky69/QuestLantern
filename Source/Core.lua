-- Core.lua : réglages enregistrés et démarrage : branchement sur la carte du
-- monde, bouton de la carte, page d'options, lecture de QuestieDB en tâche de
-- fond.
local ADDON_NAME, ns = ...

-- Réglages du compte.
ns.DEFAULTS = {
    enabled = true, -- quêtes en cours sur les continents et le monde
    available = true, -- quêtes disponibles sur la carte de zone (QuestieDB)
    everywhere = false, -- quêtes disponibles aussi sur les continents et le monde
    exploredOnly = false, -- seulement là où la carte est dévoilée
    trivial = false, -- y compris les quêtes grises
    high = false, -- y compris les quêtes de trop haut niveau
    hideCloth = false, -- sans les dons d'étoffe
    hidePvP = false, -- sans les quêtes JcJ (champs de bataille, arènes)
    itemQuests = true, -- les quêtes d'un objet dans son infobulle
    panelShown = false, -- volet des donjons ouvert avec la carte
    panelTab = 1, -- 1 Donjons, 2 Raids
    showLowDungeons = false, -- volet : aussi les donjons gris pour le personnage
    -- panelOffset : { x, y } du volet déplacé, par rapport à la carte
}

-- Après la connexion, le temps que le jeu se pose avant de lire la base.
local INDEX_DELAY = 5

local function LoadSettings()
    QuestLanternDB = QuestLanternDB or {}
    for key, value in pairs(ns.DEFAULTS) do
        if QuestLanternDB[key] == nil then
            QuestLanternDB[key] = value
        end
    end
    ns.db = QuestLanternDB
    -- Réglages du personnage : les quêtes de donjon choisies (niveaux
    -- différents). La version 0.3.0 gardait des donjons entiers : oubliés.
    QuestLanternCharDB = QuestLanternCharDB or {}
    QuestLanternCharDB.quests = QuestLanternCharDB.quests or {}
    QuestLanternCharDB.dungeons = nil
    ns.char = QuestLanternCharDB
end

-- La carte du monde peut arriver après l'addon : on se branche dès qu'elle
-- existe.
local function Attach()
    if ns.AttachToWorldMap() then
        ns.CreateMapButton()
        ns.DungeonPanel.Create()
        return true
    end
    return false
end

-- Base lue : la liste du volet des donjons se remplit.
ns.Data.onReady = function()
    ns.DungeonPanel.Refresh()
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name == ADDON_NAME then
        LoadSettings()
    elseif event == "ADDON_LOADED" and name == "Blizzard_WorldMap" then
        Attach()
    elseif event == "PLAYER_LOGIN" then
        Attach()
        ns.RegisterSettings()
        if ns.Data.Lib() then
            C_Timer.After(INDEX_DELAY, function()
                ns.Data.BuildIndex(ns.RefreshAll)
            end)
        end
    end
end)
