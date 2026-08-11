local GameState = require("core.GameState")
local GymPartTimeData = require("data.GymPartTimeData")
local GymPartTimeService = require("simulation.GymPartTimeService")

local function ResolveEvent(state, event)
    assert(GymPartTimeService.ActivateEvent(state, event.id))
    if event.interactionType == "SELECT_ITEM" or event.interactionType == "FIND_OBJECT" then
        assert(GymPartTimeService.SubmitInteraction(state, event.id, { id = event.correct }))
    elseif event.interactionType == "MATCH" then
        for _, item in ipairs(event.matchItems or {}) do
            assert(GymPartTimeService.SubmitInteraction(state, event.id, {
                itemId = item.id, slotId = item.slotId,
            }))
        end
    elseif event.interactionType == "HOLD" then
        assert(GymPartTimeService.SubmitInteraction(state, event.id, { progress = 1 }))
    elseif event.interactionType == "DRAG_CLEAN" then
        assert(GymPartTimeService.SubmitInteraction(state, event.id, {
            strokes = event.requiredStrokes or 5,
        }))
    elseif event.interactionType == "TIMING" then
        local window = event.timingWindow or { 0.4, 0.65 }
        event.timingPosition = (window[1] + window[2]) * 0.5
        assert(GymPartTimeService.SubmitInteraction(state, event.id, { action = "tap" }))
    else
        error("unsupported interaction type: " .. tostring(event.interactionType))
    end
end

local function FirstPending(shift)
    for _, event in ipairs(shift.events or {}) do
        if event.state == "pending" then return event end
    end
    return nil
end

function Start()
    math.randomseed(20260811)
    local combinations = {}
    local allTypes = {}
    for sample = 1, 5 do
        local state = GameState.CreateNew("JUST_TRY", "KEEP_REGULAR", { 2, 2 }, {})
        state.currentLedger = { year = 1, month = 1, statChanges = {}, healthLocationActionsUsed = 0 }
        local shift = assert(GymPartTimeService.StartShift(state, {
            npcRoll = 101, stickerRoll = 101,
        }))
        GymPartTimeService.Tick(state, 0)
        for second = 1, 90 do
            local event = FirstPending(shift)
            if event and not shift.completed then ResolveEvent(state, event) end
            GymPartTimeService.Tick(state, second * 1000)
            if shift.completed then break end
        end
        assert(shift.completed, "shift did not finish")
        assert(shift.generatedCount >= GymPartTimeData.EventCount[1], "too few dynamic events")
        local ids, unique = {}, {}
        for _, event in ipairs(shift.events or {}) do
            assert(not unique[event.definitionId], "duplicate event in one shift")
            unique[event.definitionId] = true
            allTypes[event.interactionType] = true
            table.insert(ids, event.definitionId)
        end
        combinations[table.concat(ids, ">")]= true
        assert(GymPartTimeService.SettleShift(state, state.currentLedger))
        assert(GymPartTimeService.Status(state).used == 1, "shift usage did not settle")
        print(string.format("[GymPartTimeSmoke] shift=%d events=%s reward=%d",
            sample, table.concat(ids, ","), shift.totalReward or 0))
    end
    local combinationCount, typeCount = 0, 0
    for _ in pairs(combinations) do combinationCount = combinationCount + 1 end
    for _ in pairs(allTypes) do typeCount = typeCount + 1 end
    assert(combinationCount >= 2, "five shifts produced the same queue")
    assert(typeCount >= 5, "five shifts did not expose five operation types")
    print(string.format("[GymPartTimeSmoke] PASS combinations=%d types=%d",
        combinationCount, typeCount))
end
