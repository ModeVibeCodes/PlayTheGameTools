local addonName, addon = ...
-- Package failure must stop before ADDON_LOADED can initialize/migrate settings.
if addon.Edition and not addon.Edition:CheckClient() then return end
addon.developmentPhase="Dev Phase 8.21 — Death Knight Recovery"
function addon:BuildIdentification()
    local ok,version=false,nil
    if C_AddOns and type(C_AddOns.GetAddOnMetadata)=="function" then
        ok,version=pcall(C_AddOns.GetAddOnMetadata,addonName,"Version")
    end
    if not ok or (issecretvalue and issecretvalue(version)) or type(version)~="string" or version=="" then version="unknown" end
    self.buildVersion=version:sub(1,48)
    return "v"..self.buildVersion.." | "..self.developmentPhase
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, _, loadedName)
    if loadedName ~= addonName or addon.initialized then
        return
    end
    self:UnregisterEvent("ADDON_LOADED")
    if addon.Edition and not addon.Edition:CheckClient() then return end
    addon.Media:AttachLibrary()
    addon:InitializeDatabase()
    addon.Media:EnsureSharedMedia()
    addon.Media:DiscoverMedia()
    -- Before modules or settings build frames; a theme change applies on the next reload.
    addon:ApplyInterfaceTheme(addon.db.window.theme)
    local ok,reason=pcall(addon.InitializeModules,addon)
    if not ok then addon.ProfileManager:InitializationFailed(reason);error(reason) end
    addon.ProfileManager:CommitInitialization()
    addon.initialized = true
    addon:InitializeDisplayModes()
    addon.Media:Initialize()
    addon.GlobalSettings:Start()
    addon.ProfileManager:Start()
    if not addon.Edition or addon.Edition.name ~= "Forever" then
        addon.PartyCooldownSessions:Initialize(PTGToolsDB)
    end
    addon.ReloadManager:Start()
    -- Version, update notice and how to open the settings (Core/VersionCheck.lua).
    addon.VersionCheck:Announce()
    -- One chat line if v2 just reset this profile's old display styling.
    addon.StyleReset:Announce()

    SLASH_PLAYTHEGAMETOOLS1 = "/ptg"
    SlashCmdList.PLAYTHEGAMETOOLS = function(text)
        local command=type(text)=="string" and text:lower():match("^%s*(%S*)%s*$") or ""
        if command=="resetwindow" then addon:ResetConfigWindowPosition();return end
        -- Developer Mode is reached only here, not from the sidebar.
        if command=="dev" then addon:OpenDeveloperPage();return end
        addon:ToggleConfig()
    end
end)
