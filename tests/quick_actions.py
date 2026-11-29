"""Quick Actions: the launcher and its ring (look, layout, motion, closing rules),
the keybind and number keys, the Quick Actions page (show/hide, order, choices),
saved settings, Edit Mode, position seeding and the owners' icons. Mock only:
not native rendering, animation timing or binding acceptance."""
from smoke import load

SETUP = r'''
    Q,pm,CT,DL=addon.QuickActions,addon.PositionManager,addon.ForeverClassTraining,addon.DungeonLoot
    -- Fixture-level training data; the catalog reader has its own coverage.
    function ForceTraining()
        CT.RefreshTraining=function(self) self.snapshot={class=addon.ForeverTrainingData.class};self.rows=self.rows or {};self:SyncTrainingDisplays();return true end
        CT:RefreshTraining()
    end
    function Offset(button)
        local p=button.points[#button.points]
        return p[4],p[5]
    end
    function Click(frame,key) frame.scripts.OnClick(frame,key) end
    function Near(a,b) return math.abs(a-b)<0.01 end
    overrides={};cleared=0
    function SetOverrideBindingClick(owner,priority,key,name,mouse)
        assert(not testCombat,'no override bindings in combat')
        overrides[key]={owner=owner,priority=priority,name=name,mouse=mouse};return true
    end
    function ClearOverrideBindings(owner) overrides={};cleared=cleared+1 end
'''

