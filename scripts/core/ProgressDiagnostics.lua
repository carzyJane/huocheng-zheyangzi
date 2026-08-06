local ProgressDiagnostics = {}

local function Bool(value)
    return value == true and "true" or "false"
end

local function SortedKeys(source, onlyTruthy)
    local result = {}
    for key, value in pairs(source or {}) do
        if not onlyTruthy or value == true then table.insert(result, tostring(key)) end
    end
    table.sort(result)
    return result
end

local function SortedValues(source)
    local result = {}
    for _, value in ipairs(source or {}) do table.insert(result, tostring(value)) end
    table.sort(result)
    return result
end

local function SortedAssignments(source)
    local result = {}
    for key, value in pairs(source or {}) do
        table.insert(result, tostring(key) .. "=" .. tostring(value))
    end
    table.sort(result)
    return result
end

local function Add(lines, formatText, ...)
    table.insert(lines, string.format(formatText, ...))
end

-- Build a strict whitelist snapshot for player-submitted debug logs. Never add
-- free-form save values here: player names, account IDs, authored text, economy,
-- body/health values and arbitrary flags are intentionally excluded.
function ProgressDiagnostics.BuildLines(state, slotId)
    state = state or {}
    local lines = {}
    local time = state.time or {}
    local interest = state.npcInterest or {}
    local ledger = state.currentLedger or {}
    local response = ledger.responseEvent or {}
    Add(lines,
        "[ProgressDiag] begin slot=%02d saveVersion=%s month=%s year=%s selectedNpc=%s responseEvent=%s selectedChoice=%s",
        tonumber(slotId) or 0,
        tostring(state.saveVersion or "nil"),
        tostring(time.absoluteMonth or time.month or "nil"),
        tostring(time.year or "nil"),
        tostring(interest.selectedNpcId or "none"),
        tostring(response.id or "none"),
        tostring(ledger.selectedChoiceId or "none")
    )

    local npcStates = state.npcStates or state.npcRelations or {}
    for _, npcId in ipairs(SortedKeys(npcStates, false)) do
        local npcState = npcStates[npcId] or {}
        if npcState.introCompleted == true or next(npcState.completedEvents or {}) ~= nil then
            Add(lines,
                "[ProgressDiag] npc=%s intro=%s stage=%s trust=%s interactions=%s relation=%s active=%s temporary=%s locations=%s completed=%s pending=%s",
                npcId,
                Bool(npcState.introCompleted),
                tostring(npcState.storyStage or 0),
                tostring(npcState.trust or 0),
                tostring(npcState.interactionCount or 0),
                tostring(npcState.relationshipResult or "none"),
                Bool(npcState.isActive ~= false),
                Bool(npcState.temporarilyUnavailable),
                table.concat(SortedValues(npcState.currentLocationIds), ","),
                table.concat(SortedKeys(npcState.completedEvents, true), ","),
                table.concat(SortedKeys(npcState.pendingEvents, true), ",")
            )
        end
    end

    local locationStates = state.trainingLocationStates or {}
    for _, locationId in ipairs(SortedKeys(locationStates, false)) do
        local location = locationStates[locationId] or {}
        Add(lines,
            "[ProgressDiag] location=%s status=%s condition=%s conditionAt=%s unlockedAt=%s visits=%s",
            locationId,
            tostring(location.status or "nil"),
            tostring(location.unlockReason or location.conditionReason or "none"),
            tostring(location.conditionMetAt or "nil"),
            tostring(location.unlockedAt or "nil"),
            tostring(location.handledVisitCount or 0)
        )
    end

    local recent = {}
    local history = state.history or {}
    for index = math.max(1, #history - 11), #history do
        local item = history[index] or {}
        local event = item.responseEvent or {}
        if event.id then
            table.insert(recent, string.format(
                "%s:%s", tostring(item.absoluteMonth or item.month or "?"), event.id
            ))
        end
    end
    Add(lines, "[ProgressDiag] globalCompleted=%s",
        table.concat(SortedKeys(state.npcCompletedEvents, true), ","))
    Add(lines, "[ProgressDiag] eventLastMonths=%s",
        table.concat(SortedAssignments(state.npcEventLastCompletedMonths), ","))
    Add(lines, "[ProgressDiag] recent=%s", table.concat(recent, ","))
    Add(lines, "[ProgressDiag] end")
    return lines
end

function ProgressDiagnostics.Log(state, slotId)
    for _, line in ipairs(ProgressDiagnostics.BuildLines(state, slotId)) do print(line) end
end

return ProgressDiagnostics
