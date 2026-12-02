local _,addon=...
local V,C={},addon.ProfileCodec
addon.ProfileValidation=V
-- Removed modules whose ID may still be in older profile strings; import
-- accepts them (Shared/Profiles/Manager.lua) and Normalize drops their tables.
addon.retiredModules=addon.retiredModules or {}
addon.retiredModules.dungeonLoot="removed"
-- Paths whose contents a module validates itself (variable-shape lists such as
-- the Quick Action Keyring's slots); only their type is compared here.
V.freeForm={}
local function Check(value,template,path)
    assert(type(value)==type(template),"Invalid setting type: "..path)
    if type(template)=="table" and not V.freeForm[path] then
        for key,item in pairs(template) do Check(value[key],item,path.."."..tostring(key)) end
    end
end
local function Bounds(value,low,high,label)
    assert(C.Number(value) and value>=low and value<=high,"Invalid setting range: "..label)
end
local function Choice(value,choices,label)
    assert(type(value)=="string" and choices[value],"Invalid setting choice: "..label)
end
local function Colors(value)
    for key,item in pairs(value) do
        if type(item)=="table" then
            if type(key)=="string" and (key:lower():find("color",1,true) or key=="colors") then
                if item[1]~=nil then for i=1,3 do Bounds(item[i],0,1,key) end end
            end
            Colors(item)
        end
    end
end
function V:Normalize(source)
    local profile=C.Copy(source)
    addon:PrepareDatabase(profile)
    for _,id in ipairs(addon.moduleOrder) do
        if profile.modules[id]==nil then profile.modules[id]={} end
        local db=profile.modules[id];assert(type(db)=="table","Invalid module: "..id)
        if db.enabled==nil then db.enabled=addon.modules[id].defaultEnabled~=false end
        assert(type(db.enabled)=="boolean","Invalid module enable state: "..id)
    end
    if addon.QuickActions then addon.QuickActions.Initialize(profile.modules.quickActions,profile.modules) end
    -- Dungeon Loot was removed (2026-11-29). Its settings and old icon
    -- position leave each profile here, after the keyring above adopted any
    -- icon size it had; stored, selected, imported and exported profiles alike.
    profile.modules.dungeonLoot=nil
    if type(profile.positions)=="table" then profile.positions.dungeonLootShortcut=nil end
    if addon.LootSparkles then addon.LootSparkles.Initialize(profile.modules.lootSparkles) end
    Colors(profile.modules)
    if addon.ForeverRecruitment then
        addon.ForeverRecruitment.AdoptRoster(profile.modules.foreverRecruitment,profile.modules)
        addon.ForeverRecruitment.Initialize(profile.modules.foreverRecruitment)
    end
    if addon.ThreatMeter then addon.ThreatMeter.Initialize(profile.modules.threatMeter) end
    if addon.BuffRemindersData and profile.modules.buffReminders then
        addon.BuffRemindersData.AdoptRogue(profile.modules.buffReminders,profile.modules)
        addon.BuffRemindersData.Initialize(profile.modules.buffReminders)
    end
    if addon.CooldownProfits then addon.CooldownProfits.Initialize(profile.modules.cooldownProfits) end
    if addon.TrinketSwap then addon.TrinketSwap.Initialize(profile.modules.trinketSwap) end
    if addon.CityLabels then addon.CityLabels.Initialize(profile.modules.cityLabels) end
    if addon.EnhancedExperienceBar then addon.EnhancedExperienceBar.Initialize(profile.modules.enhancedExperienceBar) end
    if addon.ForeverQuickAccessData then addon.ForeverQuickAccessData.Initialize(profile.modules.foreverQuickAccess) end
    if addon.modules.foreverAutomation then
        Choice(profile.modules.foreverAutomation.bypassModifier,{shift=true,ctrl=true,alt=true},"bypassModifier")
        local threshold=profile.modules.foreverAutomation.maxRepairCostPercent
        Bounds(threshold,5,100,"maxRepairCostPercent")
        assert(threshold%5==0,"Invalid repair percentage increment.")
    end
    for key,value in pairs(profile.developer) do assert(type(value)=="boolean","Invalid diagnostic preference: "..tostring(key)) end
    Colors(profile.modules)
    -- v2 styling reset, once per profile (Shared/Profiles/StyleReset.lua). The marker is
    -- set before the template is built, so a new profile is already marked.
    local R=addon.StyleReset
    local resetPending=R and profile[R.MARKER]==nil
    if resetPending then profile[R.MARKER]={cleared=false} end
    if not self.template then
        -- Use the same defaults and pure setting initializers as runtime modules.
        -- Sentinel prevents recursion; the detached baseline creates no frames.
        self.template=false
        if next(source)==nil then self.template=C.Copy(profile)
        else self.template=self:Normalize({}) end
    end
    if resetPending and self.template then profile[R.MARKER].cleared=R.Clear(profile,self.template) end
    Check(profile,self.template or profile,"profile")
    if addon.modules.combatTimer then
        local a=profile.modules.combatTimer.appearance
        Bounds(a.fontSize,10,48,"combatTimer.fontSize")
        Bounds(a.scale,0.5,2,"combatTimer.scale");Bounds(a.backgroundOpacity,0,1,"combatTimer.backgroundOpacity")
        Choice(a.font,{game=true,chat=true},"combatTimer.font")
        Choice(a.format,{plain=true,round=true,square=true},"timer.format")
    end
    if profile.positions then
        assert(type(profile.positions)=="table","Invalid positions.")
        for id,position in pairs(profile.positions) do assert(type(id)=="string" and addon.PositionManager:ValidatePosition(position,true),"Invalid saved position.") end
    end
    if addon.modules.combatTimer then assert(addon.PositionManager:ValidatePosition(profile.modules.combatTimer.position,true),"Invalid timer position.") end
    return profile
end
function V:Validate(source)
    local ok,result=pcall(self.Normalize,self,source)
    if not ok then return nil,"Invalid profile preferences: "..tostring(result):sub(-240) end
    return result
end
