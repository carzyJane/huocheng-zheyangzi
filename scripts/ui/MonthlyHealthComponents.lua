local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local NpcPreviewRow = require("ui.NpcPreviewRow")
local PixelIcon = require("ui.PixelIcon")

local MonthlyHealthComponents = {}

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

local POSITIVE_SIGNALS = {
    ["压力缓解"] = true,
    ["精力稳定"] = true,
    ["睡眠良好"] = true,
    ["训练稳定"] = true,
    ["恢复良好"] = true,
    ["饮食稳定"] = true,
    ["户外活动"] = true,
    ["时间充裕"] = true,
}

local SCENE_ICONS = {
    LOAD = PixelIcon.Paths.stress,
    ACTIVITY = PixelIcon.Paths.gym,
    RECOVERY = PixelIcon.Paths.home,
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
    local positive = POSITIVE_SIGNALS[signal] == true
    local borderColor = negative and Theme.accentDark or (positive and Theme.success or Theme.line)
    local backgroundColor = negative and Theme.accentSoft
        or (positive and Theme.surfaceRaised or Theme.backgroundSecondary)
    return UI.Panel {
        minHeight = 20,
        paddingHorizontal = 6,
        paddingVertical = 3,
        justifyContent = "center",
        borderWidth = 1,
        borderColor = borderColor,
        borderRadius = 2,
        backgroundColor = backgroundColor,
        children = {
            Label(signal, {
                fontSize = 8,
                fontColor = negative and Theme.accentDark or (positive and Theme.success or Theme.muted),
            }),
        },
    }
end

local function StatusTag(text, processed)
    return UI.Panel {
        width = processed and 68 or nil,
        minHeight = processed and 38 or nil,
        paddingHorizontal = 7,
        paddingVertical = 4,
        justifyContent = "center",
        alignItems = "center",
        borderWidth = 1,
        borderColor = processed and Theme.accentDark or Theme.lineStrong,
        borderRadius = 2,
        backgroundColor = processed and Theme.accentSoft or Theme.backgroundSecondary,
        children = {
            Label(text, {
                width = processed and "100%" or nil,
                fontSize = 8,
                fontColor = processed and Theme.accentDark or Theme.text,
                textAlign = processed and "center" or "right",
                whiteSpace = processed and "normal" or "nowrap",
                lineHeight = processed and 1.25 or nil,
                maxLines = processed and 2 or 1,
            }),
        },
    }
end

function MonthlyHealthComponents.MonthlySceneHeader(actionsUsed, actionLimit)
    local usedLabel = Label(string.format(
        "已处理 %d / %d", actionsUsed or 0, actionLimit or 1
    ), {
        fontSize = 9,
        fontColor = Theme.accentDark,
        whiteSpace = "nowrap",
    })
    local description = MonthlyHealthComponents.HeaderDescription(actionLimit)
    return UI.Panel {
        width = "100%",
        gap = 4,
        children = {
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                gap = 8,
                children = {
                    Label("本月现场", {
                        flexGrow = 1,
                        minWidth = 0,
                        fontSize = 17,
                        fontWeight = "bold",
                    }),
                    UI.Panel {
                        flexShrink = 0,
                        paddingHorizontal = 7,
                        paddingVertical = 3,
                        borderWidth = 1,
                        borderColor = Theme.accentDark,
                        borderRadius = 2,
                        backgroundColor = Theme.accentSoft,
                        children = { usedLabel },
                    },
                },
            },
            Label(description, {
                fontSize = 9,
                fontColor = Theme.muted,
                whiteSpace = "normal",
            }),
        },
    }, usedLabel
end

function MonthlyHealthComponents.HeaderDescription(actionLimit)
    if (actionLimit or 2) >= 3 then
        return "因为失业的原因你很闲，所以本月可以主动处理三个现场。"
    end
    return "本月可主动处理两个健康现场。"
end

