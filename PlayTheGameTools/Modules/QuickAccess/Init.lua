local _,addon=...
if not addon.Edition or addon.Edition.name~="Forever" then return end
local M={title="Profession & Food Bars",category="professions",defaultEnabled=false,
    searchAliases={"quick access bars","profession bar","food bar"},
    configDescription="Movable profession shortcuts and an out-of-combat food bar."}
addon.ForeverQuickAccess=M
addon:RegisterModule("foreverQuickAccess",M)
-- Saved settings check (Shared/Profiles/Validation.lua).
function M.ValidateProfile(db) addon.ForeverQuickAccessData.Initialize(db) end
