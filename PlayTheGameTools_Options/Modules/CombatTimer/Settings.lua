local addon = select(2, ...).addon
local widgets = addon.ConfigWidgets

local function Hex(rgb)
    return string.format("#%02X%02X%02X", math.floor(rgb[1] * 255 + 0.5), math.floor(rgb[2] * 255 + 0.5), math.floor(rgb[3] * 255 + 0.5))
end

local function ParseHex(value)
    value = value:gsub("^#", "")
    if not value:match("^%x%x%x%x%x%x$") then return end
    return { tonumber(value:sub(1, 2), 16) / 255, tonumber(value:sub(3, 4), 16) / 255, tonumber(value:sub(5, 6), 16) / 255 }
end

function addon:CloseTimerColorPicker()
    if self.timerPickerCallback and ColorPickerFrame and self.timerPickerCallback == ColorPickerFrame.swatchFunc then
        ColorPickerFrame:Hide()
    end
    self.timerPickerCallback = nil
    self.timerPickerOwner = nil
end

function widgets.ColorRow(page, timer, title, key, enabledGetter, host, options)
    local function Enabled() return not enabledGetter or enabledGetter() end
    local function Action(parent, text, width, callback)
        local button = widgets.Button(parent, text, width, 30)
        button:SetPoint("LEFT")
        button:SetScript("OnClick", function() callback(); page:Refresh() end)
        return button
    end
    local row = host or page:Row(title)
    local pick
    pick = Action(row, "Pick", 72, function()
        if not Enabled() or not timer:CanConfigure() then return end
        if not ColorPickerFrame then C_AddOns.LoadAddOn("Blizzard_ColorPickerFrame") end
        if not ColorPickerFrame then
            print("Play The Game Tools: Blizzard color picker is unavailable; use the RGB hex field.")
            return
        end
        addon:CloseTimerColorPicker()
        local oldColor = timer.db.appearance[key]
        local previous = { oldColor[1], oldColor[2], oldColor[3] }
        local swatch = function()
            if not Enabled() then return end
            local r, g, b = ColorPickerFrame:GetColorRGB()
            timer:SetAppearance(key, { r, g, b })
            page:Refresh()
        end
        addon.timerPickerCallback = swatch
        addon.timerPickerOwner = pick
        ColorPickerFrame:SetupColorPickerAndShow({
            r = oldColor[1], g = oldColor[2], b = oldColor[3], hasOpacity = false,
            swatchFunc = swatch,
            cancelFunc = function() timer:SetAppearance(key, previous); page:Refresh() end,
        })
    end)
    local sample = (options and options.separateSwatch and row or pick):CreateTexture(nil, "OVERLAY")
    sample:SetPoint("LEFT", 6, 0)
    sample:SetSize(12, 16)
    local hex = CreateFrame("EditBox", nil, row)
    hex:SetPoint("LEFT", 80, 0)
    hex:SetSize(96, 30)
    hex:SetAutoFocus(false)
    hex:SetMaxLetters(7)
    hex:SetFontObject(GameFontHighlight)
    addon.Media:BindInterfaceFont(hex, GameFontHighlight)
    hex:SetTextInsets(8, 8, 0, 0)
    widgets.Texture(hex, "InputField")
    local applyingHex
    local function ApplyHex()
        if applyingHex then return end
        applyingHex=true
        if not Enabled() then hex:ClearFocus(); page:Refresh(); applyingHex=false;return end
        local rgb = ParseHex(hex:GetText())
        if rgb then timer:SetAppearance(key, rgb)
        else print("Play The Game Tools: enter exactly six RGB hex digits, for example #FFFFFF.") end
        hex:ClearFocus()
        page:Refresh();applyingHex=false
    end
    local apply
    if not (options and options.immediateHex) then apply = Action(row, "Apply", 64, ApplyHex) end
    if apply then apply:ClearAllPoints();apply:SetPoint("LEFT",184,0) end
    hex:SetScript("OnEnterPressed", ApplyHex)
    if options and options.immediateHex then hex:SetScript("OnEditFocusLost",ApplyHex) end
    hex:SetScript("OnEscapePressed", function() applyingHex=true;hex:ClearFocus();page:Refresh();applyingHex=false end)
    page.refreshers[#page.refreshers + 1] = function()
        local color = timer.db.appearance[key]
        if not (options and options.immediateHex) or not hex:HasFocus() then hex:SetText(Hex(color)) end
        sample:SetColorTexture(color[1], color[2], color[3], 1)
        local enabled = Enabled()
        pick:SetEnabled(enabled);if apply then apply:SetEnabled(enabled) end;hex:SetEnabled(enabled)
        sample:SetAlpha(enabled and 1 or 0.4)
        row.rowLabel:SetTextColor(unpack(enabled and addon.Theme.text or addon.Theme.muted))
        if not enabled and addon.timerPickerOwner == pick then addon:CloseTimerColorPicker() end
    end
    page.settingsColors=page.settingsColors or {}
    page.settingsColors[#page.settingsColors+1]={host=row,pick=pick,hex=hex,apply=apply,sample=sample,key=key}
    return pick, hex, apply, sample
end

-- Shared existing timer controls; module-specific behavior is supplied by callers.
function addon:CreateTimerOptions(parent, timer, options)
    options = options or {}
    local page = widgets.Page(parent)
    self[timer.id .. "Options"] = page
    local function Action(parent, text, width, callback, style)
        local button = widgets.Button(parent, text, width, 30, style)
        button:SetPoint("LEFT")
        button:SetScript("OnClick", function() callback(); page:Refresh() end)
        return button
    end
    widgets.Preview(page, timer)
    page.sectionGap = 18
    -- Three tabs under the preview: General (when and what it shows), Text and
    -- Frame. The Layout Style card still scales these on top (Scale, Opacity,
    -- Text size, Background).
    page.activeTab = "general"
    page:Section("Behavior")
    if options.behavior then options.behavior(page, Action)
    else
    local visibility, refreshVisibility = widgets.Exclusive(page:Row("Combat visibility", nil, { "always visible", "only in combat", "show", "hide" }), {
        { label = "Always Visible", value = true, width = 132 },
        { label = "Only in Combat", value = false, width = 148 },
    }, function() return timer.db.showOutOfCombat end, function(value) timer:SetShowOutOfCombat(value); page:Refresh() end)
    page.visibilityButtons = visibility
    page.refreshers[#page.refreshers + 1] = refreshVisibility
    end
    if timer.APPEARANCE then self:AddTimerAppearanceRows(page, timer) end
    page:SetScript("OnHide",function() if timer.OnConfigClosed then timer:OnConfigClosed() end end)
    page:Finish()
    if page.tabStrip then page:SelectTab(timer.configTab or "general") end
    return page
end

-- The timer's appearance rows (General's Time section, Text and Frame tabs).
function addon:AddTimerAppearanceRows(page, timer)
    local D = self.CombatTimerDisplay
    local function Can() return not (InCombatLockdown() or UnitAffectingCombat("player")) end
    local R = widgets.StyleRows(page, Can)
    local function A() return timer.db.appearance end
    local function Get(key) return function() return A()[key] end end
    local function Set(key) return function(value) timer:SetAppearance(key, value) end end
    local function Range(key) return timer.RANGES[key] end
    local function Slider(label, key, unit, keywords, scale)
        local r = Range(key)
        scale = scale or 1
        return R:Slider(label, r[1] * scale, r[2] * scale, math.max(1, r[3] * scale), Get(key), Set(key), unit, keywords, scale)
    end
    local function Color(label, key, swatch) return R:Colors(label, { { label = swatch, get = Get(key), set = Set(key) } }) end
    local function Toggle(label, key) return { label = label, get = Get(key), set = Set(key) } end

    page:Section("Out of Combat")
    R:Select("Out of Combat Shows", D.IDLE_TEXT, Get("idleText"), Set("idleText"), { "idle", "last fight", "zero" })
    Slider("Keep After Combat", "holdAfterCombat", "s", { "hold", "linger", "after combat", "fade" })
    page:Section("Time")
    R:Select("Time Format", D.FORMATS, Get("timeFormat"), Set("timeFormat"), { "format", "tenths", "seconds", "hours", "minutes" }, 300)
    R:Select("Brackets", D.BRACKETS, Get("brackets"), Set("brackets"), { "parentheses", "square" })
    R:Select("Label", D.LABELS, Get("label"), Set("label"), { "prefix", "suffix", "caption", "title" })
    R:Text("Label Text", Get("labelText"), Set("labelText"), timer.LABEL_LIMIT, { "custom label" })
    R:Visible(function() return A().label == "custom" end)
    R:Select("Label Position", D.LABEL_POSITIONS, Get("labelPosition"), Set("labelPosition"), { "before", "after" })
    R:Visible(function() return A().label ~= "none" end)

    page.activeTab = "text"
    page:Section("Font")
    R:Select("Font", function() return widgets.DisplayFontChoices() end, function() return timer:FontChoice() end,
        function(value) timer:SetFontChoice(value) end, { "typeface", "font selection", "sharedmedia" })
    Slider("Size", "fontSize", "px", { "font size", "text size" })
    R:Select("Outline", widgets.OutlineChoices, function() return D.Outline(A()) end, Set("outlineStyle"), { "text outline", "monochrome", "thick" })
    R:Select("Alignment", D.JUSTIFY, Get("justify"), Set("justify"), { "justify", "left", "right", "center" })
    page:Section("Text Color")
    Color("Text Color", "textColor", "In Combat")
    Slider("Text Opacity", "textOpacity", "%", { "text alpha", "transparency" }, 100)
    R:Toggles({ Toggle("Use Out of Combat Color", "idleColorEnabled") })
    Color("Out of Combat Color", "idleColor", "Out of Combat")
    R:Visible(function() return A().idleColorEnabled end)
    page:Section("Shadow")
    R:Toggles({ Toggle("Text Shadow", "shadow") })
    Color("Shadow Color", "shadowColor", "Shadow")
    R:Visible(function() return A().shadow end)
    Slider("Shadow Opacity", "shadowOpacity", "%", { "shadow alpha" }, 100)
    R:Visible(function() return A().shadow end)
    Slider("Shadow Distance", "shadowOffset", "px", { "shadow offset" })
    R:Visible(function() return A().shadow end)

    page.activeTab = "frame"
    page:Section("Background")
    Color("Background Color", "backgroundColor", "Background")
    Slider("Background Opacity", "backgroundOpacity", "%", { "background alpha", "transparency" }, 100)
    R:Select("Background Texture", widgets.DisplayTextureChoices, Get("backgroundTexture"), Set("backgroundTexture"), { "texture", "sharedmedia", "statusbar" })
    page:Section("Border")
    R:Select("Border Style", function() return widgets.DisplayBorderChoices() end, Get("borderStyle"), Set("borderStyle"), { "edge", "sharedmedia" })
    Color("Border Color", "borderColor", "Border")
    Slider("Border Opacity", "borderOpacity", "%", { "border alpha" }, 100)
    Slider("Border Size", "borderSize", "px", { "edge size", "thickness" })
    local note = widgets.Label(page:Row("", 24), "Border Size 0 uses the border's own thickness.", nil, 0, -4, 400, addon.InterfaceTheme.muted)
    note:GetParent().rowLabel:Hide()
    table.remove(page.searchEntries)
    page:Section("Size and Layer")
    R:Select("Frame Size", D.SIZE_MODES, Get("sizeMode"), Set("sizeMode"), { "width", "height", "dimensions" })
    Slider("Width", "width", "px", { "frame width" })
    R:Visible(function() return A().sizeMode == "fixed" end)
    Slider("Height", "height", "px", { "frame height" })
    R:Visible(function() return A().sizeMode == "fixed" end)
    Slider("Scale", "scale", "%", { "frame scale", "zoom" }, 100)
    R:Select("Frame Strata", D.STRATA, Get("strata"), Set("strata"), { "layer", "level", "above", "below" })
    page:Section("Reset")
    R:Button("Reset Appearance", "Reset Appearance", function() timer:ResetAppearance() end, { "defaults", "restore" })

    widgets.PageTabs(page, { { "general", "General" }, { "text", "Text" }, { "frame", "Frame" } },
        function(id) timer.configTab = id end)
    -- Preview the out-of-combat look (Out of Combat Shows, idle color).
    if page.AddPreviewContext then
        local idle = widgets.Button(page.previewArea, "Out of Combat Sample", 150, 24, "choice")
        idle:SetScript("OnClick", function()
            local S = addon.PreviewStates
            S:Set(timer.id, S:Mode(timer.id) == "idle" and "default" or "idle")
            page:Refresh()
        end)
        page.idlePreviewButton = idle
        page:AddPreviewContext(idle)
        page.refreshers[#page.refreshers + 1] = function()
            idle:SetSelected(addon.PreviewStates:Mode(timer.id) == "idle")
            idle:SetEnabled(Can())
        end
    end
    -- Rows that show for one choice depend on the saved values: lay out again on refresh.
    page.refreshers[#page.refreshers + 1] = function() page:Layout() end
end

function addon:CreateCombatTimerOptions(parent)
    return self:CreateTimerOptions(parent, self.modules.combatTimer)
end

addon.modules.combatTimer.CreateConfigPage = function(_, parent)
    return addon:CreateCombatTimerOptions(parent)
end

function addon:CreateTimerConfigPreview(timer, parent, renderer)
    renderer = renderer or self.CombatTimerDisplay
    local view = { frame = CreateFrame("Frame", nil, parent) }
    view.frame:SetPoint("CENTER")
    view.frame:EnableMouse(false)
    view.background = view.frame:CreateTexture(nil, "BACKGROUND")
    view.background:SetAllPoints()
    view.text = view.frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    view.text:SetPoint("CENTER")
    -- The sample reads as idle in the Out of Combat state, with its idle color.
    local function Idle() return addon.PreviewStates:Mode(timer.id) == "idle" end
    local function Text(seconds)
        if renderer.Text then return renderer.Text(seconds, timer.db.appearance) end
        return renderer.Format(seconds)
    end
    function view:Refresh()
        -- Existing combat-safe color updates still refresh the sample.
        local layout = not (InCombatLockdown() or UnitAffectingCombat("player")) or not self.ready
        renderer.Apply(self, timer.db.appearance, layout, Idle())
        if layout then
            local scale = math.min(timer.db.appearance.scale,
                math.max(1, parent:GetWidth()) / self.frame:GetWidth(),
                math.max(1, parent:GetHeight()) / self.frame:GetHeight())
            self.frame:SetScale(scale)
        end
        local seconds=addon.PreviewStates:Sample(timer.id)
        self.text:SetText(seconds and Text(seconds) or (renderer.Sample and renderer.Sample(timer.db) or Text(84)))
        self.ready = true
    end
    function view:RenderSimulation() local seconds=addon.PreviewStates:Sample(timer.id);self.text:SetText(Text(seconds or 84)) end
    return view
end

addon.modules.combatTimer.CreateConfigPreview = function(timer, parent)
    return addon:CreateTimerConfigPreview(timer, parent)
end

