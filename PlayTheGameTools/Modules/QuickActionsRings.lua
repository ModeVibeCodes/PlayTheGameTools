local _,addon=...
if not addon.QuickActions then return end
local Q=addon.QuickActions
-- What the keyring holds. rings.main lists the main ring's slots; a slot is a
-- built-in action, a sub-ring (main ring only: one level deep), or a custom
-- spell, item, toy, macro or mount, or another addon's button. rings.professions
-- fills itself with the learned professions. Players add up to 8 rings of their
-- own (ring1..ring8).
-- Custom actions use Forever's InsecureActionButtonTemplate (spell, item,
-- toy, macro types; a mount casts its spell): unprotected, so sub-rings may
-- open and move any time, while clicks do nothing in combat.
-- Addon buttons click another addon's launcher: a LibDataBroker launcher (what
-- most minimap buttons are built from) or an entry in Blizzard's Addon
-- Compartment (the minimap's addon list). Outside combat only.
Q.BUILTINS={"classTraining","dungeonLoot","recruitment","cooldownProfits"}
Q.MAX_SLOTS=12
Q.MAX_RINGS=8
local QUESTION="Interface\\Icons\\INV_Misc_QuestionMark"
local RING_ICON="Interface\\Icons\\INV_Misc_Bag_10"
local PROFESSION="profession:"

local function Public(v) return not (issecretvalue and issecretvalue(v)) end
local function PosInt(v) return Public(v) and type(v)=="number" and v>0 and v<2^31 and v==math.floor(v) end
local function ValidKey(v) return type(v)=="string" and v~="" and #v<=64 end
local function Call(fn,...)
    if type(fn)~="function" then return nil end
    local results={pcall(fn,...)}
    if not results[1] then return nil end
    for i=2,#results do if not Public(results[i]) then return nil end end
    return unpack(results,2)
end
-- Slot lists vary in shape; Q.InitializeRings validates them, so profile
-- validation compares only their type against the default profile.
-- (Core/ProfileValidation.lua loads after the modules.)
local function MarkFreeForm()
    local free=addon.ProfileValidation and addon.ProfileValidation.freeForm
    if free then
        free["profile.modules.quickActions.rings"]=true
        free["profile.modules.quickActions.knownActions"]=true
    end
end
local function CustomRing(key) return type(key)=="string" and key:match("^ring%d+$")~=nil end
local function IndexOf(list,value) for i,v in ipairs(list) do if v==value then return i end end end

---------------------------------------------------------------------------
-- Saved data
---------------------------------------------------------------------------
local function ValidateSlot(rings,slot,ringKey)
    assert(type(slot)=="table","Invalid Quick Action Keyring slot.")
    local kind=slot.kind
    if kind=="action" then assert(ValidKey(slot.key),"Invalid Quick Action Keyring action slot.")
    elseif kind=="ring" then
        assert(ringKey=="main" and type(slot.ring)=="string" and slot.ring~="main" and type(rings[slot.ring])=="table","Invalid Quick Action Keyring sub-ring slot.")
    elseif kind=="spell" or kind=="item" or kind=="toy" then assert(PosInt(slot.id),"Invalid Quick Action Keyring "..kind.." slot.")
    elseif kind=="macro" then assert(type(slot.name)=="string" and #slot.name>0 and #slot.name<=64,"Invalid Quick Action Keyring macro slot.")
    elseif kind=="mount" then assert(PosInt(slot.id) and PosInt(slot.spell),"Invalid Quick Action Keyring mount slot.")
    elseif kind=="addon" then
        assert((slot.source=="ldb" or slot.source=="menu") and type(slot.name)=="string" and #slot.name>0 and #slot.name<=64,"Invalid Quick Action Keyring addon slot.")
    else error("Invalid Quick Action Keyring slot kind.") end
end
Q.ValidateSlot=ValidateSlot

-- Adopts the revision 1 order and hidden lists once (both stay in the
-- profile), then validates. Built-ins added later join the main ring once.
function Q.InitializeRings(db)
    MarkFreeForm()
    if db.rings==nil then
        local keys={}
        for _,key in ipairs(Q.BUILTINS) do if not db.hidden[key] then keys[#keys+1]=key end end
        local function Rank(key) return IndexOf(db.order,key) or 1000+IndexOf(Q.BUILTINS,key) end
        table.sort(keys,function(a,b) return Rank(a)<Rank(b) end)
        local slots={}
        for _,key in ipairs(keys) do slots[#slots+1]={kind="action",key=key} end
        slots[#slots+1]={kind="ring",ring="professions"}
        local hidden={}
        for key in pairs(db.hidden) do if key:sub(1,#PROFESSION)==PROFESSION then hidden[key]=true end end
        db.rings={main={slots=slots},professions={title="Professions",auto="professions",hidden=hidden}}
    end
    if db.knownActions==nil then
        db.knownActions={}
        for _,key in ipairs(Q.BUILTINS) do db.knownActions[key]=true end
    end
    assert(type(db.knownActions)=="table","Invalid Quick Action Keyring known actions.")
    for key,value in pairs(db.knownActions) do assert(ValidKey(key) and value==true,"Invalid Quick Action Keyring known action.") end
    local rings=db.rings
    assert(type(rings)=="table" and type(rings.main)=="table" and type(rings.main.slots)=="table","Invalid Quick Action Keyring main ring.")
    for _,key in ipairs(Q.BUILTINS) do
        if not db.knownActions[key] then
            if #rings.main.slots<Q.MAX_SLOTS then table.insert(rings.main.slots,{kind="action",key=key}) end
            db.knownActions[key]=true
        end
    end
    local custom=0
    for key,ring in pairs(rings) do
        assert(key=="main" or key=="professions" or CustomRing(key),"Invalid Quick Action Keyring ring name.")
        assert(type(ring)=="table","Invalid Quick Action Keyring ring.")
        if key~="main" then assert(type(ring.title)=="string" and #ring.title>0 and #ring.title<=32,"Invalid Quick Action Keyring ring title.") end
        if key=="professions" then
            assert(ring.auto=="professions" and ring.slots==nil,"Invalid Quick Action Keyring professions ring.")
            if ring.hidden==nil then ring.hidden={} end
            assert(type(ring.hidden)=="table","Invalid Quick Action Keyring hidden professions.")
            for k,v in pairs(ring.hidden) do assert(ValidKey(k) and v==true,"Invalid Quick Action Keyring hidden profession.") end
        else
            assert(ring.auto==nil and type(ring.slots)=="table" and #ring.slots<=Q.MAX_SLOTS,"Invalid Quick Action Keyring ring slots.")
            for k in pairs(ring.slots) do assert(type(k)=="number","Invalid Quick Action Keyring ring slots.") end
            for _,slot in ipairs(ring.slots) do ValidateSlot(rings,slot,key) end
        end
        if CustomRing(key) then custom=custom+1 end
    end
    assert(custom<=Q.MAX_RINGS,"Too many Quick Action Keyring rings.")
end

---------------------------------------------------------------------------
-- What a slot shows
---------------------------------------------------------------------------
function Q:ActionByKey(key)
    for _,action in pairs(self.actions) do if action.key==key then return action end end
end
local function Known(key)
    for _,known in ipairs(Q.KNOWN) do if known.key==key then return known end end
end

---------------------------------------------------------------------------
-- Other addons' buttons
---------------------------------------------------------------------------
-- Text without colour codes or inline icons.
local function Plain(text)
    if type(text)~="string" or not Public(text) then return nil end
    text=text:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|cn[^:]*:",""):gsub("|r",""):gsub("|T.-|t",""):gsub("|A.-|a","")
    text=text:match("^%s*(.-)%s*$")
    return text~="" and text or nil
end
-- LibDataBroker-1.1 when another addon loaded it (this addon embeds none).
local function Broker()
    local stub=_G.LibStub
    if type(stub)~="table" or type(stub.GetLibrary)~="function" then return nil end
    local ok,lib=pcall(stub.GetLibrary,stub,"LibDataBroker-1.1",true)
    if ok and type(lib)=="table" and type(lib.DataObjectIterator)=="function" and type(lib.GetDataObjectByName)=="function" then return lib end
end
local function BrokerTitle(name,obj)
    return Plain(obj.label) or (obj.type=="launcher" and Plain(obj.text)) or name
end
local function Clickable(obj)
    return type(obj)=="table" and type(obj.OnClick)=="function" and (obj.type=="launcher" or obj.type=="data source")
end
-- Blizzard's Addon Compartment entries: {text, icon, func, ...}.
local function CompartmentEntries()
    local frame=_G.AddonCompartmentFrame
    local list=type(frame)=="table" and frame.registeredAddons
    return type(list)=="table" and list or {}
end
-- Addon art: a file, a file ID or an atlas (Addon Compartment IconAtlas).
-- Returns texture and crop (nil: the usual icon crop).
local function AddonArt(icon,coords)
    if not PosInt(icon) and (type(icon)~="string" or icon=="" or not Public(icon)) then return QUESTION end
    if type(icon)=="string" and not icon:find("[\\/]") and C_Texture then
        local info=Call(C_Texture.GetAtlasInfo,icon)
        local file=type(info)=="table" and (info.file or info.filename)
        if file then
            local l,r,t,b=info.leftTexCoord,info.rightTexCoord,info.topTexCoord,info.bottomTexCoord
            if type(l)=="number" and type(r)=="number" and type(t)=="number" and type(b)=="number" then return file,{l,r,t,b} end
            return file
        end
    end
    if type(coords)=="table" and type(coords[1])=="number" and type(coords[2])=="number" and type(coords[3])=="number" and type(coords[4])=="number" then
        return icon,{coords[1],coords[2],coords[3],coords[4]}
    end
    return icon
end

-- Every addon button on offer: {slot, title, icon, coords}, LibDataBroker
-- launchers first; a compartment entry with the same name is the same addon.
function Q:AddonButtons()
    local out,taken={},{}
    local lib=Broker()
    if lib then
        local ok,iter,state,init=pcall(lib.DataObjectIterator,lib)
        if ok and type(iter)=="function" then
            for name,obj in iter,state,init do
                if type(name)=="string" and #name>0 and #name<=64 and Clickable(obj) then
                    local title=BrokerTitle(name,obj)
                    out[#out+1]={slot={kind="addon",source="ldb",name=name},title=title,icon=obj.icon,coords=obj.iconCoords}
                    taken[name:lower()]=true;taken[title:lower()]=true
                    local text=Plain(obj.text);if text then taken[text:lower()]=true end
                end
            end
        end
    end
    for _,data in ipairs(CompartmentEntries()) do
        local title=type(data)=="table" and type(data.func)=="function" and Plain(data.text)
        if title and #title<=64 and not taken[title:lower()] then
            taken[title:lower()]=true
            out[#out+1]={slot={kind="addon",source="menu",name=title},title=title,icon=data.icon}
        end
    end
    return out
end

-- The addon button a slot names right now: title, icon, coords, click(frame, mouseButton).
function Q:FindAddonButton(slot)
    if slot.source=="ldb" then
        local lib=Broker()
        local ok,obj=false,nil
        if lib then ok,obj=pcall(lib.GetDataObjectByName,lib,slot.name) end
        if not ok or not Clickable(obj) then return nil end
        return {title=BrokerTitle(slot.name,obj),icon=obj.icon,coords=obj.iconCoords,click=function(frame,button) obj.OnClick(frame,button) end}
    end
    for _,data in ipairs(CompartmentEntries()) do
        if type(data)=="table" and type(data.func)=="function" and Plain(data.text)==slot.name then
            -- Blizzard's own menu calls func(data, menuInputData, menu).
            return {title=slot.name,icon=data.icon,click=function(_,button) data.func(data,{buttonName=button}) end}
        end
    end
end

-- Left-click opens the addon as its own minimap button would; right-click
-- passes through too (often its settings). Its errors reach the error frame
-- (BugSack) without breaking the keyring.
function Q:ClickAddon(b,slot,button)
    if self:Blocked(b) then return false end
    local target=self:FindAddonButton(slot)
    if not target then return false end
    button=button=="RightButton" and "RightButton" or "LeftButton"
    local ok,err=pcall(target.click,b,button)
    if not ok and type(geterrorhandler)=="function" then pcall(geterrorhandler(),err) end
    if button=="LeftButton" then self:Used() end
    return ok
end

-- title, texture, available, reason (and count for rings) for the editor and buttons.
function Q:SlotInfo(slot)
    local kind=slot.kind
    if kind=="action" then
        local action=self:ActionByKey(slot.key)
        if action then
            return {title=action.button.spec.title,texture=action.button.icon:GetTexture(),available=action.available,
                reason=not action.available and "Unavailable right now." or nil}
        end
        local known=Known(slot.key)
        local module=known and addon.modules[known.module]
        local title=known and known.title or slot.key
        return {title=title,available=false,reason=module and not module.enabled and ("Turn on "..module.title.." to use it.") or "Unavailable right now."}
    elseif kind=="ring" then
        local ring=self.db.rings[slot.ring]
        local children=self:Resolve(slot.ring)
        local texture=ring.icon or (children[1] and children[1].button.icon:GetTexture()) or RING_ICON
        return {title=ring.title,texture=texture,available=#children>0,count=#children,ring=true,
            reason=#children==0 and (ring.auto and "Turn on Profession & Food Bars to fill it." or "Empty keyring.") or nil}
    elseif kind=="spell" then
        local name=C_Spell and Call(C_Spell.GetSpellName,slot.id)
        return {title=name or ("Spell "..slot.id),texture=C_Spell and Call(C_Spell.GetSpellTexture,slot.id) or QUESTION,available=true,kind="Spell"}
    elseif kind=="item" then
        local name=C_Item and (Call(C_Item.GetItemNameByID,slot.id) or Call(C_Item.GetItemInfo,slot.id))
        return {title=name or ("Item "..slot.id),texture=C_Item and Call(C_Item.GetItemIconByID,slot.id) or QUESTION,available=true,kind="Item"}
    elseif kind=="toy" then
        local _,name,icon
        if C_ToyBox then _,name,icon=Call(C_ToyBox.GetToyInfo,slot.id) end
        return {title=name or ("Toy "..slot.id),texture=icon or QUESTION,available=true,kind="Toy"}
    elseif kind=="macro" then
        local name,icon=Call(GetMacroInfo,slot.name)
        return {title=name or slot.name,texture=icon or QUESTION,available=name~=nil,kind="Macro",
            reason=name==nil and "Macro not found." or nil}
    elseif kind=="mount" then
        local name,_,icon
        if C_MountJournal then name,_,icon=Call(C_MountJournal.GetMountInfoByID,slot.id) end
        return {title=name or ("Mount "..slot.id),texture=icon or QUESTION,available=true,kind="Mount"}
    elseif kind=="addon" then
        local target=self:FindAddonButton(slot)
        if not target then return {title=slot.name,texture=QUESTION,available=false,kind="Addon",reason="Addon not loaded."} end
        local texture,crop=AddonArt(target.icon,target.coords)
        return {title=target.title,texture=texture,crop=crop,available=true,kind="Addon"}
    end
    return {title="?",available=false}
end

---------------------------------------------------------------------------
-- Buttons for sub-rings and custom actions
---------------------------------------------------------------------------
Q.ringEntries,Q.customEntries=Q.ringEntries or {},Q.customEntries or {}
local customCount=0

function Q:RingEntry(key)
    local entry=self.ringEntries[key]
    if entry then return entry end
    if not Q.OutsideCombat() or not self.ring then return nil end
    local spec={title="",texture=RING_ICON,combat=true,hint=function()
        local open=self.db.subRingOpen=="hover" and self.db.subRingStyle=="fan" and "Hover or click" or "Click"
        return open.." to open this keyring."
    end}
    local b=Q.CreateRoundButton(self.ring,spec,"PlayTheGameToolsQuickRing_"..key)
    b.count=b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    b.count:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",2,-2)
    b:SetScript("OnClick",function() self:ToggleSub(key) end)
    b:HookScript("OnEnter",function() self:RingHover(key,true) end)
    b:HookScript("OnLeave",function() self:RingHover(key,false) end)
    b:Hide()
    entry={key="ring:"..key,ring=key,button=b,opacity=1,isRing=true}
    self.ringEntries[key]=entry
    self:StyleButton(b)
    return entry
end

local function CustomId(slot)
    if slot.kind=="addon" then return "addon:"..slot.source..":"..slot.name end
    return slot.kind..":"..tostring(slot.id or slot.name)
end

-- Secure attributes for a custom slot; out of combat only.
function Q:ArmCustom(b,slot)
    if not Q.OutsideCombat() then return false end
    local kind=slot.kind
    b:SetAttribute("type",nil);b:SetAttribute("spell",nil);b:SetAttribute("item",nil);b:SetAttribute("toy",nil);b:SetAttribute("macro",nil)
    if kind=="spell" then b:SetAttribute("type","spell");b:SetAttribute("spell",slot.id)
    elseif kind=="mount" then b:SetAttribute("type","spell");b:SetAttribute("spell",slot.spell)
    elseif kind=="item" then b:SetAttribute("type","item");b:SetAttribute("item","item:"..slot.id)
    elseif kind=="toy" then b:SetAttribute("type","toy");b:SetAttribute("toy",slot.id)
    elseif kind=="macro" then b:SetAttribute("type","macro");b:SetAttribute("macro",slot.name) end
    return true
end

function Q:CustomEntry(slot)
    local id=CustomId(slot)
    local entry=self.customEntries[id]
    if entry then return entry end
    if not Q.OutsideCombat() or not self.ring then return nil end
    local info=self:SlotInfo(slot)
    customCount=customCount+1
    if slot.kind=="addon" then
        local spec={title=info.title,texture=info.texture,texCoord=info.crop,hint="Addon button · left-click opens it; right-click works as on its minimap button."}
        local b=Q.CreateRoundButton(self.ring,spec,"PlayTheGameToolsQuickCustom"..customCount)
        b:RegisterForClicks("LeftButtonUp","RightButtonUp")
        b:SetScript("OnClick",function(_,button) self:ClickAddon(b,slot,button) end)
        b:Hide()
        entry={key=id,slot=slot,button=b,opacity=1,custom=true}
        self.customEntries[id]=entry
        self:StyleButton(b)
        return entry
    end
    local spec={secure=true,title=info.title,texture=info.texture,hint=function()
        local current=self:SlotInfo(slot);return (current.kind or "Custom").." · click to use."
    end}
    local b=Q.CreateRoundButton(self.ring,spec,"PlayTheGameToolsQuickCustom"..customCount)
    if b:IsProtected()~=false or type(b:GetScript("OnClick"))~="function" then b:Hide();return nil end
    b:SetAttribute("useOnKeyDown",false)
    b:SetScript("PostClick",function() self:Used() end)
    self:ArmCustom(b,slot)
    b:Hide()
    entry={key=id,slot=slot,button=b,opacity=1,custom=true}
    self.customEntries[id]=entry
    self:StyleButton(b)
    return entry
end

-- Refreshes a custom button's name and icon (item names load late).
function Q:RefreshCustom(entry)
    local info=self:SlotInfo(entry.slot)
    entry.button.spec.title=info.title
    if info.texture then entry.button.icon:SetTexture(info.texture);entry.button.spec.texture=info.texture end
    if entry.slot.kind=="addon" and entry.button.crop~=info.crop then entry.button.crop=info.crop;self:StyleButton(entry.button) end
end

function Q:AllButtons()
    local list={}
    for _,action in pairs(self.actions) do list[#list+1]=action.button end
    for _,entry in pairs(self.ringEntries) do list[#list+1]=entry.button end
    for _,entry in pairs(self.customEntries) do list[#list+1]=entry.button end
    return list
end

---------------------------------------------------------------------------
-- Resolving a ring to its visible entries
---------------------------------------------------------------------------
-- Action keys placed explicitly anywhere (so the professions ring skips them).
function Q:PlacedKeys()
    local placed={}
    for _,ring in pairs(self.db.rings) do
        for _,slot in ipairs(ring.slots or {}) do
            if slot.kind=="action" then placed[slot.key]=true elseif slot.kind=="ring" then placed["ring:"..slot.ring]=true end
        end
    end
    return placed
end

function Q:Resolve(key)
    local out={}
    local rings=self.db and self.db.rings
    local ring=rings and rings[key]
    if not ring then return out end
    local placed=self.placed or self:PlacedKeys()
    if ring.auto=="professions" then
        for _,action in pairs(self.actions) do
            if action.available and action.key:sub(1,#PROFESSION)==PROFESSION and not placed[action.key] and not ring.hidden[action.key] then out[#out+1]=action end
        end
        table.sort(out,function(a,b) return (a.order or 0)<(b.order or 0) end)
        return out
    end
    local seen={}
    for _,slot in ipairs(ring.slots) do
        local entry
        if slot.kind=="action" then
            local action=self:ActionByKey(slot.key)
            if action and action.available then entry=action end
        elseif slot.kind=="ring" then
            if key=="main" and rings[slot.ring] and #self:Resolve(slot.ring)>0 then entry=self:RingEntry(slot.ring) end
        elseif slot.kind~="addon" or self:FindAddonButton(slot) then
            -- An addon that is not loaded stays off the ring (the editor says why).
            entry=self:CustomEntry(slot)
            if entry then self:RefreshCustom(entry) end
        end
        if entry and not seen[entry] then seen[entry]=true;out[#out+1]=entry end
    end
    return out
end

-- Ring buttons show their keyring's icon (or its first slot's) and a count.
function Q:UpdateRingEntries()
    for key,entry in pairs(self.ringEntries) do
        local ring=self.db.rings[key]
        if ring then
            local children=self:Resolve(key)
            local b=entry.button
            b.spec.title=ring.title
            local texture=ring.icon or (children[1] and children[1].button.icon:GetTexture()) or RING_ICON
            b.icon:SetTexture(texture);b.spec.texture=texture
            b.count:SetText(#children>0 and tostring(#children) or "")
        end
    end
end

---------------------------------------------------------------------------
-- Sub-rings
---------------------------------------------------------------------------
local function EaseOut(t) return 1-(1-t)^3 end

function Q:ToggleSub(key)
    if not self.open then return false end
    if self.sub and self.sub.key==key then self:CloseSub();return true end
    return self:OpenSub(key,self.byKey)
end

-- Fan out: the sub-ring blooms outward from its slot, the main ring stays.
-- Replace: the sub-ring takes the main ring's place; the launcher goes back.
function Q:OpenSub(key,byKey)
    if not self.open or not self.db.rings[key] then return false end
    local entries=self:Resolve(key)
    if #entries==0 then return false end
    self:CloseSub(true)
    if self.db.subRingStyle=="replace" then
        self.replaced=key
        self:Sync()
        self:Restart()
        return true
    end
    local parent=self.ringEntries[key]
    local index=parent and IndexOf(self.visible,parent)
    local slot=index and self.slots and self.slots[index]
    if not slot then return false end
    local db,b=self.db,self.launcher
    local I=Q.Snap(db.iconSize,b,1)
    local px,py=slot.r*math.cos(slot.a),slot.r*math.sin(slot.a)
    local rc=Q.Snap(I+db.spacing*.55+8,b,1)
    local m=#entries
    local step=2*math.asin(math.min(1,(I+12)/(2*rc)))
    local span=math.min(math.pi*.95,step*(m-1))
    -- A full fan pushes outward rather than squeezing its icons together.
    if m>1 and step*(m-1)>span then rc=Q.Snap((I+12)/(2*math.sin(span/(m-1)/2)),b,1) end
    local outward=self.layout.drawer and (px<0 and math.pi or 0) or slot.a
    local angles={}
    for k=1,m do angles[k]=m>1 and outward+span/2-(k-1)*span/(m-1) or outward end
    self.sub={key=key,entries=entries,angles=angles,px=px,py=py,rc=rc,byKey=byKey==true,elapsed=0}
    for _,entry in ipairs(entries) do entry.button:Show() end
    Q.DrawConnector(self.subPool,{cx=px,cy=py,r=rc,full=false,from=outward+span/2,to=outward-span/2,angles=angles,
        icon=I,hub=I/2+3,style=db.ringLine,color=db.connectorColor,unit=Q.PixelUnit(b)})
    if db.subRingOpenAnim=="off" then self:PlaceSub(1)
    else
        self:PlaceSub(0)
        self.subHolder:SetScript("OnUpdate",function(_,dt) self:StepSub(dt) end)
    end
    self:ApplyNumbers()
    return true
end

function Q:PlaceSub(progress)
    local sub=self.sub;if not sub then return end
    local db=self.db
    local duration=math.max(.08,db.duration/1000*.75)
    local stagger=math.min(db.stagger,30)/1000
    for k,entry in ipairs(sub.entries) do
        local t=progress>=1 and 1 or math.max(0,math.min(1,(sub.elapsed-(k-1)*stagger)/duration))
        local e=EaseOut(t)
        -- Fan Out grows from the slot; Fade In appears in place.
        local r=db.subRingOpenAnim=="fade" and sub.rc or sub.rc*(.35+.65*e)
        local a=sub.angles[k]
        local button=entry.button
        button:ClearAllPoints()
        button:SetPoint("CENTER",self.ring,"CENTER",Q.Snap(sub.px+r*math.cos(a),button),Q.Snap(sub.py+r*math.sin(a),button))
        button:SetAlpha(e*(entry.opacity or 1)*(button.dim or 1))
        if t>=1 then self:Align(button) end
    end
end

function Q:StepSub(dt)
    local sub=self.sub
    if not sub then self.subHolder:SetScript("OnUpdate",nil);return end
    sub.elapsed=sub.elapsed+(type(dt)=="number" and dt or 0)
    self:PlaceSub(0)
    local db=self.db
    if sub.elapsed>=math.max(.08,db.duration/1000*.75)+(#sub.entries-1)*math.min(db.stagger,30)/1000 then
        self.subHolder:SetScript("OnUpdate",nil);self:PlaceSub(1)
    end
end

-- instant: the ring closing, a new sub-ring or a rebuild. Otherwise the
-- Sub-Keyring Close choice plays: collapse back into the slot that opened it,
-- or fade out in place.
function Q:CloseSub(instant)
    local sub=self.sub
    if not sub then
        if instant then self:FinishSubClose() end
        return
    end
    self.sub=nil
    if self.subHolder then self.subHolder:SetScript("OnUpdate",nil) end
    if self.subPool then Q.ClearConnector(self.subPool) end
    for _,entry in ipairs(sub.entries) do self:SetNumber(entry.button,nil) end
    local style=self.db and self.db.subRingCloseAnim
    if instant or style=="off" or not self.open then
        for _,entry in ipairs(sub.entries) do entry.button:Hide() end
        self:FinishSubClose()
    else
        self:FinishSubClose()
        sub.elapsed=0;sub.closeStyle=style
        self.closingSub=sub
        self.subHolder:SetScript("OnUpdate",function(_,dt) self:StepSubClose(dt) end)
    end
    if self.open then self:ApplyNumbers() end
end

function Q:StepSubClose(dt)
    local sub=self.closingSub
    if not sub then self.subHolder:SetScript("OnUpdate",nil);return end
    sub.elapsed=sub.elapsed+(type(dt)=="number" and dt or 0)
    local duration=math.max(.06,self.db.duration/1000*.5)
    local t=math.min(1,sub.elapsed/duration)
    local k=1-t*t*t
    for i,entry in ipairs(sub.entries) do
        local button=entry.button
        local r=sub.closeStyle=="collapse" and sub.rc*k or sub.rc
        local a=sub.angles[i]
        button:ClearAllPoints()
        button:SetPoint("CENTER",self.ring,"CENTER",Q.Snap(sub.px+r*math.cos(a),button),Q.Snap(sub.py+r*math.sin(a),button))
        button:SetAlpha(k*(entry.opacity or 1)*(button.dim or 1))
    end
    if t>=1 then self:FinishSubClose() end
end

-- Ends a closing animation: hides its icons and restores their alpha.
function Q:FinishSubClose()
    local sub=self.closingSub
    if not sub then return end
    self.closingSub=nil
    if self.subHolder then self.subHolder:SetScript("OnUpdate",nil) end
    local current={}
    for _,entry in ipairs(self.visible or {}) do current[entry]=true end
    for _,entry in ipairs(sub.entries) do
        if not current[entry] then entry.button:Hide() end
        entry.button:SetAlpha((entry.opacity or 1)*(entry.button.dim or 1))
    end
end

-- Replace style: the launcher (or Escape) goes back to the main ring.
function Q:Back()
    if not self.replaced then return false end
    self.replaced=nil
    self:Sync()
    self:Restart()
    return true
end

-- Hover intent: a sub-ring opens after the pointer rests 0.3 s on its slot
-- and closes 0.5 s after the pointer has left both the slot and the sub-ring.
function Q:RingHover(key,inside)
    if not self.open or self.db.subRingStyle~="fan" then return end
    if inside then
        self.closeToken=(self.closeToken or 0)+1
        if self.db.subRingOpen~="hover" or (self.sub and self.sub.key==key) then return end
        self.hoverToken=(self.hoverToken or 0)+1
        local token=self.hoverToken
        C_Timer.After(.3,function()
            local entry=self.ringEntries[key]
            if self.hoverToken==token and self.open and entry and entry.button.hovered then self:OpenSub(key,false) end
        end)
    else
        self.hoverToken=(self.hoverToken or 0)+1
        self:ScheduleSubClose()
    end
end
function Q:ScheduleSubClose()
    if not self.sub then return end
    self.closeToken=(self.closeToken or 0)+1
    local token=self.closeToken
    C_Timer.After(.5,function()
        if self.closeToken==token and self.sub and not self:MouseOverSub() then self:CloseSub() end
    end)
end
function Q:MouseOverSub()
    local sub=self.sub;if not sub then return false end
    local function Over(frame) return frame and frame:IsShown() and frame.IsMouseOver and frame:IsMouseOver() end
    local parent=self.ringEntries[sub.key]
    if parent and Over(parent.button) then return true end
    for _,entry in ipairs(sub.entries) do if Over(entry.button) then return true end end
    return false
end
-- Any ring button: entering a sub-ring icon keeps it open, leaving schedules a close.
function Q:OnButtonHover(b,inside)
    local sub=self.sub;if not sub then return end
    for _,entry in ipairs(sub.entries) do
        if entry.button==b then
            if inside then self.closeToken=(self.closeToken or 0)+1 else self:ScheduleSubClose() end
            return
        end
    end
end

---------------------------------------------------------------------------
-- Editing (Quick Action Keyring page)
---------------------------------------------------------------------------
function Q:RingTitle(key) local ring=self.db.rings[key];return ring and (key=="main" and "Main keyring" or ring.title) end

-- The slots shown in the editor for a ring. The professions ring lists the
-- learned professions it currently holds.
function Q:EditorSlots(key)
    local ring=self.db.rings[key];local out={}
    if not ring then return out end
    if ring.auto=="professions" then
        for _,action in ipairs(self:Resolve(key)) do
            local slot={kind="action",key=action.key}
            out[#out+1]={slot=slot,info=self:SlotInfo(slot)}
        end
        return out
    end
    for _,slot in ipairs(ring.slots) do out[#out+1]={slot=slot,info=self:SlotInfo(slot)} end
    return out
end

local function SameSlot(a,b)
    return a.kind==b.kind and a.key==b.key and a.ring==b.ring and a.id==b.id and a.name==b.name and a.source==b.source
end

-- Choices the + slot offers for a ring.
function Q:PickerItems(key)
    local items={}
    local ring=self.db.rings[key]
    if not ring then return items end
    local placed=self:PlacedKeys()
    if ring.auto=="professions" then
        for hiddenKey in pairs(ring.hidden) do
            local action=self:ActionByKey(hiddenKey)
            items[#items+1]={label=action and action.button.spec.title or hiddenKey,unhide=hiddenKey}
        end
        table.sort(items,function(a,b) return a.label<b.label end)
        return items
    end
    for _,builtin in ipairs(Q.BUILTINS) do
        if not placed[builtin] then items[#items+1]={label=self:SlotInfo({kind="action",key=builtin}).title,slot={kind="action",key=builtin}} end
    end
    for _,action in pairs(self.actions) do
        if action.available and action.key:sub(1,#PROFESSION)==PROFESSION and not placed[action.key] and key~="main" then
            items[#items+1]={label=action.button.spec.title,slot={kind="action",key=action.key}}
        end
    end
    if key=="main" then
        local names={}
        for ringKey in pairs(self.db.rings) do if ringKey~="main" and not placed["ring:"..ringKey] then names[#names+1]=ringKey end end
        table.sort(names)
        for _,ringKey in ipairs(names) do items[#items+1]={label=self.db.rings[ringKey].title.." (keyring)",slot={kind="ring",ring=ringKey}} end
        local custom=0
        for ringKey in pairs(self.db.rings) do if CustomRing(ringKey) then custom=custom+1 end end
        if custom<Q.MAX_RINGS then items[#items+1]={label="New Keyring",new=true} end
    end
    return items
end

function Q:AddSlot(key,slot)
    local ring=self.db.rings[key]
    if not ring or type(slot)~="table" then return false end
    if ring.auto=="professions" then return false end
    if #ring.slots>=Q.MAX_SLOTS then return false end
    if not pcall(ValidateSlot,self.db.rings,slot,key) then return false end
    local placed=self:PlacedKeys()
    if slot.kind=="action" and placed[slot.key] then return false end
    if slot.kind=="ring" and placed["ring:"..slot.ring] then return false end
    for _,existing in ipairs(ring.slots) do if SameSlot(existing,slot) then return false end end
    local copy={}
    for k,v in pairs(slot) do copy[k]=v end
    ring.slots[#ring.slots+1]=copy
    self:Refresh()
    return true
end

function Q:Unhide(key,actionKey)
    local ring=self.db.rings[key]
    if not ring or ring.auto~="professions" or not ring.hidden[actionKey] then return false end
    ring.hidden[actionKey]=nil
    self:Refresh()
    return true
end

-- Removing from the professions ring hides that profession there. Removing an
-- empty custom ring's slot deletes the ring; a ring with slots stays and can be
-- added back from the + slot.
function Q:RemoveSlot(key,index)
    local ring=self.db.rings[key]
    if not ring then return false end
    if ring.auto=="professions" then
        local list=self:EditorSlots(key)
        local entry=list[index]
        if not entry then return false end
        ring.hidden[entry.slot.key]=true
        self:Refresh()
        return true
    end
    local slot=ring.slots[index]
    if not slot then return false end
    table.remove(ring.slots,index)
    if slot.kind=="ring" and CustomRing(slot.ring) and #self.db.rings[slot.ring].slots==0 then self.db.rings[slot.ring]=nil end
    if slot.kind=="ring" and self.sub and self.sub.key==slot.ring then self:CloseSub() end
    if slot.kind=="ring" and self.replaced==slot.ring then self.replaced=nil end
    self:Refresh()
    return true
end

function Q:MoveSlot(key,index,delta)
    local ring=self.db.rings[key]
    if not ring or ring.auto or (delta~=1 and delta~=-1) then return false end
    local target=index+delta
    if not ring.slots[index] or not ring.slots[target] then return false end
    ring.slots[index],ring.slots[target]=ring.slots[target],ring.slots[index]
    self:Refresh()
    return true
end

function Q:NewRing()
    local main=self.db.rings.main
    if #main.slots>=Q.MAX_SLOTS then return nil end
    local custom=0
    for ringKey in pairs(self.db.rings) do if CustomRing(ringKey) then custom=custom+1 end end
    if custom>=Q.MAX_RINGS then return nil end
    local n=1
    while self.db.rings["ring"..n] do n=n+1 end
    local key="ring"..n
    self.db.rings[key]={title="Keyring "..n,slots={}}
    main.slots[#main.slots+1]={kind="ring",ring=key}
    self:Refresh()
    return key
end

function Q:RenameRing(key,title)
    local ring=self.db.rings[key]
    if not CustomRing(key) or not ring or type(title)~="string" then return false end
    title=title:gsub("^%s+",""):gsub("%s+$","")
    if #title==0 or #title>32 then return false end
    ring.title=title
    self:Refresh()
    return true
end

-- Quick Add (page): categorized lists of what the player can place on the
-- keyring being edited, without dragging. Each choice: label (with icon),
-- name, and slot (or new/unhide for keyring actions).
Q.QUICK_ADD={
    {id="actions",label="Quick Actions",empty="Nothing else to add here."},
    {id="items",label="Bag Items",empty="No usable items in your bags."},
    {id="mounts",label="Mounts",empty="No collected mounts."},
    {id="toys",label="Toys",empty="No toys listed. Show collected toys in the Toy Box."},
    {id="macros",label="Macros",empty="No macros."},
    {id="addons",label="Addons",empty="No addon buttons found. Addons offer one through a minimap button or the Addon Compartment."},
}
local function IconText(icon,name,crop)
    if crop then
        -- Atlas or cropped art: texture coordinates in 1/1000ths of the file.
        local function C(v) return math.floor(v*1000+.5) end
        return "|T"..tostring(icon)..":16:16:0:0:1000:1000:"..C(crop[1])..":"..C(crop[2])..":"..C(crop[3])..":"..C(crop[4]).."|t "..name
    end
    if icon then return "|T"..tostring(icon)..":16:16:0:0:64:64:5:59:5:59|t "..name end
    return name
end
function Q:QuickAddChoices(category,key)
    local out={}
    local ring=self.db and self.db.rings[key]
    if not ring then return out end
    if category=="actions" then
        for _,item in ipairs(self:PickerItems(key)) do
            out[#out+1]={label=item.label,name=item.label,slot=item.slot,new=item.new,unhide=item.unhide}
        end
        return out
    end
    if ring.auto then return out end
    local function Add(slot,name,icon,crop)
        for _,existing in ipairs(ring.slots) do if SameSlot(existing,slot) then return end end
        out[#out+1]={label=IconText(icon,name,crop),name=name,slot=slot}
    end
    if category=="items" then
        -- Bag items with a use effect (Hearthstone, potions, food, quest items).
        local seen={}
        local last=type(NUM_BAG_SLOTS)=="number" and Public(NUM_BAG_SLOTS) and NUM_BAG_SLOTS or 4
        for bag=0,last do
            local count=C_Container and Call(C_Container.GetContainerNumSlots,bag)
            for index=1,(PosInt(count) and count or 0) do
                local id=Call(C_Container.GetContainerItemID,bag,index)
                if PosInt(id) and not seen[id] then
                    seen[id]=true
                    if C_Item and Call(C_Item.GetItemSpell,id) then
                        local name=Call(C_Item.GetItemNameByID,id) or Call(C_Item.GetItemInfo,id) or ("Item "..id)
                        Add({kind="item",id=id},name,Call(C_Item.GetItemIconByID,id))
                    end
                end
            end
        end
    elseif category=="mounts" then
        -- Collected mounts this character can see; a mount casts its spell.
        local ids=C_MountJournal and Call(C_MountJournal.GetMountIDs)
        for _,id in ipairs(type(ids)=="table" and ids or {}) do
            local name,spell,icon,_,_,_,_,_,_,hidden,collected=Call(C_MountJournal.GetMountInfoByID,id)
            if collected==true and hidden~=true and PosInt(id) and PosInt(spell) and name then Add({kind="mount",id=id,spell=spell},name,icon) end
        end
    elseif category=="toys" then
        -- The Toy Box's own list (its filters are left as the player set them).
        local count=C_ToyBox and Call(C_ToyBox.GetNumFilteredToys)
        for index=1,(PosInt(count) and count or 0) do
            local id=Call(C_ToyBox.GetToyFromIndex,index)
            if PosInt(id) and Call(PlayerHasToy,id) then
                local _,name,icon=Call(C_ToyBox.GetToyInfo,id)
                Add({kind="toy",id=id},name or ("Toy "..id),icon)
            end
        end
    elseif category=="macros" then
        local account,character=Call(GetNumMacros)
        local base=type(Constants)=="table" and Constants.MacroConsts and Constants.MacroConsts.MAX_ACCOUNT_MACROS or 120
        local function Macro(index)
            local name,icon=Call(GetMacroInfo,index)
            if type(name)=="string" and name~="" and #name<=64 then Add({kind="macro",name=name},name,icon) end
        end
        for index=1,(PosInt(account) and account or 0) do Macro(index) end
        for index=base+1,base+(PosInt(character) and character or 0) do Macro(index) end
    elseif category=="addons" then
        -- Other addons' minimap launchers and Addon Compartment entries.
        for _,button in ipairs(self:AddonButtons()) do
            local texture,crop=AddonArt(button.icon,button.coords)
            Add(button.slot,button.title,texture,crop)
        end
    end
    table.sort(out,function(a,b) return a.name<b.name end)
    return out
end

-- A spell, item, macro, mount or toy held on the cursor, as a slot.
-- GetCursorInfo: "spell", slot, book, spellID; "item", itemID; "macro",
-- index; "mount", mountID (Forever's own action bar editor reads the same).
function Q:SlotFromCursor()
    if type(GetCursorInfo)~="function" then return nil end
    local ok,kind,a,b,c=pcall(GetCursorInfo)
    if not ok or not Public(kind) or not Public(a) or not Public(c) then return nil end
    if kind=="spell" then
        local id=PosInt(c) and c or (PosInt(b) and b) or nil
        return id and {kind="spell",id=id} or nil
    elseif kind=="item" and PosInt(a) then
        local hasToy=type(PlayerHasToy)=="function" and Call(PlayerHasToy,a)
        local inBags=C_Item and Call(C_Item.GetItemCount,a)
        if hasToy and (not inBags or inBags==0) then return {kind="toy",id=a} end
        return {kind="item",id=a}
    elseif kind=="macro" then
        local name=Call(GetMacroInfo,a)
        return name and {kind="macro",name=name} or nil
    elseif kind=="mount" and PosInt(a) then
        local _,spell=nil,nil
        if C_MountJournal then _,spell=Call(C_MountJournal.GetMountInfoByID,a) end
        return PosInt(spell) and {kind="mount",id=a,spell=spell} or nil
    end
    return nil
end

-- Drops what the cursor holds into a ring; clears the cursor when accepted.
function Q:AcceptCursor(key)
    if not Q.OutsideCombat() then return false,"Change the keyring outside combat." end
    local slot=self:SlotFromCursor()
    if not slot then return false,"Drag a spell, item, macro, mount or toy here." end
    if not self:AddSlot(key,slot) then return false,"That is already on the keyring, or it is full." end
    if type(ClearCursor)=="function" then pcall(ClearCursor) end
    return true
end
