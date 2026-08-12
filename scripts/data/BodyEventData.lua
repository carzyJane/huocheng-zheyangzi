local BodyEventData = {}

local function Effects(health, energy, stress, anomaly)
    local effects = {}
    if health and health ~= 0 then
        table.insert(effects, { type = "STATE_DELTA", target = "liveState.health", delta = health })
    end
    if energy and energy ~= 0 then
        table.insert(effects, { type = "STATE_DELTA", target = "liveState.energy", delta = energy })
    end
    if stress and stress ~= 0 then
        table.insert(effects, { type = "STATE_DELTA", target = "liveState.stress", delta = stress })
    end
    if anomaly then
        table.insert(effects, {
            type = "ABNORMAL_PART",
            partId = anomaly.partId,
            label = anomaly.label,
            level = anomaly.level,
            duration = anomaly.duration,
        })
    end
    return effects
end

local function Choice(id, text, health, energy, stress, anomaly, options)
    options = options or {}
    return {
        id = id,
        text = text,
        effects = Effects(health, energy, stress, anomaly),
        tags = options.highConsumption and { "high_consumption" } or nil,
        highConsumption = options.highConsumption == true,
        resultText = options.resultText or {
            anomaly and "身体留下了一点不舒服。" or "你在身体把话说完以前调整了安排。",
        },
        trainingGrowthModifier = options.trainingGrowthModifier,
        trainingSessionMultiplier = options.trainingSessionMultiplier,
        trainingSessionDelta = options.trainingSessionDelta,
        anomalyAdjustment = options.anomalyAdjustment,
        dynamicAnomaly = options.dynamicAnomaly,
        trainingBlocked = options.trainingBlocked,
        absenceReason = options.absenceReason,
    }
end

local function Event(id, partId, title, body, choices, options)
    options = options or {}
    return {
        id = id,
        kind = "BODY_RANDOM",
        category = "body",
        source = "body",
        handlingPriority = options.bodyEventType == "FORCED_BLOCK" and "forced" or "normal",
        bodyEventType = options.bodyEventType or "NEW_ANOMALY",
        partId = partId,
        title = title,
        body = body,
        choices = choices,
        cooldownMonths = 3,
        partCooldownMonths = 2,
        baseWeight = options.baseWeight or 10,
        boost = options.boost,
        contexts = options.contexts,
    }
end

local P = {
    shoulder1 = { partId = "shoulder", label = "肩部", level = 1, duration = 1 },
    shoulder2 = { partId = "shoulder", label = "肩部", level = 2, duration = 2 },
    knee1 = { partId = "knee", label = "膝部", level = 1, duration = 1 },
    knee1Long = { partId = "knee", label = "膝部", level = 1, duration = 2 },
    knee2 = { partId = "knee", label = "膝部", level = 2, duration = 2 },
    wrist1 = { partId = "wrist", label = "手腕", level = 1, duration = 1 },
    wrist2 = { partId = "wrist", label = "手腕", level = 2, duration = 2 },
    waist1 = { partId = "waist", label = "腰部", level = 1, duration = 1 },
    waist1Long = { partId = "waist", label = "腰部", level = 1, duration = 2 },
    waist2 = { partId = "waist", label = "腰部", level = 2, duration = 2 },
}

