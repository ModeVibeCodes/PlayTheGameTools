"""Public names the addon exposes, compared with tests/api_snapshot.json.

`login` lists, right after login, every key on the addon table, every key
inside the addon's namespace tables (addon.Media, addon.ConfigWidgets, ...)
and every key on module tables that are not already listed as a namespace,
each with its Lua type. `settings` lists only what differs once every
settings page, Home, Settings and Developer Mode have been built. Frames,
saved settings (db), plain data lists and object-keyed sets are named but not
opened.

Moving files or splitting the settings into their own addon must leave this
list unchanged; a change here is a deliberate API change. Rewrite the stored
list after one with:

    python tests/api_snapshot.py --update
"""
from pathlib import Path
import json
import sys

from harness import load

STORED = Path(__file__).with_name('api_snapshot.json')

COLLECT = r'''
return function(addon)
    local function IsFrame(value)
        local ok, method = pcall(function() return value.GetObjectType end)
        return ok and type(method) == 'function'
    end
    local function Kind(value)
        if type(value) ~= 'table' then return type(value) end
        if IsFrame(value) then return 'frame' end
        local strings, numbers, others = 0, 0, 0
        for key in pairs(value) do
            if type(key) == 'string' then strings = strings + 1
            elseif type(key) == 'number' then numbers = numbers + 1
            else others = others + 1 end
        end
        if others > 0 then return 'set' end
        if numbers > 0 and strings == 0 then return 'list' end
        return 'table'
    end
    -- Keys whose contents are saved data or session state, not code.
    local closed = { db = true, modules = true, moduleOrder = true, categories = true,
        categoryOrder = true, retiredModules = true }
    local paths, owner = {}, {}
    local function Members(prefix, value, skip)
        for key, item in pairs(value) do
            if type(key) == 'string' and not (skip and skip[key]) then paths[prefix .. '.' .. key] = Kind(item) end
        end
    end
    for key, value in pairs(addon) do
        if type(key) == 'string' then
            local kind = Kind(value)
            paths['addon.' .. key] = kind
            if kind == 'table' and not closed[key] then
                Members('addon.' .. key, value)
                if not owner[value] or key < owner[value] then owner[value] = key end
            end
        end
    end
    for id, module in pairs(addon.modules) do
        if owner[module] then paths['modules.' .. id] = 'addon.' .. owner[module]
        else Members('modules.' .. id, module, { db = true }) end
    end
    return paths
end
'''

OPEN_EVERYTHING = r'''
SlashCmdList.PLAYTHEGAMETOOLS()
for _, id in ipairs(addon.moduleOrder) do
    if not addon.modules[id].developer then addon:SelectConfigPage(id) end
end
addon:SelectConfigPage('globalSettings')
addon:SelectConfigPage('home')
addon:OpenDeveloperPage()
'''


def snapshot():
    lua, addon = load()
    collect = lua.execute(COLLECT)
    login = dict(collect(addon).items())
    lua.execute(OPEN_EVERYTHING)
    after = dict(collect(addon).items())
    settings = {path: kind for path, kind in after.items() if login.get(path) != kind}
    settings.update({path: '(removed)' for path in login if path not in after})
    return {'login': dict(sorted(login.items())), 'settings': dict(sorted(settings.items()))}


def differences(stored, current):
    lines = []
    for moment in ('login', 'settings'):
        old, new = stored.get(moment, {}), current[moment]
        for path in sorted(set(old) | set(new)):
            if path not in new:
                lines.append(f'  {moment}: no longer listed  {path} ({old[path]})')
            elif path not in old:
                lines.append(f'  {moment}: newly listed     {path} ({new[path]})')
            elif old[path] != new[path]:
                lines.append(f'  {moment}: type changed     {path}: {old[path]} -> {new[path]}')
    return lines


def main():
    current = snapshot()
    if '--update' in sys.argv[1:]:
        text = json.dumps(current, indent=0, sort_keys=True) + '\n'
        STORED.write_text(text, encoding='utf-8', newline='\n')
        print(f'Updated {STORED.name}: {len(current["login"])} login names, '
              f'{len(current["settings"])} settings differences')
        return
    lines = differences(json.loads(STORED.read_text(encoding='utf-8')), current)
    if lines:
        print('Public names differ from tests/api_snapshot.json:')
        print('\n'.join(lines))
        print('If the change is intended: python tests/api_snapshot.py --update')
        sys.exit(1)
    print(f'PASS api_snapshot: {len(current["login"])} login names and '
          f'{len(current["settings"])} settings differences match')


if __name__ == '__main__':
    main()
