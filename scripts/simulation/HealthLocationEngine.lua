local EffectExecutor = require("core.EffectExecutor")
local UnifiedState = require("core.UnifiedState")

local HealthLocationEngine = {}

local LOAD_LOCATIONS = {
    student = { default = "教室", graduate_student = "实验室", high_school_student = "教室" },
    office_worker = { default = "公司工位", technical_role = "公司工位", administrative_role = "会议室" },
    public_institution = { default = "值班室", medical_care = "病区", education_role = "教室" },
    platform_worker = { default = "配送区域", delivery_rider = "配送区域" },
    family_caregiver = { default = "家中照护区" },
    freelancer = { default = "临时工位" },
}

local function CopyList(items)
    local copy = {}
    for index, item in ipairs(items or {}) do copy[index] = item end
    return copy
end

local function LoadName(state)
    local identity = state.identity or {}
    local mapping = LOAD_LOCATIONS[identity.category] or LOAD_LOCATIONS.student
    return mapping[identity.subtype] or mapping.default
end

local function FirstAnomaly(state)
    local selected = nil
    for id, anomaly in pairs(state.activeAnomalies or {}) do
        if not selected or (anomaly.level or 1) > (selected.level or 1) then
            selected = {
                id = id,
                part = anomaly.part or id,
                level = anomaly.level or 1,
                remainingMonths = anomaly.remainingMonths or 1,
            }
        end
    end
    return selected
end

local function LoadLocation(state, live)
    local name = LoadName(state)
    local highStress = live.stress >= 65
    local lowEnergy = live.energy < 45
    local description
    if name == "实验室" then description = "论文和实验正在协商使用同一段睡眠。"
    elseif name == "病区" or name == "值班室" then description = "排班仍在向身体借用尚未批准的精力。"
    elseif name == "配送区域" then description = "平台建议适当休息，同时继续推送附近订单。"
    elseif name == "家中照护区" then description = "所有人都可能休息，只是通常不会同时。"
    elseif name == "临时工位" then description = "工作时间很自由，主要自由在于可以侵入任何时间。"
    elseif name == "会议室" then description = "会议没有直接消耗体力，只是拒绝让身体离开椅子。"
    else description = "本月的任务正在持续占用坐姿和注意力。" end
    return {
        id = "LOAD", category = "LOAD", name = name,
        status = highStress and "负荷偏高" or (lowEnergy and "精力不足" or "久坐严重"),
        description = description,
        signals = highStress and { "压力上升", "久坐严重" } or { "精力下降", "久坐严重" },
        impacts = { "压力", "精力", "身体异常" },
        event = {
            title = "事情准备占用今晚",
            body = description .. " 你可以处理工作，也可以先处理仍然属于你的身体。",
            choices = {
                {
                    id = "finish_load", text = "继续做完", direction = "精力下降 / 压力上升",
                    result = { "你把事情继续做了下去。", "本月的负荷暂时不再追加，但今晚已经被使用。" },
                    effects = {
                        { type = "STATE_DELTA", target = "liveState.energy", delta = -6 },
                        { type = "STATE_DELTA", target = "liveState.stress", delta = 5 },
                        { type = "ADD_FACT", value = "HEALTH_LOCATION_LOAD_HANDLED" },
                    },
                },
                {
                    id = "leave_to_sleep", text = "先回去睡觉", direction = "精力上升 / 压力下降",
                    result = { "你准时离开了。", "身体收回了一部分今晚，事情保留了下月发言权。" },
                    effects = {
                        { type = "STATE_DELTA", target = "liveState.energy", delta = 5 },
                        { type = "STATE_DELTA", target = "liveState.stress", delta = -3 },
                        { type = "ADD_FACT", value = "WORK_SUSPENSE" },
                    },
                },
            },
        },
        auto = {
            text = "事情自然拖到了下个月。压力留下了一点尾款。",
            effects = { { type = "STATE_DELTA", target = "liveState.stress", delta = 2 } },
        },
    }
end

