local SaveCodec = {}
local HistoryArchive = require("core.HistoryArchive")

local CODEC_VERSION = 1
local CODEC_FIELD = "_saveCodec"

local function DeepCopy(value, copies)
    if type(value) ~= "table" then return value end
    copies = copies or {}
    if copies[value] then return copies[value] end

    local copied = {}
    copies[value] = copied
    for key, item in pairs(value) do
        copied[DeepCopy(key, copies)] = DeepCopy(item, copies)
    end
    return copied
end

local function DeepEqual(left, right, leftToRight, rightToLeft)
    if left == right then return true end
    if type(left) ~= type(right) then return false end
    if type(left) ~= "table" then return false end

    leftToRight = leftToRight or {}
    rightToLeft = rightToLeft or {}
    if leftToRight[left] then return leftToRight[left] == right end
    if rightToLeft[right] then return false end
    leftToRight[left] = right
    rightToLeft[right] = left

    for key, value in pairs(left) do
        if not DeepEqual(value, right[key], leftToRight, rightToLeft) then return false end
    end
    for key in pairs(right) do
        if left[key] == nil then return false end
    end
    return true
end

local function FindEquivalentIndex(values, target)
    if type(values) ~= "table" or type(target) ~= "table" then return nil end
    for index = #values, 1, -1 do
        if values[index] == target then return index end
    end
    for index = #values, 1, -1 do
        if DeepEqual(values[index], target) then return index end
    end
    return nil
end

local function FindCurrentLedgerHistoryIndex(history, currentLedger)
    if type(history) ~= "table" or type(currentLedger) ~= "table" or #history == 0 then
        return nil
    end
    -- MonthEngine only ever appends the current settled ledger. Checking the
    -- tail avoids two full history scans on every active-month autosave.
    local index = #history
    local latest = history[index]
    if latest == currentLedger then return index end
    if currentLedger.settlement and DeepEqual(latest, currentLedger) then return index end
    return nil
end

local function StripLedgerStateHistory(ledger, scope, index, metadata, snapshotIndices)
    if type(ledger) ~= "table" or type(ledger.stateHistory) ~= "table" then return end

    local indices = {}
    for _, snapshot in ipairs(ledger.stateHistory) do
        local snapshotIndex = snapshotIndices[snapshot]
        if not snapshotIndex then
            -- Only remove a ledger mirror when every item is known to be the
            -- exact same snapshot retained by the canonical global history.
            return
        end
        table.insert(indices, snapshotIndex)
    end

    ledger.stateHistory = nil
    metadata.ledgerStateHistories = metadata.ledgerStateHistories or {}
    table.insert(metadata.ledgerStateHistories, {
        scope = scope,
        index = index,
        snapshotIndices = indices,
    })
end

-- Build a JSON-safe persistence DTO without mutating the live game state.
-- Lua table identity is lost in JSON, so known mirrors are recorded as tiny
-- references and re-linked by Restore after decoding.
---@param state any
---@param saveVersion number
---@return table|nil dto
---@return string|nil failure
function SaveCodec.ToPersistence(state, saveVersion)
    if type(state) ~= "table" then return nil, "state must be a table" end

    local dto = DeepCopy(state)
    local metadata = { version = CODEC_VERSION }
    dto[CODEC_FIELD] = nil
    dto.saveVersion = saveVersion

    if type(dto.npcStates) == "table" and type(dto.npcRelations) == "table"
        and (dto.npcStates == dto.npcRelations or DeepEqual(dto.npcStates, dto.npcRelations)) then
        dto.npcRelations = nil
        metadata.npcRelationsAlias = true
    end

    local occupationalIndex = FindEquivalentIndex(
        dto.occupationalConditions,
        dto.occupationalCondition
    )
    if occupationalIndex then
        dto.occupationalCondition = nil
        metadata.occupationalConditionIndex = occupationalIndex
    end

    local currentLedger = dto.currentLedger
    -- Resolve this before pruning any fields from either representation. Old
    -- JSON saves contain two equal ledger tables because their original shared
    -- identity was already lost during the previous serialization.
    local currentLedgerHistoryIndex = FindCurrentLedgerHistoryIndex(dto.history, currentLedger)
    if type(currentLedger) == "table" and type(dto.monthTrainingDecision) == "table"
        and type(currentLedger.monthTrainingDecision) == "table"
        and (currentLedger.monthTrainingDecision == dto.monthTrainingDecision
            or DeepEqual(currentLedger.monthTrainingDecision, dto.monthTrainingDecision)) then
        currentLedger.monthTrainingDecision = nil
        metadata.currentLedgerSharesMonthTrainingDecision = true
    end

    -- Settled ledgers contain complete event definitions, temporary shop and
    -- health-location state, and intermediate calculations that are never read
    -- again. Keep the current result ledger intact; archive older months using
    -- the small contract consumed by cooldowns, reports, and records UI.
    HistoryArchive.CompactState(dto, currentLedgerHistoryIndex)
    if type(dto.preDeathCheckpoint) == "table" then
        HistoryArchive.CompactState(dto.preDeathCheckpoint, nil)
    end
    metadata.historyArchiveVersion = HistoryArchive.EntryVersion

    local snapshotIndices = {}
    if type(dto.stateHistory) == "table" then
        for index, snapshot in ipairs(dto.stateHistory) do
            if type(snapshot) == "table" then snapshotIndices[snapshot] = index end
        end
        for index, ledger in ipairs(dto.history or {}) do
            StripLedgerStateHistory(
                ledger, "history", index, metadata, snapshotIndices
            )
        end
    end

    if currentLedgerHistoryIndex then
        dto.currentLedger = nil
        metadata.currentLedgerHistoryIndex = currentLedgerHistoryIndex
    elseif type(dto.stateHistory) == "table" then
        StripLedgerStateHistory(
            currentLedger, "current", nil, metadata, snapshotIndices
        )
    end

    dto[CODEC_FIELD] = metadata
    return dto, nil
