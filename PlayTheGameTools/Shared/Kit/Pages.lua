local _, addon = ...
local W, T = addon.ConfigWidgets, addon.InterfaceTheme

-- The same responsive scrolling and row layout is used on every page.
function W.Page(parent, minimumWidth)
    local page = CreateFrame("Frame", nil, parent)
    page:SetPoint("TOPLEFT", 0, -36)
    page:SetPoint("BOTTOMRIGHT")
    page.rows, page.refreshers, page.sections, page.searchEntries, page.cursor = {}, {}, {}, {}, 0
    local scroll = CreateFrame("ScrollFrame", nil, page)
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT", -24, 0)
    scroll:EnableMouseWheel(true)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(400, 1)
    scroll:SetScrollChild(content)
    page.content, page.scroll = content, scroll
    page.settingsScroll = scroll
    page.contentInset=minimumWidth~=0 and 12 or 0

    local bar = CreateFrame("Slider", nil, page)
    bar:SetPoint("TOPRIGHT", -4, -4)
    bar:SetPoint("BOTTOMRIGHT", -4, 4)
    bar:SetWidth(4)
    bar:SetOrientation("VERTICAL")
    bar:SetValueStep(24)
    W.ScrollThumb(bar, 40)
    bar:SetScript("OnValueChanged", function(_, value)
        if page.lastScrollValue~=value and addon.CloseFontDropdown then addon:CloseFontDropdown() end
        page.lastScrollValue=value;scroll:SetVerticalScroll(value)
    end)
    page.scrollbar = bar
    local function Wheel(_,delta) bar:SetValue(bar:GetValue()-delta*42) end
    scroll:SetScript("OnMouseWheel",Wheel)
    content:EnableMouseWheel(true);content:SetScript("OnMouseWheel",Wheel)
    page:EnableMouseWheel(true);page:SetScript("OnMouseWheel",Wheel)
    -- One vertical scroll: every section is a titled group, top to bottom.
    -- A section or group heading shows only while something under it does.
    function page:Layout()
        local width = math.max(minimumWidth or 320, scroll:GetWidth() - 4)
        content:SetWidth(width)
        local leftInset=self.contentInset
        width=math.max(1,width-leftInset*2)
        local footers={}
        local function Prepare(row,footer)
            if not footer and row.settingsFooterMoved and row.settingsFooterRestore then
                row.settingsFooterRestore();row.settingsFooterMoved=false
            end
            local rowWidth=footer and math.max(1,content:GetWidth()-self.contentInset*2) or width
            row:SetWidth(rowWidth)
            if row.layoutChildren then row:layoutChildren(rowWidth) end
            if footer then
                row.settingsFooterMoved=true
                local note=row.settingsFooterNote
                if note:GetParent()~=row then note:SetParent(row) end
                local title=row.settingsLabel
                local titled=title and row.settingsTitle and row.settingsTitle~=""
                if titled then
                    title:Show();title:ClearAllPoints();title:SetPoint("TOPLEFT",0,0);title:SetWidth(rowWidth)
                    title:SetTextColor(unpack(T.muted))
                end
                note:ClearAllPoints();note:SetPoint("TOPLEFT",0,titled and -20 or 0);note:SetWidth(math.max(1,rowWidth-8));note:SetWordWrap(true)
                note:SetTextColor(unpack(T.muted))
                local height=note:GetStringHeight()
                if (issecretvalue and issecretvalue(height)) or type(height)~="number" or height~=height or height<0 or height==math.huge then height=32 end
                row:SetHeight(math.max(14,height)+(titled and 20 or 0)+12)
                if row.divider then row.divider:Hide() end
            end
            local show = row.sectionHeader or not row.section or row.section.expanded
            -- Tabbed pages (page.activeTab while building): only the selected tab's sections.
            if row.section and row.section.tab and self.selectedTab and row.section.tab ~= self.selectedTab then show = false end
            if row.visibleWhen then show=show and row.visibleWhen() end
            row:SetShown(show)
            return show
        end
        local flow,shown={},{}
        for _, row in ipairs(self.rows) do
            -- Rows on loan to another window belong to its layout until returned.
            if row.editBorrowed then
            elseif self.modeFooterLayout and row.settingsFooterNote and (not row.settingsFooterInlineWhen or not row.settingsFooterInlineWhen()) then footers[#footers+1]=row
            else flow[#flow+1]=row;shown[row]=Prepare(row,false) end
        end
        -- Collapsible sections (Developer) keep their heading as the way back in.
        local filled,group,groupFilled={},nil,{}
        for _,row in ipairs(flow) do
            if row.sectionHeader then group=nil
            elseif row.subsectionHeading then group=row
            elseif shown[row] then
                if row.section then filled[row.section]=true end
                if group then groupFilled[group]=true end
            end
        end
        for _,row in ipairs(flow) do
            local empty=(row.sectionHeader and not row.section.button and not filled[row.section]) or (row.subsectionHeading and not groupFilled[row])
            if shown[row] and empty then shown[row]=false;row:Hide() end
        end
        local cursor=0
        for _,row in ipairs(flow) do
            if shown[row] then
                if cursor>0 then cursor = cursor + (row.gapBefore or 0) end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", leftInset, -cursor)
                row.offset = cursor
                cursor = cursor + row:GetHeight() + (row.gapAfter or 4)
            end
        end
        local visibleFooters,footerHeight={},0
        for _,row in ipairs(footers) do
            if Prepare(row,true) then visibleFooters[#visibleFooters+1]=row;footerHeight=footerHeight+row:GetHeight()+8 end
        end
        if #visibleFooters>0 then
            -- Short pages rest their notes at the bottom; long pages scroll
            -- naturally past controls. Never overlay fields.
            cursor=math.max(cursor+12,scroll:GetHeight()-footerHeight-12)
            for _,row in ipairs(visibleFooters) do
                row:ClearAllPoints();row:SetPoint("TOPLEFT",self.contentInset,-cursor);row.offset=cursor
                cursor=cursor+row:GetHeight()+8
            end
        end
        self.cursor = cursor
        content:SetHeight(cursor + 12)
        local maximum = math.max(0, content:GetHeight() - scroll:GetHeight())
        bar:SetMinMaxValues(0, maximum)
        bar:SetValue(math.min(bar:GetValue(), maximum))
        bar:SetShown(maximum > 0)
    end
    scroll:SetScript("OnSizeChanged", function() page:Layout() end)
    function page:Refresh()
        for _, refresh in ipairs(self.refreshers) do refresh() end
        -- Settings shown on loan in Edit Mode can change which rows apply.
        if self.editRefreshed then self:editRefreshed() end
    end
    function page:FooterNote(note,inlineWhen)
        local row=note:GetParent().row
        assert(row,"Play The Game Tools: footer notes must belong to a settings row.")
        row.settingsFooterNote=note
        row.settingsFooterInlineWhen=inlineWhen
        if inlineWhen then
            local function Points(region)
                local out={};for i=1,region:GetNumPoints() do out[i]={region:GetPoint(i)} end;return out
            end
            local host,height,noteWidth=note:GetParent(),row:GetHeight(),note:GetWidth()
            local notePoints,labelPoints=Points(note),Points(row.settingsLabel)
            local labelWidth=row.settingsLabel:GetWidth()
            row.settingsFooterRestore=function()
                note:SetParent(host);note:ClearAllPoints();note:SetWidth(noteWidth)
                for _,point in ipairs(notePoints) do note:SetPoint(unpack(point)) end
                local label=row.settingsLabel;label:ClearAllPoints();label:SetWidth(labelWidth);label:SetTextColor(unpack(T.text))
                for _,point in ipairs(labelPoints) do label:SetPoint(unpack(point)) end
                row:SetHeight(height)
            end
        end
    end
    -- Only collapsible sections fold: the Developer page and the Quick Action
    -- Keyring page's Customize Look and Fine-Tune Animations. Other pages do not.
    function page:SetSectionExpanded(section, expanded)
        section.expanded = expanded
        if section.button then section.button.label:SetText(expanded and "Collapse" or "Expand") end
        if section.paintFold then section.paintFold() end
        self:Layout()
        if addon.CloseTimerColorPicker then addon:CloseTimerColorPicker() end
        if addon.CloseFontDropdown then addon:CloseFontDropdown() end
    end
    -- Scrolls to a section, given as a section, its index or its title. The
    -- first section is the top of the page. selectedSection remembers it.
    function page:ShowSection(section)
        if type(section) ~= "table" then
            local key = section
            section = nil
            for index, item in ipairs(self.sections) do
                if index == key or item.title == key then section = item end
            end
        end
        section = section or self.sections[1]
        self.selectedSection = section
        self:Layout()
        local header = section and section.header
        local offset = section and section ~= self.sections[1] and header:IsShown() and header.offset or 0
        bar:SetValue(math.max(0, offset - 8))
        if addon.CloseTimerColorPicker then addon:CloseTimerColorPicker() end
        if addon.CloseFontDropdown then addon:CloseFontDropdown() end
    end
    -- Tabs within a page: sections made while page.activeTab is set belong to
    -- that tab, and only the selected tab's sections show (still one scroll).
    -- onTabChanged lets the page paint its tab buttons.
    function page:SelectTab(id)
        if self.selectedTab == id then return end
        self.selectedTab = id
        bar:SetValue(0)
        if self.onTabChanged then self.onTabChanged(id) end
        self:Layout()
    end
    -- A search hit: scroll the page to the row and flash it.
    function page:Reveal(entry)
        if entry.onReveal then entry.onReveal() end
        if entry.section and entry.section.tab and entry.section.tab ~= self.selectedTab then self:SelectTab(entry.section.tab) end
        if entry.section then
            self.selectedSection = entry.section
            if not entry.section.expanded then self:SetSectionExpanded(entry.section, true) end
        end
        self:Layout()
        local row = entry.row
        if row and row:IsShown() then
            bar:SetValue(math.max(0, (row.offset or 0) - 8))
            -- entry.flash names a control outside the scroll (a page-header
            -- button) to outline instead of flashing the row.
            local target = entry.flash and entry.flash()
            if target and target:IsShown() then
                if not target.searchHighlight then target.searchHighlight = W.Outline(target, T.primary, "OVERLAY", -3, 1) end
            else
                target = row
                if not row.searchHighlight then row.searchHighlight = W.Fill(row, T.primary, "OVERLAY", 1, 0.08) end
            end
            target.searchHighlight:SetShown(true)
            target.searchEpoch = (target.searchEpoch or 0) + 1
            local epoch = target.searchEpoch
            C_Timer.After(1.5, function()
                if target.searchEpoch == epoch then target.searchHighlight:SetShown(false) end
            end)
        end
    end
    -- A fold section (page:Section(title, nil, "fold")) folds like the sidebar's
    -- groups: its faint plus spins half a turn, and on opening its rows fade in
    -- one after another. Folds last for the session.
    function page:FoldSection(section)
        local open = not section.expanded
        self:SetSectionExpanded(section, open)
        local Motion, plus = addon.Motion, section.fold and section.fold.plus
        if not Motion then return end
        if plus and plus.SetRotation then
            Motion:Start("page:spin:" .. tostring(section), { duration = 0.45, ease = Motion.OutQuint,
                update = function(p) plus:SetRotation(-math.pi * p) end, done = function() plus:SetRotation(0) end })
        end
        if not open then return end
        local rows = {}
        for _, row in ipairs(self.rows) do
            if row.section == section and not row.sectionHeader and row:IsShown() then rows[#rows + 1] = row end
        end
        local STAGGER, FADE = 0.03, 0.16
        local duration = FADE + STAGGER * math.max(0, #rows - 1)
        Motion:Start("page:fold:" .. tostring(section), { duration = duration, ease = Motion.Linear,
            update = function(_, t)
                local now = t * duration
                for i, row in ipairs(rows) do row:SetAlpha(math.max(0, math.min(1, (now - (i - 1) * STAGGER) / FADE))) end
            end,
            done = function() for _, row in ipairs(rows) do row:SetAlpha(1) end end })
    end
    -- A faint line after a heading that fades out to the right.
    function page:HeadingRule(row, heading, rightOf)
        local rule = row:CreateTexture(nil, "ARTWORK")
        rule:SetHeight(1)
        rule:SetTexture("Interface\\Buttons\\WHITE8X8")
        local c = T.lineStrong or T.line
        rule:SetVertexColor(1, 1, 1, 1)
        if rule.SetGradient and type(CreateColor) == "function" then
            pcall(rule.SetGradient, rule, "HORIZONTAL", CreateColor(c[1], c[2], c[3], 0.6), CreateColor(c[1], c[2], c[3], 0))
        else rule:SetVertexColor(c[1], c[2], c[3], 0.3) end
        local previous = row.layoutChildren
        function row:layoutChildren(width)
            if previous then previous(self, width) end
            local text = heading:GetStringWidth()
            if (issecretvalue and issecretvalue(text)) or type(text) ~= "number" or text ~= text then text = 120 end
            rule:ClearAllPoints()
            rule:SetPoint("LEFT", heading, "LEFT", math.min(text, heading:GetWidth()) + 10, 0)
            if rightOf then rule:SetPoint("RIGHT", rightOf, "LEFT", -6, 0) else rule:SetPoint("RIGHT", self, "RIGHT", 0, 0) end
        end
        row.headingRule = rule
        return rule
    end
    function page:Section(title, description, collapsible)
        -- Modern separates sections with more air than rows, so each group
        -- reads as one block; Blizzard keeps its tighter stock rhythm.
        local sectionGap = self.sectionGap or 32
        if self.cursor > 0 then self.cursor = self.cursor + sectionGap end
        local header = CreateFrame("Frame", nil, content)
        header:SetPoint("TOPLEFT", 0, -self.cursor)
        header:SetSize(400, description and 62 or 36)
        self.rows[#self.rows + 1] = header
        local section = { title = title, expanded = true, header = header, tab = self.activeTab }
        self.sections[#self.sections + 1] = section
        self.activeSection = section
        self.activeGroup = nil
        header.section, header.sectionHeader = section, true
        header.gapBefore = #self.sections > 1 and sectionGap or 0
        self.searchEntries[#self.searchEntries + 1] = { label = title, section = section, row = header, kind = "section" }
        -- Plain group heading on the canvas; rows below carry their own dividers.
        -- Only an explicitly collapsible section (Developer) gets a button.
        local heading = W.Heading(header, title, T.fontSize.section, 0, -8, 360, T.text)
        heading:SetPoint("TOPRIGHT", -92, -8)
        header.heading = heading
        if collapsible == true then
            section.button = W.Button(header, "Collapse", 76, 24, "secondary")
            section.button:SetPoint("TOPRIGHT", 0, -4)
            section.button:SetScript("OnClick", function() self:SetSectionExpanded(section, not section.expanded) end)
        elseif collapsible == "fold" then
            local fold = CreateFrame("Button", nil, header)
            fold:SetSize(20, 20); fold:SetPoint("TOPRIGHT", 0, -6)
            fold:RegisterForClicks("LeftButtonUp")
            fold.plus = fold:CreateTexture(nil, "ARTWORK")
            fold.plus:SetSize(8, 8); fold.plus:SetPoint("CENTER")
            addon.Media:ApplyTexture(fold.plus, "NavPlus")
            -- Faint while open, brighter while folded, brightest under the mouse.
            section.paintFold = function()
                local alpha = fold.hovered and 0.8 or (section.expanded and 0.3 or 0.55)
                fold.plus:SetVertexColor(T.text[1], T.text[2], T.text[3], alpha)
            end
            fold:SetScript("OnEnter", function() fold.hovered = true; section.paintFold() end)
            fold:SetScript("OnLeave", function() fold.hovered = false; section.paintFold() end)
            fold:SetScript("OnClick", function() self:FoldSection(section) end)
            section.fold = fold
            section.paintFold()
            heading:SetPoint("TOPRIGHT", -32, -8)
            self:HeadingRule(header, heading, fold)
        end
        if description then
            local note = W.Label(header, description, nil, 0, -34, 360, T.muted)
            note:SetPoint("TOPRIGHT", -8, -34)
        end
        self.cursor = self.cursor + header:GetHeight()
        return section
    end
    function page:Row(title, height, keywords)
        height = height or 52
        local row = CreateFrame("Frame", nil, content)
        row:SetPoint("TOPLEFT", 0, -self.cursor)
        row:SetSize(400, height)
        -- Rows sit directly on the canvas, separated by a single top hairline.
        row.divider = W.Fill(row, T.line, "BORDER")
        row.divider:ClearAllPoints(); row.divider:SetPoint("TOPLEFT"); row.divider:SetPoint("TOPRIGHT")
        row.divider:SetHeight(1)
        local label = W.Label(row, title, nil, 0, -17, 172)
        label:SetWordWrap(true)
        local controls = CreateFrame("Frame", nil, row)
        controls:SetPoint("TOPLEFT", 184, -10)
        controls:SetPoint("BOTTOMRIGHT", -14, 10)
        self.rows[#self.rows + 1] = row
        row.section = self.activeSection
        row.gapAfter = 0
        self.searchEntries[#self.searchEntries + 1] = { label = title, keywords = keywords, section = self.activeSection, row = row, kind = "setting" }
        controls.row, controls.rowLabel = row, label
        row.settingsHost,row.settingsLabel,row.settingsTitle,row.settingsGroup=controls,label,title,self.activeGroup
        self.cursor = self.cursor + height + 4
        return controls
    end
    -- options.rule: a faint line after the heading, fading out to the right.
    function page:Group(title, options)
        local row = CreateFrame("Frame", nil, content)
        row:SetSize(400, 32)
        row.section, row.gapBefore, row.gapAfter = self.activeSection, 12, 0
        local heading=title:gsub("(%a)([%w]*)",function(first,rest) return first:upper()..rest end)
        row.subsectionHeading=W.Heading(row, heading, T.fontSize.group, 0, -10, 360, T.secondary)
        if options and options.rule then self:HeadingRule(row, row.subsectionHeading) end
        row.settingsGroupTitle=title;self.activeGroup=title
        self.rows[#self.rows + 1] = row
        self.cursor = self.cursor + 42
    end
    -- Full-cell click targets and per-setting search entries; wraps to 1-3 columns.
    function page:ToggleGrid(items, options)
        local controls = self:Row("", 38)
        local row = controls.row
        controls.rowLabel:Hide()
        controls:ClearAllPoints(); controls:SetAllPoints(row)
        local cells = {}
        table.remove(self.searchEntries) -- replace the empty row metadata
        for i, item in ipairs(items) do
            local cell = CreateFrame("Button", nil, controls)
            cell:EnableMouse(true); cell:RegisterForClicks("LeftButtonUp")
            local toggle = W.Button(cell, "", 30, 30, "checkbox")
            toggle:SetPoint("TOPLEFT", -7, -6)
            local label = W.Label(cell, item.label, nil, 28, -13, 120)
            label:SetWordWrap(true)
            local function Click() item.set(not item.get()); self:Refresh() end
            cell:SetScript("OnClick", Click); toggle:SetScript("OnClick", Click)
            -- The whole cell is the hit target, so hovering it lights the box too.
            cell:HookScript("OnEnter", function() toggle.hovered = true; toggle:RefreshAppearance() end)
            cell:HookScript("OnLeave", function() toggle.hovered = false; toggle:RefreshAppearance() end)
            self.refreshers[#self.refreshers + 1] = function() toggle:SetSelected(item.get()) end
            self.searchEntries[#self.searchEntries + 1] = {label=item.label,section=self.activeSection,row=row,kind="setting"}
            cells[i] = {frame=cell,button=toggle,label=label}
        end
        function row:layoutChildren(width)
            local columns = math.max(1, math.min(options and options.maxColumns or 3, #items, math.floor(width / (options and options.minimumCellWidth or 180))))
            local cellWidth = width / columns
            self:SetHeight(math.ceil(#items / columns) * 42)
            for i, cell in ipairs(cells) do
                cell.frame:ClearAllPoints(); cell.frame:SetSize(cellWidth, 42)
                cell.frame:SetPoint("TOPLEFT", ((i-1)%columns)*cellWidth, -math.floor((i-1)/columns)*42)
                cell.label:SetWidth(cellWidth-36)
            end
        end
        self.toggleGrids = self.toggleGrids or {}; self.toggleGrids[#self.toggleGrids+1] = cells
        row.settingsToggles=cells
        return cells
    end
    function page:Finish()
        content:SetHeight(self.cursor + 12)
        self:Layout()
        self:Refresh()
    end
    return page
end

