"""Trinket Swap: settings, slot reads, secure click layer, swap menu, combat queue,
cooldowns, Hide out of combat, Layout and the settings page.

Mock only: secure clicks, item swaps, tooltips and rendering need in-game checks."""
from harness import load

SETUP = r'''
Constants={InventoryConstants={NumBagSlots=4}}
worn={[13]=21,[14]=11815}
items={
 [21]={name='Insignia of the Alliance',equip='INVTYPE_TRINKET',spell=5579,use='Removes all movement impairing effects.',quality=3},
 [20130]={name='Diamond Flask',equip='INVTYPE_TRINKET',spell=24427,use='Increases Strength by 75 for 1 min.',quality=3},
 [11815]={name='Hand of Justice',equip='INVTYPE_TRINKET',quality=3},
 [13965]={name="Blackhand's Breadth",equip='INVTYPE_TRINKET',quality=3},
 [11122]={name='Carrot on a Stick',equip='INVTYPE_TRINKET',quality=2},
 [2589]={name='Linen Cloth',equip='',quality=1},
}
bags={[0]={[1]=2589,[2]=20130,[3]=13965},[1]={[4]=11122}}
cooldowns={}
bagCooldowns={}
equips={}
function GetInventoryItemID(unit,slot) assert(unit=='player');return worn[slot] or nil end
function GetInventoryItemTexture(unit,slot) return worn[slot] and 7000+worn[slot] or nil end
function GetInventoryItemLink(unit,slot) return worn[slot] and ('[item:'..worn[slot]..']') or nil end
function GetInventoryItemCooldown(unit,slot) local c=cooldowns[slot];if c then return c[1],c[2],1 end;return 0,0,1 end
C_Item=C_Item or {}
C_Item.GetItemIconByID=function(id) return 7000+id end
C_Item.GetItemNameByID=function(id) return items[id] and items[id].name end
C_Item.GetItemInfoInstant=function(id) local i=items[id];if not i then return end;return id,'Armor','Misc',i.equip,7000+id,4,0 end
C_Item.GetItemSpell=function(id) local i=items[id];if i and i.spell then return i.name,i.spell end end
C_Item.GetItemCount=function(id) for _,bag in pairs(bags) do for _,v in pairs(bag) do if v==id then return 1 end end end;return 0 end
C_Item.GetItemQualityColor=function(q) return 0,0.44,0.87,'blue' end
C_Item.EquipItemByName=function(item,slot)
 assert(not testCombat,'trinkets are never equipped in combat')
 equips[#equips+1]={item=item,slot=slot,byName=true}
end
-- The cursor, as the character sheet's swap flyout uses it: a bag item picked
-- up, then put on a slot (the client plays the item's own sounds for both).
cursor=nil;lockedSlots={}
function ClearCursor() cursor=nil end
function CursorHasItem() return cursor~=nil end
function PickupInventoryItem(slot)
 assert(not testCombat,'trinkets are never equipped in combat')
 assert(cursor,'a bag item is on the cursor first')
 equips[#equips+1]={id=cursor.id,bag=cursor.bag,index=cursor.index,slot=slot}
 cursor=nil
end
function IsInventoryItemLocked(slot) return lockedSlots[slot]==true end
C_Spell=C_Spell or {}
C_Spell.GetSpellDescription=function(spell) for _,i in pairs(items) do if i.spell==spell then return i.use end end end
C_Container=C_Container or {}
C_Container.GetContainerNumSlots=function(bag) return bags[bag] and 16 or 0 end
C_Container.GetContainerItemInfo=function(bag,slot)
 local id=bags[bag] and bags[bag][slot];if not id then return nil end
 return {itemID=id,iconFileID=7000+id,stackCount=1,quality=items[id].quality,hyperlink='[item:'..id..']',itemName=items[id].name}
end
C_Container.GetContainerItemCooldown=function(bag,slot) local c=bagCooldowns[bag..':'..slot];if c then return c[1],c[2],1 end;return 0,0,1 end
C_Container.PickupContainerItem=function(bag,slot)
 local id=bags[bag] and bags[bag][slot];cursor=id and {id=id,bag=bag,index=slot} or nil
end
C_PaperDollInfo={GetInventorySlotInfo=function(name) return name=='Trinket0Slot' and 13 or 14,136528,false end,
 CursorCanGoInSlot=function(slot) return cursor~=nil and items[cursor.id].equip=='INVTYPE_TRINKET' and (slot==13 or slot==14) end}
drivers={}
function RegisterStateDriver(frame,state,values) drivers[frame]=values end
function UnregisterStateDriver(frame,state) drivers[frame]=nil end
tooltip={lines={}}
GameTooltip={SetOwner=function(_,owner,anchor) tooltip={owner=owner,anchor=anchor,lines={}} end,
 SetInventoryItem=function(_,unit,slot) tooltip.inventory=slot end,
 SetBagItem=function(_,bag,slot) tooltip.bag={bag,slot} end,
 SetText=function(_,text) tooltip.text=text end,
 AddLine=function(_,text) tooltip.lines[#tooltip.lines+1]=text end,
 SetAnchorType=function(_,anchor) tooltip.anchorType=anchor end,
 Show=function() tooltip.shown=true end,Hide=function() tooltip.shown=false end}
compared=0
function GameTooltip_ShowCompareItem(t) assert(t==GameTooltip);tooltip.compared=true;compared=compared+1 end
mouseOver={}
local create=CreateFrame
secureButtons={}
function CreateFrame(kind,name,parent,template)
 local f=create(kind,name,parent,template)
 f.IsMouseOver=function(self) return mouseOver[self]==true end
 if template=='SecureActionButtonTemplate' then
  f.attributes={};f.protected=true;secureButtons[#secureButtons+1]=f
  function f:SetAttribute(k,v) assert(not testLockdown,'secure attribute changed in combat');self.attributes[k]=v end
  function f:GetAttribute(k) return self.attributes[k] end
  for _,method in ipairs({'Show','Hide','SetPoint','ClearAllPoints','SetSize'}) do
   local original=f[method]
   f[method]=function(self,...) assert(not testLockdown,'secure '..method..' in combat');return original(self,...) end
  end
 end
 if kind=='Cooldown' then function f:SetHideCountdownNumbers(v) self.hideNumbers=v end end
 -- Like the client: a new frame has no rectangle until it has a point.
 if name=='PlayTheGameToolsTrinketSwapFrame' then f.requireAnchorForGeometry=true end
 return f
end
function Combat(on) testCombat=on;testLockdown=on;FireEvent(on and 'PLAYER_REGEN_DISABLED' or 'PLAYER_REGEN_ENABLED') end
'''

