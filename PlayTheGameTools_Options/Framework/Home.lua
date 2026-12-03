local addon = select(2, ...).addon
local W, T = addon.ConfigWidgets, addon.InterfaceTheme

-- Home: the page the settings window opens on (PlayTheGameTools_Options/Framework/Window.lua,
-- OpenPageOnShow). Two columns of cards: What's new and Your modules on the
-- left; Guild, Profile and About on the right. It reads; it changes nothing.
-- Guild details come from native APIs listed in Forever's API docs
-- (C_Club.GetGuildClubId, C_Club.GetClubInfo, C_Club.GetMemberInfoForSelf,
-- C_GuildInfo.GetMOTD) and the Guild module's own roster reader, without
-- turning the Guild module on or saving anything.

local GAP, PAD, CHIP_H = 14, 12, 20

local function Public(value) return not (issecretvalue and issecretvalue(value)) end
local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if ok and Public(a) then return a, b end
end
local function Color(text, color) text:SetTextColor(color[1], color[2], color[3], color[4] or 1) end
local function Width(text)
    local width = text:GetStringWidth()
    if not Public(width) or type(width) ~= "number" or width ~= width or width < 0 or width == math.huge then return 80 end
    return width
end

-- Guild facts for the card, or a status: "none" (not in a guild).
local function ReadGuild()
    local inGuild = Call(IsInGuild)
    if inGuild == false then return { status = "none" } end
    local info = { status = "ok" }
    local clubId = C_Club and Call(C_Club.GetGuildClubId)
    if clubId then
        local club = Call(C_Club.GetClubInfo, clubId)
        if type(club) == "table" and Public(club.name) and type(club.name) == "string" and club.name ~= "" then info.name = club.name end
        local me = Call(C_Club.GetMemberInfoForSelf, clubId)
        if type(me) == "table" and Public(me.guildRank) and type(me.guildRank) == "string" then info.rank = me.guildRank end
    end
    local motd = C_GuildInfo and Call(C_GuildInfo.GetMOTD)
    if type(motd) == "string" and motd ~= "" then info.motd = motd end
    local roster = addon.ForeverGuildRoster
    local snapshot = roster and roster.ReadMembers and Call(roster.ReadMembers)
    if type(snapshot) == "table" and type(snapshot.total) == "number" and snapshot.total > 0 then
        info.total, info.online = snapshot.total, snapshot.online
    end
    return info
end

local function Card(parent, title)
    local card = CreateFrame("Frame", nil, parent)
    card.fill = W.Fill(card, T.panel, "BACKGROUND")
    card.outline = W.Outline(card, T.line, "BORDER")
    card.title = W.Heading(card, title, T.fontSize.group, PAD, -PAD, 200, T.heading)
    card.note = W.Label(card, "", nil, 0, -PAD - 1, 160, T.muted)
    card.note:ClearAllPoints(); card.note:SetPoint("TOPRIGHT", -PAD, -PAD - 1); card.note:SetJustifyH("RIGHT")
    addon.Media:BindInterfaceFont(card.note, GameFontHighlight, T.fontSize.small)
    return card
end

local function Line(parent, size, color)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    addon.Media:BindInterfaceFont(text, GameFontHighlight, size or T.fontSize.body)
    text:SetJustifyH("LEFT"); text:SetJustifyV("TOP")
    Color(text, color or T.text)
    W.CrispText(text)
    return text
end

