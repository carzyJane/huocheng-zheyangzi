local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local EconomyData = require("data.EconomyData")

local MoneyDisplay = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

function MoneyDisplay.Icon(size)
    size = size or 15
    return UI.Panel {
        width = size,
        height = size,
        flexShrink = 0,
        justifyContent = "center",
        alignItems = "center",
        backgroundImage = EconomyData.CurrencyIcon,
        backgroundFit = "contain",
        backgroundRepeat = "no-repeat",
        backgroundPosition = "center",
        pointerEvents = "none",
    }
end

function MoneyDisplay.AddIcon(size)
    size = size or 13
    return UI.Panel {
        width = size,
        height = size,
        flexShrink = 0,
        backgroundImage = "image/ui/money/add.png",
        backgroundFit = "contain",
        backgroundRepeat = "no-repeat",
        backgroundPosition = "center",
        pointerEvents = "none",
    }
end

function MoneyDisplay.Amount(value, props)
    props = props or {}
    local valueLabel = Label(tostring(value or 0), {
        fontSize = props.fontSize or 10,
        fontColor = props.fontColor or Theme.text,
        flexShrink = 0,
    })
    local children = {}
    if props.label then
        table.insert(children, Label(props.label, {
            fontSize = props.labelSize or props.fontSize or 10,
            fontColor = props.labelColor or props.fontColor or Theme.text,
            flexShrink = 0,
        }))
    end
    local showIcon = props.showIcon ~= false
        and (props.iconSize == nil or tonumber(props.iconSize) > 0)
    if showIcon then
        table.insert(children, MoneyDisplay.Icon(props.iconSize or 15))
    end
    table.insert(children, valueLabel)
    if props.showAddIcon then
        table.insert(children, MoneyDisplay.AddIcon(props.addIconSize or 13))
    end
    local view = UI.Panel {
        flexDirection = "row",
        alignItems = "center",
        justifyContent = props.justifyContent,
        gap = props.gap or 4,
        flexGrow = props.flexGrow,
        flexShrink = props.flexShrink == nil and 0 or props.flexShrink,
        pointerEvents = props.pointerEvents,
        children = children,
    }
    view._moneyValueLabel = valueLabel
    return view
end

function MoneyDisplay.Balance(value, props)
    props = props or {}
    props.label = props.label or (EconomyData.CurrencyName .. "余额")
    return MoneyDisplay.Amount(value, props)
end

function MoneyDisplay.SetValue(view, value)
    if view and view._moneyValueLabel then
        view._moneyValueLabel:SetText(tostring(value or 0))
    end
end

return MoneyDisplay
