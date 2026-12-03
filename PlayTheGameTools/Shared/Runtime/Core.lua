local _, addon = ...

-- Small helpers every file can use instead of keeping its own copy. Forever
-- hides some values from addons in combat ("secret values"); anything read
-- from the game goes through IsPublic before it is compared or stored.
-- Loads right after Shared/Runtime/Edition.lua (which keeps its own check
-- because it runs first). Files alias what they need:
--     local Public, InCombat = addon.Core.IsPublic, addon.Core.InCombat
local Core = {}
addon.Core = Core

-- False for a secret value; true for every value an addon may read.
function Core.IsPublic(value)
    return not (issecretvalue and issecretvalue(value))
end

-- In combat lockdown, or the player is in combat.
function Core.InCombat()
    return InCombatLockdown() or UnitAffectingCombat("player")
end

-- A readable number within [low, high]; either bound may be omitted.
function Core.Number(value, low, high)
    return Core.IsPublic(value) and type(value) == "number" and value == value
        and value >= (low or -math.huge) and value <= (high or math.huge)
end

-- A readable, finite number.
function Core.Finite(value)
    return Core.IsPublic(value) and type(value) == "number" and value == value and math.abs(value) < math.huge
end

-- Calls fn when it is a function and returns its results, or nothing when it
-- is missing or raised an error. Results are returned as they are: check
-- each with IsPublic before use.
function Core.Call(fn, ...)
    if type(fn) ~= "function" then return end
    local results = { pcall(fn, ...) }
    if results[1] then return unpack(results, 2, table.maxn(results)) end
end

-- True only when fn returns a readable true.
function Core.Truthy(fn, ...)
    local value = Core.Call(fn, ...)
    return Core.IsPublic(value) and value == true
end
