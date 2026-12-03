local _,addon=...
if not addon.Edition or addon.Edition.name~="Forever" then return end
-- Campfire Monitor, its own module since the v2 split of Gameplay
-- Enhancements. Do not treat earned buffs as proximity evidence.
-- The module's own saved table holds only its switch. Every Campfire and Camp
-- Contributions setting stays where Gameplay Enhancements saved it,
-- modules.lootSparkles.campfire, so nothing is moved; Loot Sparkles validates
-- that table (LootSparkles.Initialize) and this module reads it in place.
local CM={title="Campfire Monitor",category="buffsReminders",defaultEnabled=false,
    searchAliases={"gameplay enhancements","campfire","camp contributions","camp buffs"},
    configDescription="Shows whether a campfire is nearby, the buffs your camp gives and the contribution popup."}
-- addon.CampfireMonitor holds the logic (Driver.lua); .module is the module table.
addon.CampfireMonitor={module=CM}
addon:RegisterModule("campfireMonitor",CM)
