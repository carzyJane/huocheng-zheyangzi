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
    [0] = { background = { 205, 219, 208, 255 }, border = Theme.success },
    [1] = { background = Theme.accentSoft, border = Theme.accentDark },
    [2] = { background = { 224, 196, 145, 255 }, border = { 157, 105, 43, 255 } },
    [3] = { background = { 211, 164, 112, 255 }, border = { 145, 88, 44, 255 } },
    [4] = { background = { 207, 145, 136, 255 }, border = Theme.danger },
}

local function RemarkTag(text)
    return UI.Panel {
        paddingHorizontal = 7,
        paddingVertical = 4,
        borderWidth = 1,
        borderColor = Theme.line,
        backgroundColor = Theme.surfaceRaised,
        children = { Label(text, { fontSize = 9 }) },
    }
end

function OccupationalConditionTags.Build(state)
    local condition = OccupationalConditionSystem.Ensure(state)
    local config = OccupationalConditionSystem.Config(state)
    local style = LEVEL_STYLES[condition.level] or LEVEL_STYLES[1]
    local detailPanel = UI.Panel {
        width = "100%",
        visible = false,
        padding = 10,
        gap = 5,
        borderLeftWidth = 3,
        borderLeftColor = style.border,
        backgroundColor = Theme.surfaceRaised,
        children = {
            Label(OccupationalConditionSystem.Label(condition), {
                fontSize = 12, fontWeight = "bold", whiteSpace = "normal",
            }),
            Label(config.description, { fontSize = 10, whiteSpace = "normal" }),
            Label(OccupationalConditionSystem.LevelDescription(condition), {
                fontSize = 10, fontColor = Theme.muted, whiteSpace = "normal",
            }),
            Label("可能缓解：" .. config.helpfulSummary, {
                fontSize = 10, fontColor = Theme.success, whiteSpace = "normal",
            }),
            Label("可能加重：" .. config.harmfulSummary, {
                fontSize = 10, fontColor = Theme.accentDark, whiteSpace = "normal",
            }),
            Label(OccupationalConditionSystem.TrendDescription(condition), {
                fontSize = 9, fontColor = Theme.muted,
            }),
        },
    }
    local conditionTag = UI.Panel {
        flexShrink = 0,
        maxWidth = "100%",
        paddingHorizontal = 7,
        paddingVertical = 4,
        borderWidth = 2,
        borderColor = style.border,
        backgroundColor = style.background,
        cursor = "pointer",
        children = {
            Label(OccupationalConditionSystem.Label(condition), {
                fontSize = 9, fontWeight = "bold", whiteSpace = "normal",
            }),
        },
        onClick = function()
            detailPanel:SetVisible(not detailPanel:IsVisible())
        end,
    }
    return UI.Panel {
        width = "100%",
        gap = 7,
        children = {
            Label("身体备注", { fontSize = 10, fontColor = Theme.info }),
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                flexWrap = "wrap",
                gap = 8,
                children = {
                    conditionTag,
                    RemarkTag(state.occupationRemarks[1]),
                    RemarkTag(state.occupationRemarks[2]),
                },
            },
            detailPanel,
        },
    }
end

return OccupationalConditionTags
