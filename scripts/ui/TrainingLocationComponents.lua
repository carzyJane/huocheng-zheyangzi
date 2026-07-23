local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local NpcPreviewRow = require("ui.NpcPreviewRow")
local PixelIcon = require("ui.PixelIcon")

local TrainingLocationComponents = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function StatusLabel(location)
    if location.status == "new" then return "新地点", Theme.accentDark, Theme.accentSoft end
    if location.status == "unavailable" then return "暂不可去", Theme.disabled, Theme.surfaceMuted end
    if location.conditionMet then return "条件已满足", Theme.accentDark, Theme.accentSoft end
    if location.status == "locked" then return "未解锁", Theme.disabled, Theme.surfaceMuted end
    return nil, nil, nil
end

local function BaseTrainingLocationCard(props)
    local location = props.location
    local locked = props.locked == true
    local unavailable = location.status == "unavailable"
    local statusText, statusColor, statusBackground = StatusLabel(location)
    local headerChildren = {
        UI.Panel {
            width = 27,
            height = 27,
            flexShrink = 0,
            justifyContent = "center",
            alignItems = "center",
            backgroundColor = location.iconPath and Theme.backgroundSecondary
                or (locked and Theme.surfaceMuted or Theme.header),
            borderWidth = location.iconPath and 1 or 0,
            borderColor = Theme.line,
            borderRadius = 2,
            children = {
                location.iconPath and PixelIcon.Build(location.iconPath, 20) or Label(location.icon or "◇", {
                    fontSize = 13, fontWeight = "bold",
                    fontColor = locked and Theme.disabled or Theme.textOnDark,
                }),
            },
        },
        Label(location.title, {
            flexGrow = 1,
            minWidth = 0,
            fontSize = 13,
            fontWeight = "bold",
            fontColor = locked and Theme.muted or Theme.text,
            maxLines = 1,
        }),
    }
    if statusText then
        table.insert(headerChildren, UI.Panel {
            paddingHorizontal = 4,
            paddingVertical = 2,
            borderWidth = 1,
            borderColor = statusColor,
            borderRadius = 2,
            backgroundColor = statusBackground,
            children = {
                Label(statusText, { fontSize = 7, fontColor = statusColor, maxLines = 1 }),
            },
        })
    end
    local detailText = locked
        and ("条件：" .. (location.unlockCondition or "等待后续事件"))
        or table.concat(location.traits or {}, " / ")
    return UI.Button {
        height = 136,
        paddingHorizontal = 9,
        paddingVertical = 9,
        gap = 7,
        borderWidth = 1,
        borderColor = (locked or unavailable) and Theme.line or Theme.lineStrong,
        borderRadius = 3,
        backgroundColor = locked and Theme.backgroundSecondary or (unavailable and Theme.surfaceMuted or Theme.surface),
        hoverBackgroundColor = locked and Theme.backgroundSecondary or Theme.surfaceRaised,
        pressedBackgroundColor = locked and Theme.backgroundSecondary or Theme.surfaceMuted,
        disabledBackgroundColor = locked and Theme.backgroundSecondary or Theme.surface,
        disabled = locked,
        opacity = locked and 0.62 or (unavailable and 0.78 or 1),
        onClick = locked and nil or (unavailable and props.onUnavailable or props.onOpen),
        children = {
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                gap = 6,
                children = headerChildren,
            },
            Label(detailText, {
                minHeight = 26,
                fontSize = 9,
                fontColor = locked and Theme.disabled or Theme.muted,
                whiteSpace = "normal",
                maxLines = 2,
            }),
            NpcPreviewRow.Build {
                label = "可能遇见：",
                previews = location.npcPreviews,
                maxVisible = 3,
                compact = true,
                onOpenNpc = props.onOpenNpc,
                onUnknownNpc = props.onUnknownNpc,
            },
            Label(locked and "" or (unavailable and "暂不可前往" or "进入  →"), {
                fontSize = 9,
                textAlign = "right",
                fontColor = locked and Theme.disabled or Theme.lineStrong,
            }),
        },
    }
end

function TrainingLocationComponents.TrainingLocationCard(props)
    props.locked = false
    return BaseTrainingLocationCard(props)
end

function TrainingLocationComponents.LockedLocationCard(props)
    props.locked = true
    return BaseTrainingLocationCard(props)
end

local function BuildGrid(locations, cardBuilder, props)
    local grid = UI.SimpleGrid { columns = 2, gap = 8 }
    for _, location in ipairs(locations or {}) do
        local cardLocation = location
        grid:AddChild(cardBuilder {
            location = cardLocation,
            onOpen = function()
                if props.onOpenLocation then props.onOpenLocation(cardLocation) end
            end,
            onUnavailable = props.onUnavailable,
            onOpenNpc = props.onOpenNpc,
            onUnknownNpc = props.onUnknownNpc,
        })
    end
    return grid
end

function TrainingLocationComponents.TrainingLocationSection(props)
    return UI.Panel {
        width = "100%",
        gap = 9,
        children = {
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                children = {
                    Label("训练去处", {
                        flexGrow = 1,
                        fontSize = 16,
                        fontWeight = "bold",
                    }),
                    Label("全部场地  →", { fontSize = 9, fontColor = Theme.muted }),
                },
            },
            BuildGrid(props.locations, TrainingLocationComponents.TrainingLocationCard, props),
        },
    }
end

function TrainingLocationComponents.LockedLocationSection(props)
    local expanded = false
    local count = #(props.locations or {})
    local arrow = Label("v", { fontSize = 11, fontColor = Theme.muted })
    local grid = BuildGrid(props.locations, TrainingLocationComponents.LockedLocationCard, props)
    grid:SetVisible(false)
    local header = UI.Button {
        width = "100%",
        minHeight = 38,
        paddingHorizontal = 9,
        paddingVertical = 7,
        flexDirection = "row",
        alignItems = "center",
        gap = 7,
        borderWidth = 1,
        borderColor = Theme.line,
        borderRadius = 3,
        backgroundColor = Theme.backgroundSecondary,
        hoverBackgroundColor = Theme.surfaceRaised,
        pressedBackgroundColor = Theme.surfaceMuted,
        children = {
            Label("▣", { fontSize = 11, fontColor = Theme.disabled }),
            Label("待解锁场地（" .. tostring(count) .. "）", {
                flexGrow = 1,
                fontSize = 13,
                fontWeight = "bold",
                fontColor = Theme.muted,
            }),
            arrow,
        },
        onClick = function()
            expanded = not expanded
            arrow:SetText(expanded and "^" or "v")
            grid:SetVisible(expanded)
            UI.MarkLayoutDirty()
        end,
    }
    return UI.Panel {
        width = "100%",
        gap = 8,
        children = { header, grid },
    }
end

return TrainingLocationComponents
