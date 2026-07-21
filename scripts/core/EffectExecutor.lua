local UnifiedState = require("core.UnifiedState")

local EffectExecutor = {}

local function Clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

function EffectExecutor.AddFact(ledger, fact, amount)
    ledger.facts[fact] = (ledger.facts[fact] or 0) + (amount or 1)
end

function EffectExecutor.Apply(effect, state, ledger, sourceId)
    if effect.type == "ADD_FACT" then
        EffectExecutor.AddFact(ledger, effect.value, effect.amount)
    elseif effect.type == "ADD_TENDENCY" then
        local current = state.tendencies[effect.key] or 0
        state.tendencies[effect.key] = Clamp(current + effect.value, -100, 100)
    elseif effect.type == "ADD_RELATION" then
        local relation = state.npcRelations[effect.npcId]
        if relation then
            relation[effect.key] = Clamp((relation[effect.key] or 0) + effect.value, -100, 100)
        end
    elseif effect.type == "ADD_SHARED_EXPERIENCE" then
        local relation = state.npcRelations[effect.npcId]
        if relation then
            relation.sharedExperiences[effect.value] = true
        end
    elseif effect.type == "STATE_DELTA" or effect.type == "ABNORMAL_PART" then
        UnifiedState.ApplyEffects(state, ledger, sourceId or "unknown", { effect })
    end
end

function EffectExecutor.ApplyAll(effects, state, ledger, sourceId)
    for _, effect in ipairs(effects or {}) do
        local adjusted = effect
        if effect.type == "STATE_DELTA" and effect.target == "liveState.energy" and effect.delta > 0 then
            local live = UnifiedState.Ensure(state)
            local factor = live.stress >= 80 and 0.6 or (live.stress >= 60 and 0.8 or 1)
            adjusted = {
                type = effect.type,
                target = effect.target,
                delta = math.floor(effect.delta * factor + 0.5),
            }
        end
        EffectExecutor.Apply(adjusted, state, ledger, sourceId)
    end
end

return EffectExecutor
