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
-- rebound. The swap menu is a plain frame of icons: picking one only equips out
-- of combat (C_Item.EquipItemByName, not protected then) or queues the pick.
--
-- Look (user choice, 2026-11-29): no panel behind the bar. In the Blizzard
-- theme each icon wears Forever's own action-button frame; in the other
-- themes the icons stand bare with a thin black edge and a soft shadow.
local ICON,GAP,PAD=36,6,0
local MENU_ICON,MENU_GAP,MENU_PAD,MENU_LINE=32,4,4,6
local WIDTH,HEIGHT=PAD*2+ICON*2+GAP,PAD*2+ICON
local GOLD={1,0.82,0}
local FALLBACK_ICON=134400 -- the question-mark icon (INV_Misc_QuestionMark)
-- Forever's action buttons (Blizzard_ActionBar/Mainline/ActionButtonTemplate.xml,
-- the [Family] template the Camelot game type loads): a 46x45 frame over a
-- 45x45 icon, rounded off by the icon mask.
local FRAME_ATLAS,MASK_ATLAS,HOVER_ATLAS="UI-HUD-ActionBar-IconFrame","UI-HUD-ActionBar-IconFrame-Mask","UI-HUD-ActionBar-IconFrame-Mouseover"
-- Three widening dark rings, a pixel low: darkest next to the icon.
local SHADOW={0.22,0.13,0.07}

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

local function HasAtlas(atlas)
    if not C_Texture or type(C_Texture.GetAtlasInfo)~="function" then return false end
    local ok,info=pcall(C_Texture.GetAtlasInfo,atlas)
    return ok and Public(info) and type(info)=="table"
end

-- The Blizzard look needs the frame art; without it the icons stay bare.
local function Framed() return Native() and HasAtlas(FRAME_ATLAS) end

-- What an icon holder (a bar slot or a menu icon) wears around its icon:
-- "frame" (the action-button frame and mask), "shadow" (the black edge and a
-- soft shadow) or "edge" (the black edge alone). Art is made on first use; a
-- frame the client refuses falls back to the shadow.
local function Dress(b,size,look)
    if look=="frame" and not b.art then
        b.art=b:CreateTexture(nil,"OVERLAY")
        b.art:SetPoint("TOPLEFT");b.art:SetSize(size*46/45,size)
        if not pcall(b.art.SetAtlas,b.art,FRAME_ATLAS,false) then b.art:Hide();b.art.failed=true end
        if not b.art.failed and b.CreateMaskTexture and b.icon.AddMaskTexture and HasAtlas(MASK_ATLAS) then
            local ok,mask=pcall(b.CreateMaskTexture,b)
            if ok and mask and pcall(mask.SetAtlas,mask,MASK_ATLAS,false) then mask:SetAllPoints(b.icon);b.mask=mask end
        end
    end
    if look=="frame" and b.art.failed then look="shadow" end
    if look=="shadow" and not b.shadow then
        b.shadow={}
        for i,alpha in ipairs(SHADOW) do
            local t=b:CreateTexture(nil,"BACKGROUND",nil,-i)
            t:SetPoint("TOPLEFT",-i,i-1);t:SetPoint("BOTTOMRIGHT",i,-i-1)
            t:SetColorTexture(0,0,0,alpha)
            b.shadow[i]=t
        end
    end
    local framed=look=="frame"
    for _,t in ipairs(b.shadow or {}) do t:SetShown(look=="shadow") end
    if b.art then b.art:SetShown(framed) end
    if b.mask then
        if framed and not b.masked then b.icon:AddMaskTexture(b.mask);b.masked=true
        elseif not framed and b.masked then b.icon:RemoveMaskTexture(b.mask);b.masked=false end
    end
    b.edge:SetShown(not framed)
    b.look=look
