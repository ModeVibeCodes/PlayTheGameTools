"""Settings window shell: size, header (search, Edit Mode, Close), reload banner,
grouped sidebar (Home, groups with icons, branches, sockets, fold rules,
Settings), page header, Home, the remembered page, search, motion
and /ptg dev (mock only, not native WoW)."""
from harness import load

# No shipped module is class-only since Rogue Tools retired; a stand-in keeps
# the class filter and long-description wrap covered.
CLASS_TOOL = r'''
addon:RegisterModule('testClassTool',{title='Rogue Test Tools',category='combat',defaultEnabled=false,
 classIcon='Interface\\Icons\\ClassIcon_Rogue',searchAliases={'poison'},
 configDescription='A class-only stand-in module whose description is long enough to need a second line in the page header of the settings window.'})
'''

lua, _ = load(before=CLASS_TOOL)
lua.execute(r'''
local function Click(button) button:GetScript('OnClick')(button) end
local function Encode() return addon.ProfileCodec.Encode(PTGToolsDB) end
local Motion=addon.Motion
SlashCmdList.PLAYTHEGAMETOOLS()
local w=addon.configWindow
assert(w:IsShown())
-- Motion is checked in its own block below; the rest reads end states.
Motion:Finish()

-- Window: 960x640, fitted to small screens, position recovery intact.
assert(w:GetWidth()==960 and w:GetHeight()==640 and w.sidebarWidth==256)
assert(w.scale==1,'fits a 1280x800 screen unscaled')
UIParent.width,UIParent.height=800,560
addon:UpdateWindowBounds()
assert(math.abs(w.scale-math.min((800-32)/960,(560-32)/640))<1e-9 and w:GetWidth()==960,'scales down to fit, never resizes')
UIParent.width,UIParent.height=1280,800
addon:UpdateWindowBounds();assert(w.scale==1)
addon.db.window.x,addon.db.window.y=-100000,100000
assert(addon:RecoverWindowPosition())
assert(addon.db.window.x>-100000 and addon.db.window.y<100000,'an off-screen position is pulled back')
assert(addon:ResetConfigWindowPosition() and addon.db.window.x==0 and addon.db.window.y==0)

-- Header: brand, search above the page, then Edit Mode and Close.
assert(w.title:GetText()=='Play The Game Tools' and w.brandLogo)
assert(w.headerBar:GetHeight()==48)
assert(w.previewButton==nil and w.reloadButton==nil and w.profileButton==nil,'Preview, Reload and Profile header buttons removed')
assert(w.layoutButton.label:GetText()=='Edit Mode' and w.closeButton.label:GetText()=='X','the header button says Edit Mode')
assert(w.closeButton.points[1][1]=='RIGHT' and w.closeButton.points[1][2]==w.headerControls,'Close is rightmost')
assert(w.layoutButton.points[1][2]==w.closeButton,'Edit Mode sits left of Close')
assert(w.editButton==w.layoutButton,'one Edit Mode control')
local input=w.searchInput
assert(input:GetParent()==w.headerBar and input.points[1][1]=='TOPLEFT' and input.points[1][4]==w.contentLeft,'search sits in the header, over the page column')
assert(input:GetFrameLevel()>w.header:GetFrameLevel(),'search takes clicks over the drag strip')
local drag=w.header
assert(drag.points[1][1]=='TOPLEFT' and drag.points[2][1]=='BOTTOMRIGHT' and drag.points[2][2]==w.headerControls and drag.points[2][3]=='BOTTOMLEFT')
assert(w.headerReserved>=w.headerControls:GetWidth() and w.headerReserved<w:GetWidth()/2,'only the controls are reserved')
drag.scripts.OnDragStart();assert(w.moving,'dragging starts');drag.scripts.OnDragStop();assert(not w.moving)
testCombat=true;drag.scripts.OnDragStart();assert(not w.moving,'no dragging in combat');testCombat=false

-- First open: Home. The sidebar: Home, the five groups in order (icon,
-- name, plus), modules A to Z under each with a socket, Settings pinned.
local nav=w.navigation
assert(w.selectedPage=='home' and w.moduleHeader.title:GetText()=='Home','the first open lands on Home')
assert(nav.home==w.navigationButtons.home and nav.home.label:GetText()=='Home' and nav.home.icon.texture:find('IconHome',1,true))
assert(nav.home.points[1][1]=='TOPLEFT' and nav.home.icon.points[1][4]==1,'Home icon flush left')
local order={}
for i,group in ipairs(nav.groups) do order[i]=group.category.title end
assert(table.concat(order,'|')=='Combat|Buffs & Reminders|Questing & Leveling|Professions|Utility','five groups in play order')
local listed=addon:ListedConfigPages()
assert(#listed==#addon.moduleOrder-1,'every gameplay module except Developer Mode')
local seen,index=0,0
for _,group in ipairs(nav.groups) do
    assert(group.name.icon.texture==addon.Media:GetTexture(group.category.icon),'group icon '..group.id)
    assert(group.name.icon.points[1][4]==1 and group.name.label.points[1][4]==24,'icon and name flush left '..group.id)
    for i,row in ipairs(group.rows) do
        index=index+1;seen=seen+1
        assert(row.id==listed[index] and addon.modules[row.id].category==group.id,'grouped order '..row.id)
        assert(row==w.sidebarModuleButtons[row.id] and row==w.navigationButtons[row.id])
        assert(row.label:GetText()==addon.modules[row.id].title and row.label.points[1][4]==42,'module names indented past the group name')
        if i>1 then assert(group.rows[i-1].label:GetText():lower()<row.label:GetText():lower(),'A to Z within '..group.id) end
        assert(row.socket and row.last==(i==#group.rows) and (row.down==nil)==row.last and (row.soft~=nil)==row.last,'socket; the last row ends the trunk in a softened elbow')
        local px,x=nav.px,row.up.points[#row.up.points][4]
        assert(math.abs(x+px/2-9)<1e-9,'trunk centred under the icon')
        assert(row.branch:GetHeight()==px and row.up:GetWidth()==px,'trunk and branch share one pixel weight')
        assert(row.up.snapToPixelGrid==false and row.branch.snapToPixelGrid==false,'unsnapped: a one-pixel line never rounds away')
        local branchEnd=row.branch.points[#row.branch.points][4]+row.branch:GetWidth()
        assert(math.abs(branchEnd-(x+16.5))<1e-9,'branches end 16.5 units from the trunk')
        local upEnd=-row.up:GetHeight()
        local branchTop=row.branch.points[#row.branch.points][5]
        if row.last then
            local soft=row.soft.points[#row.soft.points]
            assert(math.abs(upEnd-(branchTop+2*px))<1e-9 and row.branch.points[#row.branch.points][4]==x+2*px,'elbow: trunk stops two pixels short, branch starts two pixels in')
            assert(soft[4]==x+px and math.abs(soft[5]-(branchTop+px))<1e-9 and row.soft:GetWidth()==px,'one diagonal pixel rounds the elbow')
        else
            local downTop=row.down.points[#row.down.points][5]
            assert(math.abs(upEnd-(branchTop-px))<1e-9 and math.abs(downTop-(branchTop-px))<1e-9,'the trunk owns the junction pixel; pieces butt, never overlap')
            assert(row.branch.points[#row.branch.points][4]==x+px,'the branch starts beside the trunk, so a lit trunk runs unbroken')
            assert(math.abs(downTop-row.down:GetHeight()-(-25))<1e-9,'the lower piece reaches the next row exactly')
        end
    end
end
assert(seen==#listed)
assert(nav.buttons.foundation==nil and nav.buttons.dashboard==nil,'no Developer Mode or Dashboard rows')
assert(w.settingsButton==nav.settings and w.navigationButtons.globalSettings==w.settingsButton)
assert(w.settingsButton.label:GetText()=='Settings' and w.settingsButton.icon.texture:find('IconSettings',1,true),'the gear row')
assert(w.settingsButton.points[1][1]=='BOTTOMLEFT' and w.settingsButton:GetParent()==w.sidebar,'Settings pinned at the bottom')
-- The fold plus lines up with the sockets.
local combat=nav.groups.combat
local socketCenter=combat.rows[1].socket.points[1][4]-9/2
local foldCenter=combat.fold.points[1][4]-20/2
assert(math.abs(socketCenter-foldCenter)<0.01,'plus centred on the socket column')
-- Branch lines are faint; the line under the icon starts the trunk.
local T=addon.InterfaceTheme
assert(T.navLine[4]<T.navLineActive[4] and combat.rows[1].branch.color[4]==T.navLine[4],'faint branches while Home is open')
local con=combat.connector.points[#combat.connector.points]
assert(con[5]==-(11+8-1) and math.abs(con[4]+nav.px/2-9)<1e-9 and math.abs(combat.connector:GetHeight()-(22-18+1))<1e-9,'the trunk starts just under the icon, centred, and reaches the first row')

-- Sockets follow the module switch; the name dims when off.
local timerRow=w.navigationButtons.combatTimer
addon:SetModuleEnabled('combatTimer',false)
assert(not timerRow.socket.on and not timerRow.socket.gem:IsShown() and timerRow.label.color[1]==T.muted[1],'off: empty socket, muted name')
addon:SetModuleEnabled('combatTimer',true)
Motion:Finish()
assert(timerRow.socket.on and timerRow.socket.gem:IsShown(),'on: the gem is set')
assert(timerRow.socket.gem.vertexColor[2]==T.enabled[2],'gem uses the on colour')

-- Clicking a row opens its page and lights the path to it.
Click(w.navigationButtons.threatMeter);Motion:Finish()
assert(w.selectedPage=='threatMeter' and w.pages.threatMeter:IsShown() and nav.selected=='threatMeter')
local threat=w.navigationButtons.threatMeter
assert(threat.label.color[1]==T.highlight[1],'the open module is lit')
assert(timerRow.label.color[1]~=T.highlight[1] and timerRow.label.color[1]~=T.muted[1],'other on modules sit back a step')
local function Full(lit,faint,length,horizontal)
    local size=horizontal and lit:GetWidth() or lit:GetHeight()
    return lit:IsShown() and not faint:IsShown() and math.abs(size-length)<1e-9 and lit.color[1]==T.navLit[1]
end
assert(Full(threat.branchLit,threat.branch,threat.geometry.branch,true) and Full(combat.connectorLit,combat.connector,22-18+1),'the lit path runs from the icon to the open module')
assert(Full(timerRow.upLit,timerRow.up,timerRow.geometry.up) and Full(timerRow.downLit,timerRow.down,timerRow.geometry.down),'trunk above it is lit')
assert(timerRow.branch:IsShown() and not timerRow.branchLit:IsShown() and timerRow.branch.color[1]~=T.navLit[1],'other branches stay faint')
assert(threat.upLit:IsShown() and not threat.up:IsShown(),'the trunk is lit down to the open module')
if threat.down then assert(threat.down:IsShown() and not threat.downLit:IsShown(),'the trunk below the open module stays faint') end
assert(combat.name.icon.vertexColor[1]==T.primary[1],'its group icon takes the accent')
local lastCombat=combat.rows[#combat.rows]
assert(lastCombat.branch.color[4]==T.navLineActive[4] and lastCombat.down==nil,'the open module\'s group draws at full strength')
assert(nav.groups.utility.rows[1].branch.color[4]==T.navLine[4],'other groups stay faint')
-- An off module that is open still reads as lit.
addon:SetModuleEnabled('threatMeter',false)
assert(threat.label.color[1]==T.highlight[1] and not threat.socket.on,'selection wins over off')

-- Folding: the plus folds only its own group.
local buffs,quest=nav.groups.buffsReminders,nav.groups.questingLeveling
Click(buffs.fold);Motion:Finish()
assert(addon.navigationFolds.buffsReminders and buffs.p==0 and not buffs.open and buffs.body:GetHeight()<1,'plus folds its group')
assert(combat.open and quest.open and combat.p==1,'other groups untouched')
Click(buffs.fold);Motion:Finish()
assert(not addon.navigationFolds.buffsReminders and buffs.p==1,'plus unfolds it again')
-- A group's name shows only that group; the same name again unfolds all.
Click(quest.name);Motion:Finish()
for _,group in ipairs(nav.groups) do assert(group.open==(group==quest),'only Questing & Leveling stays open: '..group.id) end
assert(quest.rows[1].branch.color[4]==T.navLineActive[4],'a group shown alone draws at full strength')
Click(quest.name);Motion:Finish()
for _,group in ipairs(nav.groups) do assert(group.open,'all open again: '..group.id) end
-- Picking a module never folds anything; search unfolds its group.
Click(quest.name);Motion:Finish()
addon:SelectConfigPage('lootSparkles');Motion:Finish()
for _,group in ipairs(nav.groups) do assert(group.open==(group==quest),'selection did not fold '..group.id) end
input:SetText('trinket swap');input.scripts.OnEnterPressed(input);Motion:Finish()
assert(w.selectedPage=='trinketSwap' and combat.open and not addon.navigationFolds.combat,'search unfolds the group it lands in')
Click(quest.name);Motion:Finish();Click(quest.name);Motion:Finish()
for _,group in ipairs(nav.groups) do assert(group.open) end

-- Page header: title, description, switch; no group label above the title.
local h=w.moduleHeader
addon:SelectConfigPage('threatMeter');Motion:Finish()
assert(h.crumb==nil and h.title.points[1][5]==0,'no breadcrumb: the title starts the header')
assert(h.title:GetText()=='Threat Meter' and h.description:GetText()==addon.modules.threatMeter.configDescription)
assert(h.toggle:IsShown() and h.toggle.selected==addon.modules.threatMeter.enabled)
Click(h.toggle);assert(addon.modules.threatMeter.enabled and h.toggle.selected)
for _,id in ipairs(addon.moduleOrder) do
    addon:SelectConfigPage(id)
    assert(h.title:IsShown() and h.title:GetText()==addon.modules[id].title,id)
    for _,region in ipairs({h.title,h.description,h.toggle.label}) do
        local text=region:GetText() or ''
        assert(text~='Enabled' and text~='Disabled',id..' echoes the switch')
    end
end
Motion:Finish()
local W=addon.ConfigWidgets
addon:SelectConfigPage('testClassTool')
assert(h.description:GetText()==addon.modules.testClassTool.configDescription and h.description.wordWrap and h.description.justifyV=='TOP','long descriptions wrap')
assert(h.description.height==W.PAGE_DESCRIPTION_HEIGHT and h:GetHeight()==W.PAGE_HEADER_HEIGHT and 28+W.PAGE_DESCRIPTION_HEIGHT<=W.PAGE_HEADER_HEIGHT-12,'two description lines clear the divider')
Click(w.settingsButton);Motion:Finish()
assert(w.selectedPage=='globalSettings' and h.title:GetText()=='Settings')
assert(h.description:GetText()=='How the addon looks, and your profiles.')
assert(not h.toggle:IsShown(),'Settings has no switch')
assert(nav.selected=='globalSettings' and w.settingsButton.icon.vertexColor[1]==T.primary[1],'the gear lights when Settings is open')

-- Home: What's new, Your modules, Guild, Profile, About.
Click(nav.home);Motion:Finish()
local home=w.pages.home
assert(w.selectedPage=='home' and home:IsShown() and not h.toggle:IsShown())
assert(#home.news.lines==#addon.WHATS_NEW and #addon.WHATS_NEW==3,'three What\'s new lines, so the card fits beside the guild')
assert(home.news.note:GetText()=='Release '..addon.buildVersion)
local chips=0
for _,group in ipairs(home.modules.groups) do chips=chips+#group.chips end
assert(chips==#listed and home.modules.note:GetText():find(' on$'),'every module as a chip')
-- Group names sit on their own line above the chips; chips stay inside the card.
for _,group in ipairs(home.modules.groups) do
    assert(group.name.points[1][2]==group.icon,'group name beside its icon, on its own line')
    for _,c in ipairs(group.chips) do
        local x=c.points[1][4]
        assert(x>=12 and x+c:GetWidth()<=home.modules:GetWidth()-12+0.01,'chip inside the card: '..c.module.title)
    end
end
assert(home.scroll and home.content:GetHeight()>0 and home.scrollbar,'Home scrolls when the page is short')
local chip=home.modules.groups[1].chips[1]
Click(chip);assert(w.selectedPage==chip.module.id,'a chip opens its page')
Click(nav.home)
assert(home.profile.active:GetText()=='Active: '..addon.ProfileManager.activeName)
Click(home.profile.manage);assert(w.selectedPage=='globalSettings','Manage profiles opens Settings')
Click(nav.home)
assert(home.about.text:GetText():find('Mode and Prox',1,true) and home.about.text:GetText():find('NoJumperMike',1,true),'About moved to Home')

-- The open page is remembered across reloads; nothing else is written.
addon:SelectConfigPage('cooldownProfits')
assert(addon.db.window.lastPage=='cooldownProfits' and addon.db.window.seenVersion==addon.buildVersion)
w:Hide();w:Show()
assert(w.selectedPage=='cooldownProfits' and w.pages.cooldownProfits:IsShown(),'reopens on the last page this session')

-- Reload banner: hidden until ReloadManager has a request.
local banner,R=w.reloadBanner,addon.ReloadManager
Motion:Finish()
assert(not banner:IsShown() and not R:IsPending())
local host=w.pages.cooldownProfits:GetParent()
local function HostTop() return host.points[#host.points-1][5] end
local resting=HostTop()
addon:SelectConfigPage('globalSettings');Motion:Finish()
w.pages.globalSettings.themeButtons[2].scripts.OnClick()
assert(R:IsPending() and banner:IsShown(),'theme change shows the banner')
assert(banner.message:GetText()=='Applies after a reload' and banner.reason:GetText()==R:GetReason())
assert(banner.reason:GetText():find('Modern',1,true),banner.reason:GetText())
assert(HostTop()<resting,'page moves below the banner')
reloads=0;C_UI.Reload=function() reloads=reloads+1 end
testCombat=true;Click(banner.reloadButton)
assert(reloads==0 and banner.reason:GetText():find('combat',1,true),'combat reload stays blocked and says why')
testCombat=false;Click(banner.reloadButton);assert(reloads==1,'Reload now reloads')
w.pages.globalSettings.themeButtons[1].scripts.OnClick()
assert(not R:IsPending() and not banner:IsShown() and HostTop()==resting,'banner leaves when nothing is pending')

-- Edit Mode enters the existing editor on the current module's first display.
addon:SetModuleEnabled('combatTimer',true)
addon:SelectConfigPage('combatTimer');Motion:Finish()
Click(w.layoutButton)
assert(addon.editMode and addon.EditMode:Selected().module.id=='combatTimer',"starts on this page's display")
assert(not w:IsShown(),'settings steps aside for Edit Mode')
addon:SetEditMode(false)
assert(not addon.editMode and w:IsShown() and w.selectedPage=='combatTimer','returns to the same page')

-- Search: results unfold under the header field; the sidebar stays.
local results=addon:SearchSettings('threat meter')
assert(results[1].kind=='module' and results[1].module.id=='threatMeter' and results[1].context=='Combat','module results name their group')
local loot=addon:SearchSettings('fast loot')
assert(loot[1] and loot[1].module.id=='optimizations' and loot[1].title=='Fast loot','Fast loot lives on Optimizations')
input:SetFocus();input:SetText('fast loot')
assert(w.searchResults:IsShown() and nav.scroll:IsShown(),'results float over the page; the sidebar stays')
assert(w.searchResults.points[1][2]==input and w.searchResults.points[1][3]=='BOTTOMLEFT','the list hangs from the field')
local first=input.buttons[1]
assert(first:IsShown() and first.label:GetText()==loot[1].title and first.context:GetText()==loot[1].context)
local row=loot[1].entry.row
Click(first)
assert(w.selectedPage=='optimizations' and row.searchHighlight,'jumps to the setting and flashes it')
assert(input:GetText()=='' and not w.searchResults:IsShown(),'the list closes after a jump')
input:SetText('zzzz-no-match')
assert(input.empty:IsShown() and input.empty:GetText():find('Nothing matches',1,true) and not input.buttons[1]:IsShown())
input.scripts.OnEscapePressed(input)
assert(input:GetText()=='' and not w.searchResults:IsShown(),'Escape clears the search')
assert(addon:SearchSettings('what\'s new')[1].module.id=='home' or addon:SearchSettings('about')[1].module.id=='home','Home is searchable')
for _,result in ipairs(addon:SearchSettings('developer mode')) do assert(result.module.id~='foundation','Developer Mode is not searchable') end

-- Motion: a page entrance and a fold run on the clock and land exactly;
-- with Animations off everything lands at once.
assert(addon:AnimationsEnabled())
testClock=100
addon:SelectConfigPage('threatMeter')
assert(Motion:Running('page:header') and h.alpha<1,'the header starts its entrance')
testClock=100.05;Motion:Advance()
assert(h.alpha>0 and h.alpha<1,'header fading in')
testClock=101;Motion:Advance()
assert(not Motion:Running('page:header') and not Motion:Running('page:body') and h.alpha==1 and host.alpha==1,'entrance lands')
Click(buffs.fold)
assert(Motion:Running('navigation:buffsReminders') and buffs.p==1,'branches retract before the list closes')
testClock=101.05;Motion:Advance();assert(buffs.rows[1].fade<1,'names fade while branches retract')
testClock=102;Motion:Advance();assert(buffs.p==0 and not Motion:Running('navigation:buffsReminders'),'fold lands')
Click(buffs.fold);testClock=102.02;Motion:Advance()
assert(buffs.p>0 and buffs.p<1 and buffs.rows[#buffs.rows].drawBranch<1,'branches draw while the list opens')
testClock=103;Motion:Advance();assert(buffs.p==1 and buffs.rows[1].drawBranch==1)
-- The lit path traces between modules of one group without resetting: the
-- old branch pulls back, the head runs along the trunk, the new branch draws.
local first,last=combat.rows[1],combat.rows[#combat.rows]
local n=#combat.rows
assert(n>=3,'Combat has room to trace across rows')
testClock=104;Click(first);testClock=105;Motion:Advance()
assert(not Motion:Running('navigation:lit') and combat.litPos==1 and first.litBranch==1)
Click(last)
assert(Motion:Running('navigation:lit') and combat.litPos==1 and first.litBranch==1 and last.litBranch==0,'down: the trace starts from the open module, not the icon')
assert(Full(combat.connectorLit,combat.connector,22-18+1) and Full(first.upLit,first.up,first.geometry.up),'the trunk above stays lit')
testClock=105.04;Motion:Advance()
assert(first.litBranch>0 and first.litBranch<1 and combat.litPos==1,'the old branch pulls back first')
testClock=105.08+0.045*(n-1)/2;Motion:Advance()
assert(first.litBranch==0 and combat.litPos>1 and combat.litPos<n and last.litBranch==0,'then the head runs down the trunk')
assert(Full(combat.connectorLit,combat.connector,22-18+1),'the trunk under the icon never resets')
testClock=106;Motion:Advance()
assert(not Motion:Running('navigation:lit') and combat.litPos==n and Full(last.branchLit,last.branch,last.geometry.branch,true),'the new branch draws out')
assert(last.soft:IsShown() and last.soft.color[1]==T.navLit[1],'the elbow lights with the last row')
assert(first.branch:IsShown() and not first.branchLit:IsShown() and Full(first.downLit,first.down,first.geometry.down),'the old branch is faint; the trunk past it lit')
Click(first)
testClock=106.08+0.045*(n-1)/2;Motion:Advance()
assert(last.litBranch==0 and last.soft.color[1]~=T.navLit[1] and combat.litPos>1 and combat.litPos<n,'up: the head runs back up the trunk')
assert(not last.upLit:IsShown() and last.up:IsShown(),'the trunk below the head turns faint')
testClock=107;Motion:Advance()
assert(combat.litPos==1 and first.litBranch==1 and not first.downLit:IsShown() and first.down:IsShown(),'up lands on the new module')
-- Another group's module draws from its icon; the old group goes faint.
local other=nav.groups.utility.rows[1]
Click(other)
assert(combat.litPos==0 and not combat.connectorLit:IsShown() and combat.connector:IsShown(),'the old group goes faint')
assert(nav.groups.utility.litPos==0 and not nav.groups.utility.connectorLit:IsShown(),'the new group draws from its icon')
testClock=108;Motion:Advance()
assert(nav.groups.utility.litPos==1 and other.litBranch==1 and not Motion:Running('navigation:lit'))
addon.db.window.animations=false
addon:SelectConfigPage('combatTimer')
assert(not Motion:Running('page:header') and h.alpha==1 and host.alpha==1,'Animations off: no entrance')
Click(buffs.fold);assert(buffs.p==0,'Animations off: folds at once');Click(buffs.fold);assert(buffs.p==1)
addon.db.window.animations=nil

-- /ptg dev opens Developer Mode; /ptg still toggles; edit mode exits first.
w:Hide()
SlashCmdList.PLAYTHEGAMETOOLS('dev')
assert(w:IsShown() and w.selectedPage=='foundation' and h.title:GetText()=='Developer Mode' and not h.toggle:IsShown())
SlashCmdList.PLAYTHEGAMETOOLS(' DEV ');assert(w:IsShown() and w.selectedPage=='foundation')
SlashCmdList.PLAYTHEGAMETOOLS();assert(not w:IsShown())
assert(addon:SetEditMode(true))
SlashCmdList.PLAYTHEGAMETOOLS('dev')
assert(not addon.editMode and w:IsShown() and w.selectedPage=='foundation')
SlashCmdList.PLAYTHEGAMETOOLS('resetwindow');assert(w:IsShown() and addon.db.window.x==0)
''')

