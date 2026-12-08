local addon = select(2, ...).addon
if not addon.Edition or addon.Edition.name~="Forever" then return end
local M,W,T=addon.ThreatMeter,addon.ConfigWidgets,addon.InterfaceTheme
local Data=addon.ThreatMeterData

-- The settings preview: the meter drawn from sample rows with the page's
-- appearance (Layout's Style card is not applied here), shrunk to fit.
local PREVIEW_MAX_WIDTH,PREVIEW_MAX_HEIGHT=440,280
function M:CreateConfigPreview(parent)
    local V=addon.ThreatMeterDisplay
    local view={frame=CreateFrame("Frame",nil,parent)}
    view.frame:SetAllPoints(parent);view.frame:EnableMouse(false)
    local meter=V.Create(view.frame)
    meter:SetPoint("CENTER");meter:EnableMouse(false)
    view.meter=meter
    function view:Refresh()
        local a=M.db.appearance
        V.Layout(meter,a,nil,true)
        local entries,title,message=M:SampleData(addon.PreviewStates:Sample(M.id))
        V.Render(meter,{title=title,message=message,entries=entries})
        local width,height=meter:GetWidth(),meter:GetHeight()
        local fit=math.min(1,math.max(1,parent:GetWidth())/width,math.max(1,parent:GetHeight())/height,
            PREVIEW_MAX_WIDTH/width,PREVIEW_MAX_HEIGHT/height)
        meter:SetScale(fit)
    end
    view.RenderSimulation=view.Refresh
    return view
end
-- The viewport fits the sample meter, up to the preview's maximum.
function M:GetPreviewSize(view)
    local meter=view.meter
    local scale=math.min(1,PREVIEW_MAX_WIDTH/meter:GetWidth(),PREVIEW_MAX_HEIGHT/meter:GetHeight())
    return math.ceil(meter:GetWidth()*scale)+8,math.ceil(meter:GetHeight()*scale)+8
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

    -- General ---------------------------------------------------------------------
    page.activeTab="general"
    page:Section("Visibility")
    local cells=page:ToggleGrid({
        {label="Show Pets",get=function() return self.db.showPets end,set=function(v) self:SetOption("showPets",v) end},
        {label="Hide Out of Combat",get=function() return self.db.hideOutOfCombat end,set=function(v) self:SetOption("hideOutOfCombat",v) end},
        {label="Hide When Solo",get=function() return self.db.hideSolo end,set=function(v) self:SetOption("hideSolo",v) end},
        {label="Hide Without Threat",get=function() return self.db.hideNoTarget end,set=function(v) self:SetOption("hideNoTarget",v) end},
    },{maxColumns=2,minimumCellWidth=220})
    page.threatControls={showPets=cells[1],hideOutOfCombat=cells[2],hideSolo=cells[3],hideNoTarget=cells[4]}
    -- Only shown when it matters: the client provides no threat data at all.
    local status=W.Label(page:Row("Availability",40),"Unavailable: this client does not provide threat data.",nil,0,-4,440,T.muted)
    status:SetWordWrap(true)
    status:GetParent().row.visibleWhen=function() return not self:Available() end
    page.threatStatus=status
    page:Section("Rows")
    Slider("Max Rows","maxRows",nil,{"bars shown","limit","count"})
    Select("Bar Order","order",{"sort","highest","grow","bottom"})
    R:Toggles({Toggle("Always Show My Row","alwaysShowSelf"),Toggle("Keep Space for Max Rows","fixedHeight")})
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

    -- Bars ------------------------------------------------------------------------
    page.activeTab="bars"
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

    -- Text ------------------------------------------------------------------------
    page.activeTab="text"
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

    -- Frame -----------------------------------------------------------------------
    page.activeTab="frame"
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
    page:Section("Reset")
    R:Button("Reset Appearance","Reset Appearance",function() self:ResetAppearance() end,{"defaults","restore"})

    -- Warning ---------------------------------------------------------------------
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
    R:Toggles({Toggle("Flash the Screen Edges","warnFlash")})
    Color("Flash Color","flashColor","Flash")
    R:Visible(function() return A().warnFlash end)
    Slider("Flash Strength","flashOpacity","%",{"flash opacity","intensity"},100)
    R:Visible(function() return A().warnFlash end)
    R:Button("Test Flash","Flash Now",function() self:Flash() end,{"preview flash"})
    R:Visible(function() return A().warnFlash end)
    page:Section("Repeat")
    Slider("Warning Cooldown","warnCooldown","s",{"repeat","spam","interval"})
    local note=W.Label(page:Row("",24),"Sound and flash fire once each time you cross the threshold, at most once per cooldown.",nil,0,-4,440,T.muted)
    note:GetParent().rowLabel:Hide();note:SetWordWrap(true)
    table.remove(page.searchEntries)

    W.PageTabs(page,{{"general","General"},{"bars","Bars"},{"text","Text"},{"frame","Frame"},{"warning","Warning"}},
        function(id) self.configTab=id end)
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
