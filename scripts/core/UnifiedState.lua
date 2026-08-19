local OccupationalConditionSystem = require("simulation.OccupationalConditionSystem")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local NpcInterestService = require("simulation.NpcInterestService")

local UnifiedState = {}
local RecordChange

local STATE_SCHEMA_VERSION = 3

local ANOMALY_STAGE_MONTHS = {
    [1] = 1,
    [2] = 2,
    [3] = 2,
    [4] = 2,
}

local RECOVERY_PHASE_MONTHS = 2

local ANOMALY_HEALTH_CAPS = {
    [1] = 95,
    [2] = 85,
    [3] = 70,
    [4] = 50,
}

local function Clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

local function SplitTarget(target)
    local root, key = target:match("^([^.]+)%.(.+)$")
    return root, key
end

local function Round(value, digits)
    local factor = 10 ^ (digits or 0)
    return math.floor(value * factor + 0.5) / factor
end

local function SpecialHealthCapPenalty(state)
    local total = 0
    for _, penalty in pairs(state.specialHealthCapPenalties or {}) do
        if type(penalty) == "number" then
            total = total + math.max(0, penalty)
        elseif type(penalty) == "table" and penalty.active ~= false then
            total = total + math.max(0, tonumber(penalty.amount) or 0)
        end
    end
    return total
end

function UnifiedState.CalculateHealthCap(state)
    local permanentCap = Clamp(
        state.liveState and (state.liveState.permanentMaxHealth
            or state.liveState.maxHealth) or 100,
        40,
        100
    )
    local highestLevel = 0
    local affectedParts = 0
    for _, anomaly in pairs(state.activeAnomalies or {}) do
        local level = Clamp(anomaly.level or 1, 1, 4)
        highestLevel = math.max(highestLevel, level)
        affectedParts = affectedParts + 1
    end
    for _ in pairs(state.seriousBodyInjuries or {}) do
        highestLevel = 4
        affectedParts = affectedParts + 1
    end
    local anomalyCap = highestLevel > 0 and ANOMALY_HEALTH_CAPS[highestLevel] or 100
    anomalyCap = anomalyCap - math.min(10, math.max(0, affectedParts - 1) * 5)
    local specialPenalty = SpecialHealthCapPenalty(state)
    local coldStage = state.coldCondition and state.coldCondition.stage
    local diseaseCaps = {
        cold = 90, lingering = 80, pneumonia = 68, pneumonia_recovery = 85,
        post_infection = 95,
        suspected_cardiac = 60, myocarditis = 40,
        myocarditis_recovery = 70,
    }
    local diseaseCap = diseaseCaps[coldStage] or 100
    return {
        permanent = permanentCap,
        anomaly = anomalyCap,
        specialPenalty = specialPenalty,
        disease = diseaseCap,
        highestAnomalyLevel = highestLevel,
        affectedPartCount = affectedParts,
        effective = Clamp(math.min(permanentCap, anomalyCap, diseaseCap) - specialPenalty, 40, 100),
    }
end

function UnifiedState.RecalculateHealthCap(state, ledger, sourceId)
    state.liveState = state.liveState or {}
    local beforeCap = state.liveState.maxHealth or state.liveState.permanentMaxHealth or 100
    local beforeHealth = state.liveState.health or 72
    local cap = UnifiedState.CalculateHealthCap(state)
    state.liveState.permanentMaxHealth = cap.permanent
    state.liveState.maxHealth = cap.effective
    state.liveState.health = math.min(beforeHealth, cap.effective)
    state.healthCapState = cap
    if ledger and beforeCap ~= cap.effective then
        ledger.healthCapChanges = ledger.healthCapChanges or {}
        table.insert(ledger.healthCapChanges, {
            sourceId = sourceId or "health_cap_recalculation",
            before = beforeCap,
            after = cap.effective,
            permanent = cap.permanent,
            anomaly = cap.anomaly,
            highestAnomalyLevel = cap.highestAnomalyLevel,
            affectedPartCount = cap.affectedPartCount,
        })
        RecordChange(ledger, sourceId, "liveState.maxHealth",
            beforeCap, cap.effective - beforeCap, cap.effective)
    end
    if ledger and state.liveState.health ~= beforeHealth then
        RecordChange(ledger, sourceId, "liveState.health",
            beforeHealth, state.liveState.health - beforeHealth, state.liveState.health)
    end
    return cap
