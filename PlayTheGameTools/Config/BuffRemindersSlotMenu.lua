local _,addon=...
if not addon.BuffReminders then return end
local M,D,W=addon.BuffReminders,addon.BuffRemindersData,addon.ConfigWidgets
local T=addon.InterfaceTheme

-- The slot popout: one reminder's own settings, opened by clicking its icon in
-- the builder. Three tabs: Reminder (when it asks: Warn Before Expiry, Warn at
-- Charges, Show Condition, When to Show), Application (what it applies:
-- the spell to cast, Applies To, Check, Only My Own Cast, Also Counts) and
-- Alerts (Glow, Glow Style, Glow Color, Sound, Show Time, Show Charges, Show
-- Missing / Expiring). An Alerts value changed from the bar's carries a gold
-- dot and Reset; Use Bar Settings resets them all. Sizes, fonts and positions
-- are bar-wide (the page's groups). Out of combat only.
local WIDTH,ROW=340,30
local CHOICE_TITLES={blessing="Blessing to Cast",paladinAura="Aura to Cast",aspect="Aspect to Cast",imbue="Imbue to Cast",
    shield="Shield to Cast",armor="Armor to Cast",demon="Demon to Summon",poisonMain="Main-Hand Poison",poisonOff="Off-Hand Poison",stone="Stone to Use"}
local CHECK_LIST={{id="self",label="You"},{id="members",label="Each Group Member"},{id="one",label="One Person in the Group"}}
local APPLIES={{id="self",label="You"},{id="main",label="Main-Hand Weapon"},{id="off",label="Off-Hand Weapon"}}
local SHOWN={{id=true,label="Show"},{id=false,label="Hide"}}
local GROUP_LIST={{id="always",label="Always"},{id="group",label="Group"},{id="raid",label="Raid"}}
M.GLOW_LIST={{id="off",label="Off"},{id=30,label="Under 30 Sec"},{id=60,label="Under 1 Min"},{id=120,label="Under 2 Min"},
    {id=180,label="Under 3 Min"},{id=300,label="Under 5 Min"},{id=0,label="Whenever Expiring"}}
M.GLOW_STYLE_LIST={{id="border",label="Border Pulse"},{id="ptg",label="PTG Glow"},{id="pixel",label="Pixel"},{id="proc",label="Blizzard Proc"}}

local function Find(list,value) for _,c in ipairs(list) do if c.id==value then return c.id,c.label end end;return value,tostring(value) end
local function WarnList(inherit)
    local out={}
    if inherit then out[1]={id="bar",label="Bar Setting"} end
    for _,v in ipairs(D.WARN_CHOICES) do out[#out+1]={id=v,label=v==0 and "Automatic (25%, Up to 5 Min)" or (v.." Min Before")} end
    return out
end
M.WarnList=WarnList

-- Glow styles this client can draw.
function M:GlowStyles()
    local out={}
    for _,s in ipairs(M.GLOW_STYLE_LIST) do if addon.IconKit.Available(s.id) then out[#out+1]=s end end
    return out
end
-- Sounds: None, stock sounds this client has, then every LibSharedMedia sound.
function M:SoundChoices()
    local out={{id="none",label="None"}}
    for _,k in ipairs(D.SOUND_KITS) do
        local name=k.id:sub(5)
        if SOUNDKIT and SOUNDKIT[name] then out[#out+1]=k end
    end
    local lib=addon.Media and addon.Media.library
    local ok,list=pcall(function() return lib and lib:List("sound") end)
    if ok and type(list)=="table" then
        for _,name in ipairs(list) do
            if type(name)=="string" and name~="" and name~="None" and #name<=130 then out[#out+1]={id="media:"..name,label=name} end
        end
    end
    return out
end

-- A color swatch: click opens the game's color picker; cancel restores. When
-- b.snapshot/b.restore are set, cancel restores the saved value itself (a
-- slot's override or none), not the color it showed.
function M:ColorButton(parent,getter,setter,width)
    local b=W.Button(parent,"",width or 36,22,"secondary")
    b.swatch=b:CreateTexture(nil,"OVERLAY");b.swatch:SetPoint("TOPLEFT",4,-4);b.swatch:SetPoint("BOTTOMRIGHT",-4,4)
    function b:Refresh() local c=getter();if c then self.swatch:SetColorTexture(c[1],c[2],c[3],1) end end
    b:SetScript("OnClick",function()
        if not M:CanConfigure() then return end
        if not ColorPickerFrame and C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn,"Blizzard_ColorPickerFrame") end
        if not ColorPickerFrame or not ColorPickerFrame.SetupColorPickerAndShow then return end
        local c=getter() or {1,1,1}
        local previous={c[1],c[2],c[3]}
        local saved=b.snapshot and {b.snapshot()}
        ColorPickerFrame:SetupColorPickerAndShow({r=c[1],g=c[2],b=c[3],hasOpacity=false,
            swatchFunc=function() local r,g,bl=ColorPickerFrame:GetColorRGB();setter({r,g,bl});b:Refresh() end,
            cancelFunc=function() if saved and b.restore then b.restore(saved[1]) else setter(previous) end;b:Refresh() end})
    end)
    b:Refresh()
    return b
end

-- The popout ------------------------------------------------------------------------

local function Builder() return M.builderView end

-- One reminder on the selected bar: its key, spec and (custom) entry and index.
local function Slot(index)
    local barId=M:BuilderBar()
    local key=M:BarKeys(barId)[index]
    if not key then return end
    local b=M:BuilderSpec(barId,key)
    local entry
    if barId and b and b.custom then
        local bar=M:FindBar(barId)
        for _,e in ipairs(bar.entries) do if e.uid and "custom:"..e.uid==key then entry=e end end
    end
    return key,b,entry,barId
end

local function Create(builder,anchor)
    local menu=W.Popup(anchor,WIDTH,200);W.Texture(menu,"Window")
    menu.icon=menu:CreateTexture(nil,"ARTWORK");menu.icon:SetSize(28,28);menu.icon:SetPoint("TOPLEFT",12,-12);menu.icon:SetTexCoord(0.07,0.93,0.07,0.93)
    menu.name=W.Label(menu,"",nil,48,-12,150,T.text);menu.name:SetWordWrap(false)
    menu.kind=W.Label(menu,"",nil,48,-28,150,T.muted);menu.kind:SetWordWrap(false)
    local function Small(text,width,tip)
        local b=W.Button(menu,text,width,22,"secondary")
        if tip then
            b:HookScript("OnEnter",function() if GameTooltip then GameTooltip:SetOwner(b,"ANCHOR_TOP");GameTooltip:SetText(tip);GameTooltip:Show() end end)
            b:HookScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
        end
        return b
    end
    menu.close=Small("X",22,"Close");menu.close:SetPoint("TOPRIGHT",-10,-12)
    menu.remove=Small("Remove",64);menu.remove:SetPoint("RIGHT",menu.close,"LEFT",-4,0)
    menu.later=Small(">",22,"Move Later");menu.later:SetPoint("RIGHT",menu.remove,"LEFT",-4,0)
    menu.earlier=Small("<",22,"Move Earlier");menu.earlier:SetPoint("RIGHT",menu.later,"LEFT",-2,0)
    menu.close:SetScript("OnClick",function() builder:CloseAll() end)
    menu.earlier:SetScript("OnClick",function() builder:MoveSlot(-1) end)
    menu.later:SetScript("OnClick",function() builder:MoveSlot(1) end)
    menu.remove:SetScript("OnClick",function() builder:RemoveSlot() end)
    menu.tabs={}
    for i,spec in ipairs({{"reminder","Reminder"},{"application","Application"},{"alerts","Alerts"}}) do
        local tab=W.Button(menu,spec[2],100,24,"tab");tab.id=spec[1]
        tab:SetPoint("TOPLEFT",12+(i-1)*104,-48)
        tab:SetScript("OnClick",function() builder.slotTab=tab.id;builder:RefreshSlot() end)
        menu.tabs[i]=tab
    end
    menu.line=menu:CreateTexture(nil,"ARTWORK");menu.line:SetHeight(1);menu.line:SetPoint("TOPLEFT",12,-74);menu.line:SetPoint("TOPRIGHT",-12,-74)
    menu.line:SetColorTexture(T.line[1],T.line[2],T.line[3],T.line[4] or 1)
    menu.rows,menu.controls={},{}
    menu.note=W.Label(menu,"",nil,12,0,WIDTH-24,T.muted);menu.note:SetWordWrap(true)
    menu.useBar=W.Button(menu,"Use Bar Settings",130,22,"secondary")
    menu.useBar:SetScript("OnClick",function()
        local key=Slot(builder.slotIndex)
        if key and M:ClearSlotAlerts(key) then builder:Status("Alerts back to the bar's settings.") end
        builder.page:Refresh()
    end)
    menu.classes={}
    for i,class in ipairs(D.CLASS_LIST) do
        local chip=W.Button(menu,D.CLASS_NAMES[class],72,20,"choice");chip.class=class
        chip:SetScript("OnClick",function()
            local key,_,entry,barId=Slot(builder.slotIndex)
            if not entry then return end
            local index;for j,e in ipairs(M:FindBar(barId).entries) do if e==entry then index=j end end
            if index then M:SetEntryOption(barId,index,"class",{class,not entry.classes[class]}) end
            builder.page:Refresh()
        end)
        menu.classes[i]=chip
    end
    menu.classLabel=W.Label(menu,"Members to Check (none chosen: everyone)",nil,12,0,WIDTH-24,T.secondary)
    menu:SetScript("OnHide",function() builder.slotIndex=nil;builder:Watch() end)
    return menu
end

-- A row: an override dot, a label, a control and (Alerts) Reset.
local function Row(menu,i)
    local r=menu.rows[i]
    if r then return r end
    r=CreateFrame("Frame",nil,menu);r:SetSize(WIDTH-24,ROW)
    r.dot=r:CreateTexture(nil,"ARTWORK");r.dot:SetSize(6,6);r.dot:SetPoint("LEFT",0,0)
    r.dot:SetColorTexture(T.primary[1],T.primary[2],T.primary[3],1)
    r.label=W.Label(r,"",nil,12,-8,120,T.text);r.label:SetWordWrap(false)
    r.reset=W.Button(r,"Reset",48,20,"secondary");r.reset:SetPoint("RIGHT",0,0)
    menu.rows[i]=r
    return r
end
-- One control per field, made once and reused.
local function Control(builder,menu,field)
    local c=menu.controls[field.id]
    if c then return c end
    -- Controls are reused across reminders: each reads and writes its current field.
    if field.kind=="color" then
        c=M:ColorButton(menu,function() return c and c.field.get() end,function(v) c.field.set(v) end,44)
        c.snapshot=function() return c.field.snapshot and c.field.snapshot() end
        c.restore=function(v) if c.field.restore then c.field.restore(v) else c.field.set(v) end end
    elseif field.kind=="text" then
        c=CreateFrame("EditBox",nil,menu);c:SetSize(150,22);c:SetAutoFocus(false);c:SetMaxLetters(120)
        c:SetFontObject(GameFontHighlight);c:SetTextInsets(6,6,0,0)
        addon.Media:BindInterfaceFont(c,GameFontHighlight);W.Texture(c,"InputField")
        c:SetScript("OnEscapePressed",function(box) box:ClearFocus() end)
        c:SetScript("OnEnterPressed",function(box) box:ClearFocus();box.field.set(box:GetText() or "") end)
        function c:Refresh() if not self:HasFocus() then self:SetText(self.field.get() or "") end end
    else
        c=W.Select(menu,160,function() return c.field.list() end,function() return Find(c.field.list(),c.field.get()) end,
            function(v) c.field.set(v);builder.page:Refresh() end)
        c:SetHeight(22)
    end
    c.field=field
    menu.controls[field.id]=c
    return c
end

-- The fields of a tab for one reminder.
local function Fields(builder,key,b,entry,barId)
    local tab=builder.slotTab or "reminder"
    local fields={}
    local function Set(field,value) M:SetSlotOption(key,field,value) end
    if tab=="reminder" then
        fields[#fields+1]={id="warn",label="Warn Before Expiry",list=function() return WarnList(true) end,
            get=function() local v=M:SlotValue(key,"warn");if v==nil then return "bar" end;return v end,
            set=function(v) Set("warn",v~="bar" and v or nil) end}
        if b.charges or b.poison or b.kind=="ammo" then
            local steps=b.kind=="ammo" and {50,100,200,500} or b.poison and {5,10,15,20,25} or {1,2,3,4,5}
            fields[#fields+1]={id="charges",label="Warn at Charges",list=function()
                local out={{id="bar",label="Bar Setting"}}
                for _,n in ipairs(steps) do out[#out+1]={id=n,label=n==1 and "1 Charge" or (n.." Charges")} end
                return out
            end,get=function() return M:SlotValue(key,"charges") or "bar" end,set=function(v) Set("charges",v~="bar" and v or nil) end}
        end
        fields[#fields+1]={id="when",label="Show Condition",list=function()
            local out={{id="bar",label="Bar Setting"}};for _,w in ipairs(M.WHEN_LIST) do out[#out+1]=w end;return out
        end,get=function() return M:SlotValue(key,"when") or "bar" end,set=function(v) Set("when",v~="bar" and v or nil) end}
        fields[#fields+1]={id="group",label="When to Show",list=function() return GROUP_LIST end,
            get=function() return M:SlotValue(key,"group") or "always" end,set=function(v) Set("group",v~="always" and v or nil) end}
    elseif tab=="application" then
        if b.kind=="totem" then
            fields[#fields+1]={id="totem",label=b.name,list=function()
                local out={{id="",label="None"}};for _,t in ipairs(D.totems[b.element]) do out[#out+1]={id=t.id,label=t.label} end;return out
            end,get=function() return M.db.totems[b.element] end,set=function(v) M:SetGroupOption("totems",b.element,v) end}
        elseif b.choice and D.choices[b.choice] then
            fields[#fields+1]={id="choice",label=CHOICE_TITLES[b.choice] or "Choice",list=function() return D.choices[b.choice] end,
                get=function() return M:ChoiceValue(b.choice) end,set=function(v) M:SetChoice(b.choice,v) end}
        elseif b.kind=="food" then
            fields[#fields+1]={id="food",label="Food Icon Eats",list=function() return {{id="pick",label="Food Picked in Its Menu"},{id="eaten",label="Last Food Eaten"}} end,
                get=function() return M.db.foodDefault end,set=function(v) M:SetOption("foodDefault",v) end}
        end
        if entry then
            local index;for j,e in ipairs(M:FindBar(barId).entries) do if e==entry then index=j end end
            local function SetEntry(k,v) if index then M:SetEntryOption(barId,index,k,v) end end
            if entry.kind=="buff" then
                fields[#fields+1]={id="check",label="Check",list=function() return CHECK_LIST end,get=function() return entry.check end,set=function(v) SetEntry("check",v) end}
                fields[#fields+1]={id="mine",label="Only My Own Cast",list=function() return {{id=true,label="On"},{id=false,label="Off"}} end,
                    get=function() return entry.mine==true end,set=function(v) SetEntry("mine",v) end}
            else
                fields[#fields+1]={id="applies",label="Applies To",list=function() return APPLIES end,
                    get=function() return entry.kind=="item" and "self" or entry.hand==2 and "off" or "main" end,set=function(v) SetEntry("appliesTo",v) end}
            end
            if entry.kind~="weapon" then
                fields[#fields+1]={id="also",kind="text",label="Also Counts",
                    get=function() local ids={};for _,id in ipairs(entry.also or {}) do ids[#ids+1]=tostring(id) end;return table.concat(ids,", ") end,
                    set=function(text)
                        local list={}
                        for id in tostring(text):gmatch("%d+") do local n=tonumber(id);if D.PosInt(n) and #list<D.MAX_ALSO then list[#list+1]=n end end
                        SetEntry("also",list);builder.page:Refresh()
                    end}
            end
        end
    else
        local look=function() return M:EntryLook(builder.rec,{key=key}) end
        fields[#fields+1]={id="glow",label="Glow",alert={"glow","glowBelow"},list=function() return M.GLOW_LIST end,
            get=function() local L=look();if not L.glow then return "off" end;return L.glowBelow end,
            set=function(v) if v=="off" then Set("glow",false) else Set("glow",true);Set("glowBelow",v) end end}
        if look().glow then
            fields[#fields+1]={id="glowStyle",label="Glow Style",alert={"glowStyle"},list=function() return M:GlowStyles() end,
                get=function() return look().glowStyle end,set=function(v) Set("glowStyle",v) end}
            fields[#fields+1]={id="glowColor",kind="color",label="Glow Color",alert={"glowColor"},
                get=function() return look().glowColor end,set=function(v) Set("glowColor",v) end,
                snapshot=function() local own=M:Slot(key);return own and own.glowColor end,restore=function(v) Set("glowColor",v) end}
        end
        fields[#fields+1]={id="soundName",label="Sound",alert={"soundName"},list=function() return M:SoundChoices() end,
            get=function() return look().soundName end,set=function(v) Set("soundName",v) end}
        for _,spec in ipairs({{"timeShown","Show Time"},{"chargesShown","Show Charges"},{"statusText","Show Missing / Expiring"}}) do
            local k=spec[1]
            fields[#fields+1]={id=k,label=spec[2],alert={k},list=function() return SHOWN end,get=function() return look()[k] end,set=function(v) Set(k,v) end}
        end
    end
    return fields
end

M.BuilderFields=Fields

function M:BuilderOpenSlot(builder,index,anchor)
    builder:CloseAll()
    builder.slotMenu=builder.slotMenu or Create(builder,anchor)
    builder.slotIndex=index
    builder.slotAnchor=anchor
    builder.slotTab=builder.slotTab or "reminder"
    builder:RefreshSlot()
    W.PlacePopup(builder.slotMenu,anchor)
    builder.slotMenu:Show()
    builder:Watch()
end

local function Install(builder)
    function builder:OpenSlot(index,anchor) M:BuilderOpenSlot(self,index,anchor) end
    function builder:MoveSlot(delta)
        local barId=M:BuilderBar()
        local index=self.slotIndex
        if not index then return end
        local to=index+delta
        if to<1 or to>#M:BarKeys(barId) then return end
        if M:MoveSlot(barId,index,to) then self.slotIndex=to end
        local anchor=self.host.icons[to]
        self.page:Refresh()
        if anchor and self.slotMenu then self.slotAnchor=anchor;W.PlacePopup(self.slotMenu,anchor) end
    end
    function builder:RemoveSlot()
        local key,b,_,barId=Slot(self.slotIndex)
        if not key then return end
        local name=b and M:EntryName({buff=b,key=key,state={}}) or key
        local ok
        if barId then
            local index=self.slotIndex
            ok=M:RemoveEntry(barId,index)
            if ok then self:Status((b and not b.custom) and (name.." is back on the main Buff Reminders display.") or (name.." removed.")) end
        else
            ok=M:MainRemove(key)
            if ok then self:Status(name.." turned off. Add it back with +.") end
        end
        self:CloseAll()
        self.page:Refresh()
    end
    function builder:RefreshSlot()
        local menu=self.slotMenu
        if not menu or not self.slotIndex then return end
        local key,b,entry,barId=Slot(self.slotIndex)
        if not key or not b then self:CloseAll();return end
        local can=M:CanConfigure()
        menu.icon:SetTexture(M:IconFor({buff=b,state={}}) or 134400)
        menu.name:SetText(M:EntryName({buff=b,key=key,state={}}))
        menu.kind:SetText(entry and (entry.kind=="buff" and "Custom Buff" or entry.kind=="weapon" and "Custom Weapon Enhancement" or "Custom Item")
            or ("Built-In \194\183 "..(b.class=="ALL" and "General" or (D.CLASS_NAMES[b.class] or ""))))
        local count=#M:BarKeys(barId)
        menu.earlier:SetEnabled(can and self.slotIndex>1);menu.later:SetEnabled(can and self.slotIndex<count);menu.remove:SetEnabled(can)
        local alerts=M:SlotAlertCount(key)
        for _,tab in ipairs(menu.tabs) do
            tab:SetSelected(tab.id==(self.slotTab or "reminder"))
            tab.label:SetText(tab.id=="alerts" and alerts>0 and ("Alerts \194\183 "..alerts) or (tab.id=="reminder" and "Reminder" or tab.id=="application" and "Application" or "Alerts"))
        end
        for _,r in ipairs(menu.rows) do r:Hide() end
        for _,c in pairs(menu.controls) do c:Hide() end
        for _,chip in ipairs(menu.classes) do chip:Hide() end
        menu.classLabel:Hide();menu.note:Hide();menu.useBar:Hide()
        local fields=Fields(self,key,b,entry,barId)
        local y=-82
        local own=M:Slot(key) or {}
        for i,field in ipairs(fields) do
            local r=Row(menu,i)
            r:ClearAllPoints();r:SetPoint("TOPLEFT",menu,"TOPLEFT",12,y);r:SetWidth(WIDTH-24)
            r.label:SetText(field.label)
            local changed=false
            for _,k in ipairs(field.alert or {}) do changed=changed or own[k]~=nil end
            r.dot:SetShown(changed)
            r.label:ClearAllPoints();r.label:SetPoint("LEFT",12,0);r.label:SetWidth(field.alert and 118 or 150)
            r.reset:SetShown(changed and field.alert~=nil);r.reset:SetEnabled(can)
            r.reset:SetScript("OnClick",function()
                for _,k in ipairs(field.alert) do M:SetSlotOption(key,k,nil) end
                self.page:Refresh()
            end)
            local c=Control(self,menu,field)
            c.field=field
            c:ClearAllPoints()
            if field.alert then c:SetPoint("RIGHT",r,"RIGHT",-52,0) else c:SetPoint("RIGHT",r,"RIGHT",0,0) end
            if c.Refresh then c:Refresh() end
            if c.SetEnabled then c:SetEnabled(can) end
            c:Show();r:Show()
            y=y-ROW
        end
        if entry and entry.kind=="buff" and entry.check=="members" and (self.slotTab=="application") then
            menu.classLabel:ClearAllPoints();menu.classLabel:SetPoint("TOPLEFT",menu,"TOPLEFT",12,y-4);menu.classLabel:Show()
            y=y-22
            local x=12
            for _,chip in ipairs(menu.classes) do
                if x+72>WIDTH-12 then x=12;y=y-24 end
                chip:ClearAllPoints();chip:SetPoint("TOPLEFT",menu,"TOPLEFT",x,y);chip:SetSelected(entry.classes[chip.class]==true);chip:SetEnabled(can);chip:Show()
                x=x+76
            end
            y=y-28
        end
        if #fields==0 then
            menu.note:SetText("Nothing to choose for this reminder.");menu.note:ClearAllPoints();menu.note:SetPoint("TOPLEFT",menu,"TOPLEFT",12,y-6);menu.note:Show()
            y=y-26
        end
        if (self.slotTab or "reminder")=="alerts" then
            menu.useBar:ClearAllPoints();menu.useBar:SetPoint("TOPRIGHT",menu,"TOPRIGHT",-12,y-6);menu.useBar:SetEnabled(can and alerts>0);menu.useBar:Show()
            y=y-34
        end
        menu:SetHeight(-y+10)
    end
end

-- The builder gets these methods when the page makes it.
local create=M.CreateBuilder
function M:CreateBuilder(page)
    local builder=create(self,page)
    Install(builder)
    return builder
end
