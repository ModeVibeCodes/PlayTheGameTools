local _,addon=...
local M=addon.TrinketSwap
if not M then return end
local Public,Number=M.Public,M.Number

-- The bar is a plain frame that Layout moves and styles. Clicks go to a
-- separate layer of SecureActionButtonTemplate buttons on UIParent, laid over
-- the slot icons out of combat (the Position Manager refuses protected
-- frames, as in Buff Reminders). Each button's action is the slot itself
-- (type "item", item "13"/"14": Blizzard's SecureCmdItemParse reads a bare
-- number as an inventory slot and uses what is worn there), so a swap never
-- rebinds it. In combat nothing in that layer is shown, hidden, moved or
-- rebound. The swap menu is a plain frame: picking a row only equips out of
-- combat (C_Item.EquipItemByName, not protected then) or queues the pick.
local ICON,GAP,PAD=36,4,4
local ROW,MENU_WIDTH,MENU_PAD=30,250,6
local WIDTH,HEIGHT=PAD*2+ICON*2+GAP,PAD*2+ICON
local GOLD={1,0.82,0}
local MUTED={0.62,0.62,0.66}
local FALLBACK_ICON=134400 -- the question-mark icon (INV_Misc_QuestionMark)

local function Paint(texture,color,alpha) texture:SetColorTexture(color[1],color[2],color[3],alpha or color[4] or 1) end

local function Label(parent,size,justify,color)
    local t=parent:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    addon.Media:BindInterfaceFont(t,GameFontHighlight,size,M.ID)
    t.baseSize=size
    t:SetJustifyH(justify or "LEFT");t:SetWordWrap(false)
    t:SetShadowColor(0,0,0,1);t:SetShadowOffset(1,-1)
    if color then t:SetTextColor(color[1],color[2],color[3],1) end
    return t
end

