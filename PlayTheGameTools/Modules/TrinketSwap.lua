local _,addon=...
if not addon.Edition or addon.Edition.name~="Forever" then return end

-- Your two trinkets on screen. A click uses whatever is worn in that slot
-- (secure button, works in combat); pointing at a slot opens a menu of the
-- trinkets in your carried bags, and picking one puts it in that slot. The
-- game doesn't change trinkets in combat, so a pick made then waits on the
-- slot and goes on when combat ends. Nothing is swapped without a pick.
-- Display, click layer and menu: Modules/TrinketSwapDisplay.lua.
local M={title="Trinket Swap",category="qualityOfLife",defaultEnabled=false,
    configDescription="Your two trinkets on screen. Click one to use it; point at it to swap in another from your bags.",
    searchAliases={"trinket","trinkets","swap trinkets","equip trinket","trinket menu"}}
addon.TrinketSwap=M
addon:RegisterModule("trinketSwap",M)

M.ID="trinketSwap"
M.SLOTS={13,14} -- INVSLOT_TRINKET1, INVSLOT_TRINKET2
M.SLOT_NAMES={[13]="Trinket0Slot",[14]="Trinket1Slot"} -- C_PaperDollInfo.GetInventorySlotInfo names
M.DIRECTIONS={"up","down","left","right"}
-- Item cooldowns this short are the global cooldown, not the trinket's own.
M.GCD=1.5
M.DEFAULTS={showTime=true,tooltips=true,hideOutOfCombat=false,menuDirection="up",useOnly=false,queue=true,x=-300,y=-200}
local BOOLEANS={"showTime","tooltips","hideOutOfCombat","useOnly","queue"}