BodyEventData.Events = {
    Event("shoulder_repetition_warning", "shoulder", "肩膀开始重复同一句话",
        "最近几次上肢训练，肩膀都会在同一个角度发出一点存在感。它目前还很礼貌，只是每次都来。", {
            Choice("shoulder_skip_overhead", "今天不做过顶动作", 1, 2, 1, nil, {
                trainingGrowthModifier = 0.75,
                resultText = { "你第一次在身体把话说完以前停了下来。" },
            }),
            Choice("shoulder_machine_light", "换成器械，减轻重量", -1, -1, 0, P.shoulder1),
            Choice("shoulder_train_normally", "热身已经做了，照常训练", -3, -4, -1, P.shoulder2, {
                highConsumption = true,
            }),
        }),
    Event("shoulder_sleep_stiffness", "shoulder", "睡了一晚，肩膀没有睡回来",
        "醒来时，肩膀有些僵。活动几下以后能动，但身体显然没有在昨晚完成它负责的那部分工作。", {
            Choice("shoulder_delay_training", "延后上肢训练", 0, 3, 1, nil, {
                trainingGrowthModifier = 0.75, trainingSessionDelta = -1,
            }),
            Choice("shoulder_low_intensity", "只做低强度活动", 0, -1, 0, P.shoulder1),
            Choice("shoulder_train_it_open", "练开了自然会松", -2, -3, 0, P.shoulder2, { highConsumption = true }),
        }, { boost = { energyBelow = 40, stressAtLeast = 65 } }),
    Event("shoulder_single_bag_load", "shoulder", "单肩包今天格外有分量",
        "包里的东西没有比平时多。但走了一段路以后，肩膀开始怀疑是不是所有重量都被安排到了同一边。", {
            Choice("shoulder_split_bag", "把东西分开拿", 0, -1, 1),
            Choice("shoulder_switch_side", "换边继续背", -1, -2, 0, { partId = "shoulder", label = "肩部", level = 1, duration = 2 }),
            Choice("shoulder_carry_then_train", "先背到目的地，晚上照常练肩", -3, -4, 0, P.shoulder2, { highConsumption = true }),
        }, { contexts = { "student", "office_worker", "platform_worker", "freelancer" } }),
    Event("shoulder_overhead_reach", "shoulder", "高处的东西只差一点",
        "东西放得不算特别高。你踮起脚，伸直手臂，觉得只要再够一下就能拿到。", {
            Choice("shoulder_get_help", "找个凳子，或者叫人帮忙", 0, 0, 1),
            Choice("shoulder_reach_slowly", "调整姿势，慢慢取下来", -1, -1, 0, P.shoulder1),
            Choice("shoulder_pull_suddenly", "猛地把它拽下来", -4, -3, 0, P.shoulder2, { highConsumption = true }),
        }),
    Event("shoulder_door_hold", "shoulder", "门决定练你的肩",
        "你替后面的人扶门。后面的人还在走廊尽头，但已经用眼神接受了这项服务。", {
            Choice("shoulder_door_release", "松手，让门恢复自由", 0, 0, 1),
            Choice("shoulder_door_switch", "换只手继续礼貌", -1, -1, 0, P.shoulder1),
            Choice("shoulder_door_endure", "都扶了，等他走完", -3, -3, 0, P.shoulder2, { highConsumption = true }),
        }),
    Event("shoulder_group_photo", "shoulder", "合照没有结束键",
        "你举着手机拍合照。第一张有人闭眼，第二张有人不像自己，第三张开始针对你的肩。", {
            Choice("shoulder_photo_tripod", "把手机交给桌子", 0, 0, 1),
            Choice("shoulder_photo_lower", "放低手臂再拍一张", -1, -1, 0, P.shoulder1),
            Choice("shoulder_photo_perfect", "拍到所有人满意", -3, -4, 0, P.shoulder2, { highConsumption = true }),
        }),

    Event("knee_squat_depth_warning", "knee", "膝盖对今天的深度有意见",
        "热身时，膝盖在动作最低点出现了一阵短暂的不适。站起来以后没什么感觉，所以问题主要取决于你打算怎么解释它。", {
            Choice("knee_train_upper", "今天改练上肢", 0, 2, 1, nil, { trainingGrowthModifier = 0.75 }),
            Choice("knee_reduce_depth", "降低重量和动作幅度", -1, -2, 0, P.knee1Long),
            Choice("knee_follow_plan", "计划已经写好了", -3, -4, -1, P.knee2, { highConsumption = true }),
        }),
    Event("knee_stairs_warning", "knee", "下楼比上楼更诚实",
        "上楼时没有问题。下楼时，膝盖却突然提醒你，它也参与了今天。", {
            Choice("knee_cancel_leg_day", "减少走动，取消腿部训练", 0, 2, 1, nil, {
                trainingGrowthModifier = 0.75, trainingSessionDelta = -1,
            }),
            Choice("knee_low_impact", "改做低冲击训练", -1, -1, 0, P.knee1),
            Choice("knee_move_it_open", "活动开就没事了", -3, -4, 0, P.knee2, { highConsumption = true }),
        }, { boost = { energyBelow = 40, healthBelow = 60 } }),
    Event("knee_unstable_landing", "knee", "落地时晃了一下",
        "落地时，膝盖向旁边晃了一下。没有摔倒，也没有立刻疼起来。事情看上去小到足以被忽略。", {
            Choice("knee_stop_activity", "停止今天的活动", 1, 1, 1),
            Choice("knee_walk_slowly", "改成慢走", -1, -2, 0, P.knee1),
            Choice("knee_continue_landing", "只是没站稳，继续", -4, -4, 0, P.knee2, { highConsumption = true }),
        }),
    Event("knee_long_standing_leg_day", "knee", "站了一天以后还有腿部训练",
        "今天大部分时间都站着。晚上换好训练服时，膝盖已经表现得像完成过一轮训练。", {
            Choice("knee_clock_out", "让腿提前下班", 0, 3, 1, nil, {
                trainingGrowthModifier = 0.75, trainingSessionDelta = -1,
            }),
            Choice("knee_fixed_machine", "只做固定器械", -1, -2, 0, P.knee1),
            Choice("knee_work_cannot_win", "重训练不能因为上班让路", -3, -5, 0, P.knee2, { highConsumption = true }),
        }, { contexts = { "public_institution", "platform_worker", "family_caregiver" } }),
    Event("knee_low_stool", "knee", "凳子比尊严更低",
        "有人递来一张很矮的塑料凳。坐下像深蹲，站起像补考。", {
            Choice("knee_stool_decline", "礼貌地继续站着", 0, -1, 1),
            Choice("knee_stool_support", "扶着桌子慢慢坐", -1, -1, 0, P.knee1),
            Choice("knee_stool_reps", "反复起身证明年轻", -3, -4, 0, P.knee2, { highConsumption = true }),
        }),
    Event("knee_escalator", "knee", "扶梯今天只负责楼梯",
        "商场扶梯停了。牌子写着“暂停使用”，所有人理解成“请自行驱动”。", {
            Choice("knee_escalator_lift", "去找还活着的电梯", 0, 0, 1),
            Choice("knee_escalator_slow", "扶着栏杆慢慢走", -1, -2, 0, P.knee1),
            Choice("knee_escalator_race", "两级两级往上跨", -4, -4, 0, P.knee2, { highConsumption = true }),
        }),

    Event("wrist_double_shift", "wrist", "白天点鼠标，晚上握器械",
        "工作结束时，手腕已经有些发酸。晚上握住器械，你发现它并不区分哪一份工作才算加班。", {
            Choice("wrist_reduce_load", "今天减少手腕负担", 0, 2, 1, nil, { trainingGrowthModifier = 0.75 }),
            Choice("wrist_neutral_grip", "改用中立握法", -1, -1, 0, P.wrist1),
            Choice("wrist_training_wont_yield", "工作已经让步，训练不能再让", -2, -4, 0, P.wrist2, { highConsumption = true }),
        }, { contexts = { "student", "office_worker", "freelancer" } }),
    Event("wrist_pressing_angle", "wrist", "杠铃没有错，角度有一点错",
        "推起重量时，手腕向后折了一点。重量仍然顺利完成，只是手腕没有参与庆祝。", {
            Choice("wrist_stable_machine", "换成更稳定的器械", 0, -1, 0),
            Choice("wrist_wrap_and_reduce", "戴护腕并降低重量", -1, 0, 0, P.wrist1),
            Choice("wrist_next_set_attention", "下一组注意就行", -3, -4, 0, P.wrist2, { highConsumption = true }),
        }),
    Event("wrist_grocery_bags", "wrist", "一趟应该可以",
        "东西很多，但距离不远。你把所有袋子集中到一只手上，另一只手负责证明自己仍然是自由的。", {
            Choice("wrist_two_trips", "分两趟拿", 0, -2, 0),
            Choice("wrist_redistribute", "重新分配两只手的重量", -1, -1, 0, P.wrist1),
            Choice("wrist_one_trip_train", "一趟拿完，晚上继续训练", -3, -4, 0, P.wrist2, { highConsumption = true }),
        }),
    Event("wrist_fall_support", "wrist", "差点摔倒时撑了一下",
        "脚下滑了一下。你没有摔倒，只是下意识用手撑住旁边的东西。手腕随后安静了一会儿，安静得不太自然。", {
            Choice("wrist_stop_and_treat", "停止活动，简单处理", 0, 1, 1),
            Choice("wrist_observe", "先观察，避免继续用力", -1, 0, 0, P.wrist1),
            Choice("wrist_can_move", "还能动，说明问题不大", -3, -3, 0, P.wrist2, { highConsumption = true }),
        }),
    Event("wrist_jar", "wrist", "瓶盖拒绝和平谈判",
        "瓶盖拧不开。它没有肌肉，但态度非常坚定。", {
            Choice("wrist_jar_tool", "借工具，不和瓶盖比力量", 0, 0, 1),
            Choice("wrist_jar_towel", "垫毛巾再试一次", -1, -1, 0, P.wrist1),
            Choice("wrist_jar_duel", "今天必须有一个东西认输", -3, -3, 0, P.wrist2, { highConsumption = true }),
        }),
    Event("wrist_phone_catch", "wrist", "手机进行自由落体",
        "手机从手里滑下去。你用一个不在人体说明书里的角度接住了它。", {
            Choice("wrist_phone_rest", "确认屏幕活着，然后休息", 0, 0, 1),
            Choice("wrist_phone_other_hand", "换只手继续使用", -1, -1, 0, P.wrist1),
            Choice("wrist_phone_training", "手机没坏，照常练", -3, -4, 0, P.wrist2, { highConsumption = true }),
        }),

    Event("waist_after_long_sitting", "waist", "从椅子上起来时，腰没有一起起来",
        "坐了一下午以后，你站起来活动了一下。腰没有疼，只是有一瞬间像还留在椅子上。", {
            Choice("waist_walk_and_cancel", "散步，取消今天的俯身训练", 0, 2, 1, nil, { trainingGrowthModifier = 0.75 }),
            Choice("waist_avoid_angle", "减轻重量，避开不舒服的角度", -1, -1, 0, P.waist1),
            Choice("waist_warmup_fix", "热身以后应该会好", -4, -4, 0, P.waist2, { highConsumption = true }),
        }, { boost = { stressAtLeast = 60, energyBelow = 40 }, contexts = { "student", "office_worker", "freelancer" } }),
    Event("waist_carrying_boxes", "waist", "东西不重，只是数量很多",
        "东西不算重，距离也不远。真正危险的是你站在旁边算了一下，觉得一趟应该可以。", {
            Choice("waist_multiple_trips", "分几次搬", 0, -2, 0),
            Choice("waist_stop_halfway", "搬到一半停下来", -1, -1, 0, P.waist1),
            Choice("waist_one_trip", "一趟结束", -3, -3, 0, P.waist2, { highConsumption = true }),
        }),
    Event("waist_bracing_lost", "waist", "这一组的核心先下班了",
        "动作进行到一半时，你感觉躯干松了一下。重量最终还是完成了，只是身体采用的方案没有写在训练计划里。", {
            Choice("waist_end_set", "立刻结束这组", 1, 0, 1, nil, { trainingGrowthModifier = 0.75 }),
            Choice("waist_supported_machine", "改成有支撑的器械", -1, -2, 0, P.waist1Long),
            Choice("waist_finish_lighter", "剩下几组做轻一点", -4, -4, 0, P.waist2, { highConsumption = true }),
        }),
    Event("waist_bend_and_twist", "waist", "弯腰和转身同时发生了",
        "东西掉在身后。你没有重新站好再去拿，而是弯着腰直接转了过去。身体对此发表了一次短促意见。", {
            Choice("waist_reset_posture", "放下东西，重新调整姿势", 0, 0, 1),
            Choice("waist_reduce_bending", "接下来减少弯腰活动", -1, 0, 0, P.waist1),
            Choice("waist_only_twisted", "只是刚才扭了一下", -3, -3, 0, P.waist2, { highConsumption = true }),
        }),
    Event("waist_sofa_gap", "waist", "遥控器进入沙发深处",
        "遥控器掉进沙发缝。你伸手去捞，沙发开始对你的脊柱进行资格审查。", {
            Choice("waist_sofa_move", "起身，把沙发挪开", 0, -1, 1),
            Choice("waist_sofa_kneel", "跪下来换个角度", -1, -1, 0, P.waist1),
            Choice("waist_sofa_reach", "手指已经碰到了，再够一点", -4, -3, 0, P.waist2, { highConsumption = true }),
        }),
    Event("waist_water_case", "waist", "一箱水看起来没有立场",
        "一箱水挡在门口。它看起来只是纸箱，拿起来以后立刻恢复成十二瓶水。", {
            Choice("waist_water_split", "拆开分几次拿", 0, -1, 1),
            Choice("waist_water_close", "抱近身体慢慢搬", -1, -2, 0, P.waist1),
            Choice("waist_water_one_go", "一趟搬完，省一次弯腰", -4, -4, 0, P.waist2, { highConsumption = true }),
        }),
}

