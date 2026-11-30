local _,addon=...
local G={status={},lootGeneration=0}
addon.GlobalSettings=G
G.classes={"WARRIOR","PALADIN","HUNTER","ROGUE","PRIEST","SHAMAN","MAGE","WARLOCK","DRUID"}
local classDefaults={WARRIOR={.78,.61,.43},PALADIN={.96,.55,.73},HUNTER={.67,.83,.45},ROGUE={1,.96,.41},
    PRIEST={1,1,1},SHAMAN={0,.44,.87},MAGE={.25,.78,.92},WARLOCK={.53,.53,.93},DRUID={1,.49,.04}}
local function Public(v) return not (issecretvalue and issecretvalue(v)) end
local function Number(v,low,high) return Public(v) and type(v)=="number" and v==v and v>=low and v<=high end
local function Combat() return InCombatLockdown() or UnitAffectingCombat("player") end
local function Read(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c,d,e,f,g=pcall(fn,...)
    if not ok then return end
    local function Safe(v) if Public(v) then return v end end
    return Safe(a),Safe(b),Safe(c),Safe(d),Safe(e),Safe(f),Safe(g)
end
function G:ValidateOptions(db)
    assert(type(db)=="table","Global options must be a table; retained.")
    -- Retired autoLoot/adoptAutoLoot keys stay in saved profiles, unread; the
    -- game's own Auto Loot option is left to the player.
    for key,default in pairs({fastLoot=false,cameraZoom=4,hideErrors=false,slashReload=false,slashKeybind=false}) do
        if db[key]==nil then db[key]=default end
        assert(type(db[key])==type(default),"Invalid global option: "..key)
    end
    assert(Number(db.cameraZoom,1,4),"Invalid camera zoom factor.")
    if db.classColors==nil then db.classColors={} end
    assert(type(db.classColors)=="table","Invalid class colors.")
    for class,color in pairs(db.classColors) do
        assert(classDefaults[class] and type(color)=="table","Invalid class color.")
        for i=1,3 do assert(Number(color[i],0,1),"Invalid class color channel.") end
    end
end
function G:Prepare(profile)
    if profile.globalOptions==nil then profile.globalOptions={} end
    self:ValidateOptions(profile.globalOptions)
end
function G:GetClassColor(class)
    if not Public(class) or type(class)~="string" then return end
    local options=addon.db and addon.db.globalOptions
    local color=options and options.classColors[class]
    if color then return {r=color[1],g=color[2],b=color[3]} end
    local native=Read(C_ClassColor and C_ClassColor.GetClassColor,class) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class])
    if Public(native) and type(native)=="table" and Number(native.r,0,1) and Number(native.g,0,1) and Number(native.b,0,1) then return native end
    color=classDefaults[class]
    if color then return {r=color[1],g=color[2],b=color[3]} end
end
function G:SetClassColor(class,color)
    if Combat() or not classDefaults[class] then return false end
    if color~=nil then
        if type(color)~="table" then return false end
        for i=1,3 do if not Number(color[i],0,1) then return false end end
        color={color[1],color[2],color[3]}
    end
    addon.db.globalOptions.classColors[class]=color
    addon.ReloadManager:Request("classColors","Apply custom class colors throughout the addon.")
    return true
end
-- Returns every class to its native color; true when anything changed.
function G:ResetClassColors()
    if Combat() then return false end
    local colors=addon.db.globalOptions.classColors
    if next(colors)==nil then return false end
    for class in pairs(colors) do colors[class]=nil end
    addon.ReloadManager:Request("classColors","Apply custom class colors throughout the addon.")
    return true
