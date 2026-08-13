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
    status = status or { used = 0, remaining = 1, maximum = 1, canStart = true }
    local available = status.canStart == true
    local used = math.max(0, math.floor(tonumber(status.used) or 0))
    local maximum = math.max(1, math.floor(tonumber(status.maximum) or 1))
    local energyCost = math.max(0, math.floor(tonumber(status.energyCost) or 12))
    return UI.Panel {
        id = "tutorial-gym-part-time-card",
        width = "100%",
        paddingHorizontal = 14,
        paddingVertical = 13,
        gap = 8,
        backgroundColor = Theme.header,
        borderWidth = 1,
        borderColor = Theme.lineStrong,
        borderTopWidth = 3,
        borderTopColor = available and Theme.accent or Theme.disabled,
        borderRadius = 2,
        children = {
            UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center",
                gap = 8,
                children = {
                    PixelIcon.Build(PixelIcon.Paths.gymDumbbell, 30),
                    Label("健身房兼职", {
                        flexGrow = 1, minWidth = 0, fontSize = 18,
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
                                fontSize = 9,
                                fontColor = available and Theme.accent or Theme.disabled,
                                whiteSpace = "nowrap",
                            }),
                        },
                    },
                },
            },
            UI.Panel { width = "100%", flexDirection = "row", alignItems = "center", gap = 8,
                children = {
                    UI.Panel { width = 70, height = 70, flexShrink = 0,
                        justifyContent = "center", alignItems = "center",
                        backgroundColor = Theme.headerSecondary,
                        children = { UI.Panel { width = 64, height = 64,
                            backgroundImage = "image/ui/gym-part-time/front-desk.png",
                            backgroundFit = "contain", backgroundRepeat = "no-repeat",
                            backgroundPosition = "center", pointerEvents = "none" } } },
                    UI.Panel { flexGrow = 1, minWidth = 0, gap = 5, children = {
            Label("自动值班 / 值班日志", {
                fontSize = 11, fontColor = Theme.textOnDark,
            }),
            Label("打一班临时工，赚点活钱。", {
                fontSize = 10, fontColor = Theme.textOnDark, opacity = 0.78,
            }),
            Label("偶尔会碰见熟人。", {
                fontSize = 9, fontColor = Theme.textOnDark, opacity = 0.72,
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
                    PixelIcon.Build(PixelIcon.Paths.gymMoney, 18),
                    Label(string.format("预计 +20 · 精力 -%d", energyCost), {
                        flexGrow = 1, minWidth = 0,
                        fontSize = 10, fontColor = Theme.accent,
                    }),
                },
            },
            UI.Button {
                text = available and "进入兼职  →" or "查看值班日志  →",
                width = "100%", height = 34,
                fontSize = 10,
                backgroundColor = Theme.accent,
                hoverBackgroundColor = Theme.accentDark,
                pressedBackgroundColor = Theme.accentDark,
                textColor = Theme.header,
                borderWidth = 1,
                borderColor = available and Theme.accentDark or Theme.line,
                borderRadius = 0,
                onClick = onOpen,
            },
        },
    }
end

return GymPartTimeEntry
