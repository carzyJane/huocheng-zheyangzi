local TrainingProjectData = require("data.TrainingProjectData")

local TrainingProjectService = {}

local function Clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

local function CurrentMonth(state)
    return state.time and (state.time.absoluteMonth or state.time.month) or 1
end

local function CurrentYear(state)
    return state.time and state.time.year or 1
end

local function Copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = Copy(item) end
    return result
end

local function PhaseValue(values, phase)
    return values and (values[phase] or values[tostring(phase)]) or nil
end

local function SetPhaseValue(values, phase, value)
    values[phase] = value
    values[tostring(phase)] = nil
end

local function CompletedProject(projects, projectId)
    if projects.completedIds and projects.completedIds[projectId] then return true end
    for _, record in ipairs(projects.history or {}) do
        if record.id == projectId then return true end
    end
    return false
end

local function FindRecord(active, phase)
    for _, record in ipairs(active.records or {}) do
        if record.phase == phase then return record end
    end
    return nil
end

local function TargetForLedger(ledger)
    local preview = ledger and ledger.trainingPreview or {}
    local expected = ((preview.minimum or 0) + (preview.maximum or 0)) * 0.5
    return Clamp(math.floor(expected / 4 + 0.5), 1, 3)
end

local function StatusLabel(status)
    if status == "MET" then return "做到了" end
    if status == "BLOCKED" then return "被身体或强制事件中断" end
    return "没有做到"
end

local function AppendResult(ledger, text)
    local result = ledger.selectedResultText
    if type(result) ~= "table" then
        result = result and { tostring(result) } or {}
        ledger.selectedResultText = result
    end
    table.insert(result, text)
end

local function FirstRoute(active)
    local route = PhaseValue(active.routesByPhase, 1)
    if route then return route end
    local actionId = PhaseValue(active.actionsByPhase, 1)
    if actionId == "restart_1_full" then return "FULL" end
    return "SMALL"
end

local function PhaseTwoVariant(active)
    local first = FindRecord(active, 1)
    local met = first and first.status == "MET"
    return FirstRoute(active) .. (met and "_MET" or "_MISSED")
end

local function MetCount(active)
    local count = 0
    for _, record in ipairs(active.records or {}) do
        if record.status == "MET" then count = count + 1 end
    end
    return count
end

local function PhaseThreeVariant(active)
    if MetCount(active) >= 2 and (active.momentum or 0) >= 5 then return "READY" end
    return "RECOVERING"
end

local function PreviousCauseBody(active, phase)
    local previous = FindRecord(active, phase - 1)
    if not previous then return "上一段记录缺失；这次从当前状态继续。" end
    local outcome = string.format(
        "上个月你选择了「%s」。月底有效训练 %d/%d 次：%s。",
        previous.actionText or "继续训练",
        previous.effectiveSessions or 0,
        previous.targetEffectiveSessions or 1,
        StatusLabel(previous.status)
    )
    if phase == 3 then
        return outcome .. string.format(
            "前两段共完成 %d 段，累计有效训练 %d 次。\n\n现在只决定以后怎样继续。",
            MetCount(active),
            active.totalEffectiveSessions or 0
        )
    end
    return outcome .. "\n\n所以这次只处理这个结果。"
end

local function EventDefinition(project, active, phase)
    local phaseData = project.events[phase]
    if not phaseData then return nil end
    if phase == 1 then return phaseData end
    local variantId = phase == 2 and PhaseTwoVariant(active) or PhaseThreeVariant(active)
    return phaseData.variants and phaseData.variants[variantId] or nil
end

local function DetermineEnding(active)
    local finalIntent = active.finalIntent
    local metMonths = MetCount(active)
    local finalRecord = FindRecord(active, 3)
    if finalIntent == "PAUSE" then return "DEFERRED", metMonths end
    if finalIntent == "KEEP" and finalRecord and finalRecord.status == "MET"
        and metMonths >= 2 and (active.momentum or 0) >= 8 then
        return "SUSTAINED", metMonths
    end
    if (active.totalEffectiveSessions or 0) > 0 then return "ADAPTED", metMonths end
    return "DEFERRED", metMonths
end

