local GymPartTimeData = require("data.GymPartTimeData")
local EconomySystem = require("simulation.EconomySystem")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local UnifiedState = require("core.UnifiedState")

local GymPartTimeService = {}

local function CurrentMonthKey(state)
    local time = state.time or {}
    return string.format("%d-%02d", time.year or 1, time.month or 1)
end

local function Copy(value)
    if type(value) ~= "table" then return value end
    local copied = {}
    for key, item in pairs(value) do copied[key] = Copy(item) end
    return copied
end

local function Shuffle(items)
    for index = #items, 2, -1 do
        local other = math.random(1, index)
        items[index], items[other] = items[other], items[index]
    end
    return items
end

local function EligibleNpcEvents(state)
    local result = {}
    for _, event in ipairs(GymPartTimeData.NpcEvents) do
        local relation = NpcRelationshipService.GetState(state, event.npcId)
        if relation and relation.introCompleted == true and relation.isActive ~= false
            and not relation.permanentlyGone and not relation.temporarilyUnavailable then
            table.insert(result, event)
        end
    end
    return result
end

local function SelectNpcEvent(state, roll, forcedNpcId)
    if (roll or math.random(1, 100)) > GymPartTimeData.NpcEncounterChance then return nil end
    local candidates = EligibleNpcEvents(state)
    if forcedNpcId then
        local filtered = {}
        for _, event in ipairs(candidates) do
            if event.npcId == forcedNpcId then table.insert(filtered, event) end
        end
        candidates = filtered
    end
    if #candidates == 0 then return nil end
    local selected = Copy(candidates[math.random(1, #candidates)])
    local relation = NpcRelationshipService.GetState(state, selected.npcId)
    if selected.highRelationLine and relation and (relation.trust or 0) >= 35 then
        selected.relationLine = selected.highRelationLine
    end
    return selected
end

local function SelectNpcSticker(state, roll, forcedNpcId)
    if (roll or math.random(1, 100)) > GymPartTimeData.NpcStickerChance then return nil end
    local candidates = {}
    for _, sticker in ipairs(GymPartTimeData.NpcStickers or {}) do
        local relation = NpcRelationshipService.GetState(state, sticker.npcId)
        if relation and relation.introCompleted == true and relation.isActive ~= false
            and not relation.permanentlyGone and not relation.temporarilyUnavailable
            and (not forcedNpcId or sticker.npcId == forcedNpcId) then
            table.insert(candidates, sticker)
        end
    end
    if #candidates == 0 then return nil end
    return Copy(candidates[math.random(1, #candidates)])
end

local function Performance(shift)
    local resolved = shift.resolvedCount or 0
    local expired = shift.expiredCount or 0
    local timely = shift.timelyCount or 0
    local mistakes = shift.mistakes or 0
    local score = resolved * 2 + timely - expired * 2 - math.floor(mistakes / 2)
    local label = "手忙脚乱"
    if score >= 12 then label = "馆务高手"
    elseif score >= 8 then label = "熟练员工"
    elseif score >= 4 then label = "正常下班" end
    local bonus = math.max(0, math.min(GymPartTimeData.MaxPerformanceBonus,
        math.floor(math.max(0, score) / 2)))
    return label, bonus, score
end

local function CurrentIncome(shift)
    local _, bonus = Performance(shift)
    return (shift.baseReward or 0) + bonus + (shift.npcBonusEarned or 0)
end

local function PrepareMatch(event)
    local weights = Copy(event.weights or {})
    Shuffle(weights)
    local range = event.itemCount or { 2, 3 }
    local count = math.min(#weights, math.random(range[1], range[2]))
    event.matchItems = {}
    event.rackSlots = Copy(event.weights or {})
    for index = 1, count do
        local weight = weights[index]
        table.insert(event.matchItems, {
            id = string.format("item_%d_%s", index, weight:gsub("%.", "_")),
            label = weight .. "kg " .. (event.equipmentKind or "器械"),
            slotId = "slot_" .. weight:gsub("%.", "_"), matched = false,
        })
    end
    Shuffle(event.matchItems)
    Shuffle(event.rackSlots)
end

local function BuildEvent(shift, definition, npcEvent)
    shift.eventSequence = (shift.eventSequence or 0) + 1
    local event = Copy(definition)
    event.definitionId = definition.id
    event.id = string.format("%s-event-%02d", shift.id, shift.eventSequence)
    event.state = "pending"
    event.waited = 0
    event.mistakes = 0
    event.npcId = npcEvent and npcEvent.npcId or event.npcId
    event.npcEventId = npcEvent and npcEvent.id or nil
    event.npcBonus = npcEvent and npcEvent.bonus or 0
    event.trustDelta = npcEvent and npcEvent.trustDelta or 0
    event.npcIntroRemaining = event.npcId and 1.8 or 0
    event.holdProgress = event.holdProgress or 0
    event.cleanProgress = event.cleanProgress or 0
    if event.interactionType == "MATCH" then PrepareMatch(event) end
    if event.interactionType == "TIMING" then
        event.timingPosition = 0
        event.timingDirection = 1
    end
    return event
end

local function PendingCount(shift)
    local count = 0
    for _, event in ipairs(shift.events or {}) do
        if event.state == "pending" then count = count + 1 end
    end
    return count
end

local FindEvent = nil

local function SelectDefinition(shift)
    local available = {}
    for _, id in ipairs(GymPartTimeData.EventOrder) do
        if not shift.generatedDefinitions[id] then table.insert(available, id) end
    end
    if #available == 0 then available = Copy(GymPartTimeData.EventOrder) end
    local candidates = {}
    for _, id in ipairs(available) do
        if GymPartTimeData.Events[id].interactionType ~= shift.lastInteractionType then
            table.insert(candidates, id)
        end
    end
    if #candidates == 0 then candidates = available end
    local totalWeight = 0
    for _, candidateId in ipairs(candidates) do
        totalWeight = totalWeight + (GymPartTimeData.Events[candidateId].spawnWeight or 1)
    end
    local roll = math.random() * totalWeight
    local id = candidates[#candidates]
    for _, candidateId in ipairs(candidates) do
        roll = roll - (GymPartTimeData.Events[candidateId].spawnWeight or 1)
        if roll <= 0 then id = candidateId; break end
    end
    shift.generatedDefinitions[id] = true
    return GymPartTimeData.Events[id]
end

local function SpawnEvent(shift)
    if shift.generatedCount >= shift.totalEventsTarget
        or PendingCount(shift) >= GymPartTimeData.MaxPendingEvents then return false end
    local definition = nil
    local npc = nil
    if shift.npcEncounter and not shift.npcSpawned and shift.generatedCount >= 2 then
        npc = shift.npcEncounter
        definition = npc
        shift.npcSpawned = true
    else
        definition = SelectDefinition(shift)
    end
    local event = BuildEvent(shift, definition, npc)
    table.insert(shift.events, event)
    shift.lastInteractionType = event.interactionType
    shift.generatedCount = shift.generatedCount + 1
    print(string.format("[GymPartTime] spawned event=%s area=%s priority=%d npc=%s",
        tostring(event.definitionId), tostring(event.area), event.priority or 1,
        tostring(event.npcId or "none")))
    return true
end

local function FinishShift(shift)
    if shift.completed then return false end
    for _, event in ipairs(shift.events or {}) do
        if event.state == "pending" or event.state == "active" then
            event.state = "expired"
            shift.expiredCount = (shift.expiredCount or 0) + 1
        end
    end
    shift.activeEventId = nil
    shift.remainingTime = 0
    shift.completed = true
    shift.evaluation, shift.performanceBonus, shift.performanceScore = Performance(shift)
    shift.pendingReward = (shift.baseReward or 0) + (shift.performanceBonus or 0)
        + (shift.npcBonusEarned or 0)
    shift.currentIncome = shift.pendingReward
    print(string.format("[GymPartTime] shift finished id=%s resolved=%d expired=%d reward=%d",
        tostring(shift.id), shift.resolvedCount or 0, shift.expiredCount or 0,
        shift.pendingReward or 0))
    return true
end

function GymPartTimeService.Ensure(state)
    state.gymPartTimeState = state.gymPartTimeState or {}
    local partTime = state.gymPartTimeState
    local monthKey = CurrentMonthKey(state)
    if partTime.monthKey ~= monthKey then
        partTime.monthKey = monthKey
        partTime.usedThisMonth = 0
        partTime.currentShift = nil
    end
    partTime.usedThisMonth = math.max(0, math.min(
        GymPartTimeData.MaxPerMonth, partTime.usedThisMonth or 0
    ))
    partTime.shiftSequence = math.max(0, partTime.shiftSequence or 0)
    partTime.history = partTime.history or {}
    partTime.unlocked = partTime.unlocked ~= false
    partTime.firstPromptShown = partTime.firstPromptShown == true
    if partTime.currentShift and (partTime.currentShift.version or 1) < GymPartTimeData.Version then
        partTime.currentShift = nil
        partTime.legacyShiftMigrated = true
    end
    if partTime.currentShift and not partTime.currentShift.decorativeStickerId then
        local sticker = GymPartTimeData.DecorativeStickerAt(partTime.shiftSequence)
        partTime.currentShift.decorativeStickerId = sticker and sticker.id or nil
    end
    return partTime
end

function GymPartTimeService.Status(state)
    local partTime = GymPartTimeService.Ensure(state)
    return {
        used = partTime.usedThisMonth,
        remaining = math.max(0, GymPartTimeData.MaxPerMonth - partTime.usedThisMonth),
        maximum = GymPartTimeData.MaxPerMonth,
        energyCost = GymPartTimeData.EnergyCostPerShift,
        currentShift = partTime.currentShift,
        canStart = partTime.usedThisMonth < GymPartTimeData.MaxPerMonth,
    }
end

function GymPartTimeService.StartShift(state, options)
    options = options or {}
    local partTime = GymPartTimeService.Ensure(state)
    if partTime.currentShift then return partTime.currentShift, nil end
    if partTime.usedThisMonth >= GymPartTimeData.MaxPerMonth then
        return nil, "本月已经没有可接的临时班了。"
    end
    partTime.shiftSequence = partTime.shiftSequence + 1
    local shift = {
        version = GymPartTimeData.Version,
        id = string.format("%s-%03d", partTime.monthKey, partTime.shiftSequence),
        monthKey = partTime.monthKey,
        duration = GymPartTimeData.ShiftDurationSeconds,
        remainingTime = GymPartTimeData.ShiftDurationSeconds,
        elapsedTime = 0,
        totalEventsTarget = math.random(GymPartTimeData.EventCount[1], GymPartTimeData.EventCount[2]),
        generatedCount = 0, eventSequence = 0, generatedDefinitions = {}, events = {},
        nextSpawnIn = math.random(GymPartTimeData.SpawnInterval[1], GymPartTimeData.SpawnInterval[2]),
        resolvedCount = 0, expiredCount = 0, timelyCount = 0, mistakes = 0,
        baseReward = math.random(GymPartTimeData.BaseReward[1], GymPartTimeData.BaseReward[2]),
        npcEncounter = SelectNpcEvent(state, options.npcRoll, options.npcId), npcSpawned = false,
        npcSticker = SelectNpcSticker(state, options.stickerRoll, options.stickerNpcId),
        npcStickerShown = false, activeSticker = nil,
        npcBonusEarned = 0, completed = false, settled = false,
    }
    local decorativeSticker = GymPartTimeData.DecorativeStickerAt(partTime.shiftSequence)
    shift.decorativeStickerId = decorativeSticker and decorativeSticker.id or nil
    shift.currentIncome = shift.baseReward
    for _ = 1, GymPartTimeData.InitialEventCount do SpawnEvent(shift) end
    partTime.currentShift = shift
    print(string.format("[GymPartTime] shift started id=%s duration=%ds target=%d npc=%s",
        shift.id, shift.duration, shift.totalEventsTarget,
        tostring(shift.npcEncounter and shift.npcEncounter.id or "none")))
    return shift, nil
end

function GymPartTimeService.Tick(state, nowMs)
    local shift = GymPartTimeService.Ensure(state).currentShift
    if not shift or shift.completed or shift.settled then return false, false, false end
    nowMs = tonumber(nowMs) or 0
    if not shift.lastTickMs or nowMs < shift.lastTickMs then
        shift.lastTickMs = nowMs
        return true, false, false
    end
    local delta = math.min(1, math.max(0, (nowMs - shift.lastTickMs) / 1000))
    shift.lastTickMs = nowMs
    if delta <= 0 then return false, false, false end
    local previousSecond = math.ceil(shift.remainingTime or 0)
    if shift.activeSticker then
        shift.activeSticker.remaining = math.max(0, (shift.activeSticker.remaining or 2.5) - delta)
        if shift.activeSticker.remaining <= 0 then
            shift.activeSticker = nil
            return true, false, true
        end
        return false, false, false
    end
    if shift.npcSticker and not shift.npcStickerShown and not shift.activeEventId
        and (shift.resolvedCount or 0) >= (shift.stickerAfter or 2) then
        shift.npcStickerShown = true
        shift.activeSticker = Copy(shift.npcSticker)
        shift.activeSticker.remaining = 2.5
        return true, true, true
    end
    local activeEvent = FindEvent(shift, shift.activeEventId)
    if activeEvent and (activeEvent.npcIntroRemaining or 0) > 0 then
        activeEvent.npcIntroRemaining = math.max(0, activeEvent.npcIntroRemaining - delta)
        local introFinished = activeEvent.npcIntroRemaining <= 0
        return introFinished, false, introFinished
    end
    shift.remainingTime = math.max(0, (shift.remainingTime or 0) - delta)
    shift.elapsedTime = (shift.elapsedTime or 0) + delta
    shift.nextSpawnIn = (shift.nextSpawnIn or 0) - delta
    local persist = false
    local timingChanged = false
    for _, event in ipairs(shift.events or {}) do
        if event.state == "pending" then
            event.waited = (event.waited or 0) + delta
            if event.waited >= (event.expireTime or 30) then
                event.state = "expired"
                shift.expiredCount = shift.expiredCount + 1
                print(string.format("[GymPartTime] event expired id=%s", tostring(event.definitionId)))
                persist = true
            end
        elseif event.state == "active" and event.interactionType == "TIMING" then
            local position = (event.timingPosition or 0) + (event.timingDirection or 1) * delta * 0.75
            if position >= 1 then position = 1; event.timingDirection = -1
            elseif position <= 0 then position = 0; event.timingDirection = 1 end
            event.timingPosition = position
            timingChanged = true
        end
    end
    if shift.remainingTime > 0 and shift.nextSpawnIn <= 0 and SpawnEvent(shift) then
        shift.nextSpawnIn = math.random(GymPartTimeData.SpawnInterval[1], GymPartTimeData.SpawnInterval[2])
        persist = true
    end
    if shift.remainingTime <= 0 then
        shift.timeExpired = true
        if not shift.activeEventId then persist = FinishShift(shift) or persist end
    end
    local structureChanged = persist
    return previousSecond ~= math.ceil(shift.remainingTime or 0)
        or structureChanged or timingChanged, persist, structureChanged
end

FindEvent = function(shift, eventId)
    for _, event in ipairs(shift and shift.events or {}) do
        if event.id == eventId then return event end
    end
    return nil
end

function GymPartTimeService.ActivateEvent(state, eventId)
    local shift = GymPartTimeService.Ensure(state).currentShift
    if not shift or shift.completed then return nil, "本班已经结束。" end
    local event = FindEvent(shift, eventId)
    if not event or event.state ~= "pending" then return nil, "这件事已经不在等待处理。" end
    if shift.activeEventId then return nil, "先处理当前已经打开的事情。" end
    event.state = "active"
    shift.activeEventId = event.id
    return event, nil
end

function GymPartTimeService.ReturnToFloor(state)
    local shift = GymPartTimeService.Ensure(state).currentShift
    local event = FindEvent(shift, shift and shift.activeEventId)
    if event and event.state == "active" then event.state = "pending" end
    if shift then shift.activeEventId = nil end
    return shift
end

local function ResolveEvent(state, shift, event, timely)
    local incomeBefore = CurrentIncome(shift)
    event.state = "resolved"
    event.timely = timely == true
    shift.activeEventId = nil
    shift.resolvedCount = shift.resolvedCount + 1
    if timely then shift.timelyCount = shift.timelyCount + 1 end
    if event.npcEventId then
        shift.npcBonusEarned = shift.npcBonusEarned + (event.npcBonus or 0)
        if (event.trustDelta or 0) ~= 0 then
            NpcRelationshipService.ChangeTrust(state, event.npcId, event.trustDelta)
            NpcRelationshipService.RecordInteraction(state, event.npcId, { count = 1 })
        end
    end
    shift.currentIncome = CurrentIncome(shift)
    event.feedbackReward = math.max(0, shift.currentIncome - incomeBefore)
    print(string.format("[GymPartTime] event resolved id=%s timely=%s mistakes=%d",
        tostring(event.definitionId), tostring(timely == true), event.mistakes or 0))
    if shift.timeExpired then FinishShift(shift) end
end

function GymPartTimeService.SubmitInteraction(state, eventId, payload)
    payload = payload or {}
    local shift = GymPartTimeService.Ensure(state).currentShift
    local event = FindEvent(shift, eventId)
    if not shift or not event or event.state ~= "active" then
        return nil, "当前操作已经结束。"
    end
    if event.interactionType == "SELECT_ITEM" or event.interactionType == "FIND_OBJECT" then
        if payload.id ~= event.correct then
            event.mistakes = event.mistakes + 1; shift.mistakes = shift.mistakes + 1
            return shift, "不是这个。再看一眼。"
        end
        ResolveEvent(state, shift, event, (event.waited or 0) <= (event.expireTime or 30) * 0.55)
    elseif event.interactionType == "MATCH" then
        local item = nil
        for _, candidate in ipairs(event.matchItems or {}) do
            if candidate.id == payload.itemId then item = candidate; break end
        end
        if not item or item.matched then return shift, "先选择一件还没归位的器械。" end
        if payload.slotId ~= item.slotId then
            event.mistakes = event.mistakes + 1; shift.mistakes = shift.mistakes + 1
            return shift, "重量对不上。没有扣钱，再放一次。"
        end
        item.matched = true
        local complete = true
        for _, candidate in ipairs(event.matchItems or {}) do
            if not candidate.matched then complete = false; break end
        end
        if complete then ResolveEvent(state, shift, event,
            (event.waited or 0) <= (event.expireTime or 30) * 0.65) end
    elseif event.interactionType == "TIMING" then
        local window = event.timingWindow or { 0.4, 0.65 }
        local position = event.timingPosition or 0
        local accurate = position >= window[1] and position <= window[2]
        local near = position >= window[1] - 0.16 and position <= window[2] + 0.16
        if not near then event.mistakes = event.mistakes + 1; shift.mistakes = shift.mistakes + 1 end
        event.timingAccurate = accurate
        event.timingQuality = accurate and "漂亮保护" or near and "正常保护" or "手忙脚乱"
        event.resolvedText = event.timingQuality .. "，杠铃安全回架。"
        ResolveEvent(state, shift, event, accurate or near)
    elseif event.interactionType == "HOLD" then
        event.holdProgress = math.max(event.holdProgress or 0,
            math.min(1, tonumber(payload.progress) or 0))
        if event.holdProgress >= 1 then
            ResolveEvent(state, shift, event,
                (event.waited or 0) <= (event.expireTime or 30) * 0.65)
        end
    elseif event.interactionType == "DRAG_CLEAN" then
        event.cleanProgress = math.min(event.requiredStrokes or 5,
            (event.cleanProgress or 0) + math.max(0, tonumber(payload.strokes) or 0))
        if event.cleanProgress >= (event.requiredStrokes or 5) then
            ResolveEvent(state, shift, event,
                (event.waited or 0) <= (event.expireTime or 30) * 0.65)
        end
    end
    return shift, nil
end

-- Compatibility for callers holding an old three-task action. Old active
-- shifts are migrated away by Ensure; new UI uses SubmitInteraction.
function GymPartTimeService.SubmitTask(state, taskId, optionId)
    return nil, "兼职玩法已经更新，请重新进入本班现场。"
end

function GymPartTimeService.CancelShift(state)
    local partTime = GymPartTimeService.Ensure(state)
    if not partTime.currentShift then return true end
    if partTime.currentShift.settled then partTime.currentShift = nil; return true end
    partTime.currentShift = nil
    return true
end

function GymPartTimeService.SettleShift(state, ledger)
    local partTime = GymPartTimeService.Ensure(state)
    local shift = partTime.currentShift
    if not shift then return nil, "当前没有可以结算的兼职。" end
    if shift.settled then return shift, nil end
    if not shift.completed then return nil, "本班还没有结束。" end
    if partTime.usedThisMonth >= GymPartTimeData.MaxPerMonth then
        return nil, "本月兼职次数已经用完。"
    end
    shift.totalReward = math.max(0, shift.pendingReward or shift.baseReward or 0)
    EconomySystem.Earn(state, ledger, shift.totalReward, "gym_part_time:" .. shift.id)
    UnifiedState.ApplyDelta(state, ledger, "gym_part_time:" .. shift.id,
        "liveState.energy", -GymPartTimeData.EnergyCostPerShift)
    shift.energyCost = GymPartTimeData.EnergyCostPerShift
    shift.settled = true
    shift.settledMonthKey = partTime.monthKey
    partTime.usedThisMonth = partTime.usedThisMonth + 1
    table.insert(partTime.history, Copy({
        id = shift.id, monthKey = shift.monthKey, totalReward = shift.totalReward,
        energyCost = shift.energyCost, resolvedCount = shift.resolvedCount,
        expiredCount = shift.expiredCount, mistakes = shift.mistakes,
        evaluation = shift.evaluation, npcEventId = shift.npcEncounter and shift.npcEncounter.id,
        settled = true,
    }))
    print(string.format("[GymPartTime] shift settled id=%s reward=%d used=%d",
        shift.id, shift.totalReward, partTime.usedThisMonth))
    return shift, nil
end

function GymPartTimeService.LeaveSettlement(state)
    local partTime = GymPartTimeService.Ensure(state)
    if partTime.currentShift and partTime.currentShift.settled then
        partTime.currentShift = nil
        return true
    end
    return false
end

return GymPartTimeService
