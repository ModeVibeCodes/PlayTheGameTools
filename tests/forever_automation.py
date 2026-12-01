"""Automation: merchant visits start once Blizzard's MerchantFrame is visible
(Forever shows it from PLAYER_INTERACTION_MANAGER_FRAME_SHOW, which can follow
MERCHANT_SHOW), and quest automation runs every dialog page. Chat lines
("PTG - ...") follow only confirmed results: emptied bag slots, nothing left
to repair, QUEST_ACCEPTED and QUEST_TURNED_IN.

Mock only: real sales, repairs, quest acceptance and event order need in-game checks."""
from harness import load

SETUP = r'''
Enum={PlayerInteractionType={Gossip=3,QuestGiver=4,Merchant=5},ItemQuality={Poor=0},
 ItemClass={Questitem=12},InventoryType={IndexNonEquipType=0},BagSlotFlags={ExcludeJunkSell=64}}
Constants={InventoryConstants={NumBagSlots=4,NumReagentBagSlots=0}}
interacting={}
C_PlayerInteractionManager={IsInteractingWithNpcOfType=function(t) return interacting[t]==true end}
function InRepairMode() return false end
function SpellIsTargeting() return false end
function GetCursorInfo() return nil end
-- Bags: one gray junk stack (sold), one white item and one gray weapon (kept by default).
items={[3300]={quality=0,class=15,equip='',inv=0,equippable=false},
 [2589]={quality=1,class=7,equip='',inv=0,equippable=false},
 [1411]={quality=0,class=2,equip='INVTYPE_WEAPON',inv=13,equippable=true}}
bags={[0]={[1]=3300,[2]=2589,[3]=1411}}
sold={};repairs={}
local function At(loc) return bags[loc.bag] and bags[loc.bag][loc.slot] end
ItemLocation={CreateFromBagAndSlot=function(_,bag,slot) return {bag=bag,slot=slot} end}
C_Item={DoesItemExist=function(loc) return At(loc)~=nil end,CanBeRefunded=function() return false end,
 GetItemGUID=function(loc) local id=At(loc);return id and ('Item-'..loc.bag..'-'..loc.slot..'-'..id) end,
 GetItemInfoInstant=function(link) local id=tonumber(link:match('item:(%d+)'));local i=items[id]
  return id,'Type','Sub',i.equip,1,i.class,0 end,
 GetItemInventoryType=function(loc) return items[At(loc)].inv end,
 IsEquippableItem=function(link) return items[tonumber(link:match('item:(%d+)'))].equippable end,
 GetItemInfo=function(link) return 'x',link,0,1,1,'Type','Sub',1,'',1,25 end}
C_Container={GetBackpackSellJunkDisabled=function() return false end,GetBagSlotFlag=function() return false end,
 GetContainerNumSlots=function(bag) return bags[bag] and 4 or 0 end,
 GetContainerItemID=function(bag,slot) return bags[bag] and bags[bag][slot] end,
 GetContainerItemQuestInfo=function() return {isQuestItem=false,isActive=false} end,
 GetContainerItemInfo=function(bag,slot)
  local id=bags[bag] and bags[bag][slot];if not id then return nil end
  return {itemID=id,quality=items[id].quality,stackCount=1,isLocked=false,hasNoValue=false,hasLoot=false,
   isReadable=false,hyperlink='|Hitem:'..id..'|h[x]|h'} end,
 UseContainerItem=function(bag,slot) sold[#sold+1]=bags[bag][slot];bags[bag][slot]=nil end}
repairCost=500;money=10000
function CanMerchantRepair() return true end
function GetRepairAllCost() return repairCost,true end
function GetMoney() return money end
function RepairAllItems(guild) repairs[#repairs+1]=guild end
-- Quest dialog state.
log={};flagged={};repeatable={}
C_QuestLog={IsRepeatableQuest=function(id) return repeatable[id]==true end,
 IsOnQuest=function(id) return log[id]==true end,IsQuestFlaggedCompleted=function(id) return flagged[id]==true end,
 IsComplete=function() return false end}
gossipActive={};gossipAvailable={};calls={}
C_GossipInfo={GetActiveQuests=function() return gossipActive end,GetAvailableQuests=function() return gossipAvailable end,
 SelectActiveQuest=function(id) calls[#calls+1]='active:'..id end,
 SelectAvailableQuest=function(id) calls[#calls+1]='available:'..id end}
currentQuest=nil;choices=0;completable=false;questItems=0
function UnitGUID(unit) if unit=='npc' then return 'Creature-0-1-2-3-4-5' end;return 'Player-Collaboration-Fixture' end
function IsShiftKeyDown() return false end
function GetQuestID() return currentQuest end
titles={[101]='A',[202]='B'}
function GetTitleText() return titles[currentQuest] end
function QuestIsFromAdventureMap() return false end
function QuestIsFromAreaTrigger() return nil end
function QuestGetAutoAccept() return false end
function QuestFlagsPVP() return nil end
function GetQuestMoneyToGet() return 0 end
function GetNumQuestItems() return questItems end
function GetNumQuestCurrencies() return 0 end
function IsQuestCompletable() return completable end
function GetNumQuestChoices() return choices end
function AcceptQuest() calls[#calls+1]='accept:'..currentQuest end
function CompleteQuest() calls[#calls+1]='complete:'..currentQuest end
function GetQuestReward(choice) calls[#calls+1]='reward:'..currentQuest..':'..choice end
CreateFrame('Frame','MerchantFrame',UIParent)
MerchantFrame.selectedTab=1;MerchantFrame:Hide()
'''

