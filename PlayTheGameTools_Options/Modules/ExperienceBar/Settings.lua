local addon = select(2, ...).addon
local M, W = addon.EnhancedExperienceBar, addon.ConfigWidgets
if not M then return end
function M:CreateConfigPage(parent)
    local page = W.Page(parent, 620); self.page = page
    local function Toggles(entries)
        local items = {}
        for _, entry in ipairs(entries) do
            local key = entry[2]
            items[#items + 1] = {label = entry[1], get = function() return self.db[key] end,
                set = function(v) self:SetOption(key, v) end}
        end
        return page:ToggleGrid(items)
    end
    page:Section("Other XP Bars")
    -- The module switch chooses the PTG bar; these hide the other bars.
    Toggles({{"Hide Blizzard XP Bar", "hideBlizzardXP"}})
    -- Only offered while Ellesmere's action bars (which own its XP bar) are loaded.
    Toggles({{"Hide Ellesmere XP Bar", "hideEllesmereXP"}})
    page.ellesmereRow = page.rows[#page.rows]
    page.ellesmereRow.visibleWhen = function() return self:EllesmereLoaded() end
    page.searchEntries[#page.searchEntries].available = page.ellesmereRow.visibleWhen
    page.refreshers[#page.refreshers + 1] = function() page:Layout() end
    -- At maximum level the bar hides itself; there is no switch for it.
    -- Texture, size, colours and each text's place and font are styled in
    -- Layout (the Style card). What the bar shows: each switch turns one piece
    -- of information on or off. Separators and the quest XP format stay saved,
    -- without a control.
    page:Section("Bar")
    -- Play The Game: the bar styled in Layout. Blizzard: Forever's own bar art
    -- (frame, 20 segments, rested marker) at Blizzard's height.
    local lookButtons, refreshLook = W.Exclusive(page:Row("Bar Look", 48, {"blizzard", "native", "style"}),
        {{label = "Play The Game", value = "ptg", width = 150}, {label = "Blizzard", value = "blizzard", width = 150}},
        function() return self.db.barLook end, function(value) self:SetOption("barLook", value) end)
    page.barLookButtons = lookButtons
    page.refreshers[#page.refreshers + 1] = refreshLook
    -- Size, texture, colours and every text's place and font live on the
    -- bar's Layout Style card; this opens Layout with that card.
    local customize = W.Button(page:Row("Size, Look & Text", 48, {"width", "height", "texture", "colour", "color",
        "font", "position", "align", "offset"}), "Customize Bar", 180, 28)
    customize:SetPoint("LEFT")
    customize:SetScript("OnClick", function() if self:CanConfigure() then addon:EditElementAppearance(self.id) end end)
    page.customizeButton = customize
    Toggles({{"Show XP percent", "showXP"}, {"Show XP amounts", "showValues"}, {"Show rested XP", "showRested"},
        {"Show quest log XP", "showQuests"}, {"Rested overlay", "showRestedOverlay"}, {"Quest log overlay", "showQuestOverlay"}})
    page:Section("Session Text")
    -- Line 1 is the time this level; line 2 holds session time and XP per hour.
    Toggles({{"Show time this level", "showLevelTime"}, {"Show session progress", "showSession"}, {"Show XP per hour", "showRate"}})
    local reset = W.Button(page:Row("Session Tracking", 48), "Reset Session", 180, 28); reset:SetPoint("LEFT")
    reset:SetScript("OnClick", function() self:ResetSession() end)
    page:Finish(); return page
end
