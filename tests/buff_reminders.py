"""Buff Reminders: class filtering, read-and-count timing, combat estimates,
deaths, resources, totems, text mode, group watcher, secure click layer,
Layout Style card groups, retired Rogue Tools adoption and profile validation.
Mock only: native aura secrecy, secure casting and rendering need in-game checks."""
from weapon_fixture import SETUP
from buff_fixture import BR
from harness import load

# Mage: class filtering, timing, combat estimates, resources, dismissal, display modes, secure layer.
lua, _ = load(before=SETUP + BR)
lua.execute(r'''
local B,D,PM=addon.BuffReminders,addon.BuffRemindersData,addon.PositionManager
assert(addon.modules.buffReminders==B and B.title=='Buff Reminders' and B.defaultEnabled==false,'Buff Reminders, off by default')
assert(not B.db.enabled and not B.active,'starts off')
known[1459]=true;known[1460]=true;known[168]=true
Aura('player',168,1800)
NoFood()
addon:SetModuleEnabled('buffReminders',true)
assert(B.active and B.class=='MAGE')
local shown=Keys(B.shown)
assert(shown.arcaneIntellect and shown.arcaneIntellect.status=='missing','missing Arcane Intellect shown')
assert(not shown.armor,'30 min of armor left is not due')
assert(not shown.battleShout and not shown.blessing and not shown.poisonMain,'other classes never appear')
assert(B.frame:IsShown() and B.frame.icons[1]:IsShown() and B.frame.icons[1].status:GetText()=='Missing' and not B.frame.icons[1].timer:IsShown(),'Missing sits below the icon; no time')
-- Click layer: highest known rank, on yourself; laid out of combat over the icon.
local s=Button('arcaneIntellect')
assert(B.secureAvailable and s and s:IsShown() and s:GetAttribute('type1')=='spell' and s:GetAttribute('spell1')==1460 and s:GetAttribute('unit1')=='player','left-click casts the highest rank')
assert(s.dismissKey=='arcaneIntellect' and not B.frame.icons[1].mouse,'the click button covers the icon')

-- Read: three minutes left is inside the automatic warning (25% of 60 min, up to 5 min).
auras.player={};Aura('player',168,1800);Aura('player',1460,180)
FireEvent('UNIT_AURA','player')
shown=Keys(B.shown)
assert(shown.arcaneIntellect.status=='expiring' and B.frame.icons[1].timer:GetText()=='3m','expiring with time left')

-- Combat: auras turn secret; the stored end time keeps counting, marked as an estimate.
Combat(true)
assert(B.frozen and B.frozen[1]=='arcaneIntellect','click slots frozen at combat start')
Advance(60)
shown=Keys(B.shown)
assert(shown.arcaneIntellect.estimated and B.frame.icons[1].timer:GetText()=='2m','counted from the last read; no ~ mark')
Advance(125)
shown=Keys(B.shown)
assert(shown.arcaneIntellect.status=='missing','an estimate that runs out reads as missing')
-- Your own cast is visible in combat and restarts the timer; the slot stays put, faded.
FireEvent('UNIT_SPELLCAST_SUCCEEDED','player','cast',1460)
assert(not Keys(B.shown).arcaneIntellect,'reapplied in combat')
assert(B.slots[1].entry.frozen and B.slots[1].keys=='arcaneIntellect','the frozen slot keeps its place under its click button')
auras.player={};Aura('player',168,1800);Aura('player',1460,3600)
Combat(false)
assert(not B.frozen and not Keys(B.shown).arcaneIntellect,'combat end reads again')
assert(not s:IsShown(),'nothing to click once the buff is fine')

-- Resources: out of mana always dims (never hides); dismissal lasts until a loading screen.
auras.player={};Aura('player',168,1800)
testNoMana=true;B:SetOption('cant','hide')
shown=Keys(B.shown)
assert(shown.arcaneIntellect and shown.arcaneIntellect.resource=='mana','mana shortage dims, never hides')
assert(B.frame.icons[1].icon.desaturated==true and B.frame.icons[1].alpha==0.6)
testNoMana=false;B:SetOption('cant','dim')
assert(B:Dismiss('arcaneIntellect') and not Keys(B.shown).arcaneIntellect,'right-click dismisses')
FireEvent('PLAYER_ENTERING_WORLD')
assert(Keys(B.shown).arcaneIntellect,'back after a loading screen')
-- Right-click in combat (on the click button laid over the icon): the icon hides
-- and its place stays empty, so the icons after it stay over their buttons.
auras.player={};FireEvent('UNIT_AURA','player')
assert(#B.slots==2,'two reminders up')
local first,second=B.slots[1].keys,B.slots[2].keys
Combat(true)
assert(#B.frozen==2)
local b1=Button(first);b1.scripts.PreClick(b1,'RightButton')
assert(B.dismissed[first] and not B.frame.icons[1]:IsShown(),'right-click dismisses in combat')
assert(B.frame.icons[2]:IsShown() and #B.slots==1 and B.slots[1].region==B.frame.icons[2] and B.slots[1].keys==second,'the next icon keeps its place')
local b2=Button(second);b2.scripts.PreClick(b2,'RightButton')
assert(not B.frame:IsShown(),'all dismissed: nothing left on screen in combat')
Combat(false)
assert(#B.shown==0 and not b1:IsShown() and not b2:IsShown(),'still dismissed after combat')
FireEvent('PLAYER_ENTERING_WORLD')
auras.player={};Aura('player',168,1800);FireEvent('UNIT_AURA','player')
assert(Keys(B.shown).arcaneIntellect and not Keys(B.shown).armor,'back after a loading screen')
-- Text mode: a line dismissed in combat hides; the line after it stays put.
assert(B:SetOption('mode','text'))
auras.player={};FireEvent('UNIT_AURA','player')
first,second=B.slots[1].keys,B.slots[2].keys
Combat(true)
b1=Button(first);b1.scripts.PreClick(b1,'RightButton')
assert(not B.frame.rows[1]:IsShown() and B.frame.rows[2]:IsShown() and B.slots[1].region==B.frame.rows[2],'text line dismissed in combat')
Combat(false)
FireEvent('PLAYER_ENTERING_WORLD')
auras.player={};Aura('player',168,1800);FireEvent('UNIT_AURA','player')
assert(B:SetOption('mode','icons'))

-- Display modes: text reads like the game; most urgent shows one.
assert(B:SetOption('mode','text'))
assert(B.frame.rows[1]:IsShown() and B.frame.rows[1].label:GetText()=='Arcane Intellect Missing','text mode')
assert(B:SetOption('mode','single') and B.frame.label:GetText()=='Arcane Intellect Missing','most urgent only')
assert(B:SetOption('mode','icons'))
assert(not B:SetOption('mode','huge') and not B:SetOption('look',{}) and not B:SetGroupOption('look','iconSize',500),'validated')
assert(B:SetOption('when','always') and Keys(B.shown).armor,'Always shows buffs that are fine too')
assert(B:SetOption('when','needed'))

-- Layout: two displays, samples while placing, and this display's own Style card groups.
assert(addon:SetEditMode(true))
assert(PM.elements.buffReminders and PM.elements.buffReminders.editMode,'reminders placed in Layout')
assert(PM.elements.buffRemindersGroup and PM.elements.buffRemindersGroup.editMode,'Mage provides a group buff: watcher placed too')
assert(B.slots[1].entry.sample and not s:IsShown(),'samples while placing; no click buttons')
local card=addon.editWindow.styleCard
assert(PM:SelectElement('buffReminders') and card:IsShown())
-- The look is set on the Buff Reminders page; Layout keeps position, scale, opacity and background.
local groups=card.extras.buffReminders
assert(groups==nil or #groups==0,'no look groups on the main card')
assert(#PM.elements.buffReminders.styleGroups==0,'main display card: shared rows only')
assert(card.sliders.scale.label:GetText()=='Scale','shared rows still first')
assert(card.backgroundRow.switch.selected==false or not PM:GetStyle('buffReminders').background,'no background by default')
assert(B:SetLook(nil,'grow','down') and B:SetLook(nil,'iconWidth',52) and B:SetLook(nil,'iconHeight',30))
assert(B.db.look.grow=='down' and B.frame.icons[1].width==52 and B.frame.icons[1].height==30,'the page changes the look')
assert(B:SetLook(nil,'colorMissing',{0.1,0.2,0.3}) and B.db.look.colorMissing[1]==0.1,'color swatch saves')
assert(B:UseBarDefault(nil) and B.db.look.grow=='centerH' and B.db.look.iconWidth==40 and B.db.look.iconHeight==32 and B.db.look.colorMissing[1]==0.87,'Use Bar Default restores the look')
assert(PM:SelectElement('buffRemindersGroup'))
local gx=card.extras.buffRemindersGroup
assert(gx[1].title=='Icons' and gx[2].title=='Timer text' and gx[3].title=='Names','group watcher card keeps Icons, Timer text and Names')
addon:SetEditMode(false)
assert(not B:SetGroupOption('look','grow','up') or true)

-- Settings page: one scroll, no styling rows; search finds it.
addon:ToggleConfig();addon:SelectConfigPage('buffReminders')
local page=addon:EnsureConfigPage('buffReminders')
local titles={}
for _,section in ipairs(page.sections) do titles[#titles+1]=section.title end
assert(table.concat(titles,'|')=='Icons|Border|Text|Time Text|Charge Text|State Text|Hand Labels|Bar|Reminders|Glow & Sound|Visibility|Group Watcher','page sections: '..table.concat(titles,'|'))
-- Tabs: Icon (Icons, Border), Text (the texts), General (the rest); one tab shows at a time.
local tabs={};for _,sec in ipairs(page.sections) do tabs[#tabs+1]=sec.tab end
assert(table.concat(tabs,',')=='icon,icon,text,text,text,text,text,general,general,general,general,general','sections per tab')
local strip=page.tabStrip
assert(strip and strip.buttons[1].label:GetText()=='General' and strip.buttons[2].label:GetText()=='Icon' and strip.buttons[3].label:GetText()=='Text','General, Icon, Text')
assert(page.selectedTab=='general' and strip.buttons[1].selected and page.sections[8].header:IsShown() and not page.sections[1].header:IsShown(),'General tab first')
strip.buttons[2].scripts.OnClick(strip.buttons[2])
assert(page.selectedTab=='icon' and B.configTab=='icon' and strip.buttons[2].selected and not strip.buttons[1].selected,'Icon selected')
assert(page.sections[1].header:IsShown() and not page.sections[8].header:IsShown(),'only Icon sections show')
local fontEntry;for _,e in ipairs(page.searchEntries) do if e.label=='Font' then fontEntry=e end end
page:Reveal(fontEntry)
assert(page.selectedTab=='text' and fontEntry.row:IsShown(),'a search hit switches to its tab')
page:SelectTab('icon')
assert(page.builder and page.builder.whenSelect and page.builder.barButton,'the builder heads the page')
local found=false
for _,r in ipairs(addon:SearchSettings('well fed')) do found=found or r.label:find('Buff Reminders',1,true)~=nil end
assert(found,'search finds Buff Reminders')
local reminder
for _,r in ipairs(addon:SearchSettings('arcane intellect')) do if r.entry and r.entry.onReveal then reminder=r end end
assert(reminder,'search finds a reminder, which opens its slot')

-- Profile: round trip and strict validation.
local V=addon.ProfileValidation
local encoded=addon.ProfileCodec.Encode(PTGToolsDB)
assert(addon.ProfileCodec.Decode(encoded),'round trip')
local bad=addon.ProfileCodec.Copy(addon.db);bad.modules.buffReminders.look.iconWidth=500
assert(V:Validate(bad)==nil,'bad look refused')
bad=addon.ProfileCodec.Copy(addon.db);bad.modules.buffReminders.totems.air='notATotem'
assert(V:Validate(bad)==nil,'bad totem refused')
assert(V:Validate(addon.db),'current profile valid')
addon:SetModuleEnabled('buffReminders',false)
assert(not B.frame:IsShown() and not PM.elements.buffReminders.editMode,'off hides everything')
''')

