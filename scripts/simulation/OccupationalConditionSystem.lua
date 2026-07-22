local Data = require("data.OccupationalConditionData")

local OccupationalConditionSystem = {}

local CONDITION_SCHEMA_VERSION = 1

local function CopyList(values)
    local copied = {}
    for _, value in ipairs(values or {}) do table.insert(copied, value) end
    return copied
end

local function Contains(values, target)
    for _, value in ipairs(values or {}) do
        if value == target then return true end
    end
    return false
end

local function Record(ledger, condition, direction, amount, sourceId, levelBefore)
    if not ledger then return end
    ledger.occupationalConditionChanges = ledger.occupationalConditionChanges or {}
    table.insert(ledger.occupationalConditionChanges, {
        conditionId = condition.id,
        direction = direction,
        amount = amount,
        sourceEventId = sourceId,
        levelBefore = levelBefore,
        levelAfter = condition.level,
    })
end

function OccupationalConditionSystem.Create(occupation)
    local config = Data.Get(occupation)
    return {
        id = config.conditionId,
        occupation = config.occupation,
        name = config.conditionName,
        level = 1,
        status = "active",
        reliefProgress = 0,
        aggravationProgress = 0,
        helpfulTags = CopyList(config.helpfulTags),
        harmfulTags = CopyList(config.harmfulTags),
        relatedBodyParts = CopyList(config.relatedBodyParts),
        definitionVersion = CONDITION_SCHEMA_VERSION,
        lastDirection = nil,
        lastChangedMonth = nil,
    }
end

function OccupationalConditionSystem.ChangeOccupation(state, nextOccupation)
    local config = Data.Get(nextOccupation)
    state.identity = state.identity or {}
    state.identity.category = config.occupation
    state.occupation = config.occupation
    state.occupationalCondition = OccupationalConditionSystem.Create(config.occupation)
    state.occupationRemarks = CopyList(config.remarks)
    return state.occupationalCondition
end

function OccupationalConditionSystem.Ensure(state)
    local occupation = state.identity and state.identity.category or state.occupation or "student"
    local config = Data.Get(occupation)
    state.occupation = config.occupation
    local condition = state.occupationalCondition
    if not condition or condition.occupation ~= config.occupation or condition.id ~= config.conditionId then
        condition = OccupationalConditionSystem.Create(config.occupation)
        state.occupationalCondition = condition
    else
        condition.level = math.max(0, math.min(4, condition.level or 1))
        condition.status = condition.level == 0 and "relieved" or "active"
        condition.reliefProgress = math.max(0, condition.reliefProgress or 0)
        condition.aggravationProgress = math.max(0, condition.aggravationProgress or 0)
        if condition.definitionVersion ~= CONDITION_SCHEMA_VERSION then
            condition.helpfulTags = CopyList(config.helpfulTags)
            condition.harmfulTags = CopyList(config.harmfulTags)
            condition.relatedBodyParts = CopyList(config.relatedBodyParts)
            condition.name = config.conditionName
            condition.definitionVersion = CONDITION_SCHEMA_VERSION
        end
    end
    if state.occupationRemarks == nil or state.occupationRemarksVersion ~= CONDITION_SCHEMA_VERSION then
        state.occupationRemarks = CopyList(config.remarks)
        state.occupationRemarksVersion = CONDITION_SCHEMA_VERSION
    end
    return condition
end

function OccupationalConditionSystem.AddRelief(state, ledger, amount, sourceId)
    local condition = OccupationalConditionSystem.Ensure(state)
    amount = math.max(0, amount or 0)
    if amount == 0 then return false end
    if ledger then ledger.occupationalHadHelpfulBehavior = true end
    if condition.level == 0 then
        condition.lastDirection = "relief"
        condition.lastChangedMonth = state.time and state.time.absoluteMonth or nil
        return false
    end
    local levelBefore = condition.level
    condition.reliefProgress = condition.reliefProgress + amount
    condition.aggravationProgress = 0
    local threshold = Data.ReliefThresholds[condition.level]
    if threshold and condition.reliefProgress >= threshold then
        condition.level = math.max(0, condition.level - 1)
        condition.reliefProgress = 0
        condition.status = condition.level == 0 and "relieved" or "active"
    end
    condition.lastDirection = "relief"
    condition.lastChangedMonth = state.time and state.time.absoluteMonth or nil
    Record(ledger, condition, "relief", amount, sourceId, levelBefore)
    return condition.level ~= levelBefore
end

function OccupationalConditionSystem.AddAggravation(state, ledger, amount, sourceId)
    local condition = OccupationalConditionSystem.Ensure(state)
    amount = math.max(0, amount or 0)
    if amount == 0 then return false end
    local ownsNeckPillow = state.economy
        and state.economy.ownedItems
        and state.economy.ownedItems.ergonomic_neck_pillow == true
    local isOfficeWorker = state.identity and state.identity.category == "office_worker"
    local absoluteMonth = state.time and state.time.absoluteMonth or 1
    if ownsNeckPillow and isOfficeWorker and absoluteMonth % 3 == 0
        and (not ledger or not ledger.neckPillowPreventedAggravation) then
        if ledger then ledger.neckPillowPreventedAggravation = true end
        return false
    end
    if ledger then ledger.occupationalHadNegativeBehavior = true end
    local levelBefore = condition.level
    condition.aggravationProgress = condition.aggravationProgress + amount
    condition.reliefProgress = 0
    if condition.aggravationProgress >= Data.AggravationThreshold then
        condition.level = math.min(4, condition.level + 1)
        condition.aggravationProgress = 0
        condition.status = "active"
    end
    condition.lastDirection = "aggravation"
    condition.lastChangedMonth = state.time and state.time.absoluteMonth or nil
    Record(ledger, condition, "aggravation", amount, sourceId, levelBefore)
    return condition.level ~= levelBefore
