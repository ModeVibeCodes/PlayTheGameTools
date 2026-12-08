local _,addon=...
local M=addon.BuffReminders
if not M then return end
local D=addon.BuffRemindersData
local Public,Number,Call,Field=D.Public,D.Number,D.Call,D.Field

-- Choice menus. A reminder with a choice (poison per hand, food, imbue per
-- hand, oil, stone, blessing, aura, aspect, armor, demon, totem) applies what
-- you used last on a plain click. Its corner tab opens a menu of everything you
-- could apply; picking one applies it and makes it the new default.
-- Item picks are remembered per character (db.lastUsed[guid]); spell picks are
-- the saved choices. The menu holds secure buttons, so it opens out of combat
-- only and a Blizzard state driver closes it the moment combat starts.
-- A "Make one" group lists what you have none of but can make now (recipes
-- with reagents in your bags, Warlock stones with a Soul Shard).
local ROW,WIDTH=26,236
-- Under the Blizzard interface theme the menu and its tab use stock client art
-- (tooltip backdrop, dropdown check, quest-log row highlight, chat scroll
-- button); other themes keep the flat drawing. A theme change needs a reload,
-- so the look is chosen once, when the menu or tab is made.
local NATIVE_PAD,FLAT_PAD=10,6
local CHECKS="Interface\\Common\\UI-DropDownRadioChecks"
local ARROW={up="Interface\\ChatFrame\\UI-ChatIcon-ScrollUp-",down="Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-"}
local HILITE="Interface\\Buttons\\UI-Common-MouseHilight"
local ROW_HILITE="Interface\\QuestFrame\\UI-QuestTitleHighlight"
local GOLD={1,0.82,0}
local function Native() local T=addon.InterfaceTheme;return T and T.blizzardArt==true end
local function Try(object,method,...)
    local fn=object and object[method]
    if type(fn)~="function" then return false end
    local ok,result=pcall(fn,object,...)
    return ok and result~=false
end
local ITEM_KEYS={poisonMain=true,poisonOff=true,food=true,weaponOil=true,weaponOilOff=true,weaponStone=true,imbueMain=true,imbueOff=true}

function M:HasMenu(b)
    if not b then return false end
    return b.kind=="totem" or ITEM_KEYS[b.key]==true or b.choice~=nil
end

-- Last used, per character --------------------------------------------------

-- Cached while readable: in some instances the client hides your GUID from addons.
function M:CharacterKey()
    local guid=Call(UnitGUID,"player")
    if Public(guid) and type(guid)=="string" and guid~="" and #guid<=100 then self.guid=guid end
    return self.guid
end
function M:LastUsedRow(create)
    local guid=self:CharacterKey()
    local all=self.db and self.db.lastUsed
    if not guid or type(all)~="table" then return end
    local row=all[guid]
    if not row and create then
        local n=0
        for _ in pairs(all) do n=n+1 end
        if n>=200 then return end
        row={};all[guid]=row
    end
    return row
