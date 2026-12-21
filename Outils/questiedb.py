"""Charge QuestieDB (installée dans le jeu) hors du jeu, en Lua 5.1, pour
interroger les vraies données de Forever.

    python -I Outils\\questiedb.py script.lua [dossier QuestieDB]

QuestieDB lit ses données dans les métadonnées de son .toc
(C_AddOns.GetAddOnMetadata) : l'outil les lit dans le fichier et les lui
donne. Les fichiers Lua de QuestieDB sont chargés dans l'ordre du .toc, comme
dans le jeu ; ceux qui ont besoin de Questie (les fichiers « support ») sont
sautés.

Le script Lua donné ensuite reçoit la bibliothèque dans la variable globale
lib (GetLibQuestieDB), et print écrit dans la console. Lecture seule : rien
n'est écrit dans le dossier du jeu.
"""
import base64
import pathlib
import struct
import sys
import zlib

sys.path.insert(0, r"E:\Wow\lua_tools")
import lupa.lua51 as lupa  # noqa: E402

DEFAULT = pathlib.Path(r"D:\Jeux\World of Warcraft\_forever_\Interface\AddOns\QuestieDB")


# ---------------------------------------------------------------------------
# C_EncodingUtil du jeu : Base64, décompression, CBOR


def decompress(data, method):
    # Enum.CompressionMethod : 0 = Deflate (brut), 1 = Zlib.
    for wbits in ((15, -15) if method == 1 else (-15, 15)):
        try:
            return zlib.decompress(data, wbits)
        except zlib.error:
            continue
    raise ValueError("décompression impossible")


def cbor(data):
    def read(i):
        head = data[i]
        major, info = head >> 5, head & 31
        i += 1
        if info < 24:
            arg = info
        elif info == 24:
            arg, i = data[i], i + 1
        elif info == 25:
            arg, i = struct.unpack(">H", data[i:i + 2])[0], i + 2
        elif info == 26:
            arg, i = struct.unpack(">I", data[i:i + 4])[0], i + 4
        elif info == 27:
            arg, i = struct.unpack(">Q", data[i:i + 8])[0], i + 8
        elif info == 31:
            arg = None  # longueur indéfinie
        else:
            raise ValueError(f"CBOR info {info}")
        if major == 0:
            return arg, i
        if major == 1:
            return -1 - arg, i
        if major in (2, 3):
            if arg is None:
                parts = []
                while data[i] != 0xFF:
                    part, i = read(i)
                    parts.append(part)
                value = b"".join(parts)
                return value, i + 1
            return bytes(data[i:i + arg]), i + arg
        if major == 4:
            items = []
            if arg is None:
                while data[i] != 0xFF:
                    item, i = read(i)
                    items.append(item)
                return items, i + 1
            for _ in range(arg):
                item, i = read(i)
                items.append(item)
            return items, i
        if major == 5:
            out = {}
            count = arg
            while (count is None and data[i] != 0xFF) or (count is not None and count > 0):
                key, i = read(i)
                value, i = read(i)
                out[key] = value
                if count is not None:
                    count -= 1
            if count is None:
                i += 1
            return out, i
        if major == 6:
            return read(i)  # étiquette : on garde la valeur
        # major 7
        if info == 20:
            return False, i
        if info == 21:
            return True, i
        if info in (22, 23):
            return None, i
        if info == 25:
            h = arg
            sign = -1 if h & 0x8000 else 1
            exp, frac = (h >> 10) & 0x1F, h & 0x3FF
            if exp == 0:
                return sign * frac * 2 ** -24, i
            if exp == 31:
                return sign * float("inf"), i
            return sign * (1 + frac / 1024) * 2 ** (exp - 15), i
        if info == 26:
            return struct.unpack(">f", struct.pack(">I", arg))[0], i
        if info == 27:
            return struct.unpack(">d", struct.pack(">Q", arg))[0], i
        return arg, i

    value, _ = read(0)
    return value


