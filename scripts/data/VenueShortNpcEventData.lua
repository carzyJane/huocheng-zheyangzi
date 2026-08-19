local VenueShortNpcEventData = {}

local function Effects(npcId, relation, extras)
    local effects = { { type = "ADD_RELATION", npcId = npcId, value = relation or 0 } }
    for _, effect in ipairs(extras or {}) do table.insert(effects, effect) end
    return effects
end

local function Choice(id, text, result, npcId, relation, extras)
    return {
        id = id,
        text = text,
        resultText = { result },
        effects = Effects(npcId, relation, extras),
    }
end

local function Event(id, title, body, npcId, locationId, choices, options)
    options = options or {}
    return {
        id = id,
        title = "《" .. title .. "》",
        body = body,
        category = "npc",
        source = "npc",
        eventCategory = "NPC_EVENT",
        eventNpcId = npcId,
        eventBadge = "♟ 场馆人物",
        type = options.type or "STORY",
        npcIds = options.npcIds or { npcId },
        locationIds = { locationId },
        locationId = locationId,
        trigger = "LOCATION_VISIT",
        eventType = options.eventType or "NPC_STORY",
        priority = options.priority or 74,
        storyStage = options.storyStage,
        ignoreLocationAvailability = options.ignoreLocationAvailability,
        repeatable = options.repeatable,
        cooldownMonths = options.cooldownMonths,
        choices = choices,
        conditions = options.conditions or { introCompleted = true },
    }
end

local Events = {}
local function Add(event) table.insert(Events, event) end

local function Intro(id, title, body, npcId, locationId, choices)
    Add(Event(id, title, body, npcId, locationId, choices, {
        type = "INTRO",
        eventType = "FIRST_MEET",
        priority = 185,
        conditions = {
            introCompleted = false,
            requiredUnintroducedNpcIds = { npcId },
        },
    }))
end

local function Story(id, title, body, npcId, locationId, previousId, stage, choices)
    Add(Event(id, title, body, npcId, locationId, choices, {
        storyStage = stage,
        conditions = {
            requiredEvents = { previousId },
            minMonthsSinceGlobalEvent = { eventId = previousId, months = 1 },
        },
    }))
end

local function FeatureFlag(npcId, key)
    return { type = "ADD_NPC_FLAG", npcId = npcId, key = key, value = true }
end

-- 池舟｜游泳馆
local CHI, SWIM = "chi_zhou", "swimming_pool"
Intro("chizhou_intro_water_feel", "第一次下水", [[你第一次来游泳馆训练。

池舟坐在池边，脚尖离水只有几厘米。

池舟：“先不下水。我要保持最纯的水感。”
你：“水感不是从水里来的吗？”
池舟：“那是第二阶段。”]], CHI, SWIM, {
    Choice("chizhou_intro_wait", "陪她继续建立水感", "水感继续保持理论纯度。", CHI, 4, { FeatureFlag(CHI, "water_adjustment_unlocked") }),
    Choice("chizhou_intro_board", "把浮板递给她", "她终于让浮板先接触了水。", CHI, 5, { FeatureFlag(CHI, "water_adjustment_unlocked") }),
})
Story("chizhou_cap_direction", "泳帽方向", [[池舟戴好泳帽，看起来非常满意。

你：“是不是反了？”

池舟：“阻力会告诉我答案。”

她下水三秒后重新戴了一次。]], CHI, SWIM, "chizhou_intro_water_feel", 2, {
    Choice("chizhou_cap_silent", "尊重阻力的意见", "阻力完成了现场评审。", CHI, 4),
    Choice("chizhou_cap_help", "帮她把泳帽转回来", "方向恢复，理论仍然有效。", CHI, 5),
})
Story("chizhou_land_accident", "上岸事故", [[池舟游完一千米，动作稳定。

上岸后，她被自己的拖鞋绊了一下。

池舟：“陆地阻力太复杂。”]], CHI, SWIM, "chizhou_cap_direction", 3, {
    Choice("chizhou_land_hold", "扶住她", "她重新获得了陆地使用权。", CHI, 5),
    Choice("chizhou_land_analyse", "分析拖鞋受力", "你们共同确认拖鞋拒绝配合流体力学。", CHI, 4),
})
Story("chizhou_explain_again", "再讲一次", [[池舟向你讲解高肘抱水。

讲到第三遍时，闭馆广播响了。

池舟：“今天理论训练完成。”]], CHI, SWIM, "chizhou_land_accident", 4, {
    Choice("chizhou_explain_four", "申请第四遍", "保安开始参与动作分析。", CHI, 4),
    Choice("chizhou_enter_water", "提醒她下次先下水", "池舟同意把实践加入课程。", CHI, 6),
})