end

function UnifiedState.Ensure(state)
    -- Player age was removed from the game model. Clear the legacy field while
    -- loading old saves so it cannot leak back into UI or result generation.
    state.initialAge = nil
    -- Removed legacy voluntary twenty-year ending state. Old saves continue normally.
    state.twentyYearEnding = nil
    if state.phase == "GAME_OVER" and state.currentYearReport
        and state.currentYearReport.endReason == "life_completed" then
        state.currentYearReport = nil
        state.phase = "MONTH_RESULT"
        state.currentPage = "MONTH"
    end
    OccupationalConditionSystem.Ensure(state)
    if state.unifiedStateVersion ~= STATE_SCHEMA_VERSION then
        state.gender = state.gender or state.playerGender or (state.identity and state.identity.gender) or "female"
        local oldCurrent = state.currentBodyState or {}
        state.liveState = state.liveState or {
            health = Clamp(oldCurrent.bodyReserve or 72, 0, 100),
            energy = state.visibleState and state.visibleState.energy or Clamp(100 - (oldCurrent.fatigue or 35), 0, 100),
            stress = state.playerStats and state.playerStats.stress or state.visibleState and state.visibleState.stress or 35,
        }
        state.activeAnomalies = state.activeAnomalies or oldCurrent.abnormalParts or {}
        for _, anomaly in pairs(state.activeAnomalies) do
            anomaly.diagnosed = anomaly.diagnosed == true
            if not anomaly.diagnosed then anomaly.diagnosedMonth = nil end
        end
        state.npcStates = state.npcStates or state.npcRelations or {}
        state.npcRelations = state.npcStates
        state.npcStates.lin_lan = nil
        if state.profileNpcId == "lin_lan" then state.profileNpcId = nil end
        state.playerStats = state.playerStats or {
            weight = state.body and state.body.weightKg or 62.4,
            bodyFat = state.body and state.body.bodyFatPercent or 24.7,
            muscleMass = state.body and state.body.muscleMassKg or 23.8,
            strength = state.body and state.body.strength or 10,
            endurance = state.body and state.body.conditioning or 30,
        }
        state.playerStats.stress = nil
        state.currentBodyState = nil
        state.visibleState = nil
        state.playerGender = nil
        if state.tendencies then state.tendencies.trainingStability = nil end
        if state.body then state.body.bodyDebt = nil end
        state.unifiedStateVersion = STATE_SCHEMA_VERSION
    end
    state.gender = state.gender or "female"
    state.liveState = state.liveState or { health = 72, energy = 65, stress = 35 }
    state.liveState.permanentMaxHealth = math.max(40, math.min(100,
        state.liveState.permanentMaxHealth or state.liveState.maxHealth or 100
    ))
    state.liveState.health = state.liveState.health or 72
    state.activeAnomalies = state.activeAnomalies or {}
    state.bodyRecoveryPhases = state.bodyRecoveryPhases or {}
    state.seriousBodyInjuries = state.seriousBodyInjuries or {}
    state.specialHealthCapPenalties = state.specialHealthCapPenalties or {}
    state.coldCondition = state.coldCondition or {
        stage = nil, untreatedMonths = 0, cooldownUntilMonth = 0,
        medicationRemainingMonths = 0,
    }
    UnifiedState.RecalculateHealthCap(state)
    state.diagnosisHistory = state.diagnosisHistory or {}
    state.stateHistory = state.stateHistory or {}
    state.npcStates = state.npcStates or state.npcRelations or {}
    state.npcRelations = state.npcStates
    NpcRelationshipService.MigrateLegacyState(state)
    NpcInterestService.Ensure(state)
    state.playerStats = state.playerStats or {
        weight = 62.4,
        bodyFat = 24.7,
        muscleMass = 23.8,
        strength = 10,
        endurance = 30,
    }
    UnifiedState.SyncLegacy(state)
    return state.liveState, state.playerStats
