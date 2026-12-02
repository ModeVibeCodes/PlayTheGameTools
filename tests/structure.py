"""Layer rules for the addon source; static text checks, no Lua runtime.

1. Gameplay code (Core/ and Modules/) must not reach into the settings
   window. Each file may use the settings-window names below at most as often
   as SETTINGS_ALLOWED says; the counts may only go down. When a change
   removes a use, lower (or delete) that file's entry in the same change.
2. Core/ must not name a module's table (addon.BuffReminders,
   addon.modules.combatTimer, ...); modules plug into Core, not the other way
   round. Same ratchet: CORE_ALLOWED may only go down.
3. Files over LINE_BUDGET lines are listed for information only.

The allowances record the state on main when this test was added; the
restructure removes them step by step.
"""
from pathlib import Path
import re
import sys

ADDON = Path(__file__).resolve().parents[1] / 'PlayTheGameTools'
RUNTIME_DIRS = ('Core', 'Modules')
CORE_DIRS = ('Core',)
SKIP = ('Core/Libs/',)
LINE_BUDGET = 400

# Functions and frames the settings window defines (Config/Window.lua and the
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
    'Core/DisplayModes.lua': 18,
    'Core/EditMode.lua': 8,
    'Core/FrameAnchors.lua': 5,
    'Core/GlobalSettings.lua': 2,
    'Core/Init.lua': 3,
    'Core/Modules.lua': 2,
    'Core/PositionManager.lua': 2,
    'Core/PreviewStates.lua': 2,
    'Core/ProfileManager.lua': 3,
    'Core/ReloadManager.lua': 5,
    'Core/StyleReset.lua': 2,
    'Modules/BuffReminders.lua': 6,
    'Modules/BuffRemindersCustom.lua': 4,
    'Modules/BuffRemindersDisplay.lua': 2,
    'Modules/BuffRemindersMenu.lua': 2,
    'Modules/CityLabels.lua': 2,
    'Modules/CombatTimer.lua': 17,
    'Modules/CooldownProfits.lua': 2,
    'Modules/ForeverAutomation.lua': 4,
    'Modules/ForeverAutomationQuests.lua': 2,
    'Modules/ForeverClassTrainingDisplay.lua': 6,
    'Modules/QuickActions.lua': 4,
    'Modules/ThreatMeter.lua': 2,
    'Modules/TrinketSwap.lua': 2,
}

CORE_ALLOWED = {
    'Core/ProfileValidation.lua': 25,
}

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
    problems += ratchet('module table named from Core', core_counts, CORE_ALLOWED)

    long_files = []
    for name, text in sources(RUNTIME_DIRS + ('Config',)):
        lines = text.count('\n') + 1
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
          f'({sum(counts.values())} uses); {len(core_counts)} Core files name module tables '
          f'({sum(core_counts.values())} uses)')


if __name__ == '__main__':
    main()
