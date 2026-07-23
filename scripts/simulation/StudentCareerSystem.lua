local Data = require("data.StudentCareerData")
local RegistrationData = require("data.RegistrationData")
local OccupationalConditionData = require("data.OccupationalConditionData")
local OccupationalConditionSystem = require("simulation.OccupationalConditionSystem")

local StudentCareerSystem = {}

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
    if state.enteredWorkforceFromStudent then state.incomeMode = "post_student_random" end
    return state.studentCareer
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
    elseif state.socialWork.enabled and not state.socialWork.occupationalDiseaseEventResolved then
        state.socialWork.monthsWorkedAfterStudent = state.socialWork.monthsWorkedAfterStudent + 1
        if state.socialWork.monthsWorkedAfterStudent >= 36 then
            state.socialWork.occupationalDiseaseEventRequired = true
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
            "学生身份结束。从下一个完整月份开始，每月活钱将在 50～150 之间重新结算。",
            "原有职业基础病继续保留。新的职业病将在工作满三年后结算。",
        },
    }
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