# The remembered page survives a reload; an addon update or a missing page opens Home.
saved = lua.eval("(function() addon:SelectConfigPage('cooldownProfits'); return addon.ProfileCodec.Encode(PTGToolsDB) end)()")
again, _ = load(saved)
again.execute(r'''
SlashCmdList.PLAYTHEGAMETOOLS()
local w=addon.configWindow
assert(w.selectedPage=='cooldownProfits' and not addon.homeShowsNew,'reopens on the remembered page after a reload')
''')
updated, _ = load(saved, before="metadata.Version='9.9.9'")
updated.execute(r'''
SlashCmdList.PLAYTHEGAMETOOLS()
local w=addon.configWindow
assert(w.selectedPage=='home' and addon.homeShowsNew and addon.db.window.seenVersion=='9.9.9','an update opens Home with What\'s new marked New')
assert(w.pages.home.news.tag:IsShown())
assert(addon.db.window.lastPage=='home')
''')
gone, _ = load(saved)
gone.execute(r'''
addon.db.window.lastPage='retiredModule'
SlashCmdList.PLAYTHEGAMETOOLS()
assert(addon.configWindow.selectedPage=='home','a page that no longer exists opens Home')
''')

# A class-only module is listed, and searchable, only for its class.
warrior, _ = load(before=CLASS_TOOL + "function UnitClass() return 'Warrior','WARRIOR',1 end")
warrior.execute(r'''
SlashCmdList.PLAYTHEGAMETOOLS()
local w=addon.configWindow
assert(not addon:IsConfigPageListed('testClassTool') and w.navigationButtons.testClassTool==nil,'no Rogue row for a Warrior')
for _,result in ipairs(addon:SearchSettings('rogue')) do assert(result.module.id~='testClassTool') end
for _,result in ipairs(addon:SearchSettings('poison')) do assert(result.module.id~='testClassTool') end
local rows=0;for _,group in ipairs(w.navigation.groups) do rows=rows+#group.rows end
assert(rows==#addon.moduleOrder-2)
''')
secret, _ = load(before=CLASS_TOOL + "function UnitClass() return {secret=true},{secret=true},{secret=true} end")
secret.execute(r'''
assert(addon:LoadSettings())
assert(addon:IsConfigPageListed('testClassTool'),'an unreadable class keeps the page listed')
''')

