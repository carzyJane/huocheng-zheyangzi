local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local OccupationalConditionSystem = require("simulation.OccupationalConditionSystem")

local OccupationalConditionTags = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local LEVEL_STYLES = {
    [0] = { accent = { 91, 119, 96, 255 }, background = { 210, 222, 212, 255 } },
    [1] = { accent = { 151, 125, 76, 255 }, background = { 230, 220, 193, 255 } },
    [2] = { accent = { 169, 126, 55, 255 }, background = { 225, 207, 160, 255 } },
    [3] = { accent = { 158, 94, 45, 255 }, background = { 220, 187, 151, 255 } },
    [4] = { accent = { 139, 76, 70, 255 }, background = { 218, 181, 174, 255 } },
}

local function StatusText(condition)
    if condition.level == 0 or condition.status == "relieved" then return "已缓解" end
    return "Lv." .. tostring(condition.level or 1)
end

local function StatusTag(condition)
    local style = LEVEL_STYLES[condition.level or 1] or LEVEL_STYLES[1]
    return UI.Panel {
        flexShrink = 0,
        paddingHorizontal = 6,
        paddingVertical = 2,
        borderWidth = 1,
        borderColor = style.accent,
        borderRadius = 0,
        backgroundColor = style.background,
        children = { Label(StatusText(condition), { fontSize = 8 }) },
    }
end

local function ConditionRow(state, condition)
    local config = OccupationalConditionSystem.Config(state, condition)
    return UI.Panel {
        width = "100%",
        minWidth = 0,
        paddingVertical = 8,
        gap = 4,
        children = {
            UI.Panel {
                width = "100%",
                minWidth = 0,
                flexDirection = "row",
                alignItems = "center",
                gap = 8,
                children = {
                    Label(condition.name or config.conditionName, {
                        minWidth = 0,
                        flexGrow = 1,
                        fontSize = 12,
                        fontWeight = "bold",
                        whiteSpace = "normal",
                        wordBreak = "break-word",
                        maxLines = 2,
                    }),
                    StatusTag(condition),
                },
            },
            Label(config.summary or config.description or "职业留下的长期身体问题", {
                width = "100%",
                minWidth = 0,
                fontSize = 9,
                fontColor = Theme.muted,
                whiteSpace = "normal",
                wordBreak = "break-word",
                maxLines = 1,
            }),
        },
    }
end

local function RemarkTag(text)
    return UI.Panel {
        minHeight = 24,
        paddingHorizontal = 7,
        paddingVertical = 4,
        justifyContent = "center",
        borderWidth = 1,
        borderColor = Theme.line,
        borderRadius = 0,
        backgroundColor = Theme.surfaceRaised,
        children = { Label(text or "未登记", { fontSize = 9 }) },
    }
end

function OccupationalConditionTags.Build(state)
    local conditions = OccupationalConditionSystem.EnsureAll(state)
    OccupationalConditionSystem.Ensure(state)
    local conditionChildren = {
        UI.Panel {
            width = "100%",
            flexDirection = "row",
            alignItems = "center",
            children = {
                Label("职业基础病", {
                    flexGrow = 1,
                    fontSize = 9,
                    fontColor = Theme.info,
                }),
                Label(string.format("%d 项", #conditions), {
                    fontSize = 9,
                    fontColor = Theme.muted,
                }),
            },
        },
    }
    for index, condition in ipairs(conditions) do
        table.insert(conditionChildren, ConditionRow(state, condition))
        if index < #conditions then
            table.insert(conditionChildren, UI.Divider {
                thickness = 1,
                color = Theme.line,
                spacing = 0,
            })
        end
    end

    local remarks = state.occupationRemarks or {}
    return UI.Panel {
        width = "100%",
        gap = 8,
        children = {
            Label("身体备注", {
                fontSize = 13,
                fontWeight = "bold",
            }),
            UI.Panel {
                width = "100%",
                minWidth = 0,
                paddingHorizontal = 11,
                paddingVertical = 8,
                borderWidth = 1,
                borderLeftWidth = 3,
                borderColor = Theme.line,
                borderLeftColor = Theme.accentDark,
                borderRadius = 0,
                backgroundColor = Theme.surface,
                children = conditionChildren,
            },
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                flexWrap = "wrap",
                gap = 8,
                children = {
                    RemarkTag(remarks[1]),
                    RemarkTag(remarks[2]),
                },
            },
        },
    }
end

return OccupationalConditionTags
