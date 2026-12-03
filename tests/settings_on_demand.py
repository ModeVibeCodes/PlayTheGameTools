"""The settings window is the load-on-demand addon PlayTheGameTools_Options:
nothing of it runs at login; /ptg, Edit Mode and the other entry points load
it once; a missing or unticked settings addon is handled; never in combat
(mock only, not native WoW)."""
from harness import load

# At login only the main addon has run.
lua, _ = load()
lua.execute(r'''
assert(addon.initialized and not testOptionsLoaded and testOptionsLoads==0,'settings addon not loaded at login')
assert(addon.CreateConfig==nil and addon.configWindow==nil and addon.SearchSettings==nil,'no settings window code at login')
assert(addon.ConfigWidgets.Chips==nil and addon.ConfigWidgets.Button,'the widget kit stays; settings-only widgets wait')
assert(addon.modules.combatTimer.CreateConfigPage==nil,'module pages wait too')
-- The options addon gets the main table by its own name only.
local Core=LibStub('PlayTheGameTools-Core')
assert(Core.Companion('PlayTheGameTools_Options')==addon and Core.Companion('SomeOtherAddon')==nil)
-- /ptg loads it once and opens the window; later toggles reuse it.
SlashCmdList.PLAYTHEGAMETOOLS()
assert(testOptionsLoaded and testOptionsLoads==1 and addon.configWindow:IsShown(),'/ptg loads the settings addon and opens')
assert(testOptionsNamespace.addon==addon,'its files work on the main table')
assert(addon.modules.combatTimer.CreateConfigPage and addon.ConfigWidgets.Chips,'pages and settings widgets arrive')
assert(#testOptionsEnableCalls==0,'an enabled settings addon is not re-enabled')
SlashCmdList.PLAYTHEGAMETOOLS();assert(not addon.configWindow:IsShown())
SlashCmdList.PLAYTHEGAMETOOLS();assert(addon.configWindow:IsShown() and testOptionsLoads==1,'loaded once')
''')

# Edit Mode is part of the settings addon: entering it loads it.
edit, _ = load()
edit.execute(r'''
addon:SetModuleEnabled('combatTimer',true)
assert(addon:SetEditMode(true) and testOptionsLoaded and addon.editWindow:IsShown(),'Edit Mode loads the settings addon')
assert(addon:SetEditMode(false) and not addon.editMode)
''')

# A player who unticked it keeps that choice: enabled just long enough to load.
unticked, _ = load(before='testOptionsDisabled=true')
unticked.execute(r'''
SlashCmdList.PLAYTHEGAMETOOLS()
assert(addon.configWindow:IsShown(),'opens anyway')
assert(testOptionsEnableCalls[1]=='enable:PlayTheGameTools_Options' and testOptionsEnableCalls[2]=='disable:PlayTheGameTools_Options','AddOns list choice restored')
''')

# A missing settings folder says so instead of failing.
missing, _ = load(before='testOptionsMissing=true')
missing.execute(r'''
SlashCmdList.PLAYTHEGAMETOOLS()
assert(addon.configWindow==nil and not testOptionsLoaded)
assert(messages[#messages]=='Play The Game Tools: the settings addon (PlayTheGameTools_Options) is missing; reinstall Play The Game Tools.')
assert(not addon:SetEditMode(true) and not addon.editMode,'no Edit Mode without its bar')
''')

# Nothing loads in combat; the request waits for combat to end.
combat, _ = load()
combat.execute(r'''
testCombat=true;SlashCmdList.PLAYTHEGAMETOOLS()
assert(not testOptionsLoaded and addon.configWindow==nil,'no loading in combat')
testCombat=false;FireEvent('PLAYER_REGEN_ENABLED')
assert(testOptionsLoaded and addon.configWindow:IsShown(),'loads and opens when combat ends')
''')
print('PASS settings on demand: not loaded at login, /ptg and Edit Mode load it once, companion handoff, unticked and missing settings addon, never in combat (mock only)')
