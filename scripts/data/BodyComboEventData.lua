local BodyComboEventData = {}

local function Effects(health, energy, stress)
    local effects = {}
    local values = { health = health, energy = energy, stress = stress }
    for key, value in pairs(values) do
        if value and value ~= 0 then
            table.insert(effects, { type = "STATE_DELTA", target = "liveState." .. key, delta = value })
        end
    end
    return effects
end

local function Choice(id, text, health, energy, stress, visits, options)
    options = options or {}
    return {
        id = id,
        text = text,
        effects = Effects(health, energy, stress),
        trainingDecision = { finalVisits = visits, absenceReason = options.absenceReason },
        tags = options.highConsumption and { "high_consumption" } or nil,
        trainingGrowthModifier = options.trainingGrowthModifier,
        bodyEventChanceBonus = options.bodyEventChanceBonus,
        bodyEventChanceBonusMonths = options.bodyEventChanceBonusMonths,
        gameOver = options.gameOver == true,
        gameOverReason = options.gameOverReason,
        cost = options.cost,
        resultText = options.resultText,
        createsSeriousInjury = options.createsSeriousInjury == true,
        seriousInjuryPartId = options.seriousInjuryPartId,
        seriousInjuryTreatment = options.seriousInjuryTreatment,
        allowsMedicalDebt = options.allowsMedicalDebt == true,
    }
end

local function Event(id, priority, title, body, choices)
    local hasContinueTrainingChoice = false
    for _, choice in ipairs(choices or {}) do
        local text = tostring(choice.text or "")
        local visits = choice.trainingDecision and choice.trainingDecision.finalVisits
        if text:find("健身房", 1, true)
            or text:find("继续训练", 1, true)
            or text:find("照常训练", 1, true)
            or text:find("继续维持原计划", 1, true)
            or (visits ~= nil and visits ~= 0) then
            hasContinueTrainingChoice = true
            break
        end
    end
    -- 只要玩家仍可选择继续去健身房，这就是当月待处理事件，而不是
    -- 锁住整套导航的强制事件。真正无训练退路的急诊才保持强制。
    local forced = not hasContinueTrainingChoice
        and id == "waist_level_four_emergency"
    return {
        id = id,
        kind = "BODY_COMBO_IMPORTANT_EVENT",
        category = "body_combo",
        source = "body",
        handlingPriority = forced and "forced" or "major",
        priority = priority,
        title = title,
        body = body,
        choices = choices,
        decisionSignalKeys = { "MONTH_EXECUTION", "BODY_ADVICE" },
    }
end

