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
            Label("确定要在这里结束这一生吗？", {
                width = "100%", fontSize = 16, fontWeight = "bold",
                whiteSpace = "normal", wordBreak = "break-word",
            }),
            Label("确认后，本次人生将立即结束，并生成完整的死亡报告。这个选择无法撤销。", {
                width = "100%", fontSize = 11, lineHeight = 1.5,
                whiteSpace = "normal", wordBreak = "break-word",
            }),
            UI.Panel {
                width = "100%",
                paddingHorizontal = 10,
                paddingVertical = 9,
                backgroundColor = Theme.surface,
                borderLeftWidth = 3,
                borderLeftColor = Theme.danger,
                children = {
                    Label("已发生的人、身体记录、训练与生活经历都会写入最终报告。", {
                        width = "100%", fontSize = 10, lineHeight = 1.45,
                        fontColor = Theme.muted, whiteSpace = "normal",
                    }),
                },
            },
        },
    }

    modal:SetFooter(UI.Panel {
        width = "100%",
        flexDirection = "row",
        justifyContent = "flex-end",
        gap = 8,
        children = {
            UI.Button {
                text = "继续活着",
                width = 112, height = 38, fontSize = 10,
                backgroundColor = Theme.surface,
                hoverBackgroundColor = Theme.surfaceRaised,
                pressedBackgroundColor = Theme.surfaceMuted,
                textColor = Theme.text,
                borderWidth = 1, borderColor = Theme.lineStrong, borderRadius = 0,
                onClick = function() modal:Close() end,
            },
            UI.Button {
                text = "确认结束",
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
