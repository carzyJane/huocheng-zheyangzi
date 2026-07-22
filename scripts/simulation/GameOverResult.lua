local UnifiedState = require("core.UnifiedState")

local GameOverResult = {}

local VERDICTS = {
    health_zero_continue_training = {
        title = "你把自己练成了一次性耗材",
        description = "健康归零后，你仍坚持训练。身体决定单方面解除合作。",
        finalTitle = "再去你会死",
        finalReason = "{subject}因拒绝停止而结束本局。",
        systemNote = "健康归零不是新的训练区间。该行为已阻止继续推进。",
    },
    stress_overload = {
        title = "你没有倒在杠铃下，先倒在了生活里",
        description = "长期压力超过系统承载上限。{subject}已停止响应。",
        finalTitle = "生活赢了",
        finalReason = "{subject}因长期超载而结束本局。",
        systemNote = "压力达到 100 后不会自动转换为意志力。",
    },
    energy_zero = {
        title = "你把疲劳当作热身，疲劳把你当作终点",
        description = "精力长期归零，但训练计划仍未取消。",
        finalTitle = "{subject}已耗尽",
        finalReason = "{subject}因持续耗尽而结束本局。",
        systemNote = "精力归零不代表进入隐藏状态。",
    },
    serious_injury = {
        title = "身体已经报警，你选择把声音关掉",
        description = "身体异常持续恶化，最终终止本次人生运行。",
        finalTitle = "这次真练不了了",
        finalReason = "{subject}因身体异常失控而结束本局。",
        systemNote = "身体异常不会因为忽略而自动关闭。",
    },
}

local NPC_CONFIGS = {
    lin_wen = {
        id = "lin_wen", name = "林稳", roleLabel = "退休物理老师", avatar = "稳",
        comments = {
            { id = "lin_stubborn", text = "训练可以停，嘴硬不会停。{subject}两个都没停。", weight = 10 },
            {
                id = "lin_health_zero", endReasons = { health_zero_continue_training = true },
                text = "身体早就告诉{subject}答案了。{subject}只是一直在改题目。", weight = 8,
            },
            {
                id = "lin_high_relation", minRelationship = 70,
                text = "{subject}不是不知道该停。{subject}只是不想承认这次必须停。", weight = 7,
            },
        },
    },
    kun_kun = {
        id = "kun_kun", name = "昆坤", roleLabel = "健身小帅", avatar = "昆",
        comments = {
            {
                id = "kunkun_health_zero", endReasons = { health_zero_continue_training = true },
                text = "{subject}每次都说今天随便练练，结果把自己练没了。", weight = 10,
            },
            {
                id = "kunkun_high_workout", minWorkoutCount = 80,
                text = "{subject}办卡的时候我以为最多来两个月。现在看，是我低估{subject}了，也高估身体了。", weight = 8,
            },
            {
                id = "kunkun_low_relation", maxRelationship = 30,
                text = "我和{subject}也不算很熟。主要是每次来都一副今天要狠狠干的样子。", weight = 5,
            },
        },
    },
    tang_bo = {
        id = "tang_bo", name = "唐薄", roleLabel = "健身账号博主", avatar = "薄",
        comments = {
            {
                id = "tang_last_angle", endReasons = { health_zero_continue_training = true },
                text = "{subject}最后一组练得不太好看。可惜这次不能删掉重拍。", weight = 10,
            },
            {
                id = "tang_high_workout", minWorkoutCount = 80,
                text = "训练次数挺好看的，结局角度不太行。", weight = 8,
            },
            {
                id = "tang_fallback",
                text = "{subject}总说数据不重要。现在系统把数据全留下了。", weight = 6,
            },
        },
    },
    jiahao_laiwei = {
        id = "jiahao_laiwei", name = "嘉豪莱维", roleLabel = "健身房装哥", avatar = "豪",
        comments = {
            {
                id = "jiahao_knew_it", text = "我当时就看出{subject}状态不对。只是当时没说。", weight = 10,
            },
            {
                id = "jiahao_health_zero", endReasons = { health_zero_continue_training = true },
                text = "健康归零其实也能练，前提是……算了，{subject}已经试过了。", weight = 8,
            },
            {
                id = "jiahao_low_relation", maxRelationship = 30,
                text = "{subject}动作其实有问题。我本来准备下次讲。", weight = 5,
            },
        },
    },
    zhou_kai_dan = {
        id = "zhou_kai_dan", name = "周开单", roleLabel = "私教销售", avatar = "周",
        comments = {
            { id = "zhou_card", text = "我早说过，年卡不是复活币。{subject}不听。", weight = 10 },
            {
                id = "zhou_refund", endReasons = { health_zero_continue_training = true },
                text = "人没了可以理解，卡是不退的。合同上写得很清楚。", weight = 8,
            },
            {
                id = "zhou_high_workout", minWorkoutCount = 80,
                text = "这张年卡确实练回本了。就是{subject}没回来。", weight = 8,
            },
        },
    },
    a_ruo = {
        id = "a_ruo", name = "阿若", roleLabel = "健美怪人", avatar = "若",
        comments = {
            { id = "aruo_health_bar", text = "太屌利了……{subject}把健康条打穿了，这操作很超前。", weight = 10 },
            {
                id = "aruo_anomaly", hasAnomaly = true,
                text = "身体出问题不能硬顶，要科学。像我这样。等一下，我刚才说到哪了？", weight = 8,
            },
            {
                id = "aruo_continue", lastChoiceType = "TRAIN",
                text = "{subject}最后还去训练了。太狠了。狠得有点不在了。", weight = 8,
            },
        },
    },
}

