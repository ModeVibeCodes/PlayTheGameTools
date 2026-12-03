"""Quick Action Keyring: the launcher and its ring (look, layout, connector, motion,
closing rules), the keybind and number keys, rings and sub-rings (fan out and
replace, hover intent), custom spell/item/toy/macro/mount and addon-button slots, the condensed
page and its keyring editor, presets, saved settings, Edit Mode, position seeding
and the owners' icons. Mock only: not native rendering, timing or binding acceptance."""
from harness import load

SETUP = r'''
    Q,pm,CT,CP=addon.QuickActions,addon.PositionManager,addon.ForeverClassTraining,addon.CooldownProfits
    -- Cooldown Profits reads the server clock (tests/cooldown_profits.py covers its content).
    function GetServerTime() return 1000000 end
    -- Fixture-level training data; the catalog reader has its own coverage.
    function ForceTraining()
        CT.RefreshTraining=function(self) self.snapshot={class=addon.ForeverTrainingData.class};self.rows=self.rows or {};self:SyncTrainingDisplays();return true end
        CT:RefreshTraining()
    end
    function Offset(button)
        local p=button.points[#button.points]
        return p[4],p[5]
    end
    function Click(frame,key) frame.scripts.OnClick(frame,key);if frame.scripts.PostClick then frame.scripts.PostClick(frame,key) end end
    function Near(a,b) return math.abs(a-b)<0.01 end
    overrides={};cleared=0
    function SetOverrideBindingClick(owner,priority,key,name,mouse)
        assert(not testCombat,'no override bindings in combat')
        overrides[key]={owner=owner,priority=priority,name=name,mouse=mouse};return true
    end
    function ClearOverrideBindings(owner) overrides={};cleared=cleared+1 end
    -- Bounded model of the action template: attributes and a click that records
    -- what it would run (out of combat only, as Forever's template does).
    used={}
    local create=CreateFrame
    function CreateFrame(kind,name,parent,template)
        local f=create(kind,name,parent,template)
        if template=='InsecureActionButtonTemplate' then
            f.attributes={}
            function f:SetAttribute(key,value) self.attributes[key]=value end
            function f:GetAttribute(key) return self.attributes[key] end
            f:SetScript('OnClick',function(button)
                if testCombat then return end
                local t=button.attributes.type
                if t then used[#used+1]=t..':'..tostring(button.attributes[t]) end
            end)
        end
        return f
    end
    -- Custom slot lookups.
    C_Spell={GetSpellName=function(id) return ({[2061]='Flash Heal',[458]='Brown Horse'})[id] end,
        GetSpellTexture=function(id) return 1000+id end}
    C_Item={GetItemNameByID=function(id) return ({[6948]='Hearthstone'})[id] end,GetItemIconByID=function(id) return 2000+id end,
        GetItemCount=function() return 0 end}
    function GetMacroInfo(v)
        if v==1 or v==3 or v=='Sell Junk' then return 'Sell Junk',134400 end
        if v==121 then return 'Pull',134401 end
    end
    function GetNumMacros() return 1,1 end
    C_MountJournal={GetMountIDs=function() return {8,7} end,GetMountInfoByID=function(id)
        if id==7 then return 'Brown Horse',458,132226,false,true,0,false,false,nil,false,true,7 end
        if id==8 then return 'Black Ram',6896,132248,false,true,0,false,false,nil,false,false,8 end
    end}
    C_ToyBox={GetToyInfo=function(id) if id==54452 then return 54452,'Ethereal Portal',236222 end end,
        GetNumFilteredToys=function() return 2 end,GetToyFromIndex=function(i) return ({54452,1234})[i] end}
    function PlayerHasToy(id) return id==54452 end
    -- Bags: a Hearthstone twice and Linen Cloth (no use effect).
    C_Container={GetContainerNumSlots=function(bag) return bag==0 and 3 or 0 end,GetContainerItemID=function(bag,slot) return ({6948,2589,6948})[slot] end}
    C_Item.GetItemSpell=function(id) if id==6948 then return 'Hearthstone',8690 end end
    cursor=nil;clearedCursor=0
    function GetCursorInfo() if cursor then return unpack(cursor) end end
    function ClearCursor() cursor=nil;clearedCursor=clearedCursor+1 end
    function Visible(list) local out={} for i,e in ipairs(list) do out[i]=e.key end return table.concat(out,',') end
'''