lua, addon = load(before=SETUP)
lua.execute('''
    local A=addon.ForeverAutomation
    addon:SetModuleEnabled('foreverAutomation',true)
    assert(A.active and A.merchantShowHooked,'OnShow post-hook installed')

    -- MERCHANT_SHOW before the frame is visible: no visit yet (previously the
    -- visit was stopped for good here, so nothing ever sold or repaired).
    interacting[5]=true
    FireEvent('MERCHANT_SHOW')
    assert(A.merchantVisit==nil and #sold==0 and #repairs==0,'waits for the frame')
    MerchantFrame:Show() -- PLAYER_INTERACTION_MANAGER_FRAME_SHOW -> ShowUIPanel
    assert(#repairs==1 and repairs[1]==false,'repaired once from personal funds')
    assert(#sold==1 and sold[1]==3300,'gray junk sold; white item and gray weapon kept')
    local function Said(text) for i=#messages,1,-1 do if messages[i]:find(text,1,true) then return messages[i] end end end
    local printed=#messages
    assert(Said('PTG -|r') and Said('Auto Sold 1 junk item (25c)'),'confirmed sale reported with its value')
    assert(not Said('Auto Repaired'),'a repair request alone is not reported')
    repairCost=0;FireEvent('UPDATE_INVENTORY_DURABILITY')
    assert(Said('Auto Repaired (5s)'),'repair reported with its cost once nothing is left to repair')
    printed=#messages;FireEvent('PLAYER_MONEY')
    assert(#messages==printed,'repair reported once')
    repairCost=500
    FireEvent('BAG_UPDATE_DELAYED')
    assert(#sold==1 and #repairs==1,'one sale and one repair per visit')
    FireEvent('MERCHANT_CLOSED');MerchantFrame:Hide();interacting[5]=false
    assert(A.merchantVisit==nil)

    -- Frame already visible when MERCHANT_SHOW arrives: same single visit.
    bags[0][4]=3300
    interacting[5]=true;MerchantFrame:Show();FireEvent('MERCHANT_SHOW')
    assert(#sold==2 and sold[2]==3300 and #repairs==2,'one visit when the event follows the frame')
    FireEvent('MERCHANT_CLOSED');MerchantFrame:Hide();interacting[5]=false

    -- Gray equipment sells only with Auto Sell Gray Equipment on.
    assert(A:SetOption('sellGrayEquipment',true))
    interacting[5]=true;MerchantFrame:Show()
    assert(#sold==3 and sold[3]==1411,'gray weapon sold when enabled')
    FireEvent('MERCHANT_CLOSED');MerchantFrame:Hide();interacting[5]=false

    -- Opened in combat: the visit stays manual until reopened.
    bags[0][1]=3300;testCombat=true
    interacting[5]=true;MerchantFrame:Show()
    assert(#sold==3 and #repairs==3,'nothing in combat')
    testCombat=false;FireEvent('BAG_UPDATE_DELAYED')
    assert(#sold==3,'combat-opened visit stays manual')
    FireEvent('MERCHANT_CLOSED');MerchantFrame:Hide();interacting[5]=false

    -- Bill above Maximum Repair Cost (%) is skipped; features off leave the hook inert.
    repairCost=9000;bags[0][1]=nil
    interacting[5]=true;MerchantFrame:Show()
    assert(#repairs==3,'over-threshold bill skipped')
    assert(Said('Auto Repair skipped: bill exceeds Maximum Repair Cost (%) (90s)'),'skip says why, with the bill')
    FireEvent('MERCHANT_CLOSED');MerchantFrame:Hide();interacting[5]=false
    repairCost=500;bags[0][1]=3300
    assert(A:SetOption('sellJunk',false) and A:SetOption('repair',false))
    interacting[5]=true;MerchantFrame:Show()
    assert(#sold==3 and #repairs==3 and A.merchantVisit==nil,'disabled: hook does nothing')
    FireEvent('MERCHANT_CLOSED');MerchantFrame:Hide();interacting[5]=false

    -- Accept: gossip page -> detail page -> accepted. The gossip row omits the
    -- nilable repeatable flag and the legacy checks return nil, as Forever may.
    interacting[3]=true
    gossipAvailable={{questID=101,title='A'}}
    FireEvent('GOSSIP_SHOW')
    assert(calls[1]=='available:101','gossip quest selected')
    currentQuest=101;FireEvent('QUEST_DETAIL')
    assert(calls[2]=='accept:101','detail page accepted')
    assert(not Said('Picked up'),'accept request alone is not reported')
    printed=#messages;FireEvent('QUEST_ACCEPTED',999)
    assert(#messages==printed,'quests the player accepted by hand are not reported')
    FireEvent('QUEST_ACCEPTED',101)
    assert(Said('Picked up (A)'),'confirmed pickup reported with the quest title')

    -- Turn-in with required items: gossip -> progress -> reward pages all run.
    log[202]=true;questItems=3;gossipAvailable={};gossipActive={{questID=202,title='B',isComplete=true,isIgnored=false}}
    FireEvent('GOSSIP_SHOW')
    assert(calls[3]=='active:202','completed quest selected')
    currentQuest=202;completable=true;FireEvent('QUEST_PROGRESS')
    assert(calls[4]=='complete:202','progress page continued despite item hand-in')
    choices=1;FireEvent('QUEST_COMPLETE')
    assert(calls[5]=='reward:202:1','single reward taken')
    FireEvent('QUEST_TURNED_IN',202,1250,250)
    assert(Said('Turned in (B) (1,250 XP, 2s 50c)'),'turn-in reported with XP and money gained')

    -- Several reward choices stay manual; an incomplete progress page waits.
    log[303]=true;currentQuest=303;completable=false;FireEvent('QUEST_PROGRESS')
    assert(#calls==5,'incomplete progress page not continued')
    choices=2;FireEvent('QUEST_COMPLETE')
    assert(#calls==5,'reward choice left to the player')

    -- Repeatable and PvP offers stay manual.
    repeatable[404]=true;currentQuest=404;choices=0;FireEvent('QUEST_DETAIL')
    QuestFlagsPVP=function() return true end;currentQuest=405;FireEvent('QUEST_DETAIL')
    assert(#calls==5,'repeatable and PvP offers not accepted')
''')
print('forever_automation: ok')
