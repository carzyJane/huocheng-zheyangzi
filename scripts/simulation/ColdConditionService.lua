local ColdConditionData = require("data.ColdConditionData")

local ColdConditionService = {}

local function CurrentMonth(state)
    return state.time and (state.time.absoluteMonth or state.time.month) or 1
end

local function Clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

local function HasTag(choice, wanted)
    for _, tag in ipairs(choice and choice.tags or {}) do
        if tag == wanted then return true end
    end
    return false
end

local function HasConditionTag(choice, wanted)
    for _, tag in ipairs(choice and choice.conditionTags or {}) do
        if tag == wanted then return true end
    end
    return false
end

local function AddChange(state, ledger, from, to, sourceId)
    if not ledger then return end
    ledger.diseaseConditionChanges = ledger.diseaseConditionChanges or {}
    local stages = ColdConditionData.Stages
    table.insert(ledger.diseaseConditionChanges, {
        kind = from and (to and "STAGE_CHANGED" or "CLEARED") or "STARTED",
        from = from, to = to,
        fromLabel = from and stages[from] and stages[from].label or nil,
        toLabel = to and stages[to] and stages[to].label or nil,
        sourceId = sourceId,
    })
end

function ColdConditionService.Ensure(state)
    state.coldCondition = state.coldCondition or {
        stage = nil, startedMonth = nil, stageStartedMonth = nil,
        untreatedMonths = 0, cooldownUntilMonth = 0,
        medicationRemainingMonths = 0,
    }
    local cold = state.coldCondition
    cold.untreatedMonths = math.max(0, cold.untreatedMonths or 0)
    cold.cooldownUntilMonth = cold.cooldownUntilMonth or 0
    cold.medicationRemainingMonths = math.max(0, cold.medicationRemainingMonths or 0)
    return cold
end

function ColdConditionService.Stage(state)
    return ColdConditionService.Ensure(state).stage
end

function ColdConditionService.Definition(state)
    return ColdConditionData.Stages[ColdConditionService.Stage(state)]
end

function ColdConditionService.IsActive(state)
    return ColdConditionService.Stage(state) ~= nil
end

function ColdConditionService.IsHighIntensityLocked(state)
    local stage = ColdConditionService.Stage(state)
    return stage == "myocarditis" or stage == "pneumonia"
end

function ColdConditionService.ResistanceScore(state)
    local config = ColdConditionData.Resistance
    local impressions = state.bodyImpressions or {}
    local scores = impressions.scores or {}
    local recovery = scores.recoveryScore
    if recovery == nil then
        local live = state.liveState or {}
        recovery = (live.health or 50) * 0.45
            + (live.energy or 50) * 0.4
            + (100 - (live.stress or 50)) * 0.15
    end
    local bodyModifier = config.bodyTypeModifiers[impressions.bodyType] or 0
    return Clamp(recovery * config.recoveryWeight
        + config.neutralScore * (1 - config.recoveryWeight)
        + bodyModifier, 0, 100)
end

local function Recalculate(state, ledger, sourceId)
    local UnifiedState = require("core.UnifiedState")
    UnifiedState.RecalculateHealthCap(state, ledger, sourceId)
end

function ColdConditionService.SetStage(state, ledger, stage, sourceId, options)
    options = options or {}
    local cold = ColdConditionService.Ensure(state)
    local before = cold.stage
    if before == stage then return false end
    cold.stage = stage
    cold.stageStartedMonth = CurrentMonth(state)
    if not before and stage then cold.startedMonth = cold.stageStartedMonth end
    if stage == "post_infection" then
        local definition = ColdConditionData.Stages.post_infection
        cold.remainingMonths = options.remainingMonths
            or math.random(definition.durationMin, definition.durationMax)
    elseif stage == "myocarditis" or stage == "myocarditis_recovery"
        or stage == "pneumonia_recovery" then
        cold.remainingMonths = options.remainingMonths
            or ColdConditionData.Stages[stage].durationMonths
    else
        cold.remainingMonths = nil
    end
    if not stage then
        local onset = ColdConditionData.Onset
        cold.cooldownUntilMonth = CurrentMonth(state)
            + math.random(onset.cooldownMinMonths, onset.cooldownMaxMonths)
        cold.untreatedMonths = 0
        cold.medicationRemainingMonths = 0
    elseif stage == "cold" then
        cold.untreatedMonths = 0
    elseif stage == "lingering" then
        cold.untreatedMonths = math.max(1, cold.untreatedMonths)
    end
    AddChange(state, ledger, before, stage, sourceId)
    Recalculate(state, ledger, sourceId)
    return true
end

