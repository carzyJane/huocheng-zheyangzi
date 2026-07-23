local GameState = require("core.GameState")
local MonthEngine = require("simulation.MonthEngine")
local StudentCareerSystem = require("simulation.StudentCareerSystem")
local StudentCareerData = require("data.StudentCareerData")

local DebugTestSystem = {}

local MAX_TARGET_MONTH = 240
local MAX_SIMULATION_STEPS = 144

local function Clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

local function Number(value, fallback)
    local parsed = tonumber(value)
    return parsed and math.floor(parsed) or fallback
end

local function SetTime(state, absoluteMonth)
    absoluteMonth = Clamp(Number(absoluteMonth, 1), 1, MAX_TARGET_MONTH)
    state.time.absoluteMonth = absoluteMonth
    state.time.year = math.floor((absoluteMonth - 1) / 12) + 1
    state.time.month = ((absoluteMonth - 1) % 12) + 1
    return absoluteMonth
end

local function ApplySeed(seed)
    seed = Number(seed, 12345)
    math.randomseed(seed)
    return seed
end

function DebugTestSystem.ApplyLiveValues(state, health, energy, stress)
    state.liveState = state.liveState or {}
    state.liveState.health = Clamp(Number(health, state.liveState.health or 72), 0, 100)
    state.liveState.energy = Clamp(Number(energy, state.liveState.energy or 65), 0, 100)
    state.liveState.stress = Clamp(Number(stress, state.liveState.stress or 35), 0, 100)
end

function DebugTestSystem.RerollCurrentMonth(state, seed)
    if StudentCareerSystem.PendingType(state) then
        return { ok = false, message = "当前存在未处理的强制事件，不能重抽普通月份。" }
    end
    ApplySeed(seed)
    state.currentLedger = nil
    state.currentYearReport = nil
    state.monthTrainingDecision = nil
    state.phase = "MONTH_ACTIVE"
    if not MonthEngine.PrepareMonth(state, {
        skipNpcAdvance = true,
        skipMonthStart = true,
        debugPreview = true,
    }) then
        return { ok = false, message = "本月测试事件生成失败。" }
    end
    state.currentPage = "MONTH"
    local event = state.currentLedger and state.currentLedger.responseEvent
    return {
        ok = true,
        message = event and ("已生成事件：" .. event.title) or "该随机种子下，本月没有重大处理事件。",
    }
end

function DebugTestSystem.QuickJump(state, targetMonth, seed, health, energy, stress)
    if StudentCareerSystem.PendingType(state) then
        return { ok = false, message = "请先处理当前强制事件，再使用快速跳月。" }
    end
    local target = SetTime(state, targetMonth)
    DebugTestSystem.ApplyLiveValues(state, health, energy, stress)
    local result = DebugTestSystem.RerollCurrentMonth(state, seed)
    if result.ok then
        result.message = string.format("已跳到生存第 %d 个月（第 %d 年 %02d 月）。%s",
            target, state.time.year, state.time.month, result.message)
    end
    return result
end

local function FirstChoiceId(state)
    local event = state.currentLedger and state.currentLedger.responseEvent
    local choice = event and event.choices and event.choices[1]
    return choice and choice.id or nil
end

