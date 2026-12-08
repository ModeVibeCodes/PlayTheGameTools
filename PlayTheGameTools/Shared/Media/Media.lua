local _, addon = ...

-- Shared media service. The interface theme decides the font, surfaces and
-- edges of this addon's own windows and displays; Blizzard FontObjects and
-- other addons' fonts are never rewritten.
local M = {
    gameFont = GameFontHighlight:GetFont(), chatFont = ChatFontNormal:GetFont(),
    regions = setmetatable({}, { __mode = "k" }),
    fontListeners = setmetatable({}, { __mode = "k" }),
    borderListeners = setmetatable({}, { __mode = "k" }),
    borderRevision = 0,
    statusbarListeners = setmetatable({}, { __mode = "k" }), statusbarRevision = 0,
    textureFailures = {},
    soundListeners = setmetatable({}, { __mode = "k" }),
}
addon.Media = M
function M:MediaLabel(name)
    local label=(name or ""):gsub("%s*%b()",""):gsub("%s+$","")
    return label~="" and label or (name or ""):gsub("[()]","")
end
M.defaultStatusBar = "Interface\\Buttons\\WHITE8X8"
function M:RegisterStatusBarListener(owner,callback) self.statusbarListeners[owner]=callback end
function M:UnregisterStatusBarListener(owner) self.statusbarListeners[owner]=nil end
function M:GetStatusBar(style, scope)
    if style==nil or style=="default" then return self:GetSurfaceTexture(scope) end
    if style=="flat" then return self.defaultStatusBar end
    if type(style)~="string" or style:sub(1,6)~="media:" or not self.library then return end
    local name=style:sub(7)
    local entries=self.library:HashTable("statusbar")
    if not entries or not entries[name] then return end
    local path=self.library:GetGlobal("statusbar") and entries[name] or self.library:Fetch("statusbar",name,true)
    if type(path)=="string" and path~="" then return path end
