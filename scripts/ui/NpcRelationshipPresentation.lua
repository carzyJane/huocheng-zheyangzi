local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local PixelIcon = require("ui.PixelIcon")
local NpcData = require("data.NpcData")
local NpcRelationshipService = require("simulation.NpcRelationshipService")

local Presentation = {}

local ROUTE_STYLES = {
    lover = {
        icon = "♥", label = "恋人路线",
        background = { 232, 210, 210, 255 }, border = { 166, 111, 115, 255 },
        text = { 96, 72, 74, 255 }, selected = { 166, 111, 115, 255 },
    },
    friend = {
        icon = "◆", label = "挚友路线",
        background = { 207, 221, 216, 255 }, border = { 96, 127, 120, 255 },
        text = { 64, 91, 85, 255 }, selected = { 96, 127, 120, 255 },
    },
    mutual = {
        icon = "◇", label = "互赞之交",
        background = { 222, 222, 207, 255 }, border = { 126, 126, 104, 255 },
        text = { 83, 83, 69, 255 }, selected = { 126, 126, 104, 255 },
    },
}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.fontSize = props.fontSize or 11
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function IsBranchStage(stage)
    return stage and (stage.requiredRelationshipResult ~= nil
        or stage.id == "LOVER" or stage.id == "BEST_FRIEND")
end

local function VisibleStages(config, npcRelation)
    local result = {}
    local relationshipResult = npcRelation.relationshipResult
    for _, stage in ipairs(config.relationshipStages or {}) do
        if not IsBranchStage(stage)
            or (relationshipResult and stage.requiredRelationshipResult == relationshipResult) then
            table.insert(result, stage)
        end
    end
    return result
end

local function CurrentStage(config, npcRelation)
    local currentId = npcRelation.stage or npcRelation.relationshipStage
    for _, stage in ipairs(config.relationshipStages or {}) do
        if stage.id == currentId then return stage end
    end
    return (config.relationshipStages or {})[1]
end

function Presentation.RouteStyle(route)
    return ROUTE_STYLES[route]
end

function Presentation.ResultLabel(result)
    if result == "LOVER" or result == "lover" then return "恋人" end
    if result == "BEST_FRIEND" or result == "friend" then return "挚友" end
    if result == "MUTUAL_LIKES" or result == "mutual" then return "互赞之交" end
    if result == "FORMER_LOVER" then return "前任" end
    if result == "RELATIONSHIP_ENDED" then return "已解除" end
    return result or "尚未确定"
end

