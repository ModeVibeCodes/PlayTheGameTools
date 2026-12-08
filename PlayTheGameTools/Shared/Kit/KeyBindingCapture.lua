local _,addon=...
-- Shared hardware-driven keybinding editor for Bindings.xml actions.
-- Set Key opens a small dialog; the next key press (with modifiers) replaces
-- that key's current action. Failed writes restore both that action and the
-- binding's previous keys. Used by Quick Actions.
local K={}
addon.KeyBindingCapture=K

local function Read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,value=pcall(fn,...)
    if ok and not (issecretvalue and issecretvalue(value)) then return value end
end
local function OutsideCombat()
    local ok,lock=pcall(InCombatLockdown)
    local valid,combat=pcall(UnitAffectingCombat,"player")
    return ok and valid and lock==false and combat==false
end
K.OutsideCombat=OutsideCombat

local Binder={}
Binder.__index=Binder

-- spec: action (binding name), name (shown in the dialog), cleared (message
-- after clearing), isActive (optional predicate), page (function returning the
-- settings page that hosts the dialog).
function K.New(spec)
    assert(type(spec)=="table" and type(spec.action)=="string" and type(spec.name)=="string","Play The Game Tools: invalid key binding spec.")
    return setmetatable({action=spec.action,name=spec.name,cleared=spec.cleared or (spec.name.." keybinding cleared."),
        isActive=spec.isActive,page=spec.page},Binder)
end

