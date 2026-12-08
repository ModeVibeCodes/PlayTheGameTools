local addon = select(2, ...).addon
local W, T = addon.ConfigWidgets, addon.InterfaceTheme

-- Appearance rows shared by display settings pages (Combat Timer, Threat
-- Meter): choosers, sliders, color swatches, switches and a text field, each
-- one page row with its own search entry and refresher. W.StyleRows(page, can)
-- returns the builders; every control is disabled while can() is false.
-- W.PageTabs adds a tab strip under the page's preview.

local ROW, SLIDER_ROW = 40, 40

local function Find(list, value)
    for _, choice in ipairs(list) do if choice.id == value then return choice.id, choice.label end end
    return value, tostring(value)
end

-- Choice lists, rebuilt each time a menu opens so new shared media shows up.
function W.DisplayFontChoices(defaultLabel)
    local out = { { id = "default", label = defaultLabel or "Settings Font" } }
    for _, font in ipairs(addon.Media:GetFonts()) do out[#out + 1] = { id = font.key, label = font.label } end
    return out
end
function W.DisplayTextureChoices()
    local out = { { id = "default", label = "Settings Texture" }, { id = "flat", label = "Flat" } }
    for _, choice in ipairs(addon.Media:GlobalTextureChoices()) do
        if choice.id ~= "default" then out[#out + 1] = choice end
    end
    return out
end
function W.DisplayBorderChoices(defaultLabel)
    local out = { { id = "default", label = defaultLabel or "Default (Thin)" } }
    for _, border in ipairs(addon.Media:GetBorders()) do out[#out + 1] = { id = border.key, label = border.label } end
    return out
end
function W.OutlineChoices()
    local out = {}
    for _, outline in ipairs(addon.Media.OUTLINES) do out[#out + 1] = { id = outline.id, label = outline.label } end
    return out
end
function W.SoundChoices()
    local out = {}
    for _, sound in ipairs(addon.Media:GetSounds()) do out[#out + 1] = { id = sound.key, label = sound.label } end
    return out
end

-- A color swatch: a click opens the game's color picker; Cancel restores the
-- color it had. Uses the settings window's one picker slot, so changing page,
-- closing settings or entering combat closes the picker (CloseTimerColorPicker).
function W.ColorSwatch(parent, get, set, can, width)
    local button = W.Button(parent, "", width or 36, 22, "secondary")
    button.swatch = button:CreateTexture(nil, "OVERLAY")
    button.swatch:SetPoint("TOPLEFT", 4, -4); button.swatch:SetPoint("BOTTOMRIGHT", -4, 4)
    function button:Refresh()
        local color = get()
        if color then self.swatch:SetColorTexture(color[1], color[2], color[3], 1) end
        self.swatch:SetAlpha(self:IsEnabled() and 1 or 0.4)
    end
    button:SetScript("OnClick", function()
        if can and not can() then return end
        if not ColorPickerFrame and C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn, "Blizzard_ColorPickerFrame") end
        if not ColorPickerFrame or not ColorPickerFrame.SetupColorPickerAndShow then
            print("Play The Game Tools: the Blizzard color picker is unavailable.")
            return
        end
        addon:CloseTimerColorPicker()
        local color = get() or { 1, 1, 1 }
        local previous = { color[1], color[2], color[3] }
        local function Swatch()
            local r, g, b = ColorPickerFrame:GetColorRGB()
            set({ r, g, b }); button:Refresh()
        end
        addon.timerPickerCallback, addon.timerPickerOwner = Swatch, button
        ColorPickerFrame:SetupColorPickerAndShow({ r = color[1], g = color[2], b = color[3], hasOpacity = false,
            swatchFunc = Swatch, cancelFunc = function() set(previous); button:Refresh() end })
    end)
    button:Refresh()
    return button
end

function W.StyleRows(page, can)
    can = can or function() return true end
    local rows = { page = page, controls = {} }
    page.styleControls = rows.controls
    local function Row(label, height, keywords)
        local controls = page:Row(label, height or ROW, keywords)
        controls.rowLabel:ClearAllPoints(); controls.rowLabel:SetPoint("LEFT", controls.row, "LEFT", 0, 0)
        return controls
    end
    local function Remember(key, control) rows.controls[key] = control; return control end
    local function Key(label) return (page.activeSection and page.activeSection.title or "") .. ":" .. label end

    -- The last row shows only while predicate() is true.
    function rows:Visible(predicate) page.rows[#page.rows].visibleWhen = predicate end

    function rows:Select(label, choices, get, set, keywords, width)
        local list = type(choices) == "function" and choices or function() return choices end
        local select = W.Select(Row(label, ROW, keywords), width or 260, list,
            function() return Find(list(), get()) end,
            function(value) if can() then set(value) end; page:Refresh() end)
        page.refreshers[#page.refreshers + 1] = function() select:Refresh(); select:SetEnabled(can()) end
        return Remember(Key(label), select)
    end

    -- unit: shown after the number ("px", "%", "s"). scale: the saved value is
    -- value/scale (percent sliders over 0-1 settings use scale 100).
    local function SliderIn(host, minimum, maximum, step, get, set, unit, scale)
        scale = scale or 1
        local refresh = W.Slider(host, minimum, maximum, step,
            function() return math.floor(get() * scale + 0.5) end,
            function(value) if can() then set(value / scale) end; page:Refresh() end,
            unit and (" " .. unit) or nil, true)
        local input = host.numericInput
        if input and unit then
            local text = W.Label(host, unit, nil, 0, 0, 40, T.secondary)
            text:ClearAllPoints(); text:SetPoint("RIGHT", 0, 0)
            input:ClearAllPoints(); input:SetPoint("RIGHT", text, "LEFT", -4, 0)
            host.slider:SetPoint("RIGHT", input, "LEFT", -10, 0)
            host.unitLabel = text
        end
        page.refreshers[#page.refreshers + 1] = function()
            refresh()
            local enabled = can()
            host.slider:SetEnabled(enabled)
            if input then input:SetEnabled(enabled) end
        end
        return host
    end
    function rows:Slider(label, minimum, maximum, step, get, set, unit, keywords, scale)
        local controls = Row(label, SLIDER_ROW, keywords)
        local host = CreateFrame("Frame", nil, controls)
        host:SetPoint("TOPLEFT", 0, -2); host:SetPoint("BOTTOMRIGHT", 0, 2)
        return Remember(Key(label), SliderIn(host, minimum, maximum, step, get, set, unit, scale))
    end

    -- One row with a slider, a color swatch and a Test button: a Threat Meter
    -- flash window. spec = {minimum, maximum, step, get, set, unit, getColor,
    -- setColor, test}. Returns {slider=host, swatch=, test=}.
    function rows:Window(label, spec, keywords)
        local controls = Row(label, SLIDER_ROW, keywords)
        local test = W.Button(controls, "Test", 64, 24)
        test:SetPoint("RIGHT", 0, 0)
        test:SetScript("OnClick", function() if can() then spec.test() end end)
        local swatch = W.ColorSwatch(controls, spec.getColor, function(value) if can() then spec.setColor(value) end; page:Refresh() end, can)
        swatch:SetPoint("RIGHT", test, "LEFT", -10, 0)
        local host = CreateFrame("Frame", nil, controls)
        host:SetPoint("TOPLEFT", 0, -2); host:SetPoint("BOTTOMRIGHT", -124, 2)
        SliderIn(host, spec.minimum, spec.maximum, spec.step, spec.get, spec.set, spec.unit)
        page.refreshers[#page.refreshers + 1] = function()
            test:SetEnabled(can()); swatch:SetEnabled(can()); swatch:Refresh()
        end
        return Remember(Key(label), { slider = host, swatch = swatch, test = test })
    end

    -- A row of color swatches: list = {{label=, get=, set=}, ...}.
    function rows:Colors(label, list, keywords)
        local controls = Row(label, ROW, keywords)
        local items = {}
        for i, spec in ipairs(list) do
            local button = W.ColorSwatch(controls, spec.get, function(value) if can() then spec.set(value) end; page:Refresh() end, can)
            local text = W.Label(controls, spec.label or "", nil, 0, 0, 120, T.secondary)
            text:SetWordWrap(false)
            items[i] = { button = button, text = text }
        end
        local row = controls.row
        local previous = row.layoutChildren
        function row:layoutChildren(width)
            if previous then previous(self, width) end
            local x = 0
            for _, item in ipairs(items) do
                item.button:ClearAllPoints(); item.button:SetPoint("LEFT", controls, "LEFT", x, 0)
                local w = item.text:GetStringWidth()
                if (issecretvalue and issecretvalue(w)) or type(w) ~= "number" or w ~= w or w < 0 or w > 400 then w = 60 end
                item.text:ClearAllPoints(); item.text:SetPoint("LEFT", item.button, "RIGHT", 6, 0); item.text:SetWidth(math.ceil(w) + 4)
                x = x + 36 + 6 + math.ceil(w) + 18
            end
        end
        page.refreshers[#page.refreshers + 1] = function()
            for _, item in ipairs(items) do item.button:SetEnabled(can()); item.button:Refresh() end
        end
        return Remember(Key(label), items)
    end

    -- Switches: items = {{label=, get=, set=}, ...}, two per line.
    function rows:Toggles(items)
        local wrapped = {}
        for i, item in ipairs(items) do
            wrapped[i] = { label = item.label, get = item.get, set = function(value) if can() then item.set(value) end end }
        end
        local cells = page:ToggleGrid(wrapped, { maxColumns = 2, minimumCellWidth = 220 })
        for i, item in ipairs(items) do Remember(Key(item.label), cells[i]) end
        page.refreshers[#page.refreshers + 1] = function()
            for _, cell in ipairs(cells) do cell.button:SetEnabled(can()) end
        end
        return cells
    end

    -- A one-line text field, saved on Enter or when it loses focus.
    function rows:Text(label, get, set, maxLetters, keywords)
        local controls = Row(label, ROW, keywords)
        local box = CreateFrame("EditBox", nil, controls)
        box:SetPoint("LEFT"); box:SetSize(220, 26)
        box:SetAutoFocus(false); box:SetMaxLetters(maxLetters or 24)
        box:SetFontObject(GameFontHighlight); box:SetTextInsets(8, 8, 0, 0)
        addon.Media:BindInterfaceFont(box, GameFontHighlight)
        W.Texture(box, "InputField")
        local applying
        local function Apply()
            if applying then return end
            applying = true
            if can() then set(box:GetText() or "") end
            box:ClearFocus(); page:Refresh()
            applying = false
        end
        box:SetScript("OnEnterPressed", Apply)
        box:SetScript("OnEditFocusLost", Apply)
        box:SetScript("OnEscapePressed", function() applying = true; box:ClearFocus(); page:Refresh(); applying = false end)
        page.refreshers[#page.refreshers + 1] = function()
            if not box:HasFocus() then box:SetText(get() or "") end
            box:SetEnabled(can())
        end
        return Remember(Key(label), box)
    end

    -- A button on its own row: Reset Appearance, Test Sound, ...
    function rows:Button(label, text, onClick, keywords, width)
        local controls = Row(label, ROW, keywords)
        local button = W.Button(controls, text, width or 180, 28)
        button:SetPoint("LEFT")
        button:SetScript("OnClick", function() if can() then onClick() end; page:Refresh() end)
        page.refreshers[#page.refreshers + 1] = function() button:SetEnabled(can()) end
        return Remember(Key(label), button)
    end

    return rows
end

-- Tabs for a settings page: tabs = {{id, label}, ...}. Sections made while
-- page.activeTab is set belong to that tab (Shared/Kit/Pages.lua). The strip
-- sits under the page's preview (Framework/Previews.lua places it).
function W.PageTabs(page, tabs, onSelect)
    local strip = CreateFrame("Frame", nil, page)
    strip:SetHeight(26)
    strip.line = W.Fill(strip, T.line, "BORDER")
    strip.line:ClearAllPoints(); strip.line:SetPoint("BOTTOMLEFT"); strip.line:SetPoint("BOTTOMRIGHT"); strip.line:SetHeight(1)
    strip.buttons = {}
    for i, tab in ipairs(tabs) do
        local button = W.Button(strip, tab[2], 92, 24, "tab")
        button.id = tab[1]
        button:SetPoint("BOTTOMLEFT", (i - 1) * 96, 1)
        button:SetScript("OnClick", function()
            if onSelect then onSelect(button.id) end
            page:SelectTab(button.id)
        end)
        strip.buttons[i] = button
    end
    -- Tabs narrow to fit the strip when the page is too narrow for all of them.
    strip:SetScript("OnSizeChanged", function()
        local width, each = strip:GetWidth(), 92
        if type(width) == "number" and width > 0 then each = math.max(60, math.min(92, math.floor((width + 4) / #tabs) - 4)) end
        for i, button in ipairs(strip.buttons) do
            button:SetWidth(each); button:ClearAllPoints(); button:SetPoint("BOTTOMLEFT", (i - 1) * (each + 4), 1)
        end
    end)
    page.tabStrip = strip
    page.onTabChanged = function(id) for _, button in ipairs(strip.buttons) do button:SetSelected(button.id == id) end end
    if page.UpdatePreviewLayout then page:UpdatePreviewLayout()
    else
        strip:SetPoint("TOPLEFT", 0, 0); strip:SetPoint("TOPRIGHT", -24, 0)
        page.scroll:ClearAllPoints(); page.scroll:SetPoint("TOPLEFT", 0, -34); page.scroll:SetPoint("BOTTOMRIGHT", -24, 0)
    end
    return strip
end
