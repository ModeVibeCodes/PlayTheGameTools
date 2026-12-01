local _,addon=...
if not addon.BuffReminders then return end
local M,D,W=addon.BuffReminders,addon.BuffRemindersData,addon.ConfigWidgets
local T=addon.InterfaceTheme

-- The Custom Bars section of the Buff Reminders page: Create New Reminder Bar
-- or Create from Preset, a tab per bar, the bar's box of reminders with a +
-- that lists every reminder there is (or takes a dropped spell or item), the
-- picked reminder's settings right under the bar, and the bar's own settings
-- grouped below (Bar, When and where, Look and actions).
-- Reminders placed in another bar stay in the list, greyed and marked
-- "Already placed in <bar>". Every control is out of combat only.
local SLOT,PICKS,ROW=40,9,24
local QUESTION=134400
local CHECK_LIST={{id="self",label="You"},{id="members",label="Each group member"},{id="one",label="One person in the group"}}
local APPLIES={{id="self",label="You"},{id="main",label="Main-hand weapon"},{id="off",label="Off-hand weapon"}}
local ONOFF={{id=true,label="On"},{id=false,label="Off"}}
local WHEN_LIST={{id="needed",label="When Needed"},{id="neededOOC",label="When Needed (OOC)"},
    {id="alwaysOOC",label="Always Outside Combat"},{id="always",label="Always, Including Combat"}}
local SHOW_LIST={{id="always",label="Always"},{id="group",label="Only in a group"},{id="raid",label="Only in a raid"}}
local PLACE_LABELS={world="Open World",dungeon="Dungeons",raid="Raids",battleground="Battlegrounds"}
local CHOICE_TITLES={blessing="Blessing to cast",paladinAura="Aura to cast",aspect="Aspect to cast",imbue="Imbue to cast",
    shield="Shield to cast",armor="Armor to cast",demon="Demon to summon",poisonMain="Main-hand poison",poisonOff="Off-hand poison",stone="Stone to use"}
