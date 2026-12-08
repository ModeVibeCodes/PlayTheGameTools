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
assert(not B:NewBarFromPreset('blessings'),'retired preset ids are refused')
local ids={};for _,p in ipairs(B:Presets()) do ids[#ids+1]=p.id end
assert(table.concat(ids,',')=='all,paladin','a Paladin sees All and Paladin only: '..table.concat(ids,','))
assert(not B:NewBarFromPreset('raid'),'no Raid Consumables preset')
local ok,blessId=B:NewBarFromPreset('paladin')
assert(ok and blessId==1,'Paladin preset')
local bless=B:FindBar(1)
assert(bless.name=='Paladin' and bless.classes.PALADIN and bless.entries[1].key=='blessing','Paladin: the blessing first')
assert(B:SetBarOption(1,'group','group') and bless.group=='group','When to Show: Group')
local rb=Rec(1)
assert(rb and rb.frame and B:Home('blessing')==rb,'the blessing moved to its bar')
assert(not Keys(B.shown).blessing,'no longer on the main display')
assert(not rb.frame:IsShown() and #rb.shown==0,'Only in a group: hidden while solo')
assert(PM.elements['buffRemindersCustom:1'] and PM.elements['buffRemindersCustom:1'].editMode and PM.elements['buffRemindersCustom:1'].label=='Buff Reminders: Paladin','its own Edit Mode element')
-- In a group: the blessing on you plus one tile per member.
members.party1={name='Tankard',class='WARRIOR'};members.party2={name='Fizzle',class='MAGE'}
testGroup=true;FireEvent('GROUP_ROSTER_UPDATE')
assert(Shown(rb).blessing and rb.frame:IsShown(),'shows in a group')
assert(#rb.groupSlots==2 and rb.groupSlots[1].member.name=='Tankard','member tiles on the bar')
assert(not B:GroupApplies() and not B.groupFrame:IsShown(),'the group watcher no longer shows it')
local tile=PoolButton('bar1g') or (B.securePool.bar1g and B.securePool.bar1g[1])
assert(tile and tile:IsShown() and tile:GetAttribute('unit1')=='party1','a tile casts on that member')

-- All: food and weapon enhancements for this class; switched-off built-ins switch on.
assert(B.db.buffs.weaponOil==false and B.db.buffs.weaponOilOff==false)
local ok2,allId,skipped=B:NewBarFromPreset('all')
local all=B:FindBar(allId)
assert(ok2 and all.name=='All' and #all.entries==3 and all.entries[1].key=='food' and all.entries[2].key=='weaponOil' and all.entries[3].key=='weaponOilOff' and #skipped==0,'All: food and oils for both hands for a Paladin')
assert(B.db.buffs.food and B.db.buffs.weaponOil and B.db.buffs.weaponOilOff,'placed reminders switch on')
local ok3,why,again=B:NewBarFromPreset('all')
assert(not ok3 and why=='empty' and #again==3 and again[1]:find('All') and #B.db.custom.bars==2,'a second All makes no empty bar')
local ok4,emptyId=B:NewBar()
assert(ok4 and B:DeleteBar(emptyId) and not Rec(emptyId) and not PM.elements['buffRemindersCustom:'..emptyId],'delete removes the bar and its element')
local placedOk,reason,where=B:AddEntry(blessId,{kind='builtin',key='food'})
assert(not placedOk and reason=='placed' and where.id==allId,'already placed in another bar')

-- Custom buff on you: any rank by name, alternatives, own Warn before expiry.
local okK,index=B:AddEntry(allId,{kind='buff',spell=20217,check='self'})
assert(okK and index==4,"after food and both oils")
local kings=B:FindBar(allId).entries[4]
local key='custom:'..kings.uid
local ra=Rec(allId)
assert(Shown(ra)[key] and Shown(ra)[key].status=='missing','custom buff missing')
local kb=PoolButton(ra.pool,key)
assert(kb and kb:GetAttribute('type1')=='spell' and kb:GetAttribute('spell1')==20217 and kb:GetAttribute('unit1')=='player','click casts it on you')
Aura('player',25898,1800);FireEvent('UNIT_AURA','player')
assert(Shown(ra)[key],'Greater Blessing of Kings does not count yet')
assert(B:SetEntryOption(allId,4,'also',{25898}))
FireEvent('UNIT_AURA','player')
assert(not Shown(ra)[key],'Also counts: the greater version counts')
auras.player={};Aura('player',20217,200);FireEvent('UNIT_AURA','player')
assert(Shown(ra)[key] and Shown(ra)[key].status=='expiring','automatic warning at 25% of the read duration')
assert(B:SetEntryOption(allId,4,'warn',2))
FireEvent('UNIT_AURA','player')
assert(not Shown(ra)[key],'its own Warn before expiry: 2 min')
assert(B:SetEntryOption(allId,4,'warn',0))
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
counts[6949]=0;FireEvent('BAG_UPDATE_DELAYED');B:Update(true)
assert(not Shown(ra)[ikey],'none carried: no reminder at all')
counts[6949]=nil;FireEvent('BAG_UPDATE_DELAYED');B:Update(true)
assert(Shown(ra)[ikey],'carried again: back')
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
assert(B:RemoveEntry(allId,4))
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
-- The bar's look is set on the Buff Reminders page; the card keeps the member tiles.
assert(table.concat(titles,'|')=='Member tiles','bar card groups: '..table.concat(titles,'|'))
assert(B:SetLook(allId,'grow','down') and B:SetLook(allId,'iconWidth',52))
local look=B:FindBar(allId).look
assert(look.grow=='down' and look.iconWidth==52 and B.db.look.iconWidth==40,'the bar has its own look')
assert(B:SetLook(allId,'title',false) and look.title==false,'Bar title switch')
assert(not B:SetBarLook(allId,'look','iconWidth',500),'validated')
assert(B:UseBarDefault(allId) and look.iconWidth==40 and look.title==true and look.grow=='centerH' and look.lookVersion==2,'Use Bar Default restores the bar look')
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
known[25780]=true;assert(B:MainAdd('righteousFury') and B:Home('righteousFury')==B,'Righteous Fury back from the Paladin bar')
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
assert(byTitle.Paladin and byTitle.General and byTitle['Your Spells'] and byTitle['In Your Bags'],'list groups')
local food
for _,i in ipairs(byTitle.General.items) do if i.entry.key=='food' then food=i end end
assert(food.status=='placed' and food.placedIn=='Consumables','Already placed in Consumables')
for _,i in ipairs(byTitle['Your Spells'].items) do assert(i.info.label~='Seal of Fury','passive spells are left out') end

-- Saved bars travel with profile export.
local P=addon.ProfileManager
local text=P:Export(P.activeName)
local decoded=C.Decode(text)
assert(#decoded.profile.modules.buffReminders.custom.bars==2,'bars export with the profile')
local okImp,why,name=P:Import(text)
assert(okImp,why)
assert(#P.root.profiles[name].modules.buffReminders.custom.bars==2,'and import')
''')

# The reminder bar builder on the settings page: Bar menu, + picker, slot popouts, bar settings.
lua.execute(r'''
local B,D=addon.BuffReminders,addon.BuffRemindersData
addon:ToggleConfig();addon:SelectConfigPage('buffReminders')
local page=addon:EnsureConfigPage('buffReminders')
page:Refresh()
page:SelectTab('general') -- bar settings (Visibility, Bar) are on the General tab
local bd=page.builder
assert(bd:CountText()=='2 of 8 Bars','bar count: '..bd:CountText())
assert(bd.barButton.label:GetText():find('Buff Reminders',1,true) and B:BuilderBar()==nil,'the main display is selected first')
local found={}
for _,e in ipairs(page.searchEntries) do found[e.label]=true end
assert(found['Bar Name'] and found['When to Show'] and found['Delete Bar'] and found['Use Bar Default'] and found['Paladin Aura'],'searchable')
local function Control(prefix) for k,c in pairs(page.buffControls) do if k:sub(1,#prefix+1)==prefix..':' then return c end end end
-- The Bar menu: the main display first, then bars, New Empty Bar and this class's presets.
local menu=bd.barMenu
bd.barButton.scripts.OnClick(bd.barButton)
local labels={};for _,r in ipairs(menu.rows) do if r:IsShown() then labels[#labels+1]=r.label:GetText() end end
assert(menu:IsShown() and table.concat(labels,'|')=='Buff Reminders|Paladin|Consumables|New Empty Bar|All|Paladin','Bar menu: '..table.concat(labels,'|'))
assert(menu.rows[1].selected,'the selected bar is marked')
local function MenuRow(text) for _,r in ipairs(menu.rows) do if r:IsShown() and r.label:GetText()==text then return r end end end
-- New Empty Bar opens the + picker; a placed reminder is greyed and refused.
B:CloseMenu();assert(B:MainAdd('paladinAura') and B:Home('paladinAura')==B,'Paladin Aura back on the main display first')
MenuRow('New Empty Bar').scripts.OnClick(MenuRow('New Empty Bar'))
local barId=B:BuilderBar();local bar=B:FindBar(barId)
assert(bar and bar.name=='New Bar 3' and #bar.entries==0 and bd.picker:IsShown(),'a new bar opens the picker')
assert(bd.host.title:IsShown() and bd.host.title:GetText()=='NEW BAR 3' and bd.host.title:GetParent()==bd.stage,'the title: small, unscaled, top center of the preview')
assert(bd:CountText()=='3 of 8 Bars' and bd.host.empty:IsShown(),'empty bar message')
local function PickRow(text)
    bd.picker.search:SetText(text);bd:FillPicker()
    for _,r in ipairs(bd.picker.rows) do if r:IsShown() and r.label:GetText()==text then return r end end
end
-- A click inside the picker (its search box, a row) never counts as outside,
-- even before any slot popout has been made.
assert(bd.slotMenu==nil,'no slot popout yet')
-- The list keeps the page's scale whatever the preview's zoom, under the preview.
bd.host:SetScale(1.8);bd:PlacePopout(bd.picker,bd.add)
assert(math.abs(bd.picker:GetEffectiveScale()-bd.area:GetEffectiveScale())<0.001 and bd.picker.points[1][2]==bd.stage,'fixed size, placed by the preview')
bd.picker.mouseOver=true;bd.watcher.scripts.OnEvent(bd.watcher,'GLOBAL_MOUSE_DOWN')
assert(bd.picker:IsShown(),'clicking in the picker keeps it open')
bd.picker.mouseOver=false
-- A reminder placed on another bar moves here when picked.
local placedRow=PickRow('Food Buff')
assert(placedRow and placedRow.where:GetText()=='On Consumables \194\183 Moves Here' and not placedRow.icon.desaturated,'placed elsewhere: it moves here')
placedRow.scripts.OnClick(placedRow)
assert(#bar.entries==1 and bar.entries[1].key=='food' and B:Home('food')==B.barById[bar.id],'moved to the new bar')
assert(bd.status:GetText()=='Moved Food Buff from Consumables to New Bar 3.','status says so')
local consumables;for _,b in ipairs(B.db.custom.bars) do if b.name=='Consumables' then consumables=b end end
for _,e in ipairs(consumables.entries) do assert(e.key~='food','gone from Consumables') end
assert(B:MoveEntryTo(consumables.id,{kind='builtin',key='food'}) and #bar.entries==0,'and back')
local auraRow=PickRow('Paladin Aura')
assert(auraRow and auraRow.where:GetText()=='On Buff Reminders \194\183 Moves Here','main-display reminders listed normally')
auraRow.scripts.OnClick(auraRow)
assert(#bar.entries==1 and bar.entries[1].key=='paladinAura' and B:Home('paladinAura')==B.barById[bar.id],'the pick lands in the bar, off the main display')
assert(bd.status:GetText()=='Added Paladin Aura to New Bar 3.','status line says so')
bd:CloseAll();assert(not bd.picker:IsShown())
-- Same look, same preview size: a bar without hand labels reserves their room
-- like one with them (Consumables holds the oil reminders, with MH and OH).
local h1=bd.host:GetHeight()
bd:Select(consumables.id);local h2=bd.host:GetHeight()
bd:Select(barId)
assert(h1==h2 and h1>B:BarLook(barId).iconHeight,'one preview height per look: '..h1..' vs '..h2)
-- Its icon in the preview opens the slot popout.
local icon=bd.host.icons[1]
assert(icon and icon:IsShown() and icon.slotIndex==1,'the reminder in the preview')
bd.slotTab='application'
icon.scripts.OnClick(icon,'LeftButton')
local pop=bd.slotMenu
assert(pop:IsShown() and pop.name:GetText()=='Devotion Aura' and pop.rows[1].label:GetText()=='Aura to Cast' and pop.controls.choice:IsShown(),'its settings in the popout, named for the aura picked')
icon.scripts.OnClick(icon,'LeftButton')
assert(not pop:IsShown(),'clicking it again closes the popout')
-- Drop a spell on the +.
cursor={'spell',1,'spell',19740}
bd.add.scripts.OnReceiveDrag(bd.add)
assert(bar.entries[#bar.entries].kind=='buff' and bar.entries[#bar.entries].spell==19740 and cursor==nil,'a dropped spell becomes a custom buff')
local n=#bar.entries
bd:OpenSlot(n,bd.host.icons[n] or bd.stage)
assert(pop.controls.check:IsShown() and pop.controls.mine:IsShown() and pop.controls.also:IsShown(),'custom buff: Check, Only My Own Cast, Also Counts')
bd.slotTab='reminder';bd:RefreshSlot()
assert(pop.controls.warn:IsShown() and pop.rows[1].label:GetText()=='Warn Before Expiry','Reminder tab')
pop.earlier.scripts.OnClick(pop.earlier)
assert(bd.slotIndex==n-1 and bar.entries[n-1].spell==19740,'move earlier')
bd:CloseAll()
-- On the main display, spells and items are refused: they go on custom bars.
bd:Select(nil);cursor={'spell',1,'spell',19740}
bd.add.scripts.OnReceiveDrag(bd.add)
assert(bd.status:GetText():find('go on custom bars',1,true),'main display: built-in reminders only')
cursor=nil;bd:Select(barId)
-- Bar settings on the page.
page.customName:SetText('Solo');page.customName.scripts.OnEnterPressed(page.customName)
assert(bar.name=='Solo','Bar Name')
local show=Control('When to Show')
show.scripts.OnClick(show)
assert(show.rows[2].label:GetText()=='Group','When to Show: Always, Group, Raid')
show.rows[2].scripts.OnClick(show.rows[2])
assert(bar.group=='group','When to Show')
bd.whenSelect.scripts.OnClick(bd.whenSelect)
assert(bd.whenSelect.rows[1].label:GetText()=='When Needed' and #bd.whenSelect.rows==4,'Show Condition: no Same as Buff Reminders')
bd.whenSelect.menu:Hide()
assert(bd.where[1].label:GetText()=='Everywhere' and bd.where[1].selected,'Everywhere by default')
bd.where[2].scripts.OnClick(bd.where[2])
assert(bar.where.world and not bar.where.dungeon and not bd.where[1].selected and bd.where[2].selected,'one place picked from Everywhere')
bd.whereButton.scripts.OnClick(bd.whereButton)
assert(bd.whereMenu:IsShown() and bd.whereButton.label:GetText()=='Where: Open World','Where dropdown names the place')
bd.where[3].scripts.OnClick(bd.where[3])
assert(bar.where.world and bar.where.dungeon,'a second place')
assert(bd.whereMenu:IsShown() and bd.where[2].selected and bd.where[3].selected and not bd.where[4].selected,'checks show what is on; the menu stays open')
assert(bd.whereButton.label:GetText()=='Where: Open World +1','several places')
bd.where[1].scripts.OnClick(bd.where[1])
assert(bar.where.raid and bar.where.battleground and bd.where[1].selected,'Everywhere again')
assert(bd.whereButton.label:GetText()=='Where: Everywhere');bd:CloseAll();assert(not bd.whereMenu:IsShown())
page.customClasses[2].scripts.OnClick(page.customClasses[2])
assert(bar.classes.PALADIN,'Classes')
-- Remove sends a built-in back; delete asks once more.
for i,e in ipairs(bar.entries) do if e.key=='paladinAura' then bd:OpenSlot(i,bd.host.icons[i] or bd.stage) end end
pop.remove.scripts.OnClick(pop.remove)
assert(B:Home('paladinAura')==B and bd.status:GetText():find('back on the main',1,true) and not pop:IsShown(),'Remove gives it back')
local del=page.customActions.delete
del.scripts.OnClick(del)
assert(B:FindBar(bar.id) and del.label:GetText()=='Click Again to Delete','asks first')
del.scripts.OnClick(del)
assert(not B:FindBar(bar.id) and bd:CountText()=='2 of 8 Bars' and B:BuilderBar()==nil,'deleted; back on the main display')
-- The main display: Remove turns a reminder off, + turns it back on.
local keys=B:BarKeys(nil)
local index;for i,k in ipairs(keys) do if k=='paladinAura' then index=i end end
bd:OpenSlot(index,bd.host.icons[index] or bd.stage)
pop.remove.scripts.OnClick(pop.remove)
assert(B.db.buffs.paladinAura==false and bd.status:GetText():find('turned off',1,true),'Remove on the main display turns it off')
bd.add.scripts.OnClick(bd.add)
local back=PickRow('Paladin Aura')
assert(back and back.where:GetText()=='Turns It On','off reminders turn on from the picker')
back.scripts.OnClick(back)
assert(B.db.buffs.paladinAura==true and B:Home('paladinAura')==B,'back on')
bd:CloseAll()
-- Combat: nothing in the builder or the page changes bars.
Combat(true);page:Refresh()
assert(not bd.barButton.enabled and not bd.add.enabled and not page.customActions.useDefault.enabled,'disabled in combat')
Combat(false);page:Refresh()
assert(bd.barButton.enabled and bd.add.enabled)
-- Zoom runs 1x to 1.2x; Delete Bar in the preview (custom bars only) asks once more.
assert(bd.zooms[1].label:GetText()=='1x' and bd.zooms[2].label:GetText()=='1.1x' and bd.zooms[3].label:GetText()=='1.2x' and bd.zoom==1.2,'zoom 1x to 1.2x')
bd:Select(nil);assert(not bd.deleteButton:IsShown(),'no Delete Bar for the main display')
local okD,delId=B:NewBar();bd:Select(delId)
assert(bd.deleteButton:IsShown() and bd.deleteButton.label:GetText()=='Delete Bar','Delete Bar in the preview')
bd.deleteButton.scripts.OnClick(bd.deleteButton)
assert(B:FindBar(delId) and bd.deleteButton.label:GetText()=='Click Again','asks first')
bd.deleteButton.scripts.OnClick(bd.deleteButton)
assert(not B:FindBar(delId) and B:BuilderBar()==nil and bd.status:GetText():find('Deleted',1,true),'deleted from the preview')
-- Bar Name saves on Enter or when the field loses focus; Show Bar Title names the switch.
bd:Select(B.db.custom.bars[1].id);page:Refresh()
page.customName:SetText('Renamed');page.customName.scripts.OnEditFocusLost(page.customName)
assert(B.db.custom.bars[1].name=='Renamed','saved when the field loses focus')
assert(page.buffControls['Show Bar Title'],'Show Bar Title')
-- Deleting the last bar takes its settings rows off the page.
bd:Select(B.db.custom.bars[1].id);page:Refresh()
assert(page.customName:GetParent():IsShown(),'bar settings while a custom bar is selected')
local ids={};for _,b in ipairs(B.db.custom.bars) do ids[#ids+1]=b.id end
for _,id in ipairs(ids) do assert(B:DeleteBar(id)) end
page:Refresh()
assert(B:BuilderBar()==nil and not page.customName:GetParent():IsShown() and not page.customActions.delete:IsShown(),'bar settings leave with the last bar')
assert(B:Home('food')==B,'reminders back on the main display')
''')
print('PASS Buff Reminders custom bars: validation, presets, placement, custom buffs/items/weapons, member tiles and class filters, per-bar When/Where/Show, click pools and frozen combat layouts, Edit Mode cards, export/import, the reminder bar builder')
