local CareerMajorEventData = require("data.CareerMajorEventData")
local MajorEventScheduler = require("simulation.MajorEventScheduler")
local RegistrationData = require("data.RegistrationData")
local OccupationalConditionData = require("data.OccupationalConditionData")
local StudentCareerSystem = require("simulation.StudentCareerSystem")
local CareerLevelSystem = require("simulation.CareerLevelSystem")

local CareerMajorEventService = {}

local CHECK_CHANCE = 30
local PITY_CHECKS = 4
local COOLDOWN_MONTHS = 12

local function CurrentMonth(state)
    return state.time and (state.time.absoluteMonth or state.time.month) or 1
end

local function CopyList(values)
    local result = {}
    for _, value in ipairs(values or {}) do table.insert(result, value) end
    return result
end

function CareerMajorEventService.JobKey(state)
    local identity = state.identity or {}
    local category = identity.category or state.occupation or "student"
    local subtype = identity.subtype
    if category == "student" then
        if subtype == "high_school_student" then return "high_school_student" end
        if subtype == "graduate_student" or subtype == "phd_student" then
            return "graduate_academic"
        end
        return nil
    end
    if category == "family_caregiver" then
        local care = state.lifeBackground and state.lifeBackground.care
        return care == "children" and "caregiver_child" or nil
    end
    if category == "freelancer" then return "freelancer" end
    return subtype
end

local function StartingMonths(state)
    if state.studentCareer then return state.studentCareer.monthsInStage or 0 end
    return state.totalSocialWorkMonths or 0
end

function CareerMajorEventService.Ensure(state)
    local jobKey = CareerMajorEventService.JobKey(state)
    state.careerMajorProgress = state.careerMajorProgress or {
        currentJobKey = jobKey,
        monthsInCurrentJob = StartingMonths(state),
        completedEventIds = {}, tags = {}, modifiers = {},
        reservedEventId = nil, eligibleCheckCount = 0,
    }
    local progress = state.careerMajorProgress
    progress.completedEventIds = progress.completedEventIds or {}
    progress.tags = progress.tags or {}
    progress.modifiers = progress.modifiers or {}
    progress.monthsInCurrentJob = math.max(0, progress.monthsInCurrentJob or 0)
    progress.eligibleCheckCount = math.max(0, progress.eligibleCheckCount or 0)
    if progress.currentJobKey ~= jobKey then
        if progress.reservedEventId then
            MajorEventScheduler.CancelPending(state, progress.reservedEventId)
        end
        progress.currentJobKey = jobKey
        progress.monthsInCurrentJob = 0
        progress.reservedEventId = nil
        progress.eligibleCheckCount = 0
        progress.lastCheckMonth = nil
        progress.jobChangedMonth = CurrentMonth(state)
    end
    return progress
end

local function HasRelevantAnomaly(state, parts)
    for partId, anomaly in pairs(state.activeAnomalies or {}) do
        if not parts or parts[partId] then
            if (anomaly.level or 1) > 0 then return true end
        end
    end
    return false
end

local function ExtraConditionMet(state, event)
    local condition = event.extraTrigger
    if not condition then return true end
    if condition == "body_growth" then
        local stats = state.playerStats or {}
        return (stats.muscleMass or 0) >= 25 or (stats.strength or 0) >= 25
    elseif condition == "lower_or_waist_anomaly" then
        return HasRelevantAnomaly(state, { knee = true, waist = true })
    elseif condition == "any_anomaly" then
        return HasRelevantAnomaly(state)
    end
    return false
end

local function EventChangesCareer(event)
    for _, choice in ipairs(event and event.choices or {}) do
        for _, effect in ipairs(choice.effects or {}) do
            if effect.type == "CHANGE_CAREER" or effect.type == "ENTER_UNEMPLOYMENT" then
                return true
            end
        end
    end
    return false
end

local function Eligible(state, progress, event)
    if state.dualCareer and state.dualCareer.finalCareer == true
        and EventChangesCareer(event) then return false end
    local tenureUnlocked = progress.monthsInCurrentJob >= (event.minCareerMonths or 0)
    if event.earlyExtraTrigger and ExtraConditionMet(state, {
        extraTrigger = event.earlyExtraTrigger,
    }) then
        tenureUnlocked = true
    end
    return event.jobKey == progress.currentJobKey
        and tenureUnlocked
        and not progress.completedEventIds[event.id]
        and ExtraConditionMet(state, event)
