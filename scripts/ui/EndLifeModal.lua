local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")

local EndLifeModal = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

function EndLifeModal.Build(onConfirm)
    local modal = UI.Modal {
        title = "结束这一生",
        size = "sm",
        isOpen = false,
        closeOnOverlay = false,
        closeOnEscape = true,
        showCloseButton = false,
        borderRadius = 0,
        borderWidth = 2,
        borderColor = Theme.lineStrong,
        headerBgColor = Theme.backgroundSecondary,
        headerStripeColor = Theme.danger,
        headerStripeHeight = 3,
        titleTextColor = Theme.danger,
        contentPadding = { 18, 20, 16, 20 },
        contentGap = 12,
        children = {
            Label("你决定不再继续往后走。", {
                width = "100%", fontSize = 16, fontWeight = "bold",
                whiteSpace = "normal", wordBreak = "break-word",
            }),
            Label("这一生将停在这里，并生成最终报告。", {
                width = "100%", fontSize = 11, lineHeight = 1.5,
                whiteSpace = "normal", wordBreak = "break-word",
            }),
        },
    }

    modal:SetFooter(UI.Panel {
        width = "100%",
        flexDirection = "row",
        justifyContent = "flex-end",
        gap = 8,
        children = {
            UI.Button {
                text = "再活一阵",
                width = 112, height = 38, fontSize = 10,
                backgroundColor = Theme.surface,
                hoverBackgroundColor = Theme.surfaceRaised,
                pressedBackgroundColor = Theme.surfaceMuted,
                textColor = Theme.text,
                borderWidth = 1, borderColor = Theme.lineStrong, borderRadius = 0,
                onClick = function() modal:Close() end,
            },
            UI.Button {
                text = "结束这一生",
                width = 112, height = 38, fontSize = 10, fontWeight = "bold",
                backgroundColor = Theme.danger,
                hoverBackgroundColor = { 148, 48, 42, 255 },
                pressedBackgroundColor = { 116, 35, 31, 255 },
                textColor = Theme.textOnDark,
                borderWidth = 2, borderColor = Theme.danger, borderRadius = 0,
                onClick = function()
                    modal:Close()
                    if onConfirm then onConfirm() end
                end,
            },
        },
    })
    return modal
end

return EndLifeModal
