local NpcData = require("data.NpcData")

local NpcRelationshipService = {}

local EXPERIENCE_PRIORITY = { RELATIONSHIP = 1, STORY = 2, CROSS = 3, COMMON = 4 }
local REMOVED_ZHOU_KAIDAN_EVENT_IDS = {
    "zhou_lover_exclusive",
    "zhou_lover_weight",
}
local AWARENESS_ORDER = {
    UNKNOWN = 0,
    HEARD_ABOUT = 1,
    SEEN = 2,
    INTRODUCED = 3,
    FAMILIAR = 4,
    TRUSTED = 5,
    CLOSE = 6,
}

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
        awarenessStage = "UNKNOWN",
        introCompleted = false,
        trust = 0,
        stage = "FAMILIAR_FACE",
        relationshipStage = "FAMILIAR_FACE",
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
        affinities = { romance = 0, friend = 0 },
        counters = {},
        encounterCountThisMonth = 0,
        encounterCountMonth = nil,
    }
end

local function HasProgress(npcState)
    if (npcState.trust or npcState.relationshipValue or 0) ~= 0 then return true end
    if (npcState.interactionCount or 0) > 0 then return true end
    if npcState.relationshipResult ~= nil then return true end
    if next(npcState.completedEvents or {}) then return true end
    if next(npcState.sharedExperiences or {}) then return true end
    return false
end

local function NormalizeAwareness(npcState)
    local awareness = npcState.awarenessStage
    if not AWARENESS_ORDER[awareness] then
        if npcState.introCompleted == true or HasProgress(npcState) then
            awareness = "INTRODUCED"
        elseif npcState.discovered == true then
            awareness = "SEEN"
        elseif npcState.heardAbout == true then
            awareness = "HEARD_ABOUT"
        else
            awareness = "UNKNOWN"
        end
    end
    npcState.awarenessStage = awareness
    npcState.introCompleted = npcState.introCompleted == true
        or AWARENESS_ORDER[awareness] >= AWARENESS_ORDER.INTRODUCED
    npcState.discovered = npcState.introCompleted
    npcState.heardAbout = AWARENESS_ORDER[awareness] >= AWARENESS_ORDER.HEARD_ABOUT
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

