local _,addon=...

-- Icon pieces for reminder bars: whole-pixel sizes and glows over an icon.
-- The glows are ported from ModeUI's Kit (Shared/Kit/Slot.lua and Glows.lua,
-- same author): Border Pulse (a pulsing edge on the icon), PTG Glow (a soft
-- glow reaching past the icon, drawn from four gradient strips), Pixel (lines
-- marching round the edge) and Blizzard Proc (the action bar proc loop, a
-- FlipBook the client animates). No library or other addon is needed. Pulses
-- and FlipBooks are AnimationGroups (no Lua each frame); Pixel lines move from
-- one shared ticker that runs only while a pixel glow shows, at most 30 times a
-- second. Owned frames only; nothing here is protected or combat-sensitive.
local K={}
addon.IconKit=K
local FLAT="Interface\\Buttons\\WHITE8X8"
K.FLAT=FLAT
local OUTSET=6           -- how far the PTG Glow reaches past the icon
local PIXEL_PERIOD,TICK=4,1/30
local PROC={atlas="UI-HUD-ActionBar-Proc-Loop-Flipbook",rows=6,columns=5,frames=30,duration=1,padding=1.4}

local function Plain(v) return not (issecretvalue and issecretvalue(v)) end
local function Tint(t,c,a) t:SetVertexColor(c[1],c[2],c[3],a or 1) end

-- A size in a region's units snapped to whole physical pixels (at least
-- minPixels), so a 1 px border stays one crisp pixel at any UI scale or zoom.
function K.Snap(region,size,minPixels)
    if type(size)~="number" or size<=0 then return 0 end
    if PixelUtil and type(PixelUtil.GetNearestPixelSize)=="function" and region and region.GetEffectiveScale then
        local ok,scale=pcall(region.GetEffectiveScale,region)
        if ok and Plain(scale) and type(scale)=="number" and scale>0 then
            local fine,v=pcall(PixelUtil.GetNearestPixelSize,size,scale,minPixels or 1)
            if fine and Plain(v) and type(v)=="number" and v>0 then return v end
        end
    end
    return size
end

-- Whether the client has an atlas (a missing one draws nothing).
local function HasAtlas(atlas)
    local api=C_Texture and C_Texture.GetAtlasInfo
    if type(api)~="function" then return true end
    local ok,info=pcall(api,atlas)
    return ok and Plain(info) and info~=nil
end
function K.Available(style)
    if style=="proc" then return HasAtlas(PROC.atlas) end
    return style=="border" or style=="ptg" or style=="pixel"
end

-- A glow frame over a host (an icon button). Hidden until painted.
function K.Glow(host)
    local f=CreateFrame("Frame",nil,host)
    f:SetAllPoints(host);f:EnableMouse(false)
    f.edges,f.soft={},{}
    for i=1,4 do
        local edge=f:CreateTexture(nil,"OVERLAY",nil,1);edge:SetTexture(FLAT);f.edges[i]=edge
        local soft=f:CreateTexture(nil,"OVERLAY");soft:SetTexture(FLAT);f.soft[i]=soft
    end
    if f.CreateAnimationGroup then
        local pulse=f:CreateAnimationGroup()
        local fade=pulse:CreateAnimation("Alpha")
        fade:SetFromAlpha(1);fade:SetToAlpha(0.35);fade:SetDuration(0.6)
        pulse:SetLooping("BOUNCE")
        f.pulse=pulse
    end
    f:Hide()
    return f
end

-- Pixel glow ---------------------------------------------------------------------
local ticker,glowing=nil,{}
local function Side(w,h,d)
    if d<w then return 1,d,w end
    d=d-w
    if d<h then return 2,d,h end
    d=d-h
    if d<w then return 3,d,w end
    return 4,d-w,h
end
local function Piece(t,host,side,from,to,thick)
    t:ClearAllPoints()
    if side==1 then t:SetPoint("TOPLEFT",host,"TOPLEFT",from,0);t:SetSize(math.max(0.01,to-from),thick)
    elseif side==2 then t:SetPoint("TOPRIGHT",host,"TOPRIGHT",0,-from);t:SetSize(thick,math.max(0.01,to-from))
    elseif side==3 then t:SetPoint("BOTTOMRIGHT",host,"BOTTOMRIGHT",-from,0);t:SetSize(math.max(0.01,to-from),thick)
    else t:SetPoint("BOTTOMLEFT",host,"BOTTOMLEFT",0,from);t:SetSize(thick,math.max(0.01,to-from)) end
    t:Show()
