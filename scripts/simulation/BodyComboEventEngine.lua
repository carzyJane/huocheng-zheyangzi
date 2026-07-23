local UnifiedState = require("core.UnifiedState")
local BodyComboEventData = require("data.BodyComboEventData")

local BodyComboEventEngine = {}

local function HasAnomalies(state)
    return next(state.activeAnomalies or {}) ~= nil
end

local function HasLevelFourAnomaly(state)
    for _, anomaly in pairs(state.activeAnomalies or {}) do
        if (anomaly.level or 1) >= 4 then return true end
    end
    return false
end

local MATCHERS = {
    health_zero_warning = function(live)
        return live.health <= 0
    end,
    energy_zero_warning = function(live)
        return live.energy <= 0
    end,
    stress_overload_warning = function(live)
        return live.stress >= 100
    end,
    serious_injury_warning = function(_, state)
        return HasLevelFourAnomaly(state)
    end,
    body_shutdown = function(live)
        return live.health <= 30 and live.energy <= 20 and live.stress >= 80
    end,
    continue_this_month = function(live)
        return live.health <= 55 and live.energy <= 30 and live.stress >= 60
    end,
    false_health = function(live)
        return live.health >= 60 and live.energy <= 25 and live.stress >= 70
    end,
    energy_without_health = function(live)
        return live.health <= 40 and live.energy >= 45 and live.stress < 60
    end,
    high_pressure_alertness = function(live)
        return live.health >= 55 and live.energy >= 55 and live.stress >= 75
    end,
    golden_window = function(live, state)
        return live.health >= 80 and live.energy >= 70 and live.stress <= 30 and not HasAnomalies(state)
    end,
}

function BodyComboEventEngine.Ensure(state)
    state.comboEventState = state.comboEventState or {
        lastTriggeredEventId = nil,
        lastTriggeredMonth = nil,
        lastMonthMatchedEventId = nil,
        monthsOutsideEventZone = {},
        bodyEventChanceBonus = 0,
        bodyEventChanceBonusRemainingMonths = 0,
    }
    local combo = state.comboEventState
    combo.monthsOutsideEventZone = combo.monthsOutsideEventZone or {}
    combo.bodyEventChanceBonus = combo.bodyEventChanceBonus or 0
    combo.bodyEventChanceBonusRemainingMonths = combo.bodyEventChanceBonusRemainingMonths or 0
    return combo
end

function BodyComboEventEngine.IsMatched(eventId, state)
    local risks = state.extremeRisksAtMonthStart or {}
    if eventId == "health_zero_warning" and (state.healthZeroAtMonthStart or risks.health) then return true end
    if eventId == "energy_zero_warning" and risks.energy then return true end
    if eventId == "stress_overload_warning" and risks.stress then return true end
    if eventId == "serious_injury_warning" and risks.seriousInjury then return true end
    local matcher = MATCHERS[eventId]
    if not matcher then return false end
    return matcher(UnifiedState.Ensure(state), state)
end

function BodyComboEventEngine.Select(state)
    local combo = BodyComboEventEngine.Ensure(state)
    local absoluteMonth = state.time.absoluteMonth or 1
    local selected = nil
    local matchedId = nil
    for _, event in ipairs(BodyComboEventData.Events) do
        local matched = BodyComboEventEngine.IsMatched(event.id, state)
        local outside = combo.monthsOutsideEventZone[event.id]
        if outside == nil then outside = 99 end
        local canTrigger = false
        if matched then
            if not matchedId then matchedId = event.id end
            if event.id == "health_zero_warning"
                or event.id == "energy_zero_warning"
                or event.id == "stress_overload_warning"
                or event.id == "serious_injury_warning"
                or event.id == "body_shutdown" then
                -- 危险状态不能被连续月份冷却静音。只要仍处于关机区间，
                -- 每个月都必须让玩家重新决定是否停止训练。
                canTrigger = true
            else
                canTrigger = outside >= 2
            end
        end
        if matched then combo.monthsOutsideEventZone[event.id] = 0
        else combo.monthsOutsideEventZone[event.id] = outside + 1 end
        if not selected and canTrigger then selected = event end
    end
    combo.lastMonthMatchedEventId = matchedId
    if selected then
        combo.lastTriggeredEventId = selected.id
        combo.lastTriggeredMonth = absoluteMonth
    end
    state.healthZeroAtMonthStart = nil
    state.extremeRisksAtMonthStart = nil
    return selected
end

function BodyComboEventEngine.ApplyChanceBonus(state, amount, months)
    local combo = BodyComboEventEngine.Ensure(state)
    combo.bodyEventChanceBonus = math.max(combo.bodyEventChanceBonus or 0, amount or 0)
    combo.bodyEventChanceBonusRemainingMonths = math.max(
        combo.bodyEventChanceBonusRemainingMonths or 0, months or 0
    )
end

function BodyComboEventEngine.AdvanceChanceBonusMonth(state)
    local combo = BodyComboEventEngine.Ensure(state)
    if combo.bodyEventChanceBonusRemainingMonths > 0 then
        combo.bodyEventChanceBonusRemainingMonths = combo.bodyEventChanceBonusRemainingMonths - 1
    end
    if combo.bodyEventChanceBonusRemainingMonths <= 0 then
        combo.bodyEventChanceBonusRemainingMonths = 0
        combo.bodyEventChanceBonus = 0
    end
end

function BodyComboEventEngine.ResolveVisits(value, plannedVisits)
    if type(value) == "number" then return math.max(0, value) end
    if value == "half" then return math.max(1, math.ceil(plannedVisits / 2)) end
    if value == "planned_plus_one" then return plannedVisits + 1 end
    return plannedVisits
end

return BodyComboEventEngine
