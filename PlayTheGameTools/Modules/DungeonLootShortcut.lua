local _,addon=...
if not addon.Edition or addon.Edition.name~="Forever" then return end
local M=addon.DungeonLoot
local function Number(v)
    return not (issecretvalue and issecretvalue(v)) and type(v)=="number" and v==v and math.abs(v)<=100000
end
local function OutsideCombat()
    local ok,lock=pcall(InCombatLockdown)
    local valid,combat=pcall(UnitAffectingCombat,"player")
    return ok and valid and lock==false and combat==false
end
-- An older showShortcut switch may remain in saved profiles; it is no longer
-- read. While the module is on, its shortcut is in the Quick Actions ring.
function M.InitializeShortcutSettings(db)
    if db.shortcutLocked==nil then db.shortcutLocked=false end
    assert(type(db.shortcutLocked)=="boolean","Invalid Dungeon Loot shortcut preference.")
    if db.shortcutSize==nil then db.shortcutSize=40 end
    if db.shortcutOpacity==nil then db.shortcutOpacity=100 end
    assert(Number(db.shortcutSize) and db.shortcutSize>=24 and db.shortcutSize<=72 and db.shortcutSize%2==0,"Invalid Dungeon Loot icon size.")
    assert(Number(db.shortcutOpacity) and db.shortcutOpacity>=25 and db.shortcutOpacity<=100 and db.shortcutOpacity%5==0,"Invalid Dungeon Loot icon opacity.")
    if db.shortcutPosition==nil then db.shortcutPosition={x=-230,y=-140} end
    assert(type(db.shortcutPosition)=="table" and Number(db.shortcutPosition.x) and Number(db.shortcutPosition.y),"Invalid Dungeon Loot shortcut position.")
end
-- The ring icon, the binding and the page header open the Dungeon Loot
-- window on the dungeon index. It is an unprotected frame, so it opens in
-- combat too. A module that is off opens its settings page instead, outside
-- combat, and is never turned on.
function M:OpenDungeonLoot()
    if not addon.initialized then return false end
    if not self.active then
        if not OutsideCombat() then print("Play The Game Tools: open Dungeon Loot outside combat.");return false end
        if addon.editMode then addon:SetEditMode(false) end
        if not addon.configWindow or not addon.configWindow:IsShown() then addon:ToggleConfig() end
        addon:SelectConfigPage("dungeonLoot")
        self.view.dungeon=nil;self.view.tab="loot"
        return true
    end
    if addon.editMode and OutsideCombat() then addon:SetEditMode(false) end
    local window=self:CreateBrowserWindow()
    window:Show()
    self:Navigate(nil)
    return true
end
-- The page header's Open Dungeon Loot button.
function M:OpenWindow() return self:OpenDungeonLoot() end
-- Native bindings use this shared entry point, independent of icon visibility.
BINDING_HEADER_PTGTOOLS="Play The Game Tools"
BINDING_NAME_PTGTOOLS_DUNGEON_LOOT="Open Dungeon Loot"
function PlayTheGameToolsOpenDungeonLoot() return M:OpenDungeonLoot() end
local QUICK_ACTION="dungeonLoot"
-- A full 64 px icon; the old loot-roll button art sat off-centre in the ring.
local LOOT_ICON="Interface\\Icons\\INV_Misc_Dice_01"
-- Size, border and order are set on the Quick Actions page. The saved
-- shortcutSize stays validated in profiles but no longer sizes the icon.
function M:ApplyShortcutAppearance()
    if not self.shortcut or not OutsideCombat() then return end
    addon.QuickActions:SetActionOpacity(QUICK_ACTION,self.db.shortcutOpacity/100)
end
function M:SetShortcutOption(key,value)
    if not OutsideCombat() then return false end
    local valid=key=="shortcutOpacity" and Number(value) and value>=25 and value<=100 and value%5==0
    if not valid then return false end
    self.db[key]=value;self:SyncShortcut();return true
end
-- The icon lives in the shared ring, so position controls act on its launcher.
function M:ResetShortcutPosition()
    if not OutsideCombat() then return false end
    return addon.QuickActions:ResetPosition()
end
function M:EditShortcutPosition()
    if not self.active or not OutsideCombat() then return false end
    self:SyncShortcut()
    return addon.QuickActions:EditPosition()
end
function M:CreateDungeonShortcut()
    if self.shortcut or not OutsideCombat() then return end
    self.shortcut=addon.QuickActions:AddAction(QUICK_ACTION,{order=20,texture=LOOT_ICON,color={.38,.66,.96},
        title="Dungeon Loot",hint="Click to open.",combat=true,
        onClick=function() if self.active then self:OpenDungeonLoot() end end})
    self:ApplyShortcutAppearance()
end
function M:SyncShortcut()
    self.shortcutEvents:UnregisterAllEvents()
    if self.active then
        self.shortcutEvents:RegisterEvent("PLAYER_REGEN_DISABLED")
        self.shortcutEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
        self.shortcutEvents:RegisterEvent("UPDATE_BINDINGS")
    end
    if not self.active then
        self:CancelShortcutBinding()
        addon.QuickActions:SetAvailable(QUICK_ACTION,false)
        return
    end
    if OutsideCombat() then self:CreateDungeonShortcut();self:ApplyShortcutAppearance() end
    addon.QuickActions:SetAvailable(QUICK_ACTION,true)
end
function M:InitializeShortcut()
    M.InitializeShortcutSettings(self.db)
    self.shortcutEvents=CreateFrame("Frame")
    self.shortcutEvents:SetScript("OnEvent",function(_,event)
        if event=="UPDATE_BINDINGS" then
            if not self.binder.writing and self.settingsPage and self.settingsPage:IsShown() then self.settingsPage:Refresh() end
        elseif event=="PLAYER_REGEN_DISABLED" then self:CancelShortcutBinding()
        else self:SyncShortcut() end
    end)
end

-- Hardware-driven binding editor (Core/KeyBindingCapture.lua). The selected
-- key replaces its current action; failed writes restore both that action and
-- Dungeon Loot's previous keys.
local ACTION="PTGTOOLS_DUNGEON_LOOT"
M.binder=addon.KeyBindingCapture.New({action=ACTION,name="Dungeon Loot",cleared="Dungeon Loot keybinding cleared.",
    isActive=function() return M.active end,page=function() return M.settingsPage end})
function M:ShortcutBindingKeys() return self.binder:Keys() end
function M:ShortcutBindingLabel() return self.binder:Label() end
function M:SaveShortcutBinding(key) return self.binder:Save(key) end
function M:CancelShortcutBinding() self.binder:Cancel() end
function M:CaptureShortcutBinding()
    local ok=self.binder:Capture(function(saved,message)
        self.bindingStatus=message
        if saved and self.settingsPage then self.settingsPage:Refresh() end
    end)
    self.bindingCapture=self.binder.frame
    return ok
end
