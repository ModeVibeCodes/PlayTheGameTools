local _, addon = ...

local timer = addon.modules.combatTimer

local InCombat=addon.Core.InCombat

local function Clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

function timer:CanConfigure()
    if InCombat() then
        print("Play The Game Tools: change Combat Timer appearance and position outside combat.")
        return false
    end
    return true
end

function timer:GetFonts()
    return addon.Media:GetFonts()
end

-- Settings that change the frame's size, font or anchors; refused in combat.
local LAYOUT_KEYS = { font = true, fontMedia = true, fontSize = true, outline = true, outlineStyle = true, scale = true,
    justify = true, sizeMode = true, width = true, height = true, label = true, labelText = true, labelPosition = true,
    timeFormat = true, brackets = true, strata = true }

local function RoundTo(value, step) return math.floor(value / step + 0.5) * step end

-- Validates one appearance value; returns the value to save, or nil.
function timer:CheckAppearance(key, value)
    local range = self.RANGES[key]
    if range then
        if type(value) ~= "number" or value ~= value then return nil end
        value = RoundTo(Clamp(value, range[1], range[2]), range[3])
        if range[3] < 1 then value = math.floor(value * 100 + 0.5) / 100 end
        return value
    end
    if self.COLORS[key] then
        if type(value) ~= "table" then return nil end
        local rgb = {}
        for i = 1, 3 do
            if type(value[i]) ~= "number" or value[i] ~= value[i] then return nil end
            rgb[i] = Clamp(value[i], 0, 1)
        end
        return rgb
    end
    if self.BOOLEANS[key] then
        if type(value) ~= "boolean" then return nil end
        return value
    end
    if self.CHOICES[key] then return self.CHOICES[key][value] and value or nil end
    if key == "fontMedia" then return type(value) == "string" and addon.Media:GetFont(value) and value or nil end
    if key == "labelText" then
        if type(value) ~= "string" then return nil end
        value = addon.CombatTimerDisplay.CleanLabel(value)
        if #value > 96 then return nil end
        return value
    end
    if key == "backgroundTexture" then return addon.Media:IsTextureKey(value) and value or nil end
    if key == "borderStyle" then return addon.Media:IsBorderKey(value) and value or nil end
end

function timer:SetAppearance(key, value)
    local layout = LAYOUT_KEYS[key] == true
    if layout and not self:CanConfigure() then return false end
    local checked = self:CheckAppearance(key, value)
    if checked == nil then return false end
    if key == "font" then self.db.appearance.fontMedia = "" end
    -- The older outline switch follows a picked style, so it stays meaningful.
    if key == "outlineStyle" and checked ~= "auto" then self.db.appearance.outline = checked ~= "none" end
    if layout then self:StopDragging() end
    self.db.appearance[key] = checked
    self:ApplyAppearance(layout)
    addon:RefreshSettings()
    return true
end

-- Picks a font from the settings page: "default" follows Settings >
-- Appearance > Font; "game", "chat" and "media:<name>" are fixed choices.
function timer:SetFontChoice(choice)
    if not self:CanConfigure() then return false end
    local a = self.db.appearance
    if choice == "default" then a.font, a.fontMedia = "game", ""
    elseif choice == "chat" then a.font, a.fontMedia = "chat", ""
    elseif choice == "game" then a.font, a.fontMedia = "game", "builtin:game"
    else
        local name = type(choice) == "string" and choice:match("^media:(.+)$")
        if not name or not addon.Media:GetFont(name) then return false end
        a.fontMedia = name
    end
    self:StopDragging()
    self:ApplyAppearance(true)
    addon:RefreshSettings()
    return true
end

function timer:FontChoice()
    local a = self.db.appearance
    if a.fontMedia == "builtin:game" then return "game" end
    if a.fontMedia ~= "" then return "media:" .. a.fontMedia end
    return a.font == "chat" and "chat" or "default"
end

