local _,addon=...
if not addon.Edition or addon.Edition.name~="Forever" then return end
-- Quick Actions: one launcher opens every module's shortcut in a ring (or a
-- storage drawer) around it. Owning modules supply art and behaviour through
-- AddAction; this file owns placement, look, motion, the keybind and the
-- player's choices (Quick Actions page). Every ring frame is unprotected:
-- profession icons use InsecureActionButtonTemplate, which Forever does not
-- make secure (its click only runs out of combat), so the ring may move and
-- animate at any time. Frames are still only created outside combat.
local Q={title="Quick Action Keyring",category="qualityOfLife",defaultEnabled=true,
    configDescription="One button opens your shortcuts in a ring, with keyrings of their own. Arrange the keyring, set the keybind, the look and the motion.",
    openLabel="Preview Keyring",actions={},count=0,visible={}}
addon.QuickActions=Q
addon:RegisterModule("quickActions",Q)

local ELEMENT="quickActionsLauncher"
local DEFAULT_X,DEFAULT_Y=-180,-140
local MEDIA="Interface\\AddOns\\PlayTheGameTools\\Media\\Textures\\QuickActions\\"
-- A crisp 256 px disc (one-texel rim) for borders, fills and the icon mask.
-- The stock portrait mask is low-resolution with a soft rim, which blurred
-- and unevened a 1 px border once scaled up.
local MASK=MEDIA.."Disc.tga"
local GLOW,BACKDROP,ARROW=MEDIA.."Glow.tga",MEDIA.."Backdrop.tga",MEDIA.."Arrow.tga"
local ICON_CROP={.08,.92,.08,.92}
-- Room between neighbouring icons; leaves space for a segmented connector.
local ICON_GAP=12
local GOLD,STEEL,NEUTRAL,MINT={.84,.68,.33},{.62,.66,.72},{.47,.5,.56},{.5,.86,.59}
local INLINE,BACKING={.02,.02,.03},{.05,.06,.08}
Q.BINDING="PTGTOOLS_QUICK_ACTIONS"

-- Launcher art, first known file wins. The key ring is Forever's container
-- portrait; the plain key icon is its fallback.
Q.LAUNCHER_ICONS={
    keyring={{"Interface\\ContainerFrame\\KeyRing-Bag-Icon",{0,1,0,1}},{"Interface\\Icons\\INV_Misc_Key_03"}},
    gear={{"Interface\\Icons\\INV_Misc_Gear_01"}},
    key={{"Interface\\Icons\\INV_Misc_Key_04"}},
    bag={{"Interface\\Icons\\INV_Misc_Bag_08"}},
}

-- Saved choices and their labels (Config/QuickActions.lua shows these).
Q.CHOICES={
    keyMode={{"toggle","Toggle"},{"hold","While Held"}},
    shape={{"smart","Ring That Fans From Screen Edges"},{"circle","Full Ring"},{"drawer","Storage Drawer"}},
    labels={{"off","Off"},{"hover","On Hover"},{"always","Always"}},
    border={{"double","Solid With Dark Inline"},{"solid","Solid"}},
    borderColor={{"module","Each Module's Color"},{"gold","Gold"},{"steel","Steel"},{"class","Class Color"}},
    iconShape={{"round","Round"},{"square","Square"}},
    glow={{"soft","Soft Glow"},{"lift","Soft Glow and Lift"},{"none","Brighten Only"}},
    active={{"pip","Dot on the Icon"},{"ring","Ring Around the Icon"},{"launcher","Glow on the Launcher"}},
    backdrop={{"none","None"},{"soft","Soft Vignette"},{"dark","Dark Disc"}},
    -- The connector between icons (saved as ringLine since revision 1).
    ringLine={{"segments","Segmented Track"},{"splitring","Split Ring"},{"chain","Chain Links"},{"spokes","Spokes From the Launcher"},
        {"hangers","Hanging Jump Rings"},{"orbit","Orbit Track"},{"line","Hairline"},{"ticks","Hairline With Slot Ticks"},{"none","None"}},
    connectorColor={{"obsidian","Obsidian"},{"steel","Steel"},{"gunmetal","Gunmetal"},{"mint","Mint"},{"gold","Gold"}},
    subRingOpen={{"hover","On Hover"},{"click","On Click"}},
    subRingStyle={{"fan","Fan Out"},{"replace","Replace"}},
    subRingOpenAnim={{"fan","Fan Out From the Slot"},{"fade","Fade In"},{"off","Off"}},
    subRingCloseAnim={{"collapse","Collapse Into the Slot"},{"fade","Fade Out"},{"off","Off"}},
    launcherIcon={{"keyring","Key Ring"},{"gear","Gear"},{"key","Key"},{"bag","Satchel"}},
    animation={{"cascade","Cascade"},{"spin","Spin Open"},{"bloom","Bloom"},{"fade","Fade"},{"off","Off"}},
}
-- minimum, maximum, step. Durations are milliseconds.
Q.RANGES={iconSize={28,60,2},launcherSize={30,60,2},spacing={12,44,2},borderWidth={1,4,1},
    duration={100,400,10},stagger={0,50,2},spin={0,120,5}}
Q.BOOLEANS={"numberKeys","closeOnUse","closeEscape","closeOutside","openInCombat"}
-- The owner's saved designs (plan artifact, revisions 1 and 2) are the
-- defaults: the Obsidian look with a segmented connector and no backdrop.
local DEFAULTS={keyMode="toggle",numberKeys=true,closeOnUse=true,closeEscape=true,closeOutside=true,openInCombat=false,
    shape="smart",iconSize=40,launcherSize=48,spacing=28,labels="hover",
    border="double",borderColor="steel",borderWidth=1,iconShape="round",glow="soft",active="pip",
    backdrop="none",ringLine="segments",connectorColor="obsidian",launcherIcon="keyring",
    animation="cascade",duration=320,stagger=26,spin=95,subRingOpen="hover",subRingStyle="fan",
    subRingOpenAnim="fan",subRingCloseAnim="collapse"}
Q.DEFAULTS=DEFAULTS
-- Style presets on the page: each sets these look keys at once.
Q.PRESET_KEYS={"shape","iconSize","launcherSize","spacing","labels","border","borderColor","borderWidth","iconShape","glow","active","backdrop","ringLine","connectorColor","launcherIcon"}
local function Look(over)
    local look={}
    for _,key in ipairs(Q.PRESET_KEYS) do look[key]=DEFAULTS[key] end
    for key,value in pairs(over or {}) do look[key]=value end
    return look
