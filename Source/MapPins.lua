-- MapPins.lua : les repères des quêtes en cours sur la carte d'un continent ou
-- du monde, avec les images du bouton de quête du jeu (POIButton.lua de
-- Blizzard) :
--   fond          UI-QuestPoi-QuestNumber (-SuperTracked pour la quête suivie)
--   en cours      Quest-In-Progress-Icon-yellow (-Brown pour la quête suivie)
--   à rendre      UI-QuestIcon-TurnIn-Normal
--   survol        UI-QuestPoi-InnerGlow
-- Des icônes qui se chevaucheraient n'en font qu'une, avec le nombre de
-- quêtes ; l'infobulle les liste toutes.
--
-- Prudence (taint) : on ne touche à aucun repère ni menu de Blizzard. Nos
-- repères ont leur propre modèle (MapPins.xml) et leurs événements passent
-- par notre propre cadre, pas par celui de la carte.
local _, ns = ...

local Points = ns.Points

local ipairs, C_Timer = ipairs, C_Timer

local PIN_TEMPLATE = "QuestLanternPinTemplate"
local ICON_SIZE = 20 -- POIButtonTemplate
local OVERLAP = 0.8 -- deux icônes plus proches que 80 % de leur taille se chevauchent
local REFRESH_DELAY = 0.2

local ATLAS_NORMAL = "UI-QuestPoi-QuestNumber"
local ATLAS_NORMAL_TRACKED = "UI-QuestPoi-QuestNumber-SuperTracked"
local ATLAS_IN_PROGRESS = "Quest-In-Progress-Icon-yellow"
local ATLAS_IN_PROGRESS_TRACKED = "Quest-In-Progress-Icon-Brown"
local ATLAS_COMPLETE = "UI-QuestIcon-TurnIn-Normal"

local function IconAtlas(point)
    if point.complete then
        return ATLAS_COMPLETE
    end
    return point.superTracked and ATLAS_IN_PROGRESS_TRACKED or ATLAS_IN_PROGRESS
end

-- ---------------------------------------------------------------------------
-- Repère

QuestLanternPinMixin = CreateFromMixins(MapCanvasPinMixin)

function QuestLanternPinMixin:OnLoad()
    -- Même taille à l'écran quel que soit le zoom, comme les repères de quête.
    if self.SetDefaultMapPinScale then
        self:SetDefaultMapPinScale()
    else
        self:SetScalingLimits(1, 1, 1)
    end
    self.UpdateTooltip = self.OnMouseEnter
end

function QuestLanternPinMixin:SetGroup(group, index)
    self.group = group
    local first = group.quests[1]
    if first.superTracked then
        self:UseFrameLevelType("PIN_FRAME_LEVEL_SUPER_TRACKED_QUEST")
    else
        self:UseFrameLevelType("PIN_FRAME_LEVEL_ACTIVE_QUEST", index)
    end
    self.Normal:SetAtlas(first.superTracked and ATLAS_NORMAL_TRACKED or ATLAS_NORMAL, true)
    self.Icon:SetAtlas(IconAtlas(first), true)
    local count = #group.quests
    self.Count:SetText(count)
    self.Count:SetShown(count > 1)
    self.Highlight:Hide()
end

-- Les lignes d'objectifs que le jeu met dans l'infobulle d'une quête en cours
-- (QuestPinMixin:OnMouseEnter) : les objets à ramasser s'il y en a, sinon les
-- objectifs, seulement ceux qui restent à faire.
local function AddObjectives(tooltip, questID)
    local index = C_QuestLog.GetLogIndexForQuestID(questID)
    if not index then
        return
    end
    local count = GetNumQuestItemDrops and GetNumQuestItemDrops(index) or 0
    local Get = GetQuestLogItemDrop
    if count == 0 then
        count = GetNumQuestLeaderBoards(index) or 0
        Get = GetQuestLogLeaderBoard
    end
    for i = 1, count do
        local text, _, finished = Get(i, index)
        if text and not finished then
            tooltip:AddLine(QUEST_DASH .. text, 1, 1, 1, true)
        end
    end
end

local function Title(point)
    local title = C_QuestLog.GetTitleForQuestID(point.questID) or ""
    if SetQuestTitleLevelAndDifficultyColor then
        title = SetQuestTitleLevelAndDifficultyColor(point.questID, title)
    end
    return title
