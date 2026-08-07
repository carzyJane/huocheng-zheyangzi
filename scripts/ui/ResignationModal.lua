local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local PixelIcon = require("ui.PixelIcon")

local ResignationModal = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

function ResignationModal.Build(onConfirm)
    local modal = UI.Modal {
        title = "职业操作",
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
        headerStripeHeight = 2,
        titleTextColor = Theme.text,
        contentPadding = { 18, 20, 16, 20 },
        contentGap = 11,
        children = {
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                gap = 10,
                children = {
                    UI.Panel {
                        width = 34,
                        height = 34,
                        flexShrink = 0,
                        justifyContent = "center",
                        alignItems = "center",
                        backgroundColor = Theme.backgroundSecondary,
                        borderWidth = 2,
                        borderColor = Theme.danger,
                        borderRadius = 0,
                        children = {
                            PixelIcon.Build(PixelIcon.Paths.brokenLink, 21),
                        },
                    },
                    Label("真的要追求自由吗？", {
                        flexGrow = 1,
                        minWidth = 0,
                        fontSize = 16,
                        fontWeight = "bold",
                        whiteSpace = "normal",
                        wordBreak = "break-word",
                    }),
                },
            },
            Label("确认后将立即结束当前工作，并进入与被裁员相同的失业流程。", {
                width = "100%",
                fontSize = 11,
                fontColor = Theme.text,
                whiteSpace = "normal",
                wordBreak = "break-word",
                lineHeight = 1.4,
            }),
            UI.Panel {
                width = "100%",
                paddingHorizontal = 10,
                paddingVertical = 9,
                gap = 4,
                backgroundColor = Theme.surface,
                borderWidth = 1,
                borderColor = Theme.line,
                borderLeftWidth = 3,
                borderLeftColor = Theme.danger,
                borderRadius = 0,
                children = {
                    Label("辞职后", {
                        width = "100%",
                        fontSize = 9,
                        fontWeight = "bold",
                        fontColor = Theme.danger,
                    }),
                    Label("收入立即归零 · 失业持续 12 个完整月份", {
                        width = "100%",
                        fontSize = 10,
                        fontWeight = "bold",
                        whiteSpace = "normal",
                        wordBreak = "break-word",
                    }),
                },
            },
            Label("职业记录和已有身体问题会保留。生活不会替你撤回辞呈。", {
                width = "100%",
                fontSize = 9,
                fontColor = Theme.muted,
                whiteSpace = "normal",
                wordBreak = "break-word",
                lineHeight = 1.35,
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
                text = "再忍一个月",
                width = 112,
                height = 38,
                fontSize = 10,
                backgroundColor = Theme.surface,
                hoverBackgroundColor = Theme.surfaceRaised,
                pressedBackgroundColor = Theme.surfaceMuted,
                textColor = Theme.text,
                borderWidth = 1,
                borderColor = Theme.lineStrong,
                borderRadius = 0,
                onClick = function() modal:Close() end,
            },
            UI.Button {
                text = "确认辞职",
                width = 112,
                height = 38,
                fontSize = 10,
                fontWeight = "bold",
                backgroundColor = Theme.header,
                hoverBackgroundColor = Theme.headerSecondary,
                pressedBackgroundColor = Theme.lineStrong,
                textColor = Theme.textOnDark,
                borderWidth = 2,
                borderColor = Theme.accent,
                borderRadius = 0,
                onClick = function()
                    modal:Close()
                    if onConfirm then onConfirm() end
                end,
            },
        },
    })
    return modal
end

return ResignationModal
