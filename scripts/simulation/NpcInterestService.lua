local NpcData = require("data.NpcData")
local NpcRelationshipService = require("simulation.NpcRelationshipService")

local NpcInterestService = {}

local STATE_VERSION = 5
local PRIMARY_EVENT_BONUS = 18
local CROSS_EVENT_BONUS = 10
local GUARANTEED_EVENT_PRIORITY_BONUS = 1000
local FOCUS_INTERVAL_MONTHS = 3

local function CurrentMonth(state)
    return state.time and (state.time.absoluteMonth or state.time.month) or 1
end

local function ClearReservation(interest)
    interest.reservedAuthoredEventId = nil
    interest.reservedAuthoredLocationId = nil
end

local function ClearSelection(interest)
    interest.selectedNpcId = nil
    interest.selectedAtMonth = nil
    interest.guaranteeEligibleMonth = nil
    interest.guaranteePending = false
    interest.stableRotationActivated = nil
    ClearReservation(interest)
end

local function ContainsNpc(event, npcId)
    for _, eventNpcId in ipairs(event and event.npcIds or {}) do
        if eventNpcId == npcId then return true end
    end
    return false
end

local function AvailableLocations(npc, npcState)
    local hasExplicitLocations = npcState.currentLocationIds ~= nil
    local configured = npcState.currentLocationIds
    if configured == nil then configured = npc.homeLocations end
    local locations = {}
    for _, locationId in ipairs(configured or {}) do
        table.insert(locations, locationId)
    end
    -- A few gym NPCs intentionally omit homeLocations because their authored
    -- events control their exact position. They can still be focused through
    -- their ordinary authored gym content.
    if #locations == 0 and not hasExplicitLocations and npc.category == "gym" then
        table.insert(locations, "gym")
    end
    return locations
end

function NpcInterestService.Ensure(state)
    state.npcInterest = state.npcInterest or {
        version = STATE_VERSION,
        adUnlocked = false,
        selectedNpcId = nil,
        selectedAtMonth = nil,
        guaranteeEligibleMonth = nil,
        guaranteePending = false,
        lastGuaranteedEncounterMonth = nil,
    }
    local interest = state.npcInterest
    local previousVersion = interest.version or 1
    interest.version = STATE_VERSION
    -- 已经在旧版本使用过关注功能的存档直接视为完成解锁，避免更新后
    -- 突然要求正在关注人物的玩家补看广告。
    if previousVersion < 5 and interest.selectedNpcId then
        interest.adUnlocked = true
    elseif interest.adUnlocked ~= true then
        interest.adUnlocked = false
    end
    -- Version 4 keeps interest as a persistent preference and restores one
    -- authored-event guarantee. Old focused saves receive the same guarantee
    -- without consuming it on a synthetic cameo.
    if previousVersion < STATE_VERSION and interest.selectedNpcId then
        interest.guaranteeEligibleMonth = math.max(
            CurrentMonth(state), (interest.selectedAtMonth or CurrentMonth(state)) + 1
        )
        interest.guaranteePending = true
        ClearReservation(interest)
    end

    local selectedNpcId = interest.selectedNpcId
    local npc = selectedNpcId and NpcData.Get(selectedNpcId) or nil
    local npcState = npc and NpcRelationshipService.EnsureState(state, selectedNpcId) or nil
    if selectedNpcId and (not npc or npc.category == "system" or npc.locationLimited == true
        or not npcState
        or not npcState.introCompleted or npcState.isActive == false
        or npcState.permanentlyGone) then
        ClearSelection(interest)
    end
    if interest.selectedNpcId and npcState and (npcState.relationshipResult == "BEST_FRIEND"
        or npcState.relationshipResult == "LOVER")
        and interest.stableRotationActivated ~= true then
        interest.stableRotationActivated = true
        if interest.guaranteePending ~= true then
            interest.guaranteePending = true
            interest.guaranteeEligibleMonth = CurrentMonth(state) + 1
        end
    end
    return interest
