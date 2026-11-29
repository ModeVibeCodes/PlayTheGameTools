"""Camp contribution inventory/readiness gates and native-template click intent."""
from camp_fixture import FIXTURE, EXTRA
from harness import load

lua,_=load(before=FIXTURE+EXTRA)
lua.execute(r'''
assert(not A.active and not A.window and bagReads==0 and #macroCalls==0)
local count,professions=0,{}
for id,profession in pairs(A.catalog) do count=count+1;professions[profession]=true end
assert(count==36 and not A.catalog[279981] and not A.catalog[279961] and not A.catalog[279974])
local n=0;for _ in pairs(professions) do n=n+1 end;assert(n==12)
addon:SetModuleEnabled('campfireMonitor',true)
assert(A.active and not A.window and bagReads==0,'no bag scan before proximity')
auras={{spellId=C.NEARBY,auraInstanceID=101}};FireEvent('UNIT_AURA','player')
assert(#A.items==2 and A.window:IsShown() and #macroCalls==0)
assert(A.items[1].id==279956 and A.items[1].count==5 and A.items[2].id==279968)
local reads=bagReads;FireEvent('UNIT_AURA','player');assert(bagReads==reads,'cached bag scan')
local b=A.buttons[1]
assert(b:GetScript('OnClick')==b.nativeClick and not (b.scriptHooks and b.scriptHooks.OnClick))
assert(b:GetAttribute('macrotext1')=='/stopmacro [combat]\n/use [nocombat] item:279956')
b.nativeClick(b,'LeftButton',true);b.nativeClick(b,'LeftButton',false)
assert(#macroCalls==1,'only modeled hardware click dispatches')
assert(not macroCalls[1]:find('@cursor',1,true) and not macroCalls[1]:find('@player',1,true))
A:Dismiss();assert(A.dismissed and not A.window:IsShown() and b:GetAttribute('type1')==nil)
FireEvent('BAG_UPDATE_DELAYED');assert(not A.window:IsShown())
rejectAura=true;FireEvent('UNIT_AURA','player');rejectAura=nil
FireEvent('UNIT_AURA','player');assert(A.dismissed and not A.window:IsShown(),'unknown is not reentry')
assert(A:Open() and A.window:IsShown())
auras={};FireEvent('UNIT_AURA','player');assert(not A.window:IsShown() and not A.dismissed)
auras={{spellId=C.NEARBY,auraInstanceID=101}};FireEvent('UNIT_AURA','player')
assert(A.window:IsShown(),'fresh visit rearms')
bag[1].isLocked=true;bag[2].isLocked={secret=true};unusable[279968]={secret=true}
FireEvent('ITEM_LOCK_CHANGED',0,1);assert(#A.items==0 and not A.window:IsShown())
bag[1].isLocked=false;bag[2].isLocked=false;unusable[279968]=nil
FireEvent('BAG_UPDATE_DELAYED');assert(A.window:IsShown())
local old=bagReads
testCombat=true;testLockdown=true;FireEvent('PLAYER_REGEN_DISABLED');assert(not A.window:IsShown())
FireEvent('BAG_UPDATE_DELAYED');assert(bagReads==old)
b.nativeClick(b,'LeftButton',false);assert(#macroCalls==1,'combat blocks action')
testCombat=false;testLockdown=false;FireEvent('PLAYER_REGEN_ENABLED');assert(A.window:IsShown())
C:TogglePreview();assert(not A.window:IsShown(),'preview never authorizes actions')
C:StopPreview();assert(A.window:IsShown())
addon:SetEditMode(true);assert(A.window:IsShown() and A.window.sample:IsShown() and b:GetAttribute('type1')==nil,'Edit Mode shows only inert sample')
addon:SetEditMode(false);assert(A.window:IsShown())
bag={{itemID=279970,stackCount=1,isLocked=false,start=testClock,duration=60}}
FireEvent('BAG_UPDATE_COOLDOWN');assert(#A.items==0 and not A.window:IsShown())
local wake=timers[#timers];assert(wake.delay==60.1)
testClock=testClock+61;wake.callback()
assert(#A.items==1 and A.items[1].id==279970 and A.window:IsShown() and #macroCalls==1)
assert(A.buttons[2]:GetAttribute('type1')==nil,'old rows cleared')
names[279970]=nil;FireEvent('BAG_UPDATE_DELAYED')
assert(#A.items==0 and not A.window:IsShown() and requests[1]==279970)
names[279970]='Fermenter';FireEvent('ITEM_DATA_LOAD_RESULT',279970,true);assert(A.window:IsShown())
local saved=GetProfessionInfo
GetProfessionInfo=function(index) if index==11 then return 'Herbalism',135805,300,300,1,0,182 end;return saved(index) end
FireEvent('SKILL_LINES_CHANGED');assert(#A.items==0 and not A.window:IsShown(),'profession loss')
GetProfessionInfo=saved;FireEvent('SKILL_LINES_CHANGED');assert(A.window:IsShown())
A.window.header.scripts.OnDragStart();assert(not (addon.PositionManager.elements.campfireContributions or {}).dragging,'never moves outside Edit Mode')
local anchor=A.window.anchor;FireEvent('BAG_UPDATE_DELAYED');assert(A.window.anchor==anchor)
A.window.header.scripts.OnDragStop()
assert(addon:SetEditMode(true));A.window.centerX=550;A.window.centerY=450
A.window.header.scripts.OnDragStart();assert((addon.PositionManager.elements.campfireContributions or {}).dragging)
A.window.header.scripts.OnDragStop();assert(C.db.contributionX==50 and C.db.contributionY==50)
addon:SetEditMode(false)
C:SetOption('showContributionPopup',false)
assert(C.active and not A.active and not next(A.events.events) and not A.window:IsShown())
C:SetOption('showContributionPopup',true);assert(A.active and A.window:IsShown())
addon:SetModuleEnabled('campfireMonitor',false)
local before=bagReads
for _,timer in ipairs(timers) do if timer.delay>=60 then timer.callback() end end
assert(not A.active and not A.window:IsShown() and bagReads==before and #macroCalls==1)
assert(not A.events.scripts.OnUpdate,'no inventory polling')
''')
state=lua.eval('addon.ProfileCodec.Encode(PTGToolsDB)')
restored,_=load(state,before=FIXTURE+EXTRA)
restored.execute('assert(C.db.contributionX==50 and C.db.contributionY==50 and not A.active)')
denied,_=load(before=FIXTURE+EXTRA)
denied.execute('''
rejectTemplate=true
auras={{spellId=C.NEARBY,auraInstanceID=101}}
addon:SetModuleEnabled('campfireMonitor',true)
assert(A.blocked and not A.window:IsShown() and #macroCalls==0)
''')
print('PASS camp contribution profession/bag/readiness filters, native-template click intent, cache/cooldown wake, dismissal/rearm, metadata, combat, preview/Edit Mode, persistence and template rejection (mock only)')
