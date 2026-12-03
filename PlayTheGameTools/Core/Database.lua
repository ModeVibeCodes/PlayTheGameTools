local _, addon = ...

local SCHEMA_VERSION = 1
-- Defaults for the parts of the profile owned outside a module's own
-- Initialize. Unknown saved keys (older or retired features) are kept as is.
local defaults = {
    schemaVersion = SCHEMA_VERSION,
    developer = {},
    modules = {
        combatTimer = {
            enabled = false, position = { x = 0, y = -240, target = "screen", placement = "center" },
            appearance = {
                format = "plain", font = "game", fontMedia = "", fontSize = 20, outline = false,
                textColor = { 1, 1, 1 }, backgroundColor = { 28 / 255, 38 / 255, 53 / 255 },
                backgroundOpacity = 0.4, scale = 1,
            },
            locked = true, showOutOfCombat = false,
        },
        foreverAutomation = { enabled = false, autoLoot = false,
            autoAccept = true, autoTurnIn = true, bypassModifier = "shift",
            sellJunk = true, sellGrayEquipment = false, repair = true, maxRepairCostPercent = 35 },
    },
    window = { x = 0, y = 0, theme = "blizzard" },
    globalMedia = { font = "game", texture = "default", border = "thin", overrides = {} },
}

-- Fill missing keys only; retain unknown keys for future migrations.
local function ApplyDefaults(target, source, path)
    for key, value in pairs(source) do
        local keyPath = path .. "." .. key
        if type(value) == "table" then
            if target[key] == nil then
                target[key] = {}
            end
            assert(type(target[key]) == "table", keyPath .. " must be a table; settings were not reset.")
            ApplyDefaults(target[key], value, keyPath)
        elseif target[key] == nil then
            target[key] = value
        else
            assert(type(target[key]) == type(value), keyPath .. " has an invalid type; settings were not reset.")
        end
    end
end

-- Pure preparation on a detached candidate; profile migration publishes only
-- after this and module preference validation succeed.
function addon:PrepareDatabase(database)
    assert(type(database)=="table", "PTGToolsDB must be a table; settings were not reset.")
    local version=database.schemaVersion
    assert(version==nil or version==SCHEMA_VERSION,"Play The Game Tools: unsupported database version; settings were not reset.")
    ApplyDefaults(database,defaults,"PTGToolsDB")
    addon.GlobalSettings:Prepare(database)
    local function MediaKey(value, kind, inherit)
        assert(type(value)=="string" and #value<=256, "Invalid global media setting.")
        local builtins = kind=="font" and {game=true,chat=true} or kind=="border" and {thin=true,none=true} or {default=true}
        assert((inherit and value=="inherit") or builtins[value] or value:match("^media:.+")
            or (kind=="texture" and value:match("^background:.+")), "Invalid global media choice.")
    end
    for _,kind in ipairs({"font","texture","border"}) do MediaKey(database.globalMedia[kind],kind) end
    for id,override in pairs(database.globalMedia.overrides) do
        assert(type(id)=="string" and type(override)=="table", "Invalid module media override.")
        for _,kind in ipairs({"font","texture","border"}) do
            if override[kind]~=nil then MediaKey(override[kind],kind,true) end
        end
    end
    for _,key in ipairs({"x","y"}) do
        local value=database.window[key]
        assert(value==value and math.abs(value)<math.huge,"Play The Game Tools: invalid window position.")
    end
    return database
end
function addon:InitializeDatabase()
    -- One-time adoption of the pre-rename table. Players rename
    -- SavedVariables/ModeTools.lua to PlayTheGameTools.lua; the table is moved,
    -- never reset, and the legacy name is cleared only after it was adopted.
    if PTGToolsDB == nil and type(ModeToolsDB) == "table" then
        PTGToolsDB = ModeToolsDB
        ModeToolsDB = nil
    end
    if PTGToolsDB == nil then
        PTGToolsDB = {}
    end
    assert(type(PTGToolsDB) == "table", "PTGToolsDB must be a table; settings were not reset.")
    self.ProfileManager:Initialize(PTGToolsDB)
end
