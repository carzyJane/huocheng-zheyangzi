local UI = require("urhox-libs/UI")
local RegistrationData = require("data.RegistrationData")
local Theme = require("ui.Theme")

local GenderSelector = {}

function GenderSelector.Build(onChange)
    local buttons = {}
    local control = UI.Panel {
        width = "100%",
        height = 36,
        flexDirection = "row",
        gap = 5,
    }

    local function Select(value, selectedIndex)
        for index, button in ipairs(buttons) do
            local active = index == selectedIndex
            local option = RegistrationData.Genders[index]
            button:SetText(option.label)
            button:SetStyle({
                backgroundColor = active and Theme.headerSecondary or Theme.surface,
                hoverBackgroundColor = active and Theme.headerSecondary or Theme.surfaceRaised,
                pressedBackgroundColor = active and Theme.header or Theme.surfaceMuted,
                textColor = active and Theme.textOnDark or Theme.text,
                borderColor = active and Theme.accentDark or Theme.line,
                borderWidth = 1,
            })
        end
        onChange(value)
    end

    for index, option in ipairs(RegistrationData.Genders) do
        local button = UI.Button {
            text = option.label,
            flexGrow = 1,
            height = 36,
            fontSize = 10,
            backgroundColor = Theme.surface,
            hoverBackgroundColor = Theme.surfaceRaised,
            pressedBackgroundColor = Theme.surfaceMuted,
            textColor = Theme.text,
            borderWidth = 1,
            borderColor = Theme.line,
            borderRadius = 0,
            onClick = function(self) Select(option.value, index) end,
        }
        table.insert(buttons, button)
        control:AddChild(button)
    end

    local function SetValue(value)
        for index, option in ipairs(RegistrationData.Genders) do
            if option.value == value then
                Select(value, index)
                return
            end
        end
    end

    return control, SetValue
end

return GenderSelector
