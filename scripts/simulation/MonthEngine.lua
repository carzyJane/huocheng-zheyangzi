local ConditionEvaluator = require("core.ConditionEvaluator")
local EffectExecutor = require("core.EffectExecutor")
local UnifiedState = require("core.UnifiedState")
local Definitions = require("data.Definitions")
local LifeBackgroundData = require("data.LifeBackgroundData")
local BodyImpressions = require("simulation.BodyImpressions")
local BodyEchoService = require("simulation.BodyEchoService")
local EventOriginService = require("simulation.EventOriginService")
local HealthLocationEngine = require("simulation.HealthLocationEngine")
local BodyComboEventEngine = require("simulation.BodyComboEventEngine")
local BodyComboEventData = require("data.BodyComboEventData")
local NpcEventData = require("data.NpcEventData")
local LifeStatusMajorEventData = require("data.LifeStatusMajorEventData")
local CareerMajorEventData = require("data.CareerMajorEventData")
local InjuryFeedbackService = require("simulation.InjuryFeedbackService")
local CareerEventEngine = require("simulation.CareerEventEngine")
local GameOverResult = require("simulation.GameOverResult")
local OccupationalConditionSystem = require("simulation.OccupationalConditionSystem")
local EconomySystem = require("simulation.EconomySystem")
local NpcData = require("data.NpcData")
local NpcEventService = require("simulation.NpcEventService")
local NpcLifecycleService = require("simulation.NpcLifecycleService")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local NpcInterestService = require("simulation.NpcInterestService")
local StudentCareerSystem = require("simulation.StudentCareerSystem")
local MajorEventScheduler = require("simulation.MajorEventScheduler")
local ActiveBuffSystem = require("simulation.ActiveBuffSystem")
local CareerMajorEventService = require("simulation.CareerMajorEventService")
local LifeStatusMajorEventService = require("simulation.LifeStatusMajorEventService")
local FatherIllnessService = require("simulation.FatherIllnessService")
local CarAccidentService = require("simulation.CarAccidentService")
local MajorMedicalEventPolicy = require("simulation.MajorMedicalEventPolicy")
local DebtSystem = require("simulation.DebtSystem")
local EmployeeMedicalInsuranceService = require("simulation.EmployeeMedicalInsuranceService")
local JingTaiService = require("simulation.JingTaiService")
local NpcUnlockResult = require("simulation.NpcUnlockResult")
local ZhouKaidanService = require("simulation.ZhouKaidanService")
local TrainingLocationService = require("simulation.TrainingLocationService")
local TrainingChallengeService = require("simulation.TrainingChallengeService")
local BodyInjurySystem = require("simulation.BodyInjurySystem")
local SeriousInjuryService = require("simulation.SeriousInjuryService")
local SmallBodyAccidentService = require("simulation.SmallBodyAccidentService")
local DentalConditionService = require("simulation.DentalConditionService")
local ColdConditionService = require("simulation.ColdConditionService")
local GymPartTimeService = require("simulation.GymPartTimeService")
local GymPartTimeIntroService = require("simulation.GymPartTimeIntroService")

local MonthEngine = {}

local function Clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

local function Round(value, digits)
    local factor = 10 ^ (digits or 0)
    return math.floor(value * factor + 0.5) / factor
end

local function EventSource(event)
    if event.source then return event.source end
    local category = tostring(event.category or ""):lower()
    if category == "npc" then return "npc" end
    if category == "career" then return "career" end
    if category == "body" or category == "body_combo" then return "body" end
    if category == "annual" then return "annual" end
    if category == "life" then return "life" end
    return "random"
end

local function EventHandlingPriority(event)
    if event.handlingPriority then return event.handlingPriority end
    if event.category == "FORCED_DECISION" or event.handling == "forced" then return "forced" end
    return event.occupiesMajorSlot and "major" or "normal"
end

local function CopyEvent(event)
    local choices = nil
    if event.choices then
        choices = {}
        for _, choice in ipairs(event.choices) do
            local effects = {}
            for _, effect in ipairs(choice.effects or {}) do
                local effectCopy = {}
                for key, value in pairs(effect) do effectCopy[key] = value end
                if effectCopy.type == "ABNORMAL_PART" then effectCopy.sourceEventId = event.id end
                table.insert(effects, effectCopy)
            end
            local choiceCopy = {}
            for key, value in pairs(choice) do choiceCopy[key] = value end
            choiceCopy.effects = effects
            if choice.resultText then
                choiceCopy.resultText = {}
                for _, line in ipairs(choice.resultText) do table.insert(choiceCopy.resultText, line) end
            end
            table.insert(choices, choiceCopy)
        end
    end
    return {
        id = event.id,
        kind = event.kind,
        category = event.category,
        source = EventSource(event),
        handlingPriority = EventHandlingPriority(event),
        priority = event.priority,
        title = event.title,
        body = event.body,
        status = event.status,
        handling = event.handling,
        choices = choices,
        relevantStatusKeys = event.relevantStatusKeys,
        decisionSignalKeys = event.decisionSignalKeys,
        againstBodyAdviceChoiceIds = event.againstBodyAdviceChoiceIds,
        effects = event.effects,
        bodyEventType = event.bodyEventType,
        smallAccidentConditions = event.smallAccidentConditions,
        accidentPoolCooldownMonths = event.accidentPoolCooldownMonths,
        partId = event.partId,
        cooldownMonths = event.cooldownMonths,
        partCooldownMonths = event.partCooldownMonths,
        baseWeight = event.baseWeight,
        type = event.type,
        npcIds = event.npcIds,
        locationIds = event.locationIds,
        earliestMonth = event.earliestMonth,
        preferredMonth = event.preferredMonth,
        expireMonth = event.expireMonth,
        canDefer = event.canDefer,
        schedulerManagedPending = event.schedulerManagedPending,
        foreshadowOnly = event.foreshadowOnly,
        systemFlavour = event.systemFlavour,
        conditionNpcId = event.conditionNpcId,
        guaranteedFromMonth = event.guaranteedFromMonth,
        retainPendingWhenConditionsChange = event.retainPendingWhenConditionsChange,
        schedulerPriorityAdjustment = event.schedulerPriorityAdjustment,
        storyStage = event.storyStage,
        revealedFlags = event.revealedFlags,
        eventBadge = event.eventBadge,
        eventCategory = event.eventCategory,
        eventNpcId = event.eventNpcId,
        relationshipNode = event.relationshipNode,
        relationshipNodeText = event.relationshipNodeText,
        awarenessReveals = event.awarenessReveals,
        isCareerMajorEvent = event.isCareerMajorEvent,
        isLifeStatusMajorEvent = event.isLifeStatusMajorEvent,
        jobKey = event.jobKey,
        minCareerMonths = event.minCareerMonths,
        dimension = event.dimension,
        requiredStatus = event.requiredStatus,
        minStatusMonths = event.minStatusMonths,
        extraTrigger = event.extraTrigger,
        earlyExtraTrigger = event.earlyExtraTrigger,
        trainingLocationUnlockId = event.trainingLocationUnlockId,
        trigger = event.trigger,
        locationId = event.locationId,
        eventType = event.eventType,
        bodyEchoReaction = event.bodyEchoReaction,
    }
end

local function AddEventFacts(event, ledger)
    for _, fact in ipairs(event.facts or {}) do
        EffectExecutor.AddFact(ledger, fact)
    end
end

local function GenerateContext(state)
    local current, stats = UnifiedState.Ensure(state)
    local stressCarry = math.floor((current.stress - 35) / 12)
    return {
        workload = Clamp(math.random(45, 82) + stressCarry, 0, 100),
        scheduleStability = Clamp(math.random(28, 68) - stressCarry, 0, 100),
        timeOwnership = Clamp(math.random(25, 62) - stressCarry, 0, 100),
        interruptionLevel = Clamp(math.random(35, 78) + stressCarry, 0, 100),
        mentalLoad = Clamp(math.random(45, 82), 0, 100),
        physicalDemand = Clamp(math.random(15, 42), 0, 100),
        sleepQuality = current.energy,
        recoveryCondition = current.health,
        gymAccessibility = Clamp(math.random(55, 90), 0, 100),
        socialPull = Clamp(math.random(25, 68), 0, 100),
    }
end

local WORK_STRESS_RANGES = {
    student = {
        default = { 1, 4 }, graduate_student = { 4, 8 }, high_school_student = { 3, 7 },
    },
    office_worker = {
        default = { 3, 6 }, technical_role = { 4, 8 }, administrative_role = { 3, 6 },
    },
    public_institution = {
        default = { 4, 7 }, medical_care = { 6, 10 }, education_role = { 4, 7 },
    },
    platform_worker = { default = { 4, 8 }, delivery_rider = { 5, 9 } },
    family_caregiver = { default = { 5, 9 } },
    freelancer = { default = { 1, 6 } },
}

local LIFE_ENERGY_COST_RANGES = {
    student = {
        default = { 5, 8 }, graduate_student = { 8, 12 }, high_school_student = { 7, 10 },
    },
    office_worker = {
        default = { 8, 12 }, technical_role = { 9, 13 }, administrative_role = { 7, 10 },
    },
    public_institution = {
        default = { 9, 13 }, medical_care = { 11, 15 }, education_role = { 8, 12 },
    },
    platform_worker = { default = { 12, 16 }, delivery_rider = { 12, 16 } },
    family_caregiver = { default = { 9, 13 } },
    freelancer = { default = { 6, 11 } },
}

function MonthEngine.MonthlyWorkStressRange(state)
    local identity = state.identity or {}
    local categoryRanges = WORK_STRESS_RANGES[identity.category] or WORK_STRESS_RANGES.student
    local range = categoryRanges[identity.subtype] or categoryRanges.default
    return range[1], range[2]
end

function MonthEngine.MonthlyLifeEnergyCostRange(state)
    local identity = state.identity or {}
    local categoryRanges = LIFE_ENERGY_COST_RANGES[identity.category] or LIFE_ENERGY_COST_RANGES.student
    local range = categoryRanges[identity.subtype] or categoryRanges.default
    return range[1], range[2]
end

local function ApplyMonthlyWorkStress(state, ledger)
    if state.employmentStatus == "unemployed" then return end
    local minimum, maximum = MonthEngine.MonthlyWorkStressRange(state)
    local delta = math.random(minimum, maximum)
    local energyMinimum, energyMaximum = MonthEngine.MonthlyLifeEnergyCostRange(state)
    local live = UnifiedState.Ensure(state)
    local before = { health = live.health, energy = live.energy, stress = live.stress }
    UnifiedState.ApplyDelta(state, ledger, "monthly_work_pressure", "liveState.stress", delta)
    local energyCost = math.random(energyMinimum, energyMaximum)
    local updated = UnifiedState.Ensure(state)
    if updated.stress >= 80 then energyCost = energyCost + 5
    elseif updated.stress >= 60 then energyCost = energyCost + 2 end
    UnifiedState.ApplyDelta(state, ledger, "monthly_life_energy", "liveState.energy", -energyCost)
    UnifiedState.RecordStateSnapshot(state, ledger, "monthly_work_pressure", nil, before)
    ledger.workStressImpact = {
        delta = delta,
        minimum = minimum,
        maximum = maximum,
    }
    ledger.lifeEnergyCost = {
        value = energyCost,
        minimum = energyMinimum,
        maximum = energyMaximum,
    }
