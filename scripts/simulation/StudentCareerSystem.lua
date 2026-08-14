local Data = require("data.StudentCareerData")
local RegistrationData = require("data.RegistrationData")
local OccupationalConditionData = require("data.OccupationalConditionData")
local OccupationalConditionSystem = require("simulation.OccupationalConditionSystem")
local UnifiedState = require("core.UnifiedState")
local CareerLevelSystem = require("simulation.CareerLevelSystem")

local StudentCareerSystem = {}

local UNEMPLOYMENT_IMPACT_TEXT =
    "失业期间，每月工资为 0。因为失业的原因你很闲，所以每月可以安排 3 次地点行动。"

local JOB_LOSS_EXEMPT_OCCUPATIONS = {
    family_caregiver = true,
    freelancer = true,
}

local function CanTriggerJobLoss(state)
    local occupation = state.occupation
        or (state.identity and state.identity.category)
    return occupation ~= "student" and not JOB_LOSS_EXEMPT_OCCUPATIONS[occupation]
end

local function IsCaregiverFreelancer(state)
    return state and state.dualCareer
        and state.dualCareer.caregiverFreelancer == true
end

local function CopyList(values)
    local copied = {}
    for _, value in ipairs(values or {}) do table.insert(copied, value) end
    return copied
end

function StudentCareerSystem.CreateStage(stage)
    return {
        stage = stage,
        monthsInStage = 0,
        transitionRequired = false,
        transitionEventId = nil,
        workforceSelectionPending = false,
    }
end

local function InferStage(state)
    local identity = state.identity or {}
    local subtype = state.occupationSubtype or state.studentSubtype
        or state.identitySubtype or identity.subtype or identity.displayName or ""
    if Data.SubtypeToStage[subtype] then return Data.SubtypeToStage[subtype] end
    if tostring(subtype):find("高中", 1, true) then return "high_school" end
    if tostring(subtype):find("大学", 1, true) then return "undergraduate" end
    if tostring(subtype):find("研究生", 1, true)
        or tostring(subtype):find("硕士", 1, true) then return "graduate" end
    if tostring(subtype):find("博士", 1, true) then return "phd" end
    return "undergraduate"
end

function StudentCareerSystem.IsHighSchoolStudent(state)
    if not state then return false end
    if state.studentCareer and state.studentCareer.stage == "high_school" then return true end
    local identity = state.identity or {}
    local subtype = state.occupationSubtype or state.studentSubtype
        or state.identitySubtype or identity.subtype
    return subtype == "high_school_student"
end

local function UpdateStudentIdentity(state)
    local career = state.studentCareer
    if not career then return end
    local label = Data.StageLabels[career.stage] or "学生"
    state.identity = state.identity or {}
    state.identity.category = "student"
    state.identity.subtype = Data.StageToSubtype[career.stage]
    state.identity.specializationName = label
    state.identity.displayName = "学生 · " .. label
    state.occupation = "student"
    state.occupationRemarks = CopyList(Data.StageRemarks[career.stage])
    state.occupationRemarksVersion = 1
end