end
function G:WriteCVar(name,value)
    if Combat() then return false end
    local current,_,_,_,locked,secure,readOnly=Read(C_CVar and C_CVar.GetCVarInfo,name)
    if type(current)~="string" or locked~=false or secure~=false or readOnly~=false then
        self.status[name]="Unavailable or restricted by the game.";return false
    end
    if current~=tostring(value) then
        local accepted=Read(C_CVar.SetCVar,name,tostring(value))
        if accepted~=true then self.status[name]="The game did not accept this setting.";return false end
    end
    local result=Read(C_CVar.GetCVar,name)
    if type(result)~="string" then result=select(1,Read(C_CVar.GetCVarInfo,name)) end
    local numeric=tonumber(result)
    if not Number(numeric,0,100) then self.status[name]="Cannot verify the accepted value.";return false end
    self.status[name]=math.abs(numeric-tonumber(value))<.001 and "Applied." or ("Game accepted "..result.." (clamped).")
    return true,numeric
end
-- The Optimizations module (Utility) is the on/off switch for fast loot,
-- quieter errors and camera distance. Off pauses all three; each keeps its
-- own saved value. Its saved switch is read directly, so the tweaks follow it
-- from the first event, before modules finish initializing.
function G:Active()
    if self.moduleActive~=nil then return self.moduleActive end
    local modules=addon.db and addon.db.modules
    local saved=modules and modules.optimizations
    return not (type(saved)=="table" and saved.enabled==false)
end
function G:ApplyErrors()
    local frame=UIErrorsFrame
    if not frame or not frame.IsEventRegistered then return end
    if self.db.hideErrors and self:Active() then
        if not self.errorOwner then
            self.restoreErrors=Read(frame.IsEventRegistered,frame,"UI_ERROR_MESSAGE")==true
            frame:UnregisterEvent("UI_ERROR_MESSAGE");self.errorOwner=frame
        end
    elseif self.errorOwner then
        if self.restoreErrors and not self.errorOwner:IsEventRegistered("UI_ERROR_MESSAGE") then self.errorOwner:RegisterEvent("UI_ERROR_MESSAGE") end
        self.errorOwner,self.restoreErrors=nil,nil
    end
end
-- Chat shortcuts (Optimizations): /rl reloads the interface as /reload does;
-- /kb opens Quick Keybind Mode as Settings > Keybindings > Quick Keybind Mode
-- does (SettingsPanel:Close, then QuickKeybindFrame:Show; Blizzard_QuickKeybind
-- and Mainline KeybindingsOverrides, Forever branch). Each is registered only
-- while its switch and the module are on. Off removes only our own entries,
-- so another addon's /rl or /kb is left alone; Blizzard documents
-- SlashCmdList and hash_SlashCmdList as the global tables addons edit for this.
local function Reply(message)
    if addon.Feedback:Allowed(true) then pcall(print,"|cff80ef80[Play The Game Tools]|r |cffdde3ed"..message.."|r") end
end
function G:ReloadInterface()
    local reload=C_UI and C_UI.Reload or ReloadUI
    if type(reload)=="function" then reload() end
end
function G:OpenQuickKeybind()
    -- The frame is protected: it cannot be shown from addon code in combat.
    if Combat() then Reply("Quick Keybind Mode is unavailable during combat.");return false end
    local frame=QuickKeybindFrame
    if type(frame)~="table" or type(frame.Show)~="function" then Reply("Quick Keybind Mode is unavailable in this client.");return false end
    if frame:IsShown() then return true end
    local panel=SettingsPanel
    if type(panel)=="table" and panel.IsShown and panel:IsShown() and panel.Close then panel:Close(true) end
    frame:Show();return true
end
G.shortcuts={
    {option="slashReload",key="PLAYTHEGAMETOOLSRELOAD",command="/rl",run=function() G:ReloadInterface() end},
    {option="slashKeybind",key="PLAYTHEGAMETOOLSKEYBIND",command="/kb",run=function() G:OpenQuickKeybind() end},
}
function G:ApplyShortcuts()
    if type(SlashCmdList)~="table" then return end
    for _,shortcut in ipairs(self.shortcuts) do
        local alias,tag="SLASH_"..shortcut.key.."1",shortcut.command:upper()
        if self.db[shortcut.option] and self:Active() then
            -- The chat box publishes it to hash_SlashCmdList on the next command.
            _G[alias]=shortcut.command;SlashCmdList[shortcut.key]=shortcut.run
        else
            if _G[alias]==shortcut.command then _G[alias]=nil end
            if rawget(SlashCmdList,shortcut.key)==shortcut.run then SlashCmdList[shortcut.key]=nil end
            if type(hash_SlashCmdList)=="table" and hash_SlashCmdList[tag]==shortcut.run then hash_SlashCmdList[tag]=nil end
            if type(hash_ChatTypeInfoList)=="table" and hash_ChatTypeInfoList[tag]==shortcut.key then hash_ChatTypeInfoList[tag]=nil end
        end
    end
