local function State(target, delta)
    return { type = "STATE_DELTA", target = "liveState." .. target, delta = delta }
end

local function Relation(npcId, value)
    return { type = "ADD_RELATION", npcId = npcId, value = value }
end

local function Flag(npcId, key, value)
    return { type = "ADD_NPC_FLAG", npcId = npcId, key = key, value = value ~= false }
end

local function Choice(id, text, resultText, effects)
    return {
        id = id,
        text = text,
        resultText = type(resultText) == "table" and resultText or { resultText },
        effects = effects or {},
    }
end

local function MergeConditions(participants, extra)
    local conditions = {
        requiredIntroducedNpcIds = {},
        requiredAvailableNpcIds = {},
    }
    for _, npcId in ipairs(participants or {}) do
        table.insert(conditions.requiredIntroducedNpcIds, npcId)
        table.insert(conditions.requiredAvailableNpcIds, npcId)
    end
    for key, value in pairs(extra or {}) do conditions[key] = value end
    return conditions
end

local function Event(id, title, body, locationId, participants, choices, options)
    options = options or {}
    return {
        id = id,
        title = title,
        body = body,
        category = "npc",
        source = "npc",
        eventCategory = "NPC_EVENT",
        eventNpcId = participants[1],
        eventBadge = "♟ 人物事件",
        handlingPriority = "normal",
        type = options.type or "STORY",
        npcIds = participants,
        participants = participants,
        locationIds = { locationId },
        locationId = locationId,
        trigger = "LOCATION_VISIT",
        eventType = options.repeatable and "REPEAT" or "NPC_STORY",
        priority = options.priority or 60,
        occupiesMajorSlot = false,
        earliestMonth = 1,
        preferredMonth = 1,
        expireMonth = 2400,
        canDefer = true,
        repeatable = options.repeatable == true,
        once = options.repeatable ~= true,
        cooldownMonths = options.cooldownMonths,
        chancePercent = options.chancePercent,
        systemTriggered = false,
        ignoreLocationAvailability = true,
        locationMainStory = options.locationMainStory == true,
        locationStoryKey = options.locationStoryKey,
        locationStoryStage = options.locationStoryStage,
        conditions = MergeConditions(participants, options.conditions),
        choices = choices,
    }
end

