local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")

local EarlyDebtRepaymentModal = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    return UI.Label(props)
end

function EarlyDebtRepaymentModal.Build(options)
    options = options or {}
    local message = Label("", {
        width = "100%", minHeight = 18, fontSize = 9,
        fontColor = Theme.danger, whiteSpace = "normal",
    })
    local amountField = nil
    amountField = UI.TextField {
        width = "100%", height = 42,
        value = "", placeholder = "输入提前还款金额",
        maxLength = 8, fontSize = 12,
        borderWidth = 1, borderColor = Theme.lineStrong,
        focusedBorderColor = Theme.accentDark,
        borderRadius = 3,
        onChange = function(self, value)
            local digits = (value or ""):gsub("%D", "")
            if digits ~= value then self:SetValue(digits) end
            message:SetText("")
        end,
    }

    local modal = UI.Modal {
        title = "提前还款", size = "sm", isOpen = false,
        closeOnOverlay = false, closeOnEscape = true, showCloseButton = false,
        borderRadius = 3, borderWidth = 1, borderColor = Theme.lineStrong,
        headerBgColor = Theme.backgroundSecondary,
        contentPadding = { 16, 18, 12, 18 }, contentGap = 8,
        children = {
            Label(string.format("剩余负债 %d 活钱 · 当前余额 %d 活钱",
                options.remaining or 0, options.balance or 0), {
                width = "100%", fontSize = 10, fontColor = Theme.muted,
            }),
            amountField,
            message,
        },
    }
    modal:SetFooter(UI.Panel {
        width = "100%", flexDirection = "row", gap = 8,
        children = {
            UI.Button {
                text = "还是算了", flexGrow = 1, height = 38, fontSize = 10,
                backgroundColor = Theme.surface, textColor = Theme.text,
                borderWidth = 1, borderColor = Theme.lineStrong, borderRadius = 3,
                onClick = function() modal:Close() end,
            },
            UI.Button {
                text = "提前支付", flexGrow = 1, height = 38, fontSize = 10,
                fontWeight = "bold", backgroundColor = Theme.header,
                textColor = Theme.textOnDark, borderWidth = 1,
                borderColor = Theme.lineStrong, borderRadius = 3,
                onClick = function()
                    local result = options.onConfirm
                        and options.onConfirm(tonumber(amountField:GetValue())) or nil
                    if result and result.ok then
                        modal:Close()
                    else
                        message:SetText(result and result.message or "提前还款失败。")
                        UI.MarkLayoutDirty()
                    end
                end,
            },
        },
    })
    return modal
end

return EarlyDebtRepaymentModal
