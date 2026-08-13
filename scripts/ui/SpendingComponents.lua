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
    local statusLabel = Label(props.status or "", {
        fontSize = 8,
        fontColor = props.statusColor or Theme.accentDark,
    })
    local statusPanel = UI.Panel {
        visible = props.status ~= nil,
        alignSelf = "flex-start",
        paddingHorizontal = 6,
        paddingVertical = 2,
        borderWidth = 1,
        borderColor = props.statusColor or Theme.accentDark,
        borderRadius = 2,
        backgroundColor = props.statusBackground or Theme.accentSoft,
        children = { statusLabel },
    }
    local centerChildren = {
        Label(props.title, { fontSize = 13, fontWeight = "bold" }),
        Label(props.subtitle, {
            fontSize = 9,
            fontColor = Theme.muted,
            whiteSpace = "normal",
            maxLines = 2,
        }),
    }
    table.insert(centerChildren, statusPanel)
    local button = UI.Button {
        id = props.id,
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
                backgroundImage = props.iconPath,
                backgroundFit = props.iconPath and "contain" or nil,
                borderRadius = 2,
                children = props.iconPath and {} or {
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
    function button:SetEntryStatus(status, color, backgroundColor)
        statusLabel:SetText(status or "")
        local resolvedColor = color or Theme.accentDark
        statusLabel:SetStyle({ fontColor = resolvedColor })
        statusPanel:SetStyle({
            borderColor = resolvedColor,
            backgroundColor = backgroundColor or Theme.accentSoft,
        })
        statusPanel:SetVisible(status ~= nil)
    end
    return button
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
        local entryButton = SpendingComponents.ShopEntryButton(entry)
        if props.entryRefs and entry.id then props.entryRefs[entry.id] = entryButton end
        table.insert(children, entryButton)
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