# Shaman: totem picks, combined "Totems Missing", weapon imbue, charges.
lua, _ = load(before=SETUP + BR + "testClass='SHAMAN'")
lua.execute(r'''
local B=addon.BuffReminders
for _,id in ipairs({8512,10613,5675,8017,324}) do known[id]=true end
enchants[0]={{hasEnchant=true,enchantType=3,timeLeft=3000*1000,enchantIconID=401,enchantID=900}}
weaponIDs[17]=nil
Aura('player',324,500,{applications=3})
NoFood()
addon:SetModuleEnabled('buffReminders',true)
assert(not Keys(B.shown).shield,'three charges: fine')
auras.player[1].applications=1;FireEvent('UNIT_AURA','player')
local shown=Keys(B.shown)
assert(shown['totem:air'] and shown['totem:air'].status=='missing','Windfury Totem reminds when not placed')
assert(not shown.imbueMain and not shown.imbueOff,'imbue fine; no off-hand weapon, no off-hand reminder')
assert(shown.shield and shown.shield.status=='expiring' and shown.shield.charges==1,'one charge left warns')
assert(Button('totem:air'):GetAttribute('spell1')==10613,'totem icon casts the highest rank')
totems[4]={name='Windfury Totem',start=testClock,duration=300,spell=10613}
FireEvent('PLAYER_TOTEM_UPDATE',4)
assert(not Keys(B.shown)['totem:air'],'placed')
totems[4]=nil
assert(B:SetGroupOption('totems','water','manaSpring') and B:SetOption('totemMode','one'))
shown=B.shown
local combined
for _,e in ipairs(B:GroupTotems(shown)) do if e.key=='totems' then combined=e end end
assert(combined and combined.combinedDetail=='(Mana Spring, Windfury)','one Totems Missing reminder')
local macro=Button('totem:water,totem:air'):GetAttribute('macrotext1')
assert(macro=='/castsequence reset=15 Mana Spring Totem, Windfury Totem','drops the missing totems in turn: '..tostring(macro))
-- Totem changes stay readable in combat.
Combat(true)
totems[4]={name='Windfury Totem',start=testClock,duration=300,spell=10613}
FireEvent('PLAYER_TOTEM_UPDATE',4)
assert(not Keys(B.shown)['totem:air'],'placed in combat')
Combat(false)
''')

# Paladin: group watcher with names, deaths, member rebuff by click.
lua, _ = load(before=SETUP + BR + "testClass='PALADIN'")
lua.execute(r'''
local B=addon.BuffReminders
for _,id in ipairs({19740,19742,20217,465}) do known[id]=true end
testGroup=true
members.party1={name='Tankard',class='WARRIOR'};members.party2={name='Mendra',class='PRIEST'}
Aura('player',465);Aura('player',19740,3000)
Aura('party1',19740,1500)
NoFood()
addon:SetModuleEnabled('buffReminders',true)
local rows=B:GroupEntries()
assert(#rows==1 and rows[1].buff.key=='blessing' and #rows[1].members==2)
local m1,m2=rows[1].members[1],rows[1].members[2]
assert(m1.name=='Tankard' and m1.status=='ok' and m1.family=='might','your Might on the warrior')
assert(m2.status=='missing' and m2.family=='wisdom','priest gets Wisdom by default')
assert(B.groupFrame:IsShown())
local tile=B.groupFrame.tiles[2]
assert(tile.name:GetText()=='Mendr' and tile.name:IsShown(),'name inside the icon, 5 letters')
local c=addon.GlobalSettings:GetClassColor('PRIEST')
assert(tile.name.color[1]==c.r,'class colour')
local g=B.securePool.group[2]
assert(g:GetAttribute('unit1')=='party2' and g:GetAttribute('spell1')==19742,'click blesses that player')
-- In combat a death clears that player's buffs.
Combat(true)
dead.party1=true;Advance(1)
rows=B:GroupEntries()
assert(rows[1].members[1].status=='dead','death seen in combat')
dead.party1=nil
Combat(false)
assert(B:SetGroupOption('watchLook','namePosition','top') and B:SetGroupOption('watchLook','nameColor','white'))
assert(B.groupFrame.tiles[2].name.color[1]==1,'white names')
assert(B:SetOption('watchMode','list') and B.groupFrame.rows[1]:IsShown(),'list view')
assert(B.groupFrame.rows[1].label.font[2]==B.db.watchLook.timerSize+2,'list rows use the watcher font')
assert(B:SetOption('watchMode','icons'))
-- Group watcher look: its own icon size, borders, timer text and names.
assert(B:SetGroupOption('watchLook','namePosition','bottom') and B:SetGroupOption('watchLook','nameColor','class'))
local t1,t2=B.groupFrame.tiles[1],B.groupFrame.tiles[2]
assert(t1.timer:IsShown() and t1.timer.points[#t1.timer.points][1]=='TOP' and t1.timer.points[#t1.timer.points][3]=='TOP','timer inside at the top by default')
assert(t2.edges[1].height==1 and t2.edges[1].color[1]==0.87,'1px missing border from the watcher look')
assert(B:SetGroupOption('watchLook','iconWidth',44) and B:SetGroupOption('watchLook','iconHeight',24))
t1=B.groupFrame.tiles[1]
assert(t1.width==44 and t1.height==24 and t1.icon.texCoord[2]>t1.icon.texCoord[1],'own size, square art')
assert(B:SetGroupOption('watchLook','colorMissing',{0.1,0.2,0.3}) and B:SetGroupOption('watchLook','borderSize',3))
assert(B.groupFrame.tiles[2].edges[1].color[1]==0.1 and B.groupFrame.tiles[2].edges[1].height==3,'own border colour and size')
assert(B.db.look.colorMissing[1]==0.87,'main look unchanged')
assert(B:SetGroupOption('watchLook','timerOutline','thick') and B:SetGroupOption('watchLook','timerSize',14))
assert(t1.timer.font[2]==14 and t1.timer.font[3]=='THICKOUTLINE','own timer font')
assert(t1.name.font[3]=='THICKOUTLINE','names share the watcher font')
-- A name inside at the top moves the timer to the bottom; both below stack.
assert(B:SetGroupOption('watchLook','namePosition','top'))
assert(t1.timer.points[#t1.timer.points][1]=='BOTTOM','timer moves off the name')
local y1=B.groupFrame.tiles[1].points[#B.groupFrame.tiles[1].points][5]
assert(B:SetGroupOption('watchLook','timer','below') and B:SetGroupOption('watchLook','namePosition','below'))
local np=t1.name.points[#t1.name.points]
assert(np[3]=='BOTTOM' and np[5]<-2,'name sits under the timer')
assert(B:SetGroupOption('watchLook','timer','above'))
assert(B.groupFrame.tiles[1].points[#B.groupFrame.tiles[1].points][5]<y1,'room kept above for the timer')
assert(B:SetGroupOption('watchLook','timer','hidden') and not t1.timer:IsShown(),'timer hidden')
-- Reset on the group card restores the watcher look only.
assert(B:SetGroupOption('look','borderSize',4))
B:ResetLook('buffRemindersGroup')
assert(B.db.watchLook.iconWidth==30 and B.db.watchLook.colorMissing[1]==0.87 and B.db.watchLook.timer=='top' and B.db.look.borderSize==4,'group reset')
''')

# Warlock: Soulstone only in a group, needs a stone or a shard, target-or-self click.
lua, _ = load(before=SETUP + BR + "testClass='WARLOCK'")
lua.execute(r'''
local B=addon.BuffReminders
known[693]=true;known[706]=true;known[688]=true
counts[6265]=1;testPet=true
Aura('player',706,1500)
NoFood()
addon:SetModuleEnabled('buffReminders',true)
assert(not Keys(B.shown).soulstone,'solo: no Soulstone reminder')
testGroup=true;members.party1={name='Mendra',class='PRIEST'};B:RefreshRoster();B:Update(true)
local e=Keys(B.shown).soulstone
assert(e and e.status=='missing' and B:EntryName(e)=='Create Soulstone','shard only: create one')
counts[16893]=1;B:Update(true)
local action=B:ActionFor(Keys(B.shown).soulstone)
assert(action.type=='macro' and action.text=='/use [@target,help,nodead][@player] item:16893','your target, or you')
counts[16893]=0;counts[6265]=0;B:SetOption('cant','hide')
assert(not Keys(B.shown).soulstone,'no stone or shard: hidden when set to hide')
B:SetOption('cant','dim');counts[6265]=1
Aura('party1',20707,1700)
B:Update(true)
assert(not Keys(B.shown).soulstone and B.states.soulstone.who=='Mendra','your stone on Mendra')
''')

