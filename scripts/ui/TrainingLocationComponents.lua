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
    if location.status == "condition_met" or location.conditionMet then
        return "条件已满足", Theme.accentDark, Theme.accentSoft
    end
    if location.status == "locked" then return "未解锁", Theme.disabled, Theme.surfaceMuted end
    if (location.handledCount or 0) > 0 then
        return string.format("本月已处理%d次", location.handledCount),
            Theme.accentDark, Theme.accentSoft
    end
    if location.actionSpent then return "本月0次", Theme.disabled, Theme.surfaceMuted end
    if location.entryCommitted then return "处理中", Theme.accentDark, Theme.accentSoft end
    if location.status == "new" then return "新地点", Theme.accentDark, Theme.accentSoft end
    if location.currentStatus then
        local warning = location.currentStatus == "精力不足"
            or location.currentStatus == "训练受限"
            or location.currentStatus == "训练过量"
        return location.currentStatus,
            warning and Theme.accentDark or Theme.success,
            warning and Theme.accentSoft or Theme.surfaceRaised
    end
    return nil, nil, nil
end

local function BaseTrainingLocationCard(props)
    local location = props.location
    local locked = props.locked == true or location.status == "condition_met"
    local actionSpent = not locked and location.actionSpent == true
    local handled = location.handled == true
    local handledCount = location.handledCount or 0
    local processed = handledCount > 0
    local inactive = locked or actionSpent or handled
    local statusText, statusColor, statusBackground = StatusLabel(location)
    local headerChildren = {
        UI.Panel {
            width = 27,
            height = 27,
            flexShrink = 0,
            justifyContent = "center",
            alignItems = "center",
            backgroundColor = location.iconPath and Theme.backgroundSecondary
                or (inactive and Theme.surfaceMuted or Theme.header),
            borderWidth = location.iconPath and 1 or 0,
            borderColor = Theme.line,
            borderRadius = 2,
            children = {
                location.iconPath and PixelIcon.Build(location.iconPath, 20) or Label(location.icon or "◇", {
                    fontSize = 13, fontWeight = "bold",
                    fontColor = inactive and Theme.disabled or Theme.textOnDark,
                }),
            },
        },
        Label(location.title, {
            flexGrow = 1,
            minWidth = 0,
            fontSize = 13,
            fontWeight = "bold",
            fontColor = inactive and Theme.muted or Theme.text,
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
    local detailChildren = {}
    if not locked and location.trainingPlan then
        table.insert(detailChildren, Label("当前计划　" .. location.trainingPlan, {
            fontSize = 9,
            fontColor = Theme.muted,
            whiteSpace = "normal",
            maxLines = 2,
        }))
    end
    if #detailChildren == 0 then
        table.insert(detailChildren, Label(detailText, {
            minHeight = 26,
            fontSize = 9,
            fontColor = locked and Theme.disabled or Theme.muted,
            whiteSpace = "normal",
            maxLines = 2,
        }))
    end
    local cardChildren = {
        UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            gap = 6,
            children = headerChildren,
        },
        UI.Panel { width = "100%", gap = 3, children = detailChildren },
    }
    if #(location.npcPreviews or {}) > 0 then
        table.insert(cardChildren, NpcPreviewRow.Build {
            label = "可能遇见：",
            previews = location.npcPreviews,
            maxVisible = 3,
            compact = true,
            onOpenNpc = props.onOpenNpc,
            onUnknownNpc = props.onUnknownNpc,
            disabled = inactive,
        })
    end
    local actionText = "进入  →"
    if locked then
        actionText = ""
    elseif handled then
        actionText = string.format("本月已处理%d次", handledCount)
    elseif actionSpent then
        actionText = processed and string.format("本月已处理%d次", handledCount)
            or "本月次数已用完"
    elseif location.entryCommitted then
        actionText = "继续处理  →"
    elseif processed then
        actionText = "再次处理  →"
    end
    table.insert(cardChildren, Label(actionText, {
        fontSize = 9,
        textAlign = "right",
        fontColor = inactive and Theme.disabled or Theme.lineStrong,
    }))
    local onClick = nil
    if not handled and not locked then
        onClick = actionSpent and props.onUnavailable or props.onOpen
    end
    return UI.Button {
        id = "tutorial-location-card-" .. tostring(location.id),
        width = props.featured and "100%" or nil,
        height = props.featured and 168 or 148,
        paddingHorizontal = 9,
        paddingVertical = 9,
        gap = 7,
        borderWidth = 1,
        borderColor = inactive and Theme.line
            or (processed and Theme.accentDark or Theme.lineStrong),
        borderRadius = 3,
        backgroundColor = locked and Theme.backgroundSecondary
            or (actionSpent and Theme.surfaceMuted or Theme.surface),
        hoverBackgroundColor = inactive and Theme.surfaceMuted or Theme.surfaceRaised,
        pressedBackgroundColor = inactive and Theme.surfaceMuted or Theme.backgroundSecondary,
        disabledBackgroundColor = locked and Theme.backgroundSecondary or Theme.surfaceMuted,
        disabled = locked or handled,
        opacity = locked and 0.62 or (actionSpent and 0.56 or (handled and 0.82 or 1)),
        onClick = onClick,
        children = cardChildren,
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
            featured = false,
        })
    end
    return grid
end

function TrainingLocationComponents.TrainingLocationSection(props)
    local featuredLocation = nil
    local remainingLocations = {}
    for _, location in ipairs(props.locations or {}) do
        if location.id == "gym" and not featuredLocation then
            featuredLocation = location
        else
            table.insert(remainingLocations, location)
        end
    end
    local content = {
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
                Label("查看不消耗次数，处理事件会消耗", { fontSize = 8, fontColor = Theme.muted }),
            },
        },
    }
    if featuredLocation then
        local cardLocation = featuredLocation
        table.insert(content, TrainingLocationComponents.TrainingLocationCard {
            location = cardLocation,
            featured = true,
            onOpen = function()
                if props.onOpenLocation then props.onOpenLocation(cardLocation) end
            end,
            onUnavailable = props.onUnavailable,
            onOpenNpc = props.onOpenNpc,
            onUnknownNpc = props.onUnknownNpc,
        })
    end
    if #remainingLocations > 0 then
        table.insert(content, BuildGrid(
            remainingLocations, TrainingLocationComponents.TrainingLocationCard, props
        ))
    end
    return UI.Panel {
        width = "100%",
        gap = 9,
        children = content,
    }