-- Reset Appearance: every appearance setting returns to its default.
-- Position, visibility and the Layout Style card are kept.
function timer:ResetAppearance()
    if not self:CanConfigure() then return false end
    self:StopDragging()
    for key, value in pairs(self.APPEARANCE) do self.db.appearance[key] = self.CopyValue(value) end
    self:ApplyAppearance(true)
    addon:RefreshSettings()
    return true
end

-- Layout's Style card: Text size scales the timer text, Background hides its fill and border.
local STYLE_KEYS = { text = { "fontSize" }, background = { "backgroundOpacity" } }

-- Idle: not counting a fight (out of combat, the after-combat hold, or a sample of either).
function timer:IsIdle()
    if self.running then return false end
    if self.holding then return true end
    if self.preview or self.editing or self.testing then return addon.PreviewStates:Mode(self.id) == "idle" end
    return true
end

function timer:ApplyAppearance(layout)
    local a = addon.PositionManager:StyleView(self.positionElementId, self.db.appearance, STYLE_KEYS)
    addon.CombatTimerDisplay.Apply(self, a, layout, self:IsIdle())
    self.paintedIdle = self:IsIdle()
    if layout ~= false then
        addon.PositionManager:ApplyPosition(self.positionElementId)
        self:UpdatePresentationLayer()
    end
    self.lastSecond = nil
    self:UpdateText()
end

function timer:UpdatePresentationLayer()
    if InCombat() then self.layerPending = true; return end
    local elevated = self.preview or self.editing
    self.frame:SetFrameStrata(elevated and "DIALOG" or self.db.appearance.strata)
    local window = addon:SettingsWindow()
    local level = window and window:GetFrameLevel() or self.normalFrameLevel
    self.frame:SetFrameLevel(elevated and level + 20 or self.normalFrameLevel)
    self.layerPending = false
end

function timer:SetPreviewMode(show)
    if InCombat() or addon.editMode then self.testing=false end
    self.preview = self.active and (show or self.testing) or false
    self.lastSecond = nil
    self:UpdatePresentationLayer()
    self:UpdateText()
    self:UpdateVisibility()
end

-- Reuse the existing presentation sample on the owned display; clock logic stays unchanged.
function timer:SetTestDisplay(enabled)
    if enabled and (not self.active or InCombat() or addon.editMode or addon:SettingsPage()~=self.id) then return false end
    self.testing=enabled
    self:SetPreviewMode(enabled or addon.editMode)
    if addon.RefreshModulePreviewLayout then addon:RefreshModulePreviewLayout() end
    return true
end

function timer:SetEditMode(enabled)
    if enabled or InCombat() then self.testing=false end
    self:StopDragging()
    self.editing = self.active and enabled and not InCombat() or false
    self.lastSecond = nil
    self:UpdatePresentationLayer()
    self:UpdateText()
    self:UpdateVisibility()
end

function timer:SetShowOutOfCombat(show)
    self.db.showOutOfCombat = show
    self:UpdateVisibility()
end

function timer:StopDragging()
    return addon.PositionManager:StopDragging(self.positionElementId)
end

function timer:GetEditPosition()
    return addon.PositionManager:GetOffsets(self.positionElementId)
end

function timer:SetEditPosition(x, y)
    if not self:CanConfigure() then return false end
    return addon.PositionManager:SetOffsets(self.positionElementId, x, y)
end

function timer:SetEditHighlight()
    -- Position Manager now owns outlines/handles for all registered elements.
    self.editShade:Hide()
    for _,edge in ipairs(self.editEdges) do edge:Hide() end
    if self.editLabel then self.editLabel:Hide() end
end

function timer:UpdateVisibility()
    self.placement = self.active and self.editing and not self.running or false
    self.frame:EnableMouse(self.placement == true)
    self:SetEditHighlight(addon.EditMode.selected == self.id, addon.EditMode.highlights)
    self.frame:SetShown(self.active and (self.running or self.holding or self.preview or self.editing or self.db.showOutOfCombat) or false)
    addon:RefreshSettings()
