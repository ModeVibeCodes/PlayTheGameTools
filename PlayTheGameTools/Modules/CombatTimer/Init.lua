local _, addon = ...

local timer = {
    title = "Combat Timer",
    category = "combat",
    description = "Player combat time. A fight already underway is timed from activation.",
    configDescription = "Displays elapsed time while you are in combat.",
    defaultEnabled = false,
    supportsAnchoring = true,
    searchAliases = { "timer", "combat time", "fight length" },
}
addon:RegisterModule("combatTimer", timer)

-- Sample states for the settings preview and Edit Mode (Shared/Placement/PreviewStates.lua).
addon.PreviewStates:Register("combatTimer",{
    states={{id="default",label="Normal Preview"},{id="running",label="Running Timer"},{id="inactive",label="Inactive Timer"},
        {id="idle",label="Out of Combat"}},previewAnimated="running",animated={running=true},
    sample=function(mode,elapsed)
        if mode=="running" then return 84+elapsed end
        if mode=="idle" then return 83 end
        return 0
    end,
})

-- Every appearance setting with its default. The first eight keys (and the
-- retired `format`) are also filled by Shared/Runtime/Database.lua with the
-- same values; the rest arrived with the settings page's appearance rows and
-- are filled here. Reset Appearance returns all of them to these values.
-- Defaults draw the timer exactly as it looked before the rows existed.
timer.APPEARANCE = {
    font = "game", fontMedia = "", fontSize = 20, outline = false,
    textColor = { 1, 1, 1 }, backgroundColor = { 28 / 255, 38 / 255, 53 / 255 },
    backgroundOpacity = 0.4, scale = 1,
    -- Text
    timeFormat = "mmss", brackets = "none", label = "none", labelText = "Combat", labelPosition = "before",
    outlineStyle = "auto", shadow = true, shadowColor = { 0, 0, 0 }, shadowOpacity = 1, shadowOffset = 1,
    textOpacity = 1, justify = "center",
    -- Out of combat
    idleColorEnabled = false, idleColor = { 0.62, 0.65, 0.7 }, idleText = "zero", holdAfterCombat = 0,
    -- Frame
    backgroundTexture = "default", borderStyle = "default", borderColor = { 1, 1, 1 }, borderOpacity = 1,
    borderSize = 0, sizeMode = "auto", width = 140, height = 36, strata = "MEDIUM",
}
-- Number settings: { minimum, maximum, step }. Saved values are rounded to the step.
timer.RANGES = {
    fontSize = { 8, 72, 1 }, scale = { 0.5, 2, 0.01 }, backgroundOpacity = { 0, 1, 0.01 },
    textOpacity = { 0.1, 1, 0.01 }, shadowOpacity = { 0, 1, 0.01 }, shadowOffset = { 1, 4, 1 },
    borderOpacity = { 0, 1, 0.01 }, borderSize = { 0, 12, 1 }, width = { 40, 600, 1 }, height = { 16, 200, 1 },
    holdAfterCombat = { 0, 60, 1 },
}
timer.CHOICES = {
    font = { game = true, chat = true },
    timeFormat = { mmss = true, mss = true, hmmss = true, mmsst = true, smart = true, seconds = true, secondsTenths = true },
    brackets = { none = true, round = true, square = true },
    label = { none = true, combat = true, custom = true },
    labelPosition = { before = true, after = true },
    outlineStyle = { auto = true, none = true, outline = true, thick = true, monochrome = true, monoOutline = true },
    justify = { left = true, center = true, right = true },
    idleText = { zero = true, last = true },
    sizeMode = { auto = true, fixed = true },
    strata = { BACKGROUND = true, LOW = true, MEDIUM = true, HIGH = true },
}
timer.BOOLEANS = { outline = true, shadow = true, idleColorEnabled = true }
timer.COLORS = { textColor = true, backgroundColor = true, shadowColor = true, idleColor = true, borderColor = true }
timer.LABEL_LIMIT = 24

local function Copy(value)
    return type(value) == "table" and { value[1], value[2], value[3] } or value
end
timer.CopyValue = Copy

-- Pure: fills appearance settings added after Database.lua's defaults. Older
-- saved keys are never changed.
function timer.FillAppearance(db)
    if type(db.appearance) ~= "table" then return end
    for key, value in pairs(timer.APPEARANCE) do
        if db.appearance[key] == nil then db.appearance[key] = Copy(value) end
    end
end
function timer.ValidateProfile(db) timer.FillAppearance(db) end

-- Saved settings check after the defaults template (Shared/Profiles/Validation.lua).
function timer.CheckProfile(db)
    local V,a=addon.ProfileValidation,db.appearance
    -- fontSize, scale and backgroundOpacity are checked with the other ranges below.
    V.Choice(a.format,{plain=true,round=true,square=true},"timer.format")
    for key,range in pairs(timer.RANGES) do V.Bounds(a[key],range[1],range[2],"combatTimer."..key) end
    for key,choices in pairs(timer.CHOICES) do V.Choice(a[key],choices,"combatTimer."..key) end
    for key in pairs(timer.BOOLEANS) do assert(type(a[key])=="boolean","Invalid setting: combatTimer."..key) end
    assert(type(a.fontMedia)=="string" and #a.fontMedia<=256,"Invalid setting: combatTimer.fontMedia")
    assert(type(a.labelText)=="string" and #a.labelText<=96,"Invalid setting: combatTimer.labelText")
    assert(addon.Media:IsTextureKey(a.backgroundTexture),"Invalid setting: combatTimer.backgroundTexture")
    assert(addon.Media:IsBorderKey(a.borderStyle),"Invalid setting: combatTimer.borderStyle")
    assert(addon.PositionManager:ValidatePosition(db.position,true),"Invalid timer position.")
end
