"""Threat Meter warnings: the Warning Text and Threat Rank displays (pull
point, threat left, rank formats, reactive red/yellow/green colors, hiding,
pulse, Layout registration and samples), independent display switches, the
soft screen-edge glow, Threat Windows (escalation, per-window cooldown, keep
flashing, aggro color), profile validation and the settings page's Warning
and Warning Text tabs (mock only; not native rendering, sound or flash
acceptance)."""
from harness import load

lua, _ = load()
lua.execute(r'''
local M,V,TX,Data=addon.ThreatMeter,addon.ThreatMeterDisplay,addon.ThreatMeterText,addon.ThreatMeterData
local PM=addon.PositionManager
local function Near(a,b) return math.abs(a-b)<1e-6 end
local function Same(a,b) for i=1,3 do if not Near(a[i],b[i]) then return false end end;return true end
local sounds={}
SOUNDKIT={RAID_WARNING=8959}
function PlaySound(id,channel) sounds[#sounds+1]={id,channel};return true end
-- You, a tanking mage and a priest on a Boar. Your rawPercentage (4th value)
-- is your threat as a share of the tank's.
local units={player={'Fixture','WARRIOR'},party1={'Ally','MAGE'},party2={'Healer','PRIEST'},target={'Boar'}}
local threat={player={false,0,80,104,8000},party1={true,3,100,100,10000},party2={false,0,30,39,3000}}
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

-- Pure numbers: pull point, threat left, percent left.
local ranged=TX.Pull({percent=78,rawPercent=101.4,raw=1443000})
assert(Near(ranged.pullAt,130) and Near(ranged.percentLeft,22) and math.abs(ranged.threatLeft-407000)<1)
assert(Near(TX.Pull({percent=80,rawPercent=88}).pullAt,110),'melee range pulls at 110%')
assert(TX.Pull({percent=0,rawPercent=0})==nil and TX.Pull({status=1})==nil,'no percentage, no numbers')
assert(TX.Pull({percent=100,aggro=true}).aggro)
assert(TX.PullText(ranged,a)=='You pull at 130%')
a.textShows='threatLeft';assert(TX.PullText(ranged,a)=='4.1k until you pull')
a.textShows='percentLeft';assert(TX.PullText(ranged,a)=='22% until you pull')
a.textShows='pullAtLeft';assert(TX.PullText(ranged,a)=='You pull at 130% (4.1k left)')
a.textShows='pullAt';assert(TX.PullText({percentLeft=10},a)=='10% until you pull','pull point unknown: percent left')
assert(TX.PullText({aggro=true},a)=='You have aggro' and TX.PullText(nil,a)==nil)
-- Rank wording.
assert(TX.RankText(2,5,a)=='Rank 2 of 5')
a.rankFormat='slash';assert(TX.RankText(2,5,a)=='2 / 5')
a.rankFormat='hash';assert(TX.RankText(2,5,a)=='#2')
a.rankFormat='ordinal'
for n,text in pairs({[1]='1st',[2]='2nd',[3]='3rd',[4]='4th',[11]='11th',[12]='12th',[13]='13th',[21]='21st',[22]='22nd'}) do assert(TX.RankText(n,25,a)==text,text) end
a.rankFormat='of'
-- Reactive: red from 90%, yellow within the top five, green (or hidden) below.
assert(TX.Reaction({percent=95},6,a)=='red' and TX.Reaction({percent=80},5,a)=='yellow' and TX.Reaction({percent=80},6,a)=='green')
assert(TX.Reaction({percent=10,aggro=true},1,a)=='red','holding aggro is red')
local list={} for i=1,6 do list[i]={name='x'..i,percent=50} end
list[6]={name='me',percent=50,player=true,rawPercent=60}
local text,color=TX.Content('rank',list,a)
assert(text=='Rank 6 of 6' and Same(color,a.textGreen))
a.textBelow='hide';assert(TX.Content('rank',list,a)==nil,'hidden below the top ranks')
assert(TX.Content('rank',list,a,true)=='Rank 6 of 6','placing always shows')
a.textBelow='green'
a.textColorMode='single';text,color=TX.Content('text',list,a);assert(Same(color,a.textColor));a.textColorMode='reactive'

-- Off by default: the meter shows, the texts do not.
assert(a.showMeter and not a.showText and not a.showThreatRank)
addon:SetModuleEnabled('threatMeter',true)
local f,warn,rank=M.frame,M.texts.text,M.texts.rank
assert(f:IsShown() and not warn:IsShown() and not rank:IsShown())
assert(PM.elements.threatWarningText and PM.elements.threatRank,'each display has its own Layout place')
assert(PM.elements.threatMeter.editMode and PM.elements.threatWarningText.editMode and PM.elements.threatRank.editMode,'Edit Mode places every display')
assert(PM.elements.threatWarningText.label=='Threat Warning Text' and PM.elements.threatRank.label=='Threat Rank')

-- Live texts: second at 80% of pull, at range (104% of the tank's threat).
assert(M:SetAppearance('showText',true) and M:SetAppearance('showThreatRank',true))
assert(not a.showRank and f.rows[1].nameText:GetText()=='Ally','Threat Rank leaves the rank numbers in the meter alone')
assert(PM.elements.threatWarningText.editMode and PM.elements.threatRank.editMode)
assert(warn:IsShown() and warn.text:GetText()=='You pull at 130%' and Same(warn.text.color,a.textYellow))
assert(rank:IsShown() and rank.text:GetText()=='Rank 2 of 3' and Same(rank.text.color,a.textYellow))
assert(not warn.pulsing,'yellow does not pulse')
threat.player={false,1,95,123.5,9500};M:Update()
assert(Same(warn.text.color,a.textRed) and warn.pulsing and warn.pulseDriver:GetScript('OnUpdate'),'red pulses')
Advance(0.5);assert(warn.text.alpha<1,'the pulse dims')
assert(M:SetAppearance('textPulse',false) and not warn.pulsing and warn.text.alpha==1)
-- 255 is the client's cap, not a share: fall back to threat left.
threat.player={false,0,80,255,8000};M:Update()
assert(warn.text:GetText()=='20 until you pull','2000 threat left, shown divided by 100')
-- A hidden share shows threat left too.
threat.player={false,0,80,{secret=true},8000};M:Update()
assert(warn.text:GetText()=='20 until you pull')
-- Holding aggro: the text hides by default, the rank stays (red).
threat.player={true,3,100,100,12000};threat.party1={false,1,90,90,9000};M:Update()
assert(not warn:IsShown() and rank:IsShown() and rank.text:GetText()=='Rank 1 of 3' and Same(rank.text.color,a.textRed))
assert(M:SetAppearance('textHideOnAggro',false) and warn.text:GetText()=='You have aggro')
assert(M:SetAppearance('rankHideOnAggro',true) and not rank:IsShown())
threat.player={false,0,80,104,8000};threat.party1={true,3,100,100,10000}
assert(M:SetAppearance('rankHideOnAggro',false))
-- Text style.
assert(M:SetAppearance('textSize',30) and warn.text.font[2]==30 and warn.width==30*16)
assert(M:SetAppearance('rankSize',12) and rank.text.font[2]==12)
assert(M:SetAppearance('textOutline','thick') and warn.text.font[3]=='THICKOUTLINE')
assert(M:SetAppearance('textJustify','LEFT') and warn.text.justifyH=='LEFT')
assert(M:SetAppearance('textOpacity',0.5) and Near(warn.text.color[4],0.5))
assert(M:SetAppearance('textFont','chat') and warn.text.font[1]==addon.Media.chatFont)
assert(not M:SetAppearance('textShows','loud') and not M:SetAppearance('textSize','big') and not M:SetAppearance('rankFormat',3))

-- Each display shows on its own: the texts without the meter.
assert(M:SetAppearance('showMeter',false) and not f:IsShown() and warn:IsShown() and rank:IsShown())
assert(PM.elements.threatMeter.editMode,'a display that is off can still be placed')
assert(M.driver:GetScript('OnUpdate'),'threat is still read for the texts')
assert(M:SetAppearance('showText',false) and M:SetAppearance('showThreatRank',false))
assert(not f:IsShown() and not warn:IsShown() and not rank:IsShown() and not M.driver:GetScript('OnUpdate'),'nothing on: nothing read')
assert(M:SetAppearance('showMeter',true) and M:SetAppearance('showText',true) and M:SetAppearance('showThreatRank',true))
-- The visibility switches apply to the texts too.
function GetNumSubgroupMembers() return 0 end
assert(M:SetOption('hideSolo',true) and not warn:IsShown() and not rank:IsShown())
function GetNumSubgroupMembers() return 2 end
assert(M:SetOption('hideSolo',false) and warn:IsShown())

-- Layout without threat: the texts show the sample (you at range, second).
units.target=nil;FireEvent('PLAYER_TARGET_CHANGED')
assert(not warn:IsShown(),'no target: no text')
assert(addon:SetEditMode(true) and M.sampleShown)
assert(warn:IsShown() and warn.text:GetText()=='You pull at 130%' and rank.text:GetText()=='Rank 2 of 5')
-- Layout's Text size scales them like the meter.
assert(PM:SetStyle('threatWarningText','text',200) and warn.text.font[2]==60)
assert(PM:SetStyle('threatWarningText','text',100) and warn.text.font[2]==30)
assert(M:SetAppearance('textBelow','hide') and M:SetAppearance('textYellowRank',1))
assert(warn:IsShown(),'placing ignores the hide rules')
-- A display that is turned off still shows in Edit Mode, at full strength, and moves like the others.
assert(M:SetAppearance('showMeter',false) and f:IsShown() and Near(f:GetAlpha(),1) and M:IsSimulationVisible())
assert(M:SetAppearance('showText',false) and warn:IsShown() and Near(warn:GetAlpha(),1))
assert(PM:CanDrag(PM.elements.threatWarningText) and PM:SelectElement('threatWarningText'),'the Warning Text can be selected and dragged')
assert(PM:StartDragging('threatWarningText'));PM:StopDragging('threatWarningText')
assert(M:SetAppearance('showMeter',true) and M:SetAppearance('showText',true) and Near(f:GetAlpha(),1) and Near(warn:GetAlpha(),1))
addon:SetEditMode(false)
units.target={'Boar'};FireEvent('PLAYER_TARGET_CHANGED')
assert(not warn:IsShown(),'live: green and hidden below the top rank')
assert(M:ResetAppearance())

-- The soft glow: four tinted strips of the edge texture, faded out over the duration.
assert(M:Flash({0.2,0.4,1}))
local glow=M.flashFrame
assert(#glow.glows==4 and glow.strata=='FULLSCREEN' and glow:IsShown())
for _,g in ipairs(glow.glows) do
 assert(g.texture==addon.Media.textureBase..'ThreatMeter/EdgeGlow.tga' and g.blendMode=='BLEND' and Same(g.vertexColor,{0.2,0.4,1}))
 assert(not g.gradient,'no flat bands')
end
assert(glow.glows[1].width==140 and glow.glows[3].height==140)
assert(#glow.glows[2].texCoord==4 and glow.glows[2].texCoord[1]==1,'right edge mirrored')
assert(#glow.glows[3].texCoord==8 and #glow.glows[4].texCoord==8,'top and bottom turned')
Advance(0.1);assert(glow.alpha>0 and glow.alpha<=0.5)
Advance(1);assert(not glow:IsShown() and not glow:GetScript('OnUpdate'),'faded out after the duration')
assert(M:SetAppearance('flashSize',60) and M:SetAppearance('flashDuration',2000) and M:SetAppearance('flashPulses',2))
M:Flash();assert(glow.glows[1].width==60 and Same(glow.glows[1].vertexColor,a.flashColor))
Advance(1.5);assert(glow:IsShown(),'two pulses over two seconds')
Advance(1);assert(not glow:IsShown())
assert(M:ResetAppearance())

-- Threat Windows: 70% yellow, 85% orange, 95% red by default.
threat.player={false,0,50,65,5000}
assert(M:SetAppearance('warnFlash',true) and M:SetAppearance('flashMode','windows'))
local windows=M:FlashWindows();assert(#windows==3 and windows[1].from==70 and windows[3].from==95)
local function Threat(p) threat.player={false,0,p,p*1.3,p*100};M:Update() end
local function Flashed() local c=glow.color;glow.color=nil;return c end
glow.color=nil
Threat(60);assert(Flashed()==nil,'below every window')
Threat(72);assert(Same(Flashed(),a.flashWindow1Color),'first window')
Threat(88);assert(Same(Flashed(),a.flashWindow2Color),'climbing into a higher window flashes inside the cooldown')
Threat(90);assert(Flashed()==nil,'same window: once')
Threat(60);Threat(88);assert(Flashed()==nil,'the same window waits for its cooldown')
testClock=testClock+10;Threat(60);Threat(88);assert(Same(Flashed(),a.flashWindow2Color),'after the cooldown it flashes again')
assert(M:SetAppearance('flashRepeat',true))
Threat(88);assert(Flashed()==nil,'keep flashing waits for the cooldown')
testClock=testClock+10;Threat(88);assert(Same(Flashed(),a.flashWindow2Color),'keep flashing inside a window')
assert(M:SetAppearance('flashRepeat',false))
assert(M:SetAppearance('flashWindow3From',80))
windows=M:FlashWindows();assert(windows[2].index==3 and windows[3].index==2,'windows sort by From')
testClock=testClock+10;Threat(60);Threat(82);assert(Same(Flashed(),a.flashWindow3Color))
assert(M:SetAppearance('flashWindow2On',false) and #M:FlashWindows()==2)
assert(M:SetAppearance('warnOnAggro',true))
testClock=testClock+10;threat.player={true,3,100,100,12000};threat.party1={false,1,90,90,9000};M:Update()
assert(Same(Flashed(),a.flashAggroColor),'taking aggro flashes the aggro color')
threat.party1={true,3,100,100,10000}
-- Sound plays with each window when it is on.
assert(M:SetAppearance('warnSound',true))
local count=#sounds
testClock=testClock+10;Threat(60);Threat(75);assert(#sounds==count+1)
-- One Color mode keeps the old crossing at the Warning Threshold.
assert(M:SetAppearance('flashMode','single'))
testClock=testClock+10;Threat(60);Threat(92);assert(Same(Flashed(),a.flashColor))
assert(M:ResetAppearance())

-- Profiles: new values are checked.
local profile=addon.ProfileCodec.Copy(addon.db)
profile.modules.threatMeter.appearance.flashWindow1From=0
assert(addon.ProfileValidation:Validate(profile)==nil,'window From out of range refused')
profile.modules.threatMeter.appearance.flashWindow1From=70;profile.modules.threatMeter.appearance.textBelow='never'
assert(addon.ProfileValidation:Validate(profile)==nil,'unknown choice refused')
profile.modules.threatMeter.appearance.textBelow='hide'
assert(addon.ProfileValidation:Validate(profile).modules.threatMeter.appearance.textBelow=='hide')

-- The settings page: Displays on General, windows on Warning, texts on Warning Text.
addon:ToggleConfig();addon:SelectConfigPage('threatMeter')
local page=M.page
local ids={};for i,b in ipairs(page.tabStrip.buttons) do ids[i]=b.id end
assert(table.concat(ids,',')=='general,meter,meterText,frame,warning,warningText')
local c=page.styleControls
for _,key in ipairs({'Displays:Show Threat Meter','Displays:Show Warning Text','Displays:Show Threat Rank','Displays:Flash the Screen',
 'Screen Flash:Flash Mode','Screen Flash:Glow Size','Screen Flash:Flash Duration','Screen Flash:Pulses',
 'Threat Windows:Window 1 From','Threat Windows:Aggro Color','Warning Text:Text Shows','Threat Rank:Rank Format',
 'Reactive Colors:Red From','Reactive Colors:Yellow Within Top','Reactive Colors:Below That','Text Style:Font','Text Style:Rank Size',
 'Rows:Max Rows','Header:Header Title','Reset:Reset Appearance'}) do assert(c[key],'control '..key) end
page:SelectTab('warning')
local windowRow=c['Threat Windows:Window 1 From'].slider:GetParent():GetParent()
assert(not windowRow:IsShown(),'windows show only in Threat Windows mode')
assert(M:SetAppearance('flashMode','windows'));page:Refresh();assert(windowRow:IsShown())
local test=c['Threat Windows:Window 1 From'].test
test:GetScript('OnClick')(test);assert(Same(Flashed(),a.flashWindow1Color),'a window\'s Test flashes its color')
assert(M:ResetAppearance())
-- The preview: the meter (three bars at most) on most tabs, the texts on Warning Text.
local view=page.configPreview
view:Refresh();assert(view.meter:IsShown() and not view.texts.text:IsShown() and not view.texts.rank:IsShown())
-- Opening the page: as in the client, the preview area has no width until the
-- window lays out, so the viewport is clamped to 80px. The sample must still
-- draw at full size, and the redraw on the next frame re-sizes the viewport.
local area,viewport=page.previewArea,page.previewViewport
local areaWidth=area.GetWidth
area.GetWidth=function() return 0 end
page:UpdatePreviewLayout();view:Refresh()
assert(viewport.width==80 and Near(view.stack.scale,1),'full size while the page is not laid out yet')
area.GetWidth=function() return 600 end
addon.configWindow:Show()
view.frame:GetScript('OnShow')()
assert(viewport.width==248 and Near(view.stack.scale,1),'the next-frame redraw sizes the viewport to the sample')
area.GetWidth=areaWidth;page:UpdatePreviewLayout()
-- Asked for its size before the first draw, the preview measures a drawn sample.
local fresh=M:CreateConfigPreview(CreateFrame('Frame'))
local fw,fh=M:GetPreviewSize(fresh);assert(fresh.measured and fw==248 and fh==23+8+3*18+2*2+8)
fresh.frame:GetScript('OnShow')();assert(fresh.meter:IsShown(),'showing the preview redraws it')
assert(M:SetAppearance('maxRows',8) and M:SetAppearance('fixedHeight',true));view:Refresh()
assert(#view.meter.rows==3 and view.meter.height==23+8+3*18+2*2,'the preview keeps space for three bars, not eight')
assert(M:ResetAppearance())
-- Choosing the Warning Text tab swaps the preview to the texts, at full strength even while off.
local before=page.previewViewport.height
page:SelectTab('warningText')
assert(not view.meter:IsShown() and view.texts.text:IsShown() and view.texts.rank:IsShown())
assert(view.texts.text.text:GetText()=='You pull at 130%' and view.texts.rank.text:GetText()=='Rank 2 of 5')
assert(Near(view.texts.text:GetAlpha(),1) and Near(view.texts.text.text.color[4],1) and Near(view.texts.rank:GetAlpha(),1),'full strength')
assert(M:SetAppearance('textOpacity',0.6));view:Refresh();assert(Near(view.texts.text.text.color[4],0.6),'Text Opacity still applies')
assert(M:SetAppearance('textOpacity',1))
assert(page.previewViewport.height<before,'the viewport shrinks to the texts')
assert(M:SetAppearance('showText',true));view:Refresh();assert(Near(view.texts.text:GetAlpha(),1))
local warning=page.previewStateButtons.warning
warning:GetScript('OnClick')(warning)
assert(Same(view.texts.text.text.color,a.textRed),'Close to Pulling shows the red text')
warning:GetScript('OnClick')(warning)
page:SelectTab('general');assert(view.meter:IsShown() and not view.texts.text:IsShown())
-- With the meter off, other tabs show the texts that are on.
assert(M:SetAppearance('showMeter',false));view:Refresh();assert(not view.meter:IsShown() and view.texts.text:IsShown() and not view.texts.rank:IsShown())
assert(M:SetAppearance('showText',false));view:Refresh();assert(view.none:IsShown())
assert(M:ResetAppearance())
for _,entry in ipairs(page.searchEntries) do if entry.label=='Rank Format' then page:Reveal(entry) end end
assert(page.selectedTab=='warningText')
for _,entry in ipairs(page.searchEntries) do if entry.label=='Show Warning Text' then page:Reveal(entry) end end
assert(page.selectedTab=='general')
print('PASS threat meter warning text, rank, displays, soft glow and threat windows')
''')