local NPC_ORDER = {
    "lin_wen", "tang_bo", "jiahao_laiwei", "kun_kun", "a_ruo", "zhou_kai_dan",
}

local function CountTable(items)
    local count = 0
    for _ in pairs(items or {}) do count = count + 1 end
    return count
end

local function SubjectFor(state)
    local name = tostring(state.playerName or ""):match("^%s*(.-)%s*$")
    return name ~= "" and name or "本人"
end

local function ReplaceSubject(text, subject)
    return (text:gsub("{subject}", subject))
end

local function TrainingTotals(history)
    local visits, effective = 0, 0
    for _, month in ipairs(history or {}) do
        local training = month.training or {}
        visits = visits + (training.actualVisits or training.gymVisits or 0)
        effective = effective + (training.effectiveSessions or 0)
    end
    return visits, effective
end

local function EventTouchesNpc(month, npcId)
    local eventId = month.responseEvent and month.responseEvent.id or ""
    local choiceId = month.selectedChoiceId or ""
    if eventId:find(npcId, 1, true) or choiceId:find(npcId, 1, true) then return true end
    for _, event in ipairs(month.events or {}) do
        if tostring(event.id or ""):find(npcId, 1, true) then return true end
    end
    return false
end

local function NpcInteractionCount(state, npcId, relation)
    local count = relation and (relation.interactionCount or 0) or 0
    count = count + CountTable(relation and relation.sharedExperiences)
    for _, month in ipairs(state.history or {}) do
        if EventTouchesNpc(month, npcId) then count = count + 1 end
    end
    return count
end

local function RelatedNpcs(state)
    local related = {}
    for _, npcId in ipairs(NPC_ORDER) do
        local relation = state.npcRelations and state.npcRelations[npcId]
        local interactions = NpcInteractionCount(state, npcId, relation)
        local relationship = relation and (relation.trust or relation.relationshipValue or 0) or 0
        if relationship > 0 or interactions > 0 or (relation and relation.relationshipResult) then
            table.insert(related, {
                config = NPC_CONFIGS[npcId], relation = relation or {},
                relationship = relationship, interactions = interactions,
                special = relation and relation.relationshipResult and 1 or 0,
                recency = relation and relation.monthsSinceLastSeen or 999,
            })
        end
    end
    table.sort(related, function(a, b)
        if a.special ~= b.special then return a.special > b.special end
        if a.relationship ~= b.relationship then return a.relationship > b.relationship end
        if a.interactions ~= b.interactions then return a.interactions > b.interactions end
        return a.recency < b.recency
    end)
    while #related > 4 do table.remove(related) end
    return related
end

local function MatchesComment(item, context, relationship)
    if item.endReasons and not item.endReasons[context.endReason] then return false end
    if item.minRelationship and relationship < item.minRelationship then return false end
    if item.maxRelationship and relationship > item.maxRelationship then return false end
    if item.minWorkoutCount and context.effectiveWorkoutCount < item.minWorkoutCount then return false end
    if item.hasAnomaly ~= nil and item.hasAnomaly ~= context.hasAnomaly then return false end
    if item.lastChoiceType and item.lastChoiceType ~= context.lastChoiceType then return false end
    return true
end

local function StableWeightedPick(items, salt)
    local total = 0
    for _, item in ipairs(items) do total = total + (item.weight or 1) end
    local hash = 0
    for index = 1, #salt do hash = (hash * 33 + salt:byte(index)) % 2147483647 end
    local target = (hash % math.max(1, total)) + 1
    local cursor = 0
    for _, item in ipairs(items) do
        cursor = cursor + (item.weight or 1)
        if target <= cursor then return item end
    end
    return items[1]
end

local function BuildNpcComments(state, context, related)
    local result = {}
    local subject = SubjectFor(state)
    for _, entry in ipairs(related) do
        local matched = {}
        for _, item in ipairs(entry.config.comments or {}) do
            if MatchesComment(item, context, entry.relationship) then table.insert(matched, item) end
        end
        local selected = StableWeightedPick(
            #matched > 0 and matched or entry.config.comments,
            entry.config.id .. ":" .. context.endReason .. ":" .. context.effectiveWorkoutCount
        )
        table.insert(result, {
            npcId = entry.config.id,
            npcName = entry.config.name,
            npcRoleLabel = entry.config.roleLabel,
            avatar = entry.config.avatar,
            comment = ReplaceSubject(selected.text, subject),
            commentId = selected.id,
        })
    end
    return result
