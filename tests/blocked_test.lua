-- Tests de ce que le jeu refuse aux addons sur la carte (Waypoint.lua,
-- MapPins.lua) : la fenêtre « Quest Lantern a été bloqué » (CopyToClipboard,
-- 26/12/2026) et les refus de SetPassThroughButtons en combat (25/12/2026).
-- Le faux jeu (ui.lua) note chaque écart dans UI.blocked.

dofile(TESTS_ROOT .. "/fixtures.lua")
dofile(TESTS_ROOT .. "/ui.lua")
local ELWYNN, WESTFALL, EK = World.ELWYNN, World.WESTFALL, World.EK

local function expectNotBlocked(what)
    expectEqual(table.concat(UI.blocked, ", "), "", what or "rien de refusé")
end

-- L'addon connecté, la carte d'Elwynn ouverte, un donneur en 42, 66 et un
-- autre en 80, 20.
local function Start()
    local ns, map = UI.start(true)
    World.db.npcs[1] = { name = "Maréchal Dughan", spawns = { [World.AREA_ELWYNN] = { { 42, 66 } } } }
    World.db.npcs[2] = { name = "Garde Thomas", spawns = { [World.AREA_ELWYNN] = { { 80, 20 } } } }
    World.db.quests[100] = { name = "Les loups", questLevel = 8, startedBy = { { 1 } } }
    World.db.quests[101] = { name = "Les ours", questLevel = 8, startedBy = { { 2 } } }
    map.mapID = ELWYNN
    map.WorldMapTrackingPinButton = CreateFrame("Button")
    map.WorldMapTrackingPinButton:RegisterEvent("USER_WAYPOINT_UPDATED")
    UI.runTimers()
    UI.runOnUpdate()
    UI.runTimers()
    return ns, map
end

local function OfferAt(map, x)
    for _, pin in ipairs(UI.pins(map, OFFER_PIN)) do
        if math.abs(pin.x - x) < 1e-6 then
            return pin
        end
    end
    error("pas de « ! » en " .. x)
end

local function Close(map)
    map:SetShown(false)
    UI.runTimers()
end

-- ---------------------------------------------------------------------------
-- Point de destination

