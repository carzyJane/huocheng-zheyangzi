local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")

local MoveOutModal = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

function MoveOutModal.Build(onConfirm, canAfford)
    local modal = UI.Modal {
        title = "搬家确认", size = "sm", isOpen = false,
        closeOnOverlay = false, closeOnEscape = true, showCloseButton = false,
        borderRadius = 0, borderWidth = 2, borderColor = Theme.lineStrong,
        headerBgColor = Theme.backgroundSecondary,
        headerStripeColor = Theme.danger, headerStripeHeight = 2,
        contentPadding = { 18, 20, 16, 20 }, contentGap = 11,
        children = {
            Label("确定要结束合租吗？", {
                width = "100%", fontSize = 16, fontWeight = "bold",
            }),
            Label("搬家一次费用 20。选择新住处后，关系、照护责任和宠物状态不会改变。", {
                width = "100%", fontSize = 11, lineHeight = 1.5,
                whiteSpace = "normal", wordBreak = "break-word",
            }),
        },
    }
    modal:SetFooter(UI.Panel {
        width = "100%", gap = 8,
        children = {
            UI.Button {
                text = "搬去独居　【每个月房租 40】",
                width = "100%", height = 42, fontSize = 10, fontWeight = "bold",
                backgroundColor = Theme.header, textColor = Theme.textOnDark,
                borderWidth = 1, borderColor = Theme.lineStrong, borderRadius = 0,
                disabled = not canAfford,
                onClick = function()
                    if onConfirm and onConfirm("alone") ~= false then modal:Close() end
                end,
            },
            UI.Button {
                text = "搬去与父母同住　【每个月房租 0】",
                width = "100%", height = 42,
                fontSize = 10, fontWeight = "bold",
                backgroundColor = Theme.header,
                hoverBackgroundColor = Theme.headerSecondary,
                pressedBackgroundColor = Theme.lineStrong,
                textColor = Theme.textOnDark, borderWidth = 2,
                borderColor = Theme.accent, borderRadius = 0,
                disabled = not canAfford,
                onClick = function()
                    if onConfirm and onConfirm("with_parents") ~= false then modal:Close() end
                end,
            },
            UI.Button {
                text = canAfford and "暂时不搬" or "活钱不足（需要 20）",
                width = "100%", height = 34, fontSize = 9,
                backgroundColor = Theme.surface, textColor = Theme.text,
                borderWidth = 1, borderColor = Theme.lineStrong, borderRadius = 0,
                onClick = function() modal:Close() end,
            },
        },
    })
    return modal
end

return MoveOutModal
