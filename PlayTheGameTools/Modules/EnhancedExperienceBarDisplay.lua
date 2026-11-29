local _, addon = ...
local M = addon.EnhancedExperienceBar
if not M then return end
local FLAT = "Interface\\Buttons\\WHITE8X8"
-- Blizzard look: Forever's own experience bar (Blizzard_StatusTrackingBar,
-- Camelot constants and Mainline templates). The container is 17 px tall; the
-- bar sits at (1, 2) inside it, 3 px narrower and 14 px tall; the rested
-- forecast is 11 px tall from the bar's bottom; 19 dividers (3x10) split the
-- container into 20 segments; the frame art keeps its atlas size, centred.
local NATIVE = {height = 17, barX = 1, barY = 2, inset = 3, barHeight = 14, forecastHeight = 11,
    segments = 20, containerWidth = 1192, fontSize = 10,
    frame = "UI-HUD-ExperienceBar-Frame", background = "UI-HUD-ExperienceBar-Background",
    divider = "ui-hud-experiencebar-divider", pip = "UI-HUD-ExperienceBar-Frame-Pip",
    fill = "UI-HUD-ExperienceBar-Fill-Experience", restedFill = "UI-HUD-ExperienceBar-Fill-Rested",
    forecast = "UI-HUD-ExperienceBar-Fill-Prediction"}
M.NATIVE = NATIVE
function M:IsBlizzardLook() return self.db.barLook == "blizzard" end
local function AtlasInfo(atlas)
    if not C_Texture then return end
    local info = M.Read(C_Texture.GetAtlasInfo, atlas)
    if M.Public(info) and info then return info end
end
-- True when the atlas exists and was applied; the caller keeps its fallback otherwise.
local function Atlas(texture, atlas)
    if not AtlasInfo(atlas) then return false end
    return pcall(texture.SetAtlas, texture, atlas, false) == true
end
function M:CreateDisplay()
    local f = CreateFrame("Frame", "PlayTheGameToolsEnhancedExperienceBar", UIParent, "BackdropTemplate")
    self.frame = f; f:SetSize(self.db.width, self.db.height)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, -300); f:SetFrameStrata("MEDIUM")
    -- Blizzard draws its frame art on the container, under the bar's own layers.
    self.frameArt = f:CreateTexture(nil, "BACKGROUND", nil, -8); self.frameArt:Hide()
    self.background = f:CreateTexture(nil, "BACKGROUND"); self.background:SetAllPoints()
    self.questFill = f:CreateTexture(nil, "ARTWORK", nil, 0)
    self.restedFill = f:CreateTexture(nil, "ARTWORK", nil, 1)
    self.xpFill = f:CreateTexture(nil, "ARTWORK", nil, 2)
    self.dividers = {}
    for i = 1, NATIVE.segments - 1 do
        self.dividers[i] = f:CreateTexture(nil, "ARTWORK", nil, 5); self.dividers[i]:Hide()
    end
    self.pip = f:CreateTexture(nil, "ARTWORK", nil, 6); self.pip:Hide()
    self.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    self.sessionText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    -- Establish native geometry before registering an owned frame.
    f:Show()
    local ok, reason = addon.PositionManager:RegisterElement(self.id, f, {moduleId = self.id,
        defaultPosition = {target = "screen", placement = "center", x = 0, y = -300},
        canDrag = function() return self.active == true end,
        onStyleChanged = function() self:ApplyAppearance() end})
    assert(ok, "Play The Game Tools: experience position registration failed: " .. tostring(reason))
    self:ApplyAppearance(); f:Hide()
