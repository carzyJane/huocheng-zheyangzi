local UnifiedState = require("core.UnifiedState")

local SeriousInjuryService = {}

local CONFIG = {
    wrist = {
        part = "手腕", conservativeCost = 350, surgeryCost = 800,
        conservativeMonths = 4, surgeryMonths = 2,
    },
    shoulder = {
        part = "肩部", conservativeCost = 450, surgeryCost = 1100,
        conservativeMonths = 4, surgeryMonths = 3,
    },
    knee = {
        part = "膝部", conservativeCost = 550, surgeryCost = 1400,
        conservativeMonths = 5, surgeryMonths = 3,
    },
    waist = {
        part = "腰部", conservativeCost = 600,
        conservativeMonths = 5,
    },
}

local function CurrentMonth(state)
    return state.time and (state.time.absoluteMonth or state.time.month) or 0
end

function SeriousInjuryService.Ensure(state)
    state.seriousBodyInjuries = state.seriousBodyInjuries or {}
    return state.seriousBodyInjuries
end

function SeriousInjuryService.Config(partId)
    return CONFIG[partId]
end

function SeriousInjuryService.First(state, statuses)
    local wanted = nil
    if statuses then
        wanted = {}
        for _, status in ipairs(statuses) do wanted[status] = true end
    end
    local ids = {}
    for partId in pairs(SeriousInjuryService.Ensure(state)) do table.insert(ids, partId) end
    table.sort(ids)
    for _, partId in ipairs(ids) do
        local injury = state.seriousBodyInjuries[partId]
        if not wanted or wanted[injury.status] then return partId, injury end
    end
    return nil, nil
end

function SeriousInjuryService.CreateFromLevelFour(state, ledger, sourceId)
    SeriousInjuryService.Ensure(state)
    local selectedId, selected = nil, nil
    for partId, anomaly in pairs(state.activeAnomalies or {}) do
        if (anomaly.level or 1) >= 4
            and (not selected or (anomaly.level or 1) > (selected.level or 1)) then
            selectedId, selected = partId, anomaly
        end
    end
    if not selectedId or state.seriousBodyInjuries[selectedId] then return false end
    local config = CONFIG[selectedId] or { part = selected.part or selectedId }
    state.activeAnomalies[selectedId] = nil
    if state.bodyRecoveryPhases then state.bodyRecoveryPhases[selectedId] = nil end
    state.seriousBodyInjuries[selectedId] = {
        partId = selectedId,
        part = config.part or selected.part or selectedId,
        status = "pending_treatment",
        treatment = nil,
        remainingMonths = nil,
        triggeredMonth = CurrentMonth(state),
        sourceEventId = sourceId,
        treatmentPromptPending = true,
    }
    if ledger then
        ledger.bodyConditionChanges = ledger.bodyConditionChanges or {}
        table.insert(ledger.bodyConditionChanges, {
            kind = "SERIOUS_INJURY", partId = selectedId,
            part = config.part or selected.part or selectedId,
            sourceId = sourceId,
        })
    end
    UnifiedState.RecalculateHealthCap(state, ledger, sourceId)
    return true
end

