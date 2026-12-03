local _, addon = ...

-- Optimizations (Utility): small game tweaks that used to sit under Settings >
-- Game. Fast loot, Hide red error text and Camera distance keep their saved
-- values in globalOptions and their logic in Shared/Runtime/GlobalSettings.lua; this
-- module is their one on/off switch, on by default, so nothing changes for
-- players who already use them. Off pauses all three without changing them.
-- The chat shortcuts (/rl, /kb) live there too, each off until switched on,
-- and pause with the module the same way.
local M = { title = "Optimizations", category = "utility", defaultEnabled = true,
    configDescription = "Small game tweaks: faster looting, quieter error text, a longer camera distance and chat shortcuts.",
    -- The old Settings > Game names still find this page.
    searchAliases = { "game", "fast loot", "loot", "error", "errors", "red text", "camera", "zoom", "distance",
        "reload", "rl", "keybind", "kb", "slash", "shortcut" } }
addon:RegisterModule("optimizations", M)

function M:OnEnable() addon.GlobalSettings:Refresh(true) end
function M:OnDisable() addon.GlobalSettings:Refresh(false) end