end

function UnifiedState.AnomalyStageMonths(level)
    return ANOMALY_STAGE_MONTHS[Clamp(level or 1, 1, 4)] or 1
end

local function CurrentMonth(state)
    return state.time and (state.time.absoluteMonth or state.time.month) or 0
end

local function EnterRecoveryPhase(state, partId, anomaly)
    state.bodyRecoveryPhases = state.bodyRecoveryPhases or {}
    state.bodyRecoveryPhases[partId] = {
        part = anomaly.part or partId,
        remainingMonths = RECOVERY_PHASE_MONTHS,
        sourceLevel = anomaly.level or 1,
        sourceEventId = anomaly.sourceEventId,
        createdMonth = CurrentMonth(state),
    }
end

-- remainingMonths only describes the current injury stage.  Reaching zero
-- advances exactly one stage; it never shortens time and level together.
function UnifiedState.AdvanceAnomalyStage(state, ledger, sourceId, partId)
    UnifiedState.Ensure(state)
    local anomaly = state.activeAnomalies[partId]
    if not anomaly then return false end
    local before = anomaly.level or 1
    if before <= 1 then
        EnterRecoveryPhase(state, partId, anomaly)
        state.activeAnomalies[partId] = nil
        if ledger then
            ledger.bodyConditionChanges = ledger.bodyConditionChanges or {}
            table.insert(ledger.bodyConditionChanges, {
                partId = partId, part = anomaly.part or partId,
                kind = "RECOVERY_PHASE_STARTED", beforeLevel = before,
                recoveryMonths = RECOVERY_PHASE_MONTHS, sourceId = sourceId,
            })
        end
        UnifiedState.RecalculateHealthCap(state, ledger, sourceId)
        return true
    end
    anomaly.level = before - 1
    anomaly.remainingMonths = UnifiedState.AnomalyStageMonths(anomaly.level)
    anomaly.createdMonth = CurrentMonth(state)
    RecordChange(ledger, sourceId, "activeAnomalies." .. partId, before, -1, anomaly.level)
    if ledger then
        ledger.bodyConditionChanges = ledger.bodyConditionChanges or {}
        table.insert(ledger.bodyConditionChanges, {
            partId = partId, part = anomaly.part or partId,
            kind = "LEVEL_RECOVERED", beforeLevel = before,
            level = anomaly.level, remainingMonths = anomaly.remainingMonths,
            sourceId = sourceId,
        })
    end
    UnifiedState.RecalculateHealthCap(state, ledger, sourceId)
    return true
end

function UnifiedState.SyncLegacy(state)
    local current = state.liveState
    local stats = state.playerStats
    if not current or not stats then return end
    state.body = state.body or {}
    state.tendencies = state.tendencies or {}
    state.body.weightKg = stats.weight
    state.body.bodyFatPercent = stats.bodyFat
    state.body.muscleMassKg = stats.muscleMass
    state.body.strength = stats.strength
    state.body.conditioning = stats.endurance

end

function UnifiedState.PositiveLabel(value)
    if value >= 80 then return "良好" end
    if value >= 60 then return "尚可" end
    if value >= 40 then return "中等" end
    if value >= 20 then return "较差" end
    return "很差"
end

function UnifiedState.HealthLabel(value)
    if value >= 80 then return "良好" end
    if value >= 60 then return "尚可" end
    if value >= 40 then return "不稳定" end
    if value >= 20 then return "较差" end
    return "危险"
