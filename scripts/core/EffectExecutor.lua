local EffectExecutor = {}

local function Clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

function EffectExecutor.AddFact(ledger, fact, amount)
    ledger.facts[fact] = (ledger.facts[fact] or 0) + (amount or 1)
end

function EffectExecutor.Apply(effect, state, ledger)
    if effect.type == "ADD_FACT" then
        EffectExecutor.AddFact(ledger, effect.value, effect.amount)
    elseif effect.type == "ADD_TENDENCY" then
        local current = state.tendencies[effect.key] or 0
        state.tendencies[effect.key] = Clamp(current + effect.value, -100, 100)
    elseif effect.type == "ADD_RELATION" then
        local relation = state.npcRelations[effect.npcId]
        if relation then
            relation[effect.key] = (relation[effect.key] or 0) + effect.value
        end
    elseif effect.type == "ADD_SHARED_EXPERIENCE" then
        local relation = state.npcRelations[effect.npcId]
        if relation then
            relation.sharedExperiences[effect.value] = true
        end
    end
end

function EffectExecutor.ApplyAll(effects, state, ledger)
    for _, effect in ipairs(effects or {}) do
        EffectExecutor.Apply(effect, state, ledger)
    end
end

return EffectExecutor
