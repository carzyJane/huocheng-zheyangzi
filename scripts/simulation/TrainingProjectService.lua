local EffectExecutor = require("core.EffectExecutor")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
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

local function FindRecord(active, phase)
    for _, record in ipairs(active.records or {}) do
        if record.phase == phase then return record end
    end
    return nil
end

local function CompletedProject(projects, projectId)
    if projects.completedIds and projects.completedIds[projectId] then return true end
    for _, record in ipairs(projects.history or {}) do
        if record.id == projectId then return true end
    end
    return false
end

local function TargetForLedger(ledger)
    local preview = ledger and ledger.trainingPreview or {}
    local expected = ((preview.minimum or 0) + (preview.maximum or 0)) * 0.5
    return Clamp(math.floor(expected / 4 + 0.5), 1, 3)
end

local function HookAvailable(state, hook)
    return hook and hook.id and NpcRelationshipService.IsIntroduced(state, hook.id)
end

local function BuildActionEffects(state, action)
    local effects = Copy(action.effects or {})
    local hook = action.npcHook
    if not HookAvailable(state, hook) then return effects, nil end
    if hook.relation and hook.relation ~= 0 then
        table.insert(effects, { type = "ADD_RELATION", npcId = hook.id, value = hook.relation })
    end
    if hook.experienceId then
        table.insert(effects, {
            type = "ADD_SHARED_EXPERIENCE", npcId = hook.id,
            value = { id = hook.experienceId, type = "STORY", text = hook.experienceText },
        })
    end
    if hook.recordId then
        table.insert(effects, {
            type = "ADD_JING_TAI_RECORD",
            value = { id = hook.recordId, text = hook.recordText },
        })
    end
    return effects, hook
end

local function RecordStatusText(record)
    if record.status == "MET" then return "本月最低目标已留下记录。" end
    if record.status == "BLOCKED" then return "本月被身体或强制事件中断，项目没有把它算成缺席。" end
    return "本月没有达到最低目标，但记录仍被保留。"
end

local function DetermineEnding(active, project)
    local metMonths = 0
    for _, record in ipairs(active.records or {}) do
        if record.status == "MET" then metMonths = metMonths + 1 end
    end
    local phaseTwo = PhaseValue(active.actionsByPhase, 2)
    local phaseThree = PhaseValue(active.actionsByPhase, 3)
    if metMonths >= 2 and (active.totalEffectiveSessions or 0) >= 2
        and phaseTwo ~= "restart_defer"
        and phaseThree == "restart_keep_rhythm" then
        return "SUSTAINED", metMonths
    end
    if (active.totalEffectiveSessions or 0) > 0
        or phaseTwo == "restart_adapt"
        or phaseThree == "restart_keep_adapted" then
        return "ADAPTED", metMonths
    end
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
        active.currentPhase = math.max(1, tonumber(active.currentPhase) or 1)
        active.records = active.records or {}
        active.actionsByPhase = active.actionsByPhase or {}
        active.phaseTargets = active.phaseTargets or {}
        active.npcHookIds = active.npcHookIds or {}
        active.totalEffectiveSessions = math.max(0, tonumber(active.totalEffectiveSessions) or 0)
        active.momentum = math.max(0, tonumber(active.momentum) or 0)
    end
    return projects
end

function TrainingProjectService.PrepareMonth(state, ledger)
    local projects = TrainingProjectService.Ensure(state)
    local active = projects.active
    if not active or active.status ~= "ACTIVE" or not ledger or ledger.settlement then return nil end
    local project = TrainingProjectData.Get(active.id)
    if not project then return nil end
    local phase = active.currentPhase
    if phase > project.durationMonths then return nil end
    if ledger.trainingProject and ledger.trainingProject.id == active.id then
        return ledger.trainingProject
    end
    local target = PhaseValue(active.phaseTargets, phase)
    if target == nil then
        target = TargetForLedger(ledger)
        SetPhaseValue(active.phaseTargets, phase, target)
    end
    ledger.trainingProject = {
        id = active.id,
        title = project.title,
        phase = phase,
        phaseTitle = project.phaseTitles[phase],
        targetEffectiveSessions = target,
        locationActions = 0,
        status = "PENDING",
        startedAtMonth = active.startedAtMonth,
        statusText = "本月训练会在结算时自动写入课题记录。",
    }
    return ledger.trainingProject
