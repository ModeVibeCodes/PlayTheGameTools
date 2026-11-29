"""Shared addon loader for the mock tests: loads every TOC chunk into a fresh
Lua 5.1 runtime and starts the addon. Importing it runs no test."""
from functools import lru_cache
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
import build_release
from build_release import ROOT
from lupa.lua51 import LuaRuntime


@lru_cache(maxsize=None)
def payload():
    """build_release.payload(), read and validated once per process: the source
    tree does not change while a test runs, and load() never mutates it."""
    return build_release.payload()


def load(encoded=None, project=18, variable='PTGToolsDB', before=None):
    files, order, toc = payload()
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute((ROOT / 'tests/wow_mock.lua').read_text(encoding='utf-8'))
    lua.globals().testProject = project
    lua.execute('''
        WOW_PROJECT_MAINLINE=1; WOW_PROJECT_CAMELOT=18; WOW_PROJECT_ID=testProject
        messages={}; function print(s) messages[#messages+1]=s end
        C_UI={Reload=function() end}
        function UnitClass() return 'Rogue','ROGUE',4 end
        function UnitGUID() return 'Player-Collaboration-Fixture' end
        function UnitFullName() return 'Fixture','TestRealm' end
    ''')
    metadata = {line[3:].split(':', 1)[0]: line.split(':', 1)[1].strip()
                for line in toc.splitlines() if line.startswith('## ')}
    lua.globals().metadata = lua.table_from(metadata)
    lua.execute('C_AddOns.GetAddOnMetadata=function(_,key) return metadata[key] end')
    addon = lua.table()
    execute = lua.eval('function(s,n,...) local f,e=loadstring(s,n); assert(f,e); return f(...) end')
    for name in order:
        execute(files[name].decode('utf-8-sig'), name, 'PlayTheGameTools', addon)
    lua.globals().addon = addon
    if encoded is not None:
        lua.globals().encoded = encoded
        lua.execute(variable + '=addon.ProfileCodec.Decode(encoded)')
    if before is not None:
        lua.execute(before)
    lua.execute("FireEvent('ADDON_LOADED','PlayTheGameTools'); FireEvent('PLAYER_LOGIN')")
    return lua, addon
