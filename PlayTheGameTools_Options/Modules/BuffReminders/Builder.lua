local addon = select(2, ...).addon
if not addon.BuffReminders then return end
local M,D,W=addon.BuffReminders,addon.BuffRemindersData,addon.ConfigWidgets
local T=addon.InterfaceTheme
local Number=D.Number

-- The reminder bar builder, pinned above the Buff Reminders page's scroll (as
-- Combat Timer's preview is): pick or make a bar (Bar), its Show Condition,
-- Most Urgent Only and Bar On; Where chips, the bar drawn as it shows on
-- screen, Zoom and Sample. Click an icon for its own settings (the slot
-- popout, PlayTheGameTools_Options/Modules/BuffReminders/SlotMenu.lua), drag icons to reorder, + to add.
-- The preview reuses the module's own painter (M:PaintIcon) on plain buttons,
-- fed sample entries: it never touches the click-to-cast buttons. Its height is
-- fixed (at most 40% of the window), so it never grows or shrinks with the
-- bar: a bar that doesn't fit is drawn at a smaller zoom ("fit 1x"). Vertical
-- bars switch it to a side-by-side layout at the same height. Every control
-- works out of combat only.
local HEAD_H,STATUS_H,ROW_H,STAGE_H=76,16,22,118
local FOOT_H=26 -- the corner controls' band at the preview's top and bottom
local VERT_W=210
local ZOOMS={1,1.1,1.2}
local PLACES={{"world","Open World"},{"dungeon","Dungeons"},{"raid","Raids"},{"battleground","Battlegrounds"}}
local WHEN_LIST={{id="needed",label="When Needed"},{id="neededOOC",label="When Needed (OOC)"},
    {id="alwaysOOC",label="Always Outside Combat"},{id="always",label="Always, Including Combat"}}
M.WHEN_LIST=WHEN_LIST
local SAMPLES={{"Mixed States","mixed"},{"Live Countdown","live"},{"All Missing","missing"}}
-- Mixed sample states, one per icon in turn.
local MIXED={{status="missing"},{status="expiring",left=94},{status="expiring",left=260},{status="ok",left=1500},{status="expiring",left=45},{status="missing"}}

local function Find(list,value) for _,c in ipairs(list) do if c.id==value then return c.id,c.label end end;return value,tostring(value) end
local function Visible(f) if f.IsVisible then return f:IsVisible() end;return f:IsShown() end

-- The bar the builder edits: nil is the main display.
function M:BuilderBar()
    local id=self.builderBarId
    if id and not self:FindBar(id) then id=nil;self.builderBarId=nil end
    return id
end
-- A reminder's spec for the preview: its own, or a custom entry's built for
-- this bar even when the bar is for another class.
function M:BuilderSpec(barId,key)
    local b=self:SpecByKey(key)
    if b then return b end
    if barId and key:sub(1,7)=="custom:" then
        local bar=self:FindBar(barId)
        for _,e in ipairs(bar and bar.entries or {}) do
            if "custom:"..tostring(e.uid)==key then return self:CustomSpec(e,bar) end
        end
    end