local function ExperiencesNeedNormalization(items)
    if type(items) ~= "table" then return true end
    for key, value in pairs(items) do
        if type(key) ~= "number" or type(value) ~= "table"
            or not value.id or not value.text then
            return true
        end
    end
    return false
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
    NormalizeAwareness(npcState)
    npcState.trust = Clamp(npcState.trust or npcState.relationshipValue or 0, -100, 100)
    npcState.stage = npcState.stage or npcState.relationshipStage or "FAMILIAR_FACE"
    npcState.relationshipStage = npcState.stage
    npcState.interactionCount = npcState.interactionCount or 0
    -- Event condition checks call EnsureState many times. Rebuilding an already-normalized
    -- experience array on every check created avoidable allocations and GC spikes.
    if ExperiencesNeedNormalization(npcState.sharedExperiences) then
        npcState.sharedExperiences = NormalizeExperiences(npcState.sharedExperiences, state)
    end
    npcState.currentState = npcState.currentState or npc.defaultStateText
    npcState.monthsSinceLastSeen = npcState.monthsSinceLastSeen or 0
    npcState.storyStage = npcState.storyStage or 0
    npcState.completedEvents = npcState.completedEvents or {}
    npcState.pendingEvents = npcState.pendingEvents or {}
    npcState.revealedFlags = npcState.revealedFlags or {}
    npcState.affinities = npcState.affinities or {}
    npcState.affinities.romance = Clamp(
        npcState.affinities.romance or npcState.romanceAffinity or 0, 0, 100
    )
    npcState.affinities.friend = Clamp(
        npcState.affinities.friend or npcState.friendAffinity or 0, 0, 100
    )
    npcState.counters = npcState.counters or {}
    npcState.counters.leviization = npcState.counters.leviization
        or npcState.leviizationCount or 0
    npcState.leviizationCount = npcState.counters.leviization
    if npcId == "zhou_kai_dan" then
        npcState.stats = npcState.stats or {}
        npcState.stats.totalSpend = math.max(0, tonumber(npcState.stats.totalSpend) or 0)
        npcState.stats.paidChoiceCount = math.max(0, tonumber(npcState.stats.paidChoiceCount) or 0)
        npcState.stats.hasAnnualPackage = npcState.stats.hasAnnualPackage == true
        npcState.stats.romanceFraudRevealed = npcState.stats.romanceFraudRevealed == true
        npcState.stats.romanceRouteClosed = npcState.stats.romanceRouteClosed == true
        local majorPending = state.majorEventScheduler and state.majorEventScheduler.pending
        for _, eventId in ipairs(REMOVED_ZHOU_KAIDAN_EVENT_IDS) do
            npcState.pendingEvents[eventId] = nil
            if majorPending then majorPending[eventId] = nil end
        end
    end
    npcState.romanceAffinity = nil
    npcState.friendAffinity = nil
    if npcState.revealedRecord ~= nil then
        npcState.revealedFlags.revealedRecord = npcState.revealedRecord == true
        npcState.revealedRecord = nil
    end
    npcState.temporarilyUnavailable = npcState.temporarilyUnavailable == true
    if npcState.temporarilyUnavailable and npcState.unavailableUntilMonth
        and CurrentAbsoluteMonth(state) >= npcState.unavailableUntilMonth then
        npcState.temporarilyUnavailable = false
        npcState.unavailableUntilMonth = nil
    end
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
    if state.npcStateMigrationVersion == 6 then
        return NpcRelationshipService.EnsureAll(state)
    end
    local previousMigrationVersion = state.npcStateMigrationVersion or 0
    local purgeRemovedLinWenData = previousMigrationVersion < 5
    state.npcStates.lin_lan = nil
    if purgeRemovedLinWenData then state.npcStates.lin_wen = nil end
    local legacyLevi = state.npcStates.jiahao_laiwei
    if legacyLevi and not state.npcStates.levi then state.npcStates.levi = legacyLevi end
    state.npcStates.jiahao_laiwei = nil
    if state.profileNpcId == "lin_lan"
        or (purgeRemovedLinWenData and state.profileNpcId == "lin_wen")
        or state.profileNpcId == "jiahao_laiwei" then
        state.profileNpcId = nil
    end
    state.npcProfiles = state.npcProfiles or {}
    state.npcProfiles.lin_lan = nil
    if purgeRemovedLinWenData then state.npcProfiles.lin_wen = nil end
    state.npcProfiles.jiahao_laiwei = nil
    local heardNpcIds = {}
    for _, npcId in ipairs(state.heardNpcIds or {}) do
        if npcId ~= "lin_lan"
            and (not purgeRemovedLinWenData or npcId ~= "lin_wen")
            and npcId ~= "jiahao_laiwei" then
            table.insert(heardNpcIds, npcId)
        end
    end
    state.heardNpcIds = heardNpcIds
    state.npcCompletedEvents = state.npcCompletedEvents or {}
    for eventId in pairs(state.npcCompletedEvents) do
        if purgeRemovedLinWenData and eventId:match("^lin_") then
            state.npcCompletedEvents[eventId] = nil
        end
    end
    local responseEvent = state.currentLedger and state.currentLedger.responseEvent
    local obsoleteResponseNpc = responseEvent and (responseEvent.eventNpcId == "lin_lan"
        or (purgeRemovedLinWenData and responseEvent.eventNpcId == "lin_wen"))
    if not obsoleteResponseNpc and responseEvent then
        for _, npcId in ipairs(responseEvent.npcIds or {}) do
            if npcId == "lin_lan" or (purgeRemovedLinWenData and npcId == "lin_wen") then
                obsoleteResponseNpc = true
                break
            end
        end
    end
    if obsoleteResponseNpc then state.currentLedger.responseEvent = nil end
    state.npcStateMigrationVersion = 6
    return NpcRelationshipService.EnsureAll(state)
end

function NpcRelationshipService.AwarenessAtLeast(npcState, requiredStage)
    return AWARENESS_ORDER[npcState and npcState.awarenessStage or "UNKNOWN"]
        >= (AWARENESS_ORDER[requiredStage] or 0)
end

function NpcRelationshipService.SetAwareness(state, npcId, awarenessStage)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npcState or not AWARENESS_ORDER[awarenessStage] then return nil end
    if AWARENESS_ORDER[awarenessStage] > AWARENESS_ORDER[npcState.awarenessStage] then
        npcState.awarenessStage = awarenessStage
    end
    NormalizeAwareness(npcState)
    if npcState.introCompleted then
        npcState.introducedMonth = npcState.introducedMonth or CurrentAbsoluteMonth(state)
    end
    return npcState.awarenessStage
end

function NpcRelationshipService.IsIntroduced(state, npcId)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    return npcState ~= nil and npcState.introCompleted == true
end

