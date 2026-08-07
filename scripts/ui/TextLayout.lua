local UI = require("urhox-libs/UI")

local TextLayout = {}

function TextLayout.EstimateMinHeight(text, options)
    options = options or {}
    local value = tostring(text or "")
    local fontSize = options.fontSize or 11
    local lineHeight = options.lineHeight or 1.4
    local availableWidth = math.max(1, options.availableWidth or 240)
    local renderedFontSize = UI.Theme.FontSize(fontSize)
    local totalLines = 0

    for segment in (value .. "\n"):gmatch("(.-)\n") do
        local measuredWidth = UI.MeasureTextWidth(
            segment,
            renderedFontSize,
            UI.Theme.FontFace(nil, options.fontWeight or "normal")
        )
        if not measuredWidth or measuredWidth <= 0 then
            measuredWidth = (utf8.len(segment) or 0) * renderedFontSize
        end
        totalLines = totalLines + math.max(1, math.ceil(
            measuredWidth / math.max(1, availableWidth - (options.safetyWidth or 8))
        ))
    end

    totalLines = math.max(options.minLines or 1, totalLines)
    return math.ceil(totalLines * renderedFontSize * lineHeight)
        + (options.extraHeight or 6)
end

return TextLayout