end

local function ApplyCareerEvent(state, ledger)
    if state.employmentStatus == "unemployed" then return nil end
    local event = CareerEventEngine.Select(state)
    if not event then return nil end
    local copied = CopyEvent(event)
    AddEventFacts(event, ledger)
    local live = UnifiedState.Ensure(state)
    local before = { health = live.health, energy = live.energy, stress = live.stress }
    UnifiedState.ApplyEffects(state, ledger, event.id, event.effects)
    UnifiedState.RecordStateSnapshot(state, ledger, event.id, nil, before)
    ledger.careerEventPolarity = copied.polarity
    ledger.careerEventId = copied.id
    CareerEventEngine.MarkUsed(state, copied.id)
    return copied
end

function MonthEngine.BodyEventChance(state)
    UnifiedState.Ensure(state)
    local anomalyCount = 0
    for _ in pairs(state.activeAnomalies or {}) do anomalyCount = anomalyCount + 1 end
    local chance = anomalyCount == 0 and 10 or (anomalyCount == 1 and 18 or 26)
    local combo = BodyComboEventEngine.Ensure(state)
    local bonus = combo.bodyEventChanceBonusRemainingMonths > 0
        and combo.bodyEventChanceBonus or 0
    local enhancementBonus = state.enhancementSystem
        and state.enhancementSystem.bodyStartsAccounting and 10 or 0
    local occupationalBonus = OccupationalConditionSystem.RelatedEventChanceBonus(state)
    local crossEventReduction = state.crossEventBonuses
        and (state.crossEventBonuses.injuryRiskReductionCharges or 0) > 0 and 5 or 0
    local crossEventIncrease = state.crossEventBonuses
        and (state.crossEventBonuses.injuryRiskIncreaseCharges or 0) > 0 and 5 or 0
    return math.max(
        0,
        math.min(30, chance + bonus + enhancementBonus + occupationalBonus
            + crossEventIncrease - crossEventReduction)
    )
end

local function SelectForcedTrainingEvent(state, ledger)
    local waist = state.activeAnomalies and state.activeAnomalies.waist
    if not waist or (waist.level or 1) < 3 then return nil end
    ledger.bodyEventChance = MonthEngine.BodyEventChance(state)
    ledger.bodyEventRoll = 0
    ledger.bodyEventForced = true
    EffectExecutor.AddFact(ledger, "BODY_EVENT")
    local forcedEvent = CopyEvent(Definitions.WaistBlockEvent)
    if waist.diagnosed then
        forcedEvent.body = string.format("腰部异常达到 Lv.%d。本月无法前往健身房。", waist.level)
    else
        forcedEvent.body = "身体不适已经影响到本月训练。要不去医院看看？"
    end
    return forcedEvent
end