local function EnsureNextAnnualPlan(state)
    if state.time.month ~= 1 or GameState.GetCurrentAnnualPlan(state) then return end
    local previous = state.annualPlans and state.annualPlans[#state.annualPlans]
    GameState.RegisterAnnualPlan(
        state,
        previous and previous.commitment or "KEEP_REGULAR",
        previous and previous.hiddenWeeklyTargetRange or { 2, 2 }
    )
end

function DebugTestSystem.SimulateToMonth(state, targetMonth, seed)
    local target = Clamp(Number(targetMonth, state.time.absoluteMonth), 1, MAX_TARGET_MONTH)
    local current = state.time.absoluteMonth or 1
    if target <= current then
        return { ok = false, message = "完整模拟只能前进。需要回退时请使用“快速跳月”。" }
    end
    if target - current > MAX_SIMULATION_STEPS then
        return { ok = false, message = "单次最多自动推进 144 个月，避免页面长时间失去反应。" }
    end
    ApplySeed(seed)
    local steps = 0
    while (state.time.absoluteMonth or 1) < target do
        local pending = StudentCareerSystem.PendingType(state)
        if pending then
            StudentCareerSystem.ApplyPendingPhase(state)
            return {
                ok = false,
                message = string.format("模拟停在第 %d 个月：出现必须手动处理的职业事件。",
                    state.time.absoluteMonth),
            }
        end
        if not state.currentLedger then
            if not MonthEngine.PrepareMonth(state) then
                return { ok = false, message = "月份生成被强制事件阻止。" }
            end
        end
        if state.phase == "MONTH_ACTIVE" then
            if not MonthEngine.ResolveMonth(state, FirstChoiceId(state)) then
                return { ok = false, message = "自动处理当前月份失败。" }
            end
        end
        if state.phase == "GAME_OVER" then
            return { ok = false, message = "模拟过程中人物已经进入人生结算。" }
        end
        if StudentCareerSystem.PendingType(state) then
            StudentCareerSystem.ApplyPendingPhase(state)
            return {
                ok = false,
                message = string.format("模拟停在第 %d 个月：强制事件已经出现。",
                    state.time.absoluteMonth),
            }
        end
        GameState.AdvanceMonth(state)
        state.currentYearReport = nil
        EnsureNextAnnualPlan(state)
        if not MonthEngine.PrepareMonth(state) then
            return { ok = false, message = "进入下一个月时被强制事件阻止。" }
        end
        steps = steps + 1
    end
    return {
        ok = true,
        message = string.format("已完整模拟 %d 个月，当前为生存第 %d 个月。",
            steps, state.time.absoluteMonth),
    }
end

local function ForceStudentTransition(state, stage)
    state.studentCareer = StudentCareerSystem.CreateStage(stage)
    state.studentCareer.monthsInStage = 36
    state.studentCareer.transitionRequired = true
    state.studentCareer.transitionEventId = StudentCareerData.TransitionEvents[stage].id
    state.occupation = "student"
    state.enteredWorkforceFromStudent = false
    state.incomeMode = "student_fixed"
    state.socialWork = {
        enabled = false,
        monthsWorkedAfterStudent = 0,
        firstOccupationAfterStudent = nil,
        occupationalDiseaseEventRequired = false,
        occupationalDiseaseEventResolved = false,
    }
    state.identity = state.identity or {}
    state.identity.category = "student"
    StudentCareerSystem.Ensure(state)
    state.phase = "STUDENT_TRANSITION"
    state.currentPage = "MONTH"
end

function DebugTestSystem.ForceEvent(state, eventType, seed, bodyEventIndex)
    ApplySeed(seed)
    if eventType == "reroll" then
        return DebugTestSystem.RerollCurrentMonth(state, seed)
    elseif eventType == "body_event" then
        local reroll = DebugTestSystem.RerollCurrentMonth(state, seed)
        if not reroll.ok then return reroll end
        local ledger = state.currentLedger
        ledger.bodyEventChecked = false
        local event = MonthEngine.SelectBodyEventForTest(
            state, ledger, 1, Number(bodyEventIndex, 1)
        )
        if not event then return { ok = false, message = "当前条件下没有可用的身体事件。" } end
        ledger.responseEvent = event
        return { ok = true, message = "已强制身体事件：" .. event.title }
    elseif eventType == "health_zero" then
        state.liveState.health = 0
        return DebugTestSystem.RerollCurrentMonth(state, seed)
    elseif eventType == "high_school" or eventType == "undergraduate"
        or eventType == "graduate" or eventType == "phd" then
        ForceStudentTransition(state, eventType)
        return { ok = true, message = "已强制生成：" .. StudentCareerData.TransitionEvents[eventType].title }
    elseif eventType == "occupational_disease" then
        if state.occupation == "student" then
            state.occupation = "office_worker"
            state.identity = state.identity or {}
            state.identity.category = "office_worker"
            state.identity.subtype = "technical_role"
            state.identity.displayName = "办公室职员 / 技术岗位"
            state.studentCareer = nil
            state.enteredWorkforceFromStudent = true
            state.incomeMode = "post_student_random"
        end
        StudentCareerSystem.Ensure(state)
        state.socialWork.enabled = true
        state.socialWork.monthsWorkedAfterStudent = 36
        state.socialWork.occupationalDiseaseEventRequired = true
        state.socialWork.occupationalDiseaseEventResolved = false
        state.phase = "OCCUPATIONAL_DISEASE_EVENT"
        state.currentPage = "MONTH"
        return { ok = true, message = "已强制生成工作三年职业病事件。" }
    end
    return { ok = false, message = "没有找到对应的测试事件。" }
end

return DebugTestSystem