# Settings never show in combat: /ptg waits for combat to end, and combat
# starting closes an open window. Bounds and search wait for the end too.
combat, _ = load()
combat.execute(r'''
testCombat=true
SlashCmdList.PLAYTHEGAMETOOLS()
assert(addon.configWindow==nil and messages[#messages]=='Play The Game Tools: settings open when combat ends.','nothing opens in combat')
assert(not addon:OpenSettings('combatTimer') and addon.configWindow==nil,'a page request waits as well')
testCombat=false;FireEvent('PLAYER_REGEN_ENABLED')
local w=addon.configWindow
assert(w and w:IsShown() and w.selectedPage=='combatTimer','the latest request opens when combat ends')
testCombat=true;addon:SearchSettings('buff')
assert(addon.searchPending,'no page building in combat')
addon:UpdateWindowBounds();assert(w.boundsPending,'bounds wait for the end of combat')
FireEvent('PLAYER_REGEN_DISABLED')
assert(not w:IsShown(),'combat closes the settings window')
testCombat=false;FireEvent('PLAYER_REGEN_ENABLED')
assert(not w:IsShown() and not w.boundsPending,'nothing reopens by itself; bounds catch up')
addon:ToggleConfig();assert(w:IsShown(),'/ptg opens it again after combat')
''')
print('PASS settings shell: 960x640 fit/recovery, header search/Edit Mode/Close, grouped sidebar (icons, sockets, faint branches, lit path, fold rules), page header, Home, remembered page, search dropdown, motion and Animations off, /ptg dev, combat (mock only)')
