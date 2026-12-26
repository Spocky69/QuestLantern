-- Menu.lua : le bouton rond de l'addon sur la carte du monde, son menu, et la
-- commande /ql. Les mêmes réglages sont dans Options > AddOns (Settings.lua).
--
-- Le bouton se range sous les boutons du coin haut-droit de la carte
-- (filtres, épingle : Blizzard_WorldMap.lua, AddOverlayFrames), avec l'aspect
-- des boutons ronds du jeu. C'est un cadre à nous : aucun cadre ni menu de
-- Blizzard n'est modifié.
local _, ns = ...

local Data, T = ns.Data, ns.T

local format = string.format

local DUNGEON_MENU_HEIGHT = 480 -- au-delà, le sous-menu des donjons défile

-- ---------------------------------------------------------------------------
-- Réglages

local function OnIndexReady()
    ns.RefreshAll()
end

function ns.SetOption(key, value)
    ns.db[key] = value
    if key == "available" and value then
        Data.BuildIndex(OnIndexReady)
    end
    ns.NotifySetting(key)
    ns.ForgetItemLines()
    ns.RefreshAll()
end

local function Toggle(key)
    return function()
        ns.SetOption(key, not ns.db[key])
    end
end

local function Tooltip(text)
    return function(tooltip, description)
        GameTooltip_SetTitle(tooltip, MenuUtil.GetElementText(description))
        GameTooltip_AddNormalLine(tooltip, text)
    end
end

-- Ce que chaque source de donjons a trouvé (/ql info, volet vide).
function ns.DungeonSources()
    local stats = Data.dungeonStats or {}
    return format(T("Donjons %d, raids %d. Trouvés par la recherche de groupe %d, les entrées %d, les cartes %d, les instances %d, les champs de bataille %d, les quêtes de raid %d.",
        "Dungeons %d, raids %d. Found by the group finder %d, entrances %d, maps %d, instances %d, battlegrounds %d, raid quests %d."),
        #Data.Dungeons("dungeon"), #Data.Dungeons("raid"), stats.groupfinder or 0, stats.entrances or 0,
        stats.maps or 0, stats.areas or 0, stats.battlegrounds or 0, stats.raids or 0)
end

-- ---------------------------------------------------------------------------
-- Menu

-- « Quêtes de donjon… » : la liste des donjons et de leurs quêtes, dans le volet à
-- droite de la carte (DungeonPanel.lua).
local function AddDungeons(root, hasData)
    local button = root:CreateButton(T("Quêtes de donjon…", "Dungeon quests…"), function()
        ns.OpenDungeonPanel()
    end)
    button:SetTooltip(Tooltip(T(
        "La liste des donjons et de leurs quêtes : faites ou non, et celles à montrer sur la carte.",
        "The list of dungeons and their quests: done or not, and which to show on the map.")))
    button:SetEnabled(hasData)
end

function ns.MenuGenerator(_, root)
    root:CreateTitle("Quest Lantern")

    root:CreateCheckbox(T("Quêtes en cours", "Current quests"), function()
        return ns.db.enabled
    end, Toggle("enabled")):SetTooltip(Tooltip(T(
        "Sur les cartes des continents et du monde.",
        "On the continent and world maps.")))

    local hasData = Data.Lib() ~= nil
    local available = root:CreateCheckbox(
        hasData and T("Quêtes disponibles", "Available quests")
            or T("Quêtes disponibles (QuestieDB incompatible)", "Available quests (incompatible QuestieDB)"),
        function()
            return hasData and ns.db.available
        end, Toggle("available"))
    available:SetTooltip(Tooltip(hasData
        and T("Les quêtes que tu peux prendre, sur la carte de la zone.",
            "Quests you can pick up, on the zone map.")
        or T("Mets à jour QuestieDB et Quest Lantern : leurs versions ne vont pas ensemble.",
            "Update QuestieDB and Quest Lantern: their versions do not work together.")))
    available:SetEnabled(hasData)

    local zoneOptions = hasData and ns.db.available
    local everywhere = root:CreateCheckbox(T("Quêtes disponibles sur toutes les cartes", "Available quests on all maps"), function()
        return zoneOptions and ns.db.everywhere
    end, Toggle("everywhere"))
    everywhere:SetTooltip(Tooltip(T(
        "Aussi sur les cartes des continents et du monde.",
        "On the continent and world maps too.")))
    everywhere:SetEnabled(zoneOptions)

    -- Partout, coché = montré. exploredOnly, hideCloth et hidePvP disent
    -- l'inverse : leur case est cochée quand le réglage est coupé.
    local low = root:CreateCheckbox(T("Quêtes bas niveau", "Low-level quests"), function()
        return hasData and ns.db.trivial
    end, Toggle("trivial"))
    low:SetTooltip(Tooltip(T(
        "Les quêtes grises, trop basses pour rapporter de l'expérience.",
        "Gray quests, too low to give experience.")))
    low:SetEnabled(hasData)

    local high = root:CreateCheckbox(T("Quêtes haut niveau", "High-level quests"), function()
        return hasData and ns.db.high
    end, Toggle("high"))
    high:SetTooltip(Tooltip(T(
        "Les quêtes que tu pourras prendre quand tu auras le niveau requis, avec un « ! » rouge.",
        "Quests you can pick up once you reach the required level, with a red \"!\".")))
    high:SetEnabled(hasData)

    local cloth = root:CreateCheckbox(T("Quêtes de dons d'étoffe", "Cloth donation quests"), function()
        return hasData and not ns.db.hideCloth
    end, Toggle("hideCloth"))
    cloth:SetTooltip(Tooltip(T(
        "Les quêtes qui demandent de l'étoffe (laine, soie, tisse-mage…) contre de la réputation.",
        "Quests asking for cloth (wool, silk, mageweave…) for reputation.")))
    cloth:SetEnabled(hasData)

    local pvp = root:CreateCheckbox(T("Quêtes JcJ", "PvP quests"), function()
        return hasData and not ns.db.hidePvP
    end, Toggle("hidePvP"))
    pvp:SetTooltip(Tooltip(T(
        "Les quêtes des champs de bataille et des arènes.",
        "Battleground and arena quests.")))
    pvp:SetEnabled(hasData)

    local fog = root:CreateCheckbox(T("Quêtes en zones non découvertes", "Quests in undiscovered areas"), function()
        return zoneOptions and not ns.db.exploredOnly
    end, Toggle("exploredOnly"))
    fog:SetTooltip(Tooltip(T(
        "Les quêtes disponibles là où la carte est encore cachée. Les villes sont toujours montrées.",
        "Available quests where the map is still hidden. Cities are always shown.")))
    fog:SetEnabled(zoneOptions)

    AddDungeons(root, hasData)

    -- À part : la seule case qui ne parle pas de la carte.
    root:CreateDivider()
    local items = root:CreateCheckbox(T("Quêtes dans l'infobulle des objets", "Quests in item tooltips"), function()
        return hasData and ns.db.itemQuests
    end, Toggle("itemQuests"))
    items:SetTooltip(Tooltip(T(
        "À quelle quête sert un objet de quête, où tu en es, et s'il ne sert plus à aucune.",
        "Which quest a quest item is for, your progress, and whether no quest needs it anymore.")))
    items:SetEnabled(hasData)

    root:CreateDivider()
    root:CreateButton(T("Options…", "Options…"), function()
        ns.OpenSettings()
    end)