end

function NpcInterestService.IsAdUnlocked(state)
    return NpcInterestService.Ensure(state).adUnlocked == true
end

function NpcInterestService.UnlockWithAd(state)
    NpcInterestService.Ensure(state).adUnlocked = true
end

function NpcInterestService.CanSelect(state, npcId)
    local npc = NpcData.Get(npcId)
    if not npc or npc.category == "system" or npc.locationLimited == true then
        return false
    end
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npcState or not npcState.introCompleted or npcState.isActive == false
        or npcState.permanentlyGone
        or (npcState.temporarilyUnavailable and npc.remoteContactAvailable ~= true) then
        return false
    end
    return npc.remoteContactAvailable == true or #AvailableLocations(npc, npcState) > 0
end

function NpcInterestService.SelectedNpcId(state)
    return NpcInterestService.Ensure(state).selectedNpcId
end

function NpcInterestService.IsSelected(state, npcId)
    return NpcInterestService.SelectedNpcId(state) == npcId
end

function NpcInterestService.Toggle(state, npcId)
    local interest = NpcInterestService.Ensure(state)
    if interest.selectedNpcId == npcId then
        ClearSelection(interest)
        return true
    end
    if not NpcInterestService.CanSelect(state, npcId) then return false end
    ClearReservation(interest)
    local currentMonth = CurrentMonth(state)
    interest.selectedNpcId = npcId
    interest.selectedAtMonth = currentMonth
    interest.guaranteeEligibleMonth = currentMonth + 1
    interest.guaranteePending = true
    interest.stableRotationActivated = false
    return true
end

function NpcInterestService.IsActive(state)
    local interest = NpcInterestService.Ensure(state)
    return interest.selectedNpcId ~= nil
        and CurrentMonth(state) > (interest.selectedAtMonth or CurrentMonth(state))
end

function NpcInterestService.IsGuaranteeDue(state)
    local interest = NpcInterestService.Ensure(state)
    return interest.selectedNpcId ~= nil
        and interest.guaranteePending == true
        and CurrentMonth(state) >= (interest.guaranteeEligibleMonth or math.huge)
end

function NpcInterestService.IsRemoteGuaranteeDue(state)
    if not NpcInterestService.IsGuaranteeDue(state) then return false end
    local npc = NpcData.Get(NpcInterestService.SelectedNpcId(state))
    return npc and npc.remoteContactAvailable == true or false
end

function NpcInterestService.EventFulfillsGuarantee(state, event)
    if not NpcInterestService.IsGuaranteeDue(state) then return false end
    return ContainsNpc(event, NpcInterestService.SelectedNpcId(state))
end

function NpcInterestService.ReserveAuthoredEvent(state, eventId, locationId)
    if not eventId or not NpcInterestService.IsGuaranteeDue(state) then return false end
    local interest = NpcInterestService.Ensure(state)
    interest.reservedAuthoredEventId = eventId
    interest.reservedAuthoredLocationId = locationId
    return true
end

function NpcInterestService.ClearAuthoredReservation(state)
    ClearReservation(NpcInterestService.Ensure(state))
end

function NpcInterestService.ReservedAuthoredEventId(state)
    return NpcInterestService.Ensure(state).reservedAuthoredEventId
end

function NpcInterestService.ReservedAuthoredLocationId(state)
    return NpcInterestService.Ensure(state).reservedAuthoredLocationId
end

function NpcInterestService.EventScoreBonus(state, event)
    if not NpcInterestService.IsActive(state) then return 0 end
    local npcId = NpcInterestService.SelectedNpcId(state)
    if not ContainsNpc(event, npcId) then return 0 end
    local primaryNpcId = event.npcIds and event.npcIds[1]
    if event.type == "CROSS" or primaryNpcId ~= npcId then return CROSS_EVENT_BONUS end
    return PRIMARY_EVENT_BONUS
end

