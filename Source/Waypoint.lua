-- Waypoint.lua : le point de destination du jeu, posé par un clic sur un
-- « ! » de la carte (Offers.lua).
--
-- Le jeu prévient sa carte pendant l'appel qui pose le point. Carte ouverte,
-- Blizzard crée donc son repère dans l'appel de l'addon, et ce repère reste
-- contaminé (taint) : un Maj+clic dessus, qui copie /mappin dans le
-- presse-papiers, ouvrait « Quest Lantern a été bloqué » (vu le 26/12/2026).
-- Le point attend donc la fermeture de la carte ; d'ici là, un repère à nous,
-- avec l'image de celui du jeu, le montre.
local _, ns = ...

local Points = ns.Points

local abs, C_Timer = math.abs, C_Timer

local WAYPOINT_TEMPLATE = "QuestLanternWaypointPinTemplate"
local SAME_PLACE = 0.001

-- Même taille et même hauteur que le repère du jeu (WaypointLocationPinMixin).
-- Pas de souris : les clics passent au « ! » dessous.
QuestLanternWaypointPinMixin = CreateFromMixins(ns.PinBase)

function QuestLanternWaypointPinMixin:OnLoad()
    self:SetScalingLimits(1, 1, 1.2)
    self:UseFrameLevelType("PIN_FRAME_LEVEL_WAYPOINT_LOCATION")
end

local Provider = CreateFromMixins(MapCanvasDataProviderMixin)
ns.AddProvider(Provider)

local pending -- { mapID, x, y } : à poser à la fermeture de la carte

function ns.IsWaypointPending(mapID, x, y)
    return pending ~= nil and pending.mapID == mapID
        and abs(pending.x - x) < SAME_PLACE and abs(pending.y - y) < SAME_PLACE
end

-- Pose le point en (x, y) ; au même endroit, un second clic l'enlève.
function ns.ToggleWaypoint(mapID, x, y)
    if ns.IsWaypointPending(mapID, x, y) then
        pending = nil
    else
        pending = { mapID = mapID, x = x, y = y }
    end
    Provider:RefreshAllData()
end

-- La place du point sur la carte montrée : la sienne, ou celles du continent
-- et du monde au-dessus. nil ailleurs.
local function PlaceOn(mapID)
    if mapID == pending.mapID then
        return pending.x, pending.y
    end
    local rect = Points.IsHandledMap(mapID) and Points.RectOn(pending.mapID, mapID)
    if rect then
        return rect[1] + pending.x * (rect[2] - rect[1]), rect[3] + pending.y * (rect[4] - rect[3])
    end
end

function Provider:RemoveAllData()
    self:GetMap():RemoveAllPinsByTemplate(WAYPOINT_TEMPLATE)
end

function Provider:RefreshAllData()
    local map = self:GetMap()
    if not map then
        return
    end
    self:RemoveAllData()
    if not pending then
        return
    end
    local x, y = PlaceOn(map:GetMapID())
    if x then
        map:AcquirePin(WAYPOINT_TEMPLATE):SetPosition(x, y)
    end
end

-- Donne le point au jeu, carte fermée. Le bouton « épingle » de la carte
-- écoute le point même carte fermée : on le met en sourdine pendant l'appel,
-- sinon il écrirait dans la carte depuis l'appel de l'addon. Il n'a rien à y
-- faire, il s'éteint déjà à la fermeture.
local function Apply()
    if not pending or WorldMapFrame:IsShown() then
        return
    end
    local point = UiMapPoint.CreateFromCoordinates(pending.mapID, pending.x, pending.y)
    pending = nil
    Provider:RefreshAllData()
    local button = WorldMapFrame.WorldMapTrackingPinButton
    if button then
        button:UnregisterEvent("USER_WAYPOINT_UPDATED")
    end
    securecallfunction(C_Map.SetUserWaypoint, point) -- une erreur n'arrête pas la suite
    if button then
        button:RegisterEvent("USER_WAYPOINT_UPDATED")
    end
    C_SuperTrack.SetSuperTrackedUserWaypoint(true)
end

-- Pas dans la fermeture même, que le jeu est en train de faire. Et si la carte
-- s'est rouverte aussitôt, le point attend encore.
function Provider:OnHide()
    if pending then
        C_Timer.After(0, Apply)
    end
end

-- Le joueur a posé un autre point avec les gestes du jeu : le sien l'emporte.
local events = CreateFrame("Frame")
events:RegisterEvent("USER_WAYPOINT_UPDATED")
events:SetScript("OnEvent", function()
    if pending and C_Map.GetUserWaypoint() then
        pending = nil
        Provider:RefreshAllData()
    end
end)
