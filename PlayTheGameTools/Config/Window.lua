local _, addon = ...
local W, T = addon.ConfigWidgets, addon.InterfaceTheme
local WINDOW_WIDTH, WINDOW_HEIGHT = 960, 640
local SIDEBAR_WIDTH, HEADER_HEIGHT = 256, 48
-- Reserve the header controls (Edit Mode/Close) for safe dragging.
local HEADER_RESERVED = 170
local BANNER_HEIGHT, BANNER_GAP = 44, 12
local SEARCH_WIDTH = 260

-- The Settings page is not a module; search and the page header name it here.
addon.SETTINGS_PAGE = {
    id = "globalSettings",
    title = "Settings",
    description = "How the addon looks, and your profiles.",
}
-- Home is not a module either; the window opens on it (see OpenPageOnShow).
addon.HOME_PAGE = {
    id = "home",
    title = "Home",
    description = "What's new, your modules and your guild.",
}

local function InCombat()
    return InCombatLockdown() or UnitAffectingCombat("player")
end
function addon:RecoverWindowPosition()
    local window=self.configWindow
    if not window or InCombat() then return false end
    local ratio=window:GetEffectiveScale()/UIParent:GetEffectiveScale()
    local width,height=UIParent:GetWidth(),UIParent:GetHeight()
    local w,h=window:GetWidth()*ratio,window:GetHeight()*ratio
    local keep=math.min(40,width/4,height/4)
    -- Retain a draggable header fragment, not the full window rectangle.
    local minX=-width/2-w/2+(window.headerReserved or HEADER_RESERVED)*ratio+keep
    local maxX=width/2+w/2-keep
    local minY=-height/2-h/2+keep
    local maxY=height/2-h/2+HEADER_HEIGHT*ratio-keep
    self.db.window.x=math.max(minX,math.min(maxX,self.db.window.x))
    self.db.window.y=math.max(minY,math.min(maxY,self.db.window.y))
    return true
end
function addon:ResetConfigWindowPosition()
    if InCombat() then print("Play The Game Tools: reset the configuration window outside combat.");return false end
    self:FinishWindowInteraction()
    self.db.window.x,self.db.window.y=0,0
    if not self.configWindow then self:CreateConfig() end
    self:UpdateWindowBounds();self.configWindow:Show();return true
end

function addon:FinishWindowInteraction()
    local window = self.configWindow
    if not window or not window.moving then return end
    window:StopMovingOrSizing()
    window.moving = false
    local ratio = window:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local x, y = window:GetCenter()
    local parentX, parentY = UIParent:GetCenter()
    if x and y and parentX and parentY then
        self.db.window.x, self.db.window.y = x * ratio - parentX, y * ratio - parentY
    end
    if InCombat() then
        window.boundsPending = true
    else
        self:RecoverWindowPosition()
        window:ClearAllPoints()
        window:SetPoint("CENTER", UIParent, "CENTER", self.db.window.x / ratio, self.db.window.y / ratio)
    end
end

function addon:UpdateWindowBounds(initial)
    local window = self.configWindow
    if not window then return end
    if InCombat() and not initial then window.boundsPending = true; return end
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    -- Legacy saved dimensions are intentionally ignored and left untouched.
    local scale = math.min(1, math.max(1, width - 32) / WINDOW_WIDTH, math.max(1, height - 32) / WINDOW_HEIGHT)
    window:SetScale(scale)
    window:SetSize(WINDOW_WIDTH, WINDOW_HEIGHT)
    if not InCombat() then self:RecoverWindowPosition() end
    window:ClearAllPoints()
    window:SetPoint("CENTER", UIParent, "CENTER", self.db.window.x / scale, self.db.window.y / scale)
    window.boundsPending = false
end

-- A class tool, marked by its stock class icon, is listed only for that class.
-- An unreadable class keeps the page listed; the page itself explains it.
local function RequiredClass(module)
    local name = type(module.classIcon) == "string" and module.classIcon:match("ClassIcon_(%a+)$")
    return name and name:upper() or nil
end
function addon:IsConfigPageListed(id)
    local module = self.modules[id]
    if not module or module.developer then return false end
    local required = RequiredClass(module)
    if not required or type(UnitClass) ~= "function" then return true end
    local ok, _, class = pcall(UnitClass, "player")
    if not ok or (issecretvalue and issecretvalue(class)) or type(class) ~= "string" then return true end
    return class == required