function Presentation.BuildPersonalityTags(config, options)
    options = options or {}
    local tags = config and config.personalityTags or {}
    if #tags == 0 then return nil end
    local children = {}
    local limit = math.min(#tags, options.limit or #tags)
    for index = 1, limit do
        local tag = tags[index]
        table.insert(children, Label(tag, {
            flexShrink = 0,
            fontSize = options.compact and 8 or 9,
            fontColor = Theme.muted,
            paddingHorizontal = options.compact and 4 or 6,
            paddingVertical = options.compact and 2 or 3,
            backgroundColor = Theme.backgroundSecondary,
            borderWidth = 1,
            borderColor = Theme.line,
            borderRadius = 0,
        }))
    end
    return UI.Panel {
        width = options.inline and nil or "100%",
        flexShrink = options.inline and 1 or 0,
        flexDirection = "row",
        flexWrap = options.inline and "nowrap" or "wrap",
        gap = 4,
        children = children,
    }
end

function Presentation.BuildStageTrack(config, npcRelation)
    local stages = VisibleStages(config, npcRelation)
    local currentStage = npcRelation.stage or npcRelation.relationshipStage
    local currentIndex = 1
    for index, stage in ipairs(stages) do
        if stage.id == currentStage then currentIndex = index end
    end

    local items = {}
    for index, stage in ipairs(stages) do
        local active = index == currentIndex
        local reached = index <= currentIndex
        table.insert(items, UI.Panel {
            flexGrow = 1,
            minWidth = 54,
            minHeight = 28,
            paddingHorizontal = 5,
            paddingVertical = 5,
            justifyContent = "center",
            alignItems = "center",
            backgroundColor = active and Theme.headerSecondary
                or (reached and Theme.backgroundSecondary or Theme.surfaceMuted),
            borderWidth = active and 2 or 1,
            borderColor = active and Theme.accent
                or (reached and Theme.lineStrong or Theme.line),
            borderRadius = 0,
            children = {
                Label((active and "◆ " or "") .. stage.label, {
                    fontSize = 9,
                    fontColor = active and Theme.textOnDark
                        or (reached and Theme.text or Theme.disabled),
                    textAlign = "center",
                }),
            },
        })
    end

    if config.relationshipBranches ~= false and not npcRelation.relationshipResult then
        table.insert(items, UI.Panel {
            flexGrow = 1, minWidth = 62, minHeight = 28,
            paddingHorizontal = 5, paddingVertical = 5,
            justifyContent = "center", alignItems = "center",
            backgroundColor = Theme.surfaceMuted,
            borderWidth = 1, borderColor = Theme.line, borderRadius = 0,
            children = { Label("关系分流", {
                fontSize = 9, fontColor = Theme.disabled, textAlign = "center",
            }) },
        })
    end

    return UI.Panel {
        width = "100%",
        gap = 6,
        children = {
            UI.Panel {
                width = "100%", minHeight = 18, flexDirection = "row",
                alignItems = "center", gap = 6,
                children = {
                    PixelIcon.Build(PixelIcon.Paths.hierarchy, 16),
                    Label("关系阶段", { fontSize = 10, fontColor = Theme.info }),
                },
            },
            UI.Panel {
                width = "100%", flexDirection = "row", flexWrap = "wrap", gap = 4,
                children = items,
            },
        },
    }
end

function Presentation.BuildEventContext(state, event)
    if not event or event.category ~= "npc" then return nil end
    local npcId = event.npcIds and event.npcIds[1]
    local config = npcId and NpcData.Get(npcId) or nil
    if not config then return nil end
    local npcRelation = NpcRelationshipService.EnsureState(state, npcId)
    if not npcRelation then return nil end

    local current = CurrentStage(config, npcRelation)
    local currentLabel = npcRelation.relationshipResult == "FORMER_LOVER"
        and "前任"
        or (current and current.label or "眼熟")
    local children = {
        PixelIcon.Build(PixelIcon.Paths.hierarchy, 17),
        UI.Panel {
            flexGrow = 1, minWidth = 0,
            children = {
                Label(config.name .. " · 当前关系：" .. currentLabel, {
                    width = "100%", fontSize = 11, fontColor = Theme.text,
                }),
            },
        },
    }
    if event.relationshipNode then
        table.insert(children, Label("◆ 关系节点", {
            flexShrink = 0, fontSize = 8, fontColor = Theme.accentDark,
            paddingHorizontal = 5, paddingVertical = 3,
            borderWidth = 1, borderColor = Theme.accentDark,
        }))
    end

    return UI.Panel {
        width = "100%",
        minHeight = 34,
        paddingHorizontal = 10,
        paddingVertical = 7,
        flexDirection = "row",
        alignItems = "center",
        gap = 8,
        backgroundColor = Theme.backgroundSecondary,
        borderLeftWidth = 3,
        borderLeftColor = event.relationshipNode and Theme.accentDark or Theme.lineStrong,
        children = children,
    }
end

function Presentation.BuildRelationshipNodeNotice(event)
    if not event or not event.relationshipNode then return nil end
    return UI.Panel {
        width = "100%",
        minHeight = 42,
        paddingHorizontal = 10,
        paddingVertical = 8,
        flexDirection = "row",
        alignItems = "center",
        gap = 8,
        backgroundColor = { 235, 231, 211, 255 },
        borderWidth = 1,
        borderColor = Theme.accentDark,
        borderRadius = 0,
        children = {
            Label("◆", { fontSize = 12, fontColor = Theme.accentDark }),
            Label(event.relationshipNodeText or "这次选择会改变之后的关系。", {
                flexGrow = 1, fontSize = 11, fontColor = Theme.text,
            }),
        },
    }
end

function Presentation.BuildStageChangeCard(change)
    if not change or change.changeType ~= "TRANSITION" then return nil end
    local route = change.route
    if not route and change.after == "恋人" then route = "lover" end
    if not route and change.after == "挚友" then route = "friend" end
    local style = ROUTE_STYLES[route]
    local title = style and "关系路线已经确定" or "关系阶段更新"
    local background = style and style.background or { 230, 224, 199, 255 }
    local border = style and style.border or Theme.accentDark
    local textColor = style and style.text or Theme.text
    local children = {
        Label((style and style.icon .. " " or "◆ ") .. title, {
            width = "100%", fontSize = 10, fontColor = border,
        }),
        Label(change.label .. "：" .. tostring(change.before) .. " → " .. tostring(change.after), {
            width = "100%", fontSize = 13, fontColor = textColor,
        }),
    }
    if style then
        table.insert(children, Label("路线已经写入人物关系，之后不会自动切换。", {
            width = "100%", fontSize = 9, fontColor = textColor,
        }))
    end

    return UI.Panel {
        width = "100%",
        minHeight = 58,
        paddingHorizontal = 11,
        paddingVertical = 9,
        gap = 5,
        backgroundColor = background,
        borderWidth = 1,
        borderColor = border,
        borderLeftWidth = 3,
        borderLeftColor = border,
        borderRadius = 0,
        children = children,
    }
end

return Presentation
