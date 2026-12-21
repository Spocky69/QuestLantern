-- Core.lua : réglages enregistrés, branchement sur la carte du monde, et la
-- commande /ql qui allume ou éteint l'affichage.
local ADDON_NAME, ns = ...

local T = ns.T

local DEFAULTS = {
    enabled = true,
}

local function LoadSettings()
    QuestLanternDB = QuestLanternDB or {}
    for key, value in pairs(DEFAULTS) do
        if QuestLanternDB[key] == nil then
            QuestLanternDB[key] = value
        end
    end
    ns.db = QuestLanternDB
end

local function Refresh()
    if ns.attached and WorldMapFrame:IsShown() then
        ns.Provider:RefreshAllData()
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name == ADDON_NAME then
        LoadSettings()
    elseif event == "PLAYER_LOGIN" or (event == "ADDON_LOADED" and name == "Blizzard_WorldMap") then
        -- La carte du monde peut arriver après l'addon : on se branche dès
        -- qu'elle existe.
        if ns.AttachToWorldMap() then
            frame:UnregisterEvent("PLAYER_LOGIN")
        end
    end
end)

SLASH_QUESTLANTERN1 = "/ql"
SLASH_QUESTLANTERN2 = "/questlantern"
SlashCmdList.QUESTLANTERN = function()
    ns.db.enabled = not ns.db.enabled
    Refresh()
    print(ns.TITLE .. " : " .. (ns.db.enabled
        and T("quêtes en cours affichées sur les cartes des continents et du monde.",
            "current quests shown on the continent and world maps.")
        or T("quêtes en cours masquées sur les cartes des continents et du monde.",
            "current quests hidden on the continent and world maps.")))
end