end

function TrainingProjectService.Start(state, ledger, projectId)
    local projects = TrainingProjectService.Ensure(state)
    projectId = projectId or TrainingProjectData.DefaultProjectId
    local project = TrainingProjectData.Get(projectId)
    if not project or not ledger or ledger.settlement
        or projects.active or CompletedProject(projects, projectId) then return nil end
    projects.active = {
        id = projectId,
        status = "ACTIVE",
        startedAtMonth = CurrentMonth(state),
        startedAtYear = CurrentYear(state),
        currentPhase = 1,
        records = {},
        actionsByPhase = {},
        phaseTargets = {},
        npcHookIds = {},
        totalEffectiveSessions = 0,
        momentum = 0,
    }
    local snapshot = TrainingProjectService.PrepareMonth(state, ledger)
    if snapshot then
        snapshot.started = true
        snapshot.statusText = "课题已开始。本月不追旧计划，只留下一次可以发生的训练。"
    end
    print("[TrainingProject] started: " .. projectId)
    return projects.active
end

function TrainingProjectService.RecordLocationAction(state, ledger, locationId, choice)
    local projects = TrainingProjectService.Ensure(state)
    local active = projects.active
    local snapshot = ledger and ledger.trainingProject or nil
    if not active or not snapshot or snapshot.id ~= active.id
        or snapshot.settled or snapshot.locationActionRecorded then return false end
    snapshot.locationActionRecorded = true
    snapshot.locationActions = 1
    snapshot.locationId = locationId
    snapshot.locationActionText = choice and choice.text or "完成一次专项地点训练"
    snapshot.statusText = "本月专项地点训练已记录：它可以支持目标，但不会增加训练次数。"
    return true
end

