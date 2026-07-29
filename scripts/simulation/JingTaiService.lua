local UnifiedState = require("core.UnifiedState")
local NpcRelationshipService = require("simulation.NpcRelationshipService")

local JingTaiService = {}

local NPC_ID = "jing_tai"

local function CurrentMonth(state)
    return state.time and (state.time.absoluteMonth or state.time.month) or 1
end

function JingTaiService.Ensure(state)
    state.jingTaiSystem = state.jingTaiSystem or {
        rescueUsed = false,
        secondLogin = false,
        records = {},
    }
    local system = state.jingTaiSystem
    system.rescueUsed = system.rescueUsed == true
    system.secondLogin = system.secondLogin == true
    system.records = system.records or {}
    return system
end

function JingTaiService.AddRecord(state, recordId, text)
    if not recordId then return false end
    local records = JingTaiService.Ensure(state).records
    records[recordId] = records[recordId] or {
        id = recordId,
        text = text or recordId,
        acquiredMonth = CurrentMonth(state),
    }
    return true
end

function JingTaiService.IsTrainingBlocked(state)
    local system = JingTaiService.Ensure(state)
    local now = CurrentMonth(state)
    return system.rescueMonth ~= nil
        and now > system.rescueMonth
        and now <= (system.trainingBlockedUntilMonth or system.rescueMonth)
end

function JingTaiService.TrainingBlockReason(state)
    if not JingTaiService.IsTrainingBlocked(state) then return nil end
    local remaining = math.max(
        0,
        (JingTaiService.Ensure(state).trainingBlockedUntilMonth or CurrentMonth(state))
            - CurrentMonth(state) + 1
    )
    return string.format("静态已经替你关闭高风险训练。剩余 %d 个月。", remaining)
end

function JingTaiService.BlockReasonForChoice(state, choice)
    if not JingTaiService.IsTrainingBlocked(state) or not choice then return nil end
    if choice.gameOver or choice.highIntensity or choice.highConsumption then
        return JingTaiService.TrainingBlockReason(state)
    end
    return nil
end

function JingTaiService.CanRescue(state, event, choice)
    if not event or not choice then return false end
    if choice.gameOverReason ~= "health_zero_continue_training" then return false end
    local system = JingTaiService.Ensure(state)
    if system.rescueUsed then return false end
    if not state.npcCompletedEvents or not state.npcCompletedEvents.hao_departure then
        return false
    end
    local npcState = NpcRelationshipService.GetState(state, NPC_ID)
    return npcState ~= nil and npcState.introCompleted == true
        and not npcState.permanentlyGone
end

function JingTaiService.TryRescue(state, ledger, event, choice)
    if not JingTaiService.CanRescue(state, event, choice) then return false end
    local system = JingTaiService.Ensure(state)
    local now = CurrentMonth(state)
    local live = UnifiedState.Ensure(state)
    UnifiedState.ApplyDelta(state, ledger, "jing_tai_rescue", "liveState.health", 12 - live.health)
    live = UnifiedState.Ensure(state)
    UnifiedState.ApplyDelta(state, ledger, "jing_tai_rescue", "liveState.energy", 3 - live.energy)
    live = UnifiedState.Ensure(state)
    UnifiedState.ApplyDelta(state, ledger, "jing_tai_rescue", "liveState.stress", 90 - live.stress)

    system.rescueUsed = true
    system.secondLogin = true
    system.rescueMonth = now
    system.trainingBlockedUntilMonth = now + 2
    system.rescueEventId = event.id
    JingTaiService.AddRecord(
        state,
        "second_login",
        "第二次上线：静态曾经把一次死亡结果拖回了零。"
    )

    local npcState = NpcRelationshipService.EnsureState(state, NPC_ID)
    if npcState then
        NpcRelationshipService.SetTrust(state, NPC_ID, math.max(45, npcState.trust or 0))
        npcState.interactionCount = math.max(6, npcState.interactionCount or 0)
        NpcRelationshipService.SetAvailability(state, NPC_ID, {
            temporarilyUnavailable = true,
            unavailableMonths = 6,
        })
        NpcRelationshipService.SetCurrentState(
            state,
            NPC_ID,
            "刚完成一次不属于正常权限范围的急救，暂时不准备出现。"
        )
        NpcRelationshipService.SetRevealedFlag(state, NPC_ID, "rescued_player_once", true)
        NpcRelationshipService.AddSharedExperience(state, NPC_ID, {
            id = "jing_tai_first_rescue",
            type = "RELATIONSHIP",
            text = "人生运行终止报告加载到一半时，她把你拖了回来。",
        })
        NpcRelationshipService.RefreshRelationshipStage(state, NPC_ID)
    end

    ledger.jingTaiRescue = true
    ledger.trainingBlocked = true
    ledger.absenceReason = "jing_tai_rescue_recovery"
    ledger.responseEvent.title = "《这次先不算》"
    ledger.responseEvent.body = "人生运行终止报告加载到 73%。静态把进度条拖回零，随后确认你还有呼吸。"
    ledger.selectedResultText = {
        "死亡判定已撤销。",
        "健康恢复至 12，精力降至 3，压力升至 90。",
        "静态：急救证不是复活币。这次先不算。",
        "接下来两个月禁止高风险训练。",
    }
    return true
end

return JingTaiService
