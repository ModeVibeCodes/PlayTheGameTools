local _,addon=...
if not addon.Edition or addon.Edition.name~="Forever" then return end
-- Threat Meter presentation: builds a meter frame and draws threat rows into
-- it from the appearance settings. The live meter (Driver.lua), the settings
-- preview and Layout all draw through Create, Layout and Render. Plain frames
-- only, so drawing is safe in combat.
--
-- Same graphite surfaces and hairlines as the settings window by default. The
-- accent marks one state only, your own row, with a stripe in its own gutter
-- left of the bar so it sits on the panel, never on a class color. Close to
-- pulling, the stripe turns red and a red frame surrounds your bar.
local V={}
addon.ThreatMeterDisplay=V
local GUTTER_GAP=2
local SCOPE="threatMeter"

local function Paint(texture,color,alpha) texture:SetColorTexture(color[1],color[2],color[3],alpha or color[4] or 1) end
local function Surface(texture,key,color,alpha)
    if texture:SetTexture(addon.Media:DisplayTexture(key,SCOPE))==false then texture:SetTexture(addon.Media.defaultStatusBar) end
    texture:SetVertexColor(color[1],color[2],color[3],alpha or color[4] or 1)
end

-- Four 1px edges; the vertical ones stop short so corners never double up.
local function Outline(frame)
    local edges={}
    for _,p in ipairs({{"TOPLEFT",0,0,"TOPRIGHT",0,0,true},{"BOTTOMLEFT",0,0,"BOTTOMRIGHT",0,0,true},
        {"TOPLEFT",0,-1,"BOTTOMLEFT",0,1},{"TOPRIGHT",0,-1,"BOTTOMRIGHT",0,1}}) do
        local edge=frame:CreateTexture(nil,"BORDER")
        edge:SetPoint(p[1],p[2],p[3]);edge:SetPoint(p[4],p[5],p[6])
        if p[7] then edge:SetHeight(1) else edge:SetWidth(1) end
        edges[#edges+1]=edge
    end
    return {edges=edges,SetColor=function(o,color) for _,e in ipairs(o.edges) do Paint(e,color) end end}
end

-- The colors a meter is painted with: the interface theme, or the custom set.
function V.Palette(a)
    if a.palette=="custom" then
        local t=a.textColor
        return {panel=a.backgroundColor,header=a.headerColor,line=a.borderColor,lineAlpha=0.6,lineStrong=a.borderColor,
            field=a.trackColor,text=t,muted={t[1],t[2],t[3],0.7},primary=a.accentColor}
    end
    local T=addon.InterfaceTheme
    return {panel=T.panel,header=T.surface,line=T.line,lineStrong=T.lineStrong,field=T.field,text=T.text,muted=T.muted,primary=T.primary}
end

local function NewText(parent,justify)
    local text=parent:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    text:SetJustifyH(justify or "LEFT");text:SetWordWrap(false)
    return text
end

-- A text in the chosen font. The interface font follows the theme (and the
-- settings window's font redraws) unless an outline is chosen.
-- Shared with the Warning Text and Threat Rank displays (WarningText.lua).
function V.Font(text,font,outline,shadow,size,shadowAlpha)
    local flags=addon.Media:OutlineFlags(outline) or ""
    if font=="interface" and flags=="" then
        addon.Media:BindInterfaceFont(text,GameFontHighlight,size,SCOPE)
    else
        addon.Media:UnbindInterfaceFont(text)
        local path=font=="interface" and addon.Media:GetInterfaceFont(nil,SCOPE) or addon.Media:ResolveFontKey(font)
        if not text:SetFont(path,size,flags) then text:SetFont(GameFontHighlight:GetFont(),size,flags) end
    end
    if not shadow then text:SetShadowOffset(0,0)
    else text:SetShadowColor(0,0,0,shadowAlpha or 1);text:SetShadowOffset(1,-1) end
end
local function Font(text,a,size,barText) V.Font(text,a.font,a.outline,a.shadow,size,barText and 0.9 or 1) end

function V.Create(parent,name)
    local f=CreateFrame("Frame",name,parent)
    f:SetSize(220,41)
    f.background=f:CreateTexture(nil,"BACKGROUND");f.background:SetAllPoints()
    f.border=addon.ConfigWidgets.Outline(f,addon.InterfaceTheme.lineStrong,nil,nil,nil,SCOPE)
    f.header=f:CreateTexture(nil,"BORDER")
    f.rule=f:CreateTexture(nil,"BORDER")
    f.title=NewText(f)
    f.empty=NewText(f)
    f.rows={}
    return f
end

local function Row(f)
    local bar=CreateFrame("StatusBar",nil,f)
    bar:SetMinMaxValues(0,100)
    bar.track=bar:CreateTexture(nil,"BACKGROUND");bar.track:SetAllPoints()
    -- Gutter stripe, one gap left of the bar.
    bar.edge=bar:CreateTexture(nil,"OVERLAY")
    bar.edge:SetPoint("TOPRIGHT",bar,"TOPLEFT",-GUTTER_GAP,0);bar.edge:SetPoint("BOTTOMRIGHT",bar,"BOTTOMLEFT",-GUTTER_GAP,0)
    -- 1px warning frame just outside the bar, over the panel and row gaps.
    bar.warnFrame=CreateFrame("Frame",nil,bar)
    bar.warnFrame:SetPoint("TOPLEFT",-1,1);bar.warnFrame:SetPoint("BOTTOMRIGHT",1,-1)
    bar.warnOutline=Outline(bar.warnFrame)
    bar.warnFrame:Hide()
    bar.nameText=NewText(bar)
    bar.percentText=NewText(bar,"RIGHT")
    bar:Hide()
    return bar
end

-- Geometry from the settings: the gutter left of the bars and the header.
function V.Geometry(a)
    local gutter=a.showStripe and (a.stripeWidth+GUTTER_GAP) or 0
    local top=a.showHeader and (a.headerHeight+1) or 0
    return {gutter=gutter,top=top,barLeft=a.padding+gutter,barWidth=math.max(20,a.width-a.padding*2-gutter)}
end

-- Size, fonts, colors and textures. sizeOf(base) scales a font size (the
-- Layout Style card's Text size); background=false hides panel, header and
-- outline (the bars stay).
function V.Layout(f,a,sizeOf,background)
    sizeOf=sizeOf or function(size) return size end
    local P,g=V.Palette(a),V.Geometry(a)
    f.appearance,f.geometry,f.palette=a,g,P
    f:SetWidth(a.width)
    Surface(f.background,a.backgroundTexture,P.panel,a.backgroundOpacity)
    Surface(f.header,a.backgroundTexture,P.header,1)
    f.header:ClearAllPoints();f.header:SetPoint("TOPLEFT",1,-1);f.header:SetPoint("TOPRIGHT",-1,-1);f.header:SetHeight(a.headerHeight)
    f.rule:ClearAllPoints();f.rule:SetPoint("TOPLEFT",1,-1-a.headerHeight);f.rule:SetPoint("TOPRIGHT",-1,-1-a.headerHeight);f.rule:SetHeight(1)
    Paint(f.rule,P.line,P.lineAlpha)
    -- Border: the theme outline, none, or a shared-media edge.
    local media=type(a.borderStyle)=="string" and a.borderStyle:match("^media:") and a.borderStyle
    f.border:SetColor(P.lineStrong)
    f.border:SetShown(background and a.borderStyle~="none" and not media)
    if media then
        if not f.mediaBorder then f.mediaBorder={};addon.Border.Create(f.mediaBorder,f) end
        addon.Border.Apply(f.mediaBorder,{borderStyle=media,borderColor=P.lineStrong,borderOpacity=1,inset=true})
    end
    if f.mediaBorder then
        if media and background then addon.Border.Render(f.mediaBorder)
        else f.mediaBorder.iconBorder:Hide();if f.mediaBorder.borderFrame then f.mediaBorder.borderFrame:Hide() end end
    end
    f.background:SetShown(background)
    f.header:SetShown(background and a.showHeader);f.rule:SetShown(background and a.showHeader)
    Font(f.title,a,sizeOf(a.titleSize))
    f.title:SetTextColor(P.text[1],P.text[2],P.text[3],1)
    f.title:ClearAllPoints();f.title:SetPoint("TOPLEFT",a.padding+5,-1);f.title:SetSize(math.max(20,a.width-a.padding*2-10),a.headerHeight)
    f.title:SetShown(a.showHeader)
    Font(f.empty,a,sizeOf(a.nameSize))
    f.empty:SetTextColor(P.muted[1],P.muted[2],P.muted[3],P.muted[4] or 1)
    f.empty:ClearAllPoints();f.empty:SetPoint("TOPLEFT",a.padding+5,-(g.top+a.padding));f.empty:SetSize(math.max(20,a.width-a.padding*2-10),a.barHeight)
    f.sizeOf=sizeOf
    -- One row per Max Rows, made once; a lower Max Rows leaves the rest hidden.
    for i=#f.rows+1,a.maxRows do f.rows[i]=Row(f) end
    for _,bar in ipairs(f.rows) do V.LayoutRow(f,bar) end
end

function V.LayoutRow(f,bar)
    local a,g,P=f.appearance,f.geometry,f.palette
    bar:SetSize(g.barWidth,a.barHeight)
    bar:SetStatusBarTexture(addon.Media:DisplayTexture(a.barTexture,SCOPE))
    if bar.SetReverseFill then bar:SetReverseFill(a.fillDirection=="right") end
    Surface(bar.track,a.barTexture,P.field,1)
    bar.edge:SetWidth(a.stripeWidth)
    bar.warnOutline:SetColor(a.warnColor)
    local valueWidth=a.valueFormat=="both" and 90 or a.valueFormat=="none" and 0 or 44
    Font(bar.nameText,a,f.sizeOf(a.nameSize),true)
    Font(bar.percentText,a,f.sizeOf(a.valueSize),true)
    bar.nameText:ClearAllPoints();bar.nameText:SetPoint("LEFT",7,0);bar.nameText:SetWidth(math.max(10,g.barWidth-12-valueWidth))
    bar.percentText:ClearAllPoints();bar.percentText:SetPoint("RIGHT",-6,0);bar.percentText:SetWidth(math.max(1,valueWidth))
    bar.percentText:SetShown(a.valueFormat~="none")
end

-- Green, then yellow, then red as threat nears the tank's.
local LOW,MID,HIGH={0.32,0.78,0.34},{0.95,0.8,0.25},{0.92,0.27,0.22}
local function Blend(x,y,t) return {x[1]+(y[1]-x[1])*t,x[2]+(y[2]-x[2])*t,x[3]+(y[3]-x[3])*t} end
function V.ThreatColor(fill)
    fill=math.max(0,math.min(100,fill or 0))
    if fill<=60 then return Blend(LOW,MID,fill/60) end
    return Blend(MID,HIGH,(fill-60)/40)
end

-- Threat amount as shown: the client scales threat by 100.
function V.Amount(raw)
    local value=raw/100
    if value>=1000000 then return string.format("%.1fm",value/1000000) end
    if value>=1000 then return string.format("%.1fk",value/1000) end
    return tostring(math.floor(value+0.5))
end

function V.ValueText(e,a,label)
    if a.valueFormat=="none" then return "" end
    if a.valueFormat=="threat" then return e.raw and V.Amount(e.raw) or label end
    if a.valueFormat=="both" and e.raw and e.percent then return V.Amount(e.raw).."  "..label end
    return label
end

local function Holding(e) return e.aggro or e.tanking or (e.status or 0)>=2 end
V.Holding=Holding

-- Fill and label for one row; without a percentage, the threat status.
function V.Fill(e)
    if e.percent then return e.percent,string.format("%d%%",math.floor(e.percent+0.5)) end
    if Holding(e) then return 100,"Aggro" end
    if e.status==1 then return 90,"High" end
    if e.hidden then return 0,"Hidden" end
    return 25,"Low"
end

-- Your row warns when it is close to pulling without holding aggro.
function V.Warns(e,a)
    if not e.player or Holding(e) then return false end
    local fill=V.Fill(e)
    return fill>=a.warnThreshold
end

-- Which entries fit: the first maxRows, with your row kept when it is lower.
function V.Visible(entries,a)
    local shown={}
    for i=1,math.min(#entries,a.maxRows) do shown[i]=entries[i] end
    if a.alwaysShowSelf and #entries>a.maxRows then
        local mine=false
        for _,e in ipairs(shown) do if e.player then mine=true end end
        if not mine then
            for i=a.maxRows+1,#entries do if entries[i].player then shown[#shown]=entries[i];break end end
        end
    end
    return shown
end

-- Draws the rows. data = {title=, message=, entries=}; returns the rows shown.
function V.Render(f,data)
    local a,g,P=f.appearance,f.geometry,f.palette
    f.title:SetText(data.title or "Threat")
    f.empty:SetText(data.message or "");f.empty:SetShown(data.message~=nil)
    local entries=V.Visible(data.entries or {},a)
    local shown=#entries
    local slots=a.fixedHeight and a.maxRows or shown
    for i,bar in ipairs(f.rows) do
        local e=entries[i]
        if e then
            local slot=a.order=="bottom" and (slots-i) or (i-1)
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT",g.barLeft,-(g.top+a.padding+slot*(a.barHeight+a.barSpacing)))
            local fill,label=V.Fill(e)
            bar:SetValue(fill)
            local color=e.pet and a.petColor or e.color
            if a.barColorMode=="single" then color=e.pet and a.petColor or a.barColor
            elseif a.barColorMode=="threat" then color=V.ThreatColor(fill) end
            bar:SetStatusBarColor(color[1],color[2],color[3],e.player and a.selfAlpha or a.barAlpha)
            bar.nameText:SetText(a.showRank and (i..". "..e.name) or e.name)
            local nameColor=a.nameColorMode=="class" and (e.pet and a.petColor or e.color) or P.text
            bar.nameText:SetTextColor(nameColor[1],nameColor[2],nameColor[3],1)
            bar.percentText:SetTextColor(P.text[1],P.text[2],P.text[3],1)
            bar.percentText:SetText(V.ValueText(e,a,label))
            bar.warn=V.Warns(e,a)
            if e.player then Paint(bar.edge,bar.warn and a.warnStripe and a.warnColor or P.primary) end
            bar.edge:SetShown(e.player==true and a.showStripe)
            bar.warnFrame:SetShown(bar.warn and a.warnFrame)
            bar:Show()
        else
            bar.warn=false
            bar:Hide()
        end
    end
    local body=slots>0 and slots*a.barHeight+(slots-1)*a.barSpacing or a.barHeight
    f:SetHeight(g.top+a.padding*2+body)
    return shown
end
