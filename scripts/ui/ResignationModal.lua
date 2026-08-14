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

local function ChangeRow(label, value, valueColor)
    return UI.Panel {
        width = "100%",
        minHeight = 24,
        flexDirection = "row",
        alignItems = "flex-start",
        gap = 8,
        children = {
            Label(label, {
                width = 68,
                flexShrink = 0,
                fontSize = 9,
                fontColor = Theme.muted,
            }),
            Label(value, {
                flexGrow = 1,
                minWidth = 0,
                fontSize = 10,
                fontWeight = "bold",
                fontColor = valueColor or Theme.text,
                textAlign = "right",
                whiteSpace = "normal",
                wordBreak = "break-word",
            }),
        },
    }
end

function ResignationModal.Build(onConfirm, options)
    options = options or {}
    local caregiverFreelancer = options.caregiverFreelancer == true
    local modal = UI.Modal {
        title = "辞职确认",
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
                    Label("确定要辞职吗？", {
                        flexGrow = 1,
                        minWidth = 0,
                        fontSize = 16,
                        fontWeight = "bold",
                        whiteSpace = "normal",
                        wordBreak = "break-word",
                    }),
                },
            },
            Label(caregiverFreelancer
                and "确认后，你会停止自由职业，但仍保留全职照护者身份。"
                or "确认后，你会立即离开当前工作。现有活钱不会减少，但之后不再获得这份工作的工资。", {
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
                    Label("辞职后的变化", {
                        width = "100%",
                        fontSize = 9,
                        fontWeight = "bold",
                        fontColor = Theme.danger,
                    }),
                    ChangeRow("工资收入", caregiverFreelancer and "每月 60 活钱" or "每月 0",
                        caregiverFreelancer and Theme.accentDark or Theme.danger),
                    ChangeRow("地点行动", "每月 2 次"),
                    ChangeRow("常驻地点", caregiverFreelancer and "照护区" or "City Walk"),
                },
            },
            Label("已有职业记录和身体问题会保留。确认后无法撤销。", {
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
                text = "暂时不辞",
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
