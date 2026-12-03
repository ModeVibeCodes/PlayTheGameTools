"""Layer rules for the addon source; static text checks, no Lua runtime.

1. Gameplay code (Shared/ and Modules/) must not reach into the settings
   window except through Shared/Runtime/Settings.lua (addon:OpenSettings,
   addon:RefreshSettings, ...), the one gateway. Each other file may use the
   settings-window names below at most as often as SETTINGS_ALLOWED says; the
   counts may only go down. When a change removes a use, lower (or delete)
   that file's entry in the same change.
2. Shared/ must not name a module's table (addon.BuffReminders,
   addon.modules.combatTimer, ...); modules plug into Shared, not the other
   way round. Same ratchet: CORE_ALLOWED may only go down.
3. Every file of the settings addon (PlayTheGameTools_Options) starts with
   `local addon = select(2, ...).addon`: it works on the main addon's table,
   handed over by Framework/Bootstrap.lua, and reaches nothing else.
4. No file keeps its own copy of a shared helper in Shared/Runtime/Core.lua
   (the secret-value check, the combat check); alias addon.Core instead.
5. Files over LINE_BUDGET lines are listed for information only.

The allowances record the state on main when this test was added; the
restructure removes them step by step.
"""
from pathlib import Path
import re
import sys

ADDON = Path(__file__).resolve().parents[1] / 'PlayTheGameTools'
OPTIONS = ADDON.parent / 'PlayTheGameTools_Options'
OPTIONS_HEADER = 'local addon = select(2, ...).addon'
RUNTIME_DIRS = ('Shared', 'Modules')
CORE_DIRS = ('Shared',)
SKIP = ()
# The settings gateway: the one gameplay file that names the settings window.
GATEWAY = {'Shared/Runtime/Settings.lua'}
LINE_BUDGET = 400

# Functions and frames the settings addon defines (Framework/Window.lua and the
# pages, search, previews, Edit Mode window and reload prompt it drives).
SETTINGS_API = (
    'configWindow', 'editWindow', 'previewPopout',
    'CreateConfig', 'ToggleConfig', 'SelectConfigPage', 'EnsureConfigPage', 'RefreshConfig',
    'OpenDeveloperPage', 'NotifyConfigClosed', 'ResetConfigWindowPosition', 'RecoverWindowPosition',
    'UpdateWindowBounds', 'FinishWindowInteraction', 'ListedConfigPages', 'IsConfigPageListed',
    'RefreshReloadBanner', 'RefreshStyleNotice', 'ShowReloadPrompt',
    'CreateEditWindow', 'BeginEditWorkspace', 'FinishEditWorkspace', 'UpdateEditWindowBounds',
    'RefreshEditWindow', 'RefreshLayoutGrid', 'CommitEditInputs', 'EditElementAppearance',
    'ShowModulePreview', 'CloseModulePreview', 'UpdateModulePreviewBounds',
    'RefreshModulePreviewLayout', 'SetModulePreviewLocation',
    'SearchSettings', 'CreateSettingsSearch', 'CloseSettingsSearch', 'RefreshSettingsSearch',
    'CloseTimerColorPicker', 'CreateNavigation', 'CreateHomePage', 'CreateGlobalSettingsPage',
    'CreateProfileHub', 'AddSettingsHint',
)

SETTINGS_ALLOWED = {
    'Shared/Kit/Pages.lua': 4,
    'Shared/Placement/DisplayModes.lua': 4,
    'Shared/Placement/EditMode.lua': 8,
    'Shared/Placement/PositionManager.lua': 2,
    'Modules/CombatTimer/Driver.lua': 8,
}

# Reached zero when modules took over their profile validation hooks.
CORE_ALLOWED = {}

# Shared helpers live in Shared/Runtime/Core.lua (Edition.lua runs before it).
HELPER_HOMES = {'Shared/Runtime/Core.lua', 'Shared/Runtime/Edition.lua'}
HELPER_COPIES = (
    ('secret-value check (addon.Core.IsPublic)',
     re.compile(r'function\s+[\w.]+\s*\(\s*(\w+)\s*\)\s*return\s+not\s*\(\s*issecretvalue\s+and\s+issecretvalue\s*\(\s*\1\s*\)\s*\)\s*end')),
    ('combat check (addon.Core.InCombat)',
     re.compile(r'function\s+\w+\s*\(\s*\)\s*return\s+InCombatLockdown\(\)\s+or\s+UnitAffectingCombat\("player"\)\s*end')),
)

