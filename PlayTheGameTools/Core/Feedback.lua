local _,addon=...
local F={last={}}
addon.Feedback=F
local function Plain(v) return not (issecretvalue and issecretvalue(v)) end
-- Routine output is never deferred out of a restricted callback.
function F:Allowed(allowCombat)
    local ok,allowed=pcall(function()
        if allowCombat~=true and (InCombatLockdown() or UnitAffectingCombat("player")) then return false end
        local api,types=C_RestrictedActions,Enum and Enum.AddOnRestrictionType
        if api and type(api.GetAddOnRestrictionState)=="function" then
            if type(types)~="table" then return false end
            local inactive=Enum.AddOnRestrictionState and Enum.AddOnRestrictionState.Inactive
            if inactive==nil then return false end
            for _,kind in pairs(types) do
                if type(kind)=="number" then
                    local state=api.GetAddOnRestrictionState(kind)
                    if not Plain(state) or state~=inactive then return false end
                end
            end
        end
        return true
    end)
    return ok and allowed==true
end
function addon:PrintAction(message,key)
    if not F:Allowed() or not Plain(message) or type(message)~="string" or #message>240 then return false end
    local now=GetTime()
    key=key or message
    if not Plain(key) or type(key)~="string" then return false end
    if F.last[key] and now-F.last[key]<2 then return false end
    local sent=pcall(print,"|cff80ef80[Play The Game Tools]|r |cffdde3ed"..message:gsub("|","||").."|r")
    if sent then F.last[key]=now end
    return sent
end
-- Chat lines for actions the addon takes for the player ("PTG - Auto Repaired
-- (1g 20s)"): one distinct colour, the same combat/restriction gate and
-- two-second repeat guard as PrintAction. message is plain text (escaped
-- here); detail is appended in brackets and must come from FormatMoney or
-- numbers only, because its coin textures are kept as escape sequences.
local BRAND,TEXT="|cff50c8bd","|cffd9f2ee"
function addon:FormatMoney(copper)
    if not Plain(copper) or type(copper)~="number" or copper~=copper or copper<0 or copper>=2^53 then return end
    copper=math.floor(copper)
    if type(GetMoneyString)=="function" then
        local ok,text=pcall(GetMoneyString,copper,true)
        if ok and Plain(text) and type(text)=="string" and text~="" and #text<=200 then return text end
    end
    local gold,silver,rest=math.floor(copper/10000),math.floor(copper/100)%100,copper%100
    local parts={}
    if gold>0 then parts[#parts+1]=gold.."g" end
    if silver>0 then parts[#parts+1]=silver.."s" end
    if rest>0 or #parts==0 then parts[#parts+1]=rest.."c" end
    return table.concat(parts," ")
end
function F:Send(line,key)
    if not F:Allowed() or not Plain(key) or type(key)~="string" then return false end
    local now=GetTime()
    if F.last[key] and now-F.last[key]<2 then return false end
    local sent=pcall(print,line)
    if sent then F.last[key]=now end
    return sent
end
function addon:PrintAutomation(message,key,detail)
    if not Plain(message) or type(message)~="string" or #message>200 then return false end
    if detail~=nil and (not Plain(detail) or type(detail)~="string" or detail=="" or #detail>240) then detail=nil end
    local line=BRAND.."PTG -|r "..TEXT..message:gsub("|","||")..(detail and " ("..detail..")" or "").."|r"
    return F:Send(line,key or message)
end
-- Login lines: the addon name in the brand colour, then plain text.
function addon:PrintNotice(message,key)
    if not Plain(message) or type(message)~="string" or #message>240 then return false end
    return F:Send(BRAND.."Play The Game Tools|r "..TEXT..message:gsub("|","||").."|r",key or message)
end
