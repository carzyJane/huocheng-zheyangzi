local NpcEventData = require("data.NpcEventData")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local NpcEncounterService = require("simulation.NpcEncounterService")
local NpcInterestService = require("simulation.NpcInterestService")
local TrainingLocationService = require("simulation.TrainingLocationService")
local BodyAgentService = require("simulation.BodyAgentService")
local BodyEchoService = require("simulation.BodyEchoService")
local NpcEventReviewService = require("simulation.NpcEventReviewService")

local NpcEventService = {}

local EVENTS_BY_ID = {}
local MAJOR_EVENTS = {}
local MAJOR_EVENTS_BY_LOCATION = {}
local MINOR_EVENTS_BY_LOCATION = {}
local FORMER_LOVER_EVENTS_BY_LOCATION = {}
local INTRO_EVENTS_BY_LOCATION = {}
local INTRO_EVENTS_BY_NPC_LOCATION = {}
local LOCATION_VISIT_STORY_BY_LOCATION = {}
local LOCATION_VISIT_REPEAT_BY_LOCATION = {}
local ROTATION_EVENTS_BY_POOL = {}
local SYSTEM_EVENTS = {}
local DEFAULT_REPEAT_COOLDOWN_MONTHS = 6
local IsCompleted = nil
local IsPending = nil
local StoryCandidates = nil

-- Boundary: LOCATION_VISIT is reserved for random venue content and optional
-- venue-limited NPC events. Core NPC progression and relationship nodes belong
-- to the monthly major-event indexes above, even when their scene mentions a venue.

local function AddIndexed(index, key, event)
    index[key] = index[key] or {}
    table.insert(index[key], event)
end

local function UsesMajorSlotDefinition(event)
    if event.occupiesMajorSlot ~= nil then return event.occupiesMajorSlot == true end
    return event.type == "STORY" or event.type == "DEEP" or event.type == "FINAL"
        or event.type == "CROSS"
end

for _, event in ipairs(NpcEventData.Events) do
    EVENTS_BY_ID[event.id] = event
    if event.rotationPoolId then
        AddIndexed(ROTATION_EVENTS_BY_POOL, event.rotationPoolId, event)
    end
    local isMajor = UsesMajorSlotDefinition(event)
    local isLocationVisit = event.trigger == "LOCATION_VISIT"
    if isMajor and not isLocationVisit then table.insert(MAJOR_EVENTS, event) end
    if event.systemTriggered and not isLocationVisit then table.insert(SYSTEM_EVENTS, event) end
    for _, locationId in ipairs(event.systemTriggered and {} or event.locationIds or {}) do
        if isLocationVisit then
            if event.type ~= "INTRO" and event.formerLoverEvent ~= true then
                local index = event.eventType == "REPEAT"
                    and LOCATION_VISIT_REPEAT_BY_LOCATION or LOCATION_VISIT_STORY_BY_LOCATION
                AddIndexed(index, locationId, event)
            end
        else
            AddIndexed(
                isMajor and MAJOR_EVENTS_BY_LOCATION or MINOR_EVENTS_BY_LOCATION,
                locationId,
                event
            )
        end
        if event.type == "INTRO" then
            AddIndexed(INTRO_EVENTS_BY_LOCATION, locationId, event)
            for _, npcId in ipairs(event.npcIds or {}) do
                AddIndexed(INTRO_EVENTS_BY_NPC_LOCATION, npcId .. "@" .. locationId, event)
            end
        end
        if event.formerLoverEvent == true then
            AddIndexed(FORMER_LOVER_EVENTS_BY_LOCATION, locationId, event)
        end
    end
end

local function PrimaryState(state, event)
    return NpcRelationshipService.EnsureState(
        state, event.conditionNpcId or (event.npcIds or {})[1]
    )
end

local function AbsoluteMonth(entry)
    if entry.absoluteMonth then return entry.absoluteMonth end
    return ((entry.year or 1) - 1) * 12 + (entry.month or 1)
end

local function CurrentMonth(state)
    return state.time and (state.time.absoluteMonth or state.time.month) or 1
end

local function EventContainsNpc(event, npcId)
    if not npcId then return false end
    for _, eventNpcId in ipairs(event and event.npcIds or {}) do
        if eventNpcId == npcId then return true end
    end
    return false
end

local function StableSelectionJitter(eventId, month, contextId)
    local hash = month * 29
    local seed = tostring(contextId or "") .. ":" .. tostring(eventId or "")
    for index = 1, #seed do
        hash = (hash * 33 + string.byte(seed, index)) % 10007
    end
    return hash % 13
end

local function IndexCompletedHistory(state)
    state.npcEventLastCompletedMonths = state.npcEventLastCompletedMonths or {}
    local completedMonths = state.npcEventLastCompletedMonths
    local history = state.history or {}
    local indexedThrough = math.max(0, math.min(
        tonumber(state.npcEventHistoryIndexedThrough) or 0,
        #history
    ))
    for index = indexedThrough + 1, #history do
        local ledger = history[index]
        local eventId = ledger.responseEvent and ledger.responseEvent.id
        if eventId and ledger.selectedChoiceId then
            local completedMonth = AbsoluteMonth(ledger)
            if not completedMonths[eventId]
                or completedMonth > completedMonths[eventId] then
                completedMonths[eventId] = completedMonth
            end
        end
    end
    state.npcEventHistoryIndexedThrough = #history
    return completedMonths
end

function NpcEventService.EnsureHistoryIndex(state)
    return IndexCompletedHistory(state)
end

local function LastCompletedMonth(state, eventId)
    return IndexCompletedHistory(state)[eventId]
end

local function PassesStableChance(state, event, contextId)
    local now = CurrentMonth(state)
    local chancePercent = event.chancePercent
    if not chancePercent then return true end
    local hash = now * 97
    local seed = tostring(contextId or "") .. ":" .. tostring(event.id or "")
    for index = 1, #seed do
        hash = (hash * 33 + string.byte(seed, index)) % 10007
    end
    return (hash % 100) + 1 <= math.max(0, math.min(100, chancePercent))
end

