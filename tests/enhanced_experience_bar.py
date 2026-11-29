"""XP/reward/session arithmetic, lifecycle, modes and settings; not native WoW."""
from smoke import load

SETUP = r'''
xp=420; maximum=1000; level=20; rested=1500; restState=1; capped=false; locked=false
function UnitXP(unit) assert(unit=='player'); return xp end
function UnitXPMax(unit) assert(unit=='player'); return maximum end
function UnitLevel(unit) assert(unit=='player'); return level end
function GetXPExhaustion() return rested end
function GetRestState() return restState end
function IsXPUserDisabled() return locked end
GameRulesUtil={IsPlayerAtEffectiveMaxLevel=function() return capped end}
questRows={{isHeader=true,isCollapsed=false},{isHeader=false,questID=11},
 {isHeader=false,questID=12},{isHeader=false,questID=13},{isHeader=false,questID=11}}
complete={[11]=true,[12]=false,[13]=true}; rewards={[11]=180,[12]=900,[13]=0}
reads=0; headerChanges=0; selected=12
function VisibleRows()
 local result={};local hidden=false
 for _,row in ipairs(questRows) do
  if row.isHeader then hidden=row.isCollapsed;result[#result+1]=row
  elseif not hidden then result[#result+1]=row end
 end
 return result
end
C_QuestLog={GetNumQuestLogEntries=function() return #VisibleRows(),3 end,
 GetInfo=function(i) return VisibleRows()[i] end,
 IsComplete=function() error('All-log XP must not filter by completion') end,
 GetSelectedQuest=function() return selected end,SetSelectedQuest=function(id) selected=id end}
function ExpandQuestHeader(index)
 assert(not testCombat and not testLockdown);local row=VisibleRows()[index];assert(row.isHeader)
 row.isCollapsed=false;headerChanges=headerChanges+1;selected=13;FireEvent('QUEST_LOG_UPDATE')
end
function CollapseQuestHeader(index)
 assert(not testCombat and not testLockdown);local row=VisibleRows()[index];assert(row.isHeader)
 row.isCollapsed=true;headerChanges=headerChanges+1;FireEvent('QUEST_LOG_UPDATE')
end
function GetQuestLogRewardXP(id) assert(id); reads=reads+1; return rewards[id] end
C_Texture={GetAtlasInfo=function() return {} end}
'''
lua, _ = load(before=SETUP)
lua.execute(r'''
local M=addon.EnhancedExperienceBar
assert(not M.enabled and not M.active and reads==0 and not M.frame:IsShown())
assert(addon.categories.questingLeveling.modules[#addon.categories.questingLeveling.modules]=='enhancedExperienceBar')
addon:SetModuleEnabled(M.id,true)
assert(M.active and M.questKnown and M.questXP==1080 and reads==3,'includes unfinished quests and deduplicates IDs')
assert(M.text:GetText():find('XP 42.0%%') and M.text:GetText():find('Rested 150.0%%'))
assert(M.text:GetText():find('Quest log %+108.0%%'))
assert(math.abs(M.xpFill.width-598*0.42)<0.001)
assert(math.abs(M.restedFill.width-598*0.58)<0.001,'rested clipped at next level')
assert(not M.questFill:IsShown(),'rested span fully masks the shorter quest forecast')
rested=100;M:Render()
assert(math.abs(M.questFill.width-598*0.48)<0.001,'only quest forecast beyond rested is visible')
assert(math.abs(M.questFill.points[1][4]-(1+598*0.52))<0.001,'quest begins after the rested span')
assert(math.abs(M.questFill.points[1][4]+M.questFill.width-(1+598))<0.001,'quest endpoint still measures from current XP')
assert(M:SetOption('showRestedOverlay',false) and math.abs(M.questFill.width-598*0.58)<0.001)
assert(M:SetOption('showRestedOverlay',true) and math.abs(M.questFill.width-598*0.48)<0.001)
assert(M.restedFill.height==22 and M.questFill.height==22,'no split lanes')
assert(M.restedFill.vertexColor[4]==0.45 and M.questFill.vertexColor[4]==0.35,'independent translucent tints')
assert(M:SetOption('restedOverlayColor',{0.9,0.2,0.3}) and M.db.nativeColors)
assert(M.restedFill.vertexColor[1]==0.9 and M.xpFill.vertexColor[1]==0,'overlay color independent of native XP fill')
assert(M:SetOption('questColor',{0.2,0.8,0.4}) and M.questFill.vertexColor[2]==0.8)
assert(M.restedFill.vertexColor[1]==0.9 and M.restedFill.vertexColor[4]==0.45,'quest picker preserves rested color/opacity')
assert(not M.text:GetText():find('|',1,true),'no escape codes in bar text')
-- Time this level and the session are two texts (class icon markup is the only escape).
assert(M.levelText:GetText():find('^|A:classicon%-rogue:13:13|a Time this level: %-%-:%-%-:%-%-$'),M.levelText:GetText())
assert(M.sessionText:GetText():find('^Session: 00:00:00'),M.sessionText:GetText())
assert(not M.sessionText:GetText():find('|',1,true) and not M.levelText:GetText():gsub('|A:classicon%-rogue:13:13|a',''):find('|',1,true))
testClock=testClock+60;xp=520;FireEvent('PLAYER_XP_UPDATE','player')
assert(M.sessionXP==100 and M.sessionText:GetText():find('6000 XP/hr'))
local oldReads=reads;M.tick.callback();assert(reads==oldReads,'timer never scans log')
FireEvent('PLAYER_XP_UPDATE','pet');assert(M.sessionXP==100)
xp=30;level=21;maximum=1200;FireEvent('PLAYER_LEVEL_UP',21);FireEvent('PLAYER_XP_UPDATE','player')
assert(M.sessionXP==610,'rollover includes remainder of previous level')
FireEvent('PLAYER_XP_UPDATE','player');assert(M.sessionXP==610,'duplicate XP event')
questRows[1].isCollapsed=true;FireEvent('QUEST_LOG_UPDATE')
assert(M.questKnown and M.questXP==1080 and questRows[1].isCollapsed and selected==12,'hidden quests summed and layout/selection restored')
local changes=headerChanges;FireEvent('QUEST_LOG_UPDATE');assert(headerChanges==changes,'layout notifications do not loop')
testCombat=true;FireEvent('QUEST_ACCEPTED',1,11)
assert(not M.questKnown and headerChanges==changes,'no header changes in combat')
testCombat=false;FireEvent('PLAYER_REGEN_ENABLED')
assert(M.questKnown and M.questXP==1080 and questRows[1].isCollapsed,'combat-deferred scan')
questRows[1].isCollapsed=false;rewards[11]=nil;FireEvent('QUEST_DATA_LOAD_RESULT',11,true)
assert(not M.questKnown and M.questXP==900,'unavailable rewards not invented')
rewards[11]={secret=true};FireEvent('QUEST_DATA_LOAD_RESULT',11,true);assert(not M.questKnown)
rewards[11]=180;FireEvent('QUEST_DATA_LOAD_RESULT',11,true);assert(M.questKnown)
rested={secret=true};FireEvent('UPDATE_EXHAUSTION');assert(M.text:GetText():find('Rested unavailable'))
rested=nil;FireEvent('UPDATE_EXHAUSTION');assert(M.text:GetText():find('Rested 0.0%%'))
local getter=GetQuestLogRewardXP;GetQuestLogRewardXP=nil;FireEvent('QUEST_LOG_UPDATE');assert(not M.questKnown)
GetQuestLogRewardXP=getter;FireEvent('QUEST_DATA_LOAD_RESULT',11,true);assert(M.questKnown)
assert(not M:SetOption('width',0) and not M:SetOption('width',0/0))
assert(not M:SetOption('normalColor',{1,2,3}))
assert(M:SetOption('width',800) and M.frame.width==800)
function M.xpFill:SetAtlas(atlas) self.atlas=atlas end
assert(M:SetOption('barTexture','blizzardXP') and M.xpFill.atlas=='UI-HUD-ExperienceBar-Fill-Rested')
restState=2;FireEvent('UPDATE_EXHAUSTION');assert(M.xpFill.atlas=='UI-HUD-ExperienceBar-Fill-Experience')
C_Texture=nil;M:Render();assert(M.xpFill.texture==[[Interface\Buttons\WHITE8X8]],'atlas fallback')
assert(M:SetOption('barTexture','blizzardStatus') and M.xpFill.texture==[[Interface\TargetingFrame\UI-StatusBar]])
assert(M:SetOption('barTexture','media:Missing') and M.xpFill.texture==[[Interface\Buttons\WHITE8X8]])
local media=addon.Media
local oldTexture,oldChoices=media.GetStatusBar,media.GetStatusBars
function media:GetStatusBar(key) if key=='media:Fixture' then return 'FixtureTexture' end;return oldTexture(self,key) end
function media:GetStatusBars() return {{key='default',label='Flat'},{key='media:Fixture',label='Fixture'}} end
rested=100
assert(M.GetTextureChoices==nil,'the Bar Texture picker left with its page row; Layout styles the bar')
assert(M:SetOption('barTexture','media:Fixture') and M.xpFill.texture=='FixtureTexture' and M.restedFill.texture=='FixtureTexture')
media.GetStatusBar,media.GetStatusBars=oldTexture,oldChoices
assert(M:SetOption('barTexture','blizzardXP'))
assert(M:SetOption('sessionFont','chat') and M.db.font=='game')
assert(M.sessionText.font[1]==addon.Media.chatFont and M.text.font[1]==addon.Media.gameFont)
assert(M:SetOption('sessionOutline',false) and M.sessionText.font[3]=='' and M.text.font[3]=='OUTLINE')
assert(M:SetOption('sessionTextColor',{0.2,0.4,0.6}) and M.db.textColor[1]~=0.2)
assert(M:SetOption('sessionAlign','LEFT') and M.db.align=='CENTER')
assert(M:SetOption('opacity',50) and M.frame.alpha==1 and M.sessionText.alpha==1,'bar opacity independent of text')
assert(M:SetOption('sessionOpacity',60) and M.sessionText.alpha==0.6 and M.text.alpha==1)
assert(M:SetOption('separator','dot') and M.text:GetText():find('·',1,true))
assert(M.sessionText:GetText():find(' - ',1,true),'independent session separator')
assert(M:SetOption('questFormat','both') and M.text:GetText():find('1080 XP',1,true))
assert(M:SetOption('questFormat','value') and M.text:GetText():find('Quest log +1080 XP',1,true))
assert(M:SetOption('questFormat','percent'))
assert(not M:SetOption('barTexture','arbitrary/path') and not M:SetOption('sessionFont','invalid'))
locked=true;FireEvent('PLAYER_XP_UPDATE','player');assert(not M.questFill:IsShown() and M.text:GetText():find('XP locked'))
-- The bar always hides at maximum level; an old saved hideAtMax=false is ignored.
assert(not M:SetOption('hideAtMax',false),'no max-level switch')
M.db.hideAtMax=false
locked=false;capped=true;FireEvent('PLAYER_LEVEL_UP',60);assert(not M.frame:IsShown())
-- Layout shows the bar with its sample data even at the level cap.
assert(addon:SetEditMode(true) and M.frame:IsShown() and M.text:GetText():find('PREVIEW'))
assert(M.sessionXP==610,'sample never counts XP')
addon:SetEditMode(false);assert(not M.frame:IsShown())
assert(addon:SetEditMode(true) and M.frame:IsShown())
local PM=addon.PositionManager
assert(PM:SelectElement(M.id));assert(PM:StartDragging(M.id));PM:StopDragging(M.id)
assert(PM:SetOffsets(M.id,125,-210))
addon:SetEditMode(false)
capped=false;FireEvent('PLAYER_LEVEL_UP',21);assert(M.frame:IsShown())
testCombat=true;testLockdown=true;FireEvent('PLAYER_REGEN_DISABLED')
assert(not M:SetOption('width',900) and not M:ResetSession())
xp=130;FireEvent('PLAYER_XP_UPDATE','player');assert(M.sessionXP==710 and M.frame:IsShown())
testCombat=false;testLockdown=false;FireEvent('PLAYER_REGEN_ENABLED')
assert(M:ResetSession() and M.sessionXP==0)
level=24;xp=50;FireEvent('PLAYER_XP_UPDATE','player');assert(M.sessionIncomplete and M.sessionXP==0)
assert(M.sessionText:GetText():find('~0 XP/hr'),'gap marked approximate')
local ticker=M.tick;addon:SetModuleEnabled(M.id,false)
assert(ticker.cancelled and not M.tick and not M.frame:IsShown() and next(M.events.events)==nil)
local r=reads;FireEvent('QUEST_LOG_UPDATE');assert(reads==r,'disabled makes no reads')
addon:SetModuleEnabled(M.id,true);assert(M.tick~=ticker and M.sessionXP==0)
local candidate,reason=addon.ProfileValidation:Validate(addon.db);assert(candidate,reason)
local bad=addon.ProfileCodec.Copy(addon.db);bad.modules[M.id].width=9999
assert(not addon.ProfileValidation:Validate(bad),'profile import validates bounds')
''')
state = lua.eval('addon.ProfileCodec.Encode(PTGToolsDB)')
restored, _ = load(encoded=state, before=SETUP)
restored.execute('''
local M=addon.EnhancedExperienceBar
assert(M.enabled and M.db.width==800 and M.db.barTexture=='blizzardXP' and M.sessionXP==0)
assert(M.db.sessionFont=='chat' and M.db.font=='game' and M.db.sessionOpacity==60)
assert(M.db.restedOverlayColor[1]==0.9 and M.db.questColor[2]==0.8,'overlay colors survive reload')
local p=addon.PositionManager:GetPosition(M.id);assert(p.x==125 and p.y==-210)
SlashCmdList.PLAYTHEGAMETOOLS();addon:SelectConfigPage(M.id)
assert(M.page and not M.page.resetPositionButton and not M.page.xPositionInput,'placement lives in Edit Mode')
-- Information switches (v2 mockup "Show session progress" and the bar's pieces).
local cells={}
for _,grid in ipairs(M.page.toggleGrids) do for _,cell in ipairs(grid) do cells[cell.label:GetText()]=cell end end
for label,key in pairs({['Show XP percent']='showXP',['Show XP amounts']='showValues',['Show rested XP']='showRested',
 ['Show quest log XP']='showQuests',['Rested overlay']='showRestedOverlay',['Quest log overlay']='showQuestOverlay',
 ['Show time this level']='showLevelTime',['Show session progress']='showSession',['Show XP per hour']='showRate'}) do
 local cell=assert(cells[label],'missing switch '..label);local was=M.db[key]
 cell.button.scripts.OnClick();assert(M.db[key]==not was,label..' saves '..key)
 cell.button.scripts.OnClick();assert(M.db[key]==was)
end
cells['Show XP per hour'].button.scripts.OnClick();cells['Show session progress'].button.scripts.OnClick()
assert(M.tick and M.levelText:IsShown(),'the time this level line keeps the clock')
assert(not M.sessionText:IsShown(),'session text hides when both of its switches are off')
cells['Show time this level'].button.scripts.OnClick()
assert(not M.tick and not M.levelText:IsShown(),'session ticker stops when every session switch is off')
cells['Show time this level'].button.scripts.OnClick()
cells['Show XP per hour'].button.scripts.OnClick();cells['Show session progress'].button.scripts.OnClick()
local look=M.page.barLookButtons
assert(#look==2 and look[1].label:GetText()=='Play The Game' and look[2].label:GetText()=='Blizzard')
look[2].scripts.OnClick();assert(M.db.barLook=='blizzard' and M.frame.height==17,'Bar Look saves the choice')
look[1].scripts.OnClick();assert(M.db.barLook=='ptg')
local found=false;for _,entry in ipairs(M.page.searchEntries) do found=found or entry.label=='Bar Look' end
assert(found,'Bar Look is searchable')
for _,label in ipairs({'Bar Text Vertical Offset','Bar Text Separator','Quest Log XP Format','Session Text Above Bar'}) do
 for _,entry in ipairs(M.page.searchEntries) do assert(entry.label~=label,'layout/format keys have no control: '..label) end
end
''')
legacy, _ = load(before=SETUP)
legacy.execute('''
local M=addon.EnhancedExperienceBar
local old={font='chat',fontMedia='',outline=false,align='RIGHT',width=800,
 textColor={0.1,0.2,0.3},blizzardStyle=true}
M.Initialize(old)
assert(old.barTexture=='blizzardXP' and old.sessionFont=='chat' and not old.sessionOutline)
assert(old.sessionAlign=='RIGHT' and old.sessionWidth==800 and old.sessionTextColor[1]==0.1)
old.sessionTextColor[1]=0.9;assert(old.textColor[1]==0.1,'copied legacy color is independent')
local custom={nativeColors=false,restedColor={0.3,0.5,0.7}}
M.Initialize(custom);assert(custom.restedOverlayColor[1]==0.3)
custom.restedOverlayColor[1]=0.8;assert(custom.restedColor[1]==0.3,'legacy overlay migration preserves fill color')
questRows={{isHeader=true,isCollapsed=true},{isHeader=false,questID=11},{isHeader=false,questID=12},
 {isHeader=true,isCollapsed=true},{isHeader=false,questID=13},{isHeader=false,questID=14}}
rewards[14]=250
C_QuestLog.GetNumQuestLogEntries=function() return #VisibleRows(),4 end
addon:SetModuleEnabled(M.id,true)
assert(M.questKnown and M.questXP==1330 and selected==12)
assert(questRows[1].isCollapsed and questRows[4].isCollapsed and headerChanges==4,'multiple headers restored in reverse order')
local changes=headerChanges;FireEvent('QUEST_LOG_UPDATE');assert(headerChanges==changes)
table.remove(questRows,6)
C_QuestLog.GetNumQuestLogEntries=function() return #VisibleRows(),3 end
FireEvent('QUEST_REMOVED',14)
assert(M.questKnown and M.questXP==1080,'hidden quest removals invalidate totals')
local reward=GetQuestLogRewardXP
GetQuestLogRewardXP=function(id) if id==11 then error('unavailable reward') end;return reward(id) end
FireEvent('QUEST_DATA_LOAD_RESULT',11,false)
assert(not M.questKnown and M.questXP==900 and questRows[1].isCollapsed and questRows[4].isCollapsed)
GetQuestLogRewardXP=reward;FireEvent('QUEST_DATA_LOAD_RESULT',11,true);assert(M.questKnown)
''')
# Session and time this level survive /reload (PLAYER_LOGOUT save) and a logout
# of up to 30 minutes; each load below is a fresh UI with the saved variables.
PERSIST = SETUP + r'''
function GetServerTime() return serverTime end
loggedIn=true;function IsLoggedIn() return loggedIn end
requests=0; function RequestTimePlayed() requests=requests+1 end
-- Count only this bar's requests: Class Training asks for its own ding timer.
addon.ForeverClassTraining.RequestLevelPlayed=function() end
function hooksecurefunc(name,hook)
 local original=_G[name];_G[name]=function(...) original(...);hook(...) end
end
'''
CHARACTER = "PTGToolsDB.experienceSessions['Player-Collaboration-Fixture']"
first, _ = load(before=PERSIST + 'serverTime=1000000')
first.execute(r'''
local M=addon.EnhancedExperienceBar
addon:SetModuleEnabled(M.id,true)
assert(requests==1,'asks /played once when nothing is known for this level')
assert(M.levelText:GetText():find('Time this level: %-%-:%-%-:%-%-'))
FireEvent('TIME_PLAYED_MSG',90000,3600)
assert(M.levelText:GetText():find('Time this level: 01:00:00'),M.levelText:GetText())
Advance(600);xp=520;FireEvent('PLAYER_XP_UPDATE','player');M:RenderSession()
assert(M.sessionXP==100 and M.levelText:GetText():find('Time this level: 01:10:00'))
assert(M.sessionText:GetText():find('Session: 00:10:00'))
FireEvent('PLAYER_LOGOUT')
local saved=''' + CHARACTER + r'''
assert(saved.session.elapsed==600 and saved.session.xp==100 and saved.session.savedAt==1000000)
assert(saved.session.last.xp==520 and saved.level.level==20 and saved.level.seconds==4200)
assert(addon.db.modules[M.id].experienceSessions==nil,'kept outside profiles')
''')
reload, _ = load(encoded=first.eval('addon.ProfileCodec.Encode(PTGToolsDB)'), before=PERSIST + 'serverTime=1000020;xp=560')
reload.execute(r'''
local M=addon.EnhancedExperienceBar
assert(M.active and requests==0,'saved level time: no /played request after a reload')
assert(M.sessionXP==140 and not M.sessionIncomplete,'XP gained across the reload is counted')
M:RenderSession()
assert(M.levelText:GetText():find('Time this level: 01:10:00') and M.sessionText:GetText():find('Session: 00:10:00'))
Advance(30);xp=10;level=21;maximum=1200;FireEvent('PLAYER_LEVEL_UP',21);FireEvent('PLAYER_XP_UPDATE','player')
M:RenderSession()
assert(M.sessionXP==590 and M.levelText:GetText():find('Time this level: 00:00:00'),'a new level starts at zero')
assert(requests==0,'level-up needs no request')
FireEvent('PLAYER_LOGOUT')
''')
back, _ = load(encoded=reload.eval('addon.ProfileCodec.Encode(PTGToolsDB)'),
               before=PERSIST + 'serverTime=1000020+1799;xp=10;level=21;maximum=1200')
