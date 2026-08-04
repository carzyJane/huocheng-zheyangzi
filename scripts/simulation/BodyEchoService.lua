local BodyEchoEventData = require("data.BodyEchoEventData")
local NpcRelationshipService = require("simulation.NpcRelationshipService")

local BodyEchoService = {}

local function CurrentMonth(state)
    return state.time and (state.time.absoluteMonth or state.time.month) or 1
end

local function Contains(list, value)
    for _, item in ipairs(list or {}) do
        if item == value then return true end
    end
    return false
end

local function NpcAvailable(state, npcId)
    if not NpcRelationshipService.IsIntroduced(state, npcId) then return false end
    local npcState = NpcRelationshipService.GetState(state, npcId)
    return npcState and npcState.isActive ~= false
        and npcState.permanentlyGone ~= true
        and npcState.temporarilyUnavailable ~= true
end

local function CooldownAllows(state, npcId, dimension)
    local now = CurrentMonth(state)
    local cooldowns = state.bodyEchoCooldowns or {}
    local npcMonth = cooldowns.npcMonths and cooldowns.npcMonths[npcId]
    local dimensionMonth = cooldowns.dimensionMonths and cooldowns.dimensionMonths[dimension]
    return (not npcMonth or now - npcMonth >= 3)
        and (not dimensionMonth or now - dimensionMonth >= 4)
end

local function StableIndex(seed, count)
    local hash = 17
    for index = 1, #seed do hash = (hash * 33 + string.byte(seed, index)) % 9973 end
    return count > 0 and (hash % count) + 1 or nil
end

function BodyEchoService.SelectEvent(state, locationId, npcAllowed)
    local pending = state.pendingBodyReaction
    if not pending then return nil end
    local now = CurrentMonth(state)
    local eligibleMonth = pending.eligibleMonth or ((pending.changedMonth or now) + 1)
    if now > eligibleMonth then
        state.pendingBodyReaction = nil
        return nil
    end
    if now ~= eligibleMonth or state.bodyEchoTriggeredMonth == now then return nil end
    local candidates = {}
    for _, definition in ipairs(BodyEchoEventData.Events) do
        if definition.dimension == pending.dimension
            and Contains(definition.currentTitles, pending.currentTitle)
            and (not definition.direction or definition.direction == pending.direction)
            and NpcAvailable(state, definition.npcId)
            and (not npcAllowed or npcAllowed(definition.npcId, locationId))
            and CooldownAllows(state, definition.npcId, pending.dimension) then
            table.insert(candidates, definition)
        end
    end
    if #candidates == 0 then return nil end
    table.sort(candidates, function(a, b) return a.id < b.id end)
    local selected = candidates[StableIndex(
        tostring(now) .. ":" .. tostring(pending.previousTitle)
            .. ":" .. tostring(pending.currentTitle), #candidates
    )]
    return {
        id = selected.id .. "_m" .. tostring(now),
        title = selected.title,
        body = selected.body,
        category = "npc",
        source = "npc",
        eventCategory = "BODY_ECHO_EVENT",
        eventBadge = "◇ 身体回声",
        eventNpcId = selected.npcId,
        npcIds = { selected.npcId },
        locationIds = { locationId or "gym" },
        type = "COMMON",
        priority = 185,
        occupiesMajorSlot = false,
        canDefer = false,
        repeatable = false,
        bodyEchoReaction = {
            dimension = pending.dimension,
            previousTitle = pending.previousTitle,
            currentTitle = pending.currentTitle,
            direction = pending.direction,
            changedMonth = pending.changedMonth,
        },
        choices = {
            {
                id = "body_echo_continue",
                text = "继续自己的事",
                resultText = {
                    "这句话属于对方的偏见，不是系统对你身体的客观判断。",
                },
                effects = {},
            },
        },
    }
end

function BodyEchoService.Expire(state)
    local pending = state.pendingBodyReaction
    if not pending then return false end
    local eligibleMonth = pending.eligibleMonth or ((pending.changedMonth or 0) + 1)
    if CurrentMonth(state) <= eligibleMonth then return false end
    state.pendingBodyReaction = nil
    return true
end

function BodyEchoService.Resolve(state, event)
    local reaction = event and event.bodyEchoReaction
    if not reaction then return false end
    local now = CurrentMonth(state)
    local npcId = event.npcIds and event.npcIds[1]
    state.bodyEchoCooldowns = state.bodyEchoCooldowns or {
        npcMonths = {}, dimensionMonths = {},
    }
    state.bodyEchoCooldowns.npcMonths = state.bodyEchoCooldowns.npcMonths or {}
    state.bodyEchoCooldowns.dimensionMonths = state.bodyEchoCooldowns.dimensionMonths or {}
    if npcId then state.bodyEchoCooldowns.npcMonths[npcId] = now end
    state.bodyEchoCooldowns.dimensionMonths[reaction.dimension] = now
    state.bodyEchoTriggeredMonth = now
    state.pendingBodyReaction = nil
    state.bodyEchoHistory = state.bodyEchoHistory or {}
    table.insert(state.bodyEchoHistory, {
        eventId = event.id, npcId = npcId, month = now,
        dimension = reaction.dimension,
        previousTitle = reaction.previousTitle,
        currentTitle = reaction.currentTitle,
    })
    return true
end

return BodyEchoService
