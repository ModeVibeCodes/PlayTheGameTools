"""Experience Bar mocks shared by enhanced_experience_bar.py and
enhanced_experience_visibility.py. Mock only; importing it runs no test."""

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
