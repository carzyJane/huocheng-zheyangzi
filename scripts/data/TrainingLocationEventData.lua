local TrainingLocationEventData = {}

local function State(target, delta)
    return { type = "STATE_DELTA", target = target, delta = delta }
end

local function Choice(id, text, direction, result, effects, options)
    options = options or {}
    return {
        id = id,
        text = text,
        direction = direction,
        result = result,
        effects = effects or {},
        conditionTags = options.conditionTags or {},
        conditionNature = options.conditionNature or "helpful",
        shortenAnomalyRecovery = options.shortenAnomalyRecovery == true,
    }
end

TrainingLocationEventData.NormalEvents = {
    climbing_gym = {
        id = "climbing_gym_normal",
        title = "墙不会鼓励你",
        body = "墙面没有评价，也没有安慰。支点只负责留在那里，等你决定怎么上去。",
        expectedVisits = "1～3 次",
        trainingPlan = "攀岩路线适应",
        npcBonus = { npcId = "bi_yi", choiceIds = {
            climbing_repeat_route = true, climbing_new_route = true,
        }, relation = 2 },
        choices = {
            Choice("climbing_repeat_route", "重复简单路线",
                "健康上升 / 压力下降 / 力量上升",
                { "你沿着熟悉的支点重新上墙。", "墙没有鼓励你，但也没有临时修改验收标准。" }, {
                    State("liveState.health", 3), State("liveState.energy", -4),
                    State("liveState.stress", -4), State("playerStats.strength", 1),
                }, { conditionTags = { "UPPER_BACK", "CORE_STABILITY" } }),
            Choice("climbing_new_route", "挑战一条新线",
                "健康上升 / 耐力上升 / 精力下降",
                { "你换了一条不熟悉的路线。", "掉下来几次以后，身体终于理解了新的顺序。" }, {
                    State("liveState.health", 4), State("liveState.energy", -7),
                    State("liveState.stress", -3), State("playerStats.endurance", 1),
                }, { conditionTags = { "CORE_STABILITY", "HIGH_IMPACT" } }),
            Choice("climbing_watch_fall", "坐着看别人掉下来",
                "精力恢复 / 压力下降",
                { "你坐在保护垫旁边。", "每个人都会掉下来，区别只是掉下来的路线不同。" }, {
                    State("liveState.energy", 2), State("liveState.stress", -6),
                }, { conditionTags = { "LOW_INTENSITY_RECOVERY" } }),
        },
    },
    tennis_court = {
        id = "tennis_court_monthly_training",
        title = "风把球送回来",
        body = "球场有风，没有镜子。球每次越过球网，都要求你重新站好一次。",
        expectedVisits = "1～3 次",
        trainingPlan = "球场适应训练",
        npcBonus = { npcId = "lu_si", choiceIds = { tennis_rally = true }, relation = 2 },
        choices = {
            Choice("tennis_rally", "认真对拉几局",
                "健康上升 / 耐力上升 / 精力下降",
                { "你追着球跑了几个来回。", "没人验收动作，接到这一球就算这一球。" }, {
                    State("liveState.health", 4), State("liveState.energy", -5),
                    State("liveState.stress", -4), State("playerStats.endurance", 1),
                }, { conditionTags = { "CARDIO", "ROTATION", "FOOTWORK", "OUTDOOR_TIME" } }),
            Choice("tennis_serve_practice", "练发球直到动作稍微像样",
                "力量上升 / 健康上升 / 精力下降",
                { "前几球飞向了不同的人生方向。", "后来终于有一球落进了该落的地方。" }, {
                    State("liveState.health", 3), State("liveState.energy", -6),
                    State("playerStats.strength", 1),
                }, { conditionTags = { "SHOULDER_CONTROL", "ROTATION", "CORE_STABILITY", "OUTDOOR_TIME" } }),
            Choice("tennis_watch_from_side", "坐在场边看别人来回跑",
                "压力下降 / 精力小幅恢复",
                { "你没有下场。风和球替你完成了来回奔波。", "身体暂时接受了这种低成本参与。" }, {
                    State("liveState.energy", 2), State("liveState.stress", -6),
                }, { conditionTags = { "LOW_INTENSITY_RECOVERY", "OUTDOOR_TIME" } }),
        },
    },
    cycling_route = {
        id = "cycling_route_normal",
        title = "路暂时没有尽头",
        body = "路向前延伸，暂时没有要求你证明抵达哪里才算有效。",
        expectedVisits = "1～3 次",
        trainingPlan = "稳定骑行与路线适应",
        npcBonus = { npcId = "bi_yi", choiceIds = {
            cycling_steady_cadence = true, cycling_chase_rider = true,
        }, relation = 2 },
        choices = {
            Choice("cycling_steady_cadence", "保持稳定踏频",
                "健康上升 / 耐力上升 / 压力下降",
                { "你保持稳定速度向前。", "码表记录了数据，风没有要求你解释。" }, {
                    State("liveState.health", 4), State("liveState.energy", -6),
                    State("liveState.stress", -5), State("playerStats.endurance", 1),
                }, { conditionTags = { "CARDIO", "OUTDOOR_ACTIVITY" } }),
            Choice("cycling_chase_rider", "追上前面的陌生人",
                "耐力上升 / 精力明显下降",
                { "你追了很久，最后发现对方根本不知道自己正在参加比赛。" }, {
                    State("liveState.health", 3), State("liveState.energy", -8),
                    State("liveState.stress", -2), State("playerStats.endurance", 1),
                }, { conditionTags = { "CARDIO", "OUTDOOR_ACTIVITY", "HIGH_IMPACT" } }),
            Choice("cycling_roadside_food", "在路边开始补给",
                "精力恢复 / 压力下降",
                { "你停下来吃东西。", "路线还在，补给没有被判定为偏离计划。" }, {
                    State("liveState.energy", 3), State("liveState.stress", -6),
                }, { conditionTags = { "OUTDOOR_ACTIVITY", "LOW_INTENSITY_RECOVERY" } }),
        },
    },
    swimming_pool = {
        id = "swimming_pool_normal",
        title = "泳道缓慢向前",
        body = "水把重量暂时接过去。你仍然需要向前，但不必每一步都和地面谈判。",
        expectedVisits = "1～3 次",
        trainingPlan = "低冲击耐力与恢复",
        choices = {
            Choice("swim_slow", "连续慢游", "健康上升 / 耐力上升 / 压力下降",
                { "你沿着泳道缓慢向前。", "水没有催促，身体也没有追加抗议。" }, {
                    State("liveState.health", 4), State("liveState.energy", -5),
                    State("liveState.stress", -5), State("playerStats.endurance", 1),
                }, { conditionTags = { "LOW_IMPACT_CARDIO", "CARDIO" } }),
            Choice("swim_recovery", "水中恢复训练", "健康明显上升 / 压力下降",
                { "动作幅度不大，但每一下都比硬撑更接近恢复。" }, {
                    State("liveState.health", 5), State("liveState.energy", -3),
                    State("liveState.stress", -3),
                }, { conditionTags = { "LOW_IMPACT_CARDIO", "LOW_INTENSITY_RECOVERY" } }),
            Choice("swim_float", "在浅水区漂着", "精力恢复 / 压力明显下降",
                { "你暂时不向任何方向前进。", "水允许这件事仍然算一次到场。" }, {
                    State("liveState.energy", 2), State("liveState.stress", -7),
                }, { conditionTags = { "LOW_INTENSITY_RECOVERY" } }),
        },
    },
    crossfit_box = {
        id = "crossfit_box_normal",
        title = "白板今天也没有解释",
        body = "白板列出动作、次数和时间。它没有说明为什么所有人都同意这样受苦。",
        expectedVisits = "1～3 次",
        trainingPlan = "功能性混合训练",
        choices = {
            Choice("crossfit_wod", "按标准完成 WOD", "健康上升 / 耐力上升 / 精力明显下降",
                { "你按白板完成了整套内容。", "计时器停止后，呼吸还没有。" }, {
                    State("liveState.health", 3), State("liveState.energy", -8),
                    State("liveState.stress", -4), State("playerStats.endurance", 1),
                }, { conditionTags = { "HIGH_IMPACT", "CARDIO", "CORE_STABILITY" } }),
            Choice("crossfit_technique", "只练动作，不计时间", "健康上升 / 力量上升",
                { "你拒绝和计时器建立劳动关系，只把动作做明白。" }, {
                    State("liveState.health", 4), State("liveState.energy", -6),
                    State("liveState.stress", -2), State("playerStats.strength", 1),
                }, { conditionTags = { "CORE_STABILITY", "UPPER_BACK" } }),
            Choice("crossfit_count_wrong", "站在旁边负责数错", "精力小幅恢复 / 压力下降",
                { "你替别人计数。", "数字不一定准确，鼓励至少按时到场。" }, {
                    State("liveState.energy", 1), State("liveState.stress", -5),
                }, { conditionTags = { "LOW_INTENSITY_RECOVERY" } }),
        },
    },
    hyrox_point = {
        id = "hyrox_point_normal",
        title = "跑完以后还有东西",
        body = "你跑完一段，前面还有雪橇、负重和另一段跑步。项目对此没有歉意。",
        expectedVisits = "1～3 次",
        trainingPlan = "跑步与负重循环",
        npcBonus = { npcId = "jing_tai", choiceIds = { hyrox_real_rest = true }, relation = 2 },
        choices = {
            Choice("hyrox_cycle", "跑步与雪橇循环", "健康上升 / 耐力上升 / 精力明显下降",
                { "你在跑步和雪橇之间反复切换。", "身体成功同时理解了两种疲劳。" }, {
                    State("liveState.health", 3), State("liveState.energy", -8),
                    State("liveState.stress", -3), State("playerStats.endurance", 1),
                }, { conditionTags = { "CARDIO", "LEG_OVERLOAD", "HIGH_IMPACT" } }),
            Choice("hyrox_weighted", "集中练负重项目", "健康上升 / 力量上升",
                { "你把跑步暂时交给别人，集中处理所有看起来不该被推动的东西。" }, {
                    State("liveState.health", 3), State("liveState.energy", -7),
                    State("liveState.stress", -2), State("playerStats.strength", 1),
                }, { conditionTags = { "CORE_STABILITY", "LEG_OVERLOAD" } }),
            Choice("hyrox_real_rest", "累了就真的休息", "精力明显恢复 / 压力下降",
                { "你停下来休息。", "项目没有删除你，静态认为这套逻辑可以继续使用。" }, {
                    State("liveState.energy", 4), State("liveState.stress", -6),
                }, { conditionTags = { "LOW_INTENSITY_RECOVERY" } }),
        },
    },
    rehab_room = {
        id = "rehab_room_normal",
        title = "动作小得不像训练",
        body = "这里的动作很小，没有人鼓掌。身体却比面对大重量时更认真。",
        expectedVisits = "1～3 次",
        trainingPlan = "异常恢复与活动度训练",
        choices = {
            Choice("rehab_complete", "完成康复动作", "健康明显上升 / 异常恢复加快",
                { "动作幅度不大，但身体终于收到一份可以执行的恢复计划。" }, {
                    State("liveState.health", 6), State("liveState.energy", -3),
                    State("liveState.stress", -2),
                }, { conditionTags = { "LOW_INTENSITY_RECOVERY", "HIP_MOBILITY" }, shortenAnomalyRecovery = true }),
            Choice("rehab_mobility", "进行活动度训练", "健康上升 / 压力下降 / 异常恢复加快",
                { "你认真处理了那些平时只在疼痛时才被想起的活动范围。" }, {
                    State("liveState.health", 4), State("liveState.energy", -2),
                    State("liveState.stress", -4),
                }, { conditionTags = { "NECK_MOBILITY", "HIP_MOBILITY" }, shortenAnomalyRecovery = true }),
            Choice("rehab_learn_only", "认真学习，回家不做", "健康小幅上升 / 压力下降",
                { "你掌握了完整知识。", "知识目前独立生活，没有进入日常执行。" }, {
                    State("liveState.health", 1), State("liveState.energy", 1),
                    State("liveState.stress", -4),
                }, { conditionTags = { "LOW_INTENSITY_RECOVERY" } }),
        },
    },
    hiking_route = {
        id = "hiking_route_normal",
        title = "山没有月度计划",
        body = "山路没有 KPI，也没有提醒你本月还差多少米才算完成生活。",
        expectedVisits = "1～3 次",
        trainingPlan = "户外步行与爬坡",
        choices = {
            Choice("hiking_normal", "按照正常速度走", "健康上升 / 耐力上升 / 压力明显下降",
                { "你按自己的速度向前。", "山没有表扬，也没有催促。" }, {
                    State("liveState.health", 4), State("liveState.energy", -6),
                    State("liveState.stress", -6), State("playerStats.endurance", 1),
                }, { conditionTags = { "OUTDOOR_ACTIVITY", "WALKING" } }),
            Choice("hiking_fast", "试图快速登顶", "耐力上升 / 精力明显下降",
                { "你试图把山路变成一项可以提前交付的任务。", "山对此没有配合。" }, {
                    State("liveState.health", 3), State("liveState.energy", -8),
                    State("liveState.stress", -3), State("playerStats.endurance", 1),
                }, { conditionTags = { "OUTDOOR_ACTIVITY", "WALKING", "HIGH_IMPACT" } }),
            Choice("hiking_food", "走到一半开始吃东西", "精力恢复 / 压力明显下降",
                { "你坐下来补给。", "没有登顶，但食物成功抵达。" }, {
                    State("liveState.energy", 3), State("liveState.stress", -7),
                }, { conditionTags = { "OUTDOOR_ACTIVITY", "LOW_INTENSITY_RECOVERY" } }),
        },
    },
}

