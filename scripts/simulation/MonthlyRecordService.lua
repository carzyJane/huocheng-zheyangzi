local MonthlyRecordService = {}

local PART_LABELS = {
    wrist = "手腕", shoulder = "肩部", knee = "膝部", waist = "腰部",
}

local TITLES = {
    NEW_ANOMALY = "身体有个地方开始不太对劲",
    LEVEL_WORSENED = "身体没有自己好起来",
    LEVEL_RECOVERED = "已经没那么疼了",
    RECOVERY_PHASE_STARTED = "活动时不用再先想一下了",
    RECURRENCE = "熟悉的位置又疼了",
    SERIOUS_INJURY = "身体正式提出了抗议",
}

local function HealthCapSuffix(ledger, change)
    local sourceId = change and change.sourceId
    local fallback = nil
    for _, capChange in ipairs(ledger and ledger.healthCapChanges or {}) do
        if sourceId and capChange.sourceId == sourceId then
            return string.format("，健康上限 %d → %d", capChange.before, capChange.after)
        end
        fallback = capChange
    end
    -- A single body transition and a single cap transition in one settlement
    -- are unambiguous even when an older producer did not preserve sourceId.
    if #(ledger and ledger.bodyConditionChanges or {}) == 1
        and #(ledger and ledger.healthCapChanges or {}) == 1 and fallback then
        return string.format("，健康上限 %d → %d", fallback.before, fallback.after)
    end
    return ""
end

local function BodySummary(ledger, change)
    local part = change.part or PART_LABELS[change.partId] or change.partId or "相关部位"
    local cap = HealthCapSuffix(ledger, change)
    if change.kind == "NEW_ANOMALY" then
        return string.format("获得【%s异常 Lv.%d】%s。", part, change.level or 1, cap)
    elseif change.kind == "LEVEL_WORSENED" then
        return string.format("【%s异常】Lv.%d → Lv.%d%s。",
            part, change.beforeLevel or math.max(1, (change.level or 2) - 1),
            change.level or 2, cap)
    elseif change.kind == "LEVEL_RECOVERED" then
        return string.format("【%s异常】Lv.%d → Lv.%d%s。",
            part, change.beforeLevel or ((change.level or 1) + 1),
            change.level or 1, cap)
    elseif change.kind == "RECOVERY_PHASE_STARTED" then
        return string.format("【%s异常】已消失，进入【恢复期：%s】%s。", part, part, cap)
    elseif change.kind == "RECURRENCE" then
        return string.format("恢复期内再次受伤，获得【%s异常 Lv.%d】%s。",
            part, change.level or 2, cap)
    elseif change.kind == "SERIOUS_INJURY" then
        return string.format("【%s异常】已转为严重伤病%s。", part, cap)
    end
    return nil
end

function MonthlyRecordService.BodyRecords(state, ledger)
    local records = {}
    for index, change in ipairs(ledger and ledger.bodyConditionChanges or {}) do
        local summary = BodySummary(ledger, change)
        if summary then
            local critical = change.kind == "SERIOUS_INJURY" or (change.level or 0) >= 4
            local recovery = change.kind == "LEVEL_RECOVERED"
                or change.kind == "RECOVERY_PHASE_STARTED"
            table.insert(records, {
                id = string.format("body:%s:%d:%s", tostring(change.sourceId or "change"),
                    index, tostring(change.kind)),
                type = "health",
                severity = critical and "critical" or (recovery and "recovery" or "warning"),
                priority = critical and 100 or (recovery and 40 or 80),
                title = TITLES[change.kind] or "身体状态发生了变化",
                summary = summary,
            })
        end
    end

    local recovery = state and state.lastBodyRecovery
    local currentMonth = state and state.time
        and (state.time.absoluteMonth or state.time.month) or 0
    if recovery and recovery.month == currentMonth then
        for index, change in ipairs(recovery.levelChanges or {}) do
            local synthetic = {
                kind = change.kind, partId = change.partId, part = change.part,
                beforeLevel = change.beforeLevel, level = change.level,
                sourceId = "natural_recovery",
            }
            local summary = BodySummary(ledger, synthetic)
            if summary then
                table.insert(records, {
                    id = string.format("recovery:%d:%s:%d", currentMonth,
                        tostring(change.partId), index),
                    type = "health", severity = "recovery", priority = 40,
                    title = TITLES[change.kind] or "身体轻松了一些",
                    summary = summary,
                })
            end
        end
    end
    return records
end

function MonthlyRecordService.SpecialHealthRecords(ledger)
    local records = {}
    for index, change in ipairs(ledger and ledger.healthCapChanges or {}) do
        local sourceId = tostring(change.sourceId or "")
        if sourceId:find("dental", 1, true) or sourceId:find("tooth", 1, true)
            or sourceId:find("bite", 1, true) then
            local treated = (change.after or 0) > (change.before or 0)
            table.insert(records, {
                id = string.format("dental:%s:%d", sourceId, index),
                type = "health",
                severity = treated and "recovery" or "warning",
                priority = treated and 40 or 85,
                title = treated and "那颗牙终于安静了" or "那颗牙还在疼",
                summary = treated
                    and string.format("【牙齿不适】已移除，健康上限 %d → %d。",
                        change.before, change.after)
                    or string.format("获得【牙齿不适】，健康上限 %d → %d，每月压力 +5。",
                        change.before, change.after),
            })
        end
    end
    return records
end

function MonthlyRecordService.DiseaseRecords(ledger)
    local records = {}
    local titles = {
        cold = "好像感冒了",
        lingering = "这个月没有缓过来",
        post_infection = "总算轻了一点",
        pneumonia = "这已经不是普通感冒了",
        pneumonia_recovery = "肺部感染开始恢复",
        suspected_cardiac = "身体发出了新的警告",
        myocarditis = "检查给出了明确结果",
        myocarditis_recovery = "心脏开始进入恢复阶段",
    }
    local severity = {
        cold = "warning", lingering = "warning", post_infection = "recovery",
        pneumonia = "critical", pneumonia_recovery = "recovery",
        suspected_cardiac = "critical", myocarditis = "critical",
        myocarditis_recovery = "recovery",
    }
    for index, change in ipairs(ledger and ledger.diseaseConditionChanges or {}) do
        local target = change.to
        local capText = ""
        for _, capChange in ipairs(ledger.healthCapChanges or {}) do
            if capChange.sourceId == change.sourceId then
                capText = string.format("，健康上限 %d → %d", capChange.before, capChange.after)
                break
            end
        end
        local summary
        if change.kind == "STARTED" then
            summary = string.format("获得【%s】%s。", change.toLabel or "感冒", capText)
        elseif change.kind == "CLEARED" then
            summary = string.format("【%s】已消失%s。", change.fromLabel or "疾病状态", capText)
        else
            summary = string.format("【%s】转为【%s】%s。",
                change.fromLabel or "原状态", change.toLabel or "新状态", capText)
        end
        local level = target and severity[target] or "recovery"
        table.insert(records, {
            id = string.format("disease:%s:%d", tostring(change.sourceId), index),
            type = "health", severity = level,
            priority = level == "critical" and 110 or (level == "warning" and 90 or 45),
            title = titles[target] or (target and "身体状态发生了变化" or "身体恢复了正常"),
            summary = summary,
        })
    end
    return records
end

function MonthlyRecordService.InjuryFeedbackRecords(ledger)
    local records = {}
    for _, record in ipairs(ledger and ledger.injuryFeedbackRecords or {}) do
        table.insert(records, record)
    end
    return records
end

return MonthlyRecordService
