"""Buff Reminders bar builder and Bar Default: the one-time switch to the Bar
Default look, slot (per-icon) settings and their validation, the main display's
order, glow under a time left, text positions and time colors, presets per
class, and the new reminders (Ammo, Healthstone, Mana Gem). Mock only: native
rendering, glows, sounds and secure casting need in-game checks."""
from weapon_fixture import SETUP
from buff_fixture import BR
from harness import load

HELPERS = r'''
function Icon(key) for _,i in ipairs(addon.BuffReminders.frame.icons) do if i:IsShown() and i.entry and i.entry.key==key then return i end end end
function Presets() local ids={};for _,p in ipairs(addon.BuffReminders:Presets()) do ids[#ids+1]=p.id end;return table.concat(ids,',') end
ammoCount=0
function GetInventoryItemCount(unit,slot) assert(unit=='player' and slot==0);return ammoCount end
function GetInventoryItemTexture(unit,slot) return 132382 end
-- A bow (2504), a gun (2508), arrows (2512) and bullets (2516); thrown (2947).
local instant=C_Item.GetItemInfoInstant
local AMMO_ITEMS={[2504]={2,2},[2508]={2,3},[2947]={2,16},[2512]={6,2},[2516]={6,3}}
function C_Item.GetItemInfoInstant(id)
 local a=AMMO_ITEMS[id];if a then return id,'','','',6000+id,a[1],a[2] end
 return instant(id)
end
function Carry(id,n) table.insert(bags[1],{itemID=id,stackCount=n,isLocked=false});FireEvent('BAG_UPDATE',1);FireEvent('BAG_UPDATE_DELAYED') end
function Drop(id) for i,p in ipairs(bags[1]) do if p.itemID==id then table.remove(bags[1],i);break end end;FireEvent('BAG_UPDATE',1);FireEvent('BAG_UPDATE_DELAYED') end
'''