function MonthlyHealthComponents.HealthSceneCard(props)
    local location = props.location
    local handled = props.handled
    local handledCount = props.handledCount or 0
    local processed = handledCount > 0
    local locked = props.locked
    local sceneIcon = location.name == "City Walk"
        and PixelIcon.Paths.tree or (SCENE_ICONS[location.id] or PixelIcon.Paths.healthScene)
    local signals = {}
    for index, signal in ipairs(location.signals or {}) do
        if index > 3 then break end
        table.insert(signals, SignalTag(signal))
    end
    local infoChildren = {
        Label(location.name, {
            fontSize = 16,
            fontWeight = "bold",
            fontColor = Theme.text,
            maxLines = 1,
        }),
        Label(location.description, {
            fontSize = 11,
            fontColor = Theme.muted,
            whiteSpace = "normal",
            wordBreak = "break-word",
            maxLines = 2,
        }),
    }
    if location.id == "LOAD" and location.careerProgress then
        table.insert(infoChildren, Label(location.careerProgress.text, {
            width = "100%",
            fontSize = 9,
            fontWeight = "bold",
            fontColor = Theme.accentDark,
            whiteSpace = "nowrap",
        }))
    elseif location.id ~= "RECOVERY" and location.id ~= "LOAD" then
        table.insert(infoChildren, NpcPreviewRow.Build {
            label = "本月可能遇见：",
            previews = props.npcPreviews,
            maxVisible = 2,
            onOpenNpc = props.onOpenNpc,
            onUnknownNpc = props.onUnknownNpc,
        })
    end
    table.insert(infoChildren, UI.Panel {
            width = "100%",
            flexDirection = "row",
            flexWrap = "wrap",
            gap = 5,
            children = signals,
        })
    if processed and location.result and location.result.text then
        table.insert(infoChildren, UI.Panel {
            width = "100%",
            paddingTop = 5,
            children = {
                Label("本月处理结果：" .. table.concat(location.result.text, " "), {
                    fontSize = 9,
                    fontColor = Theme.muted,
                    whiteSpace = "normal",
                    maxLines = 2,
                }),
            },
        })
    end
    return UI.Button {
        width = "100%",
        height = "auto",
        minHeight = 132,
        paddingHorizontal = 12,
        paddingVertical = 12,
        flexDirection = "row",
        alignItems = "stretch",
        gap = 8,
        borderWidth = 1,
        borderColor = processed and Theme.accentDark or Theme.line,
        borderRadius = 3,
        backgroundColor = locked and Theme.surfaceMuted or Theme.surface,
        hoverBackgroundColor = locked and Theme.surfaceMuted or Theme.surfaceRaised,
        pressedBackgroundColor = locked and Theme.surfaceMuted or Theme.backgroundSecondary,
        disabledBackgroundColor = locked and Theme.surfaceMuted or Theme.surface,
        disabled = handled,
        opacity = locked and 0.62 or 1,
        onClick = (not handled and not locked) and props.onOpen or props.onUnavailable,
        children = {
            UI.Panel {
                width = 42,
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
                    UI.Panel {
                        width = 24,
                        height = 24,
                        justifyContent = "center",
                        alignItems = "center",
                        backgroundColor = Theme.backgroundSecondary,
                        borderRadius = 2,
                        children = {
                            PixelIcon.Build(sceneIcon, 20),
                        },
                    },
                },
            },
            UI.Panel {
                flexGrow = 1,
                flexShrink = 1,
                minWidth = 0,
                gap = 7,
                children = infoChildren,
            },
            UI.Panel {
                width = 78,
                flexShrink = 0,
                alignItems = "flex-end",
                justifyContent = "space-between",
                gap = 10,
                children = {
                    StatusTag(processed
                        and string.format("本月\n已处理%d次", handledCount)
                        or location.status, processed),
                    Label(props.actionText, {
                        fontSize = 8,
                        fontColor = locked and Theme.disabled
                            or (handled and Theme.accentDark or Theme.lineStrong),
                        textAlign = "right",
                        whiteSpace = "nowrap",
                        maxLines = 1,
                    }),
                },
            },
        },
    }
end

function MonthlyHealthComponents.HealthSceneSection(props)
    local cards = {}
    for index, scene in ipairs(props.scenes or {}) do
        table.insert(cards, MonthlyHealthComponents.HealthSceneCard {
            location = scene.location,
            index = index,
            handled = scene.handled,
            handledCount = scene.handledCount,
            locked = scene.locked,
            actionText = scene.actionText,
            npcPreviews = scene.npcPreviews,
            onOpen = scene.onOpen,
            onUnavailable = scene.onUnavailable,
            onOpenNpc = props.onOpenNpc,
            onUnknownNpc = props.onUnknownNpc,
        })
    end
    return UI.Panel { width = "100%", gap = 10, children = cards }
end

return MonthlyHealthComponents
