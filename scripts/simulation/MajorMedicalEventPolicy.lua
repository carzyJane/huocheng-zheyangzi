local MajorMedicalEventPolicy = {}

local CONFIG = {
    fatherTestTriggerMonth = 2,
    expensiveEventGapMonths = 12,
    expensiveEventThreshold = 8000,
    emergencySurgeryUnlockMonth = 25,
    emergencySurgeryBaseCost = 2000,
    father = {
        firstYear = 5,
        lastYear = 10,
        protectedThroughYear = 8,
        minimumHistoricalMoney = 1500,
    },
    carAccident = {
        unlockMonth = 121,
        minimumHistoricalMoney = 0,
    },
}

local function AbsoluteMonth(state)
    return state.time and (state.time.absoluteMonth
        or (((state.time.year or 1) - 1) * 12 + (state.time.month or 1))) or 1
end

local function Year(state)
    return state.time and (state.time.year
        or math.floor((AbsoluteMonth(state) - 1) / 12) + 1) or 1
end

local function HistoricalMoney(state)
    return state.economy and math.max(0, state.economy.totalEarned or 0) or 0
end

local function Ensure(state)
    state.majorMedicalEventPolicy = state.majorMedicalEventPolicy or {}
    local policy = state.majorMedicalEventPolicy
    policy.expensiveEvents = policy.expensiveEvents or {}
    return policy
end

function MajorMedicalEventPolicy.CanTriggerExpensiveEvent(state)
    local lastMonth = Ensure(state).lastExpensiveEventMonth
    return not lastMonth or AbsoluteMonth(state) - lastMonth >= CONFIG.expensiveEventGapMonths
end

function MajorMedicalEventPolicy.MarkTriggered(state, eventId, cost)
    if (cost or 0) < CONFIG.expensiveEventThreshold then return false end
    local policy = Ensure(state)
    local month = AbsoluteMonth(state)
    policy.lastExpensiveEventMonth = month
    policy.lastExpensiveEventId = eventId
    policy.expensiveEvents[eventId] = month
    return true
end

function MajorMedicalEventPolicy.CanTriggerFatherIllness(state)
    if CONFIG.fatherTestTriggerMonth
        and AbsoluteMonth(state) == CONFIG.fatherTestTriggerMonth then
        return true
    end
    local year = Year(state)
    if not state.time or state.time.month ~= 12 then return false, "not_year_end" end
    if year < CONFIG.father.firstYear or year > CONFIG.father.lastYear then
        return false, "outside_year_window"
    end
    if year <= CONFIG.father.protectedThroughYear
        and HistoricalMoney(state) < CONFIG.father.minimumHistoricalMoney then
        return false, "historical_money_protection"
    end
    if not MajorMedicalEventPolicy.CanTriggerExpensiveEvent(state) then
        return false, "expensive_event_cooldown"
    end
    return true
end

function MajorMedicalEventPolicy.CanTriggerCarAccident(state)
    if AbsoluteMonth(state) < CONFIG.carAccident.unlockMonth then
        return false, "too_early"
    end
    if HistoricalMoney(state) < CONFIG.carAccident.minimumHistoricalMoney then
        return false, "historical_money_protection"
    end
    if not MajorMedicalEventPolicy.CanTriggerExpensiveEvent(state) then
        return false, "expensive_event_cooldown"
    end
    return true
end

function MajorMedicalEventPolicy.EmergencySurgeryUnlocked(state)
    return AbsoluteMonth(state) >= CONFIG.emergencySurgeryUnlockMonth
end

MajorMedicalEventPolicy.Config = CONFIG

return MajorMedicalEventPolicy