end

function UnifiedState.EnergyLabel(value)
    if value >= 80 then return "充足" end
    if value >= 60 then return "尚可" end
    if value >= 40 then return "一般" end
    if value >= 20 then return "较低" end
    return "耗尽"
end

function UnifiedState.StressLabel(value)
    if value >= 80 then return "过载" end
    if value >= 60 then return "偏高" end
    if value >= 40 then return "中等" end
    if value >= 20 then return "平稳" end
    return "轻松"
end

function UnifiedState.NegativeLabel(value)
    if value >= 80 then return "很高" end
    if value >= 60 then return "偏高" end
    if value >= 40 then return "中等" end
    if value >= 20 then return "尚可" end
    return "较低"
end

function UnifiedState.AbnormalPartLabel(level)
    if level >= 4 then return "已提出正式抗议" end
    if level == 3 then return "明显异常" end
    if level == 2 then return "需要留意" end
    if level == 1 then return "轻微存在感" end
    return "正常"
end

function UnifiedState.BodySummary(state)
    local current = UnifiedState.Ensure(state)
    if next(state.seriousBodyInjuries or {}) then
        return "身体已经出现严重伤病，需要治疗或继续承担明确限制。"
    end
    if next(state.activeAnomalies) then
        return "身体基本配合，但部分区域已经提出异议。"
    end
    if current.energy < 40 and current.stress > 60 then
        return "精力已经偏低，压力仍在要求继续运行。"
    end
    if current.health > 70 and current.energy > 60 then
        return "身体目前配合良好，暂未发现正式反对意见。"
    end
    return "身体目前基本配合，但不承诺长期维持。"
end

function UnifiedState.RecoveryPlan(score)
    local recoveryScore = Clamp(score or 50, 0, 100)
    if recoveryScore < 20 then
        return { score = recoveryScore, energy = 10, stress = 4, health = 0, label = "一碰就碎" }
    end
    if recoveryScore < 40 then
        return { score = recoveryScore, energy = 13, stress = 6, health = 0, label = "回血缓慢" }
    end
    if recoveryScore < 60 then
        return { score = recoveryScore, energy = 16, stress = 8, health = 0, label = "正常恢复" }
    end
    if recoveryScore < 80 then
        return { score = recoveryScore, energy = 20, stress = 10, health = 1, label = "睡醒又行了" }
    end
    return { score = recoveryScore, energy = 24, stress = 12, health = 2, label = "满血怪物" }
end