-- Every key currently bound to the action, or nil when the client hides them.
function Binder:Keys()
    if type(GetBindingKey)~="function" then return nil end
    local values={pcall(GetBindingKey,self.action)}
    if not values[1] then return nil end
    local keys={}
    for i=2,#values do
        local key=values[i]
        if (issecretvalue and issecretvalue(key)) or type(key)~="string" then return nil end
        keys[#keys+1]=key
    end
    return keys
end

function Binder:Label()
    local keys=self:Keys()
    if not keys then return "Unavailable" end
    return #keys>0 and table.concat(keys,", ") or "Not bound"
end

-- The first bound key, for tooltips; nil when unbound or unreadable.
function Binder:FirstKey()
    local keys=self:Keys()
    return keys and keys[1] or nil
end

function Binder:Save(key)
    if not OutsideCombat() then return false,"Change keybindings outside combat." end
    if key~=nil and (type(key)~="string" or #key>80 or not key:match("^[A-Z0-9_%-]+$")) then return false,"Unsupported key." end
    local keys=self:Keys()
    local set=Read(GetCurrentBindingSet)
    if not keys or (set~=1 and set~=2) or type(SetBinding)~="function" or type(SaveBindings)~="function" then
        return false,"Keybinding APIs unavailable; use WoW Key Bindings."
    end
    local action=self.action
    local oldAction=""
    if key then oldAction=Read(GetBindingAction,key) end
    if key and type(oldAction)~="string" then return false,"Cannot read this key's binding." end
    -- Verify ownership again before clearing existing keys.
    for _,old in ipairs(keys) do if Read(GetBindingAction,old)~=action then return false,"Bindings changed; try again." end end
    local function Bind(k,value)
        local ok,result=pcall(SetBinding,k,value)
        return ok and result==true
    end
    local function Restore()
        if key then Bind(key,oldAction~="" and oldAction or nil) end
        for _,old in ipairs(keys) do Bind(old,action) end
    end
    local function Finish(ok,message) self.writing=nil;return ok,message end
    self.writing=true
    if key and not Bind(key,action) then Restore();return Finish(false,"This client rejected the keybinding.") end
    for _,old in ipairs(keys) do
        if old~=key and not Bind(old,nil) then Restore();return Finish(false,"Could not change the previous binding.") end
    end
    local ok,result=pcall(SaveBindings,set) -- native success may return nil
    if not ok or result==false then
        Restore();pcall(SaveBindings,set)
        return Finish(false,"Could not save bindings; use WoW Key Bindings.")
    end
    return Finish(true,key and ("Bound to "..key..".") or self.cleared)
end

function Binder:Cancel()
    local f=self.frame;if not f then return end
    f:SetScript("OnKeyDown",nil);pcall(f.EnableKeyboard,f,false);pcall(f.SetPropagateKeyboardInput,f,true);f:Hide()
end

-- onDone(ok,message) runs after every save attempt from the dialog.
function Binder:Capture(onDone)
    local page=self.page and self.page()
    if (self.isActive and not self.isActive()) or not OutsideCombat() or not page or not page:IsShown() then return false end
    if not self.frame then
        local W=addon.ConfigWidgets
        local f=CreateFrame("Frame",nil,page);f:SetSize(380,124);f:SetPoint("CENTER");f:SetFrameStrata("DIALOG")
        f:SetFrameLevel(page:GetFrameLevel()+100);f:EnableMouse(true);W.Texture(f,"Window")
        f.title=W.Label(f,"Press a key for "..self.name,nil,14,-14,350)
        f.hint=W.Label(f,"Modifiers allowed. Escape cancels.",nil,14,-42,350)
        f.hint:SetWordWrap(true)
        local cancel=W.Button(f,"Cancel",80,26);cancel:SetPoint("BOTTOMRIGHT",-12,12)
        cancel:SetScript("OnClick",function() self:Cancel() end)
        f:SetScript("OnHide",function()
            f:SetScript("OnKeyDown",nil);pcall(f.EnableKeyboard,f,false);pcall(f.SetPropagateKeyboardInput,f,true)
        end)
        self.frame=f
        addon.Dialogs:Register(f,{group="settings",close=function() self:Cancel() end})
    end
    local f=self.frame
    f.hint:SetText("Modifiers allowed. Escape cancels.")
    f:SetScript("OnKeyDown",function(_,key)
        if not OutsideCombat() then self:Cancel();return end
        if type(key)~="string" or (issecretvalue and issecretvalue(key)) then return end
        if key=="ESCAPE" then self:Cancel();return end
        if key=="LSHIFT" or key=="RSHIFT" or key=="LCTRL" or key=="RCTRL" or key=="LALT" or key=="RALT" then return end
        key=key:upper()
        if Read(IsShiftKeyDown)==true then key="SHIFT-"..key end
        if Read(IsControlKeyDown)==true then key="CTRL-"..key end
        if Read(IsAltKeyDown)==true then key="ALT-"..key end
        local ok,message=self:Save(key)
        if onDone then onDone(ok,message) end
        if ok then self:Cancel()
        else f.hint:SetText(message) end
    end)
    f:Show()
    local ok=pcall(function() f:EnableKeyboard(true);f:SetPropagateKeyboardInput(false) end)
    if not ok then self:Cancel();return false end
    return true
end

-- Bindings.xml actions whose feature was removed. A key still bound to one is
-- unbound (Blizzard has no per-key default to restore, so the key is left
-- free) in the binding set in use, outside combat. Nothing is written when no
-- key is bound or the client no longer reports one; a character-specific set
-- is cleared when that character logs in.
K.RETIRED={{action="PTGTOOLS_DUNGEON_LOOT",name="Dungeon Loot"}}
function K.ClearRetired()
    if not OutsideCombat() then return false end
    for _,spec in ipairs(K.RETIRED) do
        local binder=K.New(spec)
        local keys=binder:Keys()
        if keys and #keys>0 and binder:Save(nil) then
            print("Play The Game Tools: "..spec.name.." was removed; its keybinding ("..table.concat(keys,", ")..") is now unbound.")
        end
    end
    return true
end
-- Checked at login and whenever bindings load or change (UPDATE_BINDINGS);
-- a check deferred by combat runs when combat ends.
local retired=CreateFrame("Frame")
retired:RegisterEvent("PLAYER_LOGIN")
retired:RegisterEvent("UPDATE_BINDINGS")
retired:SetScript("OnEvent",function(self,event)
    if K.ClearRetired() then self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    else self:RegisterEvent("PLAYER_REGEN_ENABLED") end
end)