end
function G:Apply()
    if Combat() then self.pending=true;return end
    self.pending=false
    -- Paused: the camera keeps whatever the client has; nothing is written.
    if self:Active() then
        local ok,value=self:WriteCVar("cameraDistanceMaxZoomFactor",self.db.cameraZoom)
        if ok and Number(value,1,4) then self.db.cameraZoom=value end
    end
    self:ApplyErrors()
end
-- Called by the Optimizations module when it is switched on or off (before
-- its saved switch changes, so the new state is passed in).
function G:Refresh(active)
    if active~=nil then self.moduleActive=active==true end
    if not self.events then return end
    self:ConfigureLoot();self:ApplyShortcuts();self:Apply()
end
function G:SetOption(key,value)
    if Combat() or not ({fastLoot=true,cameraZoom=true,hideErrors=true,slashReload=true,slashKeybind=true})[key] then return false end
    local candidate=addon.ProfileCodec.Copy(self.db);candidate[key]=value
    if not pcall(self.ValidateOptions,self,candidate) then return false end
    self.db[key]=value
    if key=="fastLoot" then self:ConfigureLoot() end
    if key=="slashReload" or key=="slashKeybind" then self:ApplyShortcuts() end
    self:Apply()
    if addon.configWindow then addon:RefreshConfig() end
    return true
end
function G:ConfigureLoot()
    self.lootGeneration=self.lootGeneration+1
    for _,event in ipairs({"LOOT_READY","LOOT_CLOSED"}) do
        self.events:UnregisterEvent(event)
        if self.db.fastLoot and self:Active() then self.events:RegisterEvent(event) end
    end
end
function G:LootReady(autoloot)
    self.lootGeneration=self.lootGeneration+1
    if Combat() or not self.db.fastLoot or not self:Active() or self.lootBlocked or not Public(autoloot) or autoloot~=true
        or type(LootSlot)~="function" or not (C_Timer and C_Timer.After) then return end
    local count=Read(GetNumLootItems)
    if not Number(count,1,1000) or count%1~=0 then return end
    local generation=self.lootGeneration
    for slot=1,count do
        local index=slot
        C_Timer.After(slot*.05,function()
            if generation~=self.lootGeneration or not self.db.fastLoot or self.lootBlocked or Combat() then return end
            -- Native confirmations and the stock loot window remain in charge.
            if not pcall(LootSlot,index) then self.lootBlocked=true;self.lootGeneration=self.lootGeneration+1 end
        end)
    end
end
function G:Start()
    if self.events then return end
    self.db=addon.db.globalOptions
    local events=CreateFrame("Frame");self.events=events
    for _,event in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","PLAYER_REGEN_ENABLED","ADDON_LOADED"}) do events:RegisterEvent(event) end
    events:SetScript("OnEvent",function(_,event,...)
        if event=="LOOT_READY" then self:LootReady(...)
        elseif event=="LOOT_CLOSED" then self.lootGeneration=self.lootGeneration+1
        elseif event=="ADDON_LOADED" then if not Combat() then self:ApplyErrors() end
        elseif event=="PLAYER_REGEN_ENABLED" then
            if addon.Media.sharedMediaPending then addon.Media:EnsureSharedMedia();addon.Media:DiscoverMedia() end
            if self.pending then self:Apply() end
            if addon.Media.pending then addon.Media:RefreshFonts() end
        else self:Apply();addon.Media:RefreshFonts() end
    end)
    self:ConfigureLoot();self:ApplyShortcuts();self:Apply()
end
