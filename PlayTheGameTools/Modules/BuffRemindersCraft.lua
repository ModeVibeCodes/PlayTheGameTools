local _,addon=...
local M=addon.BuffReminders
if not M then return end
local D=addon.BuffRemindersData
local Public,Number,Call,Field,Truthy=D.Public,D.Number,D.Call,D.Field,D.Truthy

-- Making one when you have none. Finished items always come first; this only
-- runs when the reminder's own item is missing from your bags.
--   Warlock Firestone / Spellstone (and the existing Soulstone): the class
--   "Create" spell, cast by the secure click layer (one Soul Shard).
--   Poisons, weapon oils, sharpening stones: profession recipes. Forever has
--   no Classic tradeskill API; professions use C_TradeSkillUI and the unified
--   Professions window. The click (a hardware event, which OpenTradeSkill
--   needs) opens that profession, waits until it is ready, crafts one with
--   C_TradeSkillUI.CraftRecipe and closes the window again when the click
--   opened it. Out of combat only. If the craft doesn't start, the window
--   stays open on the recipe so Create can be pressed by hand.
-- Reagents come from C_TradeSkillUI.GetRecipeSchematic (Blizzard reads it with
-- the window closed, for tracked recipes). Learned recipes come from
-- GetRecipeInfo / IsPlayerSpell, and from the last time that profession's
-- window was open, remembered per character outside profiles in
-- PTGToolsDB.buffReminderRecipes.characters[characterKey][recipeID]=true.
local READY_WAIT,START_WAIT,CAST_WAIT=3,1.5,15
local PROFESSION_NAMES={[D.SKILL_POISONS]="Poisons",[D.SKILL_ENCHANTING]="Enchanting",[D.SKILL_BLACKSMITHING]="Blacksmithing"}
M.MAKE_EVENTS={TRADE_SKILL_SHOW=true,TRADE_SKILL_CLOSE=true,TRADE_SKILL_LIST_UPDATE=true,TRADE_SKILL_DATA_SOURCE_CHANGED=true,
    NEW_RECIPE_LEARNED=true,TRADE_SKILL_CRAFT_BEGIN=true,UPDATE_TRADESKILL_CAST_STOPPED=true,TRADE_SKILL_ITEM_CRAFTED_RESULT=true,
    UNIT_SPELLCAST_START=true,UNIT_SPELLCAST_FAILED=true,UNIT_SPELLCAST_INTERRUPTED=true}

-- Remembered recipes ------------------------------------------------------------

-- This character's remembered recipes; create makes the tables on first write.
-- Invalid entries are ignored, never repaired by deleting anything.
function M:RecipeRow(create)
    local manager=addon.ProfileManager
    local root=manager and manager.root
    if type(root)~="table" then return end
    local store=root.buffReminderRecipes
    if type(store)~="table" then
        if not create then return end
        store={};root.buffReminderRecipes=store
    end
    if type(store.characters)~="table" then
        if not create then return end
        store.characters={}
    end
    local key=manager.CharacterKey and manager:CharacterKey()
    if type(key)~="string" or key=="" or #key>100 then return end
    local row=store.characters[key]
    if type(row)~="table" then
        if not create then return end
        row={};store.characters[key]=row
    end
    return row
end

-- Whether you know a recipe. Known is cached until spells or recipes change;
-- not known is asked again after a while (recipe data can arrive after login).
local UNKNOWN_FOR=10
function M:RecipeLearned(spell)
    self.learnedCache=self.learnedCache or {}
    local cached=self.learnedCache[spell]
    if cached==true then return true end
    if cached and self:Now()-cached<UNKNOWN_FOR then return false end
    local row=self:RecipeRow(false)
    local known=row~=nil and row[spell]==true
    if not known then
        local learned=Field(Call(C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo,spell),"learned")
        known=(Public(learned) and learned==true) or self:Known(spell)
        if known then
            local write=self:RecipeRow(true)
            if write then write[spell]=true end
        end
    end
    self.learnedCache[spell]=known or self:Now()
    return known
