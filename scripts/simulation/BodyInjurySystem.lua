local BodyInjurySystem = {}
local SeriousInjuryService = require("simulation.SeriousInjuryService")

local TRAINING_GROWTH_MULTIPLIERS = {
    [1] = 1.00,
    [2] = 0.85,
    [3] = 0.60,
    [4] = 0.30,
}

local TRAINING_ENERGY_COSTS = {
    [1] = 0,
    [2] = 2,
    [3] = 4,
    [4] = 6,
}

local PART_LABELS = {
    shoulder = "肩部",
    knee = "膝部",
    wrist = "手腕",
    waist = "腰部",
}

local ACTION_FEEDBACK = {
    shoulder = {
        [1] = "肩部：推到最高点时有一点卡顿。",
        [2] = "肩部：第二组开始，你已经在刻意避开某个角度。",
        [3] = "肩部：抬高手臂以前，你先停了一下。",
        [4] = "肩部：它已经拒绝继续配合高强度动作。",
    },
    knee = {
        [1] = "膝部：下蹲到底时，你下意识放慢了。",
        [2] = "膝部：重复屈伸以后，那处不适变得更具体。",
        [3] = "膝部：起身时，你先确认了一下支撑是否可靠。",
        [4] = "膝部：它已经不再接受继续加量的解释。",
    },
    wrist = {
        [1] = "手腕：握住器械时不太敢完全发力。",
        [2] = "手腕：重复抓握以后，你开始频繁调整位置。",
        [3] = "手腕：发力以前，你先把角度重新摆了一遍。",
        [4] = "手腕：抓握已经明显影响到正常训练。",
    },
    waist = {
        [1] = "腰部：弯腰时有一点熟悉的牵扯感。",
        [2] = "腰部：起身时腰后侧明显发紧。",
        [3] = "腰部：弯腰以前，你先停了一下。",
        [4] = "腰部：它已经把继续训练从建议改成了拒绝。",
    },
}

local function HasTag(choice, wanted)
    for _, tag in ipairs(choice and choice.tags or {}) do
        if tag == wanted then return true end
    end
    return false
end

function BodyInjurySystem.Highest(state)
    local selectedId, selected = nil, nil
    local partOrder = { shoulder = 1, knee = 2, wrist = 3, waist = 4 }
    for partId, anomaly in pairs(state.activeAnomalies or {}) do
        local level = anomaly.level or 1
        local selectedLevel = selected and (selected.level or 1) or -1
        local months = anomaly.remainingMonths or 0
        local selectedMonths = selected and (selected.remainingMonths or 0) or -1
        if not selected or level > selectedLevel
            or (level == selectedLevel and months > selectedMonths)
            or (level == selectedLevel and months == selectedMonths
                and (partOrder[partId] or 99) < (partOrder[selectedId] or 99)) then
            selectedId, selected = partId, anomaly
        end
    end
    return selectedId, selected
end

function BodyInjurySystem.TrainingEffects(state)
    local partId, anomaly = BodyInjurySystem.Highest(state)
    local level = anomaly and math.max(1, math.min(4, anomaly.level or 1)) or 0
    local effects = {
        partId = partId,
        part = anomaly and (anomaly.part or PART_LABELS[partId] or partId) or nil,
        level = level,
        growthMultiplier = TRAINING_GROWTH_MULTIPLIERS[level] or 1,
        extraEnergyCost = TRAINING_ENERGY_COSTS[level] or 0,
    }
    local serious = SeriousInjuryService.TrainingEffects(state)
    if serious and serious.growthMultiplier < effects.growthMultiplier then
        effects.partId = nil
        effects.part = serious.part
        effects.level = serious.level
        effects.growthMultiplier = serious.growthMultiplier
        effects.extraEnergyCost = serious.extraEnergyCost
    end
    return effects
end

function BodyInjurySystem.EventWeightMultiplier(state, partId)
    local risk = state.compensationRisks and state.compensationRisks[partId]
    local discomfortMultiplier = risk and (risk.remainingMonths or 0) > 0
        and (risk.multiplier or 1) or 1
    if state.temporaryJointDiscomforts then
        if partId == "knee" and state.temporaryJointDiscomforts.ankle
            and (state.temporaryJointDiscomforts.ankle.remainingMonths or 0) > 0 then
            discomfortMultiplier = discomfortMultiplier * 1.1
        elseif (partId == "shoulder" or partId == "wrist")
            and state.temporaryJointDiscomforts.elbow
            and (state.temporaryJointDiscomforts.elbow.remainingMonths or 0) > 0 then
            discomfortMultiplier = discomfortMultiplier * 1.1
        end
    end
    if state.bodyRecoveryPhases and state.bodyRecoveryPhases[partId] then
        local lowEnergyMultiplier = state.liveState and (state.liveState.energy or 100) < 20
            and 1.4 or 1
        return 1.6 * lowEnergyMultiplier * discomfortMultiplier
    end
    local anomaly = state.activeAnomalies and state.activeAnomalies[partId]
    local level = anomaly and (anomaly.level or 1) or 0
    if level >= 4 then return 1.5 * discomfortMultiplier end
    if level == 3 then return 1.35 * discomfortMultiplier end
    if level == 2 then return 1.15 * discomfortMultiplier end
    return discomfortMultiplier
