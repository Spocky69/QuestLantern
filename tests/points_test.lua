-- Tests de Points.lua : relevé, placement et regroupement des quêtes en cours.

dofile(TESTS_ROOT .. "/fixtures.lua")
local WORLD, KALIMDOR, EK = World.WORLD, World.KALIMDOR, World.EK
local ELWYNN, STORMWIND, DUROTAR = World.ELWYNN, World.STORMWIND, World.DUROTAR
local quest = World.quest

local function load()
    World.reset()
    return Game.load({ "Locale.lua", "Points.lua" }).Points
end

local function byQuest(points)
    local found = {}
    for _, point in ipairs(points) do
        found[point.questID] = point
    end
    return found
end

-- ---------------------------------------------------------------------------
-- Cartes concernées

test("cartes : continent et monde oui, zone et inconnue non", function()
    local Points = load()
    expectEqual(Points.IsHandledMap(EK), true, "continent")
    expectEqual(Points.IsHandledMap(WORLD), true, "monde")
    expectEqual(Points.IsHandledMap(ELWYNN), false, "zone : le jeu montre déjà les quêtes")
    expectEqual(Points.IsHandledMap(nil), false, "pas de carte")
    expectEqual(Points.IsHandledMap(9999), false, "carte inconnue")
    expectEqual(#Points.Collect(ELWYNN), 0, "rien sur une zone")
end)

-- ---------------------------------------------------------------------------
-- Placement

test("continent : la position dans la zone est placée sur le continent", function()
    local Points = load()
    World.questsOn[ELWYNN] = { quest(100, 0.5, 0.5) }
    local points = Points.Collect(EK)
    expectEqual(#points, 1, "une quête")
    expectEqual(points[1].questID, 100)
    expectEqual(points[1].zoneID, ELWYNN, "zone de la quête, pour le clic")
    expectNear(points[1].x, 0.45, "x")
    expectNear(points[1].y, 0.75, "y")
end)

test("monde : les rectangles zone → continent → monde sont composés", function()
    local Points = load()
    World.questsOn[ELWYNN] = { quest(100, 0.5, 0.5) }
    World.questsOn[DUROTAR] = { quest(300, 0, 1) }
    local found = byQuest(Points.Collect(WORLD))
    expectNear(found[100].x, 0.55 + 0.45 * 0.4, "x Elwynn")
    expectNear(found[100].y, 0.1 + 0.75 * 0.8, "y Elwynn")
    expectNear(found[300].x, 0.0 + 0.6 * 0.5, "x Durotar")
    expectNear(found[300].y, 0.1 + 0.5 * 0.8, "y Durotar")
end)

test("une quête donnée par deux zones : celle où elle est le plus à l'intérieur", function()
    local Points = load()
    World.questsOn[ELWYNN] = { quest(200, 0.25, 0.02) }
    World.questsOn[STORMWIND] = { quest(200, 0.5, 0.5) }
    local points = Points.Collect(EK)
    expectEqual(#points, 1, "une seule fois")
    expectEqual(points[1].zoneID, STORMWIND)
    expectNear(points[1].x, 0.44, "x")
end)

-- ---------------------------------------------------------------------------
-- Quêtes montrées

test("comme le jeu : ni indicateurs de carte, ni quêtes sans données", function()
    local Points = load()
    World.questsOn[ELWYNN] = { quest(1, 0.5, 0.5, { isMapIndicatorQuest = true }), quest(2, 0.5, 0.5), quest(3, 0.4, 0.4) }
    World.noData[3] = true
    local points = Points.Collect(EK)
    expectEqual(#points, 1)
    expectEqual(points[1].questID, 2)
end)

test("option du jeu « quêtes sur la carte » coupée : rien", function()
    local Points = load()
    World.questsOn[ELWYNN] = { quest(100, 0.5, 0.5) }
    World.cvarPOI = false
    expectEqual(#Points.Collect(EK), 0)
end)

test("continent : la quête suivie que le jeu montre déjà n'est pas doublée", function()
    local Points = load()
    World.questsOn[ELWYNN] = { quest(100, 0.5, 0.5), quest(101, 0.3, 0.3) }
    World.questsOn[EK] = { quest(100, 0.45, 0.75) }
    World.superTracked = 100
    local points = Points.Collect(EK)
    expectEqual(#points, 1, "seule l'autre quête")
    expectEqual(points[1].questID, 101)
end)

test("continent : la quête suivie montrée par sa flèche n'est pas doublée", function()
    local Points = load()
    World.questsOn[DUROTAR] = { quest(100, 0.5, 0.5) }
    World.waypoints["100:" .. KALIMDOR] = { 0.6, 0.4 }
    World.superTracked = 100
    expectEqual(#Points.Collect(KALIMDOR), 0)
end)

test("continent : la quête suivie que le jeu ne montre pas est montrée", function()
    local Points = load()
    World.questsOn[ELWYNN] = { quest(100, 0.5, 0.5) }
    World.superTracked = 100
    local points = Points.Collect(EK)
    expectEqual(#points, 1)
    expectEqual(points[1].superTracked, true)
end)

test("monde : la quête suivie d'abord, puis l'ordre du journal", function()
    local Points = load()
    World.questsOn[ELWYNN] = { quest(10, 0.5, 0.5), quest(11, 0.2, 0.2) }
    World.questsOn[DUROTAR] = { quest(12, 0.5, 0.5) }
    World.questsOn[EK] = { quest(12, 0.1, 0.1) } -- ignoré : le monde n'a pas de quête suivie native
    World.logIndex[10], World.logIndex[11], World.logIndex[12] = 3, 1, 2
    World.superTracked = 12
    World.complete[11] = true
    local points = Points.Collect(WORLD)
    expectEqual(#points, 3)
    expectEqual(points[1].questID, 12, "suivie")
    expectEqual(points[1].superTracked, true)
    expectEqual(points[2].questID, 11, "journal 1")
    expectEqual(points[2].complete, true, "à rendre")
    expectEqual(points[3].questID, 10, "journal 3")
    expectEqual(points[3].complete, false)
end)

-- ---------------------------------------------------------------------------
-- Regroupement

test("regroupement : les icônes qui se chevauchent n'en font qu'une", function()
    local Points = load()
    local points = {
        { questID = 1, x = 0.50, y = 0.50 },
        { questID = 2, x = 0.51, y = 0.505 }, -- 10 px et 5 px sur une carte de 1000 x 1000
        { questID = 3, x = 0.60, y = 0.50 }, -- 100 px
    }
    local groups = Points.Cluster(points, 1000, 1000, 16)
    expectEqual(#groups, 2)
    expectEqual(#groups[1].quests, 2, "1 et 2 ensemble")
    expectEqual(groups[1].quests[1].questID, 1, "la première garde l'icône")
    expectNear(groups[1].x, 0.50, "à la place de la première")
    expectEqual(groups[2].quests[1].questID, 3)
end)

test("regroupement : en zoomant, les icônes se séparent", function()
    local Points = load()
    local points = { { questID = 1, x = 0.50, y = 0.50 }, { questID = 2, x = 0.51, y = 0.50 } }
    expectEqual(#Points.Cluster(points, 1000, 1000, 16), 1, "carte de 1000 px")
    expectEqual(#Points.Cluster(points, 3000, 3000, 16), 2, "carte zoomée à 3000 px")
end)

test("empreinte : change avec l'état d'une quête, pas sans", function()
    local Points = load()
    local function groups(isComplete)
        return Points.Cluster({ { questID = 1, x = 0.5, y = 0.5, complete = isComplete } }, 1000, 1000, 16)
    end
    expectEqual(Points.Signature(EK, groups(false)), Points.Signature(EK, groups(false)), "même état")
    expectEqual(Points.Signature(EK, groups(false)) == Points.Signature(EK, groups(true)), false, "quête finie")
    expectEqual(Points.Signature(EK, groups(false)) == Points.Signature(WORLD, groups(false)), false, "autre carte")
end)