local function TreatmentChoices(partId, injury, forHospital)
    local config = CONFIG[partId]
    if not config then return {} end
    local suffix = forHospital and "_hospital" or ""
    local choices = {
        {
            id = "serious_conservative_" .. partId .. suffix,
            text = "保守治疗",
            cost = config.conservativeCost,
            seriousInjuryPartId = partId,
            seriousInjuryTreatment = "conservative",
            effects = {},
            trainingDecision = forHospital and nil or {
                finalVisits = 0, absenceReason = "serious_injury_treatment",
            },
            direction = string.format("活钱 -%d / 恢复 %d 个月 / 训练明显受限",
                config.conservativeCost, config.conservativeMonths),
            result = { "你选择了保守治疗。", "恢复会慢一点，账单先完成了自己的部分。" },
            resultText = { "你选择了保守治疗。", "身体开始按月提交恢复进度。" },
        },
    }
    choices[1].consequenceHint = choices[1].direction
    if config.surgeryCost then
        table.insert(choices, {
            id = "serious_surgery_" .. partId .. suffix,
            text = "接受手术",
            cost = config.surgeryCost,
            seriousInjuryPartId = partId,
            seriousInjuryTreatment = "surgery",
            effects = {},
            trainingDecision = forHospital and nil or {
                finalVisits = 0, absenceReason = "serious_injury_surgery",
            },
            direction = string.format("活钱 -%d / 健康 -8 / 术后恢复 %d 个月",
                config.surgeryCost, config.surgeryMonths),
            result = { "手术完成了。", "短期状态下降，恢复路径比疼痛本身更明确。" },
            resultText = { "手术完成了。", "身体暂时停止争论，开始处理切口和恢复。" },
        })
        choices[#choices].consequenceHint = choices[#choices].direction
    end
    table.insert(choices, {
        id = "serious_defer_" .. partId .. suffix,
        text = "暂时拖着",
        seriousInjuryPartId = partId,
        seriousInjuryTreatment = "defer",
        effects = {},
        trainingDecision = forHospital and nil or {
            finalVisits = 0, absenceReason = "serious_injury_untreated",
        },
        direction = "不花钱 / 严重伤病继续存在 / 可在医院重新处理",
        result = { "你决定暂时不处理。", "疼痛留下了，医院入口也留下了。" },
        resultText = { "你决定暂时拖着。", "严重伤病继续参与之后的生活。" },
    })
    choices[#choices].consequenceHint = choices[#choices].direction
    return choices
end

function SeriousInjuryService.BuildPendingEvent(state)
    local partId, injury = SeriousInjuryService.First(state, { "pending_treatment" })
    if not injury or injury.treatmentPromptPending ~= true then return nil end
    return {
        id = "serious_injury_treatment_" .. partId,
        kind = "BODY_INJURY_TREATMENT",
        category = "body",
        source = "body",
        handling = "forced",
        handlingPriority = "forced",
        title = injury.part .. "已经不是普通不适",
        body = "继续硬撑以后，普通异常已经变成严重伤病。现在需要决定怎么处理。",
        choices = TreatmentChoices(partId, injury, false),
        targetSeriousInjuryPartId = partId,
    }
end

function SeriousInjuryService.HospitalEvent(state)
    local partId, injury = SeriousInjuryService.First(
        state, { "pending_treatment", "untreated" }
    )
    if not injury then return nil end
    return {
        id = "hospital_serious_injury_" .. partId,
        title = injury.part .. "严重伤病处理",
        body = "这已经不是再观察一阵能够自动改名的问题。可以治疗，也可以继续拖着。",
        choices = TreatmentChoices(partId, injury, true),
    }
end

function SeriousInjuryService.ResolveTreatment(state, ledger, partId, treatment, sourceId)
    local injuries = SeriousInjuryService.Ensure(state)
    local injury = injuries[partId]
    local config = CONFIG[partId]
    if not injury or not config then return false end
    injury.treatmentPromptPending = false
    injury.treatmentDecisionMonth = CurrentMonth(state)
    if treatment == "defer" then
        injury.status = "untreated"
        injury.treatment = "defer"
        injury.remainingMonths = nil
    elseif treatment == "conservative" then
        injury.status = "recovering_conservative"
        injury.treatment = "conservative"
        injury.remainingMonths = config.conservativeMonths
        injury.treatmentStartedMonth = CurrentMonth(state)
    elseif treatment == "surgery" and config.surgeryCost then
        injury.status = "recovering_surgery"
        injury.treatment = "surgery"
        injury.remainingMonths = config.surgeryMonths
        injury.treatmentStartedMonth = CurrentMonth(state)
        UnifiedState.ApplyDelta(
            state, ledger, sourceId or "serious_injury_surgery",
            "liveState.health", -8
        )
    else
        return false
    end
    if ledger then
        ledger.seriousInjuryDecision = {
            partId = partId, part = injury.part, treatment = treatment,
            month = CurrentMonth(state), sourceId = sourceId,
        }
    end
    return true
end

function SeriousInjuryService.AdvanceMonth(state)
    local now = CurrentMonth(state)
    state.lastSeriousInjuryRecovery = nil
    for partId, injury in pairs(SeriousInjuryService.Ensure(state)) do
        local recovering = injury.status == "recovering_conservative"
            or injury.status == "recovering_surgery"
        if recovering and now > (injury.treatmentStartedMonth or now) then
            injury.remainingMonths = math.max(0, (injury.remainingMonths or 1) - 1)
            injury.treatmentStartedMonth = now
            if injury.remainingMonths <= 0 then
                state.bodyRecoveryPhases = state.bodyRecoveryPhases or {}
                state.bodyRecoveryPhases[partId] = {
                    part = injury.part,
                    remainingMonths = 2,
                    sourceLevel = 4,
                    sourceEventId = injury.sourceEventId,
                    createdMonth = now,
                }
                state.lastSeriousInjuryRecovery = {
                    month = now,
                    partId = partId,
                    part = injury.part,
                    treatment = injury.treatment,
                }
                state.seriousBodyInjuries[partId] = nil
                UnifiedState.RecalculateHealthCap(
                    state, nil, "serious_injury_recovered"
                )
            end
        end
    end
end

function SeriousInjuryService.TrainingEffects(state)
    local selected = nil
    for _, injury in pairs(SeriousInjuryService.Ensure(state)) do
        local effects
        if injury.status == "recovering_surgery" then
            effects = { part = injury.part, level = 4, growthMultiplier = 0.7, extraEnergyCost = 2 }
        elseif injury.status == "recovering_conservative" then
            effects = { part = injury.part, level = 4, growthMultiplier = 0.5, extraEnergyCost = 4 }
        else
            effects = { part = injury.part, level = 4, growthMultiplier = 0.3, extraEnergyCost = 6 }
        end
        if not selected or effects.growthMultiplier < selected.growthMultiplier then
            selected = effects
        end
    end
    return selected
end

return SeriousInjuryService
