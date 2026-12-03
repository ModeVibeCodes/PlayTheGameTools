local _, addon = ...
local M, P, W, T = addon.ForeverClassTraining, addon.ForeverTrainingData, addon.ConfigWidgets, addon.Theme

-- The Class Training window (Open Class Training): Upcoming Abilities and
-- Available & Known. The settings page is PlayTheGameTools_Options/Modules/ClassTraining/Settings.lua.

-- The Class Training window's lists: the same pooled rows the settings page
-- used to hold, under two tabs. Rendering reads the module's last spellbook
-- result only, so it is safe in combat; the spellbook itself is re-read
-- outside combat.
local TABS={"Upcoming Abilities","Available & Known"}
function M:CreateTrainingBrowser(parent)
    local host=CreateFrame("Frame",nil,parent);host:SetAllPoints()
    local nav=CreateFrame("Frame",nil,host)
    nav:SetPoint("TOPLEFT");nav:SetPoint("TOPRIGHT");nav:SetHeight(36)
    local page = W.Page(host, 420)
    page:ClearAllPoints();page:SetPoint("TOPLEFT",0,-42);page:SetPoint("BOTTOMRIGHT")
    page.host,page.selectedTab,page.tabButtons=host,TABS[1],{}
    for _,title in ipairs(TABS) do
        local tab=title
        local b=W.Button(nav,title,150,32,"roundedTab")
        b.underline=b.selectionEdge;if b.underline then b.underline:Hide() end
        b:SetScript("OnClick",function() page:SelectTab(tab) end)
        page.tabButtons[#page.tabButtons+1]=b;b.tab=title
    end
    host:SetScript("OnSizeChanged",function() W.LayoutModePills(page.tabButtons,host:GetWidth()) end)
    local summary = page:Row("", 42)
    summary.rowLabel:Hide();summary:ClearAllPoints();summary:SetPoint("TOPLEFT",10,-10);summary:SetPoint("BOTTOMRIGHT",-10,10)
    page.statusLabel = W.Label(summary, "", nil, 0, 0, 200, T.muted)
    page.totalLabel = W.Label(summary, "", nil, 0, 0, 270, T.text)
    page.totalLabel:ClearAllPoints(); page.totalLabel:SetPoint("TOPRIGHT"); page.totalLabel:SetJustifyH("RIGHT")
    summary.row:EnableMouse(true)
    summary.row:SetScript("OnEnter", function(owner)
        if GameTooltip then
            GameTooltip:SetOwner(owner, "ANCHOR_RIGHT"); GameTooltip:SetText("Estimated training cost")
            GameTooltip:AddLine("Catalog prices before trainer discounts. Includes unlearned abilities at your level with confirmed prerequisites. Uncertain entries are excluded.", 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end
    end)
    summary.row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    page.trainingRows,page.levelHeaders={},{}
    page.baseRows={}
    for _,row in ipairs(page.rows) do page.baseRows[#page.baseRows+1]=row end
    function page:EnsureCatalogRows()
    if self.catalogVersion==P.version or self.buildingRows then return end
    self.buildingRows=true;self.catalogVersion=P.version
    for _,item in ipairs(self.trainingRows) do item.record=nil;item.visible=false;item.control.row:Hide() end
    for _,heading in pairs(self.levelHeaders) do heading.row:Hide() end
    self.rows={};for _,row in ipairs(self.baseRows) do self.rows[#self.rows+1]=row end
    local priorLevel
    for i, record in ipairs(P.records) do
        if record.level ~= priorLevel then
            if not page.levelHeaders[record.level] then
            local heading = page:Row("", 34)
            heading.rowLabel:Hide(); heading:Hide()
            local text = W.Heading(heading.row, "Level " .. record.level, 20, 10, -7, 300, T.primary)
            page.levelHeaders[record.level] = {row=heading.row, label=text}
            local level = record.level
            heading.row.visibleWhen = function() return page.levelVisible and page.levelVisible[level] == true end
            else self.rows[#self.rows+1]=page.levelHeaders[record.level].row end
            priorLevel = record.level
        end
        if not page.trainingRows[i] then
        local control = page:Row("", 32, {"class", "training"})
        control.rowLabel:Hide(); control:ClearAllPoints(); control:SetAllPoints(control.row)
        local icon = control:CreateTexture(nil, "ARTWORK")
        icon:SetSize(26, 26); icon:SetPoint("LEFT", 9, 0); icon:SetTexCoord(0.07,0.93,0.07,0.93)
        local label = W.Label(control, "", nil, 0, 0, 250, T.text)
        label:ClearAllPoints(); label:SetPoint("LEFT", icon, "RIGHT", 9, 0)
        label:SetPoint("RIGHT", control, "RIGHT", -166, 0); label:SetWordWrap(false)
        local cost = W.Label(control, "", nil, 0, 0, 146, T.text)
        cost:ClearAllPoints(); cost:SetPoint("RIGHT", -10, 0); cost:SetJustifyH("RIGHT")
        local item = {control=control, label=label, icon=icon, cost=cost, record=record}
        control.row.visibleWhen = function() return item.visible == true end
        control.row:EnableMouse(true)
        control.row:SetScript("OnEnter", function(owner)
            if not GameTooltip then return end
            GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
            if not item.record then return end
            local name = M:SpellPresentation(item.record); GameTooltip:SetText(name)
            GameTooltip:AddLine("Estimated price before trainer discounts.",0.7,0.7,0.7,true); GameTooltip:Show()
        end)
        control.row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        page.trainingRows[i] = item
        else self.rows[#self.rows+1]=page.trainingRows[i].control.row end
        page.trainingRows[i].record=record
    end
    if self.emptyControl then self.rows[#self.rows+1]=self.emptyControl.row end
    self.buildingRows=false
    end
    page.emptyControl = page:Row("", 48); page.emptyControl.rowLabel:Hide()
    page.emptyLabel = W.Label(page.emptyControl.row, "", nil, 10, -12, 440, T.muted)
    page.emptyControl.row.visibleWhen = function() return page.visibleCount==0 end
    function page:SelectTab(title)
        if self.selectedTab~=title then self.selectedTab=title;self.scrollbar:SetValue(0) end
        self:RenderTraining()
    end
    function page:RenderTraining()
        if self.buildingRows then return end
        self:EnsureCatalogRows()
        local lookup = {}
        for _, result in ipairs(M.rows or {}) do lookup[result.record.id] = result end
        local title = self.selectedTab
        for _,b in ipairs(self.tabButtons) do
            local selected=b.tab==title
            b:SetSelected(selected);if b.underline then b.underline:SetShown(selected) end
        end
        self.visibleCount, self.levelVisible = 0, {}
        local stale = M.dirty or not M:OutsideCombat()
        self.statusLabel:SetText(not M.active and "" or ((M.message or "No spellbook data") .. (stale and " · Pending" or "")))
        self.totalLabel:SetText("Training total  " .. (M.rows and M:MoneyText(P.TrainingTotal(M.rows)) or "—"))
        for _, item in ipairs(self.trainingRows) do
            local result = item.record and lookup[item.record.id]
            local upcoming=result and result.tab~="Learned" and M.snapshot and M.snapshot.level and result.record.level>M.snapshot.level
            item.result,item.visible=result,result~=nil and ((title=="Upcoming Abilities" and upcoming) or (title=="Available & Known" and not upcoming))
            if item.visible then
                self.visibleCount = self.visibleCount + 1; self.levelVisible[item.record.level] = true
                local name, icon = M:SpellPresentation(item.record)
                item.icon:SetTexture(icon)
                item.label:SetText(name)
                item.cost:SetText(result.tab=="Learned" and (result.known and "Known" or "Superseded") or M:MoneyText(item.record.cost))
            end
        end
        self.emptyLabel:SetText(not M.active and "Enable Class Training to view your abilities." or
            (M.rows and "No abilities in this tab." or (M.message or "No spellbook data.")))
        self:Layout()
    end
    page.refreshers[#page.refreshers+1] = function() page:RenderTraining() end
    self.trainingBrowser = page
    page:Finish()
    W.LayoutModePills(page.tabButtons,host:GetWidth())
    return page
end

-- The standalone Class Training window. Created on first open; it keeps its
-- place for the session and closes with Escape.
function M:CreateTrainingWindow()
    if self.trainingWindow then return self.trainingWindow end
    local window=W.BrowserWindow({name="PlayTheGameToolsClassTrainingWindow",title="Class Training",width=560,height=600,module=self,
        onShow=function()
            -- Re-reads the spellbook outside combat; in combat it marks the
            -- list pending and shows the last result.
            if self.active then self:RefreshTraining() end
            if self.trainingBrowser then self.trainingBrowser:RenderTraining() end
        end})
    self.trainingWindow=window
    self:CreateTrainingBrowser(window.body)
    return window
end

-- tab: "Upcoming Abilities" or "Available & Known"; nil keeps the last one.
function M:OpenTrainingWindow(tab)
    local window=self:CreateTrainingWindow()
    if tab then self.trainingBrowser.selectedTab=tab end
    if window:IsShown() then self.trainingBrowser:SelectTab(self.trainingBrowser.selectedTab)
    else window:Show() end
    return true
end

-- The page header's Open Class Training button.
function M:OpenWindow() return self:OpenTrainingWindow() end

function M:UpdateTrainingPage()
    if self.trainingPage and self.trainingPage:IsShown() and self:OutsideCombat() then self.trainingPage:Refresh() end
    if self.trainingWindow and self.trainingWindow:IsShown() then self.trainingBrowser:RenderTraining() end
end
