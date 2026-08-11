local UI = require("urhox-libs/UI")
local Theme = require("ui.Theme")
local ProfileComponents = require("ui.ProfileComponents")
local PixelIcon = require("ui.PixelIcon")
local ActiveBuffSystem = require("simulation.ActiveBuffSystem")
local CarAccidentData = require("data.CarAccidentData")
local DentalConditionService = require("simulation.DentalConditionService")
local DentalConditionData = require("data.DentalConditionData")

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
