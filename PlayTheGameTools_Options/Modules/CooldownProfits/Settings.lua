local addon = select(2, ...).addon
if not addon.Edition or addon.Edition.name~="Forever" then return end
-- The Cooldown Profits settings page. The window is Modules/CooldownProfits/Window.lua.
local M,W,T=addon.CooldownProfits,addon.ConfigWidgets,addon.InterfaceTheme

M.PAGE_NOTE="Prices come from Auctionator. Scan the auction house with Auctionator and the window updates. Open each profession window once so the window knows your recipes and their timers."

---------------------------------------------------------------------------
-- Settings page: the page header's Open Cooldown Profits button (openLabel)
-- opens the window; the page holds only the reminder.
---------------------------------------------------------------------------
function M:CreateConfigPage(parent)
    local page=W.Page(parent,480);self.page=page
    page:Section("Reminders")
    page:ToggleGrid({{label="Tell me when a cooldown is ready",get=function() return self.db.remind end,
        set=function(v) self:SetOption("remind",v) end}},{maxColumns=1,minimumCellWidth=320})
    page:ToggleGrid({{label="Only for the most profitable one",get=function() return self.db.remindBest end,
        set=function(v) self:SetOption("remindBest",v) end}},{maxColumns=1,minimumCellWidth=320})
    local bestRow=page.rows[#page.rows]
    bestRow.visibleWhen=function() return self.db.remind end
    page.searchEntries[#page.searchEntries].available=bestRow.visibleWhen
    page.refreshers[#page.refreshers+1]=function() page:Layout() end

    page:Section("Prices")
    local controls=page:Row("",64)
    table.remove(page.searchEntries) -- an empty label would be a blank search result
    local row=controls.row
    controls.rowLabel:Hide();row.divider:Hide()
    controls:ClearAllPoints();controls:SetAllPoints(row)
    local note=W.Label(controls,M.PAGE_NOTE,nil,0,-6,520,T.muted);note:SetWordWrap(true)
    function row:layoutChildren(width) note:SetWidth(width) end
    page.note=note
    page.searchEntries[#page.searchEntries+1]={label="Open Cooldown Profits",row=row,kind="setting",
        flash=function() return addon.configWindow and addon.configWindow.moduleHeader.openButton end,
        keywords={"transmute","arcanite","mooncloth","salt shaker","auctionator","profession cooldowns","profit"}}
    page:Finish()
    return page
end
