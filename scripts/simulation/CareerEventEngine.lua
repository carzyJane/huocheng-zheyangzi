local CareerEventData = require("data.CareerEventData")
local OccupationalConditionSystem = require("simulation.OccupationalConditionSystem")

local CareerEventEngine = {}

local function UsedCareerEventIds(state)
    local used = {}
    for _, ledger in ipairs(state.history or {}) do
        for _, event in ipairs(ledger.events or {}) do
            if event.category == "career" then used[event.id] = true end
        end
    end
    return used
end

function CareerEventEngine.Select(state, polarityRoll, eventRoll)
    local pool = CareerEventData.PoolFor(state)
    local positiveThreshold = 50 - OccupationalConditionSystem.CareerNegativeEventChanceBonus(state)
    local polarity = (polarityRoll or math.random(1, 100)) <= positiveThreshold and "正面" or "负面"
    local used = UsedCareerEventIds(state)
    local candidates = {}
    for _, event in ipairs(pool) do
        if event.polarity == polarity and not used[event.id] then
            table.insert(candidates, event)
        end
    end
    if #candidates == 0 then
        for _, event in ipairs(pool) do
            if event.polarity == polarity then table.insert(candidates, event) end
        end
    end
    if #candidates == 0 then return nil end
    local index = eventRoll and math.max(1, math.min(#candidates, eventRoll))
        or math.random(1, #candidates)
    return candidates[index]
end

return CareerEventEngine
