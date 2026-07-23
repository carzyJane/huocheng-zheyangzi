local NpcData = require("data.NpcData")
local NpcRelationshipService = require("simulation.NpcRelationshipService")

local NpcEncounterService = {}

local function Contains(items, expected)
    for _, value in ipairs(items or {}) do
        if value == expected then return true end
    end
    return false
end

function NpcEncounterService.CanAppear(state, npcId, locationId, context)
    local npc = NpcData.Get(npcId)
    if not npc then return false end
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    if npcState.permanentlyGone or npcState.temporarilyUnavailable then return false end
    local availableLocations = npcState.currentLocationIds or npc.homeLocations or {}
    if #availableLocations == 0 or not Contains(availableLocations, locationId) then return false end
    context = context or {}
    local currentMonth = state.time and (state.time.absoluteMonth or state.time.month) or 0
    if npcState.encounterCountMonth == currentMonth
        and (npcState.encounterCountThisMonth or 0) >= (context.monthlyLimit or 2) then return false end
    if context.minStoryStage and npcState.storyStage < context.minStoryStage then return false end
    return true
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

return NpcEncounterService
