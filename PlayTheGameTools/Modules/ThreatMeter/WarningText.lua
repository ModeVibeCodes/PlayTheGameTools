local _,addon=...
if not addon.Edition or addon.Edition.name~="Forever" then return end
-- Warning Text and Threat Rank: two small texts, each its own Layout display
-- with its own place, shown or hidden on its own. Warning Text tells you where
-- you pull aggro ("You pull at 130%") or how much threat you have left; Threat
-- Rank is your place in the meter's order. With Reactive colors both turn red
-- close to pulling, yellow while you are in the top ranks, green otherwise (or
-- hide). Plain frames only, so they update, show and hide in combat.
--
-- The numbers come from the client's UnitDetailedThreatSituation for you:
-- scaledPercentage (100 = you pull), rawPercentage (your threat as a share of
-- the tank's) and rawThreat. Your pull point as a share of the tank's threat
-- is rawPercentage*100/scaledPercentage: about 110% in melee range and 130%
-- at range, as the client decides. Hidden (secret) values show nothing.
local M=addon.ThreatMeter
local TX={}
addon.ThreatMeterText=TX
TX.ELEMENTS={text="threatWarningText",rank="threatRank"}
TX.LABELS={text="Threat Warning Text",rank="Threat Rank"}
TX.SHOW={text="showText",rank="showThreatRank"}
TX.FRAMES={text="PlayTheGameToolsThreatWarningTextFrame",rank="PlayTheGameToolsThreatRankFrame"}
TX.POSITIONS={text={0,200},rank={0,168}}
TX.KINDS={"text","rank"}
local PULSE_PERIOD=1

-- Pure: how far your entry is from pulling. nil when the client gives no
-- usable percentage; {aggro=true} while you hold aggro.
function TX.Pull(e)
    if not e then return nil end
    if addon.ThreatMeterDisplay.Holding(e) then return {aggro=true} end
    local p=e.percent
    if type(p)~="number" or p<=0 then return nil end
    local info={percentLeft=math.max(0,100-p)}
    if type(e.rawPercent)=="number" and e.rawPercent>0 then info.pullAt=e.rawPercent*100/p end
    if type(e.raw)=="number" then info.threatLeft=math.max(0,e.raw*(100/p-1)) end
    return info
end

local function Percent(value) return string.format("%d%%",math.floor(value+0.5)) end
-- The Warning Text wording for Text Shows; nil shows nothing.
function TX.PullText(info,a)
    if not info then return nil end
    if info.aggro then return "You have aggro" end
    local V=addon.ThreatMeterDisplay
    local percentLeft=Percent(info.percentLeft).." until you pull"
    local left=info.threatLeft and (V.Amount(info.threatLeft).." until you pull") or percentLeft
    local at=info.pullAt and ("You pull at "..Percent(info.pullAt))
    if a.textShows=="percentLeft" then return percentLeft end
    if a.textShows=="threatLeft" then return left end
    if a.textShows=="pullAtLeft" and at and info.threatLeft then return at.." ("..V.Amount(info.threatLeft).." left)" end
    return at or left
end

-- Your place in the sorted entries: rank, count and your entry.
function TX.Rank(entries)
    for i,e in ipairs(entries or {}) do if e.player then return i,#entries,e end end
end
local function Ordinal(n)
    local tens=n%100
    if tens>=11 and tens<=13 then return n.."th" end
    return n..(({"st","nd","rd"})[n%10] or "th")
end
function TX.RankText(rank,count,a)
    if a.rankFormat=="slash" then return rank.." / "..count end
    if a.rankFormat=="hash" then return "#"..rank end
    if a.rankFormat=="ordinal" then return Ordinal(rank) end
    return "Rank "..rank.." of "..count
end

-- "red" at or above Red From (or holding aggro), "yellow" within the top
-- Yellow ranks, "green" otherwise.
function TX.Reaction(e,rank,a)
    local V=addon.ThreatMeterDisplay
    if V.Holding(e) then return "red" end
    local fill=V.Fill(e)
    if fill>=a.textRedFrom then return "red" end
    if rank and rank<=a.textYellowRank then return "yellow" end
    return "green"
end
function TX.Color(level,a)
    if a.textColorMode=="single" then return a.textColor end
    return level=="red" and a.textRed or level=="yellow" and a.textYellow or a.textGreen
end

-- What one display shows for the sorted entries: text, color and whether it
-- pulses; nil hides it. force (placing it in Layout or a preview) ignores the
-- hide rules so the display can always be seen.
function TX.Content(kind,entries,a,force)
    local rank,count,mine=TX.Rank(entries)
    if not mine then return nil end
    local holding=addon.ThreatMeterDisplay.Holding(mine)
    if not force and holding and ((kind=="rank" and a.rankHideOnAggro) or (kind=="text" and a.textHideOnAggro)) then return nil end
    local level=TX.Reaction(mine,rank,a)
    if not force and level=="green" and a.textColorMode=="reactive" and a.textBelow=="hide" then return nil end
    local text
    if kind=="rank" then text=TX.RankText(rank,count,a) else text=TX.PullText(TX.Pull(mine),a) end
    if not text then return nil end
    return text,TX.Color(level,a),a.textPulse and level=="red" and not holding or false
end

function TX.Create(parent,name)
    local f=CreateFrame("Frame",name,parent)
    f:SetSize(200,30);f:EnableMouse(false)
    f.text=f:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    f.text:SetAllPoints();f.text:SetWordWrap(false)
    -- The pulse runs on a child so the display's own scripts stay free for Layout.
    f.pulseDriver=CreateFrame("Frame",nil,f)
    return f
end

-- kind: "text" or "rank". sizeOf(base) applies Layout's Text size.
function TX.Layout(f,a,kind,sizeOf)
    local size=(sizeOf or function(v) return v end)(kind=="rank" and a.rankSize or a.textSize)
    f.kind=kind
    addon.ThreatMeterDisplay.Font(f.text,a.textFont,a.textOutline,a.textShadow,size)
    f.text:SetJustifyH(a.textJustify)
    -- Wide enough for the longest wording at this size.
    f:SetSize(math.floor(size*(kind=="rank" and 8 or 16)+0.5),math.floor(size*1.5+0.5))
end

function TX.SetPulse(f,on)
    on=on and true or false
    if f.pulsing==on then return end
    f.pulsing=on
    if not on then f.pulseDriver:SetScript("OnUpdate",nil);f.text:SetAlpha(1);return end
    local t=0
    f.pulseDriver:SetScript("OnUpdate",function(_,dt)
        t=(t+dt)%PULSE_PERIOD
        f.text:SetAlpha(0.55+0.45*(0.5+0.5*math.cos(t/PULSE_PERIOD*2*math.pi)))
    end)
end

-- Draws one display; text=nil hides it. Returns whether it shows.
function TX.Render(f,text,color,pulse,opacity)
    if not text then TX.SetPulse(f,false);f:Hide();return false end
    f.text:SetText(text)
    f.text:SetTextColor(color[1],color[2],color[3],opacity or 1)
    TX.SetPulse(f,pulse)
    f:Show()
    return true
end

-- The live displays ---------------------------------------------------------------

function M:CreateTextFrames()
    if self.texts then return end
    self.texts={}
    for _,kind in ipairs(TX.KINDS) do
        local f=TX.Create(UIParent,TX.FRAMES[kind])
        f:Hide();f:SetFrameStrata("MEDIUM");f:SetClampedToScreen(true)
        f:ClearAllPoints();f:SetPoint("CENTER",UIParent,"CENTER",TX.POSITIONS[kind][1],TX.POSITIONS[kind][2])
        self.texts[kind]=f
    end
    self:LayoutTexts()
end

function M:LayoutTexts()
    if not self.texts then return end
    local PM=addon.PositionManager
    for kind,f in pairs(self.texts) do
        local id=TX.ELEMENTS[kind]
        TX.Layout(f,self.db.appearance,kind,function(size) return PM:StyleFontSize(id,size) end)
    end
end

-- Whether a display is turned on (General → Displays).
function M:DisplayOn(kind)
    if kind=="meter" then return self.db.appearance.showMeter end
    return self.db.appearance[TX.SHOW[kind]]
end

function M:RegisterTextPositions()
    if not self.texts then return end
    local PM=addon.PositionManager
    for _,kind in ipairs(TX.KINDS) do
        local id=TX.ELEMENTS[kind]
        if not PM.elements[id] then
            local ok,element=PM:RegisterModuleDisplay(id,self.texts[kind],self,{db={},label=TX.LABELS[kind],
                defaultX=TX.POSITIONS[kind][1],defaultY=TX.POSITIONS[kind][2],
                canDrag=function() return self.active==true end,
                onStyleChanged=function() self:LayoutTexts();self:Update() end,
                onRegistered=function(registered) registered.editMode=self.active==true;self:Update();PM:RefreshSelection() end})
            if ok then element.editMode=self.active==true end
        end
    end
end

-- Draws both texts from the sorted entries. visible: the module's visibility
-- switches allow displays; force: placing (samples always show); editing:
-- Edit Mode, which also shows a text that is turned off.
function M:UpdateTexts(entries,visible,force,editing)
    if not self.texts then return end
    local a=self.db.appearance
    for kind,f in pairs(self.texts) do
        local text,color,pulse
        local on=a[TX.SHOW[kind]]
        if visible and self.active and (on or editing) then text,color,pulse=TX.Content(kind,entries,a,force) end
        TX.Render(f,text,color,pulse,a.textOpacity)
    end
end
