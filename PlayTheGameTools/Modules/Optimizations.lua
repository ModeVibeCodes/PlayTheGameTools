local _, addon = ...

-- Optimizations (Utility): small game tweaks that used to sit under Settings >
-- Game. Fast loot, Hide red error text and Camera distance keep their saved
-- values in globalOptions and their logic in Core/GlobalSettings.lua; this
-- module is their one on/off switch, on by default, so nothing changes for
-- players who already use them. Off pauses all three without changing them.
local M = { title = "Optimizations", category = "utility", defaultEnabled = true,
    configDescription = "Small game tweaks: faster looting, quieter error text and a longer camera distance.",
    -- The old Settings > Game names still find this page.
    searchAliases = { "game", "fast loot", "loot", "error", "errors", "red text", "camera", "zoom", "distance" } }
addon:RegisterModule("optimizations", M)

function M:OnEnable() addon.GlobalSettings:Refresh(true) end
function M:OnDisable() addon.GlobalSettings:Refresh(false) end