end

function OccupationalConditionSystem.ApplyTags(state, ledger, sourceId, tags, nature)
    local condition = OccupationalConditionSystem.Ensure(state)
    local helpful, harmful = false, false
    for _, tag in ipairs(tags or {}) do
        helpful = helpful or Contains(condition.helpfulTags, tag)
        harmful = harmful or Contains(condition.harmfulTags, tag)
    end
    if helpful and harmful then
        if nature == "harmful" then helpful = false else harmful = false end
    end
    if harmful then
        return OccupationalConditionSystem.AddAggravation(state, ledger, 1, sourceId)
    elseif helpful then
        return OccupationalConditionSystem.AddRelief(state, ledger, 1, sourceId)
    end
    return false
end

function OccupationalConditionSystem.ApplyTreatment(state, ledger, sourceId, partId)
    local condition = OccupationalConditionSystem.Ensure(state)
    if not partId or not Contains(condition.relatedBodyParts, partId) then return false end
    return OccupationalConditionSystem.AddRelief(state, ledger, 2, sourceId)
end

function OccupationalConditionSystem.ApplyRelatedAnomaly(state, ledger, sourceId, partId)
    local condition = OccupationalConditionSystem.Ensure(state)
    if not Contains(condition.relatedBodyParts, partId) then return false end
    return OccupationalConditionSystem.AddAggravation(state, ledger, 1, sourceId)
end

function OccupationalConditionSystem.SettleMonth(state, ledger)
    local condition = OccupationalConditionSystem.Ensure(state)
    local training = ledger.training or {}
    local facts = ledger.facts or {}
    if facts.BROKEN_SLEEP then
        OccupationalConditionSystem.ApplyTags(
            state, ledger, "occupational:broken_sleep",
            { "SLEEP_DISRUPTION" }, "harmful"
        )
    end
    if facts.HIGH_WORKLOAD then
        OccupationalConditionSystem.ApplyTags(
            state, ledger, "occupational:high_workload",
            { "OVERTIME", "LONG_SITTING" }, "harmful"
        )
    end
    local visits = training.actualVisits or training.gymVisits or 0
    if visits == 0 then
        OccupationalConditionSystem.AddAggravation(state, ledger, 1, "occupational:no_activity")
    elseif visits >= 4 then
        OccupationalConditionSystem.AddRelief(state, ledger, 1, "occupational:regular_activity")
    end
    if ledger.careerEventPolarity == "负面" then
        OccupationalConditionSystem.AddAggravation(state, ledger, 1, "occupational:career_load")
    end
    local live = state.liveState or {}
    if (live.stress or 0) >= 75 and facts.HEALTH_LOCATION_LOAD_HANDLED then
        OccupationalConditionSystem.AddAggravation(state, ledger, 1, "occupational:high_stress_work")
    end
    if not ledger.occupationalHadNegativeBehavior then
        OccupationalConditionSystem.AddRelief(
            state, ledger, 1, "occupational:no_related_negative_behavior"
        )
    end
    if condition.level >= 3 then ledger.occupationalTrainingEfficiencyMultiplier = 0.9 end
    return condition
end

function OccupationalConditionSystem.Label(condition)
    if not condition then return "职业基础病：未登记" end
    if condition.status == "relieved" or condition.level == 0 then
        return "职业基础病：" .. condition.name .. " · 已缓解"
    end
    return string.format("职业基础病：%s Lv.%d", condition.name, condition.level)
end

function OccupationalConditionSystem.LevelDescription(condition)
    local descriptions = {
        [0] = "已缓解，目前不再产生负面影响。",
        [1] = "偶尔出现，不影响正常活动。",
        [2] = "反复不适，相关负面事件更容易出现。",
        [3] = "已经开始影响生活和训练。",
        [4] = "明显加重，可能把长期问题升级成临时伤病。",
    }
    return descriptions[condition and condition.level or 1]
end

function OccupationalConditionSystem.TrendDescription(condition)
    if condition and condition.lastDirection == "relief" then return "最近似乎有所缓解。" end
    if condition and condition.lastDirection == "aggravation" then return "最近又开始反复。" end
    return "目前较为稳定。"
end

function OccupationalConditionSystem.Config(state)
    local condition = OccupationalConditionSystem.Ensure(state)
    return Data.Get(condition.occupation)
end

function OccupationalConditionSystem.RelatedEventChanceBonus(state)
    local condition = OccupationalConditionSystem.Ensure(state)
    return condition.level >= 2 and #condition.relatedBodyParts > 0 and 10 or 0
end

function OccupationalConditionSystem.CareerNegativeEventChanceBonus(state)
    local condition = OccupationalConditionSystem.Ensure(state)
    return condition.level >= 2 and 10 or 0
end

function OccupationalConditionSystem.RelatedEventWeightBonus(state, partId)
    local condition = OccupationalConditionSystem.Ensure(state)
    if condition.level < 2 or not Contains(condition.relatedBodyParts, partId) then return 0 end
    return condition.level >= 4 and 20 or 10
end

return OccupationalConditionSystem
