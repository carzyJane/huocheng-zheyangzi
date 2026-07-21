local UI = require("urhox-libs/UI")
local RegistrationData = require("data.RegistrationData")
local Theme = require("ui.Theme")

local GenderSelector = {}

function GenderSelector.Build(onChange)
    local buttons = {}
    local control = UI.Panel {
        flexGrow = 1,
        height = 36,
        flexDirection = "row",
        gap = 5,
    }

    local function Select(value, selectedIndex)
        for index, button in ipairs(buttons) do
            local active = index == selectedIndex
            local option = RegistrationData.Genders[index]
            button:SetText((active and "▣  " or "□  ") .. option.label)
            button:SetStyle({
                backgroundColor = { 0, 0, 0, 0 },
                hoverBackgroundColor = { 0, 0, 0, 0 },
                pressedBackgroundColor = { 0, 0, 0, 0 },
                textColor = active and Theme.header or Theme.text,
                borderWidth = 0,
            })
        end
        onChange(value)
    end

    for index, option in ipairs(RegistrationData.Genders) do
        local button = UI.Button {
            text = "□  " .. option.label,
            flexGrow = 1,
            height = 36,
            fontSize = 10,
            backgroundColor = { 0, 0, 0, 0 },
            hoverBackgroundColor = { 0, 0, 0, 0 },
            pressedBackgroundColor = { 0, 0, 0, 0 },
            textColor = Theme.text,
            borderWidth = 0,
            borderRadius = 0,
            onClick = function(self) Select(option.value, index) end,
        }
        table.insert(buttons, button)
        control:AddChild(button)
    end

    return control
end

return GenderSelector