function UnifiedState.BeginMonth(state)
    local current = UnifiedState.Ensure(state)
    local frozenScore = state.bodyImpressions
        and state.bodyImpressions.scores
        and state.bodyImpressions.scores.recoveryScore
    if frozenScore == nil then
        frozenScore = math.floor(Clamp(
            current.health * 0.45 + current.energy * 0.4 + (100 - current.stress) * 0.15
        ) + 0.5)
    end
    local recovery = UnifiedState.RecoveryPlan(frozenScore)
    local before = {
        health = current.health,
        energy = current.energy,
        stress = current.stress,
    }
    local hasAnomaly = next(state.activeAnomalies) ~= nil
    local missingEnergy = 100 - current.energy
    local recoveredEnergy = math.min(recovery.energy, math.ceil(missingEnergy * 0.5))
    local coldStage = state.coldCondition and state.coldCondition.stage
    local coldEnergyMultipliers = {
        cold = 0.75, lingering = 0.5, pneumonia = 0.4,
    }
    recoveredEnergy = math.floor(recoveredEnergy * (coldEnergyMultipliers[coldStage] or 1) + 0.5)
    local relievedStress = math.min(recovery.stress, math.ceil(current.stress * 0.35))
    current.energy = Clamp(current.energy + recoveredEnergy, 0, 100)
    current.stress = Clamp(current.stress - relievedStress, 0, 100)
    if not hasAnomaly and recovery.health > 0 then
        ---@type number
        local healthGain = recovery.health
        if current.health >= 95 then healthGain = 0
        elseif current.health >= 85 then healthGain = healthGain * 0.25
        elseif current.health >= 70 then healthGain = healthGain * 0.5
        elseif current.health >= 50 then healthGain = healthGain * 0.8 end
        current.health = Clamp(current.health + Round(healthGain, 1), 0, current.maxHealth or 100)
    end
    state.lastMonthStartRecovery = {
        score = recovery.score,
        label = recovery.label,
        sourceMonthKey = state.bodyImpressions and state.bodyImpressions.monthKey or nil,
        before = before,
        after = {
            health = current.health,
            energy = current.energy,
            stress = current.stress,
        },
    }
    local currentMonth = state.time and (state.time.absoluteMonth or state.time.month) or 0
    state.lastBodyRecovery = {
        month = currentMonth,
        frozenParts = {},
        progressedParts = {},
        levelChanges = {},
    }
    if state.activeIllness then
        state.activeIllness.remainingMonths = (state.activeIllness.remainingMonths or 1) - 1
        if state.activeIllness.remainingMonths <= 0 then state.activeIllness = nil end
    end
    for key, part in pairs(state.activeAnomalies) do
        -- The injury does not recover in the month it appears. From the next
        -- month onward, only the current stage countdown advances.
        local mayProgress = not part.createdMonth or currentMonth > part.createdMonth
        if mayProgress and part.remainingMonths and current.stress < 80 then
            part.remainingMonths = part.remainingMonths - 1
            table.insert(state.lastBodyRecovery.progressedParts, key)
        elseif mayProgress and part.remainingMonths and current.stress >= 80 then
            table.insert(state.lastBodyRecovery.frozenParts, key)
        end
        if part.remainingMonths and part.remainingMonths <= 0 then
            local beforeLevel = part.level or 1
            UnifiedState.AdvanceAnomalyStage(
                state, nil, "natural_recovery", key
            )
            local after = state.activeAnomalies[key]
            table.insert(state.lastBodyRecovery.levelChanges, {
                partId = key,
                part = part.part or key,
                beforeLevel = beforeLevel,
                level = after and after.level or 0,
                kind = after and "LEVEL_RECOVERED" or "RECOVERY_PHASE_STARTED",
            })
        end
    end
    for key, phase in pairs(state.bodyRecoveryPhases) do
        local mayProgress = not phase.createdMonth or currentMonth > phase.createdMonth
        if mayProgress then
            phase.remainingMonths = (phase.remainingMonths or RECOVERY_PHASE_MONTHS) - 1
            if phase.remainingMonths <= 0 then state.bodyRecoveryPhases[key] = nil end
        end
    end
    UnifiedState.SyncLegacy(state)
end

function UnifiedState.ApplyIllness(state, ledger, sourceId)
    local current = UnifiedState.Ensure(state)
    local alreadyTriggeredThisMonth = ledger and ledger.illnessTriggered == true
    state.activeIllness = {
        id = "zero_energy_illness",
        label = "急性透支",
        description = "精力归零以后继续训练，身体把普通疲劳升级成了疾病。",
        remainingMonths = math.max(
            state.activeIllness and state.activeIllness.remainingMonths or 0,
            2
        ),
        sourceEventId = sourceId,
    }
    if ledger then ledger.illnessTriggered = true end
    if not alreadyTriggeredThisMonth and current.health > 0 then
        UnifiedState.ApplyDelta(state, ledger, sourceId, "liveState.health", -5)
    end
    return not alreadyTriggeredThisMonth
end