lua, addon = load(before=SETUP)
lua.execute(r'''
local M,PM=addon.TrinketSwap,addon.PositionManager
assert(addon.modules.trinketSwap==M and M.title=='Trinket Swap' and M.category=='qualityOfLife')
assert(M.defaultEnabled==false and not M.db.enabled and not M.active,'opt-in: off by default')
-- Defaults and validation.
local db={};M.Initialize(db)
assert(db.showTime and db.tooltips and not db.hideOutOfCombat and db.menuDirection=='up' and not db.useOnly and db.queue)
assert(not pcall(M.Initialize,{menuDirection='sideways'}),'unknown direction refused')
assert(not pcall(M.Initialize,{showTime='yes'}),'non-boolean refused')
assert(not M:SetOption('menuDirection','sideways') and not M:SetOption('x',5) and not M:SetOption('showTime',1))
assert(M.Clock(192)=='3:12' and M.Clock(24.2)=='25' and M.Clock(60)=='1:00')

addon:SetModuleEnabled('trinketSwap',true)
assert(M.active and M.frame:IsShown() and M.frame.alpha==1,'bar shown')
assert(PM.elements.trinketSwap and PM.elements.trinketSwap.label=='Trinket Swap','registered with Layout on the first enable')
assert(#M.frame.points>0 and addon.db.positions.trinketSwap.x==-300 and addon.db.positions.trinketSwap.y==-200,'placed at its default spot')
local f=M.frame
assert(f.slots[13].icon.texture==7021 and f.slots[14].icon.texture==18815,'each slot shows its trinket icon')
assert(f.slots[13].number:GetText()=='1' and f.slots[14].number:GetText()=='2')
assert(f.slots[13].cooldown.hideNumbers==true,'the client numbers never double the bar time')

-- Click layer: one secure button per slot, bound to the slot itself.
assert(M.secureAvailable and #secureButtons==2)
local b13,b14=M.secureButtons[13],M.secureButtons[14]
assert(b13:IsShown() and b13:GetAttribute('type1')=='item' and b13:GetAttribute('item1')=='13','left-click uses Trinket 1')
assert(b14:GetAttribute('item1')=='14')
assert(b13.width==36 and b13.height==36,'laid over the slot icon')
assert(drivers[M.secureLayer]==nil,'no state driver while the bar always shows')

-- Hover: tooltip of the worn trinket and the swap menu for that slot.
b13.scripts.OnEnter(b13)
assert(tooltip.shown and tooltip.inventory==13 and tooltip.anchor=='ANCHOR_BOTTOM','tooltip opposite the menu')
local menu=M.menu
assert(menu and menu:IsShown() and M.menuSlot==13 and f.slots[13].ring.edges[1]:IsShown(),'menu open for Trinket 1')
-- Only icons: no title, names or footer.
assert(menu.title==nil and menu.rows==nil and menu.foot==nil,'the menu is icons only')
local names={}
for _,b in ipairs(menu.buttons) do if b:IsShown() then names[#names+1]=b.entry.name end end
assert(#names==3 and names[1]=='Diamond Flask' and names[2]=="Blackhand's Breadth" and names[3]=='Carrot on a Stick','bag trinkets in bag order; cloth and worn ones left out')
assert(menu.buttons[1].icon.texture==27130,'each button shows the real icon')
assert(menu.buttons[1].look=='shadow' and menu.buttons[1].shadow[1]:IsShown(),'without the frame art: bare shadowed icons')
-- Opening up: one column over the slot, the first icon nearest the bar.
assert(menu.width==40 and menu.height==112,'a column of three 32px icons')
assert(menu.buttons[1].points[1][5]==4 and menu.buttons[2].points[1][5]==40 and menu.buttons[3].points[1][5]==76,'first icon at the bottom')
menu.buttons[1].scripts.OnEnter(menu.buttons[1])
assert(tooltip.bag[1]==0 and tooltip.bag[2]==2,'icon tooltip is the bag item')
-- As Blizzard's swap flyout: owner the icon, right of it on the left half of
-- the screen, the comparison with what you wear, no extra lines, kept updated.
assert(tooltip.owner==menu.buttons[1] and tooltip.anchor=='ANCHOR_NONE' and tooltip.anchorType=='ANCHOR_RIGHT','anchored like the flyout')
assert(tooltip.compared and #tooltip.lines==0,'compares with the worn trinkets; nothing added')
local before=compared
menu.buttons[1]:UpdateTooltip()
assert(compared==before+1 and tooltip.bag[2]==2,'GameTooltip refreshes it')
assert(menu.buttons[1].highlight.texture=='Interface\\Buttons\\ButtonHilight-Square' and menu.buttons[1].highlight.blendMode=='ADD','the item button highlight')
-- Only trinkets with a Use effect.
assert(M:SetOption('useOnly',true))
assert(menu.buttons[1]:IsShown() and not menu.buttons[2]:IsShown() and menu.height==40,'passive trinkets leave the menu')
M:SetOption('useOnly',false)

-- The menu closes once the mouse is over neither the bar nor the menu.
mouseOver[b13]=true;Advance(1)
assert(menu:IsShown(),'stays open over the slot')
mouseOver[b13]=nil;Advance(0.1)
assert(menu:IsShown(),'a moment to reach the menu')
mouseOver[menu]=true;Advance(1)
assert(menu:IsShown(),'stays open over the menu')
mouseOver[menu]=nil;Advance(0.4)
assert(not menu:IsShown() and M.menuSlot==nil and not f.slots[13].ring.edges[1]:IsShown(),'closes when the mouse leaves')

-- The icons take the mouse themselves; nothing above them does.
b13.scripts.OnEnter(b13)
assert(menu.buttons[1].mouse==true and menu.buttons[1].over.mouse==false,'icons take clicks')
-- A refill while the menu is open (bag and cooldown events) never hides the
-- icon under the mouse: hiding it between press and release eats the click.
local hides=0
local hook=menu.buttons[1].scripts.OnHide
menu.buttons[1].scripts.OnHide=function() hides=hides+1 end
local px,py=menu.buttons[1].x,menu.buttons[1].y
FireEvent('BAG_UPDATE_COOLDOWN');FireEvent('BAG_UPDATE_DELAYED')
assert(hides==0 and menu.buttons[1]:IsShown() and menu.buttons[1].x==px and menu.buttons[1].y==py,'refill keeps the icons in place')
menu.buttons[1].scripts.OnHide=hook
-- A refused swap is said in chat, and nothing is left on the cursor.
local printed={}
local realPrint,realPut=print,PickupInventoryItem
print=function(text) printed[#printed+1]=text end
PickupInventoryItem=function() error('Interface action failed') end
menu.buttons[1].scripts.OnClick(menu.buttons[1])
PickupInventoryItem=realPut
assert(#printed==1 and printed[1]:find('could not put Diamond Flask in Trinket 1',1,true) and printed[1]:find('Interface action failed',1,true),'a failed swap is never silent')
assert(cursor==nil,'the trinket goes back to its bag')
assert(menu:IsShown(),'menu stays open after a failed swap')
-- A slot still locked by the last swap is refused the same way.
lockedSlots[13]=true
testClock=testClock+3 -- past the chat throttle; Advance would close the menu
menu.buttons[1].scripts.OnClick(menu.buttons[1])
lockedSlots[13]=nil
print=realPrint
assert(#printed==2 and printed[2]:find('that slot is busy',1,true) and cursor==nil and #equips==0,'a busy slot is refused, cursor cleared')
-- Out of combat a pick goes on at once, into the slot whose menu it was: picked
-- up from its bag slot and put on the trinket slot, as the character sheet does.
menu.buttons[1].scripts.OnClick(menu.buttons[1])
assert(#equips==1 and equips[1].id==20130 and equips[1].bag==0 and equips[1].index==2 and equips[1].slot==13 and not equips[1].byName,'bag item put on Trinket 1 through the cursor')
assert(cursor==nil)
assert(not menu:IsShown(),'menu closes after a pick')
worn[13]=20130;bags[0][2]=21;cooldowns[13]={testClock,30}
FireEvent('PLAYER_EQUIPMENT_CHANGED',13,true)
assert(f.slots[13].icon.texture==27130 and f.slots[13].cooldown.cooldownDuration==30,'new icon and its 30 second wait')
assert(f.slots[13].time:GetText()=='30')
Advance(6)
assert(f.slots[13].time:GetText()=='24','counts down')
assert(M:SetOption('showTime',false) and f.slots[13].time:GetText()=='','Show cooldown time off')
M:SetOption('showTime',true)
-- The global cooldown is not a trinket cooldown.
cooldowns[14]={testClock,1.5};FireEvent('BAG_UPDATE_COOLDOWN')
assert(f.slots[14].time:GetText()=='' and f.slots[14].cooldown.cooldownDuration==nil)
cooldowns={};FireEvent('BAG_UPDATE_COOLDOWN')

-- In combat: clicks still work (buttons untouched), picks wait for combat to end.
Combat(true)
b14.scripts.OnEnter(b14)
assert(menu:IsShown() and M.menuSlot==14)
menu.buttons[1].scripts.OnClick(menu.buttons[1]) -- Insignia, now in the bags
assert(#equips==1 and M.queued[14].id==21,'queued, not equipped')
assert(f.slots[14].queued:IsShown() and f.slots[14].queued.icon.texture==7021,'the pick waits as a corner icon')
assert(menu:IsShown() and menu.buttons[1].waiting.edges[1]:IsShown() and not menu.buttons[2].waiting.edges[1]:IsShown(),'menu stays open; the pick has a gold edge')
menu.buttons[1].scripts.OnEnter(menu.buttons[1])
assert(tooltip.lines[#tooltip.lines]=='Goes in Trinket 2 when combat ends.')
-- Picking it for the other slot moves the wait there.
M:Pick(13,menu.buttons[1].entry)
assert(M.queued[13].id==21 and M.queued[14]==nil)
M:Pick(14,menu.buttons[2].entry) -- Blackhand's Breadth
-- Right-click a slot cancels its waiting swap.
b13.scripts.PreClick(b13,'RightButton')
assert(M.queued[13]==nil and M.queued[14].id==13965)
M:Pick(13,menu.buttons[1].entry)
-- Equipment never changes binding in combat; layout waits too.
FireEvent('PLAYER_EQUIPMENT_CHANGED',13,true)
assert(M.securePending,'secure layout waits for combat to end')
Combat(false)
assert(#equips==3 and equips[2].id==21 and equips[2].bag==0 and equips[2].index==2 and equips[2].slot==13
 and equips[3].id==13965 and equips[3].bag==0 and equips[3].index==3 and equips[3].slot==14,'both picks go on after combat from where they are in the bags, Trinket 1 first')
assert(next(M.queued)==nil and not f.slots[13].queued:IsShown())
assert(not M.securePending)

-- A trinket that moved in the bags since the menu was filled is found where it is now.
bags[0][3]=nil;bags[1][7]=13965
M:Pick(14,{id=13965,bag=0,index=3,link='[item:13965]',name="Blackhand's Breadth"})
assert(#equips==4 and equips[4].bag==1 and equips[4].index==7 and equips[4].slot==14,'picked up from its new bag slot')
-- Without the cursor calls, EquipItemByName (silent) still does the swap.
local realPickup=C_Container.PickupContainerItem;C_Container.PickupContainerItem=nil
M:Pick(14,{id=13965,bag=1,index=7,link='[item:13965]',name="Blackhand's Breadth"})
C_Container.PickupContainerItem=realPickup
assert(#equips==5 and equips[5].byName and equips[5].item=='[item:13965]' and equips[5].slot==14,'EquipItemByName fallback')
bags[1][7]=nil;bags[0][3]=13965

-- Swap after combat off: the menu stays closed in combat.
M:CloseMenu()
M:SetOption('queue',false)
Combat(true)
b13.scripts.OnEnter(b13)
assert(not menu:IsShown() and M:Pick(13,{id=21})==false)
Combat(false)
M:SetOption('queue',true)

-- Empty slot: empty slot art, nothing to use.
worn[14]=nil;FireEvent('PLAYER_EQUIPMENT_CHANGED',14,false)
assert(f.slots[14].icon.texture==136528 and f.slots[14].icon.desaturated==true)
assert(b14:GetAttribute('type1')==nil and b14:GetAttribute('item1')==nil,'an empty slot has no click action')
worn[14]=11815;FireEvent('PLAYER_EQUIPMENT_CHANGED',14,true)
assert(b14:GetAttribute('type1')=='item')

-- Hide out of combat: faded out of combat (the slots keep their place), and
-- a state driver shows the click layer only in combat.
M:SetOption('hideOutOfCombat',true)
assert(f:IsShown() and f.alpha==0 and drivers[M.secureLayer]=='[combat] show; hide')
assert(b13:IsShown(),'buttons stay laid over the slots for the next fight')
b13.scripts.OnEnter(b13)
assert(not menu:IsShown(),'no menu while the bar is hidden')
Combat(true)
assert(f.alpha==1,'shown in combat')
Combat(false)
assert(f.alpha==0)
-- Layout always shows the bar and takes the buttons away so it can be dragged.
assert(addon:SetEditMode(true))
assert(f.alpha==1 and M.editing and not b13:IsShown() and not b14:IsShown())
b13.scripts.OnEnter(b13)
assert(not menu:IsShown(),'no menu in Layout')
assert(PM:SelectElement('trinketSwap') and PM:SetStyle('trinketSwap','text',150))
assert(f.slots[13].time.font[2]==math.floor(13*1.5+0.5) or f.slots[13].time.font[2]==13*1.5,'Text size scales the labels')
assert(f.border==nil,'no outline around the bar')
-- Look: no panel. Background is the icons' backing.
assert(f.background==nil,'no panel behind the bar')
local T,s13=addon.InterfaceTheme,f.slots[13]
local savedArt=T.blizzardArt
T.blizzardArt=false;M:ApplyStyle()
assert(s13.look=='shadow' and s13.shadow[1]:IsShown() and s13.edge.edges[1]:IsShown() and not s13.art,'Modern: bare icons with a soft shadow')
-- Blizzard theme: Forever's action-button frame (Blizzard_ActionBar/Mainline/ActionButtonTemplate.xml) and mask.
local tex=getmetatable(UIParent).__index
C_Texture={GetAtlasInfo=function(atlas) return {file=atlas} end}
function tex:SetAtlas(atlas) self.atlas=atlas;return true end
function tex:CreateMaskTexture() local m=self:CreateTexture();m.kind='MaskTexture';return m end
function tex:AddMaskTexture(m) self.mask=m end
function tex:RemoveMaskTexture(m) if self.mask==m then self.mask=nil end end
T.blizzardArt=true;M:ApplyStyle()
assert(s13.look=='frame' and s13.art.atlas=='UI-HUD-ActionBar-IconFrame' and s13.art:IsShown(),'Blizzard: the action-button frame')
assert(s13.mask.atlas=='UI-HUD-ActionBar-IconFrame-Mask' and s13.icon.mask==s13.mask,'icon rounded off by the action-button mask')
assert(not s13.shadow[1]:IsShown() and not s13.edge.edges[1]:IsShown(),'the frame replaces edge and shadow')
assert(PM:SetStyle('trinketSwap','background',false) and s13.look=='edge','Background off')
assert(not s13.art:IsShown() and s13.icon.mask==nil and s13.edge.edges[1]:IsShown() and not s13.shadow[1]:IsShown(),'only the thin black edge')
assert(PM:SetStyle('trinketSwap','background',true) and s13.look=='frame' and s13.icon.mask==s13.mask,'Background on again: the frame is back')
T.blizzardArt=savedArt
addon:SetEditMode(false)
assert(not M.editing and b13:IsShown() and f.alpha==0)
M:SetOption('hideOutOfCombat',false)
assert(drivers[M.secureLayer]==nil and f.alpha==1)

-- Menu direction flips at the screen edge.
M:SetOption('menuDirection','down')
f.centerY=20
b13.scripts.OnEnter(b13)
assert(M.menuDirectionUsed=='up','no room below: opens up')
M:CloseMenu()
f.centerY=400
-- Left and right: a row beside the bar, the first icon nearest it.
M:SetOption('menuDirection','right')
b13.scripts.OnEnter(b13)
assert(M.menuDirectionUsed=='right' and menu.width==112 and menu.height==40,'a row of icons')
assert(menu.buttons[1].points[1][4]==4 and menu.buttons[3].points[1][4]==76)
M:SetOption('menuDirection','left')
assert(menu.buttons[1].points[1][4]==76 and menu.buttons[3].points[1][4]==4,'opening left, the first icon on the right')
M:CloseMenu()
M:SetOption('menuDirection','down')
-- No other trinket in the bags: no menu; the slot tooltip says so.
M:SetOption('useOnly',true)
local savedBags=bags;bags={[0]={}}
b13.scripts.OnEnter(b13)
assert(not menu:IsShown() and M.menuSlot==nil,'nothing to offer, no menu')
assert(tooltip.lines[#tooltip.lines]=='No other trinkets with a Use effect in your bags.')
bags=savedBags
M:SetOption('useOnly',false)

-- Settings page.
addon:ToggleConfig();addon:SelectConfigPage('trinketSwap')
local page=addon.configWindow.pages.trinketSwap
assert(page==M.page and addon.configWindow.moduleHeader.title:GetText()=='Trinket Swap')
for _,key in ipairs({'showTime','tooltips','hideOutOfCombat','useOnly','queue'}) do assert(page.trinketControls[key],key) end
assert(page.trinketControls.hideOutOfCombat.label:GetText()=='Hide out of combat')
assert(page.trinketControls.queue.label:GetText()=='Swap after combat')
assert(#page.trinketControls.menuDirection==4 and page.trinketControls.menuDirection[3].label:GetText()=='Left')
page.trinketControls.menuDirection[2].scripts.OnClick(page.trinketControls.menuDirection[2])
assert(M.db.menuDirection=='down')
page.trinketControls.useOnly.frame.scripts.OnClick(page.trinketControls.useOnly.frame)
assert(M.db.useOnly==true)
assert(page.layoutButton.label:GetText()=='Edit in Layout')
page.layoutButton.scripts.OnClick(page.layoutButton)
assert(addon.editMode and PM.selected=='trinketSwap','Edit in Layout opens its Style card')
addon:SetEditMode(false)

-- Off: bar, menu and buttons go away.
addon:SetModuleEnabled('trinketSwap',false)
assert(not M.active and not f:IsShown() and not b13:IsShown() and not b14:IsShown())

-- Profiles carry and validate the settings.
local exported=addon.ProfileValidation:Validate(addon.db)
assert(exported and exported.modules.trinketSwap.menuDirection=='down' and exported.modules.trinketSwap.useOnly==true)
local bad=addon.ProfileCodec.Copy(addon.db);bad.modules.trinketSwap.menuDirection='sideways'
assert(addon.ProfileValidation:Validate(bad)==nil,'an invalid direction is refused')
''')
print('PASS Trinket Swap: settings, slot icons, secure click layer, swap menu, combat queue, cooldowns, Hide out of combat, Layout, page, profiles')