-- 贺组｜CrossFit Box
local HE, CROSSFIT = "he_zu", "crossfit_box"
Intro("hezu_intro_twenty_eighth", "第一次体验课", [[你第一次参加 CrossFit 体验课。

教练要求所有人完成二十五次深蹲。贺组在你旁边大声计数。

贺组：“二十三、二十四、二十五、二十八。”
你：“二十六和二十七呢？”
贺组：“竞技状态跳数。正式训练里很常见。”]], HE, CROSSFIT, {
    Choice("hezu_intro_recount", "从二十五重新数", "贺组拒绝回滚竞技状态。", HE, 4, { FeatureFlag(HE, "leaderboard_challenge_unlocked") }),
    Choice("hezu_intro_accept", "接受动态计数", "排行榜新增了一项弹性指标。", HE, 5, { FeatureFlag(HE, "leaderboard_challenge_unlocked") }),
})
Story("hezu_valid_rep", "有效动作", [[教练提醒贺组下蹲深度不够。

贺组：“比赛现场没人拿尺量。”

教练：“但我有眼睛。”]], HE, CROSSFIT, "hezu_intro_twenty_eighth", 2, {
    Choice("hezu_valid_eye", "支持现场视觉检测", "这一次动作完整存在了。", HE, 5),
    Choice("hezu_valid_ruler", "真的找一把尺", "贺组认为设备影响发挥。", HE, 4),
})
Story("hezu_last_two", "最后两次", [[贺组宣布只剩最后两次。

五分钟后，他仍在做最后两次。

贺组：“精神上已经结束了。”]], HE, CROSSFIT, "hezu_valid_rep", 3, {
    Choice("hezu_last_count", "替他数完", "最后两次终于结束了三次。", HE, 5),
    Choice("hezu_last_spirit", "接受精神完赛", "身体决定稍后再完成。", HE, 4),
})
Story("hezu_board_maintenance", "排行榜维护", [[贺组站在白板前擦掉自己的旧成绩。

你：“不是刷新了吗？”

贺组：“旧版本数据不再兼容。”]], HE, CROSSFIT, "hezu_last_two", 4, {
    Choice("hezu_board_restore", "恢复旧数据", "两个版本开始互相提出申诉。", HE, 4),
    Choice("hezu_board_mark", "标注动作有效性存疑", "贺组接受了这条脚注。", HE, 6),
})

-- 常歇｜Hyrox 训练点
local CHANG, HYROX = "chang_xie", "hyrox_point"
Intro("changxie_intro_low_speed", "低速推进", [[你第一次来到 Hyrox 训练点。

常歇坐在器械旁喝水。

你：“你还练吗？”

常歇：“一直在练。”

你：“现在呢？”

常歇：“低速推进阶段。”]], CHANG, HYROX, {
    Choice("changxie_intro_join", "加入低速推进", "训练进度进入肉眼不可见阶段。", CHANG, 5, { FeatureFlag(CHANG, "conservative_pacing_unlocked") }),
    Choice("changxie_intro_timer", "替她看计时器", "下一次休息已准时开始。", CHANG, 4, { FeatureFlag(CHANG, "conservative_pacing_unlocked") }),
})
Story("changxie_shoelace_cycle", "鞋带周期", [[常歇重新系了第三次鞋带。

你：“它松了吗？”

常歇：“没有。”

常歇：“但我需要一个合法停顿。”]], CHANG, HYROX, "changxie_intro_low_speed", 2, {
    Choice("changxie_lawful", "批准合法停顿", "鞋带周期通过行政审批。", CHANG, 5),
    Choice("changxie_double", "帮她系成死结", "她开始寻找新的合法停顿。", CHANG, 4),
})
Story("changxie_professional_pace", "专业配速", [[所有人都在冲刺。

常歇缓慢经过终点。

常歇：“他们后面会累。”

一个小时后，她仍然没有明显变快。]], CHANG, HYROX, "changxie_shoelace_cycle", 3, {
    Choice("changxie_follow", "跟她保持配速", "你们稳定地没有追上任何人。", CHANG, 5),
    Choice("changxie_wait_late", "等别人后面累", "别人已经回家了。", CHANG, 4),
})
Story("changxie_do_not_lie", "不躺下", [[常歇拒绝坐到地上。

常歇：“一旦躺下，比赛就获得了心理优势。”

她改坐折叠小凳。]], CHANG, HYROX, "changxie_professional_pace", 4, {
    Choice("changxie_stool", "替她展开小凳", "比赛暂时没有取得心理优势。", CHANG, 6),
    Choice("changxie_floor", "告诉她地面没有参赛", "常歇认为不能轻敌。", CHANG, 4),
})

