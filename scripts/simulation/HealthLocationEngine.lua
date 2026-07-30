local EffectExecutor = require("core.EffectExecutor")
local UnifiedState = require("core.UnifiedState")
local Definitions = require("data.Definitions")
local OccupationalConditionSystem = require("simulation.OccupationalConditionSystem")
local EconomySystem = require("simulation.EconomySystem")
local NpcData = require("data.NpcData")
local NpcEncounterService = require("simulation.NpcEncounterService")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local NpcEventService = require("simulation.NpcEventService")
local NpcUnlockResult = require("simulation.NpcUnlockResult")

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

local function HasValue(items, expected)
    for _, value in ipairs(items or {}) do
        if value == expected then return true end
    end
    return false
end

local function BuildTennisCourtEvent(state)
    local luSiAppears = NpcRelationshipService.IsIntroduced(state, "lu_si")
        and NpcEncounterService.CanUseNormalInteraction(state, "lu_si", "tennis_court")
    local rallyEffects = {
        { type = "STATE_DELTA", target = "liveState.health", delta = 4 },
        { type = "STATE_DELTA", target = "liveState.energy", delta = -5 },
        { type = "STATE_DELTA", target = "liveState.stress", delta = -4 },
        { type = "STATE_DELTA", target = "playerStats.endurance", delta = 1 },
    }
    if luSiAppears then
        table.insert(rallyEffects, { type = "ADD_RELATION", npcId = "lu_si", value = 2 })
    end
    return {
        id = "tennis_court_monthly_training",
        title = luSiAppears and "露斯已经占了一边场地" or "风把球送回来",
        body = luSiAppears
            and "露斯把备用球拍扔给你：“来都来了。先说好，我不维护新手自尊。”"
            or "球场有风，没有镜子。球每次越过球网，都要求你重新站好一次。",
        choices = {
            {
                id = "tennis_rally",
                text = luSiAppears and "和露斯认真对拉几局" or "认真对拉几局",
                direction = "健康上升 / 耐力上升 / 精力下降",
                conditionTags = { "CARDIO", "ROTATION", "FOOTWORK" },
                conditionNature = "helpful",
                result = luSiAppears and {
                    "你和露斯追着球跑了几个来回。",
                    "她说你反手像在提交一份没有保存的文件，但还是把下一球发了过来。",
                } or {
                    "你追着球跑了几个来回。",
                    "没人验收动作，接到这一球就算这一球。",
                },
                effects = rallyEffects,
            },
            {
                id = "tennis_serve_practice",
                text = "练发球直到动作稍微像样",
                direction = "力量上升 / 健康上升 / 精力下降",
                conditionTags = { "SHOULDER_CONTROL", "ROTATION", "CORE_STABILITY" },
                conditionNature = "helpful",
                result = {
                    "前几球飞向了不同的人生方向。",
                    "后来终于有一球落进了该落的地方。",
                },
                effects = {
                    { type = "STATE_DELTA", target = "liveState.health", delta = 3 },
                    { type = "STATE_DELTA", target = "liveState.energy", delta = -6 },
                    { type = "STATE_DELTA", target = "playerStats.strength", delta = 1 },
                },
            },
            {
                id = "tennis_watch_from_side",
                text = "坐在场边看别人来回跑",
                direction = "压力下降 / 精力小幅恢复",
                conditionTags = { "LOW_INTENSITY_RECOVERY", "OUTDOOR_TIME" },
                conditionNature = "helpful",
                result = {
                    "你没有下场。风和球替你完成了来回奔波。",
                    "身体暂时接受了这种低成本参与。",
                },
                effects = {
                    { type = "STATE_DELTA", target = "liveState.energy", delta = 2 },
                    { type = "STATE_DELTA", target = "liveState.stress", delta = -6 },
                },
            },
        },
    }
end

local function EnsureSpecialTrainingLocationEvents(state, ledger)
    ledger.trainingLocationEvents = ledger.trainingLocationEvents or {}
    local reservedFormerNpcIds = {}
    if ledger.responseEvent and ledger.responseEvent.formerLoverEvent == true then
        for _, npcId in ipairs(ledger.responseEvent.npcIds or {}) do
            reservedFormerNpcIds[npcId] = true
        end
    end
    if HasValue(state.unlockedTrainingLocations, "tennis_court")
        and not ledger.trainingLocationEvents.tennis_court then
        local haoIntro = NpcEventService.SelectIntroEvent(
            state, "hao_tiantian", "tennis_court"
        )
        ledger.trainingLocationEvents.tennis_court = {
            id = "tennis_court",
            trainingLocationId = "tennis_court",
            expectedVisits = "1～3 次",
            trainingPlan = "球场适应训练",
            currentStatus = "本月可训练",
            event = BuildTennisCourtEvent(state),
            npcIntroEvent = haoIntro,
            npcIntroPrompt = haoIntro and "露斯今天带了一个陌生男生来打球。" or nil,
        }
    end
    for _, locationId in ipairs(state.unlockedTrainingLocations or {}) do
        if locationId ~= "gym" then
            local location = ledger.trainingLocationEvents[locationId]
            if not location then
                location = {
                    id = locationId,
                    trainingLocationId = locationId,
                    currentStatus = "本月可前往",
                }
                ledger.trainingLocationEvents[locationId] = location
            end
            local introEvent = location.npcIntroEvent
            local formerLoverEvent = NpcEventService.SelectFormerLoverEvent(state, locationId)
            local formerNpcId = formerLoverEvent and formerLoverEvent.npcIds
                and formerLoverEvent.npcIds[1] or nil
            if formerNpcId and reservedFormerNpcIds[formerNpcId] then
                formerLoverEvent = nil
            elseif formerNpcId then
                reservedFormerNpcIds[formerNpcId] = true
            end
            location.npcLocationEvent = introEvent or formerLoverEvent
            location.npcLocationPrompt = introEvent and location.npcIntroPrompt
                or (formerLoverEvent and formerLoverEvent.title or nil)
        end
    end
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
                diagnosed = anomaly.diagnosed == true,
            }
        end
    end
    return selected
