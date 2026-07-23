local NpcData = require("data.NpcData")
local NpcRelationshipService = require("simulation.NpcRelationshipService")

local NpcPresentationData = {}

NpcPresentationData.Order = NpcData.Order
NpcPresentationData.Npcs = NpcData.Npcs

function NpcPresentationData.Get(state, npcId)
    local runtime = state and state.npcProfiles and state.npcProfiles[npcId] or {}
    local configured = NpcData.Get(npcId)
    if not configured and not next(runtime) then return nil end
    configured = configured or {}
    return {
        id = npcId,
        name = runtime.name or configured.name or "未命名人物",
        avatar = runtime.avatar or configured.portrait,
        avatarText = runtime.avatarText or configured.avatarText or "人",
        code = runtime.code or configured.number or "NPC-???",
        subtitle = runtime.subtitle or configured.subtitle or configured.identity or "资料尚未完整归档",
        identity = runtime.identity or configured.identity or "身份尚未登记",
        description = runtime.description or configured.description or "资料尚未完整归档。",
        schedule = runtime.schedule or configured.schedule or "出现时间不固定",
        homeLocations = configured.homeLocations or {},
    }
end

function NpcPresentationData.KnownIds(state)
    NpcRelationshipService.EnsureAll(state)
    local result, added = {}, {}
    for _, npcId in ipairs(NpcData.Order) do
        local npcState = state.npcStates[npcId]
        if npcState and npcState.discovered and NpcData.Get(npcId) then
            table.insert(result, npcId)
            added[npcId] = true
        end
    end
    for npcId, npcState in pairs(state.npcStates or {}) do
        if npcState.discovered and not added[npcId] and NpcData.Get(npcId) then
            table.insert(result, npcId)
        end
    end
    return result
end

function NpcPresentationData.LinkEntries()
    local result = {}
    for _, npcId in ipairs(NpcData.Order) do
        local npc = NpcData.Get(npcId)
        if npc then table.insert(result, { id = npcId, name = npc.name }) end
    end
    return result
end

return NpcPresentationData
