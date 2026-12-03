local addon = select(2, ...).addon
local W, T, G = addon.ConfigWidgets, addon.InterfaceTheme, addon.GlobalSettings
local M = addon.modules.optimizations

-- Utility > Optimizations: the three game tweaks, moved here from Settings >
-- Game with their saved values (globalOptions) and behavior unchanged, and the
-- chat shortcuts (/rl, /kb), each off until switched on.
local function Switch(page, label, key, keywords)
    local controls = page:Row(label, 44, keywords)
    local toggle = W.Button(controls, "", 44, 24, "toggle"); toggle:SetPoint("LEFT")
    toggle:SetScript("OnClick", function() G:SetOption(key, not G.db[key]); page:Refresh() end)
    page.refreshers[#page.refreshers + 1] = function() toggle:SetSelected(G.db[key] == true) end
    return toggle
end

function M:CreateConfigPage(parent)
    local page = W.Page(parent)
    page:Section("Game", nil, false)
    page.optimizationControls = {
        fastLoot = Switch(page, "Fast loot", "fastLoot", { "loot", "fast" }),
        hideErrors = Switch(page, "Hide red error text", "hideErrors", { "error", "errors", "red text" }),
    }
    local zoom = page:Row("Camera distance", 48, { "camera", "zoom", "distance" })
    page.refreshers[#page.refreshers + 1] = W.Slider(zoom, 1, 4, .1, function() return G.db.cameraZoom end,
        function(value) G:SetOption("cameraZoom", value) end, "x", { decimals = 1 })
    page.zoomSlider = zoom.slider
    -- Shown only when the client rejected Fast loot this session.
    local blocked = W.Label(page:Row("Fast loot", 40), "Stopped after the client rejected it; loot manually.", nil, 0, -4, 360, T.primary)
    blocked:GetParent().row.visibleWhen = function() return G.lootBlocked == true end
    page.fastLootNotice = blocked
    page:Section("Chat shortcuts", "Type these in chat. Another addon's command of the same name may answer instead.", false)
    page.shortcutControls = {
        slashReload = Switch(page, "/rl reloads the interface", "slashReload", { "reload", "rl", "slash", "chat", "shortcut" }),
        slashKeybind = Switch(page, "/kb opens Quick Keybind Mode", "slashKeybind", { "keybind", "kb", "key bindings", "slash", "chat", "shortcut" }),
    }
    -- Rows that appear or disappear on refresh.
    page.refreshers[#page.refreshers + 1] = function() page:Layout() end
    page:Finish()
    return page
end