function TrainingProjectService.Ensure(state)
    state.trainingProjects = state.trainingProjects or {}
    local projects = state.trainingProjects
    projects.version = TrainingProjectData.Version
    projects.history = projects.history or {}
    projects.completedIds = projects.completedIds or {}
    local active = projects.active
    if active then
        active.status = active.status or "ACTIVE"
        active.currentPhase = Clamp(tonumber(active.currentPhase) or 1, 1, 3)
        active.records = active.records or {}
        active.actionsByPhase = active.actionsByPhase or {}
        active.routesByPhase = active.routesByPhase or {}
        active.totalEffectiveSessions = math.max(0, tonumber(active.totalEffectiveSessions) or 0)
        active.momentum = math.max(0, tonumber(active.momentum) or 0)
    end
    return projects
end

function TrainingProjectService.BuildCandidate(state, ledger)
    if not ledger or ledger.settlement then return nil end
    local projects = TrainingProjectService.Ensure(state)
    local projectId = projects.active and projects.active.id
        or TrainingProjectData.DefaultProjectId
    local project = TrainingProjectData.Get(projectId)
    if not project or (not projects.active and CompletedProject(projects, projectId)) then return nil end
    local active = projects.active
    local phase = active and active.currentPhase or 1
    local definition = EventDefinition(project, active, phase)
    if not definition then return nil end
    local event = Copy(definition)
    if phase > 1 then event.body = PreviousCauseBody(active, phase) end
    event.description = event.body
    event.category = "training"
    event.source = "training"
    event.kind = "TRAINING_GOAL_EVENT"
    event.trainingProjectId = project.id
    event.trainingProjectPhase = phase
    event.isTrainingProjectEvent = true
    event.canDefer = true
    event.schedulerManagedPending = true
    -- Once the first event is chosen, keep the next two ordinary months on this
    -- same chain. Forced/body emergency events are selected before the scheduler.
    event.priority = active and 130 or 52
    if active then event.handlingPriority = "major" end
    return event
end

function TrainingProjectService.ResolveEvent(state, ledger, event, choice)
    if not event or event.isTrainingProjectEvent ~= true or not choice
        or not choice.trainingProjectChoice then return false end
    local projects = TrainingProjectService.Ensure(state)
    local project = TrainingProjectData.Get(event.trainingProjectId)
    if not project then return false end
    local active = projects.active
    local phase = event.trainingProjectPhase or 1
    if not active then
        if phase ~= 1 or CompletedProject(projects, project.id) then return false end
        active = {
            id = project.id,
            status = "ACTIVE",
            startedAtMonth = CurrentMonth(state),
            startedAtYear = CurrentYear(state),
            currentPhase = 1,
            records = {},
            actionsByPhase = {},
            routesByPhase = {},
            totalEffectiveSessions = 0,
            momentum = 0,
        }
        projects.active = active
    end
    if active.id ~= project.id or active.currentPhase ~= phase
        or PhaseValue(active.actionsByPhase, phase) ~= nil then return false end
    local projectChoice = choice.trainingProjectChoice
    SetPhaseValue(active.actionsByPhase, phase, choice.id)
    SetPhaseValue(active.routesByPhase, phase, projectChoice.route)
    if projectChoice.finalIntent then active.finalIntent = projectChoice.finalIntent end
    ledger.trainingProject = {
        id = active.id,
        title = project.title,
        phase = phase,
        phaseTitle = project.phaseTitles[phase],
        actionId = choice.id,
        actionText = choice.text,
        targetEffectiveSessions = projectChoice.targetEffectiveSessions
            or TargetForLedger(ledger),
        status = "PENDING",
        statusText = "等待本月训练结算。",
        startedAtMonth = active.startedAtMonth,
    }
    return true
end

