local ConditionEvaluator = require("core.ConditionEvaluator")
local EffectExecutor = require("core.EffectExecutor")
local Definitions = require("data.Definitions")

local MonthEngine = {}

local function Clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

local function CopyEvent(event)
    return {
        id = event.id,
        kind = event.kind,
        title = event.title,
        body = event.body,
        status = event.status,
        handling = event.handling,
        choices = event.choices,
        relevantStatusKeys = event.relevantStatusKeys,
        decisionSignalKeys = event.decisionSignalKeys,
        bodyAdviceSeverity = event.bodyAdviceSeverity,
        bodySummary = event.bodySummary,
        bodyAdvice = event.bodyAdvice,
        againstBodyAdviceChoiceIds = event.againstBodyAdviceChoiceIds,
    }
end

local function Shuffle(items)
    local result = {}
    for i, item in ipairs(items) do
        result[i] = item
    end
    for i = #result, 2, -1 do
        local j = math.random(1, i)
        result[i], result[j] = result[j], result[i]
    end
    return result
end

local function AddEventFacts(event, ledger)
    for _, fact in ipairs(event.facts or {}) do
        EffectExecutor.AddFact(ledger, fact)
    end
end

local function GenerateContext(state)
    local stressCarry = math.floor((state.visibleState.stress - 35) / 12)
    local debtPenalty = math.floor(state.body.bodyDebt / 8)

    return {
        workload = Clamp(math.random(45, 82) + stressCarry, 0, 100),
        scheduleStability = Clamp(math.random(28, 68) - stressCarry, 0, 100),
        timeOwnership = Clamp(math.random(25, 62) - stressCarry, 0, 100),
        interruptionLevel = Clamp(math.random(35, 78) + stressCarry, 0, 100),
        mentalLoad = Clamp(math.random(45, 82), 0, 100),
        physicalDemand = Clamp(math.random(15, 42), 0, 100),
        sleepQuality = Clamp(math.random(38, 72) - debtPenalty, 0, 100),
        recoveryCondition = Clamp(math.random(42, 76) - debtPenalty, 0, 100),
        gymAccessibility = Clamp(math.random(55, 90), 0, 100),
        socialPull = Clamp(math.random(25, 68), 0, 100),
    }
end