BodyEventData.FollowupEvents = {
    Event("existing_anomaly_warning", nil, "它还没有消失", "那处不舒服最近又出现了。它没有严重到阻止你行动，但也没有真的离开。", {
        Choice("anomaly_accept_rehab", "接受康复处理", 5, 0, 0, nil, {
            anomalyAdjustment = { target = "highest", monthsDelta = -1 },
        }),
        Choice("anomaly_reduce_training", "减少相关训练", 0, 2, -2, nil, { trainingGrowthModifier = 0.75 }),
        Choice("anomaly_continue_normally", "照常进行", -3, -4, 0, nil, {
            anomalyAdjustment = { target = "highest", levelDelta = 1, resetMonths = 2 },
        }),
    }, { bodyEventType = "FOLLOWUP", baseWeight = 14 }),
    Event("anomaly_compensation_warning", nil, "你开始绕开不舒服的地方",
        "你已经很自然地学会避开那个不舒服的地方。问题是，身体把原本属于它的工作悄悄分给了其他部位。", {
            Choice("compensation_lower_load", "整体降低训练负担", 0, 3, 1, nil, { trainingGrowthModifier = 0.7 }),
            Choice("compensation_adjust", "调整动作继续训练", -1, 0, 0, nil, {
                dynamicAnomaly = { target = "other", level = 1, duration = 1 },
            }),
            Choice("compensation_ignore", "只要原来的地方不疼就行", -3, -4, 0, nil, {
                dynamicAnomaly = { target = "other", level = 2, duration = 2 }, highConsumption = true,
            }),
        }, { bodyEventType = "FOLLOWUP", baseWeight = 12 }),
    Event("anomaly_false_recovery", nil, "好像已经没事了",
        "最近几天，那处不舒服几乎没有再出现。身体看上去已经恢复，至少在你还没有重新用力以前。", {
            Choice("false_recovery_conservative", "再保守一个月", 0, 2, 0, nil, {
                anomalyAdjustment = { target = "level_one", monthsDelta = -1 },
            }),
            Choice("false_recovery_half", "恢复一半训练量", -1, 0, 0, nil, { trainingSessionMultiplier = 0.5 }),
            Choice("false_recovery_full", "既然不疼，就恢复全部训练", -2, -3, 0, nil, {
                anomalyAdjustment = { target = "level_one", levelDelta = 1, resetMonths = 2 },
            }),
        }, { bodyEventType = "FOLLOWUP", baseWeight = 10 }),
}

BodyEventData.WaistBlockEvent = Event("waist_level_3_training_block", "waist", "腰不允许你继续",
    "身体不适已经影响到本月训练。这个月不再提供继续硬撑的选项。", {
        Choice("waist_block_accept", "接受本月停训", 0, 0, 0, nil, {
            trainingSessionMultiplier = 0, trainingBlocked = true, absenceReason = "waist_injury_lv3",
            resultText = { "本月训练已经停止。", "身体先接管了日程。" },
        }),
    }, { bodyEventType = "FORCED_BLOCK", baseWeight = 100 })

BodyEventData.PartLabels = {
    shoulder = "肩部",
    knee = "膝部",
    wrist = "手腕",
    waist = "腰部",
}

return BodyEventData