test("point de destination : montré tout de suite, posé dans le jeu à la fermeture de la carte", function()
    local _, map = Start()
    OfferAt(map, 0.42):OnClick("LeftButton")
    expectEqual(World.userWaypoint, nil, "rien dans le jeu, carte ouverte")
    local shown = UI.pins(map, WAYPOINT_PIN)
    expectEqual(#shown, 1, "notre repère en attendant")
    expectNear(shown[1].x, 0.42, "x")
    expectNear(shown[1].y, 0.66, "y")
    Close(map)
    expectEqual(World.userWaypoint.uiMapID, ELWYNN)
    expectNear(World.userWaypoint.position.x, 0.42, "x du point du jeu")
    expectEqual(World.trackingUserWaypoint, true, "suivi par la flèche")
    expectEqual(#UI.pins(map, WAYPOINT_PIN), 0, "le jeu montre le sien")
    expectEqual(map.WorldMapTrackingPinButton.events.USER_WAYPOINT_UPDATED, true, "bouton épingle de nouveau prévenu")
    expectNotBlocked()
end)

test("point de destination : un second clic l'enlève, un clic ailleurs le déplace", function()
    local _, map = Start()
    local dughan, thomas = OfferAt(map, 0.42), OfferAt(map, 0.8)
    dughan:OnClick("LeftButton")
    dughan:OnMouseEnter()
    expectEqual(GameTooltip.lines[#GameTooltip.lines], "Clic : enlever le point de destination")
    dughan:OnClick("LeftButton")
    expectEqual(#UI.pins(map, WAYPOINT_PIN), 0, "enlevé")
    dughan:OnMouseEnter()
    expectEqual(GameTooltip.lines[#GameTooltip.lines], "Clic : point de destination")
    dughan:OnClick("LeftButton")
    thomas:OnClick("LeftButton")
    local shown = UI.pins(map, WAYPOINT_PIN)
    expectEqual(#shown, 1, "un seul point")
    expectNear(shown[1].x, 0.8, "déplacé")
    Close(map)
    expectNear(World.userWaypoint.position.x, 0.8, "le dernier choisi")
    expectNotBlocked()
end)

test("point de destination : sur le continent aussi en attendant, pas sur la zone voisine", function()
    local _, map = Start()
    OfferAt(map, 0.42):OnClick("LeftButton")
    map:SetMapID(EK)
    local shown = UI.pins(map, WAYPOINT_PIN)
    expectEqual(#shown, 1, "continent")
    expectNear(shown[1].x, 0.4 + 0.42 * 0.1, "x sur le continent")
    map:SetMapID(WESTFALL)
    expectEqual(#UI.pins(map, WAYPOINT_PIN), 0, "zone voisine")
    map:SetMapID(ELWYNN)
    expectEqual(#UI.pins(map, WAYPOINT_PIN), 1, "retour")
end)

test("point de destination : celui que le joueur pose ensuite lui-même l'emporte", function()
    local _, map = Start()
    OfferAt(map, 0.42):OnClick("LeftButton")
    UI.playerWaypoint(ELWYNN, 0.1, 0.1)
    expectEqual(#UI.pins(map, WAYPOINT_PIN), 0, "le nôtre s'efface")
    Close(map)
    expectNear(World.userWaypoint.position.x, 0.1, "le sien reste")
end)

test("point de destination : l'ancien enlevé par le jeu (arrivée), le nouveau attend toujours", function()
    local _, map = Start()
    World.userWaypoint = UiMapPoint.CreateFromCoordinates(ELWYNN, 0.1, 0.1)
    OfferAt(map, 0.42):OnClick("LeftButton")
    C_Map.ClearUserWaypoint()
    Close(map)
    expectNear(World.userWaypoint.position.x, 0.42, "posé à la fermeture")
end)

test("carte refermée puis rouverte dans la foulée (agrandie) : le point attend encore", function()
    local _, map = Start()
    OfferAt(map, 0.42):OnClick("LeftButton")
    map:SetShown(false)
    map:SetShown(true)
    UI.runTimers()
    expectEqual(World.userWaypoint, nil)
    Close(map)
    expectNear(World.userWaypoint.position.x, 0.42)
    expectNotBlocked()
end)

test("Ctrl+clic sur un « ! » : comme un clic, sans passer par le geste du jeu", function()
    local _, map = Start()
    UI.ctrl = true
    OfferAt(map, 0.42):OnClick("LeftButton")
    expectNotBlocked()
    expectEqual(#UI.pins(map, WAYPOINT_PIN), 1)
end)

-- ---------------------------------------------------------------------------
-- Changer de carte

test("en combat, un clic ne change pas de carte : le message du jeu", function()
    local ns, map = Start()
    ns.SetOption("everywhere", true)
    map:SetMapID(EK)
    UI.combat = true
    UI.pins(map, OFFER_PIN)[1]:OnClick("LeftButton")
    expectEqual(map.mapID, EK, "la carte ne bouge pas")
    expectEqual(UI.error, ERR_NOT_IN_COMBAT)
    expectNotBlocked()
    UI.combat = false
    UI.pins(map, OFFER_PIN)[1]:OnClick("LeftButton")
    expectEqual(map.mapID, ELWYNN, "hors combat")
    expectNotBlocked()
end)

test("« Quêtes de donjon… » carte fermée : ouvre la carte et le volet ; en combat, le message", function()
    local ns, map = Start()
    Close(map)
    UI.combat = true
    ns.OpenDungeonPanel()
    expectEqual(map.shown, false)
    expectEqual(UI.error, ERR_NOT_IN_COMBAT)
    UI.combat = false
    ns.OpenDungeonPanel()
    expectEqual(map.shown, true)
    expectEqual(QuestLanternDungeonPanel:IsShown(), true)
    expectNotBlocked()
end)

test("carte ouverte en combat : « Quêtes de donjon… » montre quand même le volet", function()
    local ns = Start()
    UI.combat = true
    ns.OpenDungeonPanel()
    expectEqual(QuestLanternDungeonPanel:IsShown(), true)
    expectEqual(UI.error, nil)
    expectNotBlocked()
end)

test("aucun fichier de l'addon ne change la carte de Blizzard lui-même", function()
    for line in io.lines(SOURCE_ROOT .. "/QuestLantern.toc") do
        local file = line:match("^([%w_]+%.lua)")
        if file then
            local handle = assert(io.open(SOURCE_ROOT .. "/" .. file, "rb"))
            local code = handle:read("*a"):gsub("%-%-[^\n]*", "")
            handle:close()
            for _, call in ipairs({ ":SetMapID%s*%(", "ToggleWorldMap", "ShowUIPanel", "HideUIPanel" }) do
                expectEqual(code:find(call), nil, file .. " : " .. call)
            end
        end
    end
end)

-- ---------------------------------------------------------------------------
-- Clic droit laissé à la carte

test("repères créés en combat : rien d'interdit, le clic droit est réglé à la fin du combat", function()
    local ns, map = Start()
    for _, pin in ipairs(UI.pins(map, OFFER_PIN)) do
        expectEqual(pin.passThrough, "RightButton", "hors combat : tout de suite")
    end
    UI.combat = true
    ns.RefreshAll()
    map.providers[2].signature = nil
    ns.RefreshAll()
    OfferAt(map, 0.42):OnClick("LeftButton")
    local pins = UI.pins(map, OFFER_PIN)
    expectEqual(#pins, 2)
    expectEqual(pins[1].passThrough, nil, "pas encore")
    expectNotBlocked("en combat")
    UI.combat = false
    UI.fire("PLAYER_REGEN_ENABLED")
    for _, pin in ipairs(pins) do
        expectEqual(pin.passThrough, "RightButton", "fin du combat")
    end
    expectEqual(UI.pins(map, WAYPOINT_PIN)[1].passThrough, nil, "sans souris : rien à régler")
    expectNotBlocked("après le combat")
end)
