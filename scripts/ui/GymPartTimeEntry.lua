local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local PixelIcon = require("ui.PixelIcon")

local GymPartTimeEntry = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.fontSize = props.fontSize or 10
    return UI.Label(props)
end

function GymPartTimeEntry.Build(status, onOpen)
    status = status or { used = 0, remaining = 2, maximum = 2, canStart = true }
    local available = status.canStart == true
    local used = math.max(0, math.floor(tonumber(status.used) or 0))
    local maximum = math.max(1, math.floor(tonumber(status.maximum) or 2))
    local energyCost = math.max(0, math.floor(tonumber(status.energyCost) or 5))
    return UI.Panel {
        width = "100%",
        paddingHorizontal = 16,
        paddingVertical = 16,
        gap = 12,
        backgroundColor = Theme.header,
        borderWidth = 2,
        borderColor = Theme.lineStrong,
        borderTopWidth = 3,
        borderTopColor = available and Theme.accent or Theme.disabled,
        borderRadius = 2,
        children = {
            UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center",
                gap = 8,
                children = {
                    PixelIcon.Build(PixelIcon.Paths.gymDumbbell, 32),
                    Label("健身房兼职", {
                        flexGrow = 1, minWidth = 0, fontSize = 20,
                        fontWeight = "bold", fontColor = Theme.textOnDark,
                    }),
                    UI.Panel {
                        flexShrink = 0,
                        paddingHorizontal = 8,
                        paddingVertical = 4,
                        borderWidth = 1,
                        borderColor = available and Theme.accent or Theme.disabled,
                        borderRadius = 2,
                        children = {
                            Label(string.format("本月 %d / %d", used, maximum), {
                                fontSize = 12,
                                fontColor = available and Theme.accent or Theme.disabled,
                                whiteSpace = "nowrap",
                            }),
                        },
                    },
                },
            },
            UI.Panel { width = "100%", flexDirection = "row", alignItems = "center", gap = 8,
                children = {
                    UI.Panel { width = 86, height = 86, flexShrink = 0,
                        justifyContent = "center", alignItems = "center",
                        children = { PixelIcon.Build(PixelIcon.Paths.gymFrontDesk, 76) } },
                    UI.Panel { flexGrow = 1, minWidth = 0, gap = 7, children = {
            Label("自动值班 / 值班日志", {
                fontSize = 15, fontWeight = "bold", fontColor = Theme.accent,
            }),
            Label("打一班临时工，赚点活钱。", {
                fontSize = 13, fontColor = Theme.textOnDark, opacity = 0.9,
            }),
            Label("偶尔会碰见熟人。", {
                fontSize = 13, fontColor = Theme.textOnDark, opacity = 0.8,
            }),
                    } },
                },
            },
            UI.Panel {
                width = "100%",
                paddingTop = 3,
                flexDirection = "row",
                alignItems = "center",
                gap = 8,
                children = {
                    PixelIcon.Build(PixelIcon.Paths.gymMoney, 22),
                    Label(string.format("预计 +15～30 活钱 · 精力 -%d", energyCost), {
                        flexGrow = 1, minWidth = 0,
                        fontSize = 13, fontWeight = "bold", fontColor = Theme.accent,
                    }),
                },
            },
            UI.Button {
                text = available and "进入兼职  →" or "查看值班日志  →",
                width = "100%", height = 48,
                fontSize = 16, fontWeight = "bold",
                backgroundColor = Theme.surface,
                hoverBackgroundColor = Theme.surfaceRaised,
                pressedBackgroundColor = Theme.backgroundSecondary,
                textColor = Theme.header,
                borderWidth = 2,
                borderColor = available and Theme.accent or Theme.line,
                borderRadius = 0,
                onClick = onOpen,
            },
        },
    }
end

return GymPartTimeEntry
