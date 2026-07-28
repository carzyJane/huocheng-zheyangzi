local UnifiedState = require("core.UnifiedState")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local ActiveBuffSystem = require("simulation.ActiveBuffSystem")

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
        if effect.key == "trust" or effect.key == nil then
            NpcRelationshipService.ChangeTrust(state, effect.npcId, effect.value)
        end
    elseif effect.type == "ADD_SHARED_EXPERIENCE" then
        NpcRelationshipService.AddSharedExperience(state, effect.npcId, effect.value)
    elseif effect.type == "SET_NPC_TRUST" then
        NpcRelationshipService.SetTrust(state, effect.npcId, effect.value)
    elseif effect.type == "ADD_NPC_AFFINITY" then
        NpcRelationshipService.ChangeAffinity(state, effect.npcId, effect.key, effect.value)
    elseif effect.type == "ADD_NPC_COUNTER" then
        NpcRelationshipService.AddCounter(state, effect.npcId, effect.key, effect.value)
    elseif effect.type == "SET_RELATIONSHIP_RESULT" then
        NpcRelationshipService.ResolveRelationshipResult(state, effect.npcId, effect.value)
    elseif effect.type == "SET_NPC_STATE" then
        NpcRelationshipService.SetCurrentState(state, effect.npcId, effect.value)
    elseif effect.type == "SET_NPC_STATE_BY_RELATIONSHIP" then
        local npcState = NpcRelationshipService.EnsureState(state, effect.npcId)
        local relationshipResult = npcState and npcState.relationshipResult
        local value = effect.values and effect.values[relationshipResult]
            or effect.defaultValue
        if value then NpcRelationshipService.SetCurrentState(state, effect.npcId, value) end
    elseif effect.type == "SET_NPC_AWARENESS" then
        NpcRelationshipService.SetAwareness(state, effect.npcId, effect.value)
    elseif effect.type == "ADD_NPC_FLAG" then
        NpcRelationshipService.SetRevealedFlag(state, effect.npcId, effect.key, effect.value)
    elseif effect.type == "SET_NPC_STORY_STAGE" then
        NpcRelationshipService.SetStoryStage(state, effect.npcId, effect.value)
    elseif effect.type == "SET_NPC_AVAILABILITY" then
        NpcRelationshipService.SetAvailability(state, effect.npcId, effect)
    elseif effect.type == "SET_NPC_LOCATIONS" then
        NpcRelationshipService.SetCurrentLocations(state, effect.npcId, effect.value)
    elseif effect.type == "UNLOCK_TRAINING_LOCATION" then
        state.unlockedTrainingLocations = state.unlockedTrainingLocations or {}
        state.newTrainingLocationIds = state.newTrainingLocationIds or {}
        local alreadyUnlocked = false
        for _, locationId in ipairs(state.unlockedTrainingLocations) do
            if locationId == effect.value then alreadyUnlocked = true break end
        end
        if not alreadyUnlocked then
            table.insert(state.unlockedTrainingLocations, effect.value)
            table.insert(state.newTrainingLocationIds, effect.value)
        end
    elseif effect.type == "UNLOCK_ARUO_VENDING" then
        state.enhancementSystem = state.enhancementSystem or {}
        local enhancement = state.enhancementSystem
        enhancement.hiddenVendingUnlocked = true
        enhancement.mysteryDrugUses = enhancement.mysteryDrugUses or 0
        enhancement.unlockedMonth = enhancement.unlockedMonth
            or (state.time and (state.time.absoluteMonth or state.time.month) or 1)
    elseif effect.type == "ADD_ACTIVE_BUFF" then
        ActiveBuffSystem.Add(state, ledger, effect.value)
    elseif effect.type == "STATE_DELTA" or effect.type == "ABNORMAL_PART" then
        UnifiedState.ApplyEffects(state, ledger, sourceId or "unknown", { effect })
    end
end

function EffectExecutor.ApplyAll(effects, state, ledger, sourceId)
    local pendingBuffCategories = {}
    for _, effect in ipairs(effects or {}) do
        if effect.type == "ADD_ACTIVE_BUFF" and effect.value then
            local category = effect.value.category or "other"
            if pendingBuffCategories[category] or ActiveBuffSystem.HasCategory(state, category) then
                print("[EffectExecutor] blocked overlapping active buff: " .. tostring(category))
                return false
            end
            pendingBuffCategories[category] = true
        end
    end
    for _, effect in ipairs(effects or {}) do
        local adjusted = effect
        if effect.type == "STATE_DELTA" and effect.target == "liveState.energy"
            and effect.delta > 0 and effect.ignoreStressRecoveryPenalty ~= true then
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
    return true
end

return EffectExecutor
