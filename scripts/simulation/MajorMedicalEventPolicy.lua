local MajorMedicalEventPolicy = {}

local CONFIG = {
    expensiveEventGapMonths = 12,
    expensiveEventThreshold = 8000,
    levelFourSurgeryDelayMonths = 6,
    majorForcedEventGapMonths = 6,
    fatherMaximumSurgeryDeferrals = 2,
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
    policy.fatherSurgeryDeferralCount = math.max(
        0, math.floor(policy.fatherSurgeryDeferralCount or 0)
    )
    if not policy.levelFourSurgeryHistoryMigrated then
        local function InspectLedger(ledger)
            local choiceId = ledger and ledger.selectedChoiceId or nil
            local forcedSurgery = choiceId and not choiceId:find("_hospital", 1, true)
                and (choiceId == "waist_level_four_surgery"
                    or choiceId:find("level_four_surgery_", 1, true) == 1
                    or choiceId:find("serious_surgery_", 1, true) == 1)
            if forcedSurgery then
                local month = ledger.absoluteMonth
                    or (((ledger.year or 1) - 1) * 12 + (ledger.month or 1))
                policy.lastLevelFourSurgeryMonth = math.max(
                    policy.lastLevelFourSurgeryMonth or 0, month
                )
            end
        end
        for _, ledger in ipairs(state.history or {}) do InspectLedger(ledger) end
        InspectLedger(state.currentLedger)
        policy.levelFourSurgeryHistoryMigrated = true
    end
    if not policy.majorForcedEventHistoryMigrated then
        local fatherMonth = policy.expensiveEvents.father_illness
        local accidentMonth = policy.expensiveEvents.car_accident
        policy.lastMajorForcedEventMonth = math.max(
            policy.lastMajorForcedEventMonth or 0,
            fatherMonth or 0,
            accidentMonth or 0
        )
        if policy.lastMajorForcedEventMonth == 0 then
            policy.lastMajorForcedEventMonth = nil
        end
        policy.majorForcedEventHistoryMigrated = true
    end
    return policy
end

function MajorMedicalEventPolicy.MarkLevelFourSurgery(state, eventId)
    local policy = Ensure(state)
    policy.lastLevelFourSurgeryMonth = AbsoluteMonth(state)
    policy.lastLevelFourSurgeryEventId = eventId
    return true
end

function MajorMedicalEventPolicy.HasRecentLevelFourSurgery(state)
    local lastMonth = Ensure(state).lastLevelFourSurgeryMonth
    return lastMonth ~= nil
        and AbsoluteMonth(state) - lastMonth < CONFIG.levelFourSurgeryDelayMonths
end

function MajorMedicalEventPolicy.CanTriggerExpensiveEvent(state)
    local lastMonth = Ensure(state).lastExpensiveEventMonth
    return not lastMonth or AbsoluteMonth(state) - lastMonth >= CONFIG.expensiveEventGapMonths
end

function MajorMedicalEventPolicy.HasRecentMajorForcedEvent(state)
    local lastMonth = Ensure(state).lastMajorForcedEventMonth
    return lastMonth ~= nil
        and AbsoluteMonth(state) - lastMonth < CONFIG.majorForcedEventGapMonths
end

function MajorMedicalEventPolicy.IsFatherIllnessOverdue(state)
    local illness = state.fatherIllnessState
    return Year(state) > CONFIG.father.lastYear
        and not (illness and illness.hasOccurred == true)
end

function MajorMedicalEventPolicy.MarkTriggered(state, eventId, cost)
    if (cost or 0) < CONFIG.expensiveEventThreshold then return false end
    local policy = Ensure(state)
    local month = AbsoluteMonth(state)
    policy.lastExpensiveEventMonth = month
    policy.lastExpensiveEventId = eventId
    policy.expensiveEvents[eventId] = month
    if eventId == "father_illness" or eventId == "car_accident" then
        policy.lastMajorForcedEventMonth = month
        policy.lastMajorForcedEventId = eventId
    end
    if eventId == "father_illness" then
        policy.fatherSurgeryDeferralCount = 0
        policy.fatherLastSurgeryDeferralYear = nil
    end
    return true
end

function MajorMedicalEventPolicy.CanTriggerFatherIllness(state)
    local year = Year(state)
    if not state.time or state.time.month ~= 12 then return false, "not_year_end" end
    local policy = Ensure(state)
    local lastDeferralYear = policy.fatherLastSurgeryDeferralYear
    if lastDeferralYear and year > lastDeferralYear + 1 then
        policy.fatherSurgeryDeferralCount = 0
        policy.fatherLastSurgeryDeferralYear = nil
        lastDeferralYear = nil
    end
    if lastDeferralYear == year then
        return false, "recent_level_four_surgery"
    end
    if MajorMedicalEventPolicy.HasRecentMajorForcedEvent(state) then
        return false, "major_forced_event_cooldown"
    end
    local continuingDeferral = policy.fatherSurgeryDeferralCount > 0
        and lastDeferralYear == year - 1
    if continuingDeferral
        and policy.fatherSurgeryDeferralCount
            >= CONFIG.fatherMaximumSurgeryDeferrals then
        return true, "forced_after_two_surgery_deferrals"
    end
    if not continuingDeferral then
        if year < CONFIG.father.firstYear then
            return false, "outside_year_window"
        end
        if year <= CONFIG.father.protectedThroughYear
            and HistoricalMoney(state) < CONFIG.father.minimumHistoricalMoney then
            return false, "historical_money_protection"
        end
    end
    if not MajorMedicalEventPolicy.CanTriggerExpensiveEvent(state) then
        return false, "expensive_event_cooldown"
    end
    if MajorMedicalEventPolicy.HasRecentLevelFourSurgery(state) then
        policy.fatherSurgeryDeferralCount = continuingDeferral
            and (policy.fatherSurgeryDeferralCount + 1) or 1
        policy.fatherLastSurgeryDeferralYear = year
        return false, "recent_level_four_surgery"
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
    if MajorMedicalEventPolicy.IsFatherIllnessOverdue(state) then
        return false, "overdue_father_event_has_priority"
    end
    local policy = Ensure(state)
    if policy.fatherSurgeryDeferralCount > 0 then
        return false, "father_event_has_priority"
    end
    if MajorMedicalEventPolicy.HasRecentLevelFourSurgery(state) then
        return false, "recent_level_four_surgery"
    end
    if MajorMedicalEventPolicy.HasRecentMajorForcedEvent(state) then
        return false, "major_forced_event_cooldown"
    end
    if not MajorMedicalEventPolicy.CanTriggerExpensiveEvent(state) then
        return false, "expensive_event_cooldown"
    end
    return true
end

MajorMedicalEventPolicy.Config = CONFIG

return MajorMedicalEventPolicy