-- Four 1px edges around a region.
local function Edges(frame,layer)
    local edges={}
    for _,p in ipairs({{"TOPLEFT","TOPRIGHT",true},{"BOTTOMLEFT","BOTTOMRIGHT",true},{"TOPLEFT","BOTTOMLEFT"},{"TOPRIGHT","BOTTOMRIGHT"}}) do
        local e=frame:CreateTexture(nil,layer or "OVERLAY")
        e:SetPoint(p[1]);e:SetPoint(p[2])
        if p[3] then e:SetHeight(1) else e:SetWidth(1) end
        edges[#edges+1]=e
    end
    return {edges=edges,SetColor=function(o,color,alpha) for _,e in ipairs(o.edges) do Paint(e,color,alpha) end end,
        SetShown=function(o,shown) for _,e in ipairs(o.edges) do e:SetShown(shown) end end}
end

local function Native() local T=addon.InterfaceTheme;return T and T.blizzardArt==true end

-- The bar ----------------------------------------------------------------------

function M:CreateSlot(f,slot,index)
    local s=CreateFrame("Frame",nil,f)
    s:SetSize(ICON,ICON);s:SetPoint("TOPLEFT",PAD+(index-1)*(ICON+GAP),-PAD)
    s:EnableMouse(false)
    s.slot=slot
    s.icon=s:CreateTexture(nil,"ARTWORK");s.icon:SetAllPoints();s.icon:SetTexCoord(0.07,0.93,0.07,0.93)
    s.edge=Edges(s);s.edge:SetColor({0,0,0},0.9)
    local ok,cd=pcall(CreateFrame,"Cooldown",nil,s,"CooldownFrameTemplate")
    if ok and type(cd)=="table" then
        cd:SetAllPoints(s.icon)
        -- The bar draws its own time; the client's cooldown numbers would double it.
        if cd.SetHideCountdownNumbers then pcall(cd.SetHideCountdownNumbers,cd,true) end
        s.cooldown=cd
    end
    -- Text above the cooldown swipe.
    s.over=CreateFrame("Frame",nil,s);s.over:SetAllPoints()
    if s.over.SetFrameLevel and s.GetFrameLevel then s.over:SetFrameLevel(s:GetFrameLevel()+3) end
    s.time=Label(s.over,13,"CENTER");s.time:SetPoint("CENTER",0,0)
    s.number=Label(s.over,9,"LEFT");s.number:SetPoint("TOPLEFT",3,-2);s.number:SetText(tostring(index))
    -- The trinket picked in combat: a small icon in the corner with a gold edge.
    s.queued=CreateFrame("Frame",nil,s.over);s.queued:SetSize(18,18);s.queued:SetPoint("BOTTOMRIGHT",5,-5)
    s.queued.icon=s.queued:CreateTexture(nil,"ARTWORK");s.queued.icon:SetAllPoints();s.queued.icon:SetTexCoord(0.07,0.93,0.07,0.93)
    s.queued.edge=Edges(s.queued);s.queued.edge:SetColor(GOLD)
    s.queued:Hide()
    -- Gold ring while this slot's menu is open.
    s.ring=Edges(s.over);s.ring:SetColor(GOLD);s.ring:SetShown(false)
    return s
end

function M:CreateFrame()
    if self.frame then return end
    local T=addon.InterfaceTheme
    local f=CreateFrame("Frame","PlayTheGameToolsTrinketSwapFrame",UIParent)
    self.frame=f
    f:Hide();f:SetSize(WIDTH,HEIGHT);f:SetFrameStrata("MEDIUM");f:SetClampedToScreen(true)
    if f.SetFrameLevel then f:SetFrameLevel(5) end
    -- Position Manager owns dragging; clicks go to the secure layer above.
    f:EnableMouse(false)
    f.background=f:CreateTexture(nil,"BACKGROUND");f.background:SetAllPoints()
    addon.Media:PaintSurface(f.background,T.panel,0.9,M.ID)
    f.border=addon.ConfigWidgets.Outline(f,T.lineStrong,nil,nil,nil,M.ID);f.border:SetColor(T.lineStrong)
    f.slots={}
    for i,slot in ipairs(self.SLOTS) do f.slots[slot]=self:CreateSlot(f,slot,i) end
    -- Cooldown text counts down only while something is cooling down.
    self.ticker=CreateFrame("Frame",nil,f)
    self.tick=function(_,elapsed)
        self.elapsed=(self.elapsed or 0)+elapsed
        if self.elapsed>=0.2 then self.elapsed=0;self:UpdateTimes() end
    end
    self:ApplyStyle()
end

-- Layout's Style card: Text size rescales the labels, Background hides the panel.
function M:ApplyStyle()
    local f=self.frame
    if not f then return end
    local PM=addon.PositionManager
    for _,s in pairs(f.slots) do
        for _,t in ipairs({s.time,s.number}) do addon.Media:BindInterfaceFont(t,GameFontHighlight,PM:StyleFontSize(M.ID,t.baseSize),M.ID) end
    end
    local background=PM:StyleBackground(M.ID)
    f.background:SetShown(background);f.border:SetShown(background)
    self:LayoutSecure()
end

function M:RegisterPosition()
    if not self.frame or self:InCombat() then return end
    local PM=addon.PositionManager
    if PM.elements[self.ID] then return end
    local ok,element=PM:RegisterModuleDisplay(self.ID,self.frame,self,{
        label="Trinket Swap",defaultX=self.DEFAULTS.x,defaultY=self.DEFAULTS.y,canDrag=function() return self.active==true end,
        onStyleChanged=function() self:ApplyStyle() end,
        onPositionChanged=function() self:LayoutSecure();self:CloseMenu() end,
        onRegistered=function(registered) registered.editMode=self.active==true;self:Update();self:LayoutSecure();PM:RefreshSelection() end})
    if ok then element.editMode=self.active==true end
end

-- Hide out of combat fades the bar out instead of hiding it, so its slots keep
-- the screen rectangles the click buttons are laid over for the next fight.
function M:Visible()
    if not self.active then return false end
    if self.editing or self.previewing then return true end
    return not self.db.hideOutOfCombat or self:InCombat()
end

local function SetIcon(texture,icon) if not pcall(texture.SetTexture,texture,icon or FALLBACK_ICON) then texture:SetTexture(FALLBACK_ICON) end end

function M:Update()
    local f=self.frame
    if not f then return end
    if self.active and not addon.PositionManager.elements[self.ID] and not self:InCombat() then self:RegisterPosition() end
    if not self.active then
        f:Hide();self.ticker:SetScript("OnUpdate",nil)
        return
    end
    self.visible=self:Visible()
    f:SetAlpha(self.visible and 1 or 0)
    if not self.visible then self:CloseMenu() end
    self.state={}
    for _,slot in ipairs(self.SLOTS) do
        local s,info=f.slots[slot],self:ReadSlot(slot)
        self.state[slot]=info
        if info.id then SetIcon(s.icon,info.icon);s.icon:SetDesaturated(false);s.icon:SetAlpha(1)
        else SetIcon(s.icon,self:EmptyIcon(slot));s.icon:SetDesaturated(true);s.icon:SetAlpha(0.6) end
        if s.cooldown then
            if info.start then s.cooldown:SetCooldown(info.start,info.duration);s.cooldown:Show()
            elseif s.cooldown.Clear then s.cooldown:Clear() end
        end
        local q=self.queued[slot]
        if q then SetIcon(s.queued.icon,q.icon);s.queued:Show() else s.queued:Hide() end
        s.ring:SetShown(self.menuSlot==slot)
    end
    f:Show()
    self:UpdateTimes()
end

-- Time left on each slot; the ticker runs only while one is counting.
function M:UpdateTimes()
    local f,state=self.frame,self.state
    if not f or not state then return end
    local now,counting=GetTime(),false
    for _,slot in ipairs(self.SLOTS) do
        local s,info=f.slots[slot],state[slot]
        local left=info and M.Remaining(info.start,info.duration,now) or 0
        if left>0 then counting=true end
        s.time:SetText(self.db.showTime and left>0 and M.Clock(left) or "")
    end
    local run=counting and self.db.showTime and f:IsShown() and self.visible
    self.ticker:SetScript("OnUpdate",run and self.tick or nil)
    if self.menu and self.menu:IsShown() then self:UpdateMenuTimes(now) end
end

-- The click layer --------------------------------------------------------------

function M:CreateSecure()
    if self.secureAvailable~=nil or self:InCombat() then return end
    local layer=CreateFrame("Frame",nil,UIParent)
    layer:SetAllPoints(UIParent)
    self.secureButtons={}
    for _,slot in ipairs(self.SLOTS) do
        local ok,b=pcall(CreateFrame,"Button",nil,layer,"SecureActionButtonTemplate")
        if not ok or type(b)~="table" or type(b.SetAttribute)~="function" then
            self.secureAvailable=false
            if ok and type(b)=="table" and b.Hide then b:Hide() end
            return
        end
        b:Hide();b:SetFrameStrata("MEDIUM")
        if b.SetFrameLevel then b:SetFrameLevel(20) end
        b:RegisterForClicks("LeftButtonUp","RightButtonUp")
        b:SetAttribute("useOnKeyDown",false)
        b.slot=slot
        -- Right-click only cancels a swap waiting for combat to end (insecure bookkeeping).
        b:SetScript("PreClick",function(btn,button) if button=="RightButton" then self:CancelQueued(btn.slot) end end)
        b:SetScript("OnEnter",function(btn) self:EnterSlot(btn.slot,btn) end)
        b:SetScript("OnLeave",function() self:LeaveSlot() end)
        self.secureButtons[slot]=b
    end
    self.secureLayer=layer
    self.secureAvailable=true
end

-- Screen rectangle of a region, in UIParent units.
function M:ScreenRect(region)
    if not region then return end
    local left,bottom,width,height=region:GetLeft(),region:GetBottom(),region:GetWidth(),region:GetHeight()
    local scale,parent=region:GetEffectiveScale(),UIParent:GetEffectiveScale()
    for _,v in ipairs({left,bottom,width,height,scale,parent}) do if not Number(v,-100000,100000) then return end end
    if parent<=0 then return end
    local ratio=scale/parent
    return left*ratio,bottom*ratio,width*ratio,height*ratio
end

-- With Hide out of combat, a secure state driver shows the whole layer only in
-- combat, so no invisible button is clickable while the bar is hidden.
function M:SecureVisibility()
    local layer=self.secureLayer
    if not layer then return end
    local combatOnly=self.active and self.db.hideOutOfCombat or false
    if self.secureDriver==combatOnly then return end
    self.secureDriver=combatOnly
    if combatOnly and type(RegisterStateDriver)=="function" then pcall(RegisterStateDriver,layer,"visibility","[combat] show; hide")
    else
        if type(UnregisterStateDriver)=="function" then pcall(UnregisterStateDriver,layer,"visibility") end
        layer:Show()
    end
end

-- Out of combat: lay each button over its slot icon and bind it to the slot
-- (nothing to use in an empty slot). In combat this waits for combat to end.
function M:LayoutSecure()
    if not self.secureAvailable then return end
    if self:InCombat() then self.securePending=true;return end
    self.securePending=false
    self:SecureVisibility()
    local f=self.frame
    -- With Hide out of combat the bar is faded out, not hidden, so the buttons
    -- still sit over its slots (the state driver hides them out of combat).
    local on=self.active and f and f:IsShown() and not self.editing and not self.previewing
    for _,slot in ipairs(self.SLOTS) do
        local b=self.secureButtons[slot]
        local x,y,w,h
        if on then x,y,w,h=self:ScreenRect(f.slots[slot]) end
        if x then
            local worn=self:Worn(slot)
            b:SetAttribute("type1",worn and "item" or nil)
            b:SetAttribute("item1",worn and tostring(slot) or nil)
            b:ClearAllPoints();b:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",x,y);b:SetSize(w,h)
            b:Show()
        else
            b:Hide()
        end
    end
end

-- Hover: tooltip and the swap menu ---------------------------------------------

local OPPOSITE={up="ANCHOR_BOTTOM",down="ANCHOR_TOP",left="ANCHOR_RIGHT",right="ANCHOR_LEFT"}

function M:SlotTooltip(slot,owner)
    if not self.db.tooltips or not GameTooltip then return end
    GameTooltip:SetOwner(owner,OPPOSITE[self.db.menuDirection] or "ANCHOR_RIGHT")
    local info=self.state and self.state[slot]
    local shown=info and info.id and pcall(GameTooltip.SetInventoryItem,GameTooltip,"player",slot)
    if not shown then GameTooltip:SetText("Trinket "..(slot-12)) end
    if not (info and info.id) then GameTooltip:AddLine("Empty. Point at it to pick a trinket from your bags.",0.7,0.7,0.7,true) end
    if self.queued[slot] then
        GameTooltip:AddLine((self.queued[slot].name or "Your pick").." goes on when combat ends. Right-click to cancel.",GOLD[1],GOLD[2],GOLD[3],true)
    end
    GameTooltip:Show()
end

function M:EnterSlot(slot,owner)
    if not self.active or self.editing or self.previewing then return end
    self:SlotTooltip(slot,owner)
    if self:InCombat() and not self.db.queue then return end
    self:OpenMenu(slot)
end

function M:LeaveSlot()
    if GameTooltip then GameTooltip:Hide() end
end

function M:CreateMenu()
    if self.menu then return self.menu end
    local T=addon.InterfaceTheme
    local menu=CreateFrame("Frame","PlayTheGameToolsTrinketSwapMenu",UIParent)
    menu:Hide();menu:SetFrameStrata("DIALOG");menu:SetClampedToScreen(true);menu:EnableMouse(true)
    local W=addon.ConfigWidgets
    menu.native=(Native() and W and type(W.BlizzardBackdrop)=="function" and W.BlizzardBackdrop(menu,"tooltip")) and true or false
    if not menu.native then
        menu.bg=menu:CreateTexture(nil,"BACKGROUND");menu.bg:SetAllPoints()
        addon.Media:PaintSurface(menu.bg,T.panel,0.96,M.ID)
        menu.edge=Edges(menu,"BORDER");menu.edge:SetColor(T.lineStrong)
    end
    menu:SetWidth(MENU_WIDTH)
    menu.title=Label(menu,12,"LEFT",GOLD)
    menu.foot=Label(menu,11,"LEFT",MUTED);menu.foot:SetWordWrap(true);menu.foot:SetWidth(MENU_WIDTH-MENU_PAD*2)
    menu.rows={}
    -- It closes once the mouse has been over neither the bar nor the menu for a moment.
    menu:SetScript("OnUpdate",function(frame,elapsed)
        if self:MouseOverBar() then frame.away=0;return end
        frame.away=(frame.away or 0)+elapsed
        if frame.away>=0.3 then self:CloseMenu() end
    end)
    menu:SetScript("OnHide",function(frame) frame.away=0;self.menuSlot=nil;self:Update() end)
    self.menu=menu
    return menu
end

local function Over(frame) return frame and frame:IsShown() and frame.IsMouseOver and frame:IsMouseOver() or false end

function M:MouseOverBar()
    if Over(self.menu) then return true end
    for _,b in pairs(self.secureButtons or {}) do if Over(b) then return true end end
    return false
end

function M:MenuRow(index)
    local menu=self.menu
    if menu.rows[index] then return menu.rows[index] end
    local r=CreateFrame("Button",nil,menu)
    r:SetSize(MENU_WIDTH-MENU_PAD*2,ROW)
    r:RegisterForClicks("LeftButtonUp")
    r.icon=r:CreateTexture(nil,"ARTWORK");r.icon:SetSize(ROW-4,ROW-4);r.icon:SetPoint("LEFT",2,0);r.icon:SetTexCoord(0.07,0.93,0.07,0.93)
    r.cooldown=Label(r,11,"RIGHT",GOLD);r.cooldown:SetPoint("RIGHT",-4,0)
    r.name=Label(r,12);r.name:SetPoint("TOPLEFT",r.icon,"TOPRIGHT",6,1);r.name:SetPoint("RIGHT",r.cooldown,"LEFT",-6,0)
    r.use=Label(r,10,"LEFT",MUTED);r.use:SetPoint("BOTTOMLEFT",r.icon,"BOTTOMRIGHT",6,-1);r.use:SetPoint("RIGHT",r.cooldown,"LEFT",-6,0)
    r.highlight=r:CreateTexture(nil,"HIGHLIGHT");r.highlight:SetAllPoints()
    r.highlight:SetColorTexture(0.9,0.74,0.26,0.15)
    r:SetScript("OnClick",function(row)
        if not row.entry or not self.menuSlot then return end
        local slot=self.menuSlot
        if self:Pick(slot,row.entry) then
            if self:InCombat() then self:RefreshMenu() else self:CloseMenu() end
        end
    end)
    r:SetScript("OnEnter",function(row)
        if not self.db.tooltips or not GameTooltip or not row.entry then return end
        GameTooltip:SetOwner(row,self.db.menuDirection=="left" and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
        local e=row.entry
        if not pcall(GameTooltip.SetBagItem,GameTooltip,e.bag,e.index) then GameTooltip:SetText(e.name) end
        GameTooltip:AddLine(self:InCombat() and "Click: goes on when combat ends." or ("Click: put it in Trinket "..(self.menuSlot-12).."."),0.1,1,0.1,true)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
    menu.rows[index]=r
    return r
end

local function QualityColor(quality)
    if not quality then return 1,1,1 end
    local r,g,b=M.Call(C_Item and C_Item.GetItemQualityColor,quality)
    if Number(r,0,1) and Number(g,0,1) and Number(b,0,1) then return r,g,b end
    return 1,1,1
end

-- Opens from the bar's outer edge in the chosen direction, flipping when
-- there's no room, so it never covers the bar.
function M:PlaceMenu(menu,slot)
    local fx,fy,fw,fh=self:ScreenRect(self.frame)
    local ix,_,iw=self:ScreenRect(self.frame.slots[slot])
    if not fx or not ix then return false end
    local W,H=UIParent:GetWidth(),UIParent:GetHeight()
    local mw,mh=menu:GetWidth(),menu:GetHeight()
    local dir=self.db.menuDirection
    if dir=="up" and fy+fh+6+mh>H then dir="down"
    elseif dir=="down" and fy-6-mh<0 then dir="up"
    elseif dir=="left" and fx-6-mw<0 then dir="right"
    elseif dir=="right" and fx+fw+6+mw>W then dir="left" end
    local x,y
    if dir=="up" then x,y=ix+iw/2-mw/2,fy+fh+6
    elseif dir=="down" then x,y=ix+iw/2-mw/2,fy-6-mh
    elseif dir=="left" then x,y=fx-6-mw,fy+fh-mh
    else x,y=fx+fw+6,fy+fh-mh end
    if dir=="up" or dir=="down" then x=math.max(0,math.min(W-mw,x)) else y=math.max(0,math.min(H-mh,y)) end
    menu:ClearAllPoints()
    menu:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",x,y)
    self.menuDirectionUsed=dir
    return true
end

function M:FillMenu()
    local menu,slot=self.menu,self.menuSlot
    if not menu or not slot then return end
    local entries=self:BagTrinkets(self.db.useOnly)
    self.menuEntries=entries
    local y=-MENU_PAD
    menu.title:ClearAllPoints();menu.title:SetPoint("TOPLEFT",MENU_PAD,y)
    menu.title:SetText("Swap Trinket "..(slot-12))
    y=y-18
    for _,r in ipairs(menu.rows) do r:Hide();r.entry=nil end
    local waiting=self.queued[slot]
    for i,e in ipairs(entries) do
        local r=self:MenuRow(i)
        r.entry=e
        r:ClearAllPoints();r:SetPoint("TOPLEFT",MENU_PAD,y)
        SetIcon(r.icon,e.icon)
        r.name:SetText(e.name);r.name:SetTextColor(QualityColor(e.quality))
        r.use:SetText(e.use or "Passive")
        r.icon:SetDesaturated(e.start~=nil)
        r:Show()
        y=y-ROW-2
    end
    local foot
    if #entries==0 then foot=self.db.useOnly and "No other trinkets with a Use effect in your bags." or "No other trinkets in your bags."
    elseif self:InCombat() then foot=waiting and ((waiting.name or "Your pick").." goes on when combat ends. Right-click the slot to cancel.") or "In combat: your pick goes on when combat ends."
    else foot="Click one to put it in Trinket "..(slot-12).."." end
    menu.foot:ClearAllPoints();menu.foot:SetPoint("TOPLEFT",MENU_PAD,y-4)
    menu.foot:SetText(foot)
    local footHeight=Number(menu.foot:GetStringHeight(),1,200) and menu.foot:GetStringHeight() or 14
    menu:SetHeight(-y+4+footHeight+MENU_PAD)
    self:UpdateMenuTimes(GetTime())
end

-- Each row's own cooldown, or which slot it waits for.
function M:UpdateMenuTimes(now)
    local menu=self.menu
    if not menu then return end
    for _,r in ipairs(menu.rows) do
        local e=r.entry
        if e then
            local text=""
            for slot,q in pairs(self.queued) do if q.id==e.id then text="Trinket "..(slot-12).." after combat" end end
            if text=="" then
                local left=M.Remaining(e.start,e.duration,now)
                if left>0 then text=M.Clock(left) end
            end
            r.cooldown:SetText(text)
        end
    end
end

function M:OpenMenu(slot)
    if not self.active or not self.frame or not self.frame:IsShown() or not self.visible then return false end
    local menu=self:CreateMenu()
    self.menuSlot=slot
    self:FillMenu()
    if not self:PlaceMenu(menu,slot) then self.menuSlot=nil;return false end
    menu.away=0
    menu:Show()
    self:Update()
    return true
end

function M:RefreshMenu()
    if self.menu and self.menu:IsShown() and self.menuSlot then
        if self:InCombat() and not self.db.queue then return self:CloseMenu() end
        self:FillMenu();self:PlaceMenu(self.menu,self.menuSlot)
    end
end

function M:CloseMenu()
    if self.menu and self.menu:IsShown() then self.menu:Hide() end
    self.menuSlot=nil
end