end

function timer:OnConfigClosed()
    addon.PreviewStates:Stop(self.id)
    if self.testing then self:SetTestDisplay(false) end
    if addon.CloseTimerColorPicker then addon:CloseTimerColorPicker() end
end

-- Whole seconds, or tenths when the chosen format shows them.
local function Quantize(seconds, tenths)
    if tenths then return math.floor(seconds * 10 + 1e-6) / 10 end
    return math.floor(seconds)
end

function timer:UpdateText()
    local a = self.db.appearance
    local D = addon.CombatTimerDisplay
    local seconds
    if self.running then seconds = math.max(0, GetTime() - self.startedAt)
    elseif self.preview or self.editing or self.testing then seconds = addon.PreviewStates:Sample(self.id) or 83
    elseif self.holding or a.idleText == "last" then seconds = self.lastElapsed or 0
    else seconds = 0 end
    seconds = Quantize(seconds, D.UsesTenths(a))
    -- The idle color follows the state without a full layout pass.
    if self.paintedIdle ~= self:IsIdle() then
        self.paintedIdle = self:IsIdle()
        local view = addon.PositionManager:StyleView(self.positionElementId, a, STYLE_KEYS)
        D.Apply(self, view, false, self.paintedIdle)
    end
    if seconds ~= self.lastSecond then
        self.text:SetText(D.Text(seconds, a))
        self.lastSecond = seconds
    end
end

-- After Combat: keep the last fight's time on screen for a few seconds.
function timer:EndHold(token)
    if token and token ~= self.holdToken then return end
    self.holding = false
    self.holdToken = nil
    self.lastSecond = nil
    self:UpdateText()
    self:UpdateVisibility()
end

function timer:StartCombat(partial)
    if not self.active or self.running then return end
    self:StopDragging()
    self.placement = false
    self.preview, self.editing, self.testing = false, false, false
    if addon.CloseTimerColorPicker then addon:CloseTimerColorPicker() end
    self.running = true
    self.holding, self.holdToken = false, nil
    self.partial = partial
    self.startedAt = GetTime()
    self.lastSecond = nil
    self.refreshElapsed = 0
    self:UpdateText()
    self.frame:SetScript("OnUpdate", self.updateHandler)
    self:UpdateVisibility()
end

function timer:StopCombat()
    if self.running and self.startedAt then self.lastElapsed = math.max(0, GetTime() - self.startedAt) end
    local hold = self.running and self.active and self.db.appearance.holdAfterCombat or 0
    self.running = false
    self.startedAt = nil
    self.holding, self.holdToken = false, nil
    if hold > 0 then
        local token = {}
        self.holding, self.holdToken = true, token
        C_Timer.After(hold, function() self:EndHold(token) end)
    end
    self.partial = false
    self.frame:SetScript("OnUpdate", nil)
    self:UpdatePresentationLayer()
    self.lastSecond = nil
    self:UpdateText()
    self:UpdateVisibility()
end

function timer:SynchronizeCombat()
    -- Query only the player; encounter/group combat has different semantics.
    if UnitAffectingCombat("player") then
        self:StartCombat(true)
    else
        self:StopCombat()
    end
end