local function ActivityLocation(state, ledger, live, anomaly)
    if anomaly then
        return {
            id = "ACTIVITY", category = "ACTIVITY", name = "康复室", status = "建议前往",
            description = string.format("%s异常已持续 %d 个月。继续硬撑可能扩大其意见范围。",
                anomaly.part, anomaly.remainingMonths),
            signals = { "身体异常", "训练受限" },
            impacts = { "健康", "身体异常", "训练成长" },
            event = {
                title = "身体提出修理申请",
                body = string.format("%s目前仍有明确意见。康复师建议先恢复活动能力，再讨论英雄主义。", anomaly.part),
                choices = {
                    {
                        id = "accept_rehab", text = "接受康复", direction = "健康上升 / 异常缓解",
                        result = { "你接受了康复处理。", "本月训练不会因此更传奇，但身体获得了继续参与的机会。" },
                        effects = {
                            { type = "STATE_DELTA", target = "liveState.health", delta = 5 },
                            { type = "ADD_FACT", value = "LOCATION_REHAB_ACCEPTED" },
                        },
                        reduceAnomaly = true,
                    },
                    {
                        id = "observe_anomaly", text = "继续观察", direction = "暂无即时变化 / 保留风险",
                        result = { "你决定继续观察。", "异常也决定继续观察你。" },
                        effects = { { type = "ADD_FACT", value = "LOCATION_REHAB_DELAYED" } },
                    },
                },
            },
            auto = { text = "康复室没有被使用。异常按原进度继续存在。", effects = {} },
        }
    end

    local preview = ledger.trainingPreview or { minimum = 0, maximum = 0 }
    return {
        id = "ACTIVITY", category = "ACTIVITY", name = "健身房",
        status = live.energy < 35 and "精力不足" or (live.stress > 78 and "训练过量" or "计划执行中"),
        description = string.format("预计到店 %d～%d 次。本月可能遇见：林稳。", preview.minimum, preview.maximum),
        signals = live.energy < 35 and { "精力不足", "训练稳定" } or { "训练稳定" },
        impacts = { "健康", "训练成长", "关系" },
        event = {
            title = "一次值得单独登记的训练",
            body = "林稳正在进行热身。她的热身时间已经超过部分人的完整训练。",
            choices = {
                {
                    id = "planned_training", text = "按计划完成训练", direction = "健康上升 / 精力下降 / 成长",
                    result = { "你完成了计划内训练。", "没有额外表演，训练仍然留下了可靠记录。" },
                    effects = {
                        { type = "STATE_DELTA", target = "liveState.health", delta = 3 },
                        { type = "STATE_DELTA", target = "liveState.energy", delta = -4 },
                        { type = "STATE_DELTA", target = "playerStats.strength", delta = 1 },
                    },
                },
                {
                    id = "train_with_lin_wen", text = "和林稳一起加一组", direction = "成长上升 / 压力下降 / 关系",
                    result = { "你和林稳一起多做了一组。", "她没有鼓掌，只把下一片杠铃放到了你够得到的位置。" },
                    effects = {
                        { type = "STATE_DELTA", target = "playerStats.strength", delta = 2 },
                        { type = "STATE_DELTA", target = "liveState.stress", delta = -2 },
                        { type = "ADD_RELATION", npcId = "lin_wen", key = "trust", value = 2 },
                    },
                },
                {
                    id = "light_recovery", text = "改做轻量恢复", direction = "健康上升 / 精力恢复",
                    result = { "你把训练改成了轻量活动。", "今天没有突破，身体也没有提交新的反对材料。" },
                    effects = {
                        { type = "STATE_DELTA", target = "liveState.health", delta = 2 },
                        { type = "STATE_DELTA", target = "liveState.energy", delta = 1 },
                        { type = "ADD_FACT", value = "CHOSE_REST" },
                    },
                },
            },
        },
        auto = { text = "训练照常进行，但没有发生特别的突破。", effects = {} },
    }
end

local function RecoveryLocation(state, live)
    local poorRecovery = live.energy < 50 or live.stress >= 60
    return {
        id = "RECOVERY", category = "RECOVERY", name = "住处",
        status = poorRecovery and "恢复不足" or "睡眠良好",
        description = poorRecovery and "床仍然存在，只是近期使用率可疑。" or "最近的休息基本能够完成身体交接。",
        signals = poorRecovery and { "睡眠较差", "精力下降" } or { "睡眠良好", "恢复良好" },
        impacts = { "精力", "压力", "睡眠" },
        event = {
            title = "今晚仍然可以被重新分配",
            body = "住处提供了床、厨房和无限滚动的信息流。三者都认为自己最值得被使用。",
            choices = {
                {
                    id = "serious_sleep", text = "认真补觉", direction = "精力上升 / 压力下降 / 训练减少",
                    result = { "你认真睡了一次。", "世界没有因此停摆，只是少获得了几个小时的你。" },
                    effects = {
                        { type = "STATE_DELTA", target = "liveState.energy", delta = 8 },
                        { type = "STATE_DELTA", target = "liveState.stress", delta = -3 },
                        { type = "ADD_FACT", value = "LOCATION_TRAINING_WINDOW_SPENT" },
                    },
                },
                {
                    id = "prepare_meals", text = "准备几顿正常饭", direction = "健康上升 / 精力上升",
                    result = { "你准备了几顿能够被称为饭的东西。", "身体暂时撤回了对随机补给的投诉。" },
                    effects = {
                        { type = "STATE_DELTA", target = "liveState.health", delta = 4 },
                        { type = "STATE_DELTA", target = "liveState.energy", delta = 2 },
                    },
                },
                {
                    id = "scroll_until_late", text = "躺着刷到凌晨", direction = "压力下降 / 精力下降",
                    result = { "你暂时忘记了压力。", "精力也借此机会离开了现场。" },
                    effects = {
                        { type = "STATE_DELTA", target = "liveState.stress", delta = -2 },
                        { type = "STATE_DELTA", target = "liveState.energy", delta = -7 },
                        { type = "ADD_FACT", value = "BROKEN_SLEEP" },
                    },
                },
            },
        },
        auto = { text = "你依然在这里睡觉，只是没有认真处理恢复问题。", effects = {} },
    }
