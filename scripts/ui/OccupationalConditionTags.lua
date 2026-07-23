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
    [0] = {
        accent = { 91, 119, 96, 255 },
        statusBackground = { 210, 222, 212, 255 },
        statusBorder = { 112, 139, 117, 255 },
    },
    [1] = {
        accent = { 151, 125, 76, 255 },
        statusBackground = { 230, 220, 193, 255 },
        statusBorder = { 158, 132, 82, 255 },
    },
    [2] = {
        accent = { 169, 126, 55, 255 },
        statusBackground = { 225, 207, 160, 255 },
        statusBorder = { 169, 126, 55, 255 },
    },
    [3] = {
        accent = { 158, 94, 45, 255 },
        statusBackground = { 220, 187, 151, 255 },
        statusBorder = { 158, 94, 45, 255 },
    },
    [4] = {
        accent = { 139, 76, 70, 255 },
        statusBackground = { 218, 181, 174, 255 },
        statusBorder = { 139, 76, 70, 255 },
    },
}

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
        children = { Label(text, { fontSize = 9 }) },
    }
end

local function StatusLabel(condition)
    if condition.level == 0 or condition.status == "relieved" then return "已缓解" end
    return "Lv." .. tostring(condition.level or 1)
end

local function CompactPhrases(text)
    return (text or "未记录"):gsub("。$", "")
end

local function DetailRow(title, body, color)
    return UI.Panel {
        width = "100%",
        gap = 2,
        children = {
            Label(title, { fontSize = 8, fontColor = Theme.info }),
            Label(body, {
                width = "100%",
                fontSize = 10,
                fontColor = color or Theme.text,
                whiteSpace = "normal",
                wordBreak = "break-word",
            }),
        },
    }
end

function OccupationalConditionTags.Build(state)
    local condition = OccupationalConditionSystem.Ensure(state)
    local config = OccupationalConditionSystem.Config(state)
    local style = LEVEL_STYLES[condition.level] or LEVEL_STYLES[1]
    local expanded = false

    local arrowLabel = Label("›", {
        width = 14,
        fontSize = 16,
        fontColor = Theme.info,
        textAlign = "right",
    })
    local statusTag = UI.Panel {
        flexShrink = 0,
        paddingHorizontal = 6,
        paddingVertical = 2,
        borderWidth = 1,
        borderColor = style.statusBorder,
        borderRadius = 0,
        backgroundColor = style.statusBackground,
        children = {
            Label(StatusLabel(condition), {
                fontSize = 8,
                fontColor = Theme.text,
            }),
        },
    }
    local details = UI.Panel {
        width = "100%",
        visible = false,
        opacity = 0,
        paddingTop = 8,
        gap = 8,
        borderTopWidth = 1,
        borderTopColor = Theme.line,
        children = {
            DetailRow("当前状态", OccupationalConditionSystem.LevelDescription(condition)),
            DetailRow("可能缓解", CompactPhrases(config.helpfulSummary), style.accent),
            DetailRow("可能加重", CompactPhrases(config.harmfulSummary), Theme.accentDark),
            DetailRow("最近趋势", OccupationalConditionSystem.TrendDescription(condition), Theme.muted),
        },
    }

    local function ToggleDetails()
        expanded = not expanded
        arrowLabel:SetText(expanded and "⌄" or "›")
        if expanded then
            details:SetVisible(true)
            details:SetOpacity(0)
            UI.MarkLayoutDirty()
            details:Animate({
                keyframes = { [0] = { opacity = 0 }, [1] = { opacity = 1 } },
                duration = 0.16,
                fillMode = "forwards",
            })
        else
            details:Animate({
                keyframes = { [0] = { opacity = 1 }, [1] = { opacity = 0 } },
                duration = 0.12,
                fillMode = "forwards",
                onComplete = function()
                    details:SetVisible(false)
                    UI.MarkLayoutDirty()
                end,
            })
        end
    end

    local conditionCard = UI.Panel {
        width = "100%",
        height = "auto",
        minHeight = 98,
        flexShrink = 0,
        paddingHorizontal = 11,
        paddingTop = 10,
        paddingBottom = 12,
        gap = 7,
        borderWidth = 1,
        borderLeftWidth = 3,
        borderColor = Theme.line,
        borderLeftColor = style.accent,
        borderRadius = 3,
        backgroundColor = Theme.surface,
        cursor = "pointer",
        onClick = function() ToggleDetails() end,
        children = {
            UI.Panel {
                width = "100%",
                minHeight = 18,
                flexDirection = "row",
                alignItems = "center",
                gap = 7,
                children = {
                    Label("身体备注", {
                        flexGrow = 1,
                        fontSize = 13,
                        fontWeight = "bold",
                        fontColor = Theme.text,
                    }),
                    statusTag,
                    arrowLabel,
                },
            },
            Label("职业基础病", {
                fontSize = 8,
                fontColor = style.accent,
            }),
            Label(condition.name, {
                width = "100%",
                fontSize = 16,
                fontWeight = "bold",
                whiteSpace = "normal",
                wordBreak = "break-word",
            }),
            Label(config.summary or CompactPhrases(config.description), {
                width = "100%",
                fontSize = 10,
                fontColor = Theme.muted,
                whiteSpace = "normal",
                wordBreak = "break-word",
                maxLines = 2,
            }),
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                flexWrap = "wrap",
                gap = 8,
                children = {
                    RemarkTag(state.occupationRemarks[1]),
                    RemarkTag(state.occupationRemarks[2]),
                },
            },
            details,
        },
    }

    return conditionCard
end

return OccupationalConditionTags