end
function M:GetStatusBars()
    local choices={{key="default",label="Play The Game Tools Default"}}; local seen={}
    if self.library then
        for _,name in ipairs(self.library:List("statusbar") or {}) do
            if type(name)=="string" and not seen[name] and self:GetStatusBar("media:"..name) then
                seen[name]=true; choices[#choices+1]={key="media:"..name,label=self:MediaLabel(name)}
            end
        end
    end
    return choices
end
function M:RefreshStatusBars()
    if InCombatLockdown() or UnitAffectingCombat("player") then self.statusbarPending=true; self.pending=true; return end
    self.statusbarPending=false; self.statusbarRevision=self.statusbarRevision+1
    for owner,callback in pairs(self.statusbarListeners) do callback(owner) end
end

-- Bundled textures requested by key (ApplyTexture/GetTexture). Window,
-- RaisedPanel and InsetPanel are also registered with SharedMedia below, so
-- saved profiles may name them.
M.textureBase = "Interface\\AddOns\\PlayTheGameTools\\Media\\Textures\\"
M.Textures = {
    ModeLogo = { file = "Mode/Logo.tga", transparent = true },
    -- Settings sidebar (tools/build_nav_textures.py): white art, tinted by the theme.
    NavHome = { file = "Navigation/IconHome.tga", transparent = true },
    NavCombat = { file = "Navigation/IconCombat.tga", transparent = true },
    NavBuffs = { file = "Navigation/IconBuffs.tga", transparent = true },
    NavQuest = { file = "Navigation/IconQuest.tga", transparent = true },
    NavProfessions = { file = "Navigation/IconProfessions.tga", transparent = true },
    NavUtility = { file = "Navigation/IconUtility.tga", transparent = true },
    NavSettings = { file = "Navigation/IconSettings.tga", transparent = true },
    NavSearch = { file = "Navigation/IconSearch.tga", transparent = true },
    NavPlus = { file = "Navigation/Plus.tga", transparent = true },
    NavSocketRim = { file = "Navigation/SocketRim.tga", transparent = true },
    NavSocketWell = { file = "Navigation/SocketWell.tga", transparent = true },
    NavGem = { file = "Navigation/Gem.tga", transparent = true },
    NavGemGlint = { file = "Navigation/GemGlint.tga", transparent = true },
    NavGemGlow = { file = "Navigation/GemGlow.tga", transparent = true },
    Window = { file = "Panel_Graphite_Cutout.tga", slice = 16, rounded = true },
    RaisedPanel = { file = "Panel_Raised.tga" },
    InsetPanel = { file = "Panel_Inset.tga" },
    RoundMarker = { file = "Round_Marker.tga", rounded = true },
    -- Threat Meter screen flash (tools/build_threat_textures.py): white, tinted.
    ThreatEdgeGlow = { file = "ThreatMeter/EdgeGlow.tga", transparent = true },
}

-- Return path and read-only rendering metadata; unknown names return nil.
function M:GetTexture(name)
    local asset = self.Textures[name]
    if asset then return self.textureBase .. asset.file, asset end
end

function M:ApplyTexture(texture, key, fallback)
    local asset = assert(self.Textures[key], "Play The Game Tools: unknown texture " .. tostring(key))
    if texture.ClearTextureSlice then texture:ClearTextureSlice() end
    texture:SetTexCoord(0, 1, 0, 1)
    local usable = (not asset.slice or texture.SetTextureSliceMargins ~= nil)
        and texture:SetTexture(self.textureBase .. asset.file, "CLAMP", "CLAMP")
    if usable then
        if asset.slice then texture:SetTextureSliceMargins(asset.slice, asset.slice, asset.slice, asset.slice) end
        if asset.crop then texture:SetTexCoord(unpack(asset.crop)) end
    else
        local color = fallback or { 0, 0, 0, 1 }
        -- A solid rectangular fallback would reintroduce protruding corners.
        texture:SetColorTexture(color[1], color[2], color[3], (asset.transparent or asset.rounded) and 0 or (color[4] or 1))
        if not self.textureFailures[key] then
            self.textureFailures[key] = true
            print("Play The Game Tools: texture unavailable (" .. key .. "); using a plain fallback.")
        end
    end
    return usable
end

-- Listeners receive their owner after out-of-combat font refreshes.
function M:RegisterFontListener(owner, callback)
    assert(type(owner) == "table" and type(callback) == "function", "Play The Game Tools: media listener requires owner and callback.")
    self.fontListeners[owner] = callback
end

function M:UnregisterFontListener(owner)
    self.fontListeners[owner] = nil
end

function M:RegisterBorderListener(owner, callback)
    assert(type(owner) == "table" and type(callback) == "function", "Play The Game Tools: border listener requires owner and callback.")
    self.borderListeners[owner] = callback
end

function M:UnregisterBorderListener(owner) self.borderListeners[owner] = nil end

-- LSM supplies paths, not per-border edge dimensions. Native backdrop strips
-- use a conservative tiled edge, capped by the consuming icon's size.
function M:GetBorder(style)
    if style == "none" then return { kind = "none" } end
    if style == "thin" then return { kind = "thin", edgeSize = 1 } end
    if type(style) ~= "string" or style:sub(1, 6) ~= "media:" or not self.library then return end
    local name = style:sub(7)
    local entries = self.library:HashTable("border")
    if not entries or not entries[name] then return end
    local path = self.library:GetGlobal("border") and entries[name] or self.library:Fetch("border", name, true)
    if type(path) == "string" and path ~= "" then return { kind = "shared", path = path, edgeSize = 8 } end
end

function M:GetBorders()
    local choices = { { key = "none", label = "None" }, { key = "thin", label = "Play The Game Tools Thin" } }
    local seen = {}
    if self.library then
        for _, name in ipairs(self.library:List("border") or {}) do
            if type(name) == "string" and not seen[name] and self:GetBorder("media:" .. name) then
                seen[name] = true
                choices[#choices + 1] = { key = "media:" .. name, label = self:MediaLabel(name) }
            end
        end
    end
    return choices
end

function M:RefreshBorders()
    if InCombatLockdown() or UnitAffectingCombat("player") then self.borderPending = true; self.pending = true; return end
    self.borderPending = false
    self.borderRevision = self.borderRevision + 1
    for owner, callback in pairs(self.borderListeners) do callback(owner) end
end

-- Both predefined themes use the stock game font for the settings window.
-- (Lato stays registered as a SharedMedia display font, "PTG Lato".)
function M:ThemeFont(themeID, weight)
    return self.gameFont
end

function M:GetInterfaceFont(fallbackPath, scope, weight)
    local theme = addon.InterfaceTheme
    return self:ThemeFont(theme and theme.id, weight) or fallbackPath or GameFontHighlight:GetFont()
end

local InCombat=addon.Core.InCombat

function M:AttachLibrary()
    local library = LibStub and LibStub("LibSharedMedia-3.0", true)
    if library then
        for _, method in ipairs({ "List", "Fetch", "HashTable", "GetGlobal" }) do
            if type(library[method]) ~= "function" then return false end
        end
    end
    if not library or library == self.library then return false end
    if self.library and self.library.UnregisterCallback then
        self.library.UnregisterCallback(self, "LibSharedMedia_Registered")
        self.library.UnregisterCallback(self, "LibSharedMedia_SetGlobal")
    end
    self.library = library
    self:RegisterBundledMedia()
    self:RegisterProviderFonts()
    if library.RegisterCallback then
        library.RegisterCallback(self, "LibSharedMedia_Registered", "OnMediaRegistered")
        library.RegisterCallback(self, "LibSharedMedia_SetGlobal", "OnMediaRegistered")
    end
    return true
end

function M:GetFont(name)
    if name=="builtin:game" then return self.gameFont end
    if name=="builtin:chat" then return self.chatFont end
    if type(name) ~= "string" or name == "" or not self.library then return end
    -- Fetch may honor an LSM global override; prefer the exact registered entry.
    local media = self.library:HashTable("font")
    if not media or not media[name] then return end
    local path = self.library:GetGlobal("font") and media[name] or self.library:Fetch("font", name, true)
    if type(path) == "string" and path ~= "" then return path end
end

function M:GetFonts()
    local choices = {
        { key = "game", label = "Game font", path = self.gameFont },
        { key = "chat", label = "Chat font", path = self.chatFont },
    }
    local seen = {}
    if self.library then
        for _, name in ipairs(self.library:List("font") or {}) do
            local path = self:GetFont(name)
            if path and not seen[name] then
                seen[name] = true
                choices[#choices + 1] = { key = "media:" .. name, label = self:MediaLabel(name), path = path, media = name }
            end
        end
    end
    return choices
end

function M:GetGlobalFont()
    local name=self.library and self.library:GetGlobal("font")
    if type(name)=="string" then return self:GetFont(name) end
end
-- The default display font: Settings > Appearance > Font (globalMedia.font).
function M:DefaultDisplayFont()
    local key=self:GlobalStyle("font")
    if key=="chat" then return self.chatFont end
    local name=type(key)=="string" and key:match("^media:(.+)$")
    return (name and self:GetFont(name)) or self.gameFont
end
-- A display without a font choice of its own uses the default display font.
function M:GetDisplayFont(appearance, respectGlobal)
    if (appearance.fontMedia or "")=="" and appearance.font~="chat" then return self:DefaultDisplayFont() end
    return (respectGlobal and self:GetGlobalFont()) or self:GetFont(appearance.fontMedia or "")
        or (appearance.font == "chat" and self.chatFont or self.gameFont)
end
-- A display's single font key: "default" (Settings > Appearance > Font),
-- "game", "chat" or "media:<name>". A name no longer installed falls back to
-- the default display font.
function M:ResolveFontKey(key)
    if key == "game" then return self.gameFont end
    if key == "chat" then return self.chatFont end
    local name = type(key) == "string" and key:match("^media:(.+)$")
    return (name and self:GetFont(name)) or self:DefaultDisplayFont()
end
function M:IsFontKey(key)
    return key == "default" or key == "game" or key == "chat"
        or (type(key) == "string" and #key <= 256 and key:match("^media:.+") ~= nil)
end
-- Text outline styles offered by display settings pages, with their SetFont flags.
M.OUTLINES = {
    { id = "none", label = "None", flags = "" },
    { id = "outline", label = "Outline", flags = "OUTLINE" },
    { id = "thick", label = "Thick Outline", flags = "THICKOUTLINE" },
    { id = "monochrome", label = "Monochrome", flags = "MONOCHROME" },
    { id = "monoOutline", label = "Monochrome Outline", flags = "MONOCHROME,OUTLINE" },
}
function M:OutlineFlags(id)
    for _, outline in ipairs(self.OUTLINES) do if outline.id == id then return outline.flags end end
end
-- A display's own background or bar texture: "default" follows Settings >
-- Appearance > Texture; "flat" is plain; "media:" / "background:" are shared media.
function M:DisplayTexture(key, scope)
    if key == "flat" then return self.defaultStatusBar end
    if key == nil or key == "default" then return self:GetSurfaceTexture(scope) end
    return self:GetSurfaceTexture(scope, key)
end
function M:IsTextureKey(key)
    return key == "default" or key == "flat"
        or (type(key) == "string" and #key <= 256 and (key:match("^media:.+") or key:match("^background:.+")) ~= nil)
end
function M:IsBorderKey(key)
    return key == "default" or key == "none" or key == "thin"
        or (type(key) == "string" and #key <= 256 and key:match("^media:.+") ~= nil)
end

function M:ApplyInterfaceFont(region, spec)
    local preferred = self:GetInterfaceFont(spec.path,spec.scope,spec.weight)
    if not region:SetFont(preferred, spec.size, spec.flags) then
        region:SetFont(spec.path, spec.size, spec.flags)
    end
end

function M:BindInterfaceFont(region, fontObject, fontSize, scope, weight)
    local path, size, flags = fontObject:GetFont()
    local spec = { path = path, size = fontSize or size, flags = flags or "", scope = scope or self:FrameScope(region), weight = weight }
    self.regions[region] = spec
    self:ApplyInterfaceFont(region, spec)
end
function M:UnbindInterfaceFont(region) self.regions[region] = nil end

-- A shared-media font file can still be loading the first time it is used in
-- a game session; text set during that window stays blank until it is set
-- again. Re-apply the font and re-set the text of every bound FontString.
-- EditBoxes are skipped: re-setting their text would fire their handlers.
function M:RedrawInterfaceText()
    if InCombat() then return false end
    for region, spec in pairs(self.regions) do
        if region.GetObjectType and region:GetObjectType() == "FontString" then
            self:ApplyInterfaceFont(region, spec)
            local text = region:GetText()
            if type(text) == "string" and text ~= "" then region:SetText(""); region:SetText(text) end
        end
    end
    return true
end

-- Redraws shortly after a surface opens, and once more a second later, so a
-- font that finishes loading after the first pass is still picked up.
function M:ScheduleTextRedraw()
    if not (C_Timer and C_Timer.After) then return end
    self.redrawEpoch = (self.redrawEpoch or 0) + 1
    local epoch = self.redrawEpoch
    for _, delay in ipairs({ 0.2, 1 }) do
        C_Timer.After(delay, function()
            if self.redrawEpoch == epoch then self:RedrawInterfaceText() end
        end)
    end
end

function M:RefreshFonts()
    self:AttachLibrary()
    if InCombat() then self.pending = true; return end
    self.pending = false
    for region, spec in pairs(self.regions) do self:ApplyInterfaceFont(region, spec) end
    for owner, callback in pairs(self.fontListeners) do callback(owner) end
    if self.borderPending then self:RefreshBorders() end
    if self.statusbarPending then self:RefreshStatusBars() end
    if self.soundPending then self:RefreshSounds() end
end

function M:OnMediaRegistered(_, mediaType, name)
    self:RememberMedia(mediaType,name)
    if mediaType == "font" then self:RefreshFonts() end
    if mediaType == "border" then self:RefreshBorders() end
    if mediaType == "statusbar" then self:RefreshStatusBars() end
    if mediaType == "sound" then self:RefreshSounds() end
end

function M:Initialize()
    if self.events then return end
    local events = CreateFrame("Frame")
    events:RegisterEvent("ADDON_LOADED")
    events:SetScript("OnEvent", function()
        if self:AttachLibrary() then self:RefreshFonts(); self:RefreshBorders(); self:RefreshStatusBars(); self:RefreshSounds() end
        self:RegisterProviderFonts()
        self:DiscoverMedia()
        if addon.Positioning then addon.Positioning:Discover() end
    end)
    self.events = events
    self:RefreshFonts()
    self:RefreshBorders()
    self:RefreshStatusBars()
end

function M:GetSound(style)
    if style=="default" then return SOUNDKIT and SOUNDKIT.RAID_WARNING end
    if type(style)~="string" or style:sub(1,6)~="media:" or not self.library then return end
    local entries=self.library:HashTable("sound")
    if (issecretvalue and issecretvalue(entries)) or type(entries)~="table" or (issecrettable and issecrettable(entries))
        or (canaccesstable and not canaccesstable(entries)) then return end
    local value=entries and entries[style:sub(7)]
    if issecretvalue and issecretvalue(value) then return end
    if (type(value)=="string" and value~="") or (type(value)=="number" and value>0 and value<math.huge and value==math.floor(value)) then return value end
end
function M:GetSounds()
    local choices={{key="default",label="Blizzard Warning"}}
    if self.library then for _,name in ipairs(self.library:List("sound") or {}) do
        if type(name)=="string" and self:GetSound("media:"..name) then choices[#choices+1]={key="media:"..name,label=name} end
    end end
    return choices
end
function M:IsSoundKey(key)
    return key=="default" or (type(key)=="string" and #key<=256 and key:match("^media:.+")~=nil)
end
-- Plays a sound key: "default" is the stock raid warning sound kit, "media:"
-- a shared-media sound file. Forever's own interface calls PlaySound(kit)
-- without a channel (Blizzard_RaidWarning); the "Master" channel is asked for
-- first, as Buff Reminders does, and the plain call is the fallback. Returns
-- true when the client accepted one of them.
function M:PlaySoundKey(key)
    local sound=self:GetSound(key)
    if sound==nil then return false end
    local play=key=="default" and PlaySound or PlaySoundFile
    if type(play)~="function" then return false end
    return pcall(play,sound,"Master") or pcall(play,sound) or false
end
function M:RegisterSoundListener(owner,callback) self.soundListeners[owner]=callback end
function M:RefreshSounds()
    if InCombat() then self.soundPending=true;self.pending=true;return end
    self.soundPending=false
    for owner,callback in pairs(self.soundListeners) do callback(owner) end
end


-- Never use LSM:SetGlobal to change other addons' media.
function M:FrameScope(frame)
    while frame do
        if frame.ptgMediaScope then return frame.ptgMediaScope end
        frame=frame.GetParent and frame:GetParent()
    end
end
-- Displays share one default font and surface texture, chosen in Settings >
-- Appearance (globalMedia.font, globalMedia.texture; a display's own choice
-- still wins). The edge stays built in: globalMedia.border is kept, unread.
-- A saved name that is no longer installed falls back to the built-in one.
local BUILTIN_STYLE = { font = "game", texture = "default", border = "thin" }
function M:GlobalStyle(kind)
    local media = kind ~= "border" and addon.db and addon.db.globalMedia
    local value = media and media[kind]
    if type(value) == "string" and value ~= "" then return value end
    return BUILTIN_STYLE[kind]
end
-- Choices for the Settings pickers: { id, label } lists.
function M:GlobalFontChoices()
    local choices = {}
    for _, font in ipairs(self:GetFonts()) do choices[#choices + 1] = { id = font.key, label = font.label } end
    return choices
end
function M:GlobalTextureChoices()
    local choices = { { id = "default", label = "Default" } }
    local seen = {}
    if self.library then
        for _, kind in ipairs({ "statusbar", "background" }) do
            for _, name in ipairs(self.library:List(kind) or {}) do
                local id = (kind == "statusbar" and "media:" or "background:") .. name
                if type(name) == "string" and not seen[name] then
                    seen[name] = true
                    choices[#choices + 1] = { id = id, label = self:MediaLabel(name) }
                end
            end
        end
    end
    return choices
end
-- Saves a default display font or texture. Displays pick it up after a
-- reload, which the settings window offers through its reload banner.
function M:SetGlobalStyle(kind, value)
    assert(kind == "font" or kind == "texture", "Play The Game Tools: unknown display default.")
    local valid = kind == "font" and (value == "game" or value == "chat" or (type(value) == "string" and value:match("^media:.+")))
        or (kind == "texture" and (value == "default" or (type(value) == "string" and (value:match("^media:.+") or value:match("^background:.+")))))
    if not valid or #value > 256 then return false end
    addon.db.globalMedia[kind] = value
    addon.ReloadManager:Request("displayStyle", "Apply the new display font and texture.")
    return true
end

function M:GetSurfaceTexture(scope, key)
    key=key or self:GlobalStyle("texture") or "default"
    local kind,name=key:match("^([^:]+):(.+)$")
    kind=kind=="background" and "background" or "statusbar"
    if name and self.library then
        local entries=self.library:HashTable(kind)
        local path=entries and entries[name]
        if type(path)=="string" and path~="" then return path end
    end
    return self.defaultStatusBar
end
function M:PaintSurface(texture,color,alpha,scope)
    scope=scope or self:FrameScope(texture)
    if texture:SetTexture(self:GetSurfaceTexture(scope))==false then texture:SetTexture(self.defaultStatusBar) end
    texture:SetVertexColor(color[1],color[2],color[3],alpha or color[4] or 1)
end
function M:ApplyBackdrop(frame, backdrop, scope, preserveBackground)
    scope=scope or self:FrameScope(frame)
    local copy={};for k,v in pairs(backdrop) do copy[k]=v end
    local border=self:GetBorder(self:GlobalStyle("border")) or {kind="thin",edgeSize=1}
    copy.edgeFile=border.path or self.defaultStatusBar
    if border.kind=="none" then copy.edgeFile=nil end
    local thickness=backdrop.edgeSize
    if thickness==nil or thickness==1 then thickness=border.edgeSize or 1 end
    copy.edgeSize=math.max(1,math.min(thickness,12))
    if copy.insets then copy.insets={left=1,right=1,top=1,bottom=1} end
    -- Settings popups keep native theme artwork; displays take the built-in surface.
    if copy.bgFile and not preserveBackground then copy.bgFile=self:GetSurfaceTexture(scope) end
    frame:SetBackdrop(copy)
end
function M:RegisterBundledMedia()
    local library=self.library
    if not library or type(library.Register)~="function" then return end
    local fontPath="Interface\\AddOns\\PlayTheGameTools\\Media\\Fonts\\JetBrainsMono-Regular.ttf"
    local ok,known=pcall(C_UIFileAsset.IsKnownFile,fontPath)
    if ok and not (issecretvalue and issecretvalue(known)) and known==true then
        library:Register("font","PTG JetBrains Mono",fontPath)
    end
    local lato="Interface\\AddOns\\PlayTheGameTools\\Media\\Fonts\\Lato-Regular.ttf"
    local latoOK,latoKnown=pcall(C_UIFileAsset.IsKnownFile,lato)
    if latoOK and not (issecretvalue and issecretvalue(latoKnown)) and latoKnown==true then
        library:Register("font","PTG Lato",lato)
    end
    local base="Interface\\AddOns\\PlayTheGameTools\\Media\\SharedMedia\\"
    library:Register("border","PTG Clean",base.."PTG_Clean.tga")
    library:Register("statusbar","PTG Satin",base.."PTG_Satin.tga")
    library:Register("background","PTG Matte",base.."PTG_Matte.tga")
    for name,key in pairs({["PTG Graphite"]="Window",["PTG Raised"]="RaisedPanel",["PTG Inset"]="InsetPanel"}) do
        local path=self:GetTexture(key)
        library:Register("background",name,path)
        library:Register("statusbar",name,path)
    end
end

-- Reference only verified installed assets; never copy a provider's font file.
-- Respect an existing LSM registration, including one supplied by a media pack.
function M:RegisterProviderFonts()
    local library=self.library
    if not library or type(library.Register)~="function" or not (C_UIFileAsset and C_UIFileAsset.IsKnownFile) then return end
    local fonts=library:HashTable("font")
    if fonts and fonts.Expressway then return end
    for _,path in ipairs({
        "Interface\\AddOns\\EllesmereUI\\media\\fonts\\Expressway.TTF",
        "Interface\\AddOns\\AyijeUI\\Media\\Fonts\\Expressway.ttf",
    }) do
        local ok,known=pcall(C_UIFileAsset.IsKnownFile,path)
        if ok and not (issecretvalue and issecretvalue(known)) and known==true then
            library:Register("font","Expressway",path)
            return
        end
    end
end
