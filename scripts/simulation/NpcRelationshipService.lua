local NpcData = require("data.NpcData")

local NpcRelationshipService = {}

local EXPERIENCE_PRIORITY = { RELATIONSHIP = 1, STORY = 2, CROSS = 3, COMMON = 4 }

local function Clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

local function CurrentAbsoluteMonth(state)
    return state.time and (state.time.absoluteMonth or state.time.month) or 0
end

local function DefaultState(npc)
    return {
        discovered = false,
        heardAbout = false,
        trust = 0,
        stage = "FAMILIAR_FACE",
        interactionCount = 0,
        sharedExperiences = {},
        currentState = npc.defaultStateText or "最近没有新的观察记录。",
        lastSeenMonth = nil,
        monthsSinceLastSeen = 0,
        storyStage = 0,
        completedEvents = {},
        pendingEvents = {},
        relationshipResult = nil,
        temporarilyUnavailable = false,
        permanentlyGone = false,
        revealedFlags = {},
        encounterCountThisMonth = 0,
        encounterCountMonth = nil,
    }
end

local function NormalizeExperiences(items, state)
    local result, seen = {}, {}
    for key, value in pairs(items or {}) do
        local experience
        if type(key) == "number" and type(value) == "table" then
            experience = value
        elseif type(key) == "number" and type(value) == "string" then
            experience = { id = "legacy_" .. tostring(key), type = "COMMON", text = value }
        elseif value == true then
            experience = { id = "legacy_" .. tostring(#result + 1), type = "COMMON", text = tostring(key) }
        end
        if experience then
            local copy = {}
            for field, fieldValue in pairs(experience) do copy[field] = fieldValue end
            copy.id = copy.id or "experience_" .. tostring(#result + 1)
            copy.type = copy.type or "COMMON"
            copy.text = copy.text or copy.id
            copy.month = copy.month or (state.time and state.time.month) or 1
            copy.year = copy.year or (state.time and state.time.year) or 1
            if not seen[copy.id] then
                table.insert(result, copy)
                seen[copy.id] = true
            end
        end
    end
    return result
end

function NpcRelationshipService.EnsureState(state, npcId)
    local npc = NpcData.Get(npcId)
    if not npc then return nil end
    state.npcStates = state.npcStates or state.npcRelations or {}
    state.npcRelations = state.npcStates
    local npcState = state.npcStates[npcId]
    if not npcState then
        npcState = DefaultState(npc)
        state.npcStates[npcId] = npcState
    end
    npcState.discovered = npcState.discovered == true
    npcState.heardAbout = npcState.heardAbout == true or npcState.discovered
    npcState.trust = Clamp(npcState.trust or npcState.relationshipValue or 0, -100, 100)
    npcState.stage = npcState.stage or "FAMILIAR_FACE"
    npcState.interactionCount = npcState.interactionCount or 0
    npcState.sharedExperiences = NormalizeExperiences(npcState.sharedExperiences, state)
    npcState.currentState = npcState.currentState or npc.defaultStateText
    npcState.monthsSinceLastSeen = npcState.monthsSinceLastSeen or 0
    npcState.storyStage = npcState.storyStage or 0
    npcState.completedEvents = npcState.completedEvents or {}
    npcState.pendingEvents = npcState.pendingEvents or {}
    npcState.revealedFlags = npcState.revealedFlags or {}
    if npcState.revealedRecord ~= nil then
        npcState.revealedFlags.revealedRecord = npcState.revealedRecord == true
        npcState.revealedRecord = nil
    end
    npcState.temporarilyUnavailable = npcState.temporarilyUnavailable == true
    npcState.permanentlyGone = npcState.permanentlyGone == true
    return npcState
end

function NpcRelationshipService.EnsureAll(state)
    state.npcStates = state.npcStates or state.npcRelations or {}
    state.npcRelations = state.npcStates
    for npcId in pairs(state.npcStates) do
        if NpcData.Get(npcId) then NpcRelationshipService.EnsureState(state, npcId) end
    end
    return state.npcStates
end

function NpcRelationshipService.MigrateLegacyState(state)
    state.npcStates = state.npcStates or state.npcRelations or {}
    state.npcRelations = state.npcStates
    if state.npcStateMigrationVersion == 1 then
        return NpcRelationshipService.EnsureAll(state)
    end
    state.npcStates.lin_lan = nil
    local linWen = state.npcStates.lin_wen
    if not linWen then return NpcRelationshipService.EnsureAll(state) end
    linWen.discovered = linWen.discovered ~= false
    linWen.heardAbout = true
    linWen.completedEvents = linWen.completedEvents or {}
    local completedCount = 0
    for _, ledger in ipairs(state.history or {}) do
        local eventId = ledger.responseEvent and ledger.responseEvent.id
        if eventId and eventId:match("^lin_wen_") then
            linWen.completedEvents[eventId] = true
        end
    end
    for eventId in pairs(linWen.completedEvents) do
        if eventId:match("^lin_wen_") then completedCount = completedCount + 1 end
    end
    local stageMinimums = { ACQUAINTED = 2, TRUSTED = 4, BEST_FRIEND = 6 }
    linWen.interactionCount = math.max(
        linWen.interactionCount or 0,
        completedCount,
        stageMinimums[linWen.stage] or 0
    )
    linWen.storyStage = math.max(linWen.storyStage or 0, completedCount)
    if linWen.revealedRecord == true
        or linWen.revealedFlags and linWen.revealedFlags.revealedRecord then
        linWen.completedEvents.lin_wen_record = true
    end
    if linWen.stage == "BEST_FRIEND" or linWen.relationshipResult == "挚友" then
        linWen.completedEvents.lin_wen_key = true
        linWen.relationshipResult = linWen.relationshipResult or "挚友"
    end
    NpcRelationshipService.EnsureAll(state)
    NpcRelationshipService.RefreshRelationshipStage(state, "lin_wen")
    state.npcStateMigrationVersion = 1
    return state.npcStates
end

function NpcRelationshipService.GetState(state, npcId)
    return NpcRelationshipService.EnsureState(state, npcId)
end

local function RequirementMet(npcState, stage)
    if npcState.trust < (stage.minTrust or -100) then return false end
    if npcState.interactionCount < (stage.minInteractions or 0) then return false end
    if npcState.storyStage < (stage.minStoryStage or 0) then return false end
    for _, eventId in ipairs(stage.requiredEvents or {}) do
        if not npcState.completedEvents[eventId] then return false end
    end
    if stage.requiredRelationshipResult
        and npcState.relationshipResult ~= stage.requiredRelationshipResult then return false end
    return true
end

function NpcRelationshipService.RefreshRelationshipStage(state, npcId)
    local npc = NpcData.Get(npcId)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npc or not npcState then return nil end
    local selected = npc.relationshipStages[1]
    for _, stage in ipairs(npc.relationshipStages or {}) do
        if RequirementMet(npcState, stage) then selected = stage end
    end
    npcState.stage = selected and selected.id or "FAMILIAR_FACE"
    if selected and selected.stateText then npcState.currentState = selected.stateText end
    if npcId == "lin_wen" and npcState.completedEvents.lin_wen_record then
        npcState.revealedFlags.revealedRecord = true
    end
    return npcState.stage
end

function NpcRelationshipService.ChangeTrust(state, npcId, delta)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npcState then return 0 end
    local before = npcState.trust
    npcState.trust = Clamp(before + (delta or 0), -100, 100)
    NpcRelationshipService.RefreshRelationshipStage(state, npcId)
    return npcState.trust - before
end

function NpcRelationshipService.AddSharedExperience(state, npcId, experience)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npcState or not experience then return false end
    if type(experience) == "string" then
        experience = { id = "experience_" .. tostring(#npcState.sharedExperiences + 1), text = experience }
    end
    for _, existing in ipairs(npcState.sharedExperiences) do
        if existing.id == experience.id then return false end
    end
    table.insert(npcState.sharedExperiences, {
        id = experience.id or "experience_" .. tostring(#npcState.sharedExperiences + 1),
        type = experience.type or "COMMON",
        text = experience.text or experience.id or "共同经历",
        month = experience.month or (state.time and state.time.month) or 1,
        year = experience.year or (state.time and state.time.year) or 1,
    })
    return true
end

function NpcRelationshipService.SortedExperiences(state, npcId)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    local result = {}
    for _, experience in ipairs(npcState and npcState.sharedExperiences or {}) do
        table.insert(result, experience)
    end
    table.sort(result, function(a, b)
        local aPriority = EXPERIENCE_PRIORITY[a.type] or 9
        local bPriority = EXPERIENCE_PRIORITY[b.type] or 9
        if aPriority ~= bPriority then return aPriority < bPriority end
        local aMonth = (a.year or 1) * 12 + (a.month or 1)
        local bMonth = (b.year or 1) * 12 + (b.month or 1)
        return aMonth > bMonth
    end)
    return result
end

function NpcRelationshipService.RecordEncounter(state, npcId, context)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npcState then return nil end
    context = context or {}
    npcState.heardAbout = true
    if context.discover ~= false then npcState.discovered = true end
    local currentMonth = CurrentAbsoluteMonth(state)
    npcState.lastSeenMonth = currentMonth
    npcState.monthsSinceLastSeen = 0
    if npcState.encounterCountMonth ~= currentMonth then npcState.encounterCountThisMonth = 0 end
    npcState.encounterCountThisMonth = (npcState.encounterCountThisMonth or 0) + 1
    npcState.encounterCountMonth = currentMonth
    return npcState
end

function NpcRelationshipService.RecordInteraction(state, npcId, options)
    options = options or {}
    local npcState = NpcRelationshipService.RecordEncounter(state, npcId, { discover = options.discover })
    if not npcState then return nil end
    npcState.interactionCount = npcState.interactionCount + (options.count or 1)
    if options.trustDelta then NpcRelationshipService.ChangeTrust(state, npcId, options.trustDelta) end
    if options.experience then NpcRelationshipService.AddSharedExperience(state, npcId, options.experience) end
    if options.currentState then npcState.currentState = options.currentState end
    NpcRelationshipService.RefreshRelationshipStage(state, npcId)
    if options.checkEventUnlocks ~= false then
        local loaded, eventService = pcall(require, "simulation.NpcEventService")
        if loaded and eventService.QueueDueEvents then eventService.QueueDueEvents(state) end
    end
    return npcState
end

function NpcRelationshipService.SetCurrentState(state, npcId, stateText)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if npcState then npcState.currentState = stateText end
end

function NpcRelationshipService.SetRevealedFlag(state, npcId, flag, value)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if npcState then npcState.revealedFlags[flag] = value ~= false end
end

function NpcRelationshipService.SetStoryStage(state, npcId, storyStage)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if npcState then
        npcState.storyStage = math.max(npcState.storyStage or 0, storyStage or 0)
        NpcRelationshipService.RefreshRelationshipStage(state, npcId)
    end
end

function NpcRelationshipService.SetAvailability(state, npcId, options)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npcState then return end
    options = options or {}
    if options.temporarilyUnavailable ~= nil then
        npcState.temporarilyUnavailable = options.temporarilyUnavailable == true
    end
    if options.permanentlyGone ~= nil then
        npcState.permanentlyGone = options.permanentlyGone == true
    end
end

function NpcRelationshipService.SetCurrentLocations(state, npcId, locationIds)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if npcState then npcState.currentLocationIds = locationIds end
end

function NpcRelationshipService.MarkEventCompleted(state, npcId, eventId, storyStage)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npcState then return end
    npcState.completedEvents[eventId] = true
    npcState.pendingEvents[eventId] = nil
    if storyStage then npcState.storyStage = math.max(npcState.storyStage, storyStage) end
    NpcRelationshipService.RefreshRelationshipStage(state, npcId)
end

function NpcRelationshipService.QueuePendingEvent(state, npcId, eventId)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if npcState and not npcState.completedEvents[eventId] then
        npcState.pendingEvents[eventId] = true
    end
end

function NpcRelationshipService.ResolveRelationshipResult(state, npcId, result)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npcState or npcState.relationshipResult then return false end
    npcState.relationshipResult = result
    NpcRelationshipService.RefreshRelationshipStage(state, npcId)
    return true
end

function NpcRelationshipService.IsRelevant(state, npcId)
    local npcState = state.npcStates and state.npcStates[npcId]
        or state.npcRelations and state.npcRelations[npcId]
    if not npcState then return false end
    local experiences = NormalizeExperiences(npcState.sharedExperiences, state)
    return (npcState.interactionCount or 0) > 0
        or #experiences > 0
        or npcState.relationshipResult ~= nil
end

NpcRelationshipService.getNpcState = NpcRelationshipService.GetState
NpcRelationshipService.ensureNpcState = NpcRelationshipService.EnsureState
NpcRelationshipService.recordEncounter = NpcRelationshipService.RecordEncounter
NpcRelationshipService.recordInteraction = NpcRelationshipService.RecordInteraction
NpcRelationshipService.changeTrust = NpcRelationshipService.ChangeTrust
NpcRelationshipService.addSharedExperience = NpcRelationshipService.AddSharedExperience
NpcRelationshipService.refreshRelationshipStage = NpcRelationshipService.RefreshRelationshipStage
NpcRelationshipService.setNpcCurrentState = NpcRelationshipService.SetCurrentState
NpcRelationshipService.markEventCompleted = NpcRelationshipService.MarkEventCompleted
NpcRelationshipService.queuePendingEvent = NpcRelationshipService.QueuePendingEvent
NpcRelationshipService.resolveRelationshipResult = NpcRelationshipService.ResolveRelationshipResult

return NpcRelationshipService