local function SelectBodyEvent(state, ledger, roll, eventIndex, hasGymOpportunity)
    if ledger.bodyEventChecked then return nil end
    ledger.bodyEventChecked = true
    local chance = MonthEngine.BodyEventChance(state)
    ledger.bodyEventChance = chance
    ledger.bodyEventRoll = roll or math.random(1, 100)
    if state.crossEventBonuses
        and (state.crossEventBonuses.injuryRiskReductionCharges or 0) > 0 then
        state.crossEventBonuses.injuryRiskReductionCharges =
            state.crossEventBonuses.injuryRiskReductionCharges - 1
        ledger.injuryRiskReductionConsumed = true
    end
    if state.crossEventBonuses
        and (state.crossEventBonuses.injuryRiskIncreaseCharges or 0) > 0 then
        state.crossEventBonuses.injuryRiskIncreaseCharges =
            state.crossEventBonuses.injuryRiskIncreaseCharges - 1
        ledger.injuryRiskIncreaseConsumed = true
    end
    if ledger.bodyEventRoll > chance then return nil end

    local function AbsoluteMonth(entry)
        if entry.absoluteMonth then return entry.absoluteMonth end
        return ((entry.year or 1) - 1) * 12 + (entry.month or 1)
    end

    local function OnCooldown(event)
        local now = state.time.absoluteMonth
        for index = #(state.history or {}), 1, -1 do
            local previous = state.history[index]
            local response = previous.responseEvent
            local elapsed = now - AbsoluteMonth(previous)
            if response and response.id == event.id and elapsed <= (event.cooldownMonths or 3) then
                return true
            end
            if event.bodyEventType == "SMALL_ACCIDENT"
                and response and response.bodyEventType == "SMALL_ACCIDENT"
                and elapsed <= (event.accidentPoolCooldownMonths or 2) then
                return true
            end
            if event.partId and response and response.partId == event.partId
                and elapsed <= (event.partCooldownMonths or 2) then
                return true
            end
            if elapsed > math.max(event.cooldownMonths or 3, event.partCooldownMonths or 2) then break end
        end
        return false
    end

    local function ContextAllowed(event)
        if not event.contexts then return true end
        for _, category in ipairs(event.contexts) do
            if state.identity and state.identity.category == category then return true end
        end
        return false
    end

    local live = UnifiedState.Ensure(state)
    local candidates = {}
    local function AddCandidate(event, weight)
        if not OnCooldown(event) and ContextAllowed(event) then
            table.insert(candidates, { event = event, weight = weight or event.baseWeight or 10 })
        end
    end
    for _, event in ipairs(Definitions.BodyEvents or {}) do
        local baseWeight = event.baseWeight or 10
        local weight = baseWeight
        local boost = event.boost
        if boost and ((boost.energyBelow and live.energy < boost.energyBelow)
            or (boost.healthBelow and live.health < boost.healthBelow)
            or (boost.stressAtLeast and live.stress >= boost.stressAtLeast)) then
            weight = weight + 8
        end
        weight = weight + OccupationalConditionSystem.RelatedEventWeightBonus(
            state, event.partId
        )
        weight = weight * BodyInjurySystem.EventWeightMultiplier(state, event.partId)
        if event.partId == "knee" then
            if EconomySystem.Owns(state, "basic_knee_sleeves") then weight = weight * 0.92 end
            if EconomySystem.Owns(state, "overpadded_knee_sleeves") then weight = weight * 0.95 end
        elseif event.partId == "waist" then
            if EconomySystem.Owns(state, "training_belt") then weight = weight * 0.9 end
            if EconomySystem.Owns(state, "secondhand_leather_belt") then weight = weight * 0.95 end
            if EconomySystem.Owns(state, "suspicious_posture_brace") then weight = weight * 0.97 end
        elseif event.partId == "shoulder" or event.partId == "wrist" then
            if EconomySystem.Owns(state, "wrist_wraps") then weight = weight * 0.94 end
        elseif event.partId == "ankle" then
            if EconomySystem.Owns(state, "unbranded_ankle_brace") then weight = weight * 0.95 end
        end
        weight = math.min(baseWeight * 3, weight)
        weight = math.max(1, math.floor(weight + 0.5))
        AddCandidate(event, weight)
    end

    local highestId, highest = nil, nil
    local levelOneId, levelOne = nil, nil
    local activeAnomalyCount = 0
    for id, anomaly in pairs(state.activeAnomalies or {}) do
        activeAnomalyCount = activeAnomalyCount + 1
        if not highest or (anomaly.level or 1) > (highest.level or 1) then
            highestId, highest = id, anomaly
        end
        if (anomaly.level or 1) == 1 and (anomaly.remainingMonths or 0) >= 1 then
            levelOneId, levelOne = id, anomaly
        end
    end
    for _, event in ipairs(Definitions.SmallBodyAccidentEvents or {}) do
        if SmallBodyAccidentService.IsEligible(state, event, hasGymOpportunity ~= false) then
            local weight = event.baseWeight or 8
            if live.energy < 30 then weight = weight + 5 end
            if highest and (highest.level or 1) >= 3 then weight = weight + 4 end
            AddCandidate(event, weight)
        end
    end
    for _, event in ipairs(Definitions.InjuryCompensationEvents or {}) do
        local anomaly = state.activeAnomalies and state.activeAnomalies[event.partId]
        if anomaly and (anomaly.level or 1) >= (event.minimumAnomalyLevel or 2) then
            local weight = (event.baseWeight or 13)
                * InjuryFeedbackService.RiskMultiplier(state, event.partId)
            AddCandidate(event, math.max(1, math.floor(weight + 0.5)))
        end
    end
    if highest then
        for _, event in ipairs(Definitions.BodyFollowupEvents or {}) do
            if event.id == "existing_anomaly_warning" and (highest.level or 1) >= 2 then
                AddCandidate(event)
            elseif event.id == "anomaly_compensation_warning" and activeAnomalyCount < 4 then
                AddCandidate(event)
            elseif event.id == "anomaly_false_recovery" and levelOne then
                AddCandidate(event)
            end
        end
    end
    local eligible = candidates
    if #eligible == 0 then return nil end

    local selected
    if eventIndex then
        selected = eligible[Clamp(eventIndex, 1, #eligible)].event
    else
        local totalWeight = 0
        for _, candidate in ipairs(eligible) do totalWeight = totalWeight + candidate.weight end
        local weightedRoll = math.random(1, totalWeight)
        for _, candidate in ipairs(eligible) do
            weightedRoll = weightedRoll - candidate.weight
            if weightedRoll <= 0 then selected = candidate.event break end
        end
    end
    if not selected then return nil end
    local event = CopyEvent(selected)
    event.facts = { "BODY_EVENT" }
    if event.bodyEventType == "SMALL_ACCIDENT" then
        event = SmallBodyAccidentService.Prepare(state, event)
        if not event then return nil end
    elseif event.id == "existing_anomaly_warning" and highest then
        event.targetAnomalyId = highestId
        if highest.diagnosed then
            event.body = string.format("%s的不适最近又出现了。它没有严重到阻止你行动，但也没有真的离开。", highest.part)
        end
    elseif event.id == "anomaly_false_recovery" and levelOne then
        event.targetAnomalyId = levelOneId
    elseif event.id == "anomaly_compensation_warning" then
        local availableParts = {}
        local labels = { shoulder = "肩部", knee = "膝部", wrist = "手腕", waist = "腰部" }
        for partId, label in pairs(labels) do
            if not state.activeAnomalies[partId] then
                table.insert(availableParts, { partId = partId, label = label })
            end
        end
        if #availableParts == 0 then return nil end
        event.compensationPart = availableParts[math.random(1, #availableParts)]
    elseif event.bodyEventType == "COMPENSATION" then
        event.targetAnomalyId = event.partId
    end
    BodyInjurySystem.DecorateEvent(state, event)
    EffectExecutor.AddFact(ledger, "BODY_EVENT")
    return event
end

function MonthEngine.SelectBodyEventForTest(state, ledger, roll, eventIndex)
    return SelectBodyEvent(state, ledger, roll, eventIndex)
end

function MonthEngine.SelectForcedTrainingEventForTest(state, ledger)
    return SelectForcedTrainingEvent(state, ledger)
end

local function ResponseEventCandidates(state, ledger)
    local candidates = {}
    for _, event in ipairs(Definitions.ResponseEvents) do
        local eligible = ConditionEvaluator.CheckAll(event.conditions, state, ledger)
        local retained = MajorEventScheduler.IsPending(state, event.id)
            and event.cancelWhenIneligible ~= true
        if eligible or retained then
            table.insert(candidates, CopyEvent(event))
        end
    end
    return candidates
end

local function GetCurrentAnnualPlan(state)
    for index = #(state.annualPlans or {}), 1, -1 do
        if state.annualPlans[index].year == state.time.year then
            return state.annualPlans[index]
        end
    end
    return nil
end

local function CalculatePlannedSessions(state)
    local plan = GetCurrentAnnualPlan(state)
    local range = plan and plan.hiddenWeeklyTargetRange or { 2, 2 }
    return math.random(range[1] * 4, range[2] * 5)
end

local function CalculateTrainingPreview(state, context, plannedSessions)
    local opportunityScore =
        context.scheduleStability * 0.25 +
        context.timeOwnership * 0.25 +
        context.gymAccessibility * 0.25 +
        (100 - context.interruptionLevel) * 0.25

    local lifeAllowance = Clamp(opportunityScore / 75, 0.2, 1.1)
    local center = Clamp(math.floor(plannedSessions * lifeAllowance + 0.5), 0, plannedSessions + 2)
    return {
        minimum = math.max(0, center - 1),
        maximum = math.min(plannedSessions + 2, center + 2),
    }
end

function MonthEngine.PrepareMonth(state, options)
    options = options or {}
    GymPartTimeService.Ensure(state)
    BodyEchoService.Expire(state)
    if StudentCareerSystem.PendingType(state) then
        print("[MonthEngine] skipped month preparation: mandatory career event pending")
        return false
    end
    local liveBeforeMonthRecovery = UnifiedState.Ensure(state)
    local seriousInjuryAtMonthStart = false
    for _, anomaly in pairs(state.activeAnomalies or {}) do
        if (anomaly.level or 1) >= 4 then
            seriousInjuryAtMonthStart = true
            break
        end
    end
    state.extremeRisksAtMonthStart = {
        health = liveBeforeMonthRecovery.health <= 0,
        energy = liveBeforeMonthRecovery.energy <= 0,
        stress = liveBeforeMonthRecovery.stress >= 100,
        seriousInjury = seriousInjuryAtMonthStart,
    }
    local hasExtremeRiskAtMonthStart = state.extremeRisksAtMonthStart.health
        or state.extremeRisksAtMonthStart.energy
        or state.extremeRisksAtMonthStart.stress
        or state.extremeRisksAtMonthStart.seriousInjury
    if not options.skipNpcAdvance then NpcLifecycleService.AdvanceMonth(state) end
    local healthZeroAtMonthStart = liveBeforeMonthRecovery.health <= 0
    if (state.time.absoluteMonth or 1) > 1
        and not options.skipMonthStart
        and not hasExtremeRiskAtMonthStart then
        UnifiedState.BeginMonth(state)
    end
    if not options.skipMonthStart then InjuryFeedbackService.AdvanceMonth(state) end
    SeriousInjuryService.AdvanceMonth(state)
    TrainingLocationService.CheckConditions(state)
    local _, statsAtMonthStart = UnifiedState.Ensure(state)
    local ledger = {
        year = state.time.year,
        month = state.time.month,
        context = GenerateContext(state),
        facts = {},
        statChanges = {},
        events = {},
        responseEvent = nil,
        selectedChoiceId = nil,
        healthLocationActionsUsed = 0,
        locationActionCounts = {},
        healthLocationHandledIds = {},
        trainingLocationHandledIds = {},
        serviceLocationHandledIds = {},
        bodyAdviceDecisionRecord = {
            viewedBodyAdviceBeforeDecision = false,
            ignoredRelevantBodySignal = false,
            choseAgainstBodyAdvice = false,
        },
        training = nil,
        aftermath = nil,
        settlement = nil,
        bodyAttributeBefore = {
            weightKg = statsAtMonthStart.weight,
            bodyFatPercent = statsAtMonthStart.bodyFat,
            muscleMassKg = statsAtMonthStart.muscleMass,
            strength = statsAtMonthStart.strength,
            endurance = statsAtMonthStart.endurance,
        },
    }

    ledger.annualPlan = GetCurrentAnnualPlan(state)
    ledger.plannedSessions = CalculatePlannedSessions(state)
    state.monthTrainingDecision = {
        resolved = false,
        sourceEventId = nil,
        plannedVisits = ledger.plannedSessions,
        finalVisits = ledger.plannedSessions,
        absenceReason = nil,
    }
    ledger.monthTrainingDecision = state.monthTrainingDecision
    if JingTaiService.IsTrainingBlocked(state) then
        ledger.trainingBlocked = true
        ledger.absenceReason = "jing_tai_rescue_recovery"
        state.monthTrainingDecision.resolved = true
        state.monthTrainingDecision.sourceEventId = "jing_tai_rescue_recovery"
        state.monthTrainingDecision.finalVisits = 0
        state.monthTrainingDecision.absenceReason = "jing_tai_rescue_recovery"
    end
    state.healthZeroAtMonthStart = healthZeroAtMonthStart

    ledger.events = {}
    if not options.skipMonthStart then
        DentalConditionService.AdvanceMonth(state, ledger)
        ColdConditionService.TryStartMonth(state, ledger)
    end
    local risks = state.extremeRisksAtMonthStart or {}
    risks.stress = risks.stress or UnifiedState.Ensure(state).stress >= 100
    local hasExtremeRisk = risks.health or risks.energy or risks.stress or risks.seriousInjury
    local careerMajorCandidate = (options.debugPreview or hasExtremeRisk)
        and nil or CareerMajorEventService.SelectCandidate(state)
    local lifeMajorCandidate = (options.debugPreview or hasExtremeRisk)
        and nil or LifeStatusMajorEventService.SelectCandidate(state)
    if not options.debugPreview and not hasExtremeRisk then ApplyMonthlyWorkStress(state, ledger) end
    local current = UnifiedState.Ensure(state)
    ledger.context.sleepQuality = current.energy
    ledger.context.recoveryCondition = current.health
    CareerMajorEventService.ApplyModifiers(state, ledger)
    ledger.trainingPreview = CalculateTrainingPreview(state, ledger.context, ledger.plannedSessions)
    local hasGymVisitOpportunity = (ledger.trainingPreview.maximum or 0) > 0
    local forcedEvent = SeriousInjuryService.BuildPendingEvent(state)
        or DentalConditionService.BuildPendingEvent(state)
    local comboEvent = nil
    local scheduledMajorEvent = nil
    if forcedEvent then
        -- A newly created serious injury must be handled before ordinary body
        -- warnings, NPC stories, or career events.
    elseif hasExtremeRisk then
        local selectedCombo = BodyComboEventEngine.Select(state)
        if selectedCombo then
            comboEvent = CopyEvent(selectedCombo)
            local waist = state.activeAnomalies and state.activeAnomalies.waist
            if comboEvent.id == "serious_injury_warning"
                and waist and (waist.level or 1) >= 4 then
                comboEvent = CopyEvent(BodyComboEventData.WaistLevelFourEmergency)
                local surgery = comboEvent.choices and comboEvent.choices[1]
                if surgery then
                    local quote = EmployeeMedicalInsuranceService.Quote(state, surgery.cost)
                    surgery.baseMedicalCost = quote.baseCost
                    surgery.insuranceQuote = quote
                    surgery.cost = quote.actualCost
                    surgery.consequenceHint = EmployeeMedicalInsuranceService.CostHint(
                        quote, "健康 -8 / 术后恢复 4 个月"
                    )
                end
            elseif comboEvent.id == "serious_injury_warning" then
                comboEvent = CopyEvent(
                    SeriousInjuryService.BuildLevelFourEmergencyEvent(state)
                        or selectedCombo
                )
            end
            if comboEvent and comboEvent.id
                and comboEvent.id:find("level_four_emergency", 1, true) then
                local partId = comboEvent.id:match("^(.-)_level_four_emergency") or "waist"
                local prelude = InjuryFeedbackService.EmergencyPrelude(state, partId, 4)
                if prelude then comboEvent.body = prelude .. "\n\n" .. comboEvent.body end
            end
        end
    else
        forcedEvent = SelectForcedTrainingEvent(state, ledger)
        if not forcedEvent then
            local selectedCombo = BodyComboEventEngine.Select(state)
            if selectedCombo then comboEvent = CopyEvent(selectedCombo) end
        end
    end
    if not forcedEvent and not comboEvent then
        local candidates = ResponseEventCandidates(state, ledger)
        if not options.debugPreview then
            local gymPartTimeIntro = GymPartTimeIntroService.SelectCandidate(state)
            if gymPartTimeIntro then table.insert(candidates, gymPartTimeIntro) end
        end
        if careerMajorCandidate then table.insert(candidates, CopyEvent(careerMajorCandidate)) end
        if lifeMajorCandidate then table.insert(candidates, CopyEvent(lifeMajorCandidate)) end
        if not options.debugPreview then
            local locationUnlockEvent = TrainingLocationService.SelectUnlockEvent(state)
            if locationUnlockEvent then
                table.insert(candidates, CopyEvent(locationUnlockEvent))
            end
        end
        if not options.debugPreview then
            local systemNpcEvent = NpcEventService.SelectSystemEvent(state)
            if systemNpcEvent then table.insert(candidates, CopyEvent(systemNpcEvent)) end
        end
        if not options.debugPreview and (hasGymVisitOpportunity
            or NpcInterestService.IsRemoteGuaranteeDue(state)) then
            local npcEvent
            if hasGymVisitOpportunity then
                npcEvent = NpcEventService.SelectMonthlyEvent(state, "gym")
            else
                npcEvent = NpcEventService.SelectFocusedMonthlyEvent(state, "gym", false)
            end
            if npcEvent then
                local copiedNpcEvent = CopyEvent(npcEvent)
                copiedNpcEvent.schedulerPriorityAdjustment =
                    (copiedNpcEvent.schedulerPriorityAdjustment or 0)
                    + NpcInterestService.EventScoreBonus(state, npcEvent)
                if NpcInterestService.EventFulfillsGuarantee(state, npcEvent) then
                    copiedNpcEvent.schedulerPriorityAdjustment =
                        copiedNpcEvent.schedulerPriorityAdjustment
                        + NpcInterestService.GuaranteedEventPriorityBonus
                end
                table.insert(candidates, copiedNpcEvent)
            end
        elseif not options.debugPreview then
            NpcEventService.QueueDueEvents(state)
        end
        local bodyEvent = SelectBodyEvent(state, ledger, nil, nil, hasGymVisitOpportunity)
        if bodyEvent then
            bodyEvent.schedulerManagedPending = false
            table.insert(candidates, bodyEvent)
        end
        scheduledMajorEvent = MajorEventScheduler.Select(state, candidates)
    elseif not options.debugPreview then
        NpcEventService.QueueDueEvents(state)
        MajorEventScheduler.QueueCandidates(state, ResponseEventCandidates(state, ledger))
    end
    if not options.debugPreview then BodyComboEventEngine.AdvanceChanceBonusMonth(state) end
    ledger.responseEvent = forcedEvent or comboEvent or scheduledMajorEvent
    if ledger.responseEvent then
        BodyInjurySystem.DecorateEvent(state, ledger.responseEvent)
        ColdConditionService.DecorateEvent(state, ledger.responseEvent, ledger)
    end
    EventOriginService.Capture(state, ledger.responseEvent)
    local selectedCareerMajor = ledger.responseEvent
        and ledger.responseEvent.isCareerMajorEvent == true
    if not options.debugPreview and not hasExtremeRisk and not selectedCareerMajor then
        local careerEvent = ApplyCareerEvent(state, ledger)
        if careerEvent then table.insert(ledger.events, 1, careerEvent) end
        local afterCareerEvent = UnifiedState.Ensure(state)
        ledger.context.sleepQuality = afterCareerEvent.energy
        ledger.context.recoveryCondition = afterCareerEvent.health
    end
    for npcId, awarenessStage in pairs(
        ledger.responseEvent and ledger.responseEvent.awarenessReveals or {}
    ) do
        NpcRelationshipService.SetAwareness(state, npcId, awarenessStage)
    end
    if not options.debugPreview then
        NpcInterestService.ApplyMonthlyEncounter(state, ledger, {
            canEncounter = hasGymVisitOpportunity
                and not hasExtremeRisk
                and ledger.trainingBlocked ~= true,
        })
    end
    EconomySystem.EnsureMonth(state, ledger)
    HealthLocationEngine.GenerateMonth(state, ledger)

    state.currentLedger = ledger
    state.phase = "MONTH_ACTIVE"
    print(string.format("[MonthEngine] prepared year %d month %d", ledger.year, ledger.month))
    return true
end

local revisedCareerEvents = {
    ["HS-M01"] = true, ["HS-M02"] = true, ["HS-M04"] = true, ["HS-M05"] = true,
    ["EDU-M04"] = true, ["RID-M01"] = true, ["RID-M02"] = true, ["RID-M04"] = true,
    ["FRE-M04"] = true,
}

local function RevisedEventDefinition(state, event)
    if not event then return nil end
    if NpcEventData.RevisedEventIds[event.id] then
        return NpcEventService.Get(event.id)
    end
    if revisedCareerEvents[event.id] then return CareerMajorEventData.Get(event.id) end
    if event.id == "SIN-M02" or event.id == "PET-M01" then
        return LifeStatusMajorEventService.PersonalizeEvent(state, LifeStatusMajorEventData.Get(event.id))
    end
end

-- Older saves store the full current event, including its executable choices.
function MonthEngine.RefreshRevisedContent(state)
    ActiveBuffSystem.Ensure(state)
    local ledger = state.currentLedger
    if not ledger or ledger.settlement then return end
    local event = ledger.responseEvent
    if event and not LifeStatusMajorEventService.IsAgeEligible(state, event) then
        ledger.responseEvent = nil
        MajorEventScheduler.CancelPending(state, event.id)
        EventOriginService.Capture(state, nil)
    else
        local revised = RevisedEventDefinition(state, event)
        if revised then
            local current = CopyEvent(revised)
            BodyInjurySystem.DecorateEvent(state, current)
            ColdConditionService.DecorateEvent(state, current, ledger)
            ledger.responseEvent = current
            EventOriginService.Capture(state, current)
        end
    end
    for _, locations in ipairs({ ledger.healthLocations or {}, ledger.trainingLocationEvents or {} }) do
        for _, location in pairs(locations) do
            for _, slot in ipairs({ "npcLocationEvent", "npcIntroEvent" }) do
                local saved = location[slot]
                local revised = saved and NpcEventData.RevisedEventIds[saved.id] and NpcEventService.Get(saved.id)
                if revised then
                    location[slot] = CopyEvent(revised)
                    local prompt = slot == "npcLocationEvent" and "npcLocationPrompt" or "npcIntroPrompt"
                    location[prompt] = revised.title
                    ColdConditionService.DecorateEvent(state, location[slot], ledger)
                end
            end
        end
    end
end

function MonthEngine.ReconcileCurrentLedger(state)
    local ledger = state.currentLedger
    if not ledger or ledger.settlement or #(ledger.statChanges or {}) > 0 then return false end
    ledger.statChanges = ledger.statChanges or {}
    local current = UnifiedState.Ensure(state)
    ledger.context = ledger.context or {}
    ledger.context.sleepQuality = current.energy
    ledger.context.recoveryCondition = current.health
    return #ledger.statChanges > 0
end

function MonthEngine.MarkBodyAdviceViewed(state)
    local ledger = state.currentLedger
    if not ledger or ledger.settlement then return false end
    ledger.bodyAdviceDecisionRecord = ledger.bodyAdviceDecisionRecord or {}
    ledger.bodyAdviceDecisionRecord.viewedBodyAdviceBeforeDecision = true
    return true
end

local function SimulateTraining(state, ledger)
    local current = UnifiedState.Ensure(state)
    local context = ledger.context
    local preview = ledger.trainingPreview
    local availableWindows = math.random(preview.minimum, math.max(preview.minimum, preview.maximum))
    local sessionMultiplier = ledger.trainingSessionMultiplier
    if ledger.trainingBlocked then sessionMultiplier = 0 end
    if sessionMultiplier ~= nil then
        availableWindows = math.floor(availableWindows * Clamp(sessionMultiplier, 0, 1) + 0.5)
    end
    availableWindows = math.max(0, availableWindows + (ledger.trainingSessionDelta or 0))
    if ledger.facts.LOCATION_TRAINING_WINDOW_SPENT then
        availableWindows = math.max(0, availableWindows - 1)
    end
    local outcome = ledger.responseOutcome or {}
    local reservedWindow = outcome.reservedWindow or 0
    if ledger.npcGymVisitRequired and not ledger.trainingBlocked then
        reservedWindow = math.max(1, reservedWindow)
    end
    availableWindows = math.max(availableWindows, reservedWindow)
    local ordinaryWindows = math.max(0, availableWindows - reservedWindow)

    local inertia = 0.60
    local bodyAvailability =
        context.recoveryCondition * 0.45 +
        context.sleepQuality * 0.30 +
        current.health * 0.25
    local bodyFactor = Clamp(bodyAvailability / 70, 0.35, 1.05)

    if ledger.facts.KEPT_SMALL_WINDOW then
        inertia = inertia + 0.18
    end
    if ledger.facts.POSTPONED_RESTART then
        inertia = inertia - 0.55
    end
    if ledger.facts.CHOSE_REST then
        bodyFactor = bodyFactor + 0.1
    end

    local ordinaryVisits = Clamp(
        math.floor(ordinaryWindows * inertia * bodyFactor + 0.5),
        0,
        ordinaryWindows
    )
    local decidedVisit = ledger.trainingBlocked and 0 or (outcome.decidedVisit or 0)
    local decidedEffective = ledger.trainingBlocked and 0 or (outcome.decidedEffectiveSession or 0)
    if ledger.npcGymVisitRequired and not ledger.trainingBlocked then
        decidedVisit = math.max(1, decidedVisit)
        decidedEffective = math.max(1, decidedEffective)
    end
    local decidedLight = ledger.trainingBlocked and 0 or (outcome.decidedLightSession or 0)
    local decidedMissed = outcome.decidedMissedWindow or 0
    local actualVisits = decidedVisit + ordinaryVisits
    local effectiveSessions = decidedEffective + ordinaryVisits
    local trainingDecision = ledger.monthTrainingDecision
    if trainingDecision and trainingDecision.resolved then
        actualVisits = trainingDecision.finalVisits
        if ledger.facts.LOCATION_TRAINING_WINDOW_SPENT then
            actualVisits = math.max(0, actualVisits - 1)
        end
        effectiveSessions = actualVisits
        ordinaryVisits = actualVisits
        decidedVisit = 0
        decidedEffective = 0
    end
    local socialVisits = outcome.decidedSocialVisit or 0

    if actualVisits == 0 then
        EffectExecutor.AddFact(ledger, "NO_GYM")
    elseif actualVisits == 1 then
        EffectExecutor.AddFact(ledger, "TRAINED_ONCE")
    else
        EffectExecutor.AddFact(ledger, "TRAINED_REGULARLY")
    end

    ledger.training = {
        plannedSessions = ledger.plannedSessions,
        gymVisits = actualVisits,
        availableWindows = availableWindows,
        actualVisits = actualVisits,
        effectiveSessions = effectiveSessions,
        lightSessions = decidedLight,
        excessiveSessions = 0,
        cancelledSessions = math.max(0, ledger.plannedSessions - actualVisits),
        interruptionReasons = {},
        socialVisits = socialVisits,
        missedWindows = math.max(0, ordinaryWindows - ordinaryVisits) + decidedMissed,
        decidedVisit = decidedVisit,
        decidedEffectiveSession = decidedEffective,
        decidedLightSession = decidedLight,
        decidedMissedWindow = decidedMissed,
        ordinaryVisits = ordinaryVisits,
        ordinaryEffectiveSessions = ordinaryVisits,
        ordinaryMissedSessions = math.max(
            0,
            math.max(0, ledger.plannedSessions - actualVisits) - decidedMissed
        ),
        blocked = ledger.trainingBlocked == true,
        absenceReason = trainingDecision and trainingDecision.absenceReason or ledger.absenceReason,
    }
    if ledger.facts.HIGH_WORKLOAD then table.insert(ledger.training.interruptionReasons, "工作或研究负荷") end
    if ledger.facts.BROKEN_SLEEP then table.insert(ledger.training.interruptionReasons, "睡眠连续性") end
    if ledger.facts.SCHEDULE_INTERRUPTED then table.insert(ledger.training.interruptionReasons, "日程中断") end
end

local function GenerateAnnualReport(state)
    local months = {}
    for index = #state.history, 1, -1 do
        local ledger = state.history[index]
        if ledger.year == state.time.year then
            table.insert(months, 1, ledger)
        elseif (ledger.year or 0) < state.time.year then
            break
        end
    end
    local planned, visits, effective, excessive = 0, 0, 0, 0
    local disappearedMonths = 0
    local challengeHighlights = {}
    for _, ledger in ipairs(months) do
        planned = planned + (ledger.training.plannedSessions or 0)
        visits = visits + (ledger.training.gymVisits or ledger.training.actualVisits or 0)
        effective = effective + (ledger.training.effectiveSessions or 0)
        excessive = excessive + (ledger.training.excessiveSessions or 0)
        if (ledger.training.gymVisits or ledger.training.actualVisits or 0) == 0 then disappearedMonths = disappearedMonths + 1 end
        local challenge = ledger.trainingChallengeResult
        if challenge and (challenge.first or challenge.personalBest) then
            table.insert(challengeHighlights, string.format("%d 月 · %s：%s",
                ledger.month, challenge.title, challenge.text))
        end
    end
    local plan = GetCurrentAnnualPlan(state)
    local ratio = planned > 0 and visits / planned or 0
    local actualText
    if ratio >= 0.9 then
        actualText = "计划没散。\n只是生活偶尔要求重新排队。"
    elseif ratio >= 0.55 then
        actualText = "计划没散。\n只是执行节奏变了。"
    else
        actualText = "计划写得很完整。\n实际执行用了另一套文件。"
    end
    if disappearedMonths >= 3 then actualText = actualText .. "\n忙起来时，你会直接消失。" end
    if excessive > 0 then actualText = actualText .. "\n错过以后，你偶尔试图补交。" end

    local current = UnifiedState.Ensure(state)
    local impressions = BodyImpressions.Get(state)
    local bodyText
    if effective > 0 then
        bodyText = string.format("还不算强壮，仍是%s。\n但身体上已经留下训练痕迹。", impressions.bodyType)
    else
        bodyText = string.format("目前仍是%s。\n身体变化暂时拒绝提供证据。", impressions.bodyType)
    end
    if next(state.activeAnomalies) then
        bodyText = bodyText .. "\n部分位置对此保留意见。"
    end

    local importantName, importantText = "暂无"
    local importantNpcId, importantNpcState = nil, nil
    for _, npcId in ipairs(NpcData.Order) do
        if NpcRelationshipService.IsRelevant(state, npcId) then
            local npcState = NpcRelationshipService.EnsureState(state, npcId)
            if not importantNpcState
                or (npcState.relationshipResult and not importantNpcState.relationshipResult)
                or (npcState.trust or 0) > (importantNpcState.trust or 0) then
                importantNpcId, importantNpcState = npcId, npcState
            end
        end
    end
    if importantNpcId then
        local npc = NpcData.Get(importantNpcId)
        importantName = npc.name
        importantText = importantNpcState.currentState or "你们留下了一些共同记录。"
    end

    local endingTitle, endingText
    if ratio >= 0.7 then
        endingTitle = "训练有了固定位置"
        endingText = "它不再只是临时兴趣。"
    elseif effective >= 12 then
        endingTitle = "训练挤进了生活"
        endingText = "位置不大，但已经固定。"
    else
        endingTitle = "计划仍在申请位置"
        endingText = "答案还没稳定。身体记得你开始过。"
    end

    return {
        playerName = state.playerName or "本人",
        year = state.time.year,
        initialWish = state.initialWish,
        commitment = plan and plan.commitment or "KEEP_REGULAR",
        plannedSessions = planned,
        gymVisits = visits,
        effectiveSessions = effective,
        actualText = actualText,
        bodyText = bodyText,
        bodyType = impressions.bodyType,
        lifeState = ratio >= 0.7 and "训练开始固定下来"
            or (ratio >= 0.4 and "生活反复重新排班" or "计划长期候场"),
        importantPerson = importantName,
        importantPersonText = importantText,
        trainingChallengeText = #challengeHighlights > 0 and table.concat(challengeHighlights, "\n") or nil,
        endingTitle = endingTitle,
        endingText = endingText,
        unlocks = { "第二年专项安排", "新职业事件", "新地点互动" },
        identification = ratio >= 0.75
            and "训练尚未成为生活中心，但已经拥有了一个固定座位。"
            or "训练仍在申请固定位置。生活尚未完成审批。",
    }
end

local function SettleMonth(state, ledger)
    local current, stats = UnifiedState.Ensure(state)
    local attributeBefore = ledger.bodyAttributeBefore or {
        weightKg = stats.weight,
        bodyFatPercent = stats.bodyFat,
        muscleMassKg = stats.muscleMass,
        strength = stats.strength,
        endurance = stats.endurance,
    }
    if ledger.jingTaiRescue then
        ledger.bodyAttributeSnapshot = {
            before = attributeBefore,
            after = {
                weightKg = stats.weight,
                bodyFatPercent = stats.bodyFat,
                muscleMassKg = stats.muscleMass,
                strength = stats.strength,
                endurance = stats.endurance,
            },
            delta = {
                weightKg = 0,
                bodyFatPercent = 0,
                muscleMassKg = 0,
                strength = 0,
                endurance = 0,
            },
        }
        ledger.settlement = {
            energyDelta = 0,
            healthWear = 0,
            headline = "人生运行终止报告在完成前被撤回。",
            detail = "本月训练立即结束。静态拒绝把急救称为复活。",
        }
        BodyImpressions.Refresh(state, true)
        return
    end

    local occupationalCondition = OccupationalConditionSystem.SettleMonth(state, ledger)
    if occupationalCondition and occupationalCondition.level >= 3 then
        UnifiedState.ApplyDelta(
            state, ledger, "occupational_condition:monthly_health",
            "liveState.health", -2
        )
    end

    local sessions = ledger.training.effectiveSessions
    if sessions > 0 then
        state.body.movementExperience = state.body.movementExperience + sessions
    end
    local trainingEnergyCost = math.min(22, math.ceil(
        (ledger.training.actualVisits or sessions) * 0.9
        * (ledger.trainingEnergyCostMultiplier or 1)
    ))
    if (ledger.training.actualVisits or 0) > 0 then
        if EconomySystem.Owns(state, "lifting_straps") then
            trainingEnergyCost = trainingEnergyCost - 2
        end
        if EconomySystem.Owns(state, "returned_weightlifting_shoes") then
            trainingEnergyCost = trainingEnergyCost - 1
        end
    end
    local economyMonth = EconomySystem.EnsureMonth(state, ledger)
    if (ledger.training.actualVisits or 0) > 0 and economyMonth.flags.energyGel then
        trainingEnergyCost = trainingEnergyCost + 2
    end
    local injuryTrainingEffects = BodyInjurySystem.TrainingEffects(state)
    if sessions > 0 then
        trainingEnergyCost = trainingEnergyCost + injuryTrainingEffects.extraEnergyCost
        ledger.bodyInjuryTrainingEffects = injuryTrainingEffects
    end
    trainingEnergyCost = math.max(0, trainingEnergyCost)
    UnifiedState.ApplyDelta(state, ledger, "month_training", "liveState.energy", -trainingEnergyCost)

    local postTraining = UnifiedState.Ensure(state)
    local healthWear = 0
    if postTraining.energy < 30 then healthWear = healthWear + 2 end
    if postTraining.stress >= 75 then healthWear = healthWear + 2 end
    if next(state.activeAnomalies or {}) then healthWear = healthWear + 1 end
    if ledger.facts.BROKEN_SLEEP then healthWear = healthWear + 1 end
    healthWear = math.min(5, healthWear)
    if healthWear > 0 then
        UnifiedState.ApplyDelta(state, ledger, "month_body_wear", "liveState.health", -healthWear)
    end

    if (ledger.training.actualVisits or 0) > 0
        and EconomySystem.Owns(state, "resistance_band") then
        UnifiedState.ApplyDelta(
            state, ledger, "equipment:resistance_band", "liveState.health", 3
        )
    end
    if (ledger.training.actualVisits or 0) > 0
        and EconomySystem.Owns(state, "npc_tangbo_large_bottle") then
        UnifiedState.ApplyDelta(
            state, ledger, "equipment:tangbo_large_bottle", "liveState.energy", 1
        )
    end
    -- Compatibility for a current-month save made before the vending catalogue
    -- migration. New snapshots no longer stock protein shakes.
    if (ledger.training.actualVisits or 0) > 0 and economyMonth.flags.proteinShake then
        UnifiedState.ApplyDelta(
            state, ledger, "vending:protein_shake", "liveState.health", 1
        )
    end

    local lightSessions = ledger.training.lightSessions or 0
    local regularSessions = math.max(0, sessions - lightSessions)
    local live = UnifiedState.Ensure(state)
    local healthTotal, energyTotal, stressTotal, samples = live.health, live.energy, live.stress, 1
    local lowestEnergy, highestStress = live.energy, live.stress
    for _, sample in ipairs(ledger.stateHistory or {}) do
        healthTotal = healthTotal + sample.after.health
        energyTotal = energyTotal + sample.after.energy
        stressTotal = stressTotal + sample.after.stress
        lowestEnergy = math.min(lowestEnergy, sample.after.energy)
        highestStress = math.max(highestStress, sample.after.stress)
        samples = samples + 1
    end
    local averages = {
        health = healthTotal / samples,
        energy = energyTotal / samples,
        stress = stressTotal / samples,
    }
    local recoveryModifier = (ledger.trainingGrowthModifier or 1.0)
        * (ledger.occupationalTrainingEfficiencyMultiplier or 1.0)
        * injuryTrainingEffects.growthMultiplier
    if EconomySystem.Owns(state, "training_logbook") then
        recoveryModifier = recoveryModifier * 1.02
    end
    if ledger.heavyTraining then
        if EconomySystem.Owns(state, "training_belt") then
            recoveryModifier = recoveryModifier * 1.05
        end
        if EconomySystem.Owns(state, "secondhand_leather_belt") then
            recoveryModifier = recoveryModifier * 1.02
        end
    end
    if averages.energy < 40 or averages.stress >= 70 or averages.health < 50 then
        recoveryModifier = recoveryModifier * 0.4
    elseif averages.energy < 60 or averages.stress >= 40 then
        recoveryModifier = recoveryModifier * 0.7
    end
    local muscleDelta = (regularSessions * 0.06 + lightSessions * 0.03) * recoveryModifier
        * (ledger.trainingMuscleGrowthMultiplier or 1)
    local fatDelta = (regularSessions * -0.04 + lightSessions * -0.02) * recoveryModifier
        * (ledger.trainingFatLossMultiplier or 1)
    local weightDelta = muscleDelta - sessions * 0.02
    if ledger.facts.IRREGULAR_MEALS and not ledger.preventDietFatGain then
        fatDelta = fatDelta + 0.1
        weightDelta = weightDelta + 0.05
    end
    local enduranceGrowthMultiplier = 1
    if EconomySystem.Owns(state, "coach_lost_stopwatch") then
        enduranceGrowthMultiplier = enduranceGrowthMultiplier * 1.04
    end
    if economyMonth.flags.energyGel then
        enduranceGrowthMultiplier = enduranceGrowthMultiplier * 1.06
    end
    local enduranceDelta = math.floor(
        (sessions / 2) * recoveryModifier * enduranceGrowthMultiplier + 0.5
    )
    UnifiedState.ApplyDelta(state, ledger, "month_training", "playerStats.weight", weightDelta)
    UnifiedState.ApplyDelta(state, ledger, "month_training", "playerStats.bodyFat", fatDelta)
    UnifiedState.ApplyDelta(state, ledger, "month_training", "playerStats.muscleMass", muscleDelta)
    local strengthGrowthMultiplier = ledger.trainingStrengthGrowthMultiplier or 1
    if EconomySystem.Owns(state, "npc_kunkun_tight_vest") then
        strengthGrowthMultiplier = strengthGrowthMultiplier * 1.02
    end
    UnifiedState.ApplyDelta(state, ledger, "month_training", "playerStats.strength", math.floor(
        math.max(0, sessions - 1) * recoveryModifier * strengthGrowthMultiplier + 0.5
    ))
    UnifiedState.ApplyDelta(state, ledger, "month_training", "playerStats.endurance", enduranceDelta)
    current, stats = UnifiedState.Ensure(state)
    if ledger.facts.CHOSE_REST and EconomySystem.Owns(state, "sleep_mask") then
        UnifiedState.ApplyDelta(
            state, ledger, "equipment:sleep_mask", "liveState.energy", 4
        )
    end
    if ledger.facts.CHOSE_REST and averages.health >= 60 and averages.energy >= 60
        and averages.stress < 40 and not next(state.activeAnomalies) then
        UnifiedState.ApplyDelta(state, ledger, "month_recovery", "liveState.health", 2)
    end
    ledger.liveStateSummary = {
        averageHealth = Round(averages.health, 1),
        averageEnergy = Round(averages.energy, 1),
        averageStress = Round(averages.stress, 1),
        lowestEnergy = lowestEnergy,
        highestStress = highestStress,
        recoveryModifier = recoveryModifier,
    }

    ledger.bodyAttributeSnapshot = {
        before = attributeBefore,
        after = {
            weightKg = stats.weight,
            bodyFatPercent = stats.bodyFat,
            muscleMassKg = stats.muscleMass,
            strength = stats.strength,
            endurance = stats.endurance,
        },
        delta = {
            weightKg = Round(stats.weight - attributeBefore.weightKg, 1),
            bodyFatPercent = Round(stats.bodyFat - attributeBefore.bodyFatPercent, 1),
            muscleMassKg = Round(stats.muscleMass - attributeBefore.muscleMassKg, 1),
            strength = stats.strength - attributeBefore.strength,
            endurance = stats.endurance - attributeBefore.endurance,
        },
    }
    BodyImpressions.Refresh(state, true)

    ledger.settlement = {
        energyDelta = -trainingEnergyCost,
        healthWear = healthWear,
        headline = ledger.training.actualVisits == 0
            and "训练计划未执行。月份仍按规定结束。"
            or string.format("本月共在健身房出现 %d 次。", ledger.training.actualVisits),
        detail = sessions == ledger.training.actualVisits
            and "其中有效训练记录与到店记录基本一致。"
            or "到店记录与有效训练记录存在差异。",
    }
    if sessions > 0 and injuryTrainingEffects.level >= 2 then
        ledger.settlement.detail = ledger.settlement.detail .. string.format(
            " %s异常 Lv.%d：本月训练成长 -%d%%，训练额外消耗 %d 精力。",
            injuryTrainingEffects.part or "身体",
            injuryTrainingEffects.level,
            math.floor((1 - injuryTrainingEffects.growthMultiplier) * 100 + 0.5),
            injuryTrainingEffects.extraEnergyCost
        )
    end
    if (ledger.training.actualVisits or 0) > 0
        and EconomySystem.Owns(state, "npc_laiwei_accounting_wraps")
        and math.random(1, 100) <= 35 then
        ledger.settlement.detail = ledger.settlement.detail
            .. " 账面重量比实际记录多了 10kg，实际收益没有变化。"
    end
end

local function SelectAftermath(state, ledger)
    for _, event in ipairs(Definitions.AftermathEvents) do
        if ConditionEvaluator.CheckAll(event.conditions, state, ledger) then
            return CopyEvent(event)
        end
    end
    return {
        id = "month_closed",
        kind = "AFTERMATH",
        title = "月份状态",
        body = "本月没有需要追加说明的事项。相关生活仍然顺利完成。",
    }
end

local function GenerateDirectResult(ledger)
    if ledger.selectedResultText then return ledger.selectedResultText end
    return { "本月没有需要本人回应的事项。" }
end

local function AppendNewNpcUnlockResults(state, ledger, introducedBefore)
    local newlyIntroduced = {}
    for _, npcId in ipairs(ledger.responseEvent and ledger.responseEvent.npcIds or {}) do
        if not introducedBefore[npcId]
            and NpcRelationshipService.IsIntroduced(state, npcId) then
            table.insert(newlyIntroduced, npcId)
        end
    end
    if #newlyIntroduced == 0 then return end

    ledger.newlyIntroducedNpcIds = newlyIntroduced
    ledger.selectedResultText = NpcUnlockResult.Normalize(
        ledger.selectedResultText, newlyIntroduced
    )
end

local function ResponseOutcomeForChoice(choice)
    if choice.responseOutcome then return choice.responseOutcome end
    return {}
end

local function GenerateArchiveSummary(ledger)
    local visits = ledger.training.gymVisits or ledger.training.actualVisits or 0
    local planned = ledger.training.plannedSessions or 0
    local execution
    if planned > 0 and visits >= planned * 0.8 then
        execution = "本月训练基本符合原安排。"
    elseif visits > 0 then
        execution = "本月训练低于原安排。"
    else
        execution = "计划保持完整。执行部分另行存放。"
    end

    local trace
    if ledger.facts.HID_REAL_SCHEDULE then
        trace = "没有人继续追问。"
    elseif ledger.facts.CHOSE_REST then
        trace = "身体注意到你主动结束了一次计划。"
    elseif ledger.facts.MISSED_NPC_INVITATION then
        trace = "本月没有完成共同训练。"
    elseif ledger.training.excessiveSessions > 0 then
        trace = "身体开始记录不必要的追加。"
    end
    local summary = { execution }
    if trace then table.insert(summary, trace) end
    if ledger.unemploymentSummary then
        local unemployment = ledger.unemploymentSummary
        table.insert(summary, "本月没有工资收入｜压力 +1｜精力 -1｜健康 +1")
        table.insert(summary, unemployment.comment)
    end
    return summary
end

local function CaptureVisibleState(state)
    UnifiedState.Ensure(state)
    local relationships = {}
    for npcId, npcState in pairs(state.npcStates or {}) do
        relationships[npcId] = {
            trust = npcState.trust or 0,
            stage = npcState.stage or "FAMILIAR_FACE",
            relationshipResult = npcState.relationshipResult,
        }
    end
    return {
        npcRelationships = relationships,
    }
end

local PUBLIC_STATE_CHANGES = {
    ["liveState.health"] = { label = "健康", category = "STATE" },
    ["liveState.energy"] = { label = "精力", category = "STATE" },
    ["liveState.stress"] = { label = "压力", category = "STATE" },
}

local function AddCount(changes, key, label, category, value)
    if value and value ~= 0 then
        table.insert(changes, {
            key = key,
            label = label,
            category = category,
            changeType = "COUNT",
            before = 0,
            after = value,
            delta = value,
        })
    end
end

local function AddDelta(changes, key, label, category, before, after)
    local delta = after - before
    if delta ~= 0 then
        table.insert(changes, {
            key = key,
            label = label,
            category = category,
            changeType = "DELTA",
            before = before,
            after = after,
            delta = delta,
        })
    end
end

local function AddRecordedStateChanges(
    changes, ledger, sourcePrefix, invertMatch, excludedSourceIds
)
    local aggregated = {}
    local order = {}
    for _, change in ipairs(ledger.statChanges or {}) do
        local sourceEventId = tostring(change.sourceEventId)
        local matches = sourceEventId:sub(1, #sourcePrefix) == sourcePrefix
        local excluded = excludedSourceIds and excludedSourceIds[sourceEventId]
        if not excluded and ((matches and not invertMatch) or (invertMatch and not matches)) then
            local display = PUBLIC_STATE_CHANGES[change.target]
            if display and change.delta ~= 0 then
                if not aggregated[change.target] then
                    aggregated[change.target] = {
                        before = change.before,
                        after = change.after,
                        display = display,
                    }
                    table.insert(order, change.target)
                else
                    aggregated[change.target].after = change.after
                end
            end
        end
    end
    for _, target in ipairs(order) do
        if #changes >= 3 then break end
        local entry = aggregated[target]
        AddDelta(
            changes, target, entry.display.label, entry.display.category,
            entry.before, entry.after
        )
    end
end

local function BuildAutomaticEventImpacts(ledger)
    local impacts = {}
    local sourceIds = {}
    for _, event in ipairs(ledger.events or {}) do
        if event.kind ~= "RESOLVED_RESPONSE" then
            sourceIds[event.id] = true
            local aggregated = {}
            local order = {}
            for _, change in ipairs(ledger.statChanges or {}) do
                if change.sourceEventId == event.id then
                    local display = PUBLIC_STATE_CHANGES[change.target]
                    if display and change.delta ~= 0 then
                        if not aggregated[change.target] then
                            aggregated[change.target] = {
                                before = change.before,
                                after = change.after,
                                display = display,
                            }
                            table.insert(order, change.target)
                        else
                            aggregated[change.target].after = change.after
                        end
                    end
                end
            end
            local impactChanges = {}
            for _, target in ipairs(order) do
                local entry = aggregated[target]
                table.insert(impactChanges, {
                    label = entry.display.label,
                    delta = entry.after - entry.before,
                })
            end
            if #impactChanges > 0 then
                table.insert(impacts, {
                    eventId = event.id,
                    title = event.title,
                    changes = impactChanges,
                })
            end
        end
    end
    return impacts, sourceIds
end

local function AddTotal(changes, key, label, category, value)
    if value and value ~= 0 then
        table.insert(changes, {
            key = key,
            label = label,
            category = category,
            changeType = "TOTAL",
            after = value,
        })
    end
end

local function ApplyAnomalyChoiceOperation(state, ledger, event, choice)
    if choice.dynamicAnomaly and event.compensationPart
        and (choice.dynamicAnomaly.target == nil
            or choice.dynamicAnomaly.target == "other") then
        UnifiedState.ApplyAbnormalPart(state, ledger, "choice:" .. choice.id, {
            partId = event.compensationPart.partId,
            label = event.compensationPart.label,
            level = choice.dynamicAnomaly.level,
            duration = choice.dynamicAnomaly.duration,
            sourceEventId = event.id,
        })
    end
    if choice.dynamicAnomaly and choice.dynamicAnomaly.target ~= "other" then
        local targetId = choice.dynamicAnomaly.target
        local level = choice.dynamicAnomaly.level or 1
        if choice.lowEnergyLevel and (state.liveState.energy or 100) < 30 then
            level = choice.lowEnergyLevel
        end
        UnifiedState.ApplyAbnormalPart(state, ledger, "choice:" .. choice.id, {
            partId = targetId, label = ({ shoulder = "肩部", knee = "膝部",
                wrist = "手腕", waist = "腰部" })[targetId] or targetId,
            level = level, duration = choice.dynamicAnomaly.duration or level,
            sourceEventId = event.id,
        })
    end

    local adjustment = choice.anomalyAdjustment
    if not adjustment then return end
    local targetId = adjustment.target == "self" and event.partId or event.targetAnomalyId
    if not targetId then return end
    UnifiedState.AdjustAnomaly(state, ledger, "choice:" .. choice.id, targetId, adjustment)
end

local function GenerateEventResultSnapshot(state, ledger, beforeChoice, afterChoice)
    local choiceChanges = {}
    local monthlyChanges = {}
    local automaticEventImpacts, automaticEventSourceIds = BuildAutomaticEventImpacts(ledger)
    local training = ledger.training or {}
    local outcome = ledger.responseOutcome or {}
    local decision = ledger.monthTrainingDecision

    if decision and decision.resolved then
        AddDelta(
            choiceChanges,
            "training_visits",
            "本月训练次数",
            "TRAINING",
            decision.plannedVisits,
            decision.finalVisits
        )
    end
    AddCount(choiceChanges, "decided_visit", "实际到店", "TRAINING", outcome.decidedVisit)
    AddCount(choiceChanges, "decided_effective", "有效训练", "TRAINING", outcome.decidedEffectiveSession)
    AddCount(choiceChanges, "decided_light", "轻量训练", "TRAINING", outcome.decidedLightSession)
    AddCount(choiceChanges, "decided_missed", "这次没有训练", "TRAINING", outcome.decidedMissedWindow)
    if ledger.facts.CHANGED_PLAN then AddCount(choiceChanges, "plan_changes", "计划更换", "TRAINING", 1) end
    AddRecordedStateChanges(choiceChanges, ledger, "choice:", false)
    for npcId, afterRelation in pairs(afterChoice.npcRelationships or {}) do
        local beforeRelation = beforeChoice.npcRelationships
            and beforeChoice.npcRelationships[npcId] or { trust = 0, stage = "FAMILIAR_FACE" }
        local npc = NpcData.Get(npcId)
        if npc then
            AddDelta(choiceChanges, "choice_" .. npcId .. "_relation", npc.name .. "关系", "RELATIONSHIP", beforeRelation.trust, afterRelation.trust)
            if beforeRelation.stage ~= afterRelation.stage then
                table.insert(choiceChanges, {
                    key = npcId .. "_stage", label = npc.name .. "关系阶段", category = "RELATIONSHIP",
                    changeType = "TRANSITION",
                    npcId = npcId,
                    route = afterRelation.relationshipResult == "LOVER" and "lover"
                        or (afterRelation.relationshipResult == "BEST_FRIEND" and "friend" or nil),
                    before = NpcData.StageLabel(npcId, beforeRelation.stage),
                    after = NpcData.StageLabel(npcId, afterRelation.stage),
                })
            end
        end
    end
    AddCount(choiceChanges, "shared_training", "共同训练", "RELATIONSHIP", outcome.decidedSocialVisit)
    AddCount(choiceChanges, "broken_appointment", "爽约记录", "RELATIONSHIP", outcome.decidedBrokenAppointment)

    AddTotal(monthlyChanges, "ordinary_visits", "其他到店", "TRAINING", training.ordinaryVisits)
    AddTotal(
        monthlyChanges,
        "ordinary_effective_sessions",
        "其他有效训练",
        "TRAINING",
        training.ordinaryEffectiveSessions
    )
    AddTotal(
        monthlyChanges,
        "ordinary_missed_sessions",
        "其他错过训练",
        "TRAINING",
        training.ordinaryMissedSessions
    )
    AddRecordedStateChanges(
        monthlyChanges, ledger, "choice:", true, automaticEventSourceIds
    )

    return {
        eventId = ledger.responseEvent and ledger.responseEvent.id or "month_auto_close",
        choiceId = ledger.selectedChoiceId,
        resultText = ledger.directResult,
        newlyIntroducedNpcIds = ledger.newlyIntroducedNpcIds,
        choiceChanges = choiceChanges,
        monthlyChanges = monthlyChanges,
        automaticEventImpacts = automaticEventImpacts,
        submittedAt = string.format("第%02d年%02d月", ledger.year, ledger.month),
        monthKey = string.format("year%02d-month%02d", ledger.year, ledger.month),
    }
end

function MonthEngine.ResolveMonth(state, choiceId)
    local ledger = state.currentLedger
    if not ledger or ledger.settlement then
        return false
    end

    local visibleBefore = CaptureVisibleState(state)
    local visibleAfterChoice = visibleBefore
    local resolvedChoice = nil

    if ledger.responseEvent then
        if not LifeStatusMajorEventService.IsAgeEligible(state, ledger.responseEvent) then return false end
        local selected = nil
        for _, choice in ipairs(ledger.responseEvent.choices or {}) do
            if choice.id == choiceId then
                selected = choice
                break
            end
        end
        if not selected then
            return false
        end
        resolvedChoice = selected
        if selected.coldActionBlocked then return false end
        if selected.relationshipRoute == "lover"
            and StudentCareerSystem.IsHighSchoolStudent(state) then
            print("[MonthEngine] blocked high-school romance route: " .. tostring(choiceId))
            return false
        end
        if selected.relationshipRoute == "lover"
            and selected.disallowPartnerReplacement == true then
            local npcId = ledger.responseEvent.npcIds and ledger.responseEvent.npcIds[1]
            if LifeBackgroundData.HasExistingPartner(state.lifeBackground, npcId) then
                print("[MonthEngine] blocked exclusive romance route: " .. tostring(choiceId))
                return false
            end
        end
        local buffBlockReason = ActiveBuffSystem.BlockReasonForChoice(state, selected)
        if buffBlockReason then
            print("[MonthEngine] blocked overlapping active buff: " .. tostring(choiceId))
            return false
        end
        local accidentBlockReason = CarAccidentService.BlockReasonForChoice(state, selected)
        if accidentBlockReason then
            print("[MonthEngine] blocked by car accident leg state: " .. tostring(choiceId))
            return false
        end
        local jingTaiBlockReason = JingTaiService.BlockReasonForChoice(state, selected)
        if jingTaiBlockReason then
            print("[MonthEngine] blocked by Jing Tai recovery: " .. tostring(choiceId))
            return false
        end
        local zhouKaidanBlockReason = ZhouKaidanService.BlockReasonForChoice(state, selected)
        if zhouKaidanBlockReason then
            print("[MonthEngine] blocked Zhou Kaidan romance prerequisite: " .. tostring(choiceId))
            return false
        end
        local smallAccidentBlockReason = SmallBodyAccidentService.BlockReasonForChoice(
            state, selected
        )
        if smallAccidentBlockReason then
            print("[MonthEngine] blocked small accident choice: " .. tostring(choiceId))
            return false
        end
        local dentalBlockReason = DentalConditionService.BlockReasonForChoice(state, selected)
        if dentalBlockReason then
            print("[MonthEngine] blocked dental choice: " .. tostring(choiceId))
            return false
        end
        if selected.cost and selected.cost > 0 then
            local costSource
            if ledger.responseEvent.source == "career" then
                costSource = "career_major_cost:" .. selected.id
            elseif ledger.responseEvent.source == "life" then
                costSource = "life_major_cost:" .. selected.id
            elseif ledger.responseEvent.source == "npc" then
                costSource = "npc_event_cost:" .. ledger.responseEvent.id .. ":" .. selected.id
            else
                costSource = "health_location_cost:hospital:forced_event:" .. selected.id
            end
            if selected.allowsMedicalDebt then
                local seriousEmergency = selected.seriousInjuryPartId ~= nil
                local loanAuthorized = seriousEmergency
                    and SeriousInjuryService.IsEmergencyLoanAuthorized(state, selected.id)
                if seriousEmergency and not loanAuthorized
                    and not EconomySystem.CanAfford(state, selected.cost) then
                    return false
                end
                local principal = 0
                if loanAuthorized then
                    principal = selected.cost
                else
                    local paidNow = math.min(
                        math.max(0, EconomySystem.Balance(state)), selected.cost
                    )
                    if paidNow > 0
                        and not EconomySystem.Spend(state, ledger, paidNow, costSource) then
                        return false
                    end
                    principal = selected.cost - paidNow
                end
                if principal > 0 then
                    local config = selected.seriousInjuryPartId
                        and SeriousInjuryService.Config(selected.seriousInjuryPartId) or nil
                    local debt = DebtSystem.Create(state, {
                        type = "medical_emergency",
                        title = (config and config.part or "身体") .. "急诊医疗债务",
                        sourceEventId = selected.id, principal = principal,
                        interestRate = 0.02,
                        createdMonth = state.time and state.time.absoluteMonth,
                    })
                    ledger.medicalDebtCreated = { debtId = debt.id,
                        principal = debt.principal, totalPayable = debt.totalPayable }
                end
                if loanAuthorized then
                    SeriousInjuryService.ConsumeEmergencyLoanAuthorization(state, selected.id)
                end
            elseif not EconomySystem.Spend(state, ledger, selected.cost, costSource) then
                return false
            end
        end
        ledger.selectedChoiceId = selected.id
        ledger.selectedChoiceText = selected.text
        local introducedBeforeChoice = {}
        for _, npcId in ipairs(ledger.responseEvent.npcIds or {}) do
            introducedBeforeChoice[npcId] = NpcRelationshipService.IsIntroduced(state, npcId)
        end
        local primaryNpcId = ledger.responseEvent.npcIds and ledger.responseEvent.npcIds[1]
        local primaryNpcState = primaryNpcId
            and NpcRelationshipService.GetState(state, primaryNpcId) or nil
        ledger.selectedResultText = selected.resultTextByRelationshipResult
            and primaryNpcState
            and selected.resultTextByRelationshipResult[primaryNpcState.relationshipResult]
            or selected.resultText
        if selected.gameOver then
            local gameOverReason = selected.gameOverReason or "health_zero_continue_training"
            if JingTaiService.TryRescue(state, ledger, ledger.responseEvent, selected) then
                selected.gameOver = false
                selected.trainingBlocked = true
                selected.absenceReason = "jing_tai_rescue_recovery"
                selected.trainingDecision = {
                    finalVisits = 0,
                    absenceReason = "jing_tai_rescue_recovery",
                }
            else
                ledger.directResult = selected.resultText
                ledger.gameOver = true
                ledger.gameOverReason = gameOverReason
                ledger.settlement = {
                    headline = "本人运行已经终止。",
                    detail = "该选择不再进入普通月份结算。",
                }
                state.currentYearReport = GameOverResult.Build(
                    state, ledger, gameOverReason
                )
                table.insert(state.history, ledger)
                state.phase = "GAME_OVER"
                print("[MonthEngine] game over: " .. gameOverReason)
                return true
            end
        end
        local decisionRecord = ledger.bodyAdviceDecisionRecord or {}
        local viewed = decisionRecord.viewedBodyAdviceBeforeDecision == true
        local againstAdvice = false
        for _, againstChoiceId in ipairs(ledger.responseEvent.againstBodyAdviceChoiceIds or {}) do
            if selected.id == againstChoiceId then
                againstAdvice = true
                break
            end
        end
        decisionRecord.viewedBodyAdviceBeforeDecision = viewed
        decisionRecord.ignoredRelevantBodySignal = not viewed
        decisionRecord.choseAgainstBodyAdvice = againstAdvice
        ledger.bodyAdviceDecisionRecord = decisionRecord
        EffectExecutor.AddFact(ledger, viewed and "VIEWED_BODY_ADVICE" or "DID_NOT_VIEW_BODY_ADVICE")
        if againstAdvice then
            EffectExecutor.AddFact(ledger, "CHOSE_AGAINST_BODY_ADVICE")
            if viewed then EffectExecutor.AddFact(ledger, "VIEWED_BUT_PUSHED_THROUGH") end
        end
        local liveBefore = UnifiedState.Ensure(state)
        liveBefore = { health = liveBefore.health, energy = liveBefore.energy, stress = liveBefore.stress }
        local bodyConditionChangeStart = #(ledger.bodyConditionChanges or {})
        if liveBefore.energy <= 0 then ledger.zeroEnergyAtDecision = true end
        EffectExecutor.ApplyAll(selected.effects, state, ledger, "choice:" .. selected.id)
        CareerMajorEventService.ApplyModifiers(state, ledger)
        if ledger.responseEvent.category == "npc" or ledger.responseEvent.systemFlavour == true then
            NpcEventService.ResolveEvent(state, ledger.responseEvent, selected)
        end
        if ledger.responseEvent.category == "npc" then
            for _, locationId in ipairs(ledger.responseEvent.locationIds or {}) do
                if locationId == "gym" or locationId == "commercial_gym" then
                    ledger.npcGymVisitRequired = true
                    break
                end
            end
            ledger.npcEncounterResult = {
                intensity = "FORMAL",
                npcIds = ledger.responseEvent.npcIds or {},
                locationId = ledger.responseEvent.locationIds and ledger.responseEvent.locationIds[1],
                eventId = ledger.responseEvent.id,
            }
        end
        AppendNewNpcUnlockResults(state, ledger, introducedBeforeChoice)
        MajorEventScheduler.MarkResolved(state, ledger.responseEvent)
        GymPartTimeIntroService.ResolveEvent(state, ledger.responseEvent)
        CareerMajorEventService.ResolveEvent(state, ledger.responseEvent)
        LifeStatusMajorEventService.ResolveEvent(state, ledger.responseEvent)
        if not SmallBodyAccidentService.ResolveChoice(
            state, ledger, ledger.responseEvent, selected
        ) then
            return false
        end
        if not DentalConditionService.ResolveChoice(state, ledger, selected) then
            return false
        end
        ApplyAnomalyChoiceOperation(state, ledger, ledger.responseEvent, selected)
        if selected.compensationRisk then
            InjuryFeedbackService.ApplyRisk(state, selected.compensationRisk.partId,
                selected.compensationRisk.multiplier, selected.compensationRisk.months,
                ledger.responseEvent.partId)
        end
        if selected.temporaryDiscomfort then
            InjuryFeedbackService.AddDiscomfort(state, selected.temporaryDiscomfort.id,
                selected.temporaryDiscomfort.label, selected.temporaryDiscomfort.months)
        end
        UnifiedState.ApplyGlobalRules(state, ledger, "choice:" .. selected.id, selected.tags)
        if selected.createsSeriousInjury then
            SeriousInjuryService.CreateFromLevelFour(
                state, ledger, "choice:" .. selected.id, selected.seriousInjuryPartId
            )
        end
        if selected.seriousInjuryTreatment then
            local treatmentResolved = SeriousInjuryService.ResolveTreatment(
                state,
                ledger,
                selected.seriousInjuryPartId,
                selected.seriousInjuryTreatment,
                "choice:" .. selected.id
            )
            local forcedInjuryEvent = ledger.responseEvent.handling == "forced"
                or ledger.responseEvent.handlingPriority == "forced"
                or ledger.responseEvent.category == "FORCED_DECISION"
            if treatmentResolved and forcedInjuryEvent
                and selected.seriousInjuryTreatment == "surgery" then
                MajorMedicalEventPolicy.MarkLevelFourSurgery(
                    state, ledger.responseEvent.id
                )
            end
        end
        BodyInjurySystem.AppendChoiceFeedback(
            state, ledger, ledger.responseEvent, selected, bodyConditionChangeStart
        )
        local conditionTags = {}
        for _, tag in ipairs(selected.conditionTags or {}) do table.insert(conditionTags, tag) end
        if selected.highConsumption and liveBefore.energy < 30 then
            OccupationalConditionSystem.AddAggravation(
                state, ledger, 2, "choice:" .. selected.id .. ":exhausted_training"
            )
        else
            OccupationalConditionSystem.ApplyTags(
                state, ledger, "choice:" .. selected.id,
                conditionTags, selected.conditionNature
            )
        end
        TrainingLocationService.RecordChoice(state, nil, selected)
        if selected.trainingDecision then
            local decision = ledger.monthTrainingDecision or state.monthTrainingDecision
            decision.resolved = true
            decision.sourceEventId = ledger.responseEvent.id
            decision.finalVisits = BodyComboEventEngine.ResolveVisits(
                selected.trainingDecision.finalVisits,
                decision.plannedVisits
            )
            decision.absenceReason = selected.trainingDecision.absenceReason
            ledger.monthTrainingDecision = decision
            state.monthTrainingDecision = decision
            if decision.finalVisits == 0 then
                ledger.trainingBlocked = true
                ledger.absenceReason = decision.absenceReason
            end
        end
        if selected.bodyEventChanceBonus then
            BodyComboEventEngine.ApplyChanceBonus(
                state,
                selected.bodyEventChanceBonus,
                selected.bodyEventChanceBonusMonths
            )
        end
        if selected.trainingGrowthModifier then
            ledger.trainingGrowthModifier = (ledger.trainingGrowthModifier or 1)
                * selected.trainingGrowthModifier
        end
        if selected.trainingSessionMultiplier ~= nil then
            ledger.trainingSessionMultiplier = selected.trainingSessionMultiplier
        end
        if selected.trainingSessionDelta ~= nil then
            ledger.trainingSessionDelta = (ledger.trainingSessionDelta or 0)
                + selected.trainingSessionDelta
        end
        if selected.trainingBlocked then
            ledger.trainingBlocked = true
            ledger.absenceReason = selected.absenceReason
        end
        if selected.highIntensity then ledger.heavyTraining = true end
        local waist = state.activeAnomalies and state.activeAnomalies.waist
        if waist and (waist.level or 1) >= 3 then
            ledger.trainingBlocked = true
            ledger.absenceReason = "waist_injury_lv3"
            ledger.waistTrainingBlockTriggered = true
            ledger.selectedResultText = ledger.selectedResultText or {}
            table.insert(ledger.selectedResultText, "身体不适已经影响到本月训练。本月训练被迫停止。")
        end
        UnifiedState.RecordStateSnapshot(
            state,
            ledger,
            ledger.responseEvent.id,
            selected.id,
            liveBefore
        )
        ledger.responseOutcome = ResponseOutcomeForChoice(selected)
        for _, npcId in ipairs(ledger.responseEvent.npcIds or {}) do
            NpcRelationshipService.RefreshRelationshipStage(state, npcId)
        end
        visibleAfterChoice = CaptureVisibleState(state)
    end

    if not ledger.jingTaiRescue then
        HealthLocationEngine.SettleUnprocessed(state, ledger)
    end
    SimulateTraining(state, ledger)
    local liveBeforeTrainingSettlement = UnifiedState.Ensure(state)
    if (ledger.training.actualVisits or 0) > 0
        and (liveBeforeTrainingSettlement.energy <= 0 or ledger.zeroEnergyAtDecision) then
        UnifiedState.ApplyIllness(state, ledger, "month_training:zero_energy")
    end
    local coldOutcome = ColdConditionService.ResolveMonth(
        state, ledger, resolvedChoice
    )
    if coldOutcome and coldOutcome.suddenDeath then
        ledger.directResult = { "身体风险按选择前显示的概率完成了判定。" }
        ledger.gameOver = true
        ledger.gameOverReason = "cardiac_complication"
        ledger.settlement = {
            headline = "这一次没有缓过来。",
            detail = "感染后的心脏风险已经在选择前明确显示。",
        }
        state.currentYearReport = GameOverResult.Build(
            state, ledger, "cardiac_complication"
        )
        table.insert(state.history, ledger)
        state.phase = "GAME_OVER"
        return true
    end
    if not ledger.jingTaiRescue then
        StudentCareerSystem.SettleEmploymentMonth(state, ledger)
    end
    SettleMonth(state, ledger)
    InjuryFeedbackService.RecordChanges(state, ledger, 0)
    FatherIllnessService.ApplyMourningMonth(state, ledger)
    ActiveBuffSystem.AdvanceMonth(state, ledger)
    local monthlyIncome = EconomySystem.CreditMonthlyIncome(state, ledger)
    DebtSystem.RepayFromMonthlyIncome(state, ledger, monthlyIncome)
    FatherIllnessService.SyncLoanSnapshot(state)
    EconomySystem.ChargeMonthlyHousing(state, ledger)
    EconomySystem.ChargeMonthlyFamilyObligation(state, ledger)
    EconomySystem.ChargeMonthlyPetCost(state, ledger)
    StudentCareerSystem.CompleteSettledMonth(state, ledger)
    CareerMajorEventService.CompleteSettledMonth(state, ledger)
    LifeStatusMajorEventService.CompleteSettledMonth(state, ledger)
    ledger.directResult = GenerateDirectResult(ledger)

    ledger.aftermath = SelectAftermath(state, ledger)
    ledger.archiveSummary = GenerateArchiveSummary(ledger)
    local challenge = TrainingChallengeService.Settle(state, ledger)
    if challenge then
        local summary = challenge.title .. "：" .. challenge.text
        table.insert(ledger.directResult, summary)
        table.insert(ledger.archiveSummary, summary)
    end
    if ledger.fatherMemoryText then
        table.insert(ledger.archiveSummary, "想起父亲：" .. ledger.fatherMemoryText)
    end
    ledger.eventResultSnapshot = GenerateEventResultSnapshot(
        state,
        ledger,
        visibleBefore,
        visibleAfterChoice
    )
    if ledger.responseEvent then
        table.insert(ledger.events, {
            id = ledger.responseEvent.id .. "_resolved",
            kind = "RESOLVED_RESPONSE",
            title = ledger.responseEvent.title,
            body = table.concat(ledger.directResult, " "),
            status = "已归档",
        })
    end
    table.insert(state.history, ledger)
    if state.time.month == 12 then state.currentYearReport = GenerateAnnualReport(state) end
    state.phase = "MONTH_RESULT"
    FatherIllnessService.CheckAfterSettlement(state)
    if not FatherIllnessService.PendingType(state) then
        CarAccidentService.CheckAfterSettlement(state)
    end
    print(string.format("[MonthEngine] resolved month with %d visits", ledger.training.actualVisits))
    return true
end

return MonthEngine
