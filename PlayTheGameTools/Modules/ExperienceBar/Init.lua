local _, addon = ...
if not addon.Edition or addon.Edition.name ~= "Forever" then return end
local M = { title = "Experience Bar", category = "questingLeveling", defaultEnabled = false,
    searchAliases = {"enhanced experience bar", "xp bar"},
    description = "Experience, rested pool, total quest log rewards and session progress.", supportsAnchoring = true }
addon.EnhancedExperienceBar = M
addon:RegisterModule("enhancedExperienceBar", M)
-- Saved settings check (Shared/Profiles/Validation.lua).
function M.ValidateProfile(db) M.Initialize(db) end
