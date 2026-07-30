local NPC_ID = "jing_tai"

local function Effects(relation, stateDelta, extra)
    local effects = {
        { type = "ADD_RELATION", npcId = NPC_ID, value = relation or 0 },
    }
    if stateDelta then
        table.insert(effects, {
            type = "STATE_DELTA",
            target = "liveState." .. stateDelta[1],
            delta = stateDelta[2],
        })
    end
    for _, effect in ipairs(extra or {}) do table.insert(effects, effect) end
    return effects
end

local function Choice(id, text, feedback, relation, stateDelta, extra, options)
    options = options or {}
    return {
        id = id,
        text = text,
        resultText = {
            "静态记录 " .. ((relation or 0) >= 0 and "+" or "") .. tostring(relation or 0),
            feedback,
        },
        effects = Effects(relation, stateDelta, extra),
        deferEventCompletion = options.deferEventCompletion == true,
    }
end

local function Event(id, title, body, choices, options)
    options = options or {}
    return {
        id = id,
        title = title,
        body = body,
        category = "npc",
        source = "npc",
        eventCategory = "NPC_EVENT",
        eventNpcId = NPC_ID,
        eventBadge = "♟ 人物事件",
        handlingPriority = options.handlingPriority or "major",
        type = options.type or "STORY",
        npcIds = { NPC_ID },
        locationIds = options.locationIds or {},
        priority = options.priority or 68,
        occupiesMajorSlot = options.occupiesMajorSlot ~= false,
        earliestMonth = options.earliestMonth or 1,
        preferredMonth = options.preferredMonth or options.earliestMonth or 1,
        expireMonth = 2400,
        canDefer = true,
        storyStage = options.storyStage,
        conditions = options.conditions or {},
        awarenessReveals = options.awarenessReveals,
        systemTriggered = true,
        choices = choices,
    }
end

