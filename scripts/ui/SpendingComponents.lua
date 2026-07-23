local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")

local SpendingComponents = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

function SpendingComponents.ShopEntryButton(props)
    local centerChildren = {
        Label(props.title, { fontSize = 13, fontWeight = "bold" }),
        Label(props.subtitle, {
            fontSize = 9,
            fontColor = Theme.muted,
            whiteSpace = "normal",
            maxLines = 2,
        }),
    }
    if props.status then
        table.insert(centerChildren, UI.Panel {
            alignSelf = "flex-start",
            paddingHorizontal = 6,
            paddingVertical = 2,
            borderWidth = 1,
            borderColor = props.statusColor or Theme.accentDark,
            borderRadius = 2,
            backgroundColor = props.statusBackground or Theme.accentSoft,
            children = {
                Label(props.status, {
                    fontSize = 8,
                    fontColor = props.statusColor or Theme.accentDark,
                }),
            },
        })
    end
    return UI.Button {
        width = "100%",
        height = "auto",
        minHeight = 66,
        paddingHorizontal = 12,
        paddingVertical = 10,
        flexDirection = "row",
        alignItems = "center",
        gap = 10,
        borderWidth = 1,
        borderColor = Theme.line,
        borderRadius = 3,
        backgroundColor = Theme.surface,
        hoverBackgroundColor = Theme.surfaceRaised,
        pressedBackgroundColor = Theme.backgroundSecondary,
        onClick = props.onClick,
        children = {
            UI.Panel {
                width = 34,
                height = 34,
                flexShrink = 0,
                justifyContent = "center",
                alignItems = "center",
                backgroundColor = Theme.header,
                borderRadius = 2,
                children = {
                    Label(props.icon, { fontSize = 15, fontColor = Theme.accent }),
                },
            },
            UI.Panel {
                flexGrow = 1,
                flexShrink = 1,
                minWidth = 0,
                gap = 3,
                children = centerChildren,
            },
            Label("→", { fontSize = 16, fontColor = Theme.lineStrong, flexShrink = 0 }),
        },
    }
end

function SpendingComponents.SpendingSection(props)
    local children = {
        UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            gap = 6,
            children = {
                Label("消费入口", { fontSize = 16, fontWeight = "bold", flexShrink = 0 }),
                Label("今天怎么办 / 以后少遭一点罪", {
                    flexGrow = 1,
                    minWidth = 0,
                    fontSize = 8,
                    fontColor = Theme.disabled,
                    textAlign = "center",
                    maxLines = 1,
                }),
                props.balanceLabel,
            },
        },
    }
    for _, entry in ipairs(props.entries or {}) do
        table.insert(children, SpendingComponents.ShopEntryButton(entry))
    end
    for _, extra in ipairs(props.extraChildren or {}) do table.insert(children, extra) end
    return UI.Panel {
        width = "100%",
        gap = 8,
        backgroundColor = Theme.background,
        children = children,
    }
end

return SpendingComponents