local function Public(v) return not (issecretvalue and issecretvalue(v)) end
local function Number(v,low,high) return Public(v) and type(v)=="number" and v==v and v>=(low or -math.huge) and v<=(high or math.huge) end
local function Call(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c,d,e,f,g=pcall(fn,...)
    if ok then return a,b,c,d,e,f,g end
end
local function Field(t,k)
    if Public(t) and type(t)=="table" then
        local ok,v=pcall(function() return t[k] end)
        if ok then return v end
    end
end
local function Truthy(fn,...) local v=Call(fn,...);return Public(v) and v==true end
local function Text(v) return Public(v) and type(v)=="string" and v~="" and v or nil end
local function Icon(v) if Number(v,1) or Text(v) then return v end end
M.Public,M.Number,M.Call,M.Field=Public,Number,Call,Field

-- Pure defaults and validation; profile validation runs this on detached copies.
function M.Initialize(db)
    for k,v in pairs(M.DEFAULTS) do if db[k]==nil then db[k]=v end end
    for _,k in ipairs(BOOLEANS) do assert(type(db[k])=="boolean","Invalid Trinket Swap setting: "..k) end
    local direction=false
    for _,d in ipairs(M.DIRECTIONS) do if db.menuDirection==d then direction=true end end
    assert(direction,"Invalid Trinket Swap setting: menuDirection")
    assert(Number(db.x,-4000,4000) and Number(db.y,-4000,4000),"Invalid Trinket Swap position")
end

function M:InCombat() return Truthy(InCombatLockdown) or Truthy(UnitAffectingCombat,"player") end

function M:SetOption(key,value)
    if key=="menuDirection" then
        local ok=false
        for _,d in ipairs(self.DIRECTIONS) do if value==d then ok=true end end
        if not ok then return false end
    elseif self.DEFAULTS[key]==nil or type(value)~="boolean" or key=="x" or key=="y" then
        return false
    end
    self.db[key]=value
    if key=="queue" and not value then self.queued={} end
    if key=="hideOutOfCombat" then self:LayoutSecure() end
    self:Update()
    if self.RefreshMenu then self:RefreshMenu() end
    if addon.RefreshConfig then addon:RefreshConfig() end
    return true
end

-- Reading the game ------------------------------------------------------------

local function ItemIcon(id)
    local icon=Icon(Call(C_Item and C_Item.GetItemIconByID,id))
    if icon then return icon end
    local _,_,_,_,texture=Call(C_Item and C_Item.GetItemInfoInstant,id)
    return Icon(texture)
end

local function ItemName(id,fallback)
    local name=Text(Call(C_Item and C_Item.GetItemNameByID,id)) or Text(fallback)
    if not name then
        -- Item details can still be loading after login; ITEM_DATA_LOAD_RESULT reads again.
        Call(C_Item and C_Item.RequestLoadItemDataByID,id)
    end
    return name
end

-- The item's Use spell, or nil for a passive trinket.
local function UseSpell(id)
    local name,spell=Call(C_Item and C_Item.GetItemSpell,id)
    if Number(spell,1) then return spell,Text(name) end
    if Text(name) then return true,Text(name) end
end

local function UseLine(spell,name)
    local text=Number(spell,1) and Text(Call(C_Spell and C_Spell.GetSpellDescription,spell))
    if text then text=text:gsub("[\r\n]+"," ") end
    return text or name
end

-- start, duration of a cooldown worth showing (not the global cooldown), else nil.
local function Cooldown(start,duration,enable)
    if not Number(start,0) or not Number(duration,0) then return end
    if not (enable==1 or enable==true) or start<=0 or duration<=M.GCD then return end
    return start,duration
end

-- Item ID worn in a slot; false when empty; nil when the client won't say.
function M:Worn(slot)
    if type(GetInventoryItemID)~="function" then return nil end
    local ok,id=pcall(GetInventoryItemID,"player",slot)
    if not ok or not Public(id) then return nil end
    if id==nil then return false end
    return Number(id,1,2147483647) and id or nil
end

-- Everything the bar shows for one slot.
function M:ReadSlot(slot)
    local id=self:Worn(slot)
    local s={slot=slot,id=id or nil,empty=id==false,unknown=id==nil}
    if id then
        s.icon=Icon(Call(GetInventoryItemTexture,"player",slot)) or ItemIcon(id)
        s.name=ItemName(id,Call(GetInventoryItemLink,"player",slot))
        s.spell=UseSpell(id)
        s.start,s.duration=Cooldown(Call(GetInventoryItemCooldown,"player",slot))
    end
    return s
end

-- Empty slot art from the character sheet's own slot (fileID), cached.
function M:EmptyIcon(slot)
    self.emptyIcons=self.emptyIcons or {}
    if self.emptyIcons[slot]==nil then
        local _,texture=Call(C_PaperDollInfo and C_PaperDollInfo.GetInventorySlotInfo,self.SLOT_NAMES[slot])
        self.emptyIcons[slot]=Icon(texture) or false
    end
    return self.emptyIcons[slot] or nil
end

function M:BagCount()
    local c=Constants and Constants.InventoryConstants
    local bags=Field(c,"NumBagSlots")
    return Number(bags,0,8) and bags or nil
end

-- Trinkets in your carried bags (never the bank), one row per item, in bag
-- order. Worn trinkets are left out; so are passive ones with useOnly.
function M:BagTrinkets(useOnly)
    local list,seen={},{}
    local bags=self:BagCount()
    if not bags or not C_Container then return list end
    for slot=13,14 do local id=self:Worn(slot);if id then seen[id]=true end end
    for bag=0,bags do
        local slots=Call(C_Container.GetContainerNumSlots,bag)
        for index=1,Number(slots,0,200) and slots or 0 do
            local info=Call(C_Container.GetContainerItemInfo,bag,index)
            local id=Field(info,"itemID")
            if Number(id,1,2147483647) and not seen[id] then
                local _,_,_,equip=Call(C_Item and C_Item.GetItemInfoInstant,id)
                if Public(equip) and equip=="INVTYPE_TRINKET" then
                    seen[id]=true
                    local spell,spellName=UseSpell(id)
                    if spell or not useOnly then
                        local e={id=id,bag=bag,index=index,link=Text(Field(info,"hyperlink")),
                            name=ItemName(id,Field(info,"itemName")) or ("Item "..id),
                            icon=Icon(Field(info,"iconFileID")) or ItemIcon(id),
                            quality=Number(Field(info,"quality"),0,10) and Field(info,"quality") or nil,spell=spell}
                        e.use=spell and UseLine(spell,spellName) or nil
                        e.start,e.duration=Cooldown(Call(C_Container.GetContainerItemCooldown,bag,index))
                        list[#list+1]=e
                    end
                end
            end
        end
    end
    return list
end

function M.Remaining(start,duration,now)
    if not start or not duration then return 0 end
    return math.max(0,start+duration-(now or GetTime()))
end

-- 3:12 from a minute up, whole seconds below.
function M.Clock(seconds)
    if seconds>=60 then
        local s=math.floor(seconds)
        return string.format("%d:%02d",math.floor(s/60),s%60)
    end
    return tostring(math.ceil(seconds))
end

-- Swapping -------------------------------------------------------------------

-- The bag slot holding this item now: the given one if it still does, else the
-- first one found in your carried bags. nil when it is in none.
function M:FindInBags(id,bag,index)
    if not C_Container then return end
    if bag and index and Field(Call(C_Container.GetContainerItemInfo,bag,index),"itemID")==id then return bag,index end
    local bags=self:BagCount()
    if not bags then return end
    for b=0,bags do
        local slots=Call(C_Container.GetContainerNumSlots,b)
        for i=1,Number(slots,0,200) and slots or 0 do
            if Field(Call(C_Container.GetContainerItemInfo,b,i),"itemID")==id then return b,i end
        end
    end
end

-- As the character sheet's swap flyout does it (EquipmentManager_EquipContainerItem,
-- Blizzard_FrameXML/Mainline/EquipmentManager.lua): pick the bag item up and
-- put it on the slot, so the client plays that item's own pick-up and put-down
-- sounds. nil when this way can't start (no such calls, or the item didn't
-- come up on the cursor); then EquipItemByName, which is silent, does it.
local function EquipFromBag(bag,index,slot)
    local pickup=C_Container and C_Container.PickupContainerItem
    if type(pickup)~="function" or type(PickupInventoryItem)~="function"
        or type(ClearCursor)~="function" or type(CursorHasItem)~="function" then return nil end
    Call(ClearCursor)
    if not pcall(pickup,bag,index) or not Truthy(CursorHasItem) then Call(ClearCursor);return nil end
    local fits=Call(C_PaperDollInfo and C_PaperDollInfo.CursorCanGoInSlot,slot)
    if Public(fits) and fits==false then Call(ClearCursor);return false,"it can't go in that slot" end
    if Truthy(IsInventoryItemLocked,slot) then Call(ClearCursor);return false,"that slot is busy, try again in a moment" end
    local ok,err=pcall(PickupInventoryItem,slot)
    if ok then return true end
    Call(ClearCursor)
    return false,Text(err) or "unknown error"
