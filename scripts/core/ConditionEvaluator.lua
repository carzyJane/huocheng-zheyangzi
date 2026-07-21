local ConditionEvaluator = {}

local function HasFact(ledger, fact)
    return ledger and ledger.facts and (ledger.facts[fact] or 0) > 0
end

function ConditionEvaluator.Check(condition, state, ledger)
    if condition.type == "IDENTITY_SUBTYPE" then
        return state.identity.subtype == condition.value
    elseif condition.type == "IDENTITY_CATEGORY" then
        return state.identity.category == condition.value
    elseif condition.type == "MONTH_AT_LEAST" then
        return state.time.absoluteMonth >= condition.value
    elseif condition.type == "MONTH_EQUALS" then
        return state.time.month == condition.value
    elseif condition.type == "YEAR_EQUALS" then
        return state.time.year == condition.value
    elseif condition.type == "FACT" then
        return HasFact(ledger, condition.value)
    elseif condition.type == "NPC_STAGE" then
        local relation = state.npcRelations[condition.npcId]
        return relation and relation.stage == condition.value
    elseif condition.type == "TENDENCY_AT_LEAST" then
        return (state.tendencies[condition.key] or 0) >= condition.value
    end
    return true
end

function ConditionEvaluator.CheckAll(conditions, state, ledger)
    for _, condition in ipairs(conditions or {}) do
        if not ConditionEvaluator.Check(condition, state, ledger) then
            return false
        end
    end
    return true
end

return ConditionEvaluator
