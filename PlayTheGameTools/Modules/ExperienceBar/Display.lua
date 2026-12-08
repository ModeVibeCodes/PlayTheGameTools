local _, addon = ...
local M = addon.EnhancedExperienceBar
if not M then return end
local FLAT = "Interface\\Buttons\\WHITE8X8"
-- Blizzard look: Forever's own experience bar (Blizzard_StatusTrackingBar,
-- Camelot constants and Mainline templates). The container is 17 px tall; the
-- bar sits at (1, 2) inside it, 3 px narrower and 14 px tall; the rested
-- forecast is 11 px tall from the bar's bottom; 19 dividers (3x10) split the
-- container into 20 segments. The frame art shows a slim edge around the bar.
local NATIVE = {height = 17, barX = 1, barY = 2, inset = 3, barHeight = 14, forecastHeight = 11,
    segments = 20, fontSize = 10,
    frame = "UI-HUD-ExperienceBar-Frame", background = "UI-HUD-ExperienceBar-Background",
    divider = "ui-hud-experiencebar-divider", pip = "UI-HUD-ExperienceBar-Frame-Pip",
    fill = "UI-HUD-ExperienceBar-Fill-Experience", restedFill = "UI-HUD-ExperienceBar-Fill-Rested",
    forecast = "UI-HUD-ExperienceBar-Fill-Prediction"}
M.NATIVE = NATIVE
-- How far the frame art reaches past the bar: 1.5 px at the ends, where its
-- rounded caps meet the bar's own rounded ends without a gap, and 0.5 px
-- above and below (the bar's background art is see-through at its top and
-- bottom, so more of the frame shows there than this).
local ART_EDGE_X, ART_EDGE_Y = 1.5, 0.5
function M:IsBlizzardLook() return self.db.barLook == "blizzard" end
-- The Blizzard look's height over Blizzard's 17 px: its art and bar
-- rectangle grow by this much vertically; widths are unchanged.
function M:NativeScale(db) return (db or self.db).blizzardHeight / NATIVE.height end
-- The height key the Height control edits for the current look.
function M:HeightKey() return self:IsBlizzardLook() and "blizzardHeight" or "height" end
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
    self.levelText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    -- Establish native geometry before registering an owned frame.
    f:Show()
    local PM = addon.PositionManager
    local ok, reason = PM:RegisterElement(self.id, f, {moduleId = self.id,
        defaultPosition = {target = "screen", placement = "center", x = 0, y = -300},
        canDrag = function() return self.active == true end,
        onStyleChanged = function() self:ApplyAppearance() end})
    assert(ok, "Play The Game Tools: experience position registration failed: " .. tostring(reason))
    -- The bar's size, look and texts are edited on its Layout Style card.
    local element = PM.elements[self.id]
    element.styleGroups = self:StyleGroups()
    element.onLayoutReset = function() self:ResetStyle() end
    self:ApplyAppearance(); f:Hide()
end

-- Layout Style card groups. Only the first starts open.
local TEXTURES = {{id = "default", label = "Play The Game Tools Default"}, {id = "flat", label = "Flat"},
    {id = "blizzardXP", label = "Blizzard experience bar"}, {id = "blizzardStatus", label = "Blizzard status bar"}}
local LOOKS = {{id = "ptg", label = "Play The Game"}, {id = "blizzard", label = "Blizzard"}}
local POSITION_CHOICES = {
    {id = "insideLeft", label = "Inside, left"}, {id = "insideCenter", label = "Inside, centre"}, {id = "insideRight", label = "Inside, right"},
    {id = "aboveLeft", label = "Above, left"}, {id = "aboveCenter", label = "Above, centre"}, {id = "aboveRight", label = "Above, right"},
    {id = "belowLeft", label = "Below, left"}, {id = "belowCenter", label = "Below, centre"}, {id = "belowRight", label = "Below, right"}}
