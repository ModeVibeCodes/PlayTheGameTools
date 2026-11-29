"""Campfire (FIXTURE) and Camp Contributions (EXTRA) mocks shared by the camp,
campfire, layout and split tests. Mock only; importing it runs no test."""

FIXTURE=r'''
C=addon.CampfireMonitor;M=addon.LootSparkles
function Plain(text) return (text or ''):gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r','') end
function ShownText(frame)
 local lines={}
 for _,key in ipairs({'caption','buffTitle','buffTimer','text','details'}) do
  local label=frame[key];if label and label:IsShown() then lines[#lines+1]=Plain(label:GetText()) end
 end
 return table.concat(lines,'\n')
end
auras={};auraReads=0;tooltipReads=0
C_UnitAuras={GetAuraDataByIndex=function(unit,index,filter)
 assert(unit=='player' and filter=='HELPFUL');auraReads=auraReads+1
 if rejectAura then error('restricted aura') end
 return auras[index]
end}
tips={
 [101]={lines={{leftText='Campfire Nearby'},{leftText='A campfire is close.'}}},
 [102]={lines={{leftText='Camp Benefits'},
  {leftText='First Aid Kit: +12 Stamina\nIncense Candle: +4 Intellect'},
  {leftText={secret=true}}, {leftText='First Aid Kit: +12 Stamina'}, {rightText='Native extra detail'}}},
}
C_TooltipInfo={GetUnitBuffByAuraInstanceID=function(unit,id)
 assert(unit=='player');tooltipReads=tooltipReads+1;return tips[id]
end}
'''

EXTRA=r'''
A=addon.CampContributions
bagReads=0;macroCalls={};timers={};requests={}
C_Timer.After=function(delay,callback) timers[#timers+1]={delay=delay,callback=callback} end
Constants={InventoryConstants={NumBagSlots=0,NumReagentBagSlots=0}}
function GetProfessions() return 11,nil,12,nil,14 end
function GetProfessionInfo(index)
 if index==11 then return 'Alchemy',135805,300,300,1,0,171 end
 if index==12 then return 'First Aid',135805,300,300,1,0,129 end
 if index==14 then return 'Cooking',135805,300,300,1,0,185 end
end
bag={
 {itemID=279956,stackCount=2,isLocked=false},
 {itemID=279956,stackCount=3,isLocked=false},
 {itemID=279968,stackCount=1,isLocked=false},
 {itemID=279962,stackCount=1,isLocked=false},
 {itemID=279981,stackCount=1,isLocked=false},
 {itemID=123,stackCount=1,isLocked=false},
 {itemID=279970,stackCount=1,isLocked=false,start=100,duration=3600},
}
names={[279956]='Mana Well',[279968]='First Aid Kit',[279962]='Incense Candle',
 [279981]='Basic Campfire Kit',[123]='Unrelated Item',[279970]='Fermenter'}
unusable={}
C_Container={
 GetContainerNumSlots=function(b) assert(b==0 and not testCombat);bagReads=bagReads+1;return #bag end,
 GetContainerItemInfo=function(b,s) assert(b==0 and not testCombat);return bag[s] end,
 GetContainerItemCooldown=function(b,s)
  assert(b==0 and not testCombat);local item=bag[s]
  return item.start or 0,item.duration or 0,item.cooldownEnabled or 1
 end,
}
C_Item={
 IsUsableItem=function(id) assert(not testCombat);if unusable[id] then return unusable[id] end;return true,false end,
 GetItemNameByID=function(id) return names[id] end,
 GetItemInfoInstant=function(id) return id,'Consumable','Other','',135805,0,8 end,
 RequestLoadItemDataByID=function(id) requests[#requests+1]=id end,
}
C_Macro={RunMacroText=function(text) macroCalls[#macroCalls+1]=text end}
local create=CreateFrame
function CreateFrame(kind,name,parent,template)
 local f=create(kind,name,parent,template)
 if template=='InsecureActionButtonTemplate' then
  if rejectTemplate then f.protected=true end
  f.nativeClick=function(button,key,down)
   -- Bounded model of native OOC gating and a user up-click, not WoW proof.
   if testLockdown or testCombat or down then return end
   if button:GetAttribute('type1')=='macro' then C_Macro.RunMacroText(button:GetAttribute('macrotext1')) end
  end
  f:SetScript('OnClick',f.nativeClick)
  f.attributes={}
  function f:SetAttribute(key,value)
   assert(not testLockdown and not testCombat,'no combat item-attribute writes')
   self.attributes[key]=value
  end
  function f:GetAttribute(key) return self.attributes[key] end
 end
 return f
end
'''