function NpcInterestService.EventWeightMultiplier(state, event)
    return NpcInterestService.EventScoreBonus(state, event) > 0 and 1.75 or 1
end

local function ScheduleNextGuarantee(interest, now, stableRelationship)
    if stableRelationship then
        interest.guaranteePending = true
        interest.guaranteeEligibleMonth = now + FOCUS_INTERVAL_MONTHS
        interest.stableRotationActivated = true
    else
        interest.guaranteePending = false
        interest.guaranteeEligibleMonth = nil
    end
end

local function MarkGuaranteeFulfilled(
    interest, ledger, npcId, eventId, locationId, stableRelationship
)
    local now = ledger.absoluteMonth
        or (ledger.year and ledger.month and ((ledger.year - 1) * 12 + ledger.month))
        or interest.guaranteeEligibleMonth
    ScheduleNextGuarantee(interest, now, stableRelationship)
    ClearReservation(interest)
    interest.lastGuaranteedEncounterMonth = now
    interest.lastGuaranteedNpcId = npcId
    ledger.npcInterestEncounter = {
        npcId = npcId,
        eventId = eventId,
        locationId = locationId,
        guaranteed = true,
    }
end

function NpcInterestService.MarkAuthoredEventFulfilled(state, event, locationId)
    if not NpcInterestService.EventFulfillsGuarantee(state, event) then return false end
    local interest = NpcInterestService.Ensure(state)
    local now = CurrentMonth(state)
    local npcState = NpcRelationshipService.EnsureState(state, interest.selectedNpcId)
    local stableRelationship = npcState and (npcState.relationshipResult == "BEST_FRIEND"
        or npcState.relationshipResult == "LOVER")
    ScheduleNextGuarantee(interest, now, stableRelationship)
    interest.lastGuaranteedEncounterMonth = now
    interest.lastGuaranteedNpcId = interest.selectedNpcId
    interest.lastGuaranteedEventId = event.id
    interest.lastGuaranteedLocationId = locationId
        or (event.locationIds and event.locationIds[1])
    ClearReservation(interest)
    return true
end

function NpcInterestService.ApplyMonthlyEncounter(state, ledger, options)
    options = options or {}
    local interest = NpcInterestService.Ensure(state)
    local npcId = interest.selectedNpcId
    local now = CurrentMonth(state)
    if not npcId or not interest.guaranteePending
        or now < (interest.guaranteeEligibleMonth or math.huge) then
        return false
    end

    local npc = NpcData.Get(npcId)
    local npcState = npc and NpcRelationshipService.EnsureState(state, npcId) or nil
    if not npc or not npcState then
        ClearSelection(interest)
        return false
    end
    if npcState.isActive == false or npcState.permanentlyGone then
        ClearSelection(interest)
        return false
    end
    -- Temporary absences postpone the guarantee instead of silently consuming it.
    if npcState.temporarilyUnavailable then return false end

    local responseEvent = ledger.responseEvent
    if ContainsNpc(responseEvent, npcId) then
        MarkGuaranteeFulfilled(
            interest,
            ledger,
            npcId,
            responseEvent.id,
            responseEvent.locationIds and responseEvent.locationIds[1],
            npcState.relationshipResult == "BEST_FRIEND"
                or npcState.relationshipResult == "LOVER"
        )
        return true
    end


    -- An eligible authored story is already reserved. Keep the guarantee alive
    -- until that story is resolved instead of consuming it with a generic cameo.
    if interest.reservedAuthoredEventId then return false end

    if options.canEncounter == false then return false end

    -- No eligible authored content: keep waiting. A generic meeting must not
    -- consume the player's focus guarantee or fabricate relationship progress.
    return false
end

NpcInterestService.PrimaryEventBonus = PRIMARY_EVENT_BONUS
NpcInterestService.CrossEventBonus = CROSS_EVENT_BONUS
NpcInterestService.GuaranteedEventPriorityBonus = GUARANTEED_EVENT_PRIORITY_BONUS

return NpcInterestService