end

local function HasUndiagnosedAnomaly(state)
    for _, anomaly in pairs(state.activeAnomalies or {}) do
        if not anomaly.diagnosed then return true end
    end
    return false
end

local function RandomAnomaly(state)
    local ids = {}
    for id in pairs(state.activeAnomalies or {}) do table.insert(ids, id) end
    table.sort(ids)
    if #ids == 0 then return nil, nil end
    local id = ids[math.random(1, #ids)]
    return id, state.activeAnomalies[id]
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
                    conditionTags = { "OVERTIME", "LONG_SITTING", "HIGH_STRESS_WORK" },
                    conditionNature = "harmful",
                    result = { "你把事情继续做了下去。", "本月的负荷暂时不再追加，但今晚已经被使用。" },
                    effects = {
                        { type = "STATE_DELTA", target = "liveState.energy", delta = -6 },
                        { type = "STATE_DELTA", target = "liveState.stress", delta = 5 },
                        { type = "ADD_FACT", value = "HEALTH_LOCATION_LOAD_HANDLED" },
                    },
                },
                {
                    id = "leave_to_sleep", text = "先回去睡觉", direction = "精力上升 / 压力下降",
                    conditionTags = { "SLEEP_REGULARITY", "BREAK_LONG_SITTING" },
                    conditionNature = "helpful",
                    result = { "你准时离开了。", "身体收回了一部分今晚，事情保留了下月发言权。" },
                    effects = {
                        { type = "STATE_DELTA", target = "liveState.energy", delta = 5 },
                        { type = "STATE_DELTA", target = "liveState.stress", delta = -3 },
                        { type = "ADD_FACT", value = "WORK_SUSPENSE" },
                    },
                },
                {
                    id = "work_for_cash", text = "再把身体折现一会儿",
                    direction = "活钱 +10～20 / 精力下降 / 压力上升",
                    conditionTags = { "OVERTIME", "LONG_SITTING", "HIGH_STRESS_WORK" },
                    conditionNature = "harmful",
                    officeEarning = true,
                    result = { "活钱还没到账，身体先预支了一点。" },
                    effects = {},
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
    local preview = ledger.trainingPreview or { minimum = 0, maximum = 0 }
    local hasAnomaly = anomaly ~= nil
    local trainingStatus = hasAnomaly and "训练受限"
        or (live.energy < 35 and "精力不足"
            or (live.stress > 78 and "训练过量" or "计划执行中"))
    local activityDescription
    local activityBody
    if hasAnomaly then
        activityDescription = string.format(
            "预计到店 %d～%d 次。身体异常仍会参与本月训练。",
            preview.minimum, preview.maximum
        )
    else
        activityDescription = string.format(
            "预计到店 %d～%d 次。训练计划仍在等待本人出现。",
            preview.minimum, preview.maximum
        )
    end
    activityBody = "器械都在原位。训练计划没有催你，但它显然记得今天。"
    local location = {
        id = "ACTIVITY", category = "ACTIVITY", name = "健身房",
        trainingLocationId = "gym",
        expectedVisits = string.format("%d～%d 次", preview.minimum, preview.maximum),
        trainingPlan = Definitions.AnnualCommitmentLabels[
            ledger.annualPlan and ledger.annualPlan.commitment
        ] or "本月按现有计划训练",
        currentStatus = trainingStatus,
        monthlyNpcIds = {},
        monthlyFeaturedNpcIds = {},
        status = trainingStatus,
        description = activityDescription,
        signals = hasAnomaly and { "身体异常", "训练稳定" }
            or (live.energy < 35 and { "精力不足", "训练稳定" } or { "训练稳定" }),
        impacts = { "健康", "训练成长", "关系" },
        event = {
            title = "一次值得单独登记的训练",
            body = activityBody,
            choices = {
                {
                    id = "planned_training", text = "按计划完成训练", direction = "健康上升 / 精力下降 / 成长",
                    conditionTags = {
                        "UPPER_BACK", "SCAPULAR_STABILITY", "CORE_STABILITY",
                        "GLUTE_STRENGTH", "KNEE_STABILITY", "FIXED_TRAINING_TIME",
                    },
                    conditionNature = "helpful",
                    result = { "你完成了计划内训练。", "没有额外表演，训练仍然留下了可靠记录。" },
                    effects = {
                        { type = "STATE_DELTA", target = "liveState.health", delta = 3 },
                        { type = "STATE_DELTA", target = "liveState.energy", delta = -4 },
                        { type = "STATE_DELTA", target = "playerStats.strength", delta = 1 },
                    },
                },
                {
                    id = "light_recovery", text = "改做轻量恢复", direction = "健康上升 / 精力恢复",
                    conditionTags = {
                        "NECK_MOBILITY", "LOW_IMPACT_CARDIO", "LOW_INTENSITY_RECOVERY",
                        "HIP_MOBILITY", "WALKING",
                    },
                    conditionNature = "helpful",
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
    return location
end

local function EventHasLocation(event, locationId)
    for _, configuredLocationId in ipairs(event and event.locationIds or {}) do
        if configuredLocationId == locationId then return true end
    end
    return false
end

local function HospitalLocation(state, anomaly)
    local enhancement = state.enhancementSystem or {}
    local hospitalCostMultiplier = enhancement.bodyStartsAccounting and 1.5 or 1
    local function Cost(base)
        return math.floor(base * hospitalCostMultiplier + 0.5)
    end
    if state.activeIllness then
        return {
            id = "HOSPITAL", category = "MEDICAL", name = "医院", status = "建议本人出现",
            consumesHealthSceneAction = true,
            description = "急性透支仍在。体温计已经比训练计划更了解你。",
            signals = { "身体异常", "精力不足" },
            impacts = { "健康", "精力", "训练安排" },
            event = {
                id = "hospital_illness_treatment", title = "本人需要停止硬撑",
                body = "医生看完记录，建议你先把活着处理好，再讨论今天练什么。",
                choices = {
                    {
                        id = "treat_acute_illness", text = "接受处理",
                        direction = anomaly and "解除急性透支 / 随机伤病 -1级 / 健康 +35"
                            or "解除急性透支 / 健康 +35",
                        result = { "急性透支得到处理。", "医院收费很具体，活着的感觉也具体了一点。" },
                        effects = {
                            { type = "STATE_DELTA", target = "liveState.health", delta = 35 },
                            { type = "ADD_FACT", value = "LOCATION_TRAINING_WINDOW_SPENT" },
                        },
                        treatIllness = true,
                        diagnoseAnomalies = anomaly ~= nil,
                        reduceRandomAnomaly = anomaly ~= nil,
                        consumeHealthSceneAction = true,
                        cost = Cost(200),
                    },
                },
            },
            auto = { text = "医院没有被使用。急性透支继续自行值班。", effects = {} },
        }
    end
    if anomaly and HasUndiagnosedAnomaly(state) then
        return {
            id = "HOSPITAL", category = "MEDICAL", name = "医院", status = "建议本人出现",
            consumesHealthSceneAction = true,
            description = "身体已经提交了故障报告。目前唯一的问题是，你还没有阅读。",
            signals = { "身体异常", "情况未确认" }, impacts = { "身体异常", "后续处理" },
            event = {
                id = "hospital_diagnosis", title = "身体希望获得一个正式说法",
                body = "疼痛不会因为没有挂号就失去法律效力。医生准备把“应该没事”翻译成一些需要认真对待的词。",
                choices = {
                    {
                        id = "diagnose_anomalies", text = "去医院处理",
                        direction = "确认全部异常 / 随机一项伤病 -1级 / 健康 +35",
                        result = { "检查和处理完成了。", "身体的问题从都市传说变成记录，又被往回按了一级。" },
                        effects = {
                            { type = "STATE_DELTA", target = "liveState.health", delta = 35 },
                            { type = "ADD_FACT", value = "LOCATION_TRAINING_WINDOW_SPENT" },
                        },
                        diagnoseAnomalies = true,
                        reduceRandomAnomaly = true,
                        consumeHealthSceneAction = true,
                        cost = Cost(200),
                    },
                    {
                        id = "observe_undiagnosed", text = "再观察一阵", direction = "暂无即时变化 / 保持未诊断",
                        result = { "你决定再观察一阵。", "异常没有离开，只是继续以匿名方式参与生活。" },
                        effects = {}, deferDiagnosis = true,
                    },
                },
            },
            auto = { text = "医院没有被使用。身体的不舒服仍未确认。", effects = {} },
        }
    end
    if anomaly then
        return {
            id = "HOSPITAL", category = "MEDICAL", name = "医院", status = "建议本人出现",
            consumesHealthSceneAction = true,
            description = "身体已经提交了故障报告。目前唯一的问题是，你还没有认真处理。",
            signals = { "身体异常", "训练受限" }, impacts = { "健康", "身体异常", "训练安排" },
            event = {
                id = "hospital_treatment", title = "身体希望获得一个正式说法",
                body = "疼痛不会因为已经确诊就自动失去法律效力。医生准备处理它，你则需要暂时放下英雄主义。",
                choices = {
                    {
                        id = "treat_random_anomaly", text = "处理一项伤病",
                        direction = "随机一项伤病 -1级 / 健康 +35",
                        result = { "医院处理了一项身体异常。", "收费单和恢复效果都拒绝含蓄。" },
                        effects = {
                            { type = "STATE_DELTA", target = "liveState.health", delta = 35 },
                            { type = "ADD_FACT", value = "LOCATION_TRAINING_WINDOW_SPENT" },
                        },
                        reduceRandomAnomaly = true,
                        consumeHealthSceneAction = true,
                        cost = Cost(200),
                    },
                },
            },
            auto = { text = "医院没有被使用。故障报告继续保持有效。", effects = {} },
        }
    end
    return {
        id = "HOSPITAL", category = "MEDICAL", name = "医院", status = "身体无碍",
        consumesHealthSceneAction = true,
        description = "没有明确伤病也可以进去。医学负责恢复健康，账单负责维持现实感。",
        signals = { "恢复良好" }, impacts = { "身体异常", "健康" },
        event = {
            id = "hospital_clear", title = "没有伤病，也可以花钱恢复",
            body = "检查没有发现明确伤病。医院仍然可以把健康往上抬一点，前提是活钱先往下走。",
            choices = {
                {
                    id = "confirm_healthy", text = "做一次健康恢复",
                    direction = "健康 +35 / 占用本月处理次数",
                    result = { "医院确认你暂时没有伤病。", "钱还是收了，健康也确实回来了一些。" },
                    effects = {
                        { type = "STATE_DELTA", target = "liveState.health", delta = 35 },
                    },
                    consumeHealthSceneAction = true,
                    cost = Cost(100),
                },
            },
        },
        auto = { text = "医院没有被使用。它对此表示理解。", effects = {} },
    }
end

local function MassageLocation()
    return {
        id = "MASSAGE", category = "RECOVERY", name = "按摩店", status = "肩颈已失去信仰",
        description = "身体暂时不需要自律。身体需要有人把它从椅子里铲出来。",
        signals = { "压力上升", "恢复不足" },
        impacts = { "压力", "精力", "疲劳" },
        event = {
            title = "有些问题可以先按下去",
            body = "师傅只碰了一下肩膀，就沉默了。这份沉默通常意味着：你活得很努力，或者坐得很歪。",
            choices = {
                {
                    id = "serious_massage", text = "认真按一按", direction = "精力 +20 / 压力下降",
                    conditionTags = { "NECK_MOBILITY", "LOW_INTENSITY_RECOVERY" },
                    conditionNature = "helpful",
                    result = { "按摩结束了。", "压力短暂离开身体，回到了它熟悉的生活里。" },
                    effects = {
                        { type = "STATE_DELTA", target = "liveState.stress", delta = -7 },
                        { type = "STATE_DELTA", target = "liveState.energy", delta = 20 },
                    },
                    cost = 50,
                },
                {
                    id = "massage_sore_spots", text = "哪里痛按哪里", direction = "精力 +20 / 压力下降 / 健康小幅上升",
                    conditionTags = { "NECK_MOBILITY", "HIP_MOBILITY", "LOW_INTENSITY_RECOVERY" },
                    conditionNature = "helpful",
                    result = { "师傅处理了一些僵硬。", "剩下的问题建议通过辞职或投胎解决。" },
                    effects = {
                        { type = "STATE_DELTA", target = "liveState.stress", delta = -4 },
                        { type = "STATE_DELTA", target = "liveState.health", delta = 1 },
                        { type = "STATE_DELTA", target = "liveState.energy", delta = 20 },
                    },
                    cost = 50,
                },
                {
                    id = "sleep_on_table", text = "趴着睡一会儿", direction = "精力 +20 / 压力下降 / 训练减少",
                    conditionTags = { "SLEEP_REGULARITY", "LOW_INTENSITY_RECOVERY" },
                    conditionNature = "helpful",
                    result = { "你睡着了。", "这是本月少数真正完成的恢复项目。" },
                    effects = {
                        { type = "STATE_DELTA", target = "liveState.energy", delta = 20 },
                        { type = "STATE_DELTA", target = "liveState.stress", delta = -3 },
                        { type = "ADD_FACT", value = "LOCATION_TRAINING_WINDOW_SPENT" },
                    },
                    cost = 50,
                },
            },
        },
        auto = { text = "按摩店没有被使用。肩颈继续自行承担项目风险。", effects = {} },
    }
end

local function StreetStallLocation()
    return {
        id = "STREET_STALL", category = "RECOVERY", name = "路边摊", status = "香味强制介入",
        description = "油、糖和碳水正在共同处理一个与它们毫无关系的精神问题。",
        signals = { "精力不足", "饮食混乱" },
        impacts = { "精力", "压力", "体脂" },
        event = {
            title = "快乐正在锅里冒泡",
            body = "你本来只是路过。摊主、香味和今天受过的委屈对此持有不同意见。",
            choices = {
                {
                    id = "eat_everything", text = "都出来了，吃点吧", direction = "压力 -20 / 精力上升 / 体脂上升 / 健康下降",
                    result = { "你吃完了。", "压力得到了处理，身体收到了之后付款的账单。" },
                    effects = {
                        { type = "STATE_DELTA", target = "playerStats.bodyFat", delta = 0.4 },
                        { type = "STATE_DELTA", target = "liveState.health", delta = -2 },
                        { type = "STATE_DELTA", target = "liveState.energy", delta = 4 },
                        { type = "STATE_DELTA", target = "liveState.stress", delta = -20 },
                        { type = "ADD_FACT", value = "IRREGULAR_MEALS" },
                    },
                    cost = 50,
                },
                {
                    id = "add_egg_and_vegetables", text = "加蛋加菜", direction = "压力 -20 / 精力上升 / 体脂小幅上升",
                    result = { "你加了蛋和菜。", "这顿饭因此获得了面对体检报告的基本勇气。" },
                    effects = {
                        { type = "STATE_DELTA", target = "liveState.energy", delta = 3 },
                        { type = "STATE_DELTA", target = "liveState.stress", delta = -20 },
                        { type = "STATE_DELTA", target = "playerStats.bodyFat", delta = 0.1 },
                    },
                    cost = 50,
                },
                {
                    id = "smell_and_leave", text = "买瓶水再走", direction = "压力 -20 / 健康小幅上升",
                    result = { "你花钱买了瓶水，然后走了。", "身体获得一点健康，灵魂失去一次机会。" },
                    effects = {
                        { type = "STATE_DELTA", target = "liveState.health", delta = 1 },
                        { type = "STATE_DELTA", target = "liveState.stress", delta = -20 },
                    },
                    cost = 50,
                },
            },
        },
        auto = { text = "你从路边摊旁边经过。香味记住了你。", effects = {} },
    }
end

local function HomeLocation(live)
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
                    conditionTags = { "SLEEP_REGULARITY", "LOW_INTENSITY_RECOVERY" },
                    conditionNature = "helpful",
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
                    conditionTags = { "SLEEP_DISRUPTION", "STAY_INDOORS" },
                    conditionNature = "harmful",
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
    if not ledger then return nil end
    if ledger.healthLocations and (ledger.healthLocationsVersion == 6
        or ledger.settlement) then
        EnsureSpecialTrainingLocationEvents(state, ledger)
        return ledger.healthLocations
    end
    local live = UnifiedState.Ensure(state)
    local anomaly = FirstAnomaly(state)
    local gymLocation = ActivityLocation(state, ledger, live, anomaly)
    local homeLocation = HomeLocation(live)
    ledger.trainingLocationEvents = { gym = gymLocation }
    EnsureSpecialTrainingLocationEvents(state, ledger)
    ledger.promotedTrainingLocationIds = {}
    local healthLocations = { LoadLocation(state, live) }
    if homeLocation.status ~= "睡眠良好" then table.insert(healthLocations, homeLocation) end
    table.insert(healthLocations, HospitalLocation(state, anomaly))
    table.insert(healthLocations, MassageLocation())
    table.insert(healthLocations, StreetStallLocation())
    ledger.healthLocations = healthLocations
    ledger.healthLocationsVersion = 6
    ledger.trainingLocationHandledIds = ledger.trainingLocationHandledIds or {}
    ledger.serviceLocationHandledIds = ledger.serviceLocationHandledIds or {}
    if ledger.healthLocationHandledId == "ACTIVITY" then
        ledger.trainingLocationHandledIds.gym = true
    end
    if ledger.healthLocationHandledId then
        for _, location in ipairs(ledger.healthLocations) do
            local isHealthScene = location.id == "LOAD"
                or location.id == "RECOVERY" or location.id == "ACTIVITY"
            if isHealthScene then
                if location.id == ledger.healthLocationHandledId then location.handled = true
                else location.locked = true end
            end
        end
    end
    for _, location in ipairs(ledger.healthLocations) do
        if ledger.serviceLocationHandledIds[location.id] then location.handled = true end
    end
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

local function FindTrainingLocation(ledger, trainingLocationId)
    return ledger.trainingLocationEvents and ledger.trainingLocationEvents[trainingLocationId]
end

local function IsMonthlyHealthScene(location)
    return location and (location.id == "LOAD"
        or location.id == "RECOVERY" or location.id == "ACTIVITY")
end

local function CanHandleLocation(ledger, location)
    if ledger.healthLocationHandledId then return false end
    if IsMonthlyHealthScene(location) then return true end
    return not (ledger.serviceLocationHandledIds and ledger.serviceLocationHandledIds[location.id])
end

local function ConsumeHealthSceneAction(ledger, selectedLocationId)
    ledger.healthLocationHandledId = selectedLocationId
    for _, other in ipairs(ledger.healthLocations or {}) do
        if other.id ~= selectedLocationId then other.locked = true end
    end
end

local function MarkLocationHandled(ledger, location)
    location.handled = true
    if not IsMonthlyHealthScene(location) then
        ledger.serviceLocationHandledIds = ledger.serviceLocationHandledIds or {}
        ledger.serviceLocationHandledIds[location.id] = true
    end
    ConsumeHealthSceneAction(ledger, location.id)
end

local function CaptureChanges(ledger, startIndex)
    local labels = {
        ["liveState.health"] = "健康", ["liveState.energy"] = "精力", ["liveState.stress"] = "压力",
        ["playerStats.strength"] = "力量", ["playerStats.endurance"] = "耐力",
        ["playerStats.bodyFat"] = "体脂",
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
    if not ledger or ledger.settlement then return nil end
    if locationId == "HOSPITAL" then
        local hospitalActionIds = {
            diagnose_anomalies = true,
            treat_random_anomaly = true,
            treat_acute_illness = true,
            confirm_healthy = true,
        }
        if hospitalActionIds[choiceId] then
            local desiredChoiceId = "confirm_healthy"
            if state.activeIllness then
                desiredChoiceId = "treat_acute_illness"
            elseif next(state.activeAnomalies or {}) then
                desiredChoiceId = HasUndiagnosedAnomaly(state)
                    and "diagnose_anomalies" or "treat_random_anomaly"
            end
            if choiceId ~= desiredChoiceId then choiceId = desiredChoiceId end
            ledger.healthLocations = nil
        end
    end
    HealthLocationEngine.GenerateMonth(state, ledger)
    local location = FindLocation(ledger, locationId)
    if not location or not CanHandleLocation(ledger, location) then return nil end
    local choice = location and FindChoice(location, choiceId)
    if not choice then return nil end
    if choice.cost and not EconomySystem.CanAfford(state, choice.cost) then return nil end

    local balanceBefore = EconomySystem.Balance(state)
    if choice.cost and choice.cost > 0 then
        EconomySystem.Spend(
            state, ledger, choice.cost,
            "health_location_cost:" .. locationId .. ":" .. choiceId
        )
    end

    local beforeCount = #(ledger.statChanges or {}) + 1
    local npcTrustBefore = {}
    local interactionNpcIds = {}
    for _, effect in ipairs(choice.effects or {}) do
        if effect.npcId then
            local npcState = NpcRelationshipService.EnsureState(state, effect.npcId)
            npcTrustBefore[effect.npcId] = npcState and npcState.trust or 0
            interactionNpcIds[effect.npcId] = true
        end
    end
    local selectedAnomalyId = choice.targetAnomalyId
    local selectedAnomaly = selectedAnomalyId and state.activeAnomalies[selectedAnomalyId] or nil
    if choice.reduceRandomAnomaly then
        selectedAnomalyId, selectedAnomaly = RandomAnomaly(state)
    end
    local anomalyBefore = selectedAnomaly and {
        id = selectedAnomalyId,
        part = selectedAnomaly.part or selectedAnomalyId,
        level = selectedAnomaly.level or 1,
    } or FirstAnomaly(state)
    local live = UnifiedState.Ensure(state)
    local before = { health = live.health, energy = live.energy, stress = live.stress }
    local effectLocationId = location.name == "医院" and "hospital" or locationId
    local effects = choice.effects
    local officeIncome = nil
    if choice.officeEarning then
        officeIncome = math.random(10, 20)
        effects = {
            { type = "STATE_DELTA", target = "liveState.energy", delta = -math.random(4, 8) },
            { type = "STATE_DELTA", target = "liveState.stress", delta = math.random(3, 7) },
            { type = "ADD_FACT", value = "HEALTH_LOCATION_LOAD_HANDLED" },
        }
        EconomySystem.Earn(state, ledger, officeIncome, "office_earning")
    end
    effects = EconomySystem.ScaleRecoveryEffects(state, ledger, effects, locationId)
    EffectExecutor.ApplyAll(
        effects,
        state,
        ledger,
        "health_location:" .. effectLocationId .. ":" .. choiceId
    )
    for npcId in pairs(interactionNpcIds) do
        NpcRelationshipService.RecordInteraction(state, npcId, { count = 1 })
        ledger.npcEncounterResult = ledger.npcEncounterResult or {
            intensity = "SHORT", npcIds = {}, locationId = location.trainingLocationId or locationId,
        }
        table.insert(ledger.npcEncounterResult.npcIds, npcId)
    end
    local conditionSourceId = "health_location:" .. effectLocationId .. ":" .. choiceId
    if choice.highIntensity and before.energy < 30 then
        OccupationalConditionSystem.AddAggravation(
            state, ledger, 2, conditionSourceId .. ":exhausted_training"
        )
    else
        OccupationalConditionSystem.ApplyTags(
            state, ledger, conditionSourceId,
            CopyList(choice.conditionTags), choice.conditionNature
        )
    end
    if choice.highIntensity then ledger.heavyTraining = true end
    if choice.officeEarning and math.random(1, 100) <= 15 then
        OccupationalConditionSystem.AddAggravation(
            state, ledger, 1, conditionSourceId .. ":extra_shift"
        )
        ledger.officeEarningAggravatedCondition = true
    end
    if location.name == "健身房" and before.energy <= 0 then
        UnifiedState.ApplyIllness(
            state, ledger, "health_location:gym:zero_energy_training"
        )
    end
    local diagnosedNow = false
    if choice.diagnoseAnomalies then
        diagnosedNow = UnifiedState.DiagnoseAllAnomalies(
            state, ledger, "hospital_diagnosis"
        )
    end
    if choice.deferDiagnosis then UnifiedState.DeferDiagnosis(state) end
    local treatedIllness = false
    if choice.treatIllness and state.activeIllness then
        state.activeIllness = nil
        treatedIllness = true
    end
    if choice.reduceAnomaly or choice.reduceRandomAnomaly then
        local anomalyId = selectedAnomalyId or (anomalyBefore and anomalyBefore.id)
        local anomaly = anomalyId and state.activeAnomalies[anomalyId] or nil
        if anomaly and anomalyId then
            UnifiedState.AdjustAnomaly(
                state, ledger, "health_location:hospital", anomalyId,
                { levelDelta = -1 }
            )
            OccupationalConditionSystem.ApplyTreatment(
                state, ledger, "health_location:hospital", anomalyId
            )
        end
        UnifiedState.SyncLegacy(state)
    end
    UnifiedState.RecordStateSnapshot(state, ledger, "health_location:" .. locationId, choiceId, before)

    MarkLocationHandled(ledger, location)
    location.selectedChoiceId = choiceId
    local changes = CaptureChanges(ledger, beforeCount)
    local balanceAfter = EconomySystem.Balance(state)
    if balanceAfter ~= balanceBefore then
        if #changes >= 3 then table.remove(changes) end
        table.insert(changes, { label = "活钱", delta = balanceAfter - balanceBefore })
    end
    for npcId, relationBefore in pairs(npcTrustBefore) do
        local npcState = NpcRelationshipService.EnsureState(state, npcId)
        local relationAfter = npcState and npcState.trust or relationBefore
        local npc = NpcData.Get(npcId)
        if relationAfter ~= relationBefore and npc and #changes < 3 then
            table.insert(changes, { label = npc.name .. "关系", delta = relationAfter - relationBefore })
        end
    end
    local anomalyAfter = nil
    if selectedAnomalyId then
        anomalyAfter = state.activeAnomalies[selectedAnomalyId]
    else
        anomalyAfter = FirstAnomaly(state)
    end
    if anomalyBefore and (choice.reduceAnomaly or choice.reduceRandomAnomaly)
        and #changes < 3 then
        table.insert(changes, {
            label = anomalyBefore.part .. "异常",
            text = anomalyAfter and "等级 -1" or "已解除",
        })
    end
    if diagnosedNow and #changes < 3 then
        table.insert(changes, { label = "身体异常", text = "已完成检查" })
    end
    if treatedIllness and #changes < 3 then
        table.insert(changes, { label = "急性透支", text = "已处理" })
    end
    local updatedLive = UnifiedState.Ensure(state)
    ledger.context = ledger.context or {}
    ledger.context.sleepQuality = updatedLive.energy
    ledger.context.recoveryCondition = updatedLive.health
    location.result = {
        text = choice.officeEarning and {
            "活钱还没到账，身体先预支了一点。",
            string.format("活钱 +%d。身体决定晚点再提交报销。", officeIncome),
        } or CopyList(choice.result),
        changes = changes,
    }
    return location.result
end

function HealthLocationEngine.ResolveTrainingLocation(state, trainingLocationId, choiceId)
    local ledger = state.currentLedger
    if not ledger or ledger.settlement then return nil end
    HealthLocationEngine.GenerateMonth(state, ledger)
    if ledger.healthLocationHandledId then return nil end
    ledger.trainingLocationHandledIds = ledger.trainingLocationHandledIds or {}
    if ledger.trainingLocationHandledIds[trainingLocationId] then return nil end
    local location = FindTrainingLocation(ledger, trainingLocationId)
    if location and (location.npcLocationEvent or location.npcIntroEvent) then return nil end
    local choice = location and FindChoice(location, choiceId)
    if not choice then return nil end

    local beforeCount = #(ledger.statChanges or {}) + 1
    local npcTrustBefore = {}
    local interactionNpcIds = {}
    for _, effect in ipairs(choice.effects or {}) do
        if effect.npcId then
            local npcState = NpcRelationshipService.EnsureState(state, effect.npcId)
            npcTrustBefore[effect.npcId] = npcState and npcState.trust or 0
            interactionNpcIds[effect.npcId] = true
        end
    end
    local live = UnifiedState.Ensure(state)
    local before = { health = live.health, energy = live.energy, stress = live.stress }
    local sourceId = "training_location:" .. trainingLocationId .. ":" .. choiceId
    EffectExecutor.ApplyAll(choice.effects, state, ledger, sourceId)
    for npcId in pairs(interactionNpcIds) do
        NpcRelationshipService.RecordInteraction(state, npcId, { count = 1 })
        ledger.npcEncounterResult = ledger.npcEncounterResult or {
            intensity = "SHORT", npcIds = {}, locationId = trainingLocationId,
        }
        table.insert(ledger.npcEncounterResult.npcIds, npcId)
    end
    if choice.highIntensity and before.energy < 30 then
        OccupationalConditionSystem.AddAggravation(state, ledger, 2, sourceId .. ":exhausted")
    else
        OccupationalConditionSystem.ApplyTags(
            state, ledger, sourceId,
            CopyList(choice.conditionTags), choice.conditionNature
        )
    end
    if choice.highIntensity then ledger.heavyTraining = true end
    if before.energy <= 0 then
        UnifiedState.ApplyIllness(state, ledger, sourceId .. ":zero_energy_training")
    end
    UnifiedState.RecordStateSnapshot(state, ledger, sourceId, choiceId, before)

    ledger.trainingLocationHandledIds[trainingLocationId] = true
    ConsumeHealthSceneAction(ledger, "TRAINING:" .. trainingLocationId)
    location.handled = true
    location.selectedChoiceId = choiceId
    local changes = CaptureChanges(ledger, beforeCount)
    for npcId, relationBefore in pairs(npcTrustBefore) do
        local npcState = NpcRelationshipService.EnsureState(state, npcId)
        local relationAfter = npcState and npcState.trust or relationBefore
        local npc = NpcData.Get(npcId)
        if relationAfter ~= relationBefore and npc and #changes < 3 then
            table.insert(changes, {
                label = npc.name .. "关系", delta = relationAfter - relationBefore,
            })
        end
    end
    local updatedLive = UnifiedState.Ensure(state)
    ledger.context = ledger.context or {}
    ledger.context.sleepQuality = updatedLive.energy
    ledger.context.recoveryCondition = updatedLive.health
    location.result = { text = CopyList(choice.result), changes = changes }
    return location.result
end

function HealthLocationEngine.ResolveNpcLocationEvent(state, locationId, eventId, choiceId)
    local ledger = state.currentLedger
    if not ledger or ledger.settlement then return nil end
    HealthLocationEngine.GenerateMonth(state, ledger)
    local location = FindLocation(ledger, locationId)
    local isTrainingLocation = false
    if not location then
        location = FindTrainingLocation(ledger, locationId)
        isTrainingLocation = location ~= nil
    end
    if isTrainingLocation then
        ledger.trainingLocationHandledIds = ledger.trainingLocationHandledIds or {}
        if ledger.trainingLocationHandledIds[locationId] then return nil end
        if ledger.healthLocationHandledId then return nil end
    elseif ledger.healthLocationHandledId then
        return nil
    end
    local event = NpcEventService.Get(eventId)
    local locationEvent = location and (location.npcLocationEvent or location.npcIntroEvent)
    local isIntro = event and event.type == "INTRO"
    local isFormerLoverEvent = event and event.formerLoverEvent == true
    if not location or not event or (not isIntro and not isFormerLoverEvent)
        or not locationEvent or locationEvent.id ~= eventId
        or not EventHasLocation(event, location.trainingLocationId or locationId) then return nil end
    local selected = nil
    for _, choice in ipairs(event.choices or {}) do
        if choice.id == choiceId then selected = choice break end
    end
    if not selected then return nil end
    local npcId = event.npcIds and event.npcIds[1] or nil
    local npcState = npcId and NpcRelationshipService.EnsureState(state, npcId) or nil
    if isIntro then
        npcId = nil
        for _, participantId in ipairs(event.npcIds or {}) do
            local participantState = NpcRelationshipService.EnsureState(state, participantId)
            if participantState and not participantState.introCompleted then
                npcId = participantId
                break
            end
        end
        npcState = npcId and NpcRelationshipService.EnsureState(state, npcId) or nil
        if not npcState or npcState.introCompleted then return nil end
    elseif not npcState or npcState.relationshipResult ~= "FORMER_LOVER"
        or npcState.isActive == false then
        return nil
    end

    local trustBefore = npcState.trust
    local eventSource = isIntro and "npc_intro:" or "former_lover_location:"
    EffectExecutor.ApplyAll(selected.effects, state, ledger, eventSource .. eventId .. ":" .. choiceId)
    NpcEventService.ResolveEvent(state, event, selected)
    ledger.npcEncounterResult = {
        intensity = "FORMAL",
        npcIds = event.npcIds or {},
        locationId = location.trainingLocationId or locationId,
        eventId = event.id,
    }
    if isTrainingLocation then
        ledger.trainingLocationHandledIds[locationId] = true
        ConsumeHealthSceneAction(ledger, "TRAINING:" .. locationId)
        location.handled = true
    else
        MarkLocationHandled(ledger, location)
    end
    location.selectedChoiceId = choiceId
    location.selectedNpcEventId = eventId
    local changes = {}
    local trustDelta = npcState.trust - trustBefore
    if trustDelta ~= 0 then
        local npc = NpcData.Get(npcId)
        table.insert(changes, { label = (npc and npc.name or "人物") .. "关系", delta = trustDelta })
    end
    location.result = {
        text = NpcUnlockResult.Normalize(selected.resultText, isIntro and { npcId } or {}),
        changes = changes,
        newlyIntroducedNpcIds = isIntro and { npcId } or {},
    }
    return location.result
end

HealthLocationEngine.ResolveNpcIntro = HealthLocationEngine.ResolveNpcLocationEvent

function HealthLocationEngine.IsServiceAvailable(state, locationId)
    local ledger = state.currentLedger
    if not ledger or ledger.settlement then return false end
    return ledger.healthLocationHandledId == nil
        and not (ledger.serviceLocationHandledIds and ledger.serviceLocationHandledIds[locationId])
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