function StudentCareerSystem.Ensure(state)
    if state.dualCareer and state.dualCareer.caregiverFreelancer == true then
        state.dualCareer.finalCareer = true
    end
    CareerLevelSystem.Ensure(state)
    state.education = state.education or { highestCompletedLevel = nil, history = {} }
    state.education.history = state.education.history or {}
    state.careerHistory = state.careerHistory or {}
    state.careerProgressSettlementKeys = state.careerProgressSettlementKeys or {}
    state.enteredWorkforceFromStudent = state.enteredWorkforceFromStudent == true
    if state.occupation == "student"
        or (state.identity and state.identity.category == "student") then
        state.studentCareer = state.studentCareer or StudentCareerSystem.CreateStage(InferStage(state))
        local career = state.studentCareer
        career.stage = Data.StageLabels[career.stage] and career.stage or InferStage(state)
        career.monthsInStage = math.max(0, math.min(36, career.monthsInStage or 0))
        career.transitionRequired = career.transitionRequired == true
        career.transitionEventId = career.transitionRequired
            and (career.transitionEventId or Data.TransitionEvents[career.stage].id) or nil
        career.workforceSelectionPending = career.workforceSelectionPending == true
        state.incomeMode = "student_fixed"
        UpdateStudentIdentity(state)
    elseif state.studentCareer and not state.studentCareer.transitionRequired then
        state.studentCareer = nil
    end
    state.socialWork = state.socialWork or {
        enabled = false,
        monthsWorkedAfterStudent = 0,
        firstOccupationAfterStudent = nil,
        occupationalDiseaseEventRequired = false,
        occupationalDiseaseEventResolved = false,
    }
    local work = state.socialWork
    work.enabled = work.enabled == true
    work.monthsWorkedAfterStudent = math.max(0, work.monthsWorkedAfterStudent or 0)
    work.occupationalDiseaseEventRequired = work.occupationalDiseaseEventRequired == true
    work.occupationalDiseaseEventResolved = work.occupationalDiseaseEventResolved == true
    if state.enteredWorkforceFromStudent
        and state.incomeMode ~= "unemployed"
        and state.incomeMode ~= "post_unemployment_fixed"
        and state.incomeMode ~= "caregiver_freelancer"
        and state.incomeMode ~= "family_caregiver_fixed" then
        state.incomeMode = "post_student_random"
    end
    state.totalSocialWorkMonths = math.max(
        0,
        state.totalSocialWorkMonths or work.monthsWorkedAfterStudent or 0
    )
    state.employmentStatus = state.employmentStatus or "employed"
    state.caregiverFreelanceState = state.caregiverFreelanceState or {
        eligibleChecks = 0,
        pending = false,
        resolved = false,
    }
    local caregiverFreelance = state.caregiverFreelanceState
    caregiverFreelance.eligibleChecks = math.max(0, caregiverFreelance.eligibleChecks or 0)
    caregiverFreelance.pending = caregiverFreelance.pending == true
    caregiverFreelance.resolved = caregiverFreelance.resolved == true
    caregiverFreelance.rejectionCount = math.max(0,
        math.floor(caregiverFreelance.rejectionCount or 0))
    caregiverFreelance.nextOfferMonth = caregiverFreelance.nextOfferMonth
    if not state.unemploymentState then
        state.unemploymentState = {
            triggerMonth = not CanTriggerJobLoss(state)
                and nil or Data.UnemploymentTriggerMonthForTesting,
            hasTriggered = false,
            isUnemployed = false,
            monthsUnemployed = 0,
            isResolved = false,
            previousOccupation = nil,
            pendingForcedEvent = nil,
        }
    end
    local unemployment = state.unemploymentState
    if CanTriggerJobLoss(state) and unemployment.triggerMonth == nil then
        unemployment.triggerMonth = Data.UnemploymentTriggerMonthForTesting
    elseif not CanTriggerJobLoss(state) and not unemployment.isUnemployed then
        unemployment.triggerMonth = nil
        if unemployment.pendingForcedEvent == "job_loss" then
            unemployment.pendingForcedEvent = nil
        end
    end
    unemployment.hasTriggered = unemployment.hasTriggered == true
    unemployment.isUnemployed = unemployment.isUnemployed == true
    unemployment.monthsUnemployed = math.max(0, unemployment.monthsUnemployed or 0)
    unemployment.isResolved = unemployment.isResolved == true
    unemployment.freelancerTransitionRejectionCount = math.max(0,
        math.floor(unemployment.freelancerTransitionRejectionCount or 0))
    if unemployment.isUnemployed then
        state.employmentStatus = "unemployed"
        state.incomeMode = "unemployed"
        state.identity = state.identity or {}
        state.identity.category = "unemployed"
        state.identity.subtype = nil
        state.identity.specializationName = nil
        state.identity.displayName = "失业中"
    end
    if CanTriggerJobLoss(state) and state.employmentStatus == "employed"
        and not unemployment.hasTriggered and not unemployment.isResolved
        and state.totalSocialWorkMonths >= (unemployment.triggerMonth or math.huge) then
        unemployment.pendingForcedEvent = unemployment.pendingForcedEvent or "job_loss"
    end
    return state.studentCareer