end

-- Returns false and the reason when the swap fails at once.
local function Equip(item,slot,bag,index)
    if bag and index then
        local done,why=EquipFromBag(bag,index,slot)
        if done~=nil then return done,why end
    end
    local equip=(C_Item and C_Item.EquipItemByName) or EquipItemByName
    if type(equip)~="function" then return false,"this client has no EquipItemByName" end
    local ok,err=pcall(equip,item,slot)
    if ok then return true end
    return false,Text(err) or "unknown error"
end

-- A pick from the menu: on now out of combat; in combat it waits for combat to end.
function M:Pick(slot,entry)
    if not self.active or (slot~=13 and slot~=14) or not entry or not Number(entry.id,1) then return false end
    if self:InCombat() then
        if not self.db.queue then return false end
        local other=slot==13 and 14 or 13
        if self.queued[other] and self.queued[other].id==entry.id then self.queued[other]=nil end
        self.queued[slot]={id=entry.id,link=entry.link,name=entry.name,icon=entry.icon}
        self:Update()
        return true
    end
    self.queued[slot]=nil
    local ok,err=Equip(entry.link or entry.id,slot,self:FindInBags(entry.id,entry.bag,entry.index))
    -- Said in chat, so a refused swap is never silent.
    if not ok and addon.PrintAction then
        addon:PrintAction(("Trinket Swap could not put %s in Trinket %d: %s"):format(entry.name or "that trinket",slot-12,err:sub(1,120)),"trinketSwapEquip")
    end
    self:Update()
    return ok