end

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
    local f=CreateFrame("Frame","PlayTheGameToolsTrinketSwapFrame",UIParent)
    self.frame=f
    f:Hide();f:SetSize(WIDTH,HEIGHT);f:SetFrameStrata("MEDIUM");f:SetClampedToScreen(true)
    if f.SetFrameLevel then f:SetFrameLevel(5) end
    -- Position Manager owns dragging; clicks go to the secure layer above.
    f:EnableMouse(false)
    -- No panel and no outline (user choice, 2026-11-29): just the icons.
    f.slots={}
    for i,slot in ipairs(self.SLOTS) do f.slots[slot]=self:CreateSlot(f,slot,i) end
    -- Cooldown text counts down only while something is cooling down.
    self.ticker=CreateFrame("Frame",nil,f)
    self.tick=function(_,elapsed)
        self.elapsed=(self.elapsed or 0)+elapsed
        if self.elapsed>=0.2 then self.elapsed=0;self:UpdateTimes() end
    end
    self:ApplyStyle()
    self:ApplyPosition()
end

-- A new frame has no screen rectangle until it has a point, and the Position
-- Manager registers only frames with one: place it at the saved offsets first.
function M:ApplyPosition()
    if not self.frame then return end
    local PM=addon.PositionManager
    if PM.elements[self.ID] then PM:ApplyPosition(self.ID);return end
    self.frame:ClearAllPoints()
    self.frame:SetPoint("CENTER",UIParent,"CENTER",self.db.x,self.db.y)
end

-- Layout's Style card: Text size rescales the labels. Background is the icons'
-- backing: the action-button frame in the Blizzard theme, the shadow otherwise;
-- off leaves each icon with its thin black edge.
function M:ApplyStyle()
    local f=self.frame
    if not f then return end
    local PM=addon.PositionManager
    local look=not PM:StyleBackground(M.ID) and "edge" or Framed() and "frame" or "shadow"
    for _,s in pairs(f.slots) do
        for _,t in ipairs({s.time,s.number}) do addon.Media:BindInterfaceFont(t,GameFontHighlight,PM:StyleFontSize(M.ID,t.baseSize),M.ID) end
        Dress(s,ICON,look)
    end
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

function M:SlotTooltip(slot,owner,none)
    if not self.db.tooltips or not GameTooltip then return end
    GameTooltip:SetOwner(owner,OPPOSITE[self.db.menuDirection] or "ANCHOR_RIGHT")
    local info=self.state and self.state[slot]
    local shown=info and info.id and pcall(GameTooltip.SetInventoryItem,GameTooltip,"player",slot)
    if not shown then GameTooltip:SetText("Trinket "..(slot-12)) end
    if not (info and info.id) then GameTooltip:AddLine("Empty.",0.7,0.7,0.7,true) end
    if none then GameTooltip:AddLine(self.db.useOnly and "No other trinkets with a Use effect in your bags." or "No other trinkets in your bags.",0.7,0.7,0.7,true) end
    if self.queued[slot] then
        GameTooltip:AddLine((self.queued[slot].name or "Your pick").." goes on when combat ends. Right-click to cancel.",GOLD[1],GOLD[2],GOLD[3],true)
    end
    GameTooltip:Show()
end

function M:EnterSlot(slot,owner)
    if not self.active or self.editing or self.previewing then return end
    local none=false
    if not self:InCombat() or self.db.queue then none=select(2,self:OpenMenu(slot))=="empty" end
    self:SlotTooltip(slot,owner,none)
end

function M:LeaveSlot()
    if GameTooltip then GameTooltip:Hide() end
end

-- The menu is a strip of the other trinkets' icons, nothing else: name, Use
-- line and cooldown are in each icon's tooltip and cooldown swipe.
function M:CreateMenu()
    if self.menu then return self.menu end
    local menu=CreateFrame("Frame","PlayTheGameToolsTrinketSwapMenu",UIParent)
    menu:Hide();menu:SetFrameStrata("DIALOG");menu:SetClampedToScreen(true);menu:EnableMouse(true)
    -- The Blizzard theme opens it on the tooltip backdrop; the other themes
    -- show bare shadowed icons, like the bar. The menu frame still takes the
    -- mouse between them, so moving from icon to icon keeps it open.
    local W=addon.ConfigWidgets
    menu.native=(Native() and W and type(W.BlizzardBackdrop)=="function" and W.BlizzardBackdrop(menu,"tooltip")) and true or false
    menu.buttons={}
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