end

local function TargetPart(state, event)
    if event.partId then return event.partId end
    if event.targetAnomalyId then return event.targetAnomalyId end
    local partId = BodyInjurySystem.Highest(state)
    return partId
end

function BodyInjurySystem.DecorateEvent(state, event)
    local partId = TargetPart(state, event)
    local anomaly = partId and state.activeAnomalies and state.activeAnomalies[partId] or nil
    if not anomaly then return event end
    local level = anomaly.level or 1
    local part = anomaly.part or PART_LABELS[partId] or partId
    for _, choice in ipairs(event.choices or {}) do
        local worsens = choice.anomalyAdjustment
            and (choice.anomalyAdjustment.levelDelta or 0) > 0
        local highConsumption = choice.highConsumption or HasTag(choice, "high_consumption")
        if level >= 2 and (worsens or highConsumption) then
            choice.injuryWarningLevel = level
            choice.injuryWarning = string.format(
                "⚠ %s异常 Lv.%d：继续高负荷处理会提高恶化风险。",
                part, level
            )
        elseif level >= 2 and event.category == "body" then
            choice.injuryStatusHint = string.format(
                "%s异常 Lv.%d 正在影响本次处理。", part, level
            )
        end
    end
    return event
end

function BodyInjurySystem.WarningForChoice(state, choice)
    if not choice or (not choice.highIntensity and not choice.highConsumption
        and not HasTag(choice, "high_consumption")) then
        return nil
    end
    local _, serious = SeriousInjuryService.First(state)
    if serious then
        return string.format(
            "⛔ %s严重伤病：高强度训练会明显影响恢复。",
            serious.part or "身体"
        )
    end
    local partId, anomaly = BodyInjurySystem.Highest(state)
    if not anomaly or (anomaly.level or 1) < 2 then return nil end
    return string.format(
        "⚠ %s异常 Lv.%d：高强度训练会额外消耗精力，并降低本月训练成长。",
        anomaly.part or PART_LABELS[partId] or partId,
        anomaly.level or 1
    )
end

local function AppendResultLine(ledger, line)
    if not line or line == "" then return end
    if type(ledger.selectedResultText) ~= "table" then
        ledger.selectedResultText = ledger.selectedResultText
            and { tostring(ledger.selectedResultText) } or {}
    end
    table.insert(ledger.selectedResultText, line)
end

function BodyInjurySystem.AppendChoiceFeedback(state, ledger, event, choice, changeStartIndex)
    local partId = TargetPart(state, event)
    local anomaly = partId and state.activeAnomalies and state.activeAnomalies[partId] or nil
    if anomaly and event.category == "body" then
        local level = math.max(1, math.min(4, anomaly.level or 1))
        AppendResultLine(ledger, ACTION_FEEDBACK[partId] and ACTION_FEEDBACK[partId][level])
    end
    local changes = ledger.bodyConditionChanges or {}
    for index = (changeStartIndex or 0) + 1, #changes do
        local change = changes[index]
        local part = change.part or PART_LABELS[change.partId] or change.partId or "相关部位"
        if change.kind == "LEVEL_WORSENED" then
            AppendResultLine(ledger, string.format(
                "【%s异常升至 Lv.%d】", part, change.level or 1
            ))
        elseif change.kind == "NEW_ANOMALY" then
            AppendResultLine(ledger, string.format(
                "【%s出现 Lv.%d 异常】", part, change.level or 1
            ))
        elseif change.kind == "LEVEL_RECOVERED" then
            AppendResultLine(ledger, string.format(
                "【%s异常降至 Lv.%d】", part, change.level or 1
            ))
        elseif change.kind == "RECOVERY_PHASE_STARTED" then
            AppendResultLine(ledger, string.format(
                "【%s异常消失，进入恢复期】", part
            ))
        elseif change.kind == "RECURRENCE" then
            AppendResultLine(ledger, string.format(
                "【%s恢复期复发，异常升至 Lv.%d】", part, change.level or 2
            ))
        elseif change.kind == "SERIOUS_INJURY" then
            AppendResultLine(ledger, string.format(
                "【%s已转为严重伤病】", part
            ))
        end
    end
end

return BodyInjurySystem
