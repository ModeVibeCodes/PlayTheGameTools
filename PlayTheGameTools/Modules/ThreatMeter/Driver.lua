local _,addon=...
if not addon.Edition or addon.Edition.name~="Forever" then return end

local M=addon.ThreatMeter
local Data=addon.ThreatMeterData

-- The most rows the meter can show (the Max Rows setting's upper bound).
M.MAX_ROWS=Data.RANGES.maxRows[2]
M.UPDATE_INTERVAL=0.5
-- Red, unlike every theme accent (mint, gold, cyan), so a warning never
-- reads as the ordinary marker. The default warning color.
local WARN=Data.APPEARANCE.warnColor
M.WARN_COLOR=WARN
local PET_COLOR=Data.APPEARANCE.petColor
local DEFAULT_COLOR={0.6,0.6,0.6}
local MESSAGES={unavailable="Threat data isn't available on this client.",
    noTarget="Target an enemy to see threat.",noThreat="No threat on this target yet."}
M.MESSAGES=MESSAGES

local Public=addon.Core.IsPublic
local Number=addon.Core.Number
local function Call(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b,c,d,e=pcall(fn,...)
    if ok then return a,b,c,d,e end
end
local Truthy=addon.Core.Truthy

-- Pure defaults and validation; profile validation runs this on detached copies.
local SWITCHES={showPets=false,locked=false,hideOutOfCombat=false,hideSolo=false,hideNoTarget=false}
function M.Initialize(db)
    for k,v in pairs(SWITCHES) do
        if db[k]==nil then db[k]=v end
        assert(type(db[k])=="boolean","Invalid Threat Meter setting: "..k)
    end
    if db.x==nil then db.x=320 end
    if db.y==nil then db.y=-120 end
    assert(Number(db.x,-4000,4000) and Number(db.y,-4000,4000),"Invalid Threat Meter position")
    Data.Initialize(db)
end

function M:Available() return type(UnitDetailedThreatSituation)=="function" end

function M:CanConfigure()
    if self:InCombat() then
        print("Play The Game Tools: change Threat Meter settings outside combat.")
        return false
    end
    return true
end

-- Placement belongs to Edit Mode; the saved lock flag is kept but no longer read.
local OPTIONS={showPets=true,hideOutOfCombat=true,hideSolo=true,hideNoTarget=true}
function M:SetOption(key,value)
    if not OPTIONS[key] then return false end
    if type(value)~="boolean" then return false end
    self.db[key]=value
    self:Update()
    addon:RefreshSettings()
    return true
end

-- One appearance setting, validated; refused in combat.
function M:SetAppearance(key,value)
    if Data.APPEARANCE[key]==nil then return false end
    local checked=Data.Check(key,value)
    if checked==nil or not self:CanConfigure() then return false end
    self.db.appearance[key]=checked
    self:ApplyStyle()
    addon:RefreshSettings()
    return true
end

-- Reset Appearance: every appearance setting returns to its default. The
-- position, the switches and the Layout Style card are kept.
function M:ResetAppearance()
    if not self:CanConfigure() then return false end
    for key,value in pairs(Data.APPEARANCE) do self.db.appearance[key]=Data.Copy(value) end
    self:ApplyStyle()
    addon:RefreshSettings()
    return true
end

function M:ApplyPosition()
    if not self.frame then return end
    local PM=addon.PositionManager
    if PM.elements.threatMeter then PM:ApplyPosition("threatMeter");return end
    self.frame:ClearAllPoints()
    self.frame:SetPoint("CENTER",UIParent,"CENTER",self.db.x,self.db.y)
end

function M:RegisterPosition()
    if not addon.PositionManager.elements.threatMeter then
        local ok,element=addon.PositionManager:RegisterModuleDisplay("threatMeter",self.frame,self,{
            label="Threat Meter",defaultX=320,defaultY=-120,canDrag=function() return self.active==true end,
            onStyleChanged=function() self:ApplyStyle() end,
            onRegistered=function(registered) registered.editMode=self.active==true;self:Update();addon.PositionManager:RefreshSelection() end})
        if ok then element.editMode=self.active==true end
    end
    self:RegisterTextPositions()
end
-- Every display: is it registered with Layout? Edit Mode places all three
-- while the module is on, including displays that are turned off, at full
-- strength (only their own opacity settings change that).
local DISPLAYS={meter="threatMeter",text="threatWarningText",rank="threatRank"}
function M:PositionsRegistered()
    for _,id in pairs(DISPLAYS) do if not addon.PositionManager.elements[id] then return false end end
    return true
end
function M:RefreshEditFlags()
    for kind,id in pairs(DISPLAYS) do
        local element=addon.PositionManager.elements[id]
        if element then element.editMode=self.active==true end
    end
end

function M:StopDrag()
    if addon.PositionManager.elements.threatMeter then addon.PositionManager:StopDragging("threatMeter") end
end

function M:CreateFrame()
    if self.frame then return end
    local f=addon.ThreatMeterDisplay.Create(UIParent,"PlayTheGameToolsThreatMeterFrame")
    self.frame=f
    f:Hide();f:SetFrameStrata("MEDIUM");f:SetClampedToScreen(true)
    -- Position Manager owns dragging; the meter itself never takes the mouse.
    f:EnableMouse(false)
    self.elapsed=0
    -- Threat events fire in bursts and miss some group members, so the list is
    -- refreshed on a fixed interval, but only while a target is being shown.
    -- A separate driver keeps the meter's own OnUpdate free for dragging.
    self.driver=CreateFrame("Frame",nil,f)
    self.poll=function(_,elapsed)
        self.elapsed=self.elapsed+elapsed
        if self.elapsed>=self.UPDATE_INTERVAL then self.elapsed=0;self:Update() end
    end
    f:SetScript("OnEvent",function() self:Update() end)
    -- Drawn and placed before Position Manager registration (OnEnable).
    self:CreateTextFrames()
    self:ApplyStyle(true)
    self:ApplyPosition()
    addon.Media:RegisterFontListener(self,function(module) module:ApplyStyle() end)
end

-- The page's appearance, scaled by Layout's Style card: Text size rescales
-- every label, Background hides the panel, header and outline (the bars stay).
function M:ApplyStyle(skipUpdate)
    local f=self.frame
    if not f then return end
    local PM=addon.PositionManager
    local a=self.db.appearance
    addon.ThreatMeterDisplay.Layout(f,a,function(size) return PM:StyleFontSize("threatMeter",size) end,PM:StyleBackground("threatMeter"))
    if not self:InCombat() then f:SetFrameStrata(a.strata) end
    self:LayoutTexts()
    self:RefreshEditFlags()
    if addon.editMode then PM:RefreshSelection() end
    if not skipUpdate then self:Update() end
end

function M:SetPolling(enabled)
    local driver=self.driver
    if not driver then return end
    local current=driver:GetScript("OnUpdate")
    if enabled and not current then self.elapsed=0;driver:SetScript("OnUpdate",self.poll)
    elseif not enabled and current then driver:SetScript("OnUpdate",nil) end
end

-- Forever can return secret values field by field. A secret is never compared
-- or tested; a secret hostility answer is treated as "possibly hostile".
function M:HasTarget()
    if not Truthy(UnitExists,"target") or Truthy(UnitIsDeadOrGhost,"target") then return false end
    local hostile=Call(UnitCanAttack,"player","target")
    return not Public(hostile) or hostile==true
end

function M:InGroup()
    if Truthy(IsInRaid) then return true end
    local party=Call(GetNumSubgroupMembers)
    return Number(party,1,4) and true or false
end

-- Units in the player's group (and their pets, if enabled), without duplicates.
function M:Units()
    local list,seen={},{}
    local me=Call(UnitGUID,"player")
    if not (Public(me) and type(me)=="string") then me=nil end
    local function Add(unit,owner)
        if not Truthy(UnitExists,unit) then return end
        local guid=Call(UnitGUID,unit)
        if Public(guid) and type(guid)=="string" then
            if seen[guid] then return end
            seen[guid]=true
        else guid=nil end
        list[#list+1]={unit=unit,owner=owner,player=unit=="player" or (me~=nil and guid==me)}
    end
    local pets=self.db.showPets
    if Truthy(IsInRaid) then
        local count=Call(GetNumGroupMembers)
        count=Number(count,0,40) and count or 0
        for i=1,count do
            Add("raid"..i)
            if pets then Add("raidpet"..i,"raid"..i) end
        end
    end
    Add("player");if pets then Add("pet","player") end
    local party=Call(GetNumSubgroupMembers)
    party=Number(party,0,4) and party or 0
    for i=1,party do
        Add("party"..i)
        if pets then Add("partypet"..i,"party"..i) end
    end
    return list
end

local function Name(unit)
    local name=Call(UnitName,unit)
    if Public(name) and type(name)=="string" and name~="" then return name end
    return "Unknown"
end

local function Connected(unit)
    local connected=Call(UnitIsConnected,unit)
    return not Public(connected) or connected~=false
end

local function ClassColor(classFile)
    local c=Public(classFile) and type(classFile)=="string" and addon.GlobalSettings:GetClassColor(classFile)
    return c and {c.r,c.g,c.b} or DEFAULT_COLOR
end

-- One threat row, or nil when the client reports nothing for this unit.
function M:Entry(u)
    if Truthy(UnitIsDeadOrGhost,u.unit) or not Connected(u.unit) then return end
    local tanking,status,scaled,rawPercent,raw=Call(UnitDetailedThreatSituation,u.unit,"target")
    local hidden=not Public(tanking) or not Public(status) or not Public(scaled) or not Public(raw)
    if not Number(status,0,3) then
        status=Call(UnitThreatSituation,u.unit,"target")
        hidden=hidden or not Public(status)
    end
    local e={tanking=Public(tanking) and tanking==true,
        status=Number(status,0,3) and status or nil,
        percent=Number(scaled,0,1000) and math.min(100,scaled) or nil,
        raw=Number(raw,0,1e15) and raw or nil,
        -- Threat as a share of the tank's, for the Warning Text. Hidden values are
        -- left out; 255 is the client's cap, not a real share.
        rawPercent=Public(rawPercent) and Number(rawPercent,0,254.9) and rawPercent or nil}
    if not (e.percent or e.status or e.tanking or hidden) then return end
    e.hidden=hidden and not e.percent and not e.status
    e.name=Name(u.unit)
    if u.owner then
        e.name=e.name.." ("..Name(u.owner)..")"
        e.color,e.pet=PET_COLOR,true
    else
        local _,classFile=Call(UnitClass,u.unit)
        e.color=ClassColor(classFile)
    end
    e.unit,e.player=u.unit,u.player
    return e
end

local function Rank(e)
    if e.aggro then return 3 end
    if e.tanking or (e.status or 0)>=2 then return 2 end
    if e.status==1 then return 1 end
    return 0
end

local function Sort(entries)
    -- Raw threat orders melee and ranged correctly; percent is the fallback.
    table.sort(entries,function(a,b)
        local ra,rb=Rank(a),Rank(b)
        if ra~=rb then return ra>rb end
        if (a.raw~=nil)~=(b.raw~=nil) then return a.raw~=nil end
        if a.raw and a.raw~=b.raw then return a.raw>b.raw end
        if (a.percent~=nil)~=(b.percent~=nil) then return a.percent~=nil end
        if a.percent and a.percent~=b.percent then return a.percent>b.percent end
        return a.name<b.name
    end)
    return entries
end

function M:Collect()
    local entries={}
    for _,u in ipairs(self:Units()) do entries[#entries+1]=self:Entry(u) end
    -- The mob's own target holds aggro, when the client exposes it.
    if Truthy(UnitExists,"targettarget") then
        for _,e in ipairs(entries) do
            if Truthy(UnitIsUnit,"targettarget",e.unit) then e.aggro=true;break end
        end
    end
    return Sort(entries)
end

-- Bar fill and label; without a percentage, the threat status is shown instead.
function M.Display(e) return addon.ThreatMeterDisplay.Fill(e) end

-- Sample rows for the preview, Test on Screen and Layout. state comes from
-- PreviewStates (nil: the group sample). Returns entries, title, message.
function M:SampleData(state)
    state=state or {kind="group"}
    if state.kind=="noTarget" then return {},"Threat",MESSAGES.noTarget end
    local me=Call(UnitName,"player")
    me=Public(me) and type(me)=="string" and me~="" and me or "You"
    local _,myClass=Call(UnitClass,"player")
    local function You(percent,raw,holding)
        return {name=me,color=ClassColor(myClass),player=true,percent=percent,raw=raw,aggro=holding,status=holding and 3 or 0,
            rawPercent=percent*Data.SAMPLE_PULL_AT/100}
    end
    local title=self.db.appearance.title=="fixed" and "Threat" or Data.TARGET_NAME
    if state.kind=="solo" then return {You(100,250000,true)},title end
    local entries={}
    local tankRaw=Data.SAMPLE_GROUP[1].raw
    local mine=math.max(0,state.self or 78)
    for _,s in ipairs(Data.SAMPLE_GROUP) do
        local e
        if s.player then e=You(math.min(100,mine),math.floor(tankRaw*mine/100),mine>=100)
        else
            e={name=s.owner and (s.name.." ("..s.owner..")") or s.name,percent=s.percent,raw=s.raw,aggro=s.aggro,status=s.status,
                pet=s.owner~=nil,color=s.owner and PET_COLOR or ClassColor(s.class)}
            -- Once you pull, the tank falls just behind you.
            if s.aggro and mine>=100 then e.aggro,e.status,e.percent=false,1,91 end
        end
        entries[#entries+1]=e
    end
    return Sort(entries),title
end

function M:InCombat()
    return Truthy(UnitAffectingCombat,"player") or Truthy(InCombatLockdown)
end

-- Displays that need threat data: the meter, the two texts and the alerts.
function M:WantsData()
    local a=self.db.appearance
    return a.showMeter or a.showText or a.showThreatRank or a.warnFlash or a.warnSound
end

function M:Update()
    local f=self.frame
    if not f then return end
    local hasTarget=self:HasTarget()
    -- Registration needs out-of-combat geometry; retry after a combat start.
    if self.active and not self:PositionsRegistered() and not self:InCombat() then self:RegisterPosition() end
    -- Edit Mode, Preview and Test on Screen reveal the displays so they can be placed.
    local placing=self.editing or self.previewing or self.testing
    local available=self:Available()
    local entries=available and hasTarget and self:Collect() or {}
    -- The visibility switches apply to every display and to the alerts.
    local show=self.active and (placing or not self.db.hideOutOfCombat or self:InCombat()) and (self.editing or self:WantsData()) and true or false
    if show and not placing then
        if self.db.hideSolo and not self:InGroup() then show=false end
        if self.db.hideNoTarget and #entries==0 then show=false end
    end
    self:SetPolling(show and hasTarget and available)
    if not show then
        self.entries={};self.sampleShown=false;self:ResetAlerts();f:Hide();self:UpdateTexts({},false)
        return
    end
    local message,title
    -- Placing with no live threat shows samples at the displays' real size.
    local sample=placing and available and #entries==0
    local drawn=entries
    if sample then
        drawn,title,message=self:SampleData(addon.PreviewStates:Sample(self.id))
    elseif not available then
        message=MESSAGES.unavailable
    elseif hasTarget then
        if #entries==0 then message=MESSAGES.noThreat end
    else
        message=MESSAGES.noTarget
    end
    if not title then
        title=hasTarget and available and self.db.appearance.title~="fixed" and Name("target") or "Threat"
    end
    self.entries,self.sampleShown=entries,sample
    -- Edit Mode also shows a display that is turned off, so it can be placed.
    local meterOn=self.db.appearance.showMeter
    if meterOn or self.editing then
        addon.ThreatMeterDisplay.Render(f,{title=title,message=message,entries=drawn})
        f:Show()
    else
        f:Hide()
    end
    self:UpdateTexts(drawn,true,placing,self.editing)
    if sample then self:ResetAlerts() else self:CheckAlerts(entries) end
end
-- PreviewStates redraws an on-screen sample through Render.
function M:Render() self:Update() end
function M:IsSimulationVisible()
    if not (self.frame and self.sampleShown and (self.testing or self.editing or self.previewing)) then return false end
    if self.frame:IsShown() then return true end
    for _,text in pairs(self.texts or {}) do if text:IsShown() then return true end end
    return false
end

-- Test on Screen: the sample meter at its saved place, from the settings preview.
function M:SetTestDisplay(enabled)
    if enabled and (not self.active or self:InCombat() or addon.editMode or addon:SettingsPage()~=self.id) then return false end
    self.testing=enabled and true or false
    self:Update()
    addon:RefreshSettings()
    return true
end

function M:OnConfigClosed()
    addon.PreviewStates:Stop(self.id)
    if self.testing then self:SetTestDisplay(false) end
end

local EVENTS={"PLAYER_TARGET_CHANGED","GROUP_ROSTER_UPDATE","UNIT_PET",
    "PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","PLAYER_ENTERING_WORLD"}

function M:OnInitialize()
    self.Initialize(self.db)
    self.entries={}
end

function M:OnEnable()
    if self.active then return end
    self.active=true
    self:CreateFrame()
    -- Tolerate events the Forever client may not define.
    for _,event in ipairs(EVENTS) do pcall(self.frame.RegisterEvent,self.frame,event) end
    self:Update()
    self:RegisterPosition()
end

function M:SetEditMode(enabled)
    if enabled then self.testing=false end
    self.editing=enabled and self.active or false
    self:RefreshEditFlags()
    self:Update()
end
function M:SetPreviewMode(enabled) self.previewing=enabled and self.active or false;self:Update() end

function M:OnDisable()
    self.active,self.editing,self.previewing,self.testing=false,false,false,false
    if not self.frame then return end
    self:StopDrag()
    self.frame:UnregisterAllEvents()
    self:RefreshEditFlags()
    self:Update()
end
