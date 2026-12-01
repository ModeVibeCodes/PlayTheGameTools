"""Buff Reminders custom bars: saved-data validation, presets, placement (a
built-in reminder lives on one bar; off or deleted bars give it back), custom
buff, item and weapon entries, per-bar When, Where and Show, member tiles with
class filters, secure click pools and frozen combat layouts per bar, Edit Mode
elements and Style cards, profile export and import, and the Custom Bars
section of the settings page. Mock only: native rendering, secure casting and
Forever aura secrecy need in-game checks."""
from weapon_fixture import SETUP
from buff_fixture import BR
from harness import load

EXTRA = r'''
testClass='PALADIN'
spellNames[25898]='Greater Blessing of Kings';spellNames[25782]='Greater Blessing of Might'
spellNames[19834]='Blessing of Might';spellNames[25291]='Blessing of Might'
spellNames[465]='Devotion Aura';spellNames[20911]='Blessing of Sanctuary'
spellNames[8686]='Instant Poison'
Enum.SpellBookSpellBank={Player=0};Enum.SpellBookItemType={Spell=1,Flyout=2}
book={{spellID=19740,name='Blessing of Might'},{spellID=19834,name='Blessing of Might'},{spellID=20217,name='Blessing of Kings'},
 {spellID=465,name='Devotion Aura'},{spellID=999,name='Seal of Fury',isPassive=true}}
C_SpellBook.GetNumSpellBookSkillLines=function() return 1 end
C_SpellBook.GetSpellBookSkillLineInfo=function(i) return {name='Holy',itemIndexOffset=0,numSpellBookItems=#book} end
C_SpellBook.GetSpellBookItemInfo=function(slot,bank)
 local b=book[slot];if not b then return end
 return {spellID=b.spellID,name=b.name,itemType=1,isPassive=b.isPassive==true,iconID=1}
end
C_Spell.GetSpellIDForSpellIdentifier=function(text)
 if type(text)=='number' then return text end
 local best;for id,n in pairs(spellNames) do if n==text and (not best or id>best) then best=id end end;return best
end
C_Spell.IsSpellHelpful=function(id) return id~=999 end
connected={}
function UnitIsConnected(unit) return connected[unit]~=false end
cursor=nil
function GetCursorInfo() if cursor then return cursor[1],cursor[2],cursor[3],cursor[4] end end
function ClearCursor() cursor=nil end
function Rec(id) return addon.BuffReminders.barById[id] end
function Shown(rec) local out={};for _,e in ipairs(rec.shown or {}) do out[e.key]=e end;return out end
function PoolButton(pool,key) for _,b in ipairs(addon.BuffReminders.securePool[pool] or {}) do if b:IsShown() and b.dismissKey==key then return b end end end
'''