function addon:CreateHomePage(parent)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()
    page.cards = {}
    -- The cards scroll when the page is shorter than they are (a small
    -- window, a reload banner above the page, a long message of the day).
    local scroll = CreateFrame("ScrollFrame", nil, page)
    scroll:SetPoint("TOPLEFT"); scroll:SetPoint("BOTTOMRIGHT", -12, 0)
    scroll:EnableMouseWheel(true)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(400, 1)
    scroll:SetScrollChild(content)
    local bar = CreateFrame("Slider", nil, page)
    bar:SetPoint("TOPRIGHT", 0, -2); bar:SetPoint("BOTTOMRIGHT", 0, 2)
    bar:SetWidth(3); bar:SetOrientation("VERTICAL"); bar:SetValueStep(24)
    W.ScrollThumb(bar, 40)
    bar:SetMinMaxValues(0, 0); bar:SetValue(0)
    bar:SetScript("OnValueChanged", function(_, value) scroll:SetVerticalScroll(value) end)
    local function Wheel(_, delta) bar:SetValue(bar:GetValue() - delta * 48) end
    scroll:SetScript("OnMouseWheel", Wheel)
    content:EnableMouseWheel(true); content:SetScript("OnMouseWheel", Wheel)
    page.scroll, page.content, page.scrollbar = scroll, content, bar
    scroll:SetScript("OnSizeChanged", function() if page:IsShown() and page.Layout then page:Layout() end end)

    -- What's new.
    local news = Card(content, "What's new")
    news.tag = news:CreateTexture(nil, "ARTWORK")
    news.tagText = Line(news, T.fontSize.small, T.ink)
    news.tagText:SetText("New")
    news.tag:SetColorTexture(T.primary[1], T.primary[2], T.primary[3], 1)
    news.lines = {}
    for index, entry in ipairs(addon.WHATS_NEW or {}) do
        local text = Line(news)
        text:SetWordWrap(true)
        local name = T.secondary
        text:SetText(("|cff%02x%02x%02x%s|r: %s"):format(math.floor(name[1] * 255), math.floor(name[2] * 255), math.floor(name[3] * 255), entry[1], entry[2]))
        news.lines[index] = text
    end
    page.news = news

    -- Your modules: every group with its modules as chips; a chip opens the page.
    local modules = Card(content, "Your modules")
    modules.groups = {}
    for _, categoryID in ipairs(addon.categoryOrder) do
        local category = addon.categories[categoryID]
        local ids = {}
        for _, id in ipairs(addon:ListedConfigPages()) do
            if addon.modules[id].category == categoryID then ids[#ids + 1] = id end
        end
        if #ids > 0 then
            local group = { category = category, chips = {} }
            group.icon = modules:CreateTexture(nil, "ARTWORK")
            group.icon:SetSize(14, 14)
            addon.Media:ApplyTexture(group.icon, category.icon or "NavUtility")
            group.icon:SetVertexColor(T.secondary[1], T.secondary[2], T.secondary[3], 1)
            group.name = Line(modules, T.fontSize.small, T.secondary)
            group.name:SetText(category.title); group.name:SetWordWrap(false)
            for _, id in ipairs(ids) do
                local chip = CreateFrame("Button", nil, modules)
                chip:SetHeight(CHIP_H)
                chip:RegisterForClicks("LeftButtonUp")
                chip.module = addon.modules[id]
                chip.outline = W.Outline(chip, T.line, "BORDER")
                chip.socket = addon.Navigation.Socket(chip, 7)
                chip.socket:SetPoint("LEFT", 6, 0)
                chip.label = Line(chip, T.fontSize.small)
                chip.label:SetPoint("LEFT", chip.socket, "RIGHT", 5, 0)
                chip.label:SetText(chip.module.title); chip.label:SetWordWrap(false)
                chip:SetWidth(math.ceil(Width(chip.label)) + 26)
                chip:SetScript("OnClick", function() addon:SelectConfigPage(id) end)
                chip:SetScript("OnEnter", function(self) self.hovered = true; self:Paint() end)
                chip:SetScript("OnLeave", function(self) self.hovered = false; self:Paint() end)
                function chip:Paint()
                    local on = self.module.enabled == true
                    self.socket:SetOn(on)
                    Color(self.label, self.hovered and T.highlight or (on and T.text or T.muted))
                end
                group.chips[#group.chips + 1] = chip
            end
            modules.groups[#modules.groups + 1] = group
        end
    end
    page.modules = modules

    -- Guild.
    local guild = Card(content, "Guild")
    guild.facts = Line(guild)
    guild.facts:SetWordWrap(true)
    guild.motdBar = guild:CreateTexture(nil, "ARTWORK")
    guild.motdBar:SetColorTexture(T.primary[1], T.primary[2], T.primary[3], 1)
    guild.motdFill = W.Fill(guild, T.field, "BACKGROUND", nil)
    guild.motd = Line(guild)
    guild.motd:SetWordWrap(true)
    guild.open = W.Button(guild, "Open Guild", 120, 24, "secondary")
    guild.open:SetScript("OnClick", function()
        local module = addon.modules.foreverRecruitment
        if module and module.enabled and module.OpenWindow then module:OpenWindow()
        else addon:SelectConfigPage("foreverRecruitment") end
    end)
    page.guild = guild

    -- Profile.
    local profile = Card(content, "Profile")
    profile.active = Line(profile)
    profile.manage = W.Button(profile, "Manage profiles", 132, 24, "secondary")
    profile.manage:SetScript("OnClick", function()
        addon:SelectConfigPage("globalSettings")
        local settings = addon.configWindow.pages.globalSettings
        if settings and settings.ShowSection then settings:ShowSection("Profiles") end
    end)
    page.profile = profile

    -- About.
    local about = Card(content, "About")
    about.text = Line(about, T.fontSize.body, T.muted)
    about.text:SetWordWrap(true)
    page.about = about

    local function Height(text, width)
        text:SetWidth(width)
        local height = text:GetStringHeight()
        if not Public(height) or type(height) ~= "number" or height ~= height or height < 0 or height == math.huge then height = 14 end
        return math.ceil(height)
    end

    -- Places each card's contents for a column width; returns its height.
    local function LayoutNews(width)
        local inner, y = width - PAD * 2, PAD + 24
        local shows = addon.homeShowsNew == true
        news.tag:SetShown(shows); news.tagText:SetShown(shows)
        if shows then
            local tagWidth = math.ceil(Width(news.tagText)) + 8
            news.tag:ClearAllPoints(); news.tag:SetPoint("LEFT", news.title, "RIGHT", 8, 0); news.tag:SetSize(tagWidth, 14)
            news.tagText:ClearAllPoints(); news.tagText:SetPoint("CENTER", news.tag)
        end
        news.note:SetText("Release " .. tostring(addon.buildVersion or "?"))
        for _, text in ipairs(news.lines) do
            text:ClearAllPoints(); text:SetPoint("TOPLEFT", PAD, -y)
            y = y + Height(text, inner) + 6
        end
        return y + PAD - 6
    end
    -- Each group: its icon and full name on one line, its chips below
    -- across the card's whole width.
    local function LayoutModules(width)
        local on, total = 0, 0
        local y = PAD + 26
        for _, group in ipairs(modules.groups) do
            group.icon:ClearAllPoints(); group.icon:SetPoint("TOPLEFT", PAD, -y)
            group.name:ClearAllPoints(); group.name:SetPoint("LEFT", group.icon, "RIGHT", 6, 0); group.name:SetWidth(width - PAD * 2 - 20)
            local x, rowY, left = 0, y + 18, PAD
            local room = width - left - PAD
            for _, chip in ipairs(group.chips) do
                total = total + 1
                if chip.module.enabled then on = on + 1 end
                chip:Paint()
                local chipWidth = math.min(chip:GetWidth(), room)
                if x > 0 and x + chipWidth > room then x, rowY = 0, rowY + CHIP_H + 4 end
                chip:ClearAllPoints(); chip:SetPoint("TOPLEFT", left + x, -rowY)
                x = x + chipWidth + 4
            end
            y = rowY + CHIP_H + 10
        end
        modules.note:SetText(("%d of %d on"):format(on, total))
        return y + PAD - 10
    end
    local function LayoutGuild(width)
        local inner, y = width - PAD * 2, PAD + 26
        local info = page.guildInfo or ReadGuild()
        page.guildInfo = info
        guild.note:SetText("")
        local motdShown = false
        if info.status == "none" then
            guild.facts:SetText("You're not in a guild.")
            guild.open:Hide()
        else
            local lines = {}
            lines[#lines + 1] = info.name or "Your guild"
            if info.rank then lines[#lines + 1] = "Rank: " .. info.rank end
            if info.total then lines[#lines + 1] = ("Online: %d of %d"):format(info.online or 0, info.total) end
            guild.facts:SetText(table.concat(lines, "\n"))
            guild.open:Show()
            local module = addon.modules.foreverRecruitment
            guild.open.label:SetText(module and module.enabled and "Open Guild" or "Guild settings")
            motdShown = info.motd ~= nil
            if motdShown then guild.motd:SetText(info.motd) end
        end
        guild.facts:ClearAllPoints(); guild.facts:SetPoint("TOPLEFT", PAD, -y)
        y = y + Height(guild.facts, inner) + 10
        guild.motd:SetShown(motdShown); guild.motdBar:SetShown(motdShown); guild.motdFill:SetShown(motdShown)
        if motdShown then
            local height = Height(guild.motd, inner - 18) + 12
            guild.motdFill:ClearAllPoints(); guild.motdFill:SetPoint("TOPLEFT", PAD, -y); guild.motdFill:SetSize(inner, height)
            guild.motdBar:ClearAllPoints(); guild.motdBar:SetPoint("TOPLEFT", PAD, -y); guild.motdBar:SetSize(2, height)
            guild.motd:ClearAllPoints(); guild.motd:SetPoint("TOPLEFT", PAD + 10, -y - 6)
            y = y + height + 10
        end
        if guild.open:IsShown() then
            guild.open:ClearAllPoints(); guild.open:SetPoint("TOPLEFT", PAD, -y)
            y = y + 24 + 4
        end
        return y + PAD - 4
    end
    local function LayoutProfile(width)
        local y = PAD + 26
        local active = addon.ProfileManager and addon.ProfileManager.activeName or "Default"
        profile.active:SetText("Active: " .. tostring(active))
        profile.active:ClearAllPoints(); profile.active:SetPoint("TOPLEFT", PAD, -y)
        y = y + Height(profile.active, width - PAD * 2) + 10
        profile.manage:ClearAllPoints(); profile.manage:SetPoint("TOPLEFT", PAD, -y)
        return y + 24 + PAD
    end
    local function LayoutAbout(width)
        about.text:SetText(("Version %s, %s\nMade by Mode and Prox\nBug reports: Discord NoJumperMike\nType /ptg to open this window"):format(
            tostring(addon.buildVersion or "?"), tostring(addon.developmentPhase or "")))
        about.text:ClearAllPoints(); about.text:SetPoint("TOPLEFT", PAD, -(PAD + 26))
        return PAD + 26 + Height(about.text, width - PAD * 2) + PAD
    end

    local function Stack(cards, x, width)
        local y = 0
        for _, entry in ipairs(cards) do
            local card, layout = entry[1], entry[2]
            local height = layout(width)
            card:ClearAllPoints(); card:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y); card:SetSize(width, height)
            y = y + height + GAP
        end
        return y - GAP
    end
    function page:Layout()
        local width = math.max(400, scroll:GetWidth())
        content:SetWidth(width)
        local left = math.floor((width - GAP) * 0.58)
        local leftHeight = Stack({ { news, LayoutNews }, { modules, LayoutModules } }, 0, left)
        local rightHeight = Stack({ { guild, LayoutGuild }, { profile, LayoutProfile }, { about, LayoutAbout } }, left + GAP, width - left - GAP)
        local height = math.max(leftHeight, rightHeight)
        content:SetHeight(height)
        local range = math.max(0, math.ceil(height - math.max(1, scroll:GetHeight())))
        bar:SetMinMaxValues(0, range)
        bar:SetShown(range > 0)
        if bar:GetValue() > range then bar:SetValue(range) end
        self.contentHeight = height
    end
    function page:Refresh()
        self.guildInfo = nil
        self:Layout()
    end

    -- Guild details follow the live roster and message of the day while Home is open.
    page:SetScript("OnShow", function(self)
        for _, event in ipairs({ "GUILD_ROSTER_UPDATE", "GUILD_MOTD", "PLAYER_GUILD_UPDATE" }) do self:RegisterEvent(event) end
        if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) end
    end)
    page:SetScript("OnHide", function(self) self:UnregisterAllEvents() end)
    page:SetScript("OnEvent", function(self) self.guildInfo = nil; if self:IsShown() then self:Layout() end end)
    page.ReadGuild = ReadGuild
    return page
end
