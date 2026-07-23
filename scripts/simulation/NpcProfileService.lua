local NpcData = require("data.NpcData")
local NpcRelationshipService = require("simulation.NpcRelationshipService")

local NpcProfileService = {}

local RELATIONSHIP_ORDER = {
    FAMILIAR_FACE = 0,
    ACQUAINTED = 1,
    TRUSTED = 2,
    BEST_FRIEND = 3,
}

local function RequirementMet(state, npcId, npcState, field)
    if field.requiredAwareness
        and not NpcRelationshipService.AwarenessAtLeast(npcState, field.requiredAwareness) then
        return false
    end
    if field.requiredStage
        and (RELATIONSHIP_ORDER[npcState.stage] or 0) < (RELATIONSHIP_ORDER[field.requiredStage] or 0) then
        return false
    end
    if field.requiredEvent and not npcState.completedEvents[field.requiredEvent] then return false end
    if field.requiredFlag and not npcState.revealedFlags[field.requiredFlag] then return false end
    return true
end

local function ConfiguredFields(npc)
    if npc.profileFields then return npc.profileFields end
    return {
        publicIdentity = {
            value = npc.subtitle or npc.identity or "健身房常客",
            requiredAwareness = "INTRODUCED",
        },
        schedule = {
            value = npc.schedule or "出现时间不固定",
            requiredAwareness = "FAMILIAR",
        },
    }
end

function NpcProfileService.IsFieldUnlocked(state, npcId, fieldId)
    local npc = NpcData.Get(npcId)
    local npcState = NpcRelationshipService.EnsureState(state, npcId)
    local field = npc and ConfiguredFields(npc)[fieldId]
    return field ~= nil and npcState ~= nil and RequirementMet(state, npcId, npcState, field)
end

function NpcProfileService.GetField(state, npcId, fieldId)
    local npc = NpcData.Get(npcId)
    if not npc then return nil end
    local field = ConfiguredFields(npc)[fieldId]
    if not field or not NpcProfileService.IsFieldUnlocked(state, npcId, fieldId) then return nil end
    return field.value
end

function NpcProfileService.UnlockedFields(state, npcId)
    local npc = NpcData.Get(npcId)
    local result = {}
    for fieldId in pairs(ConfiguredFields(npc or {})) do
        result[fieldId] = NpcProfileService.GetField(state, npcId, fieldId)
    end
    return result
end

NpcProfileService.isFieldUnlocked = NpcProfileService.IsFieldUnlocked

return NpcProfileService
