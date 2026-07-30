local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")

local NpcPreviewRow = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function PreviewButton(preview, compact, callbacks)
    local known = preview.state == "known"
    local heard = preview.state == "heard"
    local seen = preview.state == "seen"
    local unavailable = preview.temporarilyUnavailable or preview.permanentlyGone
    local avatarText = known and (preview.avatarText or (preview.name and preview.name:sub(1, 3)) or "人") or "?"
    local avatarChildren = {}
    if not preview.avatar then
        table.insert(avatarChildren, Label(avatarText, {
            fontSize = compact and 9 or 10,
            fontWeight = "bold",
            fontColor = known and Theme.textOnDark or Theme.disabled,
            textAlign = "center",
        }))
    end
    local children = {
        UI.Panel {
            width = compact and 22 or 24,
            height = compact and 22 or 24,
            flexShrink = 0,
            justifyContent = "center",
            alignItems = "center",
            borderWidth = 1,
            borderColor = preview.featured and Theme.accentDark or Theme.line,
            borderRadius = 2,
            backgroundColor = known and Theme.headerSecondary or Theme.surfaceMuted,
            backgroundImage = preview.avatar,
            backgroundFit = preview.avatar and "cover" or nil,
            opacity = unavailable and 0.42 or (heard and 0.58 or (seen and 0.76 or 1)),
            children = avatarChildren,
        },
    }
    if known and not compact and preview.name then
        local displayName = preview.name
        if preview.permanentlyGone then displayName = displayName .. " · 已离开"
        elseif preview.temporarilyUnavailable then displayName = displayName .. " · 暂离" end
        table.insert(children, Label(displayName, {
            fontSize = 9,
            fontColor = Theme.text,
            maxLines = 1,
        }))
    elseif not compact then
        table.insert(children, Label(seen and "见过几次 · 尚未认识" or "？？？ · 尚未认识", {
            fontSize = 8,
            fontColor = Theme.disabled,
            maxLines = 1,
        }))
    end
    local containerProps = {
        height = compact and 24 or 26,
        minWidth = compact and 24 or nil,
        paddingHorizontal = 0,
        paddingVertical = 0,
        flexDirection = "row",
        alignItems = "center",
        gap = 4,
        borderWidth = 0,
        borderRadius = 2,
        backgroundColor = { 0, 0, 0, 0 },
        children = children,
    }
    if not known or callbacks.disabled == true then
        -- Unknown, seen-only, and heard-about NPCs are informational silhouettes.
        -- Disabled location previews must not expose a profile route either.
        return UI.Panel(containerProps)
    end
    containerProps.hoverBackgroundColor = Theme.surfaceRaised
    containerProps.pressedBackgroundColor = Theme.backgroundSecondary
    containerProps.onClick = function()
        if callbacks.onOpenNpc then callbacks.onOpenNpc(preview.npcId) end
    end
    return UI.Button(containerProps)
end

function NpcPreviewRow.Build(props)
    local previews = props.previews or {}
    local maximum = props.maxVisible or 2
    local compact = props.compact == true
    local previewChildren = {}
    for index, preview in ipairs(previews) do
        if index > maximum then break end
        table.insert(previewChildren, PreviewButton(preview, compact, props))
    end
    local overflow = math.max(0, #previews - maximum)
    if overflow > 0 then
        table.insert(previewChildren, Label("+" .. tostring(overflow), {
            fontSize = 9,
            fontColor = Theme.muted,
        }))
    end
    if #previews == 0 then
        table.insert(previewChildren, Label("暂无", {
            fontSize = 9,
            fontColor = Theme.disabled,
        }))
    end
    return UI.Panel {
        width = "100%",
        minHeight = compact and 24 or 26,
        flexDirection = "row",
        flexWrap = "wrap",
        alignItems = "center",
        gap = 5,
        children = {
            Label(props.label or "可能遇见：", {
                fontSize = compact and 8 or 9,
                fontColor = Theme.muted,
                flexShrink = 0,
            }),
            UI.Panel {
                flexGrow = 1,
                flexShrink = 1,
                minWidth = 0,
                flexDirection = "row",
                flexWrap = "wrap",
                alignItems = "center",
                gap = 4,
                children = previewChildren,
            },
        },
    }
end

return NpcPreviewRow
