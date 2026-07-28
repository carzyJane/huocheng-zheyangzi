local MajorEventScheduler = {}

local MIN_WORLD_STATUS_MAJOR_GAP = 2

local SOURCE_DEFAULT_PRIORITY = {
    npc = 60,
    life = 55,
    career = 55,
    body = 45,
    random = 40,
    annual = 70,
}

local function CurrentMonth(state)
    return state.time and (state.time.absoluteMonth or state.time.month) or 1
end

local function EventSource(event)
    local source = event and (event.source or event.category) or "random"
    source = tostring(source):lower()
    if source == "body_combo" then return "body" end
    if source == "work" then return "career" end
    if source == "daily" or source == "living" then return "life" end
    if source == "physical" or source == "health" then return "body" end
    return source
end

local function Ensure(state)
    state.majorEventScheduler = state.majorEventScheduler or {
        pending = {},
        version = 1,
    }
    state.majorEventScheduler.pending = state.majorEventScheduler.pending or {}
    return state.majorEventScheduler
end

local function StableJitter(eventId, month)
    local hash = month * 17
    for index = 1, #(eventId or "") do
        hash = (hash * 33 + string.byte(eventId, index)) % 9973
    end
    return hash % 13
end

local function RecentSourceStreak(state, source)
    local streak = 0
    for index = #(state.history or {}), 1, -1 do
        local ledger = state.history[index]
        local event = ledger and ledger.responseEvent
        if event and ledger.selectedChoiceId then
            if EventSource(event) ~= source then break end
            streak = streak + 1
            if streak >= 3 then break end
        end
    end
    return streak
end

local function QueueCandidate(state, event)
    if not event or not event.id or event.canDefer == false
        or event.schedulerManagedPending == false then return end
    local source = EventSource(event)
    -- Body events are rerolled from current physical state and should not become
    -- stale paperwork months after the symptom has changed.
    if source == "body" then return end
    local schedule = Ensure(state)
    schedule.pending[event.id] = schedule.pending[event.id] or {
        id = event.id,
        source = source,
        queuedMonth = CurrentMonth(state),
    }
end

function MajorEventScheduler.IsPending(state, eventId)
    return Ensure(state).pending[eventId] ~= nil
end

function MajorEventScheduler.PendingIds(state)
    local result = {}
    for eventId in pairs(Ensure(state).pending) do table.insert(result, eventId) end
    return result
end

function MajorEventScheduler.CancelPending(state, eventId)
    if not eventId then return false end
    local pending = Ensure(state).pending
    if not pending[eventId] then return false end
    pending[eventId] = nil
    return true
end

function MajorEventScheduler.QueueCandidates(state, candidates)
    for _, event in ipairs(candidates or {}) do QueueCandidate(state, event) end
end

function MajorEventScheduler.Select(state, candidates)
    local now = CurrentMonth(state)
    local schedule = Ensure(state)
    local unique, scored = {}, {}
    MajorEventScheduler.QueueCandidates(state, candidates)
    for _, event in ipairs(candidates or {}) do
        if event and event.id and not unique[event.id] then
            unique[event.id] = true
            local source = EventSource(event)
            local pending = schedule.pending[event.id]
            local queueAge = pending and math.max(0, now - (pending.queuedMonth or now)) or 0
            local priority = event.priority or SOURCE_DEFAULT_PRIORITY[source] or 50
            local urgency = queueAge * 9
            if event.expireMonth then
                local remaining = event.expireMonth - now
                if remaining <= 0 then urgency = urgency + 100
                elseif remaining <= 2 then urgency = urgency + (3 - remaining) * 20 end
            end
            if event.handlingPriority == "major" then urgency = urgency + 20 end
            local sourceStreak = RecentSourceStreak(state, source)
            local rotationPenalty = sourceStreak == 0 and 0 or (sourceStreak == 1 and 28 or 55)
            local score = priority + urgency - rotationPenalty
                + StableJitter(event.id, now)
                + (event.schedulerPriorityAdjustment or 0)
            table.insert(scored, {
                event = event,
                score = score,
                source = source,
                queueAge = queueAge,
            })
        end
    end
    table.sort(scored, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        if a.queueAge ~= b.queueAge then return a.queueAge > b.queueAge end
        return a.event.id < b.event.id
    end)
    local selected = scored[1]
    if selected then
        schedule.lastSelection = {
            eventId = selected.event.id,
            source = selected.source,
            month = now,
            score = selected.score,
        }
        print(string.format(
            "[MajorEventScheduler] selected %s source=%s score=%d candidates=%d",
            selected.event.id, selected.source, selected.score, #scored
        ))
        return selected.event
    end
    return nil
end

function MajorEventScheduler.MarkResolved(state, event)
    if not event or not event.id then return end
    local schedule = Ensure(state)
    schedule.pending[event.id] = nil
    schedule.lastResolved = {
        eventId = event.id,
        source = EventSource(event),
        month = CurrentMonth(state),
    }
    if event.isCareerMajorEvent or event.isLifeStatusMajorEvent then
        schedule.lastWorldStatusMajorMonth = CurrentMonth(state)
    end
end

function MajorEventScheduler.WorldStatusMajorReady(state)
    local lastMonth = Ensure(state).lastWorldStatusMajorMonth
    return not lastMonth or CurrentMonth(state) - lastMonth >= MIN_WORLD_STATUS_MAJOR_GAP
end

function MajorEventScheduler.EventSource(event)
    return EventSource(event)
end

MajorEventScheduler.MinWorldStatusMajorGap = MIN_WORLD_STATUS_MAJOR_GAP

return MajorEventScheduler
