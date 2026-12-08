local _,addon=...
if not addon.Edition or addon.Edition.name~="Forever" then return end
-- Threat warnings beyond the red stripe and frame: an optional sound and an
-- optional flash at the screen's edges. Both fire when your threat crosses the
-- Warning Threshold (and, with Warn When You Pull, when you take aggro), at
-- most once per Warning Cooldown, from live threat only: previews and Layout
-- samples never alert. Plain frames and sounds, so this is safe in combat.
local M=addon.ThreatMeter
local FLAT="Interface\\Buttons\\WHITE8X8"
local EDGE,RISE,FALL=150,0.12,0.7

function M:ResetAlerts()
    self.alertWarned,self.alertAggro=false,false
end

-- Called after each live draw with the sorted entries.
function M:CheckAlerts(entries)
    local a=self.db.appearance
    local mine
    for _,e in ipairs(entries) do if e.player then mine=e;break end end
    local V=addon.ThreatMeterDisplay
    local warned=mine~=nil and V.Warns(mine,a)
    local holding=mine~=nil and (mine.aggro or mine.tanking or (mine.status or 0)>=2) or false
    local fire=(warned and not self.alertWarned) or (a.warnOnAggro and holding and not self.alertAggro)
    self.alertWarned,self.alertAggro=warned,holding
    if not fire or not (a.warnSound or a.warnFlash) then return false end
    local now=GetTime()
    if self.lastAlert and now-self.lastAlert<a.warnCooldown then return false end
    self.lastAlert=now
    if a.warnSound then self:PlayWarningSound() end
    if a.warnFlash then self:Flash() end
    return true
end

function M:PlayWarningSound()
    return addon.Media:PlaySoundKey(self.db.appearance.warnSoundName)
end

-- Four soft bands along the screen's edges, fading from the edge inward.
-- The gradient uses the client's SetGradient(orientation, min, max) with
-- CreateColor (as Shared/Kit/Pages.lua does); without it the bands are flat.
local function Band(frame,points,orientation,outer)
    local texture=frame:CreateTexture(nil,"BACKGROUND")
    texture:SetTexture(FLAT)
    texture:SetPoint(points[1]);texture:SetPoint(points[2])
    if orientation=="VERTICAL" then texture:SetHeight(EDGE) else texture:SetWidth(EDGE) end
    texture.orientation,texture.outerFirst=orientation,outer
    return texture
end

function M:FlashFrame()
    if self.flashFrame then return self.flashFrame end
    local frame=CreateFrame("Frame",nil,UIParent)
    frame:SetAllPoints(UIParent);frame:SetFrameStrata("FULLSCREEN");frame:EnableMouse(false);frame:Hide()
    -- outerFirst: the band's opaque side is its min color (bottom or left).
    frame.bands={
        Band(frame,{"TOPLEFT","TOPRIGHT"},"VERTICAL",false),
        Band(frame,{"BOTTOMLEFT","BOTTOMRIGHT"},"VERTICAL",true),
        Band(frame,{"TOPLEFT","BOTTOMLEFT"},"HORIZONTAL",true),
        Band(frame,{"TOPRIGHT","BOTTOMRIGHT"},"HORIZONTAL",false),
    }
    self.flashFrame=frame
    return frame
end

local function PaintBand(texture,color)
    local solid,clear=CreateColor and CreateColor(color[1],color[2],color[3],1),CreateColor and CreateColor(color[1],color[2],color[3],0)
    local ok=solid and texture.SetGradient and pcall(texture.SetGradient,texture,texture.orientation,
        texture.outerFirst and solid or clear,texture.outerFirst and clear or solid)
    if ok then texture:SetVertexColor(1,1,1,1) else texture:SetColorTexture(color[1],color[2],color[3],0.5) end
end

-- One flash: a quick rise, then a slower fade. A new flash restarts it.
function M:Flash()
    local a=self.db.appearance
    local frame=self:FlashFrame()
    for _,band in ipairs(frame.bands) do PaintBand(band,a.flashColor) end
    local peak,elapsed=a.flashOpacity,0
    frame:SetAlpha(0);frame:Show()
    frame:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt
        if elapsed>=RISE+FALL then frame:SetScript("OnUpdate",nil);frame:Hide();return end
        frame:SetAlpha(peak*(elapsed<RISE and elapsed/RISE or 1-(elapsed-RISE)/FALL))
    end)
    return true
end
