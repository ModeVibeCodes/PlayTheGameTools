"""Threat Meter appearance: defaults that keep the old geometry, rows and
order, bar and name colors, value formats, custom palette, visibility switches,
samples in Layout and the preview, the warning threshold, sound and screen
flash with their cooldown, Reset Appearance, profile validation and the
settings page with its tabs and preview (mock only; not native rendering,
sound or flash acceptance)."""
from harness import load

lua, _ = load()
lua.execute(r'''
local M,V,Data=addon.ThreatMeter,addon.ThreatMeterDisplay,addon.ThreatMeterData
local function Near(a,b) return math.abs(a-b)<1e-6 end
local function Same(a,b) for i=1,3 do if not Near(a[i],b[i]) then return false end end;return true end
local sounds={}
SOUNDKIT={RAID_WARNING=8959}
function PlaySound(id,channel) sounds[#sounds+1]={id,channel};return true end
-- A party of three on a Boar: you, a mage and a priest; the mage's threat is set per check.
local units={player={'Fixture','WARRIOR'},party1={'Ally','MAGE'},party2={'Healer','PRIEST'},target={'Boar'}}
local threat={player={false,1,80,80,8000},party1={true,3,100,100,10000},party2={false,0,30,30,3000}}
function UnitExists(u) return units[u]~=nil end
function UnitGUID(u) return 'GUID-'..u end
function UnitName(u) return units[u] and units[u][1] end
function UnitClass(u) local x=units[u];return x and x[1],x and x[2] end
function UnitCanAttack(_,u) return u=='target' end
function UnitIsDeadOrGhost() return false end
function IsInRaid() return false end
function GetNumSubgroupMembers() return 2 end
function UnitDetailedThreatSituation(u) local t=threat[u];if t then return t[1],t[2],t[3],t[4],t[5] end end
RAID_CLASS_COLORS={WARRIOR={r=0.78,g=0.61,b=0.43},MAGE={r=0.41,g=0.8,b=0.94},PRIEST={r=1,g=1,b=1},DRUID={r=1,g=0.49,b=0.04}}

local a=M.db.appearance
for key,value in pairs(Data.APPEARANCE) do
 if type(value)=='table' then assert(Same(a[key],value),'default '..key) else assert(a[key]==value,'default '..key) end
end
addon:SetModuleEnabled('threatMeter',true)
local f=M.frame
-- The old geometry: 220 wide, header 22, rows 18 high, 2 apart, bars from x=8.
assert(f.width==220 and #f.rows==10 and f.height==22+1+8+3*18+2*2)
local _,_,_,x,y=f.rows[1]:GetPoint(1);assert(x==8 and y==-27 and f.rows[1].width==208)
local _,_,_,_,y2=f.rows[2]:GetPoint(1);assert(y2==-47)
assert(f.rows[1].nameText:GetText()=='Ally' and f.rows[2].nameText:GetText()=='Fixture' and f.rows[2].percentText:GetText()=='80%')
assert(Same(f.rows[1].statusBarColor,{0.41,0.8,0.94}) and Near(f.rows[1].statusBarColor[4],0.7) and Near(f.rows[2].statusBarColor[4],0.9))

-- Layout settings.
assert(M:SetAppearance('width',300) and f.width==300 and f.rows[1].width==300-8-4)
assert(M:SetAppearance('barHeight',24) and M:SetAppearance('barSpacing',4) and f.rows[1].height==24)
_,_,_,_,y2=f.rows[2]:GetPoint(1);assert(y2==-(23+4+28))
assert(M:SetAppearance('showHeader',false) and not f.title:IsShown() and not f.header:IsShown())
_,_,_,_,y=f.rows[1]:GetPoint(1);assert(y==-4,'rows start at the top without a header')
assert(M:SetAppearance('showHeader',true))
assert(M:SetAppearance('maxRows',2) and f.rows[1]:IsShown() and f.rows[2]:IsShown() and not f.rows[3]:IsShown())
threat.player={false,0,20,20,2000};M:Update()
assert(f.rows[2].nameText:GetText()=='Healer','you dropped out of the top two')
assert(M:SetAppearance('alwaysShowSelf',true) and f.rows[2].nameText:GetText()=='Fixture','your row is kept')
threat.player={false,1,80,80,8000}
assert(M:SetAppearance('fixedHeight',true) and M:SetAppearance('maxRows',5))
assert(f.height==23+8+5*24+4*4,'space kept for five rows')
assert(M:SetAppearance('order','bottom'))
_,_,_,_,y=f.rows[1]:GetPoint(1);assert(y==-(23+4+4*28),'highest in the bottom slot of the kept space')
assert(not M:SetAppearance('maxRows','many') and not M:SetAppearance('order','sideways') and not M:SetAppearance('bogus',1))

-- Bars, names and values.
assert(M:SetAppearance('barColorMode','single') and M:SetAppearance('barColor',{0.1,0.2,0.3}) and Same(f.rows[1].statusBarColor,{0.1,0.2,0.3}))
assert(M:SetAppearance('barColorMode','threat') and Same(f.rows[1].statusBarColor,V.ThreatColor(100)))
assert(Same(V.ThreatColor(0),{0.32,0.78,0.34}) and Same(V.ThreatColor(100),{0.92,0.27,0.22}))
assert(M:SetAppearance('selfAlpha',0.5) and Near(f.rows[2].statusBarColor[4],0.5))
assert(M:SetAppearance('valueFormat','threat') and f.rows[1].percentText:GetText()=='100')
assert(V.Amount(1850000)=='18.5k' and V.Amount(250000000)=='2.5m')
assert(M:SetAppearance('valueFormat','both') and f.rows[2].percentText:GetText()=='80  80%')
assert(M:SetAppearance('valueFormat','none') and not f.rows[1].percentText:IsShown())
assert(M:SetAppearance('showRank',true) and f.rows[1].nameText:GetText()=='1. Ally')
assert(M:SetAppearance('nameColorMode','class') and Same(f.rows[1].nameText.color,{0.41,0.8,0.94}))
assert(M:SetAppearance('font','chat') and f.rows[1].nameText.font[1]==addon.Media.chatFont)
assert(M:SetAppearance('outline','thick') and f.title.font[3]=='THICKOUTLINE')
assert(M:SetAppearance('nameSize',15) and f.rows[1].nameText.font[2]==15)
assert(not M:SetAppearance('font','media:') and not M:SetAppearance('nameSize','x') and a.nameSize==15)
assert(M:SetAppearance('showStripe',false) and not f.rows[2].edge:IsShown())
_,_,_,x=f.rows[1]:GetPoint(1);assert(x==4,'no gutter without the marker')

-- Colors: theme or custom.
assert(M:SetAppearance('palette','custom') and M:SetAppearance('backgroundColor',{0.5,0,0}))
assert(Same(f.background.vertexColor,{0.5,0,0}) and Near(f.background.vertexColor[4],0.94))
assert(M:SetAppearance('borderStyle','none') and not f.border.edges[1]:IsShown())

-- Reset Appearance.
assert(M:ResetAppearance())
for key,value in pairs(Data.APPEARANCE) do
 if type(value)=='table' then assert(Same(a[key],value),'reset '..key) else assert(a[key]==value,'reset '..key) end
end
assert(f.width==220 and f.rows[1].nameText:GetText()=='Ally')

-- Warnings: threshold, sound, flash, cooldown; live threat only.
assert(f.rows[2].warn==false,'80% is under the default 90%')
assert(M:SetAppearance('warnThreshold',75) and f.rows[2].warn and f.rows[2].warnFrame:IsShown())
assert(Same(f.rows[2].edge.color,M.WARN_COLOR))
assert(#sounds==0 and not M.flashFrame,'no sound or flash unless chosen')
assert(M:SetAppearance('warnThreshold',90) and M:SetAppearance('warnSound',true) and M:SetAppearance('warnFlash',true))
assert(M:SetAppearance('warnColor',{1,0,1}))
threat.player[3]=95;M:Update()
assert(#sounds==1 and sounds[1][1]==8959 and sounds[1][2]=='Master','one warning sound')
assert(M.flashFrame and M.flashFrame:IsShown() and M.flashFrame:GetScript('OnUpdate'),'flash running')
assert(Same(f.rows[2].warnOutline.edges[1].color,{1,0,1}),'warning color')
Advance(1);assert(not M.flashFrame:IsShown() and not M.flashFrame:GetScript('OnUpdate'),'flash fades out')
M:Update();assert(#sounds==1,'still above: no repeat')
threat.player[3]=60;M:Update();threat.player[3]=95;M:Update()
assert(#sounds==1,'crossing again inside the cooldown stays quiet')
testClock=testClock+10;threat.player[3]=60;M:Update();threat.player[3]=95;M:Update()
assert(#sounds==2,'after the cooldown it warns again')
assert(M:SetAppearance('warnOnAggro',true))
testClock=testClock+10;threat.player={true,3,100,100,12000};threat.party1={false,1,90,90,9000};M:Update()
assert(#sounds==3,'taking aggro warns too')
assert(not M:SetAppearance('warnSoundName','loud') and not M:SetAppearance('warnChannel','Master'))
-- Without a channel argument the plain call still plays.
local strict=PlaySound;PlaySound=function(id,channel) assert(channel==nil);sounds[#sounds+1]={id};return true end
assert(M:PlayWarningSound() and #sounds==4 and sounds[4][2]==nil,'fallback without a channel');PlaySound=strict
assert(M:PlayWarningSound() and #sounds==5,'Test Sound')

-- Visibility switches.
assert(M:SetOption('hideNoTarget',true));units.target=nil;FireEvent('PLAYER_TARGET_CHANGED')
assert(not f:IsShown(),'hidden without threat')
assert(M:SetOption('hideNoTarget',false) and f:IsShown() and f.empty:GetText()==M.MESSAGES.noTarget)
function GetNumSubgroupMembers() return 0 end
assert(M:SetOption('hideSolo',true) and not f:IsShown(),'hidden when solo')
function GetNumSubgroupMembers() return 2 end
assert(M:SetOption('hideSolo',false))

-- Layout shows samples at the meter's real size when there is no threat; samples never warn.
local count=#sounds
assert(addon:SetEditMode(true) and f:IsShown() and M.sampleShown and #M.entries==0)
assert(f.title:GetText()==Data.TARGET_NAME and f.rows[5]:IsShown() and not f.rows[6]:IsShown())
assert(M:IsSimulationVisible())
addon.PreviewStates.states.threatMeter='warning';M:Update()
assert(#sounds==count,'a sample never alerts')
addon.PreviewStates.states.threatMeter='default'
addon:SetEditMode(false)
assert(not M.sampleShown)

-- Profiles: bad appearance values are refused.
local profile=addon.ProfileCodec.Copy(addon.db)
assert(addon.ProfileValidation:Validate(profile).modules.threatMeter.appearance.warnSound==true)
profile.modules.threatMeter.appearance.barHeight=400
assert(addon.ProfileValidation:Validate(profile)==nil,'out-of-range bar height refused')
profile.modules.threatMeter.appearance.barHeight=18;profile.modules.threatMeter.appearance.palette='neon'
assert(addon.ProfileValidation:Validate(profile)==nil,'unknown palette refused')

-- In combat the page's settings wait.
testCombat=true;assert(not M:SetAppearance('width',250) and not M:ResetAppearance());testCombat=false

-- The settings page: six tabs, rows, preview and its sample buttons.
units.target={'Boar'}
addon:ToggleConfig();addon:SelectConfigPage('threatMeter')
local page=M.page
assert(page.tabStrip and #page.tabStrip.buttons==6 and page.selectedTab=='general')
assert(page.threatControls.showPets and page.threatControls.hideSolo)
local c=page.styleControls
for _,key in ipairs({'Rows:Max Rows','Bars:Bar Texture','Bar Colors:Bar Colors','Font:Font','Text Content:Value Shows',
 'Colors:Colors','Background and Border:Border Style','Close to Pulling:Warning Threshold','Sound:Sound',
 'Screen Flash:Flash Strength','Repeat:Warning Cooldown','Reset:Reset Appearance'}) do assert(c[key],'control '..key) end
local view=page.configPreview
view:Refresh()
assert(view.meter.title:GetText()==Data.TARGET_NAME and view.meter.rows[3]:IsShown() and #view.meter.rows==3,'preview shows the group sample, three bars at most')
local w,h=M:GetPreviewSize(view);assert(w>=200 and h<=108,'a small preview')
assert(M:SetAppearance('barHeight',30));view:Refresh();assert(view.meter.rows[1].height==30,'preview follows the page')
local solo=page.previewStateButtons.solo
solo:GetScript('OnClick')(solo)
assert(addon.PreviewStates:Mode('threatMeter')=='solo' and solo.selected)
view:Refresh();assert(view.meter.rows[1]:IsShown() and not view.meter.rows[2]:IsShown(),'solo sample')
local none=page.previewStateButtons.noTarget
none:GetScript('OnClick')(none);view:Refresh()
assert(view.meter.empty:GetText()==M.MESSAGES.noTarget and not view.meter.rows[1]:IsShown())
none:GetScript('OnClick')(none);assert(addon.PreviewStates:Mode('threatMeter')=='default')
-- Animated: your threat climbs past the tank's.
assert(addon.PreviewStates:SetPreviewMode('threatMeter','animated'))
addon.PreviewStates.phases.threatMeter=8;view:Refresh()
local mine;for _,bar in ipairs(view.meter.rows) do if bar:IsShown() and bar.nameText:GetText()=='Fixture' then mine=bar end end
assert(mine and mine.value==100,'you pulled in the climbing sample')
addon.PreviewStates:Stop('threatMeter')
-- Search finds a Warning row and opens its tab.
for _,entry in ipairs(page.searchEntries) do if entry.label=='Warning Cooldown' then page:Reveal(entry) end end
assert(page.selectedTab=='warning')
''')