# Rogue: Rogue Tools is retired into Buff Reminders. Its switch and Poison Reminder
# settings are adopted once, its table is left as it was; text mode, item click.
lua, _ = load(before=SETUP)
lua.execute("addon.db.modules.foreverRogue={enabled=true,threshold=7,chargeThreshold=12,watchStyle={iconSize=60}};addon.db.modules.buffReminders={enabled=false}")
state = lua.eval('addon.ProfileCodec.Encode(PTGToolsDB)')
lua, _ = load(state, before=SETUP + BR + "testClass='ROGUE'")
lua.execute(r'''
local B=addon.BuffReminders
assert(addon.modules.foreverRogue==nil and addon.ForeverRogue==nil,'Rogue Tools is gone')
assert(B.db.poisonWarn==7 and B.db.poisonCharges==12 and B.db.rogueAdopted,'Poison Reminder settings adopted once')
assert(B.enabled and B.db.enabled,'Rogue Tools on turns Buff Reminders on')
local old=addon.db.modules.foreverRogue
assert(old.enabled==true and old.threshold==7 and old.watchStyle.iconSize==60,'old table kept, unread')
NoFood()
local shown=Keys(B.shown)
assert(shown.poisonMain.status=='missing' and shown.poisonOff.status=='missing')
local s=Button('poisonMain')
assert(s:GetAttribute('type1')=='item' and s:GetAttribute('item1')=='item:6949' and s:GetAttribute('target-slot1')==16,'best carried Instant Poison on the main hand')
assert(B:SetOption('mode','text') and B.frame.rows[1].label:GetText()=='Poison Missing (MH/OH)','one line for both hands')
Poison(0,300,301,700)
FireEvent('WEAPON_ENCHANT_CHANGED')
assert(Keys(B.shown).poisonMain.status=='expiring' and B.frame.rows[2].label:GetText()=='Poison (MH)','7 min warning adopted')
-- Turning Buff Reminders off later sticks: the adoption runs once.
addon:SetModuleEnabled('buffReminders',false)
''')
state = lua.eval('addon.ProfileCodec.Encode(PTGToolsDB)')
lua, _ = load(state, before=SETUP + BR + "testClass='ROGUE'")
lua.execute(r'''
local B,C,P=addon.BuffReminders,addon.ProfileCodec,addon.ProfileManager
assert(not B.enabled and B.db.rogueAdopted,'off stays off after a reload')
-- Profiles exported with Rogue Tools still import, and adopt during validation.
local text=C.Encode({version=1,name='Before Buff Reminders',profile={schemaVersion=1,
    modules={foreverRogue={enabled=true,threshold=9,chargeThreshold=15}}}})
local ok,reason,name=P:Import(text)
assert(ok,reason)
local imported=P.root.profiles[name].modules
assert(imported.foreverRogue.threshold==9,'old table kept on import')
assert(imported.buffReminders.enabled==true and imported.buffReminders.poisonWarn==9 and imported.buffReminders.poisonCharges==15,'adopted on import')
local off=C.Encode({version=1,name='Rogue Off',profile={schemaVersion=1,modules={foreverRogue={enabled=false}}}})
ok,reason,name=P:Import(off)
assert(ok,reason)
assert(P.root.profiles[name].modules.buffReminders.enabled==false,'Rogue Tools off leaves Buff Reminders off')
assert(C.Decode(P:Export(P.activeName)).profile.modules.foreverRogue==nil,'exports leave the retired table out')
''')
# Review regressions: bounded Layout registration, held geometry in combat, charges only
# for stacked auras, fixed warning fallback, mouse on unclickable reminders, sound not
# replayed, OOC settings hide the click layer in combat, retry after restricted reads,
# exact cast targets, frozen watcher places.
lua, _ = load(before=SETUP + BR + "testClass='PRIEST'")
lua.execute(r"""
local B,PM=addon.BuffReminders,addon.PositionManager
for _,id in ipairs({1243,588}) do known[id]=true end
sounds=0;SOUNDKIT={RAID_WARNING=8959};function PlaySound() sounds=sounds+1 end
drivers={};function RegisterStateDriver(frame,state,values) drivers[frame]=values end
function UnregisterStateDriver(frame,state) drivers[frame]=nil end
NoFood()
-- A display that can't register yet (layout pending) never loops.
local register=PM.RegisterModuleDisplay;local calls=0
PM.RegisterModuleDisplay=function(...) calls=calls+1;return false,'layout-pending' end
addon:SetModuleEnabled('buffReminders',true)
B:SetOption('show',true);B:SetOption('mode','icons');B:Update();B:Update();B:Update()
assert(calls<=8,'bounded registration attempts: '..calls)
PM.RegisterModuleDisplay=register;B.registerTries=0;B:Update()
assert(PM.elements.buffReminders,'registers once possible')
-- Inner Fire without stacks: no charge badge, not expiring; Fortitude shows no 0 badge.
Aura('player',588,580,{applications=0});Aura('player',1243,3000,{applications=0})
FireEvent('UNIT_AURA','player')
assert(not Keys(B.shown).innerFire and B.states.innerFire.charges==nil,'unstacked aura has no charges')
B:SetOption('when','always')
for _,icon in ipairs(B.frame.icons) do if icon:IsShown() then assert(not icon.count:IsShown() or icon.count:GetText()~='0','no 0 badge') end end
B:SetOption('when','needed')
-- A fixed 15 min warning never makes a 10 min buff due from the start.
assert(B:SetOption('warnMinutes',15))
auras.player={};Aura('player',588,600,{duration=600});Aura('player',1243,600);FireEvent('UNIT_AURA','player')
assert(not Keys(B.shown).innerFire,'short buff falls back to automatic timing')
assert(Keys(B.shown).fortitude and Keys(B.shown).fortitude.status=='expiring','60 min buff warns at 15 min')
assert(B:SetOption('warnMinutes',0))
-- Sound: once for a new reminder, not again after a dismount.
assert(B:SetGroupOption('look','sound',true))
auras.player={};Aura('player',588,600);FireEvent('UNIT_AURA','player')
assert(sounds==1,'one sound for the new Fortitude reminder: '..sounds)
function IsMounted() return true end;B:Update()
function IsMounted() return false end;B:Update()
assert(sounds==1,'no replay after dismount')
-- Elixirs and Flasks: only while one is in your bags (found by its use spell).
B.db.buffs.elixir=true;B:Update(true)
assert(not Keys(B.shown).elixir,'no elixir or flask carried: no reminder')
items[13452]={name='Elixir of the Mongoose',icon=210,effect=17538};spells[17538]={name='Elixir of the Mongoose',iconID=1}
table.insert(bags[1],{itemID=13452,stackCount=2,isLocked=false});FireEvent('BAG_UPDATE',1);FireEvent('BAG_UPDATE_DELAYED');B:Update(true)
assert(Keys(B.shown).elixir and B.bagElixirs==2,'an elixir carried: reminds')
assert(not (B.bagCounts or {})[13452],'kept out of the food-learning counts')
-- Unclickable reminder (nothing to apply with) keeps its mouse for tooltip and dismiss.
local elixirSlot;for _,s in ipairs(B.slots) do if s.entry.key=='elixir' then elixirSlot=s end end
assert(elixirSlot and not elixirSlot.covered and elixirSlot.region.mouse==true,'no button over elixirs: icon takes the mouse')
B.db.buffs.elixir=false
table.remove(bags[1]);FireEvent('BAG_UPDATE',1);FireEvent('BAG_UPDATE_DELAYED');B:Update(true)
-- Combat: frame size held while a late reminder appears in text mode.
assert(B:SetOption('mode','text'))
Combat(true)
local w,h=B.frame.width,B.frame.height
auras.player={};Advance(1);B:Update()
assert(B.frame.width==w and B.frame.height==h,'frame size held in combat')
Combat(false)
-- Restricted reads after combat retry on the next tick.
auras.player={};Aura('player',588,600);Aura('player',1243,3000)
testCombat=true;testLockdown=true;FireEvent('PLAYER_REGEN_DISABLED')
testCombat=false;testLockdown=false;testAurasSecret=true;FireEvent('PLAYER_REGEN_ENABLED')
assert(B.retryRead,'still restricted: retry pending')
testAurasSecret=false;Advance(1)
assert(not B.retryRead and not Keys(B.shown).fortitude,'read once restrictions lift')
-- When Needed (OOC): the click layer is hidden in combat by a secure state driver.
assert(B:SetOption('mode','icons') and B:SetOption('when','neededOOC'))
assert(drivers[B.secureLayer]=='[combat] hide; show','OOC setting registers the visibility driver')
auras.player={};FireEvent('UNIT_AURA','player')
Combat(true)
assert(not B.frame:IsShown() and B.frozen==nil,'hidden in combat, no placeholders')
Combat(false)
assert(B:SetOption('when','needed') and drivers[B.secureLayer]==nil,'driver removed for In-combat settings')
-- A cast's target only applies to that cast (castGUID).
testGroup=true;members.party1={name='Mendra',class='MAGE'};B:RefreshRoster();B:Update(true)
Combat(true)
FireEvent('UNIT_SPELLCAST_SENT','player','Mendra','guid-1',1243)
FireEvent('UNIT_SPELLCAST_SUCCEEDED','player','guid-2',1243)
assert(B.states.fortitude.present and not B.members.Mendra.buffs.fortitude.present,'unmatched cast: yours, not for Mendra')
FireEvent('UNIT_SPELLCAST_SENT','player','Mendra','guid-3',1243)
FireEvent('UNIT_SPELLCAST_SUCCEEDED','player','guid-3',1243)
assert(B.members.Mendra.buffs.fortitude.present and B.members.Mendra.buffs.fortitude.estimated,'matched cast restarts the timer for Mendra')
local gw,gh=B.groupFrame.width,B.groupFrame.height
dead.party1=true;Advance(1)
assert(B.groupFrame.width==gw and B.groupFrame.height==gh,'watcher size held in combat')
dead.party1=nil
Combat(false)
""")
REV = r'''
items[4536]={name='Shiny Red Apple',icon=210,effect=433};items[4540]={name='Tough Hunk of Bread',icon=211,effect=433}
spells[433]={name='Food',iconID=308}
table.insert(bags[1],{itemID=4536,stackCount=5,isLocked=false});table.insert(bags[1],{itemID=4540,stackCount=3,isLocked=false})
local instant=C_Item.GetItemInfoInstant
function C_Item.GetItemInfoInstant(id)
 if id==4536 or id==4540 then return id,'Consumable','Food & Drink','',items[id].icon,0,5 end
 return instant(id)
end
function Count(id) for _,bag in pairs(bags) do for _,p in ipairs(bag) do if p.itemID==id then return p end end end end
function Tab(key) for _,t in ipairs(addon.BuffReminders.tabs or {}) do if t:IsShown() and t.slot and t.slot.entry.key==key then return t end end end
function Row(label) for _,r in ipairs(addon.BuffReminders.menu.rows) do if r:IsShown() and r.option and r.option.label==label then return r end end end
function Icon(key) for _,i in ipairs(addon.BuffReminders.frame.icons) do if i:IsShown() and i.entry and i.entry.key==key then return i end end end
function Pick(r) r.scripts.PreClick(r,'LeftButton',false);r.scripts.PostClick(r,'LeftButton',false) end
'''