end
local function DrawPixels(f,phase)
    local host,w,h=f.pixelHost,f.glowWidth,f.glowHeight
    local count,thick=f.pixelLines,f.pixelThickness
    local perimeter=2*(w+h)
    local length=perimeter/count/2
    for i=1,count do
        local start=((phase+(i-1)/count)%1)*perimeter
        local side,along,size=Side(w,h,start)
        local main,rest=f.pixels[2*i-1],f.pixels[2*i]
        local finish=along+length
        if finish<=size then Piece(main,host,side,along,finish,thick);rest:Hide()
        else
            Piece(main,host,side,along,size,thick)
            Piece(rest,host,side%4+1,0,math.min(finish-size,side%2==1 and h or w),thick)
        end
    end
end
local function Tick(_,elapsed)
    ticker.elapsed=ticker.elapsed+elapsed
    if ticker.elapsed<TICK then return end
    ticker.elapsed=0
    local now=GetTime and GetTime() or 0
    local phase=(now/PIXEL_PERIOD)%1
    local any=false
    for f in pairs(glowing) do
        if f:IsVisible() and f.pixelLines then DrawPixels(f,phase);any=true end
    end
    if not any then ticker:Hide() end
end
local function Track(f,on)
    glowing[f]=on or nil
    if on then
        if not ticker then ticker=CreateFrame("Frame");ticker.elapsed=0;ticker:SetScript("OnUpdate",Tick) end
        ticker:Show()
    end
end

local function HideExtras(f,style)
    if f.flipbook and style~="proc" then f.flipbook:Hide();if f.flipGroup then f.flipGroup:Stop() end end
    if f.pixels and style~="pixel" then
        for _,t in ipairs(f.pixels) do t:Hide() end
        f.pixelLines=nil;Track(f,false)
    end
    if style~="ptg" then for _,t in ipairs(f.soft) do t:Hide() end end
    if style~="border" and style~="ptg" then for _,t in ipairs(f.edges) do t:Hide() end end
end

local function Flipbook(f,host,color,w,h)
    if not f.flipbook then
        local t=f:CreateTexture(nil,"OVERLAY",nil,2)
        f.flipbook=t
        -- The group lives on the texture, as in Blizzard's own templates: a
        -- FlipBook steps its target's texture coordinates.
        if t.CreateAnimationGroup then
            local g=t:CreateAnimationGroup();g:SetLooping("REPEAT")
            f.flipGroup,f.flipAnim=g,g:CreateAnimation("FlipBook")
            f:HookScript("OnShow",function(self)
                if self.flipbook:IsShown() and self.flipGroup and not self.flipGroup:IsPlaying() then self.flipGroup:Play() end
            end)
        end
    end
    local t,anim=f.flipbook,f.flipAnim
    t:SetAtlas(PROC.atlas)
    -- The art is gold; gray it so the color tints it evenly.
    if t.SetDesaturated then t:SetDesaturated(true) end
    Tint(t,color,1)
    t:ClearAllPoints();t:SetPoint("CENTER",host,"CENTER",0,0);t:SetSize(w*PROC.padding,h*PROC.padding)
    t:Show()
    if not anim then return end
    if anim.SetFlipBookRows then
        anim:SetFlipBookRows(PROC.rows);anim:SetFlipBookColumns(PROC.columns);anim:SetFlipBookFrames(PROC.frames)
        anim:SetFlipBookFrameWidth(0);anim:SetFlipBookFrameHeight(0)
    end
    anim:SetDuration(PROC.duration)
    if not f.flipGroup:IsPlaying() then f.flipGroup:Play() end
end

local function Gradient(t,orientation,color,nearMax)
    t:SetVertexColor(1,1,1,1)
    if t.SetGradient and type(CreateColor)=="function" then
        local near,far=CreateColor(color[1],color[2],color[3],0.75),CreateColor(color[1],color[2],color[3],0)
        local ok=pcall(t.SetGradient,t,orientation,nearMax and far or near,nearMax and near or far)
        if ok then return end
    end
    Tint(t,color,0.35)
end