end
-- Frame art, background and dividers for the Blizzard look; hidden otherwise.
function M:ApplyBlizzardLook(db, background)
    local f, native = self.frame, self:IsBlizzardLook()
    local alpha = db.opacity / 100
    self.frameArt:SetShown(false); self.pip:Hide()
    for _, divider in ipairs(self.dividers) do divider:SetShown(false) end
    self.background:ClearAllPoints()
    if not native then
        self.background:SetAllPoints(); addon.Media:PaintSurface(self.background, db.backgroundColor, alpha, self.id)
        return
    end
    local width = db.width
    self.background:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", NATIVE.barX, NATIVE.barY)
    self.background:SetSize(width - NATIVE.inset, NATIVE.barHeight)
    if Atlas(self.background, NATIVE.background) then self.background:SetVertexColor(1, 1, 1, alpha)
    else addon.Media:PaintSurface(self.background, db.backgroundColor, alpha, self.id) end
    -- The frame art is drawn for the 1192 px container: keep its height and
    -- scale its width with the bar, so the default width matches Blizzard's.
    if Atlas(self.frameArt, NATIVE.frame) then
        local info = AtlasInfo(NATIVE.frame)
        self.frameArt:ClearAllPoints()
        if M.Number(info.width, 1, 8192) and M.Number(info.height, 1, 1024) then
            self.frameArt:SetPoint("CENTER", f, "CENTER", 0, 0)
            self.frameArt:SetSize(width * info.width / NATIVE.containerWidth, info.height)
        else self.frameArt:SetAllPoints() end
        self.frameArt:SetVertexColor(1, 1, 1, alpha); self.frameArt:SetShown(background)
    end
    local dividerAtlas = AtlasInfo(NATIVE.divider) and NATIVE.divider
    for i, divider in ipairs(self.dividers) do
        if not (dividerAtlas and Atlas(divider, dividerAtlas)) then divider:SetColorTexture(0, 0, 0, 0.75) end
        divider:SetVertexColor(1, 1, 1, alpha)
        divider:ClearAllPoints()
        -- Whole pixels, like PixelUtil.SetPoint on Blizzard's dividers.
        divider:SetPoint("LEFT", f, "LEFT", math.floor(width / NATIVE.segments * i + 0.5), 0)
        divider:SetSize(3, 10); divider:Show()
    end
end
function M:ApplyAppearance()
    if not self.frame or not self:CanConfigure() then return end
    addon.PositionManager:StopDragging(self.id)
    -- Layout's Style card: Text size scales both texts; Background hides the fill behind the bar and its border.
    local db, f = addon.PositionManager:StyleView(self.id, self.db, {text = {"fontSize", "sessionFontSize"}}), self.frame
    local background, native = db.layoutBackground ~= false, self:IsBlizzardLook()
    -- The Blizzard look keeps Blizzard's height so its frame art is not stretched.
    f:SetSize(db.width, native and NATIVE.height or db.height); f:SetScale(db.scale / 100); f:SetAlpha(1)
    addon.Media:ApplyBackdrop(f,{edgeFile = FLAT, edgeSize = 1},"enhancedExperienceBar")
    f:SetBackdropBorderColor(db.borderColor[1], db.borderColor[2], db.borderColor[3], background and not native and db.opacity / 100 or 0)
    self:ApplyBlizzardLook(db, background)
    self.background:SetShown(background)
    for _, spec in ipairs({{self.text, db.fontSize, db.font, db.fontMedia, db.outline, db.textColor, db.align, db.width, db.textOpacity},
        {self.sessionText, db.sessionFontSize, db.sessionFont, db.sessionFontMedia, db.sessionOutline,
            db.sessionTextColor, db.sessionAlign, db.sessionWidth, db.sessionOpacity}}) do
        local text, size = spec[1], spec[2]
        local font = addon.Media:GetDisplayFont({font = spec[3], fontMedia = spec[4]}, false, self.id)
        if not text:SetFont(font, size, spec[5] and "OUTLINE" or "") then
            text:SetFont(GameFontHighlight:GetFont(), size, spec[5] and "OUTLINE" or "")
        end
        text:SetTextColor(unpack(spec[6])); text:SetJustifyH(spec[7]); text:SetWidth(spec[8] - 12); text:SetAlpha(spec[9] / 100)
    end
    self.text:ClearAllPoints()
    if native then
        -- Blizzard's bar text: TextStatusBarText (Friz Quadrata 10, outlined,
        -- white), centred 1 px up. Layout's Text size still scales it.
        local object = _G.TextStatusBarText or _G.SystemFont_Outline_Small
        local path = object and M.Read(object.GetFont, object)
        local size = addon.PositionManager:StyleFontSize(self.id, NATIVE.fontSize)
        if type(path) ~= "string" or not self.text:SetFont(path, size, "OUTLINE") then
            self.text:SetFont(GameFontHighlight:GetFont(), size, "OUTLINE")
        end
        self.text:SetTextColor(1, 1, 1); self.text:SetJustifyH("CENTER")
        self.text:SetPoint("CENTER", f, "CENTER", 0, 1)
    else self.text:SetPoint("CENTER", f, "CENTER", 0, db.textOffset) end
    self.sessionText:ClearAllPoints()
    self.sessionText:SetPoint(db.sessionAbove and "BOTTOM" or "TOP", f, db.sessionAbove and "TOP" or "BOTTOM",
        db.sessionX, (db.sessionAbove and 1 or -1) * db.sessionGap)
    addon.PositionManager:ApplyPosition(self.id); self:Render()