function ColdConditionService.OnsetChance(state)
    local config = ColdConditionData.Onset
    local live = state.liveState or {}
    local chance = config.baseMonthlyChance
    local reasons = {}
    if (live.stress or 0) >= 80 then chance = chance + config.veryHighStressBonus; table.insert(reasons, "压力长期偏高")
    elseif (live.stress or 0) >= 60 then chance = chance + config.highStressBonus; table.insert(reasons, "压力偏高") end
    if (live.energy or 100) < 20 then chance = chance + config.veryLowEnergyBonus; table.insert(reasons, "精力很低")
    elseif (live.energy or 100) < 40 then chance = chance + config.lowEnergyBonus; table.insert(reasons, "精力偏低") end
    if state.activeIllness then chance = chance + config.acuteExhaustionBonus; table.insert(reasons, "急性透支") end
    local resistance = ColdConditionService.ResistanceScore(state)
    local resistanceDelta = (ColdConditionData.Resistance.neutralScore - resistance)
        * ColdConditionData.Resistance.onsetChancePerPoint
    chance = chance + resistanceDelta
    if resistance >= 70 then table.insert(reasons, "疾病抵抗力较强")
    elseif resistance < 40 then table.insert(reasons, "疾病抵抗力较弱") end
    return Clamp(chance, 0, config.maxMonthlyChance), reasons
end

function ColdConditionService.TryStartMonth(state, ledger, roll)
    local cold = ColdConditionService.Ensure(state)
    if cold.stage or CurrentMonth(state) <= cold.cooldownUntilMonth then return false end
    local chance = ColdConditionService.OnsetChance(state)
    local rolled = roll or math.random(1, 10000) / 100
    if rolled > chance then return false end
    return ColdConditionService.SetStage(state, ledger, "cold", "cold:onset")
end

function ColdConditionService.ClassifyAction(choice, ledger)
    if choice and (choice.coldRest or choice.treatColdSymptoms or choice.cardiacCheck) then
        return "rest"
    end
    if choice and choice.highIntensity then return "high_intensity" end
    if choice and (choice.highConsumption or HasTag(choice, "high_consumption")) then return "high_load" end
    if choice and (HasConditionTag(choice, "OVERTIME")
        or HasConditionTag(choice, "HIGH_STRESS_WORK")) then return "high_load" end
    local id = tostring(choice and choice.id or "")
    local text = tostring(choice and choice.text or "")
    if id:find("overtime", 1, true) or id:find("extra_shift", 1, true)
        or text:find("加班", 1, true) then return "high_load" end
    if ledger and ledger.heavyTraining then return "high_intensity" end
    return "normal"
end

function ColdConditionService.GetRisk(state, action)
    local cold = ColdConditionService.Ensure(state)
    local stage = cold.stage
    local byStage = ColdConditionData.Risk[stage]
    local base = byStage and byStage[action or "normal"]
    if not base then
        return { worsenChance = 0, cardiacChance = 0, suddenDeathChance = 0,
            recoverChance = 0, reasons = {} }
    end
    local risk = {
        worsenChance = base.worsen, cardiacChance = base.cardiac,
        suddenDeathChance = base.death, recoverChance = base.recover,
        reasons = {},
    }
    local live = state.liveState or {}
    local modifiers = ColdConditionData.Modifiers
    local function Apply(modifier, reason)
        risk.worsenChance = risk.worsenChance + (modifier.worsen or 0)
        risk.cardiacChance = risk.cardiacChance + (modifier.cardiac or 0)
        risk.suddenDeathChance = risk.suddenDeathChance + (modifier.death or 0)
        table.insert(risk.reasons, reason)
    end
    if (live.stress or 0) >= 80 then Apply(modifiers.stress80, "压力 " .. math.floor(live.stress))
    elseif (live.stress or 0) >= 60 then Apply(modifiers.stress60, "压力 " .. math.floor(live.stress)) end
    if (live.energy or 100) < 20 then Apply(modifiers.energy20, "精力 " .. math.floor(live.energy))
    elseif (live.energy or 100) < 35 then Apply(modifiers.energy35, "精力 " .. math.floor(live.energy)) end
    if state.activeIllness then Apply(modifiers.acuteExhaustion, "存在急性透支") end
    if (live.health or 100) <= 30 then Apply(modifiers.health30, "健康偏低") end
    if action == "high_intensity" then table.insert(risk.reasons, "高强度训练")
    elseif action == "high_load" then table.insert(risk.reasons, "高消耗行为") end
    if cold.medicationRemainingMonths > 0 then
        risk.worsenChance = risk.worsenChance * modifiers.medication.worsenMultiplier
        risk.cardiacChance = risk.cardiacChance * modifiers.medication.cardiacMultiplier
        table.insert(risk.reasons, "药物缓解降低了本月恶化风险")
    end
    local resistance = ColdConditionService.ResistanceScore(state)
    local resistanceOffset = resistance - ColdConditionData.Resistance.neutralScore
    risk.recoverChance = risk.recoverChance
        + resistanceOffset * ColdConditionData.Resistance.recoverChancePerPoint
    risk.worsenChance = risk.worsenChance
        - resistanceOffset * ColdConditionData.Resistance.worsenChancePerPoint
    if resistance >= 70 then table.insert(risk.reasons, "疾病抵抗力较强")
    elseif resistance < 40 then table.insert(risk.reasons, "疾病抵抗力较弱") end
    risk.worsenChance = Clamp(risk.worsenChance, 0, 100)
    risk.cardiacChance = Clamp(risk.cardiacChance, 0, 100)
    risk.suddenDeathChance = Clamp(risk.suddenDeathChance, 0, 100)
    risk.recoverChance = Clamp(risk.recoverChance, 0, 100)
    return risk