def to_lua(lua, value):
    if isinstance(value, list):
        table = lua.table()
        for index, item in enumerate(value, 1):
            if item is not None:
                table[index] = to_lua(lua, item)
        return table
    if isinstance(value, dict):
        table = lua.table()
        for key, item in value.items():
            if item is not None:
                table[to_lua(lua, key)] = to_lua(lua, item)
        return table
    return value


def read_toc(folder):
    toc = folder / "QuestieDB_Forever.toc"
    meta, files = {}, []
    for line in toc.read_text(encoding="utf-8").splitlines():
        if line.startswith("## "):
            key, _, value = line[3:].partition(":")
            meta[key.strip()] = value.strip()
        elif line.strip() and not line.startswith("#"):
            files.append(line.strip().replace("\\", "/"))
    return meta, files


PRELUDE = r"""
local meta = ...
C_AddOns = { GetAddOnMetadata = function(_, key) return meta(key) end }
GetAddOnMetadata = C_AddOns.GetAddOnMetadata
function GetLocale() return "frFR" end
function GetBuildInfo() return "1.60.1", "70291", "", 16001 end
WOW_PROJECT_ID, WOW_PROJECT_MAINLINE = 1, 1
local function Frame()
    local f = {}
    setmetatable(f, { __index = function() return function() end end })
    return f
end
function CreateFrame() return Frame() end
C_Timer = { After = function() end, NewTicker = function() end }
function hooksecurefunc() end
function UnitFactionGroup() return "Alliance" end
function UnitRace() return "Humain", "Human", 1 end
function UnitClass() return "Guerrier", "WARRIOR", 1 end
function UnitClassBase() return "WARRIOR", 1 end
function UnitLevel() return 60 end
function UnitName() return "Sonde" end
function GetRealmName() return "Forever" end
function IsSpellKnown() return false end
function IsPlayerSpell() return false end
C_Seasons = { HasActiveSeason = function() return false end, GetActiveSeason = function() return nil end }
C_GameRules = { IsHardcoreActive = function() return false end, IsGameRuleActive = function() return false end }
date = os.date
time = os.time
debugprofilestop = function() return os.clock() * 1000 end
strsplit = function(sep, s)
    local out = {}
    for part in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = part end
    return unpack(out)
end
"""


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    script = pathlib.Path(sys.argv[1])
    folder = pathlib.Path(sys.argv[2]) if len(sys.argv) > 2 else DEFAULT
    meta, files = read_toc(folder)
    lua = lupa.LuaRuntime(unpack_returned_tuples=True, encoding=None)
    raw = {key.encode("utf-8"): value.encode("utf-8") for key, value in meta.items()}
    lua.execute(PRELUDE.encode("utf-8"), lambda key: raw.get(key))
    lua.globals().C_EncodingUtil = to_lua(lua, {})
    encoding = lua.globals().C_EncodingUtil
    encoding[b"DecodeBase64"] = lambda text: base64.b64decode(text + b"=" * (-len(text) % 4))
    encoding[b"DecompressString"] = lambda data, method=1: decompress(data, method)
    encoding[b"DeserializeCBOR"] = lambda data: to_lua(lua, cbor(data))
    lua.globals().print = lambda *args: print(" ".join(a.decode("utf-8", "replace") if isinstance(a, bytes) else str(a) for a in args))
    private = lua.table()
    loader = lua.eval(b"function(path, name, private) local f, e = loadfile(path); if not f then return e end; local ok, err = pcall(f, name, private); return ok and 'ok' or err end")
    for name in files:
        result = loader((folder / name).as_posix().encode("utf-8"), b"QuestieDB", private)
        if result != b"ok":
            print(f"[saute] {name} : {result[:160].decode('utf-8', 'replace')}")
    lua.execute(b"lib = GetLibQuestieDB and GetLibQuestieDB(6, 'Probe')")
    lua.execute(script.read_bytes())


if __name__ == "__main__":
    main()