local Events = {
    Event("jing_tai_intro_missing_button", "《一个不存在的按钮》", [[浩天天离开后的第二个月。

健身房更衣室外多了一张椅子。一个女人坐在那里，膝盖上放着电脑，反复点击空气。

“这里有个按钮。你看不见，因为前端没渲染出来。”

她又点了一下。你的健康值增加了 1。

“好了。我不是新来的，只是之前没有被渲染。”]], {
        Choice("jing_tai_intro_ask", "问她到底是谁", "“静态。动态的静，静态的态。”", 5, { "health", 1 }),
        Choice("jing_tai_intro_button", "继续研究那个按钮", "你仍然什么都没看见。她认为这很正常。", 6, { "health", 1 }),
    }, {
        type = "INTRO",
        priority = 220,
        occupiesMajorSlot = false,
        storyStage = 1,
        awarenessReveals = { jing_tai = "INTRODUCED" },
        conditions = {
            introCompleted = false,
            requiredGlobalEvents = { "hao_departure", "hao_jing_tai_reveal" },
            minMonthsSinceGlobalEvent = { eventId = "hao_departure", months = 2 },
        },
    }),

    Event("jing_tai_not_competing", "《她说自己不竞技》", [[静态说自己不在乎输赢，也不太喜欢比赛。

然后她开始给杠铃上片。

十分钟后，附近所有能找到的杠铃片都在她脚边。

“人不能被数字定义。”

她低头记录了重量、次数、RPE、腰部感受和昨晚睡眠。]], {
        Choice("jing_tai_compete_record", "帮她确认最后一组数据", "“松弛和精确并不冲突。”", 7),
        Choice("jing_tai_compete_question", "你真的不在乎数字吗", "“不被定义，不等于不许我建表。”", 6),
    }, { storyStage = 2, conditions = {
        introCompleted = true,
        minMonthsSinceIntroduction = 1,
        requiredEvents = { "jing_tai_intro_missing_button" },
    } }),

    Event("jing_tai_unlock_hyrox", "《做运动累了就休息》", [[静态向所有人发出邀请。

静态：“要不要参加一个做运动，累了就休息的项目？”

她展示的项目说明里同时出现了跑步、雪橇和负重。

静态：“累了真的可以休息。项目没有权限删除你。”]], {
        Choice("jing_tai_hyrox_visit", "去看看这个项目",
            "Hyrox 训练点已解锁。静态认为休息条款已经写得足够清楚。", 6, nil, {
                { type = "UNLOCK_TRAINING_LOCATION", value = "hyrox_point" },
                { type = "SET_NPC_LOCATIONS", npcId = NPC_ID, value = { "hyrox_point" } },
            }),
        Choice("jing_tai_hyrox_reasonable", "听起来过于合理",
            "你暂时没有接受邀请。静态把链接留着，之后仍然可以打开。", 1, nil, {
                { type = "DEFER_TRAINING_LOCATION_UNLOCK", value = "hyrox_point", months = 2 },
            }, { deferEventCompletion = true }),
    }, { storyStage = 2, priority = 94, conditions = {
        introCompleted = true,
        requiredEvents = { "jing_tai_not_competing" },
        requiredTrainingLocationCondition = "hyrox_point",
    } }),

    Event("jing_tai_human_plugins", "《工作以外的人体插件》", [[你在公司附近看见静态。

她挂着工牌，包里却塞着急救呼吸膜、护腕、相机和一副泳镜。

“公司只允许我当程序员。”

“下班以后，我的插件比较多。”]], {
        Choice("jing_tai_plugins_certificate", "问起急救证", "“证只能证明某一天答对过大部分题。真出事还是得先判断呼吸。”", 9, nil, {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "first_aid_registered", value = true },
        }),
        Choice("jing_tai_plugins_bag", "问她为什么每天带这么多东西", "“因为不知道今天会切到哪个人生线程。”", 8, nil, {
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "first_aid_registered", value = true },
        }),
    }, { storyStage = 3, conditions = {
        minMonthsSinceIntroduction = 3,
        requiredEvents = { "jing_tai_not_competing" },
    } }),

    Event("jing_tai_passing_green", "《经过潮湿的绿色》", [[静态给你看了一张旅行照片。

没有景点，只有潮湿的路、褪色的墙和一小块过曝的天空。

“不记得是哪里了。”

“但那天我经过了。人不一定非要抵达什么，经过也算。”]], {
        Choice("jing_tai_green_keep", "请她把照片留下", "它没有用途，也没有被删除。", 10, { "stress", -3 }),
        Choice("jing_tai_green_route", "下次也去一条没有目的的路", "“可以。不要给经过写 KPI。”", 9, { "stress", -3 }),
    }, { storyStage = 4, conditions = {
        minMonthsSinceIntroduction = 5,
        requiredEvents = { "jing_tai_human_plugins" },
    } }),

    Event("jing_tai_body_not_spec", "《身体不是需求文档》", [[你身上仍有一处异常，却准备继续按原计划训练。

静态站在选项旁边。

“这个选项谁写的？”

你说是自己。

“那更严重了。需求方、开发、测试和事故责任人是同一个人。”]], {
        Choice("jing_tai_spec_rest", "本月主动休息", "“能停下来的人，通常比硬撑的人厉害。”", 5, nil, {
            { type = "ADD_FACT", value = "CHOSE_REST" },
        }),
        Choice("jing_tai_spec_reduce", "降低训练强度", "“可以，灰度发布。”", 3),
        Choice("jing_tai_spec_push", "仍然准备冲击极限", "“行，你准备直接上生产环境。”", -2),
    }, { storyStage = 5, priority = 76, conditions = {
        minMonthsSinceIntroduction = 7,
        anomalyLevelAtLeast = 1,
        requiredEvents = { "jing_tai_passing_green" },
    } }),

    Event("jing_tai_cat_hair", "《猫毛证明她存在》", [[静态有一段时间没有出现。

但卧推凳、医院缴费窗口和骑行道长椅上，都出现了颜色可疑的猫毛。

系统无法确认来源。

人物状态仍然显示：不在场，但存在。]], {
        Choice("jing_tai_hair_record", "把猫毛作为存在证明归档", "系统接受了这份证据，但拒绝解释证据为什么粘在你衣服上。", 10, nil, {
            { type = "SET_NPC_STATE", npcId = NPC_ID, value = "不在场，但存在。" },
        }),
    }, { storyStage = 6, conditions = {
        minMonthsSinceIntroduction = 9,
        requiredEvents = { "jing_tai_body_not_spec" },
    } }),

    Event("jing_tai_alive_photo", "《她不是来教你正确生活的》", [[你问静态，怎样才能把人生过好。

“我不知道。”

“证只能证明我某天答对过题。举起过的重量，也不能证明以后不会受伤。”

她把相机递给你。

“但你现在还在。先拍一张。”]], {
        Choice("jing_tai_photo_take", "拍下一张没有用途的照片", "照片进入永久存档。不能出售，也没有属性加成。", 12, nil, {
            { type = "ADD_JING_TAI_RECORD", value = {
                id = "alive_photo",
                text = "一张你还活着时拍的照片。",
            } },
            { type = "ADD_NPC_FLAG", npcId = NPC_ID, key = "outside_relationship_system", value = true },
            { type = "ADD_SHARED_EXPERIENCE", npcId = NPC_ID, value = {
                id = "jing_tai_alive_photo",
                type = "RELATIONSHIP",
                text = "你们拍下一张没有用途、也不能删除的照片。",
            } },
        }),
    }, { type = "DEEP", storyStage = 7, priority = 90, conditions = {
        minTrust = 38,
        minMonthsSinceIntroduction = 10,
        requiredEvents = { "jing_tai_cat_hair" },
    } }),
}

return { Events = Events }
