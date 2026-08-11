local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")

local AutoEventNotice = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.fontSize = props.fontSize or 10
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function CurrentItem(notice)
    local items = notice.items or {}
    local index = math.max(1, math.min(notice.currentIndex or 1, #items))
    return items[index] or {
        title = "一件普通事情发生了",
        summary = "生活完成了一次自动操作。",
    }
end

function AutoEventNotice.Build(notice, callbacks)
    callbacks = callbacks or {}
    local item = CurrentItem(notice)
    local total = #(notice.items or {})
    local current = math.max(1, math.min(notice.currentIndex or 1, math.max(1, total)))
    local severity = item.severity or "normal"
    local icon = severity == "critical" and "‼"
        or severity == "warning" and "⚠" or "◇"
    local iconColor = severity == "critical" and Theme.danger
        or severity == "warning" and Theme.accentDark
        or severity == "recovery" and Theme.success
        or Theme.accentDark

    local root = UI.Panel {
        width = "100%",
        height = 64,
        opacity = 0,
        translateX = -28,
        paddingHorizontal = 11,
        paddingVertical = 8,
        flexDirection = "row",
        alignItems = "center",
        gap = 8,
        backgroundColor = { 237, 243, 238, 242 },
        borderWidth = 1,
        borderColor = Theme.line,
        borderRadius = 3,
        shadowX = 0,
        shadowY = 2,
        shadowBlur = 5,
        shadowColor = { 23, 54, 47, 45 },
        onClick = function()
            if callbacks.onDismiss then callbacks.onDismiss() end
        end,
        onPointerEnter = function()
            if callbacks.onPause then callbacks.onPause("hover") end
        end,
        onPointerLeave = function()
            if callbacks.onResume then callbacks.onResume("hover") end
        end,
        onPointerDown = function()
            if callbacks.onPause then callbacks.onPause("press") end
        end,
        onPointerUp = function()
            if callbacks.onResume then callbacks.onResume("press") end
        end,
        onPointerCancel = function()
            if callbacks.onResume then callbacks.onResume("press") end
        end,
        onLongPressStart = function()
            if callbacks.onPause then callbacks.onPause("press") end
        end,
        onLongPressEnd = function()
            if callbacks.onResume then callbacks.onResume("press") end
        end,
        children = {
            Label(icon, {
                width = 13,
                flexShrink = 0,
                fontSize = 11,
                fontColor = iconColor,
                textAlign = "center",
            }),
            UI.Panel {
                flexGrow = 1,
                minWidth = 0,
                height = "100%",
                justifyContent = "center",
                gap = 3,
                children = {
                    UI.Panel {
                        width = "100%",
                        minWidth = 0,
                        flexDirection = "row",
                        alignItems = "center",
                        gap = 4,
                        children = {
                            Label(notice.dateText or "本月", {
                                flexShrink = 0,
                                fontSize = 8,
                                fontColor = Theme.disabled,
                                maxLines = 1,
                            }),
                            Label("·", {
                                flexShrink = 0,
                                fontSize = 9,
                                fontColor = Theme.disabled,
                            }),
                            Label(item.title or "一件普通事情发生了", {
                                flexGrow = 1,
                                minWidth = 0,
                                fontSize = 10,
                                fontWeight = "bold",
                                fontColor = Theme.text,
                                maxLines = 1,
                            }),
                            total > 1 and Label(string.format("%d/%d", current, total), {
                                flexShrink = 0,
                                fontSize = 8,
                                fontColor = Theme.disabled,
                                maxLines = 1,
                            }) or nil,
                        },
                    },
                    Label(item.summary or "生活完成了一次自动操作。", {
                        width = "100%",
                        minWidth = 0,
                        fontSize = 9,
                        fontColor = Theme.muted,
                        maxLines = 2,
                    }),
                },
            },
            UI.Button {
                width = 24,
                height = 24,
                flexShrink = 0,
                paddingHorizontal = 0,
                paddingVertical = 0,
                justifyContent = "center",
                alignItems = "center",
                backgroundColor = Theme.surface,
                hoverBackgroundColor = Theme.surfaceRaised,
                pressedBackgroundColor = Theme.backgroundSecondary,
                borderWidth = 1,
                borderColor = Theme.line,
                borderRadius = 0,
                children = {
                    Label("×", {
                        fontSize = 12,
                        fontColor = Theme.muted,
                        textAlign = "center",
                    }),
                },
                onClick = function()
                    if callbacks.onDismiss then callbacks.onDismiss() end
                end,
            },
        },
    }

    function root:PlayEnter()
        self:Animate({
            keyframes = {
                [0] = { opacity = 0, translateX = -28 },
                [1] = { opacity = 1, translateX = 0 },
            },
            duration = 0.22,
            easing = "easeOut",
            fillMode = "forwards",
        })
    end

    function root:PlayExit(onComplete)
        self:Animate({
            keyframes = {
                [0] = { opacity = 1, translateX = 0 },
                [1] = { opacity = 0, translateX = 0 },
            },
            duration = 0.18,
            easing = "easeOut",
            fillMode = "forwards",
            onComplete = onComplete,
        })
    end

    return root
end

return AutoEventNotice
