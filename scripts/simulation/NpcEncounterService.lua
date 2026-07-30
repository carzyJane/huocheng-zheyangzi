local NpcData = require("data.NpcData")
local NpcRelationshipService = require("simulation.NpcRelationshipService")

local NpcEncounterService = {}
local FORMER_LOVER_BASE_RATE = 0.30

local function Contains(items, expected)
    for _, value in ipairs(items or {}) do
        if value == expected then return true end
    end
    return false
end

local function CurrentMonth(state)
    return state.time and (state.time.absoluteMonth or state.time.month) or 0
end

function NpcEncounterService.EncounterRateMultiplier(state, npcId)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npcState or npcState.isActive == false then return 0 end
    if npcState.relationshipResult ~= "FORMER_LOVER" then return 1 end
    NpcRelationshipService.RefreshFormerLoverState(state, npcId)
    return npcState.encounterRateMultiplier or 1
end

function NpcEncounterService.PassesFormerLoverEncounterRoll(state, npcId)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npcState or npcState.relationshipResult ~= "FORMER_LOVER" then return false end
    local multiplier = NpcEncounterService.EncounterRateMultiplier(state, npcId)
    if multiplier <= 0 then return false end
    local currentMonth = CurrentMonth(state)
    if npcState.formerLoverEncounterRollMonth ~= currentMonth then
        npcState.formerLoverEncounterRollMonth = currentMonth
        npcState.formerLoverEncounterRoll = math.random(1, 1000)
    end
    return (npcState.formerLoverEncounterRoll or 1000)
        <= math.floor(FORMER_LOVER_BASE_RATE * multiplier * 1000 + 0.5)
end

function NpcEncounterService.CanAppear(state, npcId, locationId, context)
    local npc = NpcData.Get(npcId)
    if not npc then return false end
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if npcState.isActive == false or npcState.permanentlyGone
        or npcState.temporarilyUnavailable then return false end
    local availableLocations = npcState.currentLocationIds or npc.homeLocations or {}
    if #availableLocations == 0 or not Contains(availableLocations, locationId) then return false end
    context = context or {}
    local currentMonth = state.time and (state.time.absoluteMonth or state.time.month) or 0
    if npcState.encounterCountMonth == currentMonth
        and (npcState.encounterCountThisMonth or 0) >= (context.monthlyLimit or 2) then return false end
    if context.minStoryStage and npcState.storyStage < context.minStoryStage then return false end
    return true
end

function NpcEncounterService.CanUseNormalInteraction(state, npcId, locationId, context)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if not npcState or npcState.relationshipResult == "FORMER_LOVER" then return false end
    return NpcEncounterService.CanAppear(state, npcId, locationId, context)
end

function NpcEncounterService.Candidates(state, locationId, pool)
    local result = {}
    for _, entry in ipairs(pool or {}) do
        local npcId = type(entry) == "table" and entry.npcId or entry
        if NpcEncounterService.CanAppear(state, npcId, locationId) then
            table.insert(result, { npcId = npcId, weight = type(entry) == "table" and entry.weight or 1 })
        end
    end
    return result
end

NpcEncounterService.canAppear = NpcEncounterService.CanAppear
NpcEncounterService.canUseNormalInteraction = NpcEncounterService.CanUseNormalInteraction
NpcEncounterService.encounterRateMultiplier = NpcEncounterService.EncounterRateMultiplier
NpcEncounterService.passesFormerLoverEncounterRoll = NpcEncounterService.PassesFormerLoverEncounterRoll

return NpcEncounterService