end

local function Weight(progress, event)
    local elapsedMonths = math.max(0, progress.monthsInCurrentJob - (event.minCareerMonths or 0))
    local weight = elapsedMonths <= 6 and 4 or (elapsedMonths <= 18 and 2 or 1)
    if event.extraTrigger then weight = weight + 3 end
    return weight
end

local function WeightedPick(progress, candidates)
    local total = 0
    for _, event in ipairs(candidates) do total = total + Weight(progress, event) end
    local roll = math.random(1, math.max(1, total))
    for _, event in ipairs(candidates) do
        roll = roll - Weight(progress, event)
        if roll <= 0 then return event end
    end
    return candidates[#candidates]
end

function CareerMajorEventService.SelectCandidate(state)
    if state.employmentStatus == "unemployed" then return nil end
    local progress = CareerMajorEventService.Ensure(state)
    if not progress.currentJobKey then return nil end
    if not MajorEventScheduler.WorldStatusMajorReady(state) then return nil end
    if progress.reservedEventId then
        local reserved = CareerMajorEventData.Get(progress.reservedEventId)
        if reserved and Eligible(state, progress, reserved) then return reserved end
        MajorEventScheduler.CancelPending(state, progress.reservedEventId)
        progress.reservedEventId = nil
    end
    local now = CurrentMonth(state)
    if progress.lastResolvedMonth
        and now - progress.lastResolvedMonth < COOLDOWN_MONTHS then return nil end
    local candidates = {}
    for _, event in ipairs(CareerMajorEventData.ForJob(progress.currentJobKey)) do
        if Eligible(state, progress, event) then table.insert(candidates, event) end
    end
    if #candidates == 0 then return nil end
    if progress.lastCheckMonth ~= now then
        progress.lastCheckMonth = now
        progress.eligibleCheckCount = progress.eligibleCheckCount + 1
        progress.lastRoll = math.random(1, 100)
    end
    if progress.eligibleCheckCount < PITY_CHECKS
        and (progress.lastRoll or 100) > CHECK_CHANCE then return nil end
    local selected = WeightedPick(progress, candidates)
    progress.reservedEventId = selected.id
    return selected
end

function CareerMajorEventService.ResolveEvent(state, event)
    if not event or event.source ~= "career" or not event.isCareerMajorEvent then return end
    local progress = CareerMajorEventService.Ensure(state)
    progress.completedEventIds[event.id] = true
    progress.reservedEventId = nil
    progress.lastResolvedMonth = CurrentMonth(state)
    progress.eligibleCheckCount = 0
    progress.lastCheckMonth = nil
    progress.lastRoll = nil
end

function CareerMajorEventService.CompleteSettledMonth(state, ledger)
    local progress = CareerMajorEventService.Ensure(state)
    local key = string.format("%d-%02d", ledger.year or 1, ledger.month or 1)
    if progress.lastSettledMonthKey == key then return false end
    progress.lastSettledMonthKey = key
    if state.employmentStatus ~= "unemployed" and progress.currentJobKey
        and progress.jobChangedMonth ~= CurrentMonth(state) then
        progress.monthsInCurrentJob = progress.monthsInCurrentJob + 1
    end
    for modifierId, modifier in pairs(progress.modifiers) do
        modifier.remainingMonths = math.max(0, (modifier.remainingMonths or 0) - 1)
        if modifier.remainingMonths <= 0 then progress.modifiers[modifierId] = nil end
    end
    return true
end

function CareerMajorEventService.AddTag(state, tag)
    if not tag then return end
    CareerMajorEventService.Ensure(state).tags[tag] = true
end

function CareerMajorEventService.AddModifier(state, modifier)
    if not modifier or not modifier.id then return end
    local stored = {}
    for key, value in pairs(modifier) do stored[key] = value end
    CareerMajorEventService.Ensure(state).modifiers[stored.id] = stored
end

function CareerMajorEventService.ApplyModifiers(state, ledger)
    local progress = CareerMajorEventService.Ensure(state)
    ledger.careerModifiersApplied = ledger.careerModifiersApplied or {}
    for modifierId, modifier in pairs(progress.modifiers) do
        if (modifier.remainingMonths or 0) > 0
            and not ledger.careerModifiersApplied[modifierId] then
            ledger.trainingSessionDelta = (ledger.trainingSessionDelta or 0)
                + (modifier.trainingVisitDelta or 0)
            ledger.trainingGrowthModifier = (ledger.trainingGrowthModifier or 1)
                * (modifier.trainingGainMultiplier or 1)
            ledger.careerModifiersApplied[modifierId] = true
        end
    end
end

function CareerMajorEventService.IncomeMultiplier(state)
    local multiplier = 1
    for _, modifier in pairs(CareerMajorEventService.Ensure(state).modifiers) do
        if (modifier.remainingMonths or 0) > 0 then
            multiplier = multiplier * (modifier.incomeMultiplier or 1)
        end
    end
    return multiplier
end

function CareerMajorEventService.AdjustMonthlyIncome(state, delta)
    if state.dualCareer and state.dualCareer.caregiverFreelancer == true then
        state.dualCareer.freelanceBaseIncome = math.max(
            0,
            (state.dualCareer.freelanceBaseIncome or 20) + (delta or 0)
        )
        state.incomeMode = "caregiver_freelancer"
        state.fixedMonthlyIncome = nil
        return
    end
    local current = state.fixedMonthlyIncome
    if not current then
        local category = state.identity and state.identity.category or state.occupation
        current = category == "student" and 20 or 100
    end
    state.fixedMonthlyIncome = math.max(0, current + (delta or 0))
    state.incomeMode = "career_major_fixed"
end

local CAREER_TARGETS = {
    office_technical = { category = "office_worker", subtype = "technical_role" },
    office_admin = { category = "office_worker", subtype = "administrative_role" },
    public_education = { category = "public_institution", subtype = "education_role" },
    freelancer = { category = "freelancer" },
}

function CareerMajorEventService.ChangeCareer(state, targetId)
    if state.dualCareer and state.dualCareer.finalCareer == true then return false end
    local target = CAREER_TARGETS[targetId]
    if not target then return false end
    local previous = state.identity and state.identity.category or state.occupation
    local enteredWorkforce = previous == "student"
    local identityDef = RegistrationData.FindIdentity(target.category)
    local subtypeLabel = nil
    for _, option in ipairs(identityDef and identityDef.specializations or {}) do
        if option.value == target.subtype then subtypeLabel = option.label break end
    end
    state.identity = state.identity or {}
    state.identity.category = target.category
    state.identity.subtype = target.subtype
    state.identity.specializationName = subtypeLabel
    state.identity.displayName = subtypeLabel
        and ((identityDef and identityDef.label or target.category) .. " / " .. subtypeLabel)
        or (identityDef and identityDef.label or target.category)
    state.occupation = target.category
    if previous ~= target.category then CareerLevelSystem.Reset(state) end
    state.studentCareer = nil
    if enteredWorkforce then
        state.enteredWorkforceFromStudent = true
        state.socialWork = {
            enabled = true,
            monthsWorkedAfterStudent = 0,
            firstOccupationAfterStudent = target.category,
            occupationalDiseaseEventRequired = false,
            occupationalDiseaseEventResolved = false,
        }
    end
    state.employmentStatus = "employed"
    state.incomeMode = "occupation_fixed"
    state.fixedMonthlyIncome = nil
    state.occupationRemarks = CopyList(OccupationalConditionData.Get(target.category).remarks)
    state.occupationRemarksVersion = 1
    state.careerHistory = state.careerHistory or {}
    table.insert(state.careerHistory, {
        fromOccupation = previous, toOccupation = target.category,
        transitionType = "career_major_choice",
        gameYear = state.time.year, gameMonth = state.time.month,
    })
    StudentCareerSystem.InitializeSocialCareer(state)
    state.incomeMode = "occupation_fixed"
    CareerMajorEventService.Ensure(state)
    return true
end

function CareerMajorEventService.EnterUnemployment(state)
    return StudentCareerSystem.ForceEnterUnemployment(
        state,
        "career_major_job_loss"
    ) ~= nil
end

CareerMajorEventService.CooldownMonths = COOLDOWN_MONTHS
CareerMajorEventService.CheckChance = CHECK_CHANCE
CareerMajorEventService.PityChecks = PITY_CHECKS

return CareerMajorEventService