end

function StudentCareerSystem.InitializeSocialCareer(state)
    StudentCareerSystem.Ensure(state)
    local unemployment = state.unemploymentState
    if CanTriggerJobLoss(state) and unemployment.triggerMonth == nil then
        unemployment.triggerMonth = Data.UnemploymentTriggerMonthForTesting
    elseif not CanTriggerJobLoss(state) then
        unemployment.triggerMonth = nil
        unemployment.pendingForcedEvent = nil
    end
    state.employmentStatus = "employed"
    return unemployment
end

function StudentCareerSystem.IsUnemployed(state)
    if not state then return false end
    return state.employmentStatus == "unemployed"
        or (state.unemploymentState and state.unemploymentState.isUnemployed == true)
        or (state.identity and state.identity.category == "unemployed")
end

function StudentCareerSystem.StageYear(state)
    local career = StudentCareerSystem.Ensure(state)
    if not career then return nil end
    return math.min(3, math.floor(career.monthsInStage / 12) + 1)
end

function StudentCareerSystem.StageProgressText(state)
    local career = StudentCareerSystem.Ensure(state)
    if not career then return nil end
    return string.format("%s · 第 %d / 3 年",
        Data.StageLabels[career.stage], StudentCareerSystem.StageYear(state))
end

local function RecordEducationCompletion(state, stage, result)
    for _, item in ipairs(state.education.history) do
        if item.stage == stage then return false end
    end
    state.education.highestCompletedLevel = stage
    table.insert(state.education.history, {
        stage = stage,
        completedAtGameYear = state.time.year,
        completedAtGameMonth = state.time.month,
        result = result,
    })
    return true
end

function StudentCareerSystem.CompleteSettledMonth(state, ledger)
    StudentCareerSystem.Ensure(state)
    if not ledger or ledger.studentCareerProgressApplied then return false end
    local settlementKey = string.format(
        "%d-%02d", ledger.year or state.time.year, ledger.month or state.time.month
    )
    if state.careerProgressSettlementKeys[settlementKey] then
        ledger.studentCareerProgressApplied = true
        ledger.studentCareerProgressSettlementKey = settlementKey
        return false
    end
    state.careerProgressSettlementKeys[settlementKey] = true
    ledger.studentCareerProgressApplied = true
    ledger.studentCareerProgressSettlementKey = settlementKey
    if state.occupation == "student" and state.studentCareer then
        local career = state.studentCareer
        career.monthsInStage = math.min(36, career.monthsInStage + 1)
        if career.monthsInStage >= 36 and not career.transitionRequired then
            career.transitionRequired = true
            career.transitionEventId = Data.TransitionEvents[career.stage].id
        end
    elseif state.employmentStatus == "employed"
        and state.socialWork.enabled
        and not state.socialWork.occupationalDiseaseEventResolved then
        state.socialWork.monthsWorkedAfterStudent = state.socialWork.monthsWorkedAfterStudent + 1
        if state.socialWork.monthsWorkedAfterStudent >= 36 then
            state.socialWork.occupationalDiseaseEventRequired = true
        end
    end
    local unemployment = state.unemploymentState
    if CanTriggerJobLoss(state) and state.employmentStatus == "employed" then
        state.totalSocialWorkMonths = state.totalSocialWorkMonths + 1
        if not unemployment.hasTriggered and not unemployment.isResolved
            and state.totalSocialWorkMonths >= (unemployment.triggerMonth or math.huge) then
            unemployment.pendingForcedEvent = "job_loss"
        end
    end
    local category = state.identity and state.identity.category or state.occupation
    local relationship = state.lifeBackground and state.lifeBackground.relationship
    local caregiverFreelance = state.caregiverFreelanceState
    local eligibleForCaregiverFreelance = category == "family_caregiver"
        and (relationship == "single" or relationship == "divorced")
        and not caregiverFreelance.resolved and not caregiverFreelance.pending
    if eligibleForCaregiverFreelance then
        local now = state.time and (state.time.absoluteMonth or state.time.month) or 1
        if caregiverFreelance.rejectionCount > 0 then
            if caregiverFreelance.nextOfferMonth
                and now >= caregiverFreelance.nextOfferMonth then
                caregiverFreelance.pending = true
                caregiverFreelance.nextOfferMonth = nil
            end
        else
            caregiverFreelance.eligibleChecks = caregiverFreelance.eligibleChecks + 1
            local guaranteed = caregiverFreelance.eligibleChecks
                >= Data.CaregiverFreelancerTransitionPityChecks
            if guaranteed or math.random(100) <= Data.CaregiverFreelancerTransitionChance then
                caregiverFreelance.pending = true
            end
        end
        if caregiverFreelance.rejectionCount
            >= Data.FreelancerTransitionMaxRejections then
            caregiverFreelance.pending = false
            caregiverFreelance.resolved = true
            caregiverFreelance.nextOfferMonth = nil
        end
    end
    return true
