-- Tests de l'addon entier (fichiers du toc) avec une fausse carte du monde :
-- chargement, repères, icônes du jeu, regroupement au zoom, infobulle, clic,
-- événements et commande /ql.

dofile(TESTS_ROOT .. "/fixtures.lua")
local quest = World.quest
local EK, ELWYNN, WESTFALL = World.EK, World.ELWYNN, World.WESTFALL

-- ---------------------------------------------------------------------------
-- Fausses API d'interface du jeu, réduites au nécessaire

function CreateFromMixins(...)
    local result = {}
    for i = 1, select("#", ...) do
        for key, value in pairs((select(i, ...))) do
            result[key] = value
        end
    end
    return result
end

local function FakeRegion()
    local region = { shown = true }
    function region:SetAtlas(atlas)
        self.atlas = atlas
    end
    function region:SetText(text)
        self.text = tostring(text)
    end
    function region:SetShown(shown)
        self.shown = shown and true or false
    end
    function region:Show()
        self.shown = true
    end
    function region:Hide()
        self.shown = false
    end
    return region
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

MapCanvasDataProviderMixin = {}
function MapCanvasDataProviderMixin:GetMap()
    return self.owningMap
end

local timers = {}
C_Timer = {
    After = function(_, fn)
        timers[#timers + 1] = fn
    end,
}
local function RunTimers()
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do
        fn()
    end
end

local frames = {}
function CreateFrame()
    local frame = { events = {} }
    function frame:RegisterEvent(event)
        self.events[event] = true
    end
    function frame:UnregisterEvent(event)
        self.events[event] = nil
    end
    function frame:SetScript(name, fn)
        self[name] = fn
    end
    frames[#frames + 1] = frame
    return frame
end
local function Fire(event, ...)
    for _, frame in ipairs(frames) do
        if frame.events[event] and frame.OnEvent then
            frame.OnEvent(frame, event, ...)
        end
    end
end

local function NewWorldMap()
    local map = { mapID = EK, shown = true, pins = {}, providers = {}, scale = 1, rebuilds = 0 }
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
    function map:RemoveAllPinsByTemplate()
        self.pins = {}
        self.rebuilds = self.rebuilds + 1
    end
    function map:AcquirePin(template)
        assert(template == "QuestLanternPinTemplate", template)
        local pin = CreateFromMixins(QuestLanternPinMixin)
        pin.Normal, pin.Icon, pin.Highlight, pin.Count = FakeRegion(), FakeRegion(), FakeRegion(), FakeRegion()
        pin.owningMap = self
        pin:OnLoad() -- la carte appelle OnLoad des nouveaux repères
        self.pins[#self.pins + 1] = pin
        return pin
    end
    return map
end

GameTooltip = { lines = {} }
function GameTooltip:SetOwner(owner)
    self.owner, self.lines = owner, {}
end
function GameTooltip:SetText(text)
    self.lines = { text }
end
function GameTooltip:AddLine(text)
    self.lines[#self.lines + 1] = text
end
function GameTooltip:Show()
    self.shown = true
end
function GameTooltip:Hide()
    self.shown = false
end

function CreateAtlasMarkup(atlas)
    return "[" .. atlas .. "]"
end
QUEST_DASH = "- "
NORMAL_FONT_COLOR = {}
SlashCmdList = {}

local printed
function print(...)
    printed[#printed + 1] = table.concat({ ... }, " ")
end

-- L'addon chargé comme dans le jeu, la carte du monde branchée à la connexion.
local function Start()
    World.reset()
    frames, timers, printed = {}, {}, {}
    QuestLanternDB = nil
    WorldMapFrame = NewWorldMap()
    local ns = Game.load({ "Locale.lua", "Points.lua", "MapPins.lua", "Core.lua" })
    Fire("ADDON_LOADED", "QuestLantern")
    Fire("PLAYER_LOGIN")
    return ns, WorldMapFrame
end

local function Refresh(map)
    map.providers[1]:RefreshAllData()
    return map.pins
end

-- ---------------------------------------------------------------------------
-- Tests

test("chargement : réglages par défaut, branché une fois sur la carte", function()
    local ns, map = Start()
    expectEqual(QuestLanternDB.enabled, true, "affichage allumé")
    expectEqual(#map.providers, 1, "fournisseur de repères")
    Fire("ADDON_LOADED", "Blizzard_WorldMap")
    expectEqual(#map.providers, 1, "pas deux fois")
    expectEqual(ns.attached, true)
end)

test("continent : un repère par quête, avec les icônes du jeu", function()
    local _, map = Start()
    World.questsOn[ELWYNN] = { quest(100, 0.5, 0.5) }
    World.questsOn[WESTFALL] = { quest(101, 0.5, 0.5) }
    World.complete[101] = true
    World.logIndex[100], World.logIndex[101] = 1, 2
    local pins = Refresh(map)
    expectEqual(#pins, 2)
    expectEqual(pins[1].Normal.atlas, "UI-QuestPoi-QuestNumber", "fond")
    expectEqual(pins[1].Icon.atlas, "Quest-In-Progress-Icon-yellow", "en cours")
    expectEqual(pins[2].Icon.atlas, "UI-QuestIcon-TurnIn-Normal", "à rendre")
    expectEqual(pins[1].Count.shown, false, "pas de nombre pour une quête seule")
    expectEqual(pins[1].frameLevel, "PIN_FRAME_LEVEL_ACTIVE_QUEST")
    expectNear(pins[1].x, 0.45, "x sur le continent")
    expectEqual(pins[1].scaling[2], 1, "taille fixe à l'écran")
end)

test("quête suivie : fond et icône de la quête suivie du jeu", function()
    local _, map = Start()
    World.questsOn[ELWYNN] = { quest(100, 0.5, 0.5) }
    World.superTracked = 100
    local pins = Refresh(map)
    expectEqual(pins[1].Normal.atlas, "UI-QuestPoi-QuestNumber-SuperTracked")
    expectEqual(pins[1].Icon.atlas, "Quest-In-Progress-Icon-Brown")
    expectEqual(pins[1].frameLevel, "PIN_FRAME_LEVEL_SUPER_TRACKED_QUEST")
end)

test("icônes qui se chevauchent : une seule, avec le nombre, et l'infobulle les liste", function()
    local _, map = Start()
    World.questsOn[ELWYNN] = { quest(100, 0.5, 0.5), quest(101, 0.6, 0.5) } -- 10 px d'écart
    World.logIndex[100], World.logIndex[101] = 1, 2
    World.titles[100], World.titles[101] = "Les loups", "Le colis"
    World.objectives[1] = { { "Loup tué : 3/8", false }, { "Croc : 2/2", true } }
    World.complete[101] = true
    local pins = Refresh(map)
    expectEqual(#pins, 1)
    expectEqual(pins[1].Count.shown, true)
    expectEqual(pins[1].Count.text, "2")
    pins[1]:OnMouseEnter()
    expectEqual(pins[1].Highlight.shown, true, "survol")
    local lines = GameTooltip.lines
    expectEqual(lines[1], "[Quest-In-Progress-Icon-yellow] Les loups")
    expectEqual(lines[2], "- Loup tué : 3/8", "objectif restant seulement")
    expectEqual(lines[4], "[UI-QuestIcon-TurnIn-Normal] Le colis")
    expectEqual(#lines, 4, "pas d'objectifs pour une quête à rendre")
    pins[1]:OnMouseLeave()
    expectEqual(GameTooltip.shown, false)
end)

test("une seule quête : l'infobulle du jeu, sans icône devant le titre", function()
    local _, map = Start()
    World.questsOn[ELWYNN] = { quest(100, 0.5, 0.5) }
    World.logIndex[100] = 1
    World.titles[100] = "Les loups"
    World.objectives[1] = { { "Loup tué : 3/8", false } }
    Refresh(map)[1]:OnMouseEnter()
    expectEqual(GameTooltip.lines[1], "Les loups")
    expectEqual(GameTooltip.lines[2], "- Loup tué : 3/8")
end)

test("zoom : les icônes se séparent, et rien n'est redessiné sans changement", function()
    local _, map = Start()
    World.questsOn[ELWYNN] = { quest(100, 0.5, 0.5), quest(101, 0.6, 0.5) }
    expectEqual(#Refresh(map), 1, "dézoomé")
    local rebuilds = map.rebuilds
    Refresh(map)
    expectEqual(map.rebuilds, rebuilds, "même affichage, pas redessiné")
    map.scale = 4
    map.providers[1]:OnCanvasScaleChanged()
    map.providers[1]:OnCanvasScaleChanged()
    expectEqual(#timers, 1, "un seul calcul pour plusieurs demandes")
    RunTimers()
    expectEqual(#map.pins, 2, "zoomé")
end)

test("événements du journal : la carte ouverte se met à jour", function()
    local _, map = Start()
    Refresh(map)
    expectEqual(#map.pins, 0)
    World.questsOn[ELWYNN] = { quest(100, 0.5, 0.5) }
    Fire("QUEST_LOG_UPDATE")
    Fire("QUEST_POI_UPDATE")
    RunTimers()
    expectEqual(#map.pins, 1)
    Fire("CVAR_UPDATE", "autreOption")
    expectEqual(#timers, 0, "autre option du jeu : rien")
    World.cvarPOI = false
    Fire("CVAR_UPDATE", "questPOI")
    RunTimers()
    expectEqual(#map.pins, 0, "option « quêtes sur la carte » coupée")
end)

test("clic gauche : la carte de la zone de la quête", function()
    local _, map = Start()
    World.questsOn[WESTFALL] = { quest(100, 0.5, 0.5) }
    local pin = Refresh(map)[1]
    pin:OnMouseClickAction("RightButton")
    expectEqual(map.mapID, EK, "clic droit : laissé à la carte")
    pin:OnMouseClickAction("LeftButton")
    expectEqual(map.mapID, WESTFALL)
    expectEqual(#map.pins, 0, "carte de zone : le jeu montre ses repères")
end)

test("/ql : éteint puis rallume l'affichage", function()
    local _, map = Start()
    World.questsOn[ELWYNN] = { quest(100, 0.5, 0.5) }
    Refresh(map)
    SlashCmdList.QUESTLANTERN("")
    expectEqual(QuestLanternDB.enabled, false)
    expectEqual(#map.pins, 0, "repères retirés")
    expectEqual(printed[1]:find("masquées", 1, true) ~= nil, true, printed[1])
    SlashCmdList.QUESTLANTERN("")
    expectEqual(#map.pins, 1, "repères revenus")
end)
