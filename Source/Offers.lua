-- Offers.lua : les quêtes disponibles sur la carte d'une zone, avec le « ! »
-- du jeu (QuestOfferDataProvider de Blizzard) :
--   quête          QuestNormal
--   répétable      UI-QuestPoiRecurring-QuestBang
--   quête grise    la même icône, en gris (demande du 22/12)
--   quête de donjon  le même « ! », à la même taille, avec en haut à droite
--                  le petit tourbillon de l'entrée du donjon (Dungeon, ou
--                  Raid), toujours en couleur
-- Les quêtes viennent de QuestieDB (Data.lua) : celles de la zone sur sa
-- carte, et celles des donjons cochés sur toutes les cartes (zone, continent,
-- monde). Des icônes qui se chevaucheraient n'en font qu'une, avec le nombre
-- de quêtes ; l'infobulle les range par donneur et nomme le donjon. Un clic
-- pose le point de destination du jeu sur le donneur ; un second clic au même
-- endroit l'enlève.
local _, ns = ...

local Data, T = ns.Data, ns.T

local ipairs, pairs, abs, format = ipairs, pairs, math.abs, string.format

local OFFER_TEMPLATE = "QuestLanternOfferPinTemplate"
local OFFER_SIZE = 22 -- QuestOfferPinTemplate
local ATLAS_OFFER = "QuestNormal"
local ATLAS_REPEATABLE = "UI-QuestPoiRecurring-QuestBang"
local ATLAS_DUNGEON = "Dungeon" -- entrée de donjon sur la carte du jeu
local TRIVIAL_ALPHA = 0.8

local function OfferAtlas(offer)
    return offer.repeatable and ATLAS_REPEATABLE or ATLAS_OFFER
end