end
Q.PRESETS={
    {id="obsidian",label="Obsidian",look=Look()},
    {id="steel",label="Steel Keyring",look=Look({ringLine="splitring",connectorColor="steel",borderColor="module",borderWidth=2})},
    {id="classic",label="Gold Hairline (Revision 1)",look=Look({ringLine="line",connectorColor="gold",borderColor="module",borderWidth=2,backdrop="soft"})},
    {id="slate",label="Slate Minimal",look=Look({ringLine="none",border="solid",launcherIcon="key",iconSize=38,spacing=20})},
    {id="arcane",label="Arcane Segments",look=Look({connectorColor="mint",borderColor="module",borderWidth=2,glow="lift"})},
    {id="storage",label="Storage Drawer",look=Look({shape="drawer",ringLine="none",borderColor="gold",iconShape="square",launcherIcon="bag",spacing=18,backdrop="dark"})},
}
-- Icons that exist only while their module is on, listed on the page with
-- the reason they are unavailable.
Q.KNOWN={
    {key="classTraining",title="Class Training",module="foreverClassTraining",order=10},
    {key="recruitment",title="Guild",module="foreverRecruitment",order=30},
    {key="cooldownProfits",title="Cooldown Profits",module="cooldownProfits",order=40},
    {key="professions",title="Professions",module="foreverQuickAccess",order=41,group=true},
}

local function Public(v) return not (issecretvalue and issecretvalue(v)) end
local function Number(v)
    return Public(v) and type(v)=="number" and v==v and math.abs(v)<=100000
end
local function OutsideCombat()
    local ok,lock=pcall(InCombatLockdown)
    local valid,combat=pcall(UnitAffectingCombat,"player")
    return ok and valid and lock==false and combat==false
end
Q.OutsideCombat=OutsideCombat
local function Choice(key,value)
    for _,c in ipairs(Q.CHOICES[key] or {}) do if c[1]==value then return true end end
    return false
end
local function InRange(key,value)
    local r=Q.RANGES[key]
    return r and Number(value) and value>=r[1] and value<=r[2] and (value-r[1])%r[3]==0
end
local function Listed(list,value) for _,v in ipairs(list) do if v==value then return true end end return false end
local function ValidKey(v) return type(v)=="string" and v~="" and #v<=64 end

-- Icons whose module was removed (Dungeon Loot, 2026-11-29). They leave the
-- revision 1 order and hidden lists, known actions and every keyring slot;
-- validation below still reports anything else that is malformed.
Q.RETIRED={dungeonLoot=true}
function Q.DropRetired(db)
    if type(db.order)=="table" then
        for i=#db.order,1,-1 do if Q.RETIRED[db.order[i]] then table.remove(db.order,i) end end
    end
    for _,list in ipairs({db.hidden,db.knownActions}) do
        if type(list)=="table" then for key in pairs(Q.RETIRED) do list[key]=nil end end
    end
    if type(db.rings)~="table" then return end
    for _,ring in pairs(db.rings) do
        local slots=type(ring)=="table" and ring.slots
        if type(slots)=="table" then
            for i=#slots,1,-1 do
                local slot=slots[i]
                if type(slot)=="table" and slot.kind=="action" and Q.RETIRED[slot.key] then table.remove(slots,i) end
            end
        end
    end
end

-- Older profiles sized Class Training and Dungeon Loot icons separately. The
-- ring's first shared size adopts a size the player had changed. Dungeon Loot
-- was removed; profile validation drops its saved table only after this ran.
function Q.AdoptIconSize(modules)
    local r=Q.RANGES.iconSize
    for _,id in ipairs({"foreverClassTraining","dungeonLoot"}) do
        local db=type(modules)=="table" and modules[id]
        local size=type(db)=="table" and db.shortcutSize
        if Number(size) and size~=40 and size>=24 and size<=72 then
            size=math.max(r[1],math.min(r[2],size));return size-size%2
        end
    end
    return DEFAULTS.iconSize
end

