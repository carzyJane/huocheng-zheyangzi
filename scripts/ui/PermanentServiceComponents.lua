local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local NpcPreviewRow = require("ui.NpcPreviewRow")
local PixelIcon = require("ui.PixelIcon")

local PermanentServiceComponents = {}

local SERVICE_PRESENTATION = {
    HOSPITAL = { iconPath = PixelIcon.Paths.hospital, description = "检查与处理身体异常" },
    MASSAGE = { iconPath = PixelIcon.Paths.massage, description = "缓解压力与身体疲劳" },
    STREET_STALL = { iconPath = PixelIcon.Paths.streetStall, description = "脂肪上升，压力下降" },
}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

function PermanentServiceComponents.ServiceLocationCard(props)
    local location = props.location
    local processed = (props.handledCount or 0) > 0
    local presentation = SERVICE_PRESENTATION[location.id] or {
        iconPath = location.iconPath,
        icon = location.icon or "◇",
        description = location.description,
    }
    local content = {
        UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            gap = 5,
            children = {
                UI.Panel {
                    width = 24,
                    height = 24,
                    flexShrink = 0,
                    justifyContent = "center",
                    alignItems = "center",
                    backgroundColor = Theme.backgroundSecondary,
                    borderWidth = 1,
                    borderColor = Theme.line,
                    borderRadius = 2,
                    children = {
                        presentation.iconPath
                            and PixelIcon.Build(presentation.iconPath, 20)
                            or Label(presentation.icon, { fontSize = 11, fontColor = Theme.lineStrong }),
                    },
                },
                Label(location.name, {
                    flexGrow = 1,
                    minWidth = 0,
                    fontSize = 11,
                    fontWeight = "bold",
                    maxLines = 1,
                }),
            },
        },
        Label(presentation.description, {
            flexGrow = 1,
            minHeight = 28,
            fontSize = 8,
            fontColor = Theme.muted,
            whiteSpace = "normal",
            maxLines = 2,
        }),
    }
    if #(props.specialNpcPreviews or {}) > 0 then
        table.insert(content, NpcPreviewRow.Build {
            label = "特殊人物：",
            previews = props.specialNpcPreviews,
            maxVisible = 1,
            compact = true,
            onOpenNpc = props.onOpenNpc,
            onUnknownNpc = props.onUnknownNpc,
        })
    end
    table.insert(content, Label(props.actionText, {
        fontSize = 8,
        textAlign = "right",
        fontColor = props.locked and Theme.disabled
            or (props.handled and Theme.accentDark or Theme.lineStrong),
        whiteSpace = "normal",
        maxLines = 2,
    }))
    return UI.Button {
        height = "auto",
        minHeight = 114,
        paddingHorizontal = 8,
        paddingVertical = 9,
        gap = 6,
        borderWidth = 1,
        borderColor = (props.handled or processed) and Theme.accentDark or Theme.line,
        borderRadius = 3,
        backgroundColor = props.locked and Theme.surfaceMuted or Theme.surface,
        hoverBackgroundColor = props.locked and Theme.surfaceMuted or Theme.surfaceRaised,
        pressedBackgroundColor = props.locked and Theme.surfaceMuted or Theme.backgroundSecondary,
        disabledBackgroundColor = props.locked and Theme.surfaceMuted or Theme.surface,
        disabled = props.handled,
        opacity = props.locked and 0.62 or 1,
        onClick = props.handled and nil or (props.locked and props.onUnavailable or props.onOpen),
        children = content,
    }
end

function PermanentServiceComponents.PermanentServiceSection(props)
    local grid = UI.SimpleGrid { columns = 3, gap = 7 }
    for _, service in ipairs(props.services or {}) do
        local card = service
        grid:AddChild(PermanentServiceComponents.ServiceLocationCard {
            location = card.location,
            handled = card.handled,
            handledCount = card.handledCount,
            locked = card.locked,
            actionText = card.actionText,
            specialNpcPreviews = card.specialNpcPreviews,
            onOpen = card.onOpen,
            onUnavailable = card.onUnavailable,
            onOpenNpc = props.onOpenNpc,
            onUnknownNpc = props.onUnknownNpc,
        })
    end
    return UI.Panel {
        width = "100%",
        gap = 9,
        children = {
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                gap = 6,
                children = {
                    Label("常驻服务", {
                        fontSize = 16,
                        fontWeight = "bold",
                        flexShrink = 0,
                    }),
                    Label("医院 / 按摩 / 路边摊", {
                        flexGrow = 1,
                        minWidth = 0,
                        fontSize = 8,
                        fontColor = Theme.disabled,
                        textAlign = "center",
                        maxLines = 1,
                    }),
                    Label("不消耗次数", {
                        flexShrink = 0,
                        fontSize = 9,
                        fontWeight = "bold",
                        fontColor = Theme.accentDark,
                        textAlign = "right",
                        whiteSpace = "nowrap",
                    }),
                },
            },
            grid,
        },
    }
end

return PermanentServiceComponents
