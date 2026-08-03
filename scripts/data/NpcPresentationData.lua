local NpcData = require("data.NpcData")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local NpcProfileService = require("simulation.NpcProfileService")

local NpcPresentationData = {}

NpcPresentationData.Order = NpcData.Order
NpcPresentationData.Npcs = NpcData.Npcs

function NpcPresentationData.Get(state, npcId)
    local runtime = state and state.npcProfiles and state.npcProfiles[npcId] or {}
    local configured = NpcData.Get(npcId)
    if not configured and not next(runtime) then return nil end
    configured = configured or {}
    local fields = state and NpcProfileService.UnlockedFields(state, npcId) or {}
    local identityParts = {}
    if fields.age then table.insert(identityParts, fields.age) end
    if fields.occupation then table.insert(identityParts, fields.occupation) end
    local identity = #identityParts > 0 and table.concat(identityParts, "，")
        or fields.trainingIdentity or fields.publicIdentity
        or "身份尚未了解"
    return {
        id = npcId,
        name = runtime.name or configured.name or "未命名人物",
        avatar = runtime.avatar or configured.portrait,
        profilePortrait = runtime.profilePortrait or configured.profilePortrait or configured.portrait,
        eventPortraits = runtime.eventPortraits or configured.eventPortraits,
        eventPortraitSize = runtime.eventPortraitSize or configured.eventPortraitSize,
        eventPortraitOffsetX = runtime.eventPortraitOffsetX or configured.eventPortraitOffsetX,
        fullBodyPortrait = runtime.fullBodyPortrait or configured.fullBodyPortrait,
        fullBodyPortraits = runtime.fullBodyPortraits or configured.fullBodyPortraits,
        fullBodyStateText = runtime.fullBodyStateText or configured.fullBodyStateText,
        avatarText = runtime.avatarText or configured.avatarText or "人",
        code = runtime.code or configured.number or "NPC-???",
        subtitle = runtime.subtitle or configured.subtitle or fields.publicIdentity
            or "资料尚未完整归档",
        shortDescription = runtime.shortDescription or configured.shortDescription,
        identity = runtime.identity or identity,
        description = runtime.description or configured.description or "资料尚未完整归档。",
        unknownDescription = configured.unknownDescription,
        schedule = runtime.schedule or fields.schedule,
        personalityTags = runtime.personalityTags or configured.personalityTags or {},
        defaultStateText = runtime.defaultStateText or configured.defaultStateText,
        realName = runtime.realName or configured.realName,
        fields = fields,
        homeLocations = configured.homeLocations or {},
        hideRelationshipTrack = configured.hideRelationshipTrack == true,
        relationshipBranches = configured.relationshipBranches ~= false,
    }
end

function NpcPresentationData.ResolveFullBody(config, npcRelation)
    if not config then return nil, nil end
    local portraits = config.fullBodyPortraits or {}
    local byStatus = portraits.byStatus or {}
    local byStage = portraits.byStage or {}
    local image = nil
    if npcRelation then
        if npcRelation.permanentlyGone then image = byStatus.permanentlyGone end
        if not image and npcRelation.temporarilyUnavailable then
            image = byStatus.temporarilyUnavailable
        end
        local stage = npcRelation.stage or npcRelation.relationshipStage
        if not image and stage then image = byStage[stage] end
        if not image and npcRelation.relationshipResult then
            image = byStage[npcRelation.relationshipResult]
        end
    end
    image = image or portraits.default or config.fullBodyPortrait
    local stateText = config.fullBodyStateText
        or (npcRelation and npcRelation.currentState)
        or config.defaultStateText
    return image, stateText
end

function NpcPresentationData.KnownIds(state)
    NpcRelationshipService.EnsureAll(state)
    local result, added = {}, {}
    for _, npcId in ipairs(NpcData.Order) do
        local npcState = state.npcStates[npcId]
        if npcState and npcState.introCompleted and NpcData.Get(npcId) then
            table.insert(result, npcId)
            added[npcId] = true
        end
    end
    for npcId, npcState in pairs(state.npcStates or {}) do
        if npcState.introCompleted and not added[npcId] and NpcData.Get(npcId) then
            table.insert(result, npcId)
        end
    end
    return result
end

function NpcPresentationData.VisibleIds(state)
    NpcRelationshipService.EnsureAll(state)
    local result = {}
    for _, npcId in ipairs(NpcData.Order) do
        local npcState = state.npcStates[npcId]
        if npcState and NpcRelationshipService.AwarenessAtLeast(npcState, "HEARD_ABOUT")
            and NpcData.Get(npcId) then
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
