local _, addon = ...
local D = {}
addon.CombatTimerDisplay = D

-- Presentation only: no clock, events, enable state or position persistence.
-- The live timer and the settings preview both draw through Apply and Text.
-- The retired appearance.format (square/round brackets) may remain in older
-- profiles; it is not read. Brackets are the separate `brackets` setting.

-- Choices offered on the settings page, in order.
D.FORMATS = {
    { id = "mmss", label = "Minutes and Seconds (01:23)" },
    { id = "mss", label = "Short Minutes (1:23)" },
    { id = "hmmss", label = "Hours, Minutes, Seconds (0:01:23)" },
    { id = "mmsst", label = "With Tenths (01:23.4)" },
    { id = "smart", label = "Tenths Under a Minute (23.4, then 1:23)" },
    { id = "seconds", label = "Seconds (83)" },
    { id = "secondsTenths", label = "Seconds with Tenths (83.4)" },
}
D.BRACKETS = { { id = "none", label = "None" }, { id = "round", label = "Round (01:23)" }, { id = "square", label = "Square [01:23]" } }
D.LABELS = { { id = "none", label = "None" }, { id = "combat", label = "Combat" }, { id = "custom", label = "Custom Text" } }
D.LABEL_POSITIONS = { { id = "before", label = "Before the Time" }, { id = "after", label = "After the Time" } }
D.JUSTIFY = { { id = "left", label = "Left" }, { id = "center", label = "Center" }, { id = "right", label = "Right" } }
D.IDLE_TEXT = { { id = "zero", label = "Zero (00:00)" }, { id = "last", label = "Last Fight's Time" } }
D.SIZE_MODES = { { id = "auto", label = "Fit the Text Size" }, { id = "fixed", label = "Fixed Width and Height" } }
D.STRATA = { { id = "BACKGROUND", label = "Background" }, { id = "LOW", label = "Low" }, { id = "MEDIUM", label = "Medium" }, { id = "HIGH", label = "High" } }
local TENTHS = { mmsst = true, smart = true, secondsTenths = true }

function D.UsesTenths(appearance) return appearance ~= nil and TENTHS[appearance.timeFormat] == true end

-- seconds may carry a fraction; formats without tenths show whole seconds.
function D.Format(seconds, appearance)
    seconds = math.max(0, tonumber(seconds) or 0)
    local whole = math.floor(seconds)
    local tenth = math.min(9, math.floor((seconds - whole) * 10 + 1e-6))
    local minutes, rest = math.floor(whole / 60), whole % 60
    local format = appearance and appearance.timeFormat or "mmss"
    if format == "mss" then return string.format("%d:%02d", minutes, rest) end
    if format == "hmmss" then return string.format("%d:%02d:%02d", math.floor(whole / 3600), minutes % 60, rest) end
    if format == "mmsst" then return string.format("%02d:%02d.%d", minutes, rest, tenth) end
    if format == "smart" then
        if whole < 60 then return string.format("%d.%d", rest, tenth) end
        return string.format("%d:%02d", minutes, rest)
    end
    if format == "seconds" then return tostring(whole) end
    if format == "secondsTenths" then return string.format("%d.%d", whole, tenth) end
    return string.format("%02d:%02d", minutes, rest)
end

-- Custom label text without escape sequences or control characters.
function D.CleanLabel(text)
    if type(text) ~= "string" then return "" end
    text = text:gsub("|", ""):gsub("%c", "")
    return text:match("^%s*(.-)%s*$") or ""
end

function D.Label(appearance)
    if appearance.label == "combat" then return "Combat" end
    if appearance.label == "custom" then
        local text = D.CleanLabel(appearance.labelText)
        if text ~= "" then return text end
    end
end

-- The full text: time, brackets, then the label before or after it.
function D.Text(seconds, appearance)
    local text = D.Format(seconds, appearance)
    if appearance.brackets == "round" then text = "(" .. text .. ")"
    elseif appearance.brackets == "square" then text = "[" .. text .. "]" end
    local label = D.Label(appearance)
    if label then text = appearance.labelPosition == "after" and (text .. " " .. label) or (label .. " " .. text) end
    return text
end

-- "auto" keeps following the older outline switch until a style is picked.
function D.Outline(appearance)
    local style = appearance.outlineStyle
    if style == "auto" or not addon.Media:OutlineFlags(style) then style = appearance.outline and "outline" or "none" end
    return style
end

-- Fit the text size: the original width rule, widened for a label.
function D.Size(appearance)
    if appearance.sizeMode == "fixed" then return appearance.width, appearance.height end
    local width = math.max(96, appearance.fontSize * 7)
    local label = D.Label(appearance)
    if label then width = width + math.ceil((#label + 1) * appearance.fontSize * 0.6) end
    if appearance.timeFormat == "hmmss" then width = width + appearance.fontSize end
    return width, appearance.fontSize + 16
end

function D.TextColor(appearance, idle)
    if idle and appearance.idleColorEnabled then return appearance.idleColor end
    return appearance.textColor
end

-- layout=false repaints only (colors, background, border): safe in combat.
-- idle: the timer is not counting a fight (out of combat, held, or sampled idle).
function D.Apply(view, appearance, layout, idle)
    local a = appearance
    if layout ~= false then
        local flags = addon.Media:OutlineFlags(D.Outline(a)) or ""
        local path = addon.Media:GetDisplayFont(a)
        if not view.text:SetFont(path, a.fontSize, flags) then
            view.text:SetFont(GameFontHighlight:GetFont(), a.fontSize, flags)
        end
        local width, height = D.Size(a)
        view.frame:SetSize(width, height)
        view.frame:SetScale(a.scale)
        view.text:ClearAllPoints()
        if a.justify == "left" then view.text:SetPoint("LEFT", view.frame, "LEFT", 8, 0); view.text:SetJustifyH("LEFT")
        elseif a.justify == "right" then view.text:SetPoint("RIGHT", view.frame, "RIGHT", -8, 0); view.text:SetJustifyH("RIGHT")
        else view.text:SetPoint("CENTER", view.frame, "CENTER", 0, 0); view.text:SetJustifyH("CENTER") end
    end
    if a.shadow then
        view.text:SetShadowColor(a.shadowColor[1], a.shadowColor[2], a.shadowColor[3], a.shadowOpacity)
        view.text:SetShadowOffset(a.shadowOffset, -a.shadowOffset)
    else
        view.text:SetShadowOffset(0, 0)
    end
    local color = D.TextColor(a, idle)
    view.text:SetTextColor(color[1], color[2], color[3], a.textOpacity)
    if view.background:SetTexture(addon.Media:DisplayTexture(a.backgroundTexture, "combatTimer")) == false then
        view.background:SetTexture(addon.Media.defaultStatusBar)
    end
    view.background:SetVertexColor(a.backgroundColor[1], a.backgroundColor[2], a.backgroundColor[3], a.backgroundOpacity)
    if not view.globalBorder then view.globalBorder={};addon.Border.Create(view.globalBorder,view.frame) end
    local border = a.borderStyle
    if border == "default" then border = addon.Media:GlobalStyle("border","combatTimer") end
    if a.layoutBackground == false then border = "none" end
    addon.Border.Apply(view.globalBorder,{borderStyle=border,borderColor=a.borderColor,borderOpacity=a.borderOpacity,
        borderSize=a.borderSize>0 and a.borderSize or nil,inset=true})
    addon.Border.Render(view.globalBorder)
end