lua, _ = load(before=SETUP + BR + EXTRA)
lua.execute(r'''
local B,D,PM,C=addon.BuffReminders,addon.BuffRemindersData,addon.PositionManager,addon.ProfileCodec
-- Saved data: older profiles get an empty custom table; bad data is refused, never reset.
assert(type(B.db.custom)=='table' and B.db.custom.nextId==1 and #B.db.custom.bars==0,'empty custom bars by default')
local function Bad(mutate)
    local copy=C.Copy(B.db);mutate(copy.custom)
    return not pcall(D.Initialize,copy)
end
local function Bar(id,extra) local b={id=id,name='X',entries={}};for k,v in pairs(extra or {}) do b[k]=v end;return b end
assert(Bad(function(c) c.nextId=2;c.bars={Bar(1,{entries={{kind='nope'}}})} end),'unknown entry kind refused')
assert(Bad(function(c) c.nextId=3;c.bars={Bar(1,{entries={{kind='builtin',key='food'}}}),Bar(2,{entries={{kind='builtin',key='food'}}})} end),'a built-in reminder lives on one bar')
assert(Bad(function(c) c.nextId=2;c.bars={Bar(1,{where={world=false,dungeon=false,raid=false,battleground=false}})} end),'a bar must show somewhere')
assert(Bad(function(c) c.nextId=1;c.bars={Bar(1)} end),'ids come from the counter')
assert(Bad(function(c) c.nextId=3;c.bars={Bar(1,{entries={{kind='buff',uid=1,spell=20217}}})} end),'entry ids are unique too')
assert(Bad(function(c) c.nextId=10;c.bars={};for i=1,9 do c.bars[i]=Bar(i) end end),'at most 8 bars')
assert(not Bad(function(c) c.nextId=3;c.bars={Bar(1,{entries={{kind='builtin',key='removedLater'},{kind='buff',uid=2,spell=20217}}})} end),'unknown built-in keys are kept and ignored')
local filled=C.Copy(B.db);filled.custom.nextId=2;filled.custom.bars={Bar(1)};D.Initialize(filled)
local fb=filled.custom.bars[1]
assert(fb.when=='needed' and fb.group=='always' and fb.enabled and fb.where.world and fb.where.battleground and fb.look.title==true and fb.look.iconWidth==40,'bar defaults: When Needed, Everywhere, Always')

known[19740]=true;known[19834]=true;known[20217]=true;known[465]=true
NoFood()
addon:SetModuleEnabled('buffReminders',true)
assert(B.active and B.class=='PALADIN' and Keys(B.shown).blessing,'blessing reminds on the main display')

-- Presets: only the character's own reminders; nothing created automatically.
assert(not B:NewBarFromPreset('totems'),'Totems is for Shamans')
local ok,blessId=B:NewBarFromPreset('blessings')
assert(ok and blessId==1,'Blessings preset')
local bless=B:FindBar(1)
assert(bless.name=='Blessings' and bless.classes.PALADIN and bless.group=='group' and bless.entries[1].key=='blessing','Blessings: Paladin, in a group')
local rb=Rec(1)
assert(rb and rb.frame and B:Home('blessing')==rb,'the blessing moved to its bar')
assert(not Keys(B.shown).blessing,'no longer on the main display')
assert(not rb.frame:IsShown() and #rb.shown==0,'Only in a group: hidden while solo')
assert(PM.elements['buffRemindersCustom:1'] and PM.elements['buffRemindersCustom:1'].editMode and PM.elements['buffRemindersCustom:1'].label=='Buff Reminders: Blessings','its own Edit Mode element')
-- In a group: the blessing on you plus one tile per member.
members.party1={name='Tankard',class='WARRIOR'};members.party2={name='Fizzle',class='MAGE'}
testGroup=true;FireEvent('GROUP_ROSTER_UPDATE')
assert(Shown(rb).blessing and rb.frame:IsShown(),'shows in a group')
assert(#rb.groupSlots==2 and rb.groupSlots[1].member.name=='Tankard','member tiles on the bar')
assert(not B:GroupApplies() and not B.groupFrame:IsShown(),'the group watcher no longer shows it')
local tile=PoolButton('bar1g') or (B.securePool.bar1g and B.securePool.bar1g[1])
assert(tile and tile:IsShown() and tile:GetAttribute('unit1')=='party1','a tile casts on that member')

-- All: food and weapon enhancements for this class; switched-off built-ins switch on.
assert(B.db.buffs.weaponOil==false)
local ok2,allId,skipped=B:NewBarFromPreset('all')
local all=B:FindBar(allId)
assert(ok2 and all.name=='All' and #all.entries==2 and all.entries[1].key=='food' and all.entries[2].key=='weaponOil' and #skipped==0,'All: food and oils for a Paladin')
assert(B.db.buffs.food and B.db.buffs.weaponOil,'placed reminders switch on')
local ok3,_,again=B:NewBarFromPreset('all')
assert(ok3 and #B:FindBar(3).entries==0 and #again==2 and again[1]:find('All'),'a second All leaves placed reminders where they are')
assert(B:DeleteBar(3) and not Rec(3) and not PM.elements['buffRemindersCustom:3'],'delete removes the bar and its element')
local placedOk,reason,where=B:AddEntry(blessId,{kind='builtin',key='food'})
assert(not placedOk and reason=='placed' and where.id==allId,'already placed in another bar')

-- Custom buff on you: any rank by name, alternatives, own Warn before expiry.
local okK,index=B:AddEntry(allId,{kind='buff',spell=20217,check='self'})
assert(okK and index==3)
local kings=B:FindBar(allId).entries[3]
local key='custom:'..kings.uid
local ra=Rec(allId)
assert(Shown(ra)[key] and Shown(ra)[key].status=='missing','custom buff missing')
local kb=PoolButton(ra.pool,key)
assert(kb and kb:GetAttribute('type1')=='spell' and kb:GetAttribute('spell1')==20217 and kb:GetAttribute('unit1')=='player','click casts it on you')
Aura('player',25898,1800);FireEvent('UNIT_AURA','player')
assert(Shown(ra)[key],'Greater Blessing of Kings does not count yet')
assert(B:SetEntryOption(allId,3,'also',{25898}))
FireEvent('UNIT_AURA','player')
assert(not Shown(ra)[key],'Also counts: the greater version counts')
auras.player={};Aura('player',20217,200);FireEvent('UNIT_AURA','player')
assert(Shown(ra)[key] and Shown(ra)[key].status=='expiring','automatic warning at 25% of the read duration')
assert(B:SetEntryOption(allId,3,'warn',2))
FireEvent('UNIT_AURA','player')
assert(not Shown(ra)[key],'its own Warn before expiry: 2 min')
assert(B:SetEntryOption(allId,3,'warn',0))
-- Combat: estimates count down with the plain number; slots frozen per bar.
FireEvent('UNIT_AURA','player')
local slotIndex
for i,s in ipairs(ra.slots) do if s.keys==key then slotIndex=i end end
Combat(true)
assert(ra.frozen and #ra.frozen==#ra.slots,'bar layout frozen at combat start')
Advance(60)
local icon=ra.slots[slotIndex].region
assert(Shown(ra)[key].estimated and icon.timer:GetText()=='3m','counted from the last read, no ~')
assert(not B:AddEntry(allId,{kind='buff',spell=465}),'bars do not change in combat')
Combat(false)
assert(not ra.frozen,'thawed after combat')

-- Custom item: the use spell's aura counts; count in bags; click uses it.
local okI,itemIndex=B:AddEntry(allId,{kind='item',item=6949})
local item=B:FindBar(allId).entries[itemIndex]
local ikey='custom:'..item.uid
assert(okI and Shown(ra)[ikey] and Shown(ra)[ikey].resource=='ok','item reminder')
local ib=PoolButton(ra.pool,ikey)
assert(ib and ib:GetAttribute('type1')=='item' and ib:GetAttribute('item1')=='item:6949','click uses the item')
Aura('player',8686,1800);FireEvent('UNIT_AURA','player')
assert(not Shown(ra)[ikey],'its aura counts')
-- Applies to: the off-hand weapon (temporary enchant).
assert(B:SetEntryOption(allId,itemIndex,'appliesTo','off'))
assert(B:FindBar(allId).entries[itemIndex].kind=='weapon' and B:FindBar(allId).entries[itemIndex].hand==2)
FireEvent('UNIT_INVENTORY_CHANGED','player')
assert(Shown(ra)[ikey] and Shown(ra)[ikey].status=='missing','no temporary enchant on the off hand')
local wb=PoolButton(ra.pool,ikey)
assert(wb and wb:GetAttribute('target-slot1')==17,'used on the off-hand weapon')
enchants[1]={{hasEnchant=true,enchantType=2,timeLeft=1800000,enchantIconID=1,enchantID=5}}
FireEvent('WEAPON_ENCHANT_CHANGED')
assert(not Shown(ra)[ikey],'enchant found')

-- Custom group buff: each member, only the classes chosen.
local okM,mIndex=B:AddEntry(blessId,{kind='buff',spell=20217,check='members'})
assert(okM==false,'one spell lives on one bar')
assert(B:RemoveEntry(allId,3))
okM,mIndex=B:AddEntry(blessId,{kind='buff',spell=20217,check='members',mine=true,classes={WARRIOR=true}})
FireEvent('GROUP_ROSTER_UPDATE')
local rows=B:GroupEntries(rb)
local kingsRow
for _,r in ipairs(rows) do if r.buff.custom then kingsRow=r end end
assert(kingsRow and #kingsRow.members==1 and kingsRow.members[1].name=='Tankard','members to check: Warriors only')
assert(kingsRow.members[1].status=='missing')
spellNames[25899]='Blessing of Kings';Aura('party1',25899,1800);FireEvent('UNIT_AURA','party1')
for _,r in ipairs(B:GroupEntries(rb)) do if r.buff.custom then kingsRow=r end end
assert(kingsRow.members[1].status=='ok','any rank on a member counts, matched by name')
assert(not Shown(rb)['custom:'..B:FindBar(blessId).entries[mIndex].uid],'not reminded on you: you are no Warrior')
connected.party1=false
rows=B:GroupEntries(rb);kingsRow=nil
for _,r in ipairs(rows) do if r.buff.custom then kingsRow=r end end
assert(not kingsRow,'offline members are skipped')
connected.party1=nil

-- Bar visibility: its own When and Where; off gives built-ins back.
assert(B:SetBarOption(allId,'when','neededOOC'))
Combat(true)
assert(#ra.shown==0 and not ra.frame:IsShown(),'When Needed (OOC): hidden in combat')
Combat(false)
assert(B:SetBarOption(allId,'when','needed'))
assert(B:SetBarPlace(allId,'world',false))
assert(#ra.shown==0,'not in the open world')
assert(not B:SetBarPlace(allId,'dungeon',false) or not B:SetBarPlace(allId,'raid',false) or not B:SetBarPlace(allId,'battleground',false),'never nowhere')
assert(B:SetBarPlace(allId,'everywhere') and B:BarEverywhere(B:FindBar(allId)),'Everywhere')
assert(B:SetBarOption(allId,'enabled',false))
assert(B:Home('food')==B and not PM.elements['buffRemindersCustom:'..allId].editMode,'a bar that is off gives its built-ins back')
assert(B:SetBarOption(allId,'enabled',true) and B:Home('food')==ra)
assert(B:SetBarClass(allId,'WARRIOR',true) and B:Home('food')==B,'a bar for other classes does not apply')
assert(B:SetBarClass(allId,'WARRIOR',false) and B:Home('food')==ra)
assert(B:SetBarOption(allId,'name','  Consumables  ') and B:FindBar(allId).name=='Consumables','names are trimmed')
assert(PM.elements['buffRemindersCustom:'..allId].label=='Buff Reminders: Consumables','Edit Mode label follows the name')
assert(not B:SetBarOption(allId,'name',string.rep('x',40)),'names up to 32 letters')
assert(B:MoveEntry(allId,1,1) and B:FindBar(allId).entries[2].key=='food','Earlier and Later')

-- Edit Mode: samples per bar and the bar's Style card.
assert(addon:SetEditMode(true))
assert(ra.slots[1] and ra.slots[1].entry.sample,'samples while placing')
local card=addon.editWindow.styleCard
local barId='buffRemindersCustom:'..allId
assert(PM:SelectElement(barId) and card:IsShown())
local titles={};for _,g in ipairs(PM.elements[barId].styleGroups) do titles[#titles+1]=g.title end
assert(table.concat(titles,'|')=='Display|Icons|Timer text|Hand labels|Member tiles','bar card groups: '..table.concat(titles,'|'))
local spec=PM.elements[barId].styleGroups
spec[1].rows[1].set('down');spec[2].rows[1].set(52)
local look=B:FindBar(allId).look
assert(look.grow=='down' and look.iconWidth==52 and B.db.look.iconWidth==40,'the bar has its own look')
spec[1].rows[4].set(false)
assert(look.title==false,'Bar title switch')
assert(not B:SetBarLook(allId,'look','iconWidth',500),'validated')
assert(PM:ResetLayout(barId) and B:FindBar(allId).look.iconWidth==40 and B:FindBar(allId).look.title==true,'Reset copies the main look')
assert(B:SetBarOption(allId,'enabled',false) and not ra.frame:IsShown(),'a bar that is off shows no samples')
assert(B:SetBarOption(allId,'enabled',true) and ra.frame:IsShown())
local sampleTiles=0;for _,t in ipairs(rb.frame.tiles) do if t:IsShown() then sampleTiles=sampleTiles+1 end end
assert(sampleTiles==4,'sample member tiles while placing')
addon:SetEditMode(false)
-- Leaving the group: the bar keeps its icon, and no tiles from before stay drawn.
assert(B:SetBarOption(blessId,'group','always'))
members={};testGroup=false;FireEvent('GROUP_ROSTER_UPDATE')
local stale=0;for _,t in ipairs(rb.frame.tiles) do if t:IsShown() then stale=stale+1 end end
assert(rb.frame:IsShown() and #rb.groupSlots==0 and stale==0,'old member tiles are cleared')

-- Sound: each display's own switch counts for the reminders on it.
SOUNDKIT={RAID_WARNING=1};sounds=0;function PlaySound() sounds=sounds+1 end
B.db.look.sound=false;B:FindBar(allId).look.sound=true
known[25780]=true;assert(B:SetBuff('righteousFury',true))
assert(Keys(B.shown).righteousFury and sounds==0,'a new main-display reminder: the main display is silent')
assert(B:AddEntry(allId,{kind='buff',spell=465,check='self'}))
assert(sounds==1,'a new reminder on a bar with Sound on plays it')

-- Adding by name, ID and drag.
local byName=B:EntryFromText('Blessing of Might')
assert(byName.kind=='buff' and byName.spell==25291,'a typed name resolves to a spell')
local byId=B:EntryFromText('6947')
assert(byId.kind=='item' and byId.item==6947,'an ID that is no spell is an item')
cursor={'spell',1,'spell',465}
local dragged=B:EntryFromCursor()
assert(dragged.kind=='buff' and dragged.spell==465,'a dragged spell')
cursor={'item',6949}
assert(B:EntryFromCursor().item==6949,'a dragged item')
cursor=nil
-- Ranks: the spellbook's highest rank of the name is cast.
local chain=B:SpellRanks(19740)
assert(chain[1]==19740 and B:Best(chain)==19834,'highest known rank by name')

-- The bar maker's list: every reminder, placed ones marked with their bar.
local groups=B:Catalog(blessId)
local byTitle={};for _,g in ipairs(groups) do byTitle[g.title]=g end
assert(byTitle.Paladin and byTitle.General and byTitle['Your spells'] and byTitle['In your bags'],'list groups')
local food
for _,i in ipairs(byTitle.General.items) do if i.entry.key=='food' then food=i end end
assert(food.status=='placed' and food.placedIn=='Consumables','Already placed in Consumables')
for _,i in ipairs(byTitle['Your spells'].items) do assert(i.info.label~='Seal of Fury','passive spells are left out') end

-- Saved bars travel with profile export.
local P=addon.ProfileManager
local text=P:Export(P.activeName)
local decoded=C.Decode(text)
assert(#decoded.profile.modules.buffReminders.custom.bars==2,'bars export with the profile')
local okImp,why,name=P:Import(text)
assert(okImp,why)
assert(#P.root.profiles[name].modules.buffReminders.custom.bars==2,'and import')
''')

