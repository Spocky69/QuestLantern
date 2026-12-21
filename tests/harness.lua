-- Banc d'essai de Quest Lantern hors du jeu, en Lua 5.1 comme le jeu.
-- Outils\lua_test.py le charge avant chaque fichier *_test.lua de ce dossier,
-- avec SOURCE_ROOT = le dossier Source\ et TESTS_ROOT = ce dossier.
--
-- Game.load(fichiers) charge des fichiers de l'addon comme le jeu : avec le
-- nom de l'addon et sa table privée. Les API du jeu sont de fausses API
-- réduites au nécessaire, que chaque test remplit (fixtures.lua).

-- ---------------------------------------------------------------------------
-- Tests

local tests = {}

function test(name, fn)
    tests[#tests + 1] = { name = name, fn = fn }
end

local function show(value)
    if type(value) == "string" then
        return string.format("%q", value)
    end
    return tostring(value)
end

local function fail(what, message)
    error((what and (what .. " : ") or "") .. message, 3)
end

function expectEqual(actual, expected, what)
    if actual ~= expected then
        fail(what, "attendu " .. show(expected) .. ", obtenu " .. show(actual))
    end
end

function expectNear(actual, expected, what)
    if type(actual) ~= "number" or math.abs(actual - expected) > 1e-9 then
        fail(what, "attendu " .. show(expected) .. ", obtenu " .. show(actual))
    end
end

function RunTests()
    local results = {}
    for _, t in ipairs(tests) do
        local ok, err = xpcall(t.fn, debug.traceback)
        results[#results + 1] = { name = t.name, ok = ok, err = err }
    end
    return results
end

-- ---------------------------------------------------------------------------
-- Chargement de l'addon

Game = {}

function Game.load(files)
    local ns = {}
    for _, file in ipairs(files) do
        local chunk = assert(loadfile(SOURCE_ROOT .. "/" .. file))
        chunk("QuestLantern", ns)
    end
    return ns
end

-- Fonctions du jeu présentes partout.
function GetLocale()
    return "frFR"
end
