local _, addon = ...

-- Small interface animations for the settings window: one OnUpdate driver
-- that runs only while something is moving. Each tween calls its update with
-- a 0..1 progress (already eased) and finishes at exactly 1, so the end state
-- never depends on frame timing. With Settings > Appearance > Animations off
-- (window.animations == false) every tween jumps straight to its end.
-- Nothing here touches protected frames; it is safe in combat.
local Motion = { tweens = {}, active = 0 }
addon.Motion = Motion

-- Ease-out curves: quick start, soft landing. Quint matches the design's
-- cubic-bezier(.16,1,.3,1) closely enough at these durations.
function Motion.OutCubic(t) t = 1 - t; return 1 - t * t * t end
function Motion.OutQuint(t) t = 1 - t; return 1 - t * t * t * t * t end
function Motion.Linear(t) return t end

function addon:AnimationsEnabled()
    local window = self.db and self.db.window
    return not (window and window.animations == false)
end

local function Clock() return GetTime and GetTime() or 0 end

local driver
local function Step()
    local now, finished = Clock(), {}
    for key, tween in pairs(Motion.tweens) do
        local elapsed = now - tween.start - tween.delay
        if elapsed >= 0 then
            local t = tween.duration > 0 and math.min(1, elapsed / tween.duration) or 1
            tween.update(tween.ease(t), t)
            if t >= 1 then finished[#finished + 1] = key end
        end
    end
    -- Done callbacks may start new tweens, so they run after the walk.
    for _, key in ipairs(finished) do
        local tween = Motion.tweens[key]
        Motion.tweens[key] = nil
        if tween and tween.done then tween.done() end
    end
    if next(Motion.tweens) == nil and driver then driver:SetScript("OnUpdate", nil) end
end

-- Starts (or restarts) the tween named key. A restart finishes the old one
-- first, so a second click lands it at its end rather than leaving it halfway.
function Motion:Start(key, spec)
    local old = self.tweens[key]
    if old then
        self.tweens[key] = nil
        old.update(1, 1)
        if old.done then old.done() end
    end
    if not addon:AnimationsEnabled() or (spec.duration or 0) <= 0 then
        spec.update(1, 1)
        if spec.done then spec.done() end
        return
    end
    self.tweens[key] = { start = Clock(), delay = spec.delay or 0, duration = spec.duration,
        ease = spec.ease or Motion.OutCubic, update = spec.update, done = spec.done }
    spec.update(0, 0)
    if not driver then driver = CreateFrame("Frame") end
    driver:SetScript("OnUpdate", Step)
end

-- Ends the named tween (or every tween) at its final state.
function Motion:Finish(key)
    if key == nil then
        for name in pairs(self.tweens) do self:Finish(name) end
        return
    end
    local tween = self.tweens[key]
    if not tween then return end
    self.tweens[key] = nil
    tween.update(1, 1)
    if tween.done then tween.done() end
end

function Motion:Running(key) return self.tweens[key] ~= nil end

-- Testing and frame-rate independent stepping: advances every running tween.
function Motion:Advance() Step() end
