local UnifiedState = require("core.UnifiedState")
local NpcData = require("data.NpcData")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local NpcProfileService = require("simulation.NpcProfileService")
local GameState = require("core.GameState")

local GameOverResult = {}

GameOverResult.DeathReason = {
    HEALTH_ZERO_CONTINUE = "health_zero_continue_training",
    STRESS_OVERLOAD = "stress_overload",
    ENERGY_EXHAUSTED = "energy_zero",
    SEVERE_INJURY = "serious_injury",
}

local VERDICTS = {
    health_zero_continue_training = {
        title = "你把自己练成了一次性耗材",
        description = "健康归零后，你仍坚持训练。身体决定单方面解除合作。",
        finalTitle = "再去你会死",
        finalReason = "{subject}因拒绝停止而结束本局。",
        systemNote = "健康归零不是新的训练区间。该行为已阻止继续推进。",
    },
    stress_overload = {
        title = "你成功坚持到了身体放弃坚持",
        description = "长期压力超过系统承载上限。{subject}已停止响应。",
        finalTitle = "生活赢了",
        finalReason = "{subject}因长期超载而结束本局。",
        systemNote = "压力达到 100 后不会自动转换为意志力。",
    },
    energy_zero = {
        title = "长期透支，最终关机",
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

local SEVERE_PART_LABELS = {
    waist = "腰部",
    knee = "膝部",
    shoulder = "肩部",
    wrist = "手腕",
}

local function SeriousInjuryConclusion(state)
    local severeParts = {}
    for partId, anomaly in pairs(state.activeAnomalies or {}) do
        if (anomaly.level or 1) >= 4 then
            table.insert(severeParts, SEVERE_PART_LABELS[partId] or anomaly.part or partId)
        end
    end
    table.sort(severeParts)
    if #severeParts > 1 then return "身体多个部件停止合作" end
    if #severeParts == 1 then return severeParts[1] .. "异常持续恶化" end
    return "身体异常持续恶化"
end

local NPC_CONFIGS = NpcData.Npcs
local NPC_ORDER = NpcData.Order

local GLOBAL_DEATH_FALLBACKS = {
    { id = "global_no_comment", text = "此人没有留下评价。", weight = 1 },
    { id = "global_story_stopped", text = "你们的故事停在了这里。", weight = 1 },
    { id = "global_too_late", text = "剩下的话，没有来得及说。", weight = 1 },
}

local DEATH_REASON_ALIASES = {
    HEALTH_ZERO_CONTINUE = "health_zero_continue_training",
    STRESS_OVERLOAD = "stress_overload",
    ENERGY_EXHAUSTED = "energy_zero",
    SEVERE_INJURY = "serious_injury",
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
        local relation = state.npcStates and state.npcStates[npcId]
            or state.npcRelations and state.npcRelations[npcId]
        local interactions = NpcInteractionCount(state, npcId, relation)
        local relationship = relation and (relation.trust or relation.relationshipValue or 0) or 0
        local retainedLostContact = npcId == "zhou_kai_dan" and relation
            and relation.introCompleted == true and relation.isActive == false
        if NPC_CONFIGS[npcId]
            and (NpcRelationshipService.IsRelevant(state, npcId) or retainedLostContact) then
            local result = relation and relation.relationshipResult
            local relationshipRank = retainedLostContact and 0
                or (result == "LOVER" and 6
                or (result == "BEST_FRIEND" and 5
                or (result == "SURVIVAL_PARTNER" and 4
                or (relationship >= 55 and 3
                or (relationship >= 30 and 2 or 1)))))
            table.insert(related, {
                config = NPC_CONFIGS[npcId], relation = relation or {},
                relationship = relationship, interactions = interactions,
                relationshipRank = relationshipRank,
                recency = relation and relation.monthsSinceLastSeen or 999,
            })
        end
    end
    table.sort(related, function(a, b)
        if a.relationshipRank ~= b.relationshipRank then
            return a.relationshipRank > b.relationshipRank
        end
        if a.relationship ~= b.relationship then return a.relationship > b.relationship end
        if a.recency ~= b.recency then return a.recency < b.recency end
        return a.interactions > b.interactions
    end)
    while #related > 4 do table.remove(related) end
    return related
end

local function EndingRelationship(relationship, relation)
    local result = relation and relation.relationshipResult
    if result == "LOVER" then return "lover" end
    if result == "BEST_FRIEND" then return "bestFriend" end
    if relationship >= 55 then return "close" end
    if relationship < 20 then return "low" end
    return "normal"
end

local function CommentReason(item)
    if item.reason then return DEATH_REASON_ALIASES[item.reason] or item.reason end
    if item.endReasons then
        for reason, enabled in pairs(item.endReasons) do
            if enabled then return DEATH_REASON_ALIASES[reason] or reason end
        end
    end
    return nil
end

local function CommentRelationship(item)
    if item.relationship then return item.relationship end
    if item.requiredRelationshipResult == "LOVER" then return "lover" end
    if item.requiredRelationshipResult == "BEST_FRIEND" then return "bestFriend" end
    return nil
end

local function HasFlags(relation, requiredFlags, excludedFlags)
    local flags = relation and relation.revealedFlags or {}
    for _, flag in ipairs(requiredFlags or {}) do
        if flags[flag] ~= true then return false end
    end
    for _, flag in ipairs(excludedFlags or {}) do
        if flags[flag] == true then return false end
    end
    return true
end

local function MatchesComment(item, context, relationship, relation)
    if type(item) ~= "table" or type(item.text) ~= "string"
        or not item.text:match("%S") then return false end
    if item.minRelationship and relationship < item.minRelationship then return false end
    if item.maxRelationship and relationship > item.maxRelationship then return false end
    if item.requiredRelationshipResult
        and (not relation or relation.relationshipResult ~= item.requiredRelationshipResult) then
        return false
    end
    if item.requiredFlag
        and (not relation or not relation.revealedFlags
            or relation.revealedFlags[item.requiredFlag] ~= true) then return false end
    if not HasFlags(relation, item.requiredFlags, item.excludedFlags) then return false end
    if item.minPlayerAge and context.playerAge < item.minPlayerAge then return false end
    if item.maxPlayerAge and context.playerAge > item.maxPlayerAge then return false end
    if item.minWorkoutCount and context.effectiveWorkoutCount < item.minWorkoutCount then return false end
    if item.hasAnomaly ~= nil and item.hasAnomaly ~= context.hasAnomaly then return false end
    if item.lastChoiceType and item.lastChoiceType ~= context.lastChoiceType then return false end
    return true
end

local function StableWeightedPick(items, salt)
    if type(items) ~= "table" or #items == 0 then return nil end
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

local function CommentSpecificity(item)
    local score = #(item.requiredFlags or {}) + #(item.excludedFlags or {})
    if item.requiredFlag then score = score + 1 end
    if item.requiredRelationshipResult then score = score + 1 end
    if item.minRelationship then score = score + 1 end
    if item.maxRelationship then score = score + 1 end
    if item.minPlayerAge then score = score + 1 end
    if item.maxPlayerAge then score = score + 1 end
    if item.minWorkoutCount then score = score + 1 end
    if item.hasAnomaly ~= nil then score = score + 1 end
    if item.lastChoiceType then score = score + 1 end
    return score
end

local function MostSpecific(items)
    local result, highest = {}, -1
    for _, item in ipairs(items or {}) do
        local specificity = CommentSpecificity(item)
        if specificity > highest then
            result, highest = { item }, specificity
        elseif specificity == highest then
            table.insert(result, item)
        end
    end
    return result
end

local function SelectNpcDeathComment(entry, context)
    local relationship = EndingRelationship(entry.relationship, entry.relation)
    local pools = { {}, {}, {}, {} }
    for _, item in ipairs(entry.config.endingComments or {}) do
        if MatchesComment(item, context, entry.relationship, entry.relation) then
            local reason = CommentReason(item)
            local itemRelationship = CommentRelationship(item)
            if reason == context.endReason and itemRelationship == relationship then
                table.insert(pools[1], item)
            elseif reason == context.endReason and itemRelationship == nil then
                table.insert(pools[2], item)
            elseif reason == nil and itemRelationship == relationship then
                table.insert(pools[3], item)
            elseif reason == nil and itemRelationship == nil then
                table.insert(pools[4], item)
            end
        end
    end
    local salt = entry.config.id .. ":" .. context.endReason .. ":"
        .. relationship .. ":" .. context.effectiveWorkoutCount
    for _, pool in ipairs(pools) do
        local selected = StableWeightedPick(MostSpecific(pool), salt)
        if selected then return selected end
    end
    return StableWeightedPick(GLOBAL_DEATH_FALLBACKS, salt)
end

local function BuildNpcComments(state, context, related)
    local result = {}
    local subject = SubjectFor(state)
    for _, entry in ipairs(related) do
        local profileFields = NpcProfileService.UnlockedFields(state, entry.config.id)
        local selected = SelectNpcDeathComment(entry, context)
        table.insert(result, {
            npcId = entry.config.id,
            npcName = entry.config.name,
            npcRoleLabel = profileFields.occupation or profileFields.trainingIdentity
                or profileFields.publicIdentity or "健身房认识的人",
            avatar = entry.config.portrait or entry.config.avatarText,
            comment = ReplaceSubject(selected and selected.text or "此人没有留下评价。", subject),
            commentId = selected and selected.id or "global_no_comment",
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

local function BuildSpecialRecords(state)
    local records = {}
    local enhancement = state.enhancementSystem or {}
    if enhancement.bodyStartsAccounting then
        table.insert(records, "曾两次要求身体替自己承担决定。")
    end
    local kunState = state.npcStates and state.npcStates.kun_kun
        or state.npcRelations and state.npcRelations.kun_kun
    if kunState and kunState.revealedFlags
        and kunState.revealedFlags.shared_enhancement_route then
        table.insert(records,
            "你们一起变得更大、更强，也更接近身体拒绝继续担保的边缘。"
            .. "药物只作用了两个月，那次共同选择留下的东西更久。"
        )
    end
    local jingTai = state.jingTaiSystem or {}
    if jingTai.rescueUsed then
        table.insert(records,
            "NPC-000 曾经修改过一次死亡结果。她没有第二次权限，或者认为不应该再使用。"
        )
    end
    return records
end

function GameOverResult.Build(state, ledger, endReason)
    endReason = endReason or "health_zero_continue_training"
    endReason = DEATH_REASON_ALIASES[endReason] or endReason
    local verdict = VERDICTS[endReason] or VERDICTS.health_zero_continue_training
    local _, effectiveWorkoutCount = TrainingTotals(state.history)
    local related = RelatedNpcs(state)
    local context = {
        endReason = endReason,
        effectiveWorkoutCount = effectiveWorkoutCount,
        hasAnomaly = next(state.activeAnomalies or {}) ~= nil,
        lastChoiceType = endReason == "health_zero_continue_training" and "TRAIN" or nil,
        playerAge = GameState.GetCurrentAge(state),
    }
    local identity = state.identity or {}
    local identityLabel = identity.displayName or "未登记身份"
    local subject = SubjectFor(state)
    local specialRecords = BuildSpecialRecords(state)
    local verdictTitle = ReplaceSubject(verdict.title, subject)
    if endReason == "serious_injury" then verdictTitle = SeriousInjuryConclusion(state) end
    local systemNote = verdict.systemNote
    if state.jingTaiSystem and state.jingTaiSystem.rescueUsed then
        systemNote = systemNote .. "\n静态：这次我不能替你点返回了。"
    end
    return {
        isGameOver = true,
        endReason = endReason,
        playerName = subject,
        verdictTitle = verdictTitle,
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
        specialRecords = specialRecords,
        finalResultTitle = ReplaceSubject(verdict.finalTitle, subject),
        finalResultDescription = string.format(
            "%s完成了 %d 次有效训练。\n第 %02d 年 %02d 月，%s%s",
            subject, effectiveWorkoutCount, state.time.year, state.time.month,
            ReplaceSubject(verdict.finalReason, subject),
            #specialRecords > 0
                and ("\n特殊记录：" .. table.concat(specialRecords, " / ")) or ""
        ),
        systemNote = systemNote,
        gameOverReason = endReason,
        ledgerMonth = ledger and ledger.month,
    }
end

return GameOverResult
