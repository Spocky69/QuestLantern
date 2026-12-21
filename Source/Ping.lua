-- Ping.lua : faire briller un endroit de la carte quelques secondes (clic
-- sur une quête du volet des donjons).
--
-- Un repère à nous, avec la lueur des quêtes du jeu (UI-QuestPoi-OuterGlow)
-- qui pulse ; il ne prend pas la souris, les clics passent à la carte.
local _, ns = ...

local PING_TEMPLATE = "QuestLanternPingPinTemplate"
local PING_DURATION = 5 -- secondes

QuestLanternPingPinMixin = CreateFromMixins(MapCanvasPinMixin)

function QuestLanternPingPinMixin:OnLoad()
    self:SetScalingLimits(1, 1, 1) -- même taille à l'écran quel que soit le zoom
    self:UseFrameLevelType("PIN_FRAME_LEVEL_SUPER_TRACKED_QUEST")
end

function QuestLanternPingPinMixin:OnAcquired()
    if self.Pulse then
        self.Pulse:Play()
    end
end

function QuestLanternPingPinMixin:OnReleased()
    if self.Pulse then
        self.Pulse:Stop()
    end
end

local PingProvider = CreateFromMixins(MapCanvasDataProviderMixin)
ns.PingProvider = PingProvider
ns.AddProvider(PingProvider)

function PingProvider:RemoveAllData()
    self:GetMap():RemoveAllPinsByTemplate(PING_TEMPLATE)
end

function PingProvider:RefreshAllData()
    local map = self:GetMap()
    if not map then
        return
    end
    map:RemoveAllPinsByTemplate(PING_TEMPLATE)
    local ping = ns.ping
    if ping and ping.mapID == map:GetMapID() then
        local pin = map:AcquirePin(PING_TEMPLATE)
        pin:SetPosition(ping.x, ping.y)
    end
end

-- Fait briller (x, y) sur la carte mapID pendant PING_DURATION secondes.
function ns.Ping(mapID, x, y)
    local ping = { mapID = mapID, x = x, y = y }
    ns.ping = ping
    PingProvider:RefreshAllData()
    C_Timer.After(PING_DURATION, function()
        if ns.ping == ping then
            ns.ping = nil
            PingProvider:RefreshAllData()
        end
    end)
end
