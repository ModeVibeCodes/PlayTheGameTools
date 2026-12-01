local _,addon=...
local M=addon.BuffReminders
if not M then return end
local D=addon.BuffRemindersData
local Public,Number,Call,Truthy=D.Public,D.Number,D.Call,D.Truthy

-- Group watcher: the buffs you provide (blessings, Fortitude, Divine Spirit,
-- Arcane Intellect, Mark of the Wild) on every group member, plus the one-target
-- buffs you keep on someone (Soulstone, Thorns). Read out of combat; counted in
-- combat; deaths clear a member's buffs at once (UnitIsDeadOrGhost stays readable).

-- Which blessing chain an aura spell belongs to.
local blessingFamily={}
for family,chains in pairs({might={"might","greaterMight"},wisdom={"wisdom","greaterWisdom"},kings={"kings","greaterKings"}}) do
    for _,name in ipairs(chains) do for _,id in ipairs(D.chains[name]) do blessingFamily[id]=family end end
end
M.blessingFamily=blessingFamily

local function UnitName(unit)
    local name=Call(_G.UnitName,unit)
    if Public(name) and type(name)=="string" and name~="" then return name end
end
local function UnitClassFile(unit)
    local _,class=Call(UnitClass,unit)
    if Public(class) and type(class)=="string" then return class end
end

