local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")

local Components = {}

local NEGATIVE_SIGNALS = {
    ["压力上升"] = true,
    ["精力不足"] = true,
    ["精力下降"] = true,
    ["睡眠较差"] = true,
    ["久坐严重"] = true,
    ["训练过量"] = true,
    ["恢复不足"] = true,
    ["身体异常"] = true,
    ["关系波动"] = true,
    ["饮食混乱"] = true,
}

local SERVICE_PRESENTATION = {
    HOSPITAL = { icon = "＋", description = "检查与处理身体异常" },
    MASSAGE = { icon = "≈", description = "缓解压力与身体疲劳" },
    STREET = { icon = "▤", description = "脂肪上升，压力下降" },
}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function SignalTag(signal)
    local negative = NEGATIVE_SIGNALS[signal] == true
    return UI.Panel {
        minHeight = 20,
        paddingHorizontal = 6,
        paddingVertical = 3,
        justifyContent = "center",
        borderWidth = 1,
        borderColor = negative and Theme.accentDark or Theme.line,
        borderRadius = 3,
        backgroundColor = negative and Theme.accentSoft or Theme.surfaceRaised,
        children = {
            Label(signal, {
                fontSize = 9,
                fontColor = negative and Theme.accentDark or Theme.muted,
            }),
        },
    }
end

function Components.BuildMonthlyHeader(remainingActions)
    return UI.Panel {
        width = "100%",
        gap = 7,
        children = {
            UI.Panel {
                width = "100%",
                minHeight = 58,
                paddingHorizontal = 14,
                paddingVertical = 12,
                flexDirection = "row",
                alignItems = "center",
                gap = 9,
                backgroundColor = Theme.header,
                borderWidth = 1,
                borderColor = Theme.lineStrong,
                borderRadius = 3,
                children = {
                    Label("╱╲╱", {
                        fontSize = 11,
                        fontColor = Theme.accent,
                        flexShrink = 0,
                    }),
                    Label("本月健康现场", {
                        flexGrow = 1,
                        fontSize = 19,
                        fontWeight = "bold",
                        fontColor = Theme.textOnDark,
                    }),
                    UI.Panel {
                        paddingHorizontal = 8,
                        paddingVertical = 5,
                        borderWidth = 1,
                        borderColor = Theme.accent,
                        borderRadius = 3,
                        children = {
                            Label(string.format("可处理 %02d 次", remainingActions), {
                                fontSize = 10,
                                fontColor = Theme.accent,
                            }),
                        },
                    },
                },
            },
            Label("生活会在所有地方继续。你只能主动处理其中一件。", {
                fontSize = 11,
                fontColor = Theme.muted,
                whiteSpace = "normal",
            }),
        },
    }
end

function Components.BuildHealthSceneCard(props)
    local location = props.location
    local handled = props.handled
    local locked = props.locked
    local resultSummary = nil
    local signalChildren = {}
    for index, signal in ipairs(location.signals or {}) do
        if index > 2 then break end
        table.insert(signalChildren, SignalTag(signal))
    end
    if handled and location.result and location.result.text then
        resultSummary = UI.Panel {
            width = "100%",
            marginTop = 3,
            paddingTop = 6,
            borderTopWidth = 1,
            borderTopColor = Theme.line,
            children = {
                Label("本月处理结果：" .. table.concat(location.result.text, " "), {
                    fontSize = 9,
                    fontColor = Theme.muted,
                    whiteSpace = "normal",
                    maxLines = 2,
                }),
            },
        }
    end

    local middleChildren = {
        Label(location.name, {
            fontSize = 16,
            fontWeight = "bold",
            fontColor = Theme.text,
        }),
        Label(location.description, {
            fontSize = 11,
            fontColor = Theme.muted,
            whiteSpace = "normal",
            wordBreak = "break-word",
            maxLines = 2,
        }),
        UI.Panel {
            width = "100%",
            flexDirection = "row",
            flexWrap = "wrap",
            gap = 5,
            children = signalChildren,
        },
    }
    if resultSummary then table.insert(middleChildren, resultSummary) end

    return UI.Button {
        width = "100%",
        minHeight = 104,
        paddingHorizontal = 14,
        paddingVertical = 14,
        flexDirection = "row",
        alignItems = "stretch",
        gap = 10,
        borderWidth = 1,
        borderColor = handled and Theme.accentDark or Theme.line,
        borderRadius = 4,
        backgroundColor = locked and Theme.surfaceMuted or Theme.surface,
        hoverBackgroundColor = locked and Theme.surfaceMuted or Theme.surfaceRaised,
        pressedBackgroundColor = locked and Theme.surfaceMuted or Theme.backgroundSecondary,
        disabledBackgroundColor = locked and Theme.surfaceMuted or Theme.surface,
        disabled = handled or locked,
        opacity = locked and 0.58 or 1,
        onClick = (not handled and not locked) and props.onOpen or nil,
        children = {
            UI.Panel {
                width = 44,
                minHeight = 76,
                flexShrink = 0,
                justifyContent = "space-between",
                alignItems = "center",
                paddingVertical = 9,
                backgroundColor = Theme.header,
                borderRadius = 2,
                children = {
                    Label(string.format("%02d", props.index), {
                        fontSize = 17,
                        fontWeight = "bold",
                        fontColor = Theme.textOnDark,
                    }),
                    Label("· · ·", { fontSize = 7, fontColor = Theme.accent }),
                },
            },
            UI.Panel {
                flexGrow = 1,
                flexShrink = 1,
                minWidth = 0,
                gap = 6,
                children = middleChildren,
            },
            UI.Panel {
                width = 78,
                flexShrink = 0,
                alignItems = "flex-end",
                justifyContent = "space-between",
                gap = 10,
                children = {
                    UI.Panel {
                        paddingHorizontal = 7,
                        paddingVertical = 4,
                        borderWidth = 1,
                        borderColor = handled and Theme.accentDark or Theme.lineStrong,
                        borderRadius = 2,
                        backgroundColor = handled and Theme.accentSoft or Theme.backgroundSecondary,
                        children = {
                            Label(location.status, {
                                fontSize = 9,
                                fontColor = handled and Theme.accentDark or Theme.text,
                                textAlign = "right",
                            }),
                        },
                    },
                    Label(props.actionText, {
                        fontSize = 9,
                        fontColor = locked and Theme.disabled
                            or (handled and Theme.accentDark or Theme.lineStrong),
                        textAlign = "right",
                        whiteSpace = "normal",
                        maxLines = 2,
                    }),
                },
            },
        },
    }
