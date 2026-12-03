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


@lru_cache(maxsize=None)
def options_payload():
    """build_release.options_payload(), once per process."""
    return build_release.options_payload()


# C_AddOns as the client behaves for the load-on-demand settings addon:
# LoadAddOn('PlayTheGameTools_Options') runs its files with their own
# namespace table, then fires ADDON_LOADED. testOptionsMissing and
# testOptionsDisabled model a missing folder and an unticked AddOns entry;
# other addon names keep the mock's own behaviour. Tests that replace
# C_AddOns.LoadAddOn hand the settings addon to testOptionsLoader(name).
OPTIONS_MOCK = r'''
local OPTIONS = 'PlayTheGameTools_Options'
local previous = { LoadAddOn = C_AddOns.LoadAddOn, GetAddOnEnableState = C_AddOns.GetAddOnEnableState }
testOptionsLoaded, testOptionsLoads, testOptionsEnableCalls = false, 0, {}
function C_AddOns.GetAddOnEnableState(name)
    if name == OPTIONS then return testOptionsDisabled and 0 or 2 end
    return previous.GetAddOnEnableState and previous.GetAddOnEnableState(name) or 2
end
function C_AddOns.EnableAddOn(name) testOptionsEnableCalls[#testOptionsEnableCalls + 1] = 'enable:' .. name end
function C_AddOns.DisableAddOn(name) testOptionsEnableCalls[#testOptionsEnableCalls + 1] = 'disable:' .. name end
-- Tests that replace C_AddOns.LoadAddOn pass the settings addon to this.
function testOptionsLoader(name)
    if testOptionsMissing then return false, 'MISSING' end
    if testOptionsLoaded then return true end
    testOptionsNamespace = {}
    for _, chunk in ipairs(testOptionsChunks) do
        local f, e = loadstring(chunk.source, chunk.name); assert(f, e); f(OPTIONS, testOptionsNamespace)
    end
    testOptionsLoaded, testOptionsLoads = true, testOptionsLoads + 1
    FireEvent('ADDON_LOADED', OPTIONS)
    return true
end
function C_AddOns.LoadAddOn(name)
    if name == OPTIONS then return testOptionsLoader(name) end
    return previous.LoadAddOn(name)
end
'''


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
    options_files, options_order, _ = options_payload()
    lua.globals().testOptionsChunks = lua.table_from([
        lua.table_from({'name': 'PlayTheGameTools_Options/' + name, 'source': options_files[name].decode('utf-8-sig')})
        for name in options_order])
    lua.execute(OPTIONS_MOCK)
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
