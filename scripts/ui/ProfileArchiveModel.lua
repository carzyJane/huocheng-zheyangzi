local BodyData = require("simulation.BodyData")
local OccupationalConditionSystem = require("simulation.OccupationalConditionSystem")
local ActiveBuffSystem = require("simulation.ActiveBuffSystem")
local EconomySystem = require("simulation.EconomySystem")
local EconomyData = require("data.EconomyData")
local CarAccidentData = require("data.CarAccidentData")
local ColdConditionService = require("simulation.ColdConditionService")
local DentalConditionService = require("simulation.DentalConditionService")
local ProfileEffectsSection = require("ui.ProfileEffectsSection")

local ProfileArchiveModel = {}

local COLD_DESCRIPTIONS = {
    cold = "精力恢复效率下降，高消耗行为会增加恶化风险。",
    lingering = "每月压力增加，充分休息仍可进入恢复路线。",
    post_infection = "基本没有明显症状，高强度训练仍有额外风险。",
    pneumonia = "感染已经持续三个月，需要停止硬撑并及时处理。",
    pneumonia_recovery = "肺部感染正在恢复，应继续降低训练负荷。",
    suspected_cardiac = "活动后心跳久久不能平复，建议尽快去医院检查。",
    myocarditis = "高强度训练已锁定，需要经过较长恢复流程。",
    myocarditis_recovery = "心脏仍在恢复，应避免高强度负荷。",
}

local ANOMALY_HEALTH_CAPS = { [1] = 95, [2] = 85, [3] = 70, [4] = 50 }

local function ColdCurrentEffect(definition)
    if not definition then return nil end
    local effects = {}
    if definition.healthCap and definition.healthCap < 100 then
        table.insert(effects, "健康上限 -" .. tostring(100 - definition.healthCap))
    end
    if definition.energyRecoveryMultiplier and definition.energyRecoveryMultiplier < 1 then
        table.insert(effects, string.format("精力恢复效率 -%d%%",
            math.floor((1 - definition.energyRecoveryMultiplier) * 100 + 0.5)))
    end
    if definition.monthlyStress and definition.monthlyStress ~= 0 then
        table.insert(effects, string.format("每月压力 +%d", definition.monthlyStress))
    end
    return #effects > 0 and table.concat(effects, "　") or nil
end

local function Add(target, item)
    item.priority = item.priority or 0
    table.insert(target, item)
end

local function ActiveConditionCount(model)
    return #model.temporary + #model.longTerm + #model.permanent
end