M.POSITION_CHOICES = POSITION_CHOICES
-- The three texts and the settings each one reads.
local TEXTS = {
    {field = "text", title = "Bar text", font = "font", media = "fontMedia", size = "fontSize", outline = "outline",
        color = "textColor", opacity = "textOpacity", position = "textPosition", x = "textX", y = "textOffset"},
    {field = "sessionText", title = "Session text", font = "sessionFont", media = "sessionFontMedia", size = "sessionFontSize",
        outline = "sessionOutline", color = "sessionTextColor", opacity = "sessionOpacity", position = "sessionPosition",
        x = "sessionX", y = "sessionY"},
    {field = "levelText", title = "Time this level", font = "levelFont", media = "levelFontMedia", size = "levelFontSize",
        outline = "levelOutline", color = "levelTextColor", opacity = "levelOpacity", position = "levelPosition",
        x = "levelX", y = "levelY"}}
M.TEXTS = TEXTS
function M:StyleGroups()
    local function Get(key) return function() return self.db[key] end end
    local function Set(key) return function(value) self:SetOption(key, value) end end
    local function Slider(key, label, suffix)
        local r = M.ranges[key]
        return {kind = "slider", label = label, min = r[1], max = r[2], step = r[3], suffix = suffix, get = Get(key), set = Set(key)}
    end
    local function Select(key, label, choices) return {kind = "select", label = label, choices = choices, get = Get(key), set = Set(key)} end
    local function Color(key, label) return {kind = "color", label = label, get = Get(key), set = Set(key)} end
    local function Toggle(key, label) return {kind = "toggle", label = label, get = Get(key), set = Set(key)} end
    local function Textures()
        local out = {}
        for _, choice in ipairs(TEXTURES) do out[#out + 1] = choice end
        for _, bar in ipairs(addon.Media:GetStatusBars()) do
            if bar.key ~= "default" then out[#out + 1] = {id = bar.key, label = bar.label} end
        end
        return out
    end
    local function Fonts()
        local out = {}
        for _, font in ipairs(addon.Media:GetFonts()) do out[#out + 1] = {id = font.key, label = font.label} end
        return out
    end
    -- A font is saved as font ("game"/"chat") plus its shared-media name.
    local function FontRow(spec)
        return {kind = "select", label = "Font", choices = Fonts,
            get = function()
                local media = self.db[spec.media]
                return media ~= "" and ("media:" .. media) or self.db[spec.font]
            end,
            set = function(id)
                if type(id) ~= "string" then return end
                if id:sub(1, 6) == "media:" then self:SetOptions({[spec.font] = "game", [spec.media] = id:sub(7)})
                else self:SetOptions({[spec.font] = id, [spec.media] = ""}) end
            end}
    end
    local groups = {{title = "Bar", rows = {
        Select("barLook", "Look", LOOKS),
        Slider("width", "Width"),
        -- Each look keeps its own height; the row edits the current one.
        {kind = "slider", label = "Height", min = M.ranges.height[1], max = M.ranges.height[2], step = 1,
            get = function() return self.db[self:HeightKey()] end,
            set = function(value) self:SetOption(self:HeightKey(), value) end},
        Select("barTexture", "Texture", Textures)}},
        -- Colours fold separately so the open Bar group stays short.
        {title = "Bar colours", rows = {
        Toggle("nativeColors", "Blizzard colours"),
        Color("normalColor", "XP colour"), Color("restedColor", "Rested colour"),
        Color("restedOverlayColor", "Rested overlay"), Slider("restedOpacity", "Rested opacity", "%"),
        Color("questColor", "Quest overlay"), Slider("questOpacity", "Quest opacity", "%"),
        Color("backgroundColor", "Background colour"), Color("borderColor", "Border colour")}}}
    for _, spec in ipairs(TEXTS) do
        local rows = {Select(spec.position, "Position", POSITION_CHOICES), Slider(spec.x, "X offset"), Slider(spec.y, "Y offset"),
            FontRow(spec), Slider(spec.size, "Size"), Toggle(spec.outline, "Outline"), Color(spec.color, "Colour"),
            Slider(spec.opacity, "Opacity", "%")}
        -- In the Blizzard look the bar text can keep Blizzard's own font.
        if spec.field == "text" then rows[#rows + 1] = Toggle("nativeText", "Blizzard text") end
        groups[#groups + 1] = {title = spec.title, rows = rows}
    end
    return groups
end

-- Puts one text at its place: inside the bar (as wide as the bar, justified
-- to its side) or outside it (its own width, GAP px from the edge). `stack`
-- is a text at the same outside place to sit beyond instead of the bar;
-- `overhang` is how far frame art reaches past the bar's edges.
local PAD, GAP = 4, 3
local function PlaceText(text, frame, place, x, y, width, stack, overhang)
    local where, side = place[1], place[2]
    local suffix = side == "CENTER" and "" or side
    text:ClearAllPoints(); text:SetJustifyH(side)
    if where == "inside" then
        text:SetWidth(math.max(1, width - PAD * 2))
        text:SetPoint(side, frame, side, (side == "LEFT" and PAD or side == "RIGHT" and -PAD or 0) + x, y)
        return
    end
    text:SetWidth(0)
    local above = where == "above"
    text:SetPoint((above and "BOTTOM" or "TOP") .. suffix, stack or frame, (above and "TOP" or "BOTTOM") .. suffix,
        x, (above and 1 or -1) * (GAP + (stack and 0 or overhang or 0)) + y)
end
-- Frame art, background and dividers for the Blizzard look; hidden otherwise.
function M:ApplyBlizzardLook(db, background)
    local f, native = self.frame, self:IsBlizzardLook()
    local alpha = db.opacity / 100
    self.frameArt:SetShown(false); self.pip:Hide(); self.artOverhang = 0
    for _, divider in ipairs(self.dividers) do divider:SetShown(false) end
    self.background:ClearAllPoints()
    if not native then
        self.background:SetAllPoints(); addon.Media:PaintSurface(self.background, db.backgroundColor, alpha, self.id)
        return
    end
    local width, k = db.width, self:NativeScale(db)
    self.background:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", NATIVE.barX, NATIVE.barY * k)
    self.background:SetSize(width - NATIVE.inset, NATIVE.barHeight * k)
    if Atlas(self.background, NATIVE.background) then self.background:SetVertexColor(1, 1, 1, alpha)
    else addon.Media:PaintSurface(self.background, db.backgroundColor, alpha, self.id) end
    -- The frame art sits behind the bar rectangle, which covers its middle,
    -- so only the part reaching past the bar shows: ART_EDGE_X px at the ends
    -- and ART_EDGE_Y px above and below, a slim border at any width and
    -- height. Sizing it from the atlas (its reported width over the container,
    -- or its height stretched over the container) left it short of the bar's
    -- ends or drew a thick rim.
    if Atlas(self.frameArt, NATIVE.frame) then
        self.frameArt:ClearAllPoints()
        self.frameArt:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", NATIVE.barX - ART_EDGE_X, NATIVE.barY * k - ART_EDGE_Y)
        self.frameArt:SetSize(width - NATIVE.inset + ART_EDGE_X * 2, NATIVE.barHeight * k + ART_EDGE_Y * 2)
        -- Past the container's top (the bar is k px below it); the bottom has 2k.
        if background then self.artOverhang = math.max(0, ART_EDGE_Y - (NATIVE.height - NATIVE.barY - NATIVE.barHeight) * k) end
        self.frameArt:SetVertexColor(1, 1, 1, alpha); self.frameArt:SetShown(background)
    end
    local dividerAtlas = AtlasInfo(NATIVE.divider) and NATIVE.divider
    for i, divider in ipairs(self.dividers) do
        if not (dividerAtlas and Atlas(divider, dividerAtlas)) then divider:SetColorTexture(0, 0, 0, 0.75) end
        divider:SetVertexColor(1, 1, 1, alpha)
        divider:ClearAllPoints()
        -- Whole pixels, like PixelUtil.SetPoint on Blizzard's dividers.
        divider:SetPoint("LEFT", f, "LEFT", math.floor(width / NATIVE.segments * i + 0.5), 0)
        divider:SetSize(3, 10 * k); divider:Show()
    end
end
function M:ApplyAppearance()
    if not self.frame or not self:CanConfigure() then return end
    addon.PositionManager:StopDragging(self.id)
    -- Layout's Style card: Text size scales both texts; Background hides the fill behind the bar and its border.
    local db, f = addon.PositionManager:StyleView(self.id, self.db, {text = {"fontSize", "sessionFontSize", "levelFontSize"}}), self.frame
    local background, native = db.layoutBackground ~= false, self:IsBlizzardLook()
    -- Each look has its own height; the Blizzard look starts at Blizzard's 17 px.
    f:SetSize(db.width, native and db.blizzardHeight or db.height); f:SetScale(db.scale / 100); f:SetAlpha(1)
    addon.Media:ApplyBackdrop(f,{edgeFile = FLAT, edgeSize = 1},"enhancedExperienceBar")
    f:SetBackdropBorderColor(db.borderColor[1], db.borderColor[2], db.borderColor[3], background and not native and db.opacity / 100 or 0)
    self:ApplyBlizzardLook(db, background)
    self.background:SetShown(background)
    for _, spec in ipairs(TEXTS) do
        local text, size, flags = self[spec.field], db[spec.size], db[spec.outline] and "OUTLINE" or ""
        local font = addon.Media:GetDisplayFont({font = db[spec.font], fontMedia = db[spec.media]}, false, self.id)
        if not text:SetFont(font, size, flags) then text:SetFont(GameFontHighlight:GetFont(), size, flags) end
        text:SetTextColor(unpack(db[spec.color])); text:SetAlpha(db[spec.opacity] / 100)
    end
    if native and db.nativeText then
        -- Blizzard's bar text: TextStatusBarText (Friz Quadrata 10, outlined,
        -- white), 1 px up. Layout's Text size still scales it.
        local object = _G.TextStatusBarText or _G.SystemFont_Outline_Small
        local path = object and M.Read(object.GetFont, object)
        local size = addon.PositionManager:StyleFontSize(self.id, NATIVE.fontSize)
        if type(path) ~= "string" or not self.text:SetFont(path, size, "OUTLINE") then
            self.text:SetFont(GameFontHighlight:GetFont(), size, "OUTLINE")
        end
        self.text:SetTextColor(1, 1, 1)
    end
    -- Session and time this level at the same outside place sit one beyond
    -- the other, time this level nearer the bar (it was the first line).
    local P = M.POSITIONS
    local stack = db.sessionPosition == db.levelPosition and P[db.sessionPosition][1] ~= "inside"
        and db.showLevelTime and self.levelText or nil
    PlaceText(self.text, f, P[db.textPosition], db.textX, db.textOffset + (native and 1 or 0), db.width)
    local overhang = native and self.artOverhang or 0
    PlaceText(self.levelText, f, P[db.levelPosition], db.levelX, db.levelY, db.width, nil, overhang)
    PlaceText(self.sessionText, f, P[db.sessionPosition], db.sessionX, db.sessionY, db.width, stack, overhang)
    self.levelIconSize = db.levelFontSize + 2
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
-- Two texts, each placed on its own: time played at this level, and session
-- time with XP per hour. Each hides when its switches are off.
function M:RenderSession()
    if not self.sessionText then return end
    local parts, db = {}, self.db
    local level = db.showLevelTime and self:LevelSeconds()
    self.levelText:SetText(db.showLevelTime and (self:ClassIcon(self.levelIconSize or db.levelFontSize + 2)
        .. "Time this level: " .. (level and Clock(level) or "--:--:--")) or "")
    self.levelText:SetShown(self.active and db.showLevelTime)
    local seconds = math.max(0, GetTime() - (self.sessionStart or GetTime()))
    if db.showSession then
        parts[#parts + 1] = string.format("Session: %02d:%02d:%02d", math.floor(seconds / 3600), math.floor(seconds / 60) % 60, math.floor(seconds) % 60)
    end
    if db.showRate then parts[#parts + 1] = string.format("%s%.0f XP/hr", self.sessionIncomplete and "~" or "", seconds > 0 and self.sessionXP * 3600 / seconds or 0) end
    self.sessionText:SetText(table.concat(parts, db.sessionSeparator == "dot" and "  ·  " or "  -  "))
    self.sessionText:SetShown(self.active and #parts > 0)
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
    -- look uses the native bar rectangle and an 11 px rested forecast, both
    -- grown with its height.
    local k = native and self:NativeScale(db) or 1
    local x, y, width, height = 1, 1, db.width - 2, db.height - 2
    if native then x, y, width, height = NATIVE.barX, NATIVE.barY * k, db.width - NATIVE.inset, NATIVE.barHeight * k end
    local forecastHeight = native and NATIVE.forecastHeight * k or height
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
        self.pip:SetSize(10, 14 * k); self.pip:SetVertexColor(1, 1, 1, db.opacity / 100); self.pip:Show()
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