end

local function BuildReplay(state, effectiveWorkoutCount, endReason)
    local items = {}
    local subject = SubjectFor(state)
    local function Add(id, text, priority)
        table.insert(items, { id = id, text = text, priority = priority })
    end
    for index = #(state.history or {}), 1, -1 do
        local month = state.history[index]
        local training = month.training or {}
        local visits = training.actualVisits or training.gymVisits or 0
        if visits > 0 then
            Add("last_workout", string.format(
                "最后一次到店：留下了 %d 次到店记录，%s称其为正常发挥",
                visits, subject
            ), 90)
            break
        end
    end
    if endReason == "health_zero_continue_training" then
        Add("fatal_choice", "健康归零后：仍选择继续训练", 100)
    elseif endReason == "stress_overload" then
        Add("fatal_stress", "压力达到上限后：" .. subject .. "仍按普通工作日处理", 100)
    elseif endReason == "energy_zero" then
        Add("fatal_energy", "精力长期归零后：训练计划仍未撤回", 100)
    elseif endReason == "serious_injury" then
        Add("fatal_injury", "身体异常持续恶化后：" .. subject .. "继续关闭提示音", 100)
    end
    if effectiveWorkoutCount > 0 then
        Add("effective_total", string.format("有效训练统计：%d 次", effectiveWorkoutCount), 70)
    end
    local anomalyCount = CountTable(state.activeAnomalies)
    if anomalyCount >= 3 then
        Add("anomalies", string.format("身体异常：%d 处同时存在", anomalyCount), 85)
    end
    local live = UnifiedState.Ensure(state)
    if live.stress >= 90 then
        Add("stress", "压力已经爆表，但" .. subject .. "认为睡一觉就好", 80)
    end
    table.sort(items, function(a, b) return a.priority > b.priority end)
    while #items > 3 do table.remove(items) end
    return items
end

local function BuildHistoryRecords(state, ledger)
    local records = {}
    local subject = SubjectFor(state)
    local hasGameOverRecord = false
    local function Add(month)
        local training = month.training or {}
        local gameOver = month.gameOver == true
        if gameOver then hasGameOverRecord = true end
        table.insert(records, {
            year = month.year or 1,
            month = month.month or 1,
            visits = training.actualVisits or training.gymVisits or 0,
            effective = training.effectiveSessions or 0,
            eventTitle = gameOver and (subject .. "运行终止")
                or (month.responseEvent and month.responseEvent.title or "无重要事件"),
            gameOver = gameOver,
        })
    end
    for _, month in ipairs(state.history or {}) do Add(month) end
    if ledger and ledger.gameOver and not hasGameOverRecord then Add(ledger) end
    return records
end

function GameOverResult.Build(state, ledger, endReason)
    endReason = endReason or "health_zero_continue_training"
    local verdict = VERDICTS[endReason] or VERDICTS.health_zero_continue_training
    local _, effectiveWorkoutCount = TrainingTotals(state.history)
    local related = RelatedNpcs(state)
    local context = {
        endReason = endReason,
        effectiveWorkoutCount = effectiveWorkoutCount,
        hasAnomaly = next(state.activeAnomalies or {}) ~= nil,
        lastChoiceType = endReason == "health_zero_continue_training" and "TRAIN" or nil,
    }
    local identity = state.identity or {}
    local identityLabel = identity.displayName or "未登记身份"
    local subject = SubjectFor(state)
    return {
        isGameOver = true,
        endReason = endReason,
        playerName = subject,
        verdictTitle = ReplaceSubject(verdict.title, subject),
        verdictDescription = ReplaceSubject(verdict.description, subject),
        identityLabel = identityLabel,
        subIdentityLabel = identity.specializationName,
        year = state.time.year,
        month = state.time.month,
        effectiveWorkoutCount = effectiveWorkoutCount,
        replayItems = BuildReplay(state, effectiveWorkoutCount, endReason),
        relatedNpcIds = (function()
            local ids = {}
            for _, entry in ipairs(related) do table.insert(ids, entry.config.id) end
            return ids
        end)(),
        relatedNpcCount = #related,
        npcComments = BuildNpcComments(state, context, related),
        historyRecords = BuildHistoryRecords(state, ledger),
        finalResultTitle = ReplaceSubject(verdict.finalTitle, subject),
        finalResultDescription = string.format(
            "%s完成了 %d 次有效训练。\n第 %02d 年 %02d 月，%s",
            subject, effectiveWorkoutCount, state.time.year, state.time.month,
            ReplaceSubject(verdict.finalReason, subject)
        ),
        systemNote = verdict.systemNote,
        gameOverReason = endReason,
        ledgerMonth = ledger and ledger.month,
    }
end

return GameOverResult
