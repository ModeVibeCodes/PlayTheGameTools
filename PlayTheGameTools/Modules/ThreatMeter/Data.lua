local _,addon=...
if not addon.Edition or addon.Edition.name~="Forever" then return end
-- Threat Meter appearance: every setting with its default, ranges, choices,
-- validation and the preview samples. Pure data and checks: no frames, no
-- game calls, so profile validation can run it on detached copies.
local D={}
addon.ThreatMeterData=D

local function RGB(r,g,b) return {r/255,g/255,b/255} end
-- Defaults draw the meter exactly as it looked before these settings existed.
-- With Colors set to Theme (the default) the interface theme paints the panel,
-- header, track, outline, text and marker; the custom colors below start as
-- the Modern theme's and apply once Colors is Custom.
D.APPEARANCE={
    -- Layout
    width=220,barHeight=18,barSpacing=2,padding=4,maxRows=10,order="top",alwaysShowSelf=false,fixedHeight=false,
    showHeader=true,headerHeight=22,title="target",strata="MEDIUM",
    -- Bars
    barTexture="default",barColorMode="class",barColor={0.6,0.6,0.6},petColor={0.5,0.53,0.58},
    barAlpha=0.7,selfAlpha=0.9,fillDirection="left",
    -- Text
    font="interface",titleSize=12,nameSize=11,valueSize=11,outline="none",shadow=true,
    nameColorMode="theme",valueFormat="percent",showRank=false,
    -- Frame
    palette="theme",backgroundColor=RGB(33,35,41),backgroundOpacity=0.94,headerColor=RGB(39,42,49),
    borderColor=RGB(98,103,115),textColor=RGB(226,228,232),trackColor=RGB(13,14,17),accentColor=RGB(127,219,151),
    backgroundTexture="default",borderStyle="default",showStripe=true,stripeWidth=2,
    -- Warning (red, unlike every theme accent)
    warnThreshold=90,warnColor=RGB(240,86,72),warnFrame=true,warnStripe=true,warnOnAggro=false,
    warnSound=false,warnSoundName="default",warnCooldown=5,
    warnFlash=false,flashColor=RGB(240,86,72),flashOpacity=0.5,
    -- Which displays show. Flash the Screen is warnFlash above.
    showMeter=true,showText=false,showThreatRank=false,
    -- Screen flash: a soft glow from the screen's edges.
    flashSize=140,flashDuration=800,flashPulses=1,flashMode="single",flashRepeat=false,flashAggroColor=RGB(196,92,255),
    -- Threat Windows: each window flashes its color when your threat reaches it.
    flashWindow1On=true,flashWindow1From=70,flashWindow1Color=RGB(255,209,64),
    flashWindow2On=true,flashWindow2From=85,flashWindow2Color=RGB(255,140,40),
    flashWindow3On=true,flashWindow3From=95,flashWindow3Color=RGB(240,86,72),
    flashWindow4On=false,flashWindow4From=60,flashWindow4Color=RGB(80,160,255),
    -- Warning Text and Threat Rank (each its own Layout display).
    textShows="pullAt",textHideOnAggro=true,rankFormat="of",rankHideOnAggro=false,
    -- Reactive colors: red from Red From, yellow within the top ranks, green (or hidden) otherwise.
    textColorMode="reactive",textRedFrom=90,textYellowRank=5,textBelow="green",
    textRed=RGB(240,86,72),textYellow=RGB(255,209,64),textGreen=RGB(102,204,102),textColor=RGB(255,255,255),
    textFont="interface",textOutline="outline",textShadow=true,textSize=20,rankSize=16,textJustify="CENTER",
    textOpacity=1,textPulse=true,
}
D.WINDOWS=4
-- Number settings: {minimum, maximum, step}.
D.RANGES={
    width={140,480,1},barHeight={10,40,1},barSpacing={0,10,1},padding={0,12,1},maxRows={1,25,1},headerHeight={14,40,1},
    barAlpha={0.1,1,0.01},selfAlpha={0.1,1,0.01},titleSize={6,24,1},nameSize={6,24,1},valueSize={6,24,1},
    backgroundOpacity={0,1,0.01},stripeWidth={1,6,1},warnThreshold={50,100,1},warnCooldown={1,30,1},flashOpacity={0.1,1,0.01},
    flashSize={40,400,1},flashDuration={300,3000,50},flashPulses={1,3,1},
    flashWindow1From={1,99,1},flashWindow2From={1,99,1},flashWindow3From={1,99,1},flashWindow4From={1,99,1},
    textRedFrom={50,100,1},textYellowRank={1,25,1},textSize={8,48,1},rankSize={8,48,1},textOpacity={0.1,1,0.01},
}
D.CHOICES={
    order={top=true,bottom=true},title={target=true,fixed=true},
    strata={BACKGROUND=true,LOW=true,MEDIUM=true,HIGH=true},
    barColorMode={class=true,threat=true,single=true},fillDirection={left=true,right=true},
    outline={none=true,outline=true,thick=true,monochrome=true,monoOutline=true},
    nameColorMode={theme=true,class=true},valueFormat={percent=true,threat=true,both=true,none=true},
    palette={theme=true,custom=true},
    flashMode={single=true,windows=true},
    textShows={pullAt=true,threatLeft=true,percentLeft=true,pullAtLeft=true},rankFormat={of=true,slash=true,hash=true,ordinal=true},
    textColorMode={reactive=true,single=true},textBelow={green=true,hide=true},
    textOutline={none=true,outline=true,thick=true,monochrome=true,monoOutline=true},textJustify={LEFT=true,CENTER=true,RIGHT=true},
}
D.BOOLEANS={alwaysShowSelf=true,fixedHeight=true,showHeader=true,shadow=true,showRank=true,showStripe=true,
    warnFrame=true,warnStripe=true,warnOnAggro=true,warnSound=true,warnFlash=true,
    showMeter=true,showText=true,showThreatRank=true,flashRepeat=true,
    flashWindow1On=true,flashWindow2On=true,flashWindow3On=true,flashWindow4On=true,
    textHideOnAggro=true,rankHideOnAggro=true,textShadow=true,textPulse=true}
