local _, addon = ...
local M = addon.ForeverAutomation
-- Independent implementation from inspected Forever contracts; no frame clicks,
-- popup manipulation, secure wrappers, timers or alternate action routes.
local modifiers = { shift = "IsShiftKeyDown", ctrl = "IsControlKeyDown", alt = "IsAltKeyDown" }
local function Plain(v) return not (issecretvalue and issecretvalue(v)) end
local function Read(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b, c, d, e = pcall(fn, ...)
    local function Public(v) if Plain(v) then return v end end
    if ok then return Public(a), Public(b), Public(c), Public(d), Public(e) end
end
local function Field(t, key)
    if not Plain(t) or type(t) ~= "table" then return end
    return Read(function() return t[key] end)
end
local function Number(v, low, high)
    return Plain(v) and type(v) == "number" and v == v and v >= low and v <= high and v == math.floor(v)
end
local function ID(v) return Number(v, 1, 2147483647) end
local function Log(name, id) return Read(C_QuestLog and C_QuestLog[name], id) end
local function Ordinary(id)
    return ID(id) and Log("IsRepeatableQuest", id) == false
end
local function Acceptable(id)
    return Ordinary(id) and Log("IsOnQuest", id) == false and Log("IsQuestFlaggedCompleted", id) == false
end
local function TurnInable(id)
    -- Completion itself is judged per page: the menu's complete flag, then
    -- IsQuestCompletable on the progress page. C_QuestLog.IsComplete is not
    -- required: objective-less delivery quests need not report it.
    return Ordinary(id) and Log("IsOnQuest", id) == true
end
local function NoPayment()
    -- Completions that cost money keep Blizzard's confirmation and stay manual.
    return Read(GetQuestMoneyToGet) == 0
end
local function InteractionEnded()
    local types = Enum and Enum.PlayerInteractionType
    local fn = C_PlayerInteractionManager and C_PlayerInteractionManager.IsInteractingWithNpcOfType
    if not types or types.Gossip == nil or types.QuestGiver == nil then return false end
    return Read(fn, types.Gossip) == false and Read(fn, types.QuestGiver) == false
end

local function Title(id)
    local title = Read(GetTitleText)
    if not (Plain(title) and type(title) == "string" and title ~= "" and #title <= 120) then
        title = Log("GetTitleForQuestID", id)
    end
    if Plain(title) and type(title) == "string" and title ~= "" and #title <= 120 then return title end
end
local function Grouped(n)
    local text = tostring(n)
    while true do
        local grouped, k = text:gsub("^(%d+)(%d%d%d)", "%1,%2")
        text = grouped
        if k == 0 then return text end
    end
end
-- Quests the addon itself accepted or turned in, until Blizzard confirms them
-- with QUEST_ACCEPTED / QUEST_TURNED_IN (Forever QuestLogDocumentation).
local CONFIRM_WAIT = 30
function M:ExpectQuest(kind, id)
    local now = Read(GetTime)
    if type(now) ~= "number" then return end
    self.questPending = self.questPending or { accept = {}, turnIn = {} }
    local list = self.questPending[kind]
    for key, entry in pairs(list) do if now - entry.at > CONFIRM_WAIT then list[key] = nil end end
    list[id] = { at = now, title = Title(id) }
end
function M:TakeQuest(kind, id)
    local list = self.questPending and self.questPending[kind]
    local entry = ID(id) and list and list[id]
    if not entry then return end
    list[id] = nil
    local now = Read(GetTime)
    if type(now) ~= "number" or now - entry.at > CONFIRM_WAIT then return end
    return entry.title or Log("GetTitleForQuestID", id) or ("quest " .. id)
end
function M:QuestConfirmed(event, id, xp, money)
    if event == "QUEST_ACCEPTED" then
        local title = self:TakeQuest("accept", id)
        if title then addon:PrintAutomation("Picked up (" .. title .. ")", "foreverQuestAccepted:" .. id) end
        return
    end
    local title = self:TakeQuest("turnIn", id)
    if not title then return end
    local gains = {}
    if Number(xp, 1, 2147483647) then gains[#gains + 1] = Grouped(xp) .. " XP" end
    if Number(money, 1, 9007199254740991) then gains[#gains + 1] = addon:FormatMoney(money) end
    addon:PrintAutomation("Turned in (" .. title .. ")", "foreverQuestTurnedIn:" .. id,
        #gains > 0 and table.concat(gains, ", ") or nil)
end

function M:SetModifier(value)
    if not Plain(value) or type(value) ~= "string" or not modifiers[value] then return false end
    self.db.bypassModifier = value
    if self.questSession then self.questSession.paused = true end
    if addon.RefreshConfig then addon:RefreshConfig() end
    return true
end

function M:QuestAction(key, id, fn, ...)
    local s = self.questSession
    if not s or s.paused or self.questBlocked or not self.active or type(fn) ~= "function" then return end
    local token = key .. ":" .. id
    if s.done[token] then return end
    if s.count >= 64 then s.paused = true; return end
    -- Mark before calling: native actions may synchronously dispatch another event.
    s.done[token] = true; s.count = s.count + 1
    local ok, result = pcall(fn, ...)
    if not ok or not Plain(result) or result == false then
        self.questBlocked = true
        self:ConfigureQuests()
    end
    -- Native quest functions commonly return nothing; an invocation is not proof
    -- of acceptance. Never retry or claim success from this result.
end

function M:QuestMenu(gossip)
    local active, available
    if gossip then
        active = Read(C_GossipInfo and C_GossipInfo.GetActiveQuests)
        available = Read(C_GossipInfo and C_GossipInfo.GetAvailableQuests)
    end
    local function Count(rows, fn)
        if not gossip then return Read(fn) end
        if not Plain(rows) or type(rows) ~= "table" then return end
        return Read(function() return #rows end)
    end
    local a, b = Count(active, GetNumActiveQuests), Count(available, GetNumAvailableQuests)
    if not Number(a, 0, 64) or not Number(b, 0, 64) then return end
    -- Visit one eligible entry per event; never select a scripted gossip option.
    if self.db.autoTurnIn == true then
        for i = 1, a do
            local id, complete, ignored
            if gossip then
                local row = Field(active, i)
                id, complete, ignored = Field(row, "questID"), Field(row, "isComplete"), Field(row, "isIgnored")
            else
                id = Read(GetActiveQuestID, i)
                local title; title, complete = Read(GetActiveTitle, i)
                ignored = false
            end
            if complete == true and ignored ~= true and TurnInable(id) then
                if not self.questSession.done["active:" .. id] then
                    self:QuestAction("active", id, gossip and C_GossipInfo.SelectActiveQuest or SelectActiveQuest, gossip and id or i)
                    return
                end
            end
        end
    end
    if self.db.autoAccept == true then
        for i = 1, b do
            local id, repeatable
            if gossip then
                local row = Field(available, i)
                id, repeatable = Field(row, "questID"), Field(row, "repeatable")
            else
                local trivial, frequency, legendary
                trivial, frequency, repeatable, legendary, id = Read(GetAvailableQuestInfo, i)
            end
            -- GossipQuestUIInfo.repeatable is nilable: absent means not repeatable.
            if repeatable ~= true and Acceptable(id) then
                if not self.questSession.done["available:" .. id] then
                    self:QuestAction("available", id, gossip and C_GossipInfo.SelectAvailableQuest or SelectAvailableQuest, gossip and id or i)
                    return
                end
            end
        end
    end
end

function M:QuestEvent(event, ...)
    -- Not a parameter beside "...": Lua 5.1's implicit vararg "arg" would shadow it.
    local arg = ...
    if not self.active or self.questBlocked then return end
    if event == "QUEST_ACCEPTED" or event == "QUEST_TURNED_IN" then self:QuestConfirmed(event, ...); return end
    if event == "PLAYER_ENTERING_WORLD" then self.questSession = nil; self.questUnknownInteraction = nil; return end
    -- QUEST_FINISHED can be a stage transition within the same conversation.
    if event == "QUEST_FINISHED" then return end
    if event == "GOSSIP_CLOSED" or event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then
        if event == "GOSSIP_CLOSED" and (not Plain(arg) or arg ~= false) then return end
        if InteractionEnded() then self.questSession = nil; self.questUnknownInteraction = nil end
        return
    end
    local guid = Read(UnitGUID, "npc")
    if type(guid) ~= "string" or not (guid:match("^Creature%-%w") or guid:match("^Vehicle%-%w")) then
        self.questUnknownInteraction = true
        return
    end
    if not self.questSession or self.questSession.guid ~= guid then
        self.questSession = { guid = guid, done = {}, count = 0, paused = self.questUnknownInteraction }
    end
    local s = self.questSession
    local name = Plain(self.db.bypassModifier) and modifiers[self.db.bypassModifier]
    -- Unknown key/combat state is manual too. Bypass persists through all stages.
    if not name or Read(_G[name]) ~= false or Read(InCombatLockdown) ~= false or
        Read(UnitAffectingCombat, "player") ~= false or not addon.Feedback:Allowed() then s.paused = true end
    if s.paused then return end
    if event == "QUEST_GREETING" or event == "GOSSIP_SHOW" then self:QuestMenu(event == "GOSSIP_SHOW"); return end
    local id = Read(GetQuestID)
    if not Ordinary(id) then return end
    if event == "QUEST_DETAIL" and self.db.autoAccept == true then
        if not Plain(arg) or (arg ~= nil and arg ~= 0) then return end
        -- Same exclusions as Blizzard's QuestFrame: map/area-trigger/auto-accept
        -- offers have their own flow and PvP quests ask for confirmation.
        if Read(QuestIsFromAdventureMap) == true or Read(QuestIsFromAreaTrigger) == true or
            Read(QuestGetAutoAccept) == true or Read(QuestFlagsPVP) == true then return end
        if Acceptable(id) and not self.questSession.done["accept:" .. id] then
            -- Noted first: the confirmation may arrive before AcceptQuest returns.
            self:ExpectQuest("accept", id)
            self:QuestAction("accept", id, AcceptQuest)
        end
    elseif self.db.autoTurnIn == true and TurnInable(id) and NoPayment() then
        -- Item and currency hand-ins continue too: the client only reports the
        -- progress page completable once everything required is carried.
        if event == "QUEST_PROGRESS" and Read(IsQuestCompletable) == true then
            self:QuestAction("progress", id, CompleteQuest)
        elseif event == "QUEST_COMPLETE" then
            local choices = Read(GetNumQuestChoices)
            if Number(choices, 0, 1) and not self.questSession.done["reward:" .. id] then
                self:ExpectQuest("turnIn", id)
                self:QuestAction("reward", id, GetQuestReward, choices)
            end
        end
    end
end

function M:ConfigureQuests()
    local enabled = self.active and not self.questBlocked and (self.db.autoAccept == true or self.db.autoTurnIn == true)
    if not enabled then
        if self.questFrame then self.questFrame:UnregisterAllEvents(); self.questFrame:SetScript("OnEvent", nil) end
        self.questSession = nil
        self.questUnknownInteraction = nil
        return
    end
    if not self.questFrame then self.questFrame = CreateFrame("Frame") end
    self.questFrame:UnregisterAllEvents()
    self.questFrame:SetScript("OnEvent", function(_, event, ...) self:QuestEvent(event, ...) end)
    for _, event in ipairs({"QUEST_GREETING", "GOSSIP_SHOW", "QUEST_FINISHED", "GOSSIP_CLOSED",
        "PLAYER_INTERACTION_MANAGER_FRAME_HIDE", "PLAYER_ENTERING_WORLD"}) do self.questFrame:RegisterEvent(event) end
    if self.db.autoAccept == true then self.questFrame:RegisterEvent("QUEST_DETAIL"); self.questFrame:RegisterEvent("QUEST_ACCEPTED") end
    if self.db.autoTurnIn == true then
        for _, event in ipairs({"QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_TURNED_IN"}) do self.questFrame:RegisterEvent(event) end
    end
end
