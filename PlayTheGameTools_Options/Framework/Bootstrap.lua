-- Play The Game Tools Options: the settings window, its pages, search, previews,
-- the Edit Mode bar and the reload prompt. The main addon loads this addon on
-- demand (Shared/Runtime/Settings.lua) the first time settings or Edit Mode
-- open; it is never loaded during play otherwise.
--
-- Every file here works on the main addon's table and starts with
--     local addon = select(2, ...).addon
-- Settings are saved by the main addon in PTGToolsDB; this addon keeps no data.
local name, options = ...
local Core = LibStub and LibStub("PlayTheGameTools-Core", true)
options.addon = Core and Core.Companion(name)
assert(options.addon, "Play The Game Tools Options loads with Play The Game Tools: type /ptg.")
