-- DungeonPanel.lua : le volet des quêtes de donjon, accroché à droite de la
-- carte du monde, et son bouton dans la barre de titre de la carte.
--
-- Même famille que le volet de Forever Auction : un cadre du jeu
-- (BasicFrameTemplateWithInset) posé contre la carte, à sa droite (à droite
-- du volet de Forever Auction s'il est ouvert ; à gauche de la carte si
-- l'écran manque de place ; dedans quand elle prend l'écran), à son échelle.
-- On le déplace par sa barre de titre : sa place est gardée par rapport à la
-- carte ; Maj+clic sur le bouton le remet contre elle. Le bouton, le
-- tourbillon des donjons, est dans la barre de titre de la carte, à gauche
-- de l'icône de Forever Auction (à gauche du bouton agrandir sinon).
--
-- En bas, deux onglets du jeu : Donjons et Raids (les champs de bataille,
-- arènes et autres instances ne sont pas listés). En haut, la case « Donjon
-- bas niveau » : décochée, les donjons gris pour le personnage sont cachés.
--
-- L'aspect est celui du journal de quêtes de la carte (QuestMapFrame.xml) :
-- son fond, ses en-têtes « + » / « − », sa petite case carrée à coche jaune
-- et la lueur jaune de ses lignes au survol. Pour chaque donjon : la case
-- (aucune, certaines (coche grise) ou toutes ses suites choisies), son nom sur
-- une ligne dans la couleur de difficulté (nom entier en infobulle s'il est
-- coupé), puis en colonnes ses niveaux et « suites finies / suites ».
-- Dessous, une ligne par suite de quêtes : l'état de l'étape en cours, son
-- nom (celle où on en est, ou qu'on doit prendre) et « (étape / étapes) » en
-- gris, et sa case à droite (la montrer sur la carte) ; pas de case pour une
-- suite finie. Des suites qui partagent leur début n'ont qu'une ligne tant
-- que ce début n'est pas fait ; la quête partagée validée, les suivantes
-- apparaissent chacune sur sa ligne. L'infobulle liste les étapes jusqu'à la
-- fin, le donneur de l'étape en cours et, si elle est bloquée, pourquoi.
local _, ns = ...

local Data, T = ns.Data, ns.T

local ipairs, format, max = ipairs, string.format, math.max

local Panel = { expanded = {} }
ns.DungeonPanel = Panel

local WIDTH, MIN_HEIGHT, GAP, INSIDE_TOP = 400, 500, 2, 28 -- 400 : la largeur du volet de Forever Auction
local HEADER_HEIGHT, HEADER_GAP, ROW_HEIGHT, ROW_GAP = 22, 3, 18, 2
local LIST_TOP = -54 -- sous la barre de titre et la case « Donjon bas niveau »
local STEP_COLOR = "|cff9d9d9d" -- « (2/3) » en gris
local BUTTON_SIZE, BUTTON_GAP = 20, 2
local REFRESH_DELAY = 0.3
local FOREVER_AUCTION_DOCK = "ForeverAuctionDock_worldmap"

local TABS = {
    { category = "dungeon", label = DUNGEONS or T("Donjons", "Dungeons") },
    { category = "raid", label = RAIDS or T("Raids", "Raids") },
}

-- Icône de l'état d'une quête : les icônes du jeu.
local STATUS_ICONS = {
    done = { texture = "Interface\\RaidFrame\\ReadyCheck-Ready" },
    -- Dans le journal : « ? » à rendre, « … » en cours, sur la pastille ronde
    -- du journal (le bouton de quête du jeu : POIButton).
    complete = { atlas = "UI-QuestIcon-TurnIn-Normal", disc = true },
    active = { atlas = "Quest-In-Progress-Icon-yellow", disc = true },
    available = { atlas = "QuestNormal" },
    -- Bas niveau : « ! » gris, comme sur la carte (Offers.lua).
    trivial = { atlas = "QuestNormal", alpha = 0.8, grey = true },
    -- Pas encore le niveau : on sait où la prendre, elle viendra. « ! »
    -- rouge : le gris veut dire bas niveau.
    soon = { atlas = "QuestNormal", tint = ns.HIGH_TINT },
    -- Une quête à faire avant, ou une autre condition : le cadenas du jeu.
    locked = { atlas = "QuestSharing-QuestLog-Padlock" },
}

-- L'icône d'un état : « bientôt » pour une quête bloquée par le niveau
-- seulement, le cadenas pour les autres blocages.
local function IconKey(status, reason)
    if status == "locked" and (reason == "level") then
        return "soon"
    end
    return status
end

local STATUS_TEXT = {
    done = { T("Faite", "Done"), 0.1, 1, 0.1 },
    complete = { T("Dans le journal, à rendre", "In the quest log, ready to turn in"), 1, 0.82, 0 },
    active = { T("Dans le journal", "In the quest log"), 1, 0.82, 0 },
    available = { T("À prendre", "Ready to pick up"), 1, 1, 1 },
    trivial = { T("À prendre, bas niveau", "Ready to pick up, low level"), 0.6, 0.6, 0.6 },
}

-- ---------------------------------------------------------------------------
-- Suites de quêtes

-- L'étape en cours d'une suite : la première qui n'est pas faite (la
-- dernière si tout est fait), son numéro et son état.
local function Progress(chain, Status)
    for index, questID in ipairs(chain) do
        local status, reason, value = Status(questID)
        if status ~= "done" then
            return index, questID, status, reason, value
        end
    end
    return #chain, chain[#chain], "done"
