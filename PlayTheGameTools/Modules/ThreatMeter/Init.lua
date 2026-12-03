local _,addon=...
if not addon.Edition or addon.Edition.name~="Forever" then return end
-- No-frills threat list for the player's current hostile target. Reads only the
-- client's UnitDetailedThreatSituation; plain (unprotected) frames, so it is
-- safe to update, show and hide in combat. Pets are optional and off by default.
local M={title="Threat Meter",category="combat",defaultEnabled=false,
    configDescription="Threat on your current target for you and your group, with optional pets."}
addon.ThreatMeter=M
addon:RegisterModule("threatMeter",M)
-- Saved settings check (Shared/Profiles/Validation.lua).
function M.ValidateProfile(db) M.Initialize(db) end
