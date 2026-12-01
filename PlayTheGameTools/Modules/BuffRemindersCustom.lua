local _,addon=...
local M=addon.BuffReminders
if not M then return end
local D=addon.BuffRemindersData
local Public,Number,Call,Field,Truthy=D.Public,D.Number,D.Call,D.Field,D.Truthy
local PosInt=D.PosInt

-- Custom bars: players build their own reminder bars. Each bar is its own
-- display (BuffRemindersDisplay.lua) with its own Edit Mode element, look,
-- classes, When and Where. A built-in reminder placed on a bar shows only
-- there (it is "moved"); turning the bar off, or a character the bar is not
-- for, shows it on the main display again. Custom entries become reminder
-- specs in the same shape as D.buffs, so the read-and-count engine, combat
-- estimates, click layer and group watcher treat them like built-ins:
--   buff    a spell: on you, on each group member, or on one person in the group
--   item    a consumable whose use spell's aura counts (elixir, flask, scroll)
--   weapon  a temporary weapon enchant from an item, on one hand (stones, oils)
M.BAR_PREFIX="buffRemindersCustom:"

function M:CustomDB() return self.db and self.db.custom end
function M:FindBar(id)
    for i,bar in ipairs((self:CustomDB() or {}).bars or {}) do if bar.id==id then return bar,i end end
end
function M:BarName(bar) return bar and bar.name~="" and bar.name or "Unnamed Bar" end
-- Whether a bar shows for this character: switched on, and for its class.
function M:BarApplies(bar)
    if not bar or not bar.enabled then return false end
    return next(bar.classes)==nil or (self.class~=nil and bar.classes[self.class]==true)
end

-- Spells ------------------------------------------------------------------------