# The Custom Bars section of the settings page.
lua.execute(r'''
local B,D=addon.BuffReminders,addon.BuffRemindersData
addon:ToggleConfig();addon:SelectConfigPage('buffReminders')
local page=addon:EnsureConfigPage('buffReminders')
page:Refresh()
local buttons,ed=page.customButtons,page.customEditor
assert(buttons.new.label:GetText()=='Create New Reminder Bar' and buttons.preset.label:GetText()=='Create from Preset')
assert(buttons.count:GetText()=='2 of 8 bars')
local found={}
for _,e in ipairs(page.searchEntries) do found[e.label]=true end
assert(found['Custom Bars'] and found['Create New Reminder Bar'] and found['Bar name'] and found['Show'] and found['When'] and found['Everywhere'] and found['Delete Bar'],'searchable')
-- Built-in chips say where a reminder is.
local foodChip
for _,chip in ipairs(page.generalChips) do if chip.item.key=='food' then foodChip=chip end end
assert(foodChip.label:GetText()=='Food buff  ·  Consumables','chips name the bar')
-- Create New Reminder Bar opens the list; a placed reminder is greyed and refused.
buttons.new.scripts.OnClick(buttons.new)
local bar=B:SelectedBar()
assert(bar.name=='New Bar 3' and ed.picking,'a new bar opens the list')
local placedRow,auraRow
for _,b in ipairs(ed.picks) do
    if b.item and b.item.entry and b.item.entry.key=='food' then placedRow=b end
    if b.item and b.item.entry and b.item.entry.key=='paladinAura' then auraRow=b end
end
assert(auraRow and auraRow.where:GetText()=='On Buff Reminders','main-display reminders listed normally')
if not placedRow then
    ed.next.scripts.OnClick(ed.next)
    for _,b in ipairs(ed.picks) do if b.item and b.item.entry and b.item.entry.key=='food' then placedRow=b end end
end
assert(placedRow and placedRow.where:GetText()=='Already placed in Consumables' and placedRow.icon.desaturated,'Already placed in Consumables')
placedRow.scripts.OnClick(placedRow)
assert(ed.status:find('Remove it there first') and #bar.entries==0,'placed reminders are refused')
ed.prev.scripts.OnClick(ed.prev)
ed.plus.scripts.OnClick(ed.plus)
assert(not ed.picking)
ed.plus.scripts.OnClick(ed.plus)
for _,b in ipairs(ed.picks) do if b.item and b.item.entry and b.item.entry.key=='paladinAura' then auraRow=b end end
auraRow.scripts.OnClick(auraRow)
assert(#bar.entries==1 and bar.entries[1].key=='paladinAura' and ed.sel==1 and not ed.picking,'the pick lands in the bar')
assert(ed.live:IsShown() and ed.liveTitle:GetText()=='Paladin aura' and ed.fChoice.control:IsShown() and ed.fChoice.label:GetText()=='Aura to cast','its settings right under the bar')
assert(B:Home('paladinAura')==B.barById[bar.id],'moved off the main display')
-- Drop a spell on the +.
cursor={'spell',1,'spell',465}
ed.plus.scripts.OnReceiveDrag(ed.plus)
assert(ed.status:find('already placed') or #bar.entries==2,'drop adds or explains')
cursor={'spell',1,'spell',19740}
ed.plus.scripts.OnReceiveDrag(ed.plus)
assert(bar.entries[#bar.entries].kind=='buff' and bar.entries[#bar.entries].spell==19740 and cursor==nil,'a dropped spell becomes a custom buff')
assert(ed.fCheck.control:IsShown() and ed.fMine.control:IsShown() and ed.fWarn.control:IsShown() and ed.earlier:IsShown(),'custom buff settings and move arrows')
ed.earlier.scripts.OnClick(ed.earlier)
local n=#bar.entries
assert(ed.sel==n-1 and bar.entries[n-1].spell==19740,'move earlier')
-- Bar settings below.
page.customName:SetText('Solo');page.customName.scripts.OnEnterPressed(page.customName)
assert(bar.name=='Solo','Bar name')
page.customShow.scripts.OnClick(page.customShow)
local rows=page.customShow.rows
assert(rows[2].label:GetText()=='Only in a group')
rows[2].scripts.OnClick(rows[2])
assert(bar.group=='group','Show')
page.customWhen.scripts.OnClick(page.customWhen)
assert(page.customWhen.rows[1].label:GetText()=='When Needed' and #page.customWhen.rows==4,'When: no Same as Buff Reminders')
page.customWhen.menu:Hide()
assert(page.customWhere[1].label:GetText()=='Everywhere' and page.customWhere[1].selected,'Everywhere by default')
page.customWhere[2].scripts.OnClick(page.customWhere[2])
assert(not bar.where.world and not page.customWhere[1].selected,'one place off')
page.customWhere[1].scripts.OnClick(page.customWhere[1])
assert(bar.where.world,'Everywhere again')
page.customClasses[2].scripts.OnClick(page.customClasses[2])
assert(bar.classes.PALADIN,'Classes')
-- Remove sends a built-in back; delete asks once more.
for i,e in ipairs(bar.entries) do if e.key=='paladinAura' then ed.sel=i end end;page:Refresh()
ed.remove.scripts.OnClick(ed.remove)
assert(B:Home('paladinAura')==B and ed.status:find('back on the main'),'Remove gives it back')
local del=page.customActions.delete
del.scripts.OnClick(del)
assert(B:FindBar(bar.id) and del.label:GetText()=='Click again to delete','asks first')
del.scripts.OnClick(del)
assert(not B:FindBar(bar.id) and buttons.count:GetText()=='2 of 8 bars','deleted')
-- Combat: nothing on the page changes bars.
Combat(true);page:Refresh()
assert(not buttons.new.enabled and not page.customActions.delete.enabled,'disabled in combat')
Combat(false);page:Refresh()
assert(buttons.new.enabled)
-- Deleting the last bar takes its settings rows off the page.
local ids={};for _,b in ipairs(B.db.custom.bars) do ids[#ids+1]=b.id end
for _,id in ipairs(ids) do assert(B:DeleteBar(id)) end
page:Refresh()
assert(not page.customName:GetParent().row:IsShown() and not page.customActions.delete:GetParent().row:IsShown(),'bar settings leave with the last bar')
assert(ed.statusText:IsShown() and B:Home('food')==B,'reminders back on the main display')
''')
print('PASS Buff Reminders custom bars: validation, presets, placement, custom buffs/items/weapons, member tiles and class filters, per-bar When/Where/Show, click pools and frozen combat layouts, Edit Mode cards, export/import, settings page')
