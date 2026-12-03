local addon = select(2, ...).addon
if not addon.QuickActions then return end
local Q,W=addon.QuickActions,addon.ConfigWidgets
local T=addon.InterfaceTheme

-- One scrolling page, everyday settings first: the keyring editor, the
-- keybind and closing rules, a Style preset with the connector, and motion.
-- Every other look and motion choice sits in two collapsed sections. The
-- page header's Preview Keyring opens the ring; the launcher's position,
-- scale and background stay in Layout (Style card).
local MEDIA="Interface\\AddOns\\PlayTheGameTools\\Media\\Textures\\QuickActions\\"
local DISC,ARROW=MEDIA.."Disc.tga",MEDIA.."Arrow.tga"
local AREA,SLOT,RADIUS=232,34,88
local PICKS=7

local function Options(key)
    local list={}
    for _,c in ipairs(Q.CHOICES[key]) do list[#list+1]={id=c[1],label=c[2]} end
    return list
end
local function Label(key,value)
    for _,c in ipairs(Q.CHOICES[key]) do if c[1]==value then return c[2] end end
    return tostring(value)
end

-- A round slot for the editor ring: border disc, masked icon, selection ring
-- and a count for keyrings.
local function EditorSlot(parent)
    local b=CreateFrame("Button",nil,parent);b:SetSize(SLOT,SLOT);b:RegisterForClicks("LeftButtonUp")
    b.selected=b:CreateTexture(nil,"BACKGROUND",nil,-1);b.selected:SetTexture(DISC);b.selected:SetPoint("CENTER");b.selected:SetSize(SLOT+8,SLOT+8)
    b.selected:SetVertexColor(.5,.86,.59,.9);b.selected:Hide()
    b.edge=b:CreateTexture(nil,"BACKGROUND",nil,0);b.edge:SetTexture(DISC);b.edge:SetPoint("CENTER");b.edge:SetSize(SLOT,SLOT)
    b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetPoint("CENTER");b.icon:SetSize(SLOT-4,SLOT-4);b.icon:SetTexCoord(.08,.92,.08,.92)
    if b.CreateMaskTexture and b.icon.AddMaskTexture then
        b.mask=b:CreateMaskTexture();b.mask:SetAllPoints(b.icon);b.mask:SetTexture(DISC,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
        b.icon:AddMaskTexture(b.mask)
    end
    b.text=b:CreateFontString(nil,"OVERLAY","GameFontHighlightLarge");b.text:SetPoint("CENTER")
    b.count=b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall");b.count:SetPoint("BOTTOMRIGHT",3,-3)
    b:SetScript("OnEnter",function()
        if GameTooltip and b.tip then GameTooltip:SetOwner(b,"ANCHOR_RIGHT");GameTooltip:SetText(b.tip);if b.tipLine then GameTooltip:AddLine(b.tipLine,.8,.85,.9,true) end;GameTooltip:Show() end
    end)
    b:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
    return b
end

-- The keyring editor: a small ring of slots (click to select, double-click a
-- keyring to edit it), a + slot that takes a dropped spell, item, macro,
-- mount or toy or opens a list of built-in actions and keyrings, and an
-- inspector to move, remove, rename or open the selected slot.
local function BuildEditor(self,page,host,row)
    local ed=CreateFrame("Frame",nil,host);ed:SetAllPoints(host)
    page.editor=ed
    ed.key,ed.sel,ed.picking="main",nil,false
    local area=CreateFrame("Button",nil,ed);area:SetSize(AREA,AREA);area:SetPoint("TOPLEFT",0,-4)
    area:RegisterForClicks("LeftButtonUp");ed.area=area
    local disc=area:CreateTexture(nil,"BACKGROUND");disc:SetTexture(DISC);disc:SetPoint("CENTER");disc:SetSize(AREA-8,AREA-8)
    disc:SetVertexColor(.11,.12,.14,.9)
    local track=area:CreateTexture(nil,"BORDER");track:SetTexture(DISC);track:SetPoint("CENTER");track:SetSize(RADIUS*2+2,RADIUS*2+2)
    track:SetVertexColor(.32,.34,.38,1)
    local hole=area:CreateTexture(nil,"BORDER",nil,1);hole:SetTexture(DISC);hole:SetPoint("CENTER");hole:SetSize(RADIUS*2-1,RADIUS*2-1)
    hole:SetVertexColor(.11,.12,.14,1)
    ed.center=EditorSlot(area);ed.center:SetSize(46,46);ed.center.edge:SetSize(46,46);ed.center.icon:SetSize(42,42);ed.center:SetPoint("CENTER")
    ed.center.edge:SetVertexColor(.55,.58,.64,1)
    ed.center:SetScript("OnClick",function() if ed.key~="main" then ed.key,ed.sel,ed.picking="main",nil,false;page:Refresh() end end)
    ed.slots={}
    for i=1,Q.MAX_SLOTS do
        local s=EditorSlot(area)
        s:SetScript("OnClick",function() ed.sel,ed.picking=i,false;page:Refresh() end)
        s:SetScript("OnDoubleClick",function()
            local entry=ed.list[i]
            if entry and entry.slot.kind=="ring" then ed.key,ed.sel,ed.picking=entry.slot.ring,nil,false;page:Refresh() end
        end)
        ed.slots[i]=s
    end
    ed.plus=EditorSlot(area);ed.plus.text:SetText("+");ed.plus.edge:SetVertexColor(.3,.32,.36,1);ed.plus.icon:Hide()
    ed.plus.tip="Add a slot";ed.plus.tipLine="Drop a spell, item, macro, mount or toy here, or click for built-in actions and keyrings."
    local function Drop()
        local ok,message=self:AcceptCursor(ed.key)
        ed.status=message
        if ok then ed.sel,ed.picking=nil,false end
        page:Refresh()
        return ok
    end
    ed.plus:SetScript("OnReceiveDrag",Drop)
    area:SetScript("OnReceiveDrag",Drop)
    ed.plus:SetScript("OnClick",function()
        if self:SlotFromCursor() then Drop();return end
        ed.picking,ed.sel,ed.status=not ed.picking,nil,nil;page:Refresh()
    end)
    -- Inspector
    local ins=CreateFrame("Frame",nil,ed);ed.inspector=ins
    ed.crumb=W.Label(ins,"",nil,0,0,300,T.secondary)
    ed.title=W.Label(ins,"",nil,0,-24,300)
    ed.meta=W.Label(ins,"",nil,0,-44,300,T.muted);ed.meta:SetWordWrap(true)
    ed.buttons={}
    local function Act(label,x,fn)
        local b=W.Button(ins,label,84,26,"secondary");b:SetPoint("TOPLEFT",x,-82);b:SetScript("OnClick",fn);ed.buttons[label]=b;return b
    end
    Act("Earlier",0,function() if ed.sel and self:MoveSlot(ed.key,ed.sel,-1) then ed.sel=ed.sel-1 end;page:Refresh() end)
    Act("Later",90,function() if ed.sel and self:MoveSlot(ed.key,ed.sel,1) then ed.sel=ed.sel+1 end;page:Refresh() end)
    Act("Remove",180,function() if ed.sel and self:RemoveSlot(ed.key,ed.sel) then ed.sel=nil end;page:Refresh() end)
    Act("Open",270,function()
        local entry=ed.sel and ed.list[ed.sel]
        if entry and entry.slot.kind=="ring" then ed.key,ed.sel,ed.picking=entry.slot.ring,nil,false;page:Refresh() end
    end)
    ed.name=CreateFrame("EditBox",nil,ins);ed.name:SetSize(220,26);ed.name:SetPoint("TOPLEFT",0,-116)
    ed.name:SetAutoFocus(false);ed.name:SetMaxLetters(32);ed.name:SetFontObject(GameFontHighlight);ed.name:SetTextInsets(8,8,0,0)
    addon.Media:BindInterfaceFont(ed.name,GameFontHighlight);W.Texture(ed.name,"InputField")
    ed.name:SetScript("OnEnterPressed",function(box) self:RenameRing(ed.key,box:GetText() or "");box:ClearFocus();page:Refresh() end)
    ed.name:SetScript("OnEscapePressed",function(box) box:ClearFocus();page:Refresh() end)
    ed.nameLabel=W.Label(ins,"Keyring name (Enter to save)",nil,228,-121,180,T.muted)
    -- The + slot's picker: category tabs, then what you have in that category.
    ed.category,ed.offset="actions",0
    ed.cats={}
    local short={actions="Actions",items="Items",mounts="Mounts",toys="Toys",macros="Macros",addons="Addons"}
    for i,c in ipairs(Q.QUICK_ADD) do
        local b=W.Button(ins,short[c.id] or c.label,64,24,"choice");b.category=c.id
        b:SetScript("OnClick",function() ed.category,ed.offset,ed.status=c.id,0,nil;page:Refresh() end)
        ed.cats[i]=b
    end
    ed.picks={}
    for i=1,PICKS do
        local b=W.Button(ins,"",260,24,"tab")
        b.label:ClearAllPoints();b.label:SetPoint("LEFT",b,"LEFT",8,0);b.label:SetPoint("RIGHT",b,"RIGHT",-8,0)
        b.label:SetJustifyH("LEFT");b.label:SetWordWrap(false)
        b:SetScript("OnClick",function()
            local item=b.item;if not item then return end
            local target=ed.key=="main" and "the main keyring" or self:RingTitle(ed.key)
            if item.new then
                local key=self:NewRing()
                if key then ed.key,ed.sel,ed.picking,ed.category,ed.offset=key,nil,true,"items",0;ed.status="New keyring made. Pick what goes on it." end
            elseif item.unhide then self:Unhide(ed.key,item.unhide);ed.status="Added "..item.name.." back to "..target.."."
            else
                local ok=self:AddSlot(ed.key,item.slot)
                ed.status=ok and ("Added "..item.name.." to "..target..".") or "That is already on the keyring, or it is full."
            end
            page:Refresh()
        end)
        ed.picks[i]=b
    end
    ed.prev=W.Button(ins,"Previous",84,24,"secondary");ed.next=W.Button(ins,"Next",84,24,"secondary")
    ed.pageLabel=W.Label(ins,"",nil,0,0,120,T.muted)
    ed.prev:SetScript("OnClick",function() ed.offset=math.max(0,ed.offset-PICKS);page:Refresh() end)
    ed.next:SetScript("OnClick",function() ed.offset=ed.offset+PICKS;page:Refresh() end)
    ins:EnableMouseWheel(true)
    ins:SetScript("OnMouseWheel",function(_,delta)
        if not ed.picking then return end
        ed.offset=math.max(0,ed.offset-delta);page:Refresh()
    end)
    ed.note=W.Label(ins,"",nil,0,0,300,T.muted);ed.note:SetWordWrap(true)

    -- The row is as tall as the ring or the inspector's content, whichever is
    -- taller, so a short list leaves no dead space under the editor.
    ed.content=120
    local function RowHeight(width)
        if width>=AREA+300 then return math.max(AREA+8,ed.content+12) end
        return AREA+12+ed.content+8
    end
    ed.RowHeight=RowHeight
    function row:layoutChildren(width)
        local side=width>=AREA+300
        ins:ClearAllPoints()
        if side then ins:SetPoint("TOPLEFT",ed,"TOPLEFT",AREA+16,-6);ins:SetSize(width-AREA-16,ed.content)
        else ins:SetPoint("TOPLEFT",ed,"TOPLEFT",0,-AREA-12);ins:SetSize(width,ed.content) end
        self:SetHeight(RowHeight(width))
        local w=math.max(120,ins:GetWidth())
        for _,label in ipairs({ed.crumb,ed.title,ed.meta,ed.note}) do label:SetWidth(w) end
    end

    function ed:Refresh()
        local rings=Q.db and Q.db.rings
        if not rings then return end
        if not rings[self.key] then self.key,self.sel="main",nil end
        local list=Q:EditorSlots(self.key)
        self.list=list
        if self.sel and not list[self.sel] then self.sel=nil end
        local custom=self.key:match("^ring%d+$")~=nil
        local auto=rings[self.key].auto~=nil
        -- Ring
        local total=#list+((auto and next(rings[self.key].hidden)==nil) and 0 or 1)
        if #list>=Q.MAX_SLOTS then total=#list end
        for i,s in ipairs(self.slots) do
            local entry=list[i]
            if entry then
                local a=math.pi/2-(i-1)*2*math.pi/math.max(total,1)
                s:ClearAllPoints();s:SetPoint("CENTER",area,"CENTER",RADIUS*math.cos(a),RADIUS*math.sin(a))
                local info=entry.info
                s.icon:SetTexture(info.texture or "Interface\\Icons\\INV_Misc_QuestionMark");s.icon:SetDesaturated(info.available==false)
                local crop=info.crop or {.08,.92,.08,.92};s.icon:SetTexCoord(crop[1],crop[2],crop[3],crop[4])
                s.edge:SetVertexColor(info.ring and .62 or .4,info.ring and .66 or .42,info.ring and .72 or .46,1)
                s.count:SetText(info.ring and tostring(info.count or 0) or "")
                s.selected:SetShown(self.sel==i)
                s.tip=info.title;s.tipLine=info.reason or (info.ring and "Double-click to edit this keyring." or info.kind)
                s:Show()
            else s:Hide() end
        end
        local canAdd=#list<Q.MAX_SLOTS and (not auto or next(rings[self.key].hidden)~=nil)
        self.plus:SetShown(canAdd)
        if canAdd then
            local a=math.pi/2-#list*2*math.pi/math.max(total,1)
            self.plus:ClearAllPoints();self.plus:SetPoint("CENTER",area,"CENTER",RADIUS*math.cos(a),RADIUS*math.sin(a))
            self.plus.selected:SetShown(self.picking)
        end
        if self.key=="main" then
            self.center.icon:SetTexture((Q:LauncherArt()));self.center.icon:SetVertexColor(1,1,1);self.center.tip="Main keyring"
            self.center.tipLine=nil
        else
            self.center.icon:SetTexture(ARROW);self.center.icon:SetVertexColor(.84,.68,.33);self.center.tip="Back to the main keyring";self.center.tipLine=nil
        end
        -- Inspector
        self.crumb:SetText(self.key=="main" and ("Main keyring · "..#list.." of "..Q.MAX_SLOTS.." slots")
            or ("Main keyring › "..Q:RingTitle(self.key)))
        local entry=self.sel and list[self.sel]
        local y=-82
        for _,b in pairs(self.buttons) do b:Hide() end
        if entry then
            self.title:SetText(entry.info.title)
            self.meta:SetText(entry.info.reason or (entry.info.ring and ("Keyring · "..(entry.info.count or 0).." slots")) or entry.info.kind or "Built-in action")
            if not auto then
                self.buttons.Earlier:Show();self.buttons.Earlier:SetEnabled(self.sel>1)
                self.buttons.Later:Show();self.buttons.Later:SetEnabled(self.sel<#list)
            end
            self.buttons.Remove:Show()
            if entry.slot.kind=="ring" then self.buttons.Open:Show() end
            y=-116
        elseif self.picking then
            self.title:SetText("Add to "..(self.key=="main" and "the main keyring" or Q:RingTitle(self.key)))
            self.meta:SetText("Pick a category, then click what to add. You can also drop a spell, item, macro, mount or toy on the + slot.")
            y=-82
        else
            self.title:SetText(Q:RingTitle(self.key))
            self.meta:SetText(auto and "Fills with your learned professions. Remove one to hide it here; + brings it back."
                or "Select a slot to move or remove it. Click + to add."..(self.key=="main" and " Double-click a keyring to edit it." or ""))
            y=-82
        end
        local naming=custom and not entry and not self.picking
        self.name:SetShown(naming);self.nameLabel:SetShown(naming)
        if naming then
            if not self.name:HasFocus() then self.name:SetText(Q:RingTitle(self.key)) end
            y=-150
        end
        -- Picker: category tabs and a page of choices.
        if auto then self.category="actions" end
        local items={}
        local width=math.max(200,ins:GetWidth() or 0)
        -- One row of tabs when each gets 64 px; otherwise two rows.
        local count=#self.cats
        local columns=(width-4*(count-1))/count>=64 and count or math.ceil(count/2)
        local tabWidth=math.floor((width-4*(columns-1))/columns)
        local rowWidth=math.min(width,340)
        for i,b in ipairs(self.cats) do
            local shown=self.picking and (not auto or b.category=="actions")
            b:SetShown(shown==true)
            if shown then
                local column,line=(i-1)%columns,math.floor((i-1)/columns)
                b:SetWidth(tabWidth);b:ClearAllPoints();b:SetPoint("TOPLEFT",column*(tabWidth+4),y-line*28);b:SetSelected(b.category==self.category)
            end
        end
        if self.picking then
            y=y-32-((auto or columns==count) and 0 or 28)
            items=Q:QuickAddChoices(self.category,self.key)
            self.offset=math.max(0,math.min(self.offset,math.max(0,#items-PICKS)))
        end
        for i,b in ipairs(self.picks) do
            local item=self.picking and items[self.offset+i] or nil
            b.item=item
            if item then b:SetWidth(rowWidth);b:ClearAllPoints();b:SetPoint("TOPLEFT",0,y-(i-1)*27);b.label:SetText(item.label);b:Show() else b:Hide() end
        end
        local paged=self.picking and #items>PICKS
        self.prev:SetShown(paged==true);self.next:SetShown(paged==true);self.pageLabel:SetShown(paged==true)
        if self.picking then
            y=y-math.max(1,math.min(#items,PICKS))*27
            if paged then
                self.prev:ClearAllPoints();self.prev:SetPoint("TOPLEFT",0,y-4);self.prev:SetEnabled(self.offset>0)
                self.next:ClearAllPoints();self.next:SetPoint("TOPLEFT",90,y-4);self.next:SetEnabled(self.offset+PICKS<#items)
                self.pageLabel:ClearAllPoints();self.pageLabel:SetPoint("TOPLEFT",184,y-9)
                self.pageLabel:SetText((self.offset+1).."-"..math.min(#items,self.offset+PICKS).." of "..#items)
                y=y-30
            end
        end
        local empty
        if self.picking and #items==0 then
            for _,c in ipairs(Q.QUICK_ADD) do if c.id==self.category then empty=c.empty end end
        end
        self.note:ClearAllPoints();self.note:SetPoint("TOPLEFT",0,y-6)
        local note=self.status or empty or ""
        self.note:SetText(note)
        -- Fit the row to what is shown now.
        local content=-y+(note~="" and 30 or 8)
        if content~=self.content then
            self.content=content
            local w=row:GetWidth()
            if row.layoutChildren and w and w>1 then row:layoutChildren(w);page:Layout() end
        end
    end
    page.refreshers[#page.refreshers+1]=function() ed:Refresh() end
end

function Q:CreateConfigPage(parent)
    local page=W.Page(parent,440);self.page=page
    page.quickControls={}
    local function FullRow(height)
        local c=page:Row("",height);c.rowLabel:Hide();c:ClearAllPoints();c:SetAllPoints(c.row)
        table.remove(page.searchEntries)
        return c,c.row
    end
    local function Select(label,key,keywords)
        local list=Options(key)
        local select=W.Select(page:Row(label,44,keywords),260,function() return list end,
            function() return self.db[key],Label(key,self.db[key]) end,function(v) self:SetOption(key,v);page:Refresh() end)
        page.refreshers[#page.refreshers+1]=function() select:Refresh() end
        page.quickControls[label]=select
        return select
    end
    local function Exclusive(label,key,width,choices)
        if not choices then
            choices={}
            for _,c in ipairs(Q.CHOICES[key]) do choices[#choices+1]={value=c[1],label=c[2],width=width or 104} end
        end
        local buttons,refresh=W.Exclusive(page:Row(label,48),choices,function() return self.db[key] end,
            function(v) self:SetOption(key,v);page:Refresh() end)
        page.refreshers[#page.refreshers+1]=refresh
        page.quickControls[label]=buttons
        return buttons
    end
    local function Slider(label,key,unit)
        local r=Q.RANGES[key]
        local c=page:Row(label,52)
        local host=CreateFrame("Frame",nil,c);host:SetPoint("TOPLEFT",0,-2);host:SetPoint("BOTTOMRIGHT",0,2)
        page.refreshers[#page.refreshers+1]=W.Slider(host,r[1],r[2],r[3],function() return self.db[key] end,
            function(v) self:SetOption(key,v) end,unit and (" "..unit) or "",true)
        local input=host.numericInput
        if input and unit then
            local text=W.Label(host,unit,nil,0,0,40,T.secondary)
            text:ClearAllPoints();text:SetPoint("RIGHT",0,0)
            input:ClearAllPoints();input:SetPoint("RIGHT",text,"LEFT",-4,0)
            host.slider:SetPoint("RIGHT",input,"LEFT",-10,0)
            host.unitLabel=text
        end
        page.quickControls[label]=host
        return host
    end
    local function Toggle(label,key) return {label=label,get=function() return self.db[key] end,set=function(v) self:SetOption(key,v) end} end

    page:Section("Keyring","Your main keyring and the keyrings on it. Hover or click a keyring's slot in game to open it.")
    local editorHost,editorRow=FullRow(AREA+8)
    BuildEditor(self,page,editorHost,editorRow)
    Exclusive("Sub-Rings Open","subRingOpen",110)
    Exclusive("Sub-Ring Style","subRingStyle",110)

    page:Section("Keybind & Behavior")
    local binding=page:Row("Keybinding",62,{"bind","key","hotkey","clear"})
    local host={set=W.Button(binding,"Set Keybinding",128,28)}
    host.set:SetPoint("TOPLEFT",0,-2)
    host.field=CreateFrame("EditBox",nil,binding)
    host.field:SetPoint("LEFT",host.set,"RIGHT",8,0);host.field:SetSize(112,28)
    host.field:SetAutoFocus(false);host.field:EnableMouse(false);host.field:EnableKeyboard(false)
    host.field:SetFontObject(GameFontHighlight);host.field:SetTextInsets(6,6,0,0);host.field:SetMaxLetters(10)
    host.field:SetJustifyH("CENTER")
    host.clear=W.Button(binding,"Clear",64,28,"secondary");host.clear:SetPoint("LEFT",host.field,"RIGHT",8,0)
    addon.Media:BindInterfaceFont(host.field,GameFontHighlight)
    W.Texture(host.field,"InputField")
    host.status=W.Label(binding,"",nil,0,-34,320,T.muted);host.status:SetWordWrap(true)
    host.set:SetScript("OnClick",function()
        if not self.active then return end
        self.binder:Capture(function(_,message) self.bindingStatus=message;page:Refresh() end)
    end)
    host.clear:SetScript("OnClick",function()
        if not self.active then return end
        local _,message=self.binder:Save(nil);self.bindingStatus=message;page:Refresh()
    end)
    page.bindingControl=host
    page.clearBinding=host.clear
    page.refreshers[#page.refreshers+1]=function()
        local on=self.active==true
        -- Ten characters fit the field; longer key lists show their first key.
        local label=self.binder:Label()
        if #label>10 then label=(self.binder:FirstKey() or label):sub(1,10) end
        host.field:SetText(label)
        host.set:SetEnabled(on);host.clear:SetEnabled(on)
        host.status:SetText(self.bindingStatus or "Also in WoW's Key Bindings under AddOns.")
    end
    Exclusive("Keybind Opens","keyMode",110)
    page:ToggleGrid({Toggle("Number Keys 1-9 Pick an Icon","numberKeys"),Toggle("Close After Using an Icon","closeOnUse"),
        Toggle("Escape Closes the Ring","closeEscape"),Toggle("Clicking Elsewhere Closes It","closeOutside"),
        Toggle("Open During Combat","openInCombat")},{maxColumns=2,minimumCellWidth=220})

    page:Section("Look")
    local presets={}
    for _,preset in ipairs(Q.PRESETS) do presets[#presets+1]={id=preset.id,label=preset.label} end
    page.quickControls.Style=W.Select(page:Row("Style",44,{"preset","look","theme"}),260,function() return presets end,
        function()
            local id=self:CurrentPreset()
            for _,preset in ipairs(presets) do if preset.id==id then return id,preset.label end end
            return "custom","Custom"
        end,
        function(id) self:ApplyPreset(id);page:Refresh() end)
    page.refreshers[#page.refreshers+1]=function() page.quickControls.Style:Refresh() end
    Select("Connector","ringLine",{"ring","line","chain","segments"})
    Select("Connector Color","connectorColor",{"color","obsidian","steel"})

    page.customizeSection=page:Section("Customize Look",nil,true)
    Select("Shape","shape",{"ring","drawer","arc","edge"})
    Slider("Ring Icon Size","iconSize","px")
    Slider("Launcher Size","launcherSize","px")
    Slider("Ring Spacing","spacing","px")
    Exclusive("Icon Names","labels",96)
    Select("Border","border",{"outline","edge"})
    Select("Border Color","borderColor",{"colour","class","gold","steel"})
    Slider("Border Width","borderWidth","px")
    Exclusive("Icon Shape","iconShape",96)
    Select("Hover","glow",{"glow","highlight","lift"})
    Select("Open Window Marker","active",{"active","pip","dot"})
    Select("Backdrop","backdrop",{"vignette","dial","disc","background","shadow"})
    Select("Launcher Icon","launcherIcon",{"keyring","gear","key","bag"})

    page:Section("Animations")
    Select("Keyring Open and Close","animation",{"motion","spin","cascade","bloom","fade","animation"})
    Exclusive("Keyring Speed","duration",nil,{{value=200,label="Fast",width=96},{value=320,label="Normal",width=96},{value=400,label="Relaxed",width=96}})
    Select("Sub-Keyring Open","subRingOpenAnim",{"sub","fan","fade","animation"})
    Select("Sub-Keyring Close","subRingCloseAnim",{"sub","collapse","fade","animation"})

    page.fineSection=page:Section("Fine-Tune Animations",nil,true)
    Slider("Duration","duration","ms")
    Slider("Stagger","stagger","ms")
    Slider("Spin Amount","spin","deg")

    page:SetScript("OnShow",function() page:Refresh() end)
    page:SetScript("OnHide",function() self.binder:Cancel() end)
    page:Finish()
    page:SetSectionExpanded(page.customizeSection,false)
    page:SetSectionExpanded(page.fineSection,false)
    return page
end
