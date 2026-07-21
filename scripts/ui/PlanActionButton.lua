local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")

local PlanActionButton = {}

function PlanActionButton.Build(text, onClick, disabled)
    return UI.Button {
        text = text,
        width = "100%",
        height = 42,
        disabled = disabled or false,
        opacity = disabled and 0.55 or 1,
        backgroundColor = Theme.header,
        disabledBackgroundColor = Theme.header,
        hoverBackgroundColor = Theme.headerSecondary,
        pressedBackgroundColor = Theme.lineStrong,
        textColor = Theme.textOnDark,
        borderWidth = 1,
        borderColor = Theme.accent,
        borderRadius = 0,
        fontSize = 12,
        onClick = onClick,
    }
end

return PlanActionButton
