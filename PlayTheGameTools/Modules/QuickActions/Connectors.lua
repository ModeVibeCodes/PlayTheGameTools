local _,addon=...
if not addon.QuickActions then return end
local Q=addon.QuickActions
-- The connector: what visually links the icons of a keyring (Connector and
-- Connector Color on the page). Drawn from Line regions plus one small owned
-- ring texture for hanging jump rings. Pools only grow and are reused; the
-- main ring and an open sub-ring each have their own pool on the dial.
local RING_TEX="Interface\\AddOns\\PlayTheGameTools\\Media\\Textures\\QuickActions\\Ring.tga"
Q.CONNECTOR_COLORS={steel={.76,.79,.83},gunmetal={.53,.56,.6},obsidian={.29,.31,.35},mint={.5,.86,.59},gold={.84,.68,.33}}
local HOLE={.04,.04,.05}

function Q.NewConnectorPool(holder) return {holder=holder,lines={},rings={},nl=0,nr=0} end
local function Begin(pool) pool.nl,pool.nr=0,0 end
local function Finish(pool)
    for i=pool.nl+1,#pool.lines do pool.lines[i]:Hide() end
    for i=pool.nr+1,#pool.rings do pool.rings[i]:Hide() end
end
function Q.ClearConnector(pool) Begin(pool);Finish(pool) end

local function Line(pool,x1,y1,x2,y2,thick,c,a)
    local holder=pool.holder
    if not holder.CreateLine then return end
    pool.nl=pool.nl+1
    local line=pool.lines[pool.nl]
    if not line then line=holder:CreateLine(nil,"BORDER");pool.lines[pool.nl]=line end
    line:SetThickness(thick);line:SetColorTexture(c[1],c[2],c[3],a)
    line:SetStartPoint("CENTER",holder,x1,y1);line:SetEndPoint("CENTER",holder,x2,y2);line:Show()
end
local function RingTexture(pool,x,y,size,c,a)
    pool.nr=pool.nr+1
    local t=pool.rings[pool.nr]
    if not t then t=pool.holder:CreateTexture(nil,"BORDER",nil,1);t:SetTexture(RING_TEX);pool.rings[pool.nr]=t end
    t:SetSize(size,size);t:SetVertexColor(c[1],c[2],c[3],a)
    t:ClearAllPoints();t:SetPoint("CENTER",pool.holder,"CENTER",x,y);t:Show()
end
-- An arc as short straight Line segments, from angle `from` to `to`.
local function Arc(pool,cx,cy,r,from,to,thick,c,a)
    local span=math.abs(from-to)
    if span<=0 or r<=0 then return end
    local n=math.max(2,math.min(96,math.ceil(span*r/8)))
    for i=1,n do
        local a1,a2=from+(to-from)*(i-1)/n,from+(to-from)*i/n
        Line(pool,cx+r*math.cos(a1),cy+r*math.sin(a1),cx+r*math.cos(a2),cy+r*math.sin(a2),thick,c,a)
    end
end