D.COLORS={barColor=true,petColor=true,backgroundColor=true,headerColor=true,borderColor=true,textColor=true,
    trackColor=true,accentColor=true,warnColor=true,flashColor=true,flashAggroColor=true,
    flashWindow1Color=true,flashWindow2Color=true,flashWindow3Color=true,flashWindow4Color=true,
    textRed=true,textYellow=true,textGreen=true,textColor=true}

-- Labels for the settings page, in order.
D.LISTS={
    order={{id="top",label="Highest on Top"},{id="bottom",label="Highest at the Bottom"}},
    title={{id="target",label="Target's Name"},{id="fixed",label="\"Threat\""}},
    strata={{id="BACKGROUND",label="Background"},{id="LOW",label="Low"},{id="MEDIUM",label="Medium"},{id="HIGH",label="High"}},
    barColorMode={{id="class",label="Class Colors"},{id="threat",label="By Threat (Green to Red)"},{id="single",label="One Color"}},
    fillDirection={{id="left",label="From the Left"},{id="right",label="From the Right"}},
    nameColorMode={{id="theme",label="Text Color"},{id="class",label="Class Colors"}},
    valueFormat={{id="percent",label="Percent (80%)"},{id="threat",label="Threat Amount (12.3k)"},{id="both",label="Both (12.3k  80%)"},{id="none",label="None"}},
    palette={{id="theme",label="Interface Theme"},{id="custom",label="Custom Colors"}},
    flashMode={{id="single",label="One Color at the Warning Threshold"},{id="windows",label="Threat Windows"}},
    textShows={{id="pullAt",label="Pull Point (You pull at 130%)"},{id="threatLeft",label="Threat Left (12.3k until you pull)"},
        {id="percentLeft",label="Percent Left (22% until you pull)"},{id="pullAtLeft",label="Pull Point and Threat Left"}},
    rankFormat={{id="of",label="Rank 2 of 5"},{id="slash",label="2 / 5"},{id="hash",label="#2"},{id="ordinal",label="2nd"}},
    textColorMode={{id="reactive",label="Reactive (Red, Yellow, Green)"},{id="single",label="One Color"}},
    textBelow={{id="green",label="Show in Green"},{id="hide",label="Hide"}},
    textJustify={{id="LEFT",label="Left"},{id="CENTER",label="Center"},{id="RIGHT",label="Right"}},
}

local function Copy(value) return type(value)=="table" and {value[1],value[2],value[3]} or value end
D.Copy=Copy
local function Number(v) return type(v)=="number" and v==v and v~=math.huge and v~=-math.huge end

-- One appearance value checked and rounded; nil when it is not acceptable.
function D.Check(key,value)
    local range=D.RANGES[key]
    if range then
        if not Number(value) then return nil end
        value=math.max(range[1],math.min(range[2],value))
        if range[3]<1 then return math.floor(value*100+0.5)/100 end
        return math.floor(value+0.5)
    end
    if D.COLORS[key] then
        if type(value)~="table" then return nil end
        local rgb={}
        for i=1,3 do
            if not Number(value[i]) then return nil end
            rgb[i]=math.max(0,math.min(1,value[i]))
        end
        return rgb
    end
    if D.BOOLEANS[key] then
        if type(value)~="boolean" then return nil end
        return value
    end
    if D.CHOICES[key] then return D.CHOICES[key][value] and value or nil end
    local M=addon.Media
    if key=="font" or key=="textFont" then return (value=="interface" or M:IsFontKey(value)) and value or nil end
    if key=="barTexture" or key=="backgroundTexture" then return M:IsTextureKey(value) and value or nil end
    if key=="borderStyle" then return M:IsBorderKey(value) and value or nil end
    if key=="warnSoundName" then return M:IsSoundKey(value) and value or nil end
end

-- Pure: fills missing appearance settings and rejects bad saved values.
function D.Initialize(db)
    if db.appearance==nil then db.appearance={} end
    assert(type(db.appearance)=="table","Invalid Threat Meter appearance")
    local a=db.appearance
    for key,value in pairs(D.APPEARANCE) do
        if a[key]==nil then a[key]=Copy(value) end
        -- A saved number outside its range is refused, not clamped.
        local range=D.RANGES[key]
        assert(not range or (Number(a[key]) and a[key]>=range[1] and a[key]<=range[2]),"Invalid Threat Meter setting range: "..key)
        local checked=D.Check(key,a[key])
        assert(checked~=nil,"Invalid Threat Meter setting: "..key)
        a[key]=checked
    end
end

-- Preview and Layout samples: a group on one target. The first entry is you.
-- percent is threat relative to the tank; raw is the client's scaled threat.
D.SAMPLE_GROUP={
    {name="Thornwall",class="WARRIOR",percent=100,raw=1850000,aggro=true,status=3},
    {name="You",class=nil,percent=78,raw=1443000,player=true,status=0,rawPercent=101.4},
    {name="Brightleaf",class="DRUID",percent=71,raw=1313500,status=0},
    {name="Emberly",class="MAGE",percent=64,raw=1184000,status=0},
    {name="Wolf",owner="Hunter",percent=38,raw=703000,status=0},
}
D.TARGET_NAME="Training Dummy"
-- The sample has you at range: you pull at 130% of the tank's threat.
D.SAMPLE_PULL_AT=130