end
local function Segment(texture, frame, start, length, y, height, color, alpha, atlas, tint, path, desaturate)
    texture:Hide(); if length <= 0 then return end
    texture:ClearAllPoints(); texture:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", start, y); texture:SetSize(length, height)
    local styled = atlas and Atlas(texture, atlas) or false
    if not styled then
        if texture:SetTexture(path or FLAT) == false then texture:SetTexture(FLAT) end
    end
    texture:SetDesaturated(styled and desaturate == true)
    if styled and not tint then texture:SetVertexColor(1, 1, 1, alpha)
    else texture:SetVertexColor(color[1], color[2], color[3], alpha) end
    texture:Show()
end
local function Clock(seconds)
    seconds = math.floor(seconds)
    local days = math.floor(seconds / 86400)
    local hours = days > 0 and math.floor(seconds / 3600) % 24 or math.floor(seconds / 3600)
    local text = string.format("%02d:%02d:%02d", hours, math.floor(seconds / 60) % 60, seconds % 60)
    return days > 0 and (days .. "d " .. text) or text
end
-- Inline class icon: the classicon-<class> atlas (GetClassAtlas in Blizzard's
-- SharedConstants), else UI-Classes-Circles with CLASS_ICON_TCOORDS, else none.
local function ClassIconMarkup(size)
    local _, class = M.Read(UnitClass, "player")
    if type(class) ~= "string" or not class:match("^%u+$") then return "" end
    local atlas = "classicon-" .. class:lower()
    if C_Texture and M.Read(C_Texture.GetAtlasInfo, atlas) then
        return string.format("|A:%s:%d:%d|a ", atlas, size, size)
    end
    local coords = type(CLASS_ICON_TCOORDS) == "table" and M.Public(CLASS_ICON_TCOORDS[class]) and CLASS_ICON_TCOORDS[class]
    if type(coords) == "table" then
        local valid = true
        for i = 1, 4 do valid = valid and M.Number(coords[i], 0, 1) end
        if valid then
            return string.format("|TInterface\\TargetingFrame\\UI-Classes-Circles:%d:%d:0:0:256:256:%d:%d:%d:%d|t ",
                size, size, math.floor(coords[1] * 256 + 0.5), math.floor(coords[2] * 256 + 0.5),
                math.floor(coords[3] * 256 + 0.5), math.floor(coords[4] * 256 + 0.5))
        end
    end
    return ""
end
-- The class never changes in a UI session; the markup is built once per size.
function M:ClassIcon(size)
    self.classIcons = self.classIcons or {}
    local markup = self.classIcons[size] or ClassIconMarkup(size)
    if markup ~= "" then self.classIcons[size] = markup end
    return markup