# Mage: Bar Default switch, slots, order, glow, texts, Mana Gem.
lua, _ = load(before=SETUP + BR + HELPERS)
lua.execute(r'''
local B,D,C=addon.BuffReminders,addon.BuffRemindersData,addon.ProfileCodec
-- Bar Default: a look saved before it switches once; a switched look keeps its changes.
local old=C.Copy(B.db);old.look={iconWidth=52,iconHeight=30,grow='right',borderSize=4};old.look.lookVersion=nil
D.Initialize(old)
local L=old.look
assert(L.lookVersion==2 and L.iconWidth==40 and L.iconHeight==32 and L.grow=='centerH' and L.borderSize==1,'older looks switch to Bar Default once')
assert(L.timerSize==16 and L.timer=='center' and L.chargeSize==10 and L.chargePosition=='topright' and L.statusSize==12 and L.statusPosition=='below','Bar Default texts')
assert(L.glow==false and L.soundName=='none' and L.timerOutline=='outline' and L.spacing==2,'no glow, no sound, outline, spacing 2')
local kept=C.Copy(B.db);kept.look.iconWidth=52;D.Initialize(kept)
assert(kept.look.iconWidth==52,'a Bar Default look keeps its changes')
local sc=C.Copy(B.db);sc.look={};sc.showCharges=false;D.Initialize(sc)
assert(sc.look.chargesShown==false,'the older Show charges off carries into the switched look')
local sc2=C.Copy(B.db);sc2.showCharges=false;sc2.look.chargesShown=true;D.Initialize(sc2)
assert(sc2.look.chargesShown==true,'only once: a switched look keeps its own Show Charges')
local function Bad(mutate) local copy=C.Copy(B.db);mutate(copy);return not pcall(D.Initialize,copy) end
assert(Bad(function(db) db.look.timer='middle' end),'unknown position refused')
assert(Bad(function(db) db.look.glowBelow=7 end),'glow time from the list only')
assert(Bad(function(db) db.look.timeColor={2,0,0} end),'colors 0 to 1')
-- Slots: only changed values are saved; bad ones are refused; unknown fields are kept.
assert(Bad(function(db) db.slots={arcaneIntellect={glowBelow=7}} end),'slot glow time checked')
assert(Bad(function(db) db.slots={arcaneIntellect={when='sometimes'}} end),'slot Show Condition checked')
assert(Bad(function(db) db.mainOrder={'food','food'} end),'order keys are unique')
local fine=C.Copy(B.db);fine.slots={arcaneIntellect={warn=2,glow=true,glowBelow=60,soundName='none',later=1}};D.Initialize(fine)
assert(fine.slots.arcaneIntellect.later==1 and fine.slots.arcaneIntellect.warn==2,'valid slots kept as saved')

known[1459]=true;known[1460]=true;known[168]=true
Aura('player',168,1800)
NoFood()
addon:SetModuleEnabled('buffReminders',true)
assert(Keys(B.shown).arcaneIntellect and not Keys(B.shown).manaGem,'no Mana Gem reminder before the spell is known')
-- Mana Gem: reminds while none is carried, once you can conjure one.
known[759]=true;FireEvent('SPELLS_CHANGED')
assert(Keys(B.shown).manaGem and Keys(B.shown).manaGem.status=='missing','Mana Gem missing')
counts[5514]=1;FireEvent('BAG_UPDATE_DELAYED');B:Update(true)
assert(not Keys(B.shown).manaGem,'a carried gem clears it')
counts[5514]=nil;FireEvent('BAG_UPDATE_DELAYED');B:Update(true)
assert(Keys(B.shown).manaGem,'used: back')
assert(Presets()=='all,mage','a Mage sees All and Mage: '..Presets())

-- Main display order: Earlier/Later and drag save db.mainOrder.
local keys=B:BarKeys(nil)
local first,second=keys[1],keys[2]
assert(B:MoveSlot(nil,1,2) and B:BarKeys(nil)[1]==second and B:BarKeys(nil)[2]==first,'moved later')
assert(B.db.mainOrder[1]==second,'order saved')
B:SetOption('when','always');B:Update(true)
assert(B.shown[1].key==second,'the display follows the order')
B:SetOption('when','needed')
assert(not B:SetOption('mainOrder',{}),'order changes only through the builder')
-- Remove and add on the main display.
assert(B:MainRemove('manaGem') and B.db.buffs.manaGem==false and not Keys(B.shown).manaGem,'removed: switched off')
assert(B:MainAdd('manaGem') and B.db.buffs.manaGem==true and Keys(B.shown).manaGem,'added: back on')

-- Times: 2 min or less red, 5 min or less yellow, longer white; Missing below the icon.
auras.player={};Aura('player',168,1800);Aura('player',1460,90);FireEvent('UNIT_AURA','player')
local ai=Icon('arcaneIntellect')
assert(ai and ai.timer:GetText()=='2m','time on the icon (rounded up)')
local c=ai.timer.color
assert(math.abs(c[1]-0.8)<0.01 and math.abs(c[2]-0.3)<0.01,'2 min or less: red')
assert(ai.status:GetText()=='Expiring' and ai.status.points[1][1]=='TOP' and ai.status.points[1][3]=='BOTTOM','Expiring below the icon')
assert(ai.timer.points[1][1]=='CENTER','time centered')
assert(not ai.glowing,'no glow by default')
-- Glow: on under 2 min for this reminder only (its slot), then back to the bar's.
assert(B:SetSlotOption('arcaneIntellect','glow',true) and B:SetSlotOption('arcaneIntellect','glowBelow',120))
B:Update(true)
assert(Icon('arcaneIntellect').glowing,'glows with 90 s left')
assert(B:SlotAlertCount('arcaneIntellect')==2,'two alert values changed')
assert(B:SetSlotOption('arcaneIntellect','glowBelow',60));B:Update(true)
assert(not Icon('arcaneIntellect').glowing,'not yet under 1 min')
assert(B:ClearSlotAlerts('arcaneIntellect') and B:SlotAlertCount('arcaneIntellect')==0 and B:Slot('arcaneIntellect')==nil,'Use Bar Settings')
assert(not B:SetSlotOption('arcaneIntellect','glowBelow',7),'slot values validated')
-- Positions: nine places for each text, with Fine Tune.
assert(B:SetLook(nil,'timer','topleft') and B:SetLook(nil,'timerX',3));B:Update(true)
local p=Icon('arcaneIntellect').timer.points[1]
assert(p[1]=='TOPLEFT' and p[4]==5,'Top Left, moved 3 right')
assert(B:SetLook(nil,'statusPosition','above'));B:Update(true)
p=Icon('arcaneIntellect').status.points[1]
assert(p[1]=='BOTTOM' and p[3]=='TOP','Above Icon')
assert(not B:SetLook(nil,'timer','nowhere'),'positions from the list only')
-- Show Time off for one reminder.
assert(B:SetSlotOption('arcaneIntellect','timeShown',false));B:Update(true)
assert(not Icon('arcaneIntellect').timer:IsShown(),'Show Time: off for this icon')
assert(B:UseBarDefault(nil) and B.db.look.timer=='center' and B.db.look.statusPosition=='below','Use Bar Default')
assert(B:Slot('arcaneIntellect').timeShown==false,'icon settings are kept')
assert(B:SetSlotOption('arcaneIntellect','timeShown',nil) and B:Slot('arcaneIntellect')==nil,'an emptied slot is removed')

-- The builder: Most Urgent Only shows one icon, which opens its own slot.
addon:ToggleConfig();addon:SelectConfigPage('buffReminders');local page=addon:EnsureConfigPage('buffReminders');page:Refresh()
local bd=page.builder
assert(B:SetOption('mode','text'))
bd.urgent.scripts.OnClick(bd.urgent)
assert(B.db.mode=='single','Most Urgent Only on')
local keys=B:BarKeys(nil)
local shown;for _,b in ipairs(bd.host.icons) do if b:IsShown() then assert(not shown,'one icon');shown=b end end
assert(shown and keys[shown.slotIndex]==shown.entry.key,'the icon shown opens its own slot')
bd.urgent.scripts.OnClick(bd.urgent)
assert(B.db.mode=='text','Most Urgent Only off: back to Text, not Icons')
assert(B:SetOption('mode','icons'));page:Refresh()
-- Glow Color in a slot's popout: Cancel leaves no override behind.
local index;for i,k in ipairs(B:BarKeys(nil)) do if k=='arcaneIntellect' then index=i end end
assert(B:SetSlotOption('arcaneIntellect','glow',true))
bd.slotTab='alerts';bd:OpenSlot(index,bd.host.icons[index] or bd.stage)
local swatch=bd.slotMenu.controls.glowColor
assert(swatch and swatch:IsShown(),'Glow Color shown once the glow is on')
swatch.scripts.OnClick(swatch)
ColorPickerFrame.r,ColorPickerFrame.g,ColorPickerFrame.b=0.1,0.2,0.3;ColorPickerFrame.swatchFunc()
assert(B:Slot('arcaneIntellect').glowColor[1]==0.1,'picking sets the override')
ColorPickerFrame.info.cancelFunc()
assert(B:Slot('arcaneIntellect').glowColor==nil and B:SlotAlertCount('arcaneIntellect')==1,'Cancel restores: no override')
bd:CloseAll()
''')