-- Group units other than the player, in roster order.
function M:GroupUnits()
    local units={}
    if Truthy(IsInRaid) then
        local count=Call(GetNumGroupMembers)
        count=Number(count,0,40) and count or 0
        for i=1,count do
            local unit="raid"..i
            if Truthy(UnitExists,unit) and not Truthy(UnitIsUnit,unit,"player") then units[#units+1]=unit end
        end
    else
        local count=Call(GetNumSubgroupMembers)
        count=Number(count,0,4) and count or 0
        for i=1,count do if Truthy(UnitExists,"party"..i) then units[#units+1]="party"..i end end
    end
    return units
end

function M:RefreshRoster()
    local roster={}
    for _,unit in ipairs(self:GroupUnits()) do
        local name=UnitName(unit)
        if name then roster[#roster+1]={unit=unit,name=name,class=UnitClassFile(unit)} end
    end
    self.roster=roster
    self.members=self.members or {}
    local keep={}
    for _,m in ipairs(roster) do keep[m.name]=true;self.members[m.name]=self.members[m.name] or {buffs={}} end
    for name in pairs(self.members) do if not keep[name] then self.members[name]=nil end end
    self.playerName=UnitName("player")
end

-- Buffs watched on group members. rec: one display's rows (the module itself
-- is the main display, whose rows go to the group watcher); nil: every display's.
-- Watch my buffs on group members switches the group watcher; a custom bar's
-- group reminders always show their member tiles.
function M:WatchedBuffs(rec)
    local out={}
    for _,b in ipairs(self:AllBuffs()) do
        if b.party and (b.custom or (b.class==self.class and self.db.buffs[b.key])) and self:Applicable(b) then
            local home=self:Home(b.key)
            local on=home~=self or self.db.watchGroup
            if on and (rec==nil or home==rec) then out[#out+1]=b end
        end
    end
    return out
end
-- One-target group buffs you keep on someone (Soulstone, Thorns, custom "one person").
function M:GroupKinds()
    local out={}
    for _,b in ipairs(self:AllBuffs()) do
        if b.kind=="group" and (b.custom or (b.class==self.class and self.db.buffs[b.key])) and self:Applicable(b) then out[#out+1]=b end
    end
    return out
end

function M:BlessingFor(member)
    local family=member.blessing or D.DEFAULT_BLESSING[member.class or ""] or "might"
    if not self:Best(D.chains[family]) then family="might" end
    return family
end

local function Mine(rec) return rec.source==nil or rec.source=="player" or rec.source=="pet" end
-- Whether an aura record is one of a buff's: by ID, and for custom buffs also by
-- name (every rank of the spell, cast at any level).
function M:AuraCounts(b,rec)
    if self.detectSets[b.key] and self.detectSets[b.key][rec.id] then return true end
    return b.names~=nil and rec.name~=nil and b.names[rec.name]==true
end

-- only: unit set to read (auras changed); nil reads everyone.
function M:ScanGroup(now,only)
    self.roster=self.roster or {}
    local watched=self:WatchedBuffs()
    local groupKinds=self:GroupKinds()
    if #watched==0 and #groupKinds==0 then return end
    local found={}
    local function Check(unit,name,list)
        for _,b in ipairs(groupKinds) do
            for _,rec in ipairs(list) do
                if self:AuraCounts(b,rec) and Mine(rec) and (not found[b.key] or (rec.expires or math.huge)>(found[b.key].expires or math.huge)) then
                    found[b.key]={expires=rec.expires,duration=rec.duration,who=name,unit=unit}
                end
            end
        end
    end
    local complete,scanned=only==nil,{player=true}
    local mine=self:ReadAuras("player")
    if mine then Check("player","you",mine) else complete=false;scanned.player=nil end
    for _,m in ipairs(self.roster) do
        local member=self.members[m.name] or {buffs={}};self.members[m.name]=member
        member.unit,member.class=m.unit,m.class
        local list=(not only or only[m.unit]) and self:ReadAuras(m.unit) or nil
        if list then scanned[m.unit]=true end
        if list then
            Check(m.unit,m.name,list)
            for _,b in ipairs(watched) do
                local best
                for _,rec in ipairs(list) do
                    if self:AuraCounts(b,rec) and (not b.mine or Mine(rec)) and (not best or (rec.expires or math.huge)>(best.expires or math.huge)) then best=rec end
                end
                local s=member.buffs[b.key] or {};member.buffs[b.key]=s
                s.present=best~=nil;s.expires=best and best.expires or nil;s.estimated=false
                if best and b.key=="blessing" then member.blessing=blessingFamily[best.id] or member.blessing end
            end
        elseif not only or only[m.unit] then complete=false end
    end
    -- Only a complete read proves a one-target buff is gone; a partial read
    -- can only clear it from a player who was read.
    for _,b in ipairs(groupKinds) do
        local s=self.states[b.key] or {};self.states[b.key]=s
        local f=found[b.key]
        if f then s.present=true;s.expires=f.expires;s.who=f.who;s.whoUnit=f.unit;s.estimated=false;if f.duration then s.duration=f.duration end
        elseif complete or (s.whoUnit and scanned[s.whoUnit]) then s.present=false;s.expires=nil;s.who=nil;s.whoUnit=nil end
    end
end

-- In combat: a death clears that member's buffs. A Soulstone outlives death.
function M:UpdateGroupDeaths()
    for name,member in pairs(self.members or {}) do
        if member.unit and Truthy(UnitIsDeadOrGhost,member.unit) then
            for _,s in pairs(member.buffs) do s.present=false;s.expires=nil end
            member.dead=true
        else member.dead=false end
    end
    for _,b in ipairs(self:GroupKinds()) do
        local s=b.key~="soulstone" and self.states[b.key]
        if s and s.whoUnit and Truthy(UnitIsDeadOrGhost,s.whoUnit) then s.present=false;s.expires=nil end
    end
end

-- Whether a spell cast is one of a buff's ranks (custom buffs: by name too).
function M:CastHits(b,spell)
    local hit=self.detectSets[b.key] and self.detectSets[b.key][spell]==true
    for _,id in ipairs(self:ChainFor(b) or {}) do hit=hit or id==spell end
    if not hit and b.custom and b.names then
        local name=self:SpellName(spell)
        hit=name~=nil and b.names[name]==true
    end
    return hit
end

-- Your cast on a group member (target from UNIT_SPELLCAST_SENT) restarts that member's timer.
function M:OnGroupCast(spell,now)
    local target=self.castTarget
    for _,b in ipairs(self:AllBuffs()) do
        if (b.class==self.class or b.custom) and b.kind=="group" and self.detectSets[b.key] then
            if self:CastHits(b,spell) then
                local s=self.states[b.key] or {};self.states[b.key]=s
                local member=target and self.members and self.members[target]
                local duration=s.duration or b.duration
                s.present=true;s.expires=duration and now+duration or nil;s.estimated=true
                local other=target and target~="" and target~=self.playerName
                s.who=other and target or "you";s.whoUnit=member and member.unit or (not other and "player" or nil)
            end
        end
    end
    if not target or not self.members or not self.members[target] then return end
    local member=self.members[target]
    for _,b in ipairs(self:WatchedBuffs()) do
        local hit=false
        if b.key=="blessing" then
            local family=blessingFamily[spell]
            if family then hit=true;member.blessing=family end
        else
            hit=self:CastHits(b,spell)
        end
        if hit then
            local s=member.buffs[b.key] or {};member.buffs[b.key]=s
            local duration=s.duration or b.duration
            s.present=true;s.expires=duration and now+duration or nil;s.estimated=self:InCombat()
        end
    end
end

-- Display rows: one per watched buff, each with every member's status.
-- rec: the display whose rows these are (default: the group watcher).
-- A custom group buff checks only the classes chosen for it and skips offline players.
function M:GroupEntries(rec)
    local out={}
    local now=self:Now()
    for _,b in ipairs(self:WatchedBuffs(rec or self)) do
        local row={buff=b,members={},ok=0,missing=0}
        for _,m in ipairs(self.roster or {}) do
            local wanted=not (b.memberClasses and not b.memberClasses[m.class or ""])
            local connected=Call(UnitIsConnected,m.unit)
            if wanted and not (b.custom and Public(connected) and connected==false) then
                local member=self.members[m.name] or {buffs={}}
                local s=member.buffs[b.key] or {}
                local left=s.expires and s.expires-now or nil
                local status
                if member.dead then status="dead"
                elseif s.present==nil then status="unknown"
                elseif not s.present or (left and left<=0) then status="missing"
                elseif left and self.db.timeReminder and left<=self:WarnAt(b,s) then status="expiring"
                else status="ok" end
                local family=b.key=="blessing" and self:BlessingFor({blessing=member.blessing,class=m.class}) or nil
                row.members[#row.members+1]={name=m.name,class=m.class,unit=m.unit,status=status,left=status~="missing" and left or nil,
                    estimated=s.estimated or (self:InCombat() and s.present~=nil),family=family}
                if status=="ok" or status=="expiring" then row.ok=row.ok+1 elseif status=="missing" then row.missing=row.missing+1 end
            end
        end
        if #row.members>0 then out[#out+1]=row end
    end
    return out
end

function M:SampleGroup(rec)
    local b
    if rec and rec~=self then b=self:WatchedBuffs(rec)[1];if not b then return {} end
    else for _,buff in ipairs(D.buffs) do if buff.party and buff.class==self.class and self:Home(buff.key)==self then b=buff;break end end end
    b=b or D.byKey.fortitude
    local names={{"Tankard","WARRIOR"},{"Mendra","PRIEST"},{"Fizzle","MAGE"},{"Brakk","HUNTER"}}
    local row={buff=b,members={},ok=2,missing=1,sample=true}
    for i,n in ipairs(names) do
        row.members[i]={name=n[1],class=n[2],status=i==3 and "missing" or (i==2 and "expiring" or "ok"),left=i==2 and 180 or 1800,
            family=b.key=="blessing" and (D.DEFAULT_BLESSING[n[2]] or "might") or nil}
    end
    return {row}
end
