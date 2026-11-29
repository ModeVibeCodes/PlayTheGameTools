"""Quick Icon appearance, shared Edit Mode and the settings page's hardware binding editor."""
from harness import load

lua,_=load()
lua.execute(r'''
    local M,pm=addon.DungeonLoot,addon.PositionManager
    local action='PTGTOOLS_DUNGEON_LOOT'
    local bindings={F1='UNRELATED',['CTRL-D']='OTHER_ACTION'};local saved=0
    function GetBindingKey(a)
        local keys={};for key,owner in pairs(bindings) do if owner==a then keys[#keys+1]=key end end
        table.sort(keys);return unpack(keys)
    end
    function GetBindingAction(key) return bindings[key] or '' end
    function GetCurrentBindingSet() return 2 end
    function SetBinding(key,owner) bindings[key]=owner;FireEvent('UPDATE_BINDINGS');return true end
    function SaveBindings(set) assert(set==2);saved=saved+1 end
    function IsShiftKeyDown() return false end
    function IsControlKeyDown() return true end
    function IsAltKeyDown() return false end
    -- The settings page holds the former General content; the lists are a window.
    local function Settings()
        if not addon.configWindow or not addon.configWindow:IsShown() then addon:ToggleConfig() end
        addon:SelectConfigPage('dungeonLoot')
        return M.settingsPage
    end
    addon:SetModuleEnabled('dungeonLoot',true)
    local S=Settings()
    local b=M.shortcut;local e=pm.elements.quickActionsLauncher;local launcher=addon.QuickActions.launcher
    assert(b and e and b.mouse and launcher.mouse and b.icon and b.edge and b.backing and b.ring==nil,'solid disc border, no dot ring')
    assert(b.icon.texture=='Interface\\Icons\\INV_Misc_Dice_01' and b.icon:GetWidth()>0,'a full 64 px dice icon, explicitly sized')
    assert(e.label=='Quick Action Keyring' and e.draggable and e.editMode and not e.supportsAnchoring)
    assert(not pm.elements.dungeonLootShortcut,'only the launcher is an Edit Mode element')
    local function Click(label)
        local button=({['Set Keybinding']=S.bindingControl.set,['Clear Keybinding']=S.clearBinding})[label]
        if not button then error('Missing '..label) end
        button.scripts.OnClick(button)
    end
    local titles={};for _,section in ipairs(S.sections) do titles[#titles+1]=section.title end
    assert(table.concat(titles,'|')=='Quick Icon|Keybinding|Dungeon Data','settings sections')
    assert(S.bindingControl.field:GetText()=='Not bound')
    -- Icon size moved to the Quick Actions page; opacity stays here.
    assert(S.iconSize==nil,'no per-module size slider')
    S.iconOpacity.slider:SetValue(60)
    assert(M.db.shortcutSize==40 and b:GetWidth()==addon.QuickActions.db.iconSize and b.alpha==.6)
    assert(not M:SetShortcutOption('shortcutSize',64) and not M:SetShortcutOption('shortcutOpacity',0))
    assert(M:EditShortcutPosition() and addon.editMode and pm.selected=='quickActionsLauncher')
    assert(e.decoration.handle:IsShown())
    assert(pm:SetOffsets(e.id,120,-80))
    assert(addon.db.positions.quickActionsLauncher.x==120 and addon.db.positions.quickActionsLauncher.y==-80)
    assert(M.db.shortcutPosition.x==-230 and M.db.shortcutPosition.y==-140,'legacy icon position left untouched')
    launcher.scripts.OnClick(launcher);assert(addon.editMode,'edit clicks select instead of opening the ring')
    launcher.centerX=700;launcher.centerY=500
    launcher.scripts.OnDragStart(launcher);assert(e.dragging)
    launcher.scripts.OnDragStop(launcher);assert(not e.dragging)
    addon:SetEditMode(false);assert(launcher.mouse,'shared Edit Mode must not leave the launcher mouse-disabled')
    Settings()
    Click('Set Keybinding')
    local capture=M.bindingCapture
    assert(capture:IsShown() and capture.keyboard and capture.propagate==false)
    capture.scripts.OnKeyDown(capture,'LSHIFT');assert(saved==0)
    capture.scripts.OnKeyDown(capture,'D')
    assert(bindings['CTRL-D']==action and saved==1 and not capture:IsShown() and not capture.keyboard and capture.propagate)
    assert(S.bindingControl.field:GetText()=='CTRL-D' and not S.bindingControl.field.keyboard and not S.bindingControl.field.mouse)
    bindings['ALT-D']=action;FireEvent('UPDATE_BINDINGS');assert(S.bindingControl.field:GetText()=='ALT-D, CTRL-D');bindings['ALT-D']=nil
    local ok,reason=M:SaveShortcutBinding('F1')
    assert(ok and bindings.F1==action and not bindings['CTRL-D'],'chosen key overrides its previous action')
    assert(M:SaveShortcutBinding('CTRL-D') and not bindings.F1);bindings.F1='UNRELATED'
    -- Failure before any write when ownership cannot be read.
    local getAction=GetBindingAction;GetBindingAction=function() error('unavailable') end
    assert(not M:SaveShortcutBinding('F3') and bindings['CTRL-D']==action and not bindings.F3)
    GetBindingAction=getAction
    local setBinding=SetBinding;SetBinding=function(key,owner) if key=='F5' then return false end;return setBinding(key,owner) end
    assert(not M:SaveShortcutBinding('F5') and bindings['CTRL-D']==action and not bindings.F5)
    SetBinding=setBinding
    -- Failed persistence rolls this action back, preserving unrelated bindings.
    local save=SaveBindings;SaveBindings=function() error('rejected save') end
    assert(not M:SaveShortcutBinding('F1') and bindings['CTRL-D']==action and bindings.F1=='UNRELATED','failed save restores overwritten action and previous shortcut')
    SaveBindings=save
    Click('Set Keybinding');capture.scripts.OnKeyDown(capture,'ESCAPE');assert(not capture.keyboard and bindings['CTRL-D']==action)
    -- Opening the Dungeon Loot window cancels a capture on the settings page.
    Click('Set Keybinding');assert(M:OpenDungeonLoot());assert(not capture:IsShown() and not capture.keyboard)
    M.window:Hide();Settings();Click('Set Keybinding')
    testCombat=true;FireEvent('PLAYER_REGEN_DISABLED')
    assert(not capture:IsShown() and not capture.keyboard and not M:SaveShortcutBinding('F4'))
    testCombat=false;FireEvent('PLAYER_REGEN_ENABLED')
    Settings();bindings['ALT-D']=action;Click('Clear Keybinding')
    assert(not bindings['CTRL-D'] and not bindings['ALT-D'] and bindings.F1=='UNRELATED' and M:ShortcutBindingLabel()=='Not bound' and S.bindingControl.field:GetText()=='Not bound')
    Click('Set Keybinding');S:Hide();assert(not capture:IsShown() and not capture.keyboard)
    S:Show();Click('Set Keybinding');addon:SetModuleEnabled('dungeonLoot',false)
    assert(not capture.keyboard and not b:IsShown())
''')
encoded=lua.eval('addon.ProfileCodec.Encode(PTGToolsDB)')
restored,_=load(encoded)
restored.execute(r'''
    local M=addon.DungeonLoot
    assert(M.db.shortcutSize==40 and M.db.shortcutOpacity==60)
    local before=addon.ProfileCodec.Copy(addon.db.positions.quickActionsLauncher)
    addon:SetModuleEnabled('dungeonLoot',true)
    assert(M.shortcut:GetWidth()==40 and M.shortcut.alpha==.6)
    local position=addon.PositionManager:GetPosition('quickActionsLauncher')
    assert(position.x==before.x and position.y==before.y,'existing managed record survives reload')
    local candidate=addon.ProfileCodec.Copy(addon.db);candidate.modules.dungeonLoot.shortcutSize=23
    assert(not addon.ProfileValidation:Validate(candidate),'invalid imported icon size rejected')
''')
print('PASS native icon geometry/ring, size/opacity controls, managed Edit Mode coordinates/drag/mouse state, inline binding field/capture/override/save/rollback and cleanup')