local function PassesRepeatSchedule(state, event, contextId)
    if event.repeatable ~= true then return true end
    local now = CurrentMonth(state)
    local lastMonth = LastCompletedMonth(state, event.id)
    local cooldownMonths = event.cooldownMonths
    if cooldownMonths == nil then cooldownMonths = DEFAULT_REPEAT_COOLDOWN_MONTHS end
    if lastMonth and now - lastMonth < cooldownMonths then return false end
    return PassesStableChance(state, event, contextId)
end

local function RotationPoolState(state, poolId)
    state.npcEventRotationPools = state.npcEventRotationPools or {}
    state.npcEventRotationPools[poolId] = state.npcEventRotationPools[poolId] or {
        usedEventIds = {},
        cycle = 1,
    }
    return state.npcEventRotationPools[poolId]
end

local function RotationEventAvailable(state, event)
    if not event.rotationPoolId then return true end
    local pool = RotationPoolState(state, event.rotationPoolId)
    local configured = ROTATION_EVENTS_BY_POOL[event.rotationPoolId] or {}
    local allUsed = #configured > 0
    for _, configuredEvent in ipairs(configured) do
        if not pool.usedEventIds[configuredEvent.id] then
            allUsed = false
            break
        end
    end
    if allUsed then
        pool.usedEventIds = {}
        pool.cycle = (pool.cycle or 1) + 1
    end
    return pool.usedEventIds[event.id] ~= true
end

local function MonthsSinceGlobalEvent(state, eventId)
    local now = state.time and (state.time.absoluteMonth or state.time.month) or 1
    local completedMonth = LastCompletedMonth(state, eventId)
    return completedMonth and math.max(0, now - completedMonth) or nil
end

local function FormerLoverAccessAllowed(state, event)
    local currentMonth = state.time and (state.time.absoluteMonth or state.time.month) or 0
    local hasActiveFormer = false
    local hasInactiveFormer = false
    for _, npcId in ipairs(event.npcIds or {}) do
        local npcState = NpcRelationshipService.EnsureState(state, npcId)
        if npcState and npcState.relationshipResult == "FORMER_LOVER" then
            if npcState.isActive == false then
                hasInactiveFormer = true
                if event.postExitEvent ~= true then return false end
            else
                hasActiveFormer = true
                if event.formerLoverEvent ~= true then return false end
                if event.formerLoverStage
                    and npcState.formerLoverStage ~= event.formerLoverStage then return false end
                local cooldown = event.formerLoverCooldownMonths or 0
                if npcState.lastFormerLoverEventMonth
                    and currentMonth - npcState.lastFormerLoverEventMonth < cooldown then
                    return false
                end
                if not NpcEncounterService.PassesFormerLoverEncounterRoll(state, npcId) then
                    return false
                end
            end
        end
    end
    if event.formerLoverEvent == true and not hasActiveFormer then return false end
    if event.postExitEvent == true and not hasInactiveFormer then return false end
    return true
end

