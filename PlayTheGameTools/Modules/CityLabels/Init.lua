local _,addon=...
if not addon.Edition or addon.Edition.name~="Forever" then return end
-- World map labels for trainers and town services. Locations come from the
-- bundled Efficient Games data (CityLabelsData.lua), with Classic spawn
-- positions (CityLabelsClassicData.lua) where Efficient Games has none yet.
-- Nothing is recorded or saved besides these display preferences. Drawing
-- lives in CityLabelsMap.lua.
local M={title="Map Labels",category="utility",defaultEnabled=false,
    searchAliases={"points of interest labels","city labels"},
    configDescription="Trainers, banks, inns, flight masters and other services labeled on your world map."}
addon.CityLabels=M
addon:RegisterModule("cityLabels",M)
-- Saved settings check (Shared/Profiles/Validation.lua).
function M.ValidateProfile(db) M.Initialize(db) end