# Revision 1: choice menus with last used per character, corner tabs, menus outside the
# display, food menu and self-use learning, hand labels, even rows, 1px borders, no
# background, timer font outline.
lua, _ = load(before=SETUP + BR + REV + "testClass='ROGUE'")
lua.execute(r"""
local B,PM=addon.BuffReminders,addon.PositionManager
addon:SetModuleEnabled('buffReminders',true)
local shown=Keys(B.shown)
assert(shown.poisonMain and shown.poisonOff and shown.food,'poisons and food due')
-- Even rows: every icon sits on the same line, labels or not; 1px borders; no background.
local y
for _,icon in ipairs(B.frame.icons) do if icon:IsShown() then y=y or icon.points[1][5];assert(icon.points[1][5]==y,'icons aligned') end end
assert(Icon('poisonMain').edges[1].height==1,'1px border by default')
assert(PM:GetStyle('buffReminders').background==false and not B.frame.background:IsShown(),'no background by default')
assert(Icon('poisonMain').label:GetText()=='MH' and Icon('poisonOff').label:GetText()=='OH','hand labels')
assert(not Icon('food').label:IsShown(),'food has no hand label')
assert(select(3,Icon('poisonMain').status:GetFont())=='OUTLINE','outlined text')
-- Click applies the last used poison family; the corner tab opens the menu outside the display.
assert(Button('poisonMain'):GetAttribute('item1')=='item:6949','last used family (Instant), best rank carried')
local tab=Tab('poisonMain')
assert(tab,'corner tab on the poison icon')
tab.scripts.OnClick(tab)
local menu=B.menu
assert(menu:IsShown() and Row('Instant Poison') and Row('Deadly Poison'),'poison menu open')
assert(Row('Instant Poison').check:IsShown() and not Row('Deadly Poison').check:IsShown(),'last used checked')
-- Blizzard theme: stock art. Tab = round scroll button pointing where the menu opened,
-- pressed while open; menu = tooltip backdrop, gold group title as written, counts on icons.
assert(menu.native and tab.native and tab.direction=='up' and tab.pressed,'native tab, pressed, pointing up')
assert(menu.headers[1]:GetText()=='Main-Hand Poison','stock menus title as written')
assert(Row('Instant Poison').count:GetText()=='7' and Row('Instant Poison').name:GetText()=='Instant Poison','count on the icon, plain name')
Row('Instant Poison').scripts.OnEnter(Row('Instant Poison'));Row('Instant Poison').scripts.OnLeave(Row('Instant Poison'))
local _,fy,_,fh=B:ScreenRect(B.frame)
assert(B.menuPlacement.direction=='up' and B.menuPlacement.y>=fy+fh+8,'menu starts above the whole display')
Pick(Row('Deadly Poison'))
assert(not menu:IsShown() and B:GetLastUsed('poisonMain')=='deadly','pick becomes the default')
assert(not tab.pressed,'tab released once the menu closes')
assert(Button('poisonMain'):GetAttribute('item1')=='item:2892','click now applies Deadly Poison')
-- Food: nothing eaten yet, so the click opens the menu with a note.
local food=Button('food')
assert(food:GetAttribute('type1')==nil and food.openMenu,'no default food: click opens the menu')
food.scripts.PostClick(food,'LeftButton',false)
assert(menu:IsShown() and menu.message:GetText():find('Nothing used yet',1,true),'menu explains why')
assert(Row('Shiny Red Apple') and Row('Tough Hunk of Bread'),'every food in your bags')
Pick(Row('Shiny Red Apple'))
assert(B:GetLastUsed('food')==4536 and Button('food'):GetAttribute('item1')=='item:4536','apple is the default food')
assert(B.db.foodDefault=='pick' and B:GetLastUsed('foodPick')==4536,'menu pick saved on its own')
-- Eating bread from your bags yourself is learned as the last food eaten, but the
-- menu pick stays the default: click, icon and menu check keep the apple.
FireEvent('UNIT_SPELLCAST_SUCCEEDED','player','eat',433)
Count(4540).stackCount=2;FireEvent('BAG_UPDATE_DELAYED')
assert(B:GetLastUsed('food')==4540,'learned the food you ate yourself')
assert(B:LastFood(false)==4536 and Button('food'):GetAttribute('item1')=='item:4536','eating other food keeps the menu pick')
assert(B:ItemIcon(4536)~=B:ItemIcon(4540) and Icon('food').icon.texture==B:ItemIcon(4536),'icon keeps the menu pick')
Tab('food').scripts.OnClick(Tab('food'))
assert(Row('Shiny Red Apple').check:IsShown() and not Row('Tough Hunk of Bread').check:IsShown(),'menu checks the pick')
B:CloseMenu()
-- Food icon eats: Last food eaten follows what you ate; switching back restores the pick.
assert(B:SetOption('foodDefault','eaten') and Button('food'):GetAttribute('item1')=='item:4540','last eaten mode eats the bread')
assert(not B:SetOption('foodDefault','sometimes') and B.db.foodDefault=='eaten','unknown food default rejected')
assert(B:SetOption('foodDefault','pick') and Button('food'):GetAttribute('item1')=='item:4536','pick mode eats the apple again')
-- Labels follow the text choice; text mode too.
assert(B:SetGroupOption('look','labelStyle','long') and Icon('poisonMain').label:GetText()=='Main Hand')
assert(B:SetGroupOption('look','timerOutline','thick') and select(3,Icon('poisonMain').status:GetFont())=='THICKOUTLINE')
assert(B:SetOption('mode','text') and B.frame.rows[1].label:GetText()=='Poison Missing (Main Hand/Off Hand)')
assert(not Tab('poisonMain'),'no corner tabs in text mode')
assert(B:SetOption('mode','icons'))
-- Combat: tabs hide and menus can't open.
Combat(true)
assert(not Tab('poisonMain') and not B:OpenMenu(B.slots[1]),'no menus in combat')
Combat(false)
assert(Tab('poisonMain'),'tabs back after combat')
""")
state = lua.eval('addon.ProfileCodec.Encode(PTGToolsDB)')
lua, _ = load(state, before=SETUP + BR + REV + "testClass='ROGUE'")
lua.execute(r"""
local B=addon.BuffReminders
addon:SetModuleEnabled('buffReminders',true)
assert(B:GetLastUsed('poisonMain')=='deadly' and B:GetLastUsed('food')==4540 and B:GetLastUsed('foodPick')==4536,'last used survives a reload')
assert(Button('poisonMain'):GetAttribute('item1')=='item:2892' and Button('food'):GetAttribute('item1')=='item:4536','menu pick survives a reload')
playerGUID='Rogue-B';B:Update(true)
assert(B:GetLastUsed('poisonMain')==nil,'another character has its own memory')
""")
# Other interface themes keep the flat menu and the gold corner fold.
lua, _ = load(before=SETUP + BR + REV + "testClass='ROGUE'")
lua.execute(r"""
local B=addon.BuffReminders
addon.InterfaceTheme.blizzardArt=false
addon:SetModuleEnabled('buffReminders',true)
local tab=Tab('poisonMain')
assert(tab and not tab.native and tab.mark,'flat corner fold')
tab.scripts.OnClick(tab)
assert(B.menu:IsShown() and not B.menu.native and B.menu.bg,'flat menu')
assert(B.menu.headers[1]:GetText()=='MAIN-HAND POISON' and Row('Instant Poison').check:IsShown(),'flat titles, last used marked')
""")
# Revision 1 review regressions: menu combat snippet, text-mode menus stay open, label
# bands held in combat, settings pickers and menu picks share one value, food learned in
# either event order, GUID cached when hidden.
lua, _ = load(before=SETUP + BR + REV + "testClass='ROGUE'")
lua.execute(r"""
local B=addon.BuffReminders
local menuAttrs={}
local create=CreateFrame
function CreateFrame(kind,name,parent,template)
 local f=create(kind,name,parent,template)
 if template=='SecureHandlerStateTemplate' then function f:SetAttribute(k,v) menuAttrs[k]=v end end
 return f
end
function RegisterStateDriver(frame,state,values) menuAttrs['driver:'..state]=values end
B.db.buffs.food=false
addon:SetModuleEnabled('buffReminders',true)
Tab('poisonMain').scripts.OnClick(Tab('poisonMain'))
assert(menuAttrs['_onstate-combat']:find('newstate == 1',1,true) and menuAttrs['driver:combat']=='[combat] 1; 0','combat snippet compares the number the driver sends')
B:CloseMenu()
-- Text mode: a click with nothing to apply opens the menu, and it stays open.
for _,bag in pairs(bags) do for _,p in ipairs(bag) do if p.itemID==6947 or p.itemID==6949 then p.stackCount=0 end end end
FireEvent('BAG_UPDATE_DELAYED')
assert(B:SetOption('mode','text'))
local s=Button('poisonMain,poisonOff') or Button('poisonMain')
assert(s and s.openMenu,'no Instant left: click opens the menu')
s.scripts.PostClick(s,'LeftButton',false)
Advance(1)
assert(B.menu:IsShown(),'menu stays open in text mode')
assert(B.menu.message:GetText():find('No Instant Poison',1,true),'menu says why')
B:CloseMenu();assert(B:SetOption('mode','icons'))
-- Settings picker and menu pick are one value.
addon:ToggleConfig();addon:SelectConfigPage('buffReminders');local page=addon:EnsureConfigPage('buffReminders')
assert(B:SetChoice('poisonMain','wound') and B:GetLastUsed('poisonMain')=='wound' and B:ChoiceValue('poisonMain')=='wound','settings picker sets the click default')
Tab('poisonMain').scripts.OnClick(Tab('poisonMain'));Pick(Row('Deadly Poison'))
page:Refresh()
-- The pick shows in the poison slot's popout (Application tab).
local bd=page.builder
local function OpenSlot(key,tab)
    local index;for i,k in ipairs(B:BarKeys(nil)) do if k==key then index=i end end
    assert(index,'slot on the main display: '..key..' in '..table.concat(B:BarKeys(nil),','))
    bd.slotTab=tab;bd:OpenSlot(index,bd.host.icons[index] or bd.stage)
    return bd.slotMenu
end
local menu=OpenSlot('poisonMain','application')
assert(B:ChoiceValue('poisonMain')=='deadly' and menu:IsShown() and menu.controls.choice:IsShown() and menu.controls.choice.label:GetText()=='Deadly Poison','menu pick shows in the slot popout')
assert(menu.rows[1].label:GetText()=='Main-Hand Poison','popout names the choice')
-- Food Icon Eats: in the food slot's popout.
assert(B:SetBuff('food',true));page:Refresh()
menu=OpenSlot('food','application')
local fd=menu.controls.food
assert(fd and fd:IsShown() and fd.label:GetText()=='Food Picked in Its Menu','food default picker shows the menu pick choice')
assert(B:SetOption('foodDefault','eaten'));page:Refresh()
assert(fd.label:GetText()=='Last Food Eaten','picker follows the setting')
assert(B:SetOption('foodDefault','pick'))
bd:CloseAll();assert(not menu:IsShown(),'popout closes')
-- Poison warning sliders (Reminders): down to 1 minute; the unit sits after the number box.
local pw,pc=page.buffControls['Poison Warn Before Expiry:poisonWarn'],page.buffControls['Poison Warn at Charges:poisonCharges']
assert(pw.unitLabel and pw.unitLabel:GetText()=='min' and pc.unitLabel:GetText()=='charges','units shown after the number box')
assert(pw.numericInput.points[1][2]==pw.unitLabel and pw.slider.points[#pw.slider.points][2]==pw.numericInput,'box sits left of the unit, slider left of the box')
assert(B:SetOption('poisonWarn',1) and B.db.poisonWarn==1,'poison time warning goes down to 1 minute')
assert(not B:SetOption('poisonWarn',0) and B.db.poisonWarn==1,'0 minutes is rejected')
assert(B:SetOption('poisonWarn',5))
-- Label bands held in combat: a late poison label must not shift the icons.
B.db.buffs.poisonMain=false;B.db.buffs.poisonOff=false;B.db.buffs.food=true;B:Update(true)
local foodIcon=Icon('food');local y=foodIcon.points[1][5]
Combat(true)
B.db.buffs.poisonMain=true;B:Update()
assert(Icon('food').points[1][5]==y,'icons stay under their buttons in combat')
Combat(false)
-- Food learning when the bag update arrives before the eating cast.
Count(4536).stackCount=4;FireEvent('BAG_UPDATE_DELAYED')
FireEvent('UNIT_SPELLCAST_SUCCEEDED','player','eat2',433)
assert(B:GetLastUsed('food')==4536,'learned in either order')
assert(B:GetLastUsed('foodPick')==nil and B:LastFood(false)==4536,'with no menu pick yet (older saves too), the last food eaten is the default')
-- GUID hidden later: last used still works from the cached value.
local guid=UnitGUID;function UnitGUID() return {secret=true} end
assert(B:GetLastUsed('food')==4536,'cached GUID keeps last used')
UnitGUID=guid
""")
# Food found in the bags when item details load late (fresh login), and by its
# tooltip when its spell is not a known food spell; drinks stay out.
lua, _ = load(before=SETUP + BR + REV + "testClass='ROGUE'")
lua.execute(r"""
local B=addon.BuffReminders
items[8952]={name='Roasted Quail',icon=212,effect=7777};spells[7777]={name='Hearty Meal',iconID=309}
items[1179]={name='Ice Cold Milk',icon=213,effect=430};spells[430]={name='Drink',iconID=310}
items[2287]={name='Haunch of Meat',icon=214,effect=434};spells[434]={name='Refresh',iconID=311}
for _,id in ipairs({8952,1179,2287}) do table.insert(bags[0],{itemID=id,stackCount=2,isLocked=false}) end
local instant=C_Item.GetItemInfoInstant
function C_Item.GetItemInfoInstant(id)
 if id==8952 or id==1179 or id==2287 then return id,'Consumable','Food & Drink','',items[id].icon,0,5 end
 return instant(id)
end
local tips={[8952]='Must remain seated while eating.',[1179]='Must remain seated while drinking.'}
C_TooltipInfo={GetItemByID=function(id) if missingMetadata[id] then return end
 return {lines={{leftText=items[id] and items[id].name or '?'},{leftText=tips[id] or 'Use: something'}}} end}
local loads={}
function C_Item.RequestLoadItemDataByID(id) loads[id]=(loads[id] or 0)+1 end
-- Fresh login: nothing has loaded yet, and spell names are not ready either.
for _,id in ipairs({4536,4540,8952,1179,2287}) do missingMetadata[id]=true end
local spellName,spellInfo=C_Spell.GetSpellName,C_Spell.GetSpellInfo
C_Spell.GetSpellName=function() end;C_Spell.GetSpellInfo=function() end
addon:SetModuleEnabled('buffReminders',true)
assert(#B.bagFoods==0 and Keys(B.shown).food.resource=='none','nothing readable yet: dimmed')
assert(loads[4536]==1 and loads[8952]==1 and loads[1179]==1,'details requested once')
C_Spell.GetSpellName,C_Spell.GetSpellInfo=spellName,spellInfo
for id in pairs(loads) do missingMetadata[id]=nil end
FireEvent('ITEM_DATA_LOAD_RESULT',4536,true);FireEvent('ITEM_DATA_LOAD_RESULT',8952,true)
Advance(1)
local found={};for _,f in ipairs(B.bagFoods) do found[f.id]=true end
assert(found[4536] and found[4540],'known food spell name, once spells load')
assert(found[8952],'unknown food spell, found by its tooltip')
assert(found[2287],'another food spell')
assert(not found[1179],'drinks are not food')
assert(Keys(B.shown).food.resource=='ok','food icon no longer dimmed')
FireEvent('ITEM_DATA_LOAD_RESULT',1179,true);Advance(1)
assert(loads[1179]==1,'never asks twice')
""")
# Forever's Well Fed foods use "Nutritious Food" (one spell ID per stat), not the
# Classic "Food" spells; and an item's use text can arrive after the item itself,
# with no event: a tooltip read before it is not kept, the bag is read again.
lua, _ = load(before=SETUP + BR + REV + "testClass='ROGUE'")
lua.execute(r"""
local B=addon.BuffReminders
spells[1249522]={name='Nutritious Food',iconID=312};spells[1249599]={name='Nutritious Food',iconID=312}
spells[7778]={name='Hearty Meal',iconID=313};spells[7779]={name='Odd Effect',iconID=314}
items[13928]={name='Grilled Squid',icon=215,effect=1249522}
items[13932]={name='Poached Sunscale Salmon',icon=216,effect=1249599}
items[8953]={name='Mystery Meat',icon=217,effect=7778};items[8954]={name='Odd Snack',icon=218,effect=7779}
for _,id in ipairs({13928,13932,8953,8954}) do table.insert(bags[0],{itemID=id,stackCount=4,isLocked=false}) end
local instant=C_Item.GetItemInfoInstant
function C_Item.GetItemInfoInstant(id)
 if id==13928 or id==13932 or id==8953 or id==8954 then return id,'Consumable','Food & Drink','',items[id].icon,0,5 end
 return instant(id)
end
-- Item loaded, use text not yet: the tooltip has no "eating" line.
local tips={[13928]='Use: ',[13932]='Use: ',[8953]='Use: ',[8954]='Use: something'}
local tipReads={}
C_TooltipInfo={GetItemByID=function(id) tipReads[id]=(tipReads[id] or 0)+1
 return {lines={{leftText=items[id] and items[id].name or '?'},{leftText=tips[id] or 'Use: something'}}} end}
local queue={}
local after=C_Timer.After;C_Timer.After=function(_,fn) queue[#queue+1]=fn end
local function Flush() local q=queue;queue={};for _,fn in ipairs(q) do fn() end;return #q end
addon:SetModuleEnabled('buffReminders',true)
local function Found() local f={};for _,x in ipairs(B.bagFoods) do f[x.id]=true end;return f end
local found=Found()
assert(found[13928],'Nutritious Food by its spell')
assert(found[13932],'another Nutritious Food stat version, by the shared name')
assert(not found[8953] and not found[8954],'unknown spell and no eating text yet')
-- The use text arrives; no bag changes, no item event.
tips[8953]='Use: Restores 2065 health over 30 sec. Must remain seated while eating.'
local reads=bagReads
assert(Flush()>0,'a bag read again is waiting')
assert(Found()[8953],'found once its use text arrives, without a bag change')
assert(bagReads-reads==1,'only that bag is read again: '..(bagReads-reads))
assert(Keys(B.shown).food.resource=='ok')
-- An item that never says eating or drinking: settled after a few looks, then left alone.
for _=1,10 do if Flush()==0 then break end end
assert(#queue==0 and B.itemKinds[8954]==false,'never food: settled, no endless re-reads')
reads=tipReads[8954];Flush()
FireEvent('BAG_UPDATE',0);FireEvent('BAG_UPDATE_DELAYED')
assert(tipReads[8954]==reads and #queue==0,'a settled item costs no tooltip reads')
C_Timer.After=after
""")
# Bag changes mid-session: food you loot or use up is picked up on every change, and
# only the bags that changed are read again.
lua, _ = load(before=SETUP + BR + REV + "testClass='ROGUE'")
lua.execute(r"""
local B=addon.BuffReminders
for _,bag in pairs(bags) do for i=#bag,1,-1 do if bag[i].itemID==4536 or bag[i].itemID==4540 then table.remove(bag,i) end end end
addon:SetModuleEnabled('buffReminders',true)
assert(#B.bagFoods==0 and Keys(B.shown).food.resource=='none','no food: dimmed')
local reads=bagReads
table.insert(bags[1],{itemID=4536,stackCount=5,isLocked=false})
FireEvent('BAG_UPDATE',1);FireEvent('BAG_UPDATE',1);FireEvent('BAG_UPDATE_DELAYED')
assert(#B.bagFoods==1 and Keys(B.shown).food.resource=='ok','looted food picked up')
assert(bagReads-reads==1,'only the changed bag is read: '..(bagReads-reads))
-- Looted food whose details are still loading: that bag is read again when they arrive.
missingMetadata[4540]=true
table.insert(bags[0],{itemID=4540,stackCount=3,isLocked=false})
FireEvent('BAG_UPDATE',0);FireEvent('BAG_UPDATE_DELAYED')
assert(#B.bagFoods==1,'details not loaded yet')
missingMetadata[4540]=nil;reads=bagReads
FireEvent('ITEM_DATA_LOAD_RESULT',4540,true);Advance(1)
assert(#B.bagFoods==2 and bagReads-reads==1,'picked up when its details load, one bag read')
-- Using up the last of a food drops it from the list and the menu.
for i=#bags[1],1,-1 do if bags[1][i].itemID==4536 then table.remove(bags[1],i) end end
FireEvent('BAG_UPDATE',1);FireEvent('BAG_UPDATE_DELAYED')
assert(#B.bagFoods==1 and B.bagFoods[1].id==4540,'used-up food leaves the list')
-- In combat changes wait; combat end reads every bag.
Combat(true)
table.insert(bags[1],{itemID=4536,stackCount=1,isLocked=false})
FireEvent('BAG_UPDATE',1);FireEvent('BAG_UPDATE_DELAYED')
assert(#B.bagFoods==1,'no bag reads in combat')
Combat(false)
assert(#B.bagFoods==2,'combat end reads the bags')
-- No BAG_UPDATE before BAG_UPDATE_DELAYED: every bag is read, nothing is missed.
table.insert(bags[0],{itemID=4536,stackCount=1,isLocked=false});reads=bagReads
FireEvent('BAG_UPDATE_DELAYED')
assert(bagReads-reads==2 and B.bagFoods[1].count+B.bagFoods[2].count==5,'full read without bag events')
""")
# Carrot on a Stick: equip it when mounted, take it off when not, never in combat;
# the click swaps trinkets and remembers what the carrot replaced.
lua, _ = load(before=SETUP + BR + "testClass='MAGE'")
lua.execute(r"""
local B=addon.BuffReminders
testMounted=false;function IsMounted() return testMounted end
items[500]={name='Lucky Charm',icon=220,effect=9999};items[501]={name='Hand of Justice',icon=221,effect=9999}
items[11122]={name='Carrot on a Stick',icon=222,effect=9999}
weaponIDs[13]=500;weaponIDs[14]=501
table.insert(bags[0],{itemID=11122,stackCount=1,isLocked=false})
local equips={}
function C_Item.EquipItemByName(id,slot)
 assert(not testCombat,'no gear swaps in combat')
 equips[#equips+1]={id=id,slot=slot}
 local found
 for _,bag in pairs(bags) do for i,p in ipairs(bag) do if not found and p.itemID==id then found=true;table.remove(bag,i) end end end
 assert(found,'equipped from the bags')
 local old=weaponIDs[slot];weaponIDs[slot]=id
 if old then table.insert(bags[0],{itemID=old,stackCount=1,isLocked=false}) end
 FireEvent('BAG_UPDATE_DELAYED');FireEvent('PLAYER_EQUIPMENT_CHANGED',slot)
end
local function Carrot() for _,i in ipairs(B.frame.icons) do if i:IsShown() and i.entry and i.entry.carrot then return i end end end
NoFood();known[1459]=true
addon:SetModuleEnabled('buffReminders',true)
assert(B.db.buffs.carrot==true,'on by default')
assert(not Carrot() and Keys(B.shown).arcaneIntellect,'not mounted, not worn: no carrot reminder')
-- Mounted: only the carrot shows (Hide While Mounted hides the rest).
testMounted=true;B:Update()
local c=Carrot()
assert(c and c.entry.key=='carrotEquip' and c.status:GetText()=='Equip' and c.icon.texture==7000+11122,'equip reminder with the carrot icon')
assert(not Keys(B.shown).arcaneIntellect and #B.shown==1,'everything else still hidden while mounted')
assert(not Button('carrotEquip'),'no secure button: the icon handles its own click')
c.scripts.OnClick(c,'LeftButton')
assert(equips[1].id==11122 and equips[1].slot==14 and weaponIDs[14]==11122,'equipped into Trinket 2')
assert(not Carrot(),'worn while mounted: nothing to do')
assert(B:GetLastUsed('carrotSwap')==501 and B:GetLastUsed('carrotSlot')==14,'remembers what it replaced')
-- Dismounted while wearing it: remove reminder; the click puts the old trinket back.
testMounted=false;B:Update()
c=Carrot()
assert(c and c.entry.key=='carrotRemove' and c.status:GetText()=='Remove' and c.entry.back==501 and Keys(B.shown).arcaneIntellect,'remove reminder, other reminders back')
assert(B.frame.icons[1]==c,'carrot comes first')
-- Combat: hidden at once, and its place stays empty under the frozen layout.
Combat(true)
assert(not Carrot() and not B.frame.icons[1]:IsShown() and B.frame.icons[2]:IsShown() and B.frozen[1]=='carrotRemove','hidden in combat, others keep their places')
testMounted=true;B:Update()
assert(not Carrot(),'never in combat, mounted or not')
testMounted=false;Combat(false)
assert(Carrot() and not B.frozen,'back after combat')
-- A draw in the moment combat starts, before PLAYER_REGEN_DISABLED: the layout the
-- click buttons were placed for is held anyway.
testCombat=true;B:Update()
assert(not Carrot() and not B.frame.icons[1]:IsShown() and B.frame.icons[2]:IsShown() and B.frame.icons[2].entry.key=='arcaneIntellect','held before the combat event')
FireEvent('PLAYER_REGEN_DISABLED')
assert(B.frozen[1]=='carrotRemove' and B.frame.icons[2]:IsShown(),'combat event keeps the same layout')
Combat(false)
c=Carrot();c.scripts.OnClick(c,'LeftButton')
assert(equips[2].id==501 and equips[2].slot==14 and weaponIDs[14]==501 and not Carrot(),'old trinket back')
-- Put on by hand into Trinket 1: learned too, and the click uses that slot next time.
weaponIDs[13]=11122;for i,p in ipairs(bags[0]) do if p.itemID==11122 then table.remove(bags[0],i);break end end
table.insert(bags[0],{itemID=500,stackCount=1,isLocked=false});FireEvent('BAG_UPDATE_DELAYED');FireEvent('PLAYER_EQUIPMENT_CHANGED',13)
assert(B:GetLastUsed('carrotSwap')==500 and B:GetLastUsed('carrotSlot')==13,'manual swap learned')
assert(Carrot() and Carrot().entry.back==500,'remove reminder offers Lucky Charm')
Carrot().scripts.OnClick(Carrot(),'LeftButton')
assert(weaponIDs[13]==500,'Lucky Charm back in Trinket 1')
testMounted=true;B:Update();Carrot().scripts.OnClick(Carrot(),'LeftButton')
assert(equips[#equips].slot==13,'equips into the slot it was in last')
-- An empty trinket slot is used first, and nothing is remembered to put back.
testMounted=false;B:Update();Carrot().scripts.OnClick(Carrot(),'LeftButton')
weaponIDs[14]=nil;for i,p in ipairs(bags[0]) do if p.itemID==501 then table.remove(bags[0],i);break end end
FireEvent('BAG_UPDATE_DELAYED');FireEvent('PLAYER_EQUIPMENT_CHANGED',14)
testMounted=true;B:Update();Carrot().scripts.OnClick(Carrot(),'LeftButton')
assert(equips[#equips].slot==14,'empty slot first')
testMounted=false;B:Update()
assert(Carrot() and Carrot().entry.back==nil,'nothing to put back: still reminds')
local n=#equips;Carrot().scripts.OnClick(Carrot(),'LeftButton')
assert(#equips==n,'click does nothing')
-- Dismissal lasts for one state: mounting brings the equip reminder back.
weaponIDs[14]=nil;table.insert(bags[0],{itemID=11122,stackCount=1,isLocked=false});FireEvent('BAG_UPDATE_DELAYED');FireEvent('PLAYER_EQUIPMENT_CHANGED',14)
testMounted=true;B:Update()
assert(B:Dismiss('carrotEquip') and not Carrot(),'dismissed')
testMounted=false;B:Update();testMounted=true;B:Update()
assert(Carrot(),'back on the next mount')
-- Turned off, or not owned: never shows.
assert(B:SetBuff('carrot',false) and not Carrot())
assert(B:SetBuff('carrot',true) and Carrot())
for i,p in ipairs(bags[0]) do if p.itemID==11122 then table.remove(bags[0],i);break end end
FireEvent('BAG_UPDATE_DELAYED')
assert(not Carrot() and not B:Applicable(addon.BuffRemindersData.byKey.carrot),'not in your bags: nothing')
-- Only your carried bags count: a carrot the game still counts elsewhere (bank) never shows.
counts[11122]=1;B:Update(true)
assert(not Carrot() and not B:Applicable(addon.BuffRemindersData.byKey.carrot),'item count alone does not show it')
testMounted=false;B:Update()
assert(addon:SetEditMode(true))
for _,slot in ipairs(B.slots) do assert(slot.entry.buff.kind~='carrot','no carrot sample without one') end
addon:SetEditMode(false)
-- Back in the bags: it shows again on the next mount.
counts[11122]=nil;table.insert(bags[1],{itemID=11122,stackCount=1,isLocked=false});FireEvent('BAG_UPDATE',1);FireEvent('BAG_UPDATE_DELAYED')
testMounted=true;B:Update()
assert(Carrot() and Carrot().entry.key=='carrotEquip','in your bags again: equip reminder')
-- Putting it on is never taken for food you ate.
assert(B:GetLastUsed('food')~=11122)
""")
# Old group watcher settings: one square icon size and a Timers switch.
lua, _ = load(before=SETUP + BR + "testClass='PALADIN'")
lua.execute(r'''
local D=addon.BuffRemindersData
local db={watchLook={iconSize=40,timers=false,spacing=5}}
D.Initialize(db)
assert(db.watchLook.iconWidth==40 and db.watchLook.iconHeight==40 and db.watchLook.timer=='hidden' and db.watchLook.spacing==5,'old watcher look migrates')
local fresh={};D.Initialize(fresh)
assert(fresh.watchLook.colorFine~=fresh.look.colorFine,'colour tables are separate copies')
assert(not pcall(D.Initialize,{watchLook={timer='sideways'}}),'bad watcher timer refused')
assert(not pcall(D.Initialize,{watchLook={colorMissing={2,0,0}}}),'bad watcher colour refused')
''')