end

function TrainingLocationComponents.LockedLocationSection(props)
    local expanded = props.expanded == true
    local count = #(props.locations or {})
    local arrow = Label(expanded and "^" or "v", { fontSize = 11, fontColor = Theme.muted })
    local grid = UI.SimpleGrid { columns = 2, gap = 8 }
    for _, location in ipairs(props.locations or {}) do
        local cardLocation = location
        local builder = (cardLocation.status == "locked"
            or cardLocation.status == "condition_met")
            and TrainingLocationComponents.LockedLocationCard
            or TrainingLocationComponents.TrainingLocationCard
        grid:AddChild(builder {
            location = cardLocation,
            onOpen = function()
                if props.onOpenLocation then props.onOpenLocation(cardLocation) end
            end,
            onUnavailable = props.onUnavailable,
            onOpenNpc = props.onOpenNpc,
            onUnknownNpc = props.onUnknownNpc,
            featured = false,
        })
    end
    local specialContent = UI.Panel {
        width = "100%",
        gap = 8,
        children = { grid },
    }
    specialContent:SetVisible(expanded)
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
            Label("特殊场地（" .. tostring(count) .. "）", {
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
            specialContent:SetVisible(expanded)
            if props.onExpandedChange then props.onExpandedChange(expanded) end
            UI.MarkLayoutDirty()
        end,
    }
    return UI.Panel {
        id = "tutorial-special-locations-section",
        width = "100%",
        gap = 8,
        children = { header, specialContent },
    }
end

return TrainingLocationComponents
