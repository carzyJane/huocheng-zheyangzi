local EffectExecutor = require("core.EffectExecutor")
local UnifiedState = require("core.UnifiedState")
local OccupationalConditionSystem = require("simulation.OccupationalConditionSystem")
local EconomySystem = require("simulation.EconomySystem")
local NpcData = require("data.NpcData")
local NpcRelationshipService = require("simulation.NpcRelationshipService")
local NpcEventService = require("simulation.NpcEventService")
local NpcUnlockResult = require("simulation.NpcUnlockResult")
local TrainingLocationService = require("simulation.TrainingLocationService")
local TrainingProjectService = require("simulation.TrainingProjectService")
local CarAccidentService = require("simulation.CarAccidentService")
local TrainingLocationEventService = require("simulation.TrainingLocationEventService")
local StudentCareerSystem = require("simulation.StudentCareerSystem")
local ActiveBuffSystem = require("simulation.ActiveBuffSystem")
local JingTaiService = require("simulation.JingTaiService")
local ZhouKaidanService = require("simulation.ZhouKaidanService")
local SeriousInjuryService = require("simulation.SeriousInjuryService")
local DentalConditionService = require("simulation.DentalConditionService")
local DentalConditionData = require("data.DentalConditionData")
local ColdConditionService = require("simulation.ColdConditionService")
local ColdConditionData = require("data.ColdConditionData")
local CareerLevelSystem = require("simulation.CareerLevelSystem")

local HealthLocationEngine = {}
local PENDING_ACTION_ACCOUNTING_VERSION = 2

local LOCATION_INTRO_ACTIVITY_CHOICE = {
    swimming_pool = "swim_recovery",
    crossfit_box = "crossfit_technique",
    hyrox_point = "hyrox_cycle",
    rehab_room = "rehab_complete",
    hiking_route = "hiking_normal",
}

local function IntroActivityChoice(state, locationId)
    local normal = TrainingLocationService.GetNormalEvent(state, locationId)
    local wanted = LOCATION_INTRO_ACTIVITY_CHOICE[locationId]
    for _, choice in ipairs(normal and normal.choices or {}) do
        if choice.id == wanted then return choice end
    end
    return normal and normal.choices and normal.choices[1] or nil
end

local function HasActiveLover(state)
    for _, npcState in pairs(state.npcStates or state.npcRelations or {}) do
        if npcState.relationshipResult == "LOVER" and npcState.isActive ~= false then
            return true
        end
    end
    return false
end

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

local function EnsureSpecialTrainingLocationEvents(state, ledger)
    TrainingLocationService.CheckConditions(state)
    ledger.trainingLocationEvents = ledger.trainingLocationEvents or {}
    for _, locationId in ipairs(TrainingLocationService.LocationIds) do
        if TrainingLocationService.IsUnlocked(state, locationId)
            and not ledger.trainingLocationEvents[locationId] then
            local selectedEvent = TrainingLocationEventService.GetTrainingLocationEvent(
                locationId, state
            )
            local normalEvent = TrainingLocationService.GetNormalEvent(state, locationId)
            local isNpcEvent = selectedEvent and selectedEvent.category == "npc"
            ledger.trainingLocationEvents[locationId] = {
                id = locationId,
                trainingLocationId = locationId,
                trainingPlan = (normalEvent and normalEvent.trainingPlan)
                    or (selectedEvent and selectedEvent.trainingPlan),
                currentStatus = isNpcEvent and "本月有事" or "本月可训练",
                event = not isNpcEvent and selectedEvent or nil,
                npcLocationEvent = isNpcEvent and selectedEvent or nil,
                npcLocationPrompt = isNpcEvent and selectedEvent.title or nil,
            }
        end
    end
end

local function DecorateColdLocationChoices(state, ledger)
    if not ColdConditionService.IsActive(state) then return end
    for _, location in ipairs(ledger.healthLocations or {}) do
        for _, choice in ipairs(location.event and location.event.choices or {}) do
            ColdConditionService.DecorateChoice(state, choice, ledger)
        end
    end
    for _, location in pairs(ledger.trainingLocationEvents or {}) do
        for _, choice in ipairs(location.event and location.event.choices or {}) do
            ColdConditionService.DecorateChoice(state, choice, ledger)
        end
        for _, choice in ipairs(location.npcLocationEvent and location.npcLocationEvent.choices or {}) do
            ColdConditionService.DecorateChoice(state, choice, ledger)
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

local function KnownAnomalyEntries(state)
    local entries = {}
    for id, anomaly in pairs(state.activeAnomalies or {}) do
        if anomaly.diagnosed == true then
            table.insert(entries, {
                id = tostring(id),
                label = string.format("【%s异常 Lv.%d】",
                    anomaly.part or tostring(id), anomaly.level or 1),
            })
        end
    end
    table.sort(entries, function(a, b) return a.id < b.id end)
    return entries
end

local function KnownAnomalyLabels(state)
    local labels = {}
    for _, entry in ipairs(KnownAnomalyEntries(state)) do table.insert(labels, entry.label) end
    return labels
end

local function KnownAnomalyText(state)
    local labels = KnownAnomalyLabels(state)
    return #labels > 0 and table.concat(labels, "、") or nil
end

local function CityWalkLocation()
    return {
        id = "LOAD", category = "LOAD", name = "City Walk",
        status = "时间很充裕",
        description = "没有通勤和打卡以后，整座城市都成了可以慢慢经过的地方。",
        signals = { "户外活动", "时间充裕" },
        impacts = { "压力", "精力", "活钱" },
        event = {
            title = "今天没有必须抵达的地方",
            body = "你出了门。没有通勤路线，也没有打卡时间。街道很长，空闲也变得很具体。",
            choices = {
                {
                    id = "city_walk_wander", text = "闲逛",
                    direction = "压力下降 / 健康小幅上升 / 精力小幅下降",
                    conditionTags = { "OUTDOOR_ACTIVITY", "WALKING", "LOW_INTENSITY_RECOVERY" },
                    conditionNature = "helpful",
                    result = {
                        "你沿着没有目的地的街道慢慢走了一圈。",
                        "没有找到工作，也没有遇见转折，但脑子终于安静了一会儿。",
                    },
                    effects = {
                        { type = "STATE_DELTA", target = "liveState.health", delta = 2 },
                        { type = "STATE_DELTA", target = "liveState.energy", delta = -2 },
                        { type = "STATE_DELTA", target = "liveState.stress", delta = -5 },
                    },
                },
                {
                    id = "city_walk_scavenge", text = "捡垃圾",
                    direction = "概率获得 0～10 活钱 / 健康小幅上升 / 精力下降",
                    conditionTags = { "OUTDOOR_ACTIVITY", "WALKING" },
                    conditionNature = "helpful",
                    cityWalkScavenge = true,
                    result = { "你沿街收集了一些可以送去回收的东西。" },
                    effects = {
                        { type = "STATE_DELTA", target = "liveState.health", delta = 1 },
                        { type = "STATE_DELTA", target = "liveState.energy", delta = -4 },
                        { type = "STATE_DELTA", target = "liveState.stress", delta = -2 },
                    },
                },
            },
        },
        auto = {
            text = "你没有出门。今天没人记你旷工，城市也没有替你完成步数。",
            effects = {},
        },
    }
