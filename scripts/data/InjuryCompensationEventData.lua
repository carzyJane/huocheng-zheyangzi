local InjuryCompensationEventData = {}

local function Choice(id, text, options)
    options = options or {}
    return {
        id = id, text = text, effects = options.effects or {}, resultText = options.resultText,
        trainingGrowthModifier = options.trainingGrowthModifier,
        trainingSessionMultiplier = options.trainingSessionMultiplier,
        anomalyAdjustment = options.anomalyAdjustment,
        dynamicAnomaly = options.dynamicAnomaly,
        lowEnergyLevel = options.lowEnergyLevel,
        compensationRisk = options.compensationRisk,
        temporaryDiscomfort = options.temporaryDiscomfort,
        highConsumption = options.highConsumption == true,
        tags = options.highConsumption and { "high_consumption" } or nil,
        consequenceHint = options.consequenceHint,
    }
end

local function Event(id, partId, minimumLevel, title, body, choices, weight)
    return {
        id = id, kind = "BODY_COMPENSATION", category = "body", source = "body",
        bodyEventType = "COMPENSATION", partId = partId, minimumAnomalyLevel = minimumLevel,
        title = title, body = body, choices = choices, cooldownMonths = 4,
        partCooldownMonths = 2, baseWeight = weight or 13,
    }
end

local function Stop(id)
    return Choice(id, "立刻停下", {
        trainingSessionMultiplier = 0, consequenceHint = "本月训练结束",
        resultText = { "你结束了这次训练。代偿没有继续扩建。" },
    })
end

InjuryCompensationEventData.Events = {
    Event("comp_shoulder_wrist", "shoulder", 3, "手腕被迫理解你的肩",
        "为了避开肩膀疼痛，你偷偷改了握法。\n\n手腕第一时间收到了通知。", {
            Stop("comp_shoulder_wrist_stop"),
            Choice("comp_shoulder_wrist_reduce", "减量并调整握法", { trainingGrowthModifier = 0.5,
                compensationRisk = { partId = "wrist", multiplier = 1.35, months = 1 },
                consequenceHint = "训练收益 -50% / 手腕风险小幅上升" }),
            Choice("comp_shoulder_wrist_push", "继续推举", { highConsumption = true,
                dynamicAnomaly = { target = "wrist", level = 1, duration = 1 },
                lowEnergyLevel = 2, consequenceHint = "手腕获得 Lv.1 / 低精力时 Lv.2" }),
        }),
    Event("comp_shoulder_bar", "shoulder", 3, "杠铃开始斜着理解你",
        "杠铃下降时，一边明显更快。\n\n你在卧推。杠铃在滑坡。", {
            Stop("comp_shoulder_bar_stop"),
            Choice("comp_shoulder_bar_light", "换轻重量", { trainingGrowthModifier = 0.5,
                compensationRisk = { partId = "wrist", multiplier = 1.4, months = 2 },
                consequenceHint = "训练收益 -50% / 手腕风险↑" }),
            Choice("comp_shoulder_bar_force", "把这一组做完", { highConsumption = true,
                anomalyAdjustment = { target = "self", levelDelta = 1, resetMonths = 2 },
                compensationRisk = { partId = "wrist", multiplier = 1.7, months = 2 },
                consequenceHint = "肩部 +1级 / 手腕风险大幅上升" }),
        }),
    Event("comp_knee_waist", "knee", 2, "髋关节被临时调岗",
        "膝盖不愿意往前。屁股只好疯狂往后。\n\n深蹲逐渐变成一种不明动作。", {
            Stop("comp_knee_waist_stop"),
            Choice("comp_knee_waist_reduce", "降低重量和幅度", { trainingGrowthModifier = 0.5,
                compensationRisk = { partId = "waist", multiplier = 1.35, months = 1 },
                consequenceHint = "训练收益 -50% / 腰部风险小幅上升" }),
            Choice("comp_knee_waist_continue", "继续练", { highConsumption = true,
                compensationRisk = { partId = "waist", multiplier = 1.8, months = 2 },
                consequenceHint = "腰部异常概率大幅上升" }),
        }),
    Event("comp_knee_ankle", "knee", 2, "脚踝被卷进来了",
        "为了避开膝盖，你的脚开始悄悄往外转。\n\n脚踝：这跟我有什么关系？", {
            Stop("comp_knee_ankle_stop"),
            Choice("comp_knee_ankle_adjust", "调整站姿，轻量完成", { trainingGrowthModifier = 0.5,
                consequenceHint = "训练收益 -50%" }),
            Choice("comp_knee_ankle_continue", "保持这个角度继续", { highConsumption = true,
                temporaryDiscomfort = { id = "ankle", label = "踝部不适", months = 1 },
                consequenceHint = "获得临时【踝部不适】" }),
        }),
    Event("comp_wrist_shoulder", "wrist", 2, "肩膀开始负责握力",
        "你握不稳，于是肩膀越来越紧。\n\n没人知道肩膀为什么正在参与握东西。包括肩膀。", {
            Stop("comp_wrist_shoulder_stop"),
            Choice("comp_wrist_shoulder_reduce", "改用稳定器械", { trainingGrowthModifier = 0.5,
                consequenceHint = "训练收益 -50%" }),
            Choice("comp_wrist_shoulder_continue", "继续练", { highConsumption = true,
                compensationRisk = { partId = "shoulder", multiplier = 1.8, months = 2 },
                consequenceHint = "肩部异常概率大幅上升" }),
        }),
    Event("comp_wrist_elbow", "wrist", 2, "肘部收到转账",
        "为了不压手腕，你把角度改了一点。\n\n压力没有消失，只是转账给了肘。", {
            Stop("comp_wrist_elbow_stop"),
            Choice("comp_wrist_elbow_adjust", "重新调整动作", { trainingGrowthModifier = 0.5,
                consequenceHint = "训练收益 -50%" }),
            Choice("comp_wrist_elbow_continue", "继续练", { highConsumption = true,
                temporaryDiscomfort = { id = "elbow", label = "肘部不适", months = 1 },
                consequenceHint = "获得临时【肘部不适】" }),
        }),
    Event("comp_waist_knee", "waist", 3, "膝盖开始替腰还债",
        "你为了不弯腰，所有东西都开始蹲着拿。\n\n今天的计划里没有这么多深蹲。", {
            Stop("comp_waist_knee_stop"),
            Choice("comp_waist_knee_reduce", "减少俯身动作", { trainingGrowthModifier = 0.5,
                consequenceHint = "训练收益 -50%" }),
            Choice("comp_waist_knee_continue", "继续训练", { highConsumption = true,
                dynamicAnomaly = { target = "knee", level = 1, duration = 1 },
                consequenceHint = "膝部获得 Lv.1" }),
        }),
    Event("comp_waist_core", "waist", 3, "核心宣布停电",
        "这一组做到一半，核心突然失去了组织能力。\n\n杠铃还在。组织架构没了。", {
            Stop("comp_waist_core_stop"),
            Choice("comp_waist_core_machine", "换成有支撑的器械", { trainingGrowthModifier = 0.4,
                consequenceHint = "训练收益 -60%" }),
            Choice("comp_waist_core_force", "硬撑完成", { highConsumption = true,
                anomalyAdjustment = { target = "self", levelDelta = 1, resetMonths = 2 },
                consequenceHint = "腰部 +1级" }),
        }),
}

return InjuryCompensationEventData
