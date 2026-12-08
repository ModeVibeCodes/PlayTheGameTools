local _,addon=...
if not addon.Edition or addon.Edition.name~="Forever" then return end
-- No-frills threat list for the player's current hostile target. Reads only the
-- client's UnitDetailedThreatSituation; plain (unprotected) frames, so it is
-- safe to update, show and hide in combat. Pets are optional and off by default.
local M={title="Threat Meter",category="combat",defaultEnabled=false,
    configDescription="Threat on your current target for you and your group, with optional pets.",
    searchAliases={"threat","aggro","tank"}}
addon.ThreatMeter=M
addon:RegisterModule("threatMeter",M)
-- Saved settings check (Shared/Profiles/Validation.lua).
function M.ValidateProfile(db) M.Initialize(db) end

-- Sample states for the settings preview, Test on Screen and Layout
-- (Shared/Placement/PreviewStates.lua). Samples never trigger warnings.
addon.PreviewStates:Register("threatMeter",{
    states={{id="default",label="Group Threat"},{id="warning",label="Close to Pulling"},{id="climb",label="Threat Climbing"},
        {id="solo",label="Solo"},{id="noTarget",label="No Target"}},
    previewAnimated="climb",animated={climb=true},
    -- Climbing: your threat rises from 40% past the tank's over eight seconds, then repeats.
    sample=function(mode,elapsed)
        if mode=="climb" then return {kind="group",self=40+(elapsed%10)*8} end
        if mode=="warning" then return {kind="group",self=95} end
        return {kind=mode}
    end,
})