# Shared registries a module file may also add to; not module tables.
REGISTRIES = {'retiredModules'}


def strip_comments(text):
    text = re.sub(r'--\[(=*)\[.*?\]\1\]', '', text, flags=re.S)
    lines = []
    for line in text.splitlines():
        quote = None
        for index, char in enumerate(line):
            if quote:
                if char == quote and line[index - 1] != '\\':
                    quote = None
            elif char in '"\'':
                quote = char
            elif line.startswith('--', index):
                line = line[:index]
                break
        lines.append(line)
    return '\n'.join(lines)


def sources(dirs):
    for path in sorted(ADDON.rglob('*.lua')):
        name = path.relative_to(ADDON).as_posix()
        if name.split('/')[0] in dirs and not name.startswith(SKIP):
            yield name, path.read_text(encoding='utf-8-sig')


def module_tables():
    """Names a module file assigns on the addon table."""
    names = set()
    for _, text in sources(('Modules',)):
        names.update(re.findall(r'^addon\.([A-Za-z_]\w*)\s*=', text, flags=re.M))
    return names - REGISTRIES


def ratchet(label, counts, allowed):
    problems = []
    for name in sorted(set(counts) | set(allowed)):
        have, limit = counts.get(name, 0), allowed.get(name, 0)
        if have > limit:
            problems.append(f'{label}: {name} uses {have}, allowed {limit}')
        elif have < limit:
            problems.append(f'{label}: {name} now uses {have}; lower its allowance from {limit} to {have}')
    return problems


def main():
    settings = re.compile(r'\b(?:' + '|'.join(SETTINGS_API) + r')\b')
    counts = {}
    for name, text in sources(RUNTIME_DIRS):
        if name in GATEWAY:
            continue
        found = len(settings.findall(strip_comments(text)))
        if found:
            counts[name] = found
    problems = ratchet('settings window used from gameplay code', counts, SETTINGS_ALLOWED)

    names = module_tables()
    module_ref = re.compile(r'\baddon\.(?:(' + '|'.join(sorted(names)) + r')\b|modules\.(\w+))')
    core_counts = {}
    for name, text in sources(CORE_DIRS):
        found = [m for m in module_ref.finditer(strip_comments(text)) if m.group(1) or m.group(2)]
        if found:
            core_counts[name] = len(found)
    problems += ratchet('module table named from Shared', core_counts, CORE_ALLOWED)

    options = {p.relative_to(OPTIONS).as_posix(): p.read_text(encoding='utf-8-sig') for p in sorted(OPTIONS.rglob('*.lua'))}
    for name, text in options.items():
        if name != 'Framework/Bootstrap.lua' and text.splitlines()[0] != OPTIONS_HEADER:
            problems.append(f'settings addon file must start with "{OPTIONS_HEADER}": {name}')

    every = list(sources(RUNTIME_DIRS)) + [('PlayTheGameTools_Options/' + n, t) for n, t in options.items()]
    for name, text in every:
        if name in HELPER_HOMES:
            continue
        for label, pattern in HELPER_COPIES:
            if pattern.search(strip_comments(text)):
                problems.append(f'{name} defines its own {label}; use addon.Core instead')

    long_files = []
    for name, text in every:
        lines = len(text.splitlines())
        if lines > LINE_BUDGET:
            long_files.append((lines, name))
    if long_files:
        print(f'Files over {LINE_BUDGET} lines (information only):')
        for lines, name in sorted(long_files, reverse=True):
            print(f'  {lines:5d}  {name}')

    if problems:
        print('\n'.join(problems))
        sys.exit(1)
    print(f'PASS structure: {len(counts)} gameplay files still reach into settings '
          f'({sum(counts.values())} uses); {len(core_counts)} Shared files name module tables '
          f'({sum(core_counts.values())} uses)')


if __name__ == '__main__':
    main()