end

function ns.OpenMenu(owner)
    MenuUtil.CreateContextMenu(owner or UIParent, ns.MenuGenerator)
end

-- ---------------------------------------------------------------------------
-- Bouton de la carte

local BUTTON_SIZE, BUTTON_GAP = 32, 32
local RING_X, RING_Y = 17, -16 -- centre de l'anneau

function ns.CreateMapButton()
    if ns.button or not WorldMapFrame then
        return ns.button
    end
    local button = CreateFrame("Button", "QuestLanternMapButton", WorldMapFrame)
    button:SetFrameStrata("HIGH")
    button:SetSize(BUTTON_SIZE, BUTTON_SIZE)

    -- Sous les boutons du coin haut-droit que le jeu a mis sur la carte.
    local offset = -2
    if WorldMapFrame.WorldMapTrackingOptionsButton then
        offset = offset - BUTTON_GAP
    end
    if WorldMapFrame.WorldMapTrackingPinButton then
        offset = offset - BUTTON_GAP
    end
    button:SetPoint("TOPRIGHT", WorldMapFrame:GetCanvasContainer(), "TOPRIGHT", -4, offset)

    -- Bouton rond du jeu : fond, icône, cerclage, lueur au survol. Le centre
    -- de l'anneau n'est pas celui du bouton : 17, -16 depuis son coin, comme
    -- les boutons de la carte du jeu (Blizzard_WorldMapTemplates.xml).
    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    background:SetSize(25, 25)
    background:SetPoint("CENTER", button, "TOPLEFT", RING_X, RING_Y)
    -- La lanterne entière dans l'anneau ; coupée en rond, son cadre doré et
    -- ses coins ne dépassent pas.
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\AddOns\\QuestLantern\\Icon")
    icon:SetSize(24, 24)
    icon:SetPoint("CENTER", button, "TOPLEFT", RING_X, RING_Y)
    local mask = button:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetSize(21, 21)
    mask:SetPoint("CENTER", icon, "CENTER")
    icon:AddMaskTexture(mask)
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(54, 54)
    border:SetPoint("TOPLEFT")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")

    button:SetScript("OnClick", function(self)
        ns.OpenMenu(self)
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Quest Lantern")
        GameTooltip:AddLine(T("Clic : ce que montre la carte", "Click: what the map shows"), 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    ns.button = button
    return button
end

-- ---------------------------------------------------------------------------
-- Commande /ql : le menu ; /ql info : l'état de l'addon, pour un rapport.

local function Info()
    local lib = Data.Lib()
    local lines = { ns.TITLE }
    lines[#lines + 1] = "QuestieDB : " .. (lib and T("trouvée", "found") or (T("inutilisable", "unusable") .. " (" .. tostring(Data.problem) .. ")"))
    if Data.index then
        local zones = 0
        for _ in pairs(Data.index) do
            zones = zones + 1
        end
        lines[#lines + 1] = T("Donneurs de quêtes rangés dans %d zones.", "Quest givers indexed in %d zones."):format(zones)
        lines[#lines + 1] = ns.DungeonSources()
    elseif Data.build then
        lines[#lines + 1] = T("Lecture de la base : %d / %d quêtes.", "Reading the database: %d / %d quests."):format(Data.build.position - 1, #Data.build.ids)
    end
    local mapID = WorldMapFrame and WorldMapFrame:GetMapID()
    if mapID and Data.index and Data.IsOfferMap(mapID) then
        lines[#lines + 1] = T("Carte %d : %d zone(s) de la base, %d quête(s) disponible(s).",
            "Map %d: %d database zone(s), %d available quest(s)."):format(
            mapID, #Data.AreasForMap(mapID), #Data.OffersOnMap(mapID, ns.OfferOptions()))
    end
    for _, line in ipairs(lines) do
        print(line)
    end
end

SLASH_QUESTLANTERN1 = "/ql"
SLASH_QUESTLANTERN2 = "/questlantern"
SlashCmdList.QUESTLANTERN = function(message)
    if (message or ""):lower():match("^%s*info%s*$") then
        Info()
    else
        ns.OpenMenu()
    end
end
