local _, addon = ...
local W, T = addon.ConfigWidgets, addon.InterfaceTheme
local Motion = addon.Motion

-- The settings sidebar: Home at the top, then each group (Core/Categories.lua)
-- as its icon and name flush left with its modules indented below, joined by
-- faint branch lines, and Settings pinned at the bottom.
--
-- Folding follows two rules:
--   * the faint plus on a group folds or unfolds that group, nothing else;
--   * a group's name shows only that group (every other group folds); clicking
--     the same name again unfolds them all.
-- Picking a module never folds anything; search or a direct link unfolds the
-- group it lands in. Folds last for the session (addon.navigationFolds), are
-- never saved, and animations always start from that state, never from what a
-- half-finished animation shows on screen.

local ROW_H, ROW_STEP = 24, 25                -- module rows, 1 unit apart
local HEAD_H, HEAD_GAP, GROUP_GAP = 22, 1, 4  -- group heads and the space between groups
local ICON, ICON_X = 16, 1                    -- icons sit flush left; their centre is x = 9
local TRUNK_CENTER = ICON_X + ICON / 2       -- the trunk is centred under the icon (x = 9)
local TRUNK_TOP = HEAD_H / 2 + ICON / 2 - 1    -- it starts just under the glyph, inside the icon's empty foot
local GROUP_NAME_X, NAME_X = 24, 42           -- group names follow the icon; module names are indented
local BRANCH_LENGTH = 16.5                    -- from the trunk toward the name (65% of the first build's)
local MARK, MARK_RIGHT = 9, 10                -- the on/off socket
local FOLD = 20                               -- the plus's hit area; centred on the socket column
local FOLD_RIGHT = MARK_RIGHT + MARK / 2 - FOLD / 2
local OPEN_TIME, RETRACT_TIME, STAGGER = 0.2, 0.1, 0.05

local N = {}
addon.Navigation = N

local function Clamp(value) return math.max(0, math.min(1, value)) end
local function Mix(a, b, f) return { a[1] * f + b[1] * (1 - f), a[2] * f + b[2] * (1 - f), a[3] * f + b[3] * (1 - f), 1 } end
local function Tint(texture, color, alpha) texture:SetVertexColor(color[1], color[2], color[3], alpha or color[4] or 1) end
local function Solid(texture, color, alpha) texture:SetColorTexture(color[1], color[2], color[3], alpha or color[4] or 1) end

-- Line thickness: one whole physical pixel in this frame's units, never
-- less. A line thinner than a pixel is rounded away by the client's pixel
-- snapping and simply does not draw, so the faint lines went missing at
-- fractional UI scales. PixelUtil.GetNearestPixelSize (Blizzard_SharedXML,
-- also in Forever) rounds to whole pixels with a one-pixel minimum.
local function PixelSize(frame)
    local scale = frame.GetEffectiveScale and frame:GetEffectiveScale() or 1
    if (issecretvalue and issecretvalue(scale)) or type(scale) ~= "number" or scale <= 0 then scale = 1 end
    if PixelUtil and PixelUtil.GetNearestPixelSize then
        local ok, size = pcall(PixelUtil.GetNearestPixelSize, 1, scale, 1)
        if ok and not (issecretvalue and issecretvalue(size)) and type(size) == "number" and size > 0 then return size end
    end
    local factor = 1
    if PixelUtil and PixelUtil.GetPixelToUIUnitFactor then
        local ok, value = pcall(PixelUtil.GetPixelToUIUnitFactor)
        if ok and not (issecretvalue and issecretvalue(value)) and type(value) == "number" and value > 0 then factor = value end
    end
    return factor / scale
end

local function Label(parent, size)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    addon.Media:BindInterfaceFont(text, GameFontHighlight, size)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    W.CrispText(text)
    return text
end

local function Icon(parent, key, size)
    local texture = parent:CreateTexture(nil, "ARTWORK")
    texture:SetSize(size, size)
    addon.Media:ApplyTexture(texture, key)
    return texture
end

-- The on/off marker: an empty socket when off, a set gem when on.
local function Socket(parent, size)
    size = size or MARK
    local socket = CreateFrame("Frame", nil, parent)
    socket:SetSize(size, size)
    socket.glow = socket:CreateTexture(nil, "BACKGROUND")
    socket.glow:SetPoint("CENTER"); socket.glow:SetSize(size * 2, size * 2)
    socket.well = socket:CreateTexture(nil, "BORDER"); socket.well:SetAllPoints()
    socket.rim = socket:CreateTexture(nil, "ARTWORK"); socket.rim:SetAllPoints()
    socket.gem = socket:CreateTexture(nil, "ARTWORK", nil, 1)
    socket.gem:SetPoint("CENTER"); socket.gem:SetSize(size, size)
    socket.glint = socket:CreateTexture(nil, "OVERLAY"); socket.glint:SetAllPoints(socket.gem)
    for key, name in pairs({ glow = "NavGemGlow", well = "NavSocketWell", rim = "NavSocketRim", gem = "NavGem", glint = "NavGemGlint" }) do
        addon.Media:ApplyTexture(socket[key], name)
    end
    function socket:SetOn(on)
        self.on = on == true
        Tint(self.well, { 0.02, 0.018, 0.015 }, 1)
        if self.on then Tint(self.rim, Mix(T.enabled, { 0, 0, 0 }, 0.45), 1) else Tint(self.rim, T.off, 0.9) end
        Tint(self.gem, T.enabled, 1)
        Tint(self.glint, { 1, 1, 1 }, 0.85)
        Tint(self.glow, T.enabled, 0.35)
        self.gem:SetShown(self.on); self.glint:SetShown(self.on); self.glow:SetShown(self.on)
    end
    -- Switching on sets the gem: it drops in from larger and settles.
    function socket:Set(key)
        Motion:Start(key, { duration = 0.32, ease = Motion.OutQuint, update = function(p)
            local scaled = size * (1.8 - 0.8 * p)
            self.gem:SetSize(scaled, scaled)
            Tint(self.glow, T.enabled, 0.35 + 0.5 * (1 - p))
        end, done = function() self.gem:SetSize(size, size); Tint(self.glow, T.enabled, 0.35) end })
    end
    return socket
end
N.Socket = Socket

-- A plain sidebar row with an icon in the gutter (Home, Settings).
local function PageRow(parent, label, iconKey, height)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(height)
    row:RegisterForClicks("LeftButtonUp")
    row.icon = Icon(row, iconKey, ICON)
    row.icon:SetPoint("LEFT", ICON_X, 0)
    row.label = Label(row, T.fontSize.body)
    row.label:SetPoint("LEFT", GROUP_NAME_X, 0); row.label:SetPoint("RIGHT", -8, 0)
    row.label:SetText(label)
    row:SetScript("OnEnter", function(self) self.hovered = true; if self.Paint then self:Paint() end end)
    row:SetScript("OnLeave", function(self) self.hovered = false; if self.Paint then self:Paint() end end)
    return row
end

-- parent: the sidebar frame. select(id) opens a page. Returns the navigation.
function addon:CreateNavigation(parent, select)
    local nav = { groups = {}, rows = {}, buttons = {}, selected = nil }
    addon.navigationFolds = addon.navigationFolds or {}
    local folds = addon.navigationFolds
    local line = T.navLine or { 1, 1, 1, 0.08 }
    -- The active group (it holds the open module, or it is the only group
    -- left open) draws its lines at full strength; the rest stay fainter.
    local lineActive = T.navLineActive or line
    local function Active(group)
        if group.selIndex then return true end
        if not group.open then return false end
        for _, other in ipairs(nav.groups) do
            if other ~= group and other.open then return false end
        end
        return true
    end
    local function Base(group) return Active(group) and lineActive or line end
    local lit = T.navLit or T.primary
    local rest = Mix(T.text, T.background, 0.78)

    -- Settings, pinned at the bottom under a hairline.
    local settings = PageRow(parent, "Settings", "NavSettings", 30)
    settings:SetPoint("BOTTOMLEFT"); settings:SetPoint("BOTTOMRIGHT")
    settings:SetScript("OnClick", function() select("globalSettings") end)
    local footer = W.Fill(parent, T.line, "ARTWORK")
    footer:ClearAllPoints(); footer:SetPoint("BOTTOMLEFT", 0, 30 + 6); footer:SetPoint("BOTTOMRIGHT", 0, 30 + 6); footer:SetHeight(1)
    nav.settings, nav.footer = settings, footer
    nav.buttons.globalSettings = settings

    -- The list scrolls when it must; a thin thumb sits in a narrow gutter.
    local scroll = CreateFrame("ScrollFrame", nil, parent)
    scroll:SetPoint("TOPLEFT"); scroll:SetPoint("BOTTOMRIGHT", settings, "TOPRIGHT", -8, 12)
    scroll:EnableMouseWheel(true)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(200, 1)
    scroll:SetScrollChild(content)
    local bar = CreateFrame("Slider", nil, parent)
    bar:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", 6, -2); bar:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", 6, 2)
    bar:SetWidth(3); bar:SetOrientation("VERTICAL"); bar:SetValueStep(ROW_STEP)
    W.ScrollThumb(bar, 40)
    bar:SetMinMaxValues(0, 0); bar:SetValue(0)
    bar:SetScript("OnValueChanged", function(_, value) scroll:SetVerticalScroll(value) end)
    local function Wheel(_, delta) bar:SetValue(bar:GetValue() - delta * ROW_STEP * 2) end
    scroll:SetScript("OnMouseWheel", Wheel)
    content:EnableMouseWheel(true); content:SetScript("OnMouseWheel", Wheel)
    nav.scroll, nav.content, nav.scrollbar = scroll, content, bar

    local home = PageRow(content, "Home", "NavHome", ROW_H)
    home:SetPoint("TOPLEFT"); home:SetPoint("TOPRIGHT")
    home:SetScript("OnClick", function() select("home") end)
    nav.home = home
    nav.buttons.home = home

    local function PaintPageRow(row, id)
        local selected = nav.selected == id
        Tint(row.icon, selected and T.primary or T.secondary)
        local color = selected and T.highlight or (row.hovered and T.text or rest)
        row.label:SetTextColor(color[1], color[2], color[3], 1)
    end
    function home:Paint() PaintPageRow(self, "home") end
    function settings:Paint() PaintPageRow(self, "globalSettings") end

    -- Every line is a plain colour texture exactly one physical pixel thick
    -- (PixelSize), so a trunk piece, a branch and an elbow share one weight.
    -- Pixel snapping is off on purpose: snapping rounds each edge on its own,
    -- and a one-pixel line at a fractional position could round to no width
    -- and vanish (the centred trunk did, in game). Unsnapped, a one-pixel-wide
    -- solid quad always covers exactly one pixel column wherever it sits, and
    -- a plain colour has nothing to blur.
    local function LineTexture(parent, layer)
        local texture = parent:CreateTexture(nil, layer or "BORDER")
        if texture.SetSnapToPixelGrid then texture:SetSnapToPixelGrid(false) end
        if texture.SetTexelSnappingBias then texture:SetTexelSnappingBias(0) end
        Solid(texture, line)
        return texture
    end

    -- Line geometry, in whole pixels (px is one physical pixel). Pieces butt
    -- together and never overlap: two translucent lines drawn over the same
    -- pixel read brighter, which showed as a knot at every join.
    --   up     the trunk from the row's top down through the junction pixel
    --   branch from beside the trunk out toward the name, at the centre line
    --   down   the trunk from under the junction to the next row (not the last row)
    -- The junction pixel belongs to the trunk, so a gold path running past a
    -- faint branch stays unbroken; the branch starts one pixel to the right.
    --   soft   the last row only: one diagonal pixel that rounds the elbow. Its
    --          trunk stops two pixels short and its branch starts two pixels in.
    local function Geometry(row)
        local px, center = nav.px, ROW_H / 2
        local x = nav.trunkX
        local g = { center = center }
        if row.last then
            g.up = center - 2 * px
            g.branchX, g.branch = x + 2 * px, BRANCH_LENGTH - 2 * px
        else
            g.up = center + px
            g.branchX, g.branch = x + px, BRANCH_LENGTH - px
            g.down = ROW_STEP - center - px
        end
        return g
    end
    local function PlaceRow(row)
        local px, x, g = nav.px, nav.trunkX, Geometry(row)
        row.up:ClearAllPoints(); row.up:SetPoint("TOPLEFT", x, 0)
        row.branch:ClearAllPoints(); row.branch:SetPoint("TOPLEFT", g.branchX, -g.center)
        if row.down then row.down:ClearAllPoints(); row.down:SetPoint("TOPLEFT", x, -(g.center + px)) end
        if row.soft then
            row.soft:ClearAllPoints(); row.soft:SetPoint("TOPLEFT", x + px, -(g.center - px)); row.soft:SetSize(px, px)
        end
        row.geometry = g
    end

    -- Sizes one module row's lines for its draw-in state. vertical and branch
    -- run 0..1 (how much of each line is drawn); fade fades the name and
    -- socket. Lit segments scale with the selection's own draw-in.
    local function DrawRow(row)
        local px, g = nav.px, row.geometry
        local vertical, branch = row.drawVertical or 1, row.drawBranch or 1
        local litUp, litDown, litBranch = row.litUp or 1, row.litDown or 1, row.litBranch or 1
        row.up:SetSize(px, math.max(0.001, g.up * vertical * litUp))
        if row.down then row.down:SetSize(px, math.max(0.001, g.down * vertical * litDown)) end
        row.branch:SetSize(math.max(0.001, g.branch * branch * litBranch), px)
        if row.soft then row.soft:SetShown(vertical * litUp >= 1 and branch * litBranch > 0) end
        row.label:SetAlpha(row.fade or 1)
        row.socket:SetAlpha(row.fade or 1)
    end

    local function ModuleRow(group, id, index, count)
        local module = addon.modules[id]
        local row = CreateFrame("Button", nil, group.body)
        row:SetHeight(ROW_H)
        row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_STEP); row:SetPoint("TOPRIGHT", 0, -(index - 1) * ROW_STEP)
        row:RegisterForClicks("LeftButtonUp")
        row.id, row.module, row.group, row.index, row.last = id, module, group, index, index == count
        row.label = Label(row, T.fontSize.body)
        row.label:SetPoint("LEFT", NAME_X, 0); row.label:SetPoint("RIGHT", -(MARK_RIGHT + MARK + 8), 0)
        row.label:SetText(module.title)
        row.socket = Socket(row)
        row.socket:SetPoint("RIGHT", -MARK_RIGHT, 0)
        -- Lines (placed in whole pixels by PlaceRow): the trunk above the
        -- branch, the branch, and the trunk below it; the last row ends the
        -- trunk in a softened elbow instead.
        row.up, row.branch = LineTexture(row), LineTexture(row)
        if row.last then row.soft = LineTexture(row) else row.down = LineTexture(row) end
        row:SetScript("OnClick", function() select(id) end)
        row:SetScript("OnEnter", function(self) self.hovered = true; nav:PaintRow(self) end)
        row:SetScript("OnLeave", function(self) self.hovered = false; nav:PaintRow(self) end)
        row.on = module.enabled == true
        row.socket:SetOn(row.on)
        nav.rows[id], nav.buttons[id] = row, row
        return row
    end

    function nav:PaintRow(row)
        local selected = self.selected == row.id
        local group = row.group
        local selIndex = group.selIndex
        local color = selected and T.highlight or (row.hovered and T.text) or (row.on and rest) or T.muted
        row.label:SetTextColor(color[1], color[2], color[3], 1)
        -- Lit path: the trunk from the group icon down to the open module, and its branch.
        local upLit = selIndex and row.index <= selIndex
        local downLit = selIndex and row.index < selIndex
        local base = Base(group)
        Solid(row.up, upLit and lit or base)
        if row.down then Solid(row.down, downLit and lit or base) end
        -- Hover tints a branch partway toward the lit colour.
        local branchColor = selected and lit or (row.hovered and { lit[1], lit[2], lit[3], 0.35 }) or base
        Solid(row.branch, branchColor)
        -- The elbow's corner pixel joins the trunk and branch: lit with the path.
        if row.soft then Solid(row.soft, upLit and lit or branchColor) end
    end

    local function Group(categoryID, ids)
        local category = addon.categories[categoryID]
        local group = { id = categoryID, category = category, rows = {}, ids = ids }
        group.open = not folds[categoryID]
        group.p = group.open and 1 or 0
        local block = CreateFrame("Frame", nil, content)
        block:SetPoint("LEFT"); block:SetPoint("RIGHT")
        group.block = block
        local head = CreateFrame("Frame", nil, block)
        head:SetPoint("TOPLEFT"); head:SetPoint("TOPRIGHT"); head:SetHeight(HEAD_H)
        group.head = head
        -- The group's name: icon and title. Clicking it shows only this group.
        local name = CreateFrame("Button", nil, head)
        name:SetPoint("TOPLEFT"); name:SetPoint("BOTTOMRIGHT", -(FOLD_RIGHT + FOLD + 2), 0)
        name:RegisterForClicks("LeftButtonUp")
        name.icon = Icon(name, category.icon or "NavUtility", ICON)
        name.icon:SetPoint("LEFT", ICON_X, 0)
        name.label = Label(name, T.fontSize.group)
        name.label:SetPoint("LEFT", GROUP_NAME_X, 0); name.label:SetPoint("RIGHT")
        name.label:SetText(category.title)
        name:SetScript("OnClick", function() nav:FocusGroup(categoryID) end)
        name:SetScript("OnEnter", function(self) self.hovered = true; nav:PaintGroup(group) end)
        name:SetScript("OnLeave", function(self) self.hovered = false; nav:PaintGroup(group) end)
        group.name = name
        -- The faint plus: folds or unfolds this group only, and spins when clicked.
        local fold = CreateFrame("Button", nil, head)
        fold:SetSize(FOLD, FOLD); fold:SetPoint("RIGHT", -FOLD_RIGHT, 0)
        fold:RegisterForClicks("LeftButtonUp")
        fold.plus = Icon(fold, "NavPlus", 8)
        fold.plus:SetPoint("CENTER")
        fold:SetScript("OnClick", function() nav:ToggleGroup(categoryID) end)
        fold:SetScript("OnEnter", function(self) self.hovered = true; nav:PaintGroup(group) end)
        fold:SetScript("OnLeave", function(self) self.hovered = false; nav:PaintGroup(group) end)
        group.fold = fold
        -- The trunk starts just under the icon.
        group.connector = LineTexture(head)
        -- Placed by Layout, centred under the icon in whole pixels.
        local body = CreateFrame("Frame", nil, block)
        body:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -HEAD_GAP); body:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT", 0, -HEAD_GAP)
        if body.SetClipsChildren then body:SetClipsChildren(true) end
        group.body = body
        group.full = #ids * ROW_STEP - (ROW_STEP - ROW_H)
        for index, id in ipairs(ids) do group.rows[index] = ModuleRow(group, id, index, #ids) end
        nav.groups[#nav.groups + 1] = group
        nav.groups[categoryID] = group
        return group
    end

    function nav:PaintGroup(group)
        local name, fold = group.name, group.fold
        local heading = T.heading
        if name.hovered then heading = T.highlight end
        name.label:SetTextColor(heading[1], heading[2], heading[3], 1)
        Tint(name.icon, group.selIndex and T.primary or T.secondary)
        Tint(fold.plus, T.text, fold.hovered and 0.8 or (group.open and 0.3 or 0.55))
        local connectorLit = group.selIndex ~= nil
        Solid(group.connector, connectorLit and lit or Base(group))
        group.connector:SetShown(group.p > 0)
    end

    -- Positions every group for the current open fractions (animated or not).
    function nav:Layout()
        local width = math.max(1, scroll:GetWidth())
        content:SetWidth(width)
        -- Re-place the lines whenever the pixel size changes (window scale,
        -- UI scale): the trunk's centre stays under the icon's centre.
        local px = PixelSize(content)
        if px ~= self.px then
            self.px, self.trunkX = px, TRUNK_CENTER - px / 2
            for _, group in ipairs(self.groups) do
                group.connector:ClearAllPoints(); group.connector:SetPoint("TOPLEFT", self.trunkX, -TRUNK_TOP)
                for _, row in ipairs(group.rows) do PlaceRow(row) end
            end
        end
        local y = ROW_STEP + GROUP_GAP
        for _, group in ipairs(self.groups) do
            local bodyHeight = group.full * group.p
            group.block:ClearAllPoints()
            group.block:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
            group.block:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -y)
            group.body:SetHeight(math.max(0.001, bodyHeight))
            group.body:SetShown(group.p > 0)
            local height = HEAD_H + HEAD_GAP + bodyHeight
            group.block:SetHeight(height)
            group.connector:SetSize(self.px, math.max(0.001, (HEAD_H - TRUNK_TOP + HEAD_GAP) * Clamp(group.connectorDraw or 1)))
            for _, row in ipairs(group.rows) do DrawRow(row) end
            y = y + height + GROUP_GAP
        end
        content:SetHeight(y)
        local range = math.max(0, y - math.max(1, scroll:GetHeight()))
        bar:SetMinMaxValues(0, range)
        bar:SetShown(range > 0)
        if bar:GetValue() > range then bar:SetValue(range) end
        self.contentHeight = y
    end

    -- Animates one group to its target state (group.open).
    local function Animate(group)
        local key = "navigation:" .. group.id
        local count = #group.rows
        if group.open then
            local duration = math.max(OPEN_TIME, STAGGER * (count - 1) + 0.31)
            Motion:Start(key, { duration = duration, ease = Motion.Linear, update = function(_, t)
                local now = t * duration
                group.p = Motion.OutCubic(Clamp(now / OPEN_TIME))
                group.connectorDraw = Clamp(now / 0.08)
                for index, row in ipairs(group.rows) do
                    local base = (index - 1) * STAGGER
                    row.drawVertical = Clamp((now - base) / 0.1)
                    row.drawBranch = Motion.OutQuint(Clamp((now - base - 0.05) / 0.16))
                    row.fade = Clamp((now - base - 0.09) / 0.13)
                end
                nav:Layout()
            end, done = function() nav:PaintGroup(group) end })
        else
            local duration = RETRACT_TIME + OPEN_TIME
            Motion:Start(key, { duration = duration, ease = Motion.Linear, update = function(_, t)
                local now = t * duration
                local retract = 1 - Clamp(now / RETRACT_TIME)
                for _, row in ipairs(group.rows) do row.drawBranch = retract; row.fade = retract end
                group.p = 1 - Motion.OutCubic(Clamp((now - RETRACT_TIME) / OPEN_TIME))
                nav:Layout()
            end, done = function()
                for _, row in ipairs(group.rows) do row.drawBranch, row.fade, row.drawVertical = 1, 1, 1 end
                group.p = 0
                nav:Layout(); nav:PaintGroup(group)
            end })
        end
        nav:PaintGroup(group)
    end

    -- Sets each group's target from the saved folds; animates only real changes.
    local function Apply(animate)
        for _, group in ipairs(nav.groups) do
            local open = not folds[group.id]
            if open ~= group.open then
                group.open = open
                if animate then Animate(group)
                else
                    Motion:Finish("navigation:" .. group.id)
                    group.p = open and 1 or 0
                end
            end
        end
        -- Which group is active can change with the folds: repaint every line.
        nav:Refresh()
        nav:Layout()
    end

    -- The plus: this group only.
    function nav:ToggleGroup(id)
        folds[id] = not folds[id] or nil
        local group = self.groups[id]
        if group and group.fold.plus.SetRotation then
            local plus = group.fold.plus
            Motion:Start("navigation:spin:" .. id, { duration = 0.45, ease = Motion.OutQuint,
                update = function(p) plus:SetRotation(-math.pi * p) end, done = function() plus:SetRotation(0) end })
        end
        Apply(true)
    end

    -- A group's name: show only this group, or, when it already stands
    -- alone, unfold every group again.
    function nav:FocusGroup(id)
        local alone = not folds[id]
        for _, group in ipairs(self.groups) do
            if group.id ~= id and not folds[group.id] then alone = false end
        end
        for _, group in ipairs(self.groups) do
            if alone then folds[group.id] = nil
            else folds[group.id] = (group.id ~= id) or nil end
        end
        Apply(true)
    end

    -- Unfolds the group that holds a page, so search and links never land
    -- inside a folded group.
    function nav:Reveal(id)
        local row = self.rows[id]
        if row and folds[row.group.id] then
            folds[row.group.id] = nil
            Apply(true)
        end
        -- Keep the row inside the visible list.
        local offset
        if id == "home" then offset = 0
        elseif row then
            local y = ROW_STEP + GROUP_GAP
            for _, group in ipairs(self.groups) do
                if group == row.group then offset = y + HEAD_H + HEAD_GAP + (row.index - 1) * ROW_STEP; break end
                y = y + HEAD_H + HEAD_GAP + group.full * (folds[group.id] and 0 or 1) + GROUP_GAP
            end
        end
        if offset then
            local value, visible = bar:GetValue(), scroll:GetHeight()
            if offset < value then bar:SetValue(offset)
            elseif offset + ROW_H > value + visible then bar:SetValue(offset + ROW_H - visible) end
        end
    end

    -- Marks the open page. A new module selection lights its path from the
    -- group icon down to its branch.
    function nav:SetSelected(id)
        local previous = self.selected
        self.selected = id
        for _, group in ipairs(self.groups) do
            group.selIndex = nil
            for index, row in ipairs(group.rows) do
                if row.id == id then group.selIndex = index end
            end
        end
        local row = self.rows[id]
        if row and previous ~= id then
            local group = row.group
            local selIndex = group.selIndex
            Motion:Start("navigation:lit", { duration = 0.06 + STAGGER * selIndex + 0.25, ease = Motion.Linear, update = function(_, t)
                local now = t * (0.06 + STAGGER * selIndex + 0.25)
                group.connectorDraw = Clamp(now / 0.06)
                for index, each in ipairs(group.rows) do
                    local base = 0.06 + (index - 1) * STAGGER * 0.9
                    if index < selIndex then
                        each.litUp = Clamp((now - base) / 0.09); each.litDown = each.litUp; each.litBranch = 1
                    elseif index == selIndex then
                        each.litUp = Clamp((now - base) / 0.09); each.litDown = 1
                        each.litBranch = Motion.OutQuint(Clamp((now - base - 0.05) / 0.2))
                    else
                        each.litUp, each.litDown, each.litBranch = 1, 1, 1
                    end
                end
                nav:Layout()
            end, done = function()
                for _, group2 in ipairs(nav.groups) do
                    group2.connectorDraw = 1
                    for _, each in ipairs(group2.rows) do each.litUp, each.litDown, each.litBranch = 1, 1, 1 end
                end
                nav:Layout()
            end })
        end
        self:Refresh()
    end

    -- Colours, socket states and lit path; animates a socket that just turned on.
    function nav:Refresh()
        for _, group in ipairs(self.groups) do
            for _, row in ipairs(group.rows) do
                local on = row.module.enabled == true
                if on ~= row.on then
                    row.on = on
                    row.socket:SetOn(on)
                    if on then row.socket:Set("navigation:set:" .. row.id) end
                end
                self:PaintRow(row)
            end
            self:PaintGroup(group)
        end
        home:Paint(); settings:Paint()
    end

    for _, categoryID in ipairs(addon.categoryOrder) do
        local ids = {}
        for _, id in ipairs(addon:ListedConfigPages()) do
            if addon.modules[id].category == categoryID then ids[#ids + 1] = id end
        end
        if #ids > 0 then Group(categoryID, ids) end
    end
    scroll:SetScript("OnSizeChanged", function() nav:Layout() end)
    nav:Layout()
    nav:Refresh()
    return nav
end
