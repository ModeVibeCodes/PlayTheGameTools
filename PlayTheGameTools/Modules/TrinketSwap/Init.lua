local _,addon=...
if not addon.Edition or addon.Edition.name~="Forever" then return end
-- Your two trinkets on screen. A click uses whatever is worn in that slot
-- (secure button, works in combat); pointing at a slot opens a menu of the
-- trinkets in your carried bags, and picking one puts it in that slot. The
-- game doesn't change trinkets in combat, so a pick made then waits on the
-- slot and goes on when combat ends. Nothing is swapped without a pick.
-- Display, click layer and menu: Modules/TrinketSwap/Display.lua.
local M={title="Trinket Swap",category="combat",defaultEnabled=false,
    configDescription="Your two trinkets on screen. Click one to use it; point at it to swap in another from your bags.",
    searchAliases={"trinket","trinkets","swap trinkets","equip trinket","trinket menu"}}
addon.TrinketSwap=M
addon:RegisterModule("trinketSwap",M)
-- Saved settings check (Shared/Profiles/Validation.lua).
function M.ValidateProfile(db) M.Initialize(db) end