end

function StudentCareerSystem.SettleEmploymentMonth(state, ledger)
    StudentCareerSystem.Ensure(state)
    if not ledger or ledger.employmentMonthApplied then return false end
    ledger.employmentMonthApplied = true
    if state.employmentStatus ~= "unemployed" then return false end
    local unemployment = state.unemploymentState
    local before = UnifiedState.Ensure(state)
    before = { health = before.health, energy = before.energy, stress = before.stress }
    UnifiedState.ApplyDelta(state, ledger, "unemployment_month", "liveState.stress", 1)
    UnifiedState.ApplyDelta(state, ledger, "unemployment_month", "liveState.energy", -1)
    UnifiedState.ApplyDelta(state, ledger, "unemployment_month", "liveState.health", 1)
    UnifiedState.RecordStateSnapshot(state, ledger, "unemployment_month", nil, before)
    unemployment.monthsUnemployed = math.min(12, unemployment.monthsUnemployed + 1)
    state.lastMonthlyIncome = 0
    ledger.unemploymentSummary = {
        month = unemployment.monthsUnemployed,
        income = 0,
        health = 1,
        energy = -1,
        stress = 1,
        comment = Data.UnemploymentComments[
            ((unemployment.monthsUnemployed - 1) % #Data.UnemploymentComments) + 1
        ],
    }
    if unemployment.monthsUnemployed >= 12 and not unemployment.isResolved then
        local now = state.time and (state.time.absoluteMonth or state.time.month) or 1
        if unemployment.freelancerTransitionRejectionCount == 0
            or (unemployment.freelancerTransitionNextOfferMonth
                and now >= unemployment.freelancerTransitionNextOfferMonth) then
            unemployment.pendingForcedEvent = "mysterious_livelihood"
            unemployment.freelancerTransitionNextOfferMonth = nil
        end
    end
    return true
end

function StudentCareerSystem.ApplyPendingPhase(state)
    local pending = StudentCareerSystem.PendingType(state)
    if pending then state.phase = pending end
    return pending
end

function StudentCareerSystem.PendingType(state)
    StudentCareerSystem.Ensure(state)
    if state.studentCareer and state.studentCareer.transitionRequired then
        return state.studentCareer.workforceSelectionPending
            and "STUDENT_OCCUPATION_SELECT" or "STUDENT_TRANSITION"
    end
    if state.socialWork.occupationalDiseaseEventRequired
        and not state.socialWork.occupationalDiseaseEventResolved then
        return "OCCUPATIONAL_DISEASE_EVENT"
    end
    if state.caregiverFreelanceState and state.caregiverFreelanceState.pending then
        return "UNEMPLOYMENT_TO_FREELANCER_EVENT"
    end
    local unemployment = state.unemploymentState
    if unemployment.pendingForcedEvent == "job_loss" then return "SOCIAL_JOB_LOSS_EVENT" end
    if unemployment.pendingForcedEvent == "mysterious_livelihood" then
        return "UNEMPLOYMENT_TO_FREELANCER_EVENT"
    end
    return nil
end

function StudentCareerSystem.TransitionEvent(state)
    local career = StudentCareerSystem.Ensure(state)
    return career and career.transitionRequired and Data.TransitionEvents[career.stage] or nil
end

function StudentCareerSystem.ContinueStudy(state)
    local career = StudentCareerSystem.Ensure(state)
    local event = career and Data.TransitionEvents[career.stage]
    if not career or not career.transitionRequired or not event or not event.continueStage then return nil end
    local previousStage = career.stage
    RecordEducationCompletion(state, previousStage, "continued_study")
    state.studentCareer = StudentCareerSystem.CreateStage(event.continueStage)
    UpdateStudentIdentity(state)
    table.insert(state.careerHistory, {
        fromOccupation = "student",
        fromStudentStage = previousStage,
        toOccupation = "student",
        toStudentStage = event.continueStage,
        transitionType = "continued_study",
        gameYear = state.time.year,
        gameMonth = state.time.month,
    })
    return {
        previousStage = previousStage,
        nextStage = event.continueStage,
        text = {
            "身份变更：" .. Data.StageLabels[previousStage] .. " → " .. Data.StageLabels[event.continueStage],
            "新的学生阶段事件已解锁。学生月收入仍为 20。",
            "学历会变化，未来收入不一定会。",
        },
    }
end

function StudentCareerSystem.BeginWorkforceSelection(state)
    local career = StudentCareerSystem.Ensure(state)
    if not career or not career.transitionRequired then return false end
    career.workforceSelectionPending = true
    return true
end

function StudentCareerSystem.AvailableOccupations()
    local result = {}
    for _, occupation in ipairs(RegistrationData.Identities) do
        if occupation.value ~= "student" then table.insert(result, occupation) end
    end
    return result
end

function StudentCareerSystem.TransitionToOccupation(state, occupationId, specializationId)
    local career = StudentCareerSystem.Ensure(state)
    if not career or not career.transitionRequired or not career.workforceSelectionPending then return nil end
    local selected = nil
    for _, occupation in ipairs(StudentCareerSystem.AvailableOccupations()) do
        if occupation.value == occupationId then selected = occupation break end
    end
    if not selected then return nil end
    local specialization = nil
    for _, option in ipairs(selected.specializations or {}) do
        if option.value == specializationId then specialization = option break end
    end
    if #(selected.specializations or {}) > 0 and not specialization then return nil end
    local previousStage = career.stage
    RecordEducationCompletion(state, previousStage, "entered_workforce")
    state.identity = state.identity or {}
    state.identity.category = selected.value
    state.identity.subtype = specialization and specialization.value or nil
    state.identity.specializationName = specialization and specialization.label or nil
    state.identity.displayName = specialization
        and (selected.label .. " / " .. specialization.label) or selected.label
    state.occupation = selected.value
    CareerLevelSystem.Reset(state)
    state.studentCareer = nil
    state.enteredWorkforceFromStudent = true
    state.incomeMode = "post_student_random"
    state.socialWork = {
        enabled = true,
        monthsWorkedAfterStudent = 0,
        firstOccupationAfterStudent = selected.value,
        occupationalDiseaseEventRequired = false,
        occupationalDiseaseEventResolved = false,
    }
    StudentCareerSystem.InitializeSocialCareer(state)
    state.occupationRemarks = CopyList(OccupationalConditionData.Get(selected.value).remarks)
    state.occupationRemarksVersion = 1
    table.insert(state.careerHistory, {
        fromOccupation = "student",
        fromStudentStage = previousStage,
        toOccupation = selected.value,
        transitionType = "entered_workforce",
        gameYear = state.time.year,
        gameMonth = state.time.month,
    })
    return {
        previousStage = previousStage,
        occupation = selected.value,
        displayName = state.identity.displayName,
        text = {
            "身份变更：" .. Data.StageLabels[previousStage] .. " → " .. state.identity.displayName,
            "学生身份结束。从下个月开始，每月活钱将在 50～150 之间重新结算。",
            "原有职业基础病继续保留。新的职业病将在工作满三年后结算。",
        },
    }
end

local function StartUnemployment(state, transitionType)
    StudentCareerSystem.Ensure(state)
    local unemployment = state.unemploymentState
    if not CanTriggerJobLoss(state) or unemployment.isUnemployed
        or state.employmentStatus == "unemployed" then return nil end
    unemployment.previousOccupation = state.occupation
    unemployment.hasTriggered = true
    unemployment.isResolved = false
    unemployment.isUnemployed = true
    unemployment.monthsUnemployed = 0
    unemployment.pendingForcedEvent = nil
    state.employmentStatus = "unemployed"
    state.incomeMode = "unemployed"
    state.identity = state.identity or {}
    state.identity.category = "unemployed"
    state.identity.subtype = nil
    state.identity.specializationName = nil
    state.identity.displayName = "失业中"
    state.lastMonthlyIncome = 0
    state.occupationRemarks = { "白天突然很长", "消息通知仍然紧张" }
    table.insert(state.careerHistory, {
        type = "job_loss",
        occupation = state.occupation,
        transitionType = transitionType or "social_job_loss",
        gameYear = state.time.year,
        gameMonth = state.time.month,
    })
    return {
        previousOccupation = state.occupation,
        text = {
            Data.JobLossReasons[state.occupation] or "岗位仍在运行，只是不再需要本人参与。",
            UNEMPLOYMENT_IMPACT_TEXT,
        },
    }
end

function StudentCareerSystem.CanResign(state)
    if not state then return false end
    StudentCareerSystem.Ensure(state)
    if IsCaregiverFreelancer(state) then
        return state.employmentStatus == "employed"
    end
    local unemployment = state.unemploymentState
    return CanTriggerJobLoss(state)
        and state.employmentStatus == "employed"
        and not unemployment.isUnemployed
        and unemployment.pendingForcedEvent == nil
end

function StudentCareerSystem.Resign(state)
    if not StudentCareerSystem.CanResign(state) then return nil end
    if IsCaregiverFreelancer(state) then
        state.dualCareer = nil
        state.occupation = "family_caregiver"
        state.identity = state.identity or {}
        state.identity.category = "family_caregiver"
        state.identity.subtype = nil
        state.identity.specializationName = nil
        state.identity.displayName = "全职照护者"
        state.employmentStatus = "employed"
        state.incomeMode = "family_caregiver_fixed"
        state.fixedMonthlyIncome = nil
        state.lastMonthlyIncome = 0
        state.occupationRemarks = CopyList(
            OccupationalConditionData.Get("family_caregiver").remarks
        )
        state.occupationRemarksVersion = 1
        CareerLevelSystem.Reset(state)
        table.insert(state.careerHistory, {
            type = "voluntary_resignation",
            fromOccupation = "caregiver_freelancer",
            toOccupation = "family_caregiver",
            transitionType = "leave_caregiver_freelance",
            gameYear = state.time.year,
            gameMonth = state.time.month,
        })
        return {
            caregiverFreelancer = true,
            text = {
                "你辞掉了自由职业，只保留全职照护者身份。",
                "每月仍有 60 活钱家用，本月现场恢复为照护区。",
            },
        }
    end
    local result = StartUnemployment(state, "voluntary_resignation")
    if not result then return nil end
    result.text = {
        "辞呈已经递交。你主动结束了当前工作。",
        UNEMPLOYMENT_IMPACT_TEXT,
    }
    return result
end

function StudentCareerSystem.EnterUnemployment(state)
    StudentCareerSystem.Ensure(state)
    local unemployment = state.unemploymentState
    if unemployment.hasTriggered or unemployment.isResolved
        or unemployment.pendingForcedEvent ~= "job_loss" then return nil end
    return StartUnemployment(state, "social_job_loss")
end

function StudentCareerSystem.ForceEnterUnemployment(state, transitionType)
    return StartUnemployment(state, transitionType or "career_major_job_loss")
end

function StudentCareerSystem.BecomeFreelancerAfterUnemployment(state)
    StudentCareerSystem.Ensure(state)
    local unemployment = state.unemploymentState
    local caregiverFreelance = state.caregiverFreelanceState
    local category = state.identity and state.identity.category or state.occupation
    local relationship = state.lifeBackground and state.lifeBackground.relationship
    local fromCaregiver = category == "family_caregiver"
        and (relationship == "single" or relationship == "divorced")
        and caregiverFreelance and caregiverFreelance.pending
    if fromCaregiver then
        state.dualCareer = {
            id = "caregiver_freelancer",
            caregiverFreelancer = true,
            finalCareer = true,
            householdAllowance = 60,
            freelanceBaseIncome = 20,
        }
        state.occupation = "freelancer"
        state.identity = state.identity or {}
        state.identity.category = "freelancer"
        state.identity.subtype = nil
        state.identity.specializationName = nil
        state.identity.displayName = "全职照护者 · 自由职业者"
        CareerLevelSystem.Reset(state)
        state.employmentStatus = "employed"
        state.incomeMode = "caregiver_freelancer"
        state.fixedMonthlyIncome = nil
        caregiverFreelance.pending = false
        caregiverFreelance.resolved = true
        caregiverFreelance.nextOfferMonth = nil
        caregiverFreelance.resolvedMonth = state.time and state.time.absoluteMonth or nil
        state.occupationRemarks = CopyList(OccupationalConditionData.Get("freelancer").remarks)
        state.occupationRemarksVersion = 1
        state.socialWork.enabled = false
        state.socialWork.occupationalDiseaseEventRequired = false
        state.socialWork.occupationalDiseaseEventResolved = true
        table.insert(state.careerHistory, {
            fromOccupation = "family_caregiver",
            toOccupation = "freelancer",
            displayOccupation = "caregiver_freelancer",
            transitionType = "caregiver_freelancer",
            gameYear = state.time.year,
            gameMonth = state.time.month,
        })
        return {
            previousOccupation = "family_caregiver",
            caregiverFreelancer = true,
            text = {
                "身份变更：全职照护者 → 全职照护者 · 自由职业者",
                "每月保留 60 活钱家用，自由职业收入从 20 活钱起步。",
                "本月现场与职业规划改为自由职业路线。",
            },
        }
    end
    if unemployment.isResolved or not unemployment.isUnemployed
        or unemployment.monthsUnemployed < 12
        or unemployment.pendingForcedEvent ~= "mysterious_livelihood" then return nil end
    local previousOccupation = unemployment.previousOccupation or state.occupation
    state.occupation = "freelancer"
    state.identity = state.identity or {}
    state.identity.category = "freelancer"
    state.identity.subtype = nil
    state.identity.specializationName = nil
    state.identity.displayName = "自由职业者"
    CareerLevelSystem.Reset(state)
    state.employmentStatus = "employed"
    state.incomeMode = "post_unemployment_fixed"
    state.fixedMonthlyIncome = 50
    state.lastMonthlyIncome = 0
    unemployment.isUnemployed = false
    unemployment.isResolved = true
    unemployment.pendingForcedEvent = nil
    unemployment.freelancerTransitionNextOfferMonth = nil
    state.occupationRemarks = CopyList(OccupationalConditionData.Get("freelancer").remarks)
    state.occupationRemarksVersion = 1
    state.socialWork.enabled = false
    state.socialWork.occupationalDiseaseEventRequired = false
    state.socialWork.occupationalDiseaseEventResolved = true
    table.insert(state.careerHistory, {
        fromOccupation = previousOccupation,
        toOccupation = "freelancer",
        transitionType = "post_unemployment_freelancer",
        gameYear = state.time.year,
        gameMonth = state.time.month,
    })
    return {
        previousOccupation = previousOccupation,
        text = {
            previousOccupation == "freelancer"
                and "身份变更：自由职业者 → 更自由的自由职业者"
                or "身份变更：自由职业者",
            "从下个月开始，每月固定获得 50 活钱。",
            "工作内容无法归类，稳定程度暂时还能活。",
        },
    }
end

function StudentCareerSystem.RejectFreelancerTransition(state)
    StudentCareerSystem.Ensure(state)
    local caregiverFreelance = state.caregiverFreelanceState
    if caregiverFreelance and caregiverFreelance.pending then
        local now = state.time and (state.time.absoluteMonth or state.time.month) or 1
        caregiverFreelance.rejectionCount = math.min(
            Data.FreelancerTransitionMaxRejections,
            (caregiverFreelance.rejectionCount or 0) + 1
        )
        caregiverFreelance.pending = false
        caregiverFreelance.resolved = caregiverFreelance.rejectionCount
            >= Data.FreelancerTransitionMaxRejections
        caregiverFreelance.rejected = true
        caregiverFreelance.resolvedMonth = caregiverFreelance.resolved and now or nil
        caregiverFreelance.nextOfferMonth = not caregiverFreelance.resolved
            and (now + Data.FreelancerTransitionReofferMonths) or nil
        return {
            title = "《群消息重新沉了下去》",
            text = {
                "职业状态不变：全职照护者",
                "照护已经占满日程，你没有再给生活增加客户和截止日期。",
            },
        }
    end
    local unemployment = state.unemploymentState
    if unemployment and unemployment.isUnemployed
        and unemployment.pendingForcedEvent == "mysterious_livelihood" then
        local now = state.time and (state.time.absoluteMonth or state.time.month) or 1
        unemployment.freelancerTransitionRejectionCount = math.min(
            Data.FreelancerTransitionMaxRejections,
            (unemployment.freelancerTransitionRejectionCount or 0) + 1
        )
        unemployment.pendingForcedEvent = nil
        unemployment.isResolved = unemployment.freelancerTransitionRejectionCount
            >= Data.FreelancerTransitionMaxRejections
        unemployment.freelancerTransitionRejected = true
        unemployment.freelancerTransitionNextOfferMonth = not unemployment.isResolved
            and (now + Data.FreelancerTransitionReofferMonths) or nil
        return {
            title = "《群聊继续保持免打扰》",
            text = {
                "就业状态不变：继续失业",
                "你没有接下那些无法归类的零活，账户余额继续坚持诚实。",
            },
        }
    end
    return nil
end

function StudentCareerSystem.ResolveOccupationalDisease(state)
    StudentCareerSystem.Ensure(state)
    local work = state.socialWork
    if not work.occupationalDiseaseEventRequired or work.occupationalDiseaseEventResolved then return nil end
    local occupation = state.occupation
    local reason = Data.AcquireReasons[occupation] or "工作完成了三年，身体决定留下签收记录。"
    local result = OccupationalConditionSystem.Grant(state, occupation, reason)
    work.occupationalDiseaseEventRequired = false
    work.occupationalDiseaseEventResolved = true
    table.insert(state.careerHistory, {
        type = "occupational_condition_acquired",
        occupation = occupation,
        conditionId = result.condition.id,
        conditionName = result.condition.name,
        resultType = result.type,
        gameYear = state.time.year,
        gameMonth = state.time.month,
    })
    result.reason = reason
    return result
end

return StudentCareerSystem
