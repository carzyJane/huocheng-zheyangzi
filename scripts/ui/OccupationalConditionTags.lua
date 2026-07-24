local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local OccupationalConditionSystem = require("simulation.OccupationalConditionSystem")
local PixelIcon = require("ui.PixelIcon")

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
    local expanded = false
    local details = UI.Panel {
        width = "100%",
        visible = false,
        marginTop = 5,
        paddingTop = 8,
        gap = 7,
        borderTopWidth = 1,
        borderTopColor = Theme.line,
        children = {
            Label("当前状态", { fontSize = 8, fontColor = Theme.info }),
            Label(OccupationalConditionSystem.LevelDescription(condition), {
                width = "100%", fontSize = 9, fontColor = Theme.muted,
                whiteSpace = "normal", wordBreak = "break-word",
            }),
            Label("可能缓解", { fontSize = 8, fontColor = LEVEL_STYLES[0].accent }),
            Label(config.helpfulSummary or "规律恢复与适量活动。", {
                width = "100%", fontSize = 9, fontColor = LEVEL_STYLES[0].accent,
                whiteSpace = "normal", wordBreak = "break-word",
            }),
            Label("可能加重", { fontSize = 8, fontColor = Theme.accentDark }),
            Label(config.harmfulSummary or "疲劳、压力与长期重复负荷。", {
                width = "100%", fontSize = 9, fontColor = Theme.accentDark,
                whiteSpace = "normal", wordBreak = "break-word",
            }),
            Label("最近趋势：" .. OccupationalConditionSystem.TrendDescription(condition), {
                width = "100%", fontSize = 8, fontColor = Theme.info,
                whiteSpace = "normal", wordBreak = "break-word",
            }),
        },
    }
    local arrowGlyph = PixelIcon.Chevron("down", 14, { color = Theme.lineStrong })
    local arrow = UI.Panel {
        width = 20,
        height = 20,
        flexShrink = 0,
        justifyContent = "center",
        alignItems = "center",
        borderWidth = 1,
        borderColor = Theme.line,
        borderRadius = 0,
        backgroundColor = Theme.backgroundSecondary,
        children = { arrowGlyph },
    }
    local card = UI.Panel {
        width = "100%",
        minWidth = 0,
        paddingVertical = 8,
        gap = 4,
        cursor = "pointer",
        children = {
            UI.Panel {
                width = "100%",
                minWidth = 0,
                flexDirection = "row",
                alignItems = "center",
                gap = 8,
                children = {
                    UI.Panel {
                        minWidth = 0,
                        flexGrow = 1,
                        gap = 2,
                        children = {
                            Label("职业基础病", { fontSize = 8, fontColor = Theme.info }),
                            Label(condition.name or config.conditionName, {
                                width = "100%",
                                fontSize = 12,
                                fontWeight = "bold",
                                whiteSpace = "normal",
                                wordBreak = "break-word",
                                maxLines = 2,
                            }),
                        },
                    },
                    StatusTag(condition),
                    arrow,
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
            details,
        },
    }
    local function Toggle()
        expanded = not expanded
        details:SetVisible(expanded)
        arrowGlyph:SetDirection(expanded and "up" or "down")
    end
    card.props.onClick = Toggle
    card.focusable = true
    function card:OnKeyDown(key)
        if key == KEY_RETURN or key == KEY_SPACE then Toggle() end
    end
    return card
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
    local conditionChildren = {}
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