-- 顾缓｜康复训练室
local GU, REHAB = "gu_huan", "rehab_room"
Intro("guhuan_intro_yesterday", "昨天练了什么", [[你第一次来到康复训练室。

顾缓看着你走进来。

顾缓：“昨天硬拉了？”

你：“你怎么知道？”

顾缓：“你坐下的时候先和椅子谈判了。”]], GU, REHAB, {
    Choice("guhuan_intro_truth", "承认训练记录", "她把重量安静地写低了一档。", GU, 5, { FeatureFlag(GU, "rehab_protection_unlocked") }),
    Choice("guhuan_intro_deny", "继续嘴硬", "顾缓没有记录你的回答，只记录了坐姿。", GU, 4, { FeatureFlag(GU, "rehab_protection_unlocked") }),
})
Story("guhuan_no_feeling", "没有感觉", [[顾缓让你做一个非常小的动作。

你：“没感觉。”

顾缓：“很好。”

你：“那练什么？”

顾缓：“练你不要乱发力。”]], GU, REHAB, "guhuan_intro_yesterday", 2, {
    Choice("guhuan_small_action", "继续做小动作", "身体终于停止抢答。", GU, 6),
    Choice("guhuan_add_weight", "申请加一点重量", "申请被当场驳回。", GU, 3),
})
Story("guhuan_already_better", "已经好了", [[你：“我感觉已经好了。”

顾缓：“所以你准备去测试？”

你没有回答。

她已经把训练重量写低了一档。]], GU, REHAB, "guhuan_no_feeling", 3, {
    Choice("guhuan_accept_lower", "接受低一档", "身体没有因此失去尊严。", GU, 6),
    Choice("guhuan_not_test", "保证今天不测试", "顾缓：“今天这个词很多余。”", GU, 5),
})
Story("guhuan_pain_scale", "疼痛等级", [[顾缓：“疼痛一到十，多少？”

你：“三。”

顾缓：“训练时呢？”

你：“七。”

顾缓把笔放下了。]], GU, REHAB, "guhuan_already_better", 4, {
    Choice("guhuan_restate", "重新诚实作答", "疼痛终于获得了正确数字。", GU, 6),
    Choice("guhuan_explain", "解释七也不算很高", "顾缓把最低阻力弹力带递了过来。", GU, 4),
})

-- 岳真｜徒步路线
local YUE, HIKE = "yue_zhen", "hiking_route"
Intro("yuezhen_intro_lost_contact", "失联准备", [[你第一次来到徒步路线。

岳真检查完头灯，又检查应急毯。

你：“今天走多远？”

岳真：“四公里。”

你：“几点回来？”

岳真：“晚饭前。”]], YUE, HIKE, {
    Choice("yuezhen_intro_check", "帮他检查卫星通讯", "公交站保持清晰可见。", YUE, 5, { FeatureFlag(YUE, "trail_discovery_unlocked") }),
    Choice("yuezhen_intro_photo", "替他拍出发照", "他保存了第十四张可能回不来的照片。", YUE, 4, { FeatureFlag(YUE, "trail_discovery_unlocked") }),
})
Story("yuezhen_three_day_food", "第三天口粮", [[岳真正在分装压缩饼干。

你：“不是当天回来吗？”

岳真：“户外不能相信计划。”

路线中间有一家罗森。]], YUE, HIKE, "yuezhen_intro_lost_contact", 2, {
    Choice("yuezhen_food_pack", "帮他继续分装", "三天口粮成功装进四公里路线。", YUE, 5),
    Choice("yuezhen_lawson", "标出罗森位置", "岳真将它标记为二号补给站。", YUE, 4),
})
Story("yuezhen_no_mans_land", "无人区", [[岳真发了一篇长文：

《在无人区重新认识自己》

配图右下角露出了便利店招牌。]], YUE, HIKE, "yuezhen_three_day_food", 3, {
    Choice("yuezhen_crop", "提醒他裁掉招牌", "无人区扩大了二十个像素。", YUE, 4),
    Choice("yuezhen_comment", "评论补给条件完善", "岳真没有回复这条评论。", YUE, 5),
})
Story("yuezhen_lightweight", "轻量化", [[岳真决定进行轻量化。

他从背包里拿出一只备用杯子。

背包重量下降了两百克。]], YUE, HIKE, "yuezhen_no_mans_land", 4, {
    Choice("yuezhen_weigh", "记录轻量化成果", "两百克被正式写入户外史。", YUE, 5),
    Choice("yuezhen_more", "指出还有两个杯子", "岳真：“那是不同使用场景。”", YUE, 4),
})

local function Cross(id, title, body, primaryNpcId, locationId, npcIds, choiceTexts)
    local choices = {}
    for index, text in ipairs(choiceTexts) do
        table.insert(choices, Choice(id .. "_" .. tostring(index), text,
            "场馆记录了一次无法标准化的共同训练。", primaryNpcId,
            index == 1 and 2 or 1))
    end
    Add(Event(id, title, body, primaryNpcId, locationId, choices, {
        type = "CROSS",
        npcIds = npcIds,
        priority = 52,
        ignoreLocationAvailability = true,
        conditions = {
            minTrust = -100,
            requiredIntroducedNpcIds = npcIds,
            requiredAvailableNpcIds = npcIds,
        },
    }))
end