function TrainingProjectService.ChooseAction(state, ledger, actionId)
    local projects = TrainingProjectService.Ensure(state)
    local active = projects.active
    local snapshot = ledger and ledger.trainingProject or nil
    if not active or active.status ~= "ACTIVE" or not snapshot
        or snapshot.id ~= active.id or snapshot.settled then return nil end
    local phase = active.currentPhase
    local action = TrainingProjectData.Action(active.id, phase, actionId)
    if not action or PhaseValue(active.actionsByPhase, phase) ~= nil then return nil end
    local effects, hook = BuildActionEffects(state, action)
    if not EffectExecutor.ApplyAll(
        effects, state, ledger,
        "training_project:" .. active.id .. ":phase" .. tostring(phase) .. ":" .. action.id
    ) then return nil end
    SetPhaseValue(active.actionsByPhase, phase, action.id)
    if action.trainingGrowthModifier then
        ledger.trainingGrowthModifier = (ledger.trainingGrowthModifier or 1)
            * action.trainingGrowthModifier
    end
    if hook then active.npcHookIds[hook.id] = true end
    snapshot.actionId = action.id
    snapshot.actionText = action.text
    snapshot.actionResultText = action.resultText
    snapshot.actionProgressBonus = action.progressBonus or 0
    snapshot.npcHookId = hook and hook.id or nil
    snapshot.npcHookText = hook and hook.text or nil
    snapshot.statusText = action.resultText
    return snapshot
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
    local locationActions = snapshot.locationActions or 0
    local supportedTarget = math.max(0, target - 1)
    local blocked = training.blocked == true
    local met = not blocked and (effectiveSessions >= target
        or (locationActions > 0 and effectiveSessions >= supportedTarget)
    )
    local status = blocked and "BLOCKED" or (met and "MET" or "MISSED")
    local actionId = PhaseValue(active.actionsByPhase, phase)
    local action = actionId and TrainingProjectData.Action(active.id, phase, actionId) or nil
    local momentumGained = (met and 2 or (effectiveSessions > 0 and 1 or 0))
        + (action and action.progressBonus or 0)
        + (locationActions > 0 and 1 or 0)
    local record = {
        phase = phase,
        year = ledger.year or CurrentYear(state),
        month = ledger.month or (state.time and state.time.month) or 1,
        absoluteMonth = CurrentMonth(state),
        targetEffectiveSessions = target,
        effectiveSessions = effectiveSessions,
        actualVisits = actualVisits,
        locationActions = locationActions,
        locationId = snapshot.locationId,
        actionId = actionId,
        actionText = action and action.text or nil,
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
    snapshot.statusText = RecordStatusText(record)
    snapshot.settled = true

    if phase < project.durationMonths then
        active.currentPhase = phase + 1
        return snapshot
    end

    local endingId, metMonths = DetermineEnding(active, project)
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
        npcHookIds = Copy(active.npcHookIds),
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
        table.insert(lines, "《" .. (project and project.title or active.id) .. "》：进行中")
    end
    if #entries == 0 then return nil end
    return {
        count = #entries,
        entries = entries,
        text = table.concat(lines, "\n"),
    }
end

local function ViewRecords(active, project)
    local records = {}
    for phase = 1, project.durationMonths do
        local record = FindRecord(active, phase)
        table.insert(records, {
            phase = phase,
            title = project.phaseTitles[phase],
            status = record and record.status or "PENDING",
            targetEffectiveSessions = record and record.targetEffectiveSessions
                or PhaseValue(active.phaseTargets, phase),
            effectiveSessions = record and record.effectiveSessions or nil,
            locationActions = record and record.locationActions or 0,
        })
    end
    return records
end

function TrainingProjectService.GetViewModel(state, ledger)
    local projects = TrainingProjectService.Ensure(state)
    local active = projects.active
    local completedSnapshot = ledger and ledger.trainingProject
    if not active and completedSnapshot and completedSnapshot.completed then
        return {
            status = "COMPLETED",
            title = completedSnapshot.title,
            endingTitle = completedSnapshot.endingTitle,
            endingText = completedSnapshot.endingText,
            progressValue = 1,
            records = {},
        }
    end
    if not active then
        local project = TrainingProjectData.Get(TrainingProjectData.DefaultProjectId)
        if not project or CompletedProject(projects, project.id) then return nil end
        return {
            status = "AVAILABLE",
            title = project.title,
            subtitle = project.subtitle,
            intro = project.intro,
            canStart = ledger ~= nil and ledger.settlement == nil,
            startLabel = "开始这个课题  →",
        }
    end
    local project = TrainingProjectData.Get(active.id)
    if not project then return nil end
    local phase = active.currentPhase
    local snapshot = ledger and ledger.trainingProject or nil
    local actions = {}
    if snapshot and snapshot.id == active.id and not snapshot.settled
        and PhaseValue(active.actionsByPhase, phase) == nil then
        for _, action in ipairs(project.actions[phase] or {}) do
            local hookAvailable = HookAvailable(state, action.npcHook)
            table.insert(actions, {
                id = action.id,
                text = action.text,
                description = action.description,
                npcText = hookAvailable and action.npcHook.text or nil,
            })
        end
    end
    return {
        status = "ACTIVE",
        title = project.title,
        subtitle = project.subtitle,
        phase = phase,
        phaseCount = project.durationMonths,
        phaseTitle = project.phaseTitles[phase],
        phaseDescription = project.phaseDescriptions[phase],
        targetEffectiveSessions = snapshot and snapshot.targetEffectiveSessions
            or PhaseValue(active.phaseTargets, phase),
        locationActions = snapshot and snapshot.locationActions or 0,
        statusText = snapshot and snapshot.statusText
            or "等待本月训练自动结算。",
        chosenActionText = snapshot and snapshot.actionText or nil,
        hint = "专项地点训练可支持本月目标，但不会增加自动训练次数。",
        progressValue = #active.records / project.durationMonths,
        records = ViewRecords(active, project),
        actions = actions,
    }
end

return TrainingProjectService