end

function ColdConditionService.FormatChance(chance)
    if chance <= 0 then return "0%" end
    if chance < 0.01 then return "<0.01%" end
    if chance < 0.1 then return string.format("%.2f%%", chance) end
    return string.format("%.1f%%", chance)
end

function ColdConditionService.DecorateChoice(state, choice, ledger, showRiskHint)
    if not choice or not ColdConditionService.IsActive(state) then return choice end
    choice.coldActionBlocked = nil
    choice.coldRiskHint = nil
    choice.coldRiskSnapshot = nil
    choice.coldActionType = nil
    local stage = ColdConditionService.Stage(state)
    local action = ColdConditionService.ClassifyAction(choice, ledger)
    if (stage == "myocarditis" or stage == "pneumonia")
        and action == "high_intensity" then
        choice.coldActionBlocked = true
        if showRiskHint then
            choice.coldRiskHint = "⛔ 【" .. ColdConditionData.Stages[stage].label
                .. "】期间禁止高强度训练。"
        end
        return choice
    end
    local risk = ColdConditionService.GetRisk(state, action)
    choice.coldActionType = action
    choice.coldRiskSnapshot = risk
    if showRiskHint then
        local reasonText = #risk.reasons > 0
            and "｜风险因素：" .. table.concat(risk.reasons, "、") or ""
        choice.coldRiskHint = string.format(
            "%s【%s】｜恶化概率 %s｜游戏模拟猝死概率 %s%s",
            stage == "suspected_cardiac" and "‼ 严重身体风险　" or "⚠ ",
            ColdConditionData.Stages[stage].label,
            ColdConditionService.FormatChance(risk.worsenChance),
            ColdConditionService.FormatChance(risk.suddenDeathChance),
            reasonText
        )
    end
    return choice
end

function ColdConditionService.DecorateEvent(state, event, ledger)
    if not event then return event end
    if not ColdConditionService.IsActive(state) then
        for _, choice in ipairs(event.choices or {}) do
            choice.coldActionBlocked = nil
            choice.coldRiskHint = nil
            choice.coldRiskSnapshot = nil
            choice.coldActionType = nil
        end
        return event
    end
    local exhaustionEvents = {
        health_zero_warning = true,
        energy_zero_warning = true,
        stress_overload_warning = true,
    }
    for _, choice in ipairs(event.choices or {}) do
        local showRiskHint = exhaustionEvents[event.id] == true
            and choice.gameOver == true
        ColdConditionService.DecorateChoice(state, choice, ledger, showRiskHint)
    end
    return event
end

function ColdConditionService.RecordAction(state, ledger, choice)
    if not ledger or not ColdConditionService.IsActive(state) then return end
    if not choice then return end
    local action = ColdConditionService.ClassifyAction(choice, ledger)
    local ranks = { rest = 0, normal = 1, high_load = 2, high_intensity = 3 }
    local previous = ledger.coldHighestAction or "rest"
    if (ranks[action] or 1) >= (ranks[previous] or 0) then
        ledger.coldHighestAction = action
        ledger.coldHighestRisk = choice and choice.coldRiskSnapshot
            or ColdConditionService.GetRisk(state, action)
    end
    if choice and choice.coldRest then
        ledger.coldRestAtHome = true
        ledger.monthlyIncomeMultiplier = math.min(
            ledger.monthlyIncomeMultiplier or 1,
            ColdConditionData.Rest.incomeMultiplier
        )
    end
end

local function Roll(chance, supplied)
    if supplied ~= nil then return supplied <= chance end
    return math.random(1, 100000) <= math.floor(chance * 1000 + 0.5)