local function ConditionsMet(state, event)
    local conditions = event.conditions or {}
    if conditions.requiredBodyAgentGuideCompleted
        and not BodyAgentService.HasCompletedGuide(state) then return false end
    if conditions.requiredBodyAgentReader
        and not BodyAgentService.CanReadThoughts(
            state, conditions.requiredBodyAgentReader
        ) then return false end
    if conditions.requiredTrainingLocationCondition
        and not TrainingLocationService.CanPromptUnlock(
            state, conditions.requiredTrainingLocationCondition
        ) then return false end
    if conditions.requiredLocationHandledVisits then
        local requirement = conditions.requiredLocationHandledVisits
        if TrainingLocationService.HandledVisitCount(state, requirement.locationId)
            < (requirement.count or 1) then return false end
    end
    local identityCategory = state.identity and state.identity.category or state.occupation
    if conditions.requiredIdentityCategories then
        local matched = false
        for _, category in ipairs(conditions.requiredIdentityCategories) do
            if category == identityCategory then matched = true break end
        end
        if not matched then return false end
    end
    for _, category in ipairs(conditions.excludedIdentityCategories or {}) do
        if category == identityCategory then return false end
    end
    local npcState = PrimaryState(state, event)
    if not npcState then return false end
    local noContactUntil = npcState.revealedFlags
        and npcState.revealedFlags.no_contact_until_month
    local currentMonth = state.time and (state.time.absoluteMonth or state.time.month) or 0
    if type(noContactUntil) == "number" and currentMonth < noContactUntil then return false end
    if not event.ignoreLocationAvailability
        and (npcState.permanentlyGone or npcState.temporarilyUnavailable) then return false end
    if conditions.introCompleted ~= nil
        and npcState.introCompleted ~= conditions.introCompleted then return false end
    for _, npcId in ipairs(conditions.requiredIntroducedNpcIds or {}) do
        local requiredState = NpcRelationshipService.EnsureState(state, npcId)
        if not requiredState or not requiredState.introCompleted then return false end
    end
    for _, npcId in ipairs(conditions.requiredAvailableNpcIds or {}) do
        local requiredState = NpcRelationshipService.EnsureState(state, npcId)
        if not requiredState or requiredState.isActive == false
            or requiredState.permanentlyGone or requiredState.temporarilyUnavailable then
            return false
        end
    end
    for _, npcId in ipairs(conditions.requiredUnintroducedNpcIds or {}) do
        local requiredState = NpcRelationshipService.EnsureState(state, npcId)
        if not requiredState or requiredState.introCompleted then return false end
    end
    for _, eventId in ipairs(conditions.requiredGlobalEvents or {}) do
        if not state.npcCompletedEvents or not state.npcCompletedEvents[eventId] then return false end
    end
    if conditions.requiredAnyGlobalEvents then
        local found = false
        for _, eventId in ipairs(conditions.requiredAnyGlobalEvents) do
            if state.npcCompletedEvents and state.npcCompletedEvents[eventId] then
                found = true
                break
            end
        end
        if not found then return false end
    end
    if conditions.minMonthsSinceGlobalEvent then
        local requirement = conditions.minMonthsSinceGlobalEvent
        local elapsed = MonthsSinceGlobalEvent(state, requirement.eventId)
        if elapsed == nil or elapsed < (requirement.months or 0) then return false end
    end
    if conditions.noActiveAnomalies and next(state.activeAnomalies or {}) then return false end
    if conditions.minMonthsSinceNpcFlag then
        local requirement = conditions.minMonthsSinceNpcFlag
        local recorded = npcState.revealedFlags and npcState.revealedFlags[requirement.key]
        if type(recorded) ~= "number"
            or currentMonth - recorded < (requirement.months or 0) then return false end
    end
    if conditions.minMonthsSinceAnyGlobalEvent then
        local requirement = conditions.minMonthsSinceAnyGlobalEvent
        local eligible = false
        for _, eventId in ipairs(requirement.eventIds or {}) do
            local elapsed = MonthsSinceGlobalEvent(state, eventId)
            if elapsed ~= nil and elapsed >= (requirement.months or 0) then
                eligible = true
                break
            end
        end
        if not eligible then return false end
    end
    if conditions.minMonthsSinceIntroduction then
        local introducedMonth = npcState.introducedMonth
        local currentMonth = state.time and (state.time.absoluteMonth or state.time.month) or 0
        if not introducedMonth
            or currentMonth - introducedMonth < conditions.minMonthsSinceIntroduction then
            return false
        end
    end
    if conditions.minMonthsSinceLastSeen
        and (npcState.monthsSinceLastSeen or 0) < conditions.minMonthsSinceLastSeen then
        return false
    end
    if event.type ~= "INTRO" and event.foreshadowOnly ~= true then
        for _, npcId in ipairs(event.npcIds or {}) do
            local participantState = NpcRelationshipService.EnsureState(state, npcId)
            local introducedByThisEvent = event.awarenessReveals
                and event.awarenessReveals[npcId] ~= nil
            if not participantState
                or (not participantState.introCompleted and not introducedByThisEvent) then
                return false
            end
        end
    end
    if not FormerLoverAccessAllowed(state, event) then return false end
    if conditions.discoveredNpc and not npcState.discovered then return false end
    if npcState.trust < (conditions.minTrust or -100) then return false end
    if (npcState.interactionCount or 0) < (conditions.minInteractions or 0) then return false end
    if conditions.maxTrust and npcState.trust > conditions.maxTrust then return false end
    if npcState.storyStage < (conditions.minStoryStage or 0) then return false end
    if conditions.requiredCurrentState and npcState.currentState ~= conditions.requiredCurrentState then return false end
    if conditions.requiredRelationshipResult
        and npcState.relationshipResult ~= conditions.requiredRelationshipResult then return false end
    if conditions.requiredAnyRelationshipResults then
        local matched = false
        for _, result in ipairs(conditions.requiredAnyRelationshipResults) do
            if npcState.relationshipResult == result then matched = true break end
        end
        if not matched then return false end
    end
    if conditions.requiredNoRelationshipResult and npcState.relationshipResult ~= nil then return false end
    if conditions.noActiveLover then
        for npcId in pairs(state.npcStates or state.npcRelations or {}) do
            local other = NpcRelationshipService.EnsureState(state, npcId)
            if other and other.relationshipResult == "LOVER" and other.isActive ~= false then
                return false
            end
        end
    end
    for npcId, result in pairs(conditions.requiredNpcRelationshipResults or {}) do
        local requiredState = NpcRelationshipService.EnsureState(state, npcId)
        if not requiredState or requiredState.relationshipResult ~= result then return false end
    end
    for flag, expected in pairs(conditions.requiredFlags or {}) do
        if npcState.revealedFlags[flag] ~= expected then return false end
    end
    for flag, excluded in pairs(conditions.excludedFlags or {}) do
        if excluded and npcState.revealedFlags[flag] == true then return false end
    end
    local enhancement = state.enhancementSystem or {}
    if conditions.requiredEnhancementUnlocked
        and enhancement.hiddenVendingUnlocked ~= true then return false end
    if conditions.minEnhancementUses
        and (enhancement.mysteryDrugUses or 0) < conditions.minEnhancementUses then return false end
    if conditions.maxEnhancementUses
        and (enhancement.mysteryDrugUses or 0) > conditions.maxEnhancementUses then return false end
    if conditions.minMonthsSinceEnhancementUnlock then
        local currentMonth = state.time and (state.time.absoluteMonth or state.time.month) or 0
        if not enhancement.unlockedMonth
            or currentMonth - enhancement.unlockedMonth < conditions.minMonthsSinceEnhancementUnlock then
            return false
        end
    end
    local live = state.liveState or {}
    if conditions.healthAtLeast and (live.health or 0) < conditions.healthAtLeast then return false end
    if conditions.healthAtMost and (live.health or 0) > conditions.healthAtMost then return false end
    if conditions.energyAtLeast and (live.energy or 0) < conditions.energyAtLeast then return false end
    if conditions.stressAtMost and (live.stress or 100) > conditions.stressAtMost then return false end
    if conditions.anomalyLevelAtLeast then
        local found = false
        for _, anomaly in pairs(state.activeAnomalies or {}) do
            if (anomaly.level or 1) >= conditions.anomalyLevelAtLeast then
                found = true
                break
            end
        end
        if not found then return false end
    end
    for _, requiredId in ipairs(conditions.requiredEvents or {}) do
        if not npcState.completedEvents[requiredId] then return false end
    end
    if conditions.requiredAnyEvents then
        local found = false
        for _, requiredId in ipairs(conditions.requiredAnyEvents) do
            if npcState.completedEvents[requiredId] then found = true break end
        end
        if not found then return false end
    end
    for _, excludedId in ipairs(conditions.excludedEvents or {}) do
        if npcState.completedEvents[excludedId] then return false end
    end
    if not event.systemTriggered and not event.ignoreLocationAvailability
        and event.locationIds and #event.locationIds > 0 then
        local primaryCanAppear = false
        for _, locationId in ipairs(event.locationIds) do
            if NpcEncounterService.CanAppear(state, event.npcIds[1], locationId) then
                primaryCanAppear = true
                break
            end
        end
        if not primaryCanAppear then return false end
    end
    if event.type == "CROSS" and not event.ignoreLocationAvailability then
        local locationId = event.locationIds and event.locationIds[1]
        for _, npcId in ipairs(event.npcIds or {}) do
            if not NpcEncounterService.CanAppear(state, npcId, locationId) then return false end
        end
    end
    local guaranteed = event.guaranteedFromMonth
        and CurrentMonth(state) >= event.guaranteedFromMonth
    if event.systemTriggered == true and event.repeatable ~= true and not guaranteed
        and event.chancePercent and not IsPending(state, event)
        and not PassesStableChance(state, event, "system") then return false end
    return true