-- o: cx, cy (centre on the holder), r (radius through the icon centres),
-- full (a whole circle) or from/to (an arc, angles in radians, clockwise from
-- `from`), angles (each icon's angle, in ring order), icon (icon size), hub
-- (launcher radius plus a gap, for spokes and hanging rings), style, color,
-- unit (UI units per physical pixel).
function Q.DrawConnector(pool,o)
    Begin(pool)
    local style,c=o.style,Q.CONNECTOR_COLORS[o.color] or Q.CONNECTOR_COLORS.steel
    local u=o.unit or 1
    local cx,cy,r,I=o.cx or 0,o.cy or 0,o.r,o.icon
    local from,to=o.from,o.to
    if o.full then from,to=math.pi/2,math.pi/2-2*math.pi end
    local function P(radius,a) return cx+radius*math.cos(a),cy+radius*math.sin(a) end
    local angles=o.angles or {}
    if not r or r<=0 or style=="none" then Finish(pool);return end
    if style=="line" or style=="ticks" then
        Arc(pool,cx,cy,r,from,to,math.max(u,1.25*u),c,.6)
        if style=="ticks" then
            for _,a in ipairs(angles) do
                local x1,y1=P(r+I/2+3,a);local x2,y2=P(r+I/2+8,a)
                Line(pool,x1,y1,x2,y2,1.5*u,c,.75)
            end
        end
    elseif style=="segments" then
        -- Short arcs only in the gaps between icons.
        local n,gap=#angles,(I/2+3)/r
        local spans={}
        for i=1,n-1 do spans[#spans+1]={angles[i],angles[i+1]} end
        if o.full and n>1 then spans[#spans+1]={angles[n],angles[1]-2*math.pi} end
        if o.full and n==1 then spans[1]={angles[1],angles[1]-2*math.pi} end
        for _,s in ipairs(spans) do
            local a1,a2=s[1]-gap,s[2]+gap
            if a1-a2>.02 then Arc(pool,cx,cy,r,a1,a2,2*u,c,1) end
        end
    elseif style=="splitring" then
        -- Two wire turns; the outer turn breaks at the top where it crosses.
        local d,gap=1.5*u,.22
        Arc(pool,cx,cy,r-d,from,to,u,c,.95)
        if o.full then
            Arc(pool,cx,cy,r+d,math.pi/2-gap/2,math.pi/2-2*math.pi+gap/2,u,c,.95)
            local x1,y1=P(r+d,math.pi/2-gap/2);local x2,y2=P(r-d,math.pi/2+gap*1.1)
            Line(pool,x1,y1,x2,y2,u,c,.95)
        else
            Arc(pool,cx,cy,r+d,from,to,u,c,.95)
        end
    elseif style=="chain" then
        -- Links alternate flat (with a dark hole) and edge-on.
        local count=math.max(2,math.floor(math.abs(from-to)*r/10))
        local dark={c[1]*.7,c[2]*.7,c[3]*.7}
        for k=0,count-1 do
            local a=from+(to-from)*(k+.5)/count
            if k%2==0 then
                local x1,y1=P(r,a+4.5/r);local x2,y2=P(r,a-4.5/r)
                Line(pool,x1,y1,x2,y2,4*u,c,1)
                x1,y1=P(r,a+2.2/r);x2,y2=P(r,a-2.2/r)
                Line(pool,x1,y1,x2,y2,1.4*u,HOLE,.9)
            else
                local x1,y1=P(r,a+3/r);local x2,y2=P(r,a-3/r)
                Line(pool,x1,y1,x2,y2,2.4*u,dark,1)
            end
        end
    elseif style=="spokes" then
        local hub=o.hub or 0
        if hub>0 then Arc(pool,cx,cy,hub,math.pi/2,math.pi/2-2*math.pi,u,c,.7) end
        for _,a in ipairs(angles) do
            local x1,y1=P(hub,a);local x2,y2=P(r-I/2-3,a)
            Line(pool,x1,y1,x2,y2,1.25*u,c,.85)
        end
    elseif style=="hangers" then
        -- An inner band with a small jump ring each icon hangs from.
        local band=math.max((o.hub or 0)+6,r-I/2-8)
        Arc(pool,cx,cy,band,from,to,1.5*u,c,1)
        for _,a in ipairs(angles) do
            local x,y=P(band,a);RingTexture(pool,x,y,9,c,1)
            local x1,y1=P(band+3.5,a);local x2,y2=P(r-I/2,a)
            Line(pool,x1,y1,x2,y2,1.25*u,c,1)
        end
    elseif style=="orbit" then
        -- A faint glow under a dotted orbit.
        Arc(pool,cx,cy,r,from,to,4*u,c,.18)
        local n=math.max(6,math.min(96,math.floor(math.abs(from-to)*r/6)))
        for k=0,n-1 do
            local a=from+(to-from)*(k+.5)/n
            local x1,y1=P(r,a+.9/r);local x2,y2=P(r,a-.9/r)
            Line(pool,x1,y1,x2,y2,1.5*u,c,.8)
        end
    end
    Finish(pool)
end