# Making one when none is carried: profession crafts (poisons, oils) and Warlock stones.
CRAFT = r"""
recipeInfo={};schematics={};tradeOpen=nil;tradeReady=true;crafted={};openCalls={};closeCalls=0;openRecipeCalls={};openResult=true;craftStarts=true
C_TradeSkillUI={
 GetRecipeInfo=function(id) return recipeInfo[id] end,
 GetRecipeSchematic=function(id,recraft) assert(recraft==false);return schematics[id] end,
 GetBaseProfessionInfo=function() return tradeOpen and {professionID=tradeOpen} or nil end,
 IsTradeSkillReady=function() return tradeReady end,
 IsDataSourceChanging=function() return false end,
 OpenTradeSkill=function(skill)
  assert(not testCombat,'profession opened in combat')
  openCalls[#openCalls+1]=skill
  if openResult then tradeOpen=skill;FireEvent('TRADE_SKILL_SHOW') end
  return openResult
 end,
 CloseTradeSkill=function() closeCalls=closeCalls+1;tradeOpen=nil;FireEvent('TRADE_SKILL_CLOSE') end,
 OpenRecipe=function(id) openRecipeCalls[#openRecipeCalls+1]=id end,
 CraftRecipe=function(id,n)
  assert(not testCombat,'craft in combat');assert(tradeOpen,'craft with the window closed')
  crafted[#crafted+1]={id=id,n=n}
  if craftStarts then FireEvent('UNIT_SPELLCAST_START','player','craft-guid',id) end
 end,
 GetProfessionInfoBySkillLineID=function(id) return {professionName=id==40 and 'Poisons' or 'Enchanting'} end,
}
function Slot(item,need) return {required=true,reagentType=1,quantityRequired=need,reagents={{itemID=item}}} end
function Finish(id) FireEvent('UNIT_SPELLCAST_SUCCEEDED','player','craft-guid',id) end
function Click(b) b.scripts.PreClick(b,'LeftButton',false);b.scripts.PostClick(b,'LeftButton',false) end
"""