lua, _ = load()
lua.execute(SETUP)
lua.execute(r'''
    -- Its own page and switch, on by default.
    local module=addon.modules.quickActions
    assert(module==Q and module.enabled and module.category=='utility' and module.openLabel=='Preview Keyring')
    -- Its settings page arrives with the load-on-demand settings addon.
    assert(not module.CreateConfigPage and addon:LoadSettings() and module.CreateConfigPage)
    -- The owner's saved designs are the defaults: Obsidian, segmented connector, no backdrop.
    local db=Q.db
    assert(db.border=='double' and db.borderColor=='steel' and db.borderWidth==1 and db.iconShape=='round')
    assert(db.glow=='soft' and db.active=='pip' and db.backdrop=='none' and db.ringLine=='segments' and db.connectorColor=='obsidian' and db.launcherIcon=='keyring')
    assert(db.shape=='smart' and db.iconSize==40 and db.launcherSize==48 and db.spacing==28 and db.labels=='hover')
    assert(db.animation=='cascade' and db.duration==320 and db.stagger==26 and db.spin==95)
    assert(db.subRingOpen=='hover' and db.subRingStyle=='fan' and db.subRingOpenAnim=='fan' and db.subRingCloseAnim=='collapse')
    assert(db.keyMode=='toggle' and db.numberKeys and db.closeOnUse and db.closeEscape and db.closeOutside and not db.openInCombat)
    assert(Q:CurrentPreset()=='obsidian')
    -- The keyring: built-ins, then the Professions keyring.
    local slots=db.rings.main.slots
    assert(#slots==4 and slots[1].key=='classTraining' and slots[2].key=='recruitment' and slots[3].key=='cooldownProfits')
    assert(slots[4].kind=='ring' and slots[4].ring=='professions' and db.rings.professions.auto=='professions')
    assert(BINDING_NAME_PTGTOOLS_QUICK_ACTIONS=='Open Quick Action Keyring' and BINDING_HEADER_PTGTOOLS=='Play The Game Tools')

    ForceTraining()
    local b,ring,dial=Q.launcher,Q.ring,Q.dial
    assert(b and b:IsShown() and b.clamped and b:GetName()=='PlayTheGameToolsQuickActionsLauncher')
    assert(b.icon.texture=='Interface\\ContainerFrame\\KeyRing-Bag-Icon','key ring launcher art')
    assert(pm.elements.quickActionsLauncher.label=='Quick Action Keyring')
    assert(CT.shortcut:GetParent()==ring and Visible(Q.visible)=='classTraining','only Class Training is available')
    assert(not ring:IsShown() and not Q:IsOpen(),'starts closed')

    -- Border construction: one snapped width sizes every layer.
    local s=CT.shortcut
    assert(s:GetWidth()==40 and s.edge.width==40 and s.backing.width==38 and s.icon.width==36,'1 px border plus 1 px dark inline')
    assert(s.edge.texture:find('QuickActions\\Disc.tga',1,true) and Near(s.edge.vertexColor[1],.62),'crisp steel disc')
    assert(b.edge.width==48 and b.backing.width==46 and b.icon.width==44,'launcher: 1 px edge plus 1 px dark inline')
    -- Every disc layer is re-centred on the pixel grid.
    b.centerX=460.3;b.centerY=260.6;Q:Align(b)
    assert(Near(b.alignX,-0.3) and Near(b.alignY,0.4),'48 px launcher centre moves to a pixel edge')
    for _,layer in ipairs({b.edge,b.backing,b.icon,b.hover}) do local p=layer.points[#layer.points];assert(Near(p[4],-0.3) and Near(p[5],0.4)) end
    assert(Near(select(1,Q.PixelOffset(b,47)),0.2),'an odd size centres mid-pixel')
    b.centerX=nil;b.centerY=nil;Q:Align(b)

    -- Hover: soft glow and the name below; lift grows the art, not the hit box.
    s.scripts.OnEnter(s);assert(s.glow:IsShown() and s.label:IsShown() and s.label:GetText()=='Class Training')
    s.scripts.OnLeave(s);assert(not s.glow:IsShown() and not s.label:IsShown())
    assert(Q:SetOption('glow','lift'));s.scripts.OnEnter(s);assert(s.edge.width==42 and s:GetWidth()==40);s.scripts.OnLeave(s);assert(Q:SetOption('glow','soft'))

    -- Opening animates; no backdrop by default; a segmented obsidian connector.
    Click(b);assert(ring:IsShown() and dial:IsShown() and Q:IsOpen() and ring.scripts.OnUpdate)
    Advance(0.05);local x,y=Offset(s);assert(s.alpha<1 and not (Near(x,0) and Near(y,72)),'mid-flight')
    Advance(1);x,y=Offset(s);assert(Near(x,0) and y==72 and s.alpha==1 and ring.scripts.OnUpdate==nil,'one icon directly above: 48/2+40/2+28')
    assert(not dial.disc:IsShown(),'no backdrop fill by default')
    local lines=Q.mainPool.lines
    assert(#lines>=8 and lines[1]:IsShown() and lines[1].thickness==2 and Near(lines[1].color[1],.29),'segmented obsidian connector')
    Click(b);assert(not Q:IsOpen() and ring:IsShown());Advance(1);assert(not ring:IsShown())
    -- The backdrop stays a choice.
    assert(Q:SetOption('backdrop','soft'));Click(b);Advance(1)
    assert(dial.disc:IsShown() and dial.disc.texture:find('Backdrop.tga',1,true) and dial.disc.width==2*(72+20+26))
    Click(b);Advance(1);assert(Q:SetOption('backdrop','none'))

    -- Connector styles.
    local function Shown(pool) local n=0 for _,l in ipairs(pool.lines) do if l.shown then n=n+1 end end return n end
    local function Rings(pool) local n=0 for _,t in ipairs(pool.rings) do if t.shown then n=n+1 end end return n end
    addon:SetModuleEnabled('cooldownProfits',true)
    Click(b);Advance(1)
    for _,style in ipairs({'segments','splitring','chain','spokes','hangers','orbit','line','ticks'}) do
        assert(Q:SetOption('ringLine',style));Click(b);Advance(1)
        assert(Shown(Q.mainPool)>0,'connector drawn: '..style)
        if style=='hangers' then assert(Rings(Q.mainPool)==2,'one jump ring per icon') else assert(Rings(Q.mainPool)==0) end
        Click(b);Advance(1)
    end
    assert(Q:SetOption('ringLine','none'));Click(b);Advance(1);assert(Shown(Q.mainPool)==0);Click(b);Advance(1)
    assert(Q:SetOption('ringLine','segments') and Q:SetOption('connectorColor','mint'));Click(b);Advance(1)
    assert(Near(Q.mainPool.lines[1].color[2],.86));Click(b);Advance(1);assert(Q:SetOption('connectorColor','obsidian'))
    assert(not Q:SetOption('ringLine','rope') and not Q:SetOption('connectorColor','pink'))

    -- Style presets set the look at once; changing one choice reads as Custom.
    assert(Q:ApplyPreset('steel') and db.ringLine=='splitring' and db.connectorColor=='steel' and db.borderColor=='module' and db.borderWidth==2)
    assert(Q:CurrentPreset()=='steel');assert(Q:SetOption('borderWidth',3) and Q:CurrentPreset()==nil)
    assert(Q:ApplyPreset('obsidian') and Q:CurrentPreset()=='obsidian' and not Q:ApplyPreset('nope'))

    -- Two icons sit opposite each other; the smart ring fans from edges; drawer and full ring.
    assert(Q.count==2 and Visible(Q.visible)=='classTraining,cooldownProfits')
    Click(b);Advance(1)
    local x1,y1=Offset(CT.shortcut);local x2,y2=Offset(CP.shortcut)
    assert(Near(x1,0) and y1==72 and Near(x2,0) and y2==-72)
    assert(b.clampInsets[1]==0,'smart ring never pushes the button inward')
    Click(b);Advance(1)
    b.centerX=30;Click(b);Advance(1);x1=Offset(CT.shortcut);x2=Offset(CP.shortcut);assert(x1>=0 and x2>=0,'opens away from the left edge')
    Click(b);Advance(1);b.centerX=nil
    assert(Q:SetOption('shape','circle') and b.clampInsets[2]==72+20+10-24,'full ring keeps the clamp')
    assert(Q:SetOption('shape','drawer'));Click(b);Advance(1)
    x1,y1=Offset(CT.shortcut);x2,y2=Offset(CP.shortcut);assert(x1>0 and x2>x1 and Near(y1,y2) and not dial.panel:IsShown(),'drawer without a panel by default')
    Click(b);Advance(1);assert(Q:SetOption('backdrop','dark'));assert(dial.panel:IsShown());assert(Q:SetOption('backdrop','none') and Q:SetOption('shape','smart'))

    -- Clicking an icon closes the ring and runs it; Close After Using an Icon off keeps it open.
    Click(b);Advance(1);Click(CP.shortcut);Advance(1)
    assert(not ring:IsShown() and CP.window:IsShown());CP.window:Hide()
    assert(Q:SetOption('closeOnUse',false));Click(b);Advance(1);Click(CP.shortcut)
    assert(Q:IsOpen() and CP.window:IsShown());CP.window:Hide();Click(b);Advance(1);assert(Q:SetOption('closeOnUse',true))

    -- Open window marker.
    Click(b);Advance(1);Click(CT.shortcut);Advance(1)
    local f=CT.trainingFlyout
    assert(f:IsShown() and CT.shortcut.pip:IsShown() and b.pip:IsShown() and not b.openGlow:IsShown())
    assert(Q:SetOption('active','launcher') and b.openGlow:IsShown() and not CT.shortcut.pip:IsShown())
    assert(Q:SetOption('active','pip'))
    Click(f.minimizeButton);assert(not f:IsShown() and not CT.shortcut.pip:IsShown())

    -- Escape and clicking elsewhere close the ring.
    Click(b);assert(Q.escapeProxy:IsShown() and addon.Dialogs:CloseTop() and not ring:IsShown())
    Click(b);assert(Q.events:IsEventRegistered('GLOBAL_MOUSE_DOWN'))
    b.mouseOver=true;FireEvent('GLOBAL_MOUSE_DOWN');assert(Q:IsOpen());b.mouseOver=nil
    FireEvent('GLOBAL_MOUSE_DOWN');assert(not Q:IsOpen());Advance(1)

    -- Keybind and number keys.
    PlayTheGameToolsQuickActionsBinding('down');assert(Q:IsOpen() and Q.byKey)
    assert(overrides['1'].name=='PlayTheGameToolsQuickAction_classTraining' and CT.shortcut.number:GetText()=='1')
    PlayTheGameToolsQuickActionsBinding('down');assert(not Q:IsOpen() and overrides['1']==nil);Advance(1)
    assert(Q:SetOption('keyMode','hold'));PlayTheGameToolsQuickActionsBinding('down');assert(Q:IsOpen())
    PlayTheGameToolsQuickActionsBinding('up');assert(not Q:IsOpen());Advance(1);assert(Q:SetOption('keyMode','toggle'))

    -- Combat closes the ring at once; Open During Combat lets it open.
    PlayTheGameToolsQuickActionsBinding('down')
    testCombat=true;FireEvent('PLAYER_REGEN_DISABLED')
    assert(not ring:IsShown() and overrides['1']==nil and b.icon.desaturated)
    Click(b);assert(not ring:IsShown())
    testCombat=false;FireEvent('PLAYER_REGEN_ENABLED')
    assert(Q:SetOption('openInCombat',true));testCombat=true;FireEvent('PLAYER_REGEN_DISABLED')
    Click(b);Advance(1);assert(Q:IsOpen() and CT.shortcut.icon.desaturated and not CP.shortcut.icon.desaturated)
    Click(b);Advance(1);testCombat=false;FireEvent('PLAYER_REGEN_ENABLED');assert(Q:SetOption('openInCombat',false))

    -- Editing the main keyring.
    local list=Q:EditorSlots('main')
    assert(#list==4 and list[2].info.title=='Guild' and not list[2].info.available and list[2].info.reason=='Turn on Guild to use it.')
    assert(list[4].info.ring and list[4].info.title=='Professions' and list[4].info.count==0)
    assert(Q:RemoveSlot('main',3) and Visible(Q.visible)=='classTraining' and CP.active,'removed from the ring, module still on')
    local picks=Q:PickerItems('main');local found
    for _,item in ipairs(picks) do if item.slot and item.slot.key=='cooldownProfits' then found=item end end
    assert(found and found.label=='Cooldown Profits','the + slot offers it back')
    assert(Q:AddSlot('main',found.slot) and db.rings.main.slots[4].key=='cooldownProfits' and Visible(Q.visible)=='classTraining,cooldownProfits')
    assert(not Q:AddSlot('main',{kind='action',key='cooldownProfits'}),'no duplicates')
    assert(Q:MoveSlot('main',4,-1) and db.rings.main.slots[3].key=='cooldownProfits')
    while db.rings.main.slots[1].key~='cooldownProfits' do local i;for k,sl in ipairs(db.rings.main.slots) do if sl.key=='cooldownProfits' then i=k end end;Q:MoveSlot('main',i,-1) end
    assert(Visible(Q.visible)=='cooldownProfits,classTraining','order follows the keyring')
    Click(b);Advance(1);local _,top=Offset(CP.shortcut);assert(top==72);Click(b);Advance(1)
    while db.rings.main.slots[2].key~='cooldownProfits' do Q:MoveSlot('main',1,1) end

    -- A keyring of your own with custom actions.
    local key=Q:NewRing();assert(key=='ring1' and db.rings.ring1.title=='Keyring 1' and db.rings.main.slots[#db.rings.main.slots].ring=='ring1')
    assert(Visible(Q.visible)=='classTraining,cooldownProfits','an empty keyring stays off the ring')
    assert(not Q:AddSlot('ring1',{kind='action',key='cooldownProfits'}),'already on the main keyring')
    assert(not Q:AddSlot('ring1',{kind='ring',ring='professions'}),'one level deep')
    cursor={'spell',5,'spell',2061}
    assert(Q:AcceptCursor('ring1') and clearedCursor==1 and db.rings.ring1.slots[1].kind=='spell' and db.rings.ring1.slots[1].id==2061)
    cursor={'item',6948};assert(Q:AcceptCursor('ring1') and db.rings.ring1.slots[2].kind=='item')
    cursor={'mount',7};assert(Q:AcceptCursor('ring1') and db.rings.ring1.slots[3].kind=='mount' and db.rings.ring1.slots[3].spell==458)
    cursor={'macro',3};assert(Q:AcceptCursor('ring1') and db.rings.ring1.slots[4].name=='Sell Junk')
    cursor={'item',54452};assert(Q:AcceptCursor('ring1') and db.rings.ring1.slots[5].kind=='toy','an owned toy, not in bags')
    cursor={'item',6948};local ok,why=Q:AcceptCursor('ring1');assert(not ok and why:find('already',1,true) and cursor,'duplicate refused, cursor kept')
    cursor=nil;ok,why=Q:AcceptCursor('ring1');assert(not ok and why:find('Drag',1,true))
    assert(Q:RenameRing('ring1','Travel') and db.rings.ring1.title=='Travel' and not Q:RenameRing('ring1','') and not Q:RenameRing('main','X'))
    -- The keyring's slot shows on the main ring with its first icon and a count.
    local entry=Q.ringEntries.ring1
    assert(Visible(Q.visible)=='classTraining,cooldownProfits,ring:ring1' and entry.button.icon.texture==3061 and entry.button.count:GetText()=='5')
    local info=Q:SlotInfo({kind='item',id=6948});assert(info.title=='Hearthstone' and info.texture==8948)

    -- Fan out: clicking the keyring's slot blooms its ring outward; the main ring stays.
    Click(b);Advance(1)
    local rb=entry.button;local px,py=Offset(rb)
    Click(rb);assert(Q.sub and Q.sub.key=='ring1' and #Q.sub.entries==5)
    Advance(1)
    local spell=Q.sub.entries[1].button
    assert(spell:IsShown() and spell:GetName():find('PlayTheGameToolsQuickCustom',1,true) and spell.attributes.type=='spell' and spell.attributes.spell==2061)
    local sx,sy=Offset(spell);assert(math.sqrt((sx-px)^2+(sy-py)^2)>40,'children sit out from the slot')
    assert(Shown(Q.subPool)>0,'the sub-ring has its own connector')
    assert(CT.shortcut:IsShown() and rb:IsShown(),'main ring stays')
    Click(spell);Advance(1);assert(used[#used]=='spell:2061' and not Q:IsOpen(),'custom click uses it and closes')
    local mount=Q.sub==nil and Q.customEntries['mount:7'].button;assert(mount.attributes.type=='spell' and mount.attributes.spell==458,'a mount casts its spell')
    assert(Q.customEntries['item:6948'].button.attributes.item=='item:6948' and Q.customEntries['toy:54452'].button.attributes.toy==54452)
    assert(Q.customEntries['macro:Sell Junk'].button.attributes.macro=='Sell Junk')
    -- Hover intent: resting on the slot opens it; leaving both closes it.
    Click(b);Advance(1)
    rb.scripts.OnEnter(rb);assert(Q.sub and Q.sub.key=='ring1','hover opens')
    spell.mouseOver=true;rb.scripts.OnLeave(rb);assert(Q.sub,'pointer on the sub-ring keeps it open')
    spell.mouseOver=nil;spell.scripts.OnLeave(spell);assert(not Q.sub,'leaving both closes it')
    assert(Q:IsOpen() and Q:SetOption('subRingOpen','click'));rb.scripts.OnEnter(rb);assert(not Q.sub,'click only');rb.scripts.OnLeave(rb)
    Click(rb);assert(Q.sub);Click(rb);assert(not Q.sub,'second click closes it');Click(b);Advance(1);assert(Q:SetOption('subRingOpen','hover'))
    -- Sub-Keyring Close: collapse into its slot (default), fade out in place, or off.
    Click(b);Advance(1);Click(rb);Advance(1)
    local sx0,sy0=Offset(spell)
    Click(rb);assert(not Q.sub and Q.closingSub and spell:IsShown(),'closing plays')
    Advance(0.04);local cx,cy=Offset(spell)
    assert(spell.alpha<1 and math.sqrt((cx-px)^2+(cy-py)^2)<math.sqrt((sx0-px)^2+(sy0-py)^2),'collapsing toward its slot')
    Advance(1);assert(not Q.closingSub and not spell:IsShown() and spell.alpha==1)
    assert(Q:IsOpen() and Q:SetOption('subRingCloseAnim','fade'));Click(rb);Advance(1);Click(rb);Advance(0.04)
    cx,cy=Offset(spell);assert(spell.alpha<1 and Near(cx,sx0) and Near(cy,sy0),'fades in place')
    Advance(1);assert(not spell:IsShown())
    assert(Q:SetOption('subRingCloseAnim','off'));Click(rb);Advance(1);Click(rb);assert(not Q.closingSub and not spell:IsShown(),'off closes at once')
    -- Opening another sub-ring or closing the ring ends a closing sub-ring at once.
    assert(Q:SetOption('subRingCloseAnim','collapse'));Click(rb);Advance(1);Click(rb);assert(Q.closingSub)
    Click(b);assert(not Q.closingSub and not spell:IsShown());Advance(1)
    -- Sub-Keyring Open: Fade In appears in place.
    assert(Q:SetOption('subRingOpenAnim','fade'));Click(b);Advance(1);Click(rb);Advance(0.01)
    cx,cy=Offset(spell);assert(spell.alpha<1 and Near(cx,sx0) and Near(cy,sy0),'fade in at its spot')
    Advance(1);Click(b);Advance(1)
    assert(Q:SetOption('subRingOpenAnim','off'));Click(b);Advance(1);Click(rb);assert(spell.alpha==1,'off opens at once')
    Click(b);Advance(1);assert(Q:SetOption('subRingOpenAnim','fan'))
    assert(not Q:SetOption('subRingCloseAnim','explode'))
    -- Escape backs out one level.
    Click(b);Advance(1);Click(rb);assert(Q.sub)
    addon.Dialogs:CloseTop();assert(not Q.sub and Q:IsOpen(),'Escape closes the sub-ring first')
    addon.Dialogs:CloseTop();assert(not ring:IsShown())
    -- Keyboard: the keyring's number opens it and renumbers 1-9 for its slots.
    PlayTheGameToolsQuickActionsBinding('down')
    assert(overrides['3'].name=='PlayTheGameToolsQuickRing_ring1')
    Click(rb);assert(Q.sub and Q.sub.byKey and overrides['1'].name==spell:GetName() and spell.number:GetText()=='1')
    PlayTheGameToolsQuickActionsBinding('down');Advance(1)

    -- Replace: the sub-ring takes the main ring's place; the launcher goes back.
    assert(Q:SetOption('subRingStyle','replace'))
    Click(b);Advance(1);Click(rb)
    assert(Q.replaced=='ring1' and Visible(Q.visible):find('spell:2061',1,true) and not CT.shortcut:IsShown() and b.back:IsShown())
    Advance(1);Click(b);assert(not Q.replaced and Visible(Q.visible)=='classTraining,cooldownProfits,ring:ring1' and not b.back:IsShown() and Q:IsOpen(),'launcher goes back')
    Click(rb);Advance(1);addon.Dialogs:CloseTop();assert(not Q.replaced and Q:IsOpen(),'Escape goes back first')
    Click(b);Advance(1);assert(Q:SetOption('subRingStyle','fan'))

    -- Removing a keyring that has slots keeps it; the + slot offers it back.
    local index=#db.rings.main.slots
    assert(Q:RemoveSlot('main',index) and db.rings.ring1 and Visible(Q.visible)=='classTraining,cooldownProfits')
    found=nil;for _,item in ipairs(Q:PickerItems('main')) do if item.slot and item.slot.ring=='ring1' then found=item end end
    assert(found and found.label=='Travel (keyring)' and Q:AddSlot('main',found.slot))
    -- Combat: no editing by drag.
    testCombat=true;cursor={'spell',1,'spell',139};ok=Q:AcceptCursor('ring1');assert(not ok);testCombat=false;cursor=nil

    -- The page: condensed, with the editor.
    Click(b,'RightButton')
    assert(addon.configWindow:IsShown() and Q.page and Q.page:IsShown(),'right-click opens the page')
    local page=Q.page
    local titles={};for _,section in ipairs(page.sections) do titles[#titles+1]=section.title end
    assert(table.concat(titles,'|')=='Keyring|Keybind & Behavior|Look|Customize Look|Animations|Fine-Tune Animations')
    assert(not page.customizeSection.expanded and not page.fineSection.expanded,'detail sections start collapsed')
    page:Refresh()
    local ed=page.editor
    local editorRow=ed:GetParent().row
    assert(editorRow:GetHeight()==232+8,'idle editor: the ring sets the height, no dead space')
    local field=page.bindingControl.field
    assert(field:GetWidth()==112 and field.justifyH=='CENTER','short, centred keybind field')
    assert(#ed.list==5 and ed.slots[1].tip=='Class Training' and ed.slots[5].count:GetText()=='5' and ed.plus:IsShown())
    Click(ed.slots[2]);assert(ed.sel==2 and ed.title:GetText()=='Cooldown Profits' and ed.buttons.Remove:IsShown())
    Click(ed.buttons.Earlier);assert(db.rings.main.slots[1].key=='cooldownProfits' and ed.sel==1)
    Click(ed.buttons.Later);assert(db.rings.main.slots[2].key=='cooldownProfits')
    ed.slots[5].scripts.OnDoubleClick(ed.slots[5]);assert(ed.key=='ring1' and #ed.list==5 and ed.name:IsShown(),'double-click edits the keyring')
    ed.name:SetText('Travel Kit');ed.name.scripts.OnEnterPressed(ed.name);assert(db.rings.ring1.title=='Travel Kit')
    Click(ed.center);assert(ed.key=='main','centre goes back')
    Click(ed.plus);assert(ed.picking and ed.picks[1]:IsShown())
    assert(ed.picks[1].label.justifyH=='LEFT','list text lines up on the left')
    local labels={};for _,p in ipairs(ed.picks) do if p:IsShown() then labels[#labels+1]=p.label:GetText() end end
    assert(table.concat(labels,'|')=='New Keyring','built-ins are all placed; a new keyring is offered')
    Click(ed.picks[1]);assert(ed.key=='ring2' and db.rings.ring2 and ed.picking)
    cursor={'spell',5,'spell',2061};ed.plus.scripts.OnReceiveDrag(ed.plus);assert(#db.rings.ring2.slots==1 and not ed.picking,'drop onto + adds it')
    Click(ed.center)
    -- Quick Add: categorized lists of what you have, added to the keyring in the editor.
    local function Choices(category,key) local out={} for _,c in ipairs(Q:QuickAddChoices(category,key)) do out[#out+1]=c.name end return table.concat(out,'|') end
    assert(Choices('items','ring2')=='Hearthstone','usable bag items, once each')
    assert(Choices('mounts','ring2')=='Brown Horse','collected mounts only')
    assert(Choices('toys','ring2')=='Ethereal Portal','owned toys only')
    assert(Choices('macros','ring2')=='Pull|Sell Junk','account and character macros')
    assert(Choices('mounts','ring1')=='','already on that keyring')
    assert(Choices('actions','main')=='New Keyring' and Choices('items','professions')=='')
    -- The + picker: category tabs, then what you have; it adds to the keyring in the editor.
    ed.slots[6].scripts.OnDoubleClick(ed.slots[6]);assert(ed.key=='ring2')
    Click(ed.plus);assert(ed.picking and ed.cats[1]:IsShown() and #ed.cats==6)
    local tabs={};for _,c in ipairs(ed.cats) do tabs[#tabs+1]=c.label:GetText() end
    assert(table.concat(tabs,'|')=='Actions|Items|Mounts|Toys|Macros|Addons','visible category tabs')
    local function Tab(id) for _,c in ipairs(ed.cats) do if c.category==id then Click(c) end end end
    Tab('mounts');assert(ed.category=='mounts' and ed.cats[3].selected)
    assert(ed.picks[1]:IsShown() and not ed.picks[2]:IsShown() and ed.picks[1].label:GetText():find('Brown Horse',1,true) and ed.picks[1].label:GetText():find('|T132226',1,true))
    Click(ed.picks[1]);local last=db.rings.ring2.slots[#db.rings.ring2.slots]
    assert(last.kind=='mount' and last.id==7 and last.spell==458 and ed.status:find('Added Brown Horse to Keyring 2',1,true) and ed.picking,'stays open to add more')
    assert(not ed.picks[1]:IsShown() and ed.note:GetText()=='Added Brown Horse to Keyring 2.')
    Tab('mounts');assert(ed.note:GetText()=='No collected mounts.','an empty category says so')
    Tab('toys');Click(ed.picks[1]);assert(db.rings.ring2.slots[#db.rings.ring2.slots].kind=='toy')
    Tab('items');assert(ed.picks[1].label:GetText():find('Hearthstone',1,true));Click(ed.picks[1])
    Tab('macros');assert(ed.picks[1].label:GetText():find('Pull',1,true) and ed.picks[2].label:GetText():find('Sell Junk',1,true))
    assert(editorRow:GetHeight()>232+8 or ed.content<232,'the row grows only as far as the list needs')
    -- Addons: other addons' LibDataBroker launchers and Addon Compartment entries.
    local journalClicks,leatrix={},nil
    local objects={
        ForeverDungeonJournal={type='launcher',text='DungeonJournal',icon='Interface\\Icons\\INV_Misc_Book_09',OnClick=function(frame,button) journalClicks[#journalClicks+1]=button end},
        BrokerText={type='data source',text='42 fps'},
        Bugs={type='data source',label='|cffff0000BugSack|r',icon=1234,iconCoords={.1,.9,.1,.9},OnClick=function() error('bug in BugSack') end},
    }
    local ldb={DataObjectIterator=function() return pairs(objects) end,GetDataObjectByName=function(_,name) return objects[name] end}
    LibStub={GetLibrary=function(_,major) if major=='LibDataBroker-1.1' then return ldb end end}
    AddonCompartmentFrame={registeredAddons={
        {text='DungeonJournal',icon='Interface\\Icons\\INV_Misc_Book_09',func=function() error('the launcher is used instead') end},
        {text='|cff00ff00Leatrix Plus|r',icon='leatrix-atlas',func=function(data,input) leatrix=input.buttonName end},
    }}
    C_Texture={GetAtlasInfo=function(atlas) if atlas=='leatrix-atlas' then return {file=555,leftTexCoord=.25,rightTexCoord=.5,topTexCoord=0,bottomTexCoord=.25} end end}
    assert(Choices('addons','ring2')=='BugSack|DungeonJournal|Leatrix Plus','launchers with a click, one per addon')
    local before=#db.rings.ring2.slots
    Tab('addons');assert(ed.category=='addons' and #ed.cats==6 and ed.cats[6].label:GetText()=='Addons')
    assert(ed.picks[3].label:GetText():find('|T555:16:16:0:0:1000:1000:250:500:0:250|t Leatrix Plus',1,true),'atlas art in the list')
    Click(ed.picks[2]);local journal=db.rings.ring2.slots[#db.rings.ring2.slots]
    assert(journal.kind=='addon' and journal.source=='ldb' and journal.name=='ForeverDungeonJournal')
    Click(ed.picks[2]);local menu=db.rings.ring2.slots[#db.rings.ring2.slots]
    assert(menu.kind=='addon' and menu.source=='menu' and menu.name=='Leatrix Plus')
    Click(ed.picks[1]);assert(#db.rings.ring2.slots==before+3)
    Q.ValidateSlot(db.rings,journal,'ring2')
    assert(not pcall(Q.ValidateSlot,db.rings,{kind='addon',source='web',name='x'},'ring2') and not pcall(Q.ValidateSlot,db.rings,{kind='addon',source='ldb',name=''},'ring2'))
    local resolved={};for _,entry in ipairs(Q:Resolve('ring2')) do if entry.slot and entry.slot.kind=='addon' then resolved[#resolved+1]=entry end end
    assert(#resolved==3,'addon buttons are on the keyring')
    local jb=Q.customEntries['addon:ldb:ForeverDungeonJournal'].button
    assert(jb.spec.title=='DungeonJournal' and jb.icon:GetTexture()=='Interface\\Icons\\INV_Misc_Book_09' and not jb:IsProtected())
    Click(jb,'LeftButton');Click(jb,'RightButton')
    assert(table.concat(journalClicks,'|')=='LeftButton|RightButton','clicks pass through as on its minimap button')
    local lb=Q.customEntries['addon:menu:Leatrix Plus'].button
    Click(lb,'LeftButton');assert(leatrix=='LeftButton' and lb.crop[1]==.25 and lb.icon:GetTexture()==555)
    local bb=Q.customEntries['addon:ldb:Bugs'].button
    assert(bb.spec.title=='BugSack' and bb.crop[1]==.1);Click(bb,'LeftButton')
    -- Outside combat only; an addon that is not loaded leaves the ring.
    testCombat=true;Click(jb,'LeftButton');assert(#journalClicks==2,'not in combat');testCombat=false
    objects.ForeverDungeonJournal=nil
    local info=Q:SlotInfo(journal);assert(info.available==false and info.reason=='Addon not loaded.')
    resolved=0;for _,entry in ipairs(Q:Resolve('ring2')) do if entry.slot and entry.slot.kind=='addon' then resolved=resolved+1 end end
    assert(resolved==2)
    while #db.rings.ring2.slots>before do assert(Q:RemoveSlot('ring2',#db.rings.ring2.slots)) end
    LibStub,AddonCompartmentFrame,C_Texture=nil,nil,nil;page:Refresh()
    -- Long lists page.
    local ids={};for i=1,10 do ids[i]=100+i end
    local getIDs=C_MountJournal.GetMountIDs;local getInfo=C_MountJournal.GetMountInfoByID
    C_MountJournal.GetMountIDs=function() return ids end
    C_MountJournal.GetMountInfoByID=function(id) return 'Mount '..string.char(64+id-100),5000+id,1,false,true,0,false,false,nil,false,true,id end
    Tab('mounts');assert(ed.next:IsShown() and ed.pageLabel:GetText()=='1-7 of 10' and not ed.prev:IsEnabled())
    Click(ed.next);assert(ed.pageLabel:GetText()=='4-10 of 10' and ed.picks[7].label:GetText():find('Mount J',1,true))
    ed.inspector.scripts.OnMouseWheel(ed.inspector,1);assert(ed.pageLabel:GetText()=='3-9 of 10','wheel scrolls one line')
    C_MountJournal.GetMountIDs=getIDs;C_MountJournal.GetMountInfoByID=getInfo
    -- The professions keyring offers only its hidden professions.
    Click(ed.center)
    -- Look rows.
    local style=page.quickControls.Style;Click(style)
    for _,r in ipairs(style.rows) do if r.choice.id=='steel' then Click(r) end end
    assert(db.ringLine=='splitring' and Q:CurrentPreset()=='steel')
    assert(Q:ApplyPreset('obsidian'))
    page.header=page.header
    addon:ToggleConfig()
    -- Preview Keyring (page header) opens and closes the ring.
    assert(Q:OpenWindow() and Q:IsOpen());Q:OpenWindow();Advance(1);assert(not ring:IsShown())

    -- Layout closes the ring; the Style card's Settings opens the page.
    Click(b);assert(ring:IsShown())
    assert(addon:SetEditMode(true) and not ring:IsShown())
    local e=pm.elements.quickActionsLauncher
    Click(b);assert(pm.selected==e.id and addon.editWindow.styleCard.title:GetText()=='Quick Action Keyring')
    assert(pm:SetStyle(e.id,'background',false) and not b.backing:IsShown())
    assert(pm:SetStyle(e.id,'background',true) and b.backing:IsShown())
    local settings=addon.editWindow.styleCard.settingsButton
    Click(settings);assert(not addon.editMode and addon.configWindow:IsShown() and Q.page:IsShown())
    addon:ToggleConfig()
    CT.db.shortcutPosition={x=11,y=22}
''')
state = lua.eval('addon.ProfileCodec.Encode(PTGToolsDB)')
restored, _ = load(state, before='function GetServerTime() return 1000000 end')
restored.execute(SETUP)
restored.execute(r'''
    ForceTraining()
    assert(Q.db.rings.ring1.title=='Travel Kit' and #Q.db.rings.ring1.slots==5 and Q.db.rings.ring2,'keyrings survive reload')
    assert(CT.db.shortcutPosition.x==11,'old icon position left in the profile')
    -- Malformed imports are reported, never reset.
    local function Bad(edit,why)
        local candidate=addon.ProfileCodec.Copy(addon.db);edit(candidate.modules.quickActions)
        assert(not addon.ProfileValidation:Validate(candidate),why)
    end
    Bad(function(q) q.border='dotted' end,'unknown border')
    Bad(function(q) q.ringLine='rope' end,'unknown connector')
    Bad(function(q) q.duration=1000 end,'speed out of range')
    Bad(function(q) q.rings.ring1.slots[1]={kind='ring',ring='professions'} end,'keyring inside a keyring')
    Bad(function(q) q.rings.ring1.slots[1]={kind='wand',id=1} end,'unknown slot kind')
    Bad(function(q) q.rings.ring1.slots[1]={kind='spell',id=-4} end,'bad spell id')
    Bad(function(q) q.rings.main.slots[1]={kind='ring',ring='ring9'} end,'missing keyring')
    Bad(function(q) q.rings.bogus={title='x',slots={}} end,'bad keyring name')
    Bad(function(q) for i=1,13 do q.rings.ring2.slots[i]={kind='spell',id=i} end end,'too many slots')
    local candidate=addon.ProfileCodec.Copy(addon.db);candidate.modules.quickActions.border='native'
    assert(addon.ProfileValidation:Validate(candidate),'removed experimental border reads as double')
''')
# A revision 1 profile: order and hidden choices become the keyring once; sizes adopt.
# Its removed Dungeon Loot entries leave the lists, settings and positions.
upgrade, _ = load(before='''
    PTGToolsDB={modules={foreverClassTraining={enabled=true,shortcutPosition={x=250,y=-60},shortcutSize=56},
        dungeonLoot={enabled=true,shortcutPosition={x=9,y=9}},
        quickActions={enabled=true,order={'dungeonLoot','classTraining'},hidden={dungeonLoot=true,cooldownProfits=true,['profession:171']=true},border='double'}},
        positions={dungeonLootShortcut={target="screen",placement="center",x=9,y=9}}}
''')
upgrade.execute(SETUP)
upgrade.execute(r'''
    ForceTraining()
    local slots=Q.db.rings.main.slots
    assert(slots[1].key=='classTraining' and slots[2].key=='recruitment' and slots[3].ring=='professions' and #slots==3)
    assert(Q.db.rings.professions.hidden['profession:171'] and Q.db.hidden.cooldownProfits,'revision 1 lists kept')
    assert(Q.db.knownActions.cooldownProfits,'a hidden built-in is not re-added later')
    assert(#Q.db.order==1 and Q.db.order[1]=='classTraining' and Q.db.hidden.dungeonLoot==nil and Q.db.knownActions.dungeonLoot==nil,'removed icon leaves the lists')
    local e=pm.elements.quickActionsLauncher
    assert(e.position.x==250 and e.position.y==-60,'seeded from the Class Training icon')
    assert(Q.db.iconSize==56 and CT.shortcut:GetWidth()==56,'size adopted')
    assert(addon.db.modules.dungeonLoot==nil and addon.db.positions.dungeonLootShortcut==nil,'removed module leaves no settings')
    assert(PTGToolsDB.profiles.Default.modules.dungeonLoot==nil,'stored profile too')
    assert(pm:ResetPosition(e.id) and e.position.x==-180 and e.position.y==-140,'reset uses the factory spot')
''')
# A keyring profile from before the removal: the Dungeon Loot slots leave every
# keyring; the icon size it alone had changed is still adopted first.
retired, _ = load(before='''
    PTGToolsDB={schemaVersion=1,profileVersion=1,defaultProfile='Default',characters={},profiles={Default={modules={
        dungeonLoot={enabled=true,shortcutSize=60},
        quickActions={enabled=true,knownActions={classTraining=true,dungeonLoot=true,recruitment=true,cooldownProfits=true},
            rings={main={slots={{kind='action',key='classTraining'},{kind='action',key='dungeonLoot'},{kind='action',key='recruitment'},
                {kind='action',key='cooldownProfits'},{kind='ring',ring='professions'},{kind='ring',ring='ring1'}}},
                professions={title='Professions',auto='professions',hidden={}},
                ring1={title='Travel',slots={{kind='action',key='dungeonLoot'},{kind='item',id=6948}}}}}},
        positions={dungeonLootShortcut={target="screen",placement="center",x=9,y=9}}}}}
''')
retired.execute(SETUP)
retired.execute(r'''
    local main,ring1=Q.db.rings.main.slots,Q.db.rings.ring1.slots
    assert(#main==5 and main[1].key=='classTraining' and main[2].key=='recruitment' and main[3].key=='cooldownProfits' and main[4].ring=='professions' and main[5].ring=='ring1')
    assert(#ring1==1 and ring1[1].kind=='item' and Q.db.knownActions.dungeonLoot==nil,'no Dungeon Loot slot anywhere')
    assert(Q.db.iconSize==60,'size adopted before its settings left')
    assert(addon.db.modules.dungeonLoot==nil and addon.db.positions.dungeonLootShortcut==nil)
    for _,entry in ipairs(Q:EditorSlots('main')) do assert(entry.info.title~='dungeonLoot','no unavailable leftover in the editor') end
    -- Older profile strings still import; the removed module's table is dropped.
    local P=addon.ProfileManager
    local text=addon.ProfileCodec.Encode({version=1,name='Old',profile={schemaVersion=1,modules={dungeonLoot={enabled=true,shortcutOpacity=60},
        quickActions={enabled=true,order={'dungeonLoot'}}},positions={dungeonLootShortcut={target="screen",placement="center",x=1,y=1}}}})
    local ok,message,name=P:Import(text)
    assert(ok and name=='Old',message)
    local imported=PTGToolsDB.profiles.Old
    assert(imported.modules.dungeonLoot==nil and imported.positions.dungeonLootShortcut==nil and #imported.modules.quickActions.order==0)
    assert(addon.ProfileCodec.Decode(P:Export('Old')).profile.modules.dungeonLoot==nil,'exports leave it out')
''')
# A key still bound to the removed Dungeon Loot binding is unbound once, outside
# combat, without touching other keys.
binds, _ = load(before='''
    bindings={['CTRL-L']='PTGTOOLS_DUNGEON_LOOT',F9='PTGTOOLS_DUNGEON_LOOT',F10='PTGTOOLS_QUICK_ACTIONS'};saves={}
    function GetBindingKey(action) local out={} for _,k in ipairs({'CTRL-L','F9','F10'}) do if bindings[k]==action then out[#out+1]=k end end return unpack(out) end
    function GetBindingAction(key) return bindings[key] or '' end
    function SetBinding(key,action) bindings[key]=action;return true end
    function GetCurrentBindingSet() return 2 end
    function SaveBindings(set) saves[#saves+1]=set end
    testCombat=true;testLockdown=true
''')
binds.execute(r'''
    assert(bindings.F9=='PTGTOOLS_DUNGEON_LOOT' and #saves==0,'logging in during combat writes nothing')
    testCombat=false;testLockdown=false;FireEvent('PLAYER_REGEN_ENABLED')
    assert(bindings['CTRL-L']==nil and bindings.F9==nil and bindings.F10=='PTGTOOLS_QUICK_ACTIONS' and #saves==1 and saves[1]==2,'unbound in the current set')
    local said=false;for _,text in ipairs(messages) do if tostring(text):find('Dungeon Loot was removed',1,true) then said=true end end
    assert(said,'one chat line names the freed keys')
    FireEvent('UPDATE_BINDINGS');FireEvent('PLAYER_LOGIN');assert(#saves==1,'nothing more to clear')
''')
# Malformed saved data is reported and retried without building new frames.
broken, _ = load(before='''
    function GetServerTime() return 1000000 end
    PTGToolsDB={modules={cooldownProfits={enabled=true}}}
    local register=addon.PositionManager.RegisterElement
    addon.PositionManager.RegisterElement=function(self,id,...)
        if id=='quickActionsLauncher' then return false,'invalid-offsets' end
        return register(self,id,...)
    end
''')
broken.execute(SETUP)
broken.execute(r'''
    assert(CP.shortcut and Q.launcher and not Q.element and Q.launcherFailure=='invalid-offsets')
    assert(Q.launcher:IsShown() and Q.launcher.mouse,'still usable at its starting spot')
    local launcher,before=Q.launcher,#frames
    for _=1,3 do FireEvent('PLAYER_REGEN_ENABLED') end
    assert(#frames==before and Q.launcher==launcher,'no rebuilt frames on retry')
    local noop=Q:ResetPosition();assert(noop==false)
''')
# Logging in during combat defers construction to the owners' next safe sync.
deferred, _ = load(before='testCombat=true;function GetServerTime() return 1000000 end;PTGToolsDB={modules={cooldownProfits={enabled=true}}}')
deferred.execute(SETUP)
deferred.execute(r'''
    assert(not Q.launcher and not CP.shortcut)
    testCombat=false;FireEvent('PLAYER_REGEN_ENABLED')
    assert(Q.launcher and Q.launcher:IsShown() and CP.shortcut:IsShown() and Q.element)
''')
# The Guild icon follows its module, shows the guild crest and toggles the Guild window.
recruiter, _ = load()
recruiter.execute(SETUP)
recruiter.execute(r'''
    local R=addon.ForeverRecruitment
    assert(not Q.actions.recruitment,'Guild starts off, so no icon')
    ForceTraining();addon:SetModuleEnabled('cooldownProfits',true)
    local b,ring=Q.launcher,Q.ring
    addon:SetModuleEnabled('foreverRecruitment',true)
    assert(Q.count==3 and R.shortcut:GetParent()==ring and R.shortcut:IsShown())
    assert(R.shortcut.icon.texture=='Interface\\Icons\\INV_Shirt_GuildTabard_01' and not R.shortcut.emblem:IsShown())
    local function RGB(r,g,b) return {GetRGB=function() return r,g,b end} end
    C_GuildInfo={GetGuildTabardInfo=function(unit)
        assert(unit=='player');return {emblemFileID=123,emblemStyle=17,backgroundColor=RGB(.1,.2,.6),emblemColor=RGB(1,.9,.2)}
    end}
    FireEvent('PLAYER_GUILD_UPDATE')
    local crest=R.shortcut
    assert(crest.icon.color[3]==.6 and crest.emblem:IsShown() and crest.emblem.texture=='Interface\\GuildFrame\\GuildEmblemsLG_01')
    assert(Near(crest.emblem.texCoord[1],1/16) and Near(crest.emblem.texCoord[3],1/16) and crest.emblem.vertexColor[2]==.9)
    C_GuildInfo={GetGuildTabardInfo=function() return nil end};FireEvent('PLAYER_GUILD_UPDATE')
    assert(not crest.emblem:IsShown() and crest.icon.texture=='Interface\\Icons\\INV_Shirt_GuildTabard_01')
    C_GuildInfo=nil
    -- Clockwise from the top: Class Training, Guild, Cooldown Profits.
    Click(b);Advance(1)
    local x1=Offset(CT.shortcut);local x2=Offset(R.shortcut);local x3=Offset(CP.shortcut)
    assert(math.abs(x1)<0.01 and x2>0 and x3<0,'second in ring order')
    Click(R.shortcut);Advance(1)
    assert(not ring:IsShown() and R.window:IsShown() and R.shortcut.pip:IsShown())
    Click(b);Advance(1);Click(R.shortcut);Advance(1)
    assert(not R.window:IsShown() and not R.shortcut.pip:IsShown(),'second click closes it')
    R:ToggleWindow();R.window.power.scripts.OnClick()
    assert(not R.enabled and R.window:IsShown() and not R.shortcut:IsShown() and Q.count==2)
    R.window.power.scripts.OnClick();assert(R.enabled and R.shortcut:IsShown() and Q.count==3)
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
print('PASS Quick Action Keyring look, connectors, presets, layouts, motion, closing rules, keybind and number keys, '
      'keyrings and sub-rings (fan out, replace, hover intent, keyboard), custom spell/item/toy/macro/mount and addon-button slots, '
      'condensed page and editor, saved settings and validation, revision 1 adoption, removed Dungeon Loot cleanup (slots, settings, imports, keybinding), '
      'Edit Mode and the Guild crest (mock only)')