-- Paints a glow: style "border" | "ptg" | "pixel" | "proc", color {r,g,b},
-- w/h the host's size (nothing is measured). Shows the frame.
function K.Paint(f,host,style,color,w,h)
    f:SetFrameLevel(host:GetFrameLevel()+6)
    f.glowWidth,f.glowHeight=w,h
    HideExtras(f,style)
    local px=K.Snap(host,1,1)
    if style=="border" or style=="ptg" then
        local t=2*px
        local top,bottom,left,right=f.edges[1],f.edges[2],f.edges[3],f.edges[4]
        local function Edge(e,a,x1,y1,b,x2,y2)
            e:ClearAllPoints();e:SetPoint("TOPLEFT",host,a,x1,y1);e:SetPoint("BOTTOMRIGHT",host,b,x2,y2)
            Tint(e,color,1);e:Show()
        end
        local thin=style=="ptg" and px or t
        Edge(top,"TOPLEFT",0,0,"TOPRIGHT",0,-thin);Edge(bottom,"BOTTOMLEFT",0,thin,"BOTTOMRIGHT",0,0)
        Edge(left,"TOPLEFT",0,-thin,"BOTTOMLEFT",thin,thin);Edge(right,"TOPRIGHT",-thin,-thin,"BOTTOMRIGHT",0,thin)
    end
    if style=="ptg" then
        -- Four strips fading out from the icon's edges: top, bottom, left, right.
        local top,bottom,left,right=f.soft[1],f.soft[2],f.soft[3],f.soft[4]
        top:ClearAllPoints();top:SetPoint("BOTTOMLEFT",host,"TOPLEFT",-OUTSET,0);top:SetPoint("TOPRIGHT",host,"TOPRIGHT",OUTSET,OUTSET)
        bottom:ClearAllPoints();bottom:SetPoint("TOPLEFT",host,"BOTTOMLEFT",-OUTSET,0);bottom:SetPoint("BOTTOMRIGHT",host,"BOTTOMRIGHT",OUTSET,-OUTSET)
        left:ClearAllPoints();left:SetPoint("TOPRIGHT",host,"TOPLEFT",0,0);left:SetPoint("BOTTOMLEFT",host,"BOTTOMLEFT",-OUTSET,0)
        right:ClearAllPoints();right:SetPoint("TOPLEFT",host,"TOPRIGHT",0,0);right:SetPoint("BOTTOMRIGHT",host,"BOTTOMRIGHT",OUTSET,0)
        -- VERTICAL runs bottom (min) to top (max); HORIZONTAL left (min) to right (max).
        Gradient(top,"VERTICAL",color,false);Gradient(bottom,"VERTICAL",color,true)
        Gradient(left,"HORIZONTAL",color,true);Gradient(right,"HORIZONTAL",color,false)
        for _,s in ipairs(f.soft) do if s.SetBlendMode then s:SetBlendMode("ADD") end;s:Show() end
    elseif style=="pixel" then
        local lines=8
        f.pixels=f.pixels or {}
        for i=#f.pixels+1,2*lines do local t=f:CreateTexture(nil,"OVERLAY",nil,2);t:SetTexture(FLAT);f.pixels[i]=t end
        for _,t in ipairs(f.pixels) do Tint(t,color,1) end
        f.pixelHost,f.pixelLines,f.pixelThickness=host,lines,2*px
        if not f.pixelHooked then
            f.pixelHooked=true
            f:HookScript("OnShow",function(self) if self.pixelLines then Track(self,true) end end)
            f:HookScript("OnHide",function(self) Track(self,false) end)
        end
        DrawPixels(f,((GetTime and GetTime() or 0)/PIXEL_PERIOD)%1)
    elseif style=="proc" then
        if HasAtlas(PROC.atlas) then Flipbook(f,host,color,w,h) else return K.Paint(f,host,"border",color,w,h) end
    end
    f:Show()
    if style=="pixel" then Track(f,true) end
    -- Pulse for the drawn edges; Pixel and Blizzard Proc move already.
    local pulse=style=="border" or style=="ptg"
    if f.pulse then
        if pulse and not f.pulse:IsPlaying() then f.pulse:Play()
        elseif not pulse then f.pulse:Stop();f:SetAlpha(1) end
    end
end

function K.Stop(f)
    if not f then return end
    if f.pulse then f.pulse:Stop() end
    if f.flipGroup then f.flipGroup:Stop() end
    Track(f,false)
    f:Hide()
end
