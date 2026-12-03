local addon = select(2, ...).addon
if not addon.BuffReminders then return end
local M,D,W=addon.BuffReminders,addon.BuffRemindersData,addon.ConfigWidgets
local T=addon.InterfaceTheme

-- The Buff Reminders page: the reminder bar builder pinned on top
-- (PlayTheGameTools_Options/Modules/BuffReminders/Builder.lua), then the selected bar's settings in
-- groups that fold like the sidebar's: Icons, Text, Glow & Sound, Reminders,
-- Visibility, Group Watcher (main display) and Bar. Groups edit the bar picked
-- in the builder; Reminders, While Resting, Hide While Mounted / Dead and the
-- group watcher are module-wide. Each reminder's own settings live in its
-- slot popout (click its icon). Every label is Title Case, one name per job.
local POS={{id="topleft",label="Top Left"},{id="topright",label="Top Right"},{id="top",label="Top"},{id="center",label="Center"},
    {id="bottomleft",label="Bottom Left"},{id="bottomright",label="Bottom Right"},{id="bottom",label="Bottom"},
    {id="below",label="Below Icon"},{id="above",label="Above Icon"}}
local GROW={{id="centerH",label="Horizontal Centered"},{id="right",label="Horizontal Right"},{id="left",label="Horizontal Left"},
    {id="centerV",label="Vertical Centered"},{id="down",label="Vertical Down"},{id="up",label="Vertical Up"}}
local OUTLINE={{id="none",label="None"},{id="outline",label="Outline"},{id="thick",label="Thick"}}
local TIME_COLOR={{id="time",label="By Time Left"},{id="single",label="One Color"}}
local STATUS_COLOR={{id="state",label="Missing / Expiring Colors"},{id="white",label="White"}}
local FIT={{id="shrink",label="Fit the Icon"},{id="reserve",label="Reserve Space"},{id="overlap",label="Let It Overlap"}}
local LABEL_TEXT={{id="short",label="MH / OH"},{id="long",label="Main Hand / Off Hand"}}
local WHEN_SHOW={{id="always",label="Always"},{id="group",label="Group"},{id="raid",label="Raid"}}

local function Find(list,value) for _,c in ipairs(list) do if c.id==value then return c.id,c.label end end;return value,tostring(value) end

