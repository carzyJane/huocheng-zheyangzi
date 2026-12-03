local NpcEventData = require("data.NpcEventData")

local NpcEventReviewService = {}

local REVIEW_VERSION = 1
local REVIEWABLE_TYPES = {
    INTRO = true,
    STORY = true,
    CROSS = true,
    DEEP = true,
    FINAL = true,
}

local EVENTS_BY_ID = {}
for _, event in ipairs(NpcEventData.Events) do EVENTS_BY_ID[event.id] = event end

local function AbsoluteMonth(entry)
    if entry and entry.absoluteMonth then return entry.absoluteMonth end
    return ((entry and entry.year or 1) - 1) * 12 + (entry and entry.month or 1)
end

local function CurrentMonth(state)
    return state.time and (state.time.absoluteMonth or state.time.month) or 1
end

local function IsReviewable(event)
    if not event or event.category ~= "npc" then return false end
    if event.reviewable ~= nil then return event.reviewable == true end
    return event.repeatable ~= true
        and event.systemFlavour ~= true
        and event.foreshadowOnly ~= true
        and event.bodyEchoReaction ~= true
        and REVIEWABLE_TYPES[event.type] == true
end

local function FindChoice(event, choiceId)
    for _, choice in ipairs(event and event.choices or {}) do
        if choice.id == choiceId then return choice end
    end
    return nil
end

local function CopyResultText(items)
    if type(items) == "string" then return { items } end
    local result = {}
    for index = 1, math.min(2, #(items or {})) do
        if items[index] and items[index] ~= "" then table.insert(result, items[index]) end
    end
    return result
end

local function ResolveChoiceResult(state, event, choice)
    local ledger = state.currentLedger
    if ledger and ledger.responseEvent and ledger.responseEvent.id == event.id
        and ledger.selectedChoiceId == choice.id and ledger.selectedResultText then
        return CopyResultText(ledger.selectedResultText)
    end
    if choice.resultTextByRelationshipResult then
        local primaryNpcId = event.npcIds and event.npcIds[1]
        local npcState = primaryNpcId and state.npcStates and state.npcStates[primaryNpcId]
        local branchResult = npcState and npcState.relationshipResult
            and choice.resultTextByRelationshipResult[npcState.relationshipResult]
        if branchResult then return CopyResultText(branchResult) end
    end
    return CopyResultText(choice.resultText)
end

local function RecordKey(record)
    return table.concat({
        tostring(record.absoluteMonth or 0),
        tostring(record.eventId or ""),
        tostring(record.choiceId or ""),
    }, ":")
end

local function AddForNpc(state, npcId, record)
    state.npcEventReviews[npcId] = state.npcEventReviews[npcId] or {}
    local records = state.npcEventReviews[npcId]
    local key = RecordKey(record)
    for _, existing in ipairs(records) do
        if RecordKey(existing) == key then return false end
    end
    table.insert(records, record)
    return true
end

local function AddRecord(state, event, choice, absoluteMonth, snapshot)
    if not IsReviewable(event) or not choice then return false end
    local added = false
    snapshot = snapshot or {}
    for _, npcId in ipairs(event.npcIds or {}) do
        local record = {
            eventId = event.id,
            choiceId = choice.id,
            absoluteMonth = absoluteMonth,
            eventType = event.type,
            title = snapshot.title or event.title,
            choiceText = snapshot.choiceText or choice.text,
            resultText = CopyResultText(snapshot.resultText or choice.resultText),
        }
        if AddForNpc(state, npcId, record) then added = true end
    end
    return added
end

local function IndexLedger(state, ledger)
    if type(ledger) ~= "table" then return end
    local event = ledger.responseEvent and EVENTS_BY_ID[ledger.responseEvent.id]
    local choice = event and FindChoice(event, ledger.selectedChoiceId)
    if event and choice then
        AddRecord(state, event, choice, AbsoluteMonth(ledger), {
            title = ledger.responseEvent.title,
            choiceText = ledger.selectedChoiceText,
            resultText = ledger.selectedResultText,
        })
    end
end

local function IndexCurrentLocationEvents(state)
    local ledger = state.currentLedger
    if type(ledger) ~= "table" then return end
    local function IndexLocations(locations)
        for _, location in pairs(locations or {}) do
            local event = location.npcLocationEvent or location.npcIntroEvent
            local selectedEventId = location.selectedNpcEventId
            if event and selectedEventId == event.id and location.selectedChoiceId then
                local configured = EVENTS_BY_ID[event.id] or event
                local choice = FindChoice(configured, location.selectedChoiceId)
                if choice then AddRecord(state, configured, choice, CurrentMonth(state)) end
            end
        end
    end
    IndexLocations(ledger.trainingLocationEvents)
    IndexLocations(ledger.healthLocations)
end

function NpcEventReviewService.Ensure(state)
    state.npcEventReviews = state.npcEventReviews or {}
    local history = state.history or {}
    local indexedThrough = math.max(0, math.min(
        tonumber(state.npcEventReviewHistoryIndexedThrough) or 0,
        #history
    ))
    for index = indexedThrough + 1, #history do IndexLedger(state, history[index]) end
    state.npcEventReviewHistoryIndexedThrough = #history
    state.npcEventReviewVersion = REVIEW_VERSION
    IndexLedger(state, state.currentLedger)
    IndexCurrentLocationEvents(state)
    return state.npcEventReviews
end

function NpcEventReviewService.Record(state, event, choice)
    NpcEventReviewService.Ensure(state)
    return AddRecord(state, event, choice, CurrentMonth(state), {
        resultText = ResolveChoiceResult(state, event, choice),
    })
end

function NpcEventReviewService.GetRecords(state, npcId)
    NpcEventReviewService.Ensure(state)
    return state.npcEventReviews[npcId] or {}
end

function NpcEventReviewService.ResolveRecord(record)
    local event = record and EVENTS_BY_ID[record.eventId] or nil
    local choice = event and FindChoice(event, record.choiceId) or nil
    if record and NpcEventData.RevisedEventIds[record.eventId] then
        return {
            eventId = record.eventId,
            absoluteMonth = record.absoluteMonth or 1,
            eventType = record.eventType or (event and event.type) or "STORY",
            title = event and event.title or "已归档的人物事件",
            body = event and event.body or "这段人物经历已归档。",
            choiceText = choice and choice.text or "已归档的选择",
            resultText = choice and CopyResultText(choice.resultText)
                or { "已有的人物经历继续保留。" },
        }
    end
    return {
        eventId = record and record.eventId,
        absoluteMonth = record and record.absoluteMonth or 1,
        eventType = record and record.eventType or (event and event.type) or "STORY",
        title = record and record.title or (event and event.title) or "未命名事件",
        body = event and event.body or "这段记录的正文已经无法读取。",
        choiceText = record and record.choiceText or (choice and choice.text) or "未记录",
        resultText = record and record.resultText or CopyResultText(choice and choice.resultText),
    }
end

NpcEventReviewService.ReviewVersion = REVIEW_VERSION

return NpcEventReviewService