end

function M:CancelQueued(slot)
    if not self.queued[slot] then return false end
    self.queued[slot]=nil
    self:Update()
    if self.RefreshMenu then self:RefreshMenu() end
    return true
end

-- Combat over: put on what was picked, Trinket 1 first. The second waits half a
-- second so the first swap's items are no longer locked.
function M:ApplyQueued()
    if self:InCombat() then return end
    local function Apply(slot)
        local q=self.queued[slot]
        self.queued[slot]=nil
        if not q or not self.active or self:InCombat() then return end
        if self:Worn(slot)==q.id then return end
        if not Number(Call(C_Item and C_Item.GetItemCount,q.id),1) then return end -- no longer in your bags
        Equip(q.link or q.id,slot,self:FindInBags(q.id))
    end
    local first,second=self.queued[13],self.queued[14]
    if first then Apply(13) end
    if second then
        if first and C_Timer and C_Timer.After then C_Timer.After(0.5,function() Apply(14);self:Update() end)
        else Apply(14) end
    end
    self:Update()
end

-- Lifecycle --------------------------------------------------------------------

local EVENTS={"PLAYER_ENTERING_WORLD","PLAYER_EQUIPMENT_CHANGED","BAG_UPDATE_COOLDOWN","BAG_UPDATE_DELAYED",
    "PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","ITEM_DATA_LOAD_RESULT","DISPLAY_SIZE_CHANGED"}

function M:OnInitialize()
    self.Initialize(self.db)
    self.queued={}
end

function M:OnEvent(event)
    if event=="PLAYER_REGEN_DISABLED" then
        if not self.db.queue then self:CloseMenu() end
        self:Update()
        return
    end
    if event=="PLAYER_REGEN_ENABLED" then
        self:ApplyQueued()
        self:LayoutSecure()
        self:Update()
        self:RefreshMenu()
        return
    end
    -- Equipment decides each button's binding (an empty slot has nothing to
    -- use); a new screen size moves the slots under the buttons.
    if event=="PLAYER_EQUIPMENT_CHANGED" or event=="PLAYER_ENTERING_WORLD" or event=="DISPLAY_SIZE_CHANGED" then self:LayoutSecure() end
    self:Update()
    self:RefreshMenu()
end

function M:OnEnable()
    if self.active then return end
    self.active=true
    self.queued={}
    self:CreateFrame()
    self.events=self.events or CreateFrame("Frame")
    self.events:SetScript("OnEvent",function(_,event,...) self:OnEvent(event,...) end)
    -- Tolerate events the Forever client may not define.
    for _,event in ipairs(EVENTS) do pcall(self.events.RegisterEvent,self.events,event) end
    self:CreateSecure()
    self:RegisterPosition()
    self:Update()
    self:LayoutSecure()
end

function M:OnDisable()
    self.active,self.editing,self.previewing=false,false,false
    self.queued={}
    if self.events then self.events:UnregisterAllEvents() end
    self:CloseMenu()
    local element=addon.PositionManager.elements[self.ID]
    if element then element.editMode=false;addon.PositionManager:StopDragging(self.ID) end
    self:Update()
    self:LayoutSecure()
end

function M:SetEditMode(enabled)
    self.editing=enabled and self.active or false
    local element=addon.PositionManager.elements[self.ID]
    if element then element.editMode=self.active==true end
    if self.editing then self:CloseMenu() end
    self:Update()
    self:LayoutSecure()
end
function M:SetPreviewMode(enabled) self.previewing=enabled and self.active or false;self:Update();self:LayoutSecure() end