function M:CreateConfigPage(parent)
    local page=W.Page(parent,440);self.page=page
    page.buffControls={}
    local builder=self:CreateBuilder(page)
    page.builder=builder
    local function Sel() return self:BuilderBar() end
    local function L() return self:BarLook(Sel()) end
    local function SetLook(key,value) self:SetLook(Sel(),key,value);page:Refresh() end
    local function Visible(predicate) page.rows[#page.rows].visibleWhen=predicate end
    local function Main() return Sel()==nil end
    local function Custom() return Sel()~=nil end
    local function Can() return self:CanConfigure() end
    -- A compact row: its label centered on the control beside it.
    local ROW,SLIDER_ROW=36,38
    local function Row(label,height,keywords)
        local c=page:Row(label,height,keywords)
        c.rowLabel:ClearAllPoints();c.rowLabel:SetPoint("LEFT",c.row,"LEFT",0,0)
        return c
    end
    local function FullRow(height)
        local c=page:Row("",height);c.rowLabel:Hide();c:ClearAllPoints();c:SetAllPoints(c.row)
        table.remove(page.searchEntries)
        return c,c.row
    end
    local function Select(label,list,get,set,keywords)
        local select=W.Select(Row(label,ROW,keywords),240,type(list)=="function" and list or function() return list end,
            function() local items=type(list)=="function" and list() or list;return Find(items,get()) end,
            function(v) set(v);page:Refresh() end)
        page.refreshers[#page.refreshers+1]=function() select:Refresh();select:SetEnabled(Can()) end
        page.buffControls[label..":"..#page.rows]=select
        return select
    end
    local function LookSelect(label,key,list,keywords) return Select(label,list,function() return L()[key] end,function(v) SetLook(key,v) end,keywords) end
    -- get/set: a module option instead of the selected bar's look.
    local function Slider(label,key,low,high,unit,get,set,keywords)
        local c=Row(label,SLIDER_ROW,keywords)
        local host=CreateFrame("Frame",nil,c);host:SetPoint("TOPLEFT",0,-2);host:SetPoint("BOTTOMRIGHT",0,2)
        page.refreshers[#page.refreshers+1]=W.Slider(host,low,high,1,get or function() return L()[key] end,
            set and function(v) set(v);page:Refresh() end or function(v) SetLook(key,v) end," "..unit,true)
        local input=host.numericInput
        if input then
            local text=W.Label(host,unit,nil,0,0,40,T.secondary)
            text:ClearAllPoints();text:SetPoint("RIGHT",0,0)
            input:ClearAllPoints();input:SetPoint("RIGHT",text,"LEFT",-4,0)
            host.slider:SetPoint("RIGHT",input,"LEFT",-10,0)
            host.unitLabel=text
        end
        page.buffControls[label..":"..key]=host
        return host
    end
    local function Toggles(items)
        local cells=page:ToggleGrid(items,{maxColumns=2,minimumCellWidth=220})
        for i,item in ipairs(items) do page.buffControls[item.label]=cells[i] end
        return cells
    end
    local function LookToggle(label,key) return {label=label,get=function() return L()[key] end,set=function(v) SetLook(key,v) end} end
    -- A row of color swatches: {key, label} pairs on the bar look.
    local function Colors(label,list)
        local c=Row(label,ROW)
        local row=c.row
        local buttons={}
        for i,p in ipairs(list) do
            local key=p[1]
            local b=self:ColorButton(c,function() return L()[key] end,function(v) SetLook(key,v) end,36)
            local text=W.Label(c,p[2],nil,0,0,120,T.secondary);text:SetWordWrap(false)
            buttons[i]={button=b,text=text}
        end
        function row:layoutChildren(width)
            local x=0
            for _,item in ipairs(buttons) do
                item.button:ClearAllPoints();item.button:SetPoint("LEFT",c,"LEFT",x,0)
                local w=item.text:GetStringWidth();if not D.Number(w,0,400) then w=60 end
                item.text:ClearAllPoints();item.text:SetPoint("LEFT",item.button,"RIGHT",6,0);item.text:SetWidth(math.ceil(w)+4)
                x=x+36+6+math.ceil(w)+18
            end
        end
        page.refreshers[#page.refreshers+1]=function() for _,item in ipairs(buttons) do item.button:Refresh();item.button:SetEnabled(Can()) end end
        page.buffControls[label..":"..list[1][1]]=buttons
        return buttons
    end
    -- Fine Tune: nudge a text one unit at a time (x right, y up), from -20 to 20.
    local function Nudge(kx,ky)
        local c=Row("Fine Tune",ROW,{"nudge","offset","move text"})
        local x=0
        local function Move(dx,dy)
            if not Can() then return end
            local look=L()
            local nx,ny=math.max(-20,math.min(20,look[kx]+dx)),math.max(-20,math.min(20,look[ky]+dy))
            if nx~=look[kx] then self:SetLook(Sel(),kx,nx) end
            if ny~=look[ky] then self:SetLook(Sel(),ky,ny) end
            page:Refresh()
        end
        local buttons={}
        for _,spec in ipairs({{"<",-1,0,"Move Left"},{"^",0,1,"Move Up"},{"v",0,-1,"Move Down"},{">",1,0,"Move Right"}}) do
            local b=W.Button(c,spec[1],26,24,"secondary");b:SetPoint("LEFT",x,0);x=x+30
            b:SetScript("OnClick",function() Move(spec[2],spec[3]) end)
            b:HookScript("OnEnter",function() if GameTooltip then GameTooltip:SetOwner(b,"ANCHOR_TOP");GameTooltip:SetText(spec[4]);GameTooltip:Show() end end)
            b:HookScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
            buttons[#buttons+1]=b
        end
        local readout=W.Label(c,"",nil,0,0,90,T.secondary);readout:ClearAllPoints();readout:SetPoint("LEFT",x+6,0)
        local reset=W.Button(c,"Reset",52,24,"secondary");reset:SetPoint("LEFT",x+100,0)
        reset:SetScript("OnClick",function() if Can() then self:SetLook(Sel(),kx,0);self:SetLook(Sel(),ky,0);page:Refresh() end end)
        page.refreshers[#page.refreshers+1]=function()
            local look=L()
            readout:SetText("X "..look[kx]..", Y "..look[ky])
            for _,b in ipairs(buttons) do b:SetEnabled(Can()) end
            reset:SetEnabled(Can() and (look[kx]~=0 or look[ky]~=0))
        end
        page.buffControls["Fine Tune:"..kx]={buttons=buttons,readout=readout,reset=reset}
    end

    -- Three tabs, one scroll each: General, Icon and Text (Shared/Kit/Pages.lua
    -- page:SelectTab). Sections still fold; tighter gaps between them.
    page.sectionGap=18

    -- Icon --------------------------------------------------------------------------
    page.activeTab="icon"
    page:Section("Icons",nil,"fold")
    Slider("Width","iconWidth",D.lookRanges.iconWidth[1],D.lookRanges.iconWidth[2],"px")
    Slider("Height","iconHeight",D.lookRanges.iconHeight[1],D.lookRanges.iconHeight[2],"px")
    Slider("Spacing","spacing",D.lookRanges.spacing[1],D.lookRanges.spacing[2],"px")
    LookSelect("Grow","grow",GROW,{"growth","direction","vertical","horizontal"})
    LookSelect("Menus Open","menuDirection",{{id="up",label="Up"},{id="down",label="Down"},{id="left",label="Left"},{id="right",label="Right"}},{"menu","corner tab"})
    page:Section("Border",nil,"fold")
    LookSelect("Border Style","borderStyle",function()
        local out={{id="solid",label="Solid"}}
        for _,b in ipairs(addon.Media:GetBorders()) do if b.key:sub(1,6)=="media:" then out[#out+1]={id=b.key,label=b.label} end end
        return out
    end,{"border","sharedmedia"})
    Slider("Border Size","borderSize",D.lookRanges.borderSize[1],D.lookRanges.borderSize[2],"px")
    Toggles({LookToggle("Show Fine Border","fineBorder")})
    Colors("Border Colors",{{"colorMissing","Missing"},{"colorExpiring","Expiring"},{"colorFine","Fine"}})

    -- Text --------------------------------------------------------------------------
    page.activeTab="text"
    page:Section("Text",nil,"fold")
    LookSelect("Font","timerFont",function()
        local out={}
        for _,f in ipairs(addon.Media:GetFonts()) do out[#out+1]={id=f.media and ("media:"..f.media) or f.key,label=f.label} end
        return out
    end,{"font","sharedmedia"})
    LookSelect("Outline","timerOutline",OUTLINE)
    page:Section("Time Text",nil,"fold")
    Toggles({LookToggle("Show Time","timeShown")})
    Slider("Size","timerSize",D.lookRanges.timerSize[1],D.lookRanges.timerSize[2],"px")
    LookSelect("Position","timer",POS,{"time position","timer"})
    Nudge("timerX","timerY")
    LookSelect("Color","timerColor",TIME_COLOR,{"time color","timer color"})
    Colors("Colors",{{"timeShort","2 Min or Less"},{"timeMid","5 Min or Less"},{"timeLong","Longer"}})
    Visible(function() return L().timerColor=="time" end)
    Colors("Time Color",{{"timeColor","Time"}})
    Visible(function() return L().timerColor=="single" end)
    page:Section("Charge Text",nil,"fold")
    Toggles({LookToggle("Show Charges","chargesShown")})
    Slider("Size","chargeSize",D.lookRanges.chargeSize[1],D.lookRanges.chargeSize[2],"px")
    LookSelect("Position","chargePosition",POS,{"charges position","count"})
    Nudge("chargeX","chargeY")
    Colors("Color",{{"chargeColor","Charges"}})
    page:Section("State Text",nil,"fold")
    Toggles({LookToggle("Show State Text","statusText")})
    Slider("Size","statusSize",D.lookRanges.statusSize[1],D.lookRanges.statusSize[2],"px")
    LookSelect("Position","statusPosition",POS,{"status position","missing text"})
    Nudge("statusX","statusY")
    LookSelect("Wider Than Icon","statusFit",FIT,{"shrink","fit"})
    LookSelect("Color","statusColor",STATUS_COLOR,{"status color"})
    Colors("Colors",{{"statusMissing","Missing"},{"statusExpiring","Expiring"}})
    Visible(function() return L().statusColor=="state" end)
    page:Section("Hand Labels",nil,"fold")
    Toggles({LookToggle("Show Hand Labels","labels")})
    LookSelect("Label Text","labelStyle",LABEL_TEXT,{"mh","oh","main hand"})
    Slider("Size","labelSize",D.lookRanges.labelSize[1],D.lookRanges.labelSize[2],"px")
    LookSelect("Position","labelPosition",POS,{"label position"})
    Nudge("labelX","labelY")
    Colors("Color",{{"labelColor","MH / OH"}})

    -- General -----------------------------------------------------------------------
    page.activeTab="general"
    -- Bar ---------------------------------------------------------------------------
    page:Section("Bar",nil,"fold")
    local nameHost=Row("Bar Name",ROW,{"rename bar"});Visible(Custom)
    local name=CreateFrame("EditBox",nil,nameHost.row);name:SetSize(240,26)
    -- The field sits right after its label, not in the control column.
    local nameRow=nameHost.row
    local nameLayout=nameRow.layoutChildren
    function nameRow:layoutChildren(width)
        if nameLayout then nameLayout(self,width) end
        local w=nameHost.rowLabel:GetStringWidth()
        if not D.Number(w,1,400) then w=64 end
        name:ClearAllPoints();name:SetPoint("LEFT",self,"LEFT",math.ceil(w)+14,0)
    end
    name:SetPoint("LEFT",nameRow,"LEFT",78,0)
    name:SetAutoFocus(false);name:SetMaxLetters(D.MAX_NAME);name:SetFontObject(GameFontHighlight);name:SetTextInsets(8,8,0,0)
    addon.Media:BindInterfaceFont(name,GameFontHighlight);W.Texture(name,"InputField")
    name:SetScript("OnEscapePressed",function(box) box:ClearFocus() end)
    local function SaveName(box)
        local bar=Sel() and self:FindBar(Sel())
        if bar and box:GetText()~=bar.name then self:SetBarOption(bar.id,"name",box:GetText() or "") end
    end
    name:SetScript("OnEnterPressed",function(box) SaveName(box);box:ClearFocus();page:Refresh() end)
    name:SetScript("OnEditFocusLost",function(box) SaveName(box);page:Refresh() end)
    page.customName=name
    page.refreshers[#page.refreshers+1]=function()
        local bar=Sel() and self:FindBar(Sel())
        if bar and not name:HasFocus() then name:SetText(bar.name) end
        name:SetEnabled(Can())
    end
    -- Shows the bar's name above its icons on screen.
    Toggles({LookToggle("Show Bar Title","title")});Visible(Custom)
    Select("Show As",{{id="icons",label="Icons"},{id="text",label="Text"}},function() return self.db.mode=="text" and "text" or "icons" end,
        function(v) self:SetOption("mode",v) end,{"text mode","icons"})
    Visible(Main)
    local ac,arow=FullRow(40)
    local buttons={}
    local function Action(text,width,fn)
        local b=W.Button(ac,text,width,28);buttons[#buttons+1]=b
        b:SetScript("OnClick",function() if Can() then fn(b) end;page:Refresh() end)
        page.searchEntries[#page.searchEntries+1]={label=text,section=page.activeSection,row=arow,kind="setting"}
        return b
    end
    local useDefault=Action("Use Bar Default",150,function()
        if self:UseBarDefault(Sel()) then builder:Status("Bar Default applied. Each icon's own settings are kept.") end
    end)
    local layout=Action("Move in Layout",140,function()
        local id=Sel() and (self.BAR_PREFIX..Sel()) or self.MAIN_ID
        if addon.EditElementAppearance then addon:EditElementAppearance(id) end
    end)
    local toggle=Action("Turn Bar Off",130,function()
        local bar=Sel() and self:FindBar(Sel())
        if bar then self:SetBarOption(bar.id,"enabled",not bar.enabled) end
    end)
    local delete=Action("Delete Bar",150,function()
        local bar=Sel() and self:FindBar(Sel())
        if not bar then return end
        -- Asks once more in place: the second click deletes.
        if page.customConfirm~=bar.id then page.customConfirm=bar.id;return end
        page.customConfirm=nil
        local barName=self:BarName(bar)
        if self:DeleteBar(bar.id) then
            self.builderBarId=nil
            builder:Status("Deleted "..barName..". Its built-in reminders are back on the main display.")
        end
    end)
    function arow:layoutChildren(width)
        local x,y=0,-6
        for _,b in ipairs(buttons) do
            if b:IsShown() then
                local w=b:GetWidth()
                if x>0 and x+w>width then x=0;y=y-34 end
                b:ClearAllPoints();b:SetPoint("TOPLEFT",x,y);x=x+w+8
            end
        end
        self:SetHeight(-y+34)
    end
    page.customActions={useDefault=useDefault,layout=layout,toggle=toggle,delete=delete}
    page.refreshers[#page.refreshers+1]=function()
        local bar=Sel() and self:FindBar(Sel())
        local can=Can()
        if not bar or page.customConfirm~=bar.id then page.customConfirm=nil end
        useDefault:SetEnabled(can);layout:SetEnabled(can and self.active==true and (not bar or self:BarApplies(bar)))
        toggle:SetShown(bar~=nil);delete:SetShown(bar~=nil)
        toggle:SetEnabled(can);delete:SetEnabled(can)
        toggle.label:SetText(bar and not bar.enabled and "Turn Bar On" or "Turn Bar Off")
        delete.label:SetText(page.customConfirm and "Click Again to Delete" or "Delete Bar")
    end

    -- Reminders (module-wide) -------------------------------------------------------
    page:Section("Reminders",nil,"fold")
    local function Option(label,key) return {label=label,get=function() return self.db[key] end,set=function(v) self:SetOption(key,v) end} end
    Toggles({Option("Time Reminder","timeReminder"),Option("Charge Reminder","chargeReminder"),
        Option("Left-Click Reapplies","click"),Option("Right-Click Dismisses","dismiss"),Option("Left-Click Makes One","craft")})
    Select("Warn Before Expiry",function() return self.WarnList(false) end,function() return self.db.warnMinutes end,function(v) self:SetOption("warnMinutes",v) end,{"threshold","time left"})
    Select("Can't Apply It",{{id="dim",label="Dim the Reminder"},{id="hide",label="Hide the Reminder"}},function() return self.db.cant end,function(v) self:SetOption("cant",v) end,{"resources","reagents","mana"})
    if (self.class or self:PlayerClass())=="SHAMAN" then
        Select("Several Totems Missing",{{id="each",label="Show Each by Name"},{id="one",label="One Totems Missing Icon"}},function() return self.db.totemMode end,function(v) self:SetOption("totemMode",v) end,{"totem","totems"})
    end
    if (self.class or self:PlayerClass())=="ROGUE" then
        -- Poisons' own defaults; a poison's slot can still set its own.
        Slider("Poison Warn Before Expiry","poisonWarn",D.ranges.poisonWarn[1],D.ranges.poisonWarn[2],"min",
            function() return self.db.poisonWarn end,function(v) self:SetOption("poisonWarn",v) end,{"poison","threshold"})
        Slider("Poison Warn at Charges","poisonCharges",D.ranges.poisonCharges[1],D.ranges.poisonCharges[2],"charges",
            function() return self.db.poisonCharges end,function(v) self:SetOption("poisonCharges",v) end,{"poison","charges"})
    end
    if (self.class or self:PlayerClass())=="WARLOCK" then
        Toggles({Option("Soulstone When Solo","soulstoneSolo")})
    end
    local rc=FullRow(40)
    local restore=W.Button(rc,"Restore Dismissed",170,28);restore:SetPoint("TOPLEFT",0,-6)
    restore:SetScript("OnClick",function() if Can() then self:RestoreDismissed();page:Refresh() end end)
    page.searchEntries[#page.searchEntries+1]={label="Restore Dismissed",section=page.activeSection,row=rc.row,kind="setting"}
    page.refreshers[#page.refreshers+1]=function() restore:SetEnabled(self.active==true and next(self.dismissed or {})~=nil) end
    page.lookButtons={restore}

    -- A real notice only: shown when click-to-reapply can't work on this client.
    local note=W.Label(page:Row("Click to Reapply",44),"Unavailable: this client did not provide secure action buttons.",nil,0,-4,420,T.muted)
    note:SetWordWrap(true)
    note:GetParent().row.visibleWhen=function() return self.active and self.db.click and self.secureAvailable==false end
    page.secureNote=note

    -- Glow & Sound -------------------------------------------------------------------
    page:Section("Glow & Sound",nil,"fold")
    Select("Glow",self.GLOW_LIST,function() local look=L();return look.glow and look.glowBelow or "off" end,function(v)
        if v=="off" then self:SetLook(Sel(),"glow",false) else self:SetLook(Sel(),"glow",true);self:SetLook(Sel(),"glowBelow",v) end
    end,{"glow","expiring"})
    Select("Glow Style",function() return self:GlowStyles() end,function() return L().glowStyle end,function(v) self:SetLook(Sel(),"glowStyle",v) end)
    Visible(function() return L().glow end)
    Colors("Glow Color",{{"glowColor","Glow"}})
    Visible(function() return L().glow end)
    Select("Sound",function() return self:SoundChoices() end,function() return L().soundName end,function(v) self:SetLook(Sel(),"soundName",v) end,{"sound","alert"})

    -- Visibility ------------------------------------------------------------------
    page:Section("Visibility",nil,"fold")
    Select("When to Show",WHEN_SHOW,function() local bar=Sel() and self:FindBar(Sel());return bar and bar.group or "always" end,
        function(v) if Sel() then self:SetBarOption(Sel(),"group",v) end end,{"group size","party","raid"})
    Visible(Custom)
    local classes={}
    for _,class in ipairs(D.CLASS_LIST) do
        classes[#classes+1]={label=D.CLASS_NAMES[class],keywords={"classes","show for"},
            get=function() local bar=Sel() and self:FindBar(Sel());return bar~=nil and bar.classes[class]==true end,
            set=function(v) if Sel() then self:SetBarClass(Sel(),class,v) end end}
    end
    page:Group("Classes",{rule=true});Visible(Custom)
    page.customClasses=W.Chips(page,classes);Visible(Custom)
    local nc=FullRow(24);Visible(Custom)
    W.Label(nc,"None chosen: the bar shows for every class.",nil,0,-4,400,T.muted)
    Select("While Resting",{{id="show",label="Show"},{id="hide",label="Hide"},{id="only",label="Only While Resting"}},function() return self.db.resting end,function(v) self:SetOption("resting",v) end,{"rested","city","inn"})
    Toggles({Option("Hide While Mounted","hideMounted"),Option("Hide While Dead","hideDead")})

    -- Group Watcher (main display) -------------------------------------------------
    page:Section("Group Watcher",nil,"fold")
    Toggles({Option("Watch My Buffs on Group Members","watchGroup")});Visible(Main)
    Select("Watcher Shows",{{id="icons",label="Icons with Names"},{id="list",label="List"}},function() return self.db.watchMode end,function(v) self:SetOption("watchMode",v) end,{"group watcher","party","raid"})
    Visible(function() return Main() and self.db.watchGroup end)
    local gc=FullRow(40);Visible(Main)
    local customize=W.Button(gc,"Customize Group Watcher",210,28);customize:SetPoint("TOPLEFT",0,-6)
    customize:SetScript("OnClick",function() if Can() and addon.EditElementAppearance then addon:EditElementAppearance(self.GROUP_ID) end end)
    page.searchEntries[#page.searchEntries+1]={label="Customize Group Watcher",section=page.activeSection,row=gc.row,kind="setting"}
    page.refreshers[#page.refreshers+1]=function() customize:SetEnabled(self.active==true and self:GroupApplies()) end


    -- Search: every reminder opens its slot in the builder.
    local reminders={title="Reminder Bars"}
    for _,b in ipairs(D.buffs) do
        if b.class=="ALL" or b.class==(self.class or self:PlayerClass()) then
            local buff=b
            local keywords={b.short}
            if b.choice then keywords[#keywords+1]="to cast" end
            page.searchEntries[#page.searchEntries+1]={label=b.name,keywords=keywords,section=reminders,kind="setting",
                onReveal=function() self:RevealReminder(buff.key) end}
        end
    end
    page:SetScript("OnHide",function() if builder then builder:CloseAll() end end)
    -- The tab strip sits under the builder, above the scroll (placed by the builder's Layout).
    local strip=CreateFrame("Frame",nil,page);strip:SetHeight(26)
    strip.line=W.Fill(strip,T.line,"BORDER");strip.line:ClearAllPoints();strip.line:SetPoint("BOTTOMLEFT");strip.line:SetPoint("BOTTOMRIGHT");strip.line:SetHeight(1)
    strip.buttons={}
    for i,tab in ipairs({{"general","General"},{"icon","Icon"},{"text","Text"}}) do
        local b=W.Button(strip,tab[2],92,24,"tab");b.id=tab[1]
        b:SetPoint("BOTTOMLEFT",(i-1)*96,1)
        b:SetScript("OnClick",function() self.configTab=b.id;page:SelectTab(b.id) end)
        strip.buttons[i]=b
    end
    page.tabStrip=strip
    page.onTabChanged=function(id) for _,b in ipairs(strip.buttons) do b:SetSelected(b.id==id) end end
    page:Finish()
    page:SelectTab(self.configTab or "general")
    -- Groups' visibility depends on the selected bar: lay out again on refresh.
    page.refreshers[#page.refreshers+1]=function() page:Layout() end
    return page
end

-- A search hit on a reminder: select the bar it is on and open its slot.
function M:RevealReminder(key)
    local builder=self.builderView
    if not builder then return end
    local placed=self:Placement({kind="builtin",key=key})
    self.builderBarId=placed and placed.id or nil
    self.page:Refresh()
    for i,k in ipairs(self:BarKeys(self.builderBarId)) do
        if k==key then
            local anchor=builder.host.icons[i]
            if anchor and anchor:IsShown() then builder.slotTab="application";builder:OpenSlot(i,anchor) end
            return
        end
    end
    builder:Status((self.SpecByKey and self:SpecByKey(key) and self:SpecByKey(key).name or key).." is off. Add it with +.")
end
