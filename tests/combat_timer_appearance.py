"""Combat Timer appearance: defaults that keep the old look, every time format,
label and bracket, validated settings, combat refusal, out-of-combat color and
text, the after-combat hold, frame size, strata and border, Reset Appearance,
profile round trip and the settings page with its tabs and preview (mock only;
not native rendering acceptance)."""
from harness import load

lua, _ = load()
lua.execute(r'''
local T,D=addon.modules.combatTimer,addon.CombatTimerDisplay
local function Near(a,b) return math.abs(a-b)<1e-6 end
local function Same(a,b) for i=1,3 do if not Near(a[i],b[i]) then return false end end;return true end
local a=T.db.appearance

-- Defaults: the eight older keys keep Database.lua's values; new keys are filled.
local template=addon.ProfileValidation.template.modules.combatTimer.appearance
for key,value in pairs(T.APPEARANCE) do
 local saved=template[key]
 if type(value)=='table' then assert(Same(saved,value),'default '..key) else assert(saved==value,'default '..key) end
end
assert(a.timeFormat=='mmss' and a.outlineStyle=='auto' and a.strata=='MEDIUM' and a.borderSize==0)

addon:SetModuleEnabled('combatTimer',true)
T:SetShowOutOfCombat(true)
-- The old look: MM:SS, 20px, white, 40% background, 140x36, thin border, Medium.
assert(T.text:GetText()=='00:00' and T.text.font[2]==20 and T.text.font[3]=='')
assert(Same(T.text.color,{1,1,1}) and T.text.color[4]==1)
assert(T.frame.width==140 and T.frame.height==36 and T.frame.strata=='MEDIUM')
assert(Near(T.background.vertexColor[4],0.4) and T.globalBorder.borderKind=='thin')
assert(T.text.shadowOffset[1]==1 and T.text.shadowOffset[2]==-1,'stock shadow kept')

-- Every format.
local function F(format,seconds) return D.Format(seconds,{timeFormat=format}) end
assert(D.Format(83)=='01:23' and F('mmss',83.4)=='01:23' and F('mss',83.4)=='1:23' and F('hmmss',3723)=='1:02:03')
assert(F('mmsst',83.4)=='01:23.4' and F('smart',23.4)=='23.4' and F('smart',83.4)=='1:23')
assert(F('seconds',83.9)=='83' and F('secondsTenths',83.45)=='83.4' and F('mmss',3723)=='62:03')
local look={timeFormat='mmss',brackets='square',label='combat',labelPosition='before',labelText=''}
assert(D.Text(83,look)=='Combat [01:23]')
look.brackets,look.label,look.labelPosition,look.labelText='round','custom','after','  Pull |cffff0000x  '
assert(D.Text(83,look)=='(01:23) Pull cffff0000x','custom label without escape codes')
look.labelText='   ';assert(D.Text(83,look)=='(01:23)','an empty custom label shows nothing')

-- Validation and rounding.
assert(not T:SetAppearance('fontSize','big') and not T:SetAppearance('timeFormat','bogus') and not T:SetAppearance('nope',1))
assert(not T:SetAppearance('borderStyle','sharedmedia') and not T:SetAppearance('backgroundTexture',''))
assert(not T:SetAppearance('shadow','yes') and not T:SetAppearance('textColor',{1,'x',1}))
assert(T:SetAppearance('fontSize',100) and a.fontSize==72,'clamped to 72')
assert(T:SetAppearance('fontSize',8) and a.fontSize==8 and T.text.font[2]==8)
assert(T:SetAppearance('textOpacity',0.456) and a.textOpacity==0.46)
assert(T:SetAppearance('textColor',{2,-1,0.5}) and Same(a.textColor,{1,0,0.5}))
assert(T:SetAppearance('shadow',false) and a.shadow==false and T.text.shadowOffset[1]==0)
assert(T:SetAppearance('labelText','Fight|r') and a.labelText=='Fightr')

-- Outline: "auto" follows the older switch; a picked style also sets it.
assert(D.Outline({outlineStyle='auto',outline=true})=='outline' and D.Outline({outlineStyle='auto',outline=false})=='none')
assert(T:SetAppearance('outlineStyle','thick') and a.outline==true and T.text.font[3]=='THICKOUTLINE')
assert(T:SetAppearance('outlineStyle','none') and a.outline==false and T.text.font[3]=='')

-- Fonts: Settings font, fixed game font, chat font.
assert(T:SetFontChoice('game') and a.fontMedia=='builtin:game' and T:FontChoice()=='game')
assert(T:SetFontChoice('chat') and a.font=='chat' and a.fontMedia=='' and T:FontChoice()=='chat')
assert(T:SetFontChoice('default') and T:FontChoice()=='default' and not T:SetFontChoice('media:Missing'))

-- Layout changes wait for the end of combat; colors do not.
testCombat=true
assert(not T:SetAppearance('fontSize',30) and a.fontSize==8,'size refused in combat')
assert(T:SetAppearance('textColor',{1,1,0}),'colors change in combat')
testCombat=false
assert(T:SetAppearance('fontSize',20))

-- Size, alignment, strata and border.
assert(T:SetAppearance('sizeMode','fixed') and T:SetAppearance('width',300) and T:SetAppearance('height',50))
assert(T.frame.width==300 and T.frame.height==50)
assert(T:SetAppearance('justify','left') and T.text.points[1][1]=='LEFT' and T.text.justifyH=='LEFT')
assert(T:SetAppearance('strata','HIGH') and T.frame.strata=='HIGH')
assert(T:SetAppearance('borderStyle','none') and T.globalBorder.borderKind=='none')
assert(T:SetAppearance('sizeMode','auto') and T:SetAppearance('label','combat'))
assert(T.frame.width>140,'auto width makes room for the label')

-- Tenths: the clock refreshes twice as often.
assert(T:SetAppearance('label','none') and T:SetAppearance('timeFormat','mmsst'))
testCombat=true;FireEvent('PLAYER_REGEN_DISABLED')
Advance(12.3)
assert(T.text:GetText()=='00:12.3','tenths while running: '..tostring(T.text:GetText()))

-- Out of combat: idle color, last fight's time, and the hold.
assert(T:SetAppearance('idleColorEnabled',true) and T:SetAppearance('idleColor',{0.2,0.4,0.6}))
assert(Same(T.text.color,{1,1,0}),'in combat: the text color')
local pending
-- Keep the hold's timer; other timers run at once.
C_Timer.After=function(delay,callback) if delay==5 then pending={delay,callback} else callback() end end
assert(T:SetAppearance('holdAfterCombat',5) and T:SetAppearance('idleText','last'))
T:SetShowOutOfCombat(false)
testCombat=false;FireEvent('PLAYER_REGEN_ENABLED')
assert(pending and pending[1]==5 and T.holding and T.frame:IsShown(),'held on screen after combat '..tostring(pending)..tostring(T.holding)..tostring(T.frame:IsShown())..tostring(T.running))
assert(T.text:GetText()=='00:12.3' and Same(T.text.color,{0.2,0.4,0.6}),'last time in the idle color')
pending[2]()
assert(not T.holding and not T.frame:IsShown(),'hidden when the hold ends')
T:SetShowOutOfCombat(true)
assert(T.text:GetText()=='00:12.3','Out of Combat Shows: last fight')
assert(T:SetAppearance('idleText','zero') and T.text:GetText()=='00:00.0')
C_Timer.After=function(_,callback) callback() end

-- Reset Appearance: everything back, the visibility switch kept.
assert(T:ResetAppearance())
for key,value in pairs(T.APPEARANCE) do
 if type(value)=='table' then assert(Same(a[key],value),'reset '..key) else assert(a[key]==value,'reset '..key) end
end
assert(T.db.showOutOfCombat==true and T.text:GetText()=='00:00' and T.frame.width==140)
testCombat=true;assert(not T:ResetAppearance(),'not in combat');testCombat=false

-- Profiles carry the new settings; bad saved values are refused.
assert(T:SetAppearance('timeFormat','hmmss') and T:SetAppearance('borderSize',3))
local copy=addon.ProfileValidation:Validate(PTGToolsDB.profiles and PTGToolsDB or addon.db)
local profile=addon.ProfileCodec.Copy(addon.db)
assert(addon.ProfileValidation:Validate(profile).modules.combatTimer.appearance.timeFormat=='hmmss')
profile.modules.combatTimer.appearance.timeFormat='weird'
assert(addon.ProfileValidation:Validate(profile)==nil,'an unknown format is refused')
profile.modules.combatTimer.appearance.timeFormat='mmss';profile.modules.combatTimer.appearance.width=5
assert(addon.ProfileValidation:Validate(profile)==nil,'out-of-range width is refused')
assert(T:ResetAppearance())

-- The settings page: tabs, rows and the preview.
addon:ToggleConfig();addon:SelectConfigPage('combatTimer')
local page=addon.configWindow.pages.combatTimer
assert(page.tabStrip and page.selectedTab=='general')
local c=page.styleControls
for _,key in ipairs({'Time:Time Format','Time:Label','Out of Combat:Keep After Combat','Font:Font','Font:Size','Font:Outline',
 'Text Color:Text Color','Shadow:Shadow Color','Background:Background Color','Background:Background Texture',
 'Border:Border Style','Size and Layer:Frame Size','Size and Layer:Frame Strata','Reset:Reset Appearance'}) do
 assert(c[key],'control '..key)
end
-- Only the selected tab's rows show; search reveals switch tabs.
page:Layout()
assert(not c['Font:Font']:IsShown() or not c['Font:Font']:GetParent().row:IsShown(),'Text tab rows hidden on General')
for _,entry in ipairs(page.searchEntries) do if entry.label=='Border Style' then page:Reveal(entry) end end
assert(page.selectedTab=='frame' and T.configTab==nil,'search opens the Frame tab')
page.tabStrip.buttons[2]:GetScript('OnClick')(page.tabStrip.buttons[2])
assert(page.selectedTab=='text' and T.configTab=='text')
-- Choosers write through validation.
c['Time:Time Format'].menu:Show();c['Time:Time Format']:Refresh()
for _,row in ipairs(c['Time:Time Format'].rows) do if row.choice.id=='mss' then row:GetScript('OnClick')(row) end end
assert(a.timeFormat=='mss')
-- Preview follows the settings and the Out of Combat sample.
local view=page.configPreview
view:Refresh();assert(view.text:GetText()=='1:24','preview sample uses the format: '..tostring(view.text:GetText()))
assert(T:SetAppearance('idleColorEnabled',true) and T:SetAppearance('idleColor',{0,1,0}))
page.idlePreviewButton:GetScript('OnClick')(page.idlePreviewButton)
assert(addon.PreviewStates:Mode('combatTimer')=='idle' and page.idlePreviewButton.selected)
view:Refresh();assert(Same(view.text.color,{0,1,0}) and view.text:GetText()=='1:23','idle sample: color and 83s')
page.idlePreviewButton:GetScript('OnClick')(page.idlePreviewButton)
assert(addon.PreviewStates:Mode('combatTimer')=='default')
''')
