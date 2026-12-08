local _,addon=...
if not addon.Edition or addon.Edition.name~="Forever" then return end
-- Threat warnings beyond the red stripe and frame: an optional sound and an
-- optional soft glow from the screen's edges. With Flash Mode on One Color both
-- fire when your threat crosses the Warning Threshold; with Threat Windows each
-- window (a From % and a color) fires when your threat climbs into it. With
-- Also Warn When You Pull, taking aggro fires too. Live threat only: previews
-- and Layout samples never alert. Plain frames and sounds, so this is safe in
-- combat.
local M=addon.ThreatMeter
local Data=addon.ThreatMeterData
local RISE=0.18

function M:ResetAlerts()
    self.alertWarned,self.alertAggro,self.alertLevel=false,false,0
end

-- The enabled windows, lowest From first: {{index=, from=, color=}, ...}.
function M:FlashWindows()
    local a,list=self.db.appearance,{}
    for i=1,Data.WINDOWS do
        if a["flashWindow"..i.."On"] then
            list[#list+1]={index=i,from=a["flashWindow"..i.."From"],color=a["flashWindow"..i.."Color"]}
        end
    end
    table.sort(list,function(x,y) if x.from~=y.from then return x.from<y.from end;return x.index<y.index end)
    return list
end

-- The highest window your threat has reached (its place in FlashWindows), or 0.
local function Level(windows,fill)
    local level=0
    for i,window in ipairs(windows) do if fill>=window.from then level=i end end
    return level
end

-- One alert: sound and/or flash, at most once per Warning Cooldown per key.
function M:Alert(key,color,now)
    local a=self.db.appearance
    if not (a.warnSound or a.warnFlash) then return false end
    self.alertTimes=self.alertTimes or {}
    local last=self.alertTimes[key]
    if last and now-last<a.warnCooldown then return false end
    self.alertTimes[key]=now
    if a.warnSound then self:PlayWarningSound() end
    if a.warnFlash then self:Flash(color) end
    return true
end

-- Called after each live draw with the sorted entries.
function M:CheckAlerts(entries)
    local a=self.db.appearance
    local V=addon.ThreatMeterDisplay
    local mine
    for _,e in ipairs(entries) do if e.player then mine=e;break end end
    local holding=mine~=nil and V.Holding(mine) or false
    local aggro=a.warnOnAggro and holding and not self.alertAggro
    self.alertAggro=holding
    local now=GetTime()
    if a.flashMode=="windows" then
        local windows=self:FlashWindows()
        local level=(mine and not holding) and Level(windows,(V.Fill(mine))) or 0
        local previous=self.alertLevel or 0
        self.alertLevel=level
        if aggro then return self:Alert("aggro",a.flashAggroColor,now) end
        -- Climbing into a higher window always fires (its own cooldown aside);
        -- staying in one fires again only with Keep Flashing in a Window.
        if level>0 and (level>previous or a.flashRepeat) then
            local window=windows[level]
            return self:Alert("window"..window.index,window.color,now)
        end
        return false
    end
    local warned=mine~=nil and V.Warns(mine,a)
    local fire=(warned and not self.alertWarned) or aggro
    self.alertWarned=warned
    if not fire then return false end
    return self:Alert("warning",a.flashColor,now)
end

function M:PlayWarningSound()
    return addon.Media:PlaySoundKey(self.db.appearance.warnSoundName)
end

-- The glow: one soft white strip per screen edge (Media key ThreatEdgeGlow),
-- tinted with the flash color. Each strip fades to nothing toward the centre
-- along a smooth curve; where two meet, their blend makes a rounded corner.
-- texCoord turns the strip (opaque at its left) to face each edge.
local EDGES={
    {points={"TOPLEFT","BOTTOMLEFT"},side="width",coords={0,1,0,1}},
    {points={"TOPRIGHT","BOTTOMRIGHT"},side="width",coords={1,0,0,1}},
    {points={"TOPLEFT","TOPRIGHT"},side="height",coords={0,0,1,0,0,1,1,1}},
    {points={"BOTTOMLEFT","BOTTOMRIGHT"},side="height",coords={1,0,0,0,1,1,0,1}},
}
function M:FlashFrame()
    if self.flashFrame then return self.flashFrame end
    local frame=CreateFrame("Frame",nil,UIParent)
    frame:SetAllPoints(UIParent);frame:SetFrameStrata("FULLSCREEN");frame:EnableMouse(false);frame:Hide()
    frame.glows={}
    for i,edge in ipairs(EDGES) do
        local glow=frame:CreateTexture(nil,"ARTWORK")
        addon.Media:ApplyTexture(glow,"ThreatEdgeGlow")
        glow:SetTexCoord(unpack(edge.coords))
        glow:SetBlendMode("BLEND")
        glow:SetPoint(edge.points[1]);glow:SetPoint(edge.points[2])
        glow.side=edge.side
        frame.glows[i]=glow
    end
    self.flashFrame=frame
    return frame
end

-- One flash in color (the flash color by default): Pulses soft rises and
-- fades over Flash Duration (milliseconds), up to Flash Strength. A new flash restarts it.
function M:Flash(color)
    local a=self.db.appearance
    color=color or a.flashColor
    local frame=self:FlashFrame()
    for _,glow in ipairs(frame.glows) do
        if glow.side=="width" then glow:SetWidth(a.flashSize) else glow:SetHeight(a.flashSize) end
        glow:SetVertexColor(color[1],color[2],color[3],1)
    end
    frame.color=color
    local peak,duration,pulses,elapsed=a.flashOpacity,a.flashDuration/1000,a.flashPulses,0
    local each=duration/pulses
    frame:SetAlpha(0);frame:Show()
    frame:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt
        if elapsed>=duration then frame:SetScript("OnUpdate",nil);frame:Hide();return end
        local t=(elapsed%each)/each
        -- A quick rise, then an eased fade.
        local level=t<RISE and t/RISE or (1-(t-RISE)/(1-RISE))^2
        frame:SetAlpha(peak*level)
    end)
    return true
end
