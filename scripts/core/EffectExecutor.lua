local UnifiedState = require("core.UnifiedState")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local ActiveBuffSystem = require("simulation.ActiveBuffSystem")
local CareerMajorEventService = require("simulation.CareerMajorEventService")
local LifeStatusMajorEventService = require("simulation.LifeStatusMajorEventService")
local JingTaiService = require("simulation.JingTaiService")
local ZhouKaidanService = require("simulation.ZhouKaidanService")
local TrainingLocationService = require("simulation.TrainingLocationService")
local BodyAgentService = require("simulation.BodyAgentService")

local EffectExecutor = {}

local function Clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

local function AppendSelectedResult(ledger, text)
    if not ledger or not text then return end
    ledger.selectedResultText = ledger.selectedResultText or {}
    if type(ledger.selectedResultText) == "table" then
        table.insert(ledger.selectedResultText, text)
    end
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
    elseif effect.type == "ZHOU_RECORD_SPEND" then
        ZhouKaidanService.RecordSpend(state, effect.value, effect.hasAnnualPackage)
    elseif effect.type == "ZHOU_CLOSE_ROMANCE" then
        ZhouKaidanService.CloseRomance(state, ledger, effect.mode)
    elseif effect.type == "SET_RELATIONSHIP_RESULT" then
        NpcRelationshipService.ResolveRelationshipResult(state, effect.npcId, effect.value)
    elseif effect.type == "QUEUE_NPC_EVENT" then
        if effect.npcId and effect.eventId then
            NpcRelationshipService.QueuePendingEvent(state, effect.npcId, effect.eventId)
        end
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
        TrainingLocationService.Unlock(state, effect.value, effect.sourceEventId or sourceId)
    elseif effect.type == "MARK_TRAINING_LOCATION_CONDITION" then
        TrainingLocationService.MarkConditionMet(
            state, effect.value, effect.sourceEventId or sourceId
        )
    elseif effect.type == "DEFER_TRAINING_LOCATION_UNLOCK" then
        TrainingLocationService.DeferUnlock(state, effect.value, effect.months)
    elseif effect.type == "SHORTEN_ANOMALY_RECOVERY" then
        TrainingLocationService.ShortenAnomalyRecovery(
            state, ledger, effect.sourceEventId or sourceId
        )
    elseif effect.type == "UNLOCK_ARUO_VENDING" then
        state.enhancementSystem = state.enhancementSystem or {}
        local enhancement = state.enhancementSystem
        enhancement.hiddenVendingUnlocked = true
        enhancement.mysteryDrugUses = enhancement.mysteryDrugUses or 0
        enhancement.unlockedMonth = enhancement.unlockedMonth
            or (state.time and (state.time.absoluteMonth or state.time.month) or 1)
    elseif effect.type == "ADD_ACTIVE_BUFF" then
        ActiveBuffSystem.Add(state, ledger, effect.value)
    elseif effect.type == "ADD_CAREER_TAG" then
        CareerMajorEventService.AddTag(state, effect.value)
    elseif effect.type == "ADD_LIFE_MAJOR_TAG" then
        LifeStatusMajorEventService.AddTag(state, effect.value)
    elseif effect.type == "CHANGE_LIFE_STATUS" then
        LifeStatusMajorEventService.ChangeStatus(state, effect.dimension, effect.value, effect)
    elseif effect.type == "QUEUE_LIFE_FOLLOWUP" then
        LifeStatusMajorEventService.QueueFollowup(state, effect.value)
    elseif effect.type == "START_CHILD_PLAN" then
        LifeStatusMajorEventService.StartChildPlan(state, effect.route, effect.months)
    elseif effect.type == "ADD_JING_TAI_RECORD" then
        local record = effect.value or {}
        JingTaiService.AddRecord(state, record.id, record.text)
    elseif effect.type == "UNLOCK_BODY_AGENT_READER" then
        BodyAgentService.UnlockThoughtReader(state, effect.npcId)
    elseif effect.type == "SET_BODY_AGENT_EXPRESSION" then
        BodyAgentService.SetMonthlyExpression(state, effect.value)
    elseif effect.type == "ADD_CAREER_MODIFIER" then
        CareerMajorEventService.AddModifier(state, effect.value)
    elseif effect.type == "ADJUST_MONTHLY_INCOME" then
        CareerMajorEventService.AdjustMonthlyIncome(state, effect.value)
    elseif effect.type == "CHANGE_CAREER" then
        CareerMajorEventService.ChangeCareer(state, effect.value)
    elseif effect.type == "ENTER_UNEMPLOYMENT" then
        CareerMajorEventService.EnterUnemployment(state)
    elseif effect.type == "ROLL_UNEMPLOYMENT" then
        if math.random(1, 100) <= (effect.chancePercent or 50) then
            if CareerMajorEventService.EnterUnemployment(state) then
                AppendSelectedResult(ledger, "公司替你完成了决定：进入失业状态。")
            end
        else
            AppendSelectedResult(ledger, "这次岗位暂时留下了你。")
        end
    elseif effect.type == "ADD_MONEY" then
        state.economy = state.economy or {
            balance = 0, totalEarned = 0, totalSpent = 0,
            ownedItems = {}, itemCharges = {}, purchaseHistory = {}, incomeSettlements = {},
        }
        local delta = effect.value or 0
        state.economy.balance = math.max(0, (state.economy.balance or 0) + delta)
        if delta >= 0 then
            state.economy.totalEarned = (state.economy.totalEarned or 0) + delta
        else
            state.economy.totalSpent = (state.economy.totalSpent or 0) - delta
        end
        ledger.moneyChanges = ledger.moneyChanges or {}
        table.insert(ledger.moneyChanges, {
            sourceId = sourceId or "career_major", delta = delta,
            balance = state.economy.balance,
        })
    elseif effect.type == "ADD_INJURY_RISK_REDUCTION_CHARGE" then
        state.crossEventBonuses = state.crossEventBonuses or {}
        local bonuses = state.crossEventBonuses
        bonuses.injuryRiskReductionCharges = math.max(
            0,
            (bonuses.injuryRiskReductionCharges or 0) + (effect.value or 1)
        )
    elseif effect.type == "ADD_INJURY_RISK_INCREASE_CHARGE" then
        state.crossEventBonuses = state.crossEventBonuses or {}
        local bonuses = state.crossEventBonuses
        bonuses.injuryRiskIncreaseCharges = math.max(
            0,
            (bonuses.injuryRiskIncreaseCharges or 0) + (effect.value or 1)
        )
    elseif effect.type == "STATE_DELTA" or effect.type == "ABNORMAL_PART" then
        UnifiedState.ApplyEffects(state, ledger, sourceId or "unknown", { effect })
    end
end

function EffectExecutor.ApplyAll(effects, state, ledger, sourceId)
    local pendingBuffCategories = {}
    for _, effect in ipairs(effects or {}) do
        if effect.type == "ADD_ACTIVE_BUFF" and effect.value then
            if ActiveBuffSystem.IsRetired(effect.value.id) then return false end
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
    TrainingLocationService.CheckConditions(state)
    return true
end

return EffectExecutor
