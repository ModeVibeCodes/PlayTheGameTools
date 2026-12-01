local _,addon=...
local M=addon.BuffReminders
if not M then return end
local D=addon.BuffRemindersData
local Public,Number=D.Public,D.Number

-- Two plain (unprotected) displays, each placed and styled in Layout:
--   buffReminders       your reminders as icons, text or the single most urgent one
--   buffRemindersGroup  the group watcher: one small icon per player with their name
-- Neither frame takes secure actions; BuffRemindersSecure.lua lays click
-- buttons over them out of combat, and BuffRemindersMenu.lua adds the choice menus.
local MAIN,GROUP="buffReminders","buffRemindersGroup"
M.MAIN_ID,M.GROUP_ID=MAIN,GROUP
-- Displays are records: the module itself is the main display's record (its
-- frame, slots and frozen combat layout), and each custom bar has one (see
-- M:SyncBars below). Click buttons come from one pool per display.
M.pool,M.groupPool="main","group"
local WHITE={1,1,1}
local LABEL_COLOR={0.91,0.89,0.81}
local FALLBACK_ICON=134400
local OUTLINE_FLAGS={none="",outline="OUTLINE",thick="THICKOUTLINE"}

local function Paint(texture,color,alpha) texture:SetColorTexture(color[1],color[2],color[3],alpha or 1) end

local function Text(parent,size,scope)
    local text=parent:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    addon.Media:BindInterfaceFont(text,GameFontHighlight,size,scope)
    text.baseSize=size
    text:SetShadowColor(0,0,0,1);text:SetShadowOffset(1,-1)
    text:SetWordWrap(false)
    return text
end

-- Border drawn inside the icon, so its size never changes the icon's footprint.
local function Edges(frame)
    local edges={}
    for i=1,4 do edges[i]=frame:CreateTexture(nil,"OVERLAY") end
    return edges
end
-- Edges are snapped to whole physical pixels (PixelUtil, at the button's own
-- effective scale), so a 1 px border is one crisp pixel at any UI scale or zoom.
local function EdgeColor(button,color,alpha,size)
    size=size or 1
    local px=size>0 and addon.IconKit.Snap(button,size,1) or 0
    local e=button.edges
    if button.edgeSize~=px then
        button.edgeSize=px
        e[1]:ClearAllPoints();e[1]:SetPoint("TOPLEFT");e[1]:SetPoint("TOPRIGHT");e[1]:SetHeight(px)
        e[2]:ClearAllPoints();e[2]:SetPoint("BOTTOMLEFT");e[2]:SetPoint("BOTTOMRIGHT");e[2]:SetHeight(px)
        e[3]:ClearAllPoints();e[3]:SetPoint("TOPLEFT");e[3]:SetPoint("BOTTOMLEFT");e[3]:SetWidth(px)
        e[4]:ClearAllPoints();e[4]:SetPoint("TOPRIGHT");e[4]:SetPoint("BOTTOMRIGHT");e[4]:SetWidth(px)
        for _,t in ipairs(e) do if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false);t:SetTexelSnappingBias(0) end end
    end
    for _,t in ipairs(e) do
        if color and px>0 then Paint(t,color,alpha or 1);t:Show() else t:Hide() end
    end
end
M.EdgeColor=EdgeColor

-- Icon button: icon, state border, timer, charges, hand label and an optional player name.
local function Icon(self,parent,scope)
    local b=CreateFrame("Button",nil,parent)
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetAllPoints();b.icon:SetTexCoord(0.07,0.93,0.07,0.93)
    b.edges=Edges(b)
    b.timer=Text(b,11,scope);b.count=Text(b,10,scope);b.name=Text(b,9,scope);b.label=Text(b,10,scope)
    b.status=Text(b,12,scope)
    b.count:SetPoint("TOPRIGHT",-2,-2)
    b:SetScript("OnEnter",function() self:ShowTooltip(b) end)
    b:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
    b:SetScript("OnClick",function(_,button)
        if button=="RightButton" and b.entry and not b.entry.sample then self:Dismiss(b.dismissKey or b.entry.key) end
        if button=="LeftButton" and b.entry and b.entry.carrot then self:CarrotClick(b.entry) end
    end)
    b:Hide()
    return b
end

function M:CreateDisplay()
    if self.frame then return end
    local T=addon.InterfaceTheme
    local f=CreateFrame("Frame","PlayTheGameToolsBuffRemindersFrame",UIParent)
    self.frame=f
    f:Hide();f:SetSize(200,48);f:SetFrameStrata("MEDIUM");f:SetClampedToScreen(true);f:EnableMouse(false)
    -- A real rectangle before Layout registers it; Position Manager takes over from there.
    f:SetPoint("CENTER",UIParent,"CENTER",self.db.x,self.db.y)
    f.background=f:CreateTexture(nil,"BACKGROUND");f.background:SetAllPoints()
    addon.Media:PaintSurface(f.background,T.panel,0.55,MAIN)
    f.icons={};f.rows={}
    f.label=Text(f,12,MAIN);f.sub=Text(f,10,MAIN)
    f.empty=Text(f,11,MAIN);f.empty:SetPoint("CENTER");f.empty:SetTextColor(T.muted[1],T.muted[2],T.muted[3])

    local g=CreateFrame("Frame","PlayTheGameToolsBuffRemindersGroupFrame",UIParent)
    self.groupFrame=g
    g:Hide();g:SetSize(200,60);g:SetFrameStrata("MEDIUM");g:SetClampedToScreen(true);g:EnableMouse(false)
    g:SetPoint("CENTER",UIParent,"CENTER",self.db.groupX,self.db.groupY)
    g.background=g:CreateTexture(nil,"BACKGROUND");g.background:SetAllPoints()
    addon.Media:PaintSurface(g.background,T.panel,0.6,GROUP)
    g.headers={};g.tiles={};g.rows={}
end

