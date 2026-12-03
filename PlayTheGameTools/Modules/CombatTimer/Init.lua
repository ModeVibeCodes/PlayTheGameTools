local _, addon = ...

local timer = {
    title = "Combat Timer",
    category = "combat",
    description = "Player combat time. A fight already underway is timed from activation.",
    configDescription = "Displays elapsed time while you are in combat.",
    defaultEnabled = false,
    supportsAnchoring = true,
}
addon:RegisterModule("combatTimer", timer)

-- Sample states for the settings preview and Edit Mode (Shared/Placement/PreviewStates.lua).
addon.PreviewStates:Register("combatTimer",{
    states={{id="default",label="Normal Preview"},{id="running",label="Running Timer"},{id="inactive",label="Inactive Timer"}},previewAnimated="running",animated={running=true},
    sample=function(mode,elapsed) return mode=="running" and math.floor(84+elapsed) or 0 end,
})

-- Saved settings check after the defaults template (Shared/Profiles/Validation.lua).
function timer.CheckProfile(db)
    local V,a=addon.ProfileValidation,db.appearance
    V.Bounds(a.fontSize,10,48,"combatTimer.fontSize")
    V.Bounds(a.scale,0.5,2,"combatTimer.scale");V.Bounds(a.backgroundOpacity,0,1,"combatTimer.backgroundOpacity")
    V.Choice(a.font,{game=true,chat=true},"combatTimer.font")
    V.Choice(a.format,{plain=true,round=true,square=true},"timer.format")
    assert(addon.PositionManager:ValidatePosition(db.position,true),"Invalid timer position.")
end