end

function HealthLocationEngine.GenerateMonth(state, ledger)
    if not ledger or ledger.healthLocations then return ledger and ledger.healthLocations end
    local live = UnifiedState.Ensure(state)
    local anomaly = FirstAnomaly(state)
    ledger.healthLocations = {
        LoadLocation(state, live),
        ActivityLocation(state, ledger, live, anomaly),
        RecoveryLocation(state, live),
    }
    ledger.healthLocationHandledId = nil
    ledger.healthLocationsAutoSettled = false
    ledger.healthLocationsEasterEgg = ((state.time.absoluteMonth or 1) % 7 == 0)
    return ledger.healthLocations
end

function HealthLocationEngine.EnsureMonth(state)
    return HealthLocationEngine.GenerateMonth(state, state.currentLedger)
end

local function FindLocation(ledger, locationId)
    for _, location in ipairs(ledger.healthLocations or {}) do
        if location.id == locationId then return location end
    end
end

local function FindChoice(location, choiceId)
    for _, choice in ipairs(location.event and location.event.choices or {}) do
        if choice.id == choiceId then return choice end
    end
end

local function CaptureChanges(ledger, startIndex)
    local labels = {
        ["liveState.health"] = "健康", ["liveState.energy"] = "精力", ["liveState.stress"] = "压力",
        ["playerStats.strength"] = "力量", ["playerStats.endurance"] = "耐力",
    }
    local result = {}
    for index = startIndex, #(ledger.statChanges or {}) do
        local change = ledger.statChanges[index]
        if labels[change.target] and change.delta ~= 0 and #result < 3 then
            table.insert(result, { label = labels[change.target], delta = change.delta })
        end
    end
    return result
end

function HealthLocationEngine.Resolve(state, locationId, choiceId)
    local ledger = state.currentLedger
    if not ledger or ledger.settlement or ledger.healthLocationHandledId then return nil end
    HealthLocationEngine.GenerateMonth(state, ledger)
    local location = FindLocation(ledger, locationId)
    local choice = location and FindChoice(location, choiceId)
    if not choice then return nil end

    local beforeCount = #(ledger.statChanges or {}) + 1
    local relationBefore = state.npcRelations and state.npcRelations.lin_wen
        and state.npcRelations.lin_wen.trust or 0
    local anomalyBefore = FirstAnomaly(state)
    local live = UnifiedState.Ensure(state)
    local before = { health = live.health, energy = live.energy, stress = live.stress }
    EffectExecutor.ApplyAll(choice.effects, state, ledger, "health_location:" .. locationId .. ":" .. choiceId)
    if choice.reduceAnomaly then
        local anomaly = FirstAnomaly(state)
        if anomaly and state.activeAnomalies[anomaly.id] then
            local target = state.activeAnomalies[anomaly.id]
            target.remainingMonths = math.max(0, (target.remainingMonths or 1) - 1)
            target.level = math.max(0, (target.level or 1) - 1)
            if target.remainingMonths <= 0 or target.level <= 0 then state.activeAnomalies[anomaly.id] = nil end
        end
        UnifiedState.SyncLegacy(state)
    end
    UnifiedState.RecordStateSnapshot(state, ledger, "health_location:" .. locationId, choiceId, before)

    ledger.healthLocationHandledId = locationId
    location.handled = true
    location.selectedChoiceId = choiceId
    local changes = CaptureChanges(ledger, beforeCount)
    local relationAfter = state.npcRelations and state.npcRelations.lin_wen
        and state.npcRelations.lin_wen.trust or relationBefore
    if relationAfter ~= relationBefore and #changes < 3 then
        table.insert(changes, { label = "林稳关系", delta = relationAfter - relationBefore })
    end
    local anomalyAfter = FirstAnomaly(state)
    if anomalyBefore and choice.reduceAnomaly and #changes < 3 then
        table.insert(changes, {
            label = anomalyBefore.part .. "异常",
            text = anomalyAfter and "有所缓解" or "已解除",
        })
    end
    local updatedLive = UnifiedState.Ensure(state)
    ledger.context = ledger.context or {}
    ledger.context.sleepQuality = updatedLive.energy
    ledger.context.recoveryCondition = updatedLive.health
    location.result = {
        text = CopyList(choice.result),
        changes = changes,
    }
    for _, other in ipairs(ledger.healthLocations) do
        if other.id ~= locationId then other.locked = true end
    end
    return location.result
end

function HealthLocationEngine.SettleUnprocessed(state, ledger)
    if not ledger or ledger.healthLocationsAutoSettled then return end
    HealthLocationEngine.GenerateMonth(state, ledger)
    ledger.healthLocationAutoResults = {}
    for _, location in ipairs(ledger.healthLocations) do
        if not location.handled then
            EffectExecutor.ApplyAll(location.auto.effects, state, ledger, "health_location_auto:" .. location.id)
            ledger.healthLocationAutoResults[location.id] = location.auto.text
        end
    end
    ledger.healthLocationsAutoSettled = true
end

return HealthLocationEngine