lua, _ = load()
lua.execute(SETUP)
lua.execute(r'''
    -- Its own page and switch now, on by default so nothing changes for players.
    local module=addon.modules.quickActions
    assert(module==Q and module.enabled and module.category=='qualityOfLife' and module.CreateConfigPage)
    -- The owner's saved lab design is the default look.
    local db=Q.db
    assert(db.border=='double' and db.borderColor=='module' and db.borderWidth==2 and db.iconShape=='round')
    assert(db.glow=='soft' and db.active=='pip' and db.backdrop=='soft' and db.ringLine=='line' and db.launcherIcon=='keyring')
    assert(db.shape=='smart' and db.iconSize==40 and db.launcherSize==48 and db.spacing==28 and db.labels=='hover')
    assert(db.animation=='cascade' and db.duration==320 and db.stagger==26 and db.spin==95)
    assert(db.keyMode=='toggle' and db.numberKeys and db.closeOnUse and db.closeEscape and db.closeOutside and not db.openInCombat)
    assert(BINDING_NAME_PTGTOOLS_QUICK_ACTIONS=='Open Quick Action Keyring')

    ForceTraining()
    local b,ring,dial=Q.launcher,Q.ring,Q.dial
    assert(b and b:IsShown() and b.clamped and b:GetName()=='PlayTheGameToolsQuickActionsLauncher')
    assert(b.icon.texture=='Interface\\ContainerFrame\\KeyRing-Bag-Icon','key ring launcher art')
    assert(b.ring==nil and b.edge and b.backing,'solid disc border replaces the 48 dots')
    assert(pm.elements.quickActionsLauncher.label=='Quick Action Keyring')
    assert(CT.shortcut:GetParent()==ring and CT.shortcut.icon.texture=='Interface\\Icons\\INV_Misc_Book_09')
    assert(not ring:IsShown() and not Q:IsOpen(),'starts closed')

    -- Border construction: one snapped width sizes every layer.
    local s=CT.shortcut
    assert(s:GetWidth()==40 and s.edge.width==40 and s.backing.width==36 and s.icon.width==34,'2 px border plus 1 px dark inline')
    assert(s.edge.texture:find('QuickActions\\Disc.tga',1,true) and s.backing.vertexColor[1]<0.05,'crisp disc, not the soft portrait mask')
    -- Every disc layer is re-centred on the pixel grid: a launcher at a
    -- fractional position gets the same offset on every layer.
    local b0=Q.launcher;b0.centerX=460.3;b0.centerY=260.6;Q:Align(b0)
    assert(Near(b0.alignX,-0.3) and Near(b0.alignY,0.4),'48 px launcher centre moves to a pixel edge')
    for _,layer in ipairs({b0.edge,b0.backing,b0.icon,b0.hover}) do
        local p=layer.points[#layer.points];assert(Near(p[4],-0.3) and Near(p[5],0.4),'layers share one offset')
    end
    assert(Near(select(1,Q.PixelOffset(b0,47)),0.2),'an odd size centres mid-pixel')
    b0.centerX=nil;b0.centerY=nil;Q:Align(b0)
    assert(s.icon.texCoord[1]==.08 and s.icon.texCoord[2]==.92,'icon bevel cropped')
    assert(b:GetWidth()==48 and b.edge.vertexColor[1]<0.6,'closed launcher has a neutral edge')
    assert(b.edge.width==48 and b.backing.width==46 and b.icon.width==44,'launcher: 1 px edge plus 1 px dark inline')
    assert(not b.icon.desaturated,'never greyed while usable')

    -- Hover: soft glow in the border color and the name below.
    s.scripts.OnEnter(s)
    assert(s.glow:IsShown() and s.glow.blendMode=='ADD' and s.label:IsShown() and s.label:GetText()=='Class Training')
    s.scripts.OnLeave(s);assert(not s.glow:IsShown() and not s.label:IsShown())
    assert(Q:SetOption('glow','lift'));s.scripts.OnEnter(s);assert(s.edge.width==42 and s:GetWidth()==40,'lift grows the art, not the hit box')
    s.scripts.OnLeave(s);assert(s.edge.width==40);assert(Q:SetOption('glow','soft'))
    assert(Q:SetOption('labels','always') and s.label:IsShown());assert(Q:SetOption('labels','hover') and not s.label:IsShown())

    -- Opening animates: icons travel in over the speed setting, then rest in their slot.
    Click(b);assert(ring:IsShown() and dial:IsShown() and Q:IsOpen())
    assert(b.edge.vertexColor[1]>0.8 and b.glow:IsShown(),'open launcher: gold edge and glow')
    assert(ring.scripts.OnUpdate,'animating')
    Advance(0.05)
    local x,y=Offset(s);assert(s.alpha<1 and not (Near(x,0) and Near(y,72)),'mid-flight')
    Advance(1)
    x,y=Offset(s);assert(Near(x,0) and y==72 and s.alpha==1 and ring.scripts.OnUpdate==nil,'one icon directly above: 48/2+40/2+28')
    assert(dial.alpha==1 and dial.disc:IsShown() and dial.disc.texture:find('QuickActions\\Backdrop.tga',1,true),'soft vignette backdrop')
    assert(dial.disc.width==2*(72+20+26))
    assert(#dial.lines>=12 and dial.lines[1].thickness==1 and dial.lines[1]:IsShown(),'hairline ring from Line regions')
    -- Clicking the launcher again closes with motion; the ring hides when done.
    Click(b);assert(not Q:IsOpen() and ring:IsShown(),'closing')
    Advance(1);assert(not ring:IsShown() and not dial:IsShown() and s.alpha==1)
    assert(b.edge.vertexColor[1]<0.6 and not b.glow:IsShown(),'closed again')

    -- Off: no motion at all. Fade closes instantly, as before.
    assert(Q:SetOption('animation','off'));Click(b);assert(ring.scripts.OnUpdate==nil and s.alpha==1)
    Click(b);assert(not ring:IsShown())
    assert(Q:SetOption('animation','fade'));Click(b);Advance(1);Click(b);assert(not ring:IsShown())
    assert(Q:SetOption('animation','cascade'))
    assert(not Q:SetOption('animation','wobble') and not Q:SetOption('duration',90) and not Q:SetOption('duration',325) and not Q:SetOption('nope',true))

    -- Two icons sit opposite each other in a stable order.
    addon:SetModuleEnabled('dungeonLoot',true)
    assert(Q.count==2 and DL.shortcut:GetParent()==ring and DL.shortcut.icon.texture=='Interface\\Icons\\INV_Misc_Dice_01')
    Click(b);Advance(1)
    local x1,y1=Offset(CT.shortcut);local x2,y2=Offset(DL.shortcut)
    assert(Near(x1,0) and y1==72 and Near(x2,0) and y2==-72)
    -- The ring fans away from screen edges; the button keeps its clamp.
    assert(b.clampInsets[1]==0 and b.clampInsets[2]==0,'smart ring never pushes the button inward')
    Click(b);Advance(1)
    b.centerX=30;Click(b);Advance(1)
    x1=Offset(CT.shortcut);x2=Offset(DL.shortcut)
    assert(x1>=0 and x2>=0,'near the left edge every icon opens to the right')
    Click(b);Advance(1);b.centerX=nil
    -- A full ring extends the clamp so it stays on screen.
    assert(Q:SetOption('shape','circle'))
    assert(b.clampInsets[1]==-(72+20+26-24) and b.clampInsets[2]==72+20+26-24)
    -- The storage drawer is a grid beside the launcher, toward the screen centre.
    assert(Q:SetOption('shape','drawer'));Click(b);Advance(1)
    x1,y1=Offset(CT.shortcut);x2,y2=Offset(DL.shortcut)
    assert(x1>0 and x2>x1 and Near(y1,y2) and dial.panel:IsShown() and not dial.disc:IsShown(),'one row of slots on a panel')
    Click(b);Advance(1);assert(Q:SetOption('shape','smart'))

    -- Bigger icons widen the ring.
    assert(Q:SetOption('iconSize',56));Click(b);Advance(1)
    local _,wide=Offset(CT.shortcut);assert(wide==24+28+28 and CT.shortcut:GetWidth()==56)
    Click(b);Advance(1);assert(Q:SetOption('iconSize',40))

    -- Clicking an icon closes the ring and runs that icon's action.
    Click(b);Advance(1);Click(DL.shortcut);Advance(1)
    assert(not ring:IsShown() and DL.window:IsShown() and not (addon.configWindow and addon.configWindow:IsShown()))
    DL.window:Hide()
    -- Close After Using an Icon off: the ring stays open.
    assert(Q:SetOption('closeOnUse',false));Click(b);Advance(1);Click(DL.shortcut)
    assert(Q:IsOpen() and DL.window:IsShown());DL.window:Hide();Click(b);Advance(1);assert(Q:SetOption('closeOnUse',true))

    -- Class Training's popout survives the ring and marks its icon (and the launcher) with a dot.
    Click(b);Advance(1);Click(CT.shortcut);Advance(1)
    local f=CT.trainingFlyout
    assert(not ring:IsShown() and f:IsShown() and CT.shortcut.pip:IsShown() and b.pip:IsShown(),'dot on the open window icon')
    assert(not b.openGlow:IsShown(),'no launcher glow with the dot marker')
    assert(Q:SetOption('active','launcher') and b.openGlow:IsShown() and not CT.shortcut.pip:IsShown())
    assert(Q:SetOption('active','ring') and CT.shortcut.mark:IsShown() and not b.openGlow:IsShown())
    assert(Q:SetOption('active','pip'))
    b.centerX=320;b.centerY=240
    assert(CT:PlaceTrainingFlyout() and f:IsShown())
    Click(f.minimizeButton);assert(not f:IsShown() and not CT.shortcut.pip:IsShown() and not b.pip:IsShown())
    b.centerX=nil;b.centerY=nil

    -- Escape closes the ring through the shared Escape owner.
    Click(b);assert(Q.escapeProxy:IsShown() and addon.Dialogs:Top().frame==Q.escapeProxy)
    assert(addon.Dialogs:CloseTop() and not ring:IsShown() and not Q.escapeProxy:IsShown(),'Escape closes at once')
    assert(Q:SetOption('closeEscape',false));Click(b);assert(not Q.escapeProxy:IsShown());Click(b);Advance(1)
    assert(Q:SetOption('closeEscape',true))
    -- Clicking elsewhere closes it; clicking the launcher or an icon does not count.
    Click(b);assert(Q.events:IsEventRegistered('GLOBAL_MOUSE_DOWN'))
    b.mouseOver=true;FireEvent('GLOBAL_MOUSE_DOWN');assert(Q:IsOpen());b.mouseOver=nil
    CT.shortcut.mouseOver=true;FireEvent('GLOBAL_MOUSE_DOWN');assert(Q:IsOpen());CT.shortcut.mouseOver=nil
    FireEvent('GLOBAL_MOUSE_DOWN');assert(not Q:IsOpen() and not Q.events:IsEventRegistered('GLOBAL_MOUSE_DOWN'));Advance(1)
    assert(Q:SetOption('closeOutside',false));Click(b);assert(not Q.events:IsEventRegistered('GLOBAL_MOUSE_DOWN'))
    Click(b);Advance(1);assert(Q:SetOption('closeOutside',true))

    -- Keybind: toggle by default; a keybind-opened ring takes number keys 1-9.
    PlayTheGameToolsQuickActionsBinding('down');assert(Q:IsOpen() and Q.byKey)
    PlayTheGameToolsQuickActionsBinding('up');assert(Q:IsOpen(),'toggle ignores key release')
    assert(overrides['1'].name=='PlayTheGameToolsQuickAction_classTraining' and overrides['1'].owner==Q.keyOwner and overrides['1'].priority)
    assert(overrides['2'].name=='PlayTheGameToolsQuickAction_dungeonLoot' and CT.shortcut.number:IsShown() and CT.shortcut.number:GetText()=='1')
    PlayTheGameToolsQuickActionsBinding('down');assert(not Q:IsOpen() and overrides['1']==nil and not CT.shortcut.number:IsShown(),'closing clears number keys')
    Advance(1)
    -- A mouse-opened ring leaves 1-9 alone.
    Click(b);assert(overrides['1']==nil and not CT.shortcut.number:IsShown());Click(b);Advance(1)
    assert(Q:SetOption('numberKeys',false));PlayTheGameToolsQuickActionsBinding('down');assert(overrides['1']==nil)
    PlayTheGameToolsQuickActionsBinding('down');Advance(1);assert(Q:SetOption('numberKeys',true))
    -- While Held: open on press, close on release.
    assert(Q:SetOption('keyMode','hold'))
    PlayTheGameToolsQuickActionsBinding('down');assert(Q:IsOpen())
    PlayTheGameToolsQuickActionsBinding('up');assert(not Q:IsOpen());Advance(1)
    assert(Q:SetOption('keyMode','toggle'))

    -- Combat closes the ring at once, clears number keys and blocks reopening.
    PlayTheGameToolsQuickActionsBinding('down');assert(overrides['1'])
    testCombat=true;FireEvent('PLAYER_REGEN_DISABLED')
    assert(not ring:IsShown() and overrides['1']==nil and b.icon.desaturated,'greyed launcher in combat')
    Click(b);assert(not ring:IsShown(),'no ring in combat')
    PlayTheGameToolsQuickActionsBinding('down');assert(not ring:IsShown())
    testCombat=false;FireEvent('PLAYER_REGEN_ENABLED');assert(not b.icon.desaturated)
    -- Open During Combat: the ring opens; Class Training waits, Dungeon Loot works.
    assert(Q:SetOption('openInCombat',true))
    testCombat=true;FireEvent('PLAYER_REGEN_DISABLED')
    Click(b);Advance(1);assert(Q:IsOpen() and CT.shortcut.icon.desaturated and not DL.shortcut.icon.desaturated)
    assert(CT.shortcut.alpha<1)
    PlayTheGameToolsQuickActionsBinding('down');assert(not Q:IsOpen());Advance(1)
    PlayTheGameToolsQuickActionsBinding('down');assert(overrides['1']==nil,'no override bindings in combat')
    Click(CT.shortcut);assert(not (CT.trainingFlyout and CT.trainingFlyout:IsShown()),'blocked icon does nothing')
    Click(DL.shortcut);Advance(1);assert(DL.window:IsShown() and not ring:IsShown());DL.window:Hide()
    testCombat=false;FireEvent('PLAYER_REGEN_ENABLED');assert(Q:SetOption('openInCombat',false))

    -- Show/hide and order on the Quick Actions page.
    local entries=Q:Entries()
    assert(entries[1].key=='classTraining' and entries[2].key=='dungeonLoot')
    local guild,profs
    for _,e in ipairs(entries) do if e.key=='recruitment' then guild=e elseif e.key=='professions' then profs=e end end
    assert(guild and not guild.available and guild.reason=='Turn on Guild to use it.' and guild.title=='Guild')
    assert(profs and not profs.available and profs.reason=='Turn on Profession & Food Bars to use it.')
    assert(Q:SetHidden('dungeonLoot',true) and Q.count==1 and not DL.shortcut:IsShown() and DL.active,'hidden, module still on')
    assert(Q:SetHidden('dungeonLoot',false) and Q.count==2)
    assert(Q:Move('dungeonLoot',-1) and Q.db.order[1]=='dungeonLoot' and Q.db.order[2]=='classTraining')
    assert(not Q:Move('dungeonLoot',-1),'already first')
    Click(b);Advance(1)
    local _,top=Offset(DL.shortcut);assert(top==72,'moved icon takes the first slot')
    Click(b);Advance(1)
    assert(Q:Move('dungeonLoot',1) and Q.db.order[1]=='classTraining')
    -- Turning a module off removes its icon; with nothing left the launcher goes too.
    addon:SetModuleEnabled('foreverClassTraining',false)
    assert(not CT.shortcut:IsShown() and Q.count==1 and b:IsShown())
    addon:SetModuleEnabled('dungeonLoot',false)
    assert(Q.count==0 and not b:IsShown() and not pm.elements.quickActionsLauncher.editMode)
    addon:SetModuleEnabled('foreverClassTraining',true);addon:SetModuleEnabled('dungeonLoot',true)
    assert(Q.count==2 and b:IsShown() and pm.elements.quickActionsLauncher.editMode)
    -- Turning Quick Actions off hides the launcher and ignores the keybind.
    addon:SetModuleEnabled('quickActions',false)
    assert(not b:IsShown() and Q.count==0);PlayTheGameToolsQuickActionsBinding('down');assert(not ring:IsShown())
    addon:SetModuleEnabled('quickActions',true);assert(b:IsShown() and Q.count==2)

    -- The page: rows per icon with Show, Up and Down; the keybind row; every choice.
    Click(b,'RightButton')
    assert(addon.configWindow:IsShown() and Q.page and Q.page:IsShown(),'right-click opens the Quick Actions page')
    local page=Q.page
    local titles={};for _,section in ipairs(page.sections) do titles[#titles+1]=section.title end
    assert(table.concat(titles,'|')=='Actions|Keybind & Behavior|Layout|Appearance|Animation')
    page:Refresh()
    local row=page.actionRows[1]
    assert(row.title:GetText()=='Class Training' and row.status:GetText()=='Shown' and row.show.selected)
    assert(page.actionRows[2].title:GetText()=='Dungeon Loot')
    Click(row.show);assert(Q:IsHidden('classTraining') and row.status:GetText()=='Hidden' and Q.count==1)
    Click(row.show);assert(not Q:IsHidden('classTraining') and Q.count==2)
    Click(page.actionRows[2].up);assert(Q.db.order[1]=='dungeonLoot' and page.actionRows[1].title:GetText()=='Dungeon Loot')
    Click(page.actionRows[1].down);assert(Q.db.order[1]=='classTraining')
    local guildRow
    for i,e in ipairs(page.entries) do if e.key=='recruitment' then guildRow=page.actionRows[i] end end
    assert(guildRow and guildRow.status:GetText()=='Turn on Guild to use it.' and guildRow.show.enabled==false)
    assert(page.bindingControl.field:GetText()=='Unavailable' or page.bindingControl.field:GetText()=='Not bound')
    local border=page.quickControls['Border'];Click(border)
    for _,r in ipairs(border.rows) do if r.choice.id=='solid' then Click(r) end end
    assert(Q.db.border=='solid' and CT.shortcut.icon.width==36,'solid: no inline')
    assert(Q:SetOption('border','double'))
    -- The experimental Forever radial border is gone.
    assert(not Q:SetOption('border','native') and #border.rows>=2)
    for _,r in ipairs(border.rows) do assert(r.choice.id~='native') end
    -- Border Width sizes the ring icons; the launcher keeps its 1 px edge.
    assert(Q:SetOption('borderWidth',3) and CT.shortcut.backing.width==34 and b.backing.width==46)
    assert(Q:SetOption('borderWidth',2))
    -- Square icons: plain color layers, no mask.
    assert(Q:SetOption('iconShape','square') and CT.shortcut.edge.color and Q:SetOption('iconShape','round'))
    assert(Q:SetOption('borderColor','gold') and Near(CT.shortcut.edge.vertexColor[1],.84))
    assert(Q:SetOption('borderColor','module'))
    assert(Q:SetOption('ringLine','none'));Click(b);Advance(1);assert(not Q.dial.lines[1]:IsShown());Click(b);Advance(1)
    assert(Q:SetOption('ringLine','line'))
    assert(Q:SetOption('launcherIcon','gear') and b.icon.texture=='Interface\\Icons\\INV_Misc_Gear_01')
    assert(Q:SetOption('launcherIcon','keyring'))
    addon:ToggleConfig()

    -- Layout closes the ring; clicks select (opening the Style card) and drags do not open it.
    Click(b);assert(ring:IsShown())
    assert(addon:SetEditMode(true) and not ring:IsShown(),'Layout closes at once')
    local e=pm.elements.quickActionsLauncher
    assert(pm.selected==nil and e.decoration.handle:IsShown(),'Layout starts with no Style card open')
    Click(b);assert(not ring:IsShown() and pm.selected==e.id)
    assert(addon.editWindow.styleCard:IsShown() and addon.editWindow.styleCard.title:GetText()=='Quick Action Keyring')
    assert(not addon.editWindow.styleCard.sliders.text.slider:IsEnabled(),'the launcher has no text to size')
    assert(pm:SetStyle(e.id,'background',false) and not b.backing:IsShown(),'Background hides the backing disc')
    assert(pm:SetStyle(e.id,'background',true) and b.backing:IsShown())
    local timer=C_Timer.After;local queued={};C_Timer.After=function(_,fn) queued[#queued+1]=fn end
    b.centerX=800;b.centerY=300
    b.scripts.OnDragStart(b);assert(e.dragging and b.wasDragged)
    b.scripts.OnDragStop(b);assert(not e.dragging)
    addon:SetEditMode(false);assert(b.mouse)
    Click(b);assert(not ring:IsShown(),'release after a drag is not a click')
    for _,fn in ipairs(queued) do fn() end;C_Timer.After=timer
    assert(addon.db.positions.quickActionsLauncher.x==e.position.x)
    Click(b);assert(ring:IsShown());Click(b);Advance(1)
    -- The Style card's Settings button opens the Quick Actions page.
    assert(addon:SetEditMode(true) and pm.selected==nil and pm:SelectElement(e.id))
    local settings=addon.editWindow.styleCard.settingsButton
    Click(settings);assert(not addon.editMode and addon.configWindow:IsShown() and Q.page:IsShown())
    addon:ToggleConfig()
    CT.db.shortcutPosition={x=11,y=22}
    Q.db.hidden.recruitment=true;Q.db.order={'dungeonLoot','classTraining'}
''')
state = lua.eval('addon.ProfileCodec.Encode(PTGToolsDB)')
restored, _ = load(state)
restored.execute(SETUP)
restored.execute(r'''
    local before=addon.ProfileCodec.Copy(addon.db.positions.quickActionsLauncher)
    ForceTraining()
    local p=pm:GetPosition('quickActionsLauncher')
    assert(p.x==before.x and p.y==before.y,'launcher position survives reload')
    assert(CT.db.shortcutPosition.x==11,'old icon position left in the profile')
    assert(Q.db.hidden.recruitment and Q.db.order[1]=='dungeonLoot' and Q.db.border=='double','choices survive reload')
    -- Malformed imports are reported, never reset.
    local candidate=addon.ProfileCodec.Copy(addon.db)
    candidate.modules.quickActions.border='dotted'
    assert(not addon.ProfileValidation:Validate(candidate),'unknown border rejected')
    -- A profile saved while testing the removed experimental border still loads.
    candidate=addon.ProfileCodec.Copy(addon.db);candidate.modules.quickActions.border='native'
    assert(addon.ProfileValidation:Validate(candidate),'removed experimental border reads as double')
    candidate=addon.ProfileCodec.Copy(addon.db);candidate.modules.quickActions.order={'a','a'}
    assert(not addon.ProfileValidation:Validate(candidate),'duplicate order entry rejected')
    candidate=addon.ProfileCodec.Copy(addon.db);candidate.modules.quickActions.duration=1000
    assert(not addon.ProfileValidation:Validate(candidate),'out-of-range speed rejected')
''')
# First run after updating: the launcher takes over a moved Class Training icon,
# and the ring's shared size adopts a size the player had changed.
upgrade, _ = load(before='''
    PTGToolsDB={modules={foreverClassTraining={enabled=true,shortcutPosition={x=250,y=-60},shortcutSize=56},
        dungeonLoot={enabled=true,shortcutPosition={x=9,y=9}}},positions={dungeonLootShortcut={target="screen",placement="center",x=9,y=9}}}
''')
upgrade.execute(SETUP)
upgrade.execute(r'''
    ForceTraining()
    local e=pm.elements.quickActionsLauncher
    assert(e.position.x==250 and e.position.y==-60,'seeded from the Class Training icon')
    assert(Q.db.iconSize==56 and CT.shortcut:GetWidth()==56 and CT.db.shortcutSize==56,'size adopted, old key kept')
    assert(addon.db.positions.dungeonLootShortcut.x==9 and DL.db.shortcutPosition.x==9,'older settings untouched')
    assert(pm:ResetPosition(e.id) and e.position.x==-180 and e.position.y==-140,'reset uses the factory spot')
''')
# Malformed saved data is reported and retried without building new frames.
broken, _ = load(before='''
    PTGToolsDB={modules={dungeonLoot={enabled=true}}}
    local register=addon.PositionManager.RegisterElement
    addon.PositionManager.RegisterElement=function(self,id,...)
        if id=='quickActionsLauncher' then return false,'invalid-offsets' end
        return register(self,id,...)
    end
''')
broken.execute(SETUP)
broken.execute(r'''
    assert(DL.shortcut and Q.launcher and not Q.element and Q.launcherFailure=='invalid-offsets')
    assert(Q.launcher:IsShown() and Q.launcher.mouse,'still usable at its starting spot')
    local launcher,before=Q.launcher,#frames
    for _=1,3 do FireEvent('PLAYER_REGEN_ENABLED') end
    assert(#frames==before and Q.launcher==launcher,'no rebuilt frames on retry')
    local noop=Q:ResetPosition();assert(noop==false)
''')
# Logging in during combat defers construction to the owners' next safe sync.
deferred, _ = load(before='testCombat=true;PTGToolsDB={modules={dungeonLoot={enabled=true}}}')
deferred.execute(SETUP)
deferred.execute(r'''
    assert(not Q.launcher and not DL.shortcut)
    testCombat=false;FireEvent('PLAYER_REGEN_ENABLED')
    assert(Q.launcher and Q.launcher:IsShown() and DL.shortcut:IsShown() and Q.element)
''')
# The Guild icon follows its module and toggles the Guild window.
recruiter, _ = load()
recruiter.execute(SETUP)
recruiter.execute(r'''
    local R=addon.ForeverRecruitment
    assert(not Q.actions.recruitment,'Guild starts off, so no icon')
    ForceTraining();addon:SetModuleEnabled('dungeonLoot',true)
    local b,ring=Q.launcher,Q.ring
    addon:SetModuleEnabled('foreverRecruitment',true)
    assert(Q.count==3 and R.shortcut:GetParent()==ring and R.shortcut:IsShown())
    -- No guild crest: the Guild Tabard item icon.
    assert(R.shortcut.icon.texture=='Interface\\Icons\\INV_Shirt_GuildTabard_01' and not R.shortcut.emblem:IsShown())
    -- In a guild with a designed tabard: its colour field and emblem, updated on PLAYER_GUILD_UPDATE.
    local function RGB(r,g,b) return {GetRGB=function() return r,g,b end} end
    C_GuildInfo={GetGuildTabardInfo=function(unit)
        assert(unit=='player');return {emblemFileID=123,emblemStyle=17,backgroundColor=RGB(.1,.2,.6),emblemColor=RGB(1,.9,.2)}
    end}
    FireEvent('PLAYER_GUILD_UPDATE')
    local crest=R.shortcut
    assert(crest.icon.color[3]==.6 and crest.emblem:IsShown() and crest.emblem.texture=='Interface\\GuildFrame\\GuildEmblemsLG_01')
    assert(Near(crest.emblem.texCoord[1],1/16) and Near(crest.emblem.texCoord[3],1/16) and crest.emblem.vertexColor[2]==.9,'emblem 17 cut from the 16-column sheet')
    assert(crest.emblem.height==Q.Snap(34*.8,crest,1) and crest.emblem.width<crest.emblem.height,'7:8 emblem inside the icon')
    -- Leaving the guild restores the tabard icon.
    C_GuildInfo={GetGuildTabardInfo=function() return nil end};FireEvent('PLAYER_GUILD_UPDATE')
    assert(not crest.emblem:IsShown() and crest.icon.texture=='Interface\\Icons\\INV_Shirt_GuildTabard_01')
    C_GuildInfo=nil
    -- Clockwise from the top: Class Training, Dungeon Loot, Guild.
    Click(b);Advance(1)
    local x1=Offset(CT.shortcut);local x2=Offset(DL.shortcut);local x3=Offset(R.shortcut)
    assert(math.abs(x1)<0.01 and x2>0 and x3<0,'third in ring order')
    Click(R.shortcut);Advance(1)
    assert(not ring:IsShown() and R.window:IsShown() and R.shortcut.pip:IsShown(),'opens the window and marks its icon')
    Click(b);Advance(1);Click(R.shortcut);Advance(1)
    assert(not ring:IsShown() and not R.window:IsShown() and not R.shortcut.pip:IsShown(),'second click closes it')
    Click(b);Advance(1);Click(R.shortcut);Advance(1);R.window:Hide();assert(not R.shortcut.pip:IsShown(),'every way of closing clears the dot')

    -- Disabled from inside the window: the icon leaves but the window stays usable.
    R:ToggleWindow();assert(R.shortcut.pip:IsShown())
    R.window.power.scripts.OnClick()
    assert(not R.enabled and R.window:IsShown() and not R.shortcut:IsShown() and Q.count==2 and not b.pip:IsShown())
    R.window.power.scripts.OnClick()
    assert(R.enabled and R.shortcut:IsShown() and Q.count==3 and R.shortcut.pip:IsShown())
    R.window:Hide()
''')
deferred_recruiter, _ = load()
deferred_recruiter.execute(SETUP)
deferred_recruiter.execute(r'''
    local R=addon.ForeverRecruitment
    ForceTraining()
    testCombat=true;FireEvent('PLAYER_REGEN_DISABLED')
    addon:SetModuleEnabled('foreverRecruitment',true)
    assert(R.active and not R.shortcut and not Q.actions.recruitment,'no icon built in combat')
    testCombat=false;FireEvent('PLAYER_REGEN_ENABLED')
    assert(R.shortcut and R.shortcut:IsShown() and Q.count==2,'built after combat')
    local before=#frames
    for _=1,3 do FireEvent('PLAYER_REGEN_ENABLED') end
    assert(#frames==before,'no rebuilt frames')
''')
print('PASS Quick Actions look (solid borders, glow, names, markers), layouts (ring, edge fan, drawer), open/close motion, '
      'Escape/outside/combat closing, keybind toggle/hold and number keys, page show/hide/order and choices, '
      'saved settings and validation, size adoption, Edit Mode, seeding/reload, failure recovery and the Guild icon (mock only)')