end

function Components.BuildServiceEntryCard(props)
    local location = props.location
    local presentation = SERVICE_PRESENTATION[location.id] or {
        icon = "◇",
        description = location.description,
    }
    return UI.Button {
        width = 132,
        height = 108,
        flexShrink = 0,
        paddingHorizontal = 10,
        paddingVertical = 10,
        gap = 5,
        borderWidth = 1,
        borderColor = props.handled and Theme.accentDark or Theme.line,
        borderRadius = 3,
        backgroundColor = props.locked and Theme.surfaceMuted or Theme.surface,
        hoverBackgroundColor = props.locked and Theme.surfaceMuted or Theme.surfaceRaised,
        pressedBackgroundColor = props.locked and Theme.surfaceMuted or Theme.backgroundSecondary,
        disabledBackgroundColor = props.locked and Theme.surfaceMuted or Theme.surface,
        disabled = props.handled or props.locked,
        opacity = props.locked and 0.58 or 1,
        onClick = (not props.handled and not props.locked) and props.onOpen or nil,
        children = {
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                gap = 7,
                children = {
                    UI.Panel {
                        width = 25,
                        height = 25,
                        justifyContent = "center",
                        alignItems = "center",
                        backgroundColor = Theme.header,
                        borderRadius = 2,
                        children = {
                            Label(presentation.icon, { fontSize = 12, fontColor = Theme.accent }),
                        },
                    },
                    Label(location.name, { fontSize = 13, fontWeight = "bold" }),
                },
            },
            Label(presentation.description, {
                flexGrow = 1,
                fontSize = 9,
                fontColor = Theme.muted,
                whiteSpace = "normal",
                maxLines = 2,
            }),
            Label(props.actionText, {
                fontSize = 9,
                textAlign = "right",
                fontColor = props.locked and Theme.disabled
                    or (props.handled and Theme.accentDark or Theme.lineStrong),
            }),
        },
    }
end

function Components.BuildPermanentServices(serviceCards)
    return UI.Panel {
        width = "100%",
        gap = 8,
        marginTop = 7,
        children = {
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                children = {
                    Label("常驻服务", {
                        flexGrow = 1,
                        fontSize = 15,
                        fontWeight = "bold",
                    }),
                    Label("医院 / 按摩 / 路边摊", {
                        fontSize = 9,
                        fontColor = Theme.disabled,
                    }),
                },
            },
            UI.ScrollView {
                width = "100%",
                height = 110,
                scrollX = true,
                scrollY = false,
                showScrollbar = false,
                bounces = true,
                children = {
                    UI.Panel {
                        width = 412,
                        height = 108,
                        flexDirection = "row",
                        gap = 8,
                        children = serviceCards,
                    },
                },
            },
        },
    }
end

return Components
