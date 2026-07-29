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
    }, index, #items
end

function AutoEventNotice.Build(notice, callbacks)
    callbacks = callbacks or {}
    local item, index, count = CurrentItem(notice)
    local hasMultiple = count > 1
    local heading = hasMultiple and string.format(
        "本月新情况 %d 件｜%s",
        count,
        notice.dateText or "本月"
    ) or string.format(
        "%s｜%s",
        notice.dateText or "本月",
        item.title or "一件普通事情发生了"
    )
    local summary = hasMultiple and string.format(
        "%s · %s",
        item.title or "一件普通事情发生了",
        item.summary or "生活完成了一次自动操作。"
    ) or (item.summary or "生活完成了一次自动操作。")

    local mainContent = UI.Panel {
        flexGrow = 1,
        minWidth = 0,
        height = "100%",
        justifyContent = "center",
        gap = 2,
        onClick = hasMultiple and function()
            if callbacks.onNext then callbacks.onNext() end
        end or nil,
        children = {
            Label(heading, {
                width = "100%",
                fontSize = 10,
                fontWeight = "bold",
                fontColor = Theme.text,
                whiteSpace = "normal",
                maxLines = 1,
            }),
            Label(summary, {
                width = "100%",
                fontSize = 9,
                fontColor = Theme.muted,
                whiteSpace = "normal",
                maxLines = 1,
            }),
        },
    }

    local controls = {}
    if hasMultiple then
        table.insert(controls, UI.Panel {
            width = 30,
            height = "100%",
            flexShrink = 0,
            justifyContent = "center",
            alignItems = "center",
            onClick = function()
                if callbacks.onNext then callbacks.onNext() end
            end,
            children = {
                Label(string.format("%d/%d ›", index, count), {
                    fontSize = 8,
                    fontColor = Theme.accentDark,
                    textAlign = "center",
                }),
            },
        })
    end
    table.insert(controls, UI.Panel {
        width = 24,
        height = "100%",
        flexShrink = 0,
        justifyContent = "center",
        alignItems = "center",
        onClick = function()
            if callbacks.onDismiss then callbacks.onDismiss() end
        end,
        children = {
            Label("×", {
                fontSize = 13,
                fontColor = Theme.muted,
                textAlign = "center",
            }),
        },
    })

    return UI.Panel {
        width = "100%",
        height = 52,
        flexShrink = 0,
        paddingLeft = 9,
        paddingRight = 4,
        flexDirection = "row",
        alignItems = "center",
        gap = 7,
        backgroundColor = Theme.backgroundSecondary,
        borderWidth = 1,
        borderColor = Theme.line,
        borderLeftWidth = 2,
        borderLeftColor = Theme.accent,
        borderRadius = 0,
        children = {
            Label("◇", {
                width = 12,
                flexShrink = 0,
                fontSize = 11,
                fontColor = Theme.accentDark,
                textAlign = "center",
            }),
            mainContent,
            UI.Panel {
                height = "100%",
                flexDirection = "row",
                alignItems = "center",
                children = controls,
            },
        },
    }
end

return AutoEventNotice
