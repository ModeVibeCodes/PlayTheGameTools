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