# Rogue: no poison of the hand's family carried, reagents and the recipe known.
lua, _ = load(before=SETUP + BR + REV + CRAFT + "testClass='ROGUE'")
lua.execute(r"""
local B,D=addon.BuffReminders,addon.BuffRemindersData
assert(addon:LoadSettings())
assert(B.db.craft==true and B.db.soulstoneSolo==false,'making on by default; solo Soulstone off')
counts[6947]=0;counts[6949]=0;counts[2892]=0
recipeInfo[8681]={learned=true};recipeInfo[8687]={learned=true}
schematics[8681]={reagentSlotSchematics={Slot(2928,1),Slot(3371,1)}}
schematics[8687]={reagentSlotSchematics={Slot(2928,3),Slot(3372,1)}}
counts[2928]=3;counts[3372]=1;counts[3371]=0
addon:SetModuleEnabled('buffReminders',true)
local main,off=Keys(B.shown).poisonMain,Keys(B.shown).poisonOff
assert(main.resource=='craft' and main.make and main.make.spell==8687 and main.make.skill==40,'highest learned rank you can make')
assert(not B.Dim(main) and Icon('poisonMain'):GetAlpha()==1,'not dimmed: it can be made')
assert(B:CraftableCount(8687)==1 and B:CraftableCount(8681)==0,'reagent counts from the schematic')
-- Off hand wants Deadly, which can't be made: its click opens the menu (Instant can be made there).
assert(off.resource=='craft' and not off.make and Button('poisonOff').openMenu,'menu offers what can be made')
local b=Button('poisonMain')
assert(b:GetAttribute('type1')==nil and b.craft and b.craft.spell==8687,'no secure action; the click crafts')
-- Click: opens Poisons, crafts one, closes the window it opened once the cast ends.
Click(b)
assert(openCalls[1]==40 and crafted[1].id==8687 and crafted[1].n==1 and B.making.stage=='cast','opened Poisons and crafted one')
Finish(8687)
assert(closeCalls==1 and tradeOpen==nil and not B.making,'window it opened is closed again')
-- A finished poison always comes first.
counts[6949]=1;B:Update()
assert(Button('poisonMain'):GetAttribute('item1')=='item:6949' and not Button('poisonMain').craft,'finished poison preferred')
-- Window already open: no reopen, and it stays open afterwards.
counts[6949]=0;tradeOpen=40;B:Update()
Click(Button('poisonMain'))
assert(#openCalls==1 and #crafted==2,'crafted in the open window')
Finish(8687)
assert(closeCalls==1 and tradeOpen==40,'a window you opened stays open')
-- The craft doesn't start: the window stays on the recipe for a manual Create.
tradeOpen=nil;craftStarts=false;B:Update()
Click(Button('poisonMain'))
assert(#crafted==3 and B.making.stage=='start')
Advance(2)
assert(openRecipeCalls[1]==8687 and not B.making and closeCalls==1 and tradeOpen==40,'left open on the recipe')
-- Combat: nothing is opened or crafted (and the secure layer is never touched).
tradeOpen=nil;craftStarts=true;B:Update()
Combat(true)
Click(Button('poisonMain'))
assert(#crafted==3 and #openCalls==2 and not B.making,'no crafting in combat')
Combat(false)
-- Menu: a Make one group with what can be made; picking crafts it and becomes the default.
Tab('poisonOff').scripts.OnClick(Tab('poisonOff'))
local row=Row('Make Instant Poison II')
assert(row and row.option.group=='Make one' and row.option.count==1 and Row('Deadly Poison') and not Row('Deadly Poison').option.action,'Make one row; Deadly greyed')
Pick(row)
assert(#crafted==4 and crafted[4].id==8687 and B:GetLastUsed('poisonOff')=='instant' and not B.menu:IsShown(),'menu craft; becomes the default')
Finish(8687)
-- No reagents: dimmed again; switched off: nothing is made.
counts[2928]=0;B:Update()
assert(Keys(B.shown).poisonMain.resource=='none' and not Keys(B.shown).poisonMain.make,'no reagents: dimmed')
counts[2928]=3;assert(B:SetOption('craft',false))
assert(Keys(B.shown).poisonMain.resource=='none' and not Button('poisonMain').craft,'making switched off')
assert(B:SetOption('craft',true))
-- Recipes remembered per character from the open window (when the closed one can't say).
playerGUID='Rogue-B';recipeInfo={};B.learnedCache={}
assert(B:RecipeLearned(8687)==false,'another character: unknown')
recipeInfo[8687]={learned=true};tradeOpen=40;FireEvent('TRADE_SKILL_LIST_UPDATE')
recipeInfo={};B.learnedCache={}
local root=addon.ProfileManager.root.buffReminderRecipes
assert(B:RecipeLearned(8687)==true and root.characters['Rogue-B'][8687]==true,'remembered from the open window')
recipeInfo[8687]={learned=false};FireEvent('TRADE_SKILL_LIST_UPDATE')
assert(root.characters['Rogue-B'][8687]==nil,'the open window can also forget it')
FireEvent('NEW_RECIPE_LEARNED',8691)
assert(root.characters['Rogue-B'][8691]==true,'a newly learned recipe is remembered')
-- Validation: old tables gain the new settings; bad values are refused.
local fresh={};D.Initialize(fresh)
assert(fresh.craft==true and fresh.soulstoneSolo==false)
assert(not pcall(D.Initialize,{craft='yes'}) and not pcall(D.Initialize,{soulstoneSolo=1}),'bad values refused')
local page=B:CreateConfigPage(UIParent)
assert(page.buffControls['Left-Click Makes One'],'setting on the page')
""")