function TrainingProjectService.SettleMonth(state, ledger)
    local projects = TrainingProjectService.Ensure(state)
    local active = projects.active
    local snapshot = ledger and ledger.trainingProject or nil
    if not active or not snapshot or snapshot.id ~= active.id then return nil end
    if snapshot.settled then return snapshot end
    local project = TrainingProjectData.Get(active.id)
    if not project then return nil end
    local phase = snapshot.phase or active.currentPhase
    local training = ledger.training or {}
    local effectiveSessions = math.max(0, training.effectiveSessions or 0)
    local actualVisits = math.max(0, training.actualVisits or training.gymVisits or 0)
    local target = math.max(1, snapshot.targetEffectiveSessions or 1)
    local blocked = training.blocked == true or ledger.trainingBlocked == true
    local status = blocked and "BLOCKED"
        or (effectiveSessions >= target and "MET" or "MISSED")
    local actionId = PhaseValue(active.actionsByPhase, phase)
    local route = PhaseValue(active.routesByPhase, phase)
    local selectedChoice = nil
    for _, choice in ipairs((ledger.responseEvent and ledger.responseEvent.choices) or {}) do
        if choice.id == actionId then selectedChoice = choice break end
    end
    local projectChoice = selectedChoice and selectedChoice.trainingProjectChoice or {}
    local momentumGained = (status == "MET" and 2 or (effectiveSessions > 0 and 1 or 0))
        + (projectChoice.progressBonus or 0)
    local record = {
        phase = phase,
        year = ledger.year or CurrentYear(state),
        month = ledger.month or (state.time and state.time.month) or 1,
        absoluteMonth = CurrentMonth(state),
        targetEffectiveSessions = target,
        effectiveSessions = effectiveSessions,
        actualVisits = actualVisits,
        actionId = actionId,
        actionText = snapshot.actionText,
        route = route,
        status = status,
        momentumGained = momentumGained,
    }
    table.insert(active.records, record)
    active.totalEffectiveSessions = active.totalEffectiveSessions + effectiveSessions
    active.momentum = active.momentum + momentumGained
    snapshot.effectiveSessions = effectiveSessions
    snapshot.actualVisits = actualVisits
    snapshot.status = status
    snapshot.momentumGained = momentumGained
    snapshot.statusText = string.format(
        "有效训练 %d/%d 次：%s。",
        effectiveSessions, target, StatusLabel(status)
    )
    snapshot.settled = true
    AppendResult(ledger, "月底结果：" .. snapshot.statusText)

    if phase < project.durationMonths then
        active.currentPhase = phase + 1
        return snapshot
    end

    local endingId, metMonths = DetermineEnding(active)
    local ending = project.endings[endingId]
    local completed = {
        id = active.id,
        title = project.title,
        startedAtMonth = active.startedAtMonth,
        startedAtYear = active.startedAtYear,
        completedAtMonth = CurrentMonth(state),
        completedAtYear = CurrentYear(state),
        status = "COMPLETED",
        endingId = endingId,
        endingTitle = ending.title,
        endingText = ending.text,
        totalEffectiveSessions = active.totalEffectiveSessions,
        momentum = active.momentum,
        metMonths = metMonths,
        records = Copy(active.records),
    }
    table.insert(projects.history, completed)
    projects.completedIds[active.id] = true
    projects.active = nil
    snapshot.completed = true
    snapshot.endingId = endingId
    snapshot.endingTitle = ending.title
    snapshot.endingText = ending.text
    snapshot.statusText = ending.text
    AppendResult(ledger, "小目标结局：「" .. ending.title .. "」——" .. ending.text)
    print("[TrainingProject] completed: " .. active.id .. " -> " .. endingId)
    return snapshot
end

function TrainingProjectService.GetAnnualSummary(state, year)
    local projects = TrainingProjectService.Ensure(state)
    local entries, lines = {}, {}
    for _, record in ipairs(projects.history or {}) do
        if record.completedAtYear == year then
            table.insert(entries, record)
            table.insert(lines, "《" .. (record.title or record.id) .. "》："
                .. (record.endingTitle or "已归档"))
        end
    end
    local active = projects.active
    if active and active.startedAtYear == year then
        local project = TrainingProjectData.Get(active.id)
        table.insert(entries, {
            id = active.id,
            title = project and project.title or active.id,
            status = "ACTIVE",
            phase = active.currentPhase,
        })
        table.insert(lines, string.format(
            "《%s》：等待第 %d/3 段事件",
            project and project.title or active.id,
            active.currentPhase
        ))
    end
    if #entries == 0 then return nil end
    return { count = #entries, entries = entries, text = table.concat(lines, "\n") }
end

return TrainingProjectService