function NpcRelationshipService.CompleteIntroduction(state, npcId)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npcState then return nil end
    npcState.introCompleted = true
    npcState.introducedMonth = npcState.introducedMonth or CurrentAbsoluteMonth(state)
    if AWARENESS_ORDER[npcState.awarenessStage] < AWARENESS_ORDER.INTRODUCED then
        npcState.awarenessStage = "INTRODUCED"
    end
    NormalizeAwareness(npcState)
    return npcState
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
    npcState.relationshipStage = npcState.stage
    if selected and selected.stateText then npcState.currentState = selected.stateText end
    if npcState.introCompleted then
        local awarenessForStage = {
            FAMILIAR_FACE = "INTRODUCED",
            ACQUAINTED = "FAMILIAR",
            TRUSTED = "TRUSTED",
            BEST_FRIEND = "CLOSE",
            STRANGER = "INTRODUCED",
            FAMILIAR = "FAMILIAR",
            FRIEND = "TRUSTED",
            ACQUAINTANCE = "TRUSTED",
            CLOSE = "CLOSE",
            PAST_REVEALED = "CLOSE",
            LOVER = "CLOSE",
            SYSTEM_ANOMALY = "INTRODUCED",
            SEEN_PERSON = "FAMILIAR",
            UNSTABLE_ACQUAINTANCE = "FAMILIAR",
            MUTUAL_CONTEXT = "TRUSTED",
            SURVIVAL_PARTNER = "CLOSE",
            ACCOMPLICE = "CLOSE",
            OUTSIDE_RELATIONSHIP_SYSTEM = "CLOSE",
        }
        NpcRelationshipService.SetAwareness(
            state, npcId, awarenessForStage[npcState.stage] or "INTRODUCED"
        )
    end
    return npcState.stage
end

function NpcRelationshipService.ChangeAffinity(state, npcId, key, delta)
    if key ~= "romance" and key ~= "friend" then return 0 end
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npcState then return 0 end
    local before = npcState.affinities[key] or 0
    npcState.affinities[key] = Clamp(before + (delta or 0), 0, 100)
    return npcState.affinities[key] - before
end

function NpcRelationshipService.AddCounter(state, npcId, key, delta)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npcState or not key then return 0 end
    local before = npcState.counters[key] or 0
    local after = math.max(0, before + (delta or 1))
    npcState.counters[key] = after
    if key == "leviization" then npcState.leviizationCount = after end
    if npcId == "levi" and key == "leviization" then
        if before < 3 and after >= 3 then
            npcState.revealedFlags.auxiliary_levi_title = true
            NpcRelationshipService.AddSharedExperience(state, npcId, {
                id = "levi_auxiliary_title", type = "RELATIONSHIP", text = "称号：编外莱维",
            })
            npcState.currentState = "“你现在已经掌握基本精神了。”"
        elseif before < 5 and after >= 5 then
            npcState.revealedFlags.levi_second_shout = true
            npcState.currentState = "“以后我喊第一声，你接第二声。”"
        end
    end
    return after
end

function NpcRelationshipService.ChangeTrust(state, npcId, delta)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npcState then return 0 end
    local before = npcState.trust
    npcState.trust = Clamp(before + (delta or 0), -100, 100)
    NpcRelationshipService.RefreshRelationshipStage(state, npcId)
    return npcState.trust - before
end

function NpcRelationshipService.SetTrust(state, npcId, value)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npcState then return 0 end
    npcState.trust = Clamp(value or npcState.trust, -100, 100)
    NpcRelationshipService.RefreshRelationshipStage(state, npcId)
    return npcState.trust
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
    if context.introduced == true then
        NpcRelationshipService.CompleteIntroduction(state, npcId)
    elseif context.awarenessStage then
        NpcRelationshipService.SetAwareness(state, npcId, context.awarenessStage)
    elseif not npcState.introCompleted then
        NpcRelationshipService.SetAwareness(state, npcId, "SEEN")
    end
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
    local npcState = NpcRelationshipService.RecordEncounter(state, npcId, {
        introduced = options.introduced,
        awarenessStage = options.awarenessStage,
    })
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
        if npcState.temporarilyUnavailable and (options.unavailableMonths or 0) > 0 then
            npcState.unavailableUntilMonth = CurrentAbsoluteMonth(state) + options.unavailableMonths
        elseif not npcState.temporarilyUnavailable then
            npcState.unavailableUntilMonth = nil
        end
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

function NpcRelationshipService.RetireReplacedPartner(state, npcId, newPartnerName)
    local npc = NpcData.Get(npcId)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npc or not npcState or npcState.relationshipResult ~= "LOVER" then return nil end

    local pronoun = npc.gender == "female" and "她" or "他"
    local message = pronoun .. "为了不再见到你，刻意避开了你的日常生活路线。"
        .. "你从此失去了一位曾经认真喜欢你、如今只想把你从生活里绕过去的人。"
    if newPartnerName then
        message = message .. "系统已把“恋人”一栏改填为" .. newPartnerName .. "，但没有替任何人处理善后。"
    end

    npcState.relationshipResult = "FORMER_LOVER"
    npcState.permanentlyGone = true
    npcState.temporarilyUnavailable = false
    npcState.unavailableUntilMonth = nil
    npcState.currentLocationIds = {}
    npcState.pendingEvents = {}
    npcState.currentState = message
    npcState.revealedFlags.replaced_by_new_partner = true
    NpcRelationshipService.AddSharedExperience(state, npcId, {
        id = "relationship_replaced_partner",
        type = "RELATIONSHIP",
        text = "你选择了别人。" .. npc.name .. "从此刻意避开你的生活路线。",
    })
    NpcRelationshipService.RefreshRelationshipStage(state, npcId)
    print("[NpcRelationship] former lover permanently gone: " .. tostring(npcId))
    return message
