local _,addon=...
if not addon.Edition or addon.Edition.name~="Forever" then return end
-- Ranks profession cooldown crafts (transmutes, Mooncloth, the Salt Shaker)
-- by the gold they earn a day. Read-only: it never crafts, uses items or
-- touches protected frames.
--   Recipes and timers: C_TradeSkillUI.GetRecipeInfo/GetRecipeCooldown while
--   that profession's window is open (the Forever Professions UI reads
--   GetRecipeCooldown the same way), remembered per character. The Salt
--   Shaker is an item: C_Item.GetItemCount and C_Container.GetItemCooldown.
--   Prices: Auctionator's public API (Auctionator.API.v1), an optional
--   dependency. Without it the window lists timers only.
local M={title="Cooldown Profits",category="professions",defaultEnabled=false,openLabel="Open Cooldown Profits",
    configDescription="Ranks your profession cooldowns, like transmutes and Mooncloth, by the gold they earn a day at auction house prices."}
addon.CooldownProfits=M
addon:RegisterModule("cooldownProfits",M)
-- Saved settings check (Shared/Profiles/Validation.lua).
function M.ValidateProfile(db) M.Initialize(db) end
