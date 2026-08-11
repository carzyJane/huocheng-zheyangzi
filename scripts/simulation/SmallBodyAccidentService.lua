local EconomySystem = require("simulation.EconomySystem")
local BodyInjurySystem = require("simulation.BodyInjurySystem")

local SmallBodyAccidentService = {}

local function HighestEligible(state)
    local partId, anomaly = BodyInjurySystem.Highest(state)
    return partId, anomaly
end

function SmallBodyAccidentService.IsEligible(state, event, hasGymOpportunity)
    local conditions = event.smallAccidentConditions or {}
    if conditions.requiresGymOpportunity and not hasGymOpportunity then return false end
    if conditions.requiresNoDental and state.dentalCondition
        and state.dentalCondition.active == true then return false end
    local _, anomaly = HighestEligible(state)
    local level = anomaly and (anomaly.level or 1) or 0
    if conditions.requiresAnomaly and not anomaly then return false end
    local anomalyMatches = level >= (conditions.minAnomalyLevel or 0)
        and level <= (conditions.maxAnomalyLevel or 4)
    local energyMatches = conditions.energyBelow
        and state.liveState and (state.liveState.energy or 100) < conditions.energyBelow
    local stressMatches = conditions.stressAtLeast
        and state.liveState and (state.liveState.stress or 0) >= conditions.stressAtLeast
    local illnessMatches = conditions.activeIllness and state.activeIllness ~= nil
    if conditions.anyCondition then
        return anomalyMatches or energyMatches or stressMatches or illnessMatches
    end
    if conditions.minAnomalyLevel and not anomalyMatches then return false end
    if conditions.energyBelow and not energyMatches then return false end
    return true
end

function SmallBodyAccidentService.Prepare(state, event)
    if event.smallAccidentConditions
        and event.smallAccidentConditions.doesNotRequireAnomalyTarget then
        return event
    end
    local partId, anomaly = HighestEligible(state)
    if not partId or not anomaly then return nil end
    event.targetAnomalyId = partId
    event.partId = partId
    event.accidentTargetLabel = anomaly.part or partId
    for _, choice in ipairs(event.choices or {}) do
        if choice.lowEnergyAnomalyAdjustment
            and state.liveState
            and (state.liveState.energy or 100) < (choice.lowEnergyThreshold or 20) then
            choice.anomalyAdjustment = choice.lowEnergyAnomalyAdjustment
        end
    end
    return event
end

function SmallBodyAccidentService.BlockReasonForChoice(state, choice)
    if choice and choice.requiresItemCharge
        and EconomySystem.ItemChargeCount(state, choice.requiresItemCharge) <= 0 then
        return "当前没有可用的冰敷袋。"
    end
    return nil
end

function SmallBodyAccidentService.ResolveChoice(state, ledger, event, choice)
    if choice.consumesItemCharge then
        if not EconomySystem.ConsumeItemCharge(state, choice.consumesItemCharge, 1) then
            return false
        end
        ledger.economy = ledger.economy or {}
        ledger.economy.itemEffectNotes = ledger.economy.itemEffectNotes or {}
        table.insert(ledger.economy.itemEffectNotes, "冰敷袋 -1。本次事故没有让异常升级。")
    end
    if choice.restrictsTargetHighConsumption and event.targetAnomalyId then
        ledger.bodyHighConsumptionRestrictions = ledger.bodyHighConsumptionRestrictions or {}
        ledger.bodyHighConsumptionRestrictions[event.targetAnomalyId] = true
        ledger.bodyHighConsumptionRestrictionLabel = event.accidentTargetLabel
    end
    return true
end

return SmallBodyAccidentService
