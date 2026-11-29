local _,addon=...
if not addon.QuickActions then return end
local Q,W=addon.QuickActions,addon.ConfigWidgets
local T=addon.InterfaceTheme

-- One scrolling page: which icons show and in what order, the keybind and
-- closing rules, then layout, look and motion. The launcher's position,
-- scale and background stay in Layout (Style card).
local ACTION_ROWS=12

local function Options(key)
    local list={}
    for _,c in ipairs(Q.CHOICES[key]) do list[#list+1]={id=c[1],label=c[2]} end
    return list
end
local function Label(key,value)
    for _,c in ipairs(Q.CHOICES[key]) do if c[1]==value then return c[2] end end
    return tostring(value)
end

function Q:CreateConfigPage(parent)
    local page=W.Page(parent,440);self.page=page
    page.quickControls={}
    local function FullRow(height)
        local c=page:Row("",height);c.rowLabel:Hide();c:ClearAllPoints();c:SetAllPoints(c.row)
        table.remove(page.searchEntries)
        return c,c.row
    end
    local function Select(label,key,keywords)
        local list=Options(key)
        local select=W.Select(page:Row(label,44,keywords),260,function() return list end,
            function() return self.db[key],Label(key,self.db[key]) end,function(v) self:SetOption(key,v);page:Refresh() end)
        page.refreshers[#page.refreshers+1]=function() select:Refresh() end
        page.quickControls[label]=select
        return select
    end
    local function Exclusive(label,key,width)
        local choices={}
        for _,c in ipairs(Q.CHOICES[key]) do choices[#choices+1]={value=c[1],label=c[2],width=width or 104} end
        local buttons,refresh=W.Exclusive(page:Row(label,48),choices,function() return self.db[key] end,
            function(v) self:SetOption(key,v);page:Refresh() end)
        page.refreshers[#page.refreshers+1]=refresh
        page.quickControls[label]=buttons
        return buttons
    end
    local function Slider(label,key,unit,scale)
        local r=Q.RANGES[key]
        local c=page:Row(label,52)
        local host=CreateFrame("Frame",nil,c);host:SetPoint("TOPLEFT",0,-2);host:SetPoint("BOTTOMRIGHT",0,2)
        page.refreshers[#page.refreshers+1]=W.Slider(host,r[1],r[2],r[3],function() return self.db[key] end,
            function(v) self:SetOption(key,v) end,unit and (" "..unit) or "",true)
        local input=host.numericInput
        if input and unit then
            local text=W.Label(host,unit,nil,0,0,40,T.secondary)
            text:ClearAllPoints();text:SetPoint("RIGHT",0,0)
            input:ClearAllPoints();input:SetPoint("RIGHT",text,"LEFT",-4,0)
            host.slider:SetPoint("RIGHT",input,"LEFT",-10,0)
            host.unitLabel=text
        end
        page.quickControls[label]=host
        return host
    end
    local function Toggles(items)
        local cells=page:ToggleGrid(items,{maxColumns=2,minimumCellWidth=220})
        for i,item in ipairs(items) do page.quickControls[item.label]=cells[i] end
        return cells
    end
    local function Toggle(label,key) return {label=label,get=function() return self.db[key] end,set=function(v) self:SetOption(key,v) end} end

    -- Actions: every available icon, plus modules that are off.
    page:Section("Actions","Shown icons open clockwise from the top in this order. Hiding an icon keeps its module on.")
    page.actionRows={}
    page.entries={}
    for i=1,ACTION_ROWS do
        local c,row=FullRow(46)
        local r={}
        r.icon=c:CreateTexture(nil,"ARTWORK");r.icon:SetSize(26,26);r.icon:SetPoint("LEFT",4,0)
        r.icon:SetTexCoord(.08,.92,.08,.92)
        r.title=W.Label(c,"",nil,40,-6,220)
        r.status=W.Label(c,"",nil,40,-24,260,T.muted)
        -- A plain holder, so the shared checkbox does not restyle this row.
        local holder=CreateFrame("Frame",nil,c);holder:SetPoint("TOPRIGHT",0,0);holder:SetPoint("BOTTOMRIGHT",0,0);holder:SetWidth(230)
        r.down=W.Button(holder,"Down",56,26,"secondary");r.down:SetPoint("RIGHT",0,0)
        r.up=W.Button(holder,"Up",56,26,"secondary");r.up:SetPoint("RIGHT",r.down,"LEFT",-6,0)
        r.show=W.Button(holder,"",30,30,"checkbox");r.show:SetPoint("RIGHT",r.up,"LEFT",-62,0)
        r.showLabel=W.Label(holder,"Show",nil,0,0,44,T.secondary);r.showLabel:ClearAllPoints();r.showLabel:SetPoint("LEFT",r.show,"RIGHT",2,0)
        r.show:SetScript("OnClick",function()
            local e=page.entries[i];if not e or not e.available then return end
            self:SetHidden(e.key,not self:IsHidden(e.key));page:Refresh()
        end)
        r.up:SetScript("OnClick",function() local e=page.entries[i];if e and self:Move(e.key,-1) then page:Refresh() end end)
        r.down:SetScript("OnClick",function() local e=page.entries[i];if e and self:Move(e.key,1) then page:Refresh() end end)
        row.visibleWhen=function() return page.entries[i]~=nil end
        page.actionRows[i]=r
    end
    page.actionsEmpty=W.Label(page:Row("No Icons",42),"Turn on Class Training, Dungeon Loot, Guild, Cooldown Profits or Profession & Food Bars to add icons.",nil,0,-8,320,T.muted)
    page.actionsEmpty:SetWordWrap(true)
    page.rows[#page.rows].visibleWhen=function() return #page.entries==0 end
    local shownCount=-1
    page.refreshers[#page.refreshers+1]=function()
        page.entries=self:Entries()
        for i,r in ipairs(page.actionRows) do
            local e=page.entries[i]
            if e then
                r.title:SetText(e.title or e.key)
                local hidden=self:IsHidden(e.key)
                r.status:SetText(e.available and (hidden and "Hidden" or "Shown") or e.reason or "Unavailable")
                r.icon:SetShown(e.texture~=nil);if e.texture then r.icon:SetTexture(e.texture) end
                r.show:SetSelected(e.available and not hidden);r.show:SetEnabled(e.available==true)
                r.up:SetEnabled(i>1);r.down:SetEnabled(i<#page.entries)
            end
        end
        if shownCount~=#page.entries then shownCount=#page.entries;page:Layout() end
    end

    page:Section("Keybind & Behavior")
    local binding=page:Row("Keybinding",44,{"bind","key","hotkey"})
    local host={set=W.Button(binding,"Set Keybinding",128,28)}
    host.set:SetPoint("LEFT")
    host.field=CreateFrame("EditBox",nil,binding)
    host.field:SetPoint("LEFT",host.set,"RIGHT",10,0);host.field:SetPoint("RIGHT");host.field:SetHeight(28)
    host.field:SetAutoFocus(false);host.field:EnableMouse(false);host.field:EnableKeyboard(false)
    host.field:SetFontObject(GameFontHighlight);host.field:SetTextInsets(8,8,0,0)
    addon.Media:BindInterfaceFont(host.field,GameFontHighlight)
    W.Texture(host.field,"InputField")
    host.set:SetScript("OnClick",function()
        if not self.active then return end
        self.binder:Capture(function(_,message) self.bindingStatus=message;page:Refresh() end)
    end)
    page.bindingControl=host
    page.clearBinding=W.Button(page:Row("Clear Keybinding",42),"Clear Keybinding",128,26,"secondary")
    page.clearBinding:SetPoint("LEFT")
    page.clearBinding:SetScript("OnClick",function()
        if not self.active then return end
        local _,message=self.binder:Save(nil);self.bindingStatus=message;page:Refresh()
    end)
    page.bindingStatus=W.Label(page:Row("Keybinding Status",42),"",nil,0,-8,320,T.secondary)
    page.bindingStatus:SetWordWrap(true)
    page.refreshers[#page.refreshers+1]=function()
        local on=self.active==true
        host.field:SetText(self.binder:Label())
        host.set:SetEnabled(on);page.clearBinding:SetEnabled(on)
        page.bindingStatus:SetText(self.bindingStatus or "Also in WoW's Key Bindings under AddOns.")
    end
    Exclusive("Keybind Opens","keyMode",110)
    Toggles({Toggle("Number Keys 1-9 Pick an Icon","numberKeys"),Toggle("Close After Using an Icon","closeOnUse"),
        Toggle("Escape Closes the Ring","closeEscape"),Toggle("Clicking Elsewhere Closes It","closeOutside"),
        Toggle("Open During Combat","openInCombat")})

    page:Section("Layout")
    Select("Shape","shape",{"ring","drawer","arc","edge"})
    Slider("Ring Icon Size","iconSize","px")
    Slider("Launcher Size","launcherSize","px")
    Slider("Ring Spacing","spacing","px")
    Exclusive("Icon Names","labels",96)

    page:Section("Appearance")
    Select("Border","border",{"outline","edge","radial"})
    Select("Border Color","borderColor",{"colour","class","gold"})
    Slider("Border Width","borderWidth","px")
    Exclusive("Icon Shape","iconShape",96)
    Select("Hover","glow",{"glow","highlight","lift"})
    Select("Open Window Marker","active",{"active","pip","dot"})
    Select("Backdrop","backdrop",{"vignette","dial","disc"})
    Select("Ring Line","ringLine",{"track","ticks","line"})
    Select("Launcher Icon","launcherIcon",{"keyring","gear","key","bag"})

    page:Section("Animation")
    Select("Open and Close","animation",{"motion","spin","cascade","bloom","fade"})
    Slider("Speed","duration","ms")
    Slider("Stagger","stagger","ms")
    Slider("Spin Amount","spin","deg")
    page.preview=W.Button(page:Row("Preview",42),"Open the Ring",128,26,"secondary")
    page.preview:SetPoint("LEFT")
    page.preview:SetScript("OnClick",function()
        if self.open then self:CloseRing() else self:Open(false) end
    end)
    page.refreshers[#page.refreshers+1]=function() page.preview:SetEnabled(self.active==true and self.count>0) end

    page:SetScript("OnShow",function() page:Refresh() end)
    page:SetScript("OnHide",function() self.binder:Cancel() end)
    page:Finish()
    return page
end
