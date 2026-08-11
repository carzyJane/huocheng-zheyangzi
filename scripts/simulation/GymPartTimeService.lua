local GymPartTimeData = require("data.GymPartTimeData")
local EconomySystem = require("simulation.EconomySystem")
local NpcRelationshipService = require("simulation.NpcRelationshipService")

local GymPartTimeService = {}

local function CurrentMonthKey(state)
    local time = state.time or {}
    return string.format("%d-%02d", time.year or 1, time.month or 1)
end

local function Copy(value)
    if type(value) ~= "table" then return value end
    local copied = {}
    for key, item in pairs(value) do copied[key] = Copy(item) end
    return copied
end

local function FindTask(shift, taskId)
    for _, task in ipairs(shift and shift.tasks or {}) do
        if task.id == taskId then return task end
    end
    return nil
end

local function EligibleNpcEvents(state)
    local result = {}
    for _, event in ipairs(GymPartTimeData.NpcEvents) do
        local relation = NpcRelationshipService.GetState(state, event.npcId)
        if relation and relation.introCompleted == true and relation.isActive ~= false
            and not relation.permanentlyGone and not relation.temporarilyUnavailable then
            table.insert(result, event)
        end
    end
    return result
end

local function SelectNpcEvent(state, roll)
    if (roll or math.random(1, 100)) > GymPartTimeData.NpcEncounterChance then return nil end
    local candidates = EligibleNpcEvents(state)
    if #candidates == 0 then return nil end
    local selected = Copy(candidates[math.random(1, #candidates)])
    local relation = NpcRelationshipService.GetState(state, selected.npcId)
    local trust = relation and relation.trust or 0
    if selected.highRelationLine and trust >= 35 then
        table.insert(selected.lines, selected.highRelationLine)
    end
    return selected
end

function GymPartTimeService.Ensure(state)
    state.gymPartTimeState = state.gymPartTimeState or {}
    local partTime = state.gymPartTimeState
    local monthKey = CurrentMonthKey(state)
    if partTime.monthKey ~= monthKey then
        partTime.monthKey = monthKey
        partTime.usedThisMonth = 0
        partTime.currentShift = nil
    end
    partTime.usedThisMonth = math.max(0, math.min(
        GymPartTimeData.MaxPerMonth, partTime.usedThisMonth or 0
    ))
    partTime.shiftSequence = math.max(0, partTime.shiftSequence or 0)
    partTime.history = partTime.history or {}
    partTime.unlocked = partTime.unlocked ~= false
    partTime.firstPromptShown = partTime.firstPromptShown == true
    return partTime
end

function GymPartTimeService.Status(state)
    local partTime = GymPartTimeService.Ensure(state)
    return {
        used = partTime.usedThisMonth,
        remaining = math.max(0, GymPartTimeData.MaxPerMonth - partTime.usedThisMonth),
        maximum = GymPartTimeData.MaxPerMonth,
        currentShift = partTime.currentShift,
        canStart = partTime.usedThisMonth < GymPartTimeData.MaxPerMonth,
    }
end

local function BuildTasks()
    local ids = Copy(GymPartTimeData.TaskOrder)
    for index = #ids, 2, -1 do
        local other = math.random(1, index)
        ids[index], ids[other] = ids[other], ids[index]
    end
    local tasks = {}
    for _, taskId in ipairs(ids) do
        local definition = GymPartTimeData.Tasks[taskId]
        local prompt = Copy(definition.prompts[math.random(1, #definition.prompts)])
        table.insert(tasks, {
            id = definition.id,
            type = definition.type,
            title = definition.title,
            intro = definition.intro,
            prompt = prompt,
            completed = false,
            mistakes = 0,
        })
    end
    return tasks
end

function GymPartTimeService.StartShift(state, options)
    options = options or {}
    local partTime = GymPartTimeService.Ensure(state)
    if partTime.currentShift then return partTime.currentShift, nil end
    if partTime.usedThisMonth >= GymPartTimeData.MaxPerMonth then
        return nil, "本月已经没有可接的临时班了。"
    end
    partTime.shiftSequence = partTime.shiftSequence + 1
    local shift = {
        id = string.format("%s-%03d", partTime.monthKey, partTime.shiftSequence),
        monthKey = partTime.monthKey,
        tasks = BuildTasks(),
        completedTasks = 0,
        mistakes = 0,
        baseReward = math.random(
            GymPartTimeData.BaseReward[1], GymPartTimeData.BaseReward[2]
        ),
        performanceBonus = 0,
        npcBonus = 0,
        npcEncounter = SelectNpcEvent(state, options.npcRoll),
        completed = false,
        settled = false,
    }
    if shift.npcEncounter then shift.npcBonus = shift.npcEncounter.bonus or 0 end
    partTime.currentShift = shift
    return shift, nil
end

function GymPartTimeService.SubmitTask(state, taskId, optionId)
    local partTime = GymPartTimeService.Ensure(state)
    local shift = partTime.currentShift
    if not shift or shift.settled then return nil, "当前没有需要处理的兼职任务。" end
    local task = FindTask(shift, taskId)
    if not task or task.completed then return shift, "这项任务已经处理过了。" end
    if optionId ~= task.prompt.correct then
        task.mistakes = task.mistakes + 1
        shift.mistakes = shift.mistakes + 1
        return shift, "位置不太对。没有扣钱，再试一次。"
    end
    task.completed = true
    shift.completedTasks = shift.completedTasks + 1
    if shift.completedTasks >= #shift.tasks then
        shift.completed = true
        shift.performanceBonus = math.max(
            0, GymPartTimeData.MaxPerformanceBonus - shift.mistakes
        )
        shift.pendingReward = shift.baseReward + shift.performanceBonus + shift.npcBonus
    end
    return shift, nil
end

function GymPartTimeService.CancelShift(state)
    local partTime = GymPartTimeService.Ensure(state)
    local shift = partTime.currentShift
    if not shift then return true end
    if shift.settled then
        partTime.currentShift = nil
        return true
    end
    partTime.currentShift = nil
    return true
end

function GymPartTimeService.SettleShift(state, ledger)
    local partTime = GymPartTimeService.Ensure(state)
    local shift = partTime.currentShift
    if not shift then return nil, "当前没有可以结算的兼职。" end
    if shift.settled then return shift, nil end
    if not shift.completed or shift.completedTasks < #shift.tasks then
        return nil, "先完成本班的三项馆务任务。"
    end
    if partTime.usedThisMonth >= GymPartTimeData.MaxPerMonth then
        return nil, "本月兼职次数已经用完。"
    end
    shift.totalReward = math.max(0, shift.pendingReward or 0)
    EconomySystem.Earn(state, ledger, shift.totalReward, "gym_part_time:" .. shift.id)
    shift.settled = true
    shift.settledMonthKey = partTime.monthKey
    partTime.usedThisMonth = partTime.usedThisMonth + 1
    if shift.npcEncounter and (shift.npcEncounter.trustDelta or 0) ~= 0 then
        NpcRelationshipService.ChangeTrust(
            state, shift.npcEncounter.npcId, shift.npcEncounter.trustDelta
        )
        NpcRelationshipService.RecordInteraction(state, shift.npcEncounter.npcId, { count = 1 })
    end
    table.insert(partTime.history, Copy({
        id = shift.id,
        monthKey = shift.monthKey,
        totalReward = shift.totalReward,
        mistakes = shift.mistakes,
        npcEventId = shift.npcEncounter and shift.npcEncounter.id or nil,
        settled = true,
    }))
    return shift, nil
end

function GymPartTimeService.LeaveSettlement(state)
    local partTime = GymPartTimeService.Ensure(state)
    if partTime.currentShift and partTime.currentShift.settled then
        partTime.currentShift = nil
        return true
    end
    return false
end

return GymPartTimeService
