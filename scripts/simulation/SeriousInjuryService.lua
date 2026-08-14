local UnifiedState = require("core.UnifiedState")
local EconomySystem = require("simulation.EconomySystem")
local EmployeeMedicalInsuranceService = require("simulation.EmployeeMedicalInsuranceService")

local SeriousInjuryService = {}

local CONFIG = {
    wrist = {
        part = "手腕", conservativeCost = 350, surgeryCost = 2000,
        conservativeMonths = 4, surgeryMonths = 2,
    },
    shoulder = {
        part = "肩部", conservativeCost = 450, surgeryCost = 2000,
        conservativeMonths = 4, surgeryMonths = 3,
    },
    knee = {
        part = "膝部", conservativeCost = 550, surgeryCost = 2000,
        conservativeMonths = 5, surgeryMonths = 3,
    },
    waist = {
        part = "腰部", conservativeCost = 600, surgeryCost = 2000,
        conservativeMonths = 5, surgeryMonths = 4,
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

local function ActiveEmergencyChoice(state, choiceId)
    local ledger = state and state.currentLedger or nil
    local event = ledger and ledger.responseEvent or nil
    if not event or not choiceId then return nil end
    for _, choice in ipairs(event.choices or {}) do
        if choice.id == choiceId and choice.allowsMedicalDebt
            and choice.seriousInjuryPartId and (choice.cost or 0) > 0 then
            return choice, event
        end
    end
    return nil
end

function SeriousInjuryService.CanUseEmergencyLoan(state, choiceId)
    local choice = ActiveEmergencyChoice(state, choiceId)
    return choice ~= nil and (choice.cost or 0) > 0
        and not EconomySystem.CanAfford(state, choice.cost)
end

function SeriousInjuryService.AuthorizeEmergencyLoan(state, choiceId)
    local choice, event = ActiveEmergencyChoice(state, choiceId)
    if not choice or EconomySystem.CanAfford(state, choice.cost) then return false end
    local ledger = state.currentLedger
    ledger.seriousInjuryLoanAuthorization = {
        choiceId = choiceId,
        eventId = event.id,
        authorizedMonth = CurrentMonth(state),
    }
    return true
end

function SeriousInjuryService.IsEmergencyLoanAuthorized(state, choiceId)
    local ledger = state and state.currentLedger or nil
    local event = ledger and ledger.responseEvent or nil
    local authorization = ledger and ledger.seriousInjuryLoanAuthorization or nil
    return authorization ~= nil
        and authorization.choiceId == choiceId
        and authorization.eventId == (event and event.id)
end

function SeriousInjuryService.ConsumeEmergencyLoanAuthorization(state, choiceId)
    if not SeriousInjuryService.IsEmergencyLoanAuthorized(state, choiceId) then return false end
    state.currentLedger.seriousInjuryLoanAuthorization = nil
    return true
end

function SeriousInjuryService.LevelFourPart(state)
    local selectedId, selected = nil, nil
    local order = { waist = 1, knee = 2, shoulder = 3, wrist = 4 }
    for partId, anomaly in pairs(state.activeAnomalies or {}) do
        if (anomaly.level or 1) >= 4 and (not selected
            or (anomaly.level or 1) > (selected.level or 1)
            or ((anomaly.level or 1) == (selected.level or 1)
                and (order[partId] or 99) < (order[selectedId] or 99))) then
            selectedId, selected = partId, anomaly
        end
    end
    return selectedId, selected
end

function SeriousInjuryService.BuildLevelFourEmergencyEvent(state)
    local partId, anomaly = SeriousInjuryService.LevelFourPart(state)
    local config = partId and CONFIG[partId] or nil
    if not anomaly or not config or partId == "waist" then return nil end
    local function Choice(id, text, treatment, cost, hint, resultText)
        return {
            id = id, text = text, cost = cost, allowsMedicalDebt = cost ~= nil,
            createsSeriousInjury = true, seriousInjuryPartId = partId,
            seriousInjuryTreatment = treatment, effects = {},
            trainingDecision = { finalVisits = 0, absenceReason = "level_four_emergency" },
            consequenceHint = hint, resultText = resultText,
        }
    end
    return {
        id = partId .. "_level_four_emergency",
        kind = "BODY_INJURY_TREATMENT", category = "body", source = "body",
        handling = "forced", handlingPriority = "forced", priority = 110,
        forcedEventImage = "image/ui/major-events/emergency-surgery.png",
        title = config.part .. "需要急诊处理",
        body = string.format("%s异常达到 Lv.4。这已经不是继续观察的阶段；现在必须选择急诊处理方式。", config.part),
        choices = {
            Choice("level_four_conservative_" .. partId, "急诊保守处理", "conservative",
                config.conservativeCost,
                string.format("费用 %d / 恢复 %d 个月 / 训练明显受限", config.conservativeCost, config.conservativeMonths),
                { "急诊完成了固定与保守处理。", "恢复会按月推进，训练暂时失去优先级。" }),
            Choice("level_four_surgery_" .. partId, "立即接受手术", "surgery",
                EmployeeMedicalInsuranceService.Quote(state, config.surgeryCost).actualCost,
                EmployeeMedicalInsuranceService.CostHint(
                    EmployeeMedicalInsuranceService.Quote(state, config.surgeryCost),
                    string.format("健康 -8 / 术后恢复 %d 个月", config.surgeryMonths)),
                { "手术完成了。", "身体进入术后恢复，余额不足部分会转为医疗债务。" }),
            Choice("level_four_defer_" .. partId, "拒绝本次急诊处理", "defer", nil,
                "转为未治疗严重伤病 / 高强度训练受限 / 可在医院重新处理",
                { "你拒绝了本次急诊处理。", "普通异常转为未治疗严重伤病，并继续影响生活与训练。" }),
        },
    }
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

function SeriousInjuryService.CreateFromLevelFour(state, ledger, sourceId, preferredPartId)
    SeriousInjuryService.Ensure(state)
    local selectedId, selected = nil, nil
    local preferred = preferredPartId and state.activeAnomalies
        and state.activeAnomalies[preferredPartId] or nil
    if preferred and (preferred.level or 1) >= 4 then
        selectedId, selected = preferredPartId, preferred
    else
        for partId, anomaly in pairs(state.activeAnomalies or {}) do
            if (anomaly.level or 1) >= 4
                and (not selected or (anomaly.level or 1) > (selected.level or 1)) then
                selectedId, selected = partId, anomaly
            end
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

local function TreatmentChoices(state, partId, injury, forHospital)
    local config = CONFIG[partId]
    if not config then return {} end
    local suffix = forHospital and "_hospital" or ""
    local choices = {
        {
            id = "serious_conservative_" .. partId .. suffix,
            text = "保守治疗",
            cost = config.conservativeCost,
            allowsMedicalDebt = true,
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
        local surgeryQuote = EmployeeMedicalInsuranceService.Quote(state, config.surgeryCost)
        table.insert(choices, {
            id = "serious_surgery_" .. partId .. suffix,
            text = "接受手术",
            cost = surgeryQuote.actualCost,
            allowsMedicalDebt = true,
            seriousInjuryPartId = partId,
            seriousInjuryTreatment = "surgery",
            effects = {},
            trainingDecision = forHospital and nil or {
                finalVisits = 0, absenceReason = "serious_injury_surgery",
            },
            direction = EmployeeMedicalInsuranceService.CostHint(surgeryQuote,
                string.format("健康 -8 / 术后恢复 %d 个月", config.surgeryMonths)),
            insuranceQuote = surgeryQuote,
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
        choices = TreatmentChoices(state, partId, injury, false),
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
        choices = TreatmentChoices(state, partId, injury, true),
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
