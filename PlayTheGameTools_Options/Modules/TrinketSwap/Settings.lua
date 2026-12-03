local addon = select(2, ...).addon
if not addon.TrinketSwap then return end
local M,W,T=addon.TrinketSwap,addon.ConfigWidgets,addon.InterfaceTheme

-- One scroll: what the bar shows, how the swap menu behaves, and the way into
-- Layout. Size, opacity, text size and background are the Style card's.
function M:CreateConfigPage(parent)
    local page=W.Page(parent,480)
    self.page=page
    page.trinketControls={}
    local function Toggles(items)
        local list={}
        for _,item in ipairs(items) do
            local key=item[2]
            list[#list+1]={label=item[1],get=function() return self.db[key] end,set=function(v) self:SetOption(key,v) end}
        end
        local cells=page:ToggleGrid(list,{maxColumns=2,minimumCellWidth=200})
        for i,item in ipairs(items) do page.trinketControls[item[2]]=cells[i] end
    end

    page:Group("Bar")
    Toggles({{"Show cooldown time","showTime"},{"Tooltips","tooltips"},{"Hide out of combat","hideOutOfCombat"}})

    page:Group("Swap menu")
    local choices={}
    for _,d in ipairs(self.DIRECTIONS) do choices[#choices+1]={label=d:sub(1,1):upper()..d:sub(2),value=d,width=72} end
    local buttons,refresh=W.Exclusive(page:Row("Menu opens",48,{"direction","up","down","left","right"}),choices,
        function() return self.db.menuDirection end,function(value) self:SetOption("menuDirection",value) end)
    page.trinketControls.menuDirection=buttons
    page.refreshers[#page.refreshers+1]=refresh
    Toggles({{"Only trinkets with a Use effect","useOnly"},{"Swap after combat","queue"}})
    -- What the second switch means is not obvious from its name.
    local host=page:Row("",40)
    host.rowLabel:Hide();host:ClearAllPoints();host:SetAllPoints(host.row)
    table.remove(page.searchEntries)
    local note=W.Label(host,"A trinket you pick in combat goes on when combat ends. With Swap after combat off, the menu stays closed in combat.",nil,0,-8,420,T.muted)
    note:SetWordWrap(true)
    page.queueNote=note

    page:Group("Position and style")
    local c=page:Row("Move, resize and style on screen",44,{"layout","move","position","scale","style"})
    local edit=W.Button(c,"Open in Edit Mode",150,28)
    edit:SetPoint("LEFT",0,0)
    edit:SetScript("OnClick",function() if self.active then addon:EditElementAppearance(self.ID) end end)
    page.layoutButton=edit
    page.refreshers[#page.refreshers+1]=function() edit:SetEnabled(self.active==true) end

    -- A real notice only: shown when click-to-use can't work on this client.
    local status=W.Label(page:Row("Click to use",44),"Unavailable: this client did not provide secure action buttons.",nil,0,-4,420,T.muted)
    status:SetWordWrap(true)
    status:GetParent().row.visibleWhen=function() return self.active and self.secureAvailable==false end
    page.secureNote=status
    page:Finish()
    return page
end