function ProfileArchiveModel.Collect(state)
    local model = {
        temporary = {}, longTerm = {}, permanent = {}, maintenance = {},
        evaluations = BodyData.Impressions(state), talent = state.rareTalent,
    }
    local summary = BodyData.AnomalySummary(state)
    for _, anomaly in ipairs(summary.anomalies or {}) do
        Add(model.temporary, {
            id = "anomaly:" .. tostring(anomaly.id),
            name = anomaly.part .. "异常 Lv." .. tostring(anomaly.level),
            kind = "临时", source = anomaly.diagnosed and "身体异常" or "尚未确诊",
            impact = anomaly.levelLabel .. "；相关训练成长效率下降。",
            currentEffect = state.activeAnomalies
                and state.activeAnomalies[anomaly.id]
                and string.format("健康上限 -%d　训练成长效率 -%d%%",
                    100 - (ANOMALY_HEALTH_CAPS[anomaly.level or 1] or 95),
                    math.floor((1 - (anomaly.trainingGrowthModifier or 1)) * 100 + 0.5))
                or nil,
            recovery = string.format("当前阶段预计还需 %d 个月。", anomaly.remainingMonths or 1),
            priority = 30 + (anomaly.level or 1) * 10,
        })
    end
    for _, phase in ipairs(summary.recoveryPhases or {}) do
        Add(model.temporary, {
            id = "recovery:" .. tostring(phase.id), name = "恢复期：" .. phase.part,
            kind = "临时", source = "普通伤病恢复",
            impact = "基本不疼了，但同部位仍不适合突然增加负荷。",
            recovery = string.format("剩余 %d 个月。", phase.remainingMonths or 1), priority = 22,
        })
    end
    for _, injury in ipairs(summary.seriousInjuries or {}) do
        Add(model.longTerm, {
            id = "serious:" .. tostring(injury.id), name = injury.part .. "严重伤病",
            kind = "长期", source = "普通伤病恶化",
            impact = injury.statusLabel .. "，相关高强度训练受到限制。",
            recovery = injury.remainingMonths and string.format("当前疗程剩余 %d 个月。", injury.remainingMonths)
                or "需要完成治疗或恢复流程。", priority = 85,
        })
    end
    for _, condition in ipairs(OccupationalConditionSystem.EnsureAll(state)) do
        if (condition.level or 0) > 0 then
            local config = OccupationalConditionSystem.Config(state, condition)
            Add(model.longTerm, {
                id = "occupation:" .. tostring(condition.id),
                name = condition.name or config.conditionName,
                kind = "长期", source = "职业基础病",
                impact = config.summary or config.description or "职业重复负荷留下的长期问题。",
                recovery = "可能缓解：" .. (config.helpfulSummary or "规律恢复与适量活动。"),
                priority = 40 + (condition.level or 1) * 5,
                level = condition.level,
            })
        end
    end
    if ColdConditionService.IsActive(state) then
        local cold = ColdConditionService.Ensure(state)
        local definition = ColdConditionService.Definition(state)
        local critical = cold.stage == "suspected_cardiac" or cold.stage == "myocarditis"
            or cold.stage == "pneumonia"
        Add(critical and model.longTerm or model.temporary, {
            id = "cold:" .. tostring(cold.stage),
            name = definition and definition.label or "感染状态",
            kind = critical and "长期" or "临时", source = "感染状态",
            impact = COLD_DESCRIPTIONS[cold.stage] or "当前恢复效率受到影响。",
            currentEffect = ColdCurrentEffect(definition),
            recovery = cold.remainingMonths and string.format("剩余约 %d 个月。", cold.remainingMonths)
                or "恢复取决于休息和本月行为。",
            statusLabel = cold.diagnosed == true and "已诊断" or nil,
            priority = critical and 100 or 65,
        })
    end
    if DentalConditionService.IsActive(state) then
        local dental = DentalConditionService.Ensure(state)
        Add(model.longTerm, {
            id = "dental", name = "牙齿不适", kind = "长期", source = "咬到了",
            impact = "健康可恢复空间 -5，每月压力 +5，不会自然恢复。",
            currentEffect = "健康上限 -5　每月压力 +5",
            recovery = string.format("未治疗 %d 个月，需要去医院处理。", dental.untreatedMonths or 0),
            priority = 75,
        })
    end
    for id, discomfort in pairs(state.temporaryJointDiscomforts or {}) do
        if (discomfort.remainingMonths or 0) > 0 then
            Add(model.temporary, {
                id = "joint-discomfort:" .. tostring(id),
                name = discomfort.label or "关节不适", kind = "临时", source = "伤病代偿",
                impact = id == "ankle" and "腿部训练的动作稳定性受到影响。"
                    or "上肢训练的动作稳定性受到影响。",
                currentEffect = id == "ankle" and "腿部伤病风险 +10%"
                    or "上肢伤病风险 +10%",
                recovery = string.format("剩余约 %d 个月。",
                    math.max(1, (discomfort.remainingMonths or 2) - 1)),
                priority = 52,
            })
        end
    end
    local accident = state.carAccidentState or {}
    for recordId, enabled in pairs(accident.permanentRecords or {}) do
        local record = enabled and CarAccidentData.PermanentRecords[recordId] or nil
        if record then
            Add(model.permanent, {
                id = "accident:" .. recordId, name = record.name, kind = "永久",
                source = "那辆车没有刹住", impact = record.description,
                recovery = "该记录不会自然消失。", priority = 90,
            })
        end
    end
    local economy = EconomySystem.Ensure(state)
    local maintenanceSeen = {}
    for itemId, owned in pairs(economy.ownedItems or {}) do
        local item = owned and EconomyData.StoreById[itemId] or nil
        if item and item.shopType == "self_help" and not maintenanceSeen[item.id] then
            maintenanceSeen[item.id] = true
            Add(model.maintenance, {
                id = "owned:" .. itemId, name = item.name,
                kind = item.category == "TRAINING" and "训练装备" or "当前维护",
                source = "身体自救商店", impact = item.effectText,
                recovery = "长期生效", priority = 30,
            })
        end
    end
    for _, buff in ipairs(ActiveBuffSystem.Ensure(state)) do
        local item = {
            id = "buff:" .. tostring(buff.id), name = buff.name or buff.id,
            kind = buff.source == "store" and "当前维护" or "临时",
            source = buff.source == "store" and "身体自救商店" or tostring(buff.source or "状态效果"),
            impact = ProfileEffectsSection.BuffEffectText(buff),
            recovery = string.format("剩余 %d 个月。", buff.remainingMonths or 0), priority = 35,
        }
        Add(buff.source == "store" and model.maintenance or model.temporary, item)
    end
    for _, list in ipairs({ model.temporary, model.longTerm, model.permanent, model.maintenance }) do
        table.sort(list, function(a, b)
            if a.priority ~= b.priority then return a.priority > b.priority end
            return tostring(a.name) < tostring(b.name)
        end)
    end
    model.activeCount = ActiveConditionCount(model)
    model.important = {}
    local candidates = {}
    for _, list in ipairs({ model.permanent, model.longTerm, model.temporary }) do
        for _, item in ipairs(list) do table.insert(candidates, item) end
    end
    table.sort(candidates, function(a, b) return a.priority > b.priority end)
    for index = 1, math.min(3, #candidates) do table.insert(model.important, candidates[index]) end
    return model
end

return ProfileArchiveModel
