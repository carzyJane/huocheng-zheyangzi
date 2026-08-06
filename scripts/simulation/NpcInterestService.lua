local NpcData = require("data.NpcData")
local NpcRelationshipService = require("simulation.NpcRelationshipService")

local NpcInterestService = {}

local STATE_VERSION = 3
local PRIMARY_EVENT_BONUS = 18
local CROSS_EVENT_BONUS = 10
local GUARANTEED_EVENT_PRIORITY_BONUS = 1000

local LOCATION_LABELS = {
    gym = "健身房",
    commercial_gym = "商业健身房",
    climbing_gym = "攀岩馆",
    tennis_court = "网球场",
    cycling_route = "骑行道",
    swimming_pool = "游泳馆",
    crossfit_box = "CrossFit Box",
    hyrox_point = "Hyrox 训练点",
    rehab_room = "康复训练室",
    hiking_route = "徒步路线",
}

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
    -- events control their exact position. The lightweight guaranteed meeting
    -- may still happen in the ordinary gym.
    if #locations == 0 and not hasExplicitLocations and npc.category == "gym" then
        table.insert(locations, "gym")
    end
    return locations
end

function NpcInterestService.Ensure(state)
    state.npcInterest = state.npcInterest or {
        version = STATE_VERSION,
        selectedNpcId = nil,
        selectedAtMonth = nil,
        guaranteeEligibleMonth = nil,
        guaranteePending = false,
        lastGuaranteedEncounterMonth = nil,
    }
    local interest = state.npcInterest
    interest.version = STATE_VERSION
    -- Version 3 restores the player-facing meaning of interest: it is a
    -- persistent scheduling preference, not a one-shot guaranteed encounter.
    interest.guaranteeEligibleMonth = nil
    interest.guaranteePending = false
    ClearReservation(interest)

    local selectedNpcId = interest.selectedNpcId
    local npc = selectedNpcId and NpcData.Get(selectedNpcId) or nil
    local npcState = npc and NpcRelationshipService.EnsureState(state, selectedNpcId) or nil
    if selectedNpcId and (not npc or npc.category == "system" or npc.locationLimited == true
        or not npcState
        or not npcState.introCompleted or npcState.isActive == false
        or npcState.permanentlyGone) then
        ClearSelection(interest)
    end
    return interest
end

function NpcInterestService.CanSelect(state, npcId)
    local npc = NpcData.Get(npcId)
    if not npc or npc.category == "system" or npc.locationLimited == true then
        return false
    end
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npcState or not npcState.introCompleted or npcState.isActive == false
        or npcState.permanentlyGone or npcState.temporarilyUnavailable then
        return false
    end
    return #AvailableLocations(npc, npcState) > 0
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
    interest.guaranteeEligibleMonth = nil
    interest.guaranteePending = false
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

local function MarkGuaranteeFulfilled(interest, ledger, npcId, eventId, locationId)
    local now = ledger.absoluteMonth
        or (ledger.year and ledger.month and ((ledger.year - 1) * 12 + ledger.month))
        or interest.guaranteeEligibleMonth
    interest.guaranteePending = false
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
    interest.guaranteePending = false
    interest.lastGuaranteedEncounterMonth = CurrentMonth(state)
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
            responseEvent.locationIds and responseEvent.locationIds[1]
        )
        return true
    end


    -- An eligible authored story is already reserved. Keep the guarantee alive
    -- until that story is resolved instead of consuming it with a generic cameo.
    if interest.reservedAuthoredEventId then return false end

    if options.canEncounter == false then return false end

    local locations = AvailableLocations(npc, npcState)
    local locationId = locations[1]
    if not locationId then return false end
    NpcRelationshipService.RecordEncounter(state, npcId)
    local eventId = string.format("npc_interest_encounter:%s:%d", npcId, now)
    ledger.events = ledger.events or {}
    table.insert(ledger.events, {
        id = eventId,
        kind = "NPC_INTEREST_ENCOUNTER",
        source = "social",
        category = "social",
        title = "偶遇 · " .. npc.name,
        body = string.format(
            "你在%s碰见了%s。只是打了个照面，没有占用本月待处理事项。",
            LOCATION_LABELS[locationId] or "训练地点",
            npc.name
        ),
        npcIds = { npcId },
        locationIds = { locationId },
    })
    MarkGuaranteeFulfilled(interest, ledger, npcId, eventId, locationId)
    return true
end

NpcInterestService.PrimaryEventBonus = PRIMARY_EVENT_BONUS
NpcInterestService.CrossEventBonus = CROSS_EVENT_BONUS
NpcInterestService.GuaranteedEventPriorityBonus = GUARANTEED_EVENT_PRIORITY_BONUS

return NpcInterestService