local function WarnList()
    local out={}
    for _,v in ipairs(D.WARN_CHOICES) do out[#out+1]={id=v,label=v==0 and "Automatic (25%, up to 5 min)" or (v.." min before")} end
    return out
end
local function Find(list,value) for _,c in ipairs(list) do if c.id==value then return c.id,c.label end end;return value,tostring(value) end

-- The bar being edited: the page remembers it for this session.
function M:SelectedBar()
    local custom=self:CustomDB()
    if not custom or #custom.bars==0 then return nil end
    local bar=self.customSelected and self:FindBar(self.customSelected)
    if not bar then bar=custom.bars[1];self.customSelected=bar.id end
    return bar
end

local function EditBox(parent,width,letters)
    local box=CreateFrame("EditBox",nil,parent);box:SetSize(width,26)
    box:SetAutoFocus(false);box:SetMaxLetters(letters or 32);box:SetFontObject(GameFontHighlight);box:SetTextInsets(8,8,0,0)
    addon.Media:BindInterfaceFont(box,GameFontHighlight);W.Texture(box,"InputField")
    box:SetScript("OnEscapePressed",function(b) b:ClearFocus() end)
    return box
end

-- A square reminder slot with its icon, a 1px edge and a selection mark.
local function Slot(parent)
    local b=CreateFrame("Button",nil,parent);b:SetSize(SLOT,SLOT);b:RegisterForClicks("LeftButtonUp")
    b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetPoint("TOPLEFT",1,-1);b.icon:SetPoint("BOTTOMRIGHT",-1,1);b.icon:SetTexCoord(.07,.93,.07,.93)
    b.edges={};for i=1,4 do b.edges[i]=b:CreateTexture(nil,"OVERLAY") end
    b.text=b:CreateFontString(nil,"OVERLAY","GameFontHighlightLarge");b.text:SetPoint("CENTER")
    b.kind=b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall");b.kind:SetPoint("TOPLEFT",2,-1)
    b:SetScript("OnEnter",function()
        if GameTooltip and b.tip then GameTooltip:SetOwner(b,"ANCHOR_RIGHT");GameTooltip:SetText(b.tip);if b.tipLine then GameTooltip:AddLine(b.tipLine,.8,.85,.9,true) end;GameTooltip:Show() end
    end)
    b:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
    function b:Edge(color,size) M.EdgeColor(self,color,1,size or 1) end
    return b
end

-- One row of the reminder list: icon, name and where it is now.
local function PickRow(parent,width)
    local b=W.Button(parent,"",width,ROW,"tab")
    b.label:ClearAllPoints();b.label:SetPoint("LEFT",b,"LEFT",32,0);b.label:SetPoint("RIGHT",b,"RIGHT",-170,0)
    b.label:SetJustifyH("LEFT");b.label:SetWordWrap(false)
    b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetSize(ROW-4,ROW-4);b.icon:SetPoint("LEFT",6,0);b.icon:SetTexCoord(.07,.93,.07,.93)
    b.where=W.Label(b,"",nil,0,0,160,T.muted);b.where:ClearAllPoints();b.where:SetPoint("RIGHT",b,"RIGHT",-8,0);b.where:SetJustifyH("RIGHT");b.where:SetWordWrap(false)
    b.heading=W.Label(parent,"",nil,0,0,width,T.secondary)
    return b
end

local function BuildMaker(self,page,host,row)
    local ed=CreateFrame("Frame",nil,host);ed:SetAllPoints(host)
    page.customEditor=ed
    ed.picking,ed.offset,ed.sel=false,0,nil
    -- Bar tabs
    ed.tabs={}
    for i=1,D.MAX_BARS do
        local b=W.Button(ed,"",120,26,"choice")
        b:SetScript("OnClick",function()
            if not b.barId then return end
            self.customSelected,ed.sel,ed.picking,ed.status,ed.confirm=b.barId,nil,false,nil,nil;page:Refresh()
        end)
        ed.tabs[i]=b
    end
    -- The bar's box
    ed.box=CreateFrame("Button",nil,ed);ed.box:RegisterForClicks("LeftButtonUp")
    ed.boxFill=W.Fill(ed.box,T.surface,"BACKGROUND");ed.boxLine=W.Outline(ed.box,T.line,"BORDER")
    ed.slots={}
    for i=1,D.MAX_ENTRIES do
        local s=Slot(ed.box)
        s:SetScript("OnClick",function() ed.sel,ed.picking,ed.status=i,false,nil;page:Refresh() end)
        ed.slots[i]=s
    end
    ed.plus=Slot(ed.box);ed.plus.text:SetText("+");ed.plus.icon:SetColorTexture(.1,.11,.13,1)
    ed.plus.tip="Add a reminder";ed.plus.tipLine="Click to choose from every reminder, or drop a spell or item here."
    ed.boxHint=W.Label(ed.box,"Click + to choose a reminder, or drop a spell or item here.",nil,0,0,300,T.muted)
    local function Drop()
        local bar=self:SelectedBar()
        local entry=bar and self:EntryFromCursor()
        if not bar or not entry then ed.status="Drag a spell or item here.";page:Refresh();return end
        ed:Add(entry)
        if type(ClearCursor)=="function" then pcall(ClearCursor) end
    end
    ed.plus:SetScript("OnReceiveDrag",Drop);ed.box:SetScript("OnReceiveDrag",Drop)
    ed.plus:SetScript("OnClick",function()
        if self:EntryFromCursor() then Drop();return end
        ed.picking,ed.sel,ed.status,ed.offset=not ed.picking,nil,nil,0;page:Refresh()
    end)
    ed.statusText=W.Label(ed,"",nil,0,0,400,T.secondary);ed.statusText:SetWordWrap(true)

    -- Reminder list
    ed.list=CreateFrame("Frame",nil,ed)
    ed.listTitle=W.Label(ed.list,"",nil,0,0,400,T.muted);ed.listTitle:SetWordWrap(true)
    ed.picks={}
    for i=1,PICKS do
        local b=PickRow(ed.list,400)
        b:SetScript("OnClick",function()
            local item=b.item
            if not item or item.header then return end
            if item.status=="placed" then ed.status=item.info.label.." is already placed in "..item.placedIn..". Remove it there first.";page:Refresh();return end
            if item.status=="here" then ed.status=item.info.label.." is already on this bar.";page:Refresh();return end
            ed:Add(item.entry)
        end)
        b:SetScript("OnEnter",function()
            local item=b.item
            if not GameTooltip or not item or item.header then return end
            GameTooltip:SetOwner(b,"ANCHOR_RIGHT");GameTooltip:SetText(item.info.label)
            if item.info.sub then GameTooltip:AddLine(item.info.sub,1,1,1,true) end
            if item.status=="placed" then GameTooltip:AddLine("Already placed in "..item.placedIn..".",.9,.74,.26,true)
            elseif item.status=="here" then GameTooltip:AddLine("On this bar.",.6,.8,.6,true)
            elseif item.status=="main" then GameTooltip:AddLine("Now on the main Buff Reminders display. Adding it moves it here.",.8,.85,.9,true)
            else GameTooltip:AddLine("Adds it as a custom reminder.",.8,.85,.9,true) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
        ed.picks[i]=b
    end
    ed.prev=W.Button(ed.list,"Previous",84,24,"secondary");ed.next=W.Button(ed.list,"Next",84,24,"secondary")
    ed.pageLabel=W.Label(ed.list,"",nil,0,0,120,T.muted)
    ed.prev:SetScript("OnClick",function() ed.offset=math.max(0,ed.offset-PICKS);page:Refresh() end)
    ed.next:SetScript("OnClick",function() ed.offset=ed.offset+PICKS;page:Refresh() end)
    ed.list:EnableMouseWheel(true)
    ed.list:SetScript("OnMouseWheel",function(_,delta) ed.offset=math.max(0,ed.offset-delta*3);page:Refresh() end)
    ed.byNameLabel=W.Label(ed.list,"Add by name or ID",nil,0,0,300,T.secondary)
    ed.byName=EditBox(ed.list,260,64)
    ed.byNameAdd=W.Button(ed.list,"Add",70,26,"secondary")
    local function ByName()
        local text=ed.byName:GetText() or ""
        local entry=self:EntryFromText(text)
        if not entry then ed.status="No spell or item found for \""..text.."\". Try its ID.";page:Refresh();return end
        ed.byName:SetText("");ed.byName:ClearFocus()
        ed:Add(entry)
    end
    ed.byName:SetScript("OnEnterPressed",ByName);ed.byNameAdd:SetScript("OnClick",ByName)

    -- The selected reminder's settings
    ed.live=CreateFrame("Frame",nil,ed)
    ed.liveFill=W.Fill(ed.live,T.surface,"BACKGROUND");ed.liveLine=W.Outline(ed.live,T.line,"BORDER")
    ed.liveTitle=W.Label(ed.live,"",nil,12,-10,300,T.text)
    ed.liveKind=W.Label(ed.live,"",nil,0,0,220,T.muted);ed.liveKind:SetJustifyH("RIGHT")
    ed.earlier=W.Button(ed.live,"<",22,22,"secondary");ed.later=W.Button(ed.live,">",22,22,"secondary")
    ed.earlier.tip,ed.later.tip="Move earlier","Move later"
    for _,b in ipairs({ed.earlier,ed.later}) do
        b:HookScript("OnEnter",function() if GameTooltip then GameTooltip:SetOwner(b,"ANCHOR_TOP");GameTooltip:SetText(b.tip);GameTooltip:Show() end end)
        b:HookScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
    end
    ed.earlier:SetScript("OnClick",function()
        local bar=self:SelectedBar()
        if bar and ed.sel and self:MoveEntry(bar.id,ed.sel,-1) then ed.sel=ed.sel-1 end;page:Refresh()
    end)
    ed.later:SetScript("OnClick",function()
        local bar=self:SelectedBar()
        if bar and ed.sel and self:MoveEntry(bar.id,ed.sel,1) then ed.sel=ed.sel+1 end;page:Refresh()
    end)
    ed.remove=W.Button(ed.live,"Remove",84,24,"secondary")
    ed.remove:SetScript("OnClick",function()
        local bar=self:SelectedBar()
        local e=bar and ed.sel and bar.entries[ed.sel]
        if not e then return end
        local name=self:EntryInfo(e).label
        if self:RemoveEntry(bar.id,ed.sel) then
            ed.status=e.kind=="builtin" and (name.." is back on the main Buff Reminders display.") or (name.." removed.")
            ed.sel=#bar.entries>0 and math.max(1,math.min(ed.sel,#bar.entries)) or nil
        end
        page:Refresh()
    end)
    ed.liveNote=W.Label(ed.live,"",nil,12,0,300,T.muted);ed.liveNote:SetWordWrap(true)
    -- Controls; each shows only for the reminders it applies to.
    local function Entry() local bar=self:SelectedBar();return bar,bar and ed.sel and bar.entries[ed.sel] end
    local function Set(key,value) local bar=Entry();if bar then self:SetEntryOption(bar.id,ed.sel,key,value) end;page:Refresh() end
    ed.fields={}
    local function Field(label,make)
        local f={label=W.Label(ed.live,label,nil,0,0,220,T.muted)}
        f.control=make()
        ed.fields[#ed.fields+1]=f
        return f
    end
    ed.fCheck=Field("Check",function() return W.Select(ed.live,220,function() return CHECK_LIST end,
        function() local _,e=Entry();return Find(CHECK_LIST,e and e.check) end,function(v) Set("check",v) end) end)
    ed.fMine=Field("Only my own cast",function() return W.Select(ed.live,220,function() return ONOFF end,
        function() local _,e=Entry();return Find(ONOFF,e and e.mine==true) end,function(v) Set("mine",v) end) end)
    ed.fApplies=Field("Applies to",function() return W.Select(ed.live,220,function() return APPLIES end,
        function() local _,e=Entry();local v=e and (e.kind=="item" and "self" or e.hand==2 and "off" or "main");return Find(APPLIES,v) end,
        function(v) Set("appliesTo",v) end) end)
    ed.fWarn=Field("Warn before expiry",function() return W.Select(ed.live,220,WarnList,
        function() local _,e=Entry();return Find(WarnList(),e and e.warn) end,function(v) Set("warn",v) end) end)
    -- A built-in reminder's own choice (blessing, aura, poison, totem...).
    ed.fChoice=Field("",function() return W.Select(ed.live,220,function() return ed.choiceList or {} end,
        function() return ed.choiceGet and ed.choiceGet() end,function(v) if ed.choiceSet then ed.choiceSet(v) end;page:Refresh() end) end)
    ed.fAlso=Field("Also counts (spell IDs, comma separated; Enter saves)",function()
        local box=EditBox(ed.live,220,120)
        box:SetScript("OnEnterPressed",function(b)
            local list={}
            for id in (b:GetText() or ""):gmatch("%d+") do local n=tonumber(id);if D.PosInt(n) and #list<D.MAX_ALSO then list[#list+1]=n end end
            b:ClearFocus();Set("also",list)
        end)
        return box
    end)
    ed.membersLabel=W.Label(ed.live,"Members to check (none chosen: everyone)",nil,0,0,400,T.muted)
    ed.memberChips={}
    for i,class in ipairs(D.CLASS_LIST) do
        local b=W.Button(ed.live,D.CLASS_NAMES[class],78,22,"choice")
        b:SetScript("OnClick",function() local _,e=Entry();if e and e.classes then Set("class",{class,not e.classes[class]}) end end)
        ed.memberChips[i]=b
    end

    function ed:Add(entry)
        local bar=self.owner:SelectedBar()
        if not bar then return end
        local info=self.owner:EntryInfo(entry)
        local ok,reason,where=self.owner:AddEntry(bar.id,entry)
        if ok then
            self.sel,self.picking=#bar.entries,false
            self.status="Added "..info.label.." to "..self.owner:BarName(bar).."."
        elseif reason=="placed" then self.status=info.label.." is already placed in "..self.owner:BarName(where)..". Remove it there first."
        elseif reason=="full" then self.status=self.owner:BarName(bar).." is full ("..D.MAX_ENTRIES.." reminders)."
        else self.status="Change bars outside combat." end
        page:Refresh()
    end
    ed.owner=self

    ed.content=120
    function row:layoutChildren(width) self:SetHeight(ed.content) ed.width=width end

    -- Fits the row to what is shown now; a change lays the page out again, so
    -- rows that show only with a bar (its settings) appear or go.
    function ed:Fit(content)
        local had=self.hadBar
        self.hadBar=self.owner:SelectedBar()~=nil
        if content~=self.content or had~=self.hadBar then
            self.content=content
            local w=row:GetWidth()
            if w and w>1 then row:layoutChildren(w);page:Layout() end
        end
    end

    function ed:Refresh()
        local owner=self.owner
        local width=math.max(300,self.width or row:GetWidth() or 500)
        local canEdit=owner:CanConfigure()
        local bar=owner:SelectedBar()
        local y=0
        -- Tabs
        local bars=(owner:CustomDB() or {}).bars or {}
        local x=0
        for i,b in ipairs(self.tabs) do
            local item=bars[i]
            b.barId=item and item.id
            if item then
                b.label:SetText(owner:BarName(item).."  ("..#item.entries..")"..(item.enabled and "" or " · Off"))
                local w=math.min(200,math.max(90,(b.label:GetStringWidth() or 80)+24))
                if x>0 and x+w>width then x=0;y=y-30 end
                b:SetWidth(w);b:ClearAllPoints();b:SetPoint("TOPLEFT",x,y);b:SetSelected(item.id==(bar and bar.id));b:SetEnabled(canEdit);b:Show()
                x=x+w+6
            else b:Hide() end
        end
        if not bar then
            for _,s in ipairs(self.slots) do s:Hide() end
            self.box:Hide();self.list:Hide();self.live:Hide()
            self.statusText:ClearAllPoints();self.statusText:SetPoint("TOPLEFT",0,-4);self.statusText:SetWidth(width)
            self.statusText:SetText(self.status or "No custom bars yet. Every reminder shows on the main Buff Reminders display. Press Create New Reminder Bar to make one.")
            self:Fit(40)
            return
        end
        y=y-34
        -- Box
        local perLine=math.max(1,math.floor((width-20+8)/(SLOT+8)))
        local count=#bar.entries
        if self.sel and not bar.entries[self.sel] then self.sel=nil end
        for i,s in ipairs(self.slots) do
            local e=bar.entries[i]
            if e then
                local info=owner:EntryInfo(e)
                s.icon:SetTexture(info.icon or QUESTION);s.icon:SetDesaturated(false)
                s.kind:SetText(e.kind=="builtin" and "" or e.kind=="buff" and "B" or e.kind=="item" and "I" or "W")
                s.tip,s.tipLine=info.label,(info.type..(info.sub and (" · "..info.sub) or ""))
                s:Edge(self.sel==i and T.primary or {0,0,0},self.sel==i and 2 or 1)
                local line,col=math.floor((i-1)/perLine),(i-1)%perLine
                s:ClearAllPoints();s:SetPoint("TOPLEFT",10+col*(SLOT+8),-10-line*(SLOT+8));s:SetEnabled(canEdit);s:Show()
            else s:Hide() end
        end
        local full=count>=D.MAX_ENTRIES
        self.plus:SetShown(not full)
        local plusIndex=count+1
        local lines=math.ceil((full and count or plusIndex)/perLine)
        if not full then
            local line,col=math.floor((plusIndex-1)/perLine),(plusIndex-1)%perLine
            self.plus:ClearAllPoints();self.plus:SetPoint("TOPLEFT",10+col*(SLOT+8),-10-line*(SLOT+8))
            self.plus:Edge(self.picking and T.primary or T.lineStrong or T.line,self.picking and 2 or 1)
            self.plus:SetEnabled(canEdit)
        end
        self.boxHint:SetShown(count==0)
        if count==0 then self.boxHint:ClearAllPoints();self.boxHint:SetPoint("LEFT",self.plus,"RIGHT",12,0);self.boxHint:SetWidth(math.max(100,width-80)) end
        local boxH=20+lines*(SLOT+8)-8
        self.box:ClearAllPoints();self.box:SetPoint("TOPLEFT",0,y);self.box:SetSize(width,boxH);self.box:Show()
        y=y-boxH-6
        -- Status
        self.statusText:ClearAllPoints();self.statusText:SetPoint("TOPLEFT",0,y);self.statusText:SetWidth(width)
        self.statusText:SetText(self.status or "")
        if self.status then y=y-((self.statusText:GetStringHeight() or 14))-6 end
        -- List
        if self.picking then
            self.live:Hide()
            local items={}
            for _,g in ipairs(owner:Catalog(bar.id)) do
                items[#items+1]={header=true,title=g.title}
                for _,item in ipairs(g.items) do items[#items+1]=item end
            end
            self.offset=math.max(0,math.min(self.offset,math.max(0,#items-PICKS)))
            self.list:ClearAllPoints();self.list:SetPoint("TOPLEFT",0,y);self.list:SetWidth(width)
            self.listTitle:SetText("Pick a reminder for "..owner:BarName(bar)..". Greyed ones are already in another bar.");self.listTitle:SetWidth(width)
            local ly=-((self.listTitle:GetStringHeight() or 14)+6)
            for i,b in ipairs(self.picks) do
                local item=items[self.offset+i]
                b.item=item
                b.heading:Hide()
                if item and item.header then
                    b:Hide()
                    b.heading:SetText(item.title);b.heading:ClearAllPoints();b.heading:SetPoint("TOPLEFT",self.list,"TOPLEFT",4,ly-6);b.heading:SetWidth(width);b.heading:Show()
                elseif item then
                    b:SetWidth(width);b:ClearAllPoints();b:SetPoint("TOPLEFT",0,ly)
                    b.label:SetText(item.info.label);b.icon:SetTexture(item.info.icon or QUESTION)
                    local placed=item.status=="placed"
                    b.icon:SetDesaturated(placed);b.icon:SetAlpha(placed and .5 or 1)
                    b:SetLabelColor(placed and T.muted or nil)
                    local where=item.status=="here" and "On this bar" or placed and ("Already placed in "..item.placedIn)
                        or item.status=="main" and "On Buff Reminders" or "Add as custom"
                    b.where:SetText(where)
                    local c=placed and T.primary or T.muted
                    b.where:SetTextColor(c[1],c[2],c[3])
                    b:SetEnabled(canEdit);b:Show()
                else b:Hide() end
                if item then ly=ly-ROW-2 end
            end
            local paged=#items>PICKS
            self.prev:SetShown(paged);self.next:SetShown(paged);self.pageLabel:SetShown(paged)
            if paged then
                self.prev:ClearAllPoints();self.prev:SetPoint("TOPLEFT",0,ly-4);self.prev:SetEnabled(self.offset>0)
                self.next:ClearAllPoints();self.next:SetPoint("TOPLEFT",90,ly-4);self.next:SetEnabled(self.offset+PICKS<#items)
                self.pageLabel:ClearAllPoints();self.pageLabel:SetPoint("TOPLEFT",184,ly-9)
                self.pageLabel:SetText((self.offset+1).."-"..math.min(#items,self.offset+PICKS).." of "..#items)
                ly=ly-32
            end
            self.byNameLabel:ClearAllPoints();self.byNameLabel:SetPoint("TOPLEFT",0,ly-8)
            self.byName:ClearAllPoints();self.byName:SetPoint("TOPLEFT",0,ly-28)
            self.byNameAdd:ClearAllPoints();self.byNameAdd:SetPoint("LEFT",self.byName,"RIGHT",8,0)
            self.byName:SetEnabled(canEdit);self.byNameAdd:SetEnabled(canEdit)
            ly=ly-58
            self.list:SetHeight(-ly);self.list:Show()
            y=y+ly
        else
            self.list:Hide()
            local e=self.sel and bar.entries[self.sel]
            if e then y=self:LayoutLive(bar,e,y,width,canEdit) else self.live:Hide() end
        end
        self:Fit(-y+6)
    end

    -- The selected reminder's settings, right under the bar.
    function ed:LayoutLive(bar,e,y,width,canEdit)
        local owner=self.owner
        local live=self.live
        local info=owner:EntryInfo(e)
        live:ClearAllPoints();live:SetPoint("TOPLEFT",0,y);live:SetWidth(width);live:Show()
        self.liveTitle:SetText(info.label);self.liveTitle:SetWidth(math.max(80,width-300))
        local tw=self.liveTitle:GetStringWidth() or 120
        self.earlier:ClearAllPoints();self.earlier:SetPoint("TOPLEFT",live,"TOPLEFT",12+math.min(tw,width-300)+8,-7)
        self.later:ClearAllPoints();self.later:SetPoint("LEFT",self.earlier,"RIGHT",2,0)
        self.earlier:SetEnabled(canEdit and self.sel>1);self.later:SetEnabled(canEdit and self.sel<#bar.entries)
        self.liveKind:SetText(info.type);self.liveKind:ClearAllPoints();self.liveKind:SetPoint("TOPRIGHT",live,"TOPRIGHT",-12,-10)
        local shown={}
        self.choiceList,self.choiceGet,self.choiceSet=nil,nil,nil
        local note
        if e.kind=="builtin" then
            local b=D.byKey[e.key]
            if b and b.kind=="totem" then
                local list={{id="",label="None"}}
                for _,t in ipairs(D.totems[b.element]) do list[#list+1]={id=t.id,label=t.label} end
                self.choiceList=list
                self.choiceGet=function() return Find(list,owner.db.totems[b.element]) end
                self.choiceSet=function(v) owner:SetGroupOption("totems",b.element,v) end
                self.fChoice.label:SetText(b.name)
                shown[#shown+1]=self.fChoice
            elseif b and b.choice then
                local list=D.choices[b.choice]
                self.choiceList=list
                self.choiceGet=function() return Find(list,owner:ChoiceValue(b.choice)) end
                self.choiceSet=function(v) owner:SetChoice(b.choice,v) end
                self.fChoice.label:SetText(CHOICE_TITLES[b.choice] or b.name)
                shown[#shown+1]=self.fChoice
            elseif b and b.kind=="food" then
                local list={{id="pick",label="Food picked in its menu"},{id="eaten",label="Last food eaten"}}
                self.choiceList=list
                self.choiceGet=function() return Find(list,owner.db.foodDefault) end
                self.choiceSet=function(v) owner:SetOption("foodDefault",v) end
                self.fChoice.label:SetText("Food icon eats")
                shown[#shown+1]=self.fChoice
            end
            note=b and b.party and "Watches each group member: one tile per member, below this bar's icons." or nil
            if #shown==0 then note=note or "No settings of its own. Warn before expiry and the rest are in the Reminder section above." end
        elseif e.kind=="buff" then
            shown={self.fCheck,self.fMine,self.fWarn,self.fAlso}
            note="Every rank you know counts, matched by the spell's name. The highest rank you know is cast. In combat the timer counts down from the last read."
        else
            shown={self.fApplies,self.fWarn}
            if e.kind=="item" then shown[#shown+1]=self.fAlso end
            note=e.kind=="weapon" and "A temporary enchant on that hand (readable in combat). Click uses it on that weapon."
                or "Counts while the item's aura is on you. Click uses one."
        end
        for _,f in ipairs(self.fields) do f.label:Hide();f.control:Hide() end
        local columns=width>=520 and 2 or 1
        local colW=math.floor((width-24-(columns-1)*16)/columns)
        local ly=-40
        for i,f in ipairs(shown) do
            local col=(i-1)%columns
            if i>1 and col==0 then ly=ly-58 end
            local fx=12+col*(colW+16)
            f.label:ClearAllPoints();f.label:SetPoint("TOPLEFT",live,"TOPLEFT",fx,ly);f.label:SetWidth(colW);f.label:Show()
            f.control:ClearAllPoints();f.control:SetPoint("TOPLEFT",live,"TOPLEFT",fx,ly-18);f.control:SetWidth(math.min(colW,300))
            if f.control.label then f.control.label:SetWidth(math.min(colW,300)-16) end
            if f.control.Refresh then f.control:Refresh() end
            if f.control.SetEnabled then f.control:SetEnabled(canEdit) end
            f.control:Show()
        end
        if #shown>0 then ly=ly-58 end
        if self.fAlso.control:IsShown() and not self.fAlso.control:HasFocus() then
            local ids={};for _,id in ipairs(e.also or {}) do ids[#ids+1]=tostring(id) end
            self.fAlso.control:SetText(table.concat(ids,", "))
        end
        -- Members to check: custom group buffs only.
        local members=e.kind=="buff" and e.check=="members"
        self.membersLabel:SetShown(members)
        for _,b in ipairs(self.memberChips) do b:Hide() end
        if members then
            self.membersLabel:ClearAllPoints();self.membersLabel:SetPoint("TOPLEFT",live,"TOPLEFT",12,ly);self.membersLabel:SetWidth(width-24)
            ly=ly-20
            local cx=12
            for i,b in ipairs(self.memberChips) do
                if cx+78>width-12 then cx=12;ly=ly-26 end
                b:ClearAllPoints();b:SetPoint("TOPLEFT",live,"TOPLEFT",cx,ly);b:SetSelected(e.classes[D.CLASS_LIST[i]]==true);b:SetEnabled(canEdit);b:Show()
                cx=cx+82
            end
            ly=ly-30
        end
        self.liveNote:SetText(note or "");self.liveNote:SetWidth(width-24)
        self.liveNote:ClearAllPoints();self.liveNote:SetPoint("TOPLEFT",live,"TOPLEFT",12,ly-2)
        if note then ly=ly-(self.liveNote:GetStringHeight() or 14)-8 end
        self.remove:ClearAllPoints();self.remove:SetPoint("TOPLEFT",live,"TOPLEFT",12,ly-4);self.remove:SetEnabled(canEdit)
        ly=ly-38
        live:SetHeight(-ly)
        return y+ly
    end
    page.refreshers[#page.refreshers+1]=function() ed:Refresh() end
end

function M:CreateCustomSection(page)
    local function FullRow(height)
        local c=page:Row("",height);c.rowLabel:Hide();c:ClearAllPoints();c:SetAllPoints(c.row)
        table.remove(page.searchEntries)
        return c,c.row
    end
    local function Search(label,row,keywords) page.searchEntries[#page.searchEntries+1]={label=label,keywords=keywords,section=page.activeSection,row=row,kind="setting"} end
    local function HasBar() return self:SelectedBar()~=nil end
    local function Visible(predicate) page.rows[#page.rows].visibleWhen=predicate end
    page:Section("Custom Bars",nil,false)

    -- Create New Reminder Bar / Create from Preset
    local c,row=FullRow(40)
    local new=W.Button(c,"Create New Reminder Bar",200,28);new:SetPoint("TOPLEFT",0,-6)
    local preset=W.Button(c,"Create from Preset",170,28);preset:SetPoint("LEFT",new,"RIGHT",8,0)
    local count=W.Label(c,"",nil,0,0,120,T.muted);count:ClearAllPoints();count:SetPoint("LEFT",preset,"RIGHT",12,0)
    Search("Create New Reminder Bar",row,{"custom bars","new bar","reminder bar"});Search("Create from Preset",row,{"preset","blessings","totems"})
    local menu=W.Popup(preset,240,120);W.Texture(menu,"Window")
    menu.rows={}
    page.customButtons={new=new,preset=preset,count=count,menu=menu}
    new:SetScript("OnClick",function()
        if not self:CanConfigure() then return end
        local ok,id=self:NewBar()
        local ed=page.customEditor
        if ok then self.customSelected=id;ed.sel,ed.picking,ed.offset=nil,true,0;ed.status="Bar made. Pick its first reminder." end
        page:Refresh()
    end)
    local function Presets()
        local out={}
        for _,p in ipairs(D.PRESETS) do
            if not p.class or p.class==self.class then out[#out+1]=p end
        end
        return out
    end
    preset:SetScript("OnClick",function()
        if not self:CanConfigure() then return end
        local list=Presets()
        menu:SetSize(preset:GetWidth()+70,12+#list*30)
        for i,p in ipairs(list) do
            local r=menu.rows[i]
            if not r then
                r=W.Button(menu,"",200,28,"tab");r:SetPoint("TOPLEFT",6,-6-(i-1)*30);menu.rows[i]=r
                r:SetScript("OnClick",function()
                    menu:Hide()
                    local ok,id,skipped=self:NewBarFromPreset(r.preset.id)
                    local ed=page.customEditor
                    if ok then
                        self.customSelected,ed.sel,ed.picking=id,nil,false
                        ed.status="Made "..r.preset.name.."."..((skipped and #skipped>0) and (" Left where they are: "..table.concat(skipped,", ")..".") or "")
                    end
                    page:Refresh()
                end)
            end
            r.preset=p;r:SetWidth(menu:GetWidth()-12);r.label:SetText(p.name..(p.class and ("  ("..D.CLASS_NAMES[p.class]..")") or "  (every class)"));r:Show()
        end
        for i=#list+1,#menu.rows do menu.rows[i]:Hide() end
        W.PlacePopup(menu,preset)
        menu:SetShown(not menu:IsShown())
    end)
    page.refreshers[#page.refreshers+1]=function()
        local n=#((self:CustomDB() or {}).bars or {})
        local can=self:CanConfigure() and n<D.MAX_BARS
        new:SetEnabled(can);preset:SetEnabled(can)
        count:SetText(n.." of "..D.MAX_BARS.." bars")
    end

    -- The bar maker
    local host,makerRow=FullRow(120)
    BuildMaker(self,page,host,makerRow)
    Search("Custom bar reminders",makerRow,{"add reminder","custom buff","bar editor"})

    -- Bar settings
    page:Group("Bar")
    local nameHost=page:Row("Bar name",44,{"rename bar"})
    Visible(HasBar)
    local name=EditBox(nameHost,240,D.MAX_NAME);name:SetPoint("LEFT")
    local nameHint=W.Label(nameHost,"Enter saves",nil,0,0,120,T.muted);nameHint:ClearAllPoints();nameHint:SetPoint("LEFT",name,"RIGHT",10,0)
    local function SaveName(box)
        local bar=self:SelectedBar()
        if bar and box:GetText()~=bar.name then self:SetBarOption(bar.id,"name",box:GetText() or "") end
        box:ClearFocus();page:Refresh()
    end
    name:SetScript("OnEnterPressed",SaveName)
    page.customName=name
    page.refreshers[#page.refreshers+1]=function()
        local bar=self:SelectedBar()
        if bar and not name:HasFocus() then name:SetText(bar.name) end
        name:SetEnabled(self:CanConfigure())
    end
    local function BarSelect(label,list,key,keywords)
        local select=W.Select(page:Row(label,44,keywords),240,function() return list end,
            function() local bar=self:SelectedBar();return Find(list,bar and bar[key]) end,
            function(v) local bar=self:SelectedBar();if bar then self:SetBarOption(bar.id,key,v) end;page:Refresh() end)
        Visible(HasBar)
        page.refreshers[#page.refreshers+1]=function() select:Refresh();select:SetEnabled(self:CanConfigure()) end
        return select
    end
    page.customShow=BarSelect("Show",SHOW_LIST,"group",{"group size","party","raid"})
    local classes={}
    for _,class in ipairs(D.CLASS_LIST) do
        classes[#classes+1]={label=D.CLASS_NAMES[class],keywords={"classes","show for"},
            get=function() local bar=self:SelectedBar();return bar~=nil and bar.classes[class]==true end,
            set=function(v) local bar=self:SelectedBar();if bar then self:SetBarClass(bar.id,class,v) end end}
    end
    page:Group("Classes")
    page.customClasses=W.Chips(page,classes)
    Visible(HasBar)
    local nc=FullRow(24)
    Visible(HasBar)
    W.Label(nc,"None chosen: the bar shows for every class.",nil,0,-4,400,T.muted)
    page:Group("When and where")
    page.customWhen=BarSelect("When",WHEN_LIST,"when",{"visibility","combat"})
    local places={{label="Everywhere",keywords={"where"},get=function() local bar=self:SelectedBar();return bar~=nil and self:BarEverywhere(bar) end,
        set=function() local bar=self:SelectedBar();if bar then self:SetBarPlace(bar.id,"everywhere") end end}}
    for _,place in ipairs(D.PLACES) do
        places[#places+1]={label=PLACE_LABELS[place],keywords={"where"},get=function() local bar=self:SelectedBar();return bar~=nil and bar.where[place]==true end,
            set=function(v)
                local bar=self:SelectedBar()
                if bar and not self:SetBarPlace(bar.id,place,v) and page.customEditor then page.customEditor.status="A bar needs at least one place to show." end
            end}
    end
    page.customWhere=W.Chips(page,places)
    Visible(HasBar)
    page:Group("Look and actions")
    local ac,arow=FullRow(40)
    Visible(HasBar)
    local look=W.Button(ac,"Customize Look",150,28);look:SetPoint("TOPLEFT",0,-6)
    local toggle=W.Button(ac,"Turn Bar Off",130,28);toggle:SetPoint("LEFT",look,"RIGHT",8,0)
    local delete=W.Button(ac,"Delete Bar",150,28);delete:SetPoint("LEFT",toggle,"RIGHT",8,0)
    Search("Customize Look",arow,{"bar style","edit mode"});Search("Turn Bar Off",arow);Search("Delete Bar",arow)
    page.customActions={look=look,toggle=toggle,delete=delete}
    look:SetScript("OnClick",function()
        local bar=self:SelectedBar()
        if bar and self:CanConfigure() and addon.EditElementAppearance then addon:EditElementAppearance(self.BAR_PREFIX..bar.id) end
    end)
    toggle:SetScript("OnClick",function()
        local bar=self:SelectedBar()
        if bar then self:SetBarOption(bar.id,"enabled",not bar.enabled) end
        page:Refresh()
    end)
    -- Delete asks once more in place: the second click deletes.
    delete:SetScript("OnClick",function()
        local bar=self:SelectedBar()
        if not bar or not self:CanConfigure() then return end
        local ed=page.customEditor
        if page.customConfirm~=bar.id then page.customConfirm=bar.id;page:Refresh();return end
        page.customConfirm=nil
        local name=self:BarName(bar)
        if self:DeleteBar(bar.id) then
            self.customSelected,ed.sel,ed.picking=nil,nil,false
            ed.status="Deleted "..name..". Its built-in reminders are back on the main display."
        end
        page:Refresh()
    end)
    page.refreshers[#page.refreshers+1]=function()
        local bar=self:SelectedBar()
        local can=self:CanConfigure() and bar~=nil
        if not bar or page.customConfirm~=bar.id then page.customConfirm=nil end
        look:SetEnabled(can and self.active==true and self:BarApplies(bar))
        toggle:SetEnabled(can)
        toggle.label:SetText(bar and not bar.enabled and "Turn Bar On" or "Turn Bar Off")
        delete:SetEnabled(can)
        delete.label:SetText(page.customConfirm and "Click again to delete" or "Delete Bar")
        -- Built-in chips above say which bar holds a reminder.
        for _,chips in ipairs({page.classChips or {},page.generalChips or {}}) do
            for _,chip in ipairs(chips) do
                local key=chip.item and chip.item.key
                local placed=key and self:Placement({kind="builtin",key=key})
                local text=chip.item.label..(placed and ("  ·  "..self:BarName(placed)) or "")
                if chip.label:GetText()~=text then chip.label:SetText(text);page.chipsChanged=true end
            end
        end
        if page.chipsChanged then page.chipsChanged=nil;page:Layout() end
    end
end
