local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")

local FatherRecoveryModal = {}

function FatherRecoveryModal.Build(onConfirm)
    ---@type Modal
    local modal = nil
    modal = UI.Modal {
        title = "父亲痊愈",
        size = "sm",
        isOpen = true,
        closeOnOverlay = false,
        closeOnEscape = false,
        showCloseButton = false,
        borderRadius = 0,
        children = {
            UI.Label {
                text = "母亲打来电话，说父亲最近已经能自己下楼走走了。\n\n医生说，恢复得比预想中好。",
                width = "100%",
                fontSize = 12,
                fontColor = Theme.text,
                whiteSpace = "normal",
                wordBreak = "break-word",
                lineHeight = 1.55,
            },
            UI.Button {
                text = "知道了",
                width = "100%",
                height = 40,
                fontSize = 11,
                backgroundColor = Theme.header,
                hoverBackgroundColor = Theme.headerSecondary,
                textColor = Theme.textOnDark,
                borderWidth = 1,
                borderColor = Theme.accentDark,
                borderRadius = 0,
                onClick = function()
                    if onConfirm and onConfirm() ~= false then modal:Close() end
                end,
            },
        },
    }
    return modal
end

return FatherRecoveryModal