back.execute(r'''
local M=addon.EnhancedExperienceBar
assert(M.sessionXP==590 and requests==0,'a logout under 30 minutes continues the session')
M:RenderSession();assert(M.sessionText:GetText():find('Session: 00:10:30'),'time logged out is not counted')
FireEvent('PLAYER_LOGOUT')
''')
late, _ = load(encoded=back.eval('addon.ProfileCodec.Encode(PTGToolsDB)'),
               before=PERSIST + 'serverTime=1000020+1799+1801;xp=10;level=22;maximum=1300')
late.execute(r'''
local M=addon.EnhancedExperienceBar
assert(M.sessionXP==0 and not M.sessionIncomplete,'over 30 minutes away starts a new session')
M:RenderSession();assert(M.sessionText:GetText():find('Session: 00:00:00'))
assert(requests==1 and M.levelText:GetText():find('Time this level: %-%-:%-%-:%-%-'),'saved time for another level is not used')
addon:SetModuleEnabled(M.id,false)
assert(''' + CHARACTER + r'''.session==nil,'turning the bar off ends its session')
''')
# First login: the bar starts before the player is logged in, and asks on
# PLAYER_ENTERING_WORLD; a request from anyone else answers for it.
login, _ = load(before=PERSIST + 'serverTime=1000000;loggedIn=false')
login.execute(r'''
local M=addon.EnhancedExperienceBar
addon:SetModuleEnabled(M.id,true);assert(requests==0,'no request before login')
loggedIn=true;FireEvent('PLAYER_ENTERING_WORLD');assert(requests==1)
FireEvent('PLAYER_ENTERING_WORLD');assert(requests==1,'once per UI session')
''')
other, _ = load(before=PERSIST + 'serverTime=1000000;loggedIn=false')
other.execute(r'''
local M=addon.EnhancedExperienceBar
RequestTimePlayed();assert(requests==1)
addon:SetModuleEnabled(M.id,true);assert(requests==1 and not M.playedAsked,'a request made while off does not count')
RequestTimePlayed();assert(requests==2 and M.playedAsked)
loggedIn=true;FireEvent('PLAYER_ENTERING_WORLD');assert(requests==2,'another request answers for the bar')
FireEvent('TIME_PLAYED_MSG',5000,125);M:RenderSession()
assert(M.levelText:GetText():find('Time this level: 00:02:05'))
M.levelBase.seconds=2*86400+3*3600+4*60+5;M:RenderSession()
assert(M.levelText:GetText():find('Time this level: 2d 03:04:05'),'days past 24 hours')
''')
# Bar Look: the Blizzard look follows Forever's native bar geometry and art.
look, _ = load(before=SETUP)
look.execute(r'''
local M=addon.EnhancedExperienceBar
local function Recorder(t) function t:SetAtlas(atlas) self.atlas=atlas end end
for _,t in ipairs({M.background,M.frameArt,M.xpFill,M.restedFill,M.questFill,M.pip}) do Recorder(t) end
for _,t in ipairs(M.dividers) do Recorder(t) end
C_Texture.GetAtlasInfo=function(atlas)
 if atlas=='UI-HUD-ExperienceBar-Frame' then return {width=1200,height=24} end;return {}
end
addon:SetModuleEnabled(M.id,true)
assert(M.db.barLook=='ptg' and M.frame.height==24,'Play The Game is the default look')
assert(not M.frameArt:IsShown() and not M.dividers[1]:IsShown() and not M.pip:IsShown())
assert(M:SetOption('barLook','blizzard') and M:IsBlizzardLook())
assert(M.frame.height==17 and M.frame.width==600,'Blizzard height, your width')
assert(M.frameArt:IsShown() and M.frameArt.atlas=='UI-HUD-ExperienceBar-Frame')
assert(math.abs(M.frameArt.width-600*1200/1192)<0.001 and M.frameArt.height==24,'frame art scales with the width')
assert(M.background.atlas=='UI-HUD-ExperienceBar-Background' and M.background.width==597 and M.background.height==14)
assert(M.background.points[1][4]==1 and M.background.points[1][5]==2,'native bar rectangle')
assert(#M.dividers==19 and M.dividers[19]:IsShown() and M.dividers[1].atlas=='ui-hud-experiencebar-divider')
assert(M.dividers[1].points[1][4]==30 and M.dividers[10].points[1][4]==300 and M.dividers[1].width==3 and M.dividers[1].height==10,'every 5%')
assert(M.xpFill.atlas=='UI-HUD-ExperienceBar-Fill-Rested' and math.abs(M.xpFill.width-597*0.42)<0.001 and M.xpFill.height==14)
assert(M.restedFill.atlas=='UI-HUD-ExperienceBar-Fill-Prediction' and M.restedFill.height==11 and M.restedFill.vertexColor[1]==1,
 'rested forecast as Blizzard draws it')
assert(not M.pip:IsShown(),'rested marker hidden past the bar edge')
rested=200;FireEvent('UPDATE_EXHAUSTION')
assert(M.pip:IsShown() and M.pip.atlas=='UI-HUD-ExperienceBar-Frame-Pip' and M.pip.width==10 and M.pip.height==14)
assert(math.abs(M.pip.points[1][4]-(1+597*0.62))<0.001,'marker at the rested edge')
assert(M.questFill:IsShown() and M.questFill.desaturated and M.questFill.vertexColor[2]==0.78,'quest forecast tinted gold')
assert(M:SetOption('showRestedOverlay',false) and not M.pip:IsShown());assert(M:SetOption('showRestedOverlay',true))
assert(M.text.font[2]==10 and M.text.font[3]=='OUTLINE' and M.text.points[1][5]==1,'Blizzard status bar text')
assert(M.text:GetText():find('XP 42.0%%'),'the same bar text switches')
assert(M.sessionText.anchor[5]==-6.5 and M.levelText.anchor[5]==-6.5,'texts below clear the frame art (24 px art on a 17 px bar)')
assert(M:SetOption('height',40) and M.frame.height==17,'the Play The Game height is its own')
-- The Blizzard look's own height: the art and bar rectangle grow with it.
assert(M:SetOption('blizzardHeight',34) and M.frame.height==34 and M.db.height==40)
assert(M.background.height==28 and M.background.points[1][5]==4 and M.background.width==597,'bar rectangle doubles in height only')
assert(M.frameArt.height==48 and math.abs(M.frameArt.width-600*1200/1192)<0.001,'frame art grows with the height')
assert(M.dividers[1].height==20 and M.dividers[1].width==3 and M.restedFill.height==22 and M.xpFill.height==28)
assert(M.pip.height==28 and M.pip.width==10)
assert(M.sessionText.anchor[5]==-10,'texts below clear the taller frame art')
assert(not M:SetOption('blizzardHeight',11) and not M:SetOption('blizzardHeight',81))
assert(M:SetOption('blizzardHeight',17) and M.frame.height==17)
assert(not M:SetOption('barLook','retail'))
C_Texture=nil;assert(M:SetOption('scale',105))
assert(not M.frameArt:IsShown() and M.dividers[1].color[4]==0.75 and M.background.texture,'missing art falls back to flat')
assert(M:SetOption('barLook','ptg') and M.frame.height==40 and not M.dividers[1]:IsShown() and not M.pip:IsShown())
assert(not M.questFill.desaturated and M.restedFill.height==38,'Play The Game look unchanged')
''')
# Text places and the Layout Style card: bar size and look, and every text.
places, _ = load(before=SETUP)
places.execute(r'''
local M=addon.EnhancedExperienceBar
addon:SetModuleEnabled(M.id,true)
local f=M.frame
local function A(t) return t.anchor[1],t.anchor[2],t.anchor[3],t.anchor[4],t.anchor[5] end
-- Defaults: bar text inside at the left; session under the bar at the left,
-- time this level on the same line at the right.
assert(M.db.textPosition=='insideLeft' and M.db.sessionPosition=='belowLeft' and M.db.levelPosition=='belowRight')
local p,r,rp,x,y=A(M.text);assert(p=='LEFT' and r==f and rp=='LEFT' and x==4 and y==0 and M.text.justifyH=='LEFT' and M.text.width==592)
p,r,rp,x,y=A(M.sessionText);assert(p=='TOPLEFT' and r==f and rp=='BOTTOMLEFT' and x==0 and y==-3 and M.sessionText.justifyH=='LEFT')
p,r,rp,x,y=A(M.levelText);assert(p=='TOPRIGHT' and r==f and rp=='BOTTOMRIGHT' and x==0 and y==-3 and M.levelText.justifyH=='RIGHT')
assert(M.sessionText.width==0 and M.levelText.width==0,'outside texts size to their content')
assert(M.levelText:IsShown() and M.sessionText:IsShown())
-- Each text moves on its own.
assert(M:SetOption('textPosition','insideRight') and M:SetOption('textX',-6) and M:SetOption('textOffset',2))
p,r,rp,x,y=A(M.text);assert(p=='RIGHT' and rp=='RIGHT' and x==-10 and y==2 and M.text.justifyH=='RIGHT')
assert(M:SetOption('sessionPosition','aboveCenter') and M:SetOption('sessionX',12) and M:SetOption('sessionY',5))
p,r,rp,x,y=A(M.sessionText);assert(p=='BOTTOM' and r==f and rp=='TOP' and x==12 and y==8)
assert(M:SetOption('levelPosition','aboveCenter') and M:SetOption('levelX',-3) and M:SetOption('levelY',1))
p,r,rp,x,y=A(M.sessionText);assert(r==M.levelText and p=='BOTTOM' and rp=='TOP','same place: session sits beyond time this level')
p,r,rp,x,y=A(M.levelText);assert(r==f and x==-3 and y==4)
assert(M:SetOption('showLevelTime',false));p,r=A(M.sessionText);assert(r==f,'no stacking while time this level is hidden')
assert(M:SetOption('showLevelTime',true))
assert(not M:SetOption('levelPosition','middle') and not M:SetOption('levelX',501) and not M:SetOption('sessionY',101))
-- Its own font, size, outline, colour and opacity.
assert(M:SetOption('levelFont','chat') and M.levelText.font[1]==addon.Media.chatFont and M.sessionText.font[1]==addon.Media.gameFont)
assert(M:SetOption('levelFontSize',15) and M.levelText.font[2]==15 and M.sessionText.font[2]==11)
assert(M:SetOption('levelOutline',false) and M.levelText.font[3]=='' and M.sessionText.font[3]=='OUTLINE')
assert(M:SetOption('levelTextColor',{0.1,0.2,0.3}) and M.levelText.color[1]==0.1)
assert(M:SetOption('levelOpacity',50) and M.levelText.alpha==0.5 and M.sessionText.alpha==1)
M:RenderSession();assert(M.levelText:GetText():find('^|A:classicon%-rogue:17:17|a'),'icon follows the text size')
-- Style card: groups, rows that save, and Reset.
assert(addon:SetEditMode(true))
local PM=addon.PositionManager
local card=addon.editWindow.styleCard
assert(PM:SelectElement(M.id) and card:IsShown())
local titles={};for _,g in ipairs(card.extras[M.id] or {}) do titles[#titles+1]=g.title end
assert(table.concat(titles,'|')=='Bar|Bar colours|Bar text|Session text|Time this level','card groups: '..table.concat(titles,'|'))
local rows={}
for _,group in ipairs(PM.elements[M.id].styleGroups) do
 for _,row in ipairs(group.rows) do rows[group.title..'/'..row.label]=row end
end
for _,label in ipairs({'Bar/Look','Bar/Width','Bar/Height','Bar/Texture','Bar colours/Blizzard colours','Bar colours/XP colour',
 'Bar colours/Rested colour','Bar colours/Rested overlay','Bar colours/Rested opacity','Bar colours/Quest overlay',
 'Bar colours/Quest opacity','Bar colours/Background colour','Bar colours/Border colour',
 'Bar text/Blizzard text'}) do assert(rows[label],'missing row '..label) end
for _,title in ipairs({'Bar text','Session text','Time this level'}) do
 for _,label in ipairs({'Position','X offset','Y offset','Font','Size','Outline','Colour','Opacity'}) do
  assert(rows[title..'/'..label],'missing row '..title..'/'..label)
 end
end
rows['Bar/Width'].set(900);rows['Bar/Height'].set(30)
assert(M.db.width==900 and f.width==900 and f.height==30,'card sizes the bar')
rows['Bar/Texture'].set('flat');assert(M.db.barTexture=='flat')
local ids={};for _,c in ipairs(rows['Bar/Texture'].choices()) do ids[c.id]=true end
assert(ids.default and ids.flat and ids.blizzardXP and ids.blizzardStatus,'texture choices')
rows['Bar/Look'].set('blizzard');assert(M.db.barLook=='blizzard' and f.height==17)
assert(rows['Bar/Height'].get()==17);rows['Bar/Height'].set(26)
assert(M.db.blizzardHeight==26 and f.height==26 and M.db.height==30,'Height edits the Blizzard look height in that look')
rows['Bar/Look'].set('ptg');assert(rows['Bar/Height'].get()==30 and f.height==30)
rows['Session text/Position'].set('belowCenter');assert(M.db.sessionPosition=='belowCenter')
rows['Bar colours/XP colour'].set({0.4,0.5,0.6});assert(M.db.normalColor[1]==0.4)
-- Font rows save the font and its shared-media name together.
local media=addon.Media;local oldFonts,oldFont=media.GetFonts,media.GetFont
function media:GetFonts() local out=oldFonts(self);out[#out+1]={key='media:Fixture',label='Fixture',media='Fixture'};return out end
assert(rows['Session text/Font'].get()=='game')
rows['Session text/Font'].set('media:Fixture');assert(M.db.sessionFont=='game' and M.db.sessionFontMedia=='Fixture')
assert(rows['Session text/Font'].get()=='media:Fixture')
rows['Session text/Font'].set('chat');assert(M.db.sessionFont=='chat' and M.db.sessionFontMedia=='')
media.GetFonts=oldFonts
assert(PM:ResetLayout(M.id))
assert(M.db.width==600 and M.db.height==24 and M.db.blizzardHeight==17 and M.db.barTexture=='default' and M.db.normalColor[1]==0.58,'Reset restores the bar')
assert(M.db.sessionPosition=='belowLeft' and M.db.levelPosition=='belowRight' and M.db.textPosition=='insideLeft' and M.db.textX==0)
assert(M.db.levelFont=='game' and M.db.levelFontSize==11 and M.db.sessionFont=='game','Reset restores the texts')
assert(M.db.showLevelTime and M.db.barLook=='ptg','Reset keeps the page switches')
addon:SetEditMode(false)
-- Blizzard look: Blizzard's text font unless Blizzard text is off.
assert(M:SetOption('barLook','blizzard') and M.text.font[2]==10)
assert(M:SetOption('nativeText',false) and M.text.font[2]==12 and M.text.font[1]==addon.Media.gameFont)
assert(M:SetOption('nativeText',true) and M:SetOption('barLook','ptg'))
-- Settings page: Customize Bar opens Layout with this card.
SlashCmdList.PLAYTHEGAMETOOLS();addon:SelectConfigPage(M.id)
assert(M.page.customizeButton.label:GetText()=='Customize Bar')
M.page.customizeButton.scripts.OnClick()
assert(addon.editMode and PM.selected==M.id,'Customize Bar opens its Style card')
addon:SetEditMode(false)
local found=false;for _,entry in ipairs(M.page.searchEntries) do found=found or entry.label=='Size, Look & Text' end
assert(found,'searchable')
-- Older profiles: time this level starts with the session text's look.
local old={sessionFont='chat',sessionFontSize=14,sessionOutline=false,sessionTextColor={0.3,0.3,0.3},sessionOpacity=80}
M.Initialize(old)
assert(old.levelFont=='chat' and old.levelFontSize==14 and not old.levelOutline and old.levelTextColor[1]==0.3 and old.levelOpacity==80)
old.levelTextColor[1]=0.9;assert(old.sessionTextColor[1]==0.3,'copied colour is independent')
assert(old.align=='CENTER' and old.sessionAlign=='CENTER' and old.sessionGap==6,'retired keys stay saved')
''')
print('PASS full-height overlays, all-log/hidden quest totals and restoration, texture choices, independent text, legacy migration, XP/session, modes/combat and profile reload')