local function SelectFixedEvents(state, ledger)
    local eligible = {}
    for _, event in ipairs(Definitions.FixedEvents) do
        if ConditionEvaluator.CheckAll(event.conditions, state, ledger) then
            table.insert(eligible, event)
        end
    end

    local selected = {}
    local shuffled = Shuffle(eligible)
    local count = math.min(2, #shuffled)
    for i = 1, count do
        local event = shuffled[i]
        table.insert(selected, CopyEvent(event))
        AddEventFacts(event, ledger)
    end
    return selected
end

local function SelectResponseEvent(state, ledger)
    local eligible = {}
    for _, event in ipairs(Definitions.ResponseEvents) do
        if ConditionEvaluator.CheckAll(event.conditions, state, ledger) then
            table.insert(eligible, event)
        end
    end
    if #eligible == 0 then
        return nil
    end

    local index = ((state.time.absoluteMonth - 1) % #eligible) + 1
    return CopyEvent(eligible[index])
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

function MonthEngine.PrepareMonth(state)
    local ledger = {
        year = state.time.year,
        month = state.time.month,
        context = GenerateContext(state),
        facts = {},
        events = {},
        responseEvent = nil,
        selectedChoiceId = nil,
        bodyAdviceDecisionRecord = {
            viewedBodyAdviceBeforeDecision = false,
            ignoredRelevantBodySignal = false,
            choseAgainstBodyAdvice = false,
        },
        training = nil,
        aftermath = nil,
        settlement = nil,
    }

    ledger.annualPlan = GetCurrentAnnualPlan(state)
    ledger.plannedSessions = CalculatePlannedSessions(state)

    ledger.events = SelectFixedEvents(state, ledger)
    ledger.responseEvent = SelectResponseEvent(state, ledger)
    ledger.trainingPreview = CalculateTrainingPreview(state, ledger.context, ledger.plannedSessions)

    state.currentLedger = ledger
    state.phase = "MONTH_ACTIVE"
    print(string.format("[MonthEngine] prepared year %d month %d", ledger.year, ledger.month))
end

function MonthEngine.MarkBodyAdviceViewed(state)
    local ledger = state.currentLedger
    if not ledger or ledger.settlement then return false end
    ledger.bodyAdviceDecisionRecord = ledger.bodyAdviceDecisionRecord or {}
    ledger.bodyAdviceDecisionRecord.viewedBodyAdviceBeforeDecision = true
    return true
end

local function SimulateTraining(state, ledger)
    local context = ledger.context
    local preview = ledger.trainingPreview
    local availableWindows = math.random(preview.minimum, math.max(preview.minimum, preview.maximum))
    local outcome = ledger.responseOutcome or {}
    local reservedWindow = outcome.reservedWindow or 0
    availableWindows = math.max(availableWindows, reservedWindow)
    local ordinaryWindows = math.max(0, availableWindows - reservedWindow)

    local inertia = 0.48 + state.tendencies.trainingStability * 0.025
    local bodyAvailability =
        context.recoveryCondition * 0.45 +
        context.sleepQuality * 0.30 +
        state.visibleState.bodyReserve * 0.25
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
    local decidedVisit = outcome.decidedVisit or 0
    local decidedEffective = outcome.decidedEffectiveSession or 0
    local decidedLight = outcome.decidedLightSession or 0
    local decidedMissed = outcome.decidedMissedWindow or 0
    local actualVisits = decidedVisit + ordinaryVisits
    local effectiveSessions = decidedEffective + ordinaryVisits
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
    }
    if ledger.facts.HIGH_WORKLOAD then table.insert(ledger.training.interruptionReasons, "工作或研究负荷") end
    if ledger.facts.BROKEN_SLEEP then table.insert(ledger.training.interruptionReasons, "睡眠连续性") end
    if ledger.facts.SCHEDULE_INTERRUPTED then table.insert(ledger.training.interruptionReasons, "日程中断") end
end

local function GenerateAnnualReport(state)
    local months = {}
    for _, ledger in ipairs(state.history) do
        if ledger.year == state.time.year then table.insert(months, ledger) end
    end
    local planned, visits, effective, excessive = 0, 0, 0, 0
    local disappearedMonths = 0
    for _, ledger in ipairs(months) do
        planned = planned + (ledger.training.plannedSessions or 0)
        visits = visits + (ledger.training.gymVisits or ledger.training.actualVisits or 0)
        effective = effective + (ledger.training.effectiveSessions or 0)
        excessive = excessive + (ledger.training.excessiveSessions or 0)
        if (ledger.training.gymVisits or ledger.training.actualVisits or 0) == 0 then disappearedMonths = disappearedMonths + 1 end
    end
    local plan = GetCurrentAnnualPlan(state)
    local ratio = planned > 0 and visits / planned or 0
    local actualText
    if ratio >= 0.9 then
        actualText = "你在大多数普通月份保留了训练。生活偶尔要求重新排队。"
    elseif ratio >= 0.55 then
        actualText = "训练在生活中拥有固定座位，但这个座位经常被临时借用。"
    else
        actualText = "计划始终保持完整。实际执行使用了另一套文件。"
    end
    if disappearedMonths >= 3 then actualText = actualText .. " 工作繁忙时，你会直接消失。" end
    if excessive > 0 then actualText = actualText .. " 错过计划后，你偶尔试图追加处理。" end

    local bodyText = effective > 0 and "力量与动作经验缓慢增加。" or "身体变化暂不明显。"
    if state.body.bodyDebt > 0 then bodyText = bodyText .. " 身体对部分兑现方式保留意见。" end

    return {
        year = state.time.year,
        initialWish = state.initialWish,
        commitment = plan and plan.commitment or "KEEP_REGULAR",
        plannedSessions = planned,
        gymVisits = visits,
        effectiveSessions = effective,
        actualText = actualText,
        bodyText = bodyText,
        identification = ratio >= 0.75
            and "训练尚未成为生活中心，但已经拥有了一个固定座位。"
            or "训练仍在申请固定位置。生活尚未完成审批。",
    }
end

local function SettleMonth(state, ledger)
    local energyDelta = 0
    local stressDelta = 0
    local reserveDelta = 0
    local debtDelta = 0

    if ledger.facts.HIGH_WORKLOAD then
        energyDelta = energyDelta - 8
        stressDelta = stressDelta + 9
    end
    if ledger.facts.BROKEN_SLEEP then
        energyDelta = energyDelta - 9
        reserveDelta = reserveDelta - 7
    end
    if ledger.facts.LATE_WORK or ledger.facts.LONG_SITTING then
        reserveDelta = reserveDelta - 5
    end
    if ledger.facts.CHOSE_REST or ledger.facts.CHOSE_LIGHT_TRAINING then
        energyDelta = energyDelta + 5
        reserveDelta = reserveDelta + 6
    end
    if ledger.facts.IGNORED_PAIN then
        debtDelta = debtDelta + 2
        reserveDelta = reserveDelta - 4
    end

    local sessions = ledger.training.effectiveSessions
    energyDelta = energyDelta - math.min(6, sessions * 2)
    reserveDelta = reserveDelta - math.min(4, sessions)

    if sessions > 0 then
        state.body.movementExperience = state.body.movementExperience + sessions
        state.body.strength = state.body.strength + math.max(0, sessions - 1)
        state.tendencies.trainingStability = Clamp(state.tendencies.trainingStability + 1, -100, 100)
    else
        state.tendencies.trainingStability = Clamp(state.tendencies.trainingStability - 1, -100, 100)
    end

    state.visibleState.energy = Clamp(state.visibleState.energy + energyDelta, 0, 100)
    state.visibleState.stress = Clamp(state.visibleState.stress + stressDelta - 3, 0, 100)
    state.visibleState.bodyReserve = Clamp(state.visibleState.bodyReserve + reserveDelta + 3, 0, 100)
    state.body.bodyDebt = Clamp(state.body.bodyDebt + debtDelta, 0, 100)

    ledger.settlement = {
        energyDelta = energyDelta,
        stressDelta = stressDelta - 3,
        bodyReserveDelta = reserveDelta + 3,
        bodyDebtDelta = debtDelta,
        headline = ledger.training.actualVisits == 0
            and "训练计划未执行。月份仍按规定结束。"
            or string.format("本月共在健身房出现 %d 次。", ledger.training.actualVisits),
        detail = sessions == ledger.training.actualVisits
            and "其中有效训练记录与到店记录基本一致。"
            or "到店记录与有效训练记录存在差异。",
    }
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
    local choiceId = ledger.selectedChoiceId
    if choiceId == "pretend_departed" then
        return { "你说自己已经出发。", "实验没有成功，林岚也没有继续确认。" }
    elseif choiceId == "train_as_planned" then
        return { "你还是去了，并完成了原来的训练。", "腰部没有阻止你，只是扩大了意见范围。" }
    elseif choiceId == "light_activity" then
        return { "你去了，但没有继续加重。", "林岚没有评价这个决定。" }
    elseif choiceId == "rest" then
        return { "你没有去。", "本周最后一个训练窗口安静地关闭了。" }
    elseif choiceId == "keep_small_window" then
        return { "你没有重新宣布开始。", "剩余的小窗口被实际保留了下来。" }
    elseif choiceId == "restart_next_month" then
        return { "你决定等到下个月再重新开始。", "本月剩余窗口没有被使用。" }
    elseif choiceId == "write_new_plan" then
        return { "你重新整理了一份计划。", "本月剩余时间没有因此增加。" }
    end
    return { "本月没有需要本人回应的事项。" }
end

local function ResponseOutcomeForChoice(choice)
    if choice.responseOutcome then return choice.responseOutcome end
    if choice.id == "train_as_planned" then
        return {
            reservedWindow = 1,
            decidedVisit = 1,
            decidedEffectiveSession = 1,
            decidedSocialVisit = 1,
        }
    elseif choice.id == "light_activity" then
        return {
            reservedWindow = 1,
            decidedVisit = 1,
            decidedEffectiveSession = 1,
            decidedLightSession = 1,
            decidedSocialVisit = 1,
        }
    elseif choice.id == "rest" then
        return { reservedWindow = 1, decidedMissedWindow = 1, decidedRest = 1 }
    elseif choice.id == "pretend_departed" then
        return { reservedWindow = 1, decidedMissedWindow = 1, decidedBrokenAppointment = 1 }
    end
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
        trace = "林岚没有再问。"
    elseif ledger.facts.IGNORED_PAIN then
        trace = "腰部意见仍未得到正式处理。"
    elseif ledger.facts.CHOSE_REST then
        trace = "身体注意到你主动结束了一次计划。"
    elseif ledger.facts.MISSED_NPC_INVITATION then
        trace = "你和林岚本月没有完成共同训练。"
    elseif ledger.training.excessiveSessions > 0 then
        trace = "身体开始记录不必要的追加。"
    end
    local summary = { execution }
    if trace then table.insert(summary, trace) end
    return summary
end

local function CaptureVisibleState(state)
    local relation = state.npcRelations.lin_lan
    return {
        bodyReserve = state.visibleState.bodyReserve,
        stress = state.visibleState.stress,
        bodyDebt = state.body.bodyDebt,
        trainingInertia = state.tendencies.trainingStability,
        linLanTrust = relation.trust,
        linLanStage = relation.stage,
    }
end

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

local function StageLabel(stage)
    return stage == "ACQUAINTED" and "熟悉" or "眼熟"
end

local function UpdatePublicRelationState(state)
    local relation = state.npcRelations.lin_lan
    if relation.trust >= 2 then
        relation.stage = "ACQUAINTED"
        relation.currentState = "她开始默认你会对自己的安排作出说明。"
    elseif relation.trust < 0 then
        relation.currentState = "她最近不再追问你的训练计划。"
    end
end

local function AddRelationStageChange(changes, before, after)
    if before.linLanStage ~= after.linLanStage then
        table.insert(changes, {
            key = "lin_lan_stage",
            label = "关系阶段",
            category = "RELATIONSHIP",
            changeType = "TRANSITION",
            before = StageLabel(before.linLanStage),
            after = StageLabel(after.linLanStage),
        })
    end
end

local function GenerateEventResultSnapshot(state, ledger, beforeChoice, afterChoice)
    local choiceChanges = {}
    local monthlyChanges = {}
    local training = ledger.training or {}
    local outcome = ledger.responseOutcome or {}

    AddCount(choiceChanges, "decided_visit", "实际到店", "TRAINING", outcome.decidedVisit)
    AddCount(choiceChanges, "decided_effective", "有效训练", "TRAINING", outcome.decidedEffectiveSession)
    AddCount(choiceChanges, "decided_light", "轻量训练", "TRAINING", outcome.decidedLightSession)
    AddCount(choiceChanges, "decided_missed", "本次训练窗口关闭", "TRAINING", outcome.decidedMissedWindow)
    if ledger.facts.CHANGED_PLAN then AddCount(choiceChanges, "plan_changes", "计划更换", "TRAINING", 1) end
    AddDelta(
        choiceChanges,
        "choice_training_inertia",
        "训练惯性",
        "STATE",
        beforeChoice.trainingInertia,
        afterChoice.trainingInertia
    )
    AddDelta(
        choiceChanges,
        "choice_lin_lan_relation",
        "林岚关系",
        "RELATIONSHIP",
        beforeChoice.linLanTrust,
        afterChoice.linLanTrust
    )
    AddRelationStageChange(choiceChanges, beforeChoice, afterChoice)
    AddCount(choiceChanges, "shared_training", "共同训练", "RELATIONSHIP", outcome.decidedSocialVisit)
    AddCount(choiceChanges, "broken_appointment", "爽约记录", "RELATIONSHIP", outcome.decidedBrokenAppointment)

    local choiceReserveDelta = 0
    local choiceDebtDelta = 0
    if ledger.facts.CHOSE_REST or ledger.facts.CHOSE_LIGHT_TRAINING then
        choiceReserveDelta = choiceReserveDelta + 6
    end
    if ledger.facts.IGNORED_PAIN then
        choiceReserveDelta = choiceReserveDelta - 4
        choiceDebtDelta = choiceDebtDelta + 2
    end
    choiceReserveDelta = choiceReserveDelta - math.min(4, outcome.decidedEffectiveSession or 0)
    AddDelta(choiceChanges, "choice_body_reserve", "身体余量", "BODY", 0, choiceReserveDelta)
    AddDelta(choiceChanges, "choice_waist_discomfort", "腰部不适", "BODY", 0, choiceDebtDelta)

    local after = CaptureVisibleState(state)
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
    local monthlyReserveDelta = (after.bodyReserve - afterChoice.bodyReserve) - choiceReserveDelta
    local monthlyDebtDelta = (after.bodyDebt - afterChoice.bodyDebt) - choiceDebtDelta
    AddDelta(monthlyChanges, "body_reserve", "身体余量", "BODY", 0, monthlyReserveDelta)
    AddDelta(monthlyChanges, "waist_discomfort", "腰部不适", "BODY", 0, monthlyDebtDelta)
    AddDelta(
        monthlyChanges,
        "monthly_training_inertia",
        "训练惯性",
        "STATE",
        afterChoice.trainingInertia,
        after.trainingInertia
    )
    AddDelta(monthlyChanges, "stress", "压力", "STATE", afterChoice.stress, after.stress)

    return {
        eventId = ledger.responseEvent and ledger.responseEvent.id or "month_auto_close",
        choiceId = ledger.selectedChoiceId,
        resultText = ledger.directResult,
        choiceChanges = choiceChanges,
        monthlyChanges = monthlyChanges,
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

    if ledger.responseEvent then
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
        ledger.selectedChoiceId = selected.id
        ledger.selectedChoiceText = selected.text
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
        EffectExecutor.ApplyAll(selected.effects, state, ledger)
        ledger.responseOutcome = ResponseOutcomeForChoice(selected)
        UpdatePublicRelationState(state)
        visibleAfterChoice = CaptureVisibleState(state)
    end

    SimulateTraining(state, ledger)
    SettleMonth(state, ledger)
    ledger.directResult = GenerateDirectResult(ledger)

    ledger.aftermath = SelectAftermath(state, ledger)
    ledger.archiveSummary = GenerateArchiveSummary(ledger)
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

    print(string.format("[MonthEngine] resolved month with %d visits", ledger.training.actualVisits))
    return true
end

return MonthEngine
