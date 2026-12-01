"""Login lines and the update notice: version, how to open the settings, and
"Please Update Addon for New Updates" once a newer version is heard from
another Play The Game Tools user in the guild or group (addon messages), or
was heard in the last 14 days.

Mock only: real addon-message delivery, throttling and chat output need
in-game checks with two clients on different versions."""
from harness import load

SETUP = r'''
Enum=Enum or {}
Enum.SendAddonMessageResult={Success=0,NotInGuild=10}
Enum.RegisterAddonMessagePrefixResult={Success=0,DuplicatePrefix=1}
sent={};prefixes={};inGuild=true;locked=false;now=1800000000
C_ChatInfo={RegisterAddonMessagePrefix=function(p) prefixes[#prefixes+1]=p;return 0 end,
 InChatMessagingLockdown=function() return locked end,
 SendAddonMessage=function(prefix,text,channel)
  if channel=='GUILD' and not inGuild then return 10 end
  sent[#sent+1]=prefix..' '..text..' '..channel;return 0 end}
function IsInGuild() return inGuild end
function IsInGroup() return false end
function IsInRaid() return false end
function time() return now end
'''

lua, addon = load(before=SETUP)
lua.execute('''
    local V=addon.VersionCheck
    local function Said(text) for i=#messages,1,-1 do if messages[i]:find(text,1,true) then return messages[i] end end end
    local version=metadata.Version

    -- Version comparison: numeric parts, then alpha < beta < rc < release.
    assert(V.Compare('0.4.1','0.4.2')==-1 and V.Compare('0.10.0','0.9.9')==1 and V.Compare('v1.0.0','1.0.0')==0)
    assert(V.Compare('1.0.0-beta.2','1.0.0-beta.1')==1 and V.Compare('1.0.0-alpha.3','1.0.0-beta.1')==-1)
    assert(V.Compare('1.0.0-beta.9','1.0.0')==-1 and V.Compare('1.0.0-rc.1','1.0.0-beta.4')==1)
    assert(V.Compare('unknown','1.0.0')==nil and V.Compare('1.0','1.0.0')==nil and V.Compare('1.0.0-x|c','1.0.0')==nil)

    -- Login: version line, then how to open; no update line without news.
    assert(Said('Play The Game Tools|r |cffd9f2ee- v'..version..'|r'),'version line')
    assert(Said('Use /PTG to open or click the Play The Game Tools button in the Escape menu'),'how to open')
    assert(not Said('Please Update'),'nothing newer known yet')
    assert(prefixes[1]=='PTGTools','prefix registered')
    assert(#sent==1 and sent[1]=='PTGTools V1:'..version..' GUILD','own version sent to the guild once')
    FireEvent('PLAYER_ENTERING_WORLD');FireEvent('PLAYER_GUILD_UPDATE','player')
    assert(#sent==1,'once per session per channel')

    -- An older client hears back, at most every five minutes.
    FireEvent('CHAT_MSG_ADDON','PTGTools','V1:0.0.1','GUILD','Old-Realm')
    assert(#sent==2,'older client answered')
    FireEvent('CHAT_MSG_ADDON','PTGTools','V1:0.0.1','GUILD','Old-Realm')
    assert(#sent==2,'answers are throttled')
    FireEvent('CHAT_MSG_ADDON','PTGTools','V1:0.0.1','WHISPER','Old-Realm')
    assert(#sent==2,'whispers are not answered')

    -- Same, malformed or foreign messages change nothing.
    local printed=#messages
    FireEvent('CHAT_MSG_ADDON','PTGTools','V1:'..version,'GUILD','Same-Realm')
    FireEvent('CHAT_MSG_ADDON','PTGTools','V1:99.0.0|cffff0000','GUILD','Bad-Realm')
    FireEvent('CHAT_MSG_ADDON','OtherAddon','V1:99.0.0','GUILD','Other-Realm')
    assert(#messages==printed and PTGToolsDB.versionCheck==nil,'ignored')

    -- A newer client: one notice, remembered account-wide.
    FireEvent('CHAT_MSG_ADDON','PTGTools','V1:99.0.0','GUILD','New-Realm')
    assert(Said('Please Update Addon for New Updates (v99.0.0 available)'),'update notice')
    assert(PTGToolsDB.versionCheck.version=='99.0.0' and PTGToolsDB.versionCheck.seen==now,'remembered')
    printed=#messages;Advance(5)
    FireEvent('CHAT_MSG_ADDON','PTGTools','V1:99.0.0','GUILD','New-Realm')
    FireEvent('CHAT_MSG_ADDON','PTGTools','V1:98.0.0','GUILD','New-Realm')
    assert(#messages==printed and PTGToolsDB.versionCheck.version=='99.0.0','said once; an older newer one is not kept')

    -- Next login: the remembered version is said right after the version line.
    V.announced=nil;Advance(5);printed=#messages
    V:Announce()
    assert(messages[printed+2]:find('  - Please Update Addon for New Updates (v99.0.0 available)',1,true),'said at login')
    assert(#sent==2,'no second registration or broadcast')

    -- Older than 14 days: forgotten, not said.
    V.announced=nil;Advance(5);printed=#messages
    now=now+15*86400
    V:Announce()
    assert(not messages[printed+2]:find('Please Update',1,true) and PTGToolsDB.versionCheck==nil,'stale entry cleared')

    -- Chat lockdown or combat: nothing is sent.
    locked=true
    FireEvent('CHAT_MSG_ADDON','PTGTools','V1:0.0.1','GUILD','Old-Realm');Advance(400)
    FireEvent('CHAT_MSG_ADDON','PTGTools','V1:0.0.1','GUILD','Old-Realm')
    assert(#sent==2,'nothing sent in chat lockdown')
''')
print('version_check: ok')
