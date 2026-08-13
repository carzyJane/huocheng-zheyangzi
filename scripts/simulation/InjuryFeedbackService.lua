local NpcRelationshipService = require("simulation.NpcRelationshipService")

local InjuryFeedbackService = {}

local PART_LABELS = { shoulder = "肩部", knee = "膝部", wrist = "手腕", waist = "腰部" }

local FEEDBACK = {
    shoulder = {
        [2] = {
            { npcId = "levi", title = "你今天左右不太一样", body = "莱维：你左边为什么先下班？\n\n你：没有吧。\n\n莱维：有。它已经回家了。" },
            { npcId = "zhou_kai_dan", title = "周序观察了一组", body = "周序：你这个动作主要练哪里？\n\n你：胸。\n\n周序：目前看主要练逃避。" },
        },
        [3] = {
            { npcId = "levi", title = "这已经不是热身能解决的", body = "莱维：今天别推了。\n\n你：我热开就好了。\n\n莱维：你这句话已经说三周了。" },
            { npcId = "a_ruo", title = "阿若今天没有推销", body = "阿若看了你一眼。\n\n阿若：今天不卖你东西。\n\n你：为什么？\n\n阿若：我这里没有新身体。" },
        },
        [4] = { { npcId = "levi", title = "莱维开始确认你的路线", body = "莱维：出口在那边。\n\n你：我知道。\n\n莱维：很好。现在用它。" } },
    },
    knee = {
        [2] = { { npcId = "kun_kun", title = "这个动作以前不是这样的", body = "昆坤：你深蹲怎么突然有个人风格了？\n\n你：什么风格？\n\n昆坤：避难风格。" } },
        [3] = { { npcId = "kun_kun", title = "昆坤第一次劝人少练", body = "昆坤：要不你去医院看看。\n\n你看着他。\n\n昆坤：别这么看我。我也没想到这句话会从我嘴里出来。" } },
        [4] = { { npcId = "zhou_kai_dan", title = "今天不讨论训练计划", body = "周序：医院。\n\n你：今天练腿。\n\n周序：我刚才说的就是今天的训练计划。" } },
    },
    wrist = {
        [2] = { { npcId = "zhou_kai_dan", title = "握法发生了一点变化", body = "周序盯了一会你的手。\n\n周序：你不是在握杠。你在跟它协商。" } },
        [3] = { { npcId = "tang_bo", title = "你看起来很努力", body = "唐薄：你为什么每拿一个东西都要换手？\n\n你：训练左右平衡。\n\n唐薄：你现在左右都不平衡。" } },
        [4] = { { npcId = "kun_kun", title = "器械决定回避你", body = "昆坤把哑铃从你面前拿走。\n\n你：我还没用。\n\n昆坤：它今天请假。" } },
    },
    waist = {
        [2] = { { npcId = "tang_bo", title = "你捡东西开始有仪式感了", body = "唐薄：你捡个水杯为什么要准备这么久？\n\n你：稳定核心。\n\n唐薄：水杯掉地上三分钟了。" } },
        [3] = { { npcId = "zhou_kai_dan", title = "保温杯停止了移动", body = "周序把保温杯放下。\n\n周序：医院。\n\n你：这么严重？\n\n周序：我连杯子都放下了。" } },
        [4] = { { npcId = "tang_bo", title = "唐薄终于认真看了你一眼", body = "唐薄：你是不是应该去医院？\n\n你：还行。\n\n唐薄：你刚才转身用了十二步。" } },
    },
}

local function Available(state, npcId)
    if not NpcRelationshipService.IsIntroduced(state, npcId) then return false end
    local npcState = NpcRelationshipService.GetState(state, npcId)
    return npcState and npcState.isActive ~= false and not npcState.permanentlyGone
        and not npcState.temporarilyUnavailable
end

