local addonName,addon=...
if not addon.Edition or addon.Edition.name~="Forever" then return end
-- The Guild module: one switch and one Guild window with Roster and Recruit
-- tabs. It keeps the Recruitment module's ID, foreverRecruitment, because that
-- saved table holds the recruit history, statistics, whisper text and level/
-- class picks. The roster (ForeverGuildRoster.lua) saved only its switch; its
-- old foreverGuildRoster table is left where it is and read once (OnInitialize).
--
-- Recruit flow ported from the guild's standalone Play The Game Tools
-- recruiter: class x level-range Who sweeps that split capped ranges, a
-- copy-name box for the native Guild > Add Member dialog, and invite/join/
-- decline tracking from system messages.
local M={title="Guild",category="utility",defaultEnabled=false,
    configDescription="Search your guild, and find guildless players to invite.",
    -- The page header button (PlayTheGameTools_Options/Framework/Window.lua) calls OpenWindow().
    openLabel="Open Guild",
    -- The old module names and the settings that live only in the Guild window
    -- still route search here.
    searchAliases={"roster","guild roster","recruitment","guild recruitment","recruiter","recruiter window",
        "guild members","class summary","members by class","class totals","member search","roster search",
        "guild analytics","last online","guild ranks","online members",
        "whisper","whisper text","minimum level","maximum level","level range","levels per search","classes",
        "invite history","never-invite list","statistics"}}
addon.ForeverRecruitment=M
addon.ForeverGuild=M
addon:RegisterModule("foreverRecruitment",M)
-- Retired module IDs whose saved tables stay in profiles; imports may carry them.
addon.retiredModules=addon.retiredModules or {}
addon.retiredModules.foreverGuildRoster="foreverRecruitment"
-- Saved settings check (Shared/Profiles/Validation.lua).
function M.ValidateProfile(db,modules) M.AdoptRoster(db,modules);M.Initialize(db) end