end
function M:GetLastUsed(key) local row=self:LastUsedRow(false);return row and row[key] end
function M:SetLastUsed(key,value)
    if type(key)~="string" or #key>40 then return end
    if not ((type(value)=="string" and #value<=64) or (Number(value,1,2147483647) and value%1==0)) then return end
    local row=self:LastUsedRow(true)
    if row then row[key]=value end
end

-- Poison or stone family for a reminder: last used on this character, else the saved choice.
function M:ItemFamily(b)
    local v=self:GetLastUsed(b.key)
    if type(v)=="string" then
        for _,c in ipairs(D.choices[b.choice] or {}) do if c.id==v then return v end end
    end
    return self.db.choices[b.choice]
end
-- The food a plain click eats; carriedOnly limits it to food still in your bags.
-- Food icon eats (db.foodDefault) "pick", the default: the food picked in the menu, so eating
-- other food never replaces it; before any pick, the last food eaten.
-- "eaten": always the last food eaten (a menu pick counts as eaten).
function M:LastFood(carriedOnly)
    local v=self:GetLastUsed("food")
    if self.db.foodDefault~="eaten" then
        local pick=self:GetLastUsed("foodPick")
        if Number(pick,1,2147483647) then v=pick end
    end
    if not Number(v,1,2147483647) then return end
    if carriedOnly and self:ItemCount(v)<=0 then return end
    return v
end
function M:LastItem(b)
    local v=self:GetLastUsed(b.key)
    -- Off-Hand Oil or Stone uses the main hand's item until one is picked for the off hand.
    if not Number(v,1,2147483647) and b.key=="weaponOilOff" then v=self:GetLastUsed("weaponOil") end
    if Number(v,1,2147483647) then return v end
end
function M:ItemName(id)
    local name=Call(C_Item and C_Item.GetItemNameByID,id)
    if Public(name) and type(name)=="string" and name~="" then return name end
    return "Item "..tostring(id)
end

-- Choices that also have a per-character "last used": the settings page shows
-- and sets the same value the icon's click uses.
local LINKED={poisonMain={"poisonMain"},poisonOff={"poisonOff"},stone={"weaponStone"},imbue={"imbueMain","imbueOff"}}
function M:ChoiceValue(name)
    local keys=LINKED[name]
    if keys then
        local v=self:GetLastUsed(keys[1])
        if type(v)=="string" and D.ChoiceLabel(name,v) then return v end
    end
    return self.db.choices[name]
end
function M:SetChoice(name,value)
    if not self:SetGroupOption("choices",name,value) then return false end
    for _,key in ipairs(LINKED[name] or {}) do self:SetLastUsed(key,value) end
    self:Update()
    return true
end

-- Menu choices -----------------------------------------------------------------

function M:MenuTitle(b)
    if b.kind=="totem" then
        for _,element in ipairs(D.ELEMENTS) do if element.id==b.element then return element.label.." totem" end end
    end
    if b.kind=="food" then return "Food" end
    return b.name
end

-- A "Make one" row for a plan (BuffRemindersCraft.lua); id is what the pick
-- remembers (the family, or the oil's item).
local MAKE_GROUP="Make one"
function M:MakeOption(id,plan,current)
    local icon=plan.item and self:ItemIcon(plan.item) or self:SpellIcon(plan.spell)
    local count=not plan.create and self:CraftableCount(plan.spell) or nil
    return {id=id,label=plan.create and plan.label or ("Make "..plan.label),icon=icon,count=count,last=id==current,
        group=MAKE_GROUP,make=plan,action=self:MakeAction(plan)}
end

-- {id, label, icon, count, last, group, action}; action is nil when it can't be applied now.
function M:MenuOptions(b)
    local out={}
    local slot=b.hand==2 and 17 or 16
    if b.poison or b.key=="weaponStone" then
        local current=self:ItemFamily(b)
        local make={}
        for _,c in ipairs(D.choices[b.choice] or {}) do
            local list=D.items[c.id] or {}
            local best,count=self:BestItem(list),0
            for _,id in ipairs(list) do count=count+self:ItemCount(id) end
            -- None carried but one can be made: offered in the Make one group instead.
            local plan=not best and self.MakePlan and self:MakePlan(b,c.id)
            if plan then make[#make+1]=self:MakeOption(c.id,plan,current)
            else
                out[#out+1]={id=c.id,label=c.label,icon=self:ItemIcon(best or list[1]),count=count,last=c.id==current,
                    action=best and {type="item",item="item:"..best,slot=slot} or nil}
            end
        end
        for _,opt in ipairs(make) do out[#out+1]=opt end
    elseif b.oil then
        local current=self:LastItem(b)
        local make={}
        for _,id in ipairs(D.items.weaponOil) do
            local n=self:ItemCount(id)
            if n>0 then out[#out+1]={id=id,label=self:ItemName(id),icon=self:ItemIcon(id),count=n,last=id==current,action={type="item",item="item:"..id,slot=slot}}
            else
                local plan=self.MakePlan and self:MakePlan(b,id)
                if plan then make[#make+1]=self:MakeOption(id,plan,current) end
            end
        end
        for _,opt in ipairs(make) do out[#out+1]=opt end
    elseif b.kind=="food" then
        local current=self:LastFood(false)
        for _,f in ipairs(self.bagFoods or {}) do
            out[#out+1]={id=f.id,label=f.name,icon=f.icon,count=f.count,last=f.id==current,
                group=f.buff==true and "Well Fed foods" or f.buff==false and "Other food" or nil,action={type="item",item="item:"..f.id}}
        end
    elseif b.kind=="totem" then
        local current=self.db.totems[b.element]
        for _,t in ipairs(D.totems[b.element] or {}) do
            local spell=self:Best(t.spells)
            if spell then out[#out+1]={id=t.id,label=t.label,icon=self:SpellIcon(spell),last=t.id==current,action={type="spell",spell=spell}} end
        end
    elseif b.choice then
        local perHand=b.key=="imbueMain" or b.key=="imbueOff"
        local current=perHand and (self:GetLastUsed(b.key) or self.db.choices.imbue) or self.db.choices[b.choice]
        if b.choice=="armor" and current=="auto" then
            local chain=self:ChainFor(b)
            for id,c in pairs(D.chains) do if c==chain then current=id end end
        end
        for _,c in ipairs(D.choices[b.choice]) do
            if c.id~="auto" then
                local spell=self:Best(D.chains[c.cast or c.id])
                if spell then
                    out[#out+1]={id=c.id,label=c.label,icon=self:SpellIcon(spell),last=c.id==current,
                        action={type="spell",spell=spell,unit=b.kind~="pet" and "player" or nil}}
                end
            end
        end
    end
    return out
end

-- A menu pick becomes the default click for that reminder.
function M:PickOption(b,opt)
    if not b or not opt then return end
    if b.poison or b.key=="weaponStone" or b.oil or b.kind=="food" or b.key=="imbueMain" or b.key=="imbueOff" then
        self:SetLastUsed(b.key,opt.id)
        if b.kind=="food" then self:SetLastUsed("foodPick",opt.id) end
        addon:RefreshSettings()
    elseif b.kind=="totem" then
        self:SetGroupOption("totems",b.element,opt.id)
    elseif b.choice then
        self:SetGroupOption("choices",b.choice,opt.id)
    end
end

-- The menu ------------------------------------------------------------------------

local function Text(parent,size,justify)
    local t=parent:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    addon.Media:BindInterfaceFont(t,GameFontHighlight,size,M.MAIN_ID)
    t:SetJustifyH(justify or "LEFT");t:SetWordWrap(false)
    t:SetShadowColor(0,0,0,1);t:SetShadowOffset(1,-1)
    return t
end

function M:CreateMenu()
    if self.menu then return self.menu end
    if self:InCombat() or not self.secureAvailable then return end
    local ok,menu=pcall(CreateFrame,"Frame","PlayTheGameToolsBuffRemindersMenu",UIParent,"SecureHandlerStateTemplate")
    if not ok or type(menu)~="table" then return end
    local T=addon.InterfaceTheme
    menu:Hide();menu:SetFrameStrata("DIALOG");menu:SetClampedToScreen(true);menu:EnableMouse(true)
    -- Blizzard theme: the stock tooltip backdrop (the addon's shared helper). Else,
    -- or if the client refuses it, a flat panel with a 1px edge.
    local W=addon.ConfigWidgets
    menu.native=(Native() and W and type(W.BlizzardBackdrop)=="function" and W.BlizzardBackdrop(menu,"tooltip")) and true or false
    if not menu.native then
        menu.bg=menu:CreateTexture(nil,"BACKGROUND");menu.bg:SetAllPoints()
        addon.Media:PaintSurface(menu.bg,T.panel,0.96,M.MAIN_ID)
        menu.edges={}
        for i=1,4 do menu.edges[i]=menu:CreateTexture(nil,"BORDER") end
        M.EdgeColor(menu,T.lineStrong,1,1)
    end
    menu.pad=menu.native and NATIVE_PAD or FLAT_PAD
    menu:SetSize(WIDTH,ROW+menu.pad*2)
    menu.message=Text(menu,11);menu.message:SetWordWrap(true);menu.message:SetWidth(WIDTH-menu.pad*2)
    menu.headers,menu.rows={},{}
    -- Combat closes it securely: Blizzard's state driver runs this restricted snippet.
    if type(menu.SetAttribute)=="function" and type(RegisterStateDriver)=="function" then
        -- The driver resolves "1" to the number 1 (SecureStateDriver resolveDriver).
        menu:SetAttribute("_onstate-combat",[[ if newstate == 1 or newstate == "1" then self:Hide() end ]])
        pcall(RegisterStateDriver,menu,"combat","[combat] 1; 0")
    end
    menu:SetScript("OnHide",function() self.menuKey=nil;self:RefreshTabs();if GameTooltip then GameTooltip:Hide() end end)
    -- Escape closes it like the addon's other menus.
    if addon.Dialogs and addon.Dialogs.Register then pcall(addon.Dialogs.Register,addon.Dialogs,menu,{kind="layer",close=function(frame) if not self:InCombat() then frame:Hide() end end}) end
    self.menu=menu
    return menu
end

-- One choice: [check if last used] [icon with stack count] [name], like a stock
-- dropdown entry with a bag-slot icon.
function M:MenuRow(index)
    local menu=self.menu
    if menu.rows[index] then return menu.rows[index] end
    if self:InCombat() then return end
    local ok,b=pcall(CreateFrame,"Button",nil,menu,"SecureActionButtonTemplate")
    if not ok or type(b)~="table" or type(b.SetAttribute)~="function" then return end
    b:RegisterForClicks("LeftButtonUp")
    b:SetAttribute("useOnKeyDown",false)
    b:SetSize(WIDTH-menu.pad*2,ROW)
    -- Last used: the stock dropdown check mark; flat themes draw a small green square.
    b.check=b:CreateTexture(nil,"ARTWORK")
    if menu.native and Try(b.check,"SetTexture",CHECKS) then
        b.check:SetTexCoord(0,0.5,0,0.5);b.check:SetSize(16,16);b.check:SetPoint("LEFT",-2,0)
    else
        b.check:SetColorTexture(0.42,0.8,0.42,1);b.check:SetSize(6,6);b.check:SetPoint("LEFT",4,0)
    end
    b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetSize(ROW-4,ROW-4);b.icon:SetPoint("LEFT",16,0);b.icon:SetTexCoord(0.07,0.93,0.07,0.93)
    -- Stack count on the icon, bottom right, as in a bag slot.
    b.count=Text(b,10,"RIGHT");b.count:SetPoint("BOTTOMRIGHT",b.icon,"BOTTOMRIGHT",2,-1)
    b.name=Text(b,menu.native and 12 or 11);b.name:SetPoint("LEFT",b.icon,"RIGHT",6,0);b.name:SetPoint("RIGHT",-4,0)
    -- Hover: the quest-log highlight stock dropdowns use; flat themes a gold wash.
    b.highlight=b:CreateTexture(nil,"HIGHLIGHT");b.highlight:SetAllPoints()
    if menu.native and Try(b.highlight,"SetTexture",ROW_HILITE) then Try(b.highlight,"SetBlendMode","ADD")
    else b.highlight:SetColorTexture(0.9,0.74,0.26,0.15) end
    b:SetScript("OnEnter",function(btn) self:MenuTooltip(btn) end)
    b:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
    -- Insecure bookkeeping around the secure click: remember the pick, then close.
    b:SetScript("PreClick",function(btn) if btn.option and btn.buff then self:PickOption(btn.buff,btn.option) end end)
    -- A Make one row crafts from the click itself (opening a profession needs a click).
    b:SetScript("PostClick",function(btn)
        local opt=btn.option
        if not self:InCombat() then
            self:CloseMenu()
            if opt and opt.action and opt.action.type=="craft" and self.Craft then self:Craft(opt.action.plan) end
        end
        self:Update()
    end)
    menu.rows[index]=b
    return b
end

-- The item's or spell's own game tooltip, beside the menu, plus what a click does.
function M:MenuTooltip(row)
    local opt=row and row.option
    if not GameTooltip or not opt then return end
    local dir=self.menuPlacement and self.menuPlacement.direction
    GameTooltip:SetOwner(row,dir=="left" and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
    local a,shown=opt.action,false
    if opt.make and opt.make.item then
        shown=Try(GameTooltip,"SetItemByID",opt.make.item)
    elseif opt.make then
        shown=Try(GameTooltip,"SetSpellByID",opt.make.spell)
    elseif a and a.type=="item" then
        local id=tonumber(tostring(a.item):match("^item:(%d+)$"))
        if id then shown=Try(GameTooltip,"SetItemByID",id) end
    elseif a and a.type=="spell" then
        shown=Try(GameTooltip,"SetSpellByID",a.spell)
    end
    if not shown then GameTooltip:SetText(opt.label) end
    if opt.make then
        GameTooltip:AddLine("You have none: click to make one from your bags. Click the reminder again to apply it.",0.1,1,0.1,true)
    elseif opt.last then GameTooltip:AddLine("Last used: clicking the reminder uses this.",0.1,1,0.1,true)
    else GameTooltip:AddLine("Click to use it. It becomes the reminder's default.",0.1,1,0.1,true) end
    GameTooltip:Show()
end

function M:MenuHeader(index)
    local menu=self.menu
    local h=menu.headers[index]
    if not h then h=Text(menu,menu.native and 12 or 10);menu.headers[index]=h end
    local c=menu.native and GOLD or self.db.look.colorExpiring
    h:SetTextColor(c[1],c[2],c[3])
    return h
end

-- Opens from the display's outer edge in the chosen direction, flipping when
-- there's no room, so it never covers a reminder. rec: the display the icon is
-- on (a custom bar opens from its own edge, in its own direction).
function M:PlaceMenu(menu,region,rec)
    rec=rec or self
    local fx,fy,fw,fh=self:ScreenRect(rec.frame)
    local ix,iy,iw,ih=self:ScreenRect(region)
    if not fx or not ix then return false end
    local W,H=UIParent:GetWidth(),UIParent:GetHeight()
    local mw,mh=menu:GetWidth(),menu:GetHeight()
    local dir=self:Look(rec).menuDirection
    if dir=="up" and fy+fh+8+mh>H then dir="down"
    elseif dir=="down" and fy-8-mh<0 then dir="up"
    elseif dir=="left" and fx-8-mw<0 then dir="right"
    elseif dir=="right" and fx+fw+8+mw>W then dir="left" end
    local x,y
    if dir=="up" then x,y=ix+iw/2-mw/2,fy+fh+8
    elseif dir=="down" then x,y=ix+iw/2-mw/2,fy-8-mh
    elseif dir=="left" then x,y=fx-8-mw,iy+ih-mh
    else x,y=fx+fw+8,iy+ih-mh end
    if dir=="up" or dir=="down" then x=math.max(0,math.min(W-mw,x)) else y=math.max(0,math.min(H-mh,y)) end
    menu:ClearAllPoints()
    menu:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",x,y)
    self.menuPlacement={x=x,y=y,direction=dir}
    return true
end

function M:OpenMenu(slot,message)
    if self:InCombat() or not slot or not slot.entry or not self:HasMenu(slot.entry.buff) then return false end
    local menu=self:CreateMenu()
    if not menu then return false end
    local pad=menu.pad
    local b=slot.entry.buff
    local options=self:MenuOptions(b)
    for _,h in ipairs(menu.headers) do h:Hide() end
    for _,r in ipairs(menu.rows) do r:Hide();r.option,r.buff=nil,nil end
    local y=-pad
    if #options==0 then message=message or (b.kind=="food" and "No food in your bags." or "Nothing to apply right now.") end
    if message then
        menu.message:ClearAllPoints();menu.message:SetPoint("TOPLEFT",pad,y);menu.message:SetText(message);menu.message:Show()
        local h=menu.message:GetStringHeight();y=y-((Number(h,1,200) and h) or 14)-6
    else menu.message:Hide() end
    -- Groups in order; food lists Well Fed foods first when the tooltip tells them apart.
    -- At most 16 rows; the last used always stays in the list.
    if #options>16 then
        local kept,lastKept={},false
        for _,opt in ipairs(options) do
            if #kept<15 or (opt.last and not lastKept) then kept[#kept+1]=opt;lastKept=lastKept or opt.last end
        end
        options=kept
    end
    local groups,order={},{}
    for _,opt in ipairs(options) do
        local g=opt.group or self:MenuTitle(b)
        if not groups[g] then groups[g]={};order[#order+1]=g end
        groups[g][#groups[g]+1]=opt
    end
    table.sort(order,function(a,c)
        local rank={["Well Fed foods"]=1,["Other food"]=3,[MAKE_GROUP]=4}
        return (rank[a] or 2)<(rank[c] or 2)
    end)
    local rowIndex=0
    for gi,g in ipairs(order) do
        local h=self:MenuHeader(gi)
        -- Stock menus title in gold, as written; flat themes use small capitals.
        h:ClearAllPoints();h:SetPoint("TOPLEFT",pad+2,y-2);h:SetText(menu.native and g or string.upper(g));h:Show()
        y=y-(menu.native and 18 or 16)
        for _,opt in ipairs(groups[g]) do
            local r=self:MenuRow(rowIndex+1)
            if not r then break end
            rowIndex=rowIndex+1
            r.option,r.buff=opt,b
            self:BindSecure(r,opt.action)
            r.icon:SetTexture(opt.icon or 134400)
            r.icon:SetDesaturated(opt.action==nil)
            r.name:SetText(opt.label)
            -- Usable in white, out of stock in grey, like a disabled stock menu entry.
            local c=opt.action and {1,1,1} or {0.5,0.5,0.5}
            r.name:SetTextColor(c[1],c[2],c[3])
            r.check:SetShown(opt.last==true)
            r.count:SetText((opt.count and opt.count>1) and tostring(opt.count) or "")
            r:SetAlpha(opt.action and 1 or 0.6)
            r:EnableMouse(opt.action~=nil)
            r:ClearAllPoints();r:SetPoint("TOPLEFT",pad,y);r:Show()
            y=y-ROW-2
        end
    end
    menu:SetSize(WIDTH,-y+pad-2)
    if not self:PlaceMenu(menu,slot.region,slot.rec) then return false end
    self.menuKey=slot.entry.key
    menu:Show()
    self:RefreshTabs()
    return true
end

function M:CloseMenu()
    if self.menu and self.menu:IsShown() and not self:InCombat() then self.menu:Hide() end
end
function M:ToggleMenu(slot)
    if self.menu and self.menu:IsShown() and slot and slot.entry and self.menuKey==slot.entry.key then self:CloseMenu();return end
    self:OpenMenu(slot)
end

-- Corner tabs ------------------------------------------------------------------------

local MARK=9
function M:TabButton(index)
    self.tabs=self.tabs or {}
    if self.tabs[index] then return self.tabs[index] end
    local t=CreateFrame("Button",nil,UIParent)
    t:SetFrameStrata("MEDIUM");t:SetFrameLevel(40);t:SetSize(16,16);t:RegisterForClicks("LeftButtonUp")
    -- Blizzard theme: the stock round scroll button (chat frames, dropdowns),
    -- pointing where the menu opens, pressed while it is open, with the stock
    -- mouse-over glow.
    if Native() then
        t.art=t:CreateTexture(nil,"ARTWORK");t.art:SetAllPoints()
        if Try(t.art,"SetTexture",ARROW.down.."Up") then
            t.native=true
            t.glow=t:CreateTexture(nil,"HIGHLIGHT");t.glow:SetAllPoints()
            if Try(t.glow,"SetTexture",HILITE) then Try(t.glow,"SetBlendMode","ADD") else t.glow:Hide() end
        else t.art:Hide() end
    end
    -- Other themes: a small gold fold in the corner, a square whose top-left corner
    -- is pulled down to the bottom-left where the client supports vertex offsets.
    if not t.native then
        t.mark=t:CreateTexture(nil,"OVERLAY");t.mark:SetPoint("BOTTOMRIGHT",0,0);t.mark:SetSize(MARK,MARK)
        if type(t.mark.SetVertexOffset)=="function" then pcall(t.mark.SetVertexOffset,t.mark,1,0,-MARK) end
    end
    t:SetScript("OnEnter",function()
        t.hover=true;self:RefreshTabs()
        if GameTooltip and t.slot then
            GameTooltip:SetOwner(t,"ANCHOR_TOP");GameTooltip:SetText("Choose "..self:MenuTitle(t.slot.entry.buff):lower());GameTooltip:Show()
        end
    end)
    t:SetScript("OnLeave",function() t.hover=false;self:RefreshTabs();if GameTooltip then GameTooltip:Hide() end end)
    t:SetScript("OnClick",function() if t.slot and not self:InCombat() then self:ToggleMenu(t.slot) end end)
    self.tabs[index]=t
    return t
end

function M:RefreshTabs()
    for _,t in ipairs(self.tabs or {}) do
        local open=t.slot and t.slot.entry and self.menuKey==t.slot.entry.key and self.menu and self.menu:IsShown()
        if t.native then
            -- Points where the menu opens (or opened, after a flip for room).
            local dir=(open and self.menuPlacement and self.menuPlacement.direction) or self:Look(t.slot and t.slot.rec).menuDirection
            local key=dir..tostring(open and true or false)
            if t.drawn~=key then
                t.drawn=key
                Try(t.art,"SetTexture",(dir=="up" and ARROW.up or ARROW.down)..(open and "Down" or "Up"))
                Try(t.art,"SetRotation",dir=="right" and math.pi/2 or dir=="left" and -math.pi/2 or 0)
                t.direction,t.pressed=dir,open and true or false
            end
        else
            local c=self.db.look.colorExpiring
            local lit=(open or t.hover) and true or false
            local key=tostring(lit)..c[1]..","..c[2]..","..c[3]
            if t.drawn~=key then
                t.drawn=key
                t.mark:SetColorTexture(c[1],c[2],c[3],lit and 1 or 0.7)
                local size=lit and MARK+2 or MARK
                t.mark:SetSize(size,size)
                if type(t.mark.SetVertexOffset)=="function" then pcall(t.mark.SetVertexOffset,t.mark,1,0,-size) end
            end
        end
    end
end

-- One tab per clickable icon with a choice, at its bottom-right corner. Out of
-- combat only; tabs are plain buttons, so they hide freely when combat starts.
function M:LayoutTabs()
    local tabs=self.tabs or {}
    local used=0
    local alive=not self:InCombat() and self.secureAvailable and self.active and self.db.click and not self.editing and not self.previewing
    -- Text mode has no tabs, but a click there can still open a menu.
    local all={}
    if alive then
        if self.db.mode~="text" then for _,slot in ipairs(self.slots or {}) do all[#all+1]=slot end end
        for _,rec in ipairs(self.barRecs or {}) do for _,slot in ipairs(rec.slots or {}) do all[#all+1]=slot end end
    end
    if #all>0 then
        for _,slot in ipairs(all) do
            local e=slot.entry
            if e and not e.sample and not e.late and not e.totems and self:HasMenu(e.buff) and slot.covered and slot.region and slot.region:IsShown() then
                local x,y,w=self:ScreenRect(slot.region)
                if x then
                    used=used+1
                    local t=self:TabButton(used)
                    t.slot=slot
                    t:ClearAllPoints()
                    if t.native then
                        -- Half the icon's width (16 to 22), centred just inside the corner.
                        local size=math.max(16,math.min(22,math.floor(w*0.5+0.5)))
                        t:SetSize(size,size)
                        t:SetPoint("CENTER",UIParent,"BOTTOMLEFT",x+w-size*0.3,y+size*0.3)
                    else
                        t:SetSize(16,16)
                        t:SetPoint("BOTTOMRIGHT",UIParent,"BOTTOMLEFT",x+w,y)
                    end
                    t:Show()
                end
            end
        end
    end
    for i=used+1,#tabs do tabs[i]:Hide();tabs[i].slot=nil end
    self:RefreshTabs()
    if self.menu and self.menu:IsShown() and not self:InCombat() then
        local open=false
        for _,rec in ipairs(self:Displays()) do
            for _,slot in ipairs(rec.slots or {}) do if slot.entry and slot.entry.key==self.menuKey then open=true end end
        end
        if not open or not alive then self:CloseMenu() end
    end
end
