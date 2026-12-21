"""Lance les tests Lua de Quest Lantern hors du jeu.

    python -I Outils\\lua_test.py [motif]

Chaque fichier tests\\*_test.lua tourne dans un Lua 5.1 neuf (celui du jeu),
fourni par le paquet lupa installé dans E:\\Wow\\lua_tools, après
tests\\harness.lua. Avec un motif, seuls les tests dont le nom le contient
tournent. Code de sortie 1 si un test échoue.
"""
import pathlib
import sys

sys.path.insert(0, r"E:\Wow\lua_tools")
import lupa.lua51 as lupa  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCE = ROOT / "Source"
TESTS = ROOT / "tests"


def run_file(path, pattern):
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    lua.globals().SOURCE_ROOT = SOURCE.as_posix()
    lua.globals().TESTS_ROOT = TESTS.as_posix()
    # dofile : les erreurs citent le fichier et la ligne.
    lua.globals().dofile((TESTS / "harness.lua").as_posix())
    lua.globals().dofile(path.as_posix())
    passed, failed = 0, 0
    for result in lua.globals().RunTests().values():
        if pattern and pattern not in result["name"]:
            continue
        if result["ok"]:
            passed += 1
        else:
            failed += 1
            print(f"ÉCHEC {path.name} : {result['name']}\n  {result['err']}\n")
    return passed, failed


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    pattern = sys.argv[1] if len(sys.argv) > 1 else None
    passed = failed = 0
    for path in sorted(TESTS.glob("*_test.lua")):
        p, f = run_file(path, pattern)
        passed, failed = passed + p, failed + f
    print(f"{passed} réussis, {failed} échoués")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