end


function NpcEventService.SelectSystemEvent(state)
    NpcEventService.QueueDueEvents(state)
    local now = state.time and (state.time.absoluteMonth or state.time.month) or 1
    local candidates = {}
    for _, event in ipairs(SYSTEM_EVENTS) do
        local earliest = event.earliestMonth or event.preferredMonth or 1
        local expire = event.expireMonth or 2400
        local pendingOrIntro = event.type == "INTRO" or event.repeatable == true
            or event.systemFlavour == true
            or IsPending(state, event)
        local pending = IsPending(state, event)
        local conditionsSatisfied = ConditionsMet(state, event)
            or (pending and event.retainPendingWhenConditionsChange == true)
        if now >= earliest and now <= expire
            and pendingOrIntro
            and not IsCompleted(state, event)
            and conditionsSatisfied
            and PassesRepeatSchedule(state, event, "system") then
            local preferred = event.preferredMonth or earliest
            -- Repeatable flavour events should remain lightweight even in late
            -- saves; only unresolved one-time events gain overdue urgency.
            local urgency = event.repeatable and 0 or math.max(0, now - preferred) * 8
            table.insert(candidates, {
                event = event,
                score = (event.priority or 0) + urgency,
            })
        end
    end
    table.sort(candidates, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.event.id < b.event.id
    end)
    return candidates[1] and candidates[1].event or nil
end

IsCompleted = function(state, event)
    if state.npcCompletedEvents and state.npcCompletedEvents[event.id] then return true end
    for _, npcId in ipairs(event.npcIds or {}) do
        local npcState = NpcRelationshipService.EnsureState(state, npcId)
        if npcState and npcState.completedEvents[event.id] then return true end
    end
    return false
end

IsPending = function(state, event)
    for _, npcId in ipairs(event.npcIds or {}) do
        local npcState = NpcRelationshipService.EnsureState(state, npcId)
        if npcState and npcState.pendingEvents[event.id] then return true end
    end
    return false
end

local function EventHasLocation(event, locationId)
    if not locationId then return true end
    for _, configuredLocationId in ipairs(event.locationIds or {}) do
        if configuredLocationId == locationId then return true end
    end
    return false
end

local function EnsureIntroductionSchedule(state)
    state.npcIntroductionSchedule = state.npcIntroductionSchedule or {
        eligibleMonths = 0,
        cooldownMonths = 2,
        pityMonths = 4,
        chancePercent = 35,
    }
    local schedule = state.npcIntroductionSchedule
    schedule.eligibleMonths = schedule.eligibleMonths or 0
    schedule.cooldownMonths = schedule.cooldownMonths or 2
    schedule.pityMonths = schedule.pityMonths or 4
    schedule.chancePercent = schedule.chancePercent or 35
    return schedule
end

local function IntroducedNpcCount(state)
    local count = 0
    for _, npcState in pairs(state.npcStates or state.npcRelations or {}) do
        if npcState.introCompleted and not npcState.permanentlyGone then count = count + 1 end
    end
    return count
end

local function HasMidStageNpc(state)
    for _, npcState in pairs(state.npcStates or state.npcRelations or {}) do
        if npcState.introCompleted and not npcState.permanentlyGone
            and ((npcState.interactionCount or 0) >= 3
                or (npcState.trust or 0) >= 15
                or (npcState.storyStage or 0) >= 1) then
            return true
        end
    end
    return false
end

local function IsLinkedIntroduction(state, event)
    if event.linkedIntroduction == true then return true end
    if #(event.npcIds or {}) < 2 then return false end
    local primary = NpcRelationshipService.EnsureState(state, event.npcIds[1])
    if not primary or not primary.introCompleted then return false end
    for index = 2, #(event.npcIds or {}) do
        local participant = NpcRelationshipService.EnsureState(state, event.npcIds[index])
        if participant and not participant.introCompleted then return true end
    end
    return false
end

