local _, addon = ...
if not addon.Edition or addon.Edition.name ~= "Forever" then return end
-- v2 split: Loot Sparkles keeps the "lootSparkles" ID and saved table that the
-- old Gameplay Enhancements module used. Campfire Monitor is its own module
-- (CampfireMonitor.lua) whose settings still live in this table's "campfire".
local M = {title="Loot Sparkles", category="questingLeveling", defaultEnabled=false,
    searchAliases={"gameplay enhancements"},
    configDescription="Sparkles over things you can loot or gather in the world."}
addon.LootSparkles = M
addon:RegisterModule("lootSparkles", M)
-- Saved settings check (Shared/Profiles/Validation.lua).
function M.ValidateProfile(db) M.Initialize(db) end
