"""Shared Buff Reminders mocks (classes, auras, group members, spells, items and
secure buttons that refuse changes in combat), used by tests/buff_reminders.py
and tests/buff_reminders_custom.py. Mock only: native behaviour needs in-game checks."""

BR = r'''
testClass='MAGE';testAurasSecret=false;testNoMana=false;testPet=false;testGroup=false
known={};auras={player={}};members={};dead={};totems={};counts={}
spellNames={[1459]='Arcane Intellect',[1460]='Arcane Intellect',[168]='Frost Armor',[8512]='Windfury Totem',
 [10613]='Windfury Totem',[5675]='Mana Spring Totem',[8017]='Rockbiter Weapon',[324]='Lightning Shield',
 [19740]='Blessing of Might',[19742]='Blessing of Wisdom',[20217]='Blessing of Kings',[693]='Create Soulstone',
 [19705]='Well Fed',[433]='Food',[467]='Thorns'}
function UnitClass(unit)
 if unit=='player' then return testClass,testClass,1 end
 local m=members[unit];if m then return m.class,m.class,1 end
end
function UnitName(unit) if unit=='player' then return 'Fixture' end;local m=members[unit];return m and m.name end
function UnitExists(unit) if unit=='player' then return true end;if unit=='pet' then return testPet end;return members[unit]~=nil end
function UnitIsUnit(a,b) return a==b end
function UnitIsDeadOrGhost(unit) return dead[unit]==true end
function IsInGroup() return testGroup end
function IsInRaid() return false end
function GetNumSubgroupMembers() local n=0;for i=1,4 do if members['party'..i] then n=i end end;return n end
function GetNumGroupMembers() return testGroup and GetNumSubgroupMembers()+1 or 0 end
function IsInInstance() return false,'none' end
function IsResting() return false end
function IsMounted() return false end
function UnitOnTaxi() return false end
C_Secrets={ShouldAurasBeSecret=function() return testAurasSecret end,ShouldTotemSlotBeSecret=function() return false end}
C_UnitAuras={GetAuraDataByIndex=function(unit,i,filter)
 assert(filter=='HELPFUL')
 local a=(auras[unit] or {})[i]
 if a and testAurasSecret then return {secret=true} end
 return a
end}
C_Spell=C_Spell or {}
local spellInfo=C_Spell.GetSpellInfo
C_Spell.GetSpellName=function(id) return spellNames[id] or (spells and spells[id] and spells[id].name) end
C_Spell.GetSpellTexture=function(id) return 5000+id end
C_Spell.IsSpellUsable=function(id) if testNoMana then return false,true end;return true,false end
C_SpellBook=C_SpellBook or {}
local isKnown=C_SpellBook.IsSpellKnown
C_SpellBook.IsSpellKnown=function(id) return known[id]==true or (isKnown and isKnown(id)) or false end
C_Item=C_Item or {}
C_Item.GetItemCount=function(id)
 if counts[id] then return counts[id] end
 local n=0
 for _,bag in pairs(bags or {}) do for _,p in ipairs(bag) do if p.itemID==id then n=n+p.stackCount end end end
 return n
end
C_Item.GetItemIconByID=function(id) return 7000+id end
function GetTotemInfo(slot) local t=totems[slot];if not t then return false,'',0,0,nil,1,nil end;return true,t.name,t.start,t.duration,t.icon,1,t.spell end
function Aura(unit,id,left,extra)
 auras[unit]=auras[unit] or {}
 local a={spellId=id,name=spellNames[id],expirationTime=left and testClock+left or 0,duration=left and 3600 or 0,applications=0,sourceUnit='player'}
 for k,v in pairs(extra or {}) do a[k]=v end
 table.insert(auras[unit],a);return a
end
function Keys(list) local out={};for _,e in ipairs(list) do out[e.key]=e end;return out end
function Button(key) for _,b in ipairs(addon.BuffReminders.securePool.main) do if b:IsShown() and b.dismissKey==key then return b end end end
function NoFood() addon.db.modules.buffReminders.buffs.food=false end
function Combat(on) testCombat=on;testLockdown=on;testAurasSecret=on;FireEvent(on and 'PLAYER_REGEN_DISABLED' or 'PLAYER_REGEN_ENABLED') end
local create=CreateFrame
secureButtons={}
function CreateFrame(kind,name,parent,template)
 local f=create(kind,name,parent,template)
 if template=='SecureActionButtonTemplate' then
  f.attributes={};f.protected=true;secureButtons[#secureButtons+1]=f
  function f:SetAttribute(k,v) assert(not testLockdown,'secure attribute changed in combat');self.attributes[k]=v end
  function f:GetAttribute(k) return self.attributes[k] end
  for _,method in ipairs({'Show','Hide','SetPoint','ClearAllPoints','SetSize'}) do
   local original=f[method]
   f[method]=function(self,...) assert(not testLockdown,'secure '..method..' in combat');return original(self,...) end
  end
 end
 return f
end
'''