function M:MenuButton(index)
    local menu=self.menu
    if menu.buttons[index] then return menu.buttons[index] end
    local b=CreateFrame("Button",nil,menu)
    b:SetSize(MENU_ICON,MENU_ICON)
    -- Clicks must land on the icon itself, never on the menu behind it.
    b:EnableMouse(true)
    b:RegisterForClicks("LeftButtonUp")
    b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetAllPoints();b.icon:SetTexCoord(0.07,0.93,0.07,0.93)
    b.edge=Edges(b);b.edge:SetColor({0,0,0},0.9)
    local ok,cd=pcall(CreateFrame,"Cooldown",nil,b,"CooldownFrameTemplate")
    if ok and type(cd)=="table" then
        cd:SetAllPoints(b.icon)
        if cd.SetHideCountdownNumbers then pcall(cd.SetHideCountdownNumbers,cd,true) end
        if cd.EnableMouse then cd:EnableMouse(false) end
        b.cooldown=cd
    end
    -- Gold edge above the swipe: this trinket waits to go on after combat.
    b.over=CreateFrame("Frame",nil,b);b.over:SetAllPoints();b.over:EnableMouse(false)
    if b.over.SetFrameLevel and b.GetFrameLevel then b.over:SetFrameLevel(b:GetFrameLevel()+3) end
    b.waiting=Edges(b.over);b.waiting:SetColor(GOLD);b.waiting:SetShown(false)
    Dress(b,MENU_ICON,Framed() and "frame" or "shadow")
    -- Framed, the action button's own highlight; otherwise the item button
    -- highlight (Blizzard_ItemButton/Shared/ItemButtonTemplate.xml).
    b.highlight=b:CreateTexture(nil,"HIGHLIGHT")
    if b.look=="frame" and HasAtlas(HOVER_ATLAS) and pcall(b.highlight.SetAtlas,b.highlight,HOVER_ATLAS,false) then
        b.highlight:SetPoint("TOPLEFT");b.highlight:SetSize(MENU_ICON*46/45,MENU_ICON)
    else
        b.highlight:SetAllPoints()
        b.highlight:SetTexture("Interface\\Buttons\\ButtonHilight-Square");b.highlight:SetBlendMode("ADD")
    end
    b:SetScript("OnClick",function(button)
        if not button.entry or not self.menuSlot then return end
        if self:Pick(self.menuSlot,button.entry) then
            if self:InCombat() then self:RefreshMenu() else self:CloseMenu() end
        end
    end)
    -- GameTooltip calls the owner's UpdateTooltip again while it stays open.
    b.UpdateTooltip=function(button) self:IconTooltip(button) end
    b:SetScript("OnEnter",function(button) self:IconTooltip(button) end)
    b:SetScript("OnLeave",function()
        if GameTooltip then GameTooltip:Hide() end
        if type(ResetCursor)=="function" then pcall(ResetCursor) end
    end)
    menu.buttons[index]=b
    return b
end

-- The bag item's own tooltip, as the character sheet's swap flyout shows it
-- (EquipmentFlyoutButton_UpdateTooltip in Blizzard_FrameXML/EquipmentFlyout.lua):
-- right of the icon on the left half of the screen, left of it on the right
-- half, with the comparison to what you wear.
function M:IconTooltip(b)
    if not self.db.tooltips or not GameTooltip or not b.entry then return end
    local e=b.entry
    local right=b:GetRight()
    local screen=type(GetScreenWidth)=="function" and GetScreenWidth() or UIParent:GetWidth()
    local anchor=(Number(right) and Number(screen) and right>=screen/2) and "ANCHOR_LEFT" or "ANCHOR_RIGHT"
    if GameTooltip.SetAnchorType then GameTooltip:SetOwner(b,"ANCHOR_NONE");GameTooltip:SetAnchorType(anchor)
    else GameTooltip:SetOwner(b,anchor) end
    if not pcall(GameTooltip.SetBagItem,GameTooltip,e.bag,e.index) then GameTooltip:SetText(e.name) end
    -- Only what Blizzard's tooltip can't know: a pick waiting for combat to end.
    for slot,q in pairs(self.queued) do
        if q.id==e.id then GameTooltip:AddLine("Goes in Trinket "..(slot-12).." when combat ends.",GOLD[1],GOLD[2],GOLD[3],true) end
    end
    GameTooltip:Show()
    if type(GameTooltip_ShowCompareItem)=="function" then pcall(GameTooltip_ShowCompareItem,GameTooltip) end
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