for locationId, event in pairs(TrainingLocationEventData.NormalEvents) do
    event.trigger = "LOCATION_VISIT"
    event.locationId = locationId
    event.locationIds = { locationId }
    event.eventType = "NORMAL"
end

local function UnlockEvent(id, locationId, title, body, choices, priority)
    return {
        id = id,
        title = "《" .. title .. "》",
        body = body,
        category = "location",
        source = "life",
        eventCategory = "LOCATION_UNLOCK_EVENT",
        eventBadge = "◇ 场地事件",
        handlingPriority = "major",
        type = "STORY",
        npcIds = {},
        locationIds = {},
        priority = priority or 88,
        occupiesMajorSlot = true,
        canDefer = true,
        expireMonth = 2400,
        trainingLocationUnlockId = locationId,
        choices = choices,
    }
end

local function UnlockChoice(id, text, resultText, effects)
    return { id = id, text = text, resultText = resultText, effects = effects or {} }
end

TrainingLocationEventData.UnlockEvents = {
    swimming_pool = UnlockEvent(
        "unlock_swimming_pool", "swimming_pool", "水暂时不要求你站稳",
        "医生建议你暂时不要和地面硬碰硬。水会接住一部分重量，也不会追问你为什么还没完全恢复。", {
            UnlockChoice("unlock_swimming_address", "记下游泳馆地址",
                { "游泳馆已解锁。", "身体获得了一条不必和地面硬碰硬的路线。" }, {
                    { type = "UNLOCK_TRAINING_LOCATION", value = "swimming_pool" },
                }),
            UnlockChoice("unlock_swimming_push", "我还能继续硬撑",
                { "你暂时没有记下地址。", "低冲击建议仍然有效，之后还会回来。" }, {
                    { type = "DEFER_TRAINING_LOCATION_UNLOCK", value = "swimming_pool", months = 1 },
                }),
        }, 92
    ),
    crossfit_box = UnlockEvent(
        "unlock_crossfit_box", "crossfit_box", "有人把杠铃扔到了地上",
        "一群人围着白板喘气。白板上写着一串像服务器报错的内容。杠铃落地的声音替所有人完成了开场说明。", {
            UnlockChoice("unlock_crossfit_trial", "参加一次体验课",
                { "CrossFit Box 已解锁。", "白板没有解释，但你已经完成了第一次体验。" }, {
                    { type = "STATE_DELTA", target = "liveState.health", delta = 2 },
                    { type = "STATE_DELTA", target = "liveState.energy", delta = -5 },
                    { type = "STATE_DELTA", target = "liveState.stress", delta = -3 },
                    { type = "UNLOCK_TRAINING_LOCATION", value = "crossfit_box" },
                }),
            UnlockChoice("unlock_crossfit_away", "离白板远一点",
                { "你决定暂时不加入集体受苦。", "三个月后，白板可以再次发出邀请。" }, {
                    { type = "DEFER_TRAINING_LOCATION_UNLOCK", value = "crossfit_box", months = 3 },
                }),
        }, 86
    ),
    hiking_route = UnlockEvent(
        "unlock_hiking_route", "hiking_route", "地图上的绿色部分",
        "地图推荐了一条路线。评论区有人说轻松。评论区的照片里，所有人都在喘气。", {
            UnlockChoice("unlock_hiking_save", "保存路线",
                { "徒步路线已解锁。", "地图上的绿色部分获得了实际入口。" }, {
                    { type = "UNLOCK_TRAINING_LOCATION", value = "hiking_route" },
                }),
            UnlockChoice("unlock_hiking_city", "继续相信城市道路",
                { "你暂时没有保存路线。", "地图会在之后重新推荐这块绿色。" }, {
                    { type = "DEFER_TRAINING_LOCATION_UNLOCK", value = "hiking_route", months = 2 },
                }),
        }, 84
    ),
}

return TrainingLocationEventData
