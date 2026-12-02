local _, addon = ...

-- The one way gameplay code reaches the settings window. The window, its
-- pages, search, previews, the Edit Mode bar and the reload prompt belong to
-- the settings code (Config/), which gameplay code never calls by name: every
-- function here is safe before that code has built anything.
--
-- Settings never show during combat. A request made in combat opens the
-- window when combat ends; combat starting closes it (Config/Window.lua).

local function InCombat() return InCombatLockdown() or UnitAffectingCombat("player") end

-- True when the settings code is available to build the window.
function addon:LoadSettings()
    return type(self.CreateConfig) == "function"
end

-- The settings window frame, or nil before it is first built.
function addon:SettingsWindow()
    return self.configWindow
end

function addon:SettingsShown()
    local window = self.configWindow
    return window ~= nil and window:IsShown() == true
end

-- The page on screen ("home", "globalSettings" or a module id), or nil.
function addon:SettingsPage()
    return self:SettingsShown() and self.configWindow.selectedPage or nil
end

-- Frames that belong to the settings window or its Edit Mode bar.
function addon:IsSettingsFrame(frame)
    return frame ~= nil and (frame == self.configWindow or frame == self.editWindow or frame == self.previewPopout)
end

-- Redraws the settings window's header and visible page after a change made
-- elsewhere; does nothing while the window has never been built.
function addon:RefreshSettings()
    if self.configWindow and self.RefreshConfig then self:RefreshConfig() end
end

-- One waiting request; a later one in the same fight replaces it.
local pending, waiter
local function OpenAfterCombat(page, section)
    local waiting = pending ~= nil
    pending = { page = page, section = section }
    if waiting then return end
    if not waiter then
        waiter = CreateFrame("Frame")
        waiter:SetScript("OnEvent", function(frame)
            frame:UnregisterEvent("PLAYER_REGEN_ENABLED")
            local request = pending
            pending = nil
            if request then addon:OpenSettings(request.page, request.section) end
        end)
    end
    waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
    print("Play The Game Tools: settings open when combat ends.")
end

-- Shows the settings window: on page when given ("home", "globalSettings" or
-- a module id), scrolled to section (a page:ShowSection argument) when given.
-- Leaves Edit Mode first. In combat the request waits for combat to end.
function addon:OpenSettings(page, section)
    if InCombat() then
        OpenAfterCombat(page, section)
        return false
    end
    if self.editMode then self:SetEditMode(false) end
    if not self:LoadSettings() then return false end
    if not self.configWindow then self:CreateConfig() end
    if not self.configWindow:IsShown() then self.configWindow:Show() end
    if page then self:SelectConfigPage(page) end
    if section then
        local shown = self.configWindow.pages[self.configWindow.selectedPage]
        if shown and shown.ShowSection then shown:ShowSection(section) end
    end
    return true
end

-- /ptg with no word: leaves Edit Mode (returning to the window), or opens
-- and closes the window.
function addon:ToggleConfig()
    if self.editMode then self:SetEditMode(false); return true end
    if self:SettingsShown() then self.configWindow:Hide(); return true end
    return self:OpenSettings()
end

-- Developer Mode has no sidebar row; /ptg dev opens it.
function addon:OpenDeveloperPage()
    for _, id in ipairs(self.moduleOrder) do
        if self.modules[id].developer then return self:OpenSettings(id) end
    end
    return false
end

-- /ptg resetwindow: centres the settings window and opens it.
function addon:ResetSettingsWindow()
    if InCombat() then print("Play The Game Tools: reset the configuration window outside combat."); return false end
    if not self:LoadSettings() then return false end
    return self:ResetConfigWindowPosition()
end

-- The /ptg command; registered by Shared/Runtime/Boot.lua once the addon has started.
function addon:SettingsCommand(text)
    local command = type(text) == "string" and text:lower():match("^%s*(%S*)%s*$") or ""
    if command == "resetwindow" then return self:ResetSettingsWindow() end
    if command == "dev" then return self:OpenDeveloperPage() end
    return self:ToggleConfig()
end