end

local function Invalid(message)
    return nil, "invalid persistence metadata: " .. message
end

local function ResolveLedger(state, reference)
    if reference.scope == "current" then return state.currentLedger end
    if reference.scope ~= "history" then return nil end
    local index = tonumber(reference.index)
    if not index or index < 1 or index % 1 ~= 0 then return nil end
    return state.history and state.history[index] or nil
end

-- Restore aliases removed by ToPersistence. Saves without codec metadata are
-- legacy version-1 saves and remain valid without any conversion here.
---@param state any
---@return table|nil restored
---@return string|nil failure
function SaveCodec.Restore(state)
    if type(state) ~= "table" then return nil, "decoded save must be a table" end
    local metadata = state[CODEC_FIELD]
    if metadata == nil then return state, nil end
    if type(metadata) ~= "table" or metadata.version ~= CODEC_VERSION then
        return Invalid("unsupported codec version")
    end

    if metadata.currentLedgerHistoryIndex ~= nil then
        local index = tonumber(metadata.currentLedgerHistoryIndex)
        if not index or index < 1 or index % 1 ~= 0
            or type(state.history) ~= "table" or type(state.history[index]) ~= "table" then
            return Invalid("current ledger history index")
        end
        state.currentLedger = state.history[index]
    end

    if metadata.currentLedgerSharesMonthTrainingDecision then
        if type(state.currentLedger) ~= "table" or type(state.monthTrainingDecision) ~= "table" then
            return Invalid("current month training decision")
        end
        state.currentLedger.monthTrainingDecision = state.monthTrainingDecision
    end

    if metadata.npcRelationsAlias then
        if type(state.npcStates) ~= "table" then return Invalid("NPC state alias") end
        state.npcRelations = state.npcStates
    end

    if metadata.occupationalConditionIndex ~= nil then
        local index = tonumber(metadata.occupationalConditionIndex)
        if not index or index < 1 or index % 1 ~= 0
            or type(state.occupationalConditions) ~= "table"
            or type(state.occupationalConditions[index]) ~= "table" then
            return Invalid("occupational condition index")
        end
        state.occupationalCondition = state.occupationalConditions[index]
    end

    for _, reference in ipairs(metadata.ledgerStateHistories or {}) do
        local ledger = ResolveLedger(state, reference)
        if type(ledger) ~= "table" or type(reference.snapshotIndices) ~= "table"
            or type(state.stateHistory) ~= "table" then
            return Invalid("ledger state history reference")
        end
        local snapshots = {}
        for _, rawIndex in ipairs(reference.snapshotIndices) do
            local index = tonumber(rawIndex)
            if not index or index < 1 or index % 1 ~= 0
                or type(state.stateHistory[index]) ~= "table" then
                return Invalid("state snapshot index")
            end
            table.insert(snapshots, state.stateHistory[index])
        end
        ledger.stateHistory = snapshots
    end

    state[CODEC_FIELD] = nil
    return state, nil
end

return SaveCodec
