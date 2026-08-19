local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local ProfileComponents = require("ui.ProfileComponents")
local PixelIcon = require("ui.PixelIcon")
local ActiveBuffSystem = require("simulation.ActiveBuffSystem")
local CarAccidentData = require("data.CarAccidentData")
local DentalConditionService = require("simulation.DentalConditionService")
local DentalConditionData = require("data.DentalConditionData")
local ColdConditionService = require("simulation.ColdConditionService")
local ColdConditionData = require("data.ColdConditionData")

local ProfileEffectsSection = {}

local function Label(text, props)
    props = props or {}
    props.text = text
    props.fontColor = props.fontColor or Theme.text
    props.flexShrink = props.flexShrink == nil and 1 or props.flexShrink
    return UI.Label(props)
end

local function FormatMultiplier(label, value)
    if not value or value == 1 then return nil end
    return string.format("%s ×%.2g", label, value)
end

local function BuffEffectText(buff)
    local effects = {
        FormatMultiplier("训练成长", buff.trainingGrowthModifier),
        FormatMultiplier("力量成长", buff.strengthGrowthMultiplier),
        FormatMultiplier("肌肉成长", buff.muscleGrowthMultiplier),
        FormatMultiplier("减脂效率", buff.fatLossMultiplier),
        FormatMultiplier("训练精力消耗", buff.trainingEnergyCostMultiplier),
    }
    if buff.preventDietFatGain then table.insert(effects, "饮食不再增加脂肪") end
    if buff.monthlyStressDelta then
        table.insert(effects, string.format("每月压力 %+.0f", buff.monthlyStressDelta))
    end
    if buff.monthlyEnergyDelta then
        table.insert(effects, string.format("每月精力 %+.0f", buff.monthlyEnergyDelta))
    end
    local visible = {}
    for _, effect in ipairs(effects) do
        if effect then table.insert(visible, effect) end
    end
    return #visible > 0 and table.concat(visible, "｜") or "效果正在运行，系统未提供进一步说明。"
end

local BUFF_SOURCE_LABELS = {
    ["kunkun event"] = "昆坤共同事件",
    store = "身体自救商店",
    ["father death"] = "父亲去世",
    ["car accident"] = "那辆车没有刹住",
    unknown = "来源未归档",
}

local function BuffSourceText(source)
    return BUFF_SOURCE_LABELS[source] or tostring(source or BUFF_SOURCE_LABELS.unknown)
end

local function EffectRow(icon, kind, name, meta, description, accentColor)
    return UI.Panel {
        width = "100%",
        paddingLeft = 9,
        paddingVertical = 8,
        gap = 4,
        borderLeftWidth = 2,
        borderLeftColor = accentColor,
        backgroundColor = Theme.backgroundSecondary,
        children = {
            UI.Panel {
                width = "100%",
                flexDirection = "row",
                alignItems = "center",
                gap = 7,
                children = {
                    PixelIcon.Build(icon, 15),
                    Label(kind, { fontSize = 8, fontColor = Theme.muted }),
                    Label(name, {
                        flexGrow = 1, minWidth = 0, fontSize = 12, fontWeight = "bold",
                        whiteSpace = "normal", wordBreak = "break-word",
                    }),
                    meta and Label(meta, {
                        fontSize = 8, fontColor = accentColor, textAlign = "right",
                    }) or nil,
                },
            },
            Label(description, {
                width = "100%", fontSize = 9, fontColor = Theme.muted,
                whiteSpace = "normal", wordBreak = "break-word",
            }),
        },
    }
end

function ProfileEffectsSection.Build(state)
    local children = {}
    local talent = state.rareTalent
    if talent then
        table.insert(children, EffectRow(
            PixelIcon.Paths.rareTalent,
            "天赋档案",
            talent.name or "未命名天赋",
            talent.rarity,
            (talent.description or "") .. "\n" .. (talent.effect or ""),
            Theme.accentDark
        ))
    end

    local buffs = ActiveBuffSystem.Ensure(state)
    for _, buff in ipairs(buffs) do
        table.insert(children, EffectRow(
            PixelIcon.Paths.warning,
            "临时效果",
            buff.name or buff.id,
            string.format("剩余 %d 个月", buff.remainingMonths or 0),
            BuffEffectText(buff) .. "\n来源：" .. BuffSourceText(buff.source),
            Theme.success
        ))
    end

    if DentalConditionService.IsActive(state) then
        local dental = DentalConditionService.Ensure(state)
        table.insert(children, EffectRow(
            PixelIcon.Paths.warning,
            "待治疗状态",
            "牙齿不适",
            string.format("未治疗 %d 个月", dental.untreatedMonths or 0),
            string.format(
                "健康可恢复空间 -%d｜每月压力 +%d｜不会自然恢复\n来源：咬到了",
                DentalConditionData.Discomfort.healthCapPenalty,
                DentalConditionData.Discomfort.monthlyStress
            ),
            Theme.danger
        ))
    end

    if ColdConditionService.IsActive(state) then
        local cold = ColdConditionService.Ensure(state)
        local definition = ColdConditionService.Definition(state)
        local descriptions = {
            cold = "精力恢复效率下降｜高消耗行为会增加恶化风险｜可以自然恢复",
            lingering = "每月压力 +5｜精力恢复效率进一步下降｜仍可通过充分休息恢复",
            post_infection = "基本没有明显症状｜高强度训练仍有额外风险",
            pneumonia = "感染持续三个月｜高强度训练禁止｜建议医院处理",
            pneumonia_recovery = "肺部感染恢复中｜避免高强度负荷",
            suspected_cardiac = "严重身体警告｜危险行为会明示游戏模拟猝死概率｜建议去医院检查",
            myocarditis = "高强度训练禁止｜进入较长恢复流程",
            myocarditis_recovery = "心脏仍在恢复｜避免高强度负荷",
        }
        table.insert(children, EffectRow(
            PixelIcon.Paths.warning,
            (cold.stage == "suspected_cardiac" or cold.stage == "myocarditis"
                or cold.stage == "pneumonia")
                and "严重身体警告" or "身体状态",
            definition and definition.label or "感染状态",
            cold.remainingMonths and string.format("剩余约 %d 个月", cold.remainingMonths)
                or "恢复取决于本月行为",
            string.format("健康临时上限 %d｜%s",
                definition and definition.healthCap or 100,
                descriptions[cold.stage] or "需要观察"),
            (cold.stage == "suspected_cardiac" or cold.stage == "myocarditis"
                or cold.stage == "pneumonia")
                and Theme.danger or Theme.accentDark
        ))
    end

    local accident = state.carAccidentState or {}
    for recordId, enabled in pairs(accident.permanentRecords or {}) do
        local record = enabled and CarAccidentData.PermanentRecords[recordId] or nil
        if record then
            table.insert(children, EffectRow(
                PixelIcon.Paths.health,
                "永久状态",
                record.name,
                "长期记录",
                record.description .. "\n来源：那辆车没有刹住",
                Theme.accentDark
            ))
        end
    end

    if #children == 0 then return nil end
    local count = #children
    return ProfileComponents.ModuleCard("天赋与效果", string.format("%d 项记录", count), children, {
        accentColor = Theme.accentDark,
    })
end

ProfileEffectsSection.BuffEffectText = BuffEffectText

return ProfileEffectsSection