Cross("chizhou_cross_hao", "水中仙女", [[浩天天在浅水区突然尖叫。

浩天天：“天啊，我刚才是不是溺水了？”

池舟：“你站起来就行。”

浩天天站了起来。]], CHI, SWIM, { CHI, "hao_tiantian" }, { "让浩天天先站稳", "询问池舟的水感结论", "替仙女保密" })
Cross("chizhou_cross_jing", "岸上救援", [[池舟在岸边被拖鞋绊倒。

静态立刻掏出救护员证。

池舟：“不用救。”

静态：“证已经拿出来了。”]], CHI, SWIM, { CHI, "jing_tai" }, { "配合完成救援流程", "收起拖鞋", "检查救护员证" })

Cross("hezu_cross_lusi", "完整动作", [[露斯看完贺组的一组挺举。

露斯：“你动作只做了一半。”

贺组：“但重量是完整的。”

露斯：“受伤也会很完整。”]], HE, CROSSFIT, { HE, "lu_si" }, { "支持完整动作", "检查完整重量", "离开完整争论" })
Cross("hezu_cross_levi", "双重计数", "莱维和贺组同时开始报自己的成绩。一个往上报重量，一个往上报次数。整个场馆迅速发生了数据膨胀。", HE, CROSSFIT, { HE, "levi" }, { "负责数据审计", "加入成绩播报", "关闭排行榜" })

Cross("changxie_cross_jing", "休息协议", [[静态：“累了就休息。”

常歇：“需要先明确休息时长。”

两人开始制定一份比训练更复杂的休息计划。]], CHANG, HYROX, { CHANG, "jing_tai" }, { "签署休息协议", "直接开始休息", "负责记录时长" })
Cross("changxie_cross_dai", "准备阶段", "戴全整理装备。常歇调整鞋带。四十分钟后，两人仍未开始。但准备质量达到了历史最高水平。", CHANG, HYROX, { CHANG, "dai_quan" }, { "宣布准备完成", "继续优化装备", "替他们按下计时器" })

Cross("guhuan_cross_levi", "替朋友问", [[莱维指着自己的肩。

莱维：“我替朋友问一下。”

顾缓：“你朋友也用你的肩膀疼？”]], GU, REHAB, { GU, "levi" }, { "替朋友挂号", "让莱维诚实一点", "检查朋友的肩膀" })
Cross("guhuan_cross_zhou", "体态评估", "周开单正在给陌生人做免费体态评估。顾缓站在旁边听了一会儿。\n\n顾缓：“你评估完准备卖多少节？”\n\n周开单决定先评估别的区域。", GU, REHAB, { GU, "zhou_kai_dan" }, { "支持顾缓继续旁听", "询问课程价格", "结束这次评估" })

Cross("yuezhen_cross_zhen", "不记录路线", [[甄自然拒绝上传轨迹。

岳真脸色凝重。

岳真：“没有轨迹，发生意外怎么办？”

甄自然：“这里有公交站。”]], YUE, HIKE, { YUE, "zhen_ziran" }, { "指出公交站位置", "支持保存轨迹", "关闭两人的手机" })
Cross("yuezhen_cross_tang", "荒野抓拍", [[唐薄要求岳真拍一张自然徒步照。

岳真让她回到起点重新走一遍。

岳真：“真正的自然不能摆拍。”

他自己刚拍完第十三张出发照。]], YUE, HIKE, { YUE, "tang_bo" }, { "替唐薄重新抓拍", "检查十三张出发照", "尊重自然摆拍" })

-- 五名地点限定 NPC 的深度与关系线。
local function RelationshipChoice(id, text, result, npcId, relation, route, extra)
    local choice = Choice(id, text, result, npcId, relation, extra)
    choice.npcId = npcId
    choice.relationshipRoute = route
    return choice
end

local function RelationshipEvent(id, title, body, npcId, locationId, eventType, conditions, choices, options)
    options = options or {}
    Add(Event(id, title, body, npcId, locationId, choices, {
        type = eventType,
        eventType = options.eventType or "NPC_RELATIONSHIP",
        priority = options.priority or 70,
        repeatable = options.repeatable,
        cooldownMonths = options.cooldownMonths,
        conditions = conditions,
    }))
end

