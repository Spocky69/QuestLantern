-- ItemTooltip.lua : les quêtes d'un objet de quête dans son infobulle (sac,
-- butin, lien cliqué), avec les icônes du volet des donjons :
--   « … » [35] Des réactifs pour les Récupérateurs  5/7     dans le journal
--   « ! » [37] Pêche aux perles (pas encore prise)
--   coche [39] L'épave de Karnitol                          faite
--   Ne sert plus à aucune quête
-- Items.lua choisit les quêtes ; ici, les lignes. Elles sont gardées par objet
-- jusqu'à ce que le journal change : l'infobulle d'un sac se réécrit plusieurs
-- fois par seconde.
local _, ns = ...

local Data, Items, Panel, T = ns.Data, ns.Items, ns.DungeonPanel, ns.T

local ipairs, pcall, format = ipairs, pcall, string.format

local GREY = "|cff808080"
local WHITE = "|cffffffff"

local linesOf = {} -- objet → { { texte, r, g, b, active }, ... }

function ns.ForgetItemLines()
    linesOf = {}
    Items.Forget()
end

-- Ce qui suit le nom de la quête.
local function Suffix(entry, itemID)
    if entry.rank == Items.ACTIVE then
        local done, required = Items.Progress(entry.questID, itemID)
        return done and format("  %s%d/%d|r", WHITE, done, required) or ""
    elseif entry.rank == Items.DONE then
        return ""
    elseif entry.rank == Items.GONE then
        return " " .. GREY .. T("(ne se prend plus)", "(no longer offered)") .. "|r"
    elseif entry.reason == "level" then
        return " " .. GREY .. format(T("(niveau %d requis)", "(requires level %d)"), entry.value) .. "|r"
    end
    return " " .. GREY .. T("(pas encore prise)", "(not picked up yet)") .. "|r"
end

local function Lines(itemID)
    local lines = {}
    local entries, more, useless = Items.Look(itemID, ns.db)
    for _, entry in ipairs(entries or {}) do
        local questID = entry.questID
        local status = entry.rank == Items.GONE and "done" or entry.status -- fermée : en gris, comme une quête faite
        local r, g, b = Panel.TitleColor(status, entry.level)
        lines[#lines + 1] = {
            Panel.StatusMarkup(entry.status, entry.reason) .. " " .. Panel.QuestTitle(questID)
                .. Panel.DungeonMark(questID) .. Suffix(entry, itemID),
            r, g, b, entry.rank == Items.ACTIVE,
        }
    end
    if more and more > 0 then
        lines[#lines + 1] = { format(T("et %d de plus", "and %d more"), more), 0.5, 0.5, 0.5 }
    end
    if useless then
        lines[#lines + 1] = { T("Ne sert plus à aucune quête", "No longer needed for any quest"), 0.8, 0.8, 0.8 }
    end
    return lines
end

-- Forever cache certaines valeurs dans les instances : on n'y touche pas.
local function IsSecret(value)
    return issecretvalue ~= nil and issecretvalue(value)
end

-- Le jeu écrit-il déjà les quêtes du journal dans cette infobulle ?
local function GameShowsQuests(tooltipData)
    local types = Enum.TooltipDataLineType
    if not types then
        return false
    end
    for _, line in ipairs(tooltipData.lines or {}) do
        if not IsSecret(line.type) and line.type ~= nil and (line.type == types.QuestTitle or line.type == types.QuestObjective) then
            return true
        end
    end
    return false
end

local function OnItemTooltip(tooltip, tooltipData)
    if (tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip) or not tooltipData
        or not ns.db or not ns.db.itemQuests or not Data.items then
        return
    end
    if tooltip.IsForbidden and tooltip:IsForbidden() then
        return
    end
    local itemID = tooltipData.id
    if IsSecret(itemID) or not itemID or not Data.items[itemID] then
        return
    end
    local lines = linesOf[itemID]
    if not lines then
        lines = Lines(itemID)
        linesOf[itemID] = lines
    end
    local skipActive = #lines > 0 and GameShowsQuests(tooltipData)
    local added = false
    for _, line in ipairs(lines) do
        if not (skipActive and line[5]) then
            tooltip:AddLine(line[1], line[2], line[3], line[4])
            added = true
        end
    end
    if added then
        tooltip:Show() -- à sa nouvelle taille
    end
end

if TooltipDataProcessor and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItemTooltip)
end

-- Ce qui change l'état d'une quête.
local events = CreateFrame("Frame")
for _, event in ipairs({
    "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED", "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED",
    "UPDATE_FACTION",
}) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", ns.ForgetItemLines)