-- One icon per other trinket in the bags, in bag order. Up and down stack them
-- in a column over the slot, left and right in a row beside the bar; past
-- MENU_LINE icons they wrap into another column or row. Returns the count.
-- Bag and cooldown events refill an open menu often; icons that stay are never
-- hidden in between, since hiding the one under the mouse cancels its click.
function M:FillMenu()
    local menu,slot=self.menu,self.menuSlot
    if not menu or not slot then return 0 end
    local entries=self:BagTrinkets(self.db.useOnly)
    self.menuEntries=entries
    local n=#entries
    for i,b in ipairs(menu.buttons) do if i>n then b:Hide();b.entry=nil end end
    if n==0 then return 0 end
    local step=MENU_ICON+MENU_GAP
    local along=MENU_PAD*2+math.min(n,MENU_LINE)*step-MENU_GAP
    local across=MENU_PAD*2+math.ceil(n/MENU_LINE)*step-MENU_GAP
    local d=self.db.menuDirection
    if d=="up" or d=="down" then menu:SetSize(across,along) else menu:SetSize(along,across) end
    for i,e in ipairs(entries) do
        local b=self:MenuButton(i)
        b.entry=e
        SetIcon(b.icon,e.icon)
        if b.cooldown then
            if e.start then b.cooldown:SetCooldown(e.start,e.duration);b.cooldown:Show()
            elseif b.cooldown.Clear then b.cooldown:Clear() end
        end
        local waiting=false
        for _,q in pairs(self.queued) do if q.id==e.id then waiting=true end end
        b.waiting:SetShown(waiting)
        if not b:IsShown() then b:Show() end
    end
    return n
end

-- The first icon sits nearest the bar, in the direction the menu opened.
function M:ArrangeMenu()
    local menu,dir=self.menu,self.menuDirectionUsed
    local step=MENU_ICON+MENU_GAP
    local w,h=menu:GetWidth(),menu:GetHeight()
    local far=h-MENU_PAD-MENU_ICON
    for i,b in ipairs(menu.buttons) do
        if b.entry then
            local along,line=(i-1)%MENU_LINE,math.floor((i-1)/MENU_LINE)
            local x,y
            if dir=="up" then x,y=MENU_PAD+line*step,MENU_PAD+along*step
            elseif dir=="down" then x,y=MENU_PAD+line*step,far-along*step
            elseif dir=="left" then x,y=w-MENU_PAD-MENU_ICON-along*step,far-line*step
            else x,y=MENU_PAD+along*step,far-line*step end
            -- Re-anchored only when it moves, for the same reason.
            if b.x~=x or b.y~=y then b.x,b.y=x,y;b:ClearAllPoints();b:SetPoint("BOTTOMLEFT",menu,"BOTTOMLEFT",x,y) end
        end
    end
end

-- Returns false, "empty" when there is no other trinket to offer.
function M:OpenMenu(slot)
    if not self.active or not self.frame or not self.frame:IsShown() or not self.visible then return false end
    local menu=self:CreateMenu()
    self.menuSlot=slot
    if self:FillMenu()==0 then self:CloseMenu();return false,"empty" end
    if not self:PlaceMenu(menu,slot) then self:CloseMenu();return false end
    self:ArrangeMenu()
    menu.away=0
    menu:Show()
    self:Update()
    return true
end

function M:RefreshMenu()
    if self.menu and self.menu:IsShown() and self.menuSlot then
        if self:InCombat() and not self.db.queue then return self:CloseMenu() end
        if self:FillMenu()==0 then return self:CloseMenu() end
        if self:PlaceMenu(self.menu,self.menuSlot) then self:ArrangeMenu() end
    end
end

function M:CloseMenu()
    if self.menu and self.menu:IsShown() then self.menu:Hide() end
    self.menuSlot=nil
end