# Hunter: Ammo (200 or fewer), Hunter-only presets.
lua, _ = load(before=SETUP + BR + HELPERS + "testClass='HUNTER'")
lua.execute(r'''
local B,D=addon.BuffReminders,addon.BuffRemindersData
NoFood()
-- No ranged weapon that takes ammo: no Ammo reminder at all, even with none equipped.
addon:SetModuleEnabled('buffReminders',true)
assert(B.db.buffs.ammo==true and not Keys(B.shown).ammo,'no bow or gun: nothing')
weaponIDs[18]=2947;B:Update(true)
assert(not Keys(B.shown).ammo,'thrown weapons take no ammo')
weaponIDs[18]=2504;B:Update(true)
assert(not Keys(B.shown).ammo,'a bow but no arrows anywhere: nothing')
Carry(2516,200);B:Update(true)
assert(not Keys(B.shown).ammo,'bullets do not count for a bow')
Carry(2512,200);B:Update(true)
assert(Keys(B.shown).ammo and Keys(B.shown).ammo.status=='missing','arrows in bags, none equipped: missing')
assert(Icon('ammo').icon.texture==B:ItemIcon(2512),'the arrows in your bags show')
weaponIDs[0]=2512;ammoCount=1000;B:Update(true)
assert(not Keys(B.shown).ammo,'plenty of ammo: nothing')
ammoCount=150;B:Update(true)
local a=Keys(B.shown).ammo
assert(a and a.status=='expiring' and a.charges==150,'200 or fewer: running low')
local icon=Icon('ammo')
assert(icon and icon.count:GetText()=='150','count on the icon')
weaponIDs[0]=nil;ammoCount=0;B:Update(true)
assert(Keys(B.shown).ammo.status=='missing','none equipped: missing')
-- A gun takes bullets.
weaponIDs[18]=2508;B:Update(true)
assert(Keys(B.shown).ammo and Icon('ammo').icon.texture==B:ItemIcon(2516),'a gun: the bullets in your bags')
Drop(2516);B:Update(true)
assert(not Keys(B.shown).ammo,'a gun and no bullets anywhere: nothing')
weaponIDs[18]=2504
assert(not Button('ammo') or not Button('ammo'):GetAttribute('type1'),'nothing to click for ammo')
assert(Presets()=='all,hunter','a Hunter sees All and Hunter: '..Presets())
''')