end

-- Sidebar order: groups in their registered order (Core/Categories.lua),
-- module pages A to Z within each group.
function addon:ListedConfigPages()
    local listed, rank = {}, {}
    for index, id in ipairs(self.categoryOrder) do rank[id] = index end
    for _, id in ipairs(self.moduleOrder) do
        if self:IsConfigPageListed(id) then listed[#listed + 1] = id end
    end
    table.sort(listed, function(a, b)
        local ga, gb = rank[self.modules[a].category] or math.huge, rank[self.modules[b].category] or math.huge
        if ga ~= gb then return ga < gb end
        local x, y = self.modules[a].title:lower(), self.modules[b].title:lower()
        if x ~= y then return x < y end
        return a < b
    end)
    return listed
end

local function GenericPage(parent, module)
    local page = W.Page(parent)
    page:Finish()
    return page
end

-- Page header: title and a description of up to two lines on the left, the
-- module's one on/off switch on the right, closed by a hairline. The switch
-- is the state; no Enabled/Disabled text repeats it.
local function PageHeader(parent)
    local header = CreateFrame("Frame", nil, parent)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(W.PAGE_HEADER_HEIGHT)
    header:EnableMouse(false)
    -- Breadcrumb: the module's group icon and name above its title.
    local crumbIcon = header:CreateTexture(nil, "ARTWORK")
    crumbIcon:SetSize(13, 13); crumbIcon:SetPoint("TOPLEFT", 0, 0)
    local crumb = W.Label(header, "", nil, 18, 0, 400, T.secondary)
    addon.Media:BindInterfaceFont(crumb, GameFontHighlight, T.fontSize.small)
    crumb:SetPoint("TOPLEFT", crumbIcon, "TOPRIGHT", 5, 0); crumb:SetHeight(13); crumb:SetWordWrap(false)
    local title = W.Heading(header, "", T.fontSize.page, 0, -18, 520, T.text)
    title:SetPoint("TOPRIGHT", -64, -18)
    title:SetWordWrap(false)
    local description = W.Label(header, "", nil, 0, -46, 520, T.muted)
    description:SetPoint("TOPRIGHT", -64, -46)
    -- Long descriptions wrap; the fixed height holds two lines.
    description:SetHeight(W.PAGE_DESCRIPTION_HEIGHT)
    description:SetJustifyV("TOP")
    description:SetWordWrap(true)
    local toggle = W.Button(header, "", 44, 24, "toggle")
    toggle:SetPoint("TOPRIGHT", 0, -18)
    local divider = W.Fill(header, T.line, "BORDER")
    divider:ClearAllPoints(); divider:SetPoint("BOTTOMLEFT", 0, 12); divider:SetPoint("BOTTOMRIGHT", 0, 12)
    divider:SetHeight(1)
    toggle:SetScript("OnClick", function()
        if header.module then addon:SetModuleEnabled(header.module.id, not header.module.enabled) end
    end)
    -- A module whose browser is its own window names it with openLabel and
    -- opens it with OpenWindow(); the button works while the module is on.
    local open = W.Button(header, "", 160, 24, "primary")
    open:SetPoint("RIGHT", toggle, "LEFT", -12, 0)
    open:Hide()
    open:SetScript("OnClick", function()
        if header.module and header.module.enabled and header.module.OpenWindow then header.module:OpenWindow() end
    end)
    function header:Refresh()
        local gameplay = self.module ~= nil and not self.module.developer
        toggle:SetShown(gameplay)
        if gameplay then toggle:SetSelected(self.module.enabled) end
        local label = gameplay and self.module.openLabel or nil
        open:SetShown(label ~= nil)
        if label then open.label:SetText(label); open:SetEnabled(self.module.enabled == true) end
        local right = label and -(64 + 172) or -64
        title:SetPoint("TOPRIGHT", right, -18); description:SetPoint("TOPRIGHT", right, -46)
    end
    -- module is nil for Home and Settings, which have no switch or group.
    function header:SetModule(module, info)
        self.module = module
        info = info or module
        title:SetText(info.title)
        description:SetText(info.configDescription or info.description or "")
        local category = module and addon.categories[module.category]
        crumb:SetText(category and category.title or "")
        crumbIcon:SetShown(category ~= nil and category.icon ~= nil)
        if category and category.icon then
            addon.Media:ApplyTexture(crumbIcon, category.icon)
            crumbIcon:SetVertexColor(T.secondary[1], T.secondary[2], T.secondary[3], 1)
        end
        self:Refresh()
    end
    header.title, header.description, header.toggle, header.divider = title, description, toggle, divider
    header.crumb, header.crumbIcon = crumb, crumbIcon
    header.openButton = open
    return header
end

-- Pending reload requests show at the top of the page area until applied.
local function ReloadBanner(parent)
    local banner = CreateFrame("Frame", nil, parent)
    banner:Hide()
    banner:SetHeight(BANNER_HEIGHT)
    banner.fill = W.Fill(banner, T.surface, "BACKGROUND")
    banner.outline = W.Outline(banner, T.primary, "BORDER", 0, 0.6)
    banner.accent = W.Fill(banner, T.primary, "ARTWORK")
    banner.accent:ClearAllPoints(); banner.accent:SetPoint("TOPLEFT"); banner.accent:SetPoint("BOTTOMLEFT")
    banner.accent:SetWidth(2)
    local reload = W.Button(banner, "Reload now", 104, 28, "primary")
    reload:SetPoint("RIGHT", -8, 0)
    banner.message = W.Label(banner, "Applies after a reload", nil, 14, -6, 400, T.text)
    banner.message:SetPoint("TOPRIGHT", -124, -6)
    banner.message:SetWordWrap(false)
    banner.reason = W.Label(banner, "", nil, 14, -23, 400, T.muted)
    banner.reason:SetPoint("TOPRIGHT", -124, -23)
    banner.reason:SetWordWrap(false)
    banner.reloadButton = reload
    return banner
end

-- The one-time v2 styling notice (Core/StyleReset.lua), below any reload banner.
local function StyleNoticeBanner(parent)
    local banner = CreateFrame("Frame", nil, parent)
    banner:Hide()
    banner:SetHeight(BANNER_HEIGHT)
    banner.fill = W.Fill(banner, T.surface, "BACKGROUND")
    banner.outline = W.Outline(banner, T.primary, "BORDER", 0, 0.6)
    banner.accent = W.Fill(banner, T.primary, "ARTWORK")
    banner.accent:ClearAllPoints(); banner.accent:SetPoint("TOPLEFT"); banner.accent:SetPoint("BOTTOMLEFT")
    banner.accent:SetWidth(2)
    local dismiss = W.Button(banner, "Dismiss", 104, 28)
    dismiss:SetPoint("RIGHT", -8, 0)
    banner.message = W.Label(banner, addon.StyleReset.MESSAGE, nil, 14, -6, 400, T.text)
    banner.message:SetPoint("TOPRIGHT", -124, -6)
    banner.message:SetWordWrap(false)
    banner.hint = W.Label(banner, addon.StyleReset.HINT, nil, 14, -23, 400, T.muted)
    banner.hint:SetPoint("TOPRIGHT", -124, -23)
    banner.hint:SetWordWrap(false)
    banner.dismissButton = dismiss
    return banner
end

function addon:CreateConfig()
    -- Every theme shares this layout and behavior; a theme only changes the
    -- palette, borders and textures drawn on it.
    local sidebarWidth=SIDEBAR_WIDTH
    local window = CreateFrame("Frame", "PlayTheGameToolsConfigWindow", UIParent)
    window:Hide()
    self.configWindow = window
    window.sidebarWidth=sidebarWidth
    window:SetSize(WINDOW_WIDTH, WINDOW_HEIGHT)
    window:SetFrameStrata("DIALOG")
    window:SetMovable(true)
    window:SetClampedToScreen(false)
    window:EnableMouse(true)
    -- Flat app shell: a canvas, a full-height sidebar column and one hairline frame.
    window.canvas = W.Fill(window, T.background, "BACKGROUND")
    window.border = W.Outline(window, T.lineStrong, "OVERLAY")
    -- Sublevel 1 keeps the column above the canvas within the same draw layer.
    local column = window:CreateTexture(nil, "BACKGROUND", nil, 1)
    W.Paint(column, T.sidebar)
    column:SetPoint("TOPLEFT", 1, -1); column:SetPoint("BOTTOMLEFT", 1, 1)
    column:SetWidth(sidebarWidth)
    local columnEdge = W.Fill(window, T.line, "BORDER")
    columnEdge:ClearAllPoints(); columnEdge:SetPoint("TOPLEFT", sidebarWidth + 1, -1)
    columnEdge:SetPoint("BOTTOMLEFT", sidebarWidth + 1, 1); columnEdge:SetWidth(1)
    window.columnEdge=columnEdge
    window.sidebarColumn = column
    -- Blizzard theme: the stock dialog box replaces the canvas and hairline
    -- frame; the sidebar column and its edge sit inside the dialog border.
    if T.blizzardArt and W.BlizzardBackdrop(window, "dialog") then
        -- The stock dialog stone is partly transparent, so it sits on an
        -- opaque canvas held inside the border.
        window.border:SetShown(false)
        local canvas = window.canvas
        canvas:ClearAllPoints()
        canvas:SetPoint("TOPLEFT", 11, -12); canvas:SetPoint("BOTTOMRIGHT", -12, 11)
        W.Paint(canvas, T.background, 1)
        if canvas.SetDrawLayer then canvas:SetDrawLayer("BACKGROUND", -2) end
        local stone = window:CreateTexture(nil, "BACKGROUND", nil, -1)
        stone:SetAllPoints(canvas)
        if stone.SetHorizTile and stone:SetTexture(W.BlizzardArt.dialogBackground, "REPEAT", "REPEAT") ~= false then
            stone:SetHorizTile(true); stone:SetVertTile(true)
        else stone:Hide() end
        window.blizzardStone = stone
        column:ClearAllPoints()
        column:SetPoint("TOPLEFT", 11, -12); column:SetPoint("BOTTOMLEFT", 11, 11)
        column:SetWidth(SIDEBAR_WIDTH - 10)
        columnEdge:ClearAllPoints(); columnEdge:SetPoint("TOPLEFT", SIDEBAR_WIDTH + 1, -12)
        columnEdge:SetPoint("BOTTOMLEFT", SIDEBAR_WIDTH + 1, 11); columnEdge:SetWidth(1)
    end

    -- The stock dialog border is about 12px deep; Blizzard content keeps a
    -- clear margin inside it instead of sitting on its inner edge.
    local edge = window.blizzardBackdrop and 8 or 0

    -- A non-interactive header owns disjoint drag and button regions:
    -- the brand on the left, Layout and Close on the right.
    local header = CreateFrame("Frame", nil, window)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(HEADER_HEIGHT)
    header:SetFrameLevel(window:GetFrameLevel() + 10)
    header:EnableMouse(false)
    window.headerArt = W.Fill(header, T.line, "BORDER")
    window.headerArt:ClearAllPoints()
    window.headerArt:SetPoint("BOTTOMLEFT", sidebarWidth + 2, 0); window.headerArt:SetPoint("BOTTOMRIGHT", -1, 0)
    window.headerArt:SetHeight(1)
    local logo=header:CreateTexture(nil,"ARTWORK")
    logo:SetPoint("LEFT",14+edge,-edge/2);logo:SetSize(30,30)
    addon.Media:ApplyTexture(logo,"ModeLogo")
    window.brandLogo=logo
    window.title = W.Heading(header, "Play The Game Tools", T.fontSize.section, 0, 0, sidebarWidth, T.heading)
    window.title:SetTextColor(unpack(T.primary))
    window.title:ClearAllPoints();window.title:SetPoint("LEFT",logo,"RIGHT",8,0)
    window.title:SetWidth(sidebarWidth+120)
    window.title:SetWordWrap(false)
    local controls = CreateFrame("Frame", nil, header)
    controls:SetPoint("TOPRIGHT", -14 - edge, -10 - edge / 2)
    controls:SetSize(132, 28)
    controls:SetFrameLevel(header:GetFrameLevel() + 1)
    controls:EnableMouse(false)
    window.headerReserved=controls:GetWidth()+30+edge
    local drag = CreateFrame("Frame", nil, header)
    drag:SetPoint("TOPLEFT")
    drag:SetPoint("BOTTOMRIGHT", controls, "BOTTOMLEFT", -16, -10)
    drag:SetFrameLevel(header:GetFrameLevel() + 1)
    drag:EnableMouse(true)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function()
        if InCombat() then return end
        window.moving = true
        window:StartMoving()
    end)
    drag:SetScript("OnDragStop", function() self:FinishWindowInteraction() end)
    window.header, window.headerBar, window.headerControls = drag, header, controls
    local function HeaderButton(label, width)
        local button = W.Button(controls, label, width, 28, "secondary")
        button:SetFrameLevel(controls:GetFrameLevel() + 1)
        button:EnableMouse(true)
        button:RegisterForClicks("LeftButtonUp")
        return button
    end
    local close = HeaderButton("X", 28)
    close:SetPoint("RIGHT")
    close:SetScript("OnClick", function() window:Hide() end)
    local layout = HeaderButton("Edit Mode", 96)
    layout:SetPoint("RIGHT", close, "LEFT", -8, 0)
    layout:SetScript("OnClick", function()
        if self.editMode then self:SetEditMode(false); return end
        local page = window.selectedPage
        if not self:SetEditMode(true) then return end
        -- Opened from a module page: start on that module's first display.
        local PM = self.PositionManager
        for _, id in ipairs(PM.order) do
            local element = PM.elements[id]
            if element.module.id == page and element.editMode and element.module.enabled then PM:SelectElement(id); break end
        end
    end)
    -- editButton names the same control for older consumers.
    window.layoutButton, window.editButton, window.closeButton = layout, layout, close

    -- The sidebar (Config/Navigation.lua) is built once Select exists, below.
    -- Its icons sit 6 units from the column's edge.
    local sidebar = CreateFrame("Frame", nil, window)
    sidebar:SetPoint("TOPLEFT", 6 + edge, -HEADER_HEIGHT - 4)
    sidebar:SetPoint("BOTTOMLEFT", 6 + edge, 12 + edge)
    sidebar:SetWidth(sidebarWidth - 16 - edge)
    window.sidebar = sidebar

    local body = CreateFrame("Frame", nil, window)
    local contentGap=24
    body:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", contentGap, -12)
    window.contentLeft=sidebarWidth-10+contentGap
    body:SetPoint("BOTTOMRIGHT", -28, 16 + edge)
    local moduleHeader = PageHeader(body)
    window.moduleHeader = moduleHeader
    local banner = ReloadBanner(body)
    banner:SetPoint("TOPLEFT", 0, -W.PAGE_HEADER_HEIGHT)
    banner:SetPoint("TOPRIGHT", 0, -W.PAGE_HEADER_HEIGHT)
    window.reloadBanner = banner
    local notice = StyleNoticeBanner(body)
    window.styleNotice = notice
    local pageHost = CreateFrame("Frame", nil, body)
    local pages = {}
    local selected
    -- entryRise lifts the page body while it enters (Header leads, below).
    local entryRise = 0
    local function AnchorPageHost()
        local top = W.PAGE_HEADER_HEIGHT + (banner:IsShown() and BANNER_HEIGHT + BANNER_GAP or 0)
        notice:ClearAllPoints()
        notice:SetPoint("TOPLEFT", 0, -top); notice:SetPoint("TOPRIGHT", 0, -top)
        top = top + (notice:IsShown() and BANNER_HEIGHT + BANNER_GAP or 0)
        pageHost:ClearAllPoints()
        pageHost:SetPoint("TOPLEFT", 0, -top - entryRise)
        pageHost:SetPoint("BOTTOMRIGHT", 0, -entryRise)
    end
    -- Opening a page: its header fades in and rises 8 units, then the page
    -- body follows 70 ms later. Settings > Appearance > Animations turns it off.
    local function PageEntry()
        local Motion = addon.Motion
        Motion:Start("page:header", { duration = 0.22, ease = Motion.OutQuint, update = function(p)
            moduleHeader:SetAlpha(p)
            moduleHeader:ClearAllPoints()
            moduleHeader:SetPoint("TOPLEFT", 0, -8 * (1 - p)); moduleHeader:SetPoint("TOPRIGHT", 0, -8 * (1 - p))
        end })
        pageHost:SetAlpha(addon:AnimationsEnabled() and 0 or 1)
        Motion:Start("page:body", { delay = 0.07, duration = 0.28, ease = Motion.OutQuint, update = function(p)
            pageHost:SetAlpha(p)
            entryRise = 8 * (1 - p)
            AnchorPageHost()
        end })
    end
    AnchorPageHost()
    banner.reloadButton:SetScript("OnClick", function()
        local ok, reason = self.ReloadManager:Reload()
        if not ok then banner.reason:SetText(reason) end
        print("Play The Game Tools: " .. reason)
    end)
    function self:RefreshReloadBanner()
        local R = self.ReloadManager
        local pending = R:IsPending()
        if pending then banner.reason:SetText(R:GetReason()) end
        if pending == banner:IsShown() then return end
        banner:SetShown(pending)
        AnchorPageHost()
        local current = selected and pages[selected]
        if current and current:IsShown() then current:Layout() end
    end

    notice.dismissButton:SetScript("OnClick", function() self.StyleReset:Dismiss() end)
    function self:RefreshStyleNotice()
        local pending = self.StyleReset:Pending()
        if pending == notice:IsShown() then return end
        notice:SetShown(pending)
        AnchorPageHost()
        local current = selected and pages[selected]
        if current and current:IsShown() then current:Layout() end
    end

    function self:RefreshConfig()
        moduleHeader:Refresh()
        self:RefreshStyleNotice()
        layout:SetSelected(self.editMode)
        self.ReloadManager:Refresh()
        if window.navigation then window.navigation:SetSelected(selected) end
        -- Only the visible page refreshes; a cached page refreshes when it is
        -- selected or the window reopens (both run this function again).
        local current = selected and pages[selected]
        if current and window:IsShown() then current:Refresh() end
    end
    function self:EnsureConfigPage(id)
        if not pages[id] then
            local module = self.modules[id]
            pageHost.ptgMediaScope=module and id or nil
            if id == "globalSettings" then pages[id] = self:CreateGlobalSettingsPage(pageHost)
            elseif id == "home" then pages[id] = self:CreateHomePage(pageHost)
            elseif module.CreateConfigPage then pages[id] = module:CreateConfigPage(pageHost)
            else pages[id] = GenericPage(pageHost, module) end
            if W.ApplyModeModuleLayout and module then W.ApplyModeModuleLayout(pages[id],id) end
            pages[id].ptgMediaScope=pageHost.ptgMediaScope
            pageHost.ptgMediaScope=nil
            pages[id]:Hide()
        end
        return pages[id]
    end
    local function Select(id)
        -- Categories are module data only; a category id opens its first module.
        local category = self.categories[id]
        if category then id = category.modules[1] end
        if addon.FrameAnchors and selected~=id then addon.FrameAnchors:Stop() end
        if selected and selected~=id and addon.PreviewStates then addon.PreviewStates:Stop(selected) end
        local module = self.modules[id]
        if self.CloseSettingsSearch then self:CloseSettingsSearch() end
        if selected ~= id and self.CloseTimerColorPicker then self:CloseTimerColorPicker() end
        if selected ~= id and self.CloseFontDropdown then self:CloseFontDropdown() end
        if selected ~= id and self.CloseModulePreview then self:CloseModulePreview() end
        for _, page in pairs(pages) do page:Hide() end
        local changed = selected ~= id
        selected = id
        window.selectedPage = id
        -- Remembered across reloads (window.lastPage, OpenPageOnShow).
        self.db.window.lastPage = id
        AnchorPageHost()
        if id == "globalSettings" then moduleHeader:SetModule(nil, self.SETTINGS_PAGE)
        elseif id == "home" then moduleHeader:SetModule(nil, self.HOME_PAGE)
        else moduleHeader:SetModule(module) end
        self:EnsureConfigPage(id)
        if not pages[id].UpdatePreviewLayout then
            pages[id]:ClearAllPoints();pages[id]:SetPoint("TOPLEFT");pages[id]:SetPoint("BOTTOMRIGHT")
        end
        if pages[id].ShowSection then pages[id]:ShowSection(1) end
        pages[id]:Show()
        pages[id]:Layout()
        self:RefreshConfig()
        if window.navigation then window.navigation:Reveal(id) end
        if changed then PageEntry() end
    end
    function self:SelectConfigPage(id)
        assert(id == "globalSettings" or id == "home" or self.modules[id] or (self.categories[id] and #self.categories[id].modules > 0), "Play The Game Tools: unknown settings page.")
        Select(id)
    end

    local navigation = self:CreateNavigation(sidebar, function(id) Select(id) end)
    window.navigation = navigation
    window.settingsButton, window.homeButton = navigation.settings, navigation.home
    -- Module rows by id; Home and Settings are in navigationButtons too.
    window.sidebarModuleButtons = navigation.rows
    window.navigationButtons, window.pages = navigation.buttons, pages
    self:CreateSettingsSearch(header, sidebarWidth + 14, -10 - edge / 2, SEARCH_WIDTH)
    -- The page to open: the last one this session; on the first open, the
    -- last one remembered across reloads; Home after an addon update or when
    -- that page is gone (removed, or not listed for this character).
    local function OpenPageOnShow()
        if selected then return selected end
        local saved, version = self.db.window, self.buildVersion or "unknown"
        local id = type(saved.lastPage) == "string" and saved.lastPage or nil
        local updated = saved.seenVersion ~= version
        self.homeShowsNew = updated
        saved.seenVersion = version
        if updated or not id then return "home" end
        if id == "home" or id == "globalSettings" or (self.modules[id] and self:IsConfigPageListed(id)) then return id end
        return "home"
    end
    window:RegisterEvent("UI_SCALE_CHANGED")
    window:RegisterEvent("DISPLAY_SIZE_CHANGED")
    window:SetScript("OnEvent", function()
        self:FinishWindowInteraction(); self:UpdateWindowBounds()
        if self.UpdateModulePreviewBounds then self:UpdateModulePreviewBounds() end
        if self.EditMode then self.EditMode:ViewportChanged() end
        -- Line thickness is one whole pixel at the new scale.
        if window.navigation then window.navigation:Layout() end
    end)
    window:SetScript("OnShow", function()
        if self.ReloadManager.prompt then self.ReloadManager.prompt:Hide() end
        self:UpdateWindowBounds()
        -- The window's scale may have changed since the sidebar was laid out.
        if window.navigation then window.navigation:Layout() end
        Select(OpenPageOnShow())
        -- Fills in labels left blank by a font still loading on a fresh launch.
        addon.Media:ScheduleTextRedraw()
    end)
    window:SetScript("OnHide", function()
        if self.FrameAnchors then self.FrameAnchors:Stop() end
        if self.PreviewStates then self.PreviewStates:StopAll() end
        self:FinishWindowInteraction()
        if self.CloseTimerColorPicker then self:CloseTimerColorPicker() end
        if self.CloseFontDropdown then self:CloseFontDropdown() end
        if self.CloseModulePreview then self:CloseModulePreview() end
        if self.CloseSettingsSearch then self:CloseSettingsSearch() end
        if window.editSuspended then return end
        self:ResetDisplayModes()
        self:NotifyConfigClosed()
    end)
    -- Opening settings closes the addon's other windows; Escape closes it.
    self.Dialogs:Register(window, { group = "settings" })
    self:UpdateWindowBounds(true)
end

-- Developer Mode is not in the sidebar; /ptg dev opens its page.
function addon:OpenDeveloperPage()
    local id
    for _, moduleID in ipairs(self.moduleOrder) do
        if self.modules[moduleID].developer then id = moduleID; break end
    end
    if not id then return false end
    if self.editMode then self:SetEditMode(false) end
    if not self.configWindow then self:CreateConfig() end
    self.configWindow:Show()
    self:SelectConfigPage(id)
    return true
end

function addon:NotifyConfigClosed()
    for _, module in pairs(self.modules) do
        if module.OnConfigClosed then module:OnConfigClosed() end
    end
    self.ReloadManager:OnWindowClosed()
end

function addon:ToggleConfig()
    if self.editMode then self:SetEditMode(false); return end
    if not self.configWindow then self:CreateConfig() end
    self.configWindow:SetShown(not self.configWindow:IsShown())
end
