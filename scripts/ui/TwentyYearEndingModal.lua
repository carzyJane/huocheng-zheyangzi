local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")

local TwentyYearEndingModal = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

function TwentyYearEndingModal.Build(callbacks)
    local modal = UI.Modal {
        title = "二十年以后",
        size = "md",
        isOpen = true,
        closeOnOverlay = false,
        closeOnEscape = false,
        showCloseButton = false,
        borderRadius = 0,
        contentPadding = { 20, 22, 18, 22 },
        contentGap = 12,
        children = {
            Label("你已经这样生活了二十年。", {
                fontSize = 16, fontWeight = "bold", fontColor = Theme.accentDark,
            }),
            Label("没有盛大的终点，也没有谁来宣布你已经完成了什么。很多月份只是训练、工作、吃饭、休息，偶尔认识一些人，又慢慢习惯一些事。", {
                fontSize = 11, lineHeight = 1.5, whiteSpace = "normal", wordBreak = "break-word",
            }),
            UI.Panel {
                width = "100%", padding = 12, gap = 6,
                backgroundColor = Theme.surfaceRaised,
                borderLeftWidth = 3, borderLeftColor = Theme.accentDark,
                children = {
                    Label("后来你才发现，人生其实就是在这些“没发生什么”的日子里，一点点完成的。", {
                        fontSize = 12, fontWeight = "bold", lineHeight = 1.5,
                        whiteSpace = "normal", wordBreak = "break-word",
                    }),
                },
            },
            Label("现在，你可以把这一刻当作故事的结尾。也可以继续生活——往后的日子不再需要证明什么。", {
                fontSize = 11, lineHeight = 1.5, fontColor = Theme.muted,
                whiteSpace = "normal", wordBreak = "break-word",
            }),
        },
    }
    modal:SetFooter(UI.Panel {
        width = "100%", flexDirection = "column", gap = 8,
        children = {
            UI.Button {
                text = "日子还会继续",
                width = "100%", minHeight = 42, fontSize = 11,
                backgroundColor = Theme.header, hoverBackgroundColor = Theme.headerSecondary,
                textColor = Theme.textOnDark, borderWidth = 1,
                borderColor = Theme.accent, borderRadius = 0,
                onClick = function()
                    if callbacks.onContinue then callbacks.onContinue() end
                end,
            },
            UI.Button {
                text = "就活到这里吧",
                width = "100%", minHeight = 38, fontSize = 10,
                backgroundColor = Theme.surface, textColor = Theme.text,
                borderWidth = 1, borderColor = Theme.lineStrong, borderRadius = 0,
                onClick = function()
                    if callbacks.onEnd then callbacks.onEnd() end
                end,
            },
        },
    })
    return modal
end

return TwentyYearEndingModal