end
-- Line 1: time played at this level. Line 2: session time and XP per hour.
-- Each line hides when its switches are off.
function M:RenderSession()
    if not self.sessionText then return end
    local parts, lines, db = {}, {}, self.db
    if db.showLevelTime then
        local level = self:LevelSeconds()
        lines[#lines + 1] = self:ClassIcon(db.sessionFontSize + 2) .. "Time this level: " .. (level and Clock(level) or "--:--:--")
    end
    local seconds = math.max(0, GetTime() - (self.sessionStart or GetTime()))
    if db.showSession then
        parts[#parts + 1] = string.format("Session: %02d:%02d:%02d", math.floor(seconds / 3600), math.floor(seconds / 60) % 60, math.floor(seconds) % 60)
    end
    if db.showRate then parts[#parts + 1] = string.format("%s%.0f XP/hr", self.sessionIncomplete and "~" or "", seconds > 0 and self.sessionXP * 3600 / seconds or 0) end
    if #parts > 0 then lines[#lines + 1] = table.concat(parts, db.sessionSeparator == "dot" and "  ·  " or "  -  ") end
    self.sessionText:SetText(table.concat(lines, "\n"))
    self.sessionText:SetShown(self.active and #lines > 0)
end
function M:Render()
    if not self.frame then return end
    if not self.active or self.db.barChoice == "existing" then self.frame:Hide(); return end
    local db, data = self.db, self:ReadXP()
    local sample = self.preview or self.editing
    if sample then data = {xp = 4200, maximum = 10000, level = 20} end
    -- Always hidden at maximum level; an older saved hideAtMax is no longer read.
    if not data or (not sample and data.capped) then self.frame:Hide(); return end
    local maxXP = data.maximum
    local rested, _, readable = self.Read(GetXPExhaustion)
    local restedKnown = readable and (rested == nil or self.Number(rested, 0, 1e12))
    if sample then rested = 3500 end
    if not self.Number(rested, 0, 1e12) then rested = 0 end
    local state = sample and 1 or self.Read(GetRestState)
    local normalColor = db.nativeColors and {0.58, 0, 0.55} or db.normalColor
    local restedColor = db.nativeColors and {0, 0.39, 0.88} or db.restedColor
    local color = state == 1 and restedColor or normalColor
    local native = self:IsBlizzardLook()
    -- Bar area inside the frame: PTG fills inside its 1 px border; the Blizzard
    -- look uses the native bar rectangle and an 11 px rested forecast.
    local x, y, width, height = 1, 1, db.width - 2, db.height - 2
    if native then x, y, width, height = NATIVE.barX, NATIVE.barY, db.width - NATIVE.inset, NATIVE.barHeight end
    local forecastHeight = native and NATIVE.forecastHeight or height
    local fraction = maxXP > 0 and math.min(1, data.xp / maxXP) or 0
    local current = fraction * width
    local quests, known = self.questXP or 0, self.questKnown
    if sample then quests, known, restedKnown = 1800, true, true end
    local function Length(amount) return maxXP > 0 and math.max(0, math.min(width - current, amount / maxXP * width)) or 0 end
    local blizzardFill = native or db.barTexture == "blizzardXP"
    local atlas = blizzardFill and (state == 1 and NATIVE.restedFill or NATIVE.fill)
    local path = db.barTexture == "blizzardStatus" and "Interface\\TargetingFrame\\UI-StatusBar" or addon.Media:GetStatusBar(db.barTexture,self.id)
    local predictionAtlas = blizzardFill and NATIVE.forecast
    Segment(self.xpFill, self.frame, x, current, y, height, color, db.opacity / 100, atlas, not db.nativeColors, path)
    -- Priority: earned XP > rested forecast > quest forecast. Exclude the
    -- higher-priority span rather than alpha-blending lower-priority colors through it.
    -- Both forecast endpoints still measure from current XP, never from each other.
    local restedLength = db.showRestedOverlay and not data.disabled and Length(rested) or 0
    local questLength = db.showQuestOverlay and not data.disabled and Length(quests) or 0
    -- The Blizzard look draws the rested forecast as Blizzard does (untinted
    -- prediction art); the quest forecast is that art desaturated and tinted.
    Segment(self.restedFill, self.frame, x + current, restedLength, y, forecastHeight, db.restedOverlayColor,
        native and db.opacity / 100 or db.restedOpacity * db.opacity / 10000, predictionAtlas, not native, path)
    Segment(self.questFill, self.frame, x + current + restedLength, math.max(0, questLength - restedLength),
        y, forecastHeight, db.questColor, db.questOpacity * db.opacity / 10000, predictionAtlas, true, path, native)
    -- Rested marker at the forecast's end, hidden at the bar's edges as Blizzard does.
    self.pip:Hide()
    local ratio = maxXP > 0 and (data.xp + rested) / maxXP or 0
    if native and restedLength > 0 and ratio >= 0.01 and ratio <= 0.99 and Atlas(self.pip, NATIVE.pip) then
        self.pip:ClearAllPoints()
        self.pip:SetPoint("CENTER", self.frame, "BOTTOMLEFT", x + current + restedLength, y + height / 2)
        self.pip:SetSize(10, 14); self.pip:SetVertexColor(1, 1, 1, db.opacity / 100); self.pip:Show()
    end
    local parts = {}
    if sample then parts[#parts + 1] = "PREVIEW" end
    if data.capped then parts[#parts + 1] = "Maximum level"
    elseif maxXP > 0 then
        if db.showXP then parts[#parts + 1] = string.format("XP %.1f%%", fraction * 100) end
        if db.showValues then parts[#parts + 1] = string.format("%.0f / %.0f", data.xp, maxXP) end
        if db.showRested then parts[#parts + 1] = restedKnown and string.format("Rested %.1f%%", rested / maxXP * 100) or "Rested unavailable" end
        if db.showQuests then
            local value = db.questFormat == "value" and string.format("%.0f XP", quests)
                or db.questFormat == "both" and string.format("%.1f%% (%.0f XP)", quests / maxXP * 100, quests)
                or string.format("%.1f%%", quests / maxXP * 100)
            parts[#parts + 1] = "Quest log " .. (known and "+" or ">=") .. value .. (known and "" or " (incomplete)")
        end
    end
    if data.disabled then parts[#parts + 1] = "XP locked" end
    self.text:SetText(table.concat(parts, db.separator == "dot" and "  ·  " or "  -  ")); self:RenderSession(); self.frame:Show()
end
