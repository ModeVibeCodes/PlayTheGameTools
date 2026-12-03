local addon = select(2, ...).addon
if not addon.Edition or addon.Edition.name~="Forever" then return end
-- The Guild settings page. The window itself is Modules/Guild/Window.lua.
local M,W,T=addon.ForeverGuild,addon.ConfigWidgets,addon.InterfaceTheme

M.PAGE_NOTE="Roster and Recruit are tabs in the Guild window. Level range, classes and invite history live on the Recruit tab, next to the results they change."

---------------------------------------------------------------------------
-- Settings page: the page header's Open Guild button (openLabel, the shared
-- header hook in PlayTheGameTools_Options/Framework/Window.lua) opens the window; everything else lives
-- there.
---------------------------------------------------------------------------
function M:CreateConfigPage(parent)
    local page=W.Page(parent,320);self.page=page

    local controls=page:Row("",48)
    table.remove(page.searchEntries) -- an empty label would be a blank search result
    local row=controls.row
    controls.rowLabel:Hide();row.divider:Hide()
    controls:ClearAllPoints();controls:SetAllPoints(row)
    local note=W.Label(controls,M.PAGE_NOTE,nil,0,-6,520,T.muted);note:SetWordWrap(true)
    function row:layoutChildren(width) note:SetWidth(width) end
    page.note=note
    -- The old module names find this page first, as "Guild > Open Guild". The
    -- result scrolls to the top and outlines the page header's Open Guild button.
    page.searchEntries[#page.searchEntries+1]={label="Open Guild",row=row,kind="setting",
        flash=function() return addon.configWindow and addon.configWindow.moduleHeader.openButton end,
        keywords={"roster","guild roster","recruitment","guild recruitment","recruiter","recruiter window"}}
    page:Finish()
    return page
end