RecordChange = function(ledger, sourceId, target, before, delta, after)
    if not ledger then return end
    ledger.statChanges = ledger.statChanges or {}
    local entry = {
        year = ledger.year,
        month = ledger.month,
        sourceEventId = sourceId,
        target = target,
        before = before,
        delta = delta,
        after = after,
    }
    table.insert(ledger.statChanges, entry)
    print(string.format(
        "[StateChange] %s | %s: %.2f -> %+.2f -> %.2f",
        tostring(sourceId), target, before, delta, after
    ))
end

function UnifiedState.ApplyDelta(state, ledger, sourceId, target, delta)
    local current, stats = UnifiedState.Ensure(state)
    local root, key = SplitTarget(target)
    local container = root == "liveState" and current or (root == "playerStats" and stats or nil)
    if not container or type(container[key]) ~= "number" then return false end
    local before = container[key]
    if target == "liveState.health" and delta > 0 then
        local source = tostring(sourceId or "")
        local medical = source:find("health_location:hospital", 1, true) ~= nil
            or source:find("hospital_", 1, true) ~= nil
        local career = source:sub(1, 4) == "STU-"
            or source:sub(1, 4) == "OFF-"
            or source:sub(1, 4) == "PUB-"
            or source:sub(1, 4) == "PLT-"
            or source:sub(1, 4) == "CAR-"
            or source:sub(1, 4) == "FRE-"
        if not medical and not career then
            local factor = 1
            if before >= 95 then factor = 0
            elseif before >= 85 then factor = 0.25
            elseif before >= 70 then factor = 0.5
            elseif before >= 50 then factor = 0.8 end
            delta = Round(delta * factor, 1)
        end
    end
    local maximum = target == "liveState.health" and (current.maxHealth or 100) or 100
    local after = Clamp(before + delta, 0, maximum)
    if key == "weight" then after = Clamp(before + delta, 35, 180) end
    if key == "bodyFat" then after = Clamp(before + delta, 5, 50) end
    if key == "muscleMass" then after = Clamp(before + delta, 10, 60) end
    if key == "weight" or key == "bodyFat" or key == "muscleMass" then
        after = Round(after, 1)
    end
    if after == before then return true end
    container[key] = after
    RecordChange(ledger, sourceId, target, before, after - before, after)
    UnifiedState.SyncLegacy(state)
    return true
end

function UnifiedState.ApplyAbnormalPart(state, ledger, sourceId, effect)
    UnifiedState.Ensure(state)
    local key = effect.partId or effect.part or "unknown"
    local beforePart = state.activeAnomalies[key]
    local before = beforePart and beforePart.level or 0
    local requestedLevel = effect.level or 1
    local recoveryPhase = state.bodyRecoveryPhases and state.bodyRecoveryPhases[key]
    local icePackCharges = state.economy and state.economy.itemCharges
        and math.max(0, state.economy.itemCharges.ice_pack or 0) or 0
    local icePackUsed = not recoveryPhase and icePackCharges > 0 and requestedLevel > before
    if icePackUsed then
        requestedLevel = math.max(0, requestedLevel - 1)
        state.economy.itemCharges.ice_pack = icePackCharges - 1
        if ledger then
            ledger.economy = ledger.economy or {}
            ledger.economy.itemEffectNotes = ledger.economy.itemEffectNotes or {}
            table.insert(ledger.economy.itemEffectNotes, "冰敷袋把本次急性伤病等级降低了 1。")
        end
    end
    if recoveryPhase then requestedLevel = math.max(2, requestedLevel) end
    local after = Clamp(math.max(before, requestedLevel), 0, 4)
    if after <= 0 and before <= 0 then
        return false
    end
    local wasDiagnosed = beforePart and beforePart.diagnosed == true
    local storedSourceId = effect.sourceEventId or sourceId
    local createdMonth = state.time and (state.time.absoluteMonth or state.time.month) or 0
    local stageMonths = UnifiedState.AnomalyStageMonths(after)
    local requestedMonths = effect.duration or effect.remainingMonths or stageMonths
    state.activeAnomalies[key] = {
        part = effect.label or effect.part or key,
        level = after,
        sourceEventId = storedSourceId,
        remainingMonths = math.max(requestedMonths, stageMonths),
        diagnosed = wasDiagnosed,
        diagnosedMonth = wasDiagnosed and beforePart.diagnosedMonth or nil,
        createdMonth = createdMonth,
    }
    if recoveryPhase then
        state.bodyRecoveryPhases[key] = nil
        if ledger then
            ledger.bodyConditionChanges = ledger.bodyConditionChanges or {}
            table.insert(ledger.bodyConditionChanges, {
                partId = key, part = effect.label or effect.part or key,
                kind = "RECURRENCE", level = after, sourceId = sourceId,
            })
        end
    end
    if not recoveryPhase and after > before and ledger then
        ledger.bodyConditionChanges = ledger.bodyConditionChanges or {}
        table.insert(ledger.bodyConditionChanges, {
            partId = key, part = effect.label or effect.part or key,
            kind = before > 0 and "LEVEL_WORSENED" or "NEW_ANOMALY",
            beforeLevel = before, level = after, sourceId = sourceId,
        })
    end
    OccupationalConditionSystem.ApplyRelatedAnomaly(
        state, ledger, sourceId, key
    )
    RecordChange(ledger, sourceId, "activeAnomalies." .. key, before, after - before, after)
    UnifiedState.RecalculateHealthCap(state, ledger, sourceId)
    UnifiedState.SyncLegacy(state)
    return true
