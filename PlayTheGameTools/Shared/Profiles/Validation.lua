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
-- Assertions modules use in their hooks; a failed one rejects the profile.
local function Bounds(value,low,high,label)
    assert(C.Number(value) and value>=low and value<=high,"Invalid setting range: "..label)
end
local function Choice(value,choices,label)
    assert(type(value)=="string" and choices[value],"Invalid setting choice: "..label)
end
V.Bounds,V.Choice=Bounds,Choice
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
-- Each module validates its own saved settings in its Init.lua:
--   M.ValidateProfile(db, modules)  fills defaults, adopts older keys and
--                                   asserts on bad data;
--   M.CheckProfile(db, modules)     runs after the whole profile matched the
--                                   defaults template.
-- Both run on detached copies (stored, selected, imported and exported
-- profiles alike), never on the live profile, and create no frames.
-- ValidateProfile hooks run in V.ORDER, then every other module in
-- registration order. The order keeps older profiles adopting exactly as
-- before: the keyring takes Dungeon Loot's icon size before that table is
-- dropped, and colours are checked after Loot Sparkles and again at the end.
local DROP_RETIRED,CHECK_COLORS={},{}
V.ORDER={"quickActions",DROP_RETIRED,"lootSparkles",CHECK_COLORS,"foreverRecruitment","threatMeter",
    "buffReminders","cooldownProfits","trinketSwap","cityLabels","enhancedExperienceBar","foreverQuickAccess",
    "foreverAutomation"}
local function DropRetired(profile)
    -- Dungeon Loot was removed (2026-11-29). Its settings and old icon
    -- position leave each profile here, after the keyring adopted any icon
    -- size it had.
    profile.modules.dungeonLoot=nil
    if type(profile.positions)=="table" then profile.positions.dungeonLootShortcut=nil end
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
    local validated={}
    local function Validate(id)
        validated[id]=true
        local module=addon.modules[id]
        if module and module.ValidateProfile then module.ValidateProfile(profile.modules[id],profile.modules) end
    end
    for _,step in ipairs(V.ORDER) do
        if step==DROP_RETIRED then DropRetired(profile)
        elseif step==CHECK_COLORS then Colors(profile.modules)
        else Validate(step) end
    end
    for _,id in ipairs(addon.moduleOrder) do
        if not validated[id] then Validate(id) end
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
    if profile.positions then
        assert(type(profile.positions)=="table","Invalid positions.")
        for id,position in pairs(profile.positions) do assert(type(id)=="string" and addon.PositionManager:ValidatePosition(position,true),"Invalid saved position.") end
    end
    for _,id in ipairs(addon.moduleOrder) do
        local module=addon.modules[id]
        if module.CheckProfile then module.CheckProfile(profile.modules[id],profile.modules) end
    end
    return profile
end
function V:Validate(source)
    local ok,result=pcall(self.Normalize,self,source)
    if not ok then return nil,"Invalid profile preferences: "..tostring(result):sub(-240) end
    return result
end