end
-- Sample entries for a bar: Mixed (missing, expiring, fine in turn), Live
-- (counting down ten times as fast) or All Missing.
function M:BuilderSamples(barId,mode,clock)
    local out={}
    for i,key in ipairs(self:BarKeys(barId)) do
        local b=self:BuilderSpec(barId,key)
        if b then
            local base=MIXED[(i-1)%#MIXED+1]
            local status,left=base.status,base.left
            if mode=="missing" then status,left="missing",nil
            elseif mode=="live" then
                local span=(left or 130)+(i%3)*40
                local t=((clock or 0)*10+i*17)%(span+40)
                left=span-t
                if left<=0 then status,left="missing",nil elseif left<=300 then status="expiring" else status="ok" end
            end
            local charges
            if status~="missing" then
                if b.kind=="ammo" then charges=150 elseif b.poison then charges=18 elseif b.charges then charges=3 end
            end
            out[#out+1]={buff=b,key=key,slot=i,state={},status=status,left=left,charges=charges,sample=true,resource="ok"}
        end
    end
    return out
end

-- Small pieces -------------------------------------------------------------------

local function Toggle(parent,text,get,set)
    local cell=CreateFrame("Button",nil,parent);cell:SetSize(150,24);cell:RegisterForClicks("LeftButtonUp")
    local box=W.Button(cell,"",24,24,"checkbox");box:SetPoint("LEFT",-5,0)
    local label=W.Label(cell,text,nil,22,-5,128);label:SetWordWrap(false)
    local function Click() if cell:IsEnabled() then set(not get()) end end
    cell:SetScript("OnClick",Click);box:SetScript("OnClick",Click)
    cell:HookScript("OnEnter",function() box.hovered=true;box:RefreshAppearance() end)
    cell:HookScript("OnLeave",function() box.hovered=false;box:RefreshAppearance() end)
    function cell:Refresh(enabled)
        box:SetSelected(get()==true);box:SetEnabled(enabled);self:SetEnabled(enabled)
        label:SetTextColor(unpack(enabled and T.text or T.muted))
    end
    function cell:Fit()
        local w=label:GetStringWidth()
        if not Number(w,0,1000) then w=#text*7 end
        self:SetWidth(math.ceil(w)+26);label:SetWidth(math.ceil(w)+4)
        return self:GetWidth()
    end
    cell.label,cell.box=label,box
    return cell
end

local function Chip(parent,text)
    local b=W.Button(parent,text,60,20,"choice")
    function b:Fit()
        local w=self.label:GetStringWidth()
        if not Number(w,0,1000) then w=#text*7 end
        self:SetWidth(math.ceil(w)+16);self.label:SetWidth(math.ceil(w)+4)
        return self:GetWidth()
    end
    return b
end

-- A popup list of buttons (the Bar menu).
local function Menu(owner,width)
    local menu=W.Popup(owner,width,40);W.Texture(menu,"Window")
    menu.rows,menu.labels={},{}
    function menu:SetItems(items)
        local y=-6
        for _,r in ipairs(self.rows) do r:Hide() end
        for _,l in ipairs(self.labels) do l:Hide() end
        local rowIndex,labelIndex=0,0
        for _,item in ipairs(items) do
            if item.header then
                labelIndex=labelIndex+1
                local l=self.labels[labelIndex]
                if not l then l=W.Label(self,"",nil,0,0,width-24,T.muted);self.labels[labelIndex]=l end
                l:SetText(item.header);l:ClearAllPoints();l:SetPoint("TOPLEFT",12,y-6);l:SetWidth(width-24);l:Show()
                y=y-22
            else
                rowIndex=rowIndex+1
                local r=self.rows[rowIndex]
                if not r then
                    r=W.Button(self,"",width-12,24,"tab");r.label:SetJustifyH("LEFT")
                    r.meta=W.Label(r,"",nil,0,0,120,T.muted);r.meta:ClearAllPoints();r.meta:SetPoint("RIGHT",-8,0);r.meta:SetJustifyH("RIGHT")
                    r:SetScript("OnClick",function() menu:Hide();if r.item and r.item.onClick then r.item.onClick() end end)
                    self.rows[rowIndex]=r
                end
                r.item=item
                r:ClearAllPoints();r:SetPoint("TOPLEFT",6,y);r:SetWidth(width-12)
                r.label:ClearAllPoints();r.label:SetPoint("LEFT",10,0);r.label:SetPoint("RIGHT",r.meta,"LEFT",-6,0)
                r.label:SetText(item.label);r.meta:SetText(item.meta or "")
                r:SetSelected(item.selected==true);r:SetEnabled(item.disabled~=true);r:Show()
                y=y-26
            end
        end
        self:SetHeight(-y+6)
    end
    return menu
end

-- The builder ----------------------------------------------------------------------

function M:CreateBuilder(page)
    local builder={page=page,zoom=1.2,sample="mixed",folded=false}
    page.builder=builder
    self.builderView=builder
    -- Pinned above the scroll, like W.Preview.
    page:ClearAllPoints();page:SetPoint("TOPLEFT");page:SetPoint("BOTTOMRIGHT")
    local area=CreateFrame("Frame",nil,page)
    area:SetPoint("TOPLEFT");area:SetPoint("TOPRIGHT",-24,0);area:SetHeight(260)
    builder.area=area
    local function CanEdit() return self:CanConfigure() end

    -- Head: fold, title and description; Bar, Show Condition and the toggles.
    local fold=CreateFrame("Button",nil,area);fold:SetSize(20,20);fold:RegisterForClicks("LeftButtonUp")
    fold.plus=fold:CreateTexture(nil,"ARTWORK");fold.plus:SetSize(8,8);fold.plus:SetPoint("CENTER")
    addon.Media:ApplyTexture(fold.plus,"NavPlus")
    local function PaintFold()
        local a=fold.hovered and 0.8 or (builder.folded and 0.55 or 0.3)
        fold.plus:SetVertexColor(T.text[1],T.text[2],T.text[3],a)
    end
    fold:SetScript("OnEnter",function() fold.hovered=true;PaintFold() end)
    fold:SetScript("OnLeave",function() fold.hovered=false;PaintFold() end)
    fold:SetScript("OnClick",function()
        builder.folded=not builder.folded;PaintFold()
        local Motion=addon.Motion
        if Motion and fold.plus.SetRotation then
            Motion:Start("buffReminders:builderFold",{duration=0.45,ease=Motion.OutQuint,
                update=function(p) fold.plus:SetRotation(-math.pi*p) end,done=function() fold.plus:SetRotation(0) end})
        end
        builder:CloseAll();builder:Layout()
    end)
    builder.fold=fold;PaintFold()
    local title=W.Heading(area,"Reminders Preview",T.fontSize.group,0,0,240,T.text)
    local intro=W.Label(area,"Configure each icon individually by clicking on it. Otherwise icons follow the settings of the entire reminder bar.",nil,0,0,300,T.muted)
    addon.Media:BindInterfaceFont(intro,GameFontHighlight,T.fontSize.small-1)
    intro:SetWordWrap(true)
    builder.title,builder.intro=title,intro

    local barLabel=W.Label(area,"Bar",nil,0,0,96,T.secondary);barLabel:SetJustifyH("RIGHT");barLabel:SetWordWrap(false)
    local barButton=W.Button(area,"",220,ROW_H);barButton.label:SetWordWrap(false)
    local whenLabel=W.Label(area,"Condition",nil,0,0,96,T.secondary);whenLabel:SetJustifyH("RIGHT");whenLabel:SetWordWrap(false)
    local whenSelect=W.Select(area,220,function() return WHEN_LIST end,
        function() local id=self:BuilderBar();local bar=id and self:FindBar(id);return Find(WHEN_LIST,bar and bar.when or self.db.when) end,
        function(v) local id=self:BuilderBar();if id then self:SetBarOption(id,"when",v) else self:SetOption("when",v) end;builder:Status("Condition: "..select(2,Find(WHEN_LIST,v))..".");page:Refresh() end)
    whenSelect:SetHeight(ROW_H)
    local urgent=Toggle(area,"Most Urgent Only",function()
        local id=self:BuilderBar()
        return self:Mode(id and {bar=self:FindBar(id)} or nil)=="single"
    end,function(v)
        local id=self:BuilderBar()
        if id then self:SetBarOption(id,"mode",v and "single" or "icons")
        else
            if v and self.db.mode~="single" then builder.mainMode=self.db.mode end
            self:SetOption("mode",v and "single" or (builder.mainMode or "icons"))
        end
        page:Refresh()
    end)
    local barOn=Toggle(area,"Bar On",function() local id=self:BuilderBar();local bar=id and self:FindBar(id);if bar then return bar.enabled end;return self.db.show end,function(v)
        local id=self:BuilderBar()
        if id then self:SetBarOption(id,"enabled",v);builder:Status(v and "Bar on." or "Bar off. Its built-in reminders show on the main display.")
        else self:SetOption("show",v);builder:Status(v and "Main display on." or "Main display off.") end
        page:Refresh()
    end)
    builder.barButton,builder.whenSelect,builder.urgent,builder.barOn=barButton,whenSelect,urgent,barOn
    builder.barLabel,builder.whenLabel=barLabel,whenLabel

    -- The stage: Where chips, the preview viewport, Zoom and Sample.
    local stage=CreateFrame("Frame",nil,area)
    builder.stageFill=W.Fill(stage,T.panel or T.background,"BACKGROUND")
    W.Outline(stage,T.line,"BORDER")
    local viewport=CreateFrame("Frame",nil,stage)
    if viewport.SetClipsChildren then viewport:SetClipsChildren(true) end
    local host=CreateFrame("Frame",nil,viewport);host:SetSize(10,10);host:SetPoint("CENTER")
    host.icons={}
    -- The bar's title: small and unscaled, at the top center of the preview.
    host.title=W.Label(stage,"",nil,0,0,260,T.secondary);host.title:SetJustifyH("CENTER");host.title:SetWordWrap(false)
    addon.Media:BindInterfaceFont(host.title,GameFontHighlight,T.fontSize.small);host.title:Hide()
    host.more=host:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall");host.more:Hide()
    host.empty=W.Label(viewport,"Empty bar. Press + to add its first reminder.",nil,0,0,360,T.muted)
    host.empty:SetJustifyH("CENTER");host.empty:SetWordWrap(false);host.empty:Hide()
    builder.stage,builder.viewport,builder.host=stage,viewport,host
    local marker=host:CreateTexture(nil,"OVERLAY",nil,7);marker:SetColorTexture(T.primary[1],T.primary[2],T.primary[3],1);marker:Hide()
    builder.marker=marker
    -- The + slot at the end of the bar.
    local add=CreateFrame("Button",nil,host);add:RegisterForClicks("LeftButtonUp")
    add.fill=add:CreateTexture(nil,"BACKGROUND");add.fill:SetAllPoints();add.fill:SetColorTexture(0,0,0,0.35)
    add.edges={};for i=1,4 do add.edges[i]=add:CreateTexture(nil,"OVERLAY") end
    add.text=add:CreateFontString(nil,"OVERLAY","GameFontHighlightLarge");add.text:SetPoint("CENTER");add.text:SetText("+")
    add:SetScript("OnEnter",function()
        M.EdgeColor(add,T.primary,1,1)
        if GameTooltip then GameTooltip:SetOwner(add,"ANCHOR_TOP");GameTooltip:SetText("Add a Reminder");GameTooltip:AddLine("Click to choose from every reminder, or drop a spell or item here.",0.8,0.8,0.8,true);GameTooltip:Show() end
    end)
    add:SetScript("OnLeave",function() M.EdgeColor(add,T.lineStrong or T.line,1,1);if GameTooltip then GameTooltip:Hide() end end)
    add:SetScript("OnClick",function()
        if not CanEdit() then return end
        if self:EntryFromCursor() and builder:Drop() then return end
        builder:OpenPicker(add)
    end)
    add:SetScript("OnReceiveDrag",function() builder:Drop() end)
    builder.add=add

    -- Where: a dropdown listing Everywhere and each place with a check; picks
    -- stay open so several places can be switched in one go.
    local whereButton=W.Button(area,"",160,22);whereButton.label:SetWordWrap(false)
    addon.Media:BindInterfaceFont(whereButton.label,GameFontHighlight,T.fontSize.small)
    whereButton.label:ClearAllPoints();whereButton.label:SetPoint("LEFT",8,0);whereButton.label:SetPoint("RIGHT",-8,0)
    whereButton.label:SetJustifyH("CENTER")
    local whereMenu=W.Popup(whereButton,200,24+5*26);W.Texture(whereMenu,"Window")
    local where={}
    for i,p in ipairs({{"all","Everywhere"},PLACES[1],PLACES[2],PLACES[3],PLACES[4]}) do
        local place=p[1]
        local row=Toggle(whereMenu,p[2],function() return builder:Where(place) end,function()
            if not CanEdit() then return end
            builder:SetPlace(place)
            page:Refresh()
        end)
        row.place=place
        row:ClearAllPoints();row:SetPoint("TOPLEFT",whereMenu,"TOPLEFT",14,-10-(i-1)*26);row:SetWidth(172)
        where[i]=row
    end
    whereMenu:SetHeight(20+5*26)
    whereButton:SetScript("OnClick",function()
        if whereMenu:IsShown() then whereMenu:Hide();builder:Watch();return end
        if not CanEdit() then return end
        builder:CloseAll()
        W.PlacePopup(whereMenu,whereButton)
        whereMenu:Show()
        builder:Refresh()
        builder:Watch()
    end)
    whereButton:HookScript("OnEnter",function()
        if GameTooltip then GameTooltip:SetOwner(whereButton,"ANCHOR_TOP");GameTooltip:SetText("Where");GameTooltip:AddLine("Where this bar shows. Pick Everywhere, or any of the places.",0.8,0.8,0.8,true);GameTooltip:Show() end
    end)
    whereButton:HookScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
    whereMenu:SetScript("OnHide",function() builder:Watch() end)
    builder.where,builder.whereButton,builder.whereMenu=where,whereButton,whereMenu
    function builder:WhereText()
        if self:Where("all") then return "Everywhere" end
        local names={}
        for _,p in ipairs(PLACES) do if self:Where(p[1]) then names[#names+1]=p[2] end end
        if #names==0 then return "Nowhere" end
        return #names==1 and names[1] or (names[1].." +"..(#names-1))
    end
    local tag=W.Label(area,"",nil,0,0,140,T.muted);tag:SetJustifyH("RIGHT");tag:SetWordWrap(false)
    local zoomLabel=W.Label(area,"Zoom",nil,0,0,40,T.muted)
    local zooms={}
    for i,z in ipairs(ZOOMS) do
        local chip=Chip(area,z.."x");chip.zoom=z
        chip:SetScript("OnClick",function() builder.zoom=z;builder:Refresh() end)
        chip:HookScript("OnEnter",function()
            if GameTooltip then GameTooltip:SetOwner(chip,"ANCHOR_TOP");GameTooltip:SetText("Zoom "..z.."x");GameTooltip:AddLine("The preview shrinks to fit when the bar is too big.",0.8,0.8,0.8,true);GameTooltip:Show() end
        end)
        chip:HookScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
        zooms[i]=chip
    end
    local fit=W.Label(area,"",nil,0,0,60,T.primary);fit:SetWordWrap(false)
    local delete=W.Button(area,"Delete Bar",96,22,"secondary")
    addon.Media:BindInterfaceFont(delete.label,GameFontHighlight,T.fontSize.small)
    delete:SetScript("OnClick",function()
        local id=self:BuilderBar()
        local bar=id and self:FindBar(id)
        if not bar or not CanEdit() then return end
        if builder.confirmDelete~=id then
            builder.confirmDelete=id;delete.label:SetText("Click Again");builder:Status("Click again to delete "..self:BarName(bar)..".")
            return
        end
        builder.confirmDelete=nil
        local barName=self:BarName(bar)
        if self:DeleteBar(id) then
            self.builderBarId=nil
            builder:Status("Deleted "..barName..". Its built-in reminders are back on the main display.")
        end
        page:Refresh()
    end)
    delete:HookScript("OnEnter",function()
        if GameTooltip then GameTooltip:SetOwner(delete,"ANCHOR_TOP");GameTooltip:SetText("Delete Bar");GameTooltip:AddLine("Click twice. Its built-in reminders go back to the main display.",0.8,0.8,0.8,true);GameTooltip:Show() end
    end)
    delete:HookScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
    builder.deleteButton=delete
    local sampleLabel=W.Label(area,"Sample",nil,0,0,52,T.muted)
    local sample=W.Select(area,130,function()
        local out={};for _,s in ipairs(SAMPLES) do out[#out+1]={id=s[2],label=s[1]} end;return out
    end,function() for _,s in ipairs(SAMPLES) do if s[2]==builder.sample then return s[2],s[1] end end end,
    function(v) builder.sample=v;builder:Refresh() end)
    sample:SetHeight(22);sample:SetWidth(130);sample.label:SetWidth(114)
    builder.tag,builder.zoomLabel,builder.zooms,builder.fitLabel,builder.sampleLabel,builder.sampleSelect=tag,zoomLabel,zooms,fit,sampleLabel,sample
    local status=W.Label(area,"",nil,0,0,400,T.secondary);status:SetWordWrap(false)
    builder.status=status

    -- The bar menu: bars, New Empty Bar and the presets for this character.
    local barMenu=Menu(barButton,280)
    builder.barMenu=barMenu
    barButton:SetScript("OnClick",function()
        if not CanEdit() then return end
        if barMenu:IsShown() then barMenu:Hide();return end
        builder:CloseAll()
        local items={{header="Bars  \194\183  "..builder:CountText()}}
        local selected=self:BuilderBar()
        items[#items+1]={label="Buff Reminders",meta="Main \194\183 "..#self:MainKeys().." Reminders",selected=selected==nil,onClick=function() builder:Select(nil) end}
        local custom=(self:CustomDB() or {}).bars or {}
        for _,bar in ipairs(custom) do
            local barId=bar.id
            items[#items+1]={label=self:BarName(bar),meta=#bar.entries.." Reminders"..(bar.enabled and "" or " \194\183 Off"),selected=selected==barId,onClick=function() builder:Select(barId) end}
        end
        local full=#custom>=D.MAX_BARS
        items[#items+1]={header="Create"}
        items[#items+1]={label="New Empty Bar",disabled=full,onClick=function()
            local ok,id=self:NewBar()
            if ok then builder:Select(id);builder:Status("Bar made. Pick its first reminder.");builder:OpenPicker(builder.add) end
        end}
        local presets=self:Presets()
        if #presets>0 then items[#items+1]={header="From Preset"} end
        for _,p in ipairs(presets) do
            local preset=p
            -- A preset whose reminders are all on bars already would make an empty bar.
            local none=#self:PresetKeys(preset)==0
            items[#items+1]={label=p.name,meta=none and "All on Bars" or (p.class and D.CLASS_NAMES[p.class] or "Every Class"),disabled=full or none,onClick=function()
                local ok,id,skipped=self:NewBarFromPreset(preset.id)
                if ok then
                    builder:Select(id)
                    builder:Status((skipped and #skipped>0) and ("Left where they are: "..table.concat(skipped,", ")..".") or nil)
                end
            end}
        end
        barMenu:SetItems(items)
        W.PlacePopup(barMenu,barButton)
        barMenu:Show()
    end)

    -- Closing: popouts close on a click outside them, a bar switch, combat,
    -- folding and leaving the page.
    local watcher=CreateFrame("Frame",nil,area)
    builder.watcher=watcher
    watcher:SetScript("OnEvent",function(_,event)
        if event=="PLAYER_REGEN_DISABLED" then builder:CloseAll();builder:CancelDrag();builder:Refresh();return end
        if event=="GLOBAL_MOUSE_DOWN" and not builder:MouseInside() then builder:CloseAll() end
    end)
    pcall(watcher.RegisterEvent,watcher,"PLAYER_REGEN_DISABLED")
    area:SetScript("OnHide",function() builder:CloseAll();builder:CancelDrag();builder:StopLive() end)
    area:SetScript("OnShow",function() builder:Refresh() end)
    area:SetScript("OnSizeChanged",function() builder:Layout() end)

    -- Methods ------------------------------------------------------------------
    function builder:Status(text) status:SetText(text or "") end
    function builder:Select(barId)
        self:CloseAll()
        M.builderBarId=barId
        self:Status(barId and ("Editing "..M:BarName(M:FindBar(barId))..".") or "Editing the main display.")
        page:Refresh()
    end
    function builder:SetPlace(place)
        local barId=M:BuilderBar()
        if barId then
            if place=="all" then M:SetBarPlace(barId,"everywhere")
            else
                local bar=M:FindBar(barId)
                if M:BarEverywhere(bar) then for _,p in ipairs(PLACES) do M:SetBarPlace(barId,p[1],p[1]==place) end
                elseif not M:SetBarPlace(barId,place,not bar.where[place]) then self:Status("A bar needs at least one place to show.") end
            end
            return
        end
        local db=M.db.where
        local every=db.world and db.dungeon and db.raid and db.battleground
        if place=="all" then for _,p in ipairs(PLACES) do M:SetGroupOption("where",p[1],true) end
        elseif every then for _,p in ipairs(PLACES) do M:SetGroupOption("where",p[1],p[1]==place) end
        else M:SetGroupOption("where",place,not db[place]) end
    end
    function builder:Where(place)
        local barId=M:BuilderBar()
        local where=barId and M:FindBar(barId).where or M.db.where
        local every=where.world and where.dungeon and where.raid and where.battleground
        if place=="all" then return every end
        return not every and where[place]==true
    end
    function builder:Vertical()
        local look=M:BarLook(M:BuilderBar())
        local g=look and look.grow
        return (g=="down" or g=="up" or g=="centerV") and area:GetWidth()>=560 and not self.folded
    end
    -- Fixed height (head, preview, status line), never shifting with the bar.
    function builder:Height()
        local width=area:GetWidth()
        local narrow=Number(width,1,10000) and width<560 and not self:Vertical()
        return (narrow and (HEAD_H+2*ROW_H+30) or HEAD_H)+STAGE_H+STATUS_H+6
    end
    function builder:CountText()
        return #((M:CustomDB() or {}).bars or {}).." of "..D.MAX_BARS.." Bars"
    end
    function builder:Layout()
        local width=area:GetWidth()
        if not Number(width,1,10000) then return end
        local folded=self.folded
        local height=folded and 30 or self:Height()
        area:SetHeight(height)
        -- The page scroll starts under the builder.
        local top=height+10
        -- The page's tab strip (Icon, Text, General) sits between the builder and the scroll.
        local strip=page.tabStrip
        if strip then
            strip:ClearAllPoints();strip:SetPoint("TOPLEFT",page,"TOPLEFT",0,-(height+6));strip:SetPoint("TOPRIGHT",page,"TOPRIGHT",-24,-(height+6))
            top=top+strip:GetHeight()+2
        end
        page.scroll:ClearAllPoints();page.scroll:SetPoint("TOPLEFT",0,-top);page.scroll:SetPoint("BOTTOMRIGHT",-24,0)
        page.scrollbar:ClearAllPoints();page.scrollbar:SetPoint("TOPRIGHT",-4,-top-4);page.scrollbar:SetPoint("BOTTOMRIGHT",-4,4)
        local vertical=self:Vertical()
        local left,right=0,width
        local pickW=math.min(320,math.max(250,width*0.42))
        stage:SetShown(not folded)
        for _,r in ipairs({whereButton,zoomLabel,fit,sampleLabel,sample}) do r:SetShown(not folded) end
        delete:SetShown(not folded and M:BuilderBar()~=nil)
        for _,c in ipairs(zooms) do c:SetShown(not folded) end
        if folded then whereMenu:Hide() end
        if vertical then left=VERT_W+16 end
        local narrow=(right-left)<560
        -- Head: fold and title, a small description; Bar, Show Condition, toggles on the right.
        fold:ClearAllPoints();fold:SetPoint("TOPLEFT",area,"TOPLEFT",left-4,1)
        title:ClearAllPoints();title:SetPoint("TOPLEFT",area,"TOPLEFT",left+18,-2);title:SetWidth(200)
        local picksX=narrow and left or (right-pickW)
        local picksY=narrow and -(HEAD_H-8) or 0
        intro:ClearAllPoints();intro:SetPoint("TOPLEFT",area,"TOPLEFT",left+18,-22)
        intro:SetWidth(math.max(120,(narrow and right-left or picksX-left)-30))
        intro:SetShown(not folded)
        local labelW=104
        barLabel:ClearAllPoints();barLabel:SetPoint("RIGHT",barButton,"LEFT",-8,0);barLabel:SetWidth(labelW-8)
        barButton:ClearAllPoints();barButton:SetPoint("TOPLEFT",area,"TOPLEFT",picksX+labelW,picksY);barButton:SetSize(pickW-labelW,ROW_H)
        barButton.label:SetWidth(pickW-labelW-16)
        whenLabel:ClearAllPoints();whenLabel:SetPoint("RIGHT",whenSelect,"LEFT",-8,0);whenLabel:SetWidth(labelW-8)
        whenSelect:ClearAllPoints();whenSelect:SetPoint("TOPLEFT",area,"TOPLEFT",picksX+labelW,picksY-ROW_H-4);whenSelect:SetSize(pickW-labelW,ROW_H)
        whenSelect.label:SetWidth(pickW-labelW-16)
        if folded then
            for _,r in ipairs({whenLabel,whenSelect,urgent,barOn}) do r:SetShown(false) end
            if narrow then barLabel:Hide();barButton:Hide() else barLabel:Show();barButton:Show() end
            status:Hide()
            return
        end
        for _,r in ipairs({barLabel,barButton,whenLabel,whenSelect,urgent,barOn}) do r:Show() end
        local togY=picksY-2*ROW_H-8
        barOn:Fit();urgent:Fit()
        barOn:ClearAllPoints();barOn:SetPoint("TOPRIGHT",area,"TOPLEFT",picksX+pickW,togY)
        urgent:ClearAllPoints();urgent:SetPoint("RIGHT",barOn,"LEFT",-14,0)
        local headH=narrow and (HEAD_H+2*ROW_H+30) or HEAD_H
        -- Stage: the preview takes all of it; Where (top left), Sample (top right)
        -- and the zoom chips (bottom left) sit in its corners.
        local stageTop,stageLeft,stageRight,stageBottom
        if vertical then stageTop,stageLeft,stageRight,stageBottom=0,0,VERT_W,height-2
        else stageTop,stageLeft,stageRight,stageBottom=headH,0,right,headH+STAGE_H end
        stage:ClearAllPoints();stage:SetPoint("TOPLEFT",area,"TOPLEFT",stageLeft,-stageTop);stage:SetSize(stageRight-stageLeft,stageBottom-stageTop)
        tag:Hide()
        -- Corner controls draw above the preview's background.
        for _,f in ipairs({whereButton,sample,delete}) do f:SetFrameLevel(stage:GetFrameLevel()+6) end
        for _,c in ipairs(zooms) do c:SetFrameLevel(stage:GetFrameLevel()+6) end
        local whereW=whereButton:GetWidth()
        local zoomW=0;for _,c in ipairs(zooms) do zoomW=zoomW+c:Fit()+4 end
        local sampleW=sample:GetWidth()
        local footLeft=vertical and left or 8
        whereButton:ClearAllPoints();sample:ClearAllPoints();sampleLabel:ClearAllPoints();fit:ClearAllPoints()
        local zx,zy
        if vertical then
            -- The column beside the head: Where, Zoom, Sample stacked.
            local y=HEAD_H+4
            whereButton:SetPoint("TOPLEFT",area,"TOPLEFT",footLeft,-y)
            zoomLabel:ClearAllPoints();zoomLabel:SetPoint("TOPLEFT",area,"TOPLEFT",footLeft,-(y+32));zoomLabel:Show()
            zx,zy=footLeft+42,y+28
            sampleLabel:SetPoint("TOPLEFT",area,"TOPLEFT",footLeft,-(y+60));sampleLabel:Show()
            sample:SetPoint("TOPLEFT",area,"TOPLEFT",footLeft+56,-(y+56))
            fit:SetJustifyH("LEFT")
            self.footW=0
        else
            whereButton:SetPoint("TOPLEFT",stage,"TOPLEFT",6,-6)
            sample:SetPoint("TOPRIGHT",stage,"TOPRIGHT",-6,-6);sampleLabel:Hide()
            delete:ClearAllPoints();delete:SetPoint("BOTTOMRIGHT",stage,"BOTTOMRIGHT",-6,6)
            zoomLabel:Hide()
            zx,zy=8,stageBottom-26
            fit:SetJustifyH("RIGHT");fit:SetPoint("TOPRIGHT",stage,"BOTTOMRIGHT",-2,-3)
            -- How far the corner controls reach in from each side.
            self.footW=math.max(whereW,zoomW,sampleW,delete:IsShown() and delete:GetWidth() or 0)+12
        end
        for _,c in ipairs(zooms) do local w=c:GetWidth();c:ClearAllPoints();c:SetPoint("TOPLEFT",area,"TOPLEFT",zx,-zy);zx=zx+w+4 end
        if vertical then fit:SetPoint("TOPLEFT",area,"TOPLEFT",zx+6,-(zy+4)) end
        -- Viewport: the whole stage (or the whole column).
        viewport:ClearAllPoints()
        if vertical then viewport:SetPoint("TOPLEFT",stage,"TOPLEFT",4,-22);viewport:SetPoint("BOTTOMRIGHT",stage,"BOTTOMRIGHT",-4,4)
        else viewport:SetPoint("TOPLEFT",stage,"TOPLEFT",2,-2);viewport:SetPoint("BOTTOMRIGHT",stage,"BOTTOMRIGHT",-2,2) end
        status:ClearAllPoints();status:Show()
        if vertical then status:SetPoint("BOTTOMLEFT",area,"BOTTOMLEFT",left,2);status:SetWidth(right-left)
        else status:SetPoint("TOPLEFT",stage,"BOTTOMLEFT",2,-3);status:SetWidth(right-80) end
        self:Paint()
    end
    function builder:PreviewRec()
        local barId=M:BuilderBar()
        local bar=barId and M:FindBar(barId)
        local look=M:BarLook(barId)
        local id=barId and (M.BAR_PREFIX..barId) or M.MAIN_ID
        self.rec=self.rec or {frame=host,preview=true}
        local rec=self.rec
        rec.id,rec.bar=id,bar
        rec.ctx={look=look,id=id,font=M:TextFont(look.timerFont)}
        rec.onIcon=function(b) builder:Hook(b) end
        return rec,look,barId
    end
    function builder:Paint()
        if self.folded or not Visible(area) then return end
        local rec,look,barId=self:PreviewRec()
        local list=M:BuilderSamples(barId,self.sample,GetTime and GetTime() or 0)
        self.list=list
        host.more:Hide();host.title:Hide()
        local more=0
        if M:Mode(rec)=="single" and #list>1 then
            local rank=function(e) return e.status=="missing" and -1 or e.status=="expiring" and (e.left or 0) or 1e9 end
            local best=list[1];for _,e in ipairs(list) do if rank(e)<rank(best) then best=e end end
            more=#list-1;list={best}
        end
        local grow=look.grow=="center" and "centerH" or look.grow
        local vertical=grow=="down" or grow=="up" or grow=="centerV"
        -- Room for every text the look can show, so the zoom (and the icons' size)
        -- is the same for every bar with this look, whatever its reminders.
        local top,bottom,_,_,extra=M:Bands(list,true,look,rec.id,rec,true)
        local width,height,gap=look.iconWidth,look.iconHeight,look.spacing
        local slotW=width+extra
        local n=#list+((M:Mode(rec)=="single") and 0 or 1)
        local titleH=0
        local titled=barId and look.title and rec.bar
        if titled then
            host.title:SetText(string.upper(M:BarName(rec.bar)));host.title:ClearAllPoints();host.title:SetPoint("TOP",stage,"TOP",0,-10);host.title:Show()
        end
        local cellW,cellH=slotW+gap,top+height+bottom+gap
        local frameW=vertical and slotW or math.max(1,n*slotW+(n-1)*gap)
        local frameH=vertical and math.max(1,n*(top+height+bottom)+(n-1)*gap) or (top+height+bottom)
        local function Place(region,i)
            region:ClearAllPoints()
            local k=(grow=="left" or grow=="up") and (n-i+1) or i
            if vertical then region:SetPoint("TOPLEFT",host,"TOPLEFT",extra/2,-titleH-top-(k-1)*cellH)
            else region:SetPoint("TOPLEFT",host,"TOPLEFT",extra/2+(k-1)*cellW,-titleH-top) end
        end
        -- slotIndex: the reminder's place on the bar (Most Urgent Only shows one).
        for i,e in ipairs(list) do
            local b=M:PaintIcon(i,e,true,rec)
            b.slotIndex=e.slot or i
            Place(b,i)
        end
        -- Unused icons hide; glows on shown ones keep running between repaints.
        for i=#list+1,#host.icons do
            local b=host.icons[i]
            b:Hide();if b.glowFrame then addon.IconKit.Stop(b.glowFrame) end
        end
        if M:Mode(rec)~="single" then
            add:SetSize(width,height);Place(add,n)
            M.EdgeColor(add,T.lineStrong or T.line,1,1)
            add:Show()
        else add:Hide() end
        if more>0 then host.more:SetText("+"..more.." More");host.more:ClearAllPoints();host.more:SetPoint("LEFT",host,"RIGHT",6,0);host.more:Show() end
        host:SetSize(frameW+(more>0 and 50 or 0),frameH+titleH)
        host.empty:SetShown(#list==0)
        -- Zoom: the chosen step when it fits, else the largest that does; below 1x only if 1x doesn't fit.
        local vw,vh=viewport:GetWidth(),viewport:GetHeight()
        local hw,hh=host:GetWidth(),host:GetHeight()
        local zoom=self.zoom
        if Number(vw,1,10000) and Number(vh,1,10000) and Number(hw,1,10000) and Number(hh,1,10000) then
            -- The largest size that fits, kept clear of the Zoom chips in the bottom-left
            -- corner: a bar both tall and wide enough to reach them gets the larger of
            -- "above them" and "beside them".
            -- A title takes a line at the top center: the bar sits below it.
            if titled then vh=vh-20 end
            local most=math.min((vw-8)/hw,(vh-8)/hh)
            local footW=self.footW or 0
            if footW>0 and hh*most>vh-2*FOOT_H and hw*most>vw-2*footW then
                most=math.max(math.min(most,(vh-2*FOOT_H-4)/hh),math.min(most,(vw-2*footW-8)/hw))
            end
            most=math.max(0.2,most)
            -- An empty bar shows its + at real size, with the note under it.
            if #list==0 then most=math.min(most,1) end
            zoom=math.min(self.zoom,most)
            for _,c in ipairs(zooms) do c:SetEnabled(c.zoom==1 or c.zoom<=most+0.001);c:SetSelected(c.zoom==self.zoom) end
        end
        host:SetScale(zoom)
        local y=(titled and -10 or 0)+(#list==0 and 8 or 0)
        host:ClearAllPoints();host:SetPoint("CENTER",viewport,"CENTER",0,y/zoom)
        if #list==0 then
            host.empty:ClearAllPoints();host.empty:SetPoint("TOP",viewport,"CENTER",0,y-(host:GetHeight()*zoom)/2-6)
        end
        fit:SetText(zoom<self.zoom-0.001 and ("Fit "..(math.floor(zoom*10)/10).."x") or "")
        -- Icons repainted at the new scale snap their borders to it.
        if zoom~=self.paintedZoom then self.paintedZoom=zoom;for i,e in ipairs(list) do M:PaintIcon(i,e,true,rec) end end
        if self.sample=="live" then self:StartLive() else self:StopLive() end
    end
    function builder:StartLive()
        if self.live then return end
        self.live=true
        local elapsed=0
        viewport:SetScript("OnUpdate",function(_,dt)
            elapsed=elapsed+dt
            if elapsed<0.1 then return end
            elapsed=0
            if not self.dragging then self:Paint() end
        end)
    end
    function builder:StopLive() self.live=false;viewport:SetScript("OnUpdate",nil) end

    -- Icon clicks and drags.
    function builder:Hook(b)
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnEnter",function()
            if not GameTooltip or not b.entry then return end
            GameTooltip:SetOwner(b,"ANCHOR_TOP")
            GameTooltip:SetText(M:EntryName(b.entry))
            GameTooltip:AddLine("Click to configure this icon. Drag to move it.",0.8,0.8,0.8,true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
        b:SetScript("OnClick",function(_,button)
            if button~="LeftButton" or not CanEdit() or not b.slotIndex then return end
            if builder.slotMenu and builder.slotMenu:IsShown() and builder.slotIndex==b.slotIndex then builder:CloseAll();return end
            builder:OpenSlot(b.slotIndex,b)
        end)
        b:SetScript("OnDragStart",function() if CanEdit() then builder:BeginDrag(b) end end)
        b:SetScript("OnDragStop",function() builder:EndDrag() end)
        b:SetScript("OnReceiveDrag",function() builder:Drop() end)
    end
    -- A ghost of the icon follows the cursor (outside the scroll clip); one marker
    -- shows where it lands. The game cursor is never used, so nothing can be
    -- dropped on action bars.
    function builder:BeginDrag(b)
        self:CloseAll()
        local ghost=self.ghost
        if not ghost then
            ghost=CreateFrame("Frame",nil,UIParent);ghost:SetFrameStrata("TOOLTIP");ghost:EnableMouse(false)
            ghost.icon=ghost:CreateTexture(nil,"ARTWORK");ghost.icon:SetAllPoints()
            self.ghost=ghost
        end
        ghost:SetSize(b:GetWidth()*b:GetEffectiveScale()/UIParent:GetEffectiveScale(),b:GetHeight()*b:GetEffectiveScale()/UIParent:GetEffectiveScale())
        ghost.icon:SetTexture(b.icon:GetTexture());ghost.icon:SetTexCoord(b.icon:GetTexCoord());ghost:SetAlpha(0.75)
        b:SetAlpha(0.35)
        self.dragging={button=b,from=b.slotIndex}
        ghost:SetScript("OnUpdate",function()
            local x,y=GetCursorPosition()
            local scale=UIParent:GetEffectiveScale()
            ghost:ClearAllPoints();ghost:SetPoint("CENTER",UIParent,"BOTTOMLEFT",x/scale,y/scale)
            self:MarkDrop()
        end)
        ghost:Show()
    end
    -- Where the dragged icon would land: before the first icon whose center the
    -- cursor hasn't passed.
    function builder:DropIndex()
        local x,y=GetCursorPosition()
        local look=M:BarLook(M:BuilderBar())
        local g=look.grow
        local vertical=g=="down" or g=="up" or g=="centerV"
        local reverse=g=="left" or g=="up"
        local count=#(self.list or {})
        local index=count+1
        for i=1,count do
            local b=host.icons[i]
            local cx,cy=b:GetCenter()
            if cx then
                local s=b:GetEffectiveScale()
                local before
                if vertical then before=reverse and (y<cy*s) or (y>cy*s) else before=reverse and (x>cx*s) or (x<cx*s) end
                if before then index=math.min(index,i) end
            end
        end
        return index
    end
    function builder:MarkDrop()
        local index=self:DropIndex()
        local b=host.icons[index] or host.icons[#(self.list or {})]
        if not b or not b:IsShown() then marker:Hide();return end
        local look=M:BarLook(M:BuilderBar())
        local vertical=look.grow=="down" or look.grow=="up" or look.grow=="centerV"
        marker:ClearAllPoints()
        local after=index>#(self.list or {})
        if vertical then
            marker:SetSize(b:GetWidth(),2)
            marker:SetPoint(after and "TOPLEFT" or "BOTTOMLEFT",b,after and "BOTTOMLEFT" or "TOPLEFT",0,after and -2 or 2)
        else
            marker:SetSize(2,b:GetHeight())
            marker:SetPoint(after and "TOPLEFT" or "TOPRIGHT",b,after and "TOPRIGHT" or "TOPLEFT",after and 2 or -2,0)
        end
        marker:Show()
    end
    function builder:CancelDrag()
        if self.ghost then self.ghost:SetScript("OnUpdate",nil);self.ghost:Hide() end
        marker:Hide()
        if self.dragging and self.dragging.button then self.dragging.button:SetAlpha(1) end
        self.dragging=nil
    end
    function builder:EndDrag()
        local drag=self.dragging
        if not drag then return end
        local to=self:DropIndex()
        self:CancelDrag()
        if to>drag.from then to=to-1 end
        to=math.max(1,math.min(to,#(self.list or {})))
        if to~=drag.from and CanEdit() then
            if M:MoveSlot(M:BuilderBar(),drag.from,to) then self:Status("Moved "..M:EntryName(self.list[drag.from])..".") end
        end
        page:Refresh()
    end
    -- A spell or item dropped from the spellbook or bags adds it (custom bars).
    function builder:Drop()
        local barId=M:BuilderBar()
        local entry=M:EntryFromCursor()
        if not entry then return false end
        if not barId then self:Status("Spells and items go on custom bars. Make one in the Bar menu.");return true end
        self:Add(entry)
        if type(ClearCursor)=="function" then pcall(ClearCursor) end
        return true
    end
    function builder:Add(entry)
        local barId=M:BuilderBar()
        local info=M:EntryInfo(entry)
        if not barId then
            if entry.kind~="builtin" then self:Status("Spells and items go on custom bars. Make one in the Bar menu.");return false end
            if M:MainAdd(entry.key) then self:Status("Added "..info.label.." to the main display.");page:Refresh();return true end
            self:Status("Change bars outside combat.");return false
        end
        local bar=M:FindBar(barId)
        local ok,reason,where=M:AddEntry(barId,entry)
        if not ok and reason=="placed" and where and where.id~=barId then
            local from=M:BarName(where)
            ok,reason=M:MoveEntryTo(barId,entry)
            if ok then self:Status("Moved "..info.label.." from "..from.." to "..M:BarName(bar)..".");page:Refresh();return true end
        end
        if ok then self:Status("Added "..info.label.." to "..M:BarName(bar)..".")
        elseif reason=="placed" then self:Status(info.label.." is already on this bar.")
        elseif reason=="full" then self:Status(M:BarName(bar).." is full ("..D.MAX_ENTRIES.." reminders).")
        else self:Status("Change bars outside combat.") end
        page:Refresh()
        return ok
    end

    -- Popouts opened from the preview (the + list, an icon's popout) keep the
    -- page's scale whatever the zoom, and sit just under the preview (above it
    -- when the screen has no room below), lined up with the icon clicked.
    function builder:PlacePopout(menu,anchor)
        local ui=UIParent:GetEffectiveScale()
        local own=area:GetEffectiveScale()
        local scale=own/ui
        menu:SetScale(scale)
        local x=0
        local ax,sx=anchor and anchor.GetLeft and anchor:GetLeft(),stage:GetLeft()
        if Number(ax,-100000,100000) and Number(sx,-100000,100000) then
            x=(ax*anchor:GetEffectiveScale()-sx*stage:GetEffectiveScale())/own
        end
        local room=stage:GetWidth()
        if Number(room,1,10000) then x=math.max(0,math.min(x,room-menu:GetWidth())) end
        local bottom=stage:GetBottom()
        local below=Number(bottom,-100000,100000) and bottom*stage:GetEffectiveScale()/ui or 1000
        menu:ClearAllPoints()
        if below<menu:GetHeight()*scale+8 then menu:SetPoint("BOTTOMLEFT",stage,"TOPLEFT",x,4)
        else menu:SetPoint("TOPLEFT",stage,"BOTTOMLEFT",x,-4) end
    end
    function builder:MouseInside()
        -- Listed by key: a popout not made yet is nil, and ipairs would stop there.
        for _,key in ipairs({"slotMenu","picker","barMenu","whereMenu","viewport"}) do
            local f=self[key]
            if f and Visible(f) and f:IsMouseOver() then return true end
        end
        for menu in pairs(addon.fontDropdownMenus or {}) do if Visible(menu) and menu:IsMouseOver() then return true end end
        if ColorPickerFrame and ColorPickerFrame:IsShown() then return true end
        return false
    end
    function builder:Watch()
        local open=(self.slotMenu and self.slotMenu:IsShown()) or (self.picker and self.picker:IsShown()) or whereMenu:IsShown()
        if open then pcall(watcher.RegisterEvent,watcher,"GLOBAL_MOUSE_DOWN") else pcall(watcher.UnregisterEvent,watcher,"GLOBAL_MOUSE_DOWN") end
    end
    function builder:CloseAll()
        if self.slotMenu then self.slotMenu:Hide() end
        if self.picker then self.picker:Hide() end
        whereMenu:Hide()
        barMenu:Hide()
        if addon.CloseFontDropdown then addon:CloseFontDropdown() end
        self.slotIndex=nil
        self:Watch()
    end

    function builder:Refresh()
        local can=CanEdit()
        local barId=M:BuilderBar()
        local bar=barId and M:FindBar(barId)
        barButton.label:SetText(bar and M:BarName(bar) or "Buff Reminders")
        barButton:SetEnabled(can)
        whenSelect:Refresh();whenSelect:SetEnabled(can)
        urgent:Refresh(can);barOn:Refresh(can)
        for _,c in ipairs(where) do c:Refresh(can);c.selected=self:Where(c.place) end
        whereButton.label:SetText("Where: "..self:WhereText());whereButton:SetEnabled(can)
        if self.confirmDelete~=barId then self.confirmDelete=nil end
        delete.label:SetText(self.confirmDelete and "Click Again" or "Delete Bar");delete:SetEnabled(can)
        tag:SetText((bar and "Custom Bar" or "Main Display")..((bar and not bar.enabled or (not bar and not M.db.show)) and "  \194\183  Off" or ""))
        sample:Refresh()
        add:SetEnabled(can)
        if self.slotMenu and self.slotMenu:IsShown() and self.RefreshSlot then self:RefreshSlot() end
        self:Layout()
    end

    -- The + picker: every reminder there is, greyed where placed elsewhere.
    function builder:OpenPicker(anchor)
        local picker=self.picker
        if picker and picker:IsShown() then self:CloseAll();return end
        self:CloseAll()
        local WIDTH,ROWS=340,10
        if not picker then
            picker=W.Popup(anchor,WIDTH,360);W.Texture(picker,"Window")
            picker.title=W.Label(picker,"",nil,12,-10,WIDTH-24,T.text)
            picker.search=CreateFrame("EditBox",nil,picker);picker.search:SetSize(WIDTH-24,24);picker.search:SetPoint("TOPLEFT",12,-30)
            picker.search:SetAutoFocus(false);picker.search:SetFontObject(GameFontHighlight);picker.search:SetTextInsets(8,8,0,0)
            addon.Media:BindInterfaceFont(picker.search,GameFontHighlight);W.Texture(picker.search,"InputField")
            picker.search:SetScript("OnEscapePressed",function(box) box:ClearFocus() end)
            picker.search:SetScript("OnTextChanged",function() picker.offset=0;builder:FillPicker() end)
            picker.search:SetScript("OnEnterPressed",function(box)
                local text=box:GetText() or ""
                local entry=M:BuilderBar() and M:EntryFromText(text)
                if entry then box:SetText("");box:ClearFocus();builder:Add(entry);builder:FillPicker() else box:ClearFocus() end
            end)
            picker.hint=W.Label(picker,"Search, or type a spell or item name or ID and press Enter.",nil,12,-58,WIDTH-24,T.muted)
            picker.rows={}
            for i=1,ROWS do
                local r=W.Button(picker,"",WIDTH-24,24,"tab")
                r.icon=r:CreateTexture(nil,"ARTWORK");r.icon:SetSize(20,20);r.icon:SetPoint("LEFT",6,0);r.icon:SetTexCoord(0.07,0.93,0.07,0.93)
                r.label:ClearAllPoints();r.label:SetPoint("LEFT",32,0);r.label:SetJustifyH("LEFT");r.label:SetWordWrap(false)
                r.where=W.Label(r,"",nil,0,0,130,T.muted);r.where:ClearAllPoints();r.where:SetPoint("RIGHT",-8,0);r.where:SetJustifyH("RIGHT");r.where:SetWordWrap(false)
                r.label:SetPoint("RIGHT",r.where,"LEFT",-6,0)
                r.heading=W.Label(picker,"",nil,0,0,WIDTH-24,T.secondary)
                r:SetScript("OnClick",function()
                    local item=r.item
                    if not item or item.header then return end
                    if item.status=="here" then builder:Status(item.info.label.." is already on this bar.");return end
                    builder:Add(item.entry);builder:FillPicker()
                end)
                picker.rows[i]=r
            end
            picker:EnableMouseWheel(true)
            picker:SetScript("OnMouseWheel",function(_,delta) picker.offset=math.max(0,(picker.offset or 0)-delta*3);builder:FillPicker() end)
            picker:SetScript("OnHide",function() builder:Watch() end)
            self.picker=picker
        end
        picker.offset=0;picker.search:SetText("")
        self:FillPicker()
        self:PlacePopout(picker,anchor)
        picker:Show()
        self:Watch()
    end
    function builder:FillPicker()
        local picker=self.picker
        if not picker then return end
        local barId=M:BuilderBar()
        local bar=barId and M:FindBar(barId)
        picker.title:SetText("Add to "..(bar and M:BarName(bar) or "the Main Display"))
        local query=(picker.search:GetText() or ""):lower()
        local items={}
        for _,g in ipairs(M:Catalog(barId,barId==nil)) do
            local group={}
            for _,item in ipairs(g.items) do
                if query=="" or (item.info.label or ""):lower():find(query,1,true) then group[#group+1]=item end
            end
            if #group>0 then
                items[#items+1]={header=true,title=g.title}
                for _,item in ipairs(group) do
                    -- On the main display, a built-in reminder already there is "here".
                    if not barId and item.entry.kind=="builtin" and M:OnMain(D.byKey[item.entry.key]) then item.status="here" end
                    items[#items+1]=item
                end
            end
        end
        local rows=picker.rows
        picker.offset=math.max(0,math.min(picker.offset or 0,math.max(0,#items-#rows)))
        local y=-82
        for i,r in ipairs(rows) do
            local item=items[picker.offset+i]
            r.item=item;r.heading:Hide()
            if item and item.header then
                r:Hide();r.heading:SetText(item.title);r.heading:ClearAllPoints();r.heading:SetPoint("TOPLEFT",picker,"TOPLEFT",14,y-6);r.heading:Show()
            elseif item then
                r:ClearAllPoints();r:SetPoint("TOPLEFT",picker,"TOPLEFT",12,y)
                r.label:SetText(item.info.label);r.icon:SetTexture(item.info.icon or 134400)
                local here=item.status=="here"
                r.icon:SetDesaturated(here);r.icon:SetAlpha(here and 0.5 or 1)
                r:SetLabelColor(here and T.muted or nil)
                local text=here and "On This Bar" or item.status=="placed" and ("On "..item.placedIn.." \194\183 Moves Here")
                    or item.status=="main" and (barId and "On Buff Reminders \194\183 Moves Here" or "Turns It On") or "Add as Custom"
                r.where:SetText(text);r.where:SetTextColor(unpack(item.status=="placed" and T.primary or T.muted))
                r:SetEnabled(CanEdit());r:Show()
            else r:Hide() end
            if item then y=y-26 end
        end
        picker:SetHeight(-y+10)
    end

    page.refreshers[#page.refreshers+1]=function() builder:Refresh() end
    -- Spells and items dropped on the bar's area add them, like the +.
    stage:EnableMouse(true);stage:SetScript("OnReceiveDrag",function() builder:Drop() end)
    return builder
end
