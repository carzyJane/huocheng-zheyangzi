local HistoryArchive = {}

local ENTRY_VERSION = 6
local GLOBAL_SNAPSHOT_LIMIT = 24

local function CompactResponseEvent(event)
    if type(event) ~= "table" then return nil end
    return {
        id = event.id,
        title = event.title,
        category = event.category,
        source = event.source,
        partId = event.partId,
        bodyEventType = event.bodyEventType,
        npcIds = event.npcIds,
    }
end

local function CompactEvents(events)
    local compact = {}
    for _, event in ipairs(events or {}) do
        table.insert(compact, {
            id = event.id,
            title = event.title,
            category = event.category,
            source = event.source,
            kind = event.kind,
        })
    end
    return compact
end

local function CompactTraining(training)
    training = training or {}
    return {
        plannedSessions = training.plannedSessions,
        gymVisits = training.gymVisits,
        actualVisits = training.actualVisits,
        effectiveSessions = training.effectiveSessions,
        excessiveSessions = training.excessiveSessions,
    }
end

-- Preserve records already written by the retired training-project demo.
local function CompactTrainingProject(project)
    if type(project) ~= "table" then return nil end
    return {
        id = project.id,
        title = project.title,
        phase = project.phase,
        phaseTitle = project.phaseTitle,
        targetEffectiveSessions = project.targetEffectiveSessions,
        effectiveSessions = project.effectiveSessions,
        actualVisits = project.actualVisits,
        locationActions = project.locationActions,
        locationId = project.locationId,
        actionId = project.actionId,
        actionText = project.actionText,
        status = project.status,
        statusText = project.statusText,
        completed = project.completed,
        endingId = project.endingId,
        endingTitle = project.endingTitle,
        endingText = project.endingText,
    }
end

local function CompactImportantMoneyChanges(changes)
    local compact = {}
    for _, change in ipairs(changes or {}) do
        local sourceId = tostring(change.sourceId or ""):lower()
        if sourceId:find("health_location_cost:", 1, true)
            or sourceId:find("hospital", 1, true)
            or sourceId:find("rehab", 1, true)
            or sourceId:find("massage", 1, true)
            or sourceId:find("treatment", 1, true)
            or sourceId:find("dental", 1, true)
            or sourceId:find("prosthesis", 1, true) then
            table.insert(compact, {
                sourceId = change.sourceId,
                delta = change.delta,
            })
        end
    end
    return #compact > 0 and compact or nil
end

function HistoryArchive.CompactLedger(ledger)
    if type(ledger) ~= "table" or ledger.historyEntryVersion == ENTRY_VERSION then
        return ledger
    end
    local diagnosisFact = ledger.facts and ledger.facts.BODY_ANOMALY_DIAGNOSED
    local bodyAnomalyDiagnosed = ledger.bodyAnomalyDiagnosed == true
        or ledger.diagnosisDecision ~= nil
        or diagnosisFact == true
        or (tonumber(diagnosisFact) or 0) > 0
    local hospitalVisitCompleted = ledger.rehabRoomReferralRecorded == true
        or ledger.hospitalVisitCompleted == true
        or (ledger.serviceLocationHandledIds
            and ledger.serviceLocationHandledIds.HOSPITAL == true)
    return {
        historyEntryVersion = ENTRY_VERSION,
        absoluteMonth = ledger.absoluteMonth
            or ((ledger.year or 1) - 1) * 12 + (ledger.month or 1),
        year = ledger.year,
        month = ledger.month,
        selectedChoiceId = ledger.selectedChoiceId,
        responseEvent = CompactResponseEvent(ledger.responseEvent),
        events = CompactEvents(ledger.events),
        training = CompactTraining(ledger.training),
        trainingProject = CompactTrainingProject(ledger.trainingProject),
        trainingChallengeResult = ledger.trainingChallengeResult,
        settlement = ledger.settlement and {
            headline = ledger.settlement.headline,
            detail = ledger.settlement.detail,
        } or nil,
        archiveSummary = ledger.archiveSummary,
        bodyAttributeSnapshot = ledger.bodyAttributeSnapshot,
        careerEventId = ledger.careerEventId,
        gameOver = ledger.gameOver,
        gameOverReason = ledger.gameOverReason,
        bodyAnomalyDiagnosed = bodyAnomalyDiagnosed or nil,
        hospitalVisitCompleted = hospitalVisitCompleted or nil,
        importantMoneyChanges = CompactImportantMoneyChanges(ledger.moneyChanges),
    }
end

function HistoryArchive.CompactHistory(state, preservedIndex)
    if type(state) ~= "table" or type(state.history) ~= "table" then return end
    for index, ledger in ipairs(state.history) do
        if index ~= preservedIndex then
            state.history[index] = HistoryArchive.CompactLedger(ledger)
        end
    end
end

-- Archive only ledgers appended since the previous month transition. This
-- keeps completed ledger payloads small during a live session instead of
-- waiting for a later reload to benefit from the compact representation.
function HistoryArchive.CompactCompletedHistory(state)
    if type(state) ~= "table" or type(state.history) ~= "table" then return end
    local history = state.history
    local compactedThrough = math.max(0, math.min(
        tonumber(state.historyArchiveCompactedThrough) or 0,
        #history
    ))
    if compactedThrough > 0 then
        local checkpoint = history[compactedThrough]
        if type(checkpoint) ~= "table"
            or checkpoint.historyEntryVersion ~= ENTRY_VERSION then
            compactedThrough = 0
        end
    end
    for index = compactedThrough + 1, #history do
        history[index] = HistoryArchive.CompactLedger(history[index])
    end
    state.historyArchiveCompactedThrough = #history
end

function HistoryArchive.TrimGlobalSnapshots(state)
    if type(state) ~= "table" or type(state.stateHistory) ~= "table"
        or #state.stateHistory <= GLOBAL_SNAPSHOT_LIMIT then return end
    local trimmed = {}
    local first = #state.stateHistory - GLOBAL_SNAPSHOT_LIMIT + 1
    for index = first, #state.stateHistory do
        table.insert(trimmed, state.stateHistory[index])
    end
    state.stateHistory = trimmed
end

function HistoryArchive.CompactState(state, preservedIndex)
    HistoryArchive.CompactHistory(state, preservedIndex)
    HistoryArchive.TrimGlobalSnapshots(state)
end

HistoryArchive.EntryVersion = ENTRY_VERSION
HistoryArchive.GlobalSnapshotLimit = GLOBAL_SNAPSHOT_LIMIT

return HistoryArchive
