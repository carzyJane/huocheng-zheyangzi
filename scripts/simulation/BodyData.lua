local UnifiedState = require("core.UnifiedState")
local BodyImpressions = require("simulation.BodyImpressions")

local BodyData = {}

function BodyData.Current(state)
    UnifiedState.Ensure(state)
    if state.coldCondition and state.coldCondition.stage then
        local labels = {
            cold = "感冒", lingering = "感冒未愈", pneumonia = "肺炎",
            pneumonia_recovery = "肺炎恢复期", post_infection = "感染后恢复期",
            suspected_cardiac = "疑似心脏异常", myocarditis = "心肌炎",
            myocarditis_recovery = "心肌炎恢复期",
        }
        local label = labels[state.coldCondition.stage] or "疾病状态"
        return {
            currentPainAreas = label,
            currentBodyComment = state.coldCondition.stage == "suspected_cardiac"
                and "活动后的心跳很久没有完全缓下来，建议去医院检查。"
                or "当前恢复效率受到感染状态影响。",
        }
    end
    if state.activeIllness then
        return {
            currentPainAreas = state.activeIllness.label .. "：身体已经请病假",
            currentBodyComment = state.activeIllness.description,
        }
    end
    for _, injury in pairs(state.seriousBodyInjuries or {}) do
        return {
            currentPainAreas = (injury.part or "身体") .. "：严重伤病",
            currentBodyComment = UnifiedState.BodySummary(state),
        }
    end
    local painLabel = "暂无公开异常"
    local strongest = nil
    local hasUndiagnosed = false
    for _, part in pairs(state.activeAnomalies) do
        if not part.diagnosed then hasUndiagnosed = true end
        if not strongest or part.level > strongest.level then strongest = part end
    end
    if hasUndiagnosed then
        painLabel = "有些不舒服，具体情况尚未确认"
    elseif strongest then
        painLabel = strongest.part .. "：" .. UnifiedState.AbnormalPartLabel(strongest.level)
    end

    return {
        currentPainAreas = painLabel,
        currentBodyComment = UnifiedState.BodySummary(state),
    }
end

