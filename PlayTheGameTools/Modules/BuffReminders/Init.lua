local _,addon=...
if not addon.Edition or addon.Edition.name~="Forever" then return end
local D=addon.BuffRemindersData
-- Buff Reminders: warns when your class buffs, poisons, imbues, totems, group
-- buffs or food are missing or about to run out.
-- Forever hides aura data from addons in combat (SecretWhenUnitAuraRestricted),
-- so buffs are read out of combat and their stored end times keep counting
-- down through combat. Deaths, your own casts, totem slots, weapon enchants and
-- resources stay readable in combat and keep the estimate honest. The display
-- is a plain frame; click-to-reapply lives in Secure.lua.
local M={title="Buff Reminders",category="buffsReminders",defaultEnabled=false,Data=D,Initialize=D.Initialize,
    configDescription="Warns when your class buffs, poisons, imbues, totems, group buffs or food are missing or about to run out.",
    searchAliases={"buff reminder","buffs","blessings","totems","poisons","imbues","soulstone","food buff","well fed","reminders","carrot","mount speed"}}
addon.BuffReminders=M
addon:RegisterModule("buffReminders",M)
-- Rogue Tools (foreverRogue) was retired into Buff Reminders. Its saved table
-- stays in profiles, unread after the one-time adoption, and old exports import.
addon.retiredModules=addon.retiredModules or {}
addon.retiredModules.foreverRogue="buffReminders"
-- Saved settings check (Shared/Profiles/Validation.lua).
function M.ValidateProfile(db,modules) D.AdoptRogue(db,modules);D.Initialize(db) end