end

-- The open profession window reads exactly: remember what it knows (and forget
-- a recipe it says you don't). Runs on TRADE_SKILL_LIST_UPDATE.
function M:LearnOpenProfession()
    local skill=self:OpenProfession()
    if not skill or not self:ProfessionReady() then return end
    local row
    for spell,item in pairs(D.recipeItems) do
        local r=D.itemRecipes[item]
        if r and r[2]==skill then
            local learned=Field(Call(C_TradeSkillUI.GetRecipeInfo,spell),"learned")
            if Public(learned) and type(learned)=="boolean" then
                row=row or self:RecipeRow(learned)
                if row then row[spell]=learned or nil end
            end
        end
    end
    self.learnedCache={}
end

-- Basic reagents of a recipe: {{items={id,...}, need=n}, ...}, or nil when the
-- client can't say yet (not cached, so it is asked again later).
function M:Reagents(spell)
    self.reagentCache=self.reagentCache or {}
    if self.reagentCache[spell] then return self.reagentCache[spell] end
    local schematic=Call(C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic,spell,false)
    local slots=Field(schematic,"reagentSlotSchematics")
    if not Public(slots) or type(slots)~="table" then return end
    local out={}
    for i=1,20 do
        local slot=Field(slots,i)
        if slot==nil then break end
        local required,kind=Field(slot,"required"),Field(slot,"reagentType")
        -- Basic required reagents only; optional and finishing slots never block a craft.
        if required==true or (required==nil and kind==1) then
            local need,reagents=Field(slot,"quantityRequired"),Field(slot,"reagents")
            if not Number(need,1,1000) or not Public(reagents) or type(reagents)~="table" then return end
            local items={}
            for j=1,10 do
                local r=Field(reagents,j)
                if r==nil then break end
                local id=Field(r,"itemID")
                if Number(id,1,2147483647) then items[#items+1]=id end
            end
            if #items==0 then return end
            out[#out+1]={items=items,need=need}
        end
    end
    if #out==0 then return end
    self.reagentCache[spell]=out
    return out
end

-- How many your bags can make; nil when unknown.
function M:CraftableCount(spell)
    local reagents=self:Reagents(spell)
    if reagents then
        local n=math.huge
        for _,slot in ipairs(reagents) do
            local have=0
            for _,id in ipairs(slot.items) do have=have+self:ItemCount(id) end
            n=math.min(n,math.floor(have/slot.need))
        end
        return n
    end
    local count=Call(C_TradeSkillUI and C_TradeSkillUI.GetCraftableCount,spell)
    if Number(count,0,100000) then return count end
end

-- Plans --------------------------------------------------------------------------

-- How a reminder can make its pick now (pick: poison or stone family, or an oil's
-- item ID): {spell, item, skill, label} for a recipe, {spell, create=true, label}
-- for a Warlock stone; nil when it can't (or making is switched off).
function M:MakePlan(b,pick)
    if not self.db.craft or not b or pick==nil then return end
    if b.key=="weaponStone" then
        local chain=D.chains[D.CREATE[pick] or ""]
        local spell=chain and self:Best(chain)
        if spell and self:ItemCount(D.items.soulShard[1])>0 then
            return {spell=spell,create=true,label=self:SpellName(spell) or "Create stone"}
        end
        return
    end
    local best
    if b.poison then
        local list=D.recipes[pick] or {}
        for i=#list,1,-1 do
            local r=list[i]
            if self:RecipeLearned(r[1]) and (self:CraftableCount(r[1]) or 0)>=1 then best={spell=r[1],item=r[2],skill=D.SKILL_POISONS};break end
        end
    elseif b.key=="weaponOil" and Number(pick,1,2147483647) then
        local r=D.itemRecipes[pick]
        if r and self:RecipeLearned(r[1]) and (self:CraftableCount(r[1]) or 0)>=1 then best={spell=r[1],item=pick,skill=r[2]} end
    end
    if best then best.label=self:ItemName(best.item) end
    return best
end

-- What the reminder's own click makes: its default pick, when none is carried.
function M:MakeFor(b)
    if b.poison or b.key=="weaponStone" then
        local family=self:ItemFamily(b)
        if self:BestItem(D.items[family]) then return end
        return self:MakePlan(b,family)
    end
    if b.key=="weaponOil" then
        local item=self:LastItem(b)
        if not item or self:ItemCount(item)>0 then return end
        return self:MakePlan(b,item)
    end
end

-- Whether anything in this reminder's menu can be made now.
function M:CanMakeAny(b)
    if not self.db.craft then return false end
    if b.poison or b.key=="weaponStone" then
        for _,c in ipairs(D.choices[b.choice] or {}) do if self:MakePlan(b,c.id) then return true end end
    elseif b.key=="weaponOil" then
        for _,id in ipairs(D.items.weaponOil) do if self:MakePlan(b,id) then return true end end
    end
    return false
end

-- A left-click action that makes one: a secure spell for Warlock stones, or a
-- "craft" action that the click layer runs from the click (no attributes).
function M:MakeAction(plan)
    if not plan then return end
    if plan.create then return {type="spell",spell=plan.spell,unit="player"} end
    return {type="craft",spell=plan.spell,plan=plan}
end

-- Crafting -----------------------------------------------------------------------

-- Skill line of the open profession window, or nil.
function M:OpenProfession()
    local id=Field(Call(C_TradeSkillUI and C_TradeSkillUI.GetBaseProfessionInfo),"professionID")
    if Number(id,1,2147483647) then return id end
end
function M:ProfessionReady()
    local api=C_TradeSkillUI
    if type(api)~="table" then return false end
    -- Blizzard's own profession page waits for both (Blizzard_Professions.lua).
    local ready=Call(api.IsTradeSkillReady)
    if Public(ready) and ready==false then return false end
    if Truthy(api.IsDataSourceChanging) then return false end
    return true
end
function M:ProfessionName(skill)
    local name=Field(Call(C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID,skill),"professionName")
    if Public(name) and type(name)=="string" and name~="" then return name end
    return PROFESSION_NAMES[skill] or "profession"
end
function M:MakeMessage(text) if addon.PrintAction then addon:PrintAction("Buff Reminders: "..text,"buffReminders:make") end end

-- Runs from a click, out of combat.
function M:Craft(plan)
    local api=C_TradeSkillUI
    if not plan or not plan.spell or not plan.skill or self.making or not self.active or self:InCombat() or type(api)~="table" then return false end
    local open=self:OpenProfession()
    -- Close afterwards only what this click opened (no profession window was up).
    local m={plan=plan,closeAfter=open==nil,stage="open",at=self:Now()}
    self.making=m
    if open==plan.skill and self:ProfessionReady() then return self:StartCraft() end
    local opened=Call(api.OpenTradeSkill,plan.skill)
    if self.making~=m then return true end
    if Public(opened) and opened==false then
        self.making=nil
        self:MakeMessage("couldn't open "..self:ProfessionName(plan.skill)..". Open it and make "..plan.label.." there.")
        return false
    end
    self:MakeWatch()
    return true
end

-- One timer per making: readiness, then the cast start, then the cast's end.
function M:MakeWatch()
    local m=self.making
    if not m then return end
    if m.timer then m.timer:Cancel() end
    m.timer=C_Timer.NewTicker(0.1,function() self:MakeStep() end)
end

function M:MakeStep()
    local m=self.making
    if not m then return end
    local now=self:Now()
    if m.stage=="open" then
        if self:InCombat() then self:MakeDone(false,true);return end
        if self:OpenProfession()==m.plan.skill and self:ProfessionReady() then self:StartCraft();return end
        if now-m.at>READY_WAIT then
            self:MakeDone(false,true)
            self:MakeMessage(self:ProfessionName(m.plan.skill).." didn't open in time. Click the reminder again.")
        end
    elseif m.stage=="start" then
        if now-m.at>START_WAIT then self:MakeStuck() end
    elseif m.stage=="cast" then
        if now-m.at>CAST_WAIT then self:MakeDone(true) end
    end
end

function M:StartCraft()
    local m=self.making
    if not m then return false end
    m.stage,m.at="start",self:Now()
    local ok=pcall(C_TradeSkillUI.CraftRecipe,m.plan.spell,1)
    if self.making~=m then return true end
    if not ok then self:MakeStuck();return false end
    if not m.timer then self:MakeWatch() end
    return true
end

-- The craft didn't start: leave the window open on the recipe for a manual Create.
function M:MakeStuck()
    local m=self.making
    if not m then return end
    self:MakeDone(false,true)
    if self:OpenProfession()==m.plan.skill then Call(C_TradeSkillUI.OpenRecipe,m.plan.spell) end
    self:MakeMessage("press Create in the "..self:ProfessionName(m.plan.skill).." window to make "..m.plan.label..".")
end

-- finished: the cast ended (made or failed); keepOpen: never close the window.
function M:MakeDone(finished,keepOpen)
    local m=self.making
    if not m then return end
    self.making=nil
    if m.timer then m.timer:Cancel() end
    if finished and not keepOpen and m.closeAfter and self:OpenProfession()==m.plan.skill then Call(C_TradeSkillUI.CloseTradeSkill) end
    if self.active then self.dirty=true;self:Update() end
end

-- Trade skill and cast events while making; learning recipes any time.
function M:OnMakeEvent(event,a,b,c)
    if event=="NEW_RECIPE_LEARNED" then
        if Number(a,1,2147483647) and D.recipeItems[a] then
            local row=self:RecipeRow(true)
            if row then row[a]=true end
        end
        self.learnedCache={}
        if self.active then self:Update() end
        return
    end
    if event=="TRADE_SKILL_LIST_UPDATE" then
        self:LearnOpenProfession()
        if self.active then self:Update() end
    end
    local m=self.making
    if not m then return end
    if m.stage=="open" then
        if event=="TRADE_SKILL_CLOSE" then self:MakeDone(false,true)
        elseif event=="TRADE_SKILL_SHOW" or event=="TRADE_SKILL_LIST_UPDATE" or event=="TRADE_SKILL_DATA_SOURCE_CHANGED" then self:MakeStep() end
        return
    end
    local mine=Public(a) and a=="player"
    local spell=(event=="UNIT_SPELLCAST_SUCCEEDED" or event=="UNIT_SPELLCAST_START" or event=="UNIT_SPELLCAST_FAILED" or event=="UNIT_SPELLCAST_INTERRUPTED") and c or nil
    local this=mine and Public(spell) and spell==m.plan.spell
    if event=="TRADE_SKILL_CRAFT_BEGIN" or (event=="UNIT_SPELLCAST_START" and this) then
        m.stage,m.at="cast",self:Now()
    elseif event=="UNIT_SPELLCAST_SUCCEEDED" and this or event=="TRADE_SKILL_ITEM_CRAFTED_RESULT" then
        self:MakeDone(true)
    elseif ((event=="UNIT_SPELLCAST_FAILED" or event=="UNIT_SPELLCAST_INTERRUPTED") and this) or event=="UPDATE_TRADESKILL_CAST_STOPPED" then
        -- Blizzard already says why (moving, interrupted); the window closes as usual.
        self:MakeDone(true)
    elseif event=="TRADE_SKILL_CLOSE" then
        -- Closed by hand mid-cast: nothing left to close.
        m.closeAfter=false
    end
end

-- Combat start: a craft that hasn't begun is dropped; a cast in progress finishes.
function M:MakeCombat()
    local m=self.making
    if m and m.stage~="cast" then self:MakeDone(false,true) end
end