function BodyData.AnomalySummary(state)
    UnifiedState.Ensure(state)
    local anomalies = {}
    local recoveryPhases = {}
    local seriousInjuries = {}
    local hasUndiagnosed = false
    for id, anomaly in pairs(state.activeAnomalies or {}) do
        if not anomaly.diagnosed then hasUndiagnosed = true end
        table.insert(anomalies, {
            id = id,
            part = anomaly.part or id,
            level = anomaly.level or 1,
            levelLabel = UnifiedState.AbnormalPartLabel(anomaly.level or 1),
            remainingMonths = anomaly.remainingMonths or 1,
            sourceEventId = anomaly.sourceEventId,
            diagnosed = anomaly.diagnosed == true,
            diagnosedMonth = anomaly.diagnosedMonth,
            trainingGrowthModifier = ({ [1] = 1, [2] = 0.85, [3] = 0.6, [4] = 0.3 })[
                math.max(1, math.min(4, anomaly.level or 1))
            ],
        })
    end
    for id, phase in pairs(state.bodyRecoveryPhases or {}) do
        table.insert(recoveryPhases, {
            id = id,
            part = phase.part or id,
            remainingMonths = phase.remainingMonths or 1,
            sourceLevel = phase.sourceLevel or 1,
            sourceEventId = phase.sourceEventId,
        })
    end
    table.sort(recoveryPhases, function(a, b) return a.part < b.part end)
    for id, injury in pairs(state.seriousBodyInjuries or {}) do
        local labels = {
            pending_treatment = "等待处理",
            untreated = "尚未治疗",
            recovering_conservative = "保守治疗恢复中",
            recovering_surgery = "术后恢复中",
        }
        table.insert(seriousInjuries, {
            id = id,
            part = injury.part or id,
            status = injury.status,
            statusLabel = labels[injury.status] or "严重伤病",
            treatment = injury.treatment,
            remainingMonths = injury.remainingMonths,
        })
    end
    table.sort(seriousInjuries, function(a, b) return a.part < b.part end)
    if state.activeIllness then
        table.insert(anomalies, {
            id = state.activeIllness.id,
            part = state.activeIllness.label,
            level = 1,
            levelLabel = "身体已经请病假",
            remainingMonths = state.activeIllness.remainingMonths or 1,
            sourceEventId = state.activeIllness.sourceEventId,
            diagnosed = true,
        })
    end
    table.sort(anomalies, function(a, b)
        if a.level == b.level then return a.part < b.part end
        return a.level > b.level
    end)
    if #seriousInjuries > 0 then
        return {
            state = "SERIOUS", title = "严重伤病",
            anomalies = anomalies,
            recoveryPhases = recoveryPhases,
            seriousInjuries = seriousInjuries,
        }
    end
    if #anomalies == 0 then
        if #recoveryPhases > 0 then
            return {
                state = "RECOVERY",
                title = "恢复期",
                anomalies = {},
                recoveryPhases = recoveryPhases,
                seriousInjuries = seriousInjuries,
            }
        end
        return {
            state = "CLEAR", title = "身体无碍", anomalies = {}, recoveryPhases = {},
            seriousInjuries = {},
        }
    end
    if hasUndiagnosed then
        return {
            state = "UNDIAGNOSED",
            title = "有些不舒服",
            action = UnifiedState.HospitalPromptAvailable(state) and "要不去医院看看？" or nil,
            hospitalAvailable = UnifiedState.HospitalPromptAvailable(state),
            anomalies = anomalies,
            recoveryPhases = recoveryPhases,
            seriousInjuries = seriousInjuries,
        }
    end
    return {
        state = "DIAGNOSED",
        title = state.activeIllness and "生病了" or "",
        anomalies = anomalies,
        recoveryPhases = recoveryPhases,
        seriousInjuries = seriousInjuries,
    }
end

function BodyData.Profile(state)
    local _, stats = UnifiedState.Ensure(state)
    local latest = state.history and state.history[#state.history]
    local snapshot = latest and latest.bodyAttributeSnapshot
    if state.currentLedger and not state.currentLedger.settlement and state.currentLedger.bodyAttributeBefore then
        local before = state.currentLedger.bodyAttributeBefore
        snapshot = {
            delta = {
                weightKg = stats.weight - before.weightKg,
                bodyFatPercent = stats.bodyFat - before.bodyFatPercent,
                muscleMassKg = stats.muscleMass - before.muscleMassKg,
                strength = stats.strength - before.strength,
                endurance = stats.endurance - before.endurance,
            },
        }
    end
    local delta = snapshot and snapshot.delta or {
        weightKg = 0,
        bodyFatPercent = 0,
        muscleMassKg = 0,
        strength = 0,
        endurance = 0,
    }
    local summary = {}
    if delta.bodyFatPercent < 0 then table.insert(summary, "体脂有所下降。") end
    if delta.bodyFatPercent > 0 then table.insert(summary, "体脂略有上升。") end
    if delta.muscleMassKg > 0 then table.insert(summary, "肌肉量缓慢增加。") end
    if delta.strength > 0 then table.insert(summary, "力量继续增长。") end
    if delta.endurance > 0 then table.insert(summary, "耐力有所改善。") end
    if #summary == 0 then table.insert(summary, "各项身体数值暂时保持原位。") end
    return {
        weightKg = stats.weight,
        bodyFatPercent = stats.bodyFat,
        muscleMassKg = stats.muscleMass,
        strength = stats.strength,
        endurance = stats.endurance,
        delta = delta,
        monthlySummary = summary,
    }
end

function BodyData.Impressions(state)
    return BodyImpressions.Get(state)
end

function BodyData.ImpressionDescription(label)
    return BodyImpressions.Description(label)
end

return BodyData