-- Every display record: the main display first, then the custom bars.
function M:Displays()
    local out={self}
    for _,rec in ipairs(self.barRecs or {}) do out[#out+1]=rec end
    return out
end

function M:IconFor(e)
    local b,s=e.buff,e.state or {}
    if b.useItem then return self:ItemIcon(b.useItem) or FALLBACK_ICON end
    if s.icon and Public(s.icon) and not self:HasMenu(b) then return s.icon end
    if b.kind=="totem" then
        local t=D.TotemType(b.element,self.db.totems[b.element])
        local id=t and (self:Best(t.spells) or t.spells[1])
        return id and self:SpellIcon(id) or FALLBACK_ICON
    end
    if b.kind=="food" then
        local id=self:LastFood()
        return id and self:ItemIcon(id) or b.icon
    end
    if b.kind=="carrot" then return self:ItemIcon(D.CARROT) or FALLBACK_ICON end
    if b.key=="weaponOil" then
        local id=self:LastItem(b) or D.items.weaponOil[1]
        return self:ItemIcon(id) or b.icon
    end
    if b.poison or b.key=="weaponStone" then
        local list=D.items[self:ItemFamily(b)] or {}
        local id=self:BestItem(list) or list[1]
        return id and self:ItemIcon(id) or FALLBACK_ICON
    end
    if b.key=="soulstone" then return self:ItemIcon(self:BestItem(D.items.soulstone) or 5232) or self:SpellIcon(693) or FALLBACK_ICON end
    if b.kind=="bagitem" then
        local list=D.items[b.items] or {}
        local id=self:BestItem(list) or list[1]
        return id and self:ItemIcon(id) or FALLBACK_ICON
    end
    if b.kind=="ammo" then
        local kind=self.RangedAmmoKind and self:RangedAmmoKind() or "arrow"
        return (self.bagAmmo and self.bagAmmo.icons[kind]) or D.AMMO_ICONS[kind] or D.AMMO_ICONS.arrow
    end
    if b.icon then return b.icon end
    local chain=self:ChainFor(b)
    local id=chain and (self:Best(chain) or chain[1]) or (b.detect and b.detect[1])
    return id and self:SpellIcon(id) or FALLBACK_ICON
end

local function Clock(seconds)
    if seconds>=3600 then return math.floor(seconds/3600+0.5).."h" end
    if seconds>=60 then return math.ceil(seconds/60).."m" end
    return math.max(0,math.floor(seconds+0.5)).."s"
end
M.Clock=Clock

function M:TimerText(e)
    if e.carrot then return e.carrot=="equip" and "Equip" or "Remove" end
    if e.status=="missing" then return "Missing" end
    if e.status=="unknown" then return "?" end
    -- In combat the timer keeps counting from the last read; it shows the number only.
    if e.left and e.left>0 then return Clock(e.left) end
    if e.charges then return e.charges.."c" end
    return ""
end

-- "MH" / "OH" or "Main Hand" / "Off Hand", for per-hand reminders only.
function M:HandLabel(b,look)
    if not b or not b.hand then return end
    if (look or self.db.look).labelStyle=="long" then return b.hand==1 and "Main Hand" or "Off Hand" end
    return b.hand==1 and "MH" or "OH"
end

-- The name a reminder shows: "Poison Missing (MH)", "Windfury Totem Missing", "Arcane Intellect 3m".
function M:EntryName(e)
    local b=e.buff
    if e.combined then return e.combined end
    if b.kind=="totem" then
        local t=D.TotemType(b.element,self.db.totems[b.element]);return t and t.label or b.name
    end
    if b.key=="soulstone" then
        if e.resource=="none" then return "Soulstone (no shard)" end
        if not self:BestItem(D.items.soulstone) and e.status=="missing" then return "Create Soulstone" end
        return "Soulstone"
    end
    if b.choice and b.kind~="weapon" and b.key~="armor" and b.key~="demonPet" then return D.ChoiceLabel(b.choice,self.db.choices[b.choice]) or b.name end
    return b.name
end

-- Dimmed when it can't be applied now; one you can make (none carried) is not.
function M.Dim(e) return e.resource~="ok" and e.resource~="craft" end

-- Missing Main-hand and Off-hand reminders of one kind read as one line in text mode.
function M:TextLines(shown,keepSlots)
    local lines,used={},{}
    -- In combat every line keeps its own slot, so nothing is merged.
    for _,pair in ipairs(keepSlots and {} or {{"poisonMain","poisonOff","Poison"},{"imbueMain","imbueOff","Imbue"}}) do
        local hands={}
        for _,e in ipairs(shown) do
            if (e.key==pair[1] or e.key==pair[2]) and e.status=="missing" then hands[#hands+1]=e end
        end
        if #hands>0 then
            local tags={}
            for _,e in ipairs(hands) do tags[#tags+1]=self:HandLabel(e.buff);used[e.key]=true end
            lines[#lines+1]={entry=hands[1],keys=hands[1].key..(hands[2] and ","..hands[2].key or ""),label=pair[3].." Missing ("..table.concat(tags,"/")..")",value="",status="missing",dim=M.Dim(hands[1])}
        end
    end
    for _,e in ipairs(shown) do
        if e.gap then lines[#lines+1]={gap=true,keys=e.key}
        elseif not used[e.key] then
            local name=self:EntryName(e)
            local label,value
            if e.buff.poison or e.key=="imbueMain" or e.key=="imbueOff" then name=(e.buff.poison and "Poison" or "Imbue").." ("..self:HandLabel(e.buff)..")" end
            if e.status=="missing" and not e.combined then label=name.." Missing";value=""
            else label=name..(e.who and e.who~="you" and " ("..e.who..")" or "");value=self:TimerText(e) end
            if e.combined then label=e.combined;value=e.combinedDetail or "" end
            lines[#lines+1]={entry=e,keys=e.slotKeys or e.dismissKeys or e.key,label=label,value=value,status=e.status,dim=M.Dim(e),estimated=e.estimated}
        end
    end
    return lines
end

-- Several missing totems may show as one "Totems Missing" reminder.
function M:GroupTotems(shown)
    if self.db.totemMode~="one" then return shown end
    local missing,out={},{}
    for _,e in ipairs(shown) do if e.buff.kind=="totem" and e.status=="missing" then missing[#missing+1]=e end end
    if #missing<2 then return shown end
    local names,keys={},{}
    for _,e in ipairs(missing) do
        local t=D.TotemType(e.buff.element,self.db.totems[e.buff.element])
        names[#names+1]=t and t.label:gsub(" Totem$","") or e.buff.short;keys[#keys+1]=e.key
    end
    local combinedAdded=false
    for _,e in ipairs(shown) do
        if e.buff.kind=="totem" and e.status=="missing" then
            if not combinedAdded then
                combinedAdded=true
                out[#out+1]={buff=e.buff,key="totems",state={},status="missing",resource=e.resource,combined="Totems Missing",
                    combinedDetail="("..table.concat(names,", ")..")",dismissKeys=table.concat(keys,","),totems=missing}
            end
        else out[#out+1]=e end
    end
    return out
end

local function StyleSize(id,size)
    return addon.PositionManager:StyleFontSize(id,size,id==MAIN and M.renderStyle or nil)
end
-- Fonts are bound once per size; the Media registry redraws them on global font changes.
local function SetFont(text,id,size,scope)
    local applied=StyleSize(id,size)
    if text.appliedSize==applied and not text.customFont then return end
    text.appliedSize,text.customFont=applied,nil
    addon.Media:BindInterfaceFont(text,GameFontHighlight,applied,scope or id)
end

-- The timer and label font chosen on a Style card (game, chat or a SharedMedia font).
function M:TextFont(key)
    key=key or self.db.look.timerFont
    local media=addon.Media
    if key=="chat" then return media.chatFont or GameFontHighlight:GetFont() end
    if key:sub(1,6)=="media:" then
        local path=media:GetFont(key:sub(7))
        if path then return path end
    end
    return media.gameFont or GameFontHighlight:GetFont()
end
-- Display text in the chosen font, size and outline; reapplied only when one changes.
-- ctx: nil for the main display, true for the group watcher, or a custom bar's
-- {look, id, font} (its own look and Style card).
local function SetLookFont(self,text,size,ctx)
    local look,id,font
    if type(ctx)=="table" then look,id,font=ctx.look,ctx.id,ctx.font
    elseif ctx then look,id,font=self.db.watchLook,GROUP,self.groupFont
    else look,id,font=self.db.look,MAIN,self.renderFont end
    local path=font or self:TextFont(look.timerFont)
    local applied,flags=StyleSize(id,size),OUTLINE_FLAGS[look.timerOutline]
    local key=tostring(path).."|"..applied.."|"..flags
    if text.customFont==key then return end
    addon.Media:UnbindInterfaceFont(text)
    if not text:SetFont(path,applied,flags) then text:SetFont(GameFontHighlight:GetFont(),applied,flags) end
    text:SetShadowOffset(look.timerOutline=="none" and 1 or 0,look.timerOutline=="none" and -1 or 0)
    text.customFont,text.appliedSize=key,nil
end
M.SetLookFont=SetLookFont

function M:ClassColor(class)
    local c=class and addon.GlobalSettings and addon.GlobalSettings:GetClassColor(class)
    return c and {c.r,c.g,c.b} or WHITE
end

-- group: true for the group watcher's look, or a look table.
function M:StateColor(status,group)
    local look=type(group)=="table" and group or (group and self.db.watchLook or self.db.look)
    if look.lookVersion then
        if look.statusColor=="white" then return WHITE end
        if status=="missing" then return look.statusMissing end
        if status=="expiring" then return look.statusExpiring end
        return {0.9,0.9,0.9}
    end
    if look.timerColor=="white" then return WHITE end
    if status=="missing" then return {1,0.42,0.38} end
    if status=="expiring" then return look.colorExpiring end
    return {0.9,0.9,0.9}
end

-- Keep the art square on non-square icons by trimming the long side.
local function SquareArt(texture,w,h)
    local cx,cy=0.07,0.07
    if w>h then cy=0.07+0.43*(1-h/w) elseif h>w then cx=0.07+0.43*(1-w/h) end
    texture:SetTexCoord(cx,1-cx,cy,1-cy)
end
-- State border from a look table (main display or group watcher).
local function StateBorder(button,look,status,dim)
    local size=look.borderSize
    if status=="missing" then EdgeColor(button,dim and {0.4,0.4,0.4} or look.colorMissing,1,size)
    elseif status=="expiring" then EdgeColor(button,look.colorExpiring,1,size)
    elseif look.fineBorder then EdgeColor(button,look.colorFine,1,size)
    else EdgeColor(button,nil) end
end
-- Timer around or inside an icon: below, above, inside (top, centre, bottom).
local function PlaceTimer(text,button,position)
    text:ClearAllPoints()
    if position=="below" then text:SetPoint("TOP",button,"BOTTOM",0,-2)
    elseif position=="above" then text:SetPoint("BOTTOM",button,"TOP",0,2)
    elseif position=="top" then text:SetPoint("TOP",button,"TOP",0,-2)
    elseif position=="center" then text:SetPoint("CENTER",button,"CENTER",0,0)
    else text:SetPoint("BOTTOM",button,"BOTTOM",0,2) end
end

-- Main display ----------------------------------------------------------------

-- Space every icon reserves above and below itself for the texts that sit
-- outside it (time, charges, Missing / Expiring, hand labels), so all icons
-- share one line whatever state each is in. Also returns the extra width each
-- icon reserves for Missing / Expiring when that text is set to Reserve Space.
-- Order outward: below time, charges, status, label; above time, charges, label, status.
-- every: reserve room for every text the look shows, whatever the reminders
-- (the builder's preview, so bars with one look preview at one size).
function M:Bands(list,withText,look,id,rec,every)
    look,id=look or self.db.look,id or MAIN
    local side={above=0,below=0}
    if not withText then return 0,0,false,0,0 end
    local time,charges,status,labels=false,false,false,false
    if every then time,charges,status,labels=look.timeShown,look.chargesShown,look.statusText,look.labels end
    for _,e in ipairs(list) do
        local L=self:EntryLook(rec,e)
        time=time or L.timeShown
        charges=charges or (L.chargesShown and (e.charges~=nil or (e.buff and e.buff.charges~=nil)))
        status=status or L.statusText
        labels=labels or (look.labels and e.buff and e.buff.hand~=nil)
    end
    local function Add(on,pos,size) if on and (pos=="above" or pos=="below") then side[pos]=side[pos]+StyleSize(id,size)+2 end end
    Add(time,look.timer,look.timerSize);Add(charges,look.chargePosition,look.chargeSize)
    Add(status,look.statusPosition,look.statusSize);Add(labels,look.labelPosition,look.labelSize)
    local extra=0
    if status and look.statusFit=="reserve" and rec and rec.frame then
        local probe=rec.frame.probe
        if not probe then probe=rec.frame:CreateFontString(nil,"OVERLAY","GameFontHighlight");probe:Hide();rec.frame.probe=probe end
        SetLookFont(self,probe,look.statusSize,self:TextContext(rec))
        for _,word in ipairs({"Missing","Expiring"}) do
            probe:SetText(word)
            local w=probe.GetUnboundedStringWidth and probe:GetUnboundedStringWidth() or probe:GetStringWidth()
            if Number(w,0,1000) then extra=math.max(extra,math.ceil(w)-look.iconWidth) end
        end
    end
    local top,bottom=side.above>0 and side.above+1 or 0,side.below>0 and side.below+1 or 0
    return top,bottom,labels,StyleSize(id,look.timerSize)+3,math.max(0,extra)
end

-- Font context for a display's own texts: nil for the main display (its
-- historical look), a {look, id, font} table for a custom bar.
function M:TextContext(rec,group)
    if rec==self then return group and true or nil end
    return group and rec.groupCtx or rec.ctx
end

-- One display: the main display or a custom bar (rec). A bar draws its icons,
-- then its group reminders as rows of member tiles, under an optional title.
function M:Render(shown,rec)
    rec=rec or self
    local f=rec.frame
    if not f then return end
    local main=rec==self
    local look=self:Look(rec)
    local id=rec.id
    rec.renderStyle=addon.PositionManager:GetStyle(id)
    rec.renderFont=self:TextFont(look.timerFont)
    if not main then
        rec.ctx={look=look,id=id,font=rec.renderFont}
        local watch=self:WatchLook(rec)
        rec.groupFont=self:TextFont(watch.timerFont)
        rec.groupCtx={look=watch,id=id,font=rec.groupFont}
    end
    local placing=(self.editing or self.previewing) and self.active
    -- A bar that is off or for other classes shows nothing, not even samples.
    if not self.active or (not main and not self:BarApplies(rec.bar)) then
        f:Hide();rec.slots={};rec.groupSlots={};rec.glowOn=false
        if main then self.slots=rec.slots end
        return
    end
    local list=placing and self:Samples(rec) or self:GroupTotems(shown or {})
    -- In combat, reminders keep the places they had when combat began, so the
    -- click buttons laid over them (which can't move in combat) still match.
    local frozenView=false
    if rec.suppressed and not placing then list={} end
    -- In combat before PLAYER_REGEN_DISABLED arrives: hold the layout now. Out of
    -- combat a held layout is let go even if PLAYER_REGEN_ENABLED came first.
    if self:InCombat() then
        if not rec.frozen and not placing and self.FreezeSecure then self:FreezeSecure() end
    elseif rec.frozen then rec.frozen,rec.groupFrozen,rec.frozenBands=nil,nil,nil end
    if self:InCombat() and rec.frozen and not placing and not rec.suppressed then
        frozenView=true
        local byKey,ordered,used={},{},{}
        for _,e in ipairs(list) do
            byKey[e.key]=byKey[e.key] or e
            if e.dismissKeys then for k in e.dismissKeys:gmatch("[^,]+") do byKey[k]=byKey[k] or e end end
        end
        for _,keys in ipairs(rec.frozen) do
            local e
            for k in tostring(keys):gmatch("[^,]+") do if not e and byKey[k] and not used[byKey[k]] then e=byKey[k] end end
            -- Dismissed mid-fight: the slot stays as an empty gap so the icons
            -- after it keep their places over their click buttons.
            if not e and self:AllDismissed(keys) then e={key=tostring(keys),gap=true} end
            -- No stand-in for a reminder that hides in combat (Carrot on a Stick): an empty gap.
            e=e or self:FrozenEntry(tostring(keys):match("^[^,]+")) or {key=tostring(keys),gap=true}
            if e then used[e]=true;e.slotKeys=keys;ordered[#ordered+1]=e end
        end
        for _,e in ipairs(list) do if not used[e] then e.late=true;ordered[#ordered+1]=e end end
        list=ordered
    end
    rec.frozenCount=frozenView and #rec.frozen or nil
    -- Nothing left but dismissed gaps: hide the display until combat ends.
    local anyShown=false
    for _,e in ipairs(list) do if not e.gap then anyShown=true end end
    if not anyShown then list={} end
    rec.slots={}
    if main then self.slots=rec.slots end
    local mode=self:Mode(rec)
    for _,b in ipairs(f.icons) do b:Hide();b.glowing=false end
    for _,r in ipairs(f.rows) do r:Hide() end
    -- A bar's member tiles from the last draw (samples, a group since left).
    if not main then
        for _,t in ipairs(f.tiles) do t:Hide() end
        for _,h in ipairs(f.headers) do h:Hide() end
    end
    f.label:Hide();f.sub:Hide();f.empty:Hide()
    if f.title then f.title:Hide() end
    f.background:SetShown(addon.PositionManager:StyleBackground(id))
    -- A bar's group reminders: rows of member tiles under its icons.
    local groupRows={}
    if not main then
        if placing then groupRows=self:SampleGroup(rec)
        elseif not rec.suppressed then groupRows=self:GroupEntries(rec) end
        -- A bar of group reminders only: no stand-in icon above its sample tiles.
        if placing and #groupRows>0 then
            local kept={};for _,e in ipairs(list) do if not e.placeholder then kept[#kept+1]=e end end;list=kept
        end
    end
    rec.glowOn=false
    if #list==0 and #groupRows==0 then
        f:Hide();rec.groupSlots={}
        self:SetPulse(self:AnyGlow())
        return
    end
    -- Frame size is held in combat: the frame is centre-anchored, so resizing it
    -- would slide every icon away from the click button laid over it.
    local function Size(w,h) if not frozenView and not (rec.groupFrozen and self:InCombat() and not placing) then f:SetSize(w,h) end end
    local width,height,gap=look.iconWidth,look.iconHeight,look.spacing
    local ctx=self:TextContext(rec)
    local anyGlow=false
    -- A bar's title above everything.
    local titleH=0
    if not main and look.title and f.title then
        SetFont(f.title,id,10)
        local T=addon.InterfaceTheme
        f.title:SetTextColor(T.primary[1],T.primary[2],T.primary[3])
        f.title:SetText(string.upper(self:BarName(rec.bar)))
        f.title:ClearAllPoints();f.title:SetPoint("TOPLEFT",6,-4);f.title:Show()
        titleH=StyleSize(id,10)+6
    end
    if #list==0 then
        -- Group rows only.
    elseif mode=="text" then
        local lines=self:TextLines(list,frozenView)
        local textW,lineHeight=0,StyleSize(id,look.timerSize)+6
        for i,line in ipairs(lines) do
            local r=f.rows[i]
            if not r then
                r=CreateFrame("Button",nil,f);r:RegisterForClicks("LeftButtonUp","RightButtonUp")
                r.label=Text(r,12,id);r.value=Text(r,12,id)
                r.label:SetPoint("LEFT",4,0);r.label:SetJustifyH("LEFT");r.value:SetPoint("RIGHT",-4,0);r.value:SetJustifyH("RIGHT")
                r:SetScript("OnEnter",function() self:ShowTooltip(r) end)
                r:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
                r:SetScript("OnClick",function(_,button)
                    if button=="RightButton" and r.entry and not r.entry.sample then self:Dismiss(r.dismissKey) end
                    if button=="LeftButton" and r.entry and r.entry.carrot then self:CarrotClick(r.entry) end
                end)
                f.rows[i]=r
            end
            -- A line dismissed mid-fight stays hidden; the lines after it keep their places.
            r.gap=line.gap
            if line.gap then r.entry,r.dismissKey,r.line=nil,nil,nil
            else
                SetLookFont(self,r.label,look.timerSize,ctx);SetLookFont(self,r.value,look.timerSize,ctx)
                r.entry,r.dismissKey=line.entry,line.keys
                r.label:SetText(line.label);r.value:SetText(line.value)
                local c=line.dim and {0.55,0.55,0.55} or self:StateColor(line.status,look)
                r.label:SetTextColor(c[1],c[2],c[3]);r.value:SetTextColor(c[1],c[2],c[3])
                local w=(r.label:GetStringWidth() or 0)+(r.value:GetStringWidth() or 0)+28
                if Number(w,0,4000) then textW=math.max(textW,w) end
                r.line=line;r.index=i
                rec.slots[#rec.slots+1]={region=r,entry=line.entry,keys=line.keys,late=line.entry.late,rec=rec}
            end
        end
        textW=math.max(160,textW)
        for i,r in ipairs(f.rows) do
            if i<=#lines and not r.gap then
                r:ClearAllPoints();r:SetPoint("TOPLEFT",4,-4-(i-1)*lineHeight);r:SetSize(textW,lineHeight);r:Show()
            end
        end
        Size(textW+8,#lines*lineHeight+8)
    elseif mode=="single" then
        if not frozenView then table.sort(list,function(a,b)
            local ra,rb=a.status=="missing" and 0 or 1,b.status=="missing" and 0 or 1
            if ra~=rb then return ra<rb end
            return (a.left or 0)<(b.left or 0)
        end) end
        local e=list[1]
        -- The one reminder was dismissed mid-fight: nothing shows until combat ends.
        if e.gap then f:Hide();self:SetPulse(self:AnyGlow());return end
        local top=self:Bands({e},false,look,id,rec)
        local b=self:PaintIcon(1,e,false,rec)
        b:ClearAllPoints();b:SetPoint("TOPLEFT",6,-6-top)
        anyGlow=b.glowing
        local lines=self:TextLines({e})
        SetLookFont(self,f.label,look.timerSize,ctx);SetLookFont(self,f.sub,math.max(8,look.timerSize-2),ctx)
        local c=self:StateColor(e.status,look)
        f.label:SetTextColor(0.95,0.93,0.86);f.sub:SetTextColor(c[1],c[2],c[3])
        f.label:SetText(lines[1] and lines[1].label or self:EntryName(e))
        f.sub:SetText((e.status=="missing" and "Missing" or (e.left and ("Expires in "..self:TimerText(e)) or ""))..(#list>1 and ("  ·  +"..(#list-1).." more") or ""))
        f.label:ClearAllPoints();f.label:SetPoint("TOPLEFT",b,"TOPRIGHT",8,-2);f.label:Show()
        f.sub:ClearAllPoints();f.sub:SetPoint("BOTTOMLEFT",b,"BOTTOMRIGHT",8,2);f.sub:Show()
        local w=math.max(f.label:GetStringWidth() or 0,f.sub:GetStringWidth() or 0)
        Size(width+20+(Number(w,0,4000) and w or 120),height+12+top)
        rec.slots[1]={region=b,entry=e,keys=e.slotKeys or e.dismissKeys or e.key,late=e.late,rec=rec}
    end
    local iconsW,iconsH=0,0
    if #list>0 and mode=="icons" then
        local grow=look.grow=="center" and "centerH" or look.grow
        local vertical=grow=="down" or grow=="up" or grow=="centerV"
        local count=math.max(#list,self:MaxIcons(rec))
        local top,bottom,_,_,extra=self:Bands(list,true,look,id,rec)
        -- In combat the bands stay as they were at combat start, like the frame size.
        if frozenView and rec.frozenBands then top,bottom=rec.frozenBands[1],rec.frozenBands[2];extra=rec.frozenBands[3] or extra
        else rec.lastBands={top,bottom,extra} end
        local slotW=width+extra
        local cellW,cellH=slotW+gap,top+height+bottom+gap
        local frameW=vertical and slotW or count*slotW+(count-1)*gap
        local frameH=vertical and (count*(top+height+bottom)+(count-1)*gap) or top+height+bottom
        iconsW,iconsH=frameW+8,frameH+8
        if main then Size(iconsW,iconsH) end
        local n=rec.frozenCount or #list
        -- An icon dismissed mid-fight leaves its place empty; the rest stay put.
        for i,e in ipairs(list) do
            if not e.gap then
                local b=self:PaintIcon(i,e,true,rec)
                anyGlow=anyGlow or b.glowing
                b:ClearAllPoints()
                local x=4+extra/2
                if grow=="right" then b:SetPoint("TOPLEFT",x+(i-1)*cellW,-4-top-titleH)
                elseif grow=="left" then b:SetPoint("TOPRIGHT",-x-(i-1)*cellW,-4-top-titleH)
                elseif grow=="centerH" then
                    local used=n*slotW+(n-1)*gap
                    b:SetPoint("TOPLEFT",x+(frameW-used)/2+(i-1)*cellW,-4-top-titleH)
                elseif grow=="down" then b:SetPoint("TOPLEFT",x,-4-top-titleH-(i-1)*cellH)
                elseif grow=="centerV" then
                    local used=n*(top+height+bottom)+(n-1)*gap
                    b:SetPoint("TOPLEFT",x,-4-top-titleH-(frameH-used)/2-(i-1)*cellH)
                elseif main or #groupRows==0 then b:SetPoint("BOTTOMLEFT",x,4+bottom+(i-1)*cellH)
                else b:SetPoint("TOPLEFT",x,-4-top-titleH-(count-i)*cellH) end
                rec.slots[#rec.slots+1]={region=b,entry=e,keys=e.slotKeys or e.dismissKeys or e.key,late=e.late,rec=rec}
            end
        end
    end
    if not main then
        -- Group rows below the icons; the bar is as wide as its widest part.
        local y=-(titleH+(#list>0 and iconsH or 4))
        local rowsW=0
        rec.groupSlots={}
        if #groupRows>0 then y,rowsW=self:DrawGroupRows(rec,f,groupRows,y,placing,false) end
        if #list==0 then iconsW=0 end
        Size(math.max(iconsW,rowsW,titleH>0 and ((f.title:GetStringWidth() or 0)+12) or 0,48),-y+4)
    end
    f:Show()
    rec.glowOn=anyGlow and look.glow
    self:SetPulse(self:AnyGlow())
end

function M:AnyGlow()
    for _,rec in ipairs(self:Displays()) do if rec.glowOn and rec.frame and rec.frame:IsShown() then return true end end
    return false
end

-- The display keeps room for every reminder that can apply, so it grows from a fixed edge.
function M:MaxIcons(rec)
    rec=rec or self
    local n=0
    for _,b in ipairs(self:AllBuffs()) do
        if self:Home(b.key)==rec and self:Applicable(b) and not (b.memberClasses and not b.memberClasses[self.class or ""]) then n=n+1 end
    end
    return math.max(1,math.min(n,12))
end

function M:FrozenEntry(key)
    local b=self:SpecByKey(key)
    if not b then return end
    local s=self.states[key] or {}
    return {buff=b,key=key,state=s,status="ok",left=self:Remaining(s),estimated=true,resource="ok",frozen=true}
end

-- A reminder's look on a display: its own Alerts settings (db.slots) over its
-- bar's look. Sizes, fonts and positions are bar-wide.
local SLOT_LOOK={glow=true,glowBelow=true,glowStyle=true,glowColor=true,soundName=true,timeShown=true,chargesShown=true,statusText=true}
function M:EntryLook(rec,e)
    local look=self:Look(rec)
    local own=e and e.key and self.Slot and self:Slot(e.key)
    if not own or next(own)==nil then return look end
    return setmetatable({},{__index=function(_,k) if SLOT_LOOK[k] and own[k]~=nil then return own[k] end;return look[k] end})
end

-- The status word under an icon.
function M:StatusWord(e)
    if e.carrot then return e.carrot=="equip" and "Equip" or "Remove" end
    if e.status=="missing" then return "Missing" end
    if e.status=="expiring" then return "Expiring" end
end
-- Time color: by time left (2 min or less, 5 min or less, longer) or one color.
function M:TimeColor(L,left)
    if L.timerColor=="single" then return L.timeColor end
    if not left then return L.timeLong end
    return left<=120 and L.timeShort or left<=300 and L.timeMid or L.timeLong
end
-- Inside anchors (point on the text, point on the icon, x, y); Below / Above Icon sit outside.
local INSIDE={topleft={"TOPLEFT",2,-1},top={"TOP",0,-1},topright={"TOPRIGHT",-2,-1},center={"CENTER",0,0},
    bottomleft={"BOTTOMLEFT",2,1},bottom={"BOTTOM",0,1},bottomright={"BOTTOMRIGHT",-2,1}}
local function PlaceText(text,button,pos,stack,x,y)
    text:ClearAllPoints()
    if pos=="below" then text:SetPoint("TOP",button,"BOTTOM",x,-2-stack+y)
    elseif pos=="above" then text:SetPoint("BOTTOM",button,"TOP",x,2+stack+y)
    else local p=INSIDE[pos] or INSIDE.center;text:SetPoint(p[1],button,p[1],p[2]+x,p[3]+y) end
end
M.PlaceText=PlaceText
-- Missing / Expiring kept within the icon: the size steps down (half points,
-- never below 6) only when the word is wider than the icon's inside. Measured
-- out of combat on the addon's own words, never on aura text; cached.
function M:FitSize(text,word,size,room,ctx)
    self.fitCache=self.fitCache or {}
    local look=type(ctx)=="table" and ctx.look or self.db.look
    local key=tostring(type(ctx)=="table" and ctx.font or self.renderFont).."|"..tostring(look.timerOutline).."|"..size.."|"..room.."|"..word
    local cached=self.fitCache[key]
    if cached then return cached end
    if self:InCombat() then return size end
    SetLookFont(self,text,size,ctx);text:SetText(word)
    local w=text.GetUnboundedStringWidth and text:GetUnboundedStringWidth() or text:GetStringWidth()
    local fitted=size
    if Number(w,0.01,10000) and w>room then fitted=math.max(6,math.floor(size*room/w*2)/2) end
    self.fitCache[key]=fitted
    return fitted
end
-- The border: a solid one of whole pixels, or a LibSharedMedia border
-- (Core/Border.lua), colored by state.
function M:PaintBorder(b,L,status,dim)
    local color
    if status=="missing" then color=dim and {0.4,0.4,0.4} or L.colorMissing
    elseif status=="expiring" then color=L.colorExpiring
    elseif L.fineBorder then color=L.colorFine end
    if L.borderStyle=="solid" or not color then
        local m=b.mediaBorder
        if m then m.iconBorder:Hide();if m.borderFrame then m.borderFrame:Hide() end end
        EdgeColor(b,color,1,L.borderSize)
        return
    end
    EdgeColor(b,nil)
    if not b.mediaBorder then b.mediaBorder={};addon.Border.Create(b.mediaBorder,b) end
    addon.Border.Apply(b.mediaBorder,{borderStyle=L.borderStyle,borderSize=math.max(1,L.borderSize),size=math.min(L.iconWidth,L.iconHeight),inset=true,borderColor=color})
    addon.Border.Render(b.mediaBorder)
end

function M:PaintIcon(index,e,withText,rec)
    rec=rec or self
    local f=rec.frame
    local L=self:EntryLook(rec,e)
    local id=rec.id
    local ctx=self:TextContext(rec)
    local b=f.icons[index]
    if not b then b=Icon(self,f,id);f.icons[index]=b;if rec.onIcon then rec.onIcon(b) end end
    local W,H=L.iconWidth,L.iconHeight
    b:SetSize(W,H)
    b.entry,b.dismissKey=e,e.slotKeys or e.dismissKeys or e.key
    local icon=self:IconFor(e)
    b.icon:SetTexture(icon or FALLBACK_ICON)
    SquareArt(b.icon,W,H)
    local dim=M.Dim(e) and not e.sample
    b.icon:SetDesaturated(dim or e.status=="missing" or e.frozen==true)
    local shade=dim and 0.45 or (e.status=="missing" and 0.75 or 1)
    b.icon:SetVertexColor(shade,shade,shade)
    b:SetAlpha(dim and 0.6 or (e.frozen and 0.5 or 1))
    self:PaintBorder(b,L,e.status,dim)
    -- Glow: off by default; when on, while Expiring with at most Glow's time left.
    local below=L.glowBelow
    local glowing=L.glow and e.status=="expiring" and not dim and (below==0 or (e.left~=nil and e.left<=below))
    b.glowing=glowing==true
    if b.glowing then
        b.glowFrame=b.glowFrame or addon.IconKit.Glow(b)
        addon.IconKit.Paint(b.glowFrame,b,L.glowStyle,L.glowColor,W,H)
    elseif b.glowFrame then addon.IconKit.Stop(b.glowFrame) end
    -- Texts: time, charges, hand label and Missing / Expiring, each at its position.
    local showStatus=L.statusText
    local word=self:StatusWord(e)
    local timeText=""
    if e.status=="unknown" then timeText="?"
    elseif e.carrot then timeText=showStatus and "" or word
    elseif e.status=="missing" then timeText=showStatus and "" or "Missing"
    elseif e.left and e.left>0 then timeText=Clock(e.left) end
    if not L.timeShown then timeText="" end
    local items={}
    local missingColor=e.status=="missing" or e.carrot=="equip"
    if timeText~="" then
        local color=(timeText=="Missing" or (e.carrot and timeText==word)) and self:StateColor(missingColor and "missing" or "expiring",L) or self:TimeColor(L,e.left)
        items[#items+1]={k="time",region=b.timer,text=timeText,size=L.timerSize,pos=L.timer,x=L.timerX,y=L.timerY,color=color}
    end
    if L.chargesShown and e.charges~=nil then
        items[#items+1]={k="charges",region=b.count,text=tostring(e.charges),size=L.chargeSize,pos=L.chargePosition,x=L.chargeX,y=L.chargeY,color=L.chargeColor}
    end
    local hand=L.labels and self:HandLabel(e.buff,L)
    if hand then items[#items+1]={k="label",region=b.label,text=hand,size=L.labelSize,pos=L.labelPosition,x=L.labelX,y=L.labelY,color=L.labelColor} end
    if showStatus and word then
        local size=L.statusSize
        if L.statusFit=="shrink" then size=self:FitSize(b.status,word,size,W-2,ctx) end
        local color=L.statusColor=="white" and WHITE or (missingColor and L.statusMissing or L.statusExpiring)
        items[#items+1]={k="status",region=b.status,text=word,size=size,pos=L.statusPosition,x=L.statusX,y=L.statusY,color=color}
    end
    -- Outside texts hide in Most Urgent Only (no room reserved there).
    if not withText then
        local kept={};for _,it in ipairs(items) do if it.pos~="below" and it.pos~="above" then kept[#kept+1]=it end end;items=kept
    end
    -- A centered time keeps clear of a charge count in a corner: it moves just far enough away.
    local ti,ci
    for _,it in ipairs(items) do if it.k=="time" then ti=it elseif it.k=="charges" then ci=it end end
    if ti and ci and ti.pos=="center" and (ci.pos=="topleft" or ci.pos=="topright" or ci.pos=="bottomleft" or ci.pos=="bottomright") then
        local room=(H-StyleSize(id,ti.size))/2
        local need=StyleSize(id,ci.size)+1
        if need>room then ti.nudge=(need-room)*(ci.pos:sub(1,6)=="bottom" and 1 or -1) end
    end
    -- Texts sharing an inside position stack: down from top and center, up from bottom.
    local used={}
    for _,it in ipairs(items) do
        if it.pos~="above" and it.pos~="below" then
            local u=used[it.pos] or 0
            if u>0 then it.nudge=(it.nudge or 0)+(it.pos:sub(1,6)=="bottom" and u or -u) end
            used[it.pos]=u+StyleSize(id,it.size)+1
        end
    end
    -- Outside texts stack outward in a fixed order.
    local order={below={"time","charges","status","label"},above={"time","charges","label","status"}}
    for side,keys in pairs(order) do
        local stack=0
        for _,k in ipairs(keys) do
            for _,it in ipairs(items) do if it.k==k and it.pos==side then it.stack=stack;stack=stack+StyleSize(id,it.size)+2 end end
        end
    end
    local shown={}
    for _,it in ipairs(items) do
        SetLookFont(self,it.region,it.size,ctx)
        it.region:SetText(it.text);it.region:SetTextColor(it.color[1],it.color[2],it.color[3])
        PlaceText(it.region,b,it.pos,it.stack or 0,it.x or 0,(it.y or 0)+(it.nudge or 0))
        it.region:Show();shown[it.region]=true
    end
    for _,region in ipairs({b.timer,b.count,b.label,b.status}) do if not shown[region] then region:Hide() end end
    -- One-target buffs name who has them, like the group watcher.
    local who=e.who
    local watch=self:WatchLook(rec)
    if who and who~="you" and watch.names then
        local member=self.members and self.members[who]
        self:PaintName(b.name,who,member and member.class,"bottom",rec==self and MAIN or id,nil,watch,rec~=self and rec.groupCtx or nil)
    else b.name:Hide() end
    b:Show()
    return b
end

-- below: extra drop when a timer already sits below the icon.
-- look/ctx: a custom bar's member-tile look and font context.
function M:PaintName(text,name,class,position,id,below,look,ctx)
    local w=look or self.db.watchLook
    SetLookFont(self,text,w.nameSize,ctx or (id==GROUP))
    local color=w.nameColor=="class" and self:ClassColor(class) or WHITE
    text:SetTextColor(color[1],color[2],color[3])
    text:SetText(name:sub(1,w.nameLetters))
    text:ClearAllPoints()
    local parent=text:GetParent()
    if position=="top" then text:SetPoint("TOP",parent,"TOP",0,-1)
    elseif position=="below" then text:SetPoint("TOP",parent,"BOTTOM",0,-2-(below or 0))
    else text:SetPoint("BOTTOM",parent,"BOTTOM",0,1) end
    text:Show()
end

-- Glows animate on their own (Core/IconKit.lua); a hidden display stops them.
function M:SetPulse(on)
    if on then return end
    for _,rec in ipairs(self:Displays()) do
        for _,b in ipairs(rec.frame and rec.frame.icons or {}) do if b.glowFrame and not (b.IsVisible and b:IsVisible() or (not b.IsVisible and b:IsShown())) then addon.IconKit.Stop(b.glowFrame) end end
    end
end

-- Group watcher -----------------------------------------------------------------

function M:GroupApplies()
    if not self.active or not self.db.watchGroup then return false end
    for _,b in ipairs(D.buffs) do if b.party and b.class==self.class and self.db.buffs[b.key] and self:Home(b.key)==self then return true end end
    return false
end

function M:RenderGroup()
    local g=self.groupFrame
    if not g then return end
    local placing=(self.editing or self.previewing) and self.active
    local rows
    if placing then rows=self:GroupApplies() and self:SampleGroup() or {}
    elseif self.active and self.db.show and self:PlaceAllowed() and not (self:InCombat() and (self.db.when=="neededOOC" or self.db.when=="alwaysOOC")) then rows=self:GroupEntries()
    else rows={} end
    self.groupSlots={}
    for _,t in ipairs(g.tiles) do t:Hide() end
    for _,h in ipairs(g.headers) do h:Hide() end
    for _,r in ipairs(g.rows) do r:Hide() end
    if #rows==0 then g:Hide();return end
    g.background:SetShown(addon.PositionManager:StyleBackground(GROUP))
    self.groupFont=self:TextFont(self.db.watchLook.timerFont)
    local y,width=self:DrawGroupRows(self,g,rows,-6,placing,self.db.watchMode=="list")
    local frozen=self.groupFrozen and self:InCombat() and not placing
    if not frozen then g:SetSize(math.max(width,120),-y+4) end
    g:Show()
end

-- Rows of group reminders into a frame, from y down: a header per reminder, then
-- one tile per member (or a list line). host: the display whose click slots and
-- frozen tile places these are (the module for the group watcher, or a bar).
-- In combat every player keeps the tile place they had when it began (their
-- click button can't move); players who join mid-fight wait for combat to end.
-- Returns the y below the last row and the width used.
function M:DrawGroupRows(host,g,rows,y,placing,listMode)
    local bar=host~=self
    local frozen=host.groupFrozen and self:InCombat() and not placing
    local positions=frozen and (host.groupPositions or {}) or {}
    if not frozen then host.groupPositions=positions end
    host.groupSlots=host.groupSlots or {}
    local function Place(region,key,x,ry)
        region:ClearAllPoints()
        if frozen then
            local p=positions[key]
            if not p then region:Hide();return false end
            region:SetPoint("TOPLEFT",p[1],p[2])
        else positions[key]={x,ry};region:SetPoint("TOPLEFT",x,ry) end
        region:Show();return true
    end
    local w=self:WatchLook(host)
    local styleId=bar and host.id or GROUP
    local ctx=bar and host.groupCtx or true
    local raid=Public(IsInRaid) and D.Truthy(IsInRaid) and not placing
    -- Raids use smaller tiles and no timers, so a full raid stays compact.
    local function Raid(n) return raid and math.max(16,math.floor(n*0.75+0.5)) or n end
    local tileW,tileH=Raid(w.iconWidth),Raid(w.iconHeight)
    local gap=w.spacing
    local timerPos=self:TileTimer(raid,w)
    local timerH=StyleSize(styleId,w.timerSize)+3
    local bandTop=timerPos=="above" and timerH or 0
    local bandBottom=(timerPos=="below" and timerH or 0)+(w.names and w.namePosition=="below" and StyleSize(styleId,w.nameSize)+3 or 0)
    local width,tileIndex,headerIndex,rowIndex=0,0,0,0
    g.headers,g.tiles,g.rows=g.headers or {},g.tiles or {},g.rows or {}
    if bar then
        for _,t in ipairs(g.tiles) do t:Hide() end
        for _,h in ipairs(g.headers) do h:Hide() end
    end
    for _,row in ipairs(rows) do
        headerIndex=headerIndex+1
        local h=g.headers[headerIndex]
        if not h then h=Text(g,10,styleId);h:SetJustifyH("LEFT");g.headers[headerIndex]=h end
        SetFont(h,styleId,10)
        local T=addon.InterfaceTheme
        h:SetTextColor(T.primary[1],T.primary[2],T.primary[3])
        local label=row.buff.key=="blessing" and "Blessings" or row.buff.name
        h:SetText(string.upper((raid and "Raid" or "Party").." · "..label).."  "..row.ok.."/"..#row.members..(row.missing>0 and ("  ·  "..row.missing.." missing") or ""))
        h:ClearAllPoints();h:SetPoint("TOPLEFT",6,y);h:Show()
        local hw=h:GetStringWidth();if Number(hw,0,4000) then width=math.max(width,hw+12) end
        y=y-StyleSize(styleId,10)-6
        if listMode and not raid then
            for _,m in ipairs(row.members) do
                rowIndex=rowIndex+1
                local r=g.rows[rowIndex]
                if not r then
                    r=CreateFrame("Button",nil,g);r:RegisterForClicks("LeftButtonUp","RightButtonUp")
                    r.label=Text(r,11,GROUP);r.value=Text(r,11,GROUP)
                    r.label:SetPoint("LEFT",2,0);r.value:SetPoint("RIGHT",-2,0);r.value:SetJustifyH("RIGHT")
                    r:SetScript("OnEnter",function() self:ShowTooltip(r) end)
                    r:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
                    g.rows[rowIndex]=r
                end
                SetLookFont(self,r.label,w.timerSize+2,ctx);SetLookFont(self,r.value,w.timerSize+2,ctx)
                local c=self:ClassColor(m.class)
                r.label:SetText(m.name..(m.family and ("  ·  "..(D.ChoiceLabel("blessing",m.family) or "")) or ""));r.label:SetTextColor(c[1],c[2],c[3])
                r.value:SetText(self:MemberText(m));local vc=self:MemberColor(m);r.value:SetTextColor(vc[1],vc[2],vc[3])
                r.member,r.row=m,row
                local lineH=StyleSize(styleId,w.timerSize+2)+5
                r:SetSize(220,lineH)
                local placed=Place(r,row.buff.key..":"..m.name,6,y)
                width=math.max(width,232)
                y=y-lineH-2
                if placed then host.groupSlots[#host.groupSlots+1]={region=r,member=m,buff=row.buff} end
            end
        else
            -- Icons: grouped by class in raids, so a full raid stays one compact strip.
            local groups,order={},{}
            if raid then
                for _,m in ipairs(row.members) do
                    local c=m.class or "?"
                    if not groups[c] then groups[c]={};order[#order+1]=c end
                    groups[c][#groups[c]+1]=m
                end
            else groups.all=row.members;order={"all"} end
            local x,perRow,lineHeight=6,raid and 10 or 8,bandTop+tileH+bandBottom+gap
            local col=0
            for gi,c in ipairs(order) do
                if gi>1 then x=x+gap+6;col=col+0.5 end
                for _,m in ipairs(groups[c]) do
                    if col>=perRow then col=0;x=6;y=y-lineHeight end
                    tileIndex=tileIndex+1
                    local t=g.tiles[tileIndex]
                    if not t then t=Icon(self,g,styleId);g.tiles[tileIndex]=t end
                    self:PaintTile(t,m,row,tileW,tileH,timerPos,w,bar and host.groupCtx or nil,styleId)
                    local placed=Place(t,row.buff.key..":"..m.name,x,y-bandTop)
                    x=x+tileW+gap;col=col+1
                    width=math.max(width,x+4)
                    if placed then host.groupSlots[#host.groupSlots+1]={region=t,member=m,buff=row.buff} end
                end
            end
            y=y-lineHeight-2
        end
    end
    return y,width
end

function M:MemberText(m)
    if m.status=="dead" then return "Dead" end
    if m.status=="missing" then return "Missing" end
    if m.status=="unknown" then return "?" end
    return m.left and Clock(m.left) or "Active"
end
function M:MemberColor(m)
    if m.status=="missing" then return {1,0.42,0.38} end
    if m.status=="expiring" then return self.db.watchLook.colorExpiring end
    if m.status=="dead" or m.status=="unknown" then return {0.55,0.55,0.55} end
    return {0.85,0.83,0.77}
end

-- Where the tile timer goes: a name inside at the top or bottom pushes the
-- timer to the other inside edge; raids show no timers.
function M:TileTimer(raid,look)
    local w=look or self.db.watchLook
    local timer=raid and "hidden" or w.timer
    if w.names and w.namePosition==timer and (timer=="top" or timer=="bottom") then timer=timer=="top" and "bottom" or "top" end
    return timer
end

-- look/ctx/styleId: a custom bar's member tiles; nil for the group watcher.
function M:PaintTile(t,m,row,width,height,timerPos,look,ctx,styleId)
    local w=look or self.db.watchLook
    styleId=styleId or GROUP
    t:SetSize(width,height)
    SquareArt(t.icon,width,height)
    t.entry=nil;t.member=m
    local b=row.buff
    local chain=m.family and D.chains[m.family] or self:ChainFor(b)
    local spell=chain and (self:Best(chain) or chain[1])
    t.icon:SetTexture(spell and self:SpellIcon(spell) or FALLBACK_ICON)
    local gone=m.status=="missing" or m.status=="dead"
    t.icon:SetDesaturated(gone)
    local shade=m.status=="dead" and 0.35 or (gone and 0.7 or 1)
    t.icon:SetVertexColor(shade,shade,shade)
    t:SetAlpha(1);t.glowing=false
    StateBorder(t,w,m.status=="dead" and "missing" or m.status)
    -- Dead players get an X in the corner.
    SetFont(t.count,styleId,math.max(8,math.floor(math.min(width,height)*0.28)))
    t.count:SetText(m.status=="dead" and "X" or "");t.count:SetShown(m.status=="dead")
    local timer=timerPos~="hidden" and m.left and m.status~="missing" and m.status~="dead"
    if timer then
        SetLookFont(self,t.timer,w.timerSize,ctx or true)
        PlaceTimer(t.timer,t,timerPos)
        t.timer:SetText(Clock(m.left))
        local c=self:StateColor(m.status,w);t.timer:SetTextColor(c[1],c[2],c[3])
        t.timer:Show()
    else t.timer:Hide() end
    -- A name below the icon sits under a timer that is also below it.
    local drop=timerPos=="below" and StyleSize(styleId,w.timerSize)+3 or 0
    if w.names then self:PaintName(t.name,m.name,m.class,w.namePosition,styleId,drop,w,ctx) else t.name:Hide() end
end

-- Tooltips ------------------------------------------------------------------------

function M:ShowTooltip(owner)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner,"ANCHOR_TOP")
    if owner.member then
        local m=owner.member
        GameTooltip:SetText(m.name)
        GameTooltip:AddLine(self:MemberText(m),1,1,1)
        if self.db.click then GameTooltip:AddLine("Left-click to rebuff "..m.name..".",0.7,0.7,0.7) end
    elseif owner.entry and owner.entry.carrot then
        local e=owner.entry
        GameTooltip:SetText(e.combined)
        if e.carrot=="equip" then
            GameTooltip:AddLine("You're mounted: it makes you ride faster.",1,1,1)
            if self.db.click then GameTooltip:AddLine("Left-click to equip it.",0.7,0.7,0.7) end
        else
            GameTooltip:AddLine("You're not mounted: swap your usual trinket back in.",1,1,1)
            if self.db.click then
                if e.back then GameTooltip:AddLine("Left-click to put "..self:ItemName(e.back).." back.",0.7,0.7,0.7)
                else GameTooltip:AddLine("No trinket to put back in your bags: change it in your character window.",0.7,0.7,0.7) end
            end
        end
        if self.db.dismiss then GameTooltip:AddLine("Right-click to dismiss until it changes again.",0.7,0.7,0.7) end
    elseif owner.entry then
        local e=owner.entry
        GameTooltip:SetText(e.combined or self:EntryName(e))
        local status=e.status=="missing" and "Missing" or e.status=="expiring" and ("Expires in "..self:TimerText(e)) or self:TimerText(e)
        GameTooltip:AddLine(status,1,1,1)
        if e.estimated and e.left then GameTooltip:AddLine("Counted from the last read before combat.",0.7,0.7,0.7) end
        if e.resource=="mana" then GameTooltip:AddLine("Not enough mana right now.",0.8,0.5,0.5)
        elseif e.resource=="none" then GameTooltip:AddLine("Nothing to apply it with.",0.8,0.5,0.5) end
        if self.db.click and not e.buff.noClick then
            if e.late then GameTooltip:AddLine("Click to reapply works once combat ends.",0.7,0.7,0.7)
            elseif e.make then
                GameTooltip:AddLine("You have none: left-click to "..(e.make.create and e.make.label or ("make "..e.make.label))..", then click again to apply it.",0.7,0.7,0.7,true)
            elseif e.resource=="craft" then GameTooltip:AddLine("You have none: left-click to choose one to make.",0.7,0.7,0.7,true)
            else GameTooltip:AddLine("Left-click to reapply.",0.7,0.7,0.7) end
        end
        if self.db.dismiss then GameTooltip:AddLine("Right-click to dismiss until your next loading screen.",0.7,0.7,0.7) end
    end
    GameTooltip:Show()
end

-- Layout ------------------------------------------------------------------------------

-- Text size on the Style card rescales every custom-font text on the next draw.
function M:ApplyStyle()
    if not self.frame then return end
    for _,rec in ipairs(self:Displays()) do
        local f=rec.frame
        if f then
            for _,b in ipairs(f.icons) do b.timer.customFont=nil;b.label.customFont=nil;b.name.customFont=nil end
            for _,r in ipairs(f.rows) do r.label.customFont=nil;r.value.customFont=nil end
            f.label.customFont=nil;f.sub.customFont=nil
            for _,t in ipairs(f.tiles or {}) do t.timer.customFont=nil;t.name.customFont=nil end
        end
    end
    local g=self.groupFrame
    if g then
        for _,t in ipairs(g.tiles) do t.timer.customFont=nil;t.name.customFont=nil end
        for _,r in ipairs(g.rows) do r.label.customFont=nil;r.value.customFont=nil end
    end
    self:Update()
end

-- Style card rows read and write one look table: the main display's "look",
-- the group watcher's "watchLook", or a custom bar's own look and member tiles.
local function Rows(read,write,ranges)
    local R={}
    local function Get(key) return function() return read(key) end end
    local function Set(key) return function(v) if addon.editMode then write(key,v) end end end
    function R.Range(key,label) return {kind="slider",label=label,min=ranges[key][1],max=ranges[key][2],step=1,get=Get(key),set=Set(key)} end
    function R.Color(key,label) return {kind="color",label=label,get=Get(key),set=Set(key)} end
    function R.Toggle(key,label) return {kind="toggle",label=label,get=Get(key),set=Set(key)} end
    function R.Select(key,label,choices) return {kind="select",label=label,choices=choices,get=Get(key),set=Set(key)} end
    return R
end
local function GroupRows(self,group,ranges)
    return Rows(function(key) return self.db[group][key] end,function(key,v) self:SetGroupOption(group,key,v) end,ranges)
end
local function Fonts()
    local out={}
    for _,font in ipairs(addon.Media:GetFonts()) do out[#out+1]={id=font.media and ("media:"..font.media) or font.key,label=font.label} end
    return out
end
-- Shared groups: icon borders and the timer text.
local function IconRows(R,first)
    local rows={R.Range("iconWidth","Width"),R.Range("iconHeight","Height")}
    for _,row in ipairs(first or {}) do rows[#rows+1]=row end
    for _,row in ipairs({R.Range("borderSize","Border size"),R.Color("colorMissing","Missing"),R.Color("colorExpiring","Expiring"),
        R.Toggle("fineBorder","Fine border"),R.Color("colorFine","Fine colour")}) do rows[#rows+1]=row end
    return {title="Icons",rows=rows}
end
local function TimerRows(R)
    return {title="Timer text",rows={
        R.Select("timerFont","Font",Fonts),
        R.Range("timerSize","Size"),
        R.Select("timerOutline","Outline",{{id="none",label="None"},{id="outline",label="Outline"},{id="thick",label="Thick"}}),
        R.Select("timer","Position",{{id="below",label="Below icon"},{id="above",label="Above icon"},{id="bottom",label="Inside, bottom"},{id="center",label="Inside, centre"},{id="top",label="Inside, top"},{id="hidden",label="Hidden"}}),
        R.Select("timerColor","Colour",{{id="state",label="By state"},{id="white",label="White"}}),
    }}
end
local function DisplayRows(R,title)
    local rows={
        R.Select("grow","Grow",{{id="right",label="Right"},{id="left",label="Left"},{id="center",label="Center"},{id="down",label="Down"},{id="up",label="Up"}}),
        R.Range("spacing","Spacing"),
        R.Select("menuDirection","Menus open",{{id="up",label="Up"},{id="down",label="Down"},{id="left",label="Left"},{id="right",label="Right"}}),
    }
    if title then rows[#rows+1]=R.Toggle("title","Bar title") end
    rows[#rows+1]=R.Toggle("glow","Glow")
    rows[#rows+1]=R.Toggle("sound","Sound")
    return {title="Display",rows=rows}
end
local function HandRows(R)
    return {title="Hand labels",rows={
        R.Toggle("labels","Show"),
        R.Select("labelStyle","Text",{{id="short",label="MH / OH"},{id="long",label="Main Hand / Off Hand"}}),
        R.Range("labelSize","Size"),
        R.Select("labelPosition","Position",{{id="above",label="Above icon"},{id="top",label="Inside, top"},{id="under",label="Below the timer"}}),
    }}
end
local function NameRows(R,title,extra)
    local rows={}
    for _,row in ipairs(extra or {}) do rows[#rows+1]=row end
    for _,row in ipairs({R.Toggle("names","Show names"),
        R.Select("namePosition","Name position",{{id="bottom",label="Inside, bottom"},{id="top",label="Inside, top"},{id="below",label="Below icon"}}),
        R.Select("nameColor","Name colour",{{id="class",label="Class colour"},{id="white",label="White"}}),
        R.Range("nameSize","Name size"),
        R.Range("nameLetters","Letters")}) do rows[#rows+1]=row end
    return {title=title,rows=rows}
end

-- Extra rows this display adds to its Layout Style card. Only the first group
-- starts open; the rest fold so the card fits the screen.
-- The bar look is set on the Buff Reminders page; Layout keeps a display's
-- position, scale, opacity and background. The group watcher keeps its card,
-- and a custom bar keeps its member tiles.
function M:StyleGroups(id)
    if id==MAIN then return {} end
    local rec=self:BarRecord(id)
    if rec then
        local barId=rec.bar.id
        local W=Rows(function(key) local bar=self:FindBar(barId);return bar and bar.watchLook[key] end,
            function(key,v) self:SetBarLook(barId,"watchLook",key,v) end,D.watchRanges)
        return {NameRows(W,"Member tiles",{W.Range("iconWidth","Tile width"),W.Range("iconHeight","Tile height"),W.Range("spacing","Tile spacing")})}
    end
    -- Group watcher: the same Icons and Timer text groups, plus its player names.
    local R=GroupRows(self,"watchLook",D.watchRanges)
    return {
        IconRows(R,{R.Range("spacing","Spacing")}),
        TimerRows(R),
        {title="Names",rows={
            R.Toggle("names","Show"),
            R.Select("namePosition","Position",{{id="bottom",label="Inside, bottom"},{id="top",label="Inside, top"},{id="below",label="Below icon"}}),
            R.Select("nameColor","Colour",{{id="class",label="Class colour"},{id="white",label="White"}}),
            R.Range("nameSize","Size"),
            R.Range("nameLetters","Letters"),
        }},
    }
end

-- Reset on the Style card also returns this display's own look to its defaults.
-- A custom bar resets to a copy of the main display's current look.
function M:ResetLook(id)
    if self:InCombat() then return end
    local function Copy(from,to) for k in pairs(to) do to[k]=nil end;for k,v in pairs(from) do to[k]=type(v)=="table" and {v[1],v[2],v[3]} or v end end
    local rec=self:BarRecord(id)
    if rec then
        Copy(D.WATCH_LOOK,rec.bar.watchLook)
        self:ApplyStyle()
        return
    end
    if id~=MAIN then Copy(D.WATCH_LOOK,self.db.watchLook) end
    self:ApplyStyle()
end

-- Bar Default: the bar's look back to the shipped values (the page's Use Bar Default).
function M:UseBarDefault(barId)
    if self:InCombat() then return false end
    local look=barId and (self:FindBar(barId) or {}).look or self.db.look
    if not look then return false end
    for k in pairs(look) do look[k]=nil end
    for k,v in pairs(D.LOOK) do look[k]=type(v)=="table" and {v[1],v[2],v[3]} or v end
    self.fitCache=nil
    self:Update()
    if addon.RefreshConfig then addon:RefreshConfig() end
    return true
end

function M:RegisterPositions()
    if not self.frame or self:InCombat() then return end
    local PM=addon.PositionManager
    for _,spec in ipairs({{MAIN,self.frame,"Buff Reminders",0,-160,"x","y"},{GROUP,self.groupFrame,"Buff Reminders: Group",0,-230,"groupX","groupY"}}) do
        local id,frame=spec[1],spec[2]
        if not PM.elements[id] then
            local ok,element=PM:RegisterModuleDisplay(id,frame,self,{label=spec[3],defaultX=spec[4],defaultY=spec[5],xKey=spec[6],yKey=spec[7],
                canDrag=function() return self.active==true end,
                onStyleChanged=function() self:ApplyStyle() end,
                onPositionChanged=function() if self.LayoutSecure then self:LayoutSecure() end;if self.LayoutTabs then self:LayoutTabs() end end,
                onRegistered=function(registered) self:Decorate(registered) end})
            if ok then self:Decorate(element) end
        end
    end
    for index,rec in ipairs(self.barRecs or {}) do self:RegisterBar(rec,index) end
    self:SyncEditElements()
end

-- A bar's Edit Mode element: its own position (positions[id]) and Style card.
-- Bars have no legacy offset keys; a throwaway table takes the mirrored ones.
function M:RegisterBar(rec,index)
    local PM=addon.PositionManager
    if not self.frame or self:InCombat() then return end
    local label="Buff Reminders: "..self:BarName(rec.bar)
    local element=PM.elements[rec.id]
    if element then element.label=label;return end
    local ok,registered=PM:RegisterModuleDisplay(rec.id,rec.frame,self,{label=label,defaultX=0,defaultY=-300-((index or 1)-1)*60,db={},
        canDrag=function() return self.active==true end,
        onStyleChanged=function() self:ApplyStyle() end,
        onPositionChanged=function() if self.LayoutSecure then self:LayoutSecure() end;if self.LayoutTabs then self:LayoutTabs() end end,
        onRegistered=function(r) if self.barById and self.barById[rec.bar.id]==rec then self:Decorate(r) end end})
    if ok then self:Decorate(registered) end
end

function M:BarRecord(id)
    for _,rec in ipairs(self.barRecs or {}) do if rec.id==id then return rec end end
end

-- Whether a display takes part in Edit Mode now.
function M:EditApplies(id)
    if not self.active then return false end
    if id==MAIN then return true end
    if id==GROUP then return self:GroupApplies() end
    local rec=self:BarRecord(id)
    return rec~=nil and self:BarApplies(rec.bar)
end

function M:Decorate(element)
    if not element then return end
    element.styleGroups=self:StyleGroups(element.id)
    element.backgroundDefault=false
    element.onLayoutReset=function() self:ResetLook(element.id) end
    element.editMode=self:EditApplies(element.id)
    self:Update()
    addon.PositionManager:RefreshSelection()
end

function M:SyncEditElements()
    local PM=addon.PositionManager
    local ids={MAIN,GROUP}
    for _,rec in ipairs(self.barRecs or {}) do ids[#ids+1]=rec.id end
    for _,id in ipairs(ids) do
        local e=PM.elements[id]
        if e then
            e.editMode=self:EditApplies(id)
            if e.styleGroups and id~=MAIN and id~=GROUP then e.styleGroups=self:StyleGroups(id) end
            if not e.editMode then PM:StopDragging(id) end
        end
    end
end

function M:HideAll()
    for _,rec in ipairs(self:Displays()) do
        if rec.frame then rec.frame:Hide() end
        rec.slots,rec.groupSlots={},{}
    end
    if self.groupFrame then self.groupFrame:Hide() end
    self:SetPulse(false)
    self.slots,self.groupSlots={},{}
    if self.LayoutSecure then self:LayoutSecure() end
    local PM=addon.PositionManager
    local ids={MAIN,GROUP}
    for _,rec in ipairs(self.barRecs or {}) do ids[#ids+1]=rec.id end
    for _,id in ipairs(ids) do
        local e=PM.elements[id]
        if e then e.editMode=false;PM:StopDragging(id) end
    end
end

-- Custom bar displays ----------------------------------------------------------------

-- One plain frame per bar, made and released out of combat (bars can't change
-- in combat; a combat reload catches up on PLAYER_REGEN_ENABLED).
function M:NewBarFrame(bar)
    local T=addon.InterfaceTheme
    local id=self.BAR_PREFIX..bar.id
    local f=CreateFrame("Frame","PlayTheGameToolsBuffRemindersBar"..bar.id,UIParent)
    f:Hide();f:SetSize(200,48);f:SetFrameStrata("MEDIUM");f:SetClampedToScreen(true);f:EnableMouse(false)
    f:SetPoint("CENTER",UIParent,"CENTER",0,-300)
    f.background=f:CreateTexture(nil,"BACKGROUND");f.background:SetAllPoints()
    addon.Media:PaintSurface(f.background,T.panel,0.55,id)
    f.icons,f.rows,f.headers,f.tiles={},{},{},{}
    f.label=Text(f,12,id);f.sub=Text(f,10,id)
    f.empty=Text(f,11,id);f.empty:SetPoint("CENTER")
    f.title=Text(f,10,id);f.title:SetJustifyH("LEFT")
    return f
end

function M:SyncBars()
    if not self.frame or not self.db or not self.db.custom then return end
    if self:InCombat() then self.barsPending=true;return end
    self.barsPending=nil
    self.barById=self.barById or {}
    local PM=addon.PositionManager
    local list,keep={},{}
    for index,bar in ipairs(self.db.custom.bars) do
        local rec=self.barById[bar.id]
        if not rec then
            local id=self.BAR_PREFIX..bar.id
            rec={id=id,frame=self:NewBarFrame(bar),pool="bar"..bar.id,groupPool="bar"..bar.id.."g",slots={},groupSlots={},shown={}}
            self.barById[bar.id]=rec
        end
        rec.bar=bar
        keep[bar.id]=true
        list[#list+1]=rec
        if self.active then self:RegisterBar(rec,index) end
    end
    -- Deleted bars: their frame, Edit Mode element and click buttons go away.
    for barId,rec in pairs(self.barById) do
        if not keep[barId] then
            rec.frame:Hide()
            if PM.elements[rec.id] then PM:UnregisterElement(rec.id) end
            for _,pool in ipairs({rec.pool,rec.groupPool}) do
                for _,b in ipairs(self.securePool and self.securePool[pool] or {}) do b:Hide();b.region,b.dismissKey,b.openMenu,b.craft=nil,nil,nil,nil end
            end
            if rec.secureLayer then
                if type(UnregisterStateDriver)=="function" then pcall(UnregisterStateDriver,rec.secureLayer,"visibility") end
                rec.secureLayer:Hide()
            end
            self.barById[barId]=nil
        end
    end
    self.barRecs=list
    self:SyncEditElements()
end