# Warlock: Healthstone; Warrior and Rogue: ammo off unless switched on.
lua, _ = load(before=SETUP + BR + HELPERS + "testClass='WARLOCK'")
lua.execute(r'''
local B,D=addon.BuffReminders,addon.BuffRemindersData
NoFood()
known[6201]=true
addon:SetModuleEnabled('buffReminders',true)
local h=Keys(B.shown).healthstone
assert(h and h.status=='missing','no Healthstone carried')
assert(B:Resource(D.byKey.healthstone)=='none','no Soul Shard: can not make one')
counts[6265]=1;FireEvent('BAG_UPDATE_DELAYED')
assert(B:Resource(D.byKey.healthstone)=='ok','a Soul Shard: can make one')
counts[5512]=1;FireEvent('BAG_UPDATE_DELAYED');B:Update(true)
assert(not Keys(B.shown).healthstone,'carried: cleared')
assert(Presets()=='all,warlock','a Warlock sees All and Warlock: '..Presets())
''')
lua, _ = load(before=SETUP + BR + HELPERS + "testClass='WARRIOR'")
lua.execute(r'''
local B=addon.BuffReminders
NoFood()
addon:SetModuleEnabled('buffReminders',true)
assert(B.db.buffs.ammoWarrior==false and not Keys(B.shown).ammoWarrior,'Warrior ammo off by default')
assert(B:SetBuff('ammoWarrior',true));B:Update(true)
assert(not Keys(B.shown).ammoWarrior,'switched on, but no bow or gun: nothing')
weaponIDs[18]=2508;Carry(2516,400);B:Update(true)
assert(Keys(B.shown).ammoWarrior and Keys(B.shown).ammoWarrior.status=='missing','a gun and bullets: tracked')
assert(Presets()=='all','no class preset for Warriors: '..Presets())
''')
lua, _ = load(before=SETUP + BR + HELPERS + "testClass='PRIEST'")
lua.execute(r'''
local B=addon.BuffReminders
NoFood()
addon:SetModuleEnabled('buffReminders',true)
assert(B.db.buffs.fearWard==true and not Keys(B.shown).fearWard,'Fear Ward on by default, only once known')
known[6346]=true;FireEvent('SPELLS_CHANGED')
assert(Keys(B.shown).fearWard and Keys(B.shown).fearWard.status=='missing','Fear Ward missing')
Aura('player',6346,600);FireEvent('UNIT_AURA','player')
assert(not Keys(B.shown).fearWard,'Fear Ward on you')
assert(Presets()=='all,priestGroup,priestSelf','a Priest sees both Priest presets: '..Presets())
''')
print('PASS Buff Reminders builder: Bar Default switch, slot settings and validation, main order, glow under a time left, text positions and time colors, presets per class, Ammo, Healthstone, Mana Gem')