end

-- Une suite se choisit tant qu'elle n'est pas finie : ses étapes à venir
-- sont montrées sur la carte quand elles se prennent.
local function Finished(chain, Status)
    local _, _, status = Progress(chain, Status)
    return status == "done"
end

-- Une suite est choisie si une de ses étapes pas encore faites l'est : une
-- étape faite, partagée avec une autre suite, ne compte plus.
local function ChainSelected(chain, Status)
    for _, questID in ipairs(chain) do
        if ns.char.quests[questID] and (not Status or Status(questID) ~= "done") then
            return true
        end
    end
    return false
end

function ns.SetChainSelected(chain, selected, Status)
    for _, questID in ipairs(chain) do
        local status = Status(questID)
        if selected and status ~= "done" and status ~= "active" and status ~= "complete" then
            ns.char.quests[questID] = true
        elseif not selected then
            ns.char.quests[questID] = nil
        end
    end
end

-- Les suites d'un groupe (Data : Chains), chacune de bout en bout : le début
-- commun, puis sa branche.
local function GroupPaths(group)
    local paths = {}
    for _, branch in ipairs(group.branches) do
        local path = {}
        for _, questID in ipairs(group.prefix) do
            path[#path + 1] = questID
        end
        for _, questID in ipairs(branch) do
            path[#path + 1] = questID
        end
        paths[#paths + 1] = path
    end
    return paths
end

local function DungeonPaths(dungeon)
    local paths = {}
    for _, group in ipairs(dungeon.chains) do
        for _, path in ipairs(GroupPaths(group)) do
            paths[#paths + 1] = path
        end
    end
    return paths
end

-- Les lignes d'un groupe : une par étape à prendre, sans hiérarchie (demande
-- du 21/12). Des suites qui en sont à la même quête (leur début commun pas
-- fait) font une seule ligne ; la quête partagée validée, les suivantes
-- apparaissent chacune sur sa ligne. Le compteur va jusqu'au bout de la plus
-- longue.
local function GroupLines(group, Status)
    local lines, byCurrent = {}, {}
    for _, path in ipairs(GroupPaths(group)) do
        local step, current, status, reason = Progress(path, Status)
        local line = byCurrent[current]
        if line then
            line.paths[#line.paths + 1] = path
            line.total = max(line.total, #path)
        else
            line = { paths = { path }, step = step, current = current, status = status, reason = reason, total = #path }
            byCurrent[current] = line
            lines[#lines + 1] = line
        end
    end
    return lines
end
Panel.GroupLines = GroupLines

local function RowSelected(paths, Status)
    for _, path in ipairs(paths) do
        if ChainSelected(path, Status) then
            return true
        end
    end
    return false
end

-- Choisit ou retire une quête (pour la carte), puis redessine.
function ns.SetQuestSelected(questID, selected)
    ns.char.quests[questID] = selected or nil
    if selected then
        Data.BuildIndex(ns.RefreshAll)
    end
    ns.RefreshAll()
    Panel.Refresh()
end

-- Choisit ou retire des suites, puis redessine la carte et le volet.
local function Select(chains, selected)
    local Status = Panel.Status or Data.StatusReader()
    for _, chain in ipairs(chains) do
        if not Finished(chain, Status) then
            ns.SetChainSelected(chain, selected, Status)
        end
    end
    if selected then
        Data.BuildIndex(ns.RefreshAll)
    end
    ns.RefreshAll()
    Panel.Refresh()
end
Panel.Select = Select

-- Case d'une ligne : toutes ses suites.
function Panel.ToggleRow(row)
    local Status = Panel.Status or Data.StatusReader()
    local paths = row.paths or { row.chain }
    Select(paths, not RowSelected(paths, Status))
end

-- ---------------------------------------------------------------------------
-- Textes

local function QuestTitle(questID)
    local level = Data.QuestLevel(questID)
    local name = Data.QuestName(questID)
    return level and level > 0 and format("[%d] %s", level, name) or name
end

-- Petit tourbillon après le nom d'une quête qui se fait dans un donjon
-- (demande du 21/12) ; rien pour une quête à faire avant, hors du donjon.
local function DungeonMark(questID)
    local dungeon = Data.dungeonOf and Data.dungeonOf[questID]
    if not dungeon then
        return ""
    end
    return " " .. CreateAtlasMarkup(dungeon.atlas or "Dungeon", 14, 14)
end
Panel.QuestTitle, Panel.DungeonMark = QuestTitle, DungeonMark

-- Le titre d'une ligne : l'étape où on en est, ou qu'on doit prendre
-- (demande du 21/12 : toujours son nom), puis « (étape / étapes) ».
local function ChainTitle(step, total, current)
    local title = QuestTitle(current) .. DungeonMark(current)
    if total > 1 then
        title = format("%s %s(%d/%d)|r", title, STEP_COLOR, step, total)
    end
    return title
end

-- Pourquoi une quête n'est pas encore à prendre (Available.Check).
local function Reason(reason, value)
    if reason == "level" then
        return format(T("Niveau %d requis", "Requires level %d"), value)
    elseif (reason == "prequest" or reason == "starting") and value then
        return format(T("D'abord : %s", "First: %s"), Data.QuestName(value))
    elseif reason == "parent" and value then
        return format(T("Avec la quête en cours : %s", "With the quest in progress: %s"), Data.QuestName(value))
    elseif reason == "skill" then
        return T("Métier requis", "Requires a profession")
    elseif reason == "reputation" then
        return T("Réputation requise", "Requires reputation")
    elseif reason == "maxLevel" then
        return T("Niveau trop élevé", "Level too high")
    end
    return T("Pas disponible pour l'instant", "Not available for now")
end

local function TitleColor(status, level)
    if status == "done" or status == "trivial" then
        return 0.5, 0.5, 0.5
    end
    local color = GetQuestDifficultyColor and level and level > 0 and GetQuestDifficultyColor(level) or NORMAL_FONT_COLOR
    return color.r, color.g, color.b
end

local GREY_TINT = { 140, 140, 140 }

local function StatusMarkup(status, reason)
    local icon = STATUS_ICONS[IconKey(status, reason)] or STATUS_ICONS.locked
    -- Le texte ne sait que teinter : un gris y est un « ! » assombri.
    local tint = icon.tint or (icon.grey and GREY_TINT)
    if icon.atlas and tint then
        return CreateAtlasMarkup(icon.atlas, 14, 14, 0, 0, tint[1], tint[2], tint[3])
    elseif icon.atlas then
        return CreateAtlasMarkup(icon.atlas, 14, 14)
    end
    return "|T" .. icon.texture .. ":14:14|t"
end
Panel.TitleColor, Panel.StatusMarkup = TitleColor, StatusMarkup

local DISC_ATLAS = "UI-QuestPoi-QuestNumber" -- pastille des quêtes du journal

local NO_TINT = { 255, 255, 255 } -- les lignes resservent : remettre la couleur

local function SetStatusIcon(texture, status, reason, disc)
    local icon = STATUS_ICONS[IconKey(status, reason)] or STATUS_ICONS.locked
    if disc then
        disc:SetShown(icon.disc == true)
    end
    if icon.atlas and icon.disc then
        texture:SetAtlas(icon.atlas, true) -- à sa taille, sur la pastille, comme le jeu
    elseif icon.atlas then
        texture:SetAtlas(icon.atlas)
        texture:SetSize(16, 16)
    else
        texture:SetTexture(icon.texture)
        texture:SetSize(16, 16)
    end
    texture:SetAlpha(icon.alpha or 1)
    texture:SetDesaturated(icon.grey == true)
    local tint = icon.tint or NO_TINT
    texture:SetVertexColor(tint[1] / 255, tint[2] / 255, tint[3] / 255)
end

-- L'infobulle d'une ligne : ses étapes jusqu'à la fin, puis le donneur de
-- l'étape en cours et son état (ou la raison d'un blocage). Plusieurs suites
-- sur la ligne : leurs étapes communes, puis « Puis : » et la suite de
-- chacune.
function Panel.ChainTooltip(row)
    local paths, Status = row.paths or { row.chain }, Panel.Status
    local chain = paths[1]
    local step, current, status, reason, value = Progress(chain, Status)
    local common = #chain
    for _, path in ipairs(paths) do
        local same = 0
        while same < common and path[same + 1] == chain[same + 1] do
            same = same + 1
        end
        common = same
    end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetText(QuestTitle(current) .. DungeonMark(current), TitleColor(status, Data.QuestLevel(current)))
    if #chain > 1 or #paths > 1 then
        for index = 1, common do
            local questID = chain[index]
            local stepStatus, stepReason = Status(questID)
            local r, g, b = 0.8, 0.8, 0.8
            if index == step and status ~= "done" then
                r, g, b = 1, 1, 1
            end
            GameTooltip:AddLine(format("%s %d. %s%s", StatusMarkup(stepStatus, stepReason), index, QuestTitle(questID), DungeonMark(questID)), r, g, b)
        end
        if #paths > 1 then
            GameTooltip:AddLine(T("Puis :", "Then:"), 1, 0.82, 0)
            for _, path in ipairs(paths) do
                local nextID, rest = path[common + 1], #path - common
                if nextID then
                    local nextStatus, nextReason = Status(nextID)
                    local more = rest > 1 and format(" %s" .. T("(%d étapes)", "(%d steps)") .. "|r", STEP_COLOR, rest) or ""
                    GameTooltip:AddLine(format("%s %s%s%s", StatusMarkup(nextStatus, nextReason), QuestTitle(nextID), DungeonMark(nextID), more), 0.8, 0.8, 0.8)
                end
            end
        end
        GameTooltip:AddLine(" ")
    end
    local giver, place, inside = Data.Giver(current)
    if giver and status ~= "done" then
        local where = inside and T("dans l'instance", "inside the instance") or place
        GameTooltip:AddLine(where and format("%s — %s", giver, where) or giver, 1, 1, 1)
    end
    local text = STATUS_TEXT[status]
    if text then
        GameTooltip:AddLine(text[1], text[2], text[3], text[4])
    else
        GameTooltip:AddLine(Reason(reason, value), 1, 0.3, 0.3)
    end
    GameTooltip:AddLine(T("Clic : voir sur la carte", "Click: see it on the map"), 0.5, 0.5, 0.5)
    if status ~= "done" then
        GameTooltip:AddLine(T("Case : la montrer sur la carte", "Box: show it on the map"), 0.5, 0.5, 0.5)
    end
    GameTooltip:Show()
end

-- Ouvre la carte sur la région du donneur de l'étape en cours d'une suite,
-- et fait briller sa position quelques secondes.
function Panel.ShowOnMap(chain)
    local _, current = Progress(chain, Panel.Status or Data.StatusReader())
    local mapID, x, y = Data.Locate(current)
    if not mapID then
        if UIErrorsFrame then
            UIErrorsFrame:AddMessage(T("Lieu du donneur inconnu (dans l'instance ?)", "Giver location unknown (inside the instance?)"), 1, 0.1, 0.1)
        end
        return
    end
    if not WorldMapFrame:IsShown() and ToggleWorldMap then
        ToggleWorldMap()
    end
    WorldMapFrame:SetMapID(mapID)
    ns.Ping(mapID, x, y)
end

-- ---------------------------------------------------------------------------
-- Lignes

-- La petite case carrée du journal de quêtes (QuestLogTrackCheckboxTemplate),
-- avec sa coche jaune ; coche grise quand seule une partie est choisie.
local function NewTickBox(parent)
    local box = CreateFrame("Button", nil, parent)
    box:SetSize(14, 14)
    box:SetHitRectInsets(-6, -6, -6, -6)
    box.Square = box:CreateTexture(nil, "BACKGROUND")
    box.Square:SetAtlas("questlog-icon-ticksquare", true)
    box.Square:SetPoint("CENTER")
    box.CheckMark = box:CreateTexture(nil, "ARTWORK")
    box.CheckMark:SetAtlas("questlog-icon-checkmark-yellow", true)
    box.CheckMark:SetPoint("CENTER", 1, 1)
    local highlight = box:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAtlas("questlog-icon-ticksquare", true)
    highlight:SetPoint("CENTER")
    highlight:SetBlendMode("ADD")
    highlight:SetAlpha(0.4)
    function box:SetState(checked, partial)
        self.checked, self.partial = checked and true or false, partial and true or false
        self.CheckMark:SetShown(self.checked)
        self.CheckMark:SetDesaturated(self.partial)
        self.CheckMark:SetAlpha(self.partial and 0.6 or 1)
    end
    function box:SetUsable(usable)
        self.enabled = usable and true or false
        self:EnableMouse(self.enabled)
        self:SetAlpha(self.enabled and 1 or 0.35)
    end
    return box
end

-- Le niveau d'un donjon pour sa couleur et la case « Donjon bas niveau » :
-- celui du milieu de sa fourchette.
local function DungeonLevel(dungeon)
    return math.floor(((dungeon.minLevel or 0) + (dungeon.maxLevel or 0)) / 2)
end

-- Couleur de difficulté d'un donjon, comme celle d'une quête de son niveau.
local function DungeonColor(dungeon)
    local level = DungeonLevel(dungeon)
    local color = GetQuestDifficultyColor and level > 0 and GetQuestDifficultyColor(level) or HIGHLIGHT_FONT_COLOR
    return color.r, color.g, color.b
end

-- Donjon trop bas : gris, avec la règle du jeu pour une quête grise
-- (GetQuestDifficultyColor : plus de GetQuestGreenRange niveaux sous le
-- personnage). Même niveau que la couleur : ce qui est gris est caché.
function Panel.IsLow(dungeon)
    local level = DungeonLevel(dungeon)
    local greenRange = GetQuestGreenRange and GetQuestGreenRange("player") or 5
    return level > 0 and UnitLevel("player") - level > greenRange
end

local function NewHeaderRow(content)
    local header = CreateFrame("Button", nil, content, "ListHeaderVisualTemplate, ListHeaderCodeTemplate")
    header:SetHeight(HEADER_HEIGHT)
    header.Check = NewTickBox(header)
    header.Check:SetPoint("LEFT", 12, 0)
    header.Progress = header:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    header.Progress:SetWidth(34)
    header.Progress:SetJustifyH("RIGHT")
    header.Progress:SetPoint("RIGHT", header.CollapseButton, "LEFT", -4, 0)
    header.Levels = header:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    header.Levels:SetWidth(44)
    header.Levels:SetJustifyH("RIGHT")
    header.Levels:SetPoint("RIGHT", header.Progress, "LEFT", -6, 0)
    -- Le nom sur une ligne : coupé « … » s'il est trop long, entier en
    -- infobulle (ListHeaderMixin le fait pour un titre coupé).
    header.ButtonText:ClearAllPoints()
    header.ButtonText:SetPoint("LEFT", header.Check, "RIGHT", 8, 0)
    header.ButtonText:SetPoint("RIGHT", header.Levels, "LEFT", -6, 0)
    header.ButtonText:SetWordWrap(false)
    header:SetClickHandler(function(self)
        if #self.dungeon.chains == 0 then
            return -- aucune quête : rien à déplier
        end
        Panel.expanded[self.dungeon.key] = not Panel.expanded[self.dungeon.key]
        Panel.Refresh()
    end)
    header.Check:SetScript("OnClick", function(self)
        local row = self:GetParent()
        Select(DungeonPaths(row.dungeon), not row.allSelected)
    end)
    return header
end

local function NewChainRow(content)
    local row = CreateFrame("Button", nil, content)
    row:SetHeight(ROW_HEIGHT)
    row.Disc = row:CreateTexture(nil, "ARTWORK", nil, 1)
    row.Disc:SetAtlas(DISC_ATLAS)
    row.Disc:SetSize(20, 20)
    row.Disc:SetPoint("LEFT", 22, 0)
    row.Status = row:CreateTexture(nil, "ARTWORK", nil, 2)
    row.Status:SetSize(16, 16)
    row.Status:SetPoint("CENTER", row.Disc, "CENTER")
    row.Check = NewTickBox(row)
    row.Check:SetPoint("RIGHT", -14, 0)
    row.Text = row:CreateFontString(nil, "ARTWORK", "GameFontNormalLeft")
    -- Accroché à la pastille, de largeur fixe (même cachée) : l'icône d'état
    -- change de taille (« … » plus large que « ! ») et décalerait le nom.
    row.Text:SetPoint("LEFT", row.Disc, "RIGHT", 4, 0)
    row.Text:SetPoint("RIGHT", row.Check, "LEFT", -8, 0)
    row.Text:SetWordWrap(false)
    -- La lueur jaune des lignes du journal, sous le titre.
    local glow = row:CreateTexture(nil, "HIGHLIGHT")
    glow:SetAtlas("questlog-quest-glow-yellow")
    glow:SetPoint("TOPLEFT", row.Text, "TOPLEFT", -12, 5)
    glow:SetPoint("BOTTOMRIGHT", row.Text, "BOTTOMRIGHT", 12, -5)
    row.Check:SetScript("OnClick", function(self)
        Panel.ToggleRow(self:GetParent())
    end)
    -- Clic sur la ligne : la région du donneur de l'étape en cours, qui brille.
    row:RegisterForClicks("LeftButtonUp")
    row:SetScript("OnClick", function(self)
        Panel.ShowOnMap(self.chain)
    end)
    row:SetScript("OnEnter", function(self)
        Panel.ChainTooltip(self)
    end)
    row:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    return row
end

local function Acquire(pool, index, content, New)
    local row = pool[index]
    if not row then
        row = New(content)
        pool[index] = row
    end
    row:Show()
    return row
end

local function HideFrom(pool, first)
    for i = first, #pool do
        pool[i]:Hide()
    end
end

-- ---------------------------------------------------------------------------
-- Liste

function Panel.Category()
    return (TABS[ns.db.panelTab or 1] or TABS[1]).category
end

function Panel.Refresh()
    local panel = Panel.panel
    if not panel or not panel:IsShown() then
        return
    end
    HideFrom(Panel.headerRows, 1)
    HideFrom(Panel.chainRows, 1)
    if not Data.index then
        panel.Empty:SetText(T("Lecture de QuestieDB…", "Reading QuestieDB…"))
        panel.Empty:Show()
        Data.BuildIndex(Panel.Refresh)
        return
    end
    local Status = Data.StatusReader()
    Panel.Status = Status
    local content, width = panel.Content, panel.Scroll:GetWidth()
    local y, headers, rows, hidden = 0, 0, 0, 0
    local function Place(row, height, gap)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
        row:SetWidth(width)
        y = y + height + gap
    end
    panel.ShowLow:SetState(ns.db.showLowDungeons)

    local dungeons = {}
    for _, dungeon in ipairs(Data.Dungeons(Panel.Category())) do
        if ns.db.showLowDungeons or not Panel.IsLow(dungeon) then
            dungeons[#dungeons + 1] = dungeon
        else
            hidden = hidden + 1
        end
    end
    for _, dungeon in ipairs(dungeons) do
        headers = headers + 1
        local header = Acquire(Panel.headerRows, headers, content, NewHeaderRow)
        header.dungeon = dungeon
        -- Chaque suite compte, de bout en bout : deux quêtes après un début
        -- commun, deux suites.
        local paths = DungeonPaths(dungeon)
        local done, open, selected = 0, 0, 0
        for _, path in ipairs(paths) do
            if Finished(path, Status) then
                done = done + 1
            else
                open = open + 1
                if ChainSelected(path, Status) then
                    selected = selected + 1
                end
            end
        end
        header.allSelected = open > 0 and selected == open
        header.Check:SetState(selected > 0, selected > 0 and not header.allSelected) -- coche grise : certaines suites
        header.Check:SetShown(open > 0) -- tout est fini : rien à choisir
        local r, g, b = DungeonColor(dungeon)
        header.color = { r, g, b }
        if CreateColor then
            header:SetTitleColor(false, CreateColor(r, g, b))
            -- Blanc au survol, comme une quête du journal ; sans quête, rien à
            -- cliquer : la couleur ne change pas.
            header:SetTitleColor(true, #paths > 0 and HIGHLIGHT_FONT_COLOR or CreateColor(r, g, b))
        end
        header:SetHeaderText(dungeon.name)
        if dungeon.minLevel and dungeon.minLevel > 0 then
            header.Levels:SetText(dungeon.minLevel == dungeon.maxLevel and tostring(dungeon.minLevel)
                or format("%d-%d", dungeon.minLevel, dungeon.maxLevel))
        else
            header.Levels:SetText("")
        end
        -- Une aile sans quête (Monastère Écarlate - Armurerie) : « 0 », de la
        -- couleur des autres, sans « + » ni clic.
        header.Progress:SetText(#paths > 0 and format("%d/%d", done, #paths) or "0")
        if #paths > 0 and done == #paths then
            header.Progress:SetTextColor(0.1, 1, 0.1)
        else
            header.Progress:SetTextColor(1, 1, 1)
        end
        local expanded = #paths > 0 and Panel.expanded[dungeon.key] == true
        header.CollapseButton:SetShown(#paths > 0)
        header.CollapseButton:UpdateCollapsedState(not expanded)
        Place(header, HEADER_HEIGHT, HEADER_GAP)

        if expanded then
            for _, group in ipairs(dungeon.chains) do
                for _, line in ipairs(GroupLines(group, Status)) do
                    rows = rows + 1
                    local row = Acquire(Panel.chainRows, rows, content, NewChainRow)
                    row.paths, row.chain, row.status = line.paths, line.paths[1], line.status
                    SetStatusIcon(row.Status, line.status, line.reason, row.Disc)
                    row.Text:SetText(ChainTitle(line.step, line.total, line.current))
                    row.Text:SetTextColor(TitleColor(line.status, Data.QuestLevel(line.current)))
                    -- Suite finie : pas de case, rien à montrer sur la carte.
                    row.Check:SetShown(line.status ~= "done")
                    row.Check:SetState(line.status ~= "done" and RowSelected(line.paths, Status))
                    Place(row, ROW_HEIGHT, ROW_GAP)
                end
            end
            y = y + HEADER_GAP
        end
    end
    if headers == 0 and hidden > 0 then
        panel.Empty:SetText(T("Aucun donjon de ton niveau ici. Coche « Donjon bas niveau » pour voir les autres.",
            "No dungeon of your level here. Tick “Low-level dungeons” to see the others."))
        panel.Empty:Show()
    elseif headers == 0 then
        -- Ce que chaque source a trouvé : une capture suffit pour comprendre.
        panel.Empty:SetText((Panel.Category() == "raid"
            and T("Aucun raid à quêtes trouvé.", "No raid with quests found.")
            or T("Aucun donjon à quêtes trouvé.", "No dungeon with quests found.")) .. "\n\n" .. ns.DungeonSources())
        panel.Empty:Show()
    else
        panel.Empty:Hide()
    end
    content:SetSize(width, max(y, 1))
end

-- Plusieurs demandes rapprochées (journal, niveau) : un seul calcul.
function Panel.RequestRefresh()
    if Panel.pending or not (Panel.panel and Panel.panel:IsShown()) then
        return
    end
    Panel.pending = true
    C_Timer.After(REFRESH_DELAY, function()
        Panel.pending = false
        Panel.Refresh()
    end)
end

function Panel.SelectTab(index)
    ns.db.panelTab = index
    if PanelTemplates_SetTab then
        PanelTemplates_SetTab(Panel.panel, index)
    end
    Panel.Refresh()
end

-- ---------------------------------------------------------------------------
-- Place contre la carte

local function Shown(part)
    return type(part) == "table" and type(part.IsShown) == "function" and part:IsShown()
end

local function Level(part)
    local level = type(part) == "table" and type(part.GetFrameLevel) == "function" and part:GetFrameLevel()
    return type(level) == "number" and level or 1
end

-- Les boutons de la barre de titre de la carte (dans BorderFrame, ou
-- MiniBorderFrame en petite carte) : agrandir / réduire et la croix.
local function TitleButtons(frame)
    for _, border in ipairs({ frame, frame.BorderFrame or false, frame.MiniBorderFrame or false }) do
        local close = Shown(border) and border.CloseButton
        if Shown(close) then
            local fold = border.MaximizeMinimizeFrame
            if Shown(fold) then
                return fold, close
            end
            return close, close
        end
    end
end

local function ForeverAuctionLoaded()
    local IsLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    return IsLoaded and IsLoaded("ForeverAuction") and true or false
end

-- Le bouton, à gauche de l'oreille de Forever Auction (posée à gauche du
-- bouton agrandir), sinon à gauche du bouton agrandir. Refait à chaque
-- ouverture : la carte change de cadre en changeant de taille.
function Panel.PlaceButton()
    local button, frame = Panel.button, WorldMapFrame
    if not button then
        return
    end
    button:ClearAllPoints()
    local left, close = TitleButtons(frame)
    local offset = -BUTTON_GAP
    if ForeverAuctionLoaded() then
        offset = offset - BUTTON_SIZE - BUTTON_GAP
    end
    if left then
        button:SetPoint("RIGHT", left, "LEFT", offset, 0)
    else
        button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -28 + offset, -1)
    end
    if close then
        button:SetFrameLevel(Level(close) + 2)
    end
end

-- Le volet de Forever Auction, s'il est ouvert à droite de la carte : le
-- nôtre se met à sa droite.
local function ForeverAuctionDock(frame)
    local dock = _G[FOREVER_AUCTION_DOCK]
    if not Shown(dock) then
        return nil
    end
    if not Panel.hookedDock and dock.HookScript then
        Panel.hookedDock = true
        dock:HookScript("OnShow", function()
            Panel.Place()
        end)
        dock:HookScript("OnHide", function()
            Panel.Place()
        end)
    end
    local left, right = dock:GetLeft(), frame:GetRight()
    if left and right and left >= right - 1 then
        return dock
    end
end

function Panel.Place()
    local panel, frame = Panel.panel, WorldMapFrame
    if not panel or not panel:IsShown() then
        return
    end
    local parentScale, frameScale = UIParent:GetEffectiveScale(), frame:GetEffectiveScale()
    if parentScale and frameScale and parentScale > 0 then
        panel:SetScale(frameScale / parentScale)
    end
    if frame:GetFrameStrata() then
        panel:SetFrameStrata(frame:GetFrameStrata())
    end
    local _, close = TitleButtons(frame)
    panel:SetFrameLevel(math.min(9000, max(Level(frame), Level(close)) + 10))
    local height = max(MIN_HEIGHT, frame:GetHeight() or 0)
    panel:SetSize(WIDTH, height)
    panel:ClearAllPoints()
    local offset = ns.db.panelOffset
    if offset then
        panel:SetPoint("TOPLEFT", frame, "TOPRIGHT", offset[1], offset[2])
        return
    end
    local anchor = ForeverAuctionDock(frame) or frame
    local right, screen = anchor:GetRight(), UIParent:GetRight()
    local fits = not (right and screen and frameScale and parentScale)
        or right * frameScale + WIDTH * frameScale <= screen * parentScale
    if fits then
        panel:SetPoint("TOPLEFT", anchor, "TOPRIGHT", GAP, 0)
        return
    end
    local left = frame:GetLeft()
    if left and left * frameScale >= WIDTH * frameScale then
        panel:SetPoint("TOPRIGHT", frame, "TOPLEFT", -GAP, 0)
        return
    end
    -- La carte prend l'écran : dans la carte, contre son bord droit.
    panel:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -GAP, -INSIDE_TOP)
    panel:SetHeight(math.min(height, (frame:GetHeight() or height) - INSIDE_TOP - GAP))
end

-- Déplacé par sa barre de titre : sa place est gardée par rapport à la carte.
local function SaveOffset(panel)
    panel:StopMovingOrSizing()
    local frame = WorldMapFrame
    local left, top, right, frameTop = panel:GetLeft(), panel:GetTop(), frame:GetRight(), frame:GetTop()
    if left and top and right and frameTop then
        ns.db.panelOffset = { left - right, top - frameTop }
    end
    Panel.Place()
end

-- ---------------------------------------------------------------------------
-- Ouvrir, fermer

function Panel.Show(show)
    local panel = Panel.panel
    if not panel then
        return
    end
    ns.db.panelShown = show and true or false
    panel:SetShown(show)
    if show then
        Panel.Place()
        Panel.Refresh()
    end
end

-- Ouvre la carte et le volet (menu du bouton rond, « Donjons… »).
function ns.OpenDungeonPanel()
    if not Panel.panel then
        return
    end
    if not WorldMapFrame:IsShown() and ToggleWorldMap then
        ToggleWorldMap()
    end
    Panel.Show(true)
end

local function CreateButton()
    local button = CreateFrame("Button", "QuestLanternDungeonButton", WorldMapFrame)
    button:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    button.Icon = button:CreateTexture(nil, "ARTWORK")
    button.Icon:SetAllPoints()
    button.Icon:SetAtlas("Dungeon")
    button:SetHighlightAtlas("Dungeon", "ADD")
    button:SetScript("OnClick", function()
        if IsShiftKeyDown and IsShiftKeyDown() then
            ns.db.panelOffset = nil
            Panel.Show(true)
            return
        end
        Panel.Show(not Panel.panel:IsShown())
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(T("Quêtes de donjon", "Dungeon quests"))
        GameTooltip:AddLine(T("Maj+clic : remettre le volet contre la carte", "Shift+click: put the panel back against the map"), 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    return button
end

local function CreatePanel()
    local panel = CreateFrame("Frame", "QuestLanternDungeonPanel", UIParent, "BasicFrameTemplateWithInset")
    panel:SetSize(WIDTH, MIN_HEIGHT)
    panel:Hide()
    -- Sans ça, les clics passent au monde derrière le volet.
    panel:EnableMouse(true)
    panel.Title = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    panel.Title:SetPoint("TOP", panel, "TOP", 0, -5)
    panel.Title:SetText(T("Quêtes de donjon", "Dungeon quests"))
    if panel.CloseButton then
        panel.CloseButton:HookScript("OnClick", function()
            ns.db.panelShown = false
        end)
    end
    panel:SetMovable(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", SaveOffset)

    -- En haut : « Donjon bas niveau » (décochée : ceux de ton niveau seulement).
    panel.ShowLow = NewTickBox(panel)
    panel.ShowLow:SetPoint("TOPLEFT", 18, -36)
    panel.ShowLowLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.ShowLowLabel:SetPoint("LEFT", panel.ShowLow, "RIGHT", 8, 0)
    panel.ShowLowLabel:SetText(T("Donjon bas niveau", "Low-level dungeons"))
    panel.ShowLow:SetScript("OnClick", function()
        ns.db.showLowDungeons = not ns.db.showLowDungeons
        Panel.Refresh()
    end)
    panel.ShowLow:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(T("Donjon bas niveau", "Low-level dungeons"))
        GameTooltip:AddLine(T("Décochée : seulement les donjons de ton niveau et au-dessus. Cochée : aussi ceux qui sont gris pour toi.",
            "Unticked: only dungeons of your level and above. Ticked: also those that are grey for you."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    panel.ShowLow:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    -- La liste, sur le fond du journal de quêtes.
    local scroll = CreateFrame("ScrollFrame", nil, panel, "ScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 10, LIST_TOP)
    scroll:SetPoint("BOTTOMRIGHT", -30, 10)
    if type(panel.Inset) == "table" and panel.Inset.GetFrameLevel then
        scroll:SetFrameLevel(panel.Inset:GetFrameLevel() + 1)
    end
    local background = scroll:CreateTexture(nil, "BACKGROUND")
    background:SetAtlas("QuestLog-main-background")
    background:SetPoint("TOPLEFT", -4, 4)
    background:SetPoint("BOTTOMRIGHT", 24, -4)
    panel.Empty = scroll:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    panel.Empty:SetPoint("TOP", 0, -30)
    panel.Empty:SetWidth(WIDTH - 80)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    panel.Scroll, panel.Content = scroll, content

    -- Onglets du jeu, sous le volet : Donjons, Raids.
    panel.Tabs = {}
    for index, tab in ipairs(TABS) do
        local button = CreateFrame("Button", "QuestLanternDungeonPanelTab" .. index, panel, "PanelTabButtonTemplate")
        button:SetID(index)
        button:SetText(tab.label)
        if index == 1 then
            button:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 6, 2)
        else
            button:SetPoint("LEFT", panel.Tabs[index - 1], "RIGHT", 2, 0)
        end
        if PanelTemplates_TabResize then
            PanelTemplates_TabResize(button, 0)
        end
        button:SetScript("OnClick", function(self)
            Panel.SelectTab(self:GetID())
        end)
        panel.Tabs[index] = button
    end
    if PanelTemplates_SetNumTabs then
        PanelTemplates_SetNumTabs(panel, #TABS)
        PanelTemplates_SetTab(panel, ns.db.panelTab or 1)
    end
    return panel
end

-- Crée le bouton et le volet, une fois la carte là (avec QuestieDB).
function Panel.Create()
    if Panel.panel or not WorldMapFrame or not Data.Lib() then
        return Panel.panel
    end
    Panel.headerRows, Panel.chainRows = {}, {}
    Panel.panel = CreatePanel()
    Panel.button = CreateButton()
    Panel.PlaceButton()
    WorldMapFrame:HookScript("OnShow", function()
        Panel.PlaceButton()
        if ns.db.panelShown then
            Panel.Show(true)
        end
    end)
    WorldMapFrame:HookScript("OnHide", function()
        Panel.panel:Hide()
    end)
    if WorldMapFrame:IsShown() and ns.db.panelShown then
        Panel.Show(true)
    end
    return Panel.panel
end

-- Ce qui change l'état des quêtes.
local events = CreateFrame("Frame")
for _, event in ipairs({ "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "QUEST_ACCEPTED", "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED" }) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function()
    Panel.RequestRefresh()
end)
