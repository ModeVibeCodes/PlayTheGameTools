local _,addon=...
-- Login lines and the "please update" notice. Addons cannot reach the
-- internet, so the newest release is learned from other Play The Game Tools
-- users in the guild or group: each client sends its own version once per
-- session over addon messages (C_ChatInfo, Forever ChatInfoDocumentation),
-- and a newer client answers an older one. The newest version heard is kept
-- account-wide in PTGToolsDB.versionCheck so the next login can say it at once.
local V={prefix="PTGTools",sent={},replied={},maxAge=14*86400,replyEvery=300}
addon.VersionCheck=V
local GROUPS={GUILD=true,PARTY=true,RAID=true}
local function Plain(v) return not (issecretvalue and issecretvalue(v)) end
local function Read(fn,...)
    if type(fn)~="function" then return end
    local ok,a,b=pcall(fn,...)
    if ok and Plain(a) and Plain(b) then return a,b end
end

-- "1.2.3", "v1.2.3-beta.4", "1.2.3-alpha2", "1.2.3-rc.1". Anything else is not a release.
function V.Parse(text)
    if not Plain(text) or type(text)~="string" or #text>32 then return end
    local a,b,c,rest=text:match("^v?(%d+)%.(%d+)%.(%d+)(.*)$")
    if not a then return end
    local rank,number=4,0
    if rest~="" then
        local tag,n=rest:match("^%-(%a+)%.?(%d*)$")
        rank=tag and ({alpha=1,beta=2,rc=3})[tag:lower()]
        if not rank then return end
        number=tonumber(n) or 0
    end
    local parts={tonumber(a),tonumber(b),tonumber(c),rank,number}
    for i=1,5 do if parts[i]>99999 then return end end
    return parts
end
-- -1, 0 or 1 like a<b, a==b, a>b; nil when either is not a release version.
function V.Compare(a,b)
    local x,y=V.Parse(a),V.Parse(b)
    if not x or not y then return end
    for i=1,5 do if x[i]~=y[i] then return x[i]<y[i] and -1 or 1 end end
    return 0
end

local function Now() local t=Read(time);return type(t)=="number" and t or nil end
function V:Installed() return V.Parse(addon.buildVersion) and addon.buildVersion or nil end
-- The newest version heard that is newer than this one, if heard recently.
-- A stale or already-installed entry is cleared; nothing else is touched.
function V:Newest()
    local root=addon.ProfileManager and addon.ProfileManager.root
    if type(root)~="table" or type(root.versionCheck)~="table" then return end
    local entry,installed,now=root.versionCheck,self:Installed(),Now()
    if not installed then return end
    local fresh=type(entry.seen)=="number" and now and now-entry.seen<=self.maxAge and entry.seen<=now+86400
    if not fresh or V.Compare(entry.version,installed)~=1 then root.versionCheck=nil;return end
    return entry.version
end
function V:Remember(version)
    local root=addon.ProfileManager and addon.ProfileManager.root
    local now=Now()
    if type(root)~="table" or not now then return end
    local known=self:Newest()
    if known and V.Compare(version,known)==-1 then return end
    root.versionCheck={version=version,seen=now}
end
function V:Notify(version)
    if self.announced and V.Compare(version,self.announced)~=1 then return end
    if addon:PrintNotice("- Please Update Addon for New Updates (v"..version.." available)","versionCheck:update") then
        self.announced=version
    end
end

-- Login: version, update notice when one is known, how to open the settings.
function V:Announce()
    addon:BuildIdentification()
    addon:PrintNotice("- v"..tostring(addon.buildVersion or "unknown"),"welcome")
    local newest=self:Newest()
    if newest and addon:PrintNotice("  - Please Update Addon for New Updates (v"..newest.." available)","versionCheck:login") then
        self.announced=newest
    end
    addon:PrintNotice("  - Use /PTG to open or click the Play The Game Tools button in the Escape menu","welcome:open")
    self:Start()
end

function V:Ready()
    if not addon.Feedback:Allowed() then return false end
    local locked=Read(C_ChatInfo and C_ChatInfo.InChatMessagingLockdown)
    return locked~=true and (locked==false or not (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown))
end
function V:Member(channel)
    if channel=="GUILD" then return Read(IsInGuild)==true end
    if channel=="RAID" then return Read(IsInRaid)==true end
    if channel=="PARTY" then return Read(IsInGroup)==true and Read(IsInRaid)~=true end
    return false
end
-- One addon message; true only when the client reports it was sent.
function V:Send(channel)
    local installed=self:Installed()
    local send=C_ChatInfo and C_ChatInfo.SendAddonMessage
    if not installed or not self.registered or type(send)~="function" or not self:Member(channel) or not self:Ready() then return false end
    local ok,result=pcall(send,self.prefix,"V1:"..installed,channel)
    local success=Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.Success
    return ok and Plain(result) and (result==true or result==0 or (success~=nil and result==success))
end
-- Once per session for each channel this character is in.
function V:Broadcast()
    for channel in pairs(GROUPS) do
        if not self.sent[channel] and self:Send(channel) then self.sent[channel]=true end
    end
end
function V:Receive(prefix,text,channel)
    if not Plain(prefix) or prefix~=self.prefix or not Plain(text) or type(text)~="string" or
        not Plain(channel) or type(channel)~="string" then return end
    local version=text:match("^V1:(%S+)$")
    local installed=self:Installed()
    local order=installed and version and V.Compare(version,installed)
    if order==1 then
        self:Remember(version)
        self:Notify(version)
    elseif order==-1 and GROUPS[channel] then
        -- An older client is listening: tell it once in a while, never per message.
        local now=GetTime()
        if (not self.replied[channel] or now-self.replied[channel]>=self.replyEvery) and self:Send(channel) then
            self.replied[channel]=now
        end
    end
end

function V:Start()
    if self.frame or not self:Installed() or not C_ChatInfo or type(C_ChatInfo.RegisterAddonMessagePrefix)~="function" then return end
    local ok,result=pcall(C_ChatInfo.RegisterAddonMessagePrefix,self.prefix)
    local done=Enum and Enum.RegisterAddonMessagePrefixResult and Enum.RegisterAddonMessagePrefixResult.Success
    -- AlreadyRegistered still delivers our messages.
    local already=Enum and Enum.RegisterAddonMessagePrefixResult and Enum.RegisterAddonMessagePrefixResult.DuplicatePrefix
    self.registered=ok and Plain(result) and (result==true or result==0 or (done~=nil and result==done) or (already~=nil and result==already))
    if not self.registered then return end
    local frame=CreateFrame("Frame")
    self.frame=frame
    for _,event in ipairs({"CHAT_MSG_ADDON","PLAYER_ENTERING_WORLD","PLAYER_GUILD_UPDATE","GROUP_JOINED","GROUP_LEFT"}) do frame:RegisterEvent(event) end
    frame:SetScript("OnEvent",function(_,event,...)
        if event=="CHAT_MSG_ADDON" then self:Receive(...);return end
        if event=="GROUP_LEFT" then self.sent.PARTY=nil;self.sent.RAID=nil;return end
        self:Broadcast()
    end)
    self:Broadcast()
end