-- Pure defaults and validation; profile validation runs this on copies.
-- Malformed data is reported, never reset.
function Q.Initialize(db,modules)
    if db.iconSize==nil then db.iconSize=Q.AdoptIconSize(modules) end
    -- The experimental Forever Radial border was removed before release.
    if db.border=="native" then db.border="double" end
    for key,value in pairs(DEFAULTS) do if db[key]==nil then db[key]=value end end
    if db.order==nil then db.order={} end
    if db.hidden==nil then db.hidden={} end
    Q.DropRetired(db)
    for _,key in ipairs(Q.BOOLEANS) do assert(type(db[key])=="boolean","Invalid Quick Actions setting: "..key) end
    for key in pairs(Q.CHOICES) do assert(Choice(key,db[key]),"Invalid Quick Actions setting: "..key) end
    for key in pairs(Q.RANGES) do assert(InRange(key,db[key]),"Invalid Quick Actions setting: "..key) end
    assert(type(db.order)=="table" and #db.order<=64,"Invalid Quick Actions order.")
    local seen={}
    for i,key in ipairs(db.order) do assert(ValidKey(key) and not seen[key],"Invalid Quick Actions order entry "..i);seen[key]=true end
    for key in pairs(db.order) do assert(type(key)=="number","Invalid Quick Actions order.") end
    assert(type(db.hidden)=="table","Invalid Quick Actions hidden list.")
    for key,value in pairs(db.hidden) do assert(ValidKey(key) and value==true,"Invalid Quick Actions hidden entry.") end
    Q.InitializeRings(db)
end

function Q:OnInitialize()
    Q.Initialize(self.db,addon.db and addon.db.modules)
end
function Q:OnEnable()
    self.active=true
    self:Sync()
end
function Q:OnDisable()
    self.active=false
    self:CloseRing(true)
    self:Sync()
end

---------------------------------------------------------------------------
-- Look
---------------------------------------------------------------------------
local function Snap(value,frame,minimum)
    if PixelUtil and PixelUtil.GetNearestPixelSize and frame and frame.GetEffectiveScale then
        local ok,result=pcall(PixelUtil.GetNearestPixelSize,value,frame:GetEffectiveScale(),minimum)
        if ok and Number(result) then return result end
    end
    local result=math.floor(value+.5)
    if minimum and result<minimum then result=minimum end
    return result
end
Q.Snap=Snap

-- UI units per physical pixel for a frame.
local function PixelUnit(frame)
    local factor=1
    if PixelUtil and PixelUtil.GetPixelToUIUnitFactor then
        local ok,f=pcall(PixelUtil.GetPixelToUIUnitFactor)
        if ok and Number(f) and f>0 then factor=f end
    end
    local scale=frame:GetEffectiveScale()
    return Number(scale) and scale>0 and factor/scale or 1
end
Q.PixelUnit=PixelUnit
-- Offset that puts a centered square of this size exactly on the pixel grid:
-- an odd pixel size needs its centre mid-pixel, an even size on a pixel edge.
-- Without it a fractional button centre rounds stacked discs differently, so
-- a 1 px border shows as 1 px on one side and 2 px on the other.
function Q.PixelOffset(frame,size)
    local x,y=frame:GetCenter()
    if not Number(x) or not Number(y) then return 0,0 end
    local unit=PixelUnit(frame)
    local pixels=math.floor(size/unit+.5)
    local function Fix(c)
        local p=c/unit
        local target=pixels%2==1 and math.floor(p)+.5 or math.floor(p+.5)
        return (target-p)*unit
    end
    return Fix(x),Fix(y)
end

-- Re-centres every disc layer of a button on the pixel grid (after it moves).
function Q:Align(b)
    if not b or not b.face then return end
    local dx,dy=Q.PixelOffset(b,b.face)
    b.alignX,b.alignY=dx,dy
    for _,layer in ipairs({b.glow,b.mark,b.markGap,b.edge,b.backing,b.icon,b.emblem,b.hover,b.back}) do
        layer:ClearAllPoints();layer:SetPoint("CENTER",b,"CENTER",dx,dy)
    end
    if b.openGlow then b.openGlow:ClearAllPoints();b.openGlow:SetPoint("CENTER",b,"CENTER",dx,dy) end
    local off=b.pipOffset or 0
    b.pipEdge:ClearAllPoints();b.pipEdge:SetPoint("CENTER",b,"CENTER",off+dx,-off+dy)
    b.pip:ClearAllPoints();b.pip:SetPoint("CENTER",b,"CENTER",off+dx,-off+dy)
end

local function KnownFile(path)
    if not (C_UIFileAsset and C_UIFileAsset.IsKnownFile) then return true end
    local ok,known=pcall(C_UIFileAsset.IsKnownFile,path)
    return not ok or known~=false
end

function Q:LauncherArt()
    for _,entry in ipairs(Q.LAUNCHER_ICONS[self.db and self.db.launcherIcon or "keyring"] or Q.LAUNCHER_ICONS.gear) do
        if KnownFile(entry[1]) then return entry[1],entry[2] end
    end
    return Q.LAUNCHER_ICONS.gear[1][1]
end

local function ClassColor()
    local ok,_,class=pcall(UnitClass,"player")
    local c=ok and type(RAID_CLASS_COLORS)=="table" and RAID_CLASS_COLORS[class]
    if type(c)=="table" and Number(c.r) then return {c.r,c.g,c.b} end
    return GOLD
end
function Q:BorderColor(spec)
    local mode=self.db and self.db.borderColor or "module"
    if mode=="gold" then return GOLD elseif mode=="steel" then return STEEL elseif mode=="class" then return ClassColor() end
    local c=spec and spec.color
    if type(c)=="table" and Number(c[1]) then
        -- Module colors are bright; a touch of grey keeps the ring calm.
        return {c[1]*.85+.08,c[2]*.85+.08,c[3]*.85+.08}
    end
    return STEEL
end

local function Paint(texture,round,color,alpha)
    if round then texture:SetTexture(MASK);texture:SetVertexColor(color[1],color[2],color[3],alpha or 1)
    else texture:SetColorTexture(color[1],color[2],color[3],alpha or 1) end
end

-- Layers, back to front: glow, active ring, border disc, dark inline disc,
-- icon (masked when round), hover, then the open-window dot, number badge
-- and name. Every size comes from one snapped border width.
function Q:StyleButton(b)
    local db=self.db;if not db or not b then return end
    local spec=b.spec
    local launcher=b==self.launcher
    local size=Snap(launcher and db.launcherSize or db.iconSize,b,1)
    b:SetSize(size,size)
    local extra=(b.hovered and db.glow=="lift" and not launcher) and Snap(2,b,1) or 0
    local face=size+extra
    local round=db.iconShape~="square"
    -- The launcher keeps a fine 1 px edge; ring icons use Border Width.
    local bw=launcher and Snap(1,b,1) or Snap(db.borderWidth,b,1)
    local px=Snap(1,b,1)
    local color=launcher and ((self.open and (db.borderColor=="module" and GOLD or self:BorderColor())) or NEUTRAL) or self:BorderColor(spec)
    b.borderRGB=color
    Paint(b.edge,round,color);b.edge:SetSize(face,face)
    local inner=face-2*bw
    Paint(b.backing,round,db.border=="double" and INLINE or BACKING);b.backing:SetSize(inner,inner)
    local art=db.border=="double" and inner-2*px or inner
    b.icon:SetSize(art,art)
    if b.mask then
        if round and not b.masked then b.icon:AddMaskTexture(b.mask);b.masked=true
        elseif not round and b.masked then b.icon:RemoveMaskTexture(b.mask);b.masked=false end
    end
    -- Owner art (the Guild crest): a colour field with an emblem over it.
    local custom=b.art
    if custom then
        local c=custom.background
        b.icon:SetColorTexture(c[1],c[2],c[3],1)
        local e=custom.emblem
        b.emblem:SetTexture(e.file);b.emblem:SetTexCoord(e.coords[1],e.coords[2],e.coords[3],e.coords[4])
        b.emblem:SetVertexColor(e.color[1],e.color[2],e.color[3],1)
        local h=Snap(art*.8,b,1);b.emblem:SetSize(Snap(h*7/8,b,1),h)
        if b.mask and round and not b.emblemMasked then b.emblem:AddMaskTexture(b.mask);b.emblemMasked=true
        elseif b.mask and not round and b.emblemMasked then b.emblem:RemoveMaskTexture(b.mask);b.emblemMasked=false end
        b.emblem:Show();b.artShown=true
    else
        if b.artShown then b.icon:SetTexture(spec.texture);b.artShown=nil end
        b.emblem:Hide()
        local crop=b.crop or ICON_CROP
        b.icon:SetTexCoord(crop[1],crop[2],crop[3],crop[4])
    end
    Paint(b.hover,round,{1,1,1},.14);b.hover:SetSize(art,art)
    -- Glow: hover (soft or lift) or an open launcher.
    local glowColor=color
    b.glow:SetSize(Snap(face*1.8,b,1),Snap(face*1.8,b,1))
    local glowing=(b.hovered and db.glow~="none") or (launcher and self.open)
    b.glow:SetVertexColor(glowColor[1],glowColor[2],glowColor[3],launcher and .5 or .6)
    b.glow:SetShown(glowing==true)
    -- Active window marker.
    local marked=b.activeMark==true
    local ringMark=marked and db.active=="ring" and not launcher
    Paint(b.mark,round,MINT);b.mark:SetSize(face+Snap(6,b,1),face+Snap(6,b,1));b.mark:SetShown(ringMark)
    Paint(b.markGap,round,INLINE);b.markGap:SetSize(face+Snap(2,b,1),face+Snap(2,b,1));b.markGap:SetShown(ringMark)
    local pip=marked and (db.active=="pip" or (launcher and db.active=="ring"))
    local pipSize=Snap(math.max(8,face*.2),b,1)
    b.pipOffset=Snap(face*.36,b)
    b.pipEdge:SetTexture(MASK);b.pipEdge:SetVertexColor(INLINE[1],INLINE[2],INLINE[3],1)
    b.pipEdge:SetSize(pipSize+Snap(4,b,1),pipSize+Snap(4,b,1))
    b.pip:SetTexture(MASK);b.pip:SetVertexColor(MINT[1],MINT[2],MINT[3],1)
    b.pip:SetSize(pipSize,pipSize)
    b.pip:SetShown(pip==true);b.pipEdge:SetShown(pip==true)
    if b.back then
        local back=launcher and self.replaced~=nil
        b.back:SetSize(Snap(art*.62,b,1),Snap(art*.62,b,1));b.back:SetVertexColor(GOLD[1],GOLD[2],GOLD[3],1);b.back:SetShown(back)
        b.icon:SetAlpha(back and .35 or 1)
    end
    b.face=face
    self:Align(b)
    -- Unavailable in combat: grey and faded.
    local blocked=self:Blocked(b)
    if b.icon.SetDesaturated then b.icon:SetDesaturated(blocked) end
    b.dim=blocked and .55 or 1
    if b.label then
        b.label:SetText(spec and spec.title or "")
        b.label:SetShown(not launcher and (db.labels=="always" or (db.labels=="hover" and b.hovered==true)))
    end
end

function Q:Blocked(b)
    if b==self.launcher then return not OutsideCombat() and not (self.db and self.db.openInCombat) end
    return not OutsideCombat() and not (b.spec and b.spec.combat)
end

local function CreateRoundButton(parent,spec,name)
    -- spec.secure: Blizzard's unprotected action template, so a hardware click
    -- can run the action its owner sets in attributes (a profession cast).
    local b=CreateFrame("Button",name,parent,spec.secure and "InsecureActionButtonTemplate" or nil)
    b:SetFrameStrata("MEDIUM");b:EnableMouse(true);b:RegisterForClicks("LeftButtonUp")
    b.spec=spec
    local function Layer(layer,sub)
        local t=b:CreateTexture(nil,layer,nil,sub);t:SetPoint("CENTER");return t
    end
    b.glow=Layer("BACKGROUND",-3);b.glow:SetTexture(GLOW);b.glow:SetBlendMode("ADD");b.glow:Hide()
    b.mark=Layer("BACKGROUND",-2);b.markGap=Layer("BACKGROUND",-1)
    b.edge=Layer("BACKGROUND",0)
    -- The backing keeps the ring line from showing through transparent art.
    b.backing=Layer("BACKGROUND",1)
    b.icon=Layer("ARTWORK",0);b.icon:SetTexture(spec.texture)
    b.emblem=Layer("ARTWORK",1);b.emblem:Hide()
    b.crop=spec.texCoord
    if b.icon.AddMaskTexture and b.CreateMaskTexture then
        b.mask=b:CreateMaskTexture();b.mask:SetAllPoints(b.icon)
        b.mask:SetTexture(MASK,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
    end
    b.hover=Layer("HIGHLIGHT",0);b.hover:SetBlendMode("ADD")
    b.pipEdge=Layer("OVERLAY",1);b.pip=Layer("OVERLAY",2)
    b.numberBack=Layer("OVERLAY",3);b.numberBack:Hide()
    b.number=b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall");b.number:Hide()
    b.label=b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    b.label:SetPoint("TOP",b,"BOTTOM",0,-2);b.label:Hide()
    function b.ShowTooltip()
        if not GameTooltip then return end
        GameTooltip:SetOwner(b,"ANCHOR_RIGHT");GameTooltip:SetText(spec.title)
        local hint=type(spec.hint)=="function" and spec.hint() or spec.hint
        if hint then GameTooltip:AddLine(hint,.8,.85,.9,true) end
        if Q:Blocked(b) then GameTooltip:AddLine("Unavailable in combat",1,.35,.3,true) end
        GameTooltip:Show()
    end
    b:SetScript("OnEnter",function() b.hovered=true;Q:StyleButton(b);b.ShowTooltip();if Q.OnButtonHover then Q:OnButtonHover(b,true) end end)
    b:SetScript("OnLeave",function() b.hovered=nil;Q:StyleButton(b);if GameTooltip then GameTooltip:Hide() end;if Q.OnButtonHover then Q:OnButtonHover(b,false) end end)
    b:SetScript("OnHide",function() if b.hovered then b.hovered=nil;if GameTooltip then GameTooltip:Hide() end end end)
    return b
end
Q.CreateRoundButton=CreateRoundButton

-- The number badge for keyboard picking (keybind-opened ring only).
function Q:SetNumber(b,index)
    local show=index~=nil
    b.number:SetShown(show);b.numberBack:SetShown(show)
    if not show then return end
    local size=Snap(14,b,1)
    b.number:SetText(tostring(index))
    b.number:ClearAllPoints();b.number:SetPoint("CENTER",b,"TOPLEFT",Snap(3,b),-Snap(3,b))
    b.numberBack:SetColorTexture(INLINE[1],INLINE[2],INLINE[3],.9);b.numberBack:SetSize(size,size)
    b.numberBack:ClearAllPoints();b.numberBack:SetPoint("CENTER",b,"TOPLEFT",Snap(3,b),-Snap(3,b))
end

function Q:StyleAll()
    if not self.launcher then return end
    local file,crop=self:LauncherArt()
    self.launcher.icon:SetTexture(file);self.launcher.crop=crop
    self:StyleButton(self.launcher)
    for _,button in ipairs(self:AllButtons()) do self:StyleButton(button) end
    self:ApplyLauncherStyle()
end

---------------------------------------------------------------------------
-- Launcher, actions and availability
---------------------------------------------------------------------------
-- The first run of the merged button starts where the Class Training icon was.
-- Older per-icon positions are left in the profile untouched.
local function SeedPosition()
    local modules=addon.db and addon.db.modules
    local saved=type(modules)=="table" and type(modules.foreverClassTraining)=="table" and modules.foreverClassTraining.shortcutPosition
    if type(saved)=="table" and Number(saved.x) and Number(saved.y) then return saved.x,saved.y end
    return DEFAULT_X,DEFAULT_Y
end

function Q:RegisterLauncher()
    if self.element or not self.launcher or not self.db or not OutsideCombat() then return end
    local b,pm=self.launcher,addon.PositionManager
    local x,y=SeedPosition()
    -- Layout's Style card: the launcher has no text; Background hides its dark backing disc.
    local ok,e=pm:RegisterElement(ELEMENT,b,{moduleId="quickActions",anchoring=false,allowedTargets={"screen"},
        defaultPosition={target="screen",placement="center",x=x,y=y},
        styleText=false,onStyleChanged=function() self:ApplyLauncherStyle() end,
        onPositionChanged=function() self:Align(b) end,
        canDrag=function() return self.count>0 end,
        onHighlight=function()
            -- The manager disables the mouse outside Edit Mode; this button must stay clickable.
            b:EnableMouse(self.count>0)
            if addon.editMode then self:CloseRing(true) end
        end})
    if not ok then self.launcherFailure=tostring(e);return end
    self.launcherFailure=nil
    self.element=e
    e.label="Quick Action Keyring"
    e.defaults={target="screen",placement="center",x=DEFAULT_X,y=DEFAULT_Y}
    self:ApplyLauncherStyle()
    b:HookScript("OnDragStart",function() if e.dragging then b.wasDragged=true end end)
    b:HookScript("OnDragStop",function()
        if b.wasDragged then C_Timer.After(0,function() b.wasDragged=nil end) end
        self:Align(b)
    end)
end

function Q:ApplyLauncherStyle()
    if self.launcher and self.element then self.launcher.backing:SetShown(addon.PositionManager:StyleBackground(ELEMENT)) end
    if self.launcher then self:Align(self.launcher) end
end

function Q:LauncherHint()
    local lines={}
    if addon.editMode then return "Drag to move. Click to style it in Layout." end
    if self.replaced then return "Click to go back to the main keyring." end
    lines[#lines+1]=self:IsOpen() and "Click to close." or "Click to open."
    lines[#lines+1]="Right-click for settings."
    local key=self.binder and self.binder:FirstKey()
    if key then lines[#lines+1]="Keybind: "..key end
    return table.concat(lines,"\n")
end

function Q:EnsureLauncher()
    if self.launcher then return true end
    if not OutsideCombat() or not self.db then return false end
    local b=CreateRoundButton(UIParent,{title="Quick Action Keyring",hint=function() return self:LauncherHint() end},"PlayTheGameToolsQuickActionsLauncher")
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:SetClampedToScreen(true);b:SetFrameLevel(20)
    local x,y=SeedPosition();b:SetPoint("CENTER",UIParent,"CENTER",x,y)
    -- Kept for the launcher-glow marker choice: a mint glow while a window is open.
    b.openGlow=b:CreateTexture(nil,"BACKGROUND",nil,-4);b.openGlow:SetPoint("CENTER")
    b.openGlow:SetTexture(GLOW);b.openGlow:SetBlendMode("ADD");b.openGlow:Hide()
    -- Replace-style sub-rings turn the launcher into a Back button.
    b.back=b:CreateTexture(nil,"OVERLAY",nil,4);b.back:SetPoint("CENTER");b.back:SetTexture(ARROW);b.back:Hide()
    -- The dial sits below the launcher so its backdrop never dims the main button.
    local dial=CreateFrame("Frame",nil,b);dial:SetSize(1,1);dial:SetPoint("CENTER");dial:SetFrameLevel(18);dial:Hide()
    dial.disc=dial:CreateTexture(nil,"BACKGROUND",nil,0);dial.disc:SetPoint("CENTER")
    dial.panel=dial:CreateTexture(nil,"BACKGROUND",nil,0);dial.panel:Hide()
    dial.edges={}
    for i=1,4 do dial.edges[i]=dial:CreateTexture(nil,"BORDER");dial.edges[i]:Hide() end
    -- Connector pools: the main ring's and an open sub-ring's.
    self.mainPool,self.subPool=Q.NewConnectorPool(dial),Q.NewConnectorPool(dial)
    dial.lines=self.mainPool.lines
    -- Hiding this holder closes the ring; each icon's own shown flag means "available".
    local ring=CreateFrame("Frame",nil,b);ring:SetSize(1,1);ring:SetPoint("CENTER");ring:Hide()
    -- Escape closes the ring through the shared Escape owner; this stand-in
    -- shows only while the ring is open and Escape closing is on.
    local proxy=CreateFrame("Frame",nil,ring);proxy:Hide()
    -- Drives a fanned-out sub-ring's motion.
    local subHolder=CreateFrame("Frame",nil,ring);subHolder:SetSize(1,1);subHolder:SetPoint("CENTER")
    self.launcher,self.ring,self.dial,self.escapeProxy,self.subHolder=b,ring,dial,proxy,subHolder
    -- Escape backs out one level: a sub-ring first, then the ring.
    addon.Dialogs:Register(proxy,{kind="layer",close=function()
        if self.sub then self:CloseSub() elseif self.replaced then self:Back() else self:CloseRing(true) end
    end})
    b:SetScript("OnClick",function(_,button)
        if b.wasDragged then b.wasDragged=nil;return end
        if addon.editMode then
            if self.element then addon.PositionManager:SelectElement(ELEMENT) end
        elseif button=="RightButton" then self:OpenSettings()
        elseif self.replaced then self:Back()
        else self:ToggleRing() end
    end)
    self.events=CreateFrame("Frame")
    self.events:RegisterEvent("PLAYER_REGEN_DISABLED");self.events:RegisterEvent("PLAYER_REGEN_ENABLED")
    for _,event in ipairs({"UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED","GET_ITEM_INFO_RECEIVED","PLAYER_ENTERING_WORLD"}) do pcall(self.events.RegisterEvent,self.events,event) end
    self.events:SetScript("OnEvent",function(_,event) self:OnEvent(event) end)
    self.keyOwner=CreateFrame("Frame")
    self:StyleAll()
    return true
end

function Q:OnEvent(event)
    if event=="PLAYER_REGEN_DISABLED" then
        self:ClearNumberKeys()
        if not self.db.openInCombat then self:CloseRing(true) end
        self:StyleAll()
    elseif event=="PLAYER_REGEN_ENABLED" then
        self:StyleAll();self:Sync()
    elseif event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" then
        self:StyleAll()
        if self.open and not self.anim then self:PlaceAll(1) end
    elseif event=="PLAYER_ENTERING_WORLD" then
        -- Addon buttons placed on a keyring: addons that load after this one
        -- (and the Addon Compartment) register theirs by now.
        if C_Timer and C_Timer.After then C_Timer.After(0,function() self:Sync() end) else self:Sync() end
    elseif event=="GET_ITEM_INFO_RECEIVED" then
        -- Custom item names load late; refresh labels and tooltips.
        for _,entry in pairs(self.customEntries) do self:RefreshCustom(entry) end
    elseif event=="GLOBAL_MOUSE_DOWN" then
        if self.open and not self:MouseOverRing() then self:CloseRing() end
    end
end

function Q:MouseOverRing()
    local function Over(frame) return frame and frame:IsShown() and frame.IsMouseOver and frame:IsMouseOver() end
    if Over(self.launcher) then return true end
    for _,action in ipairs(self.visible) do if Over(action.button) then return true end end
    if self.sub then for _,entry in ipairs(self.sub.entries) do if Over(entry.button) then return true end end end
    return false
end

function Q:OpenSettings()
    if not OutsideCombat() then return false end
    if not addon.configWindow or not addon.configWindow:IsShown() then addon:ToggleConfig() end
    addon:SelectConfigPage("quickActions")
    return true
end

function Q:AddAction(id,spec)
    if self.actions[id] then return self.actions[id].button end
    if not self:EnsureLauncher() then return nil end
    local b=CreateRoundButton(self.ring,spec,"PlayTheGameToolsQuickAction_"..id)
    if spec.secure then
        -- The template's own OnClick runs the action; never replace it. The ring
        -- closes after the click instead. Unusable templates are refused.
        if b:IsProtected()~=false or type(b:GetScript("OnClick"))~="function" then b:Hide();return nil end
        -- Act on the button's release, whatever the action-bar key-down setting.
        b:SetAttribute("useOnKeyDown",false)
        b:SetScript("PostClick",function() self:Used() end)
    else
        b:SetScript("OnClick",function()
            if self:Blocked(b) then return end
            self:Used();spec.onClick()
        end)
    end
    b:Hide()
    self.actions[id]={id=id,key=spec.key or id,order=spec.order,button=b,available=false,opacity=1}
    self:StyleButton(b)
    self:Sync()
    return b
end

-- Replaces an icon's picture with a colour field and an emblem (the Guild
-- crest), or restores spec.texture with nil. art: {background={r,g,b},
-- emblem={file=,coords={l,r,t,b},color={r,g,b}}}.
function Q:SetActionArt(id,art)
    local action=self.actions[id];if not action then return end
    action.button.art=art
    self:StyleButton(action.button)
end

-- Profession slots change profession; the stable key keeps hide/order with
-- the profession, not the slot.
function Q:UpdateAction(id,fields)
    local action=self.actions[id];if not action then return end
    if fields.key~=nil then action.key=ValidKey(fields.key) and fields.key or id end
    if fields.title~=nil then action.button.spec.title=fields.title end
    self:StyleButton(action.button)
end

function Q:Used()
    if self.db and self.db.closeOnUse==false then return end
    self:CloseRing()
end

function Q:SetAvailable(id,available)
    local action=self.actions[id]
    if not action or action.available==available then return end
    action.available=available
    self:Sync()
end

function Q:SetActionOpacity(id,opacity)
    local action=self.actions[id]
    if not action or not Number(opacity) then return end
    action.opacity=math.max(0,math.min(1,opacity))
    if not self.anim then action.button:SetAlpha(action.opacity*(action.button.dim or 1)) end
end

-- Marks the icon (or the launcher) while an action's own window stays open.
function Q:SetActive(id,active)
    local action=self.actions[id]
    if not action then return end
    action.active=active==true
    action.button.activeMark=action.active
    if not self.launcher then return end
    self:StyleButton(action.button)
    self:RefreshActiveLauncher()
end
function Q:RefreshActiveLauncher()
    local any=false
    for _,item in pairs(self.actions) do any=any or item.active==true end
    local b=self.launcher
    local glow=any and self.db.active=="launcher"
    b.openGlow:SetVertexColor(MINT[1],MINT[2],MINT[3],.55)
    b.openGlow:SetSize(Snap(b:GetWidth()*1.8,b,1),Snap(b:GetWidth()*1.8,b,1))
    b.openGlow:SetShown(glow)
    b.activeMark=any and self.db.active~="launcher"
    self:StyleButton(b)
end

-- What the main ring shows comes from rings.main (Modules/QuickActionsRings.lua).
-- A replace-style sub-ring takes the main ring's place while it is open.
function Q:Sync()
    if not self.launcher then return end
    local main,list={},{}
    if self.active and self.db then
        self.placed=self:PlacedKeys()
        main=self:Resolve("main")
        list=main
        if self.replaced then
            list=self:Resolve(self.replaced)
            if #list==0 then self.replaced=nil;list=main end
        end
        self:UpdateRingEntries()
    end
    if self.sub or self.closingSub then self:CloseSub(true) end
    local shown={}
    for _,entry in ipairs(list) do shown[entry.button]=true end
    for _,button in ipairs(self:AllButtons()) do button:SetShown(shown[button]==true) end
    self.visible=list
    self.count=#main
    self:RegisterLauncher()
    if self.count==0 then self:CloseRing(true) end
    self.launcher:SetShown(self.count>0)
    self:Layout()
    local e=self.element
    if e and e.editMode~=(self.count>0) then
        e.editMode=self.count>0
        addon.PositionManager:RefreshSelection()
    end
end

-- Re-applies every saved choice (Quick Actions page).
function Q:Refresh()
    if not self.launcher then return end
    self:Sync()
    self:StyleAll()
    self:RefreshActiveLauncher()
end

---------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------
local function Chord(size,count,span)
    if count<2 then return 0 end
    local step=span>=2*math.pi-0.001 and span/count or span/(count-1)
    return (size+ICON_GAP)/(2*math.sin(step/2))
end

-- Which screen edges are too close for a full ring at this radius.
function Q:NearEdges(reach)
    local b=self.launcher
    local x,y=b:GetCenter()
    if not Number(x) or not Number(y) then return false,false,false,false end
    local ratio=UIParent:GetEffectiveScale()/b:GetEffectiveScale()
    local w,h=UIParent:GetWidth()*ratio,UIParent:GetHeight()*ratio
    return x<reach,w-x<reach,y<reach,h-y<reach
end

-- Computes each visible icon's slot as polar (r, angle) around the launcher.
-- Full ring: clockwise from 12 o'clock. Smart ring: fans into an arc facing
-- away from nearby screen edges. Drawer: a grid beside the launcher, toward
-- the screen centre. Pixel-snapped when placed.
function Q:Layout()
    if not self.launcher or not self.db then return end
    local db,b=self.db,self.launcher
    local list,n=self.visible,#self.visible
    local I,L=Snap(db.iconSize,b,1),Snap(db.launcherSize,b,1)
    self.slots={}
    local layout={n=n,radius=0,span=2*math.pi,facing=math.pi/2,full=true}
    if n>0 and db.shape=="drawer" then
        local cols=math.min(4,n);local rows=math.ceil(n/cols);local pad=10;local cell=I+ICON_GAP
        local pw,ph=cols*cell-ICON_GAP+pad*2,rows*cell-ICON_GAP+pad*2
        local x=b:GetCenter()
        local ratio=UIParent:GetEffectiveScale()/b:GetEffectiveScale()
        local right=not Number(x) or x<UIParent:GetWidth()*ratio/2
        local left=right and (L/2+12) or -(L/2+12+pw)
        local top=ph/2
        layout.drawer={left=left,top=top,width=pw,height=ph}
        for i in ipairs(list) do
            local c,r=(i-1)%cols,math.floor((i-1)/cols)
            local sx=left+pad+c*cell+I/2
            local sy=top-pad-r*cell-I/2
            self.slots[i]={r=math.sqrt(sx*sx+sy*sy),a=math.atan2(sy,sx)}
        end
        layout.full=false
    elseif n>0 then
        local radius=L/2+I/2+db.spacing
        local full=math.max(radius,Chord(I,n,2*math.pi))
        if db.shape=="smart" then
            local nearL,nearR,nearB,nearT=self:NearEdges(full+I/2+6)
            local fx=(nearL and 1 or 0)-(nearR and 1 or 0)
            local fy=(nearB and 1 or 0)-(nearT and 1 or 0)
            if fx~=0 or fy~=0 then
                layout.full=false
                layout.span=(fx~=0 and fy~=0) and math.pi*.62 or math.pi
                layout.facing=math.atan2(fy,fx)
            end
        end
        if layout.full then radius=full else radius=math.max(radius,Chord(I,n,layout.span)) end
        radius=Snap(radius,b,1)
        layout.radius=radius
        for i in ipairs(list) do
            local a
            if layout.full then a=math.pi/2-(i-1)*2*math.pi/n
            elseif n>1 then a=layout.facing+layout.span/2-(i-1)*layout.span/(n-1)
            else a=layout.facing end
            self.slots[i]={r=radius,a=a}
        end
    end
    self.layout=layout
    self:BuildDial(I)
    -- A full ring extends the clamp so it never opens off-screen; arcs and the
    -- drawer turn away from edges instead, so the button can reach them.
    local reach=0
    if n>0 and db.shape=="circle" then reach=math.ceil(layout.radius+I/2+(db.backdrop=="soft" and 26 or 10)-L/2) end
    if b.SetClampRectInsets then b:SetClampRectInsets(-reach,reach,reach,-reach) end
    for i,action in ipairs(list) do action.index=i;self:SetNumber(action.button,nil) end
    if self.open then
        self:ApplyNumbers()
        if not self.anim then self:PlaceAll(1) end
    end
end

-- Backdrop and ring line. Lines are reused; the pool only grows.
function Q:BuildDial(I)
    local dial,db,layout=self.dial,self.db,self.layout
    local b=self.launcher
    local n=layout.n
    dial.disc:Hide();dial.panel:Hide()
    for _,edge in ipairs(dial.edges) do edge:Hide() end
    Q.ClearConnector(self.mainPool)
    if n==0 then return end
    if layout.drawer then
        if db.backdrop~="none" then
            local d=layout.drawer
            dial.panel:ClearAllPoints();dial.panel:SetPoint("TOPLEFT",dial,"CENTER",d.left,d.top)
            dial.panel:SetSize(d.width,d.height);dial.panel:SetColorTexture(.05,.05,.06,db.backdrop=="dark" and .9 or .78);dial.panel:Show()
            local px=Snap(1,b,1)
            local specs={{"TOPLEFT","TOPRIGHT",d.width,px},{"BOTTOMLEFT","BOTTOMRIGHT",d.width,px},{"TOPLEFT","BOTTOMLEFT",px,d.height},{"TOPRIGHT","BOTTOMRIGHT",px,d.height}}
            for i,s in ipairs(specs) do
                local edge=dial.edges[i];edge:ClearAllPoints()
                edge:SetPoint(s[1],dial.panel,s[1],0,0);edge:SetSize(s[3],s[4])
                edge:SetColorTexture(GOLD[1],GOLD[2],GOLD[3],.45);edge:Show()
            end
        end
        return
    end
    local radius=layout.radius
    if db.backdrop=="soft" then
        local size=(radius+I/2+26)*2
        dial.disc:SetTexture(BACKDROP);dial.disc:SetVertexColor(.02,.03,.05,.72);dial.disc:SetSize(size,size);dial.disc:Show()
    elseif db.backdrop=="dark" then
        local size=(radius+I/2+10)*2
        dial.disc:SetTexture(MASK);dial.disc:SetVertexColor(.03,.04,.06,.62);dial.disc:SetSize(size,size);dial.disc:Show()
    end
    local angles={}
    for i,slot in ipairs(self.slots) do angles[i]=slot.a end
    Q.DrawConnector(self.mainPool,{cx=0,cy=0,r=radius,full=layout.full,from=layout.facing+layout.span/2,to=layout.facing-layout.span/2,
        angles=angles,icon=I,hub=Snap(db.launcherSize,b,1)/2+4,style=db.ringLine,color=db.connectorColor,unit=PixelUnit(b)})
end

---------------------------------------------------------------------------
-- Opening, closing and motion
---------------------------------------------------------------------------
local function EaseOut(t) return 1-(1-t)^3 end
local function EaseIn(t) return t*t*t end

-- Places every visible icon for a moment of the animation.
-- k: 0 (closed) .. 1 (in its slot), per icon when staggered.
function Q:Place(action,k)
    local slot=self.slots and self.slots[action.index];if not slot then return end
    local db,b=self.db,action.button
    local style=db.animation
    local r,a,alpha=slot.r,slot.a,1
    if style=="spin" then r=r*(.35+.65*k);a=a+(1-k)*math.rad(db.spin);alpha=math.min(1,k*1.6)
    elseif style=="cascade" then r=r*(.7+.3*k);a=a+(1-k)*math.rad(db.spin);alpha=k
    elseif style=="bloom" then r=r*k;alpha=k
    elseif style=="fade" then alpha=k end
    b:ClearAllPoints()
    b:SetPoint("CENTER",self.ring,"CENTER",Snap(r*math.cos(a),b),Snap(r*math.sin(a),b))
    b:SetAlpha(alpha*(action.opacity or 1)*(b.dim or 1))
    if k>=1 then self:Align(b) end
end

function Q:PlaceAll(k)
    for _,action in ipairs(self.visible) do self:Place(action,k) end
    self.dial:SetAlpha(k)
end

function Q:IsOpen() return self.open==true end

function Q:Open(byKey)
    if not self.launcher or not self.active or self.count==0 or addon.editMode then return false end
    local combat=not OutsideCombat()
    if combat and not self.db.openInCombat then
        if byKey and UIErrorsFrame and UIErrorsFrame.AddMessage then pcall(UIErrorsFrame.AddMessage,UIErrorsFrame,"Quick Action Keyring opens outside combat.",1,.3,.3) end
        return false
    end
    if self.open then return true end
    self.open=true;self.byKey=byKey==true
    self:Layout()
    self.ring:Show();self.dial:Show()
    self:StyleAll()
    self:ApplyNumbers()
    if self.db.closeEscape then self.escapeProxy:Show() end
    if self.db.closeOutside and self.events and not self.events:IsEventRegistered("GLOBAL_MOUSE_DOWN") then
        pcall(self.events.RegisterEvent,self.events,"GLOBAL_MOUSE_DOWN")
    end
    local style=self.db.animation
    if style=="off" then self.anim=nil;self:PlaceAll(1)
    else
        self.anim={dir=1,elapsed=0}
        self:PlaceAll(0)
        self.ring:SetScript("OnUpdate",function(_,dt) self:Step(dt) end)
    end
    if self.launcher.hovered then self.launcher.ShowTooltip() end
    return true
end

-- instant: combat, Edit Mode, Escape and module changes close without motion.
function Q:Close(instant)
    if not self.ring then return end
    if not self.open then
        if instant and self.anim then self:Finish() end
        return
    end
    self.open=false;self.byKey=false
    self:CloseSub(true)
    self:ClearNumberKeys()
    self.escapeProxy:Hide()
    if self.events and self.events:IsEventRegistered("GLOBAL_MOUSE_DOWN") then self.events:UnregisterEvent("GLOBAL_MOUSE_DOWN") end
    for _,action in ipairs(self.visible) do self:SetNumber(action.button,nil) end
    self:StyleAll()
    local style=self.db.animation
    if instant or style=="off" or style=="fade" then self:Finish()
    else
        self.anim={dir=-1,elapsed=0}
        self.ring:SetScript("OnUpdate",function(_,dt) self:Step(dt) end)
    end
    if self.launcher.hovered then self.launcher.ShowTooltip() end
end

function Q:Finish()
    self.anim=nil
    self.ring:SetScript("OnUpdate",nil)
    self.ring:Hide();self.dial:Hide()
    for _,action in pairs(self.actions) do
        action.button:SetAlpha((action.opacity or 1)*(action.button.dim or 1))
    end
    -- A ring closed while showing a replace-style sub-ring reopens on the main ring.
    if self.replaced then self.replaced=nil;self:Sync();self:StyleAll() end
    if self.slots then self:PlaceAll(1) end
end

-- Plays the open motion again for what the ring now shows (sub-ring in or out).
function Q:Restart()
    if not self.open then return end
    self:StyleAll()
    self:ApplyNumbers()
    if self.db.animation=="off" then self.anim=nil;self:PlaceAll(1);return end
    self.anim={dir=1,elapsed=0}
    self:PlaceAll(0)
    self.ring:SetScript("OnUpdate",function(_,dt) self:Step(dt) end)
end

function Q:Step(dt)
    local anim=self.anim
    if not anim then self.ring:SetScript("OnUpdate",nil);return end
    anim.elapsed=anim.elapsed+(Number(dt) and dt or 0)
    local db=self.db
    local duration=db.duration/1000
    if anim.dir>0 then
        local stagger=db.animation=="fade" and 0 or db.stagger/1000
        local done=true
        for i,action in ipairs(self.visible) do
            local t=math.max(0,math.min(1,(anim.elapsed-(i-1)*stagger)/duration))
            if t<1 then done=false end
            self:Place(action,db.animation=="fade" and t or EaseOut(t))
        end
        self.dial:SetAlpha(EaseOut(math.min(1,anim.elapsed/duration)))
        if done then self.anim=nil;self.ring:SetScript("OnUpdate",nil);self:PlaceAll(1) end
    else
        local closing=math.max(.06,duration*.65)
        local t=math.min(1,anim.elapsed/closing)
        local k=1-EaseIn(t)
        for _,action in ipairs(self.visible) do self:Place(action,k) end
        self.dial:SetAlpha(k)
        if t>=1 then self:Finish() end
    end
end

function Q:CloseRing(instant) self:Close(instant) end
function Q:ToggleRing(byKey)
    if not self.ring then return false end
    if self.open then self:Close();return true end
    return self:Open(byKey)
end

---------------------------------------------------------------------------
-- Keybind
---------------------------------------------------------------------------
-- Bindings.xml groups the addon's bindings under header="PTGTOOLS".
BINDING_HEADER_PTGTOOLS="Play The Game Tools"
BINDING_NAME_PTGTOOLS_QUICK_ACTIONS="Open Quick Action Keyring"
Q.binder=addon.KeyBindingCapture.New({action=Q.BINDING,name="Quick Action Keyring",cleared="Quick Action Keyring keybinding cleared.",
    isActive=function() return Q.active end,page=function() return Q.page end})

-- Bindings.xml runs this on key down and, with runOnUp, on key up.
function Q:OnBinding(keystate)
    if not self.active or not self.db or addon.editMode then return end
    local down=keystate~="up"
    if self.db.keyMode=="hold" then
        if down then self:Open(true) elseif self.open and self.byKey then self:Close() end
    elseif down then
        self:ToggleRing(true)
    end
end
function PlayTheGameToolsQuickActionsBinding(keystate) return Q:OnBinding(keystate) end

-- Keybind-opened ring: 1-9 click the matching icon. Override bindings are
-- not allowed in combat, so they are set and cleared outside combat only
-- (combat start clears them).
function Q:ApplyNumbers()
    self:ClearNumberKeys()
    if not self.open or not self.byKey or not self.db.numberKeys or not OutsideCombat() then return end
    if type(SetOverrideBindingClick)~="function" then return end
    -- A fanned-out sub-ring opened from the keyboard takes 1-9 for its slots.
    local list=(self.sub and self.sub.byKey) and self.sub.entries or self.visible
    for _,entry in ipairs(self.visible) do self:SetNumber(entry.button,nil) end
    for i,action in ipairs(list) do
        if i>9 then break end
        local name=action.button:GetName()
        if name and pcall(SetOverrideBindingClick,self.keyOwner,true,tostring(i),name,"LeftButton") then
            self.numberKeys=true
            self:SetNumber(action.button,i)
        end
    end
end
function Q:ClearNumberKeys()
    if self.numberKeys and type(ClearOverrideBindings)=="function" and self.keyOwner then
        if OutsideCombat() or not InCombatLockdown() then pcall(ClearOverrideBindings,self.keyOwner) end
    end
    self.numberKeys=nil
end

---------------------------------------------------------------------------
-- Position helpers used by owners
---------------------------------------------------------------------------
-- Page header: Preview Keyring opens or closes the ring.
function Q:OpenWindow()
    if self.open then self:Close();return true end
    return self:Open(false)
end
function Q:Center()
    if self.launcher then return self.launcher:GetCenter() end
end
function Q:EditPosition()
    if not OutsideCombat() or not self.element or self.count==0 then return false end
    addon:SetEditMode(true)
    return addon.PositionManager:SelectElement(ELEMENT)
end
function Q:ResetPosition()
    if not OutsideCombat() or not self.element then return false end
    return addon.PositionManager:ResetPosition(ELEMENT)
end

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------
function Q:SetOption(key,value)
    if not self.db then return false end
    if Listed(Q.BOOLEANS,key) then
        if type(value)~="boolean" then return false end
    elseif Q.CHOICES[key] then
        if not Choice(key,value) then return false end
    elseif Q.RANGES[key] then
        if not InRange(key,value) then return false end
    else return false end
    if self.db[key]==value then return true end
    self.db[key]=value
    if key=="closeEscape" or key=="closeOutside" or key=="numberKeys" or key=="keyMode" or key=="subRingStyle" then
        if self.open then self:Close(true) end
    end
    self:Refresh()
    return true
end

-- Applies a Style preset's look keys at once.
function Q:ApplyPreset(id)
    if not self.db then return false end
    for _,preset in ipairs(Q.PRESETS) do
        if preset.id==id then
            for key,value in pairs(preset.look) do self.db[key]=value end
            self:Refresh()
            return true
        end
    end
    return false
end
-- The preset the current look matches, or nil (Custom).
function Q:CurrentPreset()
    if not self.db then return nil end
    for _,preset in ipairs(Q.PRESETS) do
        local same=true
        for key,value in pairs(preset.look) do if self.db[key]~=value then same=false;break end end
        if same then return preset.id end
    end
end
