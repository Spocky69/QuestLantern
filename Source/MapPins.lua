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
-- par notre propre cadre, pas par celui de la carte. L'addon ne change jamais
-- la carte lui-même (SetMapID, ToggleWorldMap) : ns.OpenMap le demande au jeu.
local _, ns = ...

local Points = ns.Points

local ipairs, pairs, C_Timer = ipairs, pairs, C_Timer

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

-- Ouvre la carte, sur mapID s'il est donné. Le jeu le fait lui-même : écrite
-- par un addon (SetMapID), la carte resterait contaminée jusqu'au /reload. Il
-- le refuse en combat : son message, et false.
function ns.OpenMap(mapID)
    if InCombatLockdown() then
        UIErrorsFrame:AddMessage(ERR_NOT_IN_COMBAT, 1, 0.1, 0.1)
        return false
    end
    C_Map.OpenWorldMap(mapID)
    return true
end

-- ---------------------------------------------------------------------------
-- Ce que partagent les repères de l'addon

local PinBase = CreateFromMixins(MapCanvasPinMixin)
ns.PinBase = PinBase

local waiting = {} -- repères créés en combat, clic droit pas encore réglé

local function PassRightClick(pin)
    pin:SetPassThroughButtons("RightButton")
    pin.passesRightClick = true
end

-- Le clic droit passe à la carte, qui dézoome. La carte le demande à chaque
-- repère montré ; or SetPassThroughButtons est interdite aux addons en combat.
-- Une fois par repère suffit, et un repère créé en combat attend la fin.
function PinBase:CheckMouseButtonPassthrough()
    if self.passesRightClick or not self:IsMouseClickEnabled() then
        return
    end
    if InCombatLockdown() then
        waiting[self] = true
    else
        PassRightClick(self)
    end
end

-- Les clics ne passent pas par les gestes de la carte (MapCanvasPinMixin) :
-- avec Ctrl, elle poserait son point de destination dans l'appel de l'addon.
function PinBase:OnClick(button)
    if self.OnMouseClickAction then
        self:OnMouseClickAction(button)
    end
end

function PinBase:OnMouseDown() end

function PinBase:OnMouseUp() end

local combat = CreateFrame("Frame")
combat:RegisterEvent("PLAYER_REGEN_ENABLED")
combat:SetScript("OnEvent", function()
    for pin in pairs(waiting) do
        PassRightClick(pin)
    end
    waiting = {}
end)

-- ---------------------------------------------------------------------------
-- Repère

QuestLanternPinMixin = CreateFromMixins(PinBase)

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
-- repères.
function QuestLanternPinMixin:OnMouseClickAction(button)
    if button == "LeftButton" and self.group then
        ns.OpenMap(self.group.quests[1].zoneID)
    end
end

-- ---------------------------------------------------------------------------
-- Fournisseurs de repères
--
-- ProviderBase : ce que partagent les fournisseurs de l'addon (quêtes en
-- cours ici, quêtes disponibles dans Offers.lua) : regroupement des icônes
-- selon le zoom, redessin seulement quand l'affichage change, et demandes de
-- mise à jour rapprochées réunies en un seul calcul.

local ProviderBase = CreateFromMixins(MapCanvasDataProviderMixin)
ns.ProviderBase = ProviderBase

function ProviderBase:RemoveAllData()
    self:GetMap():RemoveAllPinsByTemplate(self.template)
    self.signature = nil
end

-- Retire les repères s'il y en a (carte ou option qui ne s'y prête pas).
function ProviderBase:Clear()
    if self.signature then
        self:RemoveAllData()
    end
end

-- Place les points sur la carte, regroupés quand leurs icônes (iconSize)
-- se chevaucheraient.
function ProviderBase:Show(mapID, points, iconSize, fromOnShow)
    local map = self:GetMap()
    local canvas = map:GetCanvas()
    local scale = map:GetCanvasScale()
    local size = iconSize * OVERLAP * map:GetGlobalPinScale()
    local groups = Points.Cluster(points, canvas:GetWidth() * scale, canvas:GetHeight() * scale, size)

    local signature = Points.Signature(mapID, groups)
    if signature == self.signature and not fromOnShow then
        return
    end
    map:RemoveAllPinsByTemplate(self.template)
    self.signature = signature
    for index, group in ipairs(groups) do
        local pin = map:AcquirePin(self.template)
        pin:SetGroup(group, index)
        pin:SetPosition(group.x, group.y)
    end
end

-- Plusieurs demandes rapprochées (journal, zoom) : un seul calcul.
-- regroupOnly : seul l'écart entre les icônes a changé.
function ProviderBase:RequestRefresh(regroupOnly)
    if not self:GetMap() then
        return
    end
    self.outdated = self.outdated or not regroupOnly
    if self.pending then
        return
    end
    self.pending = true
    C_Timer.After(REFRESH_DELAY, function()
        local outdated = self.outdated
        self.pending, self.outdated = false, false
        local map = self:GetMap()
        if map and map:IsShown() then
            if outdated then
                self:RefreshAllData()
            else
                self:Regroup()
            end
        end
    end)
end

-- Regrouper les icônes : tout refaire, sauf pour un fournisseur qui garde ses
-- points (Offers.lua).
function ProviderBase:Regroup()
    self:RefreshAllData()
end

-- Le zoom change l'écart entre les icônes : on regroupe à nouveau.
function ProviderBase:OnCanvasScaleChanged()
    self:RequestRefresh(true)
end

function ProviderBase:OnCanvasSizeChanged()
    self:RequestRefresh(true)
end

-- Les fournisseurs de l'addon, branchés ensemble sur la carte du monde.
ns.providers = {}

function ns.AddProvider(provider)
    ns.providers[#ns.providers + 1] = provider
end

-- Redessine tout de suite ce qui est affiché (option changée, par exemple).
function ns.RefreshAll()
    if not ns.attached or not WorldMapFrame:IsShown() then
        return
    end
    for _, provider in ipairs(ns.providers) do
        provider:RefreshAllData()
    end
end

-- Branche les fournisseurs sur la carte du monde, une seule fois.
function ns.AttachToWorldMap()
    if ns.attached or not WorldMapFrame then
        return ns.attached
    end
    for _, provider in ipairs(ns.providers) do
        WorldMapFrame:AddDataProvider(provider)
    end
    ns.attached = true
    return true
end

-- ---------------------------------------------------------------------------
-- Quêtes en cours

local Provider = CreateFromMixins(ProviderBase, { template = PIN_TEMPLATE })
ns.Provider = Provider
ns.AddProvider(Provider)

function Provider:RefreshAllData(fromOnShow)
    local map = self:GetMap()
    local mapID = map and map:GetMapID()
    if not ns.db or not ns.db.enabled or not Points.IsHandledMap(mapID) then
        return self:Clear()
    end
    self:Show(mapID, Points.Collect(mapID), ICON_SIZE, fromOnShow)
end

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
