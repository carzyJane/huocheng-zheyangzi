local BodyData = {}

local function Clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

local function Level(value, step)
    return math.max(0, math.floor(value / step + 0.5))
end

local function HasFact(ledger, fact)
    return ledger and ledger.facts and (ledger.facts[fact] or 0) > 0
end

local function SleepText(value)
    if value >= 67 then return "较高" end
    if value >= 40 then return "中等" end
    return "较低"
end

local function ReserveText(value)
    if value >= 70 then return "良好" end
    if value >= 45 then return "尚可" end
    return "偏低"
end

local function MomentumText(value)
    if value >= 8 then return "较稳定" end
    if value >= 2 then return "维持中" end
    return "容易中断"
end

function BodyData.Current(state)
    local ledger = state.currentLedger
    local sleep = ledger and ledger.context and ledger.context.sleepQuality or 50
    local painLabel = "暂无公开异常"
    if state.body.bodyDebt >= 6 then
        painLabel = "腰部正式异议"
    elseif state.body.bodyDebt > 0 or HasFact(ledger, "BODY_COMPLAINT") then
        painLabel = "腰部需要留意"
    end

    local comment = "身体目前基本配合，但不承诺长期维持。"
    if state.visibleState.bodyReserve < 45 then
        comment = "身体仍可参与，但要求本人不要把沉默理解为同意。"
    elseif state.body.bodyDebt >= 6 then
        comment = "身体已经提交正式异议。本人仍拥有最终决定权。"
    end

    return {
        sleepState = SleepText(sleep),
        currentBodyReserve = ReserveText(state.visibleState.bodyReserve),
        currentPainAreas = painLabel,
        trainingMomentum = MomentumText(state.tendencies.trainingStability),
        currentBodyComment = comment,
    }
end

local function TrainingAccumulation(history)
    local trainedMonths = 0
    local effectiveMonths = 0
    local interruptionCount = 0
    local restartCount = 0
    local adjustmentCount = 0
    local currentStreak = 0
    local longestStreak = 0

    for _, ledger in ipairs(history or {}) do
        local training = ledger.training or {}
        local visits = training.actualVisits or training.gymVisits or 0
        local effective = training.effectiveSessions or 0
        if visits > 0 then
            trainedMonths = trainedMonths + 1
            currentStreak = currentStreak + 1
            longestStreak = math.max(longestStreak, currentStreak)
        else
            interruptionCount = interruptionCount + 1
            currentStreak = 0
        end
        if effective > 0 then effectiveMonths = effectiveMonths + 1 end
        if ledger.selectedChoiceId == "restart_next_month" then restartCount = restartCount + 1 end
        if ledger.selectedChoiceId == "write_new_plan" or ledger.selectedChoiceId == "keep_small_window" then
            adjustmentCount = adjustmentCount + 1
        end
    end

    return {
        totalTrainingMonths = trainedMonths,
        effectiveTrainingMonths = effectiveMonths,
        longestTrainingStreak = longestStreak,
        currentTrainingStreak = currentStreak,
        interruptionCount = interruptionCount,
        restartCount = restartCount,
        adjustmentCount = adjustmentCount,
    }
end

local function BodyPartHistory(history)
    local waist = {
        id = "waist",
        label = "腰部",
        abnormalCount = 0,
        formalObjectionCount = 0,
        adjustmentCount = 0,
        lastMonth = nil,
    }
    for _, ledger in ipairs(history or {}) do
        if HasFact(ledger, "BODY_COMPLAINT") or HasFact(ledger, "IGNORED_PAIN") then
            waist.abnormalCount = waist.abnormalCount + 1
            waist.lastMonth = ledger.month
        end
        if HasFact(ledger, "IGNORED_PAIN") then
            waist.formalObjectionCount = waist.formalObjectionCount + 1
        end
        if HasFact(ledger, "CHOSE_LIGHT_TRAINING") or HasFact(ledger, "CHOSE_REST") then
            waist.adjustmentCount = waist.adjustmentCount + 1
        end
    end
    return waist.abnormalCount > 0 and { waist } or {}
end

local function BodyReserveTrend(state)
    local history = state.history or {}
    local values = {}
    local reserve = state.visibleState.bodyReserve
    for index = #history, 1, -1 do
        local ledger = history[index]
        table.insert(values, 1, {
            year = ledger.year,
            month = ledger.month,
            value = reserve,
        })
        local delta = ledger.settlement and ledger.settlement.bodyReserveDelta or 0
        reserve = Clamp(reserve - delta, 0, 100)
    end
    local recent = {}
    for index = math.max(1, #values - 4), #values do
        table.insert(recent, values[index])
    end
    return recent
end

function BodyData.Profile(state)
    local accumulation = TrainingAccumulation(state.history)
    local trend = BodyReserveTrend(state)
    local recoveryTotal = 0
    for _, item in ipairs(trend) do recoveryTotal = recoveryTotal + item.value end
    local recoveryValue = #trend > 0 and recoveryTotal / #trend or state.visibleState.bodyReserve

    return {
        strengthLevel = Level(state.body.strength, 5),
        enduranceLevel = Level(state.body.conditioning, 10),
        recoveryBaseline = Clamp(Level(recoveryValue, 20), 0, 5),
        activityLevel = Level(state.body.movementExperience, 5),
        bodyLoad = Clamp(Level(state.body.bodyDebt, 2), 0, 5),
        strengthChange = Level(state.body.strength, 5) - Level(10, 5),
        enduranceChange = Level(state.body.conditioning, 10) - Level(30, 10),
        bodyLoadChange = Clamp(Level(state.body.bodyDebt, 2), 0, 5),
        accumulation = accumulation,
        bodyPartHistory = BodyPartHistory(state.history),
        monthlyBodyHistory = trend,
    }
end

return BodyData
