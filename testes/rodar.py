"""Uso: python rodar.py <lua53/54.dll> <pasta do Live Editor>"""
import ctypes as C, os, pathlib, sys, tempfile
L = C.CDLL(sys.argv[1]); live = sys.argv[2].replace("\\", "/")
repo = str(pathlib.Path(__file__).resolve().parent.parent).replace("\\", "/")
L.luaL_newstate.restype = C.c_void_p
L.luaL_openlibs.argtypes = [C.c_void_p]
L.luaL_loadfilex.argtypes = [C.c_void_p, C.c_char_p, C.c_char_p]
L.luaL_loadstring.argtypes = [C.c_void_p, C.c_char_p]
L.lua_pcallk.argtypes = [C.c_void_p, C.c_int, C.c_int, C.c_int, C.c_ssize_t, C.c_void_p]
L.lua_tolstring.argtypes = [C.c_void_p, C.c_int, C.c_void_p]; L.lua_tolstring.restype = C.c_char_p
s = L.luaL_newstate(); L.luaL_openlibs(s)
def run(load):
    if load or L.lua_pcallk(s, 0, 1, 0, 0, None):
        sys.exit("FALHOU: " + (L.lua_tolstring(s, -1, None) or b"?").decode("utf-8", "replace"))
    return (L.lua_tolstring(s, -1, None) or b"").decode()
with tempfile.TemporaryDirectory() as t:
    for d in ("backups", "logs"): os.mkdir(os.path.join(t, d))
    run(L.luaL_loadstring(s, f"ARG_LIVE=[[{live}]] ARG_REPO=[[{repo}]] ARG_TMP=[[{t}]]".encode("mbcs")))
    run(L.luaL_loadfilex(s, (repo + "/testes/simulador.lua").encode("mbcs"), None))
    print(run(L.luaL_loadfilex(s, (repo + "/testes/testes.lua").encode("mbcs"), None)))
    print(len(open(os.path.join(t, "logs", "ptbr.log")).readlines()), "linhas de log")
