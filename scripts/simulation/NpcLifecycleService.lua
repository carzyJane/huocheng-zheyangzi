local NpcData = require("data.NpcData")
local NpcRelationshipService = require("simulation.NpcRelationshipService")

local NpcLifecycleService = {}

function NpcLifecycleService.AdvanceMonth(state)
    local currentMonth = state.time and (state.time.absoluteMonth or state.time.month) or 0
    local previousMonth = state.npcLifecycleLastAdvancedMonth
    if previousMonth == currentMonth then return false end
    NpcRelationshipService.EnsureAll(state)
    if previousMonth then
        for _, npcId in ipairs(NpcData.Order) do
            local npcState = state.npcStates[npcId]
            if npcState and (npcState.discovered or npcState.heardAbout) then
                if npcState.lastSeenMonth == currentMonth then
                    npcState.monthsSinceLastSeen = 0
                else
                    npcState.monthsSinceLastSeen = (npcState.monthsSinceLastSeen or 0)
                        + math.max(1, currentMonth - previousMonth)
                end
                npcState.encounterCountThisMonth = 0
                npcState.encounterCountMonth = currentMonth
            end
        end
    end
    state.npcLifecycleLastAdvancedMonth = currentMonth
    return true
end

NpcLifecycleService.advanceMonth = NpcLifecycleService.AdvanceMonth

return NpcLifecycleService
