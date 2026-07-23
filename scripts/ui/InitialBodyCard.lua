local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local RareTalentEntry = require("ui.RareTalentEntry")
local PixelIcon = require("ui.PixelIcon")

local InitialBodyCard = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function StatRow(labelText, iconPath, valueLabel, bar)
    return UI.Panel {
        width = "100%", minHeight = 28, flexDirection = "row", alignItems = "center", gap = 7,
        children = {
            PixelIcon.Build(iconPath, 16),
            Label(labelText, { width = 30, fontSize = 10, fontColor = Theme.muted }),
            valueLabel,
            bar,
        },
    }
end

local function ImpressionCell(labelText, iconPath, valueLabel)
    return UI.Panel {
        flexGrow = 1, minHeight = 58, paddingHorizontal = 7, paddingVertical = 6, gap = 3,
        borderWidth = 1, borderColor = Theme.line, backgroundColor = Theme.surface,
        children = {
            UI.Panel {
                width = "100%", flexDirection = "row", alignItems = "center", gap = 4,
                children = {
                    PixelIcon.Build(iconPath, 16),
                    Label(labelText, { fontSize = 9, fontColor = Theme.info }),
                },
            },
            valueLabel,
        },
    }
end

function InitialBodyCard.Build(onRareTalentChange)
    local healthValue = Label("--", { width = 24, fontSize = 10 })
    local energyValue = Label("--", { width = 24, fontSize = 10 })
    local stressValue = Label("--", { width = 24, fontSize = 10 })
    local healthBar = UI.ProgressBar { value = 0, max = 100, flexGrow = 1, height = 8, fillColor = Theme.lineStrong }
    local energyBar = UI.ProgressBar { value = 0, max = 100, flexGrow = 1, height = 8, fillColor = Theme.lineStrong }
    local stressBar = UI.ProgressBar { value = 0, max = 100, flexGrow = 1, height = 8, fillColor = Theme.accentDark }
    local bodyTypeLabel = Label("尚未生成", { fontSize = 12, whiteSpace = "normal" })
    local strengthLabel = Label("尚未生成", { fontSize = 12, whiteSpace = "normal" })
    local enduranceLabel = Label("尚未生成", { fontSize = 12, whiteSpace = "normal" })
    local conditionNameLabel = Label("尚未生成", {
        flexGrow = 1,
        fontSize = 12,
        fontWeight = "bold",
        whiteSpace = "normal",
    })
    local conditionLevelLabel = Label("Lv.1", { fontSize = 10 })
    local conditionSummaryLabel = Label("尚未生成职业身体备注", {
        width = "100%",
        fontSize = 10,
        fontColor = Theme.muted,
        whiteSpace = "normal",
        wordBreak = "break-word",
    })
    local conditionCard = UI.Panel {
        width = "100%",
        minHeight = 62,
        paddingHorizontal = 10,
        paddingVertical = 8,
        gap = 6,
        borderWidth = 1,
        borderLeftWidth = 4,
        borderColor = Theme.lineStrong,
        borderLeftColor = Theme.accentDark,
        borderRadius = 0,
        backgroundColor = Theme.surface,
        children = {
            UI.Panel {
                width = "100%",
                minHeight = 22,
                flexDirection = "row",
                alignItems = "center",
                gap = 5,
                children = {
                    UI.Panel {
                        flexShrink = 0,
                        paddingHorizontal = 7,
                        paddingVertical = 4,
                        backgroundColor = Theme.line,
                        borderWidth = 1,
                        borderColor = Theme.lineStrong,
                        borderRadius = 0,
                        children = {
                            Label("职业基础病", {
                                fontSize = 9,
                                fontColor = Theme.textOnDark,
                            }),
                        },
                    },
                    Label("：", { flexShrink = 0, fontSize = 11, fontColor = Theme.muted }),
                    conditionNameLabel,
                    UI.Panel {
                        flexShrink = 0,
                        paddingHorizontal = 7,
                        paddingVertical = 3,
                        borderWidth = 1,
                        borderColor = Theme.line,
                        borderRadius = 0,
                        backgroundColor = Theme.background,
                        children = { conditionLevelLabel },
                    },
                },
            },
            conditionSummaryLabel,
        },
    }
    local firstRemarkLabel = Label("尚未生成", { fontSize = 9 })
    local secondRemarkLabel = Label("尚未生成", { fontSize = 9 })
    local function RemarkTag(label)
        return UI.Panel {
            paddingHorizontal = 8,
            paddingVertical = 5,
            borderWidth = 1,
            borderColor = Theme.line,
            borderRadius = 0,
            backgroundColor = Theme.surface,
            children = { label },
        }
    end
    local remarkTags = UI.Panel {
        flexGrow = 1,
        flexDirection = "row",
        flexWrap = "wrap",
        gap = 6,
        children = {
            RemarkTag(firstRemarkLabel),
            RemarkTag(secondRemarkLabel),
        },
    }
    local rareTalentButton, rareTalentModal, drawRareTalent = RareTalentEntry.Build(onRareTalentChange)

    local card = UI.Panel {
        width = "100%", padding = 14, gap = 12,
        borderWidth = 1, borderColor = Theme.lineStrong, backgroundColor = Theme.surface,
        children = {
            Label("02 初始身体档案", { fontSize = 12, fontColor = Theme.info }),
            UI.Panel { width = "100%", gap = 5, children = {
                StatRow("健康", PixelIcon.Paths.health, healthValue, healthBar),
                StatRow("精力", PixelIcon.Paths.energy, energyValue, energyBar),
                StatRow("压力", PixelIcon.Paths.stress, stressValue, stressBar),
            } },
            UI.Panel { width = "100%", flexDirection = "row", gap = 6, children = {
                ImpressionCell("体型", PixelIcon.Paths.bodyType, bodyTypeLabel),
                ImpressionCell("力量", PixelIcon.Paths.strength, strengthLabel),
                ImpressionCell("耐力", PixelIcon.Paths.healthScene, enduranceLabel),
            } },
            UI.Panel { width = "100%", gap = 8, children = {
                Label("身体备注", { fontSize = 10, fontColor = Theme.info }),
                conditionCard,
                UI.Panel {
                    width = "100%",
                    flexDirection = "row",
                    alignItems = "center",
                    justifyContent = "space-between",
                    gap = 8,
                    children = { remarkTags, rareTalentButton },
                },
            } },
        },
    }

    local function Update(profile)
        healthBar:SetValue(profile.health); healthValue:SetText(tostring(profile.health))
        energyBar:SetValue(profile.energy); energyValue:SetText(tostring(profile.energy))
        stressBar:SetValue(profile.stress); stressValue:SetText(tostring(profile.stress))
        bodyTypeLabel:SetText(profile.bodyType)
        strengthLabel:SetText(profile.strength)
        enduranceLabel:SetText(profile.endurance)
        local condition = profile.occupationalCondition or {}
        conditionNameLabel:SetText(condition.name or "未登记")
        conditionLevelLabel:SetText(condition.level == 0 and "已缓解"
            or ("Lv." .. tostring(condition.level or 1)))
        conditionSummaryLabel:SetText(profile.occupationalConditionSummary or "职业留下的长期身体问题")
        firstRemarkLabel:SetText(profile.occupationRemarks and profile.occupationRemarks[1] or "未登记")
        secondRemarkLabel:SetText(profile.occupationRemarks and profile.occupationRemarks[2] or "未登记")
        UI.MarkLayoutDirty()
    end

    return card, Update, rareTalentModal, drawRareTalent
end

return InitialBodyCard
