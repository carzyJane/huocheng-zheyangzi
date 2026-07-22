local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local RareTalentEntry = require("ui.RareTalentEntry")

local InitialBodyCard = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function StatRow(labelText, valueLabel, bar)
    return UI.Panel {
        width = "100%", minHeight = 28, flexDirection = "row", alignItems = "center", gap = 7,
        children = {
            Label(labelText, { width = 36, fontSize = 10, fontColor = Theme.muted }),
            valueLabel,
            bar,
        },
    }
end

local function ImpressionCell(labelText, valueLabel)
    return UI.Panel {
        flexGrow = 1, minHeight = 58, paddingHorizontal = 7, paddingVertical = 6, gap = 3,
        borderWidth = 1, borderColor = Theme.line, backgroundColor = Theme.surface,
        children = {
            Label(labelText, { fontSize = 9, fontColor = Theme.info }),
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
    local tagsPanel = UI.Panel { width = "100%", flexDirection = "row", flexWrap = "wrap", gap = 6 }
    local rareTalentButton, rareTalentModal, drawRareTalent = RareTalentEntry.Build(onRareTalentChange)

    local card = UI.Panel {
        width = "100%", padding = 14, gap = 12,
        borderWidth = 1, borderColor = Theme.lineStrong, backgroundColor = Theme.surface,
        children = {
            Label("02 初始身体档案", { fontSize = 12, fontColor = Theme.info }),
            UI.Panel { width = "100%", gap = 5, children = {
                StatRow("健康", healthValue, healthBar),
                StatRow("精力", energyValue, energyBar),
                StatRow("压力", stressValue, stressBar),
            } },
            UI.Panel { width = "100%", flexDirection = "row", gap = 6, children = {
                ImpressionCell("体型", bodyTypeLabel),
                ImpressionCell("力量", strengthLabel),
                ImpressionCell("耐力", enduranceLabel),
            } },
            UI.Panel { width = "100%", gap = 8, children = {
                UI.Panel { width = "100%", gap = 6, children = {
                    Label("身体备注", { fontSize = 9, fontColor = Theme.info }),
                    tagsPanel,
                } },
                UI.Panel {
                    width = "100%",
                    flexDirection = "row",
                    justifyContent = "flex-end",
                    children = { rareTalentButton },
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
        tagsPanel:ClearChildren()
        for index, tag in ipairs(profile.bodyTags or {}) do
            local occupational = index == 1
            tagsPanel:AddChild(UI.Panel {
                paddingHorizontal = 7, paddingVertical = 4,
                borderWidth = occupational and 2 or 1,
                borderColor = occupational and Theme.accentDark or Theme.line,
                backgroundColor = occupational and Theme.accentSoft or Theme.surfaceRaised,
                children = { Label(tag, { fontSize = 9, fontWeight = occupational and "bold" or nil }) },
            })
        end
    end

    return card, Update, rareTalentModal, drawRareTalent
end

return InitialBodyCard