local function SelectIntroductionEvent(state, locationId)
    local now = state.time and (state.time.absoluteMonth or state.time.month) or 1
    local schedule = EnsureIntroductionSchedule(state)
    local available = {}
    for _, event in ipairs(INTRO_EVENTS_BY_LOCATION[locationId] or {}) do
        local earliest = event.earliestMonth or event.preferredMonth or 1
        local expire = event.expireMonth or math.huge
        if event.trigger ~= "LOCATION_VISIT"
            and now >= earliest and now <= expire
            and EventHasLocation(event, locationId)
            and not IsCompleted(state, event)
            and ConditionsMet(state, event) then
            table.insert(available, event)
        end
    end
    if #available == 0 then
        schedule.pendingIntroEventId = nil
        return nil
    end
    table.sort(available, function(a, b) return (a.priority or 0) > (b.priority or 0) end)
    for _, event in ipairs(available) do
        if event.id == schedule.pendingIntroEventId then
            event.schedulerPriorityAdjustment = 18
            return event
        end
    end

    local introducedCount = IntroducedNpcCount(state)
    if introducedCount == 0 then
        local openingCandidates = {}
        for _, event in ipairs(available) do
            if event.openingCandidate == true then
                table.insert(openingCandidates, event)
            end
        end
        if #openingCandidates == 0 then return nil end
        local selected = openingCandidates[math.random(1, #openingCandidates)]
        schedule.pendingIntroEventId = selected.id
        selected.schedulerPriorityAdjustment = 40
        return selected
    end
    for _, event in ipairs(available) do
        if IsLinkedIntroduction(state, event) then
            schedule.pendingIntroEventId = event.id
            event.schedulerPriorityAdjustment = 28
            return event
        end
    end
    if not HasMidStageNpc(state) then
        local filtered = {}
        for _, event in ipairs(available) do
            if event.bypassMidStageGate == true then table.insert(filtered, event) end
        end
        available = filtered
        if #available == 0 then return nil end
    end
    if schedule.lastIntroMonth
        and now - schedule.lastIntroMonth <= schedule.cooldownMonths then return nil end

    if schedule.lastEligibilityMonth ~= now then
        schedule.lastEligibilityMonth = now
        schedule.eligibleMonths = schedule.eligibleMonths + 1
        schedule.lastRoll = math.random(1, 100)
    end
    local unlocked = schedule.eligibleMonths >= schedule.pityMonths
        or (schedule.lastRoll or 100) <= schedule.chancePercent
    if not unlocked then return nil end
    schedule.pendingIntroEventId = available[1].id
    available[1].schedulerPriorityAdjustment = 8
    return available[1]
end

local function SelectLocationVisitFromIndex(state, locationId, index, predicate)
    local now = state.time and (state.time.absoluteMonth or state.time.month) or 1
    local candidates = {}
    for _, event in ipairs(index[locationId] or {}) do
        local earliest = event.earliestMonth or event.preferredMonth or 1
        local expire = event.expireMonth or math.huge
        if event.trigger == "LOCATION_VISIT"
            and now >= earliest and now <= expire
            and EventHasLocation(event, locationId)
            and ConditionsMet(state, event)
            and (event.repeatable or not IsCompleted(state, event))
            and PassesRepeatSchedule(state, event, locationId)
            and (not predicate or predicate(event)) then
            table.insert(candidates, event)
        end
    end
    table.sort(candidates, function(a, b)
        local aPriority = math.floor(((a.priority or 0) * 20 + 24)
            * NpcInterestService.EventWeightMultiplier(state, a) + 0.5)
            + StableSelectionJitter(a.id, now, locationId)
        local bPriority = math.floor(((b.priority or 0) * 20 + 24)
            * NpcInterestService.EventWeightMultiplier(state, b) + 0.5)
            + StableSelectionJitter(b.id, now, locationId)
        if aPriority ~= bPriority then return aPriority > bPriority end
        local aStage = a.storyStage or 0
        local bStage = b.storyStage or 0
        if aStage ~= bStage then return aStage < bStage end
        return a.id < b.id
    end)
    return candidates[1]
end

function NpcEventService.SelectLocationVisitFeatured(state, locationId)
    return SelectLocationVisitFromIndex(
        state, locationId, LOCATION_VISIT_STORY_BY_LOCATION,
        function(event) return event.venueFeaturedEvent == true end
    )
end

function NpcEventService.SelectLocationVisitCross(state, locationId)
    local schedule = state.npcSchedule or {}
    if schedule.lastLocationVisitEventType == "CROSS" then return nil end
    return SelectLocationVisitFromIndex(
        state, locationId, LOCATION_VISIT_STORY_BY_LOCATION,
        function(event)
            return event.type == "CROSS" and event.venueFeaturedEvent ~= true
        end
    )
end

function NpcEventService.SelectLocationVisitPersonal(state, locationId)
    return SelectLocationVisitFromIndex(
        state, locationId, LOCATION_VISIT_STORY_BY_LOCATION,
        function(event)
            return event.type == "STORY" and event.storyStage ~= nil
                and event.eventType ~= "NPC_RELATIONSHIP"
                and event.venueFeaturedEvent ~= true
        end
    )
end

function NpcEventService.SelectLocationVisitDeep(state, locationId)
    return SelectLocationVisitFromIndex(
        state, locationId, LOCATION_VISIT_STORY_BY_LOCATION,
        function(event) return event.type == "DEEP" end
    )
end

function NpcEventService.SelectLocationVisitRelationship(state, locationId)
    return SelectLocationVisitFromIndex(
        state, locationId, LOCATION_VISIT_STORY_BY_LOCATION,
        function(event)
            return event.eventType == "NPC_RELATIONSHIP"
                and event.type ~= "DEEP" and event.type ~= "CROSS"
        end,
        true
    )
end

function NpcEventService.SelectLocationVisitOneTime(state, locationId)
    return SelectLocationVisitFromIndex(
        state, locationId, LOCATION_VISIT_STORY_BY_LOCATION,
        function(event)
            return event.type ~= "CROSS" and event.venueFeaturedEvent ~= true
        end
    )
end

function NpcEventService.SelectLocationVisitStory(state, locationId)
    return SelectLocationVisitFromIndex(state, locationId, LOCATION_VISIT_STORY_BY_LOCATION)
end

function NpcEventService.SelectLocationVisitRepeat(state, locationId)
    return SelectLocationVisitFromIndex(state, locationId, LOCATION_VISIT_REPEAT_BY_LOCATION)
end

function NpcEventService.SelectFocusedStoryEvent(state, locationId)
    if not NpcInterestService.IsGuaranteeDue(state) then return nil end
    local npcId = NpcInterestService.SelectedNpcId(state)
    local candidates = StoryCandidates(state, locationId, npcId)
    local event = candidates[1] and candidates[1].event or nil
    if event then
        NpcInterestService.ReserveAuthoredEvent(
            state, event.id, event.locationIds and event.locationIds[1] or locationId
        )
    end
    return event
end

local function FocusedLocationEvent(state, locationId, npcId)
    local function IsFocused(event)
        return EventContainsNpc(event, npcId)
    end
    return SelectLocationVisitFromIndex(
        state, locationId, LOCATION_VISIT_STORY_BY_LOCATION,
        function(event) return IsFocused(event) and event.venueFeaturedEvent == true end
    ), 4
end

function NpcEventService.ReserveFocusedLocationEvent(state)
    if not NpcInterestService.IsGuaranteeDue(state) then return nil end
    local npcId = NpcInterestService.SelectedNpcId(state)
    local candidates = {}
    for _, locationId in ipairs(TrainingLocationService.LocationIds or {}) do
        if TrainingLocationService.IsUnlocked(state, locationId) then
            local event, rank = FocusedLocationEvent(state, locationId, npcId)
            if not event then
                event = SelectLocationVisitFromIndex(
                    state, locationId, LOCATION_VISIT_STORY_BY_LOCATION,
                    function(item)
                        return EventContainsNpc(item, npcId)
                            and item.type == "CROSS" and item.venueFeaturedEvent ~= true
                    end
                )
                rank = 3
            end
            if not event then
                event = SelectLocationVisitFromIndex(
                    state, locationId, LOCATION_VISIT_STORY_BY_LOCATION,
                    function(item)
                        return EventContainsNpc(item, npcId)
                            and item.type ~= "CROSS" and item.venueFeaturedEvent ~= true
                    end
                )
                rank = 2
            end
            if not event then
                event = SelectLocationVisitFromIndex(
                    state, locationId, LOCATION_VISIT_REPEAT_BY_LOCATION,
                    function(item) return EventContainsNpc(item, npcId) end
                )
                rank = 1
            end
            if event then
                table.insert(candidates, {
                    event = event,
                    locationId = locationId,
                    rank = rank,
                })
            end
        end
    end
    table.sort(candidates, function(a, b)
        if a.rank ~= b.rank then return a.rank > b.rank end
        if (a.event.priority or 0) ~= (b.event.priority or 0) then
            return (a.event.priority or 0) > (b.event.priority or 0)
        end
        return a.event.id < b.event.id
    end)
    local selected = candidates[1]
    if not selected then return nil end
    NpcInterestService.ReserveAuthoredEvent(
        state, selected.event.id, selected.locationId
    )
    return selected.event
end

function NpcEventService.SelectReservedInterestLocationEvent(state, locationId)
    if not NpcInterestService.IsGuaranteeDue(state)
        or NpcInterestService.ReservedAuthoredLocationId(state) ~= locationId then
        return nil
    end
    local eventId = NpcInterestService.ReservedAuthoredEventId(state)
    local event = eventId and EVENTS_BY_ID[eventId] or nil
    if not event or event.trigger ~= "LOCATION_VISIT"
        or not EventHasLocation(event, locationId)
        or IsCompleted(state, event) or not ConditionsMet(state, event)
        or not PassesRepeatSchedule(state, event, locationId) then
        NpcInterestService.ClearAuthoredReservation(state)
        return nil
    end
    return event
end

function NpcEventService.SelectLocationVisitIntro(state, locationId)
    local now = state.time and (state.time.absoluteMonth or state.time.month) or 1
    local candidates = {}
    for _, event in ipairs(INTRO_EVENTS_BY_LOCATION[locationId] or {}) do
        local earliest = event.earliestMonth or event.preferredMonth or 1
        local expire = event.expireMonth or math.huge
        if event.trigger == "LOCATION_VISIT"
            and now >= earliest and now <= expire
            and not IsCompleted(state, event)
            and ConditionsMet(state, event) then
            table.insert(candidates, event)
        end
    end
    table.sort(candidates, function(a, b)
        if (a.priority or 0) ~= (b.priority or 0) then
            return (a.priority or 0) > (b.priority or 0)
        end
        return a.id < b.id
    end)
    return candidates[1]
end

function NpcEventService.Get(eventId)
    return EVENTS_BY_ID[eventId]
end

local function IndexHasNpc(index, locationId, npcId)
    for _, event in ipairs(index[locationId] or {}) do
        for _, eventNpcId in ipairs(event.npcIds or {}) do
            if eventNpcId == npcId then return true end
        end
    end
    return false
end

function NpcEventService.HasConfiguredLocationContent(npcId, locationId)
    return IndexHasNpc(INTRO_EVENTS_BY_LOCATION, locationId, npcId)
        or IndexHasNpc(LOCATION_VISIT_STORY_BY_LOCATION, locationId, npcId)
        or IndexHasNpc(LOCATION_VISIT_REPEAT_BY_LOCATION, locationId, npcId)
        or IndexHasNpc(FORMER_LOVER_EVENTS_BY_LOCATION, locationId, npcId)
end

function NpcEventService.EventUsesMajorSlot(event)
    return UsesMajorSlotDefinition(event)
end

function NpcEventService.QueueDueEvents(state)
    local now = state.time and (state.time.absoluteMonth or state.time.month) or 0
    state.npcEventQueuedMonths = state.npcEventQueuedMonths or {}
    local queued = {}
    for _, event in ipairs(MAJOR_EVENTS) do
        local alreadyPending = IsPending(state, event)
        local earliest = event.earliestMonth or event.preferredMonth or 1
        local preferred = event.preferredMonth or earliest
        local expire = event.expireMonth or preferred
        local withinFreshWindow = now <= expire
        -- System-triggered events become due when their state conditions are met.
        -- `canDefer = false` means the player cannot postpone the event; it must
        -- not restrict the event to its default preferred month. Otherwise a
        -- forced follow-up unlocked later in the game can never enter the queue.
        local due = now >= earliest
            and (event.systemTriggered == true or event.canDefer or now == preferred)
        if event.systemFlavour ~= true and NpcEventService.EventUsesMajorSlot(event)
            and not IsCompleted(state, event) and (alreadyPending or (due and withinFreshWindow))
            and ConditionsMet(state, event) then
            for _, npcId in ipairs(event.npcIds or {}) do
                NpcRelationshipService.QueuePendingEvent(state, npcId, event.id)
            end
            -- Start overdue urgency only after every condition is genuinely met.
            -- Old saves with boolean pending flags are initialized to the current
            -- month instead of inheriting an artificial "waiting since month 1".
            if not state.npcEventQueuedMonths[event.id] then
                state.npcEventQueuedMonths[event.id] = now
            end
            table.insert(queued, event.id)
        end
    end
    return queued
end

local function RecentNpcRotationPenalty(state, npcId)
    if not npcId then return 0 end
    local now = CurrentMonth(state)
    local appearances = 0
    local appearedLastMonth = false
    for index = #(state.history or {}), 1, -1 do
        local ledger = state.history[index]
        local responseEvent = ledger and ledger.responseEvent
        local age = now - AbsoluteMonth(ledger or {})
        if age > 4 then break end
        if responseEvent and responseEvent.category == "npc"
            and ledger.selectedChoiceId and age >= 1
            and EventContainsNpc(responseEvent, npcId) then
            appearances = appearances + 1
            if age == 1 then appearedLastMonth = true end
        end
    end
    if appearances == 0 then return 0 end
    local penalty = appearances * 18
    if appearedLastMonth then penalty = penalty + 32 end
    if appearances >= 2 then penalty = penalty + (appearances - 1) * 40 end
    return penalty
end

StoryCandidates = function(state, locationId, focusedNpcId)
    NpcEventService.QueueDueEvents(state)
    local now = state.time and (state.time.absoluteMonth or state.time.month) or 0
    local candidates = {}
    for _, event in ipairs(MAJOR_EVENTS_BY_LOCATION[locationId] or MAJOR_EVENTS) do
        if NpcEventService.EventUsesMajorSlot(event)
            and IsPending(state, event) and not IsCompleted(state, event)
            and EventHasLocation(event, locationId)
            and ConditionsMet(state, event)
            and (not focusedNpcId or EventContainsNpc(event, focusedNpcId)) then
            local queuedMonth = state.npcEventQueuedMonths
                and state.npcEventQueuedMonths[event.id] or now
            local expire = event.expireMonth or math.huge
            local urgency = math.max(0, now - queuedMonth) * 10
            if now >= expire then urgency = urgency + 100 end
            local primaryNpcId = event.npcIds and event.npcIds[1] or event.eventNpcId
            local rotationPenalty = RecentNpcRotationPenalty(state, primaryNpcId)
            table.insert(candidates, {
                event = event,
                score = (event.priority or 0) + urgency - rotationPenalty
                    + NpcInterestService.EventScoreBonus(state, event)
                    + StableSelectionJitter(event.id, now, locationId),
                queuedMonth = queuedMonth,
            })
        end
    end
    table.sort(candidates, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        if a.queuedMonth ~= b.queuedMonth then return a.queuedMonth < b.queuedMonth end
        return a.event.id < b.event.id
    end)
    return candidates
end

function NpcEventService.SelectStoryEvent(state, locationId)
    local candidates = StoryCandidates(state, locationId)
    return candidates[1] and candidates[1].event or nil
end


function NpcEventService.SelectFocusedMonthlyEvent(state, locationId, allowVenueReservation)
    if NpcInterestService.IsGuaranteeDue(state) then
        NpcInterestService.ClearAuthoredReservation(state)
        local focusedStory = NpcEventService.SelectFocusedStoryEvent(state, locationId)
        if focusedStory then return focusedStory end
        local focusedRotation = NpcEventService.SelectLocationEvent(state, locationId, {
            allowMajor = false,
            focusedNpcId = NpcInterestService.SelectedNpcId(state),
            relationshipPostOnly = true,
        })
        if focusedRotation then return focusedRotation end
        if allowVenueReservation ~= false then
            NpcEventService.ReserveFocusedLocationEvent(state)
        end
    end
    return nil
end

function NpcEventService.SelectMonthlyEvent(state, locationId)
    local focused = NpcEventService.SelectFocusedMonthlyEvent(state, locationId, true)
    if focused then return focused end
    local introduction = SelectIntroductionEvent(state, locationId)
    if introduction then return introduction end
    local bodyEcho = NpcEventService.SelectBodyEchoEvent(state, locationId)
    if bodyEcho then return bodyEcho end
    local story = NpcEventService.SelectStoryEvent(state, locationId)
    if story then return story end
    local formerLoverEvent = NpcEventService.SelectFormerLoverEvent(
        state, locationId, { monthly = true }
    )
    if formerLoverEvent then return formerLoverEvent end
    return NpcEventService.SelectLocationEvent(state, locationId, { allowMajor = false })
end

function NpcEventService.SelectBodyEchoEvent(state, locationId)
    local event = BodyEchoService.SelectEvent(state, locationId, function(npcId, targetLocationId)
        return NpcEventService.HasConfiguredLocationContent(npcId, targetLocationId)
    end)
    return event
end

function NpcEventService.SelectFormerLoverEvent(state, locationId, options)
    options = options or {}
    local candidates = {}
    for _, event in ipairs(FORMER_LOVER_EVENTS_BY_LOCATION[locationId] or {}) do
        local triggerMatched = options.locationVisit == true
            and event.trigger == "LOCATION_VISIT"
            or options.locationVisit ~= true and event.trigger ~= "LOCATION_VISIT"
        local monthlyRepeatAlreadyShown = options.monthly == true
            and event.repeatable == true
            and LastCompletedMonth(state, event.id) ~= nil
        if triggerMatched and not monthlyRepeatAlreadyShown
            and (event.repeatable or not IsCompleted(state, event))
            and PassesRepeatSchedule(state, event, locationId)
            and ConditionsMet(state, event) then
            table.insert(candidates, event)
        end
    end
    if #candidates == 0 then return nil end
    table.sort(candidates, function(a, b)
        if (a.priority or 0) ~= (b.priority or 0) then
            return (a.priority or 0) > (b.priority or 0)
        end
        return a.id < b.id
    end)
    local now = state.time and (state.time.absoluteMonth or state.time.month) or 0
    local hash = now * 17
    for index = 1, #(locationId or "") do
        hash = (hash * 33 + string.byte(locationId, index)) % 9973
    end
    return candidates[(hash % #candidates) + 1]
end

function NpcEventService.SelectLocationEvent(state, locationId, options)
    options = options or {}
    local now = CurrentMonth(state)
    local candidates = {}
    local source = options.allowMajor == true and NpcEventData.Events
        or (MINOR_EVENTS_BY_LOCATION[locationId] or {})
    for _, event in ipairs(source) do
        local locationMatched = EventHasLocation(event, locationId)
        local majorAllowed = options.allowMajor == true or not NpcEventService.EventUsesMajorSlot(event)
        local focusMatched = not options.focusedNpcId
            or EventContainsNpc(event, options.focusedNpcId)
        local postMatched = not options.relationshipPostOnly
            or event.relationshipPostRotation == true
        if locationMatched and majorAllowed and focusMatched and postMatched
            and ConditionsMet(state, event)
            and (event.repeatable or not IsCompleted(state, event))
            -- The ordinary monthly card is authored dialogue, not a grindable
            -- location interaction. Legacy repeatable flavour text remains
            -- one-time here; explicit relationship rotation pools may cycle.
            and (event.relationshipPostRotation == true
                or event.repeatable ~= true or LastCompletedMonth(state, event.id) == nil)
            and RotationEventAvailable(state, event)
            and PassesRepeatSchedule(state, event, locationId) then
            table.insert(candidates, event)
        end
    end
    table.sort(candidates, function(a, b)
        local typePriority = { INTRO = 5, STORY = 4, DEEP = 4, FINAL = 4, CROSS = 3, COMMON = 2 }
        local aScore = (typePriority[a.type] or 0) * 1000
            + math.floor(((a.priority or 0) * 20 + 24)
                * NpcInterestService.EventWeightMultiplier(state, a) + 0.5)
            + StableSelectionJitter(a.id, now, locationId)
        local bScore = (typePriority[b.type] or 0) * 1000
            + math.floor(((b.priority or 0) * 20 + 24)
                * NpcInterestService.EventWeightMultiplier(state, b) + 0.5)
            + StableSelectionJitter(b.id, now, locationId)
        if aScore ~= bScore then return aScore > bScore end
        return a.id < b.id
    end)
    return candidates[1]
end

function NpcEventService.SelectIntroEvent(state, npcId, locationId)
    local now = state.time and (state.time.absoluteMonth or state.time.month) or 1
    for _, event in ipairs(INTRO_EVENTS_BY_NPC_LOCATION[npcId .. "@" .. locationId] or {}) do
        local earliest = event.earliestMonth or event.preferredMonth or 1
        local expire = event.expireMonth or math.huge
        if now >= earliest and now <= expire
            and not IsCompleted(state, event) and ConditionsMet(state, event) then
            return event
        end
    end
    return nil
end

function NpcEventService.ResolveEvent(state, event, choice)
    if not event or not event.npcIds then return end
    if event.trigger == "LOCATION_VISIT" then
        state.npcSchedule = state.npcSchedule or {}
        state.npcSchedule.lastLocationVisitEventType = event.type
    end
    state.npcCompletedEvents = state.npcCompletedEvents or {}
    local deferCompletion = choice and choice.deferEventCompletion == true
    state.npcEventLastCompletedMonths = state.npcEventLastCompletedMonths or {}
    if not deferCompletion then
        state.npcEventLastCompletedMonths[event.id] = CurrentMonth(state)
        if state.npcEventQueuedMonths then state.npcEventQueuedMonths[event.id] = nil end
        if event.rotationPoolId then
            local pool = RotationPoolState(state, event.rotationPoolId)
            pool.usedEventIds[event.id] = true
            pool.lastEventId = event.id
            pool.lastCompletedMonth = CurrentMonth(state)
        end
    end
    if not event.repeatable and not deferCompletion then state.npcCompletedEvents[event.id] = true end
    if event.bodyEchoReaction then
        for _, npcId in ipairs(event.npcIds) do
            local npcState = NpcRelationshipService.EnsureState(state, npcId)
            if npcState then
                npcState.lastSeenMonth = CurrentMonth(state)
                npcState.monthsSinceLastSeen = 0
            end
        end
        BodyEchoService.Resolve(state, event)
        NpcEventService.QueueDueEvents(state)
        return
    end
    for _, npcId in ipairs(event.foreshadowOnly and {} or event.npcIds) do
        if event.type == "INTRO" then
            NpcRelationshipService.CompleteIntroduction(state, npcId)
        end
        local npcState
        if event.formerLoverEvent == true then
            npcState = NpcRelationshipService.RecordEncounter(state, npcId)
        else
            npcState = NpcRelationshipService.RecordInteraction(state, npcId, {
                count = 1, checkEventUnlocks = false,
            })
        end
        if not event.repeatable and not deferCompletion then
            NpcRelationshipService.MarkEventCompleted(state, npcId, event.id, event.storyStage)
        end
        if npcState then
            for flag, value in pairs(event.revealedFlags or {}) do
                npcState.revealedFlags[flag] = value
            end
            if event.formerLoverEvent ~= true then
                NpcRelationshipService.RefreshRelationshipStage(state, npcId)
            end
            if event.formerLoverEvent == true
                and npcState.relationshipResult == "FORMER_LOVER" then
                npcState.lastFormerLoverEventMonth = state.time
                    and (state.time.absoluteMonth or state.time.month) or 0
            end
        end
    end
    if event.type == "INTRO" then
        local schedule = EnsureIntroductionSchedule(state)
        schedule.lastIntroMonth = state.time and (state.time.absoluteMonth or state.time.month) or 1
        schedule.lastIntroEventId = event.id
        schedule.pendingIntroEventId = nil
        schedule.eligibleMonths = 0
        schedule.lastEligibilityMonth = nil
        schedule.lastRoll = nil
    end
    NpcEventReviewService.Record(state, event, choice)
    TrainingLocationService.CheckConditions(state)
    NpcEventService.QueueDueEvents(state)
    NpcInterestService.MarkAuthoredEventFulfilled(
        state, event, event.locationId or (event.locationIds and event.locationIds[1])
    )
end

NpcEventService.queueDueEvents = NpcEventService.QueueDueEvents
NpcEventService.selectStoryEvent = NpcEventService.SelectStoryEvent
NpcEventService.selectMonthlyEvent = NpcEventService.SelectMonthlyEvent
NpcEventService.selectFormerLoverEvent = NpcEventService.SelectFormerLoverEvent
NpcEventService.selectLocationEvent = NpcEventService.SelectLocationEvent
NpcEventService.selectIntroEvent = NpcEventService.SelectIntroEvent
NpcEventService.hasConfiguredLocationContent = NpcEventService.HasConfiguredLocationContent
NpcEventService.selectSystemEvent = NpcEventService.SelectSystemEvent
NpcEventService.resolveEvent = NpcEventService.ResolveEvent

return NpcEventService