local function Pick(state, partId, level)
    local candidates = FEEDBACK[partId] and FEEDBACK[partId][level] or {}
    local available = {}
    for _, candidate in ipairs(candidates) do
        if Available(state, candidate.npcId) then table.insert(available, candidate) end
    end
    if #available == 0 then return nil end
    local month = state.time and (state.time.absoluteMonth or state.time.month) or 1
    return available[((month + level) % #available) + 1]
end

function InjuryFeedbackService.RecordChanges(state, ledger, startIndex)
    ledger.injuryFeedbackRecords = ledger.injuryFeedbackRecords or {}
    state.injuryFeedbackHistory = state.injuryFeedbackHistory or {}
    local month = state.time and (state.time.absoluteMonth or state.time.month) or 1
    for index = (startIndex or 0) + 1, #(ledger.bodyConditionChanges or {}) do
        local change = ledger.bodyConditionChanges[index]
        local level = math.max(1, math.min(4, change.level or 1))
        if (change.kind == "NEW_ANOMALY" or change.kind == "LEVEL_WORSENED"
            or change.kind == "RECURRENCE") and level >= 2 then
            local key = tostring(change.partId) .. ":" .. tostring(level)
            local lastMonth = state.injuryFeedbackHistory[key]
            if not lastMonth or month - lastMonth >= 3 or level == 4 then
                local selected = Pick(state, change.partId, level)
                local part = change.part or PART_LABELS[change.partId] or change.partId
                table.insert(ledger.injuryFeedbackRecords, {
                    id = string.format("injury-feedback:%s:%d:%d", change.partId, level, index),
                    type = "health", severity = level >= 4 and "critical" or "warning",
                    priority = level >= 4 and 115 or (level == 3 and 92 or 72),
                    title = selected and ("《" .. selected.title .. "》")
                        or (level >= 3 and "身体的动作已经开始变形" or "动作开始有点不一样"),
                    summary = string.format("【来自于：%s异常 Lv.%d】\n%s", part, level,
                        selected and selected.body or "那个部位正在让其他动作替它完成工作。"),
                    npcId = selected and selected.npcId or nil,
                })
                state.injuryFeedbackHistory[key] = month
            end
        end
    end
end

function InjuryFeedbackService.ApplyRisk(state, targetPartId, multiplier, months, sourcePartId)
    state.compensationRisks = state.compensationRisks or {}
    state.compensationRisks[targetPartId] = {
        multiplier = math.max(multiplier or 1.5,
            state.compensationRisks[targetPartId] and state.compensationRisks[targetPartId].multiplier or 1),
        -- Month-start ticking happens before the next event roll; keep one extra
        -- internal tick so a displayed "持续1个月" risk actually affects that month.
        remainingMonths = math.max((months or 2) + 1,
            state.compensationRisks[targetPartId]
                and state.compensationRisks[targetPartId].remainingMonths or 0),
        sourcePartId = sourcePartId,
    }
end

function InjuryFeedbackService.RiskMultiplier(state, partId)
    local risk = state.compensationRisks and state.compensationRisks[partId]
    return risk and risk.remainingMonths > 0 and risk.multiplier or 1
end

function InjuryFeedbackService.AdvanceMonth(state)
    for partId, risk in pairs(state.compensationRisks or {}) do
        risk.remainingMonths = math.max(0, (risk.remainingMonths or 1) - 1)
        if risk.remainingMonths == 0 then state.compensationRisks[partId] = nil end
    end
    for _, discomfort in pairs(state.temporaryJointDiscomforts or {}) do
        discomfort.remainingMonths = math.max(0, (discomfort.remainingMonths or 1) - 1)
    end
end

function InjuryFeedbackService.AddDiscomfort(state, id, label, months)
    state.temporaryJointDiscomforts = state.temporaryJointDiscomforts or {}
    state.temporaryJointDiscomforts[id] = {
        label = label, remainingMonths = (months or 1) + 1,
    }
end

function InjuryFeedbackService.EmergencyPrelude(state, partId, level)
    local selected = Pick(state, partId, level or 4)
    if not selected then return nil end
    local part = state.activeAnomalies and state.activeAnomalies[partId]
    local label = part and part.part or PART_LABELS[partId] or partId
    return string.format("【来自于：%s异常 Lv.%d】\n\n《%s》\n%s",
        label, level or 4, selected.title, selected.body)
end

return InjuryFeedbackService
