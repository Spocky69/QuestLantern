-- Fausses API d'interface du jeu, réduites au nécessaire, et l'addon entier
-- chargé comme dans le jeu, avec une fausse carte du monde. Après
-- fixtures.lua.
--
--   local ns, map = UI.start()   addon chargé, connecté, carte branchée
--   UI.pins(map, template)       repères d'un modèle sur la carte
--   UI.fire(événement, ...)      événement du jeu
--   UI.runTimers()               C_Timer.After en attente
--   UI.runOnUpdate()             tâches de fond (OnUpdate) jusqu'au bout

UI = {}

QUEST_PIN = "QuestLanternPinTemplate"
OFFER_PIN = "QuestLanternOfferPinTemplate"
PING_PIN = "QuestLanternPingPinTemplate"
WAYPOINT_PIN = "QuestLanternWaypointPinTemplate"

-- Ce que le jeu refuse à un addon, ou qui contaminerait la carte de Blizzard :
-- chaque écart est noté ici, les tests veulent une liste vide.
UI.blocked = {}
local function Blocked(what)
    UI.blocked[#UI.blocked + 1] = what
end
function InCombatLockdown()
    return UI.combat == true
end
function IsControlKeyDown()
    return UI.ctrl == true
end
function securecallfunction(fn, ...)
    return fn(...)
end
ERR_NOT_IN_COMBAT = "Vous ne pouvez pas faire cela en combat"

function CreateFromMixins(...)
    local result = {}
    for i = 1, select("#", ...) do
        for key, value in pairs((select(i, ...))) do
            result[key] = value
        end
    end
    return result
end

-- Régions et cadres : les méthodes qui gardent un état sont écrites, les
-- autres ne font rien.
local noop = function() end
local Methods = {}
function Methods:SetAtlas(atlas)
    self.atlas, self.texture = atlas, nil
end
function Methods:SetTexture(texture)
    self.texture, self.atlas = texture, nil
end
function Methods:SetText(text)
    self.text = text ~= nil and tostring(text) or nil
end
function Methods:GetText()
    return self.text
end
function Methods:SetShown(shown)
    self.shown = shown and true or false
    if self.shown and self.scripts.OnShow then
        self.scripts.OnShow(self)
    end
end
function Methods:Show()
    self:SetShown(true)
end
function Methods:Hide()
    self.shown = false
end
function Methods:IsShown()
    return self.shown
end
function Methods:SetAlpha(alpha)
    self.alpha = alpha
end
function Methods:SetVertexColor(r, g, b)
    self.vertexColor = { r, g, b }
end
function Methods:SetTextColor(r, g, b)
    self.color = { r, g, b }
end
function Methods:CreateMaskTexture()
    return FakeRegion()
end
function Methods:SetDesaturated(desaturated)
    self.desaturated = desaturated and true or false
end
function Methods:SetChecked(checked)
    self.checked = checked and true or false
end
function Methods:GetChecked()
    return self.checked
end
function Methods:SetEnabled(enabled)
    self.enabled = enabled and true or false
end
function Methods:IsEnabled()
    return self.enabled ~= false
end
function Methods:GetWidth()
    return self.width or 280
end
function Methods:SetWidth(width)
    self.width = width
end
function Methods:GetFrameLevel()
    return 10
end
function Methods:CreateTexture()
    return FakeRegion()
end
function Methods:CreateFontString()
    return FakeRegion()
end
function Methods:GetCheckedTexture()
    self.checkedTexture = self.checkedTexture or FakeRegion()
    return self.checkedTexture
end
function Methods:SetScript(script, fn)
    self.scripts[script] = fn
end
function Methods:RegisterEvent(event)
    self.events[event] = true
end
function Methods:UnregisterEvent(event)
    self.events[event] = nil
end
function Methods:SetHighlightTexture(texture)
    self.highlight = texture
end
function Methods:SetScrollChild(child)
    self.child = child
end
function Methods:GetParent()
    return self.parent
end
function Methods:SetPoint(...)
    self.points = self.points or {}
    self.points[#self.points + 1] = { ... }
end
function Methods:ClearAllPoints()
    self.points = {}
end
function Methods:HookScript(script, fn)
    self.hooks = self.hooks or {}
    self.hooks[script] = self.hooks[script] or {}
    table.insert(self.hooks[script], fn)
end
function Methods:RunHooks(script)
    for _, fn in ipairs(self.hooks and self.hooks[script] or {}) do
        fn(self)
    end
end
function Methods:SetID(id)
    self.id = id
end
function Methods:GetID()
    return self.id
end
function Methods:GetEffectiveScale()
    return 1
end
function Methods:GetHeight()
    return self.height or 600
end
function Methods:SetSize(width, height)
    self.width, self.height = width, height
end
function Methods:SetHeight(height)
    self.height = height
end
function Methods:GetLeft()
    return self.left
end
function Methods:GetRight()
    return self.right
end
function Methods:GetTop()
    return self.top
end

function FakeRegion()
    return setmetatable({ shown = true, alpha = 1, scripts = {}, events = {} }, {
        -- Une méthode inconnue (Majuscule) ne fait rien ; un champ absent est nil.
        __index = function(_, key)
            if type(key) == "string" and key:match("^%u") then
                return Methods[key] or noop
            end
        end,
    })
end

MapCanvasPinMixin = {}
function MapCanvasPinMixin:SetScalingLimits(factor, startScale, endScale)
    self.scaling = { factor, startScale, endScale }
end
function MapCanvasPinMixin:UseFrameLevelType(levelType)
    self.frameLevel = levelType
end
function MapCanvasPinMixin:SetPosition(x, y)
    self.x, self.y = x, y
end
function MapCanvasPinMixin:GetMap()
    return self.owningMap
end
function MapCanvasPinMixin:IsMouseClickEnabled()
    return self.template == QUEST_PIN or self.template == OFFER_PIN -- enableMouse de MapPins.xml
end
-- Fonction protégée : refusée à un addon en combat.
function MapCanvasPinMixin:SetPassThroughButtons(button)
    if UI.combat then
        Blocked("SetPassThroughButtons en combat")
        return
    end
    self.passThrough = button
end
-- Appelée par la carte à chaque AcquirePin (MapCanvas_DataProviderBase.lua).
function MapCanvasPinMixin:CheckMouseButtonPassthrough(button)
    self:SetPassThroughButtons()
    self:SetPassThroughButtons(button)
end
-- Ctrl+clic : la carte pose son point de destination, dans l'appel du repère.
function MapCanvasPinMixin:OnClick(button)
    if button == "LeftButton" and IsControlKeyDown() then
        Blocked("point du jeu posé depuis un repère de l'addon")
        return
    end
    if self.OnMouseClickAction then
        self:OnMouseClickAction(button)
    end
end

MapCanvasDataProviderMixin = {}
function MapCanvasDataProviderMixin:GetMap()
    return self.owningMap
end

local timers, frames = {}, {}

C_Timer = {
    After = function(_, fn)
        timers[#timers + 1] = fn
    end,
}

function UI.runTimers()
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do
        fn()
    end
end

function UI.pendingTimers()
    return #timers
end

function CreateFrame(kind, name, parent, template)
    local frame = FakeRegion()
    frame.kind, frame.parent, frame.template = kind, parent, template
    template = template or ""
    if template:find("ListHeaderVisualTemplate", 1, true) then
        frame.ButtonText, frame.CollapseButton = FakeRegion(), FakeRegion()
        function frame.CollapseButton:UpdateCollapsedState(collapsed)
            self.collapsed = collapsed
        end
        function frame:SetHeaderText(text)
            self.headerText = text
        end
        function frame:SetClickHandler(handler)
            self.clickHandler = handler
        end
    end
    if template == "BasicFrameTemplateWithInset" then
        frame.CloseButton, frame.Inset = FakeRegion(), FakeRegion()
    end
    if template == "LargeSideTabButtonTemplate" then
        frame.Icon = FakeRegion()
        function frame:SetCustomOnMouseUpHandler(handler)
            self.mouseUp = handler
        end
    end
    frames[#frames + 1] = frame
    if name then
        _G[name] = frame
    end
    return frame
end

function GetParentOf(frame)
    return frame.parent
end

function UI.fire(event, ...)
    for _, frame in ipairs(frames) do
        if frame.events[event] and frame.scripts.OnEvent then
            frame.scripts.OnEvent(frame, event, ...)
        end
    end
end

function UI.runOnUpdate()
    for _ = 1, 1000 do
        local busy = false
        for _, frame in ipairs(frames) do
            if frame.scripts.OnUpdate then
                busy = true
                frame.scripts.OnUpdate(frame, 0.016)
            end
        end
        if not busy then
            return
        end
    end
    error("tâche de fond sans fin")
end

local function NewWorldMap()
    local map = { mapID = World.EK, shown = true, pins = {}, providers = {}, scale = 1, rebuilds = 0 }
    function map:GetMapID()
        return self.mapID
    end
    function map:SetMapID(mapID)
        self.mapID = mapID
        for _, provider in ipairs(self.providers) do
            provider:RefreshAllData()
        end
    end
    function map:IsShown()
        return self.shown
    end
    -- Place de la carte à l'écran (UIParent fait 1920 de large).
    map.left, map.right, map.top = 300, 1300, 900
    map.hooks = {}
    function map:HookScript(script, fn)
        self.hooks[script] = self.hooks[script] or {}
        table.insert(self.hooks[script], fn)
    end
    function map:SetShown(shown)
        self.shown = shown
        for _, provider in ipairs(shown and {} or self.providers) do
            if provider.OnHide then
                provider:OnHide()
            end
        end
        for _, fn in ipairs(self.hooks[shown and "OnShow" or "OnHide"] or {}) do
            fn(self)
        end
    end
    function map:GetEffectiveScale()
        return 1
    end
    function map:GetFrameStrata()
        return "HIGH"
    end
    function map:GetFrameLevel()
        return 5
    end
    function map:GetHeight()
        return 700
    end
    function map:GetLeft()
        return self.left
    end
    function map:GetRight()
        return self.right
    end
    function map:GetTop()
        return self.top
    end
    -- Barre de titre : agrandir / réduire, puis la croix.
    map.BorderFrame = FakeRegion()
    map.BorderFrame.CloseButton = FakeRegion()
    map.BorderFrame.MaximizeMinimizeFrame = FakeRegion()
    function map:GetCanvas()
        return {
            GetWidth = function()
                return 1000
            end,
            GetHeight = function()
                return 1000
            end,
        }
    end
    function map:GetCanvasContainer()
        return {}
    end
    function map:GetCanvasScale()
        return self.scale
    end
    function map:GetGlobalPinScale()
        return 1
    end
    function map:AddDataProvider(provider)
        provider.owningMap = self
        self.providers[#self.providers + 1] = provider
    end
    function map:RemoveAllPinsByTemplate(template)
        local kept = {}
        for _, pin in ipairs(self.pins) do
            if pin.template ~= template then
                kept[#kept + 1] = pin
            end
        end
        self.pins = kept
        self.rebuilds = self.rebuilds + 1
    end
    function map:AcquirePin(template)
        local mixin = (template == QUEST_PIN and QuestLanternPinMixin) or (template == OFFER_PIN and QuestLanternOfferPinMixin)
            or (template == PING_PIN and QuestLanternPingPinMixin)
            or (template == WAYPOINT_PIN and QuestLanternWaypointPinMixin)
        assert(mixin, template)
        local pin = CreateFromMixins(mixin)
        pin.template = template
        pin.Normal, pin.Icon, pin.Highlight, pin.Count = FakeRegion(), FakeRegion(), FakeRegion(), FakeRegion()
        pin.scripts, pin.events = {}, {}
        pin.Swirl = FakeRegion()
        pin.owningMap = self
        pin:OnLoad() -- la carte appelle OnLoad des nouveaux repères
        if pin.OnAcquired then
            pin:OnAcquired()
        end
        pin:CheckMouseButtonPassthrough("RightButton")
        self.pins[#self.pins + 1] = pin
        return pin
    end
    return map
end

function UI.pins(map, template)
    local found = {}
    for _, pin in ipairs(map.pins) do
        if pin.template == (template or QUEST_PIN) then
            found[#found + 1] = pin
        end
    end
    return found
end

GameTooltip = { lines = {} }
function GameTooltip:SetOwner(owner)
    self.owner, self.lines, self.colors = owner, {}, {}
end
function GameTooltip:SetText(text, r, g, b)
    self.lines, self.colors = { text }, { r }
    self.rgb = { { r, g, b } }
end
function GameTooltip:AddLine(text, r, g, b)
    self.lines[#self.lines + 1] = text
    self.colors[#self.lines] = r
    self.rgb = self.rgb or {}
    self.rgb[#self.lines] = { r, g, b }
end
function GameTooltip:Show()
    self.shown = true
end
function GameTooltip:Hide()
    self.shown = false
end

-- Infobulles d'objet : UI.itemTooltip(objet) la remplit comme le jeu, puis
-- appelle les addons, et rend ses lignes.
Enum.TooltipDataType = { Item = 0 }
Enum.TooltipDataLineType = { QuestObjective = 8, QuestTitle = 17 }
local itemCalls = {}
TooltipDataProcessor = {
    AddTooltipPostCall = function(tooltipType, fn)
        if tooltipType == Enum.TooltipDataType.Item then
            itemCalls[#itemCalls + 1] = fn
        end
    end,
}
function UI.itemTooltip(itemID, dataLines, tooltip)
    tooltip = tooltip or GameTooltip
    tooltip.lines, tooltip.colors, tooltip.rgb = {}, {}, {}
    local last = itemCalls[#itemCalls] -- celui du dernier addon chargé
    last(tooltip, { id = itemID, lines = dataLines or {} })
    return tooltip.lines
end

function GameTooltip_SetTitle(tooltip, text)
    tooltip:SetText(text)
end
function GameTooltip_AddNormalLine(tooltip, text)
    tooltip:AddLine(text)
end

function CreateAtlasMarkup(atlas)
    return "[" .. atlas .. "]"
end
QUEST_DASH = "- "
NORMAL_FONT_COLOR = { r = 1, g = 0.82, b = 0 }
HIGHLIGHT_FONT_COLOR = { r = 1, g = 1, b = 1 }
GRAY_FONT_COLOR = { r = 0.5, g = 0.5, b = 0.5 }
function CreateColor(r, g, b)
    return { r = r, g = g, b = b }
end
function GetQuestDifficultyColor(level)
    return { r = level, g = 0, b = 0 } -- le niveau dans r, pour les tests
end

-- Point de destination du joueur.
function C_Map.CanSetUserWaypointOnMap()
    return true
end
function C_Map.GetUserWaypoint()
    return World.userWaypoint
end
-- L'événement part pendant l'appel : le repère du jeu (carte ouverte) et le
-- bouton « épingle » de la carte (toujours) tourneraient dans l'appel de
-- l'addon, et resteraient contaminés.
function C_Map.SetUserWaypoint(point)
    if WorldMapFrame.shown then
        Blocked("point de destination posé carte ouverte")
    end
    local button = WorldMapFrame.WorldMapTrackingPinButton
    if button and button.events.USER_WAYPOINT_UPDATED then
        Blocked("bouton épingle prévenu dans l'appel de l'addon")
    end
    World.userWaypoint = point
    UI.fire("USER_WAYPOINT_UPDATED")
end
function C_Map.ClearUserWaypoint()
    World.userWaypoint = nil
    UI.fire("USER_WAYPOINT_UPDATED")
end
-- Un point posé par le joueur avec les gestes du jeu (Ctrl+clic sur la carte).
function UI.playerWaypoint(mapID, x, y)
    World.userWaypoint = UiMapPoint.CreateFromCoordinates(mapID, x, y)
    UI.fire("USER_WAYPOINT_UPDATED")
end
-- La façon permise d'ouvrir la carte ou d'en changer, hors combat.
function C_Map.OpenWorldMap(mapID)
    if UI.combat then
        Blocked("OpenWorldMap en combat")
        return
    end
    if not WorldMapFrame.shown then
        WorldMapFrame:SetShown(true)
    end
    if mapID then
        WorldMapFrame:SetMapID(mapID)
    end
end
UiMapPoint = {
    CreateFromCoordinates = function(mapID, x, y)
        return { uiMapID = mapID, position = { x = x, y = y } }
    end,
}
function C_SuperTrack.SetSuperTrackedUserWaypoint(tracked)
    World.trackingUserWaypoint = tracked
end

-- Menus : le générateur est appelé sur une fausse racine qui garde les
-- entrées ; un bouton garde celles de son sous-menu (element.elements).
local function MenuLevel()
    local level = { elements = {} }
    local function Add(kind, text, isSelected, setSelected)
        local element = MenuLevel()
        element.kind, element.text, element.enabled = kind, text, true
        element.isSelected, element.setSelected = isSelected, setSelected
        function element:SetTooltip(fn)
            self.tooltip = fn
            return self
        end
        function element:SetEnabled(enabled)
            self.enabled = enabled
        end
        function element:SetScrollMode(height)
            self.scrollHeight = height
        end
        level.elements[#level.elements + 1] = element
        return element
    end
    function level:CreateTitle(text)
        return Add("title", text)
    end
    function level:CreateCheckbox(text, isSelected, setSelected)
        return Add("checkbox", text, isSelected, setSelected)
    end
    function level:CreateButton(text, onClick)
        return Add("button", text, nil, onClick)
    end
    function level:CreateDivider()
        return Add("divider")
    end
    return level
end

MenuUtil = {}
function MenuUtil.CreateContextMenu(owner, generator)
    local root = MenuLevel()
    generator(owner, root)
    UI.menu = { owner = owner, elements = root.elements }
end

-- Le texte d'une entrée de menu, par son début.
function UI.entry(elements, start)
    for _, element in ipairs(elements or UI.menu.elements) do
        if element.text and element.text:sub(1, #start) == start then
            return element
        end
    end
end

-- Page d'options du jeu : les réglages gardés par nom de variable.
Settings = { VarType = { Boolean = "boolean" } }
function Settings.RegisterVerticalLayoutCategory(name)
    local layout = { initializers = {} }
    function layout:AddInitializer(initializer)
        self.initializers[#self.initializers + 1] = initializer
    end
    local category = { name = name, layout = layout }
    function category:GetID()
        return 42
    end
    UI.settings = { category = category, layout = layout, byVariable = {}, order = {}, notified = {} }
    return category, layout
end
function Settings.RegisterProxySetting(category, variable, varType, name, default, get, set)
    local setting = { variable = variable, name = name, default = default, GetValue = get, SetValue = function(_, v) set(v) end }
    UI.settings.byVariable[variable] = setting
    UI.settings.order[#UI.settings.order + 1] = setting
    return setting
end
function Settings.CreateCheckbox(category, setting, tooltip)
    setting.tooltip = tooltip
    category.layout:AddInitializer({ kind = "checkbox", setting = setting })
end
function Settings.RegisterAddOnCategory(category)
    UI.settings.registered = category
end
function Settings.OpenToCategory(id)
    UI.settings.opened = id
end
function Settings.NotifyUpdate(variable)
    UI.settings.notified[#UI.settings.notified + 1] = variable
end
function CreateSettingsListSectionHeaderInitializer(name)
    return { kind = "header", name = name }
end
function MenuUtil.GetElementText(element)
    return element.text
end

-- Messages d'erreur du jeu (en rouge au milieu de l'écran).
UIErrorsFrame = {
    AddMessage = function(_, text)
        UI.error = text
    end,
}

UIParent = {
    GetEffectiveScale = function()
        return 1
    end,
    GetRight = function()
        return 1920
    end,
}
SlashCmdList = {}

local printed = {}
function print(...)
    printed[#printed + 1] = table.concat({ ... }, " ")
end
function UI.printed()
    return printed
end

-- Fonctions du jeu accrochées par l'addon (hooksecurefunc) : UI.hooks[nom].
UI.hooks = {}
function hooksecurefunc(name, fn)
    UI.hooks[name] = fn
end
function QuestMapFrame_ShowQuestDetails() end
function ToggleWorldMap()
    Blocked("ToggleWorldMap appelée par l'addon")
    WorldMapFrame:SetShown(not WorldMapFrame.shown)
end

-- Onglets de cadre du jeu.
function PanelTemplates_SetNumTabs(frame, count)
    frame.numTabs = count
end
function PanelTemplates_SetTab(frame, index)
    frame.selectedTab = index
end
function PanelTemplates_TabResize() end

-- Addons chargés (C_AddOns) et touche Maj.
C_AddOns = {
    IsAddOnLoaded = function(name)
        return UI.loaded[name] == true
    end,
}
UI.loaded = {}
function IsShiftKeyDown()
    return UI.shift == true
end
QuestMapFrameOverrides = {
    GetQuestsTabAnchorOffset = function()
        return 5, -28
    end,
}

-- L'addon chargé comme dans le jeu, connecté, la carte du monde branchée.
function UI.start(withQuestieDB)
    World.reset()
    World.removeQuestieDB()
    if withQuestieDB then
        World.installQuestieDB()
    end
    frames, timers, printed = {}, {}, {}
    QuestLanternDB, QuestLanternCharDB, QuestLanternMapButton, UI.menu, UI.settings = nil, nil, nil, nil, nil
    QuestLanternDungeonPanel, QuestLanternDungeonButton, ForeverAuctionDock_worldmap = nil, nil, nil
    UI.loaded, UI.shift, UI.error = {}, false, nil
    UI.combat, UI.ctrl, UI.blocked = false, false, {}
    World.userWaypoint, World.trackingUserWaypoint = nil, nil
    WorldMapFrame = NewWorldMap()
    QuestMapFrame = FakeRegion()
    QuestMapFrame.QuestsFrame = FakeRegion()
    UI.hooks = {}
    local ns = Game.load({
        "Locale.lua", "Points.lua", "Available.lua", "Places.lua", "Data.lua", "MapPins.lua", "Offers.lua", "Ping.lua", "Waypoint.lua", "Menu.lua", "DungeonPanel.lua",
        "Items.lua", "ItemTooltip.lua",
        "Settings.lua",
        "Core.lua",
    })
    UI.fire("ADDON_LOADED", "QuestLantern")
    UI.fire("PLAYER_LOGIN")
    return ns, WorldMapFrame
end