end

function NpcRelationshipService.RetireLifeEventPartner(state, npcId, reason)
    local npc = NpcData.Get(npcId)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npc or not npcState or npcState.relationshipResult ~= "LOVER" then return nil end
    local pronoun = npc.gender == "female" and "她" or "他"
    local message = pronoun .. "没有再出现在你熟悉的生活路线里。"
        .. "你们曾经认真靠近过，后来只剩下双方都不再经过的那几条路。"
    if reason then message = message .. "记录原因：" .. reason .. "。" end
    npcState.relationshipResult = "FORMER_LOVER"
    npcState.permanentlyGone = true
    npcState.temporarilyUnavailable = false
    npcState.unavailableUntilMonth = nil
    npcState.currentLocationIds = {}
    npcState.pendingEvents = {}
    npcState.currentState = message
    npcState.revealedFlags.life_event_relationship_ended = true
    NpcRelationshipService.AddSharedExperience(state, npcId, {
        id = "relationship_ended_by_life_event",
        type = "RELATIONSHIP",
        text = "你们的关系在生活变化中结束。" .. npc.name .. "从此避开了你的日常路线。",
    })
    NpcRelationshipService.RefreshRelationshipStage(state, npcId)
    print("[NpcRelationship] life-event former lover permanently gone: " .. tostring(npcId))
    return message
end

function NpcRelationshipService.IsRelevant(state, npcId)
    local npcState = state.npcStates and state.npcStates[npcId]
        or state.npcRelations and state.npcRelations[npcId]
    if not npcState or npcState.introCompleted ~= true then return false end
    local experiences = NormalizeExperiences(npcState.sharedExperiences, state)
    return (npcState.interactionCount or 0) > 0
        or #experiences > 0
        or npcState.relationshipResult ~= nil
end

function NpcRelationshipService.RelationshipLabel(state, npcId)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npcState or not npcState.introCompleted then return "尚未认识" end
    if npcState.relationshipResult == "RELATIONSHIP_ENDED" then return "已解除" end
    if npcState.stage == "FAMILIAR_FACE" and (npcState.interactionCount or 0) <= 1 then
        return "刚刚认识"
    end
    local npc = NpcData.Get(npcId)
    for _, stage in ipairs(npc and npc.relationshipStages or {}) do
        if stage.id == npcState.stage then return stage.label end
    end
    return "眼熟"
end

NpcRelationshipService.getNpcState = NpcRelationshipService.GetState
NpcRelationshipService.ensureNpcState = NpcRelationshipService.EnsureState
NpcRelationshipService.recordEncounter = NpcRelationshipService.RecordEncounter
NpcRelationshipService.recordInteraction = NpcRelationshipService.RecordInteraction
NpcRelationshipService.changeTrust = NpcRelationshipService.ChangeTrust
NpcRelationshipService.setTrust = NpcRelationshipService.SetTrust
NpcRelationshipService.changeAffinity = NpcRelationshipService.ChangeAffinity
NpcRelationshipService.addCounter = NpcRelationshipService.AddCounter
NpcRelationshipService.addSharedExperience = NpcRelationshipService.AddSharedExperience
NpcRelationshipService.retireReplacedPartner = NpcRelationshipService.RetireReplacedPartner
NpcRelationshipService.retireLifeEventPartner = NpcRelationshipService.RetireLifeEventPartner
NpcRelationshipService.refreshRelationshipStage = NpcRelationshipService.RefreshRelationshipStage
NpcRelationshipService.setNpcCurrentState = NpcRelationshipService.SetCurrentState
NpcRelationshipService.markEventCompleted = NpcRelationshipService.MarkEventCompleted
NpcRelationshipService.queuePendingEvent = NpcRelationshipService.QueuePendingEvent
NpcRelationshipService.resolveRelationshipResult = NpcRelationshipService.ResolveRelationshipResult
NpcRelationshipService.awarenessAtLeast = NpcRelationshipService.AwarenessAtLeast
NpcRelationshipService.isIntroduced = NpcRelationshipService.IsIntroduced
NpcRelationshipService.completeIntroduction = NpcRelationshipService.CompleteIntroduction

return NpcRelationshipService
