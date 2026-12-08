local addon = select(2, ...).addon
if not addon.Edition or addon.Edition.name~="Forever" then return end
local M,W,T=addon.ThreatMeter,addon.ConfigWidgets,addon.InterfaceTheme
local Data=addon.ThreatMeterData

-- The settings preview, drawn from sample rows with the page's appearance
-- (Layout's Style card is not applied here) and shrunk to fit. On the Warning
-- Text tab it shows the Warning Text and Threat Rank (a display that is turned
-- off shows too); elsewhere the meter, at most three bars, or the turned-on
-- texts when the meter is off.
local PREVIEW_MAX_WIDTH,PREVIEW_MAX_HEIGHT=300,100
local PREVIEW_ROWS=3
-- Shown, with every parent shown (the page or pop-out is open).
local function Visible(frame)
    while frame do
        if not frame:IsShown() then return false end
        frame=frame:GetParent()
    end
    return true
end
local TEXT_GAP=6
function M:PreviewShowsTexts()
    return self.page~=nil and self.page.selectedTab=="warningText"
end
function M:CreateConfigPreview(parent)
    local V,TX=addon.ThreatMeterDisplay,addon.ThreatMeterText
    local view={frame=CreateFrame("Frame",nil,parent)}
    view.frame:SetAllPoints(parent);view.frame:EnableMouse(false)
    local stack=CreateFrame("Frame",nil,view.frame)
    stack:SetPoint("CENTER");stack:EnableMouse(false)
    local meter=V.Create(stack)
    meter:EnableMouse(false)
    view.stack,view.meter,view.texts=stack,meter,{}
    for _,kind in ipairs(TX.KINDS) do view.texts[kind]=TX.Create(stack) end
    view.none=W.Label(view.frame,"Every display is turned off (General tab).",nil,0,0,300,T.muted)
    view.none:ClearAllPoints();view.none:SetPoint("CENTER")
    function view:Refresh()
        local a=M.db.appearance
        local entries,title,message=M:SampleData(addon.PreviewStates:Sample(M.id))
        local textTab=M:PreviewShowsTexts()
        local width,height=0,0
        local function Place(frame)
            frame:ClearAllPoints();frame:SetPoint("TOP",stack,"TOP",0,-height)
            height=height+frame:GetHeight()+TEXT_GAP
            width=math.max(width,frame:GetWidth())
        end
        local showMeter=a.showMeter and not textTab
        if showMeter then
            -- At most three bars, so the preview leaves room for the settings below.
            local shown=setmetatable({maxRows=math.min(PREVIEW_ROWS,a.maxRows)},{__index=a})
            V.Layout(meter,shown,nil,true)
            V.Render(meter,{title=title,message=message,entries=entries})
            meter:Show();Place(meter)
        else meter:Hide() end
        local anyText=false
        for _,kind in ipairs(TX.KINDS) do
            local f=self.texts[kind]
            local on=a[TX.SHOW[kind]]
            local text,color,pulse
            if textTab or (on and not showMeter) then
                TX.Layout(f,a,kind)
                text,color,pulse=TX.Content(kind,entries,a,true)
            end
            if TX.Render(f,text,color,pulse,a.textOpacity) then Place(f);anyText=true end
        end
        height=math.max(1,height-TEXT_GAP);width=math.max(1,width)
        stack:SetSize(width,height)
        self.none:SetShown(not showMeter and not anyText)
        -- The same fit as GetPreviewSize, which sizes the viewport. The viewport's
        -- own size is never used: while the page is being opened the preview
        -- area has no width yet, the viewport is clamped to its 80px minimum and
        -- a fit to it shrank the sample to a sliver until something redrew it.
        stack:SetScale(math.min(1,PREVIEW_MAX_WIDTH/width,PREVIEW_MAX_HEIGHT/height))
        self.measured=true
    end
    -- Opening the page (or the pop-out) shows the preview before the window has
    -- laid out. Draw now, then once more on the next frame with the viewport
    -- sized from the laid-out page: the same redraw a tab click does.
    view.frame:SetScript("OnShow",function()
        view:Refresh()
        C_Timer.After(0,function()
            if not Visible(view.frame) then return end
            view:Refresh()
            local page=M.page
            if page and page.configPreview==view and page.UpdatePreviewLayout then page:UpdatePreviewLayout() end
        end)
    end)
    view.RenderSimulation=view.Refresh
    return view
end
-- The viewport fits the sample, up to the preview's maximum.
function M:GetPreviewSize(view)
    -- Measure from a drawn sample, even when asked before the first draw.
    if not view.measured then view:Refresh() end
    local stack=view.stack
    local width,height=math.max(240,stack:GetWidth()),math.max(40,stack:GetHeight())
    local scale=math.min(1,PREVIEW_MAX_WIDTH/width,PREVIEW_MAX_HEIGHT/height)
    return math.ceil(width*scale)+8,math.ceil(height*scale)+8
end

-- Placement lives in Edit Mode; this page holds what the meter shows and how.
function M:CreateConfigPage(parent)
    local page=W.Page(parent,480)
    self.page=page
    W.Preview(page,self)
    page.sectionGap=18
    local function Can() return not (InCombatLockdown() or UnitAffectingCombat("player")) end
    local R=W.StyleRows(page,Can)
    local function A() return self.db.appearance end
    local function Get(key) return function() return A()[key] end end
    local function Set(key) return function(value) self:SetAppearance(key,value) end end
    local function Slider(label,key,unit,keywords,scale)
        local r=Data.RANGES[key]
        scale=scale or 1
        return R:Slider(label,r[1]*scale,r[2]*scale,math.max(1,r[3]*scale),Get(key),Set(key),unit,keywords,scale)
    end
    local function Select(label,key,keywords,width) return R:Select(label,Data.LISTS[key],Get(key),Set(key),keywords,width) end
    local function Toggle(label,key) return {label=label,get=Get(key),set=Set(key)} end
    local function Color(label,key,swatch) return R:Colors(label,{{label=swatch,get=Get(key),set=Set(key)}}) end
    local function Custom() return A().palette=="custom" end

    local function Windows() return A().flashMode=="windows" end

    -- General: which displays show, when, and Reset -------------------------------
    page.activeTab="general"
    page:Section("Displays")
    R:Toggles({Toggle("Show Threat Meter","showMeter"),Toggle("Show Warning Text","showText"),
        Toggle("Show Threat Rank","showThreatRank"),Toggle("Flash the Screen","warnFlash")})
    local placed=W.Label(page:Row("",24),"Each display has its own place in Layout (Edit Mode).",nil,0,-4,440,T.muted)
    placed:GetParent().rowLabel:Hide()
    table.remove(page.searchEntries)
    page:Section("Visibility")
    local cells=page:ToggleGrid({
        {label="Show Pets",get=function() return self.db.showPets end,set=function(v) self:SetOption("showPets",v) end},
        {label="Hide Out of Combat",get=function() return self.db.hideOutOfCombat end,set=function(v) self:SetOption("hideOutOfCombat",v) end},
        {label="Hide When Solo",get=function() return self.db.hideSolo end,set=function(v) self:SetOption("hideSolo",v) end},
        {label="Hide Without Threat",get=function() return self.db.hideNoTarget end,set=function(v) self:SetOption("hideNoTarget",v) end},
    },{maxColumns=2,minimumCellWidth=220})
    page.threatControls={showPets=cells[1],hideOutOfCombat=cells[2],hideSolo=cells[3],hideNoTarget=cells[4]}
    local every=W.Label(page:Row("",24),"These apply to every display and to the sound and flash.",nil,0,-4,440,T.muted)
    every:GetParent().rowLabel:Hide()
    table.remove(page.searchEntries)
    -- Only shown when it matters: the client provides no threat data at all.
    local status=W.Label(page:Row("Availability",40),"Unavailable: this client does not provide threat data.",nil,0,-4,440,T.muted)
    status:SetWordWrap(true)
    status:GetParent().row.visibleWhen=function() return not self:Available() end
    page.threatStatus=status
    page:Section("Reset")
    R:Button("Reset Appearance","Reset Appearance",function() self:ResetAppearance() end,{"defaults","restore"})

    -- Meter: rows and bars --------------------------------------------------------
    page.activeTab="meter"
    page:Section("Rows")
    Slider("Max Rows","maxRows",nil,{"bars shown","limit","count"})
    Select("Bar Order","order",{"sort","highest","grow","bottom"})
    R:Toggles({Toggle("Always Show My Row","alwaysShowSelf"),Toggle("Keep Space for Max Rows","fixedHeight")})
    page:Section("Bars")
    R:Select("Bar Texture",W.DisplayTextureChoices,Get("barTexture"),Set("barTexture"),{"statusbar","sharedmedia","texture"})
    Slider("Bar Height","barHeight","px",{"row height"})
    Slider("Bar Spacing","barSpacing","px",{"gap","row gap"})
    Select("Fill Direction","fillDirection",{"reverse","right to left"})
    page:Section("Bar Colors")
    Select("Bar Colors","barColorMode",{"class colors","threat colors","gradient"})
    Color("Bar Color","barColor","Bars")
    R:Visible(function() return A().barColorMode=="single" end)
    Color("Pet Color","petColor","Pets")
    Slider("Your Bar Opacity","selfAlpha","%",{"own bar alpha"},100)
    Slider("Other Bars Opacity","barAlpha","%",{"bar alpha","transparency"},100)
    page:Section("Your Row")
    R:Toggles({Toggle("Show Your Marker","showStripe")})
    Slider("Marker Width","stripeWidth","px",{"stripe","accent"})
    R:Visible(function() return A().showStripe end)

    -- Meter Text: the meter's own labels -------------------------------------------
    page.activeTab="meterText"
    page:Section("Font")
    R:Select("Font",function()
        local out={{id="interface",label="Interface Font"}}
        for _,choice in ipairs(W.DisplayFontChoices()) do out[#out+1]=choice end
        return out
    end,Get("font"),Set("font"),{"typeface","sharedmedia"})
    R:Select("Outline",W.OutlineChoices,Get("outline"),Set("outline"),{"text outline","monochrome","thick"})
    R:Toggles({Toggle("Text Shadow","shadow"),Toggle("Show Rank Numbers","showRank")})
    page:Section("Text Sizes")
    Slider("Title Size","titleSize","px",{"header size","font size"})
    Slider("Name Size","nameSize","px",{"font size"})
    Slider("Value Size","valueSize","px",{"percent size","font size"})
    page:Section("Text Content")
    Select("Value Shows","valueFormat",{"percent","threat value","amount","number"},280)
    Select("Name Color","nameColorMode",{"class colored names","white"})

    -- Frame: header, size, colors, background -------------------------------------
    page.activeTab="frame"
    page:Section("Header")
    R:Toggles({Toggle("Show Header","showHeader")})
    Select("Header Title","title",{"target name","title"})
    R:Visible(function() return A().showHeader end)
    Slider("Header Height","headerHeight","px",{"title height"})
    R:Visible(function() return A().showHeader end)
    page:Section("Size and Layer")
    Slider("Width","width","px",{"meter width","frame width"})
    Slider("Padding","padding","px",{"inset","margin"})
    Select("Frame Strata","strata",{"layer","level","above","below"})
    page:Section("Colors")
    Select("Colors","palette",{"theme","custom colors","palette"})
    R:Colors("Panel Colors",{{label="Panel",get=Get("backgroundColor"),set=Set("backgroundColor")},
        {label="Header",get=Get("headerColor"),set=Set("headerColor")},{label="Border",get=Get("borderColor"),set=Set("borderColor")}},
        {"background color","header color","border color"})
    R:Visible(Custom)
    R:Colors("Text and Track",{{label="Text",get=Get("textColor"),set=Set("textColor")},
        {label="Track",get=Get("trackColor"),set=Set("trackColor")},{label="Marker",get=Get("accentColor"),set=Set("accentColor")}},
        {"text color","track color","marker color","accent"})
    R:Visible(Custom)
    page:Section("Background and Border")
    Slider("Background Opacity","backgroundOpacity","%",{"background alpha","transparency"},100)
    R:Select("Background Texture",W.DisplayTextureChoices,Get("backgroundTexture"),Set("backgroundTexture"),{"texture","sharedmedia"})
    R:Select("Border Style",function() return W.DisplayBorderChoices("Theme Outline") end,Get("borderStyle"),Set("borderStyle"),{"edge","outline","sharedmedia"})

    -- Warning: threshold, sound, flash and its windows -----------------------------
    page.activeTab="warning"
    page:Section("Close to Pulling")
    Slider("Warning Threshold","warnThreshold","%",{"pull","aggro warning","threshold"})
    Color("Warning Color","warnColor","Warning")
    R:Toggles({Toggle("Red Frame Around Your Bar","warnFrame"),Toggle("Red Marker","warnStripe"),
        Toggle("Also Warn When You Pull","warnOnAggro")})
    page:Section("Sound")
    R:Toggles({Toggle("Play a Sound","warnSound")})
    R:Select("Sound",W.SoundChoices,Get("warnSoundName"),Set("warnSoundName"),{"alert sound","sharedmedia"})
    R:Visible(function() return A().warnSound end)
    R:Button("Test Sound","Play Sound",function() self:PlayWarningSound() end,{"preview sound"})
    R:Visible(function() return A().warnSound end)
    page:Section("Screen Flash")
    Select("Flash Mode","flashMode",{"threat windows","flash color","thresholds"},300)
    Color("Flash Color","flashColor","Flash")
    R:Visible(function() return not Windows() end)
    Slider("Flash Strength","flashOpacity","%",{"flash opacity","intensity"},100)
    Slider("Glow Size","flashSize","px",{"flash size","edge glow","width"})
    Slider("Flash Duration","flashDuration","ms",{"flash length","time"})
    Slider("Pulses","flashPulses",nil,{"flash count","repeat flash"})
    R:Button("Test Flash","Flash Now",function() self:Flash() end,{"preview flash"})
    R:Visible(function() return not Windows() end)
    page:Section("Threat Windows")
    local windowToggles={}
    for i=1,Data.WINDOWS do windowToggles[i]=Toggle("Window "..i,"flashWindow"..i.."On") end
    R:Toggles(windowToggles)
    R:Visible(Windows)
    for i=1,Data.WINDOWS do
        local key="flashWindow"..i
        local r=Data.RANGES[key.."From"]
        R:Window("Window "..i.." From",{minimum=r[1],maximum=r[2],step=r[3],get=Get(key.."From"),set=Set(key.."From"),unit="%",
            getColor=Get(key.."Color"),setColor=Set(key.."Color"),test=function() self:Flash(A()[key.."Color"]) end},
            {"threat window","flash threshold","window color"})
        R:Visible(function() return Windows() and A()[key.."On"] end)
    end
    Color("Aggro Color","flashAggroColor","When You Pull")
    R:Visible(function() return Windows() and A().warnOnAggro end)
    R:Toggles({Toggle("Keep Flashing in a Window","flashRepeat")})
    R:Visible(Windows)
    local windowNote=W.Label(page:Row("",36),"Each window flashes its color when your threat (percent of what pulls aggro) reaches its From; climbing into a higher window always flashes.",nil,0,-4,440,T.muted)
    windowNote:GetParent().rowLabel:Hide();windowNote:SetWordWrap(true)
    windowNote:GetParent().row.visibleWhen=Windows
    table.remove(page.searchEntries)
    page:Section("Repeat")
    Slider("Warning Cooldown","warnCooldown","s",{"repeat","spam","interval"})
    local note=W.Label(page:Row("",24),"Sound and flash fire once each time you cross the threshold, at most once per cooldown.",nil,0,-4,440,T.muted)
    note:GetParent().rowLabel:Hide();note:SetWordWrap(true)
    table.remove(page.searchEntries)

    -- Warning Text: the Warning Text and Threat Rank displays -----------------------
    page.activeTab="warningText"
    page:Section("Warning Text")
    Select("Text Shows","textShows",{"pull at","you pull at","threat left","until you pull"},300)
    R:Toggles({Toggle("Hide Text While You Have Aggro","textHideOnAggro")})
    page:Section("Threat Rank")
    Select("Rank Format","rankFormat",{"threat rank","position","place"})
    R:Toggles({Toggle("Hide Rank While You Have Aggro","rankHideOnAggro")})
    page:Section("Reactive Colors")
    Select("Text Colors","textColorMode",{"reactive","red yellow green","color"},300)
    local function Reactive() return A().textColorMode=="reactive" end
    Slider("Red From","textRedFrom","%",{"red threshold","close to pulling"})
    R:Visible(Reactive)
    Slider("Yellow Within Top","textYellowRank",nil,{"yellow rank","top ranks"})
    R:Visible(Reactive)
    Select("Below That","textBelow",{"green","hide","low threat"})
    R:Visible(Reactive)
    R:Colors("Reactive Colors",{{label="Red",get=Get("textRed"),set=Set("textRed")},
        {label="Yellow",get=Get("textYellow"),set=Set("textYellow")},{label="Green",get=Get("textGreen"),set=Set("textGreen")}},
        {"red color","yellow color","green color"})
    R:Visible(Reactive)
    Color("Text Color","textColor","Text")
    R:Visible(function() return not Reactive() end)
    page:Section("Text Style")
    R:Select("Font",function()
        local out={{id="interface",label="Interface Font"}}
        for _,choice in ipairs(W.DisplayFontChoices()) do out[#out+1]=choice end
        return out
    end,Get("textFont"),Set("textFont"),{"typeface","sharedmedia"})
    R:Select("Outline",W.OutlineChoices,Get("textOutline"),Set("textOutline"),{"text outline","monochrome","thick"})
    Slider("Text Size","textSize","px",{"warning text size","font size"})
    Slider("Rank Size","rankSize","px",{"threat rank size","font size"})
    Select("Alignment","textJustify",{"justify","left","center","right"})
    Slider("Text Opacity","textOpacity","%",{"text alpha","transparency"},100)
    R:Toggles({Toggle("Text Shadow","textShadow"),Toggle("Pulse When Red","textPulse")})

    W.PageTabs(page,{{"general","General"},{"meter","Meter"},{"meterText","Meter Text"},{"frame","Frame"},
        {"warning","Warning"},{"warningText","Warning Text"}},
        function(id) self.configTab=id end)
    -- The preview follows the tab: the texts on Warning Text, the meter elsewhere.
    local tabChanged=page.onTabChanged
    page.onTabChanged=function(id)
        tabChanged(id)
        if page.configPreview then page.configPreview:Refresh() end
        if page.UpdatePreviewLayout then page:UpdatePreviewLayout() end
    end
    -- Sample states beside Static / Animated: each shows one situation.
    local S=addon.PreviewStates
    page.previewStateButtons={}
    for _,spec in ipairs({{"warning","Close to Pulling"},{"solo","Solo"},{"noTarget","No Target"}}) do
        local button=W.Button(page.previewArea,spec[2],110,24,"choice")
        button:SetScript("OnClick",function()
            S:Set(self.id,S:Mode(self.id)==spec[1] and "default" or spec[1])
            page:Refresh()
        end)
        page.previewStateButtons[spec[1]]=button
        page:AddPreviewContext(button)
    end
    page.refreshers[#page.refreshers+1]=function()
        for id,button in pairs(page.previewStateButtons) do button:SetSelected(S:Mode(self.id)==id);button:SetEnabled(Can()) end
        page:Layout()
    end
    page:SetScript("OnHide",function() self:OnConfigClosed();addon:CloseTimerColorPicker() end)
    page:Finish()
    page:SelectTab(self.configTab or "general")
    return page
end
