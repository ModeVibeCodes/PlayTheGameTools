local _, addon = ...
-- Deliberately separate settings: dormant Retail Automation opt-ins stay dormant.
local M = { title = "Automation", category = "utility", defaultEnabled = false }
addon.ForeverAutomation = M
addon:RegisterModule("foreverAutomation", M)
-- Saved settings check (Shared/Profiles/Validation.lua).
function M.ValidateProfile(db)
    local V=addon.ProfileValidation
    V.Choice(db.bypassModifier,{shift=true,ctrl=true,alt=true},"bypassModifier")
    V.Bounds(db.maxRepairCostPercent,5,100,"maxRepairCostPercent")
    assert(db.maxRepairCostPercent%5==0,"Invalid repair percentage increment.")
end