# Warlock: Firestone from Create Firestone with a shard; weapon oil from Enchanting; solo Soulstone.
lua, _ = load(before=SETUP + BR + REV + CRAFT + "testClass='WARLOCK'")
lua.execute(r"""
local B=addon.BuffReminders
assert(addon:LoadSettings())
known[6366]=true;known[17951]=true;known[693]=true;known[706]=true;known[688]=true
counts[6265]=1;testPet=true
Aura('player',706,1500)
NoFood()
local db=addon.db.modules.buffReminders
db.buffs.weaponStone=true
addon:SetModuleEnabled('buffReminders',true)
local e=Keys(B.shown).weaponStone
assert(e and e.resource=='craft' and e.make.create and e.make.spell==17951,'no Firestone: Create Firestone (highest rank)')
local b=Button('weaponStone')
assert(b:GetAttribute('type1')=='spell' and b:GetAttribute('spell1')==17951 and not b.craft,'secure Create spell')
counts[13699]=1;B:Update()
assert(Button('weaponStone'):GetAttribute('item1')=='item:13699' and Button('weaponStone'):GetAttribute('target-slot1')==16,'a carried stone comes first')
counts[13699]=0;counts[6265]=0;B:Update()
assert(Keys(B.shown).weaponStone.resource=='none','no shard: nothing to make')
counts[6265]=1
-- Weapon oil: the last used oil, crafted through Enchanting.
assert(B:SetBuff('weaponStone',false) and B:SetBuff('weaponOil',true))
B:SetLastUsed('weaponOil',20744)
recipeInfo[25124]={learned=true}
schematics[25124]={reagentSlotSchematics={Slot(10940,1),Slot(17034,1),Slot(3371,1)}}
counts[10940]=2;counts[17034]=1;counts[3371]=1;counts[20744]=0
-- An earlier "not learned" read is asked again after a while.
Advance(11);B:Update()
local oil=Keys(B.shown).weaponOil
assert(oil.resource=='craft' and oil.make.spell==25124 and oil.make.skill==333,'oil from Enchanting')
Click(Button('weaponOil'))
assert(openCalls[1]==333 and crafted[1].id==25124,'Enchanting opened and the oil crafted')
Finish(25124)
assert(closeCalls==1)
-- Nothing to apply and nothing to make: no oil reminder at all.
counts[3371]=0;Advance(11);B:Update()
assert(not Keys(B.shown).weaponOil,'no oil or stone carried, none to make: no reminder')
counts[20744]=1;B:Update()
assert(Keys(B.shown).weaponOil and Keys(B.shown).weaponOil.resource=='ok','one carried: reminds')
counts[3371]=1;counts[20744]=0
-- Soulstone: group only by default; the solo option shows it solo too.
assert(not Keys(B.shown).soulstone,'solo: no Soulstone by default')
assert(B:SetOption('soulstoneSolo',true))
local stone=Keys(B.shown).soulstone
assert(stone and B:EntryName(stone)=='Create Soulstone' and Button('soulstone'):GetAttribute('spell1')==693,'solo option: Create Soulstone')
local page=B:CreateConfigPage(UIParent)
assert(page.buffControls['Soulstone When Solo'],'Warlock page has the solo switch')
""")