local Events = {
    Event("swim_jingtai_certificate", "《证书不能让水变浅》", [[静态把救生浮板推给你。

静态：“先练换气。”

你：“你不是有急救证吗？”

静态：“有证不代表希望用上。”]], "swimming_pool", { "jing_tai" }, {
        Choice("swim_certificate_breathe", "老实练换气",
            "你在浅水区把呼吸重新交还给自己。静态确认这次不需要使用证书。", {
                State("health", 3), Relation("jing_tai", 1),
            }),
        Choice("swim_certificate_deep", "直接游去深水区",
            { "静态站到了岸边。", "静态：“你最好只是在表现勇敢。”" }, {
                State("energy", -4),
            }),
        Choice("swim_certificate_rescue", "问她会不会救你",
            { "静态：“会。”", "静态：“但会先骂你。”", "静态的游泳馆事件已解锁。" }, {
                Relation("jing_tai", 1), Flag("jing_tai", "swimming_story_unlocked"),
            }),
    }, { priority = 100, locationMainStory = true,
        locationStoryKey = "jingtai_swimming", locationStoryStage = 1 }),

    Event("swim_cross_fairies_water", "《仙女和水有私人恩怨》", [[浩天天在水里猛烈拍打。水花覆盖了半条泳道。

露斯：“你是在游泳还是报警？”

浩天天：“我在换气！”

静态观察了一会儿。

静态：“他的呼吸确实很明确。”

浩天天：“天啊，我被专业人士认可了。”]], "swimming_pool",
        { "jing_tai", "hao_tiantian", "lu_si" }, {
            Choice("swim_fairies_board", "帮浩天天扶浮板",
                "浩天天连人带浮板一起翻了。至少所有人都确认他还在换气。", {
                    State("stress", -5), Relation("hao_tiantian", 1),
                }),
            Choice("swim_fairies_lusi", "让露斯教他",
                "露斯：“我不负责修复基因。”她还是把浮板扶正了。", {
                    Relation("lu_si", 1),
                }),
            Choice("swim_fairies_demo", "让静态演示",
                { "浩天天看完以后沉默。", "浩天天：“仙女之间也有等级。”" }, {
                    Relation("jing_tai", 1),
                }),
        }, { type = "CROSS", priority = 70,
            conditions = { requiredGlobalEvents = { "swim_jingtai_certificate" } } }),

    Event("swim_cross_no_beauty", "《泳道没有美颜》", [[唐薄戴着泳帽站在镜子前。

唐薄：“这个东西显得我脸很大。”

静态：“下水以后没人看得清。”

唐薄：“那我为什么要游？”

静态指了指泳池。

静态：“一般是为了游泳。”]], "swimming_pool", { "jing_tai", "tang_bo" }, {
        Choice("swim_beauty_photo", "帮唐薄拍一张岸边照",
            "唐薄拍完准备回家。今天的游泳记录停留在泳帽。", {
                Relation("tang_bo", 1),
            }),
        Choice("swim_beauty_water", "劝她下水",
            "唐薄认真游了半条泳道。照片没有记录，但身体记录了。", {
                State("health", 2), Relation("tang_bo", 1),
            }),
        Choice("swim_beauty_static", "支持静态",
            "唐薄：“你们功能型选手没有同理心。”", {
                Relation("jing_tai", 1),
            }),
    }, { type = "CROSS", priority = 68,
        conditions = { requiredGlobalEvents = { "swim_jingtai_certificate" } } }),

    Event("swim_repeat_float_board", "《浮板暂时没有意见》", [[静态把浮板放到水面上。

静态：“今天不抢速度。”

水没有催你，计时器也没有。]], "swimming_pool", { "jing_tai" }, {
        Choice("swim_repeat_slow", "慢慢游完一条泳道",
            "你们没有刷新纪录，只把呼吸留在了水面上。", {
                State("health", 2), State("stress", -4), Relation("jing_tai", 1),
            }),
    }, { repeatable = true, priority = 10, cooldownMonths = 6, chancePercent = 18,
        conditions = { requiredGlobalEvents = { "swim_jingtai_certificate" } } }),

    Event("crossfit_levi_light_weight", "《重量轻得很伤自尊》", [[莱维走向杠铃。教练递给他一根 PVC 管。

莱维：“这是热身？”

教练：“这是今天的重量。”

莱维看了看周围，确认没有小美在看。]], "crossfit_box", { "levi" }, {
        Choice("crossfit_levi_technique", "认真练动作",
            "莱维勉强跟着练完，并要求把今天登记为技术日。", {
                Relation("levi", 1),
            }),
        Choice("crossfit_levi_hundred", "问他能不能高翻一百公斤",
            { "莱维：“状态好可以。”", "他继续使用 PVC 管。" }),
        Choice("crossfit_levi_record", "拿手机准备录像",
            "莱维立刻要求换真杠。教练立刻拒绝。", {
                State("stress", -2),
            }),
    }, { priority = 100, locationMainStory = true,
        locationStoryKey = "levi_crossfit", locationStoryStage = 1 }),

    Event("crossfit_cross_voice", "《高翻不能靠嗓门》", [[莱维站在杠铃前大喊一声。杠铃没有离开地面。

昆坤摘下一边耳机。

昆坤：“声音先完成动作了。”

莱维：“我是在激活。”

昆坤：“杠铃没激活。”]], "crossfit_box", { "levi", "kun_kun" }, {
        Choice("crossfit_voice_kun", "让昆坤示范",
            "昆坤安静完成动作。莱维：“他体重比我大。”", {
                Relation("kun_kun", 1),
            }),
        Choice("crossfit_voice_again", "让莱维再试一次",
            "莱维喊得更大声。杠铃继续保持客观。", {
                State("stress", 3), Relation("levi", 1),
            }),
        Choice("crossfit_voice_empty", "建议从空杆开始",
            "莱维：“我今天本来就是技术日。”"),
    }, { type = "CROSS", priority = 70,
        conditions = { requiredGlobalEvents = { "crossfit_levi_light_weight" } } }),

    Event("crossfit_cross_timer", "《计时器不认识履历》", [[周开单正在向莱维介绍体能课程。计时器突然响起。

三分钟后，两个人都没有说话。

五分钟后，周开单坐到了地上。

莱维：“我昨天练腿了。”

周开单：“我今天上班了。”]], "crossfit_box", { "levi", "zhou_kai_dan" }, {
        Choice("crossfit_timer_continue", "鼓励他们继续",
            "两个人同时假装没听见。计时器替你继续鼓励。"),
        Choice("crossfit_timer_ten", "提醒还有十分钟",
            "他们终于形成了统一意见：你不适合负责报时。", {
                Relation("levi", -1), Relation("zhou_kai_dan", -1),
            }),
        Choice("crossfit_timer_price", "询问课程价格",
            { "周开单立即站起来。", "周开单：“你预算多少？”" }, {
                Relation("zhou_kai_dan", 1),
            }),
    }, { type = "CROSS", priority = 68,
        conditions = { requiredGlobalEvents = { "crossfit_levi_light_weight" } } }),

    Event("crossfit_repeat_whiteboard", "《白板仍然没有解释》", [[莱维盯着今天的 WOD。

莱维：“这个缩写是不是可以按个人理解完成？”

教练把计时器重新归零。]], "crossfit_box", { "levi" }, {
        Choice("crossfit_repeat_start", "替他按下计时器",
            "莱维开始训练。解释仍然留到结束以后。", {
                State("energy", -4), State("stress", -3), Relation("levi", 1),
            }),
    }, { repeatable = true, priority = 10, cooldownMonths = 6, chancePercent = 18,
        conditions = { requiredGlobalEvents = { "crossfit_levi_light_weight" } } }),

    Event("hyrox_jingtai_eight_km", "《报名以后才知道有八公里》", [[你看完完整项目介绍。

你：“为什么还有八公里跑步？”

静态：“因为雪橇之间需要一点过场。”

你：“这叫一点？”

静态：“可以走。”]], "hyrox_point", { "jing_tai" }, {
        Choice("hyrox_eight_signup", "正式报名",
            "Hyrox 剧情链已解锁。八公里没有因此缩短。", {
                Relation("jing_tai", 2), Flag("jing_tai", "hyrox_story_joined"),
            }),
        Choice("hyrox_eight_sled", "申请只推雪橇",
            "静态：“可以去超市推购物车。”"),
        Choice("hyrox_eight_rest", "申请只负责休息",
            "静态：“你适合做领队。”", {
                State("stress", -3),
            }),
    }, { priority = 100, locationMainStory = true,
        locationStoryKey = "jingtai_hyrox", locationStoryStage = 1,
        conditions = { requiredGlobalEvents = { "jing_tai_unlock_hyrox" } } }),

    Event("hyrox_cross_sled_fairies", "《仙女推雪橇》", [[浩天天趴在雪橇把手上。

浩天天：“史诗级推车。”

露斯：“这是雪橇。购物车不会让你看见祖先。”

静态又往雪橇上加了一片重量。

浩天天：“她是不是不喜欢我？”

静态：“这是团队项目。”]], "hyrox_point", { "jing_tai", "hao_tiantian", "lu_si" }, {
        Choice("hyrox_sled_with_hao", "和浩天天一起推",
            "你们把雪橇推过终点，也把表情留在了起点。", {
                State("energy", -6), State("stress", -6), Relation("hao_tiantian", 1),
            }),
        Choice("hyrox_sled_lusi", "让露斯接替",
            "露斯边推边骂工作。雪橇第一次承担产品经理的功能。", {
                Relation("lu_si", 1),
            }),
        Choice("hyrox_sled_remove", "偷偷卸掉重量",
            { "静态当场发现。", "静态：“团队里出现了财务造假。”" }, {
                Relation("jing_tai", -1),
            }),
    }, { type = "CROSS", priority = 70,
        conditions = { requiredGlobalEvents = { "hyrox_jingtai_eight_km" } } }),

    Event("hyrox_cross_parallel_not_favor", "《并排不是放水》", [[毕仪在跑步环节逐渐落后。静态把速度降了下来。

毕仪：“不用等我。”

静态：“没等。”

毕仪：“那你为什么这么慢？”

静态：“今天状态差。”

两个人以完全相同的速度跑了很久。]], "hyrox_point", { "jing_tai", "bi_yi" }, {
        Choice("hyrox_parallel_join", "和她们并排",
            "三个人一起越过终点。没人负责定义谁在等谁。", {
                State("stress", -8), Relation("bi_yi", 1),
            }),
        Choice("hyrox_parallel_speed", "独自加速",
            "你先到终点，精力和胜负心一起完成结算。", {
                State("energy", -5), State("health", 2),
            }),
        Choice("hyrox_parallel_truth", "指出静态在撒谎",
            "静态：“运动时不要浪费氧气揭穿别人。”", {
                Relation("jing_tai", 1),
            }),
    }, { type = "CROSS", priority = 68,
        conditions = { requiredGlobalEvents = { "hyrox_jingtai_eight_km" } } }),

    Event("hyrox_repeat_station", "《下一站仍然不是休息》", [[静态指向下一组器械。

静态：“做完这个就休息。”

你走过去，发现休息被安排在了八百米以后。]], "hyrox_point", { "jing_tai" }, {
        Choice("hyrox_repeat_continue", "继续完成这一站",
            "你没有找到休息，但找到了一点结束后的安静。", {
                State("energy", -5), State("stress", -4), Relation("jing_tai", 1),
            }),
    }, { repeatable = true, priority = 10, cooldownMonths = 6, chancePercent = 18,
        conditions = { requiredGlobalEvents = { "hyrox_jingtai_eight_km" } } }),

    Event("rehab_cross_denial", "《所有人都说自己没受伤》", [[唐薄扶着墙练习单腿站立。莱维正在用最轻的弹力带。

唐薄：“我只是暂时不能正常走路。”

莱维：“我只是主动降载。”

康复师低头记录：【均不承认受伤】]], "rehab_room", { "tang_bo", "levi" }, {
        Choice("rehab_denial_tang", "相信唐薄", "莱维：“她走路都瘸了。”", {
            Relation("tang_bo", 1),
        }),
        Choice("rehab_denial_levi", "相信莱维", "唐薄：“他弹力带都是最轻的。”", {
            Relation("levi", 1),
        }),
        Choice("rehab_denial_none", "谁也不信",
            "康复师把你的判断追加到了同一行记录里。", { State("stress", -4) }),
    }, { type = "CROSS", priority = 72 }),

    Event("rehab_cross_empty_bar", "《空杆也是训练》", [[康复师要求莱维使用空杆。莱维迟迟不肯开始。

昆坤已经在旁边做完了三组。

莱维：“你不觉得丢人？”

昆坤：“这里没人关心你。”

莱维环顾四周，看起来受到了更严重的伤害。]], "rehab_room", { "levi", "kun_kun" }, {
        Choice("rehab_empty_with_levi", "陪莱维练空杆",
            "空杆完成了动作。莱维把今天称为技术恢复。", { Relation("levi", 2) }),
        Choice("rehab_empty_kun", "支持昆坤",
            "莱维：“他一直这样说话吗？”", { Relation("kun_kun", 1) }),
        Choice("rehab_empty_clips", "给空杆加两个卡扣",
            "莱维：“至少看起来完整一点。”", { State("stress", -2) }),
    }, { type = "CROSS", priority = 70 }),

    Event("rehab_cross_no_compensation", "《康复室不提供赔偿》", [[周开单拿出康复课程表。

周开单：“系统恢复也需要专业规划。”

唐薄：“我又不是在健身房骨折的。”

周开单：“在哪里骨折都能练。”

唐薄：“那在哪里骨折能赔？”

周开单暂时关闭了套餐页面。]], "rehab_room", { "tang_bo", "zhou_kai_dan" }, {
        Choice("rehab_compensation_price", "询问康复课价格",
            "周开单重新打开套餐页面。康复室暂时恢复营业气氛。", {
                Relation("zhou_kai_dan", 1),
            }),
        Choice("rehab_compensation_calcium", "提醒唐薄补钙",
            "唐薄获得【开始晒太阳】。她把它记成户外补光。", {
                Relation("tang_bo", 1), Flag("tang_bo", "started_sun_exposure"),
            }),
        Choice("rehab_compensation_stop", "让周开单停止工作",
            "周开单：“我停止工作就不能来康复了。”", {
                Relation("zhou_kai_dan", -1),
            }),
    }, { type = "CROSS", priority = 68,
        conditions = { requiredGlobalEvents = { "zhou_cross_package_not_fracture" } } }),

    Event("rehab_cross_recovery_not_regression", "《恢复不是退步》", [[昆坤盯着康复计划。上面的重量不到他平时的一半。

昆坤：“这不算训练。”

林稳正在旁边缓慢活动肩膀。

林稳：“能让你下个月继续练的，都算训练。”

昆坤没有反驳，也没有点头。]], "rehab_room", { "lin_wen", "kun_kun" }, {
        Choice("rehab_recovery_plan", "按计划完成康复",
            "你没有证明自己已经恢复，只让身体少背了一个月的进度。", {
                { type = "SHORTEN_ANOMALY_RECOVERY" }, Relation("lin_wen", 1),
            }),
        Choice("rehab_recovery_heavier", "偷偷增加重量",
            "即时训练收益增加。下一次身体事件的伤病概率也增加。", {
                State("health", 2), { type = "ADD_INJURY_RISK_INCREASE_CHARGE", value = 1 },
            }),
        Choice("rehab_recovery_ask", "询问林稳是否也受过伤",
            "林稳：“练得够久，身体总会保存一些聊天记录。”", {
                Relation("lin_wen", 1),
            }),
    }, { type = "CROSS", priority = 66,
        conditions = { requiredGlobalEvents = { "linwen_regression" } } }),

    Event("rehab_repeat_small_motion", "《动作小得不像训练》", [[弹力带只移动了一小段。

林稳：“小不代表没有发生。”

你把动作重新做慢了一次。]], "rehab_room", { "lin_wen" }, {
        Choice("rehab_repeat_slow", "按要求慢慢完成",
            "这次没有重量纪录。身体把范围记住了。", {
                State("health", 3), State("stress", -3), Relation("lin_wen", 1),
            }),
    }, { repeatable = true, priority = 10, cooldownMonths = 6, chancePercent = 18,
        conditions = { requiredGlobalEvents = { "linwen_regression" } } }),

    Event("hike_linwen_training", "《这也算训练》", [[你和林稳走了很久。没有杠铃，没有镜子，也没有训练记录。

你：“今天算训练吗？”

林稳：“你走了路。”

你：“但是没有数据。”

林稳：“山没有义务给你生成报告。”]], "hiking_route", { "lin_wen" }, {
        Choice("hike_training_watch_off", "关掉运动手表",
            "路线没有生成报告。你仍然完整地走了回来。", {
                State("stress", -10), Relation("lin_wen", 2),
            }),
        Choice("hike_training_record", "坚持记录路线",
            "获得徒步训练记录。林稳没有评价记录是否必要。", {
                Flag("lin_wen", "hiking_route_recorded"), Relation("lin_wen", 1),
            }),
        Choice("hike_training_calories", "询问消耗了多少热量",
            { "林稳指向前面的坡。", "林稳：“再走一点就知道了。”" }, {
                State("energy", -3),
            }),
    }, { priority = 100, locationMainStory = true,
        locationStoryKey = "linwen_hiking", locationStoryStage = 1,
        conditions = { requiredGlobalEvents = { "linwen_breakfast" } } }),

    Event("hike_cross_no_mirror", "《上山以后没有镜子》", [[唐薄在半山腰寻找拍照角度。

唐薄：“这里没有镜子。”

林稳指向远处的湖。风把水面吹得全是褶皱。

唐薄：“这个镜子状态不好。”]], "hiking_route", { "lin_wen", "tang_bo" }, {
        Choice("hike_mirror_photo", "帮唐薄拍照",
            "她第一次没有要求修腿。照片里保留了真实的坡。", { Relation("tang_bo", 2) }),
        Choice("hike_mirror_continue", "陪林稳继续走",
            "林稳没有催唐薄，也没有停下来评价她。", { Relation("lin_wen", 1) }),
        Choice("hike_mirror_nobody", "告诉唐薄没人看她",
            "唐薄：“那我更需要拍照证明来过。”"),
    }, { type = "CROSS", priority = 72,
        conditions = { requiredGlobalEvents = { "hike_linwen_training" } } }),

    Event("hike_cross_route_plan", "《路线规划存在》", [[静态指着一条小路。

静态：“应该是这里。”

毕仪打开提前下载的地图。

毕仪：“不是。”

两个人争论了五分钟。林稳已经从另一条路走到了观景台。

静态：“她可能走错了。”

毕仪：“但她先到了。”]], "hiking_route", { "lin_wen", "jing_tai", "bi_yi" }, {
        Choice("hike_route_biyi", "跟毕仪的地图走",
            "你们安全抵达。路线与计划之间没有发生进一步冲突。", {
                State("energy", -4), Relation("bi_yi", 1),
            }),
        Choice("hike_route_jingtai", "跟静态走小路",
            "小路确实能走，只是没有对距离作出承诺。", {
                State("stress", -4), Relation("jing_tai", 1),
            }),
        Choice("hike_route_linwen", "追林稳",
            "你追到观景台时，她已经开始吃东西。", {
                State("health", 3), State("energy", -7), Relation("lin_wen", 1),
            }),
    }, { type = "CROSS", priority = 70,
        conditions = { requiredGlobalEvents = { "hike_linwen_training" } } }),

    Event("hike_cross_more_than_gym", "《人生不止健身房》", [[林稳坐在山顶吃东西。

静态从包里拿出急救用品、充电宝和一颗压扁的香蕉。

林稳：“你准备得很全。”

静态：“主要怕有人活不到下山。”

两个人看向正在喘气的你。

林稳：“慢一点也能到。”

静态：“到不了我也能处理。”]], "hiking_route", { "lin_wen", "jing_tai" }, {
        Choice("hike_life_rest", "休息以后继续走",
            "你把到达时间往后推了一点，身体因此继续同意合作。", {
                State("health", 5), State("stress", -8), Relation("lin_wen", 1),
            }),
        Choice("hike_life_down", "立刻下山",
            "你没有完成路线，但收回了一部分精力。", { State("energy", 5) }),
        Choice("hike_life_reliable", "问她们谁更可靠",
            "林稳：“最好不要用这种方式验证。”", { Relation("jing_tai", 1) }),
    }, { type = "CROSS", priority = 68,
        conditions = { requiredGlobalEvents = { "hike_linwen_training", "linwen_everyone_trains_other" } } }),

    Event("hike_repeat_wrong_turn", "《岔路没有产品说明》", [[林稳在岔路口停了一下。

林稳：“两边都能走。”

地图只同意其中一边。]], "hiking_route", { "lin_wen" }, {
        Choice("hike_repeat_choose", "选一条没走过的路",
            "路线比预计长了一点。生活没有因此报错。", {
                State("health", 2), State("stress", -5), Relation("lin_wen", 1),
            }),
    }, { repeatable = true, priority = 10, cooldownMonths = 6, chancePercent = 18,
        conditions = { requiredGlobalEvents = { "hike_linwen_training" } } }),
}

return { Events = Events }
