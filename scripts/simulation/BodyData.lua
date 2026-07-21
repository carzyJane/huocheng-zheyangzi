local UnifiedState = require("core.UnifiedState")
local BodyImpressions = require("simulation.BodyImpressions")

local BodyData = {}

function BodyData.Current(state)
    UnifiedState.Ensure(state)
    local painLabel = "暂无公开异常"
    local strongest = nil
    for _, part in pairs(state.activeAnomalies) do
        if not strongest or part.level > strongest.level then strongest = part end
    end
    if strongest then
        painLabel = strongest.part .. "：" .. UnifiedState.AbnormalPartLabel(strongest.level)
    end

    return {
        currentPainAreas = painLabel,
        currentBodyComment = UnifiedState.BodySummary(state),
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
