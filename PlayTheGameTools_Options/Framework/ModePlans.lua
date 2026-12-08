local addon = select(2, ...).addon
local W=addon.ConfigWidgets

-- Explicit presentation routes, never saved settings or gameplay categories.
-- A route names the feature a row belongs to; routed rows get the compact
-- form rhythm (PlayTheGameTools_Options/Framework/ModeLayout.lua). A missing route stays on the page as
-- built. Display styling is not on these pages: it lives in Layout.
W.ModeLayoutPlans={
    combatTimer={route=function() return "timer" end},
    foreverAutomation={route=function(row)
        return row.settingsGroupTitle or row.settingsGroup or "Quests"
    end},
    foreverQuickAccess={route=function(row)
        local section=row.section and row.section.title or ""
        return section:sub(1,4)=="Food" and "food" or "professions"
    end},
    threatMeter={route=function() return "meter" end},
    buffReminders={route=function(row) return row.section and row.section.title or "reminder" end},
    cityLabels={route=function() return "labels" end},
    enhancedExperienceBar={route=function(row)
        return row.section and row.section.title=="Session Text" and "session" or "bar"
    end},
    -- The training catalog keeps its own rows, outside these routes.
    foreverClassTraining={route=function(row)
        local section=row.section
        if not section or section.title=="Upcoming Abilities" or section.title=="Available & Known" then return end
        return section.title
    end},
    -- One feature since Campfire Monitor split out to its own page, which
    -- lays out its rows itself (PlayTheGameTools_Options/Modules/CampfireMonitor/Settings.lua).
    lootSparkles={route=function() return "sparkles" end},
    -- Guild (ID foreverRecruitment) has no settings sections: its page is a
    -- note, and the page header's Open Guild button opens the Guild window. A
    -- plan without a route only compacts the page. Guild Roster's plan left
    -- with its page (the retired foreverGuildRoster ID).
    foreverRecruitment={},
    -- Cooldown Profits: the reminder switches and a note; the ranking is the
    -- Cooldown Profits window. A plan without a route only compacts the page.
    cooldownProfits={},
    trinketSwap={route=function(row) return row.settingsGroupTitle or row.settingsGroup or "Bar" end},
    -- Quick Action Keyring: one feature per section. The collapsed Customize
    -- Look and Fine-Tune Animations sections keep their own rows (unrouted).
    quickActions={route=function(row)
        local section=row.section
        if section and section.button then return end
        return section and section.title or "ring"
    end},
    -- Optimizations: the game tweaks moved from Settings > Game, then the
    -- chat shortcuts.
    optimizations={route=function(row)
        return row.section and row.section.title=="Chat shortcuts" and "shortcuts" or "game"
    end},
    foundation={},
}