end

function ColdConditionService.ResolveMonth(state, ledger, choice, rolls)
    local cold = ColdConditionService.Ensure(state)
    if not cold.stage then return nil end
    rolls = rolls or {}
    ColdConditionService.RecordAction(state, ledger, choice)
    local action = ledger.coldHighestAction or ColdConditionService.ClassifyAction(choice, ledger)
    local risk = ledger.coldHighestRisk or ColdConditionService.GetRisk(state, action)
    if not ledger.coldHighestRisk then
        -- Death is only rolled after the exact probability has been shown on a
        -- player-selectable action. Background monthly work may worsen illness,
        -- but must never create an undisclosed fatal roll.
        risk.suddenDeathChance = 0
    end
    ledger.coldRiskResolution = { action = action, risk = risk }
    if Roll(risk.suddenDeathChance, rolls.death) then
        ledger.coldRiskResolution.suddenDeath = true
        return { suddenDeath = true, risk = risk }
    end
    if (cold.stage == "cold" or cold.stage == "lingering"
        or cold.stage == "pneumonia" or cold.stage == "post_infection"
        or cold.stage == "pneumonia_recovery")
        and Roll(risk.cardiacChance, rolls.cardiac) then
        ColdConditionService.SetStage(state, ledger, "suspected_cardiac", "cold:cardiac_warning")
        return { changed = true, risk = risk }
    end
    if cold.stage == "post_infection" or cold.stage == "myocarditis"
        or cold.stage == "pneumonia_recovery"
        or cold.stage == "myocarditis_recovery" then
        if cold.stageStartedMonth == CurrentMonth(state) then
            return { risk = risk }
        end
        cold.remainingMonths = math.max(0, (cold.remainingMonths or 1) - 1)
        if cold.remainingMonths <= 0 then
            if cold.stage == "myocarditis" then
                ColdConditionService.SetStage(state, ledger, "myocarditis_recovery", "cold:myocarditis_recovery")
            else
                ColdConditionService.SetStage(state, ledger, nil, "cold:recovered")
            end
        end
        return { risk = risk }
    end
    cold.untreatedMonths = cold.untreatedMonths + 1
    if Roll(risk.recoverChance, rolls.recover) then
        local recoveryStage = cold.stage == "pneumonia"
            and "pneumonia_recovery" or "post_infection"
        ColdConditionService.SetStage(state, ledger, recoveryStage, "cold:natural_recovery")
    elseif cold.untreatedMonths >= 3
        and (cold.stage == "cold" or cold.stage == "lingering") then
        ColdConditionService.SetStage(state, ledger, "pneumonia", "cold:pneumonia")
    elseif cold.stage == "cold" and (cold.untreatedMonths >= 2
        or Roll(risk.worsenChance, rolls.worsen)) then
        ColdConditionService.SetStage(state, ledger, "lingering", "cold:lingering")
    elseif cold.stage == "lingering" and Roll(risk.worsenChance, rolls.worsen) then
        ColdConditionService.SetStage(state, ledger, "suspected_cardiac", "cold:cardiac_warning")
    end
    if cold.stage == "lingering" or cold.stage == "pneumonia" then
        local UnifiedState = require("core.UnifiedState")
        local stress = ColdConditionData.Stages[cold.stage].monthlyStress or 5
        UnifiedState.ApplyDelta(state, ledger, "cold:lingering_stress", "liveState.stress", stress)
    end
    if cold.medicationRemainingMonths > 0 then
        cold.medicationRemainingMonths = cold.medicationRemainingMonths - 1
    end
    return { risk = risk }
end

function ColdConditionService.ApplyHospitalRelief(state, ledger)
    local cold = ColdConditionService.Ensure(state)
    if cold.stage ~= "cold" and cold.stage ~= "lingering"
        and cold.stage ~= "pneumonia" then return false end
    cold.medicationRemainingMonths = ColdConditionData.Hospital.medicationMonths
    cold.hospitalVisitedMonth = CurrentMonth(state)
    cold.diagnosed = true
    cold.diagnosedMonth = CurrentMonth(state)
    return true
end

function ColdConditionService.ResolveCardiacCheck(state, ledger, roll)
    if ColdConditionService.Stage(state) ~= "suspected_cardiac" then return false end
    local chance = ColdConditionData.CardiacCheck.myocarditisChance
    if (roll or math.random(1, 100)) <= chance then
        return ColdConditionService.SetStage(state, ledger, "myocarditis", "cold:myocarditis_diagnosed")
    end
    return ColdConditionService.SetStage(state, ledger, "post_infection", "cold:cardiac_cleared")
end

return ColdConditionService
