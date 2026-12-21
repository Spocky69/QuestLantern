-- Textes de Quest Lantern : français ou anglais selon le client.
-- Les textes que le jeu fournit déjà (titres, objectifs, « Prête à être
-- rendue ») viennent de ses chaînes globales, déjà traduites.
local _, ns = ...

local french = GetLocale() == "frFR"

function ns.T(fr, en)
    return french and fr or en
end

ns.TITLE = "|cffffd100Quest Lantern|r"