end

local function RefreshUnemployedLoadLocation(state, ledger)
    if not StudentCareerSystem.IsUnemployed(state) then return end
    for index, location in ipairs(ledger.healthLocations or {}) do
        if location.id == "LOAD" and location.name ~= "City Walk" then
            local replacement = CityWalkLocation()
            for _, field in ipairs({
                "handled", "locked", "entryCommitted", "selectedChoiceId",
                "selectedNpcEventId", "result",
            }) do
                replacement[field] = location[field]
            end
            ledger.healthLocations[index] = replacement
            return
        end
    end
end

local function LoadLocation(state, live)
    if StudentCareerSystem.IsUnemployed(state) then return CityWalkLocation() end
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
    local isFormalCareer = CareerLevelSystem.IsFormalCareer(state)
    local careerProgress = isFormalCareer and CareerLevelSystem.Progress(state) or nil
    return {
        id = "LOAD", category = "LOAD", name = name,
        status = highStress and "负荷偏高" or (lowEnergy and "精力不足" or "久坐严重"),
        description = description,
        signals = highStress and { "压力上升", "久坐严重" } or { "精力下降", "久坐严重" },
        impacts = { "压力", "精力", "身体异常" },
        careerProgress = careerProgress,
        workType = "formal",
        event = {
            title = "事情准备占用今晚",
            body = description .. " 你可以处理工作，也可以先处理仍然属于你的身体。",
            choices = {
                {
                    id = "finish_load", text = "继续做完",
                    direction = isFormalCareer
                        and "职业进度 +1 / 精力下降 / 压力上升"
                        or "完成照护事务 / 精力下降 / 压力上升",
                    completedFormalWork = isFormalCareer,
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
                    direction = "加班费 +10～20 / 职业进度 +1 / 精力下降 / 压力上升",
                    completedFormalWork = true,
                    conditionTags = { "OVERTIME", "LONG_SITTING", "HIGH_STRESS_WORK" },
                    conditionNature = "harmful",
                    officeEarning = true,
                    result = { "加班费还没到账，身体先预支了一点。" },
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

local function EventHasLocation(event, locationId)
    if event and event.locationId == locationId then return true end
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
    local knownAnomalies = KnownAnomalyText(state)
    local hasUndiagnosedAnomaly = HasUndiagnosedAnomaly(state)
    local seriousEvent = SeriousInjuryService.HospitalEvent(state)
    if seriousEvent then
        return {
            id = "HOSPITAL", category = "MEDICAL", name = "医院",
            status = "严重伤病待处理",
            consumesHealthSceneAction = true,
            description = "普通不适已经被一路拖成了需要单独结算的伤病。",
            signals = { "严重伤病", "训练受限" },
            impacts = { "活钱", "恢复时间", "训练安排" },
            event = seriousEvent,
            auto = { text = "医院没有被使用。严重伤病继续保留原状态。", effects = {} },
        }
    end
    local coldStage = ColdConditionService.Stage(state)
    if coldStage == "cold" or coldStage == "lingering" or coldStage == "pneumonia" then
        local isPneumonia = coldStage == "pneumonia"
        return {
            id = "HOSPITAL", category = "MEDICAL", name = "医院",
            status = isPneumonia and "需要及时处理" or "可以缓解症状",
            consumesHealthSceneAction = true,
            description = isPneumonia
                and "感染已经持续三个月。医院可以缓解症状，但恢复仍需要时间。"
                or "医生可以让这个月舒服一点，但不能替你完成休息。",
            signals = { ColdConditionData.Stages[coldStage].label, "需要休息" },
            impacts = { "健康", "压力", "本月恶化风险" },
            event = {
                id = "hospital_cold_relief", title = "去医院看看",
                body = isPneumonia
                    and "医生：“这已经是肺炎。先处理症状，然后停止硬撑。”"
                    or "医生：“药可以缓解一点。真正需要执行的是休息。”",
                choices = {
                    {
                        id = "hospital_cold_relief", text = "接受对症处理",
                        direction = "活钱 -50 / 健康 +5 / 压力 -5 / 获得【药物缓解】1个月 / "
                            .. (isPneumonia and "肺炎仍需恢复" or "感冒仍存在"),
                        result = { "症状轻了一些。", isPneumonia
                            and "肺炎没有立刻消失，接下来仍需要休息。"
                            or "感冒没有因此从状态栏里消失。" },
                        effects = {
                            { type = "STATE_DELTA", target = "liveState.health", delta = 5 },
                            { type = "STATE_DELTA", target = "liveState.stress", delta = -5 },
                        },
                        treatColdSymptoms = true,
                        consumeHealthSceneAction = true,
                        cost = Cost(ColdConditionData.Hospital.cost),
                    },
                },
            },
            auto = { text = isPneumonia
                and "你没有去医院。肺炎继续按本月行为决定恢复情况。"
                or "你没有去医院。感冒继续按本月行为决定恢复情况。", effects = {} },
        }
    elseif coldStage == "suspected_cardiac" then
        return {
            id = "HOSPITAL", category = "MEDICAL", name = "医院",
            status = "建议尽快检查",
            consumesHealthSceneAction = true,
            description = "这已经不是普通感冒的处理入口。",
            signals = { "疑似心脏异常", "严重身体警告" },
            impacts = { "检查结果", "后续恢复" },
            event = {
                id = "hospital_cardiac_check", title = "检查心脏异常",
                body = "医生：“先检查。不要拿训练表现替代检查结果。”",
                choices = {
                    {
                        id = "hospital_cardiac_check", text = "接受检查",
                        direction = "活钱 -200 / 可能排除严重问题，也可能确诊【心肌炎】",
                        result = { "检查完成了。", "结果终于不再由本人猜测。" },
                        effects = {}, cardiacCheck = true,
                        consumeHealthSceneAction = true,
                        cost = Cost(ColdConditionData.CardiacCheck.cost),
                    },
                },
            },
            auto = { text = "你没有接受检查。疑似心脏异常继续保留。", effects = {} },
        }
    end
    if DentalConditionService.IsActive(state) then
        local dentalChoices = {
            {
                id = "treat_dental_discomfort", text = "治疗牙齿",
                direction = "移除【牙齿不适】 / 恢复健康可用空间 / 停止每月压力",
                result = { "牙齿处理完成。", "你终于不用先决定从哪一边开始嚼。" },
                effects = {},
                treatDentalDiscomfort = true,
                consumeHealthSceneAction = true,
                cost = Cost(DentalConditionData.Discomfort.hospitalTreatmentCost),
            },
        }
        if anomaly then
            if hasUndiagnosedAnomaly then
                table.insert(dentalChoices, {
                    id = "treat_body_while_dental", text = "检查并处理身体异常",
                    direction = "确认身体异常 / 其中一项下降1级 / 牙齿不适继续保留 / 健康 +35",
                    result = { "医院处理了一项普通身体异常。", "牙齿没有代领这次治疗，也没有因此离开。" },
                    effects = {
                        { type = "STATE_DELTA", target = "liveState.health", delta = 35 },
                        { type = "ADD_FACT", value = "LOCATION_TRAINING_WINDOW_SPENT" },
                    },
                    diagnoseAnomalies = true, reduceRandomAnomaly = true,
                    consumeHealthSceneAction = true, cost = Cost(200),
                })
            else
                for _, entry in ipairs(KnownAnomalyEntries(state)) do
                    table.insert(dentalChoices, {
                        id = "treat_body_while_dental_" .. entry.id,
                        text = "处理" .. entry.label,
                        direction = entry.label .. "下降1级 / 牙齿不适继续保留 / 健康 +35",
                        result = { "医院处理了" .. entry.label .. "。", "牙齿没有代领这次治疗，也没有因此离开。" },
                        effects = {
                            { type = "STATE_DELTA", target = "liveState.health", delta = 35 },
                            { type = "ADD_FACT", value = "LOCATION_TRAINING_WINDOW_SPENT" },
                        },
                        targetAnomalyId = entry.id, reduceAnomaly = true,
                        consumeHealthSceneAction = true, cost = Cost(200),
                    })
                end
            end
        end
        if state.activeIllness then
            table.insert(dentalChoices, {
                id = "treat_illness_while_dental", text = "处理【急性透支】",
                direction = "解除【急性透支】 / 牙齿不适继续保留 / 健康 +35",
                result = { "急性透支得到处理。", "牙齿继续等待自己的治疗选项。" },
                effects = {
                    { type = "STATE_DELTA", target = "liveState.health", delta = 35 },
                    { type = "ADD_FACT", value = "LOCATION_TRAINING_WINDOW_SPENT" },
                },
                treatIllness = true,
                consumeHealthSceneAction = true,
                cost = Cost(200),
            })
        end
        return {
            id = "HOSPITAL", category = "MEDICAL", name = "医院",
            status = "牙齿需要处理",
            consumesHealthSceneAction = true,
            description = "它不会因为换一边咀嚼就完成治疗。",
            signals = { "牙齿不适", "不会自然恢复" },
            impacts = { "健康上限", "每月压力" },
            event = {
                id = "hospital_dental_treatment", title = "治疗牙齿",
                body = "这次治疗只处理牙齿。肩、膝、腕、腰的恢复进度不会被它代领。",
                choices = dentalChoices,
            },
            auto = { text = "医院没有被使用。牙齿继续保持未治疗状态。", effects = {} },
        }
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
                        id = "treat_acute_illness", text = "处理【急性透支】",
                        direction = anomaly
                            and (hasUndiagnosedAnomaly
                                and "解除【急性透支】 / 检查身体异常并使其中一项下降1级 / 健康 +35"
                                or ("解除【急性透支】 / 同时可能处理：" .. knownAnomalies
                                    .. " / 其中一项下降1级 / 健康 +35"))
                            or "解除【急性透支】 / 健康 +35",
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
                        id = "diagnose_anomalies", text = "检查并处理身体异常",
                        direction = "确认全部异常 / 其中一项下降1级 / 健康 +35",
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
        local treatmentChoices = {}
        for _, entry in ipairs(KnownAnomalyEntries(state)) do
            table.insert(treatmentChoices, {
                id = "treat_anomaly_" .. entry.id,
                text = "处理" .. entry.label,
                direction = entry.label .. "下降1级 / 健康 +35",
                result = { "医院处理了" .. entry.label .. "。", "收费单和恢复效果都拒绝含蓄。" },
                effects = {
                    { type = "STATE_DELTA", target = "liveState.health", delta = 35 },
                    { type = "ADD_FACT", value = "LOCATION_TRAINING_WINDOW_SPENT" },
                },
                targetAnomalyId = entry.id, reduceAnomaly = true,
                consumeHealthSceneAction = true, cost = Cost(200),
            })
        end
        return {
            id = "HOSPITAL", category = "MEDICAL", name = "医院", status = "建议本人出现",
            consumesHealthSceneAction = true,
            description = "身体已经提交了故障报告。目前唯一的问题是，你还没有认真处理。",
            signals = { "身体异常", "训练受限" }, impacts = { "健康", "身体异常", "训练安排" },
            event = {
                id = "hospital_treatment", title = "身体希望获得一个正式说法",
                body = "疼痛不会因为已经确诊就自动失去法律效力。医生准备处理它，你则需要暂时放下英雄主义。",
                choices = treatmentChoices,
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

local function AddProsthesisHospitalEntry(state, location)
    if not location or not CarAccidentService.CanInstallAtHospital(state) then return location end
    location.status = "可安装义肢"
    location.description = "医生保留了义肢方案。你可以在本月有处理次数时回来安装。"
    location.signals = location.signals or {}
    location.impacts = location.impacts or {}
    table.insert(location.signals, "义肢方案")
    table.insert(location.impacts, "行动能力")
    location.event = location.event or { choices = {} }
    location.event.choices = location.event.choices or {}
    table.insert(location.event.choices, 1, {
        id = "install_prosthesis",
        text = "装义肢",
        direction = "进入义肢安装方案 / 安装成功后占用本月处理次数",
        result = {},
        effects = {},
        opensProsthesisEvent = true,
    })
    return location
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

local function HomeLocation(state, live)
    local poorRecovery = live.energy < 50 or live.stress >= 60
    local location = {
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
    if ColdConditionService.IsActive(state) then
        table.insert(location.event.choices, 1, {
            id = "cold_rest_at_home", text = "在家静养",
            direction = "本月工作收入降低 / 训练停止 / 压力 -5 / 精力 +10 / 提高恢复概率",
            coldRest = true,
            conditionTags = { "SLEEP_REGULARITY", "LOW_INTENSITY_RECOVERY" },
            conditionNature = "helpful",
            result = { "你把这个月的一部分安排交给了被子。", "休息不能报销时间，但能提高恢复概率。" },
            effects = {
                { type = "STATE_DELTA", target = "liveState.stress", delta = -5 },
                { type = "STATE_DELTA", target = "liveState.energy", delta = 10 },
            },
        })
    end
    return location
end

function HealthLocationEngine.ActionLimit(state)
    return StudentCareerSystem.IsUnemployed(state) and 3 or 2
end

function HealthLocationEngine.ActionId(locationId, isTrainingLocation)
    return isTrainingLocation and ("TRAINING:" .. locationId) or locationId
end

local function IsMonthlyHealthScene(location)
    return location and (location.id == "LOAD"
        or location.id == "RECOVERY" or location.id == "ACTIVITY")
end

local function NormalizedHandledCount(value)
    return math.max(0, math.floor(tonumber(value) or 0))
end

local function EnsureLocationActionCounts(ledger)
    ledger.locationActionCounts = ledger.locationActionCounts or {}
    local counts = ledger.locationActionCounts
    for locationId, handled in pairs(ledger.healthLocationHandledIds or {}) do
        if handled then counts[locationId] = math.max(1, NormalizedHandledCount(counts[locationId])) end
    end
    for locationId, handled in pairs(ledger.serviceLocationHandledIds or {}) do
        if handled then counts[locationId] = math.max(1, NormalizedHandledCount(counts[locationId])) end
    end
    for locationId, handled in pairs(ledger.trainingLocationHandledIds or {}) do
        if handled then
            local actionId = HealthLocationEngine.ActionId(locationId, true)
            counts[actionId] = math.max(1, NormalizedHandledCount(counts[actionId]))
        end
    end
    if ledger.healthLocationHandledId and not ledger.pendingLocationEntry then
        local actionId = ledger.healthLocationHandledId
        counts[actionId] = math.max(1, NormalizedHandledCount(counts[actionId]))
    end
    return counts
end

function HealthLocationEngine.LocationHandledCount(ledger, locationId, isTrainingLocation)
    if not ledger or not locationId then return 0 end
    local actionId = HealthLocationEngine.ActionId(locationId, isTrainingLocation)
    return NormalizedHandledCount(EnsureLocationActionCounts(ledger)[actionId])
end

local function PendingActionId(ledger)
    local pending = ledger and ledger.pendingLocationEntry
    if not pending then return nil end
    return pending.actionId or HealthLocationEngine.ActionId(
        pending.locationId, pending.isTrainingLocation == true
    )
end

function HealthLocationEngine.IsPendingAction(ledger, actionId)
    return PendingActionId(ledger) == actionId
end

local function MigratePendingActionAccounting(ledger)
    local pending = ledger and ledger.pendingLocationEntry
    if not pending or pending.actionAccountingVersion == PENDING_ACTION_ACCOUNTING_VERSION then
        return
    end
    -- Older builds deducted one action as soon as the event modal opened.
    -- Refund that reservation once; the action will now be charged only after a choice resolves.
    ledger.healthLocationActionsUsed = math.max(
        0,
        math.floor(tonumber(ledger.healthLocationActionsUsed) or 0) - 1
    )
    pending.actionAccountingVersion = PENDING_ACTION_ACCOUNTING_VERSION
end

local function InferredActionsUsed(ledger)
    local completedCount = 0
    for actionId, count in pairs(EnsureLocationActionCounts(ledger)) do
        if actionId == "LOAD" or actionId == "ACTIVITY" or actionId == "RECOVERY"
            or actionId:find("TRAINING:", 1, true) == 1 then
            completedCount = completedCount + NormalizedHandledCount(count)
        end
    end
    local actionIds = {}
    for locationId, handled in pairs(ledger.healthLocationHandledIds or {}) do
        if handled and (locationId == "LOAD" or locationId == "ACTIVITY"
            or locationId == "RECOVERY") then actionIds[locationId] = true end
    end
    for locationId, handled in pairs(ledger.trainingLocationHandledIds or {}) do
        if handled then actionIds["TRAINING:" .. locationId] = true end
    end
    if (ledger.healthLocationHandledId == "LOAD"
        or ledger.healthLocationHandledId == "ACTIVITY"
        or ledger.healthLocationHandledId == "RECOVERY")
        and not ledger.pendingLocationEntry then
        actionIds[ledger.healthLocationHandledId] = true
    end
    local legacyCount = 0
    for _ in pairs(actionIds) do legacyCount = legacyCount + 1 end
    return math.max(legacyCount, completedCount)
end

function HealthLocationEngine.ActionsUsed(state, ledger)
    ledger = ledger or (state and state.currentLedger)
    if not ledger then return 0 end
    MigratePendingActionAccounting(ledger)
    local inferred = InferredActionsUsed(ledger)
    local stored = math.max(0, math.floor(ledger.healthLocationActionsUsed or 0))
    if ledger.locationActionAccountingVersion ~= 2 then
        -- Version 1 also counted permanent services. Rebuild once from scene/training records.
        stored = inferred
        ledger.locationActionAccountingVersion = 2
    end
    local used = math.max(stored, inferred)
    ledger.healthLocationActionsUsed = used
    return used
end

function HealthLocationEngine.RemainingActions(state, ledger)
    ledger = ledger or (state and state.currentLedger)
    if not ledger or ledger.settlement or ledger.healthLocationsAutoSettled == true then
        return 0
    end
    return math.max(
        0,
        HealthLocationEngine.ActionLimit(state)
            - HealthLocationEngine.ActionsUsed(state, ledger)
    )
end

local function SyncLocationLocks(state, ledger)
    local exhausted = HealthLocationEngine.RemainingActions(state, ledger) <= 0
    for _, location in ipairs(ledger.healthLocations or {}) do
        if location.handled then
            location.locked = nil
        else
            location.locked = IsMonthlyHealthScene(location) and exhausted and true or nil
        end
    end
end

local function PrepareTrainingLocationForRepeat(state, location, locationId)
    local normalEvent = TrainingLocationService.GetNormalEvent(state, locationId)
    if not normalEvent then return end
    location.event = normalEvent
    location.trainingPlan = normalEvent.trainingPlan
    location.currentStatus = "本月可训练"
    location.npcLocationEvent = nil
    location.npcLocationPrompt = nil
    location.npcIntroEvent = nil
    location.npcIntroPrompt = nil
end

local function RestoreHandledLocations(state, ledger)
    ledger.healthLocationHandledIds = ledger.healthLocationHandledIds or {}
    local lastHandledId = ledger.healthLocationHandledId
    if type(lastHandledId) == "string" and not ledger.pendingLocationEntry
        and lastHandledId:find("TRAINING:", 1, true) ~= 1 then
        ledger.healthLocationHandledIds[lastHandledId] = true
    end
    for _, location in ipairs(ledger.healthLocations or {}) do
        local handledCount = HealthLocationEngine.LocationHandledCount(
            ledger, location.id, false
        )
        location.handled = IsMonthlyHealthScene(location)
            and handledCount >= HealthLocationEngine.ActionLimit(state) or false
    end
    for locationId, location in pairs(ledger.trainingLocationEvents or {}) do
        local handledCount = HealthLocationEngine.LocationHandledCount(
            ledger, locationId, true
        )
        location.handled = handledCount >= HealthLocationEngine.ActionLimit(state)
        if handledCount > 0 and not location.handled then
            PrepareTrainingLocationForRepeat(state, location, locationId)
        end
    end
end

local function RestorePendingLocationEntry(ledger)
    local pendingEntry = ledger.pendingLocationEntry
    if not pendingEntry then return end
    if pendingEntry.isTrainingLocation == true then
        local pendingTraining = ledger.trainingLocationEvents
            and ledger.trainingLocationEvents[pendingEntry.locationId]
        if pendingTraining then pendingTraining.entryCommitted = true end
        return
    end
    for _, pendingLocation in ipairs(ledger.healthLocations or {}) do
        if pendingLocation.id == pendingEntry.locationId then
            pendingLocation.entryCommitted = true
            return
        end
    end
end

function HealthLocationEngine.GenerateMonth(state, ledger)
    if not ledger then return nil end
    if ledger.healthLocations and (ledger.healthLocationsVersion == 9
        or ledger.settlement) then
        ledger.healthLocationHandledIds = ledger.healthLocationHandledIds or {}
        ledger.trainingLocationHandledIds = ledger.trainingLocationHandledIds or {}
        ledger.serviceLocationHandledIds = ledger.serviceLocationHandledIds or {}
        RefreshUnemployedLoadLocation(state, ledger)
        for _, location in ipairs(ledger.healthLocations) do
            if location.id == "LOAD" then
                location.careerProgress = CareerLevelSystem.IsFormalCareer(state)
                    and CareerLevelSystem.Progress(state) or nil
                break
            end
        end
        HealthLocationEngine.ActionsUsed(state, ledger)
        EnsureSpecialTrainingLocationEvents(state, ledger)
        DecorateColdLocationChoices(state, ledger)
        RestoreHandledLocations(state, ledger)
        RestorePendingLocationEntry(ledger)
        SyncLocationLocks(state, ledger)
        return ledger.healthLocations
    end
    local live = UnifiedState.Ensure(state)
    local anomaly = FirstAnomaly(state)
    local homeLocation = HomeLocation(state, live)
    ledger.trainingLocationEvents = {}
    EnsureSpecialTrainingLocationEvents(state, ledger)
    local healthLocations = { LoadLocation(state, live) }
    if homeLocation.status ~= "睡眠良好" or ColdConditionService.IsActive(state) then
        table.insert(healthLocations, homeLocation)
    end
    table.insert(healthLocations, AddProsthesisHospitalEntry(
        state, HospitalLocation(state, anomaly)
    ))
    table.insert(healthLocations, MassageLocation())
    table.insert(healthLocations, StreetStallLocation())
    ledger.healthLocations = healthLocations
    ledger.healthLocationsVersion = 9
    ledger.healthLocationHandledIds = ledger.healthLocationHandledIds or {}
    ledger.trainingLocationHandledIds = ledger.trainingLocationHandledIds or {}
    ledger.serviceLocationHandledIds = ledger.serviceLocationHandledIds or {}
    RestorePendingLocationEntry(ledger)
    RestoreHandledLocations(state, ledger)
    ledger.healthLocationsAutoSettled = false
    ledger.healthLocationsEasterEgg = ((state.time.absoluteMonth or 1) % 7 == 0)
    HealthLocationEngine.ActionsUsed(state, ledger)
    DecorateColdLocationChoices(state, ledger)
    SyncLocationLocks(state, ledger)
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

local function IsPermanentService(location, isTrainingLocation)
    return location ~= nil and isTrainingLocation ~= true
        and not IsMonthlyHealthScene(location)
end

local function CanHandleAction(state, ledger, actionId, location)
    local handledCount = NormalizedHandledCount(
        EnsureLocationActionCounts(ledger)[actionId]
    )
    local isTrainingLocation = type(actionId) == "string"
        and actionId:find("TRAINING:", 1, true) == 1
    local permanentService = IsPermanentService(location, isTrainingLocation)
    if not permanentService
        and handledCount >= HealthLocationEngine.ActionLimit(state) then return false end
    local pendingActionId = PendingActionId(ledger)
    if pendingActionId then
        return pendingActionId == actionId
            and location and location.entryCommitted == true
    end
    if not permanentService and HealthLocationEngine.RemainingActions(state, ledger) <= 0 then
        return false
    end
    return location ~= nil
end

local function CanHandleLocation(state, ledger, location)
    if not CanHandleAction(state, ledger, location.id, location) then return false end
    return true
end

local function ConsumeHealthSceneAction(state, ledger, selectedLocationId)
    ledger.healthLocationActionsUsed = HealthLocationEngine.ActionsUsed(state, ledger) + 1
    ledger.healthLocationHandledId = selectedLocationId
end

local function RecordLocationHandled(state, ledger, location, locationId, isTrainingLocation)
    local actionId = HealthLocationEngine.ActionId(locationId, isTrainingLocation)
    local counts = EnsureLocationActionCounts(ledger)
    local previousHandledCount = NormalizedHandledCount(counts[actionId])
    local permanentService = IsPermanentService(location, isTrainingLocation)
    if not permanentService then ConsumeHealthSceneAction(state, ledger, actionId) end
    local handledCount = previousHandledCount + 1
    counts[actionId] = handledCount
    location.handled = not permanentService
        and handledCount >= HealthLocationEngine.ActionLimit(state)
    location.entryCommitted = nil
    ledger.pendingLocationEntry = nil
    if isTrainingLocation then
        ledger.trainingLocationHandledIds = ledger.trainingLocationHandledIds or {}
        ledger.trainingLocationHandledIds[locationId] = true
        if not location.handled then
            PrepareTrainingLocationForRepeat(state, location, locationId)
        end
    else
        ledger.healthLocationHandledIds = ledger.healthLocationHandledIds or {}
        ledger.healthLocationHandledIds[locationId] = true
    end
    if not isTrainingLocation and not IsMonthlyHealthScene(location) then
        ledger.serviceLocationHandledIds = ledger.serviceLocationHandledIds or {}
        ledger.serviceLocationHandledIds[locationId] = true
    end
    SyncLocationLocks(state, ledger)
    return handledCount
end

local function MarkLocationHandled(state, ledger, location)
    return RecordLocationHandled(state, ledger, location, location.id, false)
end

function HealthLocationEngine.CompletePendingAction(state, locationId)
    local ledger = state and state.currentLedger or nil
    if not ledger or ledger.settlement then return false end
    HealthLocationEngine.GenerateMonth(state, ledger)
    local location = FindLocation(ledger, locationId)
    if not location or not HealthLocationEngine.IsPendingAction(ledger, locationId)
        or location.entryCommitted ~= true then return false end
    MarkLocationHandled(state, ledger, location)
    -- Rebuild the location after the external flow changes its availability,
    -- so unemployed players with a second action never see a stale install entry.
    ledger.healthLocations = nil
    HealthLocationEngine.GenerateMonth(state, ledger)
    return true
end

function HealthLocationEngine.CancelPendingAction(state, locationId)
    local ledger = state and state.currentLedger or nil
    if not ledger or not HealthLocationEngine.IsPendingAction(ledger, locationId) then
        return false
    end
    local pending = ledger.pendingLocationEntry
    local location = pending.isTrainingLocation
        and FindTrainingLocation(ledger, pending.locationId)
        or FindLocation(ledger, pending.locationId)
    if location then location.entryCommitted = nil end
    ledger.pendingLocationEntry = nil
    SyncLocationLocks(state, ledger)
    return true
end

function HealthLocationEngine.CommitLocationEntry(state, locationId, isTrainingLocation)
    local ledger = state and state.currentLedger or nil
    if not ledger or ledger.settlement then return false end
    HealthLocationEngine.GenerateMonth(state, ledger)
    local location = isTrainingLocation
        and FindTrainingLocation(ledger, locationId) or FindLocation(ledger, locationId)
    if not location then return false end
    local actionId = HealthLocationEngine.ActionId(locationId, isTrainingLocation)
    if PendingActionId(ledger) then
        return HealthLocationEngine.IsPendingAction(ledger, actionId)
            and location.entryCommitted == true
    end
    if isTrainingLocation then
        if not TrainingLocationService.IsUnlocked(state, locationId) then
            return false
        end
    elseif not CanHandleLocation(state, ledger, location) then
        return false
    end
    if not IsPermanentService(location, isTrainingLocation)
        and HealthLocationEngine.RemainingActions(state, ledger) <= 0 then return false end
    location.entryCommitted = true
    ledger.pendingLocationEntry = {
        locationId = locationId,
        isTrainingLocation = isTrainingLocation == true,
        actionId = actionId,
        actionAccountingVersion = PENDING_ACTION_ACCOUNTING_VERSION,
    }
    SyncLocationLocks(state, ledger)
    return true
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
            treat_dental_discomfort = true,
            treat_body_while_dental = true,
            treat_illness_while_dental = true,
            hospital_cold_relief = true,
            hospital_cardiac_check = true,
        }
        local isTargetedAnomalyTreatment = type(choiceId) == "string"
            and (choiceId:find("^treat_anomaly_") ~= nil
                or choiceId:find("^treat_body_while_dental_") ~= nil)
        if hospitalActionIds[choiceId] or isTargetedAnomalyTreatment then
            local knownEntries = KnownAnomalyEntries(state)
            if choiceId == "treat_random_anomaly" and knownEntries[1] then
                choiceId = "treat_anomaly_" .. knownEntries[1].id
            elseif choiceId == "treat_body_while_dental"
                and not HasUndiagnosedAnomaly(state) and knownEntries[1] then
                choiceId = "treat_body_while_dental_" .. knownEntries[1].id
            end
            local desiredChoiceId = "confirm_healthy"
            local coldStage = ColdConditionService.Stage(state)
            if coldStage == "cold" or coldStage == "lingering"
                or coldStage == "pneumonia" then
                desiredChoiceId = "hospital_cold_relief"
            elseif coldStage == "suspected_cardiac" then
                desiredChoiceId = "hospital_cardiac_check"
            elseif DentalConditionService.IsActive(state)
                and (choiceId == "treat_body_while_dental"
                    or choiceId:find("^treat_body_while_dental_")
                    or choiceId == "treat_illness_while_dental") then
                desiredChoiceId = choiceId
            elseif DentalConditionService.IsActive(state) then
                desiredChoiceId = "treat_dental_discomfort"
            elseif state.activeIllness then
                desiredChoiceId = "treat_acute_illness"
            elseif next(state.activeAnomalies or {}) then
                desiredChoiceId = HasUndiagnosedAnomaly(state)
                    and "diagnose_anomalies" or choiceId
            end
            if choiceId ~= desiredChoiceId then choiceId = desiredChoiceId end
            ledger.healthLocations = nil
        end
    end
    HealthLocationEngine.GenerateMonth(state, ledger)
    local location = FindLocation(ledger, locationId)
    if not location or not CanHandleLocation(state, ledger, location) then return nil end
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
    local formalWorkResult = nil
    local cityWalkIncome = nil
    if choice.officeEarning then
        officeIncome = math.random(10, 20)
        effects = {
            { type = "STATE_DELTA", target = "liveState.energy", delta = -math.random(4, 8) },
            { type = "STATE_DELTA", target = "liveState.stress", delta = math.random(3, 7) },
            { type = "ADD_FACT", value = "HEALTH_LOCATION_LOAD_HANDLED" },
        }
        EconomySystem.Earn(state, ledger, officeIncome, "office_earning")
    elseif choice.cityWalkScavenge then
        cityWalkIncome = math.random(0, 10)
        if cityWalkIncome > 0 then
            EconomySystem.Earn(state, ledger, cityWalkIncome, "city_walk_recycling")
        end
    end
    if choice.completedFormalWork then
        local monthKey = string.format("%d-%02d", ledger.year or state.time.year,
            ledger.month or state.time.month)
        formalWorkResult = CareerLevelSystem.ResolveFormalWork(
            state, ledger, monthKey .. ":" .. locationId
        )
        if formalWorkResult then
            location.careerProgress = CareerLevelSystem.Progress(state)
            if formalWorkResult.leveledUp then
                ledger.careerPromotion = {
                    oldLevel = formalWorkResult.oldLevel,
                    newLevel = formalWorkResult.newLevel,
                    oldCount = formalWorkResult.oldCount,
                    newCount = formalWorkResult.newCount,
                }
            end
        end
    end
    effects = EconomySystem.ScaleRecoveryEffects(state, ledger, effects, locationId)
    EffectExecutor.ApplyAll(
        effects,
        state,
        ledger,
        "health_location:" .. effectLocationId .. ":" .. choiceId
    )
    ColdConditionService.RecordAction(state, ledger, choice)
    if choice.coldRest then
        ledger.trainingBlocked = true
        ledger.absenceReason = "cold_rest"
        ledger.monthTrainingDecision = ledger.monthTrainingDecision or state.monthTrainingDecision or {}
        ledger.monthTrainingDecision.resolved = true
        ledger.monthTrainingDecision.finalVisits = 0
        ledger.monthTrainingDecision.absenceReason = "cold_rest"
        state.monthTrainingDecision = ledger.monthTrainingDecision
    end
    local seriousTreatmentResolved = false
    if choice.seriousInjuryTreatment then
        seriousTreatmentResolved = SeriousInjuryService.ResolveTreatment(
            state,
            ledger,
            choice.seriousInjuryPartId,
            choice.seriousInjuryTreatment,
            "health_location:hospital:" .. choiceId
        )
    end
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
    TrainingLocationService.RecordChoice(state, location.trainingLocationId or locationId, choice)
    state.npcSchedule = state.npcSchedule or {}
    state.npcSchedule.lastLocationVisitEventType = "NORMAL"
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
    local treatedDental = false
    if choice.treatDentalDiscomfort and DentalConditionService.IsActive(state) then
        treatedDental = DentalConditionService.Treat(
            state, ledger, "health_location:hospital:dental"
        )
    end
    local coldRelieved = false
    if choice.treatColdSymptoms then
        coldRelieved = ColdConditionService.ApplyHospitalRelief(state, ledger)
    end
    local cardiacChecked = false
    if choice.cardiacCheck then
        cardiacChecked = ColdConditionService.ResolveCardiacCheck(state, ledger)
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
    local rehabReferralUnlockedNow = false
    if locationId == "HOSPITAL" and state.rehabRoomReferralRecorded ~= true then
        state.rehabRoomReferralRecorded = true
        state.rehabRoomReferralMigrationVersion = 1
        ledger.rehabRoomReferralRecorded = true
        rehabReferralUnlockedNow = true
    end
    TrainingLocationService.CheckConditions(state)
    EnsureSpecialTrainingLocationEvents(state, ledger)
    UnifiedState.RecordStateSnapshot(state, ledger, "health_location:" .. locationId, choiceId, before)

    MarkLocationHandled(state, ledger, location)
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
    if treatedDental and #changes < 3 then
        table.insert(changes, { label = "牙齿不适", text = "已治疗" })
    end
    if coldRelieved and #changes < 3 then
        table.insert(changes, { label = "药物缓解", text = "持续1个月，感冒仍存在" })
    end
    if cardiacChecked and #changes < 3 then
        local definition = ColdConditionService.Definition(state)
        table.insert(changes, { label = "检查结果", text = definition and definition.label or "已排除" })
    end
    if formalWorkResult and #changes < 3 then
        table.insert(changes, { label = "职业进度",
            text = string.format("%d → %d", formalWorkResult.oldCount, formalWorkResult.newCount) })
    end
    if formalWorkResult and formalWorkResult.leveledUp and #changes < 3 then
        table.insert(changes, { label = "职业等级提升",
            text = string.format("Lv.%d → Lv.%d",
                formalWorkResult.oldLevel, formalWorkResult.newLevel) })
    end
    ColdConditionService.DecorateEvent(state, ledger.responseEvent, ledger)
    if seriousTreatmentResolved and #changes < 3 then
        local treatmentLabels = {
            conservative = "已开始保守治疗",
            surgery = "已完成手术",
            defer = "继续拖着",
        }
        table.insert(changes, {
            label = "严重伤病",
            text = treatmentLabels[choice.seriousInjuryTreatment] or "已处理",
        })
    end
    if rehabReferralUnlockedNow and #changes < 3 then
        table.insert(changes, { label = "康复训练室", text = "已解锁" })
    end
    local updatedLive = UnifiedState.Ensure(state)
    ledger.context = ledger.context or {}
    ledger.context.sleepQuality = updatedLive.energy
    ledger.context.recoveryCondition = updatedLive.health
    local resultText = choice.officeEarning and {
            "加班费还没到账，身体先预支了一点。",
            string.format("额外加班费 +%d 活钱。身体决定晚点再提交报销。",
                officeIncome),
        } or (choice.cityWalkScavenge and {
            cityWalkIncome > 0
                and "你把沿路捡到的纸箱和瓶罐送去了回收点。"
                or "你捡了一路，最后只收获一袋分类明确的垃圾。",
            cityWalkIncome > 0
                and string.format(
                    "活钱 +%d。金额不多，但今天至少有一件事当场结算。",
                    cityWalkIncome
                )
                or "活钱 +0。城市干净了一点，钱包保持原判。",
        } or CopyList(choice.result))
    if formalWorkResult and not choice.officeEarning then
        table.insert(resultText, string.format("工作表现已记录。职业进度 %d → %d。",
            formalWorkResult.oldCount, formalWorkResult.newCount))
    elseif formalWorkResult then
        table.insert(resultText, string.format("职业进度 %d → %d。",
            formalWorkResult.oldCount, formalWorkResult.newCount))
    end
    if formalWorkResult and formalWorkResult.leveledUp then
        table.insert(resultText, string.format(
            "职业等级提升：Lv.%d → Lv.%d。你的工作表现得到了认可。",
            formalWorkResult.oldLevel, formalWorkResult.newLevel))
    end
    if rehabReferralUnlockedNow then
        table.insert(resultText,
            "医生告诉你，有个特殊的地方可以给你松松筋骨，但是也走不了医保。")
    end
    location.result = {
        text = resultText,
        changes = changes,
    }
    return location.result
end

function HealthLocationEngine.ResolveTrainingLocation(state, trainingLocationId, choiceId)
    local ledger = state.currentLedger
    if not ledger or ledger.settlement then return nil end
    HealthLocationEngine.GenerateMonth(state, ledger)
    local reservedActionId = "TRAINING:" .. trainingLocationId
    if not TrainingLocationService.IsUnlocked(state, trainingLocationId) then return nil end
    local location = FindTrainingLocation(ledger, trainingLocationId)
    if not CanHandleAction(state, ledger, reservedActionId, location) then return nil end
    if location and (location.npcLocationEvent or location.npcIntroEvent) then return nil end
    local choice = location and FindChoice(location, choiceId)
    if not choice then return nil end
    if choice.cost and choice.cost > 0 and not EconomySystem.CanAfford(state, choice.cost) then
        return nil
    end

    local beforeCount = #(ledger.statChanges or {}) + 1
    local balanceBefore = EconomySystem.Balance(state)
    if choice.cost and choice.cost > 0 then
        if not EconomySystem.Spend(
            state, ledger, choice.cost,
            "training_location_cost:" .. trainingLocationId .. ":" .. choiceId
        ) then return nil end
    end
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
    if not EffectExecutor.ApplyAll(choice.effects, state, ledger, sourceId) then return nil end
    ColdConditionService.RecordAction(state, ledger, choice)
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
    TrainingLocationService.RecordChoice(state, trainingLocationId, choice)
    TrainingProjectService.RecordLocationAction(state, ledger, trainingLocationId, choice)
    state.npcSchedule = state.npcSchedule or {}
    state.npcSchedule.lastLocationVisitEventType = "NORMAL"
    local recoveryShortened = choice.shortenAnomalyRecovery == true
        and TrainingLocationService.ShortenAnomalyRecovery(
            state, ledger, sourceId .. ":recovery"
        ) or false
    if choice.highIntensity then ledger.heavyTraining = true end
    if before.energy <= 0 then
        UnifiedState.ApplyIllness(state, ledger, sourceId .. ":zero_energy_training")
    end
    UnifiedState.RecordStateSnapshot(state, ledger, sourceId, choiceId, before)

    RecordLocationHandled(state, ledger, location, trainingLocationId, true)
    location.selectedChoiceId = choiceId
    local changes = CaptureChanges(ledger, beforeCount)
    local balanceAfter = EconomySystem.Balance(state)
    if balanceAfter ~= balanceBefore and #changes < 3 then
        table.insert(changes, { label = "活钱", delta = balanceAfter - balanceBefore })
    end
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
    if recoveryShortened then
        table.insert(changes, { label = "身体异常", text = "恢复进度 -1个月" })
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
    local actionId = HealthLocationEngine.ActionId(locationId, isTrainingLocation)
    if not CanHandleAction(state, ledger, actionId, location) then
        return nil
    end
    local event = NpcEventService.Get(eventId)
    local locationEvent = location and (location.npcLocationEvent or location.npcIntroEvent)
    local isIntro = event and event.type == "INTRO"
    local isFormerLoverEvent = event and event.formerLoverEvent == true
    local isLocationVisit = event and event.trigger == "LOCATION_VISIT"
    if not location or not event or (not isLocationVisit and not isFormerLoverEvent)
        or not locationEvent or locationEvent.id ~= eventId
        or not EventHasLocation(event, location.trainingLocationId or locationId) then return nil end
    local selected = nil
    for _, choice in ipairs(event.choices or {}) do
        if choice.id == choiceId then selected = choice break end
    end
    if not selected then return nil end
    ColdConditionService.DecorateChoice(state, selected, ledger)
    if selected.coldActionBlocked then return nil end
    if selected.requiredRelationshipResult then
        local primary = event.npcIds and event.npcIds[1]
        local relation = primary and NpcRelationshipService.EnsureState(state, primary)
        if not relation or relation.relationshipResult ~= selected.requiredRelationshipResult then
            return nil
        end
    end
    if selected.relationshipRoute == "lover"
        and StudentCareerSystem.IsHighSchoolStudent(state) then return nil end
    if selected.relationshipRoute == "lover" and HasActiveLover(state) then return nil end
    if selected.requiresNoActiveAnomalies and next(state.activeAnomalies or {}) then return nil end
    if selected.requiresRehabBoundary then
        local gu = NpcRelationshipService.EnsureState(state, "gu_huan")
        local now = state.time and (state.time.absoluteMonth or state.time.month) or 0
        local last = gu and gu.revealedFlags.last_rehab_intervention_month
        if type(last) == "number" and now - last < 3 then return nil end
    end
    if ActiveBuffSystem.BlockReasonForChoice(state, selected)
        or JingTaiService.BlockReasonForChoice(state, selected)
        or ZhouKaidanService.BlockReasonForChoice(state, selected) then return nil end
    if selected.cost and selected.cost > 0
        and not EconomySystem.CanAfford(state, selected.cost) then return nil end

    local introducedBefore = {}
    local trustBefore = {}
    local hasUnintroducedParticipant = false
    for _, npcId in ipairs(event.npcIds or {}) do
        local npcState = NpcRelationshipService.EnsureState(state, npcId)
        introducedBefore[npcId] = npcState and npcState.introCompleted == true
        trustBefore[npcId] = npcState and npcState.trust or 0
        if npcState and not npcState.introCompleted then hasUnintroducedParticipant = true end
    end
    if isIntro then
        if not hasUnintroducedParticipant then return nil end
    elseif isFormerLoverEvent then
        local formerNpcId = event.npcIds and event.npcIds[1]
        local formerState = formerNpcId
            and NpcRelationshipService.EnsureState(state, formerNpcId) or nil
        if not formerState or formerState.relationshipResult ~= "FORMER_LOVER"
            or formerState.isActive == false then return nil end
    end

    if selected.cost and selected.cost > 0 then
        if not EconomySystem.Spend(
            state, ledger, selected.cost,
            "npc_location_cost:" .. eventId .. ":" .. choiceId
        ) then return nil end
    end
    local eventSource = isIntro and "npc_intro:"
        or (isFormerLoverEvent and "former_lover_location:" or "npc_location_story:")
    local beforeCount = #(ledger.statChanges or {}) + 1
    local resolvedChoice = selected
    if isIntro and isTrainingLocation then
        local activity = IntroActivityChoice(state, locationId)
        if activity then
            resolvedChoice = {}
            for key, value in pairs(selected) do resolvedChoice[key] = value end
            resolvedChoice.effects = CopyList(activity.effects)
            for _, effect in ipairs(selected.effects or {}) do
                table.insert(resolvedChoice.effects, effect)
            end
            resolvedChoice.conditionTags = CopyList(activity.conditionTags)
            resolvedChoice.highIntensity = activity.highIntensity
            resolvedChoice.shortenAnomalyRecovery = activity.shortenAnomalyRecovery
        end
    end
    ColdConditionService.DecorateChoice(state, resolvedChoice, ledger)
    if resolvedChoice.coldActionBlocked then return nil end
    if not EffectExecutor.ApplyAll(
        resolvedChoice.effects, state, ledger, eventSource .. eventId .. ":" .. choiceId
    ) then return nil end
    ColdConditionService.RecordAction(state, ledger, resolvedChoice)
    NpcEventService.ResolveEvent(state, event, selected)
    TrainingLocationService.RecordChoice(state, locationId, resolvedChoice)
    if isTrainingLocation then
        TrainingProjectService.RecordLocationAction(
            state, ledger, location.trainingLocationId or locationId, resolvedChoice
        )
    end
    ledger.npcEncounterResult = {
        intensity = "FORMAL",
        npcIds = event.npcIds or {},
        locationId = location.trainingLocationId or locationId,
        eventId = event.id,
    }
    if isTrainingLocation then
        RecordLocationHandled(state, ledger, location, locationId, true)
    else
        MarkLocationHandled(state, ledger, location)
    end
    location.selectedChoiceId = choiceId
    location.selectedNpcEventId = eventId
    local newlyIntroducedNpcIds = {}
    local changes = CaptureChanges(ledger, beforeCount)
    for _, npcId in ipairs(event.npcIds or {}) do
        local npcState = NpcRelationshipService.EnsureState(state, npcId)
        if npcState and npcState.introCompleted and not introducedBefore[npcId] then
            table.insert(newlyIntroducedNpcIds, npcId)
        end
        local trustDelta = (npcState and npcState.trust or trustBefore[npcId])
            - (trustBefore[npcId] or 0)
        if trustDelta ~= 0 and #changes < 3 then
            local npc = NpcData.Get(npcId)
            table.insert(changes, {
                label = (npc and npc.name or "人物") .. "关系", delta = trustDelta,
            })
        end
    end
    local primaryNpcId = event.npcIds and event.npcIds[1]
    local primaryNpcState = primaryNpcId
        and NpcRelationshipService.EnsureState(state, primaryNpcId) or nil
    local resultText = selected.resultTextByRelationshipResult and primaryNpcState
        and selected.resultTextByRelationshipResult[primaryNpcState.relationshipResult]
        or selected.resultText or selected.result or {}
    location.result = {
        text = NpcUnlockResult.Normalize(resultText, newlyIntroducedNpcIds),
        changes = changes,
        newlyIntroducedNpcIds = newlyIntroducedNpcIds,
    }
    return location.result
end

HealthLocationEngine.ResolveNpcIntro = HealthLocationEngine.ResolveNpcLocationEvent

function HealthLocationEngine.IsServiceAvailable(state, locationId)
    local ledger = state.currentLedger
    if not ledger or ledger.settlement then return false end
    return HealthLocationEngine.RemainingActions(state, ledger) > 0
        and HealthLocationEngine.LocationHandledCount(ledger, locationId, false)
            < HealthLocationEngine.ActionLimit(state)
end

function HealthLocationEngine.SettleUnprocessed(state, ledger)
    if not ledger or ledger.healthLocationsAutoSettled then return end
    HealthLocationEngine.GenerateMonth(state, ledger)
    ledger.healthLocationAutoResults = {}
    for _, location in ipairs(ledger.healthLocations) do
        if HealthLocationEngine.LocationHandledCount(ledger, location.id, false) == 0 then
            EffectExecutor.ApplyAll(location.auto.effects, state, ledger, "health_location_auto:" .. location.id)
            ledger.healthLocationAutoResults[location.id] = location.auto.text
        end
    end
    ledger.healthLocationsAutoSettled = true
end

return HealthLocationEngine
