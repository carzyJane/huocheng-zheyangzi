local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")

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
    return UI.Panel {
        width = "100%",
        padding = 12,
        gap = 7,
        backgroundColor = Theme.surface,
        borderWidth = 1,
        borderColor = available and Theme.accentDark or Theme.line,
        borderLeftWidth = 3,
        borderLeftColor = available and Theme.accent or Theme.disabled,
        children = {
            UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center",
                children = {
                    Label("活钱来源", {
                        flexGrow = 1, fontSize = 9, fontColor = Theme.accentDark,
                    }),
                    Label(string.format("本月可兼职：%d / %d",
                        status.remaining or 0, status.maximum or 2), {
                        fontSize = 9,
                        fontColor = available and Theme.accentDark or Theme.disabled,
                    }),
                },
            },
            Label("健身房兼职", { fontSize = 15, fontWeight = "bold" }),
            Label("前台 · 巡场 · 整理器械", {
                fontSize = 10, fontColor = Theme.muted,
            }),
            Label("预计获得：15～30 活钱", {
                fontSize = 9, fontColor = Theme.muted,
            }),
            UI.Button {
                text = available and "进入兼职  →" or "本月临时班已接满",
                width = "100%", height = 34,
                fontSize = 10,
                disabled = not available,
                backgroundColor = available and Theme.header or Theme.surfaceMuted,
                textColor = available and Theme.textOnDark or Theme.disabled,
                borderWidth = 1,
                borderColor = available and Theme.accent or Theme.line,
                borderRadius = 0,
                onClick = available and onOpen or nil,
            },
        },
    }
end

return GymPartTimeEntry