-- Your spellbook's castable spells: name -> highest spell ID listed, plus the
-- helpful ones (one per name) for the bar maker's list. Cached until spells change.
function M:Spellbook()
    if self.bookCache then return self.bookCache end
    local out={byName={},list={}}
    local book=C_SpellBook
    local bank=Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    local spellType=Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell
    local lines=book and Call(book.GetNumSpellBookSkillLines)
    if Number(lines,0,100) and bank~=nil then
        for i=1,lines do
            local info=Call(book.GetSpellBookSkillLineInfo,i)
            local offset,count=Field(info,"itemIndexOffset"),Field(info,"numSpellBookItems")
            if Number(offset,0,10000) and Number(count,0,1000) then
                for slot=offset+1,offset+count do
                    local item=Call(book.GetSpellBookItemInfo,slot,bank)
                    local id,name,kind,passive=Field(item,"spellID"),Field(item,"name"),Field(item,"itemType"),Field(item,"isPassive")
                    if PosInt(id) and Public(name) and type(name)=="string" and name~="" and (spellType==nil or kind==spellType) and passive~=true then
                        if not out.byName[name] then out.list[#out.list+1]={name=name} end
                        -- Ranks are listed lowest first: the last one is the highest.
                        out.byName[name]=id
                    end
                end
            end
        end
    end
    for _,s in ipairs(out.list) do s.id=out.byName[s.name] end
    self.bookCache=out
    return out
end

-- Every ID that can be a rank of a spell, lowest first: the saved ID, what the
-- client resolves its name to, and the spellbook's highest rank of that name.
-- M:Best searches from the end, so the highest known rank is cast.
function M:SpellRanks(id)
    local chain={id}
    local name=self:SpellName(id)
    if name then
        local resolved=Call(C_Spell and C_Spell.GetSpellIDForSpellIdentifier,name)
        if PosInt(resolved) and resolved~=id then chain[#chain+1]=resolved end
        local book=self:Spellbook().byName[name]
        if PosInt(book) and book~=id and book~=resolved then chain[#chain+1]=book end
    end
    return chain,name
end

-- Item details can arrive after login; ITEM_DATA_LOAD_RESULT rebuilds the specs.
-- Asked once per item per session (never a request loop, even for an item with
-- no use spell).
function M:RequestCustomItem(id)
    self.customItems=self.customItems or {}
    self.customItemsAsked=self.customItemsAsked or {}
    if self.customItemsAsked[id] then return end
    self.customItemsAsked[id]=true
    self.customItems[id]=true
    if C_Item and type(C_Item.RequestLoadItemDataByID)=="function" then pcall(C_Item.RequestLoadItemDataByID,id) end
end
function M:ItemNameKnown(id)
    local name=Call(C_Item and C_Item.GetItemNameByID,id)
    return Public(name) and type(name)=="string" and name~=""
end

-- Specs -------------------------------------------------------------------------

function M:CustomSpec(e,bar)
    local b={key="custom:"..e.uid,class="ALL",custom=true,entry=e,barId=bar.id,warn=e.warn}
    local detect,names={},{}
    local function AddName(id) local n=self:SpellName(id);if n then names[n]=true end end
    if e.kind=="buff" then
        local chain,name=self:SpellRanks(e.spell)
        b.chain=chain;b.name=name or ("Spell "..e.spell);b.short=b.name;b.resource="mana"
        for _,id in ipairs(chain) do detect[#detect+1]=id end
        if name then names[name]=true end
        if e.check=="members" then
            b.kind="aura";b.party=true;b.mine=e.mine
            if next(e.classes) then b.memberClasses=e.classes end
        elseif e.check=="one" then b.kind="group"
        else b.kind="aura";b.mine=e.mine end
    else
        b.useItem=e.item;b.resource="item"
        b.name=self:ItemName(e.item);b.short=b.name
        if not self:ItemNameKnown(e.item) then b.unresolved=true;self:RequestCustomItem(e.item) end
        if e.kind=="weapon" then
            b.kind="weapon";b.enchant="Temporary";b.hand=e.hand
        else
            b.kind="aura"
            local spellName,spellID=Call(C_Item and C_Item.GetItemSpell,e.item)
            if PosInt(spellID) then detect[#detect+1]=spellID end
            if Public(spellName) and type(spellName)=="string" and spellName~="" then names[spellName]=true
            else b.unresolved=true;self:RequestCustomItem(e.item) end
        end
    end
    for _,id in ipairs(e.also or {}) do detect[#detect+1]=id;AddName(id) end
    b.detect=detect
    b.names=next(names) and names or nil
    return b
end

-- Rebuilds the custom specs and which bar each reminder lives on. Runs when bars
-- change, when spells change (ranks) and when a custom item's details arrive.
function M:RebuildCustom()
    local detectSets=self.detectSets
    for _,old in ipairs(self.customSpecs or {}) do detectSets[old.key]=nil end
    local specs,home,byKey={},{},{}
    local custom=self:CustomDB()
    for _,bar in ipairs(custom and custom.bars or {}) do
        if self:BarApplies(bar) then
            for _,e in ipairs(bar.entries) do
                if e.kind=="builtin" then
                    if D.byKey[e.key] then home[e.key]=bar.id end
                else
                    local b=self:CustomSpec(e,bar)
                    specs[#specs+1]=b;home[b.key]=bar.id;byKey[b.key]=b
                    local set={};for _,id in ipairs(b.detect) do set[id]=true end
                    detectSets[b.key]=set
                end
            end
        end
    end
    self.customSpecs,self.homeBar,self.customByKey=specs,home,byKey
    local all={}
    for _,b in ipairs(D.buffs) do all[#all+1]=b end
    for _,b in ipairs(specs) do all[#all+1]=b end
    self.allBuffs=all
end
function M:AllBuffs() return self.allBuffs or D.buffs end
function M:SpecByKey(key) return D.byKey[key] or (self.customByKey and self.customByKey[key]) end
-- The display a reminder shows on: its bar's, or the main display (the module
-- itself is the main display's record).
function M:Home(key)
    local id=self.homeBar and self.homeBar[key]
    local rec=id and self.barById and self.barById[id]
    if rec and rec.frame then return rec end
    return self
end

-- Where a built-in reminder or custom entry is placed, for the bar maker.
local function SameEntry(a,b)
    if a.kind=="builtin" or b.kind=="builtin" then return a.kind==b.kind and a.key==b.key end
    if a.kind=="buff" or b.kind=="buff" then return a.kind==b.kind and a.spell==b.spell end
    return a.item~=nil and a.item==b.item
end
function M:Placement(entry)
    for _,bar in ipairs((self:CustomDB() or {}).bars or {}) do
        for i,e in ipairs(bar.entries) do if SameEntry(e,entry) then return bar,i end end
    end
end

-- Editing (out of combat) --------------------------------------------------------

-- Applies fn to a detached copy first; only a change that validates is made.
-- fn(custom, db) may return a result (a new id); it runs again on the real data.
function M:EditCustom(fn)
    if not self:CanConfigure() or not self.db then return false end
    local copy=addon.ProfileCodec.Copy(self.db)
    local ok,result=pcall(fn,copy.custom,copy)
    if not ok or result==false or not pcall(self.Initialize,copy) then return false end
    result=fn(self.db.custom,self.db)
    D.InitializeCustom(self.db)
    self:CustomChanged()
    return true,result
end
function M:CustomChanged()
    self:RebuildCustom()
    if self.SyncBars then self:SyncBars() end
    self:Changed()
end

local function NewId(custom) local id=custom.nextId;custom.nextId=id+1;return id end
local function CopyLook(look)
    local out={}
    for k,v in pairs(look) do out[k]=type(v)=="table" and {v[1],v[2],v[3]} or v end
    return out
end

-- A new bar starts on Bar Default (D.LOOK) and the group watcher's tile look.
function M:NewBar(name)
    local main,watch=D.LOOK,self.db.watchLook
    return self:EditCustom(function(custom)
        if #custom.bars>=D.MAX_BARS then return false end
        local id=NewId(custom)
        custom.bars[#custom.bars+1]={id=id,name=name or ("New Bar "..(#custom.bars+1)),enabled=true,classes={},when="needed",group="always",mode="icons",
            where={world=true,dungeon=true,raid=true,battleground=true},look=CopyLook(main),watchLook=CopyLook(watch),entries={}}
        return id
    end)
end

-- Whether this character can have a built-in reminder at all (its class).
function M:BuiltinForClass(key)
    local b=D.byKey[key]
    return b~=nil and (b.class=="ALL" or b.class==self.class)
end
-- The presets the From Preset menu offers: every-class presets and this
-- character's class's, never another class's.
function M:Presets()
    local out={}
    for _,p in ipairs(D.PRESETS) do
        if not p.class or p.class==self.class then
            local any=false
            for _,key in ipairs(p.keys) do if self:BuiltinForClass(key) then any=true end end
            if any then out[#out+1]=p end
        end
    end
    return out
end
-- What a preset would place: keys this character can have and that sit on no
-- bar yet, and the names of the ones already on a bar.
function M:PresetKeys(preset)
    local keys,skipped={},{}
    for _,key in ipairs(preset.keys) do
        if self:BuiltinForClass(key) then
            local placed=self:Placement({kind="builtin",key=key})
            if placed then skipped[#skipped+1]=self:SpecByKey(key).name.." ("..self:BarName(placed)..")" else keys[#keys+1]=key end
        end
    end
    return keys,skipped
end
-- A preset: only reminders this character can have; ones placed elsewhere stay put.
-- Returns ok, id, skipped (names of reminders left where they were). A preset
-- whose reminders are all on bars already makes no bar (false, "empty").
function M:NewBarFromPreset(presetId)
    local preset
    for _,p in ipairs(D.PRESETS) do if p.id==presetId then preset=p end end
    if not preset or (preset.class and preset.class~=self.class) then return false end
    local keys,skipped=self:PresetKeys(preset)
    if #keys==0 then return false,"empty",skipped end
    local main,watch=D.LOOK,self.db.watchLook
    local ok,id=self:EditCustom(function(custom,db)
        if #custom.bars>=D.MAX_BARS then return false end
        local id=NewId(custom)
        local entries={}
        for _,key in ipairs(keys) do
            entries[#entries+1]={kind="builtin",key=key}
            if type(db.buffs[key])=="boolean" then db.buffs[key]=true end
        end
        custom.bars[#custom.bars+1]={id=id,name=preset.name,enabled=true,classes=preset.class and {[preset.class]=true} or {},when="needed",mode="icons",
            group=preset.show or "always",where={world=true,dungeon=true,raid=true,battleground=true},look=CopyLook(main),watchLook=CopyLook(watch),entries=entries}
        return id
    end)
    return ok,id,skipped
end

function M:DeleteBar(id)
    local ok=self:EditCustom(function(custom,db)
        local _,index=nil,nil
        for i,bar in ipairs(custom.bars) do if bar.id==id then index=i end end
        if not index then return false end
        for _,e in ipairs(custom.bars[index].entries) do if e.uid then db.slots["custom:"..e.uid]=nil end end
        table.remove(custom.bars,index)
    end)
    -- Its Edit Mode position and style go with it.
    if ok and type(addon.db.positions)=="table" then addon.db.positions[self.BAR_PREFIX..id]=nil end
    return ok
end

-- name | enabled | when (Show Condition) | group (When to Show) | mode (Most Urgent Only)
local BAR_KEYS={name=true,enabled=true,when=true,group=true,mode=true}
function M:SetBarOption(id,key,value)
    if not BAR_KEYS[key] then return false end
    if key=="name" and type(value)=="string" then value=value:gsub("^%s+",""):gsub("%s+$","") end
    return (self:EditCustom(function(custom)
        for _,bar in ipairs(custom.bars) do if bar.id==id then bar[key]=value;return end end
        return false
    end))
end
function M:SetBarClass(id,class,on)
    if not D.CLASS_NAMES[class] then return false end
    return (self:EditCustom(function(custom)
        for _,bar in ipairs(custom.bars) do if bar.id==id then bar.classes[class]=on and true or nil;return end end
        return false
    end))
end
-- Where: one place on or off, or every place (Everywhere).
function M:SetBarPlace(id,place,on)
    return (self:EditCustom(function(custom)
        for _,bar in ipairs(custom.bars) do
            if bar.id==id then
                if place=="everywhere" then for _,p in ipairs(D.PLACES) do bar.where[p]=true end;return end
                if bar.where[place]==nil then return false end
                bar.where[place]=on and true or false
                return
            end
        end
        return false
    end))
end
-- A bar's look from its Edit Mode Style card: "look" (icons, timer, labels,
-- title) or "watchLook" (member tiles). Redraws only, like the main look.
function M:SetBarLook(id,which,key,value)
    if not self:CanConfigure() or (which~="look" and which~="watchLook") then return false end
    local bar=self:FindBar(id)
    if not bar or bar[which][key]==nil or value==nil then return false end
    if type(value)=="table" then value={value[1],value[2],value[3]} end
    local copy=addon.ProfileCodec.Copy(bar[which]);copy[key]=value
    local check=which=="look" and D.CheckBarLook or D.CheckBarWatchLook
    if not pcall(check,copy,"bar look") then return false end
    bar[which][key]=value
    self.fitCache=nil
    self:Update()
    if addon.RefreshConfig then addon:RefreshConfig() end
    return true
end
function M:BarEverywhere(bar)
    for _,p in ipairs(D.PLACES) do if not bar.where[p] then return false end end
    return true
end

-- Adds a reminder to a bar. entry: {kind="builtin",key} or a custom entry
-- without uid. Returns ok, reason ("placed", "full").
function M:AddEntry(id,entry)
    local bar=self:FindBar(id)
    if not bar or type(entry)~="table" then return false end
    if #bar.entries>=D.MAX_ENTRIES then return false,"full" end
    local placed=self:Placement(entry)
    if placed then return false,"placed",placed end
    local ok,index=self:EditCustom(function(custom,db)
        for _,b in ipairs(custom.bars) do
            if b.id==id then
                local e={}
                for k,v in pairs(entry) do e[k]=type(v)=="table" and addon.ProfileCodec.Copy(v) or v end
                if e.kind~="builtin" then e.uid=NewId(custom) end
                b.entries[#b.entries+1]=e
                -- A built-in reminder that was switched off is switched on.
                if e.kind=="builtin" and type(db.buffs[e.key])=="boolean" then db.buffs[e.key]=true end
                return #b.entries
            end
        end
        return false
    end)
    return ok,index
end
function M:RemoveEntry(id,index)
    return (self:EditCustom(function(custom,db)
        for _,bar in ipairs(custom.bars) do
            if bar.id==id and bar.entries[index] then
                local e=table.remove(bar.entries,index)
                if e.uid then db.slots["custom:"..e.uid]=nil end
                return
            end
        end
        return false
    end))
end
-- Moves a reminder placed on another bar to bar id (the end of it), keeping its
-- uid and so its own slot settings. One edit: never on two bars, never lost.
function M:MoveEntryTo(id,entry)
    local target=self:FindBar(id)
    local from,index=self:Placement(entry)
    if not target or not from then return false end
    if from.id==id then return false,"placed" end
    if #target.entries>=D.MAX_ENTRIES then return false,"full" end
    local fromId=from.id
    return self:EditCustom(function(custom,db)
        local source,dest
        for _,bar in ipairs(custom.bars) do
            if bar.id==fromId then source=bar elseif bar.id==id then dest=bar end
        end
        if not source or not dest or not source.entries[index] then return false end
        local e=table.remove(source.entries,index)
        dest.entries[#dest.entries+1]=e
        if e.kind=="builtin" and type(db.buffs[e.key])=="boolean" then db.buffs[e.key]=true end
        return #dest.entries
    end)
end
function M:MoveEntry(id,index,delta)
    return (self:EditCustom(function(custom)
        for _,bar in ipairs(custom.bars) do
            local to=index+delta
            if bar.id==id and bar.entries[index] and bar.entries[to] then
                bar.entries[index],bar.entries[to]=bar.entries[to],bar.entries[index];return
            end
        end
        return false
    end))
end
-- check | mine | warn | hand | appliesTo ("self", "main", "off": item <-> weapon)
-- | class (value {class, on}) | also (list of IDs)
function M:SetEntryOption(id,index,key,value)
    return (self:EditCustom(function(custom)
        for _,bar in ipairs(custom.bars) do
            local e=bar.id==id and bar.entries[index]
            if e then
                if e.kind=="builtin" then return false end
                if key=="appliesTo" then
                    if e.kind=="buff" then return false end
                    if value=="self" then e.kind="item";e.hand=nil;e.also=e.also or {}
                    else e.kind="weapon";e.hand=value=="off" and 2 or 1;e.also=nil end
                elseif key=="class" then
                    if e.kind~="buff" or type(value)~="table" or not D.CLASS_NAMES[value[1]] then return false end
                    e.classes[value[1]]=value[2] and true or nil
                elseif key=="also" then
                    if e.kind=="weapon" then return false end
                    e.also=addon.ProfileCodec.Copy(value)
                elseif key=="check" or key=="mine" then
                    if e.kind~="buff" then return false end
                    e[key]=value
                elseif key=="hand" then
                    if e.kind~="weapon" then return false end
                    e.hand=value
                elseif key=="warn" then e.warn=value
                else return false end
                return
            end
        end
        return false
    end))
end

-- Adding by name, ID or drag ------------------------------------------------------

-- Weapon stones and oils the addon knows; other items are used on you.
local function WeaponItem(id)
    if D.itemRecipes[id] then
        local skill=D.itemRecipes[id][2]
        return skill~=D.SKILL_POISONS
    end
    for _,oil in ipairs(D.items.weaponOil) do if oil==id then return true end end
    return false
end
M.WeaponItem=WeaponItem
function M:ItemEntry(id)
    if WeaponItem(id) then return {kind="weapon",item=id,hand=1} end
    return {kind="item",item=id}
end
function M:SpellExists(id) return self:SpellName(id)~=nil end
function M:ItemExists(id)
    if self:ItemNameKnown(id) then return true end
    local itemID=Call(C_Item and C_Item.GetItemInfoInstant,id)
    return PosInt(itemID)
end
-- A typed spell or item name, or an ID. IDs are tried as a spell first.
function M:EntryFromText(text)
    if type(text)~="string" then return end
    text=text:gsub("^%s+",""):gsub("%s+$","")
    if text=="" then return end
    local number=tonumber(text)
    if number and PosInt(number) then
        if self:SpellExists(number) then return {kind="buff",spell=number,check="self"} end
        if self:ItemExists(number) then return self:ItemEntry(number) end
        return
    end
    local spell=Call(C_Spell and C_Spell.GetSpellIDForSpellIdentifier,text)
    if PosInt(spell) then return {kind="buff",spell=spell,check="self"} end
    local item=Call(C_Item and C_Item.GetItemInfoInstant,text)
    if PosInt(item) then return self:ItemEntry(item) end
end
-- A spell or item held on the cursor (GetCursorInfo: "spell", slot, book, spellID; "item", itemID).
function M:EntryFromCursor()
    if type(GetCursorInfo)~="function" then return end
    local ok,kind,a,b,c=pcall(GetCursorInfo)
    if not ok or not Public(kind) or not Public(a) or not Public(c) then return end
    if kind=="spell" then
        local id=PosInt(c) and c or (PosInt(b) and b) or nil
        return id and {kind="buff",spell=id,check="self"} or nil
    elseif kind=="item" and PosInt(a) then
        return self:ItemEntry(a)
    end
end

-- The bar maker's list -------------------------------------------------------------

-- What an entry is called and shows, for the list and the bar maker's slots.
function M:EntryInfo(e)
    if e.kind=="builtin" then
        local b=D.byKey[e.key]
        if not b then return {label=e.key,icon=134400,type="Built-In Reminder"} end
        local icon=self.IconFor and self:IconFor({buff=b,state={}}) or 134400
        local sub
        if b.kind=="totem" then
            local t=D.TotemType(b.element,self.db.totems[b.element])
            sub=t and t.label or "No totem chosen"
        elseif b.party then sub="Watches each group member"
        elseif b.kind=="weapon" then sub=b.hand==2 and "Off Hand" or "Main Hand"
        elseif self.db.buffs[b.key]==false then sub="Off on the main display" end
        return {label=b.name,icon=icon,sub=sub,type="Built-In Reminder"}
    end
    if e.kind=="buff" then
        local name=self:SpellName(e.spell) or ("Spell "..e.spell)
        local check=e.check=="members" and "On each group member" or e.check=="one" and "On one person in the group" or "On you"
        return {label=name,icon=self:SpellIcon(e.spell) or 134400,sub=check,type="Custom Buff"}
    end
    local n=self:ItemCount(e.item)
    local sub=(e.kind=="weapon" and (e.hand==2 and "Off-Hand Weapon" or "Main-Hand Weapon") or "On You").." · "..n.." in bags"
    return {label=self:ItemName(e.item),icon=self:ItemIcon(e.item) or 134400,sub=sub,count=n,
        type=e.kind=="weapon" and "Custom Weapon Enhancement" or "Custom Item"}
end

-- Consumables in your carried bags that have a use spell (not food: the Food
-- buff reminder covers that). Out of combat only.
function M:BagConsumables()
    local out,seen={},{}
    if self:InCombat() or not C_Container then return out end
    local c=Constants and Constants.InventoryConstants
    local bags=Field(c,"NumBagSlots")
    if not Number(bags,0,8) then return out end
    for bag=0,bags do
        local slots=Call(C_Container.GetContainerNumSlots,bag)
        if Number(slots,0,200) then
            for slot=1,slots do
                local info=Call(C_Container.GetContainerItemInfo,bag,slot)
                local id=Field(info,"itemID")
                if PosInt(id) and not seen[id] then
                    seen[id]=true
                    local _,_,_,_,_,class=Call(C_Item and C_Item.GetItemInfoInstant,id)
                    local _,spell=Call(C_Item and C_Item.GetItemSpell,id)
                    local food=self.itemKinds and self.itemKinds[id]=="food"
                    if class==0 and (PosInt(spell) or WeaponItem(id)) and not food then out[#out+1]=id end
                end
            end
        end
    end
    table.sort(out,function(a,b) return self:ItemName(a)<self:ItemName(b) end)
    return out
end

-- Every reminder the bar maker can add, in groups. Each item: {entry, info,
-- status = "main" | "here" | "placed" | "new", placedIn = bar name}.
function M:Catalog(barId,builtinsOnly)
    local groups={}
    local function Group(title)
        local g={title=title,items={}};groups[#groups+1]=g;return g
    end
    local function Add(g,entry)
        local item={entry=entry,info=self:EntryInfo(entry)}
        local placed=self:Placement(entry)
        if placed and placed.id==barId then item.status="here"
        elseif placed then item.status="placed";item.placedIn=self:BarName(placed)
        else item.status=entry.kind=="builtin" and "main" or "new" end
        g.items[#g.items+1]=item
    end
    local className=self.class and D.CLASS_NAMES[self.class]
    if className then
        local g=Group(className)
        for _,b in ipairs(D.buffs) do if b.class==self.class then Add(g,{kind="builtin",key=b.key}) end end
    end
    local general=Group("General")
    for _,b in ipairs(D.buffs) do
        if b.class=="ALL" and (b.kind~="carrot" or self:Applicable(b) or self.carrotCarried) then Add(general,{kind="builtin",key=b.key}) end
    end
    if builtinsOnly then
        local out={}
        for _,g in ipairs(groups) do if #g.items>0 then out[#out+1]=g end end
        return out
    end
    -- Buffs on you now (out of combat): other players' buffs and item auras too.
    local onYou=Group("On You Now")
    local list=not self:InCombat() and self:ReadAuras("player") or nil
    local names={}
    for _,rec in ipairs(list or {}) do
        if rec.name and not names[rec.name] then names[rec.name]=true;Add(onYou,{kind="buff",spell=rec.id,check="self"}) end
    end
    local spells=Group("Your Spells")
    local helpful=C_Spell and C_Spell.IsSpellHelpful
    for _,s in ipairs(self:Spellbook().list) do
        if type(helpful)~="function" or Truthy(helpful,s.id) then Add(spells,{kind="buff",spell=s.id,check="self"}) end
    end
    local bags=Group("In Your Bags")
    for _,id in ipairs(self:BagConsumables()) do Add(bags,self:ItemEntry(id)) end
    local out={}
    for _,g in ipairs(groups) do if #g.items>0 then out[#out+1]=g end end
    return out
end

-- The builder (Config/BuffRemindersBuilder.lua) ------------------------------------

-- Whether a built-in reminder shows on the main display now: this class's, not
-- placed on a bar that shows for you, and switched on (a totem: one chosen).
function M:OnMain(b)
    if not b or (b.class~="ALL" and b.class~=self.class) or b.custom then return false end
    if self:Home(b.key)~=self then return false end
    if b.kind=="totem" then return (self.db.totems[b.element] or "")~="" end
    if b.kind=="carrot" then return self.db.buffs.carrot==true and self:Applicable(b) end
    return self.db.buffs[b.key]==true
end
-- The main display's reminders in its order (db.mainOrder, then catalog order).
function M:MainKeys()
    local keys={}
    for _,b in ipairs(D.buffs) do if self:OnMain(b) then keys[#keys+1]=b.key end end
    local order={}
    for i,key in ipairs(self.db.mainOrder or {}) do order[key]=i end
    local catalog={};for i,key in ipairs(keys) do catalog[key]=i end
    table.sort(keys,function(a,b) return (order[a] or 1000+catalog[a])<(order[b] or 1000+catalog[b]) end)
    return keys
end
-- A display's reminder keys in order: nil is the main display.
function M:BarKeys(barId)
    if not barId then return self:MainKeys() end
    local bar=self:FindBar(barId)
    local keys={}
    for _,e in ipairs(bar and bar.entries or {}) do keys[#keys+1]=e.kind=="builtin" and e.key or ("custom:"..e.uid) end
    return keys
end

-- Adds a built-in reminder to the main display: off ones switch on (a totem
-- takes its element's first type); one on a custom bar moves back.
function M:MainAdd(key)
    local b=D.byKey[key]
    if not b or not self:BuiltinForClass(key) then return false end
    local placed,index=self:Placement({kind="builtin",key=key})
    return (self:EditCustom(function(custom,db)
        if placed then
            for _,bar in ipairs(custom.bars) do if bar.id==placed.id then table.remove(bar.entries,index) end end
        end
        if b.kind=="totem" then
            if (db.totems[b.element] or "")=="" then db.totems[b.element]=D.totems[b.element][1].id end
        elseif type(db.buffs[key])=="boolean" then db.buffs[key]=true end
        local listed=false
        for _,k in ipairs(db.mainOrder) do listed=listed or k==key end
        if not listed then db.mainOrder[#db.mainOrder+1]=key end
    end))
end
-- Removing from the main display switches the reminder off (a totem: no type).
function M:MainRemove(key)
    local b=D.byKey[key]
    if not b then return false end
    return (self:EditCustom(function(_,db)
        if b.kind=="totem" then db.totems[b.element]=""
        elseif type(db.buffs[key])=="boolean" then db.buffs[key]=false
        else return false end
        for i,k in ipairs(db.mainOrder) do if k==key then table.remove(db.mainOrder,i);break end end
    end))
end
-- Moves a reminder from one place to another on a display (drag or arrows).
function M:MoveSlot(barId,from,to)
    if from==to then return true end
    if barId then
        return (self:EditCustom(function(custom)
            for _,bar in ipairs(custom.bars) do
                if bar.id==barId and bar.entries[from] and to>=1 and to<=#bar.entries then
                    table.insert(bar.entries,to,table.remove(bar.entries,from));return
                end
            end
            return false
        end))
    end
    local keys=self:MainKeys()
    if not keys[from] or to<1 or to>#keys then return false end
    table.insert(keys,to,table.remove(keys,from))
    return (self:EditCustom(function(_,db) db.mainOrder=keys end))
end

-- One reminder's own setting (db.slots[key][field]); nil puts it back to the bar's.
local ALERT_FIELD={glow=true,glowBelow=true,glowStyle=true,glowColor=true,soundName=true,timeShown=true,chargesShown=true,statusText=true}
function M:SetSlotOption(key,field,value)
    if type(key)~="string" or type(field)~="string" then return false end
    if type(value)=="table" then value={value[1],value[2],value[3]} end
    -- Alerts only change how icons look: checked on their own and redrawn, with
    -- no profile copy or rescan (the color picker sends many changes a second).
    if ALERT_FIELD[field] then
        if not self:CanConfigure() or not self.db or type(self.db.slots)~="table" then return false end
        local old=self.db.slots[key]
        local slot={}
        for k,v in pairs(old or {}) do slot[k]=v end
        slot[field]=value
        if not pcall(D.CheckSlot,slot,"slots."..key) then return false end
        if not old then
            local n=0;for _ in pairs(self.db.slots) do n=n+1 end
            if n>=D.MAX_SLOTS or #key>60 or key=="" then return false end
        end
        self.db.slots[key]=next(slot) and slot or nil
        self.fitCache=nil
        self:Update()
        if addon.RefreshConfig then addon:RefreshConfig() end
        return true
    end
    return (self:EditCustom(function(_,db)
        local slot=db.slots[key] or {}
        slot[field]=value
        db.slots[key]=next(slot) and slot or nil
    end))
end
-- Use Bar Settings: a reminder's Alerts back to its bar's.
local ALERTS={"glow","glowBelow","glowStyle","glowColor","soundName","timeShown","chargesShown","statusText"}
M.SLOT_ALERTS=ALERTS
function M:ClearSlotAlerts(key)
    return (self:EditCustom(function(_,db)
        local slot=db.slots[key]
        if not slot then return end
        for _,k in ipairs(ALERTS) do slot[k]=nil end
        db.slots[key]=next(slot) and slot or nil
    end))
end
function M:SlotAlertCount(key)
    local slot=self:Slot(key)
    local n=0
    for _,k in ipairs(ALERTS) do if slot and slot[k]~=nil then n=n+1 end end
    return n
end

-- A display's look: nil is the main display.
function M:BarLook(barId)
    if barId then local bar=self:FindBar(barId);return bar and bar.look end
    return self.db.look
end
function M:SetLook(barId,key,value)
    if barId then return self:SetBarLook(barId,"look",key,value) end
    self.fitCache=nil
    return self:SetGroupOption("look",key,value)
end