-- Une quête une seule fois par groupe, même si son donneur apparaît à
-- plusieurs endroits proches.
local function Distinct(offers)
    local seen, result = {}, {}
    for _, offer in ipairs(offers) do
        if not seen[offer.questID] then
            seen[offer.questID] = true
            result[#result + 1] = offer
        end
    end
    return result
end

-- ---------------------------------------------------------------------------
-- Repère

QuestLanternOfferPinMixin = CreateFromMixins(MapCanvasPinMixin)

function QuestLanternOfferPinMixin:OnLoad()
    if self.SetDefaultMapPinScale then
        self:SetDefaultMapPinScale()
    else
        self:SetScalingLimits(1, 1, 1)
    end
    self.UpdateTooltip = self.OnMouseEnter
end

-- La première quête de donjon du groupe, s'il y en a : elle donne le
-- tourbillon au repère.
local function DungeonOffer(offers)
    for _, offer in ipairs(offers) do
        if offer.dungeon then
            return offer
        end
    end
end

function QuestLanternOfferPinMixin:SetGroup(group, index)
    self.group = group
    self.offers = Distinct(group.quests)
    local first = self.offers[1] -- les quêtes utiles d'abord : grise seulement si toutes le sont
    local alpha = first.trivial and TRIVIAL_ALPHA or 1
    self:UseFrameLevelType("PIN_FRAME_LEVEL_QUEST_OFFER", index)
    local dungeon = DungeonOffer(self.offers)
    if dungeon then
        self.Swirl:SetAtlas(dungeon.dungeonAtlas or ATLAS_DUNGEON) -- petit : la taille du modèle
    end
    self.Icon:SetAtlas(OfferAtlas(first))
    self.Swirl:SetShown(dungeon ~= nil)
    self.Icon:SetAlpha(alpha)
    self.Icon:SetDesaturated(first.trivial == true)
    self.Count:SetText(#self.offers)
    self.Count:SetShown(#self.offers > 1)
end

local function QuestLine(offer)
    local name = Data.QuestName(offer.questID)
    if offer.level and offer.level > 0 then
        name = format("[%d] %s", offer.level, name)
    end
    local color
    if offer.trivial then
        color = GRAY_FONT_COLOR
    elseif GetQuestDifficultyColor and offer.level and offer.level > 0 then
        color = GetQuestDifficultyColor(offer.level)
    end
    color = color or NORMAL_FONT_COLOR
    local shade = offer.trivial and 140 or 255 -- bas niveau : icône assombrie
    return CreateAtlasMarkup(OfferAtlas(offer), 14, 14, 0, 0, shade, shade, shade) .. " " .. name, color.r, color.g, color.b
end

-- Le nom du donneur en blanc, puis ses quêtes, couleur de difficulté.
function QuestLanternOfferPinMixin:OnMouseEnter()
    local offers = self.offers
    if not offers then
        return
    end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT", 5, 2)
    local giver
    for i, offer in ipairs(offers) do
        local key = offer.kind .. ":" .. offer.starterID
        if key ~= giver then
            giver = key
            local name = Data.StarterName(offer.kind, offer.starterID) or ""
            if i == 1 then
                GameTooltip:SetText(name, 1, 1, 1)
            else
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(name, 1, 1, 1)
            end
        end
        GameTooltip:AddLine(QuestLine(offer))
        if offer.dungeon then
            local where = offer.inside and T(" (dans le donjon)", " (inside)") or ""
            GameTooltip:AddLine("      " .. CreateAtlasMarkup(offer.dungeonAtlas or ATLAS_DUNGEON, 14, 14) .. " " .. offer.dungeon .. where, 0.7, 0.7, 0.7)
        end
    end
    GameTooltip:AddLine(T("Clic : point de destination", "Click: map pin"), 0.5, 0.5, 0.5)
    GameTooltip:Show()
end

function QuestLanternOfferPinMixin:OnMouseLeave()
    GameTooltip:Hide()
end

-- Clic gauche : le point de destination du jeu sur le donneur, suivi par la
-- flèche du jeu ; au même endroit, un second clic l'enlève. Le clic droit
-- passe à la carte, qui dézoome.
function QuestLanternOfferPinMixin:OnMouseClickAction(button)
    if button ~= "LeftButton" or not self.group then
        return
    end
    local mapID = self:GetMap():GetMapID()
    local x, y = self.group.x, self.group.y
    if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(mapID) then
        return
    end
    local current = C_Map.GetUserWaypoint()
    if current and current.uiMapID == mapID and abs(current.position.x - x) < 0.001 and abs(current.position.y - y) < 0.001 then
        C_Map.ClearUserWaypoint()
        return
    end
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapID, x, y))
    C_SuperTrack.SetSuperTrackedUserWaypoint(true)
end

-- ---------------------------------------------------------------------------
-- Fournisseur de repères

local OfferProvider = CreateFromMixins(ns.ProviderBase, { template = OFFER_TEMPLATE })
ns.OfferProvider = OfferProvider
ns.AddProvider(OfferProvider)

-- Une quête de donjon au moins est-elle choisie (onglet Donjons) pour ce
-- personnage ?
function ns.AnySelected()
    for _, selected in pairs(ns.char and ns.char.quests or {}) do
        if selected then
            return true
        end
    end
    return false
end

-- Les options qui filtrent les quêtes à prendre.
function ns.OfferOptions()
    local db = ns.db
    return { trivial = db.trivial, exploredOnly = db.exploredOnly, hideCloth = db.hideCloth, hidePvP = db.hidePvP }
end

function OfferProvider:RefreshAllData(fromOnShow)
    local map = self:GetMap()
    local mapID = map and map:GetMapID()
    local db = ns.db
    local isZone = Data.IsOfferMap(mapID)
    local wantZone = db and db.available and isZone
    local wantDungeons = db and ns.AnySelected() and (isZone or ns.Points.IsHandledMap(mapID))
    if not (wantZone or wantDungeons) or not Data.Lib() then
        return self:Clear()
    end
    if not Data.index then
        -- La base n'est pas encore lue : on la lit, puis on revient.
        self:Clear()
        Data.BuildIndex(function()
            self:RequestRefresh()
        end)
        return
    end
    local options = ns.OfferOptions()
    local offers = wantZone and Data.OffersOnMap(mapID, options) or {}
    if wantDungeons then
        Data.MergeOffers(offers, Data.DungeonOffers(mapID, ns.char.quests, options))
    end
    self:Show(mapID, Data.WithoutRepeats(offers), OFFER_SIZE, fromOnShow)
end

-- Ce qui change les quêtes qu'on peut prendre.
local events = CreateFrame("Frame")
for _, event in ipairs({
    "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "QUEST_ACCEPTED", "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED", "UPDATE_FACTION",
}) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function()
    OfferProvider:RequestRefresh()
end)