function timer:OnInitialize()
    if self.frame then return end
    self.FillAppearance(self.db)
    local a = self.db.appearance
    for key in pairs(self.RANGES) do
        assert(type(a[key]) == "number" and a[key] == a[key], "Play The Game Tools: invalid Combat Timer appearance number.")
        a[key] = self:CheckAppearance(key, a[key])
    end
    for key in pairs(self.COLORS) do
        for i = 1, 3 do
            assert(a[key][i] == a[key][i], "Play The Game Tools: invalid Combat Timer RGB value.")
            a[key][i] = Clamp(a[key][i], 0, 1)
        end
    end
    local frame = CreateFrame("Frame", "PlayTheGameToolsCombatTimerFrame", UIParent)
    frame:Hide()
    frame:SetSize(144, 56)
    frame:SetPoint("CENTER", UIParent, "CENTER", self.db.position.x, self.db.position.y)
    frame:SetFrameStrata("MEDIUM")
    frame:EnableMouse(false)

    self.background = frame:CreateTexture(nil, "BACKGROUND")
    self.background:SetAllPoints()
    self.editShade = frame:CreateTexture(nil, "BORDER")
    self.editShade:SetAllPoints()
    local accent = addon.Theme.primary
    self.editShade:SetColorTexture(accent[1], accent[2], accent[3], 0.22)
    self.editShade:Hide()
    self.editEdges = {}
    for _, points in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local edge = frame:CreateTexture(nil, "OVERLAY")
        edge:SetPoint(points[1])
        edge:SetPoint(points[2])
        edge:SetColorTexture(accent[1], accent[2], accent[3], 1)
        if #self.editEdges < 2 then edge:SetHeight(2) else edge:SetWidth(2) end
        edge:Hide()
        self.editEdges[#self.editEdges + 1] = edge
    end
    self.normalFrameLevel = frame:GetFrameLevel()

    self.text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    self.text:SetPoint("CENTER", 0, 0)
    self.text:SetTextColor(0.78, 0.87, 0.95, 1)
    self.frame = frame
    self.editLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    self.editLabel:SetPoint("BOTTOM", frame, "TOP", 0, 4)
    self.editLabel:SetText(self.title)
    addon.Media:BindInterfaceFont(self.editLabel, GameFontDisableSmall)
    self.editLabel:Hide()
    self.positionElementId = "combatTimer"
    local registered, reason = addon.PositionManager:RegisterElement(self.positionElementId, frame, {
        moduleId = self.id, legacyPosition = true,
        defaultPosition = { target = "screen", placement = "center", x = 0, y = -240 },
        canDrag = function() return self.active and self.placement end,
        onHighlight = function(_, selected, show) self:SetEditHighlight(selected, show) end,
        onStyleChanged = function() self:ApplyAppearance() end,
    })
    assert(registered, "Play The Game Tools: Combat Timer position registration failed: " .. tostring(reason))
    self:ApplyAppearance()
    addon.Media:RegisterFontListener(self, function(module)
        module:StopDragging()
        module:ApplyAppearance(true)
    end)

    self.updateHandler = function(_, elapsed)
        self.refreshElapsed = self.refreshElapsed + elapsed
        -- Tenths formats refresh twice as often as whole seconds.
        local interval = addon.CombatTimerDisplay.UsesTenths(self.db.appearance) and 0.1 or 0.2
        if self.refreshElapsed >= interval then
            self.refreshElapsed = self.refreshElapsed % interval
            self:UpdateText()
        end
    end
    frame:SetScript("OnEvent", function(_, event)
        if not self.active then return end
        if event == "PLAYER_REGEN_DISABLED" then
            self:StartCombat(false)
        elseif event == "PLAYER_REGEN_ENABLED" then
            self:StopCombat()
        elseif event == "PLAYER_ENTERING_WORLD" then
            self:SynchronizeCombat()
        end
    end)
end

function timer:OnEnable()
    if self.active then return end
    -- The registry sets module.enabled after this callback; use local active state.
    self.active = true
    self.frame:RegisterEvent("PLAYER_REGEN_DISABLED")
    self.frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    self.frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    self:SynchronizeCombat()
end

function timer:OnDisable()
    self.active = false
    self:StopDragging()
    self.placement = false
    self.preview, self.editing, self.testing = false, false, false
    if addon.CloseTimerColorPicker then addon:CloseTimerColorPicker() end
    self.frame:UnregisterAllEvents()
    self:StopCombat()
end