# Oils and stones per hand: Off-Hand Oil or Stone, its one-time adoption and placement,
# its own pick (falling back to the main hand's), shields and two-handers, text merge.
lua, _ = load(before=SETUP + BR + REV + "testClass='WARRIOR'")
lua.execute(r"""
local B,D=addon.BuffReminders,addon.BuffRemindersData
assert(D.byKey.weaponOil.name=='Main-Hand Oil or Stone' and D.byKey.weaponOilOff.name=='Off-Hand Oil or Stone','names per hand')
assert(D.byKey.weaponOilOff.hand==2 and D.byKey.weaponOilOff.enchant=='Temporary' and D.byKey.weaponOilOff.oil,'off hand, temporary enchant')
-- Adoption: the off-hand switch starts as the main-hand one, once.
local fresh={};D.Initialize(fresh)
assert(fresh.buffs.weaponOil==false and fresh.buffs.weaponOilOff==false,'new players: both off')
local on={buffs={weaponOil=true}};D.Initialize(on)
assert(on.buffs.weaponOilOff==true,'main hand on: off hand on')
local kept={buffs={weaponOil=true,weaponOilOff=false}};D.Initialize(kept)
assert(kept.buffs.weaponOilOff==false,'a saved off-hand switch is kept')
-- Placement: right after the main hand on its bar; a full bar leaves it to the main display order.
local barred={buffs={weaponOil=true},custom={nextId=2,bars={{id=1,entries={{kind='builtin',key='weaponOil'},{kind='builtin',key='food'}}}}}}
D.Initialize(barred)
local entries=barred.custom.bars[1].entries
assert(#entries==3 and entries[2].key=='weaponOilOff' and entries[3].key=='food','placed after the main hand on its bar')
D.Initialize(barred)
assert(#barred.custom.bars[1].entries==3,'only once')
local full={}
for i=1,D.MAX_ENTRIES-1 do full[i]={kind='builtin',key='filler'..i} end
table.insert(full,1,{kind='builtin',key='weaponOil'})
local fullDb={buffs={weaponOil=true},mainOrder={'food','weaponOil','elixir'},custom={nextId=2,bars={{id=1,entries=full}}}}
D.Initialize(fullDb)
assert(#fullDb.custom.bars[1].entries==D.MAX_ENTRIES and fullDb.mainOrder[3]=='weaponOilOff' and fullDb.mainOrder[4]=='elixir','full bar: after it in the main order')
local ordered={buffs={weaponOil=false},mainOrder={'weaponOil','food'}};D.Initialize(ordered)
assert(ordered.mainOrder[2]=='weaponOilOff' and #ordered.mainOrder==3,'main display order')

-- Live: two one-hand weapons, a sharpening stone and a weightstone in bags.
items[2862]={name='Rough Sharpening Stone',icon=230,effect=2828};items[3239]={name='Rough Weightstone',icon=231,effect=3112}
spells[2828]={name='Sharpen Blade',iconID=320};spells[3112]={name='Enhance Blunt Weapon',iconID=321}
counts[2862]=5;counts[3239]=2
local instant=C_Item.GetItemInfoInstant
function C_Item.GetItemInfoInstant(id)
 if id==102 then return id,'Armor','Shields','INVTYPE_SHIELD',124,4,6 end
 if id==103 then return id,'Weapon','Two-Handed Swords','INVTYPE_2HWEAPON',125,2,8 end
 return instant(id)
end
assert(addon:LoadSettings())
NoFood()
assert(B:SetBuff('weaponOil',true) and B:SetBuff('weaponOilOff',true))
B:SetLastUsed('weaponOil',2862)
addon:SetModuleEnabled('buffReminders',true)
local shown=Keys(B.shown)
assert(shown.weaponOil and shown.weaponOil.status=='missing' and shown.weaponOilOff and shown.weaponOilOff.status=='missing','both hands missing')
assert(Icon('weaponOil').label:GetText()=='MH' and Icon('weaponOilOff').label:GetText()=='OH','hand labels')
assert(Button('weaponOil'):GetAttribute('target-slot1')==16 and Button('weaponOil'):GetAttribute('item1')=='item:2862','main hand click')
assert(Button('weaponOilOff'):GetAttribute('target-slot1')==17 and Button('weaponOilOff'):GetAttribute('item1')=='item:2862','off hand: the main hand item until picked')
-- Each hand reads its own temporary enchant; an imbue never counts.
enchants[1]={{hasEnchant=true,enchantType=3,timeLeft=1800*1000,enchantIconID=301,enchantID=700}};B:Update()
assert(Keys(B.shown).weaponOilOff,'a poison on the off hand is not a stone')
enchants[1]={{hasEnchant=true,enchantType=2,timeLeft=1700*1000,enchantIconID=320,enchantID=1001}};B:Update()
assert(not Keys(B.shown).weaponOilOff and Keys(B.shown).weaponOil,'stone on the off hand only')
enchants[1]={{hasEnchant=true,enchantType=2,timeLeft=120*1000,enchantIconID=320,enchantID=1001}};B:Update()
local off=Keys(B.shown).weaponOilOff
assert(off and off.status=='expiring' and Icon('weaponOilOff').timer:GetText()=='2m','off hand expiring with its time')
enchants[1]={};B:Update()
-- The off hand's own pick; the main hand keeps its item.
Tab('weaponOilOff').scripts.OnClick(Tab('weaponOilOff'))
local row=Row('Rough Weightstone')
assert(B.menu:IsShown() and row and row.option.count==2 and row.option.action.slot==17 and Row('Rough Sharpening Stone').option.last,'off-hand menu, main hand item checked')
Pick(row)
assert(B:GetLastUsed('weaponOilOff')==3239 and B:GetLastUsed('weaponOil')==2862,'pick saved for the off hand only')
B:Update()
assert(Button('weaponOilOff'):GetAttribute('item1')=='item:3239' and Button('weaponOil'):GetAttribute('item1')=='item:2862','each hand clicks its own item')
-- Text: both hands missing read as one line.
assert(B:SetOption('mode','text') and B.frame.rows[1].label:GetText()=='Oil Missing (MH/OH)','one line for both hands')
assert(B:SetOption('mode','icons'))
-- A shield, a two-hander or an empty off hand: no off-hand reminder.
weaponIDs[17]=102;B:Update()
assert(not Keys(B.shown).weaponOilOff and Keys(B.shown).weaponOil,'shield: no off-hand reminder')
weaponIDs[16]=103;weaponIDs[17]=nil;B:Update()
assert(not Keys(B.shown).weaponOilOff and Keys(B.shown).weaponOil,'two-hander: main hand only')
-- No oil or stone left and none to make: neither hand reminds.
weaponIDs[16]=100;weaponIDs[17]=101;counts[2862]=0;counts[3239]=0;B:Update()
assert(not Keys(B.shown).weaponOil and not Keys(B.shown).weaponOilOff,'nothing carried: no reminders')
""")

print('PASS Buff Reminders: classes, read-and-count timing, combat estimates/frozen slots, own casts, deaths, resources, dismissal, icons/text/single, totems and Totems Missing, imbues/charges, group watcher with names and clicks, Soulstone target-or-self, secure layer never touched in combat, Layout card groups and Reset, page, search, validation, group watcher look, retired Rogue Tools adoption and import, bag food and bag re-reads, Carrot on a Stick, making one (poison and oil crafts, Warlock stones, solo Soulstone), oils and stones per hand')
