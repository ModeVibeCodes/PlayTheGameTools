local addon = select(2, ...).addon
local M, W, T = addon.ForeverClassTraining, addon.ConfigWidgets, addon.Theme

-- Settings only. Upcoming Abilities and Available & Known are browsing, so
-- they open in the Class Training window (Open Class Training, below).
function M:CreateConfigPage(parent)
    local page = W.Page(parent, 480)
    -- No Refresh button: SPELLS_CHANGED, LEARNED_SPELL_IN_SKILL_LINE, trainer and
    -- level events (and opening this page) re-read the spellbook outside combat.
    local general=page:Section("General")
    local function applyFeature(key,value)
        self.db[key]=value
        if key=="levelAlerts" and not value then
            self.pendingDing,self.pendingGuildDing=nil,nil
            self.guildDingDraft=nil
            self.guildDingStatus=nil
            self:ResetLevelTime()
            if self.dingWindow then self.dingWindow:Hide() end
        elseif key=="levelAlerts" then self:RequestLevelPlayed() end
        self:SyncTrainingDisplays()
    end
    -- While the module is on, its shortcut is in the Quick Actions ring.
    page:ToggleGrid({
        {label="Level Up Window",get=function() return self.db.levelAlerts~=false end,set=function(v) applyFeature("levelAlerts",v) end},
    },{maxColumns=2})
    page:Section("Level Up Window")
    local previewRow=page:Row("Level Up Window",42)
    page.popupPreviewButton=W.Button(previewRow,"Preview",100,26,"secondary")
    page.popupPreviewButton:SetPoint("LEFT")
    page.popupPreviewButton:SetScript("OnClick",function() self:PreviewDing() end)
    local options={}
    for _,spec in ipairs({{"Guild Ding Message","guildDing"},{"Time to Level","showLevelTime"},{"Player Money","showPlayerMoney"},{"Professions","showProfessions"},{"Secondary Professions","showSecondaryProfessions"}}) do
        local key=spec[2]
        options[#options+1]={label=spec[1],get=function() return self.db[key]~=false end,set=function(v)
            if key=="guildDing" then
                self.db[key]=v;self.pendingGuildDing=nil;self.guildDingDraft=nil
                self:SetGuildDingStatus(v and "Manual guild draft after next level-up." or "Guild message preparation disabled.")
                self:UpdateDingActions()
            else self:SetPopupOption(key,v) end
        end}
    end
    page:ToggleGrid(options,{maxColumns=2})
    page.guildMessageStatus=W.Label(page:Row("Guild Message Status",58),"",nil,0,0,270,T.muted)
    page.guildMessageStatus:SetWordWrap(true)
    page.guildPrepareButton=W.Button(page:Row("Guild Message Draft",42),"Prepare Message",140,26,"secondary")
    page.guildPrepareButton:SetPoint("LEFT")
    page.guildPrepareButton:SetScript("OnClick",function() self:PrepareGuildDing() end)
    for _,spec in ipairs({{"Window Width","popupWidth",420,600,20},{"Window Scale","popupScale",75,125,5},{"Title Text Size","popupTitleSize",22,34,1},{"Ability Text Size","popupAbilitySize",10,16,1},{"Detail Text Size","popupDetailSize",10,16,1},{"Background Opacity","popupOpacity",25,100,5}}) do
        local key=spec[2]
        page.refreshers[#page.refreshers+1]=W.Slider(page:Row(spec[1],48),spec[3],spec[4],spec[5],
            function() return self:PopupValue(key) end,function(v) self:SetPopupOption(key,v) end,
            (key=="popupScale" or key=="popupOpacity") and "%" or "")
    end
    page:Section("Shortcut Icon & Menu")
    local menuOptions={}
    for _,spec in ipairs({{"Show Current Currency","flyoutShowMoney"},{"Show Total Cost Per Level","flyoutShowLevelCost"},{"Show Total Training Cost","flyoutShowTrainingTotal"}}) do
        local key=spec[2]
        menuOptions[#menuOptions+1]={label=spec[1],get=function() return self.db[key]~=false end,set=function(v)
            self.db[key]=v
            if self.trainingFlyout and self.trainingFlyout:IsShown() and self:OutsideCombat() then self:RenderTrainingFlyout() end
        end}
    end
    page:ToggleGrid(menuOptions,{maxColumns=2})
    for _,spec in ipairs({{"Popout Background Opacity","flyoutOpacity",10,100,5},{"Popout Text Size","flyoutTextSize",10,18,1}}) do
        local key=spec[2]
        page.refreshers[#page.refreshers+1]=W.Slider(page:Row(spec[1],48),spec[3],spec[4],spec[5],
            function() return key=="flyoutOpacity" and self:FlyoutOpacity() or self:FlyoutTextSize() end,function(v)
                self.db[key]=v
                if self.trainingFlyout and self.trainingFlyout:IsShown() and self:OutsideCombat() then self:RenderTrainingFlyout() end
            end,key=="flyoutOpacity" and "%" or "")
    end
    -- One scroll: Level Up Window shows while its window is on, and Shortcut
    -- Icon & Menu follows the module switch alone (the old tab gating).
    for _,row in ipairs(page.rows) do
        local index
        for i,section in ipairs(page.sections) do if row.section==section then index=i end end
        local visible=row.visibleWhen
        if index==2 then row.visibleWhen=function() return M.active and M.db.levelAlerts~=false and (not visible or visible()) end
        elseif index==3 then row.visibleWhen=function() return M.active and (not visible or visible()) end end
    end
    function page:RenderSettings()
        self.popupPreviewButton:SetEnabled(M.active and M.db.levelAlerts~=false and M:OutsideCombat())
        self.guildMessageStatus:SetText(M.guildDingStatus or "Manual guild draft after next level-up.")
        M:UpdateDingActions()
        self:Layout()
    end
    page.refreshers[#page.refreshers+1] = function() page:RenderSettings() end
    page:SetScript("OnShow", function() if self.active then self:RefreshTraining() end end)
    self.trainingPage = page
    page:Finish()
    return page
end