local function AddRelationshipLine(config)
    local allPersonal = { config.intro, config.personal[1], config.personal[2], config.personal[3] }
    RelationshipEvent(config.deepId, config.deepTitle, config.deepBody, config.npcId, config.locationId,
        "DEEP", {
            requiredEvents = allPersonal,
            requiredAnyEvents = config.cross,
            minTrust = 22,
            minMonthsSinceIntroduction = 5,
        }, {
            Choice(config.deepId .. "_1", config.deepChoices[1], config.deepResults[1], config.npcId, 6),
            Choice(config.deepId .. "_2", config.deepChoices[2], config.deepResults[2], config.npcId, 5),
        }, { priority = 82 })

    local relationPrerequisite = config.deepId
    if config.bridge then
        RelationshipEvent(config.bridge.id, config.bridge.title, config.bridge.body,
            config.npcId, config.locationId, "STORY", {
                requiredEvents = { config.deepId },
                minMonthsSinceGlobalEvent = { eventId = config.deepId, months = 1 },
                minTrust = 24,
            }, {
                Choice(config.bridge.id .. "_1", config.bridge.choices[1],
                    config.bridge.results[1], config.npcId, 5),
                Choice(config.bridge.id .. "_2", config.bridge.choices[2],
                    config.bridge.results[2], config.npcId, 5),
            }, { priority = 81 })
        relationPrerequisite = config.bridge.id
    end

    local friend = RelationshipChoice(config.relationId .. "_friend", config.relationChoices[1],
        "你们确认了一段不需要独自维持的关系。", config.npcId, 0, "friend", {
            { type = "SET_RELATIONSHIP_RESULT", npcId = config.npcId, value = "BEST_FRIEND" },
        })
    local lover = RelationshipChoice(config.relationId .. "_lover", config.relationChoices[2],
        "你们换了一种更靠近彼此的关系。", config.npcId, 0, "lover", {
            { type = "SET_RELATIONSHIP_RESULT", npcId = config.npcId, value = "LOVER" },
        })
    lover.requiresNoActiveAnomalies = config.npcId == GU
    lover.requiresRehabBoundary = config.npcId == GU
    local wait = Choice(config.relationId .. "_wait", config.relationChoices[3],
        "你们暂时保留了现在的距离。", config.npcId, 0)
    wait.deferEventCompletion = true
    RelationshipEvent(config.relationId, config.relationTitle, config.relationBody,
        config.npcId, config.locationId, "RELATIONSHIP", {
            requiredEvents = { relationPrerequisite },
            minMonthsSinceGlobalEvent = {
                eventId = relationPrerequisite,
                months = config.relationshipDelayMonths or 1,
            },
            minTrust = 28,
            requiredNoRelationshipResult = true,
        }, { friend, lover, wait }, { priority = 80 })

    RelationshipEvent(config.friendId, config.friendTitle, config.friendBody,
        config.npcId, config.locationId, "FINAL", {
            requiredEvents = { config.relationId },
            requiredRelationshipResult = "BEST_FRIEND",
            minMonthsSinceGlobalEvent = { eventId = config.relationId, months = 1 },
        }, { Choice(config.friendId .. "_continue", "一起继续", "你们进入了稳定的挚友关系。", config.npcId, 3) })

    local previous = config.relationId
    for index, romance in ipairs(config.romance) do
        local isFinal = index == #config.romance
        RelationshipEvent(romance.id, romance.title, romance.body,
            config.npcId, config.locationId, isFinal and "FINAL" or "STORY", {
                requiredEvents = { previous }, requiredRelationshipResult = "LOVER",
                minMonthsSinceGlobalEvent = { eventId = previous, months = 1 },
            }, { Choice(romance.id .. "_continue", romance.choice or "留在彼此身边",
                isFinal and "你们的恋爱关系进入了稳定状态。" or "你们又靠近了一点。",
                config.npcId, romance.trust or 3) })
        previous = romance.id
    end

    RelationshipEvent(config.repeatId, config.repeatTitle, config.repeatBody,
        config.npcId, config.locationId, "RELATIONSHIP", {
            requiredAnyEvents = { config.friendId, previous },
        }, {
            RelationshipChoice(config.repeatId .. "_friend", config.repeatFriendText,
                config.repeatFriendResult, config.npcId, 1, nil, config.repeatFriendEffects),
            RelationshipChoice(config.repeatId .. "_lover", config.repeatLoverText,
                config.repeatLoverResult, config.npcId, 1, nil, config.repeatLoverEffects),
        }, { repeatable = true, cooldownMonths = 2, eventType = "REPEAT", priority = 30 })
    local event = Events[#Events]
    event.choices[1].requiredRelationshipResult = "BEST_FRIEND"
    event.choices[2].requiredRelationshipResult = "LOVER"
end

AddRelationshipLine({
    npcId = CHI, locationId = SWIM, intro = "chizhou_intro_water_feel",
    personal = { "chizhou_cap_direction", "chizhou_land_accident", "chizhou_explain_again" },
    cross = { "chizhou_cross_hao", "chizhou_cross_jing" },
    deepId = "chizhou_deep_one_quiet_lap", deepTitle = "不讲动作的一圈",
    deepBody = "池舟提出一起游一百米。\n\n池舟：“这次不讲动作。”\n\n结束时，她说：“以前只要开始讲技术，就没人问我游得快不快。后来也没人问我还想不想游。”",
    deepChoices = { "今天只游，不分析", "比赛和水感不是同一件事" },
    deepResults = { "今天只剩下水和呼吸。", "水感不再替比赛回答问题。" },
    relationId = "chizhou_relation_same_lane", relationTitle = "同一条泳道",
    relationBody = "池舟提前占好一条泳道。\n\n池舟：“我不想再教你动作了。但我希望你还来。”",
    relationChoices = { "以后一起游，谁也不负责教谁", "我想一直游在你旁边", "暂时保持现在这样" },
    friendId = "chizhou_friend_bad_form", friendTitle = "允许动作不好看",
    friendBody = "你们安静游完一整组。\n\n池舟：“刚才动作不太标准。”\n你：“要重来吗？”\n池舟：“不用。我们又不是来交作业的。”",
    romance = {
        { id = "chizhou_romance_wait_wall", title = "在池壁等你", body = "池舟先游到终点，却扶着池壁等你。\n\n池舟：“这一段叫等人。”" },
        { id = "chizhou_romance_goggles", title = "泳镜起雾", body = "池舟的泳镜起了雾。\n\n池舟：“看不清也没关系。我知道你在哪条泳道。”" },
        { id = "chizhou_romance_end_no_coach", title = "不再负责纠正你", body = "池舟：“以后你的动作出了问题，我只提醒一次。继续讲下去，就不像约会了。”" },
    },
    repeatId = "chizhou_relationship_repeat", repeatTitle = "并排慢游", repeatBody = "你们并排慢慢游完今天的一圈。",
    repeatFriendText = "谁也不纠正谁", repeatFriendResult = "你们偶尔比赛到池壁。",
    repeatFriendEffects = { { type = "STATE_DELTA", target = "liveState.stress", delta = -5 } },
    repeatLoverText = "在池壁等彼此", repeatLoverResult = "池舟在池壁等你。",
    repeatLoverEffects = { { type = "STATE_DELTA", target = "liveState.stress", delta = -6 } },
})

AddRelationshipLine({
    npcId = HE, locationId = CROSSFIT, intro = "hezu_intro_twenty_eighth",
    personal = { "hezu_valid_rep", "hezu_last_two", "hezu_board_maintenance" },
    cross = { "hezu_cross_lusi", "hezu_cross_levi" }, deepId = "hezu_deep_real_score", deepTitle = "真实成绩",
    deepBody = "场馆里只剩你和贺组。真实次数比他准备写下的少四次。\n\n贺组：“我只是不想看见自己退步。”",
    deepChoices = { "真实数字才知道下一次从哪里开始", "今天少一点，也还是完成了" }, deepResults = { "真实数字留在白板背面。", "今天也被承认为一次完成。" },
    relationId = "hezu_relation_private_column", relationTitle = "不公开的一栏", relationBody = "贺组在排行榜背面画了新表。\n\n贺组：“正面给他们看。背面只给可信的人看。”",
    relationChoices = { "以后我替你记录真实版本", "你的真实版本，可以先告诉我", "继续只看公开排行榜" },
    friendId = "hezu_friend_data_audit", friendTitle = "共同维护", friendBody = "你敲了敲白板背面。贺组沉默地把多报的一次减了回去。\n\n贺组：“勉强通过。”",
    romance = {
        { id = "hezu_romance_first_report", title = "先报给你", body = "贺组：“真实版本是二十三。公开版本正在评估市场接受度。”" },
        { id = "hezu_romance_bad_day", title = "今天没有纪录", body = "贺组今天没有纪录。\n\n贺组：“陪我把器械收完就行。”" },
        { id = "hezu_romance_end_only_ranking", title = "唯一不需要排名的事", body = "排行榜最下面多了一行：不参与排名：和你一起训练的次数。\n\n贺组：“这个数字只许增加。”" },
    }, repeatId = "hezu_relationship_repeat", repeatTitle = "今天按真实版本", repeatBody = "今天只记录真实成绩。",
    repeatFriendText = "负责真实计数", repeatFriendResult = "动态加一被及时撤销。", repeatFriendEffects = { { type = "STATE_DELTA", target = "playerStats.endurance", delta = 1 } },
    repeatLoverText = "先听真实成绩", repeatLoverResult = "贺组先向你报告。", repeatLoverEffects = { { type = "STATE_DELTA", target = "liveState.stress", delta = -5 }, { type = "ADD_INJURY_RISK_REDUCTION_CHARGE", value = 1 } },
})

AddRelationshipLine({
    npcId = CHANG, locationId = HYROX, intro = "changxie_intro_low_speed", personal = { "changxie_shoelace_cycle", "changxie_professional_pace", "changxie_do_not_lie" }, cross = { "changxie_cross_jing", "changxie_cross_dai" },
    deepId = "changxie_deep_no_reason", deepTitle = "没有理由的休息", deepBody = "常歇直接坐了下来。\n\n常歇：“以前我必须证明自己真的撑不住，才敢停。有时候还是觉得需要别人批准。”",
    deepChoices = { "休息不需要批准", "我可以陪你停在还有余力的时候" }, deepResults = { "休息不再需要申请。", "你们停在还有余力的时候。" },
    relationId = "changxie_relation_keep_energy", relationTitle = "留一点力气", relationBody = "常歇把计划分成训练和回去以后还能生活。\n\n常歇：“我不想每次见面，都只剩下训练后的我。”",
    relationChoices = { "以后我负责提醒你不用证明什么", "以后我们都给彼此留一点力气", "继续按照各自的配速" },
    friendId = "changxie_friend_rest_first", friendTitle = "先坐五分钟", friendBody = "你们刚到，常歇先展开两张折叠凳。\n\n常歇：“所以现在休息的质量最高。”",
    romance = {
        { id = "changxie_romance_not_training", title = "今天不训练也见面", body = "常歇发来消息：今天状态一般。训练取消。见面不取消。" },
        { id = "changxie_romance_finish_together", title = "不需要同时到达", body = "你坐在终点旁边等她。\n\n你：“今天没提交成绩。”" },
        { id = "changxie_romance_end_remaining_energy", title = "剩下的力气", body = "常歇：“原来喜欢一个人，不需要每次都把自己用完。”" },
    }, repeatId = "changxie_relationship_repeat", repeatTitle = "合法停顿", repeatBody = "今天的停顿无需证明合法。",
    repeatFriendText = "制定休息协议", repeatFriendResult = "协议比训练更完整。", repeatFriendEffects = { { type = "STATE_DELTA", target = "liveState.stress", delta = -5 } },
    repeatLoverText = "见面但不强制训练", repeatLoverResult = "你们给生活留了力气。", repeatLoverEffects = { { type = "STATE_DELTA", target = "liveState.energy", delta = 2 }, { type = "STATE_DELTA", target = "liveState.stress", delta = -5 } },
})

AddRelationshipLine({
    npcId = GU, locationId = REHAB, intro = "guhuan_intro_yesterday", personal = { "guhuan_no_feeling", "guhuan_already_better", "guhuan_pain_scale" }, cross = { "guhuan_cross_levi", "guhuan_cross_zhou" },
    deepId = "guhuan_deep_no_assessment", deepTitle = "不做评估的时候", deepBody = "顾缓今天没有拿记录板。\n\n顾缓：“我很容易知道别人哪里不舒服。但别人通常只在不舒服时来找我。”",
    deepChoices = { "今天不谈身体哪里有问题", "那就谈谈你最近怎么样" }, deepResults = { "今天不是评估。", "问题第一次换成了她最近怎么样。" },
    bridge = {
        id = "guhuan_after_work_no_chart", title = "下班以后没有记录板",
        body = "顾缓下班后在便利店门口等你。\n\n她没有记录板，也没有问疼痛等级。\n\n顾缓：“如果你今天没有哪里不舒服，还会来吗？”",
        choices = { "陪她把晚饭吃完", "问她今天过得怎么样" },
        results = { "这次见面没有生成康复记录。", "她说了很久，话题里第一次没有你的身体。" },
    },
    relationshipDelayMonths = 2,
    relationId = "guhuan_relation_change_file", relationTitle = "换一份关系", relationBody = "你们已经在康复室外见过几次。\n\n顾缓把你的康复记录正式交给另一名工作人员。\n\n顾缓：“专业上的事继续找他。不是因为我不想见你。”\n\n她停了一下。\n\n顾缓：“是因为我希望你来找我的时候，不必先受伤。”",
    relationChoices = { "以后作为朋友来找你", "下次见面，算一次约会", "暂时维持专业关系" },
    friendId = "guhuan_friend_no_solution", friendTitle = "今天不用解决", friendBody = "顾缓说自己最近很累。\n\n她习惯性地开始解释原因，又在说到一半时停下。\n\n你把热饮推过去，没有分析她的睡眠，也没有替她制定计划。\n\n你：“今天不用解决。你只需要坐在这里。”\n\n顾缓第一次允许一件事保持没有方案。",
    romance = {
        { id = "guhuan_romance_first_date", title = "不记录的见面", body = "顾缓第一次没有记录见面的时间、状态和效果。\n\n顾缓：“这不是疗程。”" },
        { id = "guhuan_romance_read_her", title = "她也会说没事", body = "顾缓揉了一下手腕。\n\n顾缓：“三分。”\n你：“平时制还是勇气制？”" },
        { id = "guhuan_romance_end_slow_enough", title = "来得及", body = "顾缓：“慢一点，本来就来得及。”\n\n这次她说的是两个人。" },
    }, repeatId = "guhuan_relationship_repeat", repeatTitle = "今天不检查", repeatBody = "今天不检查动作，也不讨论疗程。",
    repeatFriendText = "听顾缓谈自己的状态", repeatFriendResult = "今天不用解决。", repeatFriendEffects = { { type = "STATE_DELTA", target = "liveState.stress", delta = -5 } },
    repeatLoverText = "进行一次普通约会", repeatLoverResult = "这不是治疗。", repeatLoverEffects = { { type = "STATE_DELTA", target = "liveState.health", delta = 2 }, { type = "STATE_DELTA", target = "liveState.stress", delta = -5 } },
})

RelationshipEvent("guhuan_friend_reverse_check", "轮到她说三分", [[顾缓揉了一下手腕。

你：“一到十，多少？”

顾缓：“三。”

你：“平时制还是勇气制？”

她看了你一眼，把原本准备说的“没事”咽了回去。]], GU, REHAB, "STORY", {
    requiredEvents = { "guhuan_friend_no_solution" },
    requiredRelationshipResult = "BEST_FRIEND",
    minMonthsSinceGlobalEvent = { eventId = "guhuan_friend_no_solution", months = 1 },
}, {
    Choice("guhuan_friend_reverse_rest", "陪她把今天的工作提前结束", "顾缓第一次按自己的建议休息。", GU, 4),
    Choice("guhuan_friend_reverse_food", "去吃饭，不讨论恢复效率", "晚饭没有被纳入任何疗程。", GU, 4),
}, { priority = 79 })

RelationshipEvent("guhuan_friend_no_clipboard_day", "没有记录的一天", [[顾缓约你见面时，只带了钥匙和一把伞。

她讲了工作里那些无法被标准动作解决的人，也讲了自己偶尔不想保持专业的时刻。

你没有把这些整理成结论。

顾缓：“很好。今天没有人需要被修好。”]], GU, REHAB, "FINAL", {
    requiredEvents = { "guhuan_friend_reverse_check" },
    requiredRelationshipResult = "BEST_FRIEND",
    minMonthsSinceGlobalEvent = { eventId = "guhuan_friend_reverse_check", months = 1 },
}, {
    Choice("guhuan_friend_no_clipboard_stay", "把伞往她那边挪一点", "你们的挚友关系不再只发生在康复室。", GU, 4),
}, { priority = 79 })

AddRelationshipLine({
    npcId = YUE, locationId = HIKE, intro = "yuezhen_intro_lost_contact", personal = { "yuezhen_three_day_food", "yuezhen_no_mans_land", "yuezhen_lightweight" }, cross = { "yuezhen_cross_zhen", "yuezhen_cross_tang" },
    deepId = "yuezhen_deep_once_lost", deepTitle = "真正失联过一次", deepBody = "岳真说起以前的徒步。所有人以为他在前面，他在岔路口等到天黑。\n\n岳真：“所以现在我准备得比较完整。”",
    deepChoices = { "以后出发和返程都互相确认", "装备有用，但你也可以直接叫人等你" }, deepResults = { "返程也进入确认名单。", "等待不再只交给装备。" },
    relationId = "yuezhen_relation_return_list", relationTitle = "返程名单", relationBody = "岳真在名单旁增加一栏：确认一起下山的人。\n\n他把笔递给你。",
    relationChoices = { "以后我们互相报平安", "以后你的返程名单里要有我", "只保留普通路线共享" },
    friendId = "yuezhen_friend_safe_home", friendTitle = "安全到家", friendBody = "你们互相发出“已到家”。路线复盘最后写着：全员返程，结果有效。",
    romance = {
        { id = "yuezhen_romance_one_day_food", title = "只带一天口粮", body = "岳真只准备了一天食物。\n\n岳真：“另一半在你那里。”" },
        { id = "yuezhen_romance_wait_turn", title = "在岔路口等人", body = "岳真折返回来。\n\n岳真：“路线没有问题。我只是确认你还在。”" },
        { id = "yuezhen_romance_end_together_down", title = "一起下山", body = "岳真握住你的手。\n\n岳真：“现在一起下山也算。”" },
    }, repeatId = "yuezhen_relationship_repeat", repeatTitle = "返程确认", repeatBody = "徒步结束后，你们确认彼此安全返程。",
    repeatFriendText = "互相报平安", repeatFriendResult = "全员返程，结果有效。", repeatFriendEffects = { { type = "STATE_DELTA", target = "liveState.stress", delta = -5 }, { type = "ADD_INJURY_RISK_REDUCTION_CHARGE", value = 1 } },
    repeatLoverText = "一起确认返程", repeatLoverResult = "岳真会主动等你。", repeatLoverEffects = { { type = "STATE_DELTA", target = "liveState.stress", delta = -6 }, { type = "ADD_INJURY_RISK_REDUCTION_CHARGE", value = 1 } },
})

local CROSS_PREREQUISITES = {
    chizhou_cross_hao = "chizhou_cap_direction", chizhou_cross_jing = "chizhou_land_accident",
    hezu_cross_lusi = "hezu_valid_rep", hezu_cross_levi = "hezu_last_two",
    changxie_cross_jing = "changxie_shoelace_cycle", changxie_cross_dai = "changxie_professional_pace",
    guhuan_cross_levi = "guhuan_no_feeling", guhuan_cross_zhou = "guhuan_already_better",
    yuezhen_cross_zhen = "yuezhen_three_day_food", yuezhen_cross_tang = "yuezhen_no_mans_land",
}
for _, event in ipairs(Events) do
    local prerequisite = CROSS_PREREQUISITES[event.id]
    if prerequisite then event.conditions.requiredEvents = { prerequisite } end
end

VenueShortNpcEventData.Events = Events
return VenueShortNpcEventData