end

function UnifiedState.DiagnoseAllAnomalies(state, ledger, sourceId)
    UnifiedState.Ensure(state)
    local diagnosedMonth = state.time and (state.time.absoluteMonth or state.time.month) or 0
    local changed = false
    for _, anomaly in pairs(state.activeAnomalies) do
        if not anomaly.diagnosed then
            anomaly.diagnosed = true
            anomaly.diagnosedMonth = diagnosedMonth
            changed = true
        end
    end
    if changed then
        state.bodyAnomalyDiagnosisRecorded = true
        state.diagnosisHistory = state.diagnosisHistory or {}
        local entry = {
            month = diagnosedMonth,
            sourceEventId = sourceId or "hospital_check",
        }
        table.insert(state.diagnosisHistory, entry)
        if ledger then
            ledger.diagnosisDecision = entry
            ledger.bodyAnomalyDiagnosed = true
            ledger.facts = ledger.facts or {}
            ledger.facts.BODY_ANOMALY_DIAGNOSED = (ledger.facts.BODY_ANOMALY_DIAGNOSED or 0) + 1
        end
    end
    return changed
end

function UnifiedState.HospitalPromptAvailable(state)
    local now = state.time and (state.time.absoluteMonth or state.time.month) or 0
    return now > (state.hospitalPromptCooldownUntil or -1)
end

function UnifiedState.DeferDiagnosis(state)
    local now = state.time and (state.time.absoluteMonth or state.time.month) or 0
    state.hospitalPromptCooldownUntil = now + 1
end