end

function QuestLanternPinMixin:OnMouseEnter()
    local quests = self.group and self.group.quests
    if not quests then
        return
    end
    self.Highlight:Show()
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT", 5, 2)
    for i, point in ipairs(quests) do
        local title = Title(point)
        -- Plusieurs quêtes : l'icône de chacune devant son titre.
        if #quests > 1 then
            title = CreateAtlasMarkup(IconAtlas(point), 16, 16) .. " " .. title
        end
        if i == 1 then
            GameTooltip:SetText(title)
        else
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(title)
        end
        if QuestUtils_AddQuestTypeToTooltip then
            QuestUtils_AddQuestTypeToTooltip(GameTooltip, point.questID, NORMAL_FONT_COLOR)
        end
        if not point.complete then
            AddObjectives(GameTooltip, point.questID)
        end
    end
    GameTooltip:Show()
end

function QuestLanternPinMixin:OnMouseLeave()
    self.Highlight:Hide()
    GameTooltip:Hide()
end

-- Clic gauche : la carte de la zone de la quête, où le jeu montre ses propres
-- repères. Le clic droit passe à la carte, qui dézoome (AcquirePin).
function QuestLanternPinMixin:OnMouseClickAction(button)
    if button == "LeftButton" and self.group then
        self:GetMap():SetMapID(self.group.quests[1].zoneID)
    end
end

-- ---------------------------------------------------------------------------
-- Fournisseur de repères

local Provider = CreateFromMixins(MapCanvasDataProviderMixin)

function Provider:RemoveAllData()
    self:GetMap():RemoveAllPinsByTemplate(PIN_TEMPLATE)
    self.signature = nil
end

function Provider:RefreshAllData(fromOnShow)
    local map = self:GetMap()
    local mapID = map and map:GetMapID()
    if not ns.db or not ns.db.enabled or not Points.IsHandledMap(mapID) then
        if self.signature then
            self:RemoveAllData()
        end
        return
    end

    local canvas = map:GetCanvas()
    local scale = map:GetCanvasScale()
    local size = ICON_SIZE * OVERLAP * map:GetGlobalPinScale()
    local groups = Points.Cluster(Points.Collect(mapID), canvas:GetWidth() * scale, canvas:GetHeight() * scale, size)

    local signature = Points.Signature(mapID, groups)
    if signature == self.signature and not fromOnShow then
        return
    end
    map:RemoveAllPinsByTemplate(PIN_TEMPLATE)
    self.signature = signature
    for index, group in ipairs(groups) do
        local pin = map:AcquirePin(PIN_TEMPLATE)
        pin:SetGroup(group, index)
        pin:SetPosition(group.x, group.y)
    end
end

-- Plusieurs demandes rapprochées (journal, zoom) : un seul calcul.
function Provider:RequestRefresh()
    if self.pending or not self:GetMap() then
        return
    end
    self.pending = true
    C_Timer.After(REFRESH_DELAY, function()
        self.pending = false
        local map = self:GetMap()
        if map and map:IsShown() then
            self:RefreshAllData()
        end
    end)
end

-- Le zoom change l'écart entre les icônes : on regroupe à nouveau.
function Provider:OnCanvasScaleChanged()
    self:RequestRefresh()
end

function Provider:OnCanvasSizeChanged()
    self:RequestRefresh()
end

ns.Provider = Provider

-- Événements des quêtes, sur notre propre cadre.
local events = CreateFrame("Frame")
for _, event in ipairs({
    "QUEST_LOG_UPDATE", "QUEST_POI_UPDATE", "QUEST_WATCH_LIST_CHANGED", "SUPER_TRACKING_CHANGED", "CVAR_UPDATE",
}) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, cvar)
    if event == "CVAR_UPDATE" and cvar ~= "questPOI" then
        return
    end
    Provider:RequestRefresh()
end)

-- Branche le fournisseur sur la carte du monde, une seule fois.
function ns.AttachToWorldMap()
    if ns.attached or not WorldMapFrame then
        return ns.attached
    end
    WorldMapFrame:AddDataProvider(Provider)
    ns.attached = true
    return true
end