BodyComboEventData.Events = {
    Event("health_zero_warning", 110, "身体已经停止提供担保",
        "健康已经归零。身体不再讨论训练效果，只讨论本人是否还准备继续存在。", {
            Choice("health_zero_stop", "本月停止训练", 8, 12, -10, 0, {
                absenceReason = "health_zero_emergency",
                resultText = { "你停止了训练。", "身体暂时同意继续观察这个人生。" },
            }),
            Choice("health_zero_hospital", "立刻去医院", 35, 8, -8, 0, {
                absenceReason = "health_zero_hospital",
                cost = 100,
                resultText = { "你把训练计划留在了门外。", "医院先处理本人。活钱 -100。" },
            }),
            Choice("health_zero_keep_training", "还去健身房（再去你会死）", 0, 0, 0, "planned", {
                gameOver = true, gameOverReason = "health_zero_continue_training",
                resultText = { "你还是去了健身房。", "身体停止参与后续结算。" },
            }),
        }),
    Event("energy_zero_warning", 109, "身体已经没有剩余电量",
        "精力已经归零。身体仍然可以被拖到健身房，但那不再属于训练，只属于强制关机前的最后操作。", {
            Choice("energy_zero_rest", "停止训练并休息", 4, 15, -8, 0, {
                absenceReason = "energy_zero_rest",
                resultText = { "你取消了训练。", "身体勉强恢复到可以继续开机的程度。" },
            }),
            Choice("energy_zero_hospital", "去医院", 35, 18, -10, 0, {
                absenceReason = "energy_zero_hospital",
                cost = 100,
                resultText = { "你去了医院。", "本月训练计划被放进待处理事项。活钱 -100。" },
            }),
            Choice("energy_zero_keep_training", "照常训练（再练会关机）", 0, 0, 0, "planned", {
                gameOver = true, gameOverReason = "energy_zero",
                resultText = { "你照常开始训练。", "身体没有照常完成后续部分。" },
            }),
        }),
    Event("stress_overload_warning", 108, "压力已经开始接管身体",
        "压力达到上限以后，身体不再区分工作消息、训练计划和普通心跳。它们现在听起来都像同一种警报。", {
            Choice("stress_overload_rest", "请假休息", 4, 10, -18, 0, {
                absenceReason = "stress_overload_rest",
                resultText = { "你暂时退出了原计划。", "世界没有停止催促，身体先把音量调低了一点。" },
            }),
            Choice("stress_overload_hospital", "去医院", 35, 12, -20, 0, {
                absenceReason = "stress_overload_hospital",
                cost = 100,
                resultText = { "你去了医院。", "医生建议别把硬撑称为稳定发挥。活钱 -100。" },
            }),
            Choice("stress_overload_continue", "继续维持原计划（继续会死）", 0, 0, 0, "planned", {
                gameOver = true, gameOverReason = "stress_overload",
                resultText = { "你继续维持了原计划。", "身体决定不再维持本人。" },
            }),
        }),
    Event("serious_injury_warning", 107, "这个部位已经拒绝继续使用",
        "身体异常已经达到 Lv.4。疼痛不再负责提出建议，只负责通知这个部位已经退出合作。", {
            Choice("serious_injury_rehab", "停止训练并康复", 6, 10, -8, 0, {
                absenceReason = "serious_injury_rehab",
                resultText = { "你停止了训练。", "异常仍需处理，但本月至少没有继续加码。" },
            }),
            Choice("serious_injury_hospital", "立刻去医院", 35, 8, -10, 0, {
                absenceReason = "serious_injury_hospital",
                cost = 100,
                resultText = { "你去了医院。", "训练计划暂时失去了发言权。活钱 -100。" },
            }),
            Choice("serious_injury_continue", "带伤继续训练", -6, -8, 6, 0, {
                absenceReason = "serious_injury_created",
                createsSeriousInjury = true,
                resultText = {
                    "你还是试着继续了。动作没有完整做完。",
                    "普通异常升级成了严重伤病。下个月必须决定怎么处理。",
                },
            }),
        }),
    Event("body_shutdown", 100, "身体已经不准备配合了",
        "醒来以后，你花了一点时间确认今天是哪一天。训练计划还在，工作也还在。只有身体已经单方面退出了讨论。", {
            Choice("stop_training", "本月停止训练", 8, 18, -15, 0, {
                absenceReason = "exhaustion_choice",
                resultText = { "这个月，健身房的位置空了下来。" },
            }),
            Choice("visit_once", "只去一次", 4, 10, -8, 1, {
                trainingGrowthModifier = 0.25,
                resultText = { "训练没有完全中断，但这个月的重点已经不是进步。" },
            }),
            Choice("continue_normally", "照常进行", -2, -6, 5, "planned", {
                highConsumption = true, bodyEventChanceBonus = 15, bodyEventChanceBonusMonths = 2,
                resultText = { "计划没有改变。身体只好改变自己的表达方式。" },
            }),
        }),
    Event("continue_this_month", 90, "这个月还要不要继续",
        "第一周的安排被打断。睡眠一般，精力已经见底，但这个月还剩下几次能去训练的机会。", {
            Choice("keep_remaining_training", "尽量保住剩下的训练", -2, -5, 3, "planned", {
                highConsumption = true,
                resultText = { "本月计划被勉强保住。恢复没有参与这次胜利。" },
            }),
            Choice("reduce_by_half", "减少到一半", 0, 5, -4, "half", {
                trainingGrowthModifier = 0.5,
                resultText = { "这个月没有完整执行，但也没有彻底断掉。" },
            }),
            Choice("skip_this_month", "这个月不去了", 3, 10, -7, 0, {
                absenceReason = "fatigue_choice",
                resultText = { "健身包继续放在门口。这个月没有人碰它。" },
            }),
        }),
    Event("false_health", 80, "身体没坏，生活快把你榨干了",
        "你没有生病，训练记录也还算完整。但已经很久没有在醒来时觉得自己真正睡够了。", {
            Choice("minimum_effective_training", "只保留最低训练量", 2, 8, -6, "half", {
                trainingGrowthModifier = 0.5,
                resultText = { "你没有继续追赶计划，只保留了身体还能承担的部分。" },
            }),
            Choice("reduce_other_commitments", "先减少其他安排", 0, 5, -12, "planned", {
                resultText = { "训练计划没有减少。其他不紧急的事情先被移开了。" },
            }),
            Choice("train_against_stress", "用训练把压力压下去", 1, -8, -6, "planned_plus_one", {
                highConsumption = true, bodyEventChanceBonus = 10, bodyEventChanceBonusMonths = 2,
                resultText = { "压力安静了一会儿。它只是换了一个地方待着。" },
            }),
        }),
    Event("energy_without_health", 70, "你今天很有精神，身体没有",
        "今天并不困，心情也算平静。只是身体恢复得比你的主观感受慢了一点。暂时感觉不到，不代表它没有记账。", {
            Choice("lower_intensity", "主动降低训练强度", 6, -3, 1, "planned", {
                trainingGrowthModifier = 0.5,
                resultText = { "今天没有练到极限，身体因此获得了一点补课时间。" },
            }),
            Choice("follow_original_plan", "按原计划训练", -3, -4, 2, "planned", {
                bodyEventChanceBonus = 8, bodyEventChanceBonusMonths = 2,
                resultText = { "今天顺利完成。身体把账单留到了以后。" },
            }),
            Choice("add_more_training", "趁有精神，多练一点", -6, -8, 4, "planned_plus_one", {
                highConsumption = true, bodyEventChanceBonus = 15, bodyEventChanceBonusMonths = 2,
                resultText = { "精神确实很好。身体方面暂无相同意见。" },
            }),
        }),
    Event("high_pressure_alertness", 60, "你很清醒，可能清醒过头了",
        "最近做事很快，训练也有劲。只是停下来时，脑子仍然保持着一种没有必要的清醒。", {
            Choice("keep_plan_without_extra", "按计划训练，不再加量", 0, -2, -5, "planned", {
                resultText = { "训练照常完成，没有继续把清醒误认为无限精力。" },
            }),
            Choice("actively_slow_down", "主动降温", 2, 4, -10, "half", {
                trainingGrowthModifier = 0.5,
                resultText = { "这个月少完成了一些事情，但身体终于不用一直保持戒备。" },
            }),
            Choice("push_during_alertness", "趁状态好冲一次", -4, -8, 6, "planned_plus_one", {
                highConsumption = true, trainingGrowthModifier = 1.15,
                bodyEventChanceBonus = 10, bodyEventChanceBonusMonths = 2,
                resultText = { "你完成得很好。神经系统决定继续保持警戒。" },
            }),
        }),
    Event("golden_window", 50, "难得的好状态",
        "睡眠稳定，训练顺利，压力也没有追在身后。至少现在，你拥有一点可以主动决定方向的余量。", {
            Choice("attempt_breakthrough", "尝试突破", -3, -8, 5, "planned", {
                trainingGrowthModifier = 1.2,
                resultText = { "身体允许你暂时向前多走了一步。" },
            }),
            Choice("continue_steady_growth", "继续稳定积累", 0, 0, 0, "planned", {
                trainingGrowthModifier = 1.1,
                resultText = { "没有戏剧性的变化。身体只是继续站在你这边。" },
            }),
            Choice("try_new_training_route", "尝试新的训练方向", 0, -3, -2, "planned", {
                resultText = { "健身房第一次不只是一项必须完成的安排。" },
            }),
        }),
}

BodyComboEventData.WaistLevelFourEmergency = Event(
    "waist_level_four_emergency", 111, "腰部已经不是休息一下的问题",
    "腰部异常达到 Lv.4。医生判断继续拖延可能造成不可逆的神经损伤；现在必须接受手术，或承担失去行走能力的结果。", {
        Choice("waist_level_four_surgery", "立即接受腰部手术", -8, 6, -12, 0, {
            absenceReason = "waist_emergency_surgery", cost = 2000,
            allowsMedicalDebt = true, createsSeriousInjury = true,
            seriousInjuryPartId = "waist", seriousInjuryTreatment = "surgery",
            resultText = { "手术完成了。腰部进入较长的术后恢复。", "余额不足的部分会自动转为医疗债务。" },
        }),
        Choice("waist_level_four_refuse_surgery", "拒绝手术", 0, 0, 0, 0, {
            gameOver = true, gameOverReason = "waist_paralysis",
            resultText = { "你拒绝了手术。神经损伤继续恶化。", "你失去了行走能力，本次人生无法继续按现有规则运行。" },
        }),
    }
)
BodyComboEventData.WaistLevelFourEmergency.forcedEventImage =
    "image/ui/major-events/emergency-surgery.png"

return BodyComboEventData