function UnifiedState.AdjustAnomaly(state, ledger, sourceId, partId, options)
    UnifiedState.Ensure(state)
    local anomaly = state.activeAnomalies[partId]
    if not anomaly then return false end
    options = options or {}
    local before = anomaly.level or 1
    local beforeMonths = anomaly.remainingMonths or 1
    local levelDelta = options.levelDelta or 0
    anomaly.level = Clamp(before + levelDelta, 0, 4)
    if levelDelta < 0 and anomaly.level > 0 then
        anomaly.remainingMonths = UnifiedState.AnomalyStageMonths(anomaly.level)
        anomaly.createdMonth = CurrentMonth(state)
    elseif options.resetMonths then
        anomaly.remainingMonths = options.resetMonths
        anomaly.createdMonth = CurrentMonth(state)
    else
        anomaly.remainingMonths = (anomaly.remainingMonths or 1) + (options.monthsDelta or 0)
    end
    if anomaly.level ~= before then
        RecordChange(
            ledger, sourceId, "activeAnomalies." .. partId,
            before, anomaly.level - before, anomaly.level
        )
    end
    if anomaly.remainingMonths ~= beforeMonths then
        RecordChange(
            ledger, sourceId, "activeAnomalies." .. partId .. ".remainingMonths",
            beforeMonths, anomaly.remainingMonths - beforeMonths, anomaly.remainingMonths
        )
    end
    if anomaly.level <= 0 then
        anomaly.level = 1
        UnifiedState.AdvanceAnomalyStage(state, ledger, sourceId, partId)
    elseif anomaly.remainingMonths <= 0 then
        UnifiedState.AdvanceAnomalyStage(state, ledger, sourceId, partId)
    end
    UnifiedState.RecalculateHealthCap(state, ledger, sourceId)
    return true
end


function UnifiedState.ApplyGlobalRules(state, ledger, sourceId, tags)
    local live = UnifiedState.Ensure(state)
    local tagSet = {}
    for _, tag in ipairs(tags or {}) do tagSet[tag] = true end
    if tagSet.high_consumption then
        if live.stress >= 80 then
            UnifiedState.ApplyDelta(state, ledger, sourceId .. ":high_stress", "liveState.energy", -5)
        elseif live.stress >= 60 then
            UnifiedState.ApplyDelta(state, ledger, sourceId .. ":high_stress", "liveState.energy", -2)
        end
        if live.energy < 20 then
            UnifiedState.ApplyDelta(state, ledger, sourceId .. ":low_energy", "liveState.health", -4)
            for key, anomaly in pairs(state.activeAnomalies) do
                local before = anomaly.level or 1
                anomaly.level = Clamp(before + 1, 1, 4)
                if anomaly.level ~= before then
                    RecordChange(
                        ledger,
                        sourceId .. ":low_energy",
                        "activeAnomalies." .. key,
                        before,
                        anomaly.level - before,
                        anomaly.level
                    )
                    if ledger then
                        ledger.bodyConditionChanges = ledger.bodyConditionChanges or {}
                        table.insert(ledger.bodyConditionChanges, {
                            partId = key, part = anomaly.part or key,
                            kind = "LEVEL_WORSENED", beforeLevel = before,
                            level = anomaly.level, sourceId = sourceId .. ":low_energy",
                        })
                    end
                end
            end
        elseif live.energy < 40 then
            UnifiedState.ApplyDelta(state, ledger, sourceId .. ":low_energy", "liveState.health", -2)
        end
        if live.health < 60 then
            UnifiedState.ApplyDelta(state, ledger, sourceId .. ":low_health", "liveState.energy", -3)
        end
        UnifiedState.RecalculateHealthCap(state, ledger, sourceId)
    end
end

function UnifiedState.RecordStateSnapshot(state, ledger, sourceEventId, sourceOptionId, before)
    local live = UnifiedState.Ensure(state)
    local entry = {
        year = ledger.year,
        month = ledger.month,
        sourceEventId = sourceEventId,
        sourceOptionId = sourceOptionId,
        before = before,
        after = { health = live.health, energy = live.energy, stress = live.stress },
    }
    table.insert(state.stateHistory, entry)
    ledger.stateHistory = ledger.stateHistory or {}
    table.insert(ledger.stateHistory, entry)
end

function UnifiedState.ApplyEffects(state, ledger, sourceId, effects)
    for _, effect in ipairs(effects or {}) do
        if effect.type == "STATE_DELTA" then
            UnifiedState.ApplyDelta(state, ledger, sourceId, effect.target, effect.delta)
        elseif effect.type == "ABNORMAL_PART" then
            UnifiedState.ApplyAbnormalPart(state, ledger, sourceId, effect)
        end
    end
end

return UnifiedState
